// mem_if_uvm_pkg.sv — UVM environment and tests for the memory adapters claude_<proto>_mem_if.
//
// Spec: IP/common/design/rtl/mem_bus.md, .agents/IP_SPEC_mem_bus.md. Benches:
// tb_mem_if_uvm_<proto>.sv, one per protocol:
//
//   bus agent (claude_uvm_bus_pkg) ─ APB4 / AHB-Lite / AXI4-Lite / WB ─► claude_<proto>_mem_if
//     (DUT, SV or VHDL) ─ mem_* ─► claude_mem_model (delays, error window, backdoor)
//        mon (one item per beat) ─► scoreboard + coverage
//
// Scoreboard: byte-lane reference memory (1024 words from address 0, as the model). Every
// beat's response is predicted: mem_err = address at or above the model's storage (the model
// answers out-of-range accesses with an error) or inside the test's error window; errored
// writes are dropped; reads are compared on the beat's byte enables (AHB: the HSIZE lanes;
// the other protocols read whole words). End of every test: the whole model compared with
// the reference through the backdoor, and the model's count of mem_* rule violations by the
// adapter (rules 1, 2, 9) must be 0. Bus-protocol rules on the slave side are proven by
// formal (mem_if/formal) and checked by the directed benches.
// Coverage: direction x size x response, plus AHB burst beats; the random test requires
// every reachable bin.
//
// Tests: memif_rw_test, memif_random_test, memif_error_test, memif_stall_test,
// memif_b2b_test. Each prints TEST PASSED / TEST FAILED.

package mem_if_uvm_pkg;

  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import claude_uvm_bus_pkg::*;

  localparam int unsigned REF_WORDS = 1024;
  localparam int unsigned ERR_LO_W  = 512;    // error window: words 512 .. 527
  localparam int unsigned ERR_HI_W  = 527;

  class memif_bench extends uvm_object;
    `uvm_object_utils(memif_bench)

    string       proto;
    int unsigned dw;

    function new(string name = "memif_bench");
      super.new(name);
    endfunction

    function int unsigned sw();
      return dw / 8;
    endfunction

    function int unsigned off_w();
      return (sw() > 1) ? $clog2(sw()) : 0;
    endfunction

    function int unsigned max_size();
      return off_w();
    endfunction

    function logic [31:0] word_addr(int unsigned idx);
      return 32'(idx) << off_w();
    endfunction
  endclass

  // -------------------------------------------------------------------------
  // Sequences
  // -------------------------------------------------------------------------
  class memif_base_seq extends uvm_sequence #(claude_uvm_bus_item);
    `uvm_object_utils(memif_base_seq)

    memif_bench bench;
    int unsigned max_idle = 3;
    int unsigned busy_pct = 0;

    function new(string name = "memif_base_seq");
      super.new(name);
    endfunction

    // One request: `beats` beats of 2**size bytes from addr (AHB burst kind; the other
    // protocols issue the same addresses as single transfers).
    task req(bit we, logic [31:0] addr, int unsigned size, bit [7:0] strb,
             claude_uvm_burst_e kind = BurstSingle, int unsigned beats = 1);
      claude_uvm_bus_item it;
      it = claude_uvm_bus_item::type_id::create("it");
      start_item(it);
      it.we       = we;
      it.addr     = addr;
      it.size     = size;
      it.strb     = strb;
      it.kind     = kind;
      it.beats    = beats;
      it.max_size = bench.max_size();
      it.wdata    = new [beats];
      it.busy     = new [beats];
      foreach (it.wdata[i]) it.wdata[i] = {$urandom(), $urandom()};
      foreach (it.busy[i]) begin
        it.busy[i] = (i > 0 && $urandom_range(99, 0) < busy_pct) ? $urandom_range(3, 1) : 0;
      end
      it.idle     = (max_idle == 0) ? 0 : $urandom_range(max_idle, 0);
      finish_item(it);
    endtask

    // Write strobes inside the lanes of a 2**size access at addr: all of them, or a random
    // non-empty subset (sparse) with probability sparse_pct.
    function bit [7:0] strobes(logic [31:0] addr, int unsigned size, int unsigned sparse_pct);
      bit [7:0] lanes, s;
      lanes = claude_uvm_bus_item::lane_mask(size, addr, bench.sw());
      if ($urandom_range(99, 0) >= sparse_pct) return lanes;
      // Per-lane coin flips (xsim evaluates a sized cast of $urandom() to 0).
      s = 8'h00;
      while (s == 8'h00) begin
        for (int b = 0; b < 8; b++) s[b] = lanes[b] && ($urandom_range(1, 0) == 1);
      end
      return s;
    endfunction
  endclass

  class memif_rand_seq extends memif_base_seq;
    `uvm_object_utils(memif_rand_seq)

    int unsigned n          = 300;
    int unsigned p_write    = 50;
    int unsigned p_oor      = 4;     // out of the model's storage (error)
    int unsigned p_win      = 4;     // in the error window (error)
    int unsigned p_burst    = 25;    // AHB-style bursts (all protocols: address sequences)
    int unsigned p_sparse   = 20;
    int unsigned n_words    = REF_WORDS;

    function new(string name = "memif_rand_seq");
      super.new(name);
    endfunction

    function int unsigned pick_word();
      int unsigned r;
      r = $urandom_range(99, 0);
      if (r < p_oor) return REF_WORDS + $urandom_range(REF_WORDS - 1, 0);
      if (r < p_oor + p_win) return $urandom_range(ERR_HI_W, ERR_LO_W);
      do r = $urandom_range(n_words - 1, 0); while (r >= ERR_LO_W && r <= ERR_HI_W);
      return r;
    endfunction

    task body();
      bit                we;
      int unsigned       size, w, beats, span;
      logic [31:0]       a;
      claude_uvm_burst_e kind;
      for (int unsigned i = 0; i < n; i++) begin
        we   = ($urandom_range(99, 0) < p_write);
        size = $urandom_range(bench.max_size(), 0);
        w    = pick_word();
        a    = bench.word_addr(w) | (32'($urandom()) & ((32'h1 << bench.off_w()) - 1)
                                     & ~((32'h1 << size) - 1));
        if ($urandom_range(99, 0) < p_burst) begin
          case ($urandom_range(5, 0))
            0: kind = BurstIncr4;
            1: kind = BurstWrap4;
            2: kind = BurstIncr8;
            3: kind = BurstWrap8;
            4: kind = BurstIncr16;
            default: kind = BurstIncr;
          endcase
          beats = (kind inside {BurstIncr4, BurstWrap4}) ? 4 :
                  (kind inside {BurstIncr8, BurstWrap8}) ? 8 :
                  (kind == BurstIncr16) ? 16 : (($urandom_range(1, 0) == 1) ? 2 : 4);
          span  = beats << size;
          // A burst stays inside one 1 KiB block (AHB) and inside one area (storage,
          // window or out of range): start it at the beginning of its aligned span.
          a = a & ~(32'(span) - 1);
          if ((a >> 10) != ((a + span - 1) >> 10)) begin   // cannot happen: span <= 128 B
            kind  = BurstSingle;
            beats = 1;
          end
        end else begin
          kind  = BurstSingle;
          beats = 1;
        end
        req(we, a, size, we ? strobes(a, size, p_sparse) : 8'h00, kind, beats);
      end
    endtask
  endclass

  // Every size and lane on a few words: write, then read back.
  class memif_sweep_seq extends memif_base_seq;
    `uvm_object_utils(memif_sweep_seq)

    function new(string name = "memif_sweep_seq");
      super.new(name);
    endfunction

    task body();
      logic [31:0] a;
      for (int unsigned w = 0; w < 4; w++) begin
        for (int unsigned s = 0; s <= bench.max_size(); s++) begin
          for (int unsigned off = 0; off < bench.sw(); off += (1 << s)) begin
            a = bench.word_addr(16 * w + s) | 32'(off);
            req(1'b1, a, s, claude_uvm_bus_item::lane_mask(s, a, bench.sw()));
            req(1'b0, a, s, 8'h00);
          end
        end
      end
    endtask
  endclass

  // -------------------------------------------------------------------------
  // Scoreboard and coverage
  // -------------------------------------------------------------------------
  class memif_scoreboard extends uvm_subscriber #(claude_uvm_bus_item);
    `uvm_component_utils(memif_scoreboard)

    memif_bench  bench;
    logic [63:0] ref_mem [REF_WORDS];
    bit          win_on;                       // error window armed (test)
    int unsigned n_beats, n_err, n_checked, n_burst_beats;
    int unsigned hits [2][4][2];               // we x size x err

    covergroup cg with function sample(bit we, int unsigned size, bit err, bit in_burst);
      option.per_instance = 1;
      cp_we:    coverpoint we;
      cp_size:  coverpoint size {
        bins b1 = {0};
        bins b2 = {1};
        bins b4 = {2};
        bins b8 = {3};
      }
      cp_err:   coverpoint err;
      cp_burst: coverpoint in_burst;
      x_we_size_err: cross cp_we, cp_size, cp_err;
    endgroup

    function new(string name, uvm_component parent);
      super.new(name, parent);
      cg = new();
      foreach (ref_mem[k]) ref_mem[k] = '0;
    endfunction

    function bit exp_err(logic [31:0] a);
      int unsigned w;
      w = a >> bench.off_w();
      return (w >= REF_WORDS) || (win_on && w >= ERR_LO_W && w <= ERR_HI_W);
    endfunction

    function void write(claude_uvm_bus_item t);
      bit          e;
      int unsigned idx;
      e   = exp_err(t.addr);
      idx = (t.addr >> bench.off_w()) % REF_WORDS;
      n_beats++;
      if (t.beat > 0) n_burst_beats++;
      if (t.err) n_err++;
      cg.sample(t.we, t.size, t.err, t.beat > 0);
      if (t.size < 4) hits[t.we][t.size][t.err]++;
      if (t.err !== e) begin
        `uvm_error("SCB", $sformatf("err %b, expected %b: %s", t.err, e, t.convert2string()))
        return;
      end
      if (e) return;
      for (int b = 0; b < bench.sw(); b++) begin
        if (!t.be[b]) continue;
        if (t.we) begin
          ref_mem[idx][8 * b +: 8] = t.wdata[0][8 * b +: 8];
        end else if (t.rdata[8 * b +: 8] !== ref_mem[idx][8 * b +: 8]) begin
          `uvm_error("SCB", $sformatf("lane %0d: 0x%02h, expected 0x%02h: %s", b,
                                      t.rdata[8 * b +: 8], ref_mem[idx][8 * b +: 8],
                                      t.convert2string()))
        end
      end
      n_checked++;
    endfunction

    // Reachable bins: every write size (the size of a write is that of its strobes); read
    // sizes below the bus width only on AHB (HSIZE; the other protocols read whole words);
    // an error for each direction; burst beats on AHB (the monitor numbers NONSEQ / SEQ).
    function int unsigned missing_bins();
      int unsigned m;
      bit          ahb;
      ahb = (bench.proto == "ahb");
      m   = 0;
      for (int we = 0; we < 2; we++) begin
        for (int s = 0; s <= bench.max_size(); s++) begin
          if ((we == 1 || ahb || s == bench.max_size()) && hits[we][s][0] == 0) m++;
        end
        if (hits[we][0][1] + hits[we][1][1] + hits[we][2][1] + hits[we][3][1] == 0) m++;
      end
      if (ahb && n_burst_beats == 0) m++;
      return m;
    endfunction

    function void report_phase(uvm_phase phase);
      `uvm_info("SCB", $sformatf("%s DATA_W %0d: %0d beats (%0d in bursts), %0d errors, %0d checked, coverage %0.1f %%, missing bins %0d",
                                 bench.proto, bench.dw, n_beats, n_burst_beats, n_err,
                                 n_checked, cg.get_inst_coverage(), missing_bins()), UVM_NONE)
    endfunction
  endclass

  // -------------------------------------------------------------------------
  // Environment
  // -------------------------------------------------------------------------
  class memif_env extends uvm_env;
    `uvm_component_utils(memif_env)

    claude_uvm_bus_agent      agt;
    memif_scoreboard          scb;
    claude_uvm_bus_cfg        cfg;
    memif_bench               bench;
    virtual claude_uvm_bus_if vif;
    virtual claude_uvm_ctl_if ctl;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      int unsigned dw;
      string       proto;
      super.build_phase(phase);
      if (!uvm_config_db #(virtual claude_uvm_bus_if)::get(this, "", "vif", vif) ||
          !uvm_config_db #(virtual claude_uvm_ctl_if)::get(this, "", "ctl_vif", ctl)) begin
        `uvm_fatal("ENV", "virtual interfaces not set")
      end
      void'(uvm_config_db #(int unsigned)::get(this, "", "DATA_W", dw));
      void'(uvm_config_db #(string)::get(this, "", "PROTO", proto));
      bench       = memif_bench::type_id::create("bench");
      bench.dw    = dw;
      bench.proto = proto;
      cfg         = claude_uvm_bus_cfg::type_id::create("cfg");
      cfg.proto   = proto;
      cfg.width   = '{dw, dw};
      cfg.stride  = '{dw / 8, dw / 8};
      uvm_config_db #(claude_uvm_bus_cfg)::set(this, "*", "cfg", cfg);
      agt = claude_uvm_bus_agent::type_id::create("agt", this);
      scb = memif_scoreboard::type_id::create("scb", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      agt.mon.ap.connect(scb.analysis_export);
      scb.bench = bench;
    endfunction
  endclass

  // -------------------------------------------------------------------------
  // Tests
  // -------------------------------------------------------------------------
  class memif_base_test extends uvm_test;
    `uvm_component_utils(memif_base_test)

    memif_env env;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      env = memif_env::type_id::create("env", this);
    endfunction

    function void set_target(int unsigned gnt_max, int unsigned rsp_max,
                             int unsigned gnt_min = 0, int unsigned rsp_min = 0);
      env.ctl.gnt_min = gnt_min;
      env.ctl.gnt_max = gnt_max;
      env.ctl.rsp_min = rsp_min;
      env.ctl.rsp_max = rsp_max;
    endfunction

    // The error window (words ERR_LO_W .. ERR_HI_W) on or off; change it only with the bus
    // idle (the scoreboard predicts from the setting at the beat).
    task set_window(bit on);
      env.agt.sqr.wait_idle();
      env.scb.win_on = on;
      if (on) begin
        env.ctl.err_lo = 64'(env.bench.word_addr(ERR_LO_W));
        env.ctl.err_hi = 64'(env.bench.word_addr(ERR_HI_W + 1)) - 1;
      end else begin
        env.ctl.err_lo = '1;
        env.ctl.err_hi = '0;
      end
      repeat (2) @(posedge env.vif.clk);
    endtask

    task run_rand(int unsigned n, int unsigned p_burst = 25, int unsigned max_idle = 3,
                  int unsigned busy_pct = 20, int unsigned p_oor = 4, int unsigned p_win = 4,
                  int unsigned n_words = REF_WORDS);
      memif_rand_seq seq;
      seq          = memif_rand_seq::type_id::create("seq");
      seq.bench    = env.bench;
      seq.n        = n;
      seq.p_burst  = p_burst;
      seq.max_idle = max_idle;
      seq.busy_pct = busy_pct;
      seq.p_oor    = p_oor;
      seq.p_win    = env.scb.win_on ? p_win : 0;
      seq.n_words  = n_words;
      seq.start(env.agt.sqr);
      env.agt.sqr.wait_idle();
    endtask

    virtual task traffic();
    endtask

    task run_phase(uvm_phase phase);
      phase.raise_objection(this);
      set_target(0, 0);
      wait (env.vif.rst_n === 1'b1);
      repeat (3) @(posedge env.vif.clk);
      traffic();
      env.agt.sqr.wait_idle();
      repeat (10) @(posedge env.vif.clk);
      check_backdoor();
      phase.drop_objection(this);
    endtask

    task check_backdoor();
      logic [63:0] m, got;
      int unsigned bad;
      m   = (env.bench.dw >= 64) ? '1 : ((64'h1 << env.bench.dw) - 1);
      bad = 0;
      for (int unsigned k = 0; k < REF_WORDS; k++) begin
        env.ctl.peek_addr = 64'(env.bench.word_addr(k));
        @(posedge env.vif.clk);
        @(negedge env.vif.clk);
        got = env.ctl.peek_data & m;
        if (got !== (env.scb.ref_mem[k] & m)) begin
          if (bad < 5) begin
            `uvm_error("BACKDOOR", $sformatf("word %0d: model 0x%0h, reference 0x%0h", k, got,
                                             env.scb.ref_mem[k] & m))
          end
          bad++;
        end
      end
      if (bad != 0) `uvm_error("BACKDOOR", $sformatf("%0d words differ", bad))
    endtask

    function void check_phase(uvm_phase phase);
      if (env.ctl.tgt_proto_err != 0) begin
        `uvm_error("TGT", $sformatf("claude_mem_model counted %0d mem_* rule violations by the adapter",
                                    env.ctl.tgt_proto_err))
      end
      if (env.scb.n_checked == 0) `uvm_error("SCB", "no beat checked")
    endfunction

    function void report_phase(uvm_phase phase);
      uvm_report_server srv;
      int unsigned      n_bad;
      srv   = uvm_report_server::get_server();
      n_bad = srv.get_severity_count(UVM_ERROR) + srv.get_severity_count(UVM_FATAL);
      if (n_bad == 0) $display("TEST PASSED: %s", get_type_name());
      else            $display("TEST FAILED: %s (%0d errors)", get_type_name(), n_bad);
    endfunction
  endclass

  class memif_rw_test extends memif_base_test;
    `uvm_component_utils(memif_rw_test)

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task traffic();
      memif_sweep_seq seq;
      seq          = memif_sweep_seq::type_id::create("seq");
      seq.bench    = env.bench;
      seq.max_idle = 0;
      seq.start(env.agt.sqr);
      set_target(3, 3);
      seq.max_idle = 2;
      seq.start(env.agt.sqr);
    endtask
  endclass

  class memif_random_test extends memif_base_test;
    `uvm_component_utils(memif_random_test)

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task traffic();
      for (int k = 0; k < 6; k++) begin
        set_window(k % 2 == 1);
        set_target(k % 3 * 2, (k + 1) % 3 * 2);
        run_rand(400, 25, k % 3, 20, 4, 6, (k % 2 == 0) ? 64 : REF_WORDS);
      end
    endtask

    function void check_phase(uvm_phase phase);
      super.check_phase(phase);
      if (env.scb.missing_bins() != 0) begin
        `uvm_error("COV", $sformatf("%0d direction x size x response / burst bins never hit",
                                    env.scb.missing_bins()))
      end
    endfunction
  endclass

  class memif_error_test extends memif_base_test;
    `uvm_component_utils(memif_error_test)

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task traffic();
      set_window(1'b1);
      run_rand(500, 20, 2, 10, 25, 25, 32);
      set_target(4, 4);
      run_rand(300, 20, 2, 10, 25, 25, 32);
      set_window(1'b0);
      run_rand(200, 20, 2, 10, 10, 0, 32);
    endtask
  endclass

  class memif_stall_test extends memif_base_test;
    `uvm_component_utils(memif_stall_test)

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task traffic();
      set_target(12, 12);
      run_rand(300);
      set_target(12, 0, 6, 0);
      run_rand(150);
      set_target(0, 12, 0, 6);
      run_rand(150);
    endtask
  endclass

  class memif_b2b_test extends memif_base_test;
    `uvm_component_utils(memif_b2b_test)

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task traffic();
      run_rand(1200, 40, 0, 0, 3, 0, 64);
    endtask
  endclass

endpackage : mem_if_uvm_pkg
