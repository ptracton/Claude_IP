// claude_uvm_stream_pkg.sv — Reusable UVM agent for the claude stream (IP_SPEC_stream.md).
//
// One package, two agents on claude_uvm_stream_if:
//   source (active): claude_uvm_stream_src_driver presents beats from its sequencer, with a
//                    random idle gap before each (cfg.gap_pct); absent optional fields carry
//                    random bits, which the DUT must ignore (spec D-S1).
//   sink   (active): claude_uvm_stream_snk_driver drives tready every clock (cfg.snk_mode:
//                    0 = ready with probability 100 - stall_pct, 1 = toggling, 2 = stalled).
// Both have a claude_uvm_stream_monitor that publishes every handshake (tvalid & tready at
// a rising edge, in reset excluded). With cfg.check_out = 1 the monitor also checks the
// output rules on that port: tvalid low in reset (from the second reset edge on, the reset
// is synchronous) and, once tvalid is high, tvalid and the payload held until tready.
//
// Widths come from the cfg (dw, uw, iw, has_keep); the interface has fixed maximum widths.
// Used by IP/common/verification/stream/uvm (claude_skid_buffer) and meant for every
// stream component and stream IP (uvm.md, "New IP").

package claude_uvm_stream_pkg;

  import uvm_pkg::*;
  `include "uvm_macros.svh"

  localparam int unsigned MAX_DW = 256;
  localparam int unsigned MAX_UW = 64;
  localparam int unsigned MAX_IW = 16;
  localparam int unsigned MAX_KW = MAX_DW / 8;

  // -------------------------------------------------------------------------
  // Configuration (one object per agent; tests may change the knobs at run time)
  // -------------------------------------------------------------------------
  class claude_uvm_stream_cfg extends uvm_object;
    `uvm_object_utils(claude_uvm_stream_cfg)

    int unsigned dw          = 16;
    int unsigned uw          = 0;
    int unsigned iw          = 0;
    bit          has_keep    = 1'b0;
    int unsigned gap_pct     = 0;     // source: idle cycle before a beat, %
    int unsigned stall_pct   = 0;     // sink, snk_mode 0: tready low, %
    int unsigned snk_mode    = 0;     // 0 random, 1 toggle, 2 stalled
    int unsigned last_pct    = 12;    // source: tlast on a beat, %
    bit          check_out   = 1'b0;  // monitor checks the output rules on this port
    bit          check_reset = 1'b1;  // ... including tvalid low in reset

    function new(string name = "claude_uvm_stream_cfg");
      super.new(name);
    endfunction

    function int unsigned kw();
      return has_keep ? (dw / 8) : 0;
    endfunction
  endclass

  // -------------------------------------------------------------------------
  // One beat
  // -------------------------------------------------------------------------
  class claude_uvm_stream_item extends uvm_sequence_item;
    `uvm_object_utils(claude_uvm_stream_item)

    logic [MAX_DW-1:0] data;
    logic              last;
    logic [MAX_UW-1:0] user;
    logic [MAX_IW-1:0] id;
    logic [MAX_KW-1:0] keep;
    realtime           t;      // monitor: time of the handshake

    function new(string name = "claude_uvm_stream_item");
      super.new(name);
      data = '0;
      last = 1'b0;
      user = '0;
      id   = '0;
      keep = '0;
      t    = 0;
    endfunction

    function string convert2string();
      return $sformatf("data 0x%0h last %0b user 0x%0h id 0x%0h keep 0x%0h", data, last, user,
                       id, keep);
    endfunction

    // Random beat for cfg: every field random (absent ones too); tkeep all lanes except on
    // a tlast beat (1 .. all lanes, contiguous from lane 0) when the port has tkeep.
    function void fill_random(claude_uvm_stream_cfg cfg);
      int unsigned lanes;
      for (int w = 0; w < MAX_DW / 32; w++) data[32 * w +: 32] = $urandom();
      user = {$urandom(), $urandom()};
      id   = $urandom();
      keep = {$urandom(), $urandom()};
      last = ($urandom_range(99, 0) < cfg.last_pct);
      if (cfg.has_keep) begin
        lanes = last ? $urandom_range(cfg.kw(), 1) : cfg.kw();
        keep  = '0;
        for (int b = 0; b < MAX_KW; b++) keep[b] = (b < lanes);
      end
    endfunction
  endclass

  typedef uvm_sequencer #(claude_uvm_stream_item) claude_uvm_stream_sequencer;

  // n random beats (cfg from the sequencer's agent, set by the caller)
  class claude_uvm_stream_rand_seq extends uvm_sequence #(claude_uvm_stream_item);
    `uvm_object_utils(claude_uvm_stream_rand_seq)

    int unsigned          n = 100;
    claude_uvm_stream_cfg cfg;

    function new(string name = "claude_uvm_stream_rand_seq");
      super.new(name);
    endfunction

    task body();
      claude_uvm_stream_item it;
      for (int unsigned i = 0; i < n; i++) begin
        it = claude_uvm_stream_item::type_id::create($sformatf("beat%0d", i));
        start_item(it);
        it.fill_random(cfg);
        finish_item(it);
      end
    endtask
  endclass

  // -------------------------------------------------------------------------
  // Source driver
  // -------------------------------------------------------------------------
  class claude_uvm_stream_src_driver extends uvm_driver #(claude_uvm_stream_item);
    `uvm_component_utils(claude_uvm_stream_src_driver)

    virtual claude_uvm_stream_if vif;
    claude_uvm_stream_cfg        cfg;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
      // Idle from time 0 (uvm.md: every master output driven before reset ends).
      vif.tvalid = 1'b0;
      vif.tdata  = '0;
      vif.tlast  = 1'b0;
      vif.tuser  = '0;
      vif.tid    = '0;
      vif.tkeep  = '0;
      forever begin
        seq_item_port.get_next_item(req);
        // A reset ends the beat on offer: wait for reset release first.
        while (vif.rst_n !== 1'b1) begin
          vif.tvalid <= 1'b0;
          @(posedge vif.clk);
        end
        if (cfg.gap_pct != 0 && $urandom_range(99, 0) < cfg.gap_pct) begin
          vif.tvalid <= 1'b0;
          @(posedge vif.clk);
        end
        vif.tvalid <= 1'b1;
        vif.tdata  <= req.data;
        vif.tlast  <= req.last;
        vif.tuser  <= req.user;
        vif.tid    <= req.id;
        vif.tkeep  <= req.keep;
        // Hold until the rising edge that sees tready (handshake), or a reset.
        do begin
          @(posedge vif.clk);
        end while (vif.tready !== 1'b1 && vif.rst_n === 1'b1);
        vif.tvalid <= 1'b0;   // overridden in the same time step by a back-to-back beat
        seq_item_port.item_done();
      end
    endtask
  endclass

  // -------------------------------------------------------------------------
  // Sink driver (tready only; no sequencer)
  // -------------------------------------------------------------------------
  class claude_uvm_stream_snk_driver extends uvm_component;
    `uvm_component_utils(claude_uvm_stream_snk_driver)

    virtual claude_uvm_stream_if vif;
    claude_uvm_stream_cfg        cfg;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task run_phase(uvm_phase phase);
      vif.tready = 1'b0;
      forever begin
        @(posedge vif.clk);
        case (cfg.snk_mode)
          1:       vif.tready <= ~vif.tready;
          2:       vif.tready <= 1'b0;
          default: vif.tready <= ($urandom_range(99, 0) >= cfg.stall_pct);
        endcase
      end
    endtask
  endclass

  // -------------------------------------------------------------------------
  // Monitor
  // -------------------------------------------------------------------------
  class claude_uvm_stream_monitor extends uvm_monitor;
    `uvm_component_utils(claude_uvm_stream_monitor)

    virtual claude_uvm_stream_if                  vif;
    claude_uvm_stream_cfg                         cfg;
    uvm_analysis_port #(claude_uvm_stream_item)   ap;
    int unsigned                                  n_beats;

    function new(string name, uvm_component parent);
      super.new(name, parent);
      ap      = new("ap", this);
      n_beats = 0;
    endfunction

    function logic [MAX_DW + MAX_UW + MAX_IW + MAX_KW:0] payload();
      return {vif.tdata, vif.tlast, vif.tuser, vif.tid, vif.tkeep};
    endfunction

    task run_phase(uvm_phase phase);
      claude_uvm_stream_item it;
      logic                  rst_prev;   // reset at the previous edge
      logic                  wait_q;     // tvalid & !tready at the previous edge
      logic [MAX_DW + MAX_UW + MAX_IW + MAX_KW:0] held;
      rst_prev = 1'b0;
      wait_q   = 1'b0;
      forever begin
        @(posedge vif.clk);
        if (vif.rst_n !== 1'b1) begin
          if (cfg.check_out && cfg.check_reset && rst_prev && vif.tvalid !== 1'b0) begin
            `uvm_error("STREAM", $sformatf("tvalid = %b in reset", vif.tvalid))
          end
          rst_prev = 1'b1;
          wait_q   = 1'b0;
        end else begin
          if (cfg.check_out && wait_q) begin
            if (vif.tvalid !== 1'b1) begin
              `uvm_error("STREAM", "tvalid dropped before tready")
            end else if (payload() !== held) begin
              `uvm_error("STREAM", "payload changed while waiting for tready")
            end
          end
          if (cfg.check_out && $isunknown(vif.tvalid)) begin
            `uvm_error("STREAM", "tvalid is X")
          end
          if (vif.tvalid === 1'b1 && vif.tready === 1'b1) begin
            it = claude_uvm_stream_item::type_id::create("it");
            it.data = vif.tdata;
            it.last = vif.tlast;
            it.user = vif.tuser;
            it.id   = vif.tid;
            it.keep = vif.tkeep;
            it.t    = $realtime;
            n_beats++;
            ap.write(it);
          end
          wait_q   = (vif.tvalid === 1'b1 && vif.tready !== 1'b1);
          held     = payload();
          rst_prev = 1'b0;
        end
      end
    endtask
  endclass

  // -------------------------------------------------------------------------
  // Agents
  // -------------------------------------------------------------------------
  class claude_uvm_stream_src_agent extends uvm_agent;
    `uvm_component_utils(claude_uvm_stream_src_agent)

    claude_uvm_stream_cfg        cfg;
    claude_uvm_stream_sequencer  sqr;
    claude_uvm_stream_src_driver drv;
    claude_uvm_stream_monitor    mon;
    virtual claude_uvm_stream_if vif;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      sqr = claude_uvm_stream_sequencer::type_id::create("sqr", this);
      drv = claude_uvm_stream_src_driver::type_id::create("drv", this);
      mon = claude_uvm_stream_monitor::type_id::create("mon", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      drv.seq_item_port.connect(sqr.seq_item_export);
      drv.vif = vif;
      drv.cfg = cfg;
      mon.vif = vif;
      mon.cfg = cfg;
    endfunction
  endclass

  class claude_uvm_stream_snk_agent extends uvm_agent;
    `uvm_component_utils(claude_uvm_stream_snk_agent)

    claude_uvm_stream_cfg        cfg;
    claude_uvm_stream_snk_driver drv;
    claude_uvm_stream_monitor    mon;
    virtual claude_uvm_stream_if vif;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      drv = claude_uvm_stream_snk_driver::type_id::create("drv", this);
      mon = claude_uvm_stream_monitor::type_id::create("mon", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      drv.vif = vif;
      drv.cfg = cfg;
      mon.vif = vif;
      mon.cfg = cfg;
    endfunction
  endclass

endpackage : claude_uvm_stream_pkg
