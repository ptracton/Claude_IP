// claude_uvm_bus_pkg.sv — Reusable UVM bus master agent: APB4, AHB-Lite, AXI4-Lite, Wishbone B4.
//
// Ported 2026-11-30 from the sram IP's UVM bus agent (sram_bus_item / _driver / _monitor /
// _agent, signed off there; unchanged in sram) so every IP/common component and every IP
// can use it: claude_uvm_bus_item (request or observed beat), claude_uvm_bus_driver (APB
// SETUP/ACCESS; AHB pipelined NONSEQ/SEQ with INCR/WRAP bursts, BUSY and HSIZE lanes; AXI
// AW+W / AR with up to 4 in flight per direction and random BREADY/RREADY; WB classic with
// stray STB/ADR/WE outside a cycle), claude_uvm_bus_monitor (one item per completed beat:
// effective byte enables, response, times), claude_uvm_bus_agent / _sequencer
// (wait_idle()). Configuration: claude_uvm_bus_cfg in uvm_config_db ("cfg"), virtual
// interface claude_uvm_bus_if ("vif"), port index ("port", default 0).

package claude_uvm_bus_pkg;

  import uvm_pkg::*;
  `include "uvm_macros.svh"

  // Configuration of the agent (what the bench was built with). Arrays indexed by port (one
  // port: index 0), as the sram agent this is ported from.
  class claude_uvm_bus_cfg extends uvm_object;
    `uvm_object_utils(claude_uvm_bus_cfg)

    string       proto;          // "apb", "ahb", "axi4l", "wb"
    int unsigned width  [2];     // data width (bits)
    int unsigned stride [2];     // bytes of address per word

    function new(string name = "claude_uvm_bus_cfg");
      super.new(name);
      width  = '{32, 32};
      stride = '{4, 4};
    endfunction

    function int unsigned bytes_per_word(int unsigned p);
      return width[p] / 8;
    endfunction

    function int unsigned max_size(int unsigned p);
      return $clog2(bytes_per_word(p));
    endfunction
  endclass : claude_uvm_bus_cfg

  // claude_uvm_bus_item — One bus request (sequence item) or one observed beat.
  //
  // Items are filled in by the sequences (no randomize(): xsim's solver is not relied on).
  // Request (sequence -> driver): a transfer of `beats` beats starting at
  // `addr`, `size` = log2(bytes) per beat (AHB HSIZE; the other protocols use
  // it to pick the byte lanes), `strb` = write strobes of beat 0 within those
  // lanes (later beats of a burst write all lanes), `kind` = AHB burst type
  // (the other protocols issue the same address sequence as back-to-back
  // single transfers), `busy` = AHB BUSY cycles before each beat (idle cycles
  // on the other protocols), `idle` = idle cycles before the transfer.
  //
  // Observation (monitor -> scoreboard / coverage): one item per beat with
  // beats = 1 and the effective byte enables `be`, the response (`rdata`,
  // `err`) and the times the beat started (address presented) and ended
  // (response).


  typedef enum int unsigned {
    BurstSingle = 0,
    BurstIncr   = 1,
    BurstWrap4  = 2,
    BurstIncr4  = 3,
    BurstWrap8  = 4,
    BurstIncr8  = 5,
    BurstWrap16 = 6,
    BurstIncr16 = 7
  } claude_uvm_burst_e;

  class claude_uvm_bus_item extends uvm_sequence_item;

    localparam int unsigned MAX_BEATS = 16;

    int unsigned      port;                  // 0 = A, 1 = B
    bit          we;
    bit [31:0]   addr;
    int unsigned size;
    bit [7:0]    strb;
    claude_uvm_burst_e kind;
    int unsigned beats;
    bit [63:0]   wdata [];
    int unsigned busy  [];
    int unsigned idle;

    // Observation
    bit [7:0]         be;                    // byte enables of the beat
    logic [63:0]      rdata;
    bit               err;
    int unsigned      beat;                  // index in its burst
    realtime          t_start;
    realtime          t_end;
    realtime          t_rsp;                 // edge the response was first offered (AXI
                                             // VALID; t_end on the other buses)
    bit               overlap;               // AXI: another transfer was in flight

    // Limits filled in by the sequence before randomize()
    int unsigned      max_size;


    `uvm_object_utils_begin(claude_uvm_bus_item)
      `uvm_field_int(port, UVM_DEFAULT)
      `uvm_field_int(we, UVM_DEFAULT)
      `uvm_field_int(addr, UVM_DEFAULT)
      `uvm_field_int(size, UVM_DEFAULT)
      `uvm_field_int(strb, UVM_DEFAULT)
      `uvm_field_enum(claude_uvm_burst_e, kind, UVM_DEFAULT)
      `uvm_field_int(beats, UVM_DEFAULT)
      `uvm_field_int(be, UVM_DEFAULT)
      `uvm_field_int(rdata, UVM_DEFAULT)
      `uvm_field_int(err, UVM_DEFAULT)
    `uvm_object_utils_end

    function new(string name = "claude_uvm_bus_item");
      super.new(name);
      max_size = 3;
    endfunction

    function bit is_wrap();
      return kind inside {BurstWrap4, BurstWrap8, BurstWrap16};
    endfunction

    // Address of beat i (AHB INCR / WRAP rules).
    function bit [31:0] beat_addr(int unsigned i);
      bit [31:0] span_b;
      bit [31:0] base;
      if (!is_wrap()) return addr + (32'(i) << size);
      span_b = 32'(beats) << size;
      base   = addr & ~(span_b - 32'd1);
      return base | ((addr + (32'(i) << size)) & (span_b - 32'd1));
    endfunction

    // Byte lanes of a beat of 2**size bytes at address a on a bus of nb bytes.
    static function bit [7:0] lane_mask(int unsigned sz, bit [31:0] a, int unsigned nb);
      bit [7:0]    m;
      int unsigned o;
      o = (nb > 1) ? (a & (nb - 1)) : 0;
      m = '0;
      for (int unsigned b = 0; b < nb; b++) m[b] = ((b >> sz) == (o >> sz));
      return m;
    endfunction

    function string convert2string();
      if (beats > 1) begin
        return $sformatf("P%0d %s 0x%08x size %0d %s x%0d", port, we ? "W" : "R", addr, size,
                         kind.name(), beats);
      end
      return $sformatf("P%0d %s 0x%08x size %0d be 0b%b wdata 0x%h rdata 0x%h err %0b", port,
                       we ? "W" : "R", addr, size, be, (wdata.size() > 0) ? wdata[0] : 64'h0,
                       rdata, err);
    endfunction

  endclass : claude_uvm_bus_item


  // claude_uvm_bus_driver — Bus master driver for one bus port, all four protocols.
  //
  // The protocol comes from claude_uvm_bus_cfg.proto. Items are taken with get()
  // (the sequence does not wait for the response; the monitor reports every
  // beat to the scoreboard), so AHB and AXI4-Lite can overlap one item's last
  // beat with the next item's first. `pending` counts accepted items whose
  // beats have not all completed; wait_idle() returns once it is zero, which
  // the virtual sequences use as a barrier.
  //
  //   APB    SETUP / ACCESS per beat, back to back unless the item asks for
  //          idle cycles.
  //   AHB    address / data pipeline across beats and items; INCR / WRAP
  //          bursts as NONSEQ + SEQ, BUSY cycles from item.busy[], sub-word
  //          transfers by HSIZE with HWSTRB inside the HSIZE lanes.
  //   AXI    AW + W together, AR independently; up to MAX_OUT reads and
  //          MAX_OUT writes in flight, issued in order; a beat waits while a
  //          transfer of the other direction to the same word is in flight
  //          (so the scoreboard's order is the bus order). BREADY / RREADY
  //          are randomly withheld (ready_pct).
  //   WB     classic single cycles; CYC stays high across the beats of one
  //          item, STB drops for the BUSY cycles. In the idle gap before an
  //          item (CYC low) STB, WE and ADR toggle at random (must be ignored).
  //
  // Every output is idle from time 0 (AXI requires VALID low in reset).


  class claude_uvm_bus_driver extends uvm_driver #(claude_uvm_bus_item);
    `uvm_component_utils(claude_uvm_bus_driver)

    localparam int unsigned MAX_OUT = 4;       // AXI transfers in flight per direction
    localparam int unsigned TMO     = 20000;   // cycles without progress = hang

    virtual claude_uvm_bus_if vif;
    claude_uvm_bus_cfg        cfg;
    int unsigned        port;
    int unsigned        ready_pct = 80;        // AXI BREADY / RREADY probability (%)

    int unsigned        pending;               // items not yet completed
    event               idle_ev;

    // One beat to issue
    typedef struct {
      claude_uvm_bus_item it;
      int unsigned  idx;      // beat index
      bit [31:0]    addr;
      bit [7:0]     strb;
      bit [63:0]    wdata;
      int unsigned  gap;      // idle / BUSY cycles before it
      bit           last;     // last beat of its item
      bit           first;
    } beat_t;

    beat_t bq [$];

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db #(virtual claude_uvm_bus_if)::get(this, "", "vif", vif)) begin
        `uvm_fatal("DRV", "no virtual interface (vif)")
      end
      if (!uvm_config_db #(claude_uvm_bus_cfg)::get(this, "", "cfg", cfg)) begin
        `uvm_fatal("DRV", "no claude_uvm_bus_cfg (cfg)")
      end
      void'(uvm_config_db #(int unsigned)::get(this, "", "port", port));
      void'(uvm_config_db #(int unsigned)::get(this, "", "ready_pct", ready_pct));
    endfunction

    task wait_idle();
      while (pending != 0 || bq.size() != 0) @(idle_ev);
    endtask

    function int unsigned nbytes();
      return cfg.bytes_per_word(port);
    endfunction

    function int unsigned word_of(bit [31:0] a);
      return a / cfg.stride[port];
    endfunction

    // Expand an item into beats at the end of bq.
    function void expand(claude_uvm_bus_item it);
      beat_t b;
      bit [7:0] lanes;
      pending++;
      for (int unsigned i = 0; i < it.beats; i++) begin
        b.it    = it;
        b.idx   = i;
        b.addr  = it.beat_addr(i);
        lanes   = claude_uvm_bus_item::lane_mask(it.size, b.addr, nbytes());
        b.strb  = it.we ? (((i == 0) ? it.strb : 8'hFF) & lanes) : 8'h00;
        b.wdata = it.wdata[i];
        b.gap   = (i == 0) ? it.idle : it.busy[i];
        b.first = (i == 0);
        b.last  = (i == it.beats - 1);
        bq.push_back(b);
      end
    endfunction

    function void beat_done(beat_t b);
      if (b.last) begin
        pending--;
        if (pending == 0) ->idle_ev;
      end
    endfunction

    // Fetch the next item without blocking; true if one was queued.
    task try_fetch(output bit got);
      claude_uvm_bus_item it;
      got = 1'b0;
      seq_item_port.try_next_item(it);
      if (it != null) begin
        seq_item_port.item_done();
        expand(it);
        got = 1'b1;
      end
    endtask

    task fetch_blocking();
      claude_uvm_bus_item it;
      seq_item_port.get(it);
      expand(it);
    endtask

    task run_phase(uvm_phase phase);
      vif.idle_all();
      @(posedge vif.rst_n);
      @(posedge vif.clk);
      case (cfg.proto)
        "apb":   run_apb();
        "ahb":   run_ahb();
        "axi4l": run_axi();
        "wb":    run_wb();
        default: `uvm_fatal("DRV", $sformatf("unknown protocol %s", cfg.proto))
      endcase
    endtask

    // ---------------------------------------------------------------------------
    // APB4
    // ---------------------------------------------------------------------------
    task run_apb();
      beat_t       b;
      int unsigned w;
      forever begin
        if (bq.size() == 0) begin
          vif.PSEL    <= 1'b0;
          vif.PENABLE <= 1'b0;
          fetch_blocking();
          @(posedge vif.clk);
        end
        b = bq.pop_front();
        if (b.gap > 0) begin
          vif.PSEL    <= 1'b0;
          vif.PENABLE <= 1'b0;
          repeat (b.gap) @(posedge vif.clk);
        end
        vif.PSEL    <= 1'b1;
        vif.PENABLE <= 1'b0;
        vif.PADDR   <= b.addr;
        vif.PWRITE  <= b.it.we;
        vif.PWDATA  <= b.it.we ? b.wdata : '0;
        vif.PSTRB   <= b.strb;
        @(posedge vif.clk);
        vif.PENABLE <= 1'b1;
        w = 0;
        do begin
          @(posedge vif.clk);
          if (++w > TMO) `uvm_fatal("DRV", "APB: PREADY stuck low")
        end while (vif.PREADY !== 1'b1);
        beat_done(b);
        if (bq.size() == 0) begin
          bit got;
          try_fetch(got);
        end
        if (bq.size() == 0 || bq[0].gap > 0) begin
          vif.PSEL    <= 1'b0;
          vif.PENABLE <= 1'b0;
        end
      end
    endtask

    // ---------------------------------------------------------------------------
    // AHB-Lite
    // ---------------------------------------------------------------------------
    task ahb_present(beat_t b);
      vif.HSEL   <= 1'b1;
      vif.HADDR  <= b.addr;
      vif.HWRITE <= b.it.we;
      vif.HSIZE  <= 3'(b.it.size);
      vif.HTRANS <= b.first ? 2'b10 : 2'b11;          // NONSEQ / SEQ
    endtask

    task ahb_idle();
      vif.HSEL   <= 1'b0;
      vif.HTRANS <= 2'b00;
      vif.HWRITE <= 1'b0;
    endtask

    task run_ahb();
      beat_t       ap;          // beat in the address phase
      beat_t       dp;          // beat in the data phase
      bit          ap_v;
      bit          dp_v;
      int unsigned w;
      bit          got;
      ap_v = 1'b0;
      dp_v = 1'b0;
      forever begin
        // Nothing anywhere: block for the next item, then start on an edge.
        if (!ap_v && !dp_v && bq.size() == 0) begin
          ahb_idle();
          fetch_blocking();
          @(posedge vif.clk);
        end
        // Choose this cycle's address phase (driven now, sampled next edge).
        if (!ap_v && bq.size() > 0) begin
          if (bq[0].gap > 0) begin
            bq[0].gap--;
            if (bq[0].first) begin
              ahb_idle();
            end else begin
              // BUSY inside a burst: next beat's controls, HTRANS = BUSY
              ahb_present(bq[0]);
              vif.HTRANS <= 2'b01;
            end
          end else begin
            ap   = bq.pop_front();
            ap_v = 1'b1;
            ahb_present(ap);
          end
        end else if (!ap_v) begin
          ahb_idle();
        end
        // Wait for the edge that ends the current data phase (HREADY high).
        w = 0;
        do begin
          @(posedge vif.clk);
          if (++w > TMO) `uvm_fatal("DRV", "AHB: HREADY stuck low")
        end while (vif.HREADY !== 1'b1);
        if (dp_v) beat_done(dp);
        // The address phase (if any) moves to the data phase.
        dp_v = ap_v;
        dp   = ap;
        ap_v = 1'b0;
        if (dp_v) begin
          vif.HWDATA <= dp.it.we ? dp.wdata : '0;
          vif.HWSTRB <= dp.strb;
        end
        if (bq.size() == 0) try_fetch(got);
      end
    endtask

    // ---------------------------------------------------------------------------
    // AXI4-Lite
    // ---------------------------------------------------------------------------
    task run_axi();
      beat_t       wq [$];      // writes in flight (AW/W issued), oldest first
      beat_t       rq [$];      // reads in flight
      beat_t       nb;
      bit          aw_v, w_v, ar_v, bready, rready, hazard, got;
      bit          awr, wr, arr, bv, rv;
      int unsigned stuck;
      aw_v     = 1'b0;
      w_v      = 1'b0;
      ar_v     = 1'b0;
      bready   = 1'b0;
      rready   = 1'b0;
      stuck    = 0;
      forever begin
        if (bq.size() == 0 && wq.size() == 0 && rq.size() == 0 && !aw_v && !w_v && !ar_v) begin
          fetch_blocking();
          @(posedge vif.clk);
          stuck = 0;
        end
        // Inputs as sampled at this edge (outputs still hold last cycle's values)
        awr = (vif.AWREADY === 1'b1);
        wr  = (vif.WREADY === 1'b1);
        arr = (vif.ARREADY === 1'b1);
        bv  = (vif.BVALID === 1'b1);
        rv  = (vif.RVALID === 1'b1);
        stuck++;
        if (aw_v && awr) begin
          aw_v = 1'b0;
          vif.AWVALID <= 1'b0;
        end
        if (w_v && wr) begin
          w_v = 1'b0;
          vif.WVALID <= 1'b0;
        end
        if (ar_v && arr) begin
          ar_v = 1'b0;
          vif.ARVALID <= 1'b0;
        end
        if (bv && bready && wq.size() > 0) begin
          beat_done(wq.pop_front());
          stuck = 0;
        end
        if (rv && rready && rq.size() > 0) begin
          beat_done(rq.pop_front());
          stuck = 0;
        end
        if (stuck > TMO) `uvm_fatal("DRV", "AXI: no response")
        // Random back-pressure on the response channels
        bready = ($urandom_range(99) < ready_pct);
        rready = ($urandom_range(99) < ready_pct);
        vif.BREADY <= bready;
        vif.RREADY <= rready;
        // Issue the next beat
        if (bq.size() == 0) try_fetch(got);
        if (bq.size() > 0) begin
          if (bq[0].gap > 0) begin
            bq[0].gap--;
          end else begin
            nb     = bq[0];
            hazard = 1'b0;
            if (nb.it.we) begin
              foreach (rq[i]) if (word_of(rq[i].addr) == word_of(nb.addr)) hazard = 1'b1;
              if (!aw_v && !w_v && wq.size() < MAX_OUT && !hazard) begin
                void'(bq.pop_front());
                wq.push_back(nb);
                aw_v = 1'b1;
                w_v  = 1'b1;
                vif.AWVALID <= 1'b1;
                vif.AWADDR  <= nb.addr;
                vif.WVALID  <= 1'b1;
                vif.WDATA   <= nb.wdata;
                vif.WSTRB   <= nb.strb;
                stuck = 0;
              end
            end else begin
              foreach (wq[i]) if (word_of(wq[i].addr) == word_of(nb.addr)) hazard = 1'b1;
              if (!ar_v && rq.size() < MAX_OUT && !hazard) begin
                void'(bq.pop_front());
                rq.push_back(nb);
                ar_v = 1'b1;
                vif.ARVALID <= 1'b1;
                vif.ARADDR  <= nb.addr;
                stuck = 0;
              end
            end
          end
        end
        @(posedge vif.clk);
      end
    endtask

    // ---------------------------------------------------------------------------
    // Wishbone B4 classic
    // ---------------------------------------------------------------------------
    task run_wb();
      beat_t       b;
      int unsigned w;
      bit          got;
      forever begin
        if (bq.size() == 0) begin
          vif.CYC <= 1'b0;
          vif.STB <= 1'b0;
          vif.WE  <= 1'b0;
          fetch_blocking();
          @(posedge vif.clk);
        end
        b = bq.pop_front();
        if (b.gap > 0) begin
          vif.STB <= 1'b0;
          if (b.first) begin
            // Outside a cycle: STB_O is meaningless without CYC_O (B4 3.1.3)
            // and the slave must ignore it; drive stray STB / address / WE
            // on about a quarter of the idle cycles.
            vif.CYC <= 1'b0;
            repeat (b.gap) begin
              if ($urandom_range(3) == 0) begin
                vif.STB <= 1'b1;
                vif.WE  <= ($urandom_range(1, 0) == 1);   // no sized cast of $urandom (xsim: 0)
                vif.ADR <= $urandom;
              end else begin
                vif.STB <= 1'b0;
              end
              @(posedge vif.clk);
            end
          end else begin
            repeat (b.gap) @(posedge vif.clk);
          end
        end
        vif.CYC   <= 1'b1;
        vif.STB   <= 1'b1;
        vif.WE    <= b.it.we;
        vif.ADR   <= b.addr;
        vif.DAT_W <= b.it.we ? b.wdata : '0;
        vif.SEL   <= b.it.we ? b.strb :
                     claude_uvm_bus_item::lane_mask(b.it.size, b.addr, nbytes());
        w = 0;
        do begin
          @(posedge vif.clk);
          if (++w > TMO) `uvm_fatal("DRV", "WB: no ACK / ERR")
        end while (vif.ACK !== 1'b1 && vif.ERR !== 1'b1);
        beat_done(b);
        if (bq.size() == 0) try_fetch(got);
        if (bq.size() == 0 || bq[0].first) begin
          vif.STB <= 1'b0;
          vif.CYC <= 1'b0;
          vif.WE  <= 1'b0;
        end else begin
          vif.STB <= 1'b0;
        end
      end
    endtask

  endclass : claude_uvm_bus_driver


  // claude_uvm_bus_monitor — Passive monitor of one bus port, all four protocols.
  //
  // Writes one claude_uvm_bus_item per completed beat to `ap`, at the clock edge
  // that completes it. Fields: we, addr, size, be (effective byte enables:
  // the HSIZE lanes, masked by the write strobes for a write), wdata[0],
  // rdata, err, t_start (edge at which the DUT first saw the request), t_end
  // (edge of the response), t_rsp (edge the response was first offered: AXI
  // BVALID/RVALID rise, a fixed delay after the core's response even when the
  // master stalls BREADY/RREADY; = t_end on the other buses), beat (AHB: index
  // inside a NONSEQ/SEQ run).
  // Inputs are read right after the clock edge, before any nonblocking update
  // of that edge, i.e. the values the DUT sampled.


  class claude_uvm_bus_monitor extends uvm_monitor;
    `uvm_component_utils(claude_uvm_bus_monitor)

    virtual claude_uvm_bus_if vif;
    claude_uvm_bus_cfg        cfg;
    int unsigned        port;

    uvm_analysis_port #(claude_uvm_bus_item) ap;

    int unsigned n_beats;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      ap = new("ap", this);
      if (!uvm_config_db #(virtual claude_uvm_bus_if)::get(this, "", "vif", vif)) begin
        `uvm_fatal("MON", "no virtual interface (vif)")
      end
      if (!uvm_config_db #(claude_uvm_bus_cfg)::get(this, "", "cfg", cfg)) begin
        `uvm_fatal("MON", "no claude_uvm_bus_cfg (cfg)")
      end
      void'(uvm_config_db #(int unsigned)::get(this, "", "port", port));
    endfunction

    function int unsigned nbytes();
      return cfg.bytes_per_word(port);
    endfunction

    function bit [7:0] full_mask();
      return 8'((1 << nbytes()) - 1);
    endfunction

    // Size implied by a strobe/select pattern (protocols without HSIZE): the
    // whole word unless the strobes fit one naturally aligned smaller unit.
    function int unsigned size_of(bit [7:0] m);
      for (int unsigned s = 0; s < cfg.max_size(port); s++) begin
        for (int unsigned o = 0; o < nbytes(); o += (1 << s)) begin
          bit [7:0] u;
          u = 8'(((1 << (1 << s)) - 1) << o);
          if (m != 8'h00 && (m & ~u) == 8'h00) return s;
        end
      end
      return cfg.max_size(port);
    endfunction

    function claude_uvm_bus_item new_item(bit we, bit [31:0] addr, realtime t0);
      claude_uvm_bus_item it;
      it          = claude_uvm_bus_item::type_id::create("mon_item");
      it.port     = port;
      it.we       = we;
      it.addr     = addr;
      it.beats    = 1;
      it.kind     = BurstSingle;
      it.wdata    = new [1];
      it.busy     = new [1];
      it.busy[0]  = 0;
      it.t_start  = t0;
      it.t_rsp    = -1.0;
      return it;
    endfunction

    function void emit(claude_uvm_bus_item it);
      it.t_end = $realtime;
      if (it.t_rsp < 0.0) it.t_rsp = it.t_end;
      n_beats++;
      `uvm_info("MON", it.convert2string(), UVM_HIGH)
      ap.write(it);
    endfunction

    task run_phase(uvm_phase phase);
      @(posedge vif.rst_n);
      case (cfg.proto)
        "apb":   mon_apb();
        "ahb":   mon_ahb();
        "axi4l": mon_axi();
        "wb":    mon_wb();
        default: `uvm_fatal("MON", $sformatf("unknown protocol %s", cfg.proto))
      endcase
    endtask

    // ---------------------------------------------------------------------------
    task mon_apb();
      realtime      t0;
      claude_uvm_bus_item it;
      forever begin
        @(posedge vif.clk);
        if (vif.PSEL === 1'b1 && vif.PENABLE !== 1'b1) t0 = $realtime;   // SETUP
        if (vif.PSEL === 1'b1 && vif.PENABLE === 1'b1 && vif.PREADY === 1'b1) begin
          it          = new_item(vif.PWRITE, vif.PADDR, t0);
          it.be       = vif.PWRITE ? vif.PSTRB & full_mask() : full_mask();
          it.size     = vif.PWRITE ? size_of(it.be) : cfg.max_size(port);
          it.wdata[0] = vif.PWDATA;
          it.rdata    = vif.PRDATA;
          it.err      = (vif.PSLVERR === 1'b1);
          emit(it);
        end
      end
    endtask

    // ---------------------------------------------------------------------------
    task mon_ahb();
      claude_uvm_bus_item dp;          // beat in the data phase
      realtime      t_ap;        // first edge of the pending address phase
      bit           ap_seen;
      int unsigned  run;
      int unsigned  nbusy;       // BUSY cycles since the last accepted beat
      dp      = null;
      ap_seen = 1'b0;
      run     = 0;
      nbusy   = 0;
      forever begin
        @(posedge vif.clk);
        if (vif.HSEL === 1'b1 && vif.HTRANS[1] === 1'b1 && !ap_seen) begin
          ap_seen = 1'b1;
          t_ap    = $realtime;
        end
        if (vif.HSEL === 1'b1 && vif.HTRANS === 2'b01 && vif.HREADY === 1'b1) nbusy++;
        if (vif.HREADY === 1'b1) begin
          // Data phase completes
          if (dp != null) begin
            if (dp.we) begin
              dp.wdata[0] = vif.HWDATA;
              dp.be       = vif.HWSTRB & claude_uvm_bus_item::lane_mask(dp.size, dp.addr, nbytes());
            end
            dp.rdata = vif.HRDATA;
            dp.err   = (vif.HRESP === 1'b1);
            emit(dp);
            dp = null;
          end
          // Address phase accepted
          if (vif.HSEL === 1'b1 && vif.HTRANS[1] === 1'b1) begin
            dp      = new_item(vif.HWRITE, vif.HADDR, t_ap);
            dp.size = vif.HSIZE;
            dp.be   = claude_uvm_bus_item::lane_mask(dp.size, dp.addr, nbytes());
            run     = (vif.HTRANS == 2'b10) ? 0 : run + 1;
            dp.beat    = run;
            dp.busy[0] = nbusy;
            nbusy      = 0;
            ap_seen    = 1'b0;
          end
        end
      end
    endtask

    // ---------------------------------------------------------------------------
    task mon_axi();
      typedef struct {
        bit [31:0] addr;
        realtime   t0;
      } a_t;
      typedef struct {
        bit [63:0] data;
        bit [7:0]  strb;
      } w_t;
      a_t           awq [$];
      w_t           wq  [$];
      a_t           arq [$];
      a_t           a;
      w_t           w;
      realtime      t_aw, t_ar, t_bv, t_rv;
      bit           aw_seen, ar_seen, bv_seen, rv_seen;
      int unsigned  wr_out, rd_out;    // in flight (address taken, no response)
      claude_uvm_bus_item it;
      aw_seen = 1'b0;
      ar_seen = 1'b0;
      bv_seen = 1'b0;
      rv_seen = 1'b0;
      wr_out  = 0;
      rd_out  = 0;
      forever begin
        @(posedge vif.clk);
        if (vif.AWVALID === 1'b1 && !aw_seen) begin
          aw_seen = 1'b1;
          t_aw    = $realtime;
        end
        if (vif.ARVALID === 1'b1 && !ar_seen) begin
          ar_seen = 1'b1;
          t_ar    = $realtime;
        end
        if (vif.BVALID === 1'b1 && !bv_seen) begin
          bv_seen = 1'b1;
          t_bv    = $realtime;
        end
        if (vif.RVALID === 1'b1 && !rv_seen) begin
          rv_seen = 1'b1;
          t_rv    = $realtime;
        end
        // Responses first: a response at this edge belongs to an earlier request
        if (vif.BVALID === 1'b1 && vif.BREADY === 1'b1) begin
          bv_seen = 1'b0;
          if (awq.size() == 0 || wq.size() == 0) begin
            `uvm_error("MON", "AXI: B response without AW and W")
          end else begin
            a           = awq.pop_front();
            w           = wq.pop_front();
            it          = new_item(1'b1, a.addr, a.t0);
            it.be       = w.strb & full_mask();
            it.size     = size_of(it.be);
            it.wdata[0] = w.data;
            it.rdata    = '0;
            it.err      = (vif.BRESP != 2'b00);
            it.overlap  = (rd_out > 0);
            it.t_rsp    = t_bv;
            wr_out--;
            emit(it);
          end
        end
        if (vif.RVALID === 1'b1 && vif.RREADY === 1'b1) begin
          rv_seen = 1'b0;
          if (arq.size() == 0) begin
            `uvm_error("MON", "AXI: R response without AR")
          end else begin
            a          = arq.pop_front();
            it         = new_item(1'b0, a.addr, a.t0);
            it.be      = full_mask();
            it.size    = cfg.max_size(port);
            it.rdata   = vif.RDATA;
            it.err     = (vif.RRESP != 2'b00);
            it.overlap = (wr_out > 0);
            it.t_rsp   = t_rv;
            rd_out--;
            emit(it);
          end
        end
        if (vif.AWVALID === 1'b1 && vif.AWREADY === 1'b1) begin
          a.addr = vif.AWADDR;
          a.t0   = t_aw;
          awq.push_back(a);
          aw_seen = 1'b0;
          wr_out++;
        end
        if (vif.WVALID === 1'b1 && vif.WREADY === 1'b1) begin
          w.data = vif.WDATA;
          w.strb = vif.WSTRB;
          wq.push_back(w);
        end
        if (vif.ARVALID === 1'b1 && vif.ARREADY === 1'b1) begin
          a.addr = vif.ARADDR;
          a.t0   = t_ar;
          arq.push_back(a);
          ar_seen = 1'b0;
          rd_out++;
        end
      end
    endtask

    // ---------------------------------------------------------------------------
    task mon_wb();
      realtime      t0;
      bit           seen;
      claude_uvm_bus_item it;
      seen = 1'b0;
      forever begin
        @(posedge vif.clk);
        if (vif.CYC === 1'b1 && vif.STB === 1'b1 && !seen) begin
          seen = 1'b1;
          t0   = $realtime;
        end
        if (vif.CYC === 1'b1 && vif.STB === 1'b1 && (vif.ACK === 1'b1 || vif.ERR === 1'b1)) begin
          it          = new_item(vif.WE, vif.ADR, t0);
          it.be       = vif.SEL & full_mask();
          it.size     = vif.WE ? size_of(it.be) : cfg.max_size(port);
          it.wdata[0] = vif.DAT_W;
          it.rdata    = vif.DAT_R;
          it.err      = (vif.ERR === 1'b1);
          seen        = 1'b0;
          emit(it);
        end
      end
    endtask

  endclass : claude_uvm_bus_monitor


  // claude_uvm_bus_agent — Active agent of one bus port (sequencer, driver,
  // monitor). The sequencer keeps a handle to its driver so sequences can wait
  // for the port to go idle (claude_uvm_bus_sequencer::wait_idle).


  class claude_uvm_bus_sequencer extends uvm_sequencer #(claude_uvm_bus_item);
    `uvm_component_utils(claude_uvm_bus_sequencer)

    claude_uvm_bus_driver drv;
    claude_uvm_bus_cfg    cfg;
    int unsigned    port;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task wait_idle();
      drv.wait_idle();
    endtask

  endclass : claude_uvm_bus_sequencer

  class claude_uvm_bus_agent extends uvm_agent;
    `uvm_component_utils(claude_uvm_bus_agent)

    claude_uvm_bus_sequencer sqr;
    claude_uvm_bus_driver    drv;
    claude_uvm_bus_monitor   mon;
    int unsigned       port;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      void'(uvm_config_db #(int unsigned)::get(this, "", "port", port));
      uvm_config_db #(int unsigned)::set(this, "*", "port", port);
      sqr = claude_uvm_bus_sequencer::type_id::create("sqr", this);
      drv = claude_uvm_bus_driver::type_id::create("drv", this);
      mon = claude_uvm_bus_monitor::type_id::create("mon", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      drv.seq_item_port.connect(sqr.seq_item_export);
      sqr.drv  = drv;
      sqr.port = port;
      void'(uvm_config_db #(claude_uvm_bus_cfg)::get(this, "", "cfg", sqr.cfg));
    endfunction

  endclass : claude_uvm_bus_agent


endpackage : claude_uvm_bus_pkg
