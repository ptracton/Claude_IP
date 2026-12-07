// fifo_uvm_pkg.sv - UVM environment and tests for claude_fifo_sync (.agents/IP_SPEC_fifo.md).
// Bench top: tb_fifo_uvm.sv (DUT SV or VHDL).
//
//   fifo_item       one clock cycle of inputs: wr_en / wr_data, rd_en, clr, ecc_inj, a
//                   reset request, optional new thresholds
//   fifo_driver     applies one item per cycle at the falling edge
//   fifo_monitor    at every rising edge, before it acts: inputs and outputs (fifo_obs)
//   fifo_scoreboard reference model (the benches' model): every output checked every
//                   cycle (count, full, empty, almost_*, overflow / underflow, rd_data with
//                   the spec's latency, ECC pulses), then advanced by the edge; coverage of
//                   the fill level, pushes / pops when full / empty, the sticky flags and
//                   ECC events
//   tests           fifo_random_test (requires the level and full / empty access bins),
//                   fifo_full_rate_test (one pop per clock where the spec promises it),
//                   fifo_fill_drain_test, fifo_clr_reset_test, fifo_ecc_test
// Each test prints TEST PASSED / TEST FAILED.

package fifo_uvm_pkg;

  import uvm_pkg::*;
  `include "uvm_macros.svh"

  localparam int unsigned MAX_W = 64;

  // ---------------------------------------------------------------------------
  // Items
  // ---------------------------------------------------------------------------
  class fifo_item extends uvm_sequence_item;
    `uvm_object_utils(fifo_item)
    bit               wr, rd, clr, rst;
    logic [MAX_W-1:0] data;
    logic [1:0]       inj;
    bit               set_thr;
    int unsigned      af, ae;
    function new(string name = "fifo_item");
      super.new(name);
    endfunction
  endclass

  class fifo_obs extends uvm_object;
    `uvm_object_utils(fifo_obs)
    bit               rst_n, clr, wr_en, rd_en, full, empty, afull, aempty, ovf, unf, corr, unc;
    logic [MAX_W-1:0] wr_data, rd_data;
    logic [1:0]       inj;
    int unsigned      count, af, ae;
    bit               xs;           // an output was X / Z
    function new(string name = "fifo_obs");
      super.new(name);
    endfunction
  endclass

  typedef enum int { SQ_RANDOM, SQ_FULL_RATE, SQ_FILL_DRAIN, SQ_CLR_RESET, SQ_ECC } sq_e;

  class fifo_seq extends uvm_sequence #(fifo_item);
    `uvm_object_utils(fifo_seq)
    sq_e         kind = SQ_RANDOM;
    int unsigned w, depth, ecc_en;
    int unsigned cycles = 3000;

    function new(string name = "fifo_seq");
      super.new(name);
    endfunction

    function logic [MAX_W-1:0] rword();
      logic [MAX_W-1:0] d;
      d = {$urandom, $urandom};
      return d & ((w >= MAX_W) ? '1 : ((64'd1 << w) - 1));
    endfunction

    task op(bit wr, bit rd, bit c = 0, bit r = 0, logic [1:0] inj = 2'b00);
      fifo_item it = fifo_item::type_id::create("it");
      start_item(it);
      it.wr   = wr;
      it.rd   = rd;
      it.clr  = c;
      it.rst  = r;
      it.data = rword();
      it.inj  = inj;
      it.set_thr = 0;
      if ($urandom_range(400) == 0) begin
        it.set_thr = 1;
        it.af = $urandom_range(depth);
        it.ae = $urandom_range(depth);
      end
      finish_item(it);
    endtask

    task idle(int n);
      repeat (n) op(0, 0);
    endtask

    task body();
      logic [1:0] inj;
      case (kind)
        SQ_FULL_RATE: begin
          repeat (depth - 1) op(1, 0);
          idle(6);
          repeat (300) op(1, 1);
          idle(4);
          repeat (depth + 8) op(0, 1);
        end
        SQ_FILL_DRAIN: begin
          repeat (3) begin
            repeat (depth + 3) op(1, 0);
            idle(4);
            repeat (depth + 8) op(0, 1);
            idle(4);
          end
        end
        SQ_CLR_RESET: begin
          repeat (4) begin
            repeat (depth) op($urandom_range(9) < 8, $urandom_range(9) < 2);
            op(1, 1, 1);                       // clr (write / read ignored)
            idle(3);
            repeat (depth) op($urandom_range(9) < 8, $urandom_range(9) < 3);
            repeat (3) op(0, 0, 0, 1);         // reset
            idle(3);
          end
        end
        default: begin   // SQ_RANDOM, SQ_ECC
          for (int i = 0; i < cycles; i++) begin
            inj = 2'b00;
            if (ecc_en != 0 && (kind == SQ_ECC ? $urandom_range(6) == 0 : $urandom_range(80) == 0))
              inj = $urandom_range(1) ? 2'b01 : 2'b10;
            case ((i / 500) % 3)
              0: op($urandom_range(99) < 50, $urandom_range(99) < 50, 0, 0, inj);
              1: op($urandom_range(99) < 80, $urandom_range(99) < 30, 0, 0, inj);
              default: op($urandom_range(99) < 30, $urandom_range(99) < 80, 0, 0, inj);
            endcase
          end
          repeat (depth + 8) op(0, 1);
        end
      endcase
      idle(6);
    endtask
  endclass

  // ---------------------------------------------------------------------------
  // Driver, monitor
  // ---------------------------------------------------------------------------
  class fifo_driver extends uvm_driver #(fifo_item);
    `uvm_component_utils(fifo_driver)
    virtual fifo_uvm_if vif;
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
    function void build_phase(uvm_phase phase);
      if (!uvm_config_db #(virtual fifo_uvm_if)::get(this, "", "vif", vif))
        `uvm_fatal("NOVIF", "no fifo_uvm_if")
    endfunction
    task run_phase(uvm_phase phase);
      forever begin
        seq_item_port.get_next_item(req);
        @(negedge vif.clk);
        vif.wr_en   <= req.wr;
        vif.rd_en   <= req.rd;
        vif.clr     <= req.clr;
        vif.rst_req <= req.rst;
        vif.wr_data <= req.data;
        vif.ecc_inj <= req.inj;
        if (req.set_thr) begin
          vif.af_thresh <= req.af;
          vif.ae_thresh <= req.ae;
        end
        seq_item_port.item_done();
      end
    endtask
  endclass

  class fifo_monitor extends uvm_monitor;
    `uvm_component_utils(fifo_monitor)
    virtual fifo_uvm_if           vif;
    uvm_analysis_port #(fifo_obs) ap;
    function new(string name, uvm_component parent);
      super.new(name, parent);
      ap = new("ap", this);
    endfunction
    function void build_phase(uvm_phase phase);
      if (!uvm_config_db #(virtual fifo_uvm_if)::get(this, "", "vif", vif))
        `uvm_fatal("NOVIF", "no fifo_uvm_if")
    endfunction
    task run_phase(uvm_phase phase);
      forever begin
        fifo_obs o;
        @(posedge vif.clk);
        o = fifo_obs::type_id::create("o");
        o.rst_n   = vif.rst_n;
        o.clr     = vif.clr;
        o.wr_en   = vif.wr_en;
        o.rd_en   = vif.rd_en;
        o.wr_data = vif.wr_data;
        o.inj     = vif.ecc_inj;
        o.af      = vif.af_thresh;
        o.ae      = vif.ae_thresh;
        o.full    = vif.full;
        o.empty   = vif.empty;
        o.afull   = vif.almost_full;
        o.aempty  = vif.almost_empty;
        o.ovf     = vif.overflow;
        o.unf     = vif.underflow;
        o.corr    = vif.ecc_corr;
        o.unc     = vif.ecc_uncorr;
        o.rd_data = vif.rd_data;
        o.count   = vif.count;
        o.xs      = $isunknown({vif.full, vif.empty, vif.count, vif.rd_data, vif.overflow,
                                vif.underflow, vif.almost_full, vif.almost_empty,
                                vif.ecc_corr, vif.ecc_uncorr});
        ap.write(o);
      end
    endtask
  endclass

  // ---------------------------------------------------------------------------
  // Scoreboard: reference model + coverage
  // ---------------------------------------------------------------------------
  class fifo_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(fifo_scoreboard)
    uvm_analysis_imp #(fifo_obs, fifo_scoreboard) imp;
    int unsigned w, depth, fwft, mem_style, ecc_en, rl;
    bit          pref;
    logic [MAX_W-1:0] q_data[$];
    int unsigned      q_ecc[$];
    bit               m_ovf, m_unf, m_afull, m_aempty, in_reset = 1;
    logic [1:0]       m_arm;
    logic [MAX_W-1:0] dl_data[4];
    int unsigned      dl_ecc[4];
    bit               dl_v[4];
    logic [MAX_W-1:0] m_rd;
    int unsigned      m_pulse, e_wait;
    int unsigned      n_cycles, n_bad, n_push, n_pop;
    // coverage samples
    int unsigned cv_level;      // 0 empty, 1 partial, 2 full
    int unsigned cv_access;     // 0 none, 1 push, 2 pop, 3 both
    bit          cv_ovf_ev, cv_unf_ev, cv_corr, cv_unc;

    covergroup cg;
      option.per_instance = 1;  // VCS: get_inst_coverage() is 0 without it
      cp_level  : coverpoint cv_level { bins empty = {0}; bins partial = {1}; bins full = {2}; }
      cp_access : coverpoint cv_access { bins none = {0}; bins push = {1}; bins pop = {2};
                                         bins both = {3}; }
      x_level_access : cross cp_level, cp_access;
      cp_ovf    : coverpoint cv_ovf_ev { bins hit = {1}; }
      cp_unf    : coverpoint cv_unf_ev { bins hit = {1}; }
    endgroup

    function new(string name, uvm_component parent);
      super.new(name, parent);
      imp = new("imp", this);
      cg = new();
    endfunction

    function void build_phase(uvm_phase phase);
      void'(uvm_config_db #(int unsigned)::get(this, "", "W", w));
      void'(uvm_config_db #(int unsigned)::get(this, "", "DEPTH", depth));
      void'(uvm_config_db #(int unsigned)::get(this, "", "FWFT", fwft));
      void'(uvm_config_db #(int unsigned)::get(this, "", "MEM_STYLE", mem_style));
      void'(uvm_config_db #(int unsigned)::get(this, "", "ECC_EN", ecc_en));
      rl   = 1 + ecc_en;
      pref = (fwft != 0) && !((mem_style == 0) && (ecc_en == 0));
      model_reset();
    endfunction

    function void model_reset();
      q_data.delete();
      q_ecc.delete();
      m_ovf = 0; m_unf = 0; m_arm = 2'b00; m_rd = '0; m_pulse = 0; e_wait = 0;
      for (int i = 0; i < 4; i++) dl_v[i] = 0;
    endfunction

    function void bad(string what);
      n_bad++;
      if (n_bad <= 10) `uvm_error("SCB", what)
    endfunction

    function logic [MAX_W-1:0] wmask();
      return (w >= MAX_W) ? '1 : ((64'd1 << w) - 1);
    endfunction

    function void check_outputs(fifo_obs o);
      int unsigned sz = q_data.size();
      if (o.xs) bad("X / Z on an output");
      if (o.count != sz) bad($sformatf("count %0d, model %0d", o.count, sz));
      if (o.full != (sz == depth)) bad("full");
      if (o.afull != m_afull) bad("almost_full");
      if (o.aempty != m_aempty) bad("almost_empty");
      if (o.ovf != m_ovf) bad("overflow");
      if (o.unf != m_unf) bad("underflow");
      if (fwft == 0) begin
        if (o.empty != (sz == 0)) bad("empty");
        if (o.rd_data !== m_rd) bad($sformatf("rd_data %h, model %h", o.rd_data, m_rd));
      end else begin
        if (!o.empty) begin
          if (sz == 0) bad("not empty, model holds nothing");
          else if (o.rd_data !== q_data[0]) bad($sformatf("head %h, model %h", o.rd_data, q_data[0]));
        end else if (o.rd_data !== '0) begin
          bad("rd_data not 0 while empty");
        end
        if (o.empty && sz > 0) begin
          e_wait++;
          if (e_wait > (pref ? 2 + rl : 1)) bad("entry not visible in time");
        end else begin
          e_wait = 0;
        end
      end
      if (o.corr != (m_pulse == 1)) bad("ecc_corr");
      if (o.unc != (m_pulse == 2)) bad("ecc_uncorr");
    endfunction

    function void model_edge(fifo_obs o);
      bit               wr_acc, rd_acc;
      logic [MAX_W-1:0] wd;
      int unsigned      cls;
      m_pulse = 0;
      cv_ovf_ev = 0;
      cv_unf_ev = 0;
      if (o.clr) begin
        model_reset();
      end else begin
        wr_acc = o.wr_en && (q_data.size() != depth);
        rd_acc = o.rd_en && !o.empty;
        if (rd_acc && q_data.size() == 0) begin
          bad("pop accepted while the model holds nothing");
          rd_acc = 0;
        end
        if (o.wr_en && o.full) begin m_ovf = 1; cv_ovf_ev = 1; end
        if (o.rd_en && o.empty) begin m_unf = 1; cv_unf_ev = 1; end
        cv_level  = (q_data.size() == 0) ? 0 : (q_data.size() == depth) ? 2 : 1;
        cv_access = (o.wr_en ? 1 : 0) + (o.rd_en ? 2 : 0);
        cg.sample();
        if (rd_acc) begin
          n_pop++;
          if (fwft == 0) begin
            dl_data[rl - 1] = q_data[0];
            dl_ecc[rl - 1]  = q_ecc[0];
            dl_v[rl - 1]    = 1;
          end else if (ecc_en != 0) begin
            m_pulse = q_ecc[0];
          end
          void'(q_data.pop_front());
          void'(q_ecc.pop_front());
        end
        if (fwft == 0) begin
          if (dl_v[0]) begin
            m_rd = dl_data[0];
            if (ecc_en != 0) m_pulse = dl_ecc[0];
          end
          for (int i = 0; i < 3; i++) begin
            dl_data[i] = dl_data[i + 1];
            dl_ecc[i]  = dl_ecc[i + 1];
            dl_v[i]    = dl_v[i + 1];
          end
          dl_v[3] = 0;
        end
        if (wr_acc) begin
          n_push++;
          wd  = o.wr_data & wmask();
          cls = 0;
          if (ecc_en != 0) begin
            if (m_arm[1]) begin
              cls = 2;
              wd  = wd ^ ((w >= 2) ? 3 : 1);
            end else if (m_arm[0]) begin
              cls = 1;
            end
            m_arm = 2'b00;
          end
          q_data.push_back(wd);
          q_ecc.push_back(cls);
        end
        if (ecc_en != 0) m_arm = m_arm | o.inj;
      end
      m_afull  = (q_data.size() >= o.af);
      m_aempty = (q_data.size() <= o.ae);
    endfunction

    function void write(fifo_obs o);
      n_cycles++;
      if (!o.rst_n) begin
        model_reset();
        m_afull  = (o.af == 0);
        m_aempty = 1;
        in_reset = 1;
        return;
      end
      if (!in_reset) check_outputs(o);
      in_reset = 0;
      model_edge(o);
    endfunction
  endclass

  // ---------------------------------------------------------------------------
  // Environment, tests
  // ---------------------------------------------------------------------------
  class fifo_env extends uvm_env;
    `uvm_component_utils(fifo_env)
    uvm_sequencer #(fifo_item) sqr;
    fifo_driver                drv;
    fifo_monitor               mon;
    fifo_scoreboard            scb;
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
    function void build_phase(uvm_phase phase);
      sqr = uvm_sequencer #(fifo_item)::type_id::create("sqr", this);
      drv = fifo_driver::type_id::create("drv", this);
      mon = fifo_monitor::type_id::create("mon", this);
      scb = fifo_scoreboard::type_id::create("scb", this);
    endfunction
    function void connect_phase(uvm_phase phase);
      drv.seq_item_port.connect(sqr.seq_item_export);
      mon.ap.connect(scb.imp);
    endfunction
  endclass

  class fifo_base_test extends uvm_test;
    `uvm_component_utils(fifo_base_test)
    fifo_env     env;
    sq_e         kind = SQ_RANDOM;
    bit          need_cov = 0;
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
    function void build_phase(uvm_phase phase);
      env = fifo_env::type_id::create("env", this);
    endfunction
    task run_phase(uvm_phase phase);
      fifo_seq s = fifo_seq::type_id::create("s");
      phase.raise_objection(this);
      repeat (10) @(posedge env.drv.vif.clk);    // power-on reset
      s.kind   = kind;
      s.w      = env.scb.w;
      s.depth  = env.scb.depth;
      s.ecc_en = env.scb.ecc_en;
      s.start(env.sqr);
      phase.drop_objection(this);
    endtask
    virtual function int unsigned extra_errors();
      return 0;
    endfunction
    function void report_phase(uvm_phase phase);
      uvm_report_server rs = uvm_report_server::get_server();
      int unsigned n_err = rs.get_severity_count(UVM_ERROR) + rs.get_severity_count(UVM_FATAL);
      real cov = env.scb.cg.get_inst_coverage();
      n_err += extra_errors();
      if (env.scb.n_push == 0 || env.scb.n_pop == 0) n_err++;
      if (need_cov && cov < 100.0) begin
        $display("coverage %0.1f %% < 100 %%", cov);
        n_err++;
      end
      $display("[fifo] %s: %0d cycles, %0d pushes, %0d pops, %0d mismatches, coverage %0.1f %%",
               get_type_name(), env.scb.n_cycles, env.scb.n_push, env.scb.n_pop, env.scb.n_bad, cov);
      if (n_err == 0) $display("TEST PASSED: %s", get_type_name());
      else            $display("TEST FAILED: %s (%0d errors)", get_type_name(), n_err);
    endfunction
  endclass

  class fifo_random_test extends fifo_base_test;
    `uvm_component_utils(fifo_random_test)
    function new(string name, uvm_component parent);
      super.new(name, parent);
      kind = SQ_RANDOM;
      need_cov = 1;
    endfunction
  endclass

  class fifo_full_rate_test extends fifo_base_test;
    `uvm_component_utils(fifo_full_rate_test)
    function new(string name, uvm_component parent);
      super.new(name, parent);
      kind = SQ_FULL_RATE;
    endfunction
    // One pop per clock in steady state where the spec promises it (prefetch: DEPTH >=
    // RL + 3, otherwise DEPTH >= 2): at least 290 of the 300 push + pop cycles pop.
    function int unsigned extra_errors();
      bit ok = env.scb.pref ? (env.scb.depth >= env.scb.rl + 3) : (env.scb.depth >= 2);
      if (ok && env.scb.n_pop < env.scb.depth - 1 + 290) begin
        $display("full rate: only %0d pops", env.scb.n_pop);
        return 1;
      end
      return 0;
    endfunction
  endclass

  class fifo_fill_drain_test extends fifo_base_test;
    `uvm_component_utils(fifo_fill_drain_test)
    function new(string name, uvm_component parent);
      super.new(name, parent);
      kind = SQ_FILL_DRAIN;
    endfunction
  endclass

  class fifo_clr_reset_test extends fifo_base_test;
    `uvm_component_utils(fifo_clr_reset_test)
    function new(string name, uvm_component parent);
      super.new(name, parent);
      kind = SQ_CLR_RESET;
    endfunction
  endclass

  class fifo_ecc_test extends fifo_base_test;
    `uvm_component_utils(fifo_ecc_test)
    function new(string name, uvm_component parent);
      super.new(name, parent);
      kind = SQ_ECC;
    endfunction
  endclass

endpackage : fifo_uvm_pkg
