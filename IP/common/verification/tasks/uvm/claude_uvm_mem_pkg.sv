// claude_uvm_mem_pkg.sv — Reusable UVM initiator agent for the Claude memory bus (mem_*).
//
// Spec: .agents/IP_SPEC_mem_bus.md (rules 1-9) and the initiator rules of
// IP_SPEC_mem_bus_initiator.md. The agent is the initiator in front of a target (a master
// adapter, a slave port of any IP with a mem_* target):
//   driver   one transfer per item: idle cycles (cfg.max_idle), then the request held from
//            IN_DELAY after a rising edge until the edge that sees mem_gnt (rule 1), then
//            idle until mem_rvalid; never a second request while one is outstanding nor in
//            the response cycle (rule 2). Write data is X on reads (don't care). The item
//            comes back with rdata / err (and lat = edges from grant to response).
//   monitor  publishes every completed transfer (request at req & gnt, response at rvalid)
//            and checks the target: mem_rvalid only for an accepted request, one response
//            per request, mem_err / enabled read lanes not X at mem_rvalid, mem_gnt low in
//            reset (from the second reset edge on); and the stimulus: no granted request
//            with X / zero byte enables, X address or X mem_we (rule 9).
// The item's legality (rules 6, 7, 9: address = lowest enabled lane, reads naturally
// aligned, be not zero) is the sequence's job; claude_uvm_mem_item::lowest_lane helps.

package claude_uvm_mem_pkg;

  import uvm_pkg::*;
  `include "uvm_macros.svh"

  localparam int unsigned MAX_DW = 64;
  localparam int unsigned MAX_AW = 64;
  localparam int unsigned MAX_SW = MAX_DW / 8;

  class claude_uvm_mem_cfg extends uvm_object;
    `uvm_object_utils(claude_uvm_mem_cfg)

    int unsigned dw       = 32;
    int unsigned aw       = 32;
    int unsigned max_idle = 0;        // random idle cycles before a request: 0..max_idle
    realtime     in_delay = 3.0;      // ns after the rising edge (adapters' input delay)
    int unsigned timeout  = 2000;     // cycles for a grant / a response

    function new(string name = "claude_uvm_mem_cfg");
      super.new(name);
    endfunction

    function int unsigned sw();
      return dw / 8;
    endfunction
  endclass

  class claude_uvm_mem_item extends uvm_sequence_item;
    `uvm_object_utils(claude_uvm_mem_item)

    logic              we;
    logic [MAX_AW-1:0] addr;
    logic [MAX_SW-1:0] be;
    logic [MAX_DW-1:0] wdata;
    logic [2:0]        prot;
    // response
    logic [MAX_DW-1:0] rdata;
    logic              err;
    int unsigned       lat;

    function new(string name = "claude_uvm_mem_item");
      super.new(name);
      we = 1'b0; addr = '0; be = '0; wdata = '0; prot = '0; rdata = '0; err = 1'b0; lat = 0;
    endfunction

    function string convert2string();
      return $sformatf("%s 0x%0h be %b wdata 0x%0h prot %0d -> rdata 0x%0h err %0b",
                       we ? "WR" : "RD", addr, be, wdata, prot, rdata, err);
    endfunction

    static function int unsigned lowest_lane(logic [MAX_SW-1:0] be);
      for (int b = 0; b < MAX_SW; b++) if (be[b]) return b;
      return 0;
    endfunction
  endclass

  typedef uvm_sequencer #(claude_uvm_mem_item) claude_uvm_mem_sequencer;

  class claude_uvm_mem_driver extends uvm_driver #(claude_uvm_mem_item);
    `uvm_component_utils(claude_uvm_mem_driver)

    virtual claude_uvm_mem_if vif;
    claude_uvm_mem_cfg        cfg;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task drive_idle();
      vif.req   = 1'b0;
      vif.we    = 1'b0;
      vif.addr  = '0;
      vif.be    = '0;
      vif.wdata = '0;
      vif.prot  = '0;
    endtask

    task run_phase(uvm_phase phase);
      int unsigned n;
      drive_idle();   // from time 0
      forever begin
        seq_item_port.get_next_item(req);
        while (vif.rst_n !== 1'b1) @(posedge vif.clk);
        repeat ((cfg.max_idle == 0) ? 0 : $urandom_range(cfg.max_idle, 0)) @(posedge vif.clk);
        @(posedge vif.clk);
        #(cfg.in_delay);
        vif.req   = 1'b1;
        vif.we    = req.we;
        vif.addr  = req.addr;
        vif.be    = req.be;
        vif.wdata = req.we ? req.wdata : {MAX_DW{1'bx}};   // don't care on reads
        vif.prot  = req.prot;
        n = 0;
        do begin
          @(posedge vif.clk);
          n++;
        end while (vif.gnt !== 1'b1 && n < cfg.timeout);
        if (vif.gnt !== 1'b1) `uvm_error("MEM", $sformatf("no grant: %s", req.convert2string()))
        #(cfg.in_delay);
        drive_idle();
        n = 0;
        do begin
          @(posedge vif.clk);
          n++;
        end while (vif.rvalid !== 1'b1 && n < cfg.timeout);
        if (vif.rvalid !== 1'b1) begin
          `uvm_error("MEM", $sformatf("no response: %s", req.convert2string()))
        end
        req.rdata = vif.rdata;
        req.err   = vif.err;
        req.lat   = n;
        seq_item_port.item_done();
      end
    endtask
  endclass

  class claude_uvm_mem_monitor extends uvm_monitor;
    `uvm_component_utils(claude_uvm_mem_monitor)

    virtual claude_uvm_mem_if                vif;
    claude_uvm_mem_cfg                       cfg;
    uvm_analysis_port #(claude_uvm_mem_item) ap;
    int unsigned                             n_xfers;

    function new(string name, uvm_component parent);
      super.new(name, parent);
      ap      = new("ap", this);
      n_xfers = 0;
    endfunction

    task run_phase(uvm_phase phase);
      claude_uvm_mem_item cur;
      logic               pending;
      logic               rst_prev;
      logic [MAX_DW-1:0]  lane_mask;
      pending  = 1'b0;
      rst_prev = 1'b0;
      forever begin
        @(posedge vif.clk);
        if (vif.rst_n !== 1'b1) begin
          if (rst_prev && vif.gnt === 1'b1) `uvm_error("MEM", "mem_gnt high in reset")
          pending  = 1'b0;
          rst_prev = 1'b1;
        end else begin
          rst_prev = 1'b0;
          if (vif.rvalid === 1'b1) begin
            if (!pending) begin
              `uvm_error("MEM", "mem_rvalid without an accepted request")
            end else begin
              cur.rdata = vif.rdata;
              cur.err   = vif.err;
              lane_mask = '0;
              for (int b = 0; b < MAX_SW; b++) if (cur.be[b]) lane_mask[8 * b +: 8] = 8'hff;
              if ($isunknown(vif.err)) `uvm_error("MEM", "mem_err is X at mem_rvalid")
              if (!cur.we && vif.err === 1'b0 && $isunknown(vif.rdata & lane_mask)) begin
                `uvm_error("MEM", $sformatf("read data X on an enabled lane: %s",
                                            cur.convert2string()))
              end
              n_xfers++;
              ap.write(cur);
              pending = 1'b0;
            end
          end else if ($isunknown(vif.rvalid)) begin
            `uvm_error("MEM", "mem_rvalid is X")
          end
          if (vif.req === 1'b1 && vif.gnt === 1'b1) begin
            if (pending) `uvm_error("MEM", "request granted while one is outstanding")
            if ($isunknown(vif.be) || vif.be == '0 || $isunknown(vif.addr) ||
                $isunknown(vif.we)) begin
              `uvm_error("MEM", "request with X / zero byte enables, X address or X mem_we")
            end
            cur       = claude_uvm_mem_item::type_id::create("cur");
            cur.we    = vif.we;
            cur.addr  = vif.addr;
            cur.be    = vif.be;
            cur.wdata = vif.wdata;
            cur.prot  = vif.prot;
            pending   = 1'b1;
          end
        end
      end
    endtask
  endclass

  class claude_uvm_mem_agent extends uvm_agent;
    `uvm_component_utils(claude_uvm_mem_agent)

    claude_uvm_mem_cfg        cfg;
    claude_uvm_mem_sequencer  sqr;
    claude_uvm_mem_driver     drv;
    claude_uvm_mem_monitor    mon;
    virtual claude_uvm_mem_if vif;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      sqr = claude_uvm_mem_sequencer::type_id::create("sqr", this);
      drv = claude_uvm_mem_driver::type_id::create("drv", this);
      mon = claude_uvm_mem_monitor::type_id::create("mon", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      drv.seq_item_port.connect(sqr.seq_item_export);
      drv.vif = vif;
      drv.cfg = cfg;
      mon.vif = vif;
      mon.cfg = cfg;
    endfunction
  endclass

endpackage : claude_uvm_mem_pkg
