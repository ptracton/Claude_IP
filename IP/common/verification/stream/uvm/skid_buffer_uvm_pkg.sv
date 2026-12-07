// skid_buffer_uvm_pkg.sv — UVM environment and tests for claude_skid_buffer.
//
// Spec: .agents/IP_SPEC_skid_buffer.md. Bench: tb_skid_buffer_uvm.sv (DUT parameters DW,
// UW, IW, HAS_KEEP, REG from the top, set per run by verify_stream.py --uvm).
//
//   source agent ─ s_data ─► claude_skid_buffer ─ m_data ─► sink agent
//        mon ─────────────┐                     ┌───────────── mon
//                         └──► scoreboard ◄─────┘   (+ coverage)
//
// Scoreboard: every delivered beat equals the next accepted one (in order, no loss, no
// duplicate); absent optional outputs are 0; at most CAP beats held (2, or 0 for REG = 0);
// a reset drops what the DUT held; at the end nothing is left. In full-rate mode it also
// checks one beat per clock and a latency of exactly REG cycles. The output monitor checks
// the stream rules on m_data (held until tready, tvalid low in reset for REG = 1).
// Coverage: input and output handshake states, fill level 0..CAP, tlast; the random test
// requires every bin.
//
// Tests: skid_random_test, skid_full_rate_test, skid_backpressure_test,
// skid_ready_toggle_test, skid_reset_test. Each prints TEST PASSED / TEST FAILED.

package skid_buffer_uvm_pkg;

  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import claude_uvm_stream_pkg::*;

  localparam realtime CLK_PERIOD = 10.0;   // ns, as tb_skid_buffer_uvm

  `uvm_analysis_imp_decl(_in)
  `uvm_analysis_imp_decl(_out)

  // -------------------------------------------------------------------------
  // Scoreboard and coverage
  // -------------------------------------------------------------------------
  class skid_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(skid_scoreboard)

    uvm_analysis_imp_in  #(claude_uvm_stream_item, skid_scoreboard) in_imp;
    uvm_analysis_imp_out #(claude_uvm_stream_item, skid_scoreboard) out_imp;

    virtual claude_uvm_stream_if in_vif;
    virtual claude_uvm_stream_if out_vif;
    claude_uvm_stream_cfg        cfg;
    int unsigned                 reg_mode;    // DUT parameter REG
    int unsigned                 cap;         // beats the DUT can hold

    claude_uvm_stream_item q[$];
    claude_uvm_stream_item oq[$];             // delivered before its input was seen (REG = 0:
                                              // both handshakes share one edge, any order)
    int unsigned n_in, n_out, n_match, n_flushed;
    bit          check_rate;                  // full-rate mode: 1 beat / clock, latency REG
    realtime     last_out_t;
    bit          have_last_out;

    // Coverage samples (negedge of the clock, out of reset)
    bit          s_in_v, s_in_r, s_out_v, s_out_r, s_last;
    int unsigned s_fill;

    covergroup cg_skid with function sample(bit in_v, bit in_r, bit out_v, bit out_r,
                                            int unsigned fill);
      option.per_instance = 1;
      cp_in:   coverpoint {in_v, in_r};          // idle, ready only, waiting, handshake
      cp_out:  coverpoint {out_v, out_r};
      cp_fill: coverpoint fill {
        bins b0 = {0};
        bins b1 = {1};
        bins b2 = {2};
      }
    endgroup

    covergroup cg_last with function sample(bit last);
      option.per_instance = 1;                   // VCS: get_inst_coverage() is 0 without it
      cp_last: coverpoint last;
    endgroup

    function new(string name, uvm_component parent);
      super.new(name, parent);
      in_imp  = new("in_imp", this);
      out_imp = new("out_imp", this);
      cg_skid = new();
      cg_last = new();
    endfunction

    function logic [MAX_DW-1:0] mask(int unsigned w);
      logic [MAX_DW-1:0] m;
      m = '0;
      for (int b = 0; b < MAX_DW; b++) m[b] = (b < w);
      return m;
    endfunction

    function void write_in(claude_uvm_stream_item it);
      claude_uvm_stream_item o;
      n_in++;
      if (oq.size() != 0) begin
        o = oq.pop_front();
        check_beat(it, o);
      end else begin
        q.push_back(it);
      end
    endfunction

    function void write_out(claude_uvm_stream_item it);
      claude_uvm_stream_item e;
      n_out++;
      cg_last.sample(it.last);
      if (q.size() == 0) begin
        oq.push_back(it);                    // checked when its input arrives (same edge)
      end else begin
        e = q.pop_front();
        check_beat(e, it);
      end
    endfunction

    // e = accepted beat, it = delivered beat
    function void check_beat(claude_uvm_stream_item e, claude_uvm_stream_item it);
      logic [MAX_UW-1:0] exp_user;
      logic [MAX_IW-1:0] exp_id;
      logic [MAX_KW-1:0] exp_keep;
      exp_user = MAX_UW'(e.user & MAX_UW'(mask(cfg.uw)));
      exp_id   = MAX_IW'(e.id & MAX_IW'(mask(cfg.iw)));
      exp_keep = MAX_KW'(e.keep & MAX_KW'(mask(cfg.kw())));
      if ((it.data & mask(cfg.dw)) !== (e.data & mask(cfg.dw)) || it.last !== e.last ||
          it.user !== exp_user || it.id !== exp_id || it.keep !== exp_keep) begin
        `uvm_error("SCB", $sformatf("beat %0d: got %s, expected data 0x%0h last %0b user 0x%0h id 0x%0h keep 0x%0h",
                                    n_out, it.convert2string(), e.data & mask(cfg.dw), e.last,
                                    exp_user, exp_id, exp_keep))
      end else begin
        n_match++;
      end
      if (check_rate) begin
        if (it.t - e.t != reg_mode * CLK_PERIOD) begin
          `uvm_error("SCB", $sformatf("latency %0.1f ns, expected %0d cycles", it.t - e.t,
                                      reg_mode))
        end
        if (have_last_out && it.t - last_out_t != CLK_PERIOD) begin
          `uvm_error("SCB", $sformatf("full rate: %0.1f ns between beats", it.t - last_out_t))
        end
      end
      last_out_t    = it.t;
      have_last_out = 1'b1;
    endfunction

    function void rate_check(bit on);
      check_rate    = on;
      have_last_out = 1'b0;
    endfunction

    task run_phase(uvm_phase phase);
      forever begin
        @(negedge in_vif.clk);
        if (in_vif.rst_n !== 1'b1) begin
          // The reset drops whatever the DUT held.
          n_flushed += q.size();
          q.delete();
          oq.delete();
          have_last_out = 1'b0;
        end else begin
          foreach (oq[k]) begin
            `uvm_error("SCB", $sformatf("beat delivered, none accepted: %s",
                                        oq[k].convert2string()))
          end
          oq.delete();
          if (q.size() > cap) begin
            `uvm_error("SCB", $sformatf("%0d beats held, capacity %0d", q.size(), cap))
          end
          cg_skid.sample(in_vif.tvalid === 1'b1, in_vif.tready === 1'b1,
                         out_vif.tvalid === 1'b1, out_vif.tready === 1'b1, q.size());
        end
      end
    endtask

    function void check_phase(uvm_phase phase);
      if (q.size() != 0) begin
        `uvm_error("SCB", $sformatf("%0d accepted beats never delivered", q.size()))
      end
      if (n_match == 0) `uvm_error("SCB", "no beat checked")
    endfunction

    function void report_phase(uvm_phase phase);
      `uvm_info("SCB", $sformatf("accepted %0d, delivered %0d, matched %0d, dropped by reset %0d; coverage handshake/fill %0.1f %%, tlast %0.1f %%",
                                 n_in, n_out, n_match, n_flushed, cg_skid.get_inst_coverage(),
                                 cg_last.get_inst_coverage()), UVM_NONE)
    endfunction
  endclass

  // -------------------------------------------------------------------------
  // Environment
  // -------------------------------------------------------------------------
  class skid_env extends uvm_env;
    `uvm_component_utils(skid_env)

    claude_uvm_stream_src_agent src;
    claude_uvm_stream_snk_agent snk;
    skid_scoreboard             scb;
    claude_uvm_stream_cfg       src_cfg, snk_cfg;
    virtual claude_uvm_stream_if in_vif, out_vif;
    virtual claude_uvm_ctl_if    ctl_vif;
    int unsigned                 p_dw, p_uw, p_iw, p_keep, p_reg;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db #(virtual claude_uvm_stream_if)::get(this, "", "in_vif", in_vif) ||
          !uvm_config_db #(virtual claude_uvm_stream_if)::get(this, "", "out_vif", out_vif) ||
          !uvm_config_db #(virtual claude_uvm_ctl_if)::get(this, "", "ctl_vif", ctl_vif)) begin
        `uvm_fatal("ENV", "virtual interfaces not set")
      end
      void'(uvm_config_db #(int unsigned)::get(this, "", "DW", p_dw));
      void'(uvm_config_db #(int unsigned)::get(this, "", "UW", p_uw));
      void'(uvm_config_db #(int unsigned)::get(this, "", "IW", p_iw));
      void'(uvm_config_db #(int unsigned)::get(this, "", "HAS_KEEP", p_keep));
      void'(uvm_config_db #(int unsigned)::get(this, "", "REG", p_reg));
      src_cfg = claude_uvm_stream_cfg::type_id::create("src_cfg");
      snk_cfg = claude_uvm_stream_cfg::type_id::create("snk_cfg");
      src_cfg.dw = p_dw; src_cfg.uw = p_uw; src_cfg.iw = p_iw; src_cfg.has_keep = (p_keep != 0);
      snk_cfg.dw = p_dw; snk_cfg.uw = p_uw; snk_cfg.iw = p_iw; snk_cfg.has_keep = (p_keep != 0);
      snk_cfg.check_out   = 1'b1;
      snk_cfg.check_reset = (p_reg != 0);   // REG = 0: tvalid follows the input in reset
      src = claude_uvm_stream_src_agent::type_id::create("src", this);
      snk = claude_uvm_stream_snk_agent::type_id::create("snk", this);
      scb = skid_scoreboard::type_id::create("scb", this);
      src.cfg = src_cfg; src.vif = in_vif;
      snk.cfg = snk_cfg; snk.vif = out_vif;
    endfunction

    function void connect_phase(uvm_phase phase);
      src.mon.ap.connect(scb.in_imp);
      snk.mon.ap.connect(scb.out_imp);
      scb.in_vif   = in_vif;
      scb.out_vif  = out_vif;
      scb.cfg      = snk_cfg;
      scb.reg_mode = p_reg;
      scb.cap      = (p_reg != 0) ? 2 : 0;
    endfunction
  endclass

  // -------------------------------------------------------------------------
  // Tests
  // -------------------------------------------------------------------------
  class skid_base_test extends uvm_test;
    `uvm_component_utils(skid_base_test)

    skid_env env;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      env = skid_env::type_id::create("env", this);
    endfunction

    // n random beats on the source; returns when the sequence is done.
    task send(int unsigned n);
      claude_uvm_stream_rand_seq seq;
      seq     = claude_uvm_stream_rand_seq::type_id::create("seq");
      seq.n   = n;
      seq.cfg = env.src_cfg;
      seq.start(env.src.sqr);
    endtask

    task wait_clocks(int unsigned n);
      repeat (n) @(posedge env.in_vif.clk);
    endtask

    // Let the sink take everything still held.
    task drain();
      int unsigned guard;
      env.snk_cfg.snk_mode  = 0;
      env.snk_cfg.stall_pct = 0;
      guard = 0;
      while (env.scb.q.size() != 0 && guard < 1000) begin
        @(posedge env.in_vif.clk);
        guard++;
      end
      wait_clocks(5);
    endtask

    virtual task traffic();
    endtask

    task run_phase(uvm_phase phase);
      phase.raise_objection(this);
      wait (env.in_vif.rst_n === 1'b1);
      wait_clocks(2);
      traffic();
      drain();
      phase.drop_objection(this);
    endtask

    function void report_phase(uvm_phase phase);
      uvm_report_server srv;
      int unsigned      n_bad;
      srv   = uvm_report_server::get_server();
      n_bad = srv.get_severity_count(UVM_ERROR) + srv.get_severity_count(UVM_FATAL);
      if (n_bad == 0) $display("TEST PASSED: %s", get_type_name());
      else            $display("TEST FAILED: %s (%0d errors)", get_type_name(), n_bad);
    endfunction
  endclass

  // Random gaps and back-pressure; every coverage bin required.
  class skid_random_test extends skid_base_test;
    `uvm_component_utils(skid_random_test)

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task traffic();
      env.src_cfg.gap_pct   = 30;
      env.snk_cfg.stall_pct = 30;
      send(2000);
      env.src_cfg.gap_pct   = 70;
      env.snk_cfg.stall_pct = 10;
      send(500);
      env.src_cfg.gap_pct   = 5;
      env.snk_cfg.stall_pct = 70;
      send(500);
    endtask

    function void check_phase(uvm_phase phase);
      super.check_phase(phase);
      // Fill level 1 and 2 cannot occur with REG = 0 (no storage).
      if (env.p_reg != 0 && env.scb.cg_skid.cp_fill.get_inst_coverage() < 100.0) begin
        `uvm_error("COV", $sformatf("fill-level coverage %0.1f %%",
                                    env.scb.cg_skid.cp_fill.get_inst_coverage()))
      end
      if (env.scb.cg_skid.cp_in.get_inst_coverage() < 100.0 ||
          env.scb.cg_skid.cp_out.get_inst_coverage() < 100.0 ||
          env.scb.cg_last.get_inst_coverage() < 100.0) begin
        `uvm_error("COV", "handshake or tlast coverage below 100 %")
      end
    endfunction
  endclass

  // No gaps, sink always ready: one beat per clock, latency REG.
  class skid_full_rate_test extends skid_base_test;
    `uvm_component_utils(skid_full_rate_test)

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task traffic();
      env.src_cfg.gap_pct   = 0;
      env.snk_cfg.stall_pct = 0;
      wait_clocks(3);
      env.scb.rate_check(1'b1);
      send(500);
      wait_clocks(int'(env.p_reg) + 1);
      env.scb.rate_check(1'b0);
    endtask
  endclass

  // Heavy back-pressure, then fill to capacity and drain.
  class skid_backpressure_test extends skid_base_test;
    `uvm_component_utils(skid_backpressure_test)

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task traffic();
      env.src_cfg.gap_pct   = 0;
      env.snk_cfg.stall_pct = 85;
      send(800);
      for (int k = 0; k < 20; k++) begin
        env.snk_cfg.snk_mode = 2;   // stalled: the DUT fills up, then s_data_tready drops
        fork
          send(env.scb.cap + 1);
          wait_clocks(12);
        join_any
        env.snk_cfg.snk_mode = 0;
        env.snk_cfg.stall_pct = 0;
        wait fork;
        env.snk_cfg.stall_pct = 85;
      end
    endtask
  endclass

  // m_data_tready toggling every clock, continuous source.
  class skid_ready_toggle_test extends skid_base_test;
    `uvm_component_utils(skid_ready_toggle_test)

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task traffic();
      env.src_cfg.gap_pct  = 0;
      env.snk_cfg.snk_mode = 1;
      send(600);
      env.src_cfg.gap_pct  = 40;
      send(300);
    endtask
  endclass

  // Resets in mid-traffic, with the DUT empty, partly full and full.
  class skid_reset_test extends skid_base_test;
    `uvm_component_utils(skid_reset_test)

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task traffic();
      for (int k = 0; k < 6; k++) begin
        env.src_cfg.gap_pct   = 20;
        env.snk_cfg.stall_pct = 30;
        fork
          send(200);
          begin
            wait_clocks(40 + 7 * k);
            env.snk_cfg.snk_mode = (k % 2 == 0) ? 2 : 0;   // stalled: the DUT fills
            wait_clocks(k % 3);
            @(posedge env.in_vif.clk);
            env.ctl_vif.rst_req <= 1'b1;
            wait_clocks(3);
            env.ctl_vif.rst_req <= 1'b0;
            env.snk_cfg.snk_mode = 0;
          end
        join
      end
    endtask
  endclass

endpackage : skid_buffer_uvm_pkg
