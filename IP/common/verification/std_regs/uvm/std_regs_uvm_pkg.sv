// std_regs_uvm_pkg.sv - UVM environment and tests for claude_std_regs
// (.agents/IP_SPEC_sideband.md v1.1, standard register block). Bench top: tb_std_regs_uvm.sv
// (DUT: the verification wrapper claude_std_regs_syn, SV or VHDL).
//
//   std_item        one clock cycle of inputs: a write (address, data, strobes), rd_addr,
//                   every side-band input, a reset request
//   std_driver      applies one item per cycle at the falling edge
//   std_monitor     at every rising edge, before it acts: inputs and outputs (std_obs)
//   std_scoreboard  reference model (the benches' model): every output checked every cycle
//                   (rd_val for the current rd_addr, wr_bad, rd_bad, freeze_o, err_en_o,
//                   freeze_action_o, soft_rst_o, halt_req_o, abort_o, irq_o, evt_en_o, DMA
//                   outputs, no X / Z), then advanced by the edge; coverage of every block
//                   offset written and read, and feature counters (set wins, IRQ_OVF, IRQ_SET,
//                   soft reset, soft reset in test mode, partial strobes, access errors,
//                   addresses outside the block, EVT_MISS, ABORT, FRAME_ERR, DMA ack errors)
//   tests           std_random_test (100 % of the offset bins, every enabled feature),
//                   std_irq_test, std_soft_test, std_decode_test, std_reset_test
// Each test prints TEST PASSED / TEST FAILED.

package std_regs_uvm_pkg;

  import uvm_pkg::*;
  `include "uvm_macros.svh"

  localparam logic [31:0] STD_ID  = 32'h00FE_1234;   // claude_std_regs_syn test patterns
  localparam logic [31:0] STD_VER = 32'h0001_0203;
  localparam logic [31:0] STD_PAR = 32'h4321_0100;

  // ---------------------------------------------------------------------------
  // Items
  // ---------------------------------------------------------------------------
  class std_item extends uvm_sequence_item;
    `uvm_object_utils(std_item)
    bit          wr, rst, tm, rerr, frz, busy, halted, fe, txe, rxe;
    logic [9:0]  waddr, raddr;
    logic [31:0] wdata, lvl, evt, miss;
    logic [3:0]  strb;
    logic [15:0] dlev;
    function new(string name = "std_item");
      super.new(name);
    endfunction
  endclass

  class std_obs extends uvm_object;
    `uvm_object_utils(std_obs)
    bit          rst_n, tm, wr_en, rerr, frz, busy, halted, fe, txe, rxe;
    logic [9:0]  wr_addr, rd_addr;
    logic [31:0] wr_data, lvl, evt, miss;
    logic [3:0]  wr_strb;
    logic [15:0] dlev;
    // outputs
    logic [31:0] rd_val, evt_en;
    bit          wr_bad, rd_bad, freeze, err_en, sft, halt, abort, irq;
    logic [1:0]  act;
    logic [27:0] dma;               // {rx_wm, tx_wm, burst, rx_en, tx_en}
    bit          xs;
    function new(string name = "std_obs");
      super.new(name);
    endfunction
  endclass

  typedef enum int { SQ_RANDOM, SQ_IRQ, SQ_SOFT, SQ_DECODE, SQ_RESET } sq_e;

  class std_seq extends uvm_sequence #(std_item);
    `uvm_object_utils(std_seq)
    sq_e         kind   = SQ_RANDOM;
    int unsigned cycles = 4000;
    logic [31:0] lvl_q  = '0;

    function new(string name = "std_seq");
      super.new(name);
    endfunction

    function logic [9:0] baddr(int pct_in);
      if ($urandom_range(99) < pct_in) return {6'h3F, 4'($urandom_range(15))};
      return 10'($urandom);
    endfunction

    task cyc(int pw, int pct_in, int ev_pct, int soft_pct, bit r = 0);
      std_item it = std_item::type_id::create("it");
      logic [31:0] y;
      start_item(it);
      it.wr    = ($urandom_range(99) < pw);
      it.waddr = baddr(pct_in);
      if (kind == SQ_IRQ && $urandom_range(1)) it.waddr = {6'h3F, 4'($urandom_range(4, 7))};
      y = $urandom;
      case ($urandom_range(3))
        0: it.wdata = y;
        1: it.wdata = '1;
        2: it.wdata = 32'd1 << y[4:0];
        default: it.wdata = y & 32'h0000_0109;
      endcase
      if ($urandom_range(99) < soft_pct) begin
        it.waddr = 10'h3F3;
        it.wdata = 32'h0000_0109 | ($urandom & 32'h0000_0606);
        it.wr    = 1;
      end
      it.strb   = $urandom_range(1) ? 4'hF : 4'($urandom);
      it.raddr  = baddr(pct_in);
      if ($urandom_range(3) == 0) lvl_q = $urandom;
      it.lvl    = lvl_q;
      it.evt    = ($urandom_range(99) < ev_pct) ? ($urandom & $urandom) : '0;
      it.miss   = ($urandom_range(99) < ev_pct) ? ($urandom & $urandom) : '0;
      it.rerr   = ($urandom_range(15) == 0);
      it.fe     = ($urandom_range(15) == 0);
      it.txe    = ($urandom_range(15) == 0);
      it.rxe    = ($urandom_range(15) == 0);
      it.busy   = ($urandom_range(15) == 0);
      it.halted = $urandom_range(1);
      it.frz    = $urandom_range(1);
      it.tm     = (kind == SQ_SOFT) ? ($urandom_range(5) == 0) : ($urandom_range(63) == 0);
      it.dlev   = 16'($urandom);
      it.rst    = r;
      finish_item(it);
    endtask

    task body();
      case (kind)
        SQ_IRQ:    for (int i = 0; i < cycles; i++) cyc(60, 95, 40, 0);
        SQ_SOFT:   for (int i = 0; i < cycles; i++) cyc(50, 90, 30, 6);
        SQ_DECODE: for (int i = 0; i < cycles; i++) cyc(70, 40, 10, 0);
        SQ_RESET: begin
          repeat (6) begin
            for (int i = 0; i < 300; i++) cyc(50, 90, 20, 1);
            repeat (3) cyc(50, 90, 20, 0, 1);
          end
        end
        default:   for (int i = 0; i < cycles; i++) cyc(50, 90, 20, 1);
      endcase
      repeat (4) cyc(0, 90, 0, 0);
    endtask
  endclass

  // ---------------------------------------------------------------------------
  // Driver, monitor
  // ---------------------------------------------------------------------------
  class std_driver extends uvm_driver #(std_item);
    `uvm_component_utils(std_driver)
    virtual std_regs_uvm_if vif;
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
    function void build_phase(uvm_phase phase);
      if (!uvm_config_db #(virtual std_regs_uvm_if)::get(this, "", "vif", vif))
        `uvm_fatal("NOVIF", "no std_regs_uvm_if")
    endfunction
    task run_phase(uvm_phase phase);
      forever begin
        seq_item_port.get_next_item(req);
        @(negedge vif.clk);
        vif.rst_req          <= req.rst;
        vif.test_mode_i      <= req.tm;
        vif.wr_en            <= req.wr;
        vif.wr_addr          <= req.waddr;
        vif.wr_data          <= req.wdata;
        vif.wr_strb          <= req.strb;
        vif.rd_addr          <= req.raddr;
        vif.reg_err_i        <= req.rerr;
        vif.dbg_freeze_i     <= req.frz;
        vif.soft_busy_i      <= req.busy;
        vif.halted_i         <= req.halted;
        vif.frame_err_i      <= req.fe;
        vif.irq_level_i      <= req.lvl;
        vif.irq_event_i      <= req.evt;
        vif.evt_miss_i       <= req.miss;
        vif.dma_tx_ack_err_i <= req.txe;
        vif.dma_rx_ack_err_i <= req.rxe;
        vif.dma_level_i      <= req.dlev;
        seq_item_port.item_done();
      end
    endtask
  endclass

  class std_monitor extends uvm_monitor;
    `uvm_component_utils(std_monitor)
    virtual std_regs_uvm_if      vif;
    uvm_analysis_port #(std_obs) ap;
    function new(string name, uvm_component parent);
      super.new(name, parent);
      ap = new("ap", this);
    endfunction
    function void build_phase(uvm_phase phase);
      if (!uvm_config_db #(virtual std_regs_uvm_if)::get(this, "", "vif", vif))
        `uvm_fatal("NOVIF", "no std_regs_uvm_if")
    endfunction
    task run_phase(uvm_phase phase);
      forever begin
        std_obs o;
        @(posedge vif.clk);
        o = std_obs::type_id::create("o");
        o.rst_n   = vif.rst_n;
        o.tm      = vif.test_mode_i;
        o.wr_en   = vif.wr_en;
        o.wr_addr = vif.wr_addr;
        o.wr_data = vif.wr_data;
        o.wr_strb = vif.wr_strb;
        o.rd_addr = vif.rd_addr;
        o.rerr    = vif.reg_err_i;
        o.frz     = vif.dbg_freeze_i;
        o.busy    = vif.soft_busy_i;
        o.halted  = vif.halted_i;
        o.fe      = vif.frame_err_i;
        o.lvl     = vif.irq_level_i;
        o.evt     = vif.irq_event_i;
        o.miss    = vif.evt_miss_i;
        o.txe     = vif.dma_tx_ack_err_i;
        o.rxe     = vif.dma_rx_ack_err_i;
        o.dlev    = vif.dma_level_i;
        o.rd_val  = vif.rd_val;
        o.evt_en  = vif.evt_en_o;
        o.wr_bad  = vif.wr_bad;
        o.rd_bad  = vif.rd_bad;
        o.freeze  = vif.freeze_o;
        o.err_en  = vif.err_en_o;
        o.sft     = vif.soft_rst_o;
        o.halt    = vif.halt_req_o;
        o.abort   = vif.abort_o;
        o.irq     = vif.irq_o;
        o.act     = vif.freeze_action_o;
        o.dma     = {vif.dma_rx_wm_o, vif.dma_tx_wm_o, vif.dma_burst_o, vif.dma_rx_en_o,
                     vif.dma_tx_en_o};
        o.xs      = $isunknown({vif.rd_val, vif.evt_en_o, vif.wr_bad, vif.rd_bad, vif.freeze_o,
                                vif.err_en_o, vif.soft_rst_o, vif.halt_req_o, vif.abort_o,
                                vif.irq_o, vif.freeze_action_o, vif.dma_rx_wm_o,
                                vif.dma_tx_wm_o, vif.dma_burst_o, vif.dma_rx_en_o,
                                vif.dma_tx_en_o});
        ap.write(o);
      end
    endtask
  endclass

  // ---------------------------------------------------------------------------
  // Scoreboard
  // ---------------------------------------------------------------------------
  class std_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(std_scoreboard)
    uvm_analysis_imp #(std_obs, std_scoreboard) imp;
    int unsigned irq_n, has_dma, has_fa, has_halt, has_fe, evt_n;
    logic [31:0] imask, sticky, level, emask, mmask;
    bit          m_frz_en, m_err_en, m_halt, m_soft_q, m_abort_q, m_irq_q, m_fe, m_re;
    logic [1:0]  m_act;
    logic [31:0] m_ien, m_stk, m_ovf, m_een, m_miss;
    logic [27:0] m_dctl;
    logic [1:0]  m_ack;
    bit          in_reset = 1;
    int unsigned n_cycles, n_bad, n_wr;
    int unsigned n_wr_bad, n_rd_bad, n_partial, n_setwins, n_ovf, n_swset, n_soft, n_soft_tm;
    int unsigned n_outside, n_miss, n_abort, n_fe, n_ack, n_irq_rise;
    int unsigned cv_off;
    bit          cv_wr;

    covergroup cg;
      option.per_instance = 1;
      cp_off : coverpoint cv_off { bins off[] = {[0:15]}; }
      cp_dir : coverpoint cv_wr { bins rd = {0}; bins wr = {1}; }
      x_off_dir : cross cp_off, cp_dir;
    endgroup

    function new(string name, uvm_component parent);
      super.new(name, parent);
      imp = new("imp", this);
      cg = new();
    endfunction

    function void build_phase(uvm_phase phase);
      int unsigned st, ms;
      void'(uvm_config_db #(int unsigned)::get(this, "", "IRQ_N", irq_n));
      void'(uvm_config_db #(int unsigned)::get(this, "", "STICKY", st));
      void'(uvm_config_db #(int unsigned)::get(this, "", "HAS_DMA", has_dma));
      void'(uvm_config_db #(int unsigned)::get(this, "", "HAS_FREEZE_ACT", has_fa));
      void'(uvm_config_db #(int unsigned)::get(this, "", "HAS_HALT", has_halt));
      void'(uvm_config_db #(int unsigned)::get(this, "", "HAS_FRAME_ERR", has_fe));
      void'(uvm_config_db #(int unsigned)::get(this, "", "EVT_N", evt_n));
      void'(uvm_config_db #(int unsigned)::get(this, "", "MISS", ms));
      imask  = (irq_n >= 32) ? '1 : ((32'd1 << irq_n) - 1);
      sticky = st & imask;
      level  = ~sticky & imask;
      emask  = (evt_n >= 32) ? '1 : ((32'd1 << evt_n) - 1);
      mmask  = ms;
      model_reset();
    endfunction

    function void model_reset();
      m_frz_en = 1; m_err_en = 1; m_act = 2'b00; m_halt = 0; m_soft_q = 0; m_abort_q = 0;
      m_irq_q = 0; m_ien = '0; m_stk = '0; m_ovf = '0; m_een = '0; m_miss = '0;
      m_dctl = '0; m_ack = 2'b00; m_fe = 0; m_re = 0;
    endfunction

    function void bad(string what);
      n_bad++;
      if (n_bad <= 10) `uvm_error("SCB", what)
    endfunction

    function logic [31:0] std_stat(std_obs o);
      return (m_stk & sticky) | (o.lvl & level);
    endfunction

    function logic [31:0] exp_rd(std_obs o);
      logic [31:0] v = '0;
      if (o.rd_addr[9:4] == 6'h3F) begin
        case (o.rd_addr[3:0])
          4'h0: v = STD_ID;
          4'h1: v = STD_VER;
          4'h2: v = STD_PAR;
          4'h3: v = 32'(m_frz_en) | (32'(m_act) << 1) | (32'(m_err_en) << 3) | (32'(m_halt) << 9);
          4'h4: v = std_stat(o);
          4'h5: v = m_ien;
          4'h7: v = m_ovf;
          4'h8: v = m_een;
          4'h9: v = m_miss;
          4'hA: v = (has_dma != 0) ? {4'd0, m_dctl} : '0;
          4'hB: v = (has_dma != 0) ? {o.dlev, 14'd0, m_ack} : '0;
          4'hD: v = (32'(m_re) << 3) | (32'(m_fe) << 2) | (32'((m_soft_q & ~o.tm) | o.busy) << 1) |
                    32'((has_halt != 0) & o.halted);
          default: v = '0;
        endcase
      end
      return v;
    endfunction

    function bit wbad(logic [9:0] a);
      return (a[9:4] == 6'h3F) && (a[3:0] <= 4'h2);
    endfunction

    function void check_outputs(std_obs o);
      logic [31:0] e = exp_rd(o);
      if (o.xs) bad("X / Z on an output");
      if (o.rd_val !== e) bad($sformatf("rd_val @%h = %h, model %h", o.rd_addr, o.rd_val, e));
      if (o.wr_bad != wbad(o.wr_addr)) bad("wr_bad");
      if (o.rd_bad != (o.rd_addr == 10'h3F6)) bad("rd_bad");
      if (o.freeze != (o.frz & m_frz_en)) bad("freeze_o");
      if (o.err_en != m_err_en) bad("err_en_o");
      if (o.act !== m_act) bad("freeze_action_o");
      if (o.sft != (m_soft_q & ~o.tm)) bad("soft_rst_o");
      if (o.halt != m_halt) bad("halt_req_o");
      if (o.abort != (m_abort_q & ~o.tm)) bad("abort_o");
      if (o.irq != m_irq_q) bad("irq_o");
      if (o.evt_en !== m_een) bad("evt_en_o");
      if (o.dma !== ((has_dma != 0) ? m_dctl : 28'd0)) bad("DMA outputs");
    endfunction

    function void model_edge(std_obs o);
      bit          sft = m_soft_q & ~o.tm;
      bit          wsel = (o.wr_addr[9:4] == 6'h3F);
      logic [3:0]  off = o.wr_addr[3:0];
      bit          we = o.wr_en && wsel && !wbad(o.wr_addr);
      logic [31:0] wm = {{8{o.wr_strb[3]}}, {8{o.wr_strb[2]}}, {8{o.wr_strb[1]}}, {8{o.wr_strb[0]}}};
      logic [31:0] w1 = o.wr_data & wm;
      logic [31:0] st = std_stat(o);
      logic [31:0] hw = o.evt & sticky;
      logic [31:0] swset = (we && off == 4'h6) ? (w1 & sticky) : '0;
      logic [31:0] w1c   = (we && off == 4'h4) ? (w1 & sticky) : '0;
      logic [31:0] ow1c  = (we && off == 4'h7) ? (w1 & sticky) : '0;
      logic [31:0] mset  = o.miss & mmask;
      logic [31:0] mclr  = (we && off == 4'h9) ? (w1 & mmask) : '0;
      logic [1:0]  aclr  = (we && off == 4'hB) ? w1[1:0] : 2'b00;
      bit          fe_set = (has_fe != 0) && o.fe;

      if (o.wr_en) begin
        n_wr++;
        if (wbad(o.wr_addr)) n_wr_bad++;
        if (!wsel) n_outside++;
        if (we && o.wr_strb != 4'hF && o.wr_strb != 4'h0) n_partial++;
        if (wsel) begin cv_off = off; cv_wr = 1; cg.sample(); end
      end
      if (o.rd_addr[9:4] == 6'h3F) begin cv_off = o.rd_addr[3:0]; cv_wr = 0; cg.sample(); end
      if (o.rd_addr == 10'h3F6) n_rd_bad++;

      if (((st & m_ien) != '0) && !m_irq_q) n_irq_rise++;
      m_irq_q = ((st & m_ien) != '0);
      if (sft) begin
        n_soft++;
        m_stk = '0; m_ovf = '0; m_miss = '0; m_ack = 2'b00; m_fe = 0; m_re = 0;
      end else begin
        if ((hw & w1c) != '0) n_setwins++;
        if ((hw & m_stk) != '0) n_ovf++;
        if (swset != '0) n_swset++;
        if (mset != '0) n_miss++;
        if (fe_set) n_fe++;
        if (has_dma != 0 && (o.txe || o.rxe)) n_ack++;
        m_ovf  = (m_ovf & ~ow1c) | (hw & m_stk);
        m_stk  = (m_stk & ~w1c) | hw | swset;
        m_miss = (m_miss & ~mclr) | mset;
        if (has_dma != 0) m_ack = (m_ack & ~aclr) | {o.rxe, o.txe};
        m_fe   = fe_set | (m_fe & ~(we && off == 4'hD && w1[2]));
        m_re   = o.rerr | (m_re & ~(we && off == 4'hD && w1[3]));
      end
      if (we && off == 4'h5) m_ien = ((m_ien & ~wm) | w1) & imask;
      if (we && off == 4'h3) begin
        if (o.wr_strb[0]) begin
          m_frz_en = o.wr_data[0];
          if (has_fa != 0) m_act = o.wr_data[2:1];
          m_err_en = o.wr_data[3];
        end
        if (o.wr_strb[1] && has_halt != 0) m_halt = o.wr_data[9];
      end
      m_soft_q  = we && off == 4'h3 && w1[8];
      m_abort_q = we && off == 4'h3 && w1[10] && (has_halt != 0);
      if (m_soft_q && o.tm) n_soft_tm++;
      if (m_abort_q) n_abort++;
      if (we && off == 4'h8) m_een = ((m_een & ~wm) | w1) & emask;
      if (has_dma != 0 && we && off == 4'hA) m_dctl = (m_dctl & ~wm[27:0]) | w1[27:0];
    endfunction

    function void write(std_obs o);
      n_cycles++;
      if (!o.rst_n) begin
        model_reset();
        in_reset = 1;
        return;
      end
      if (!in_reset) check_outputs(o);
      in_reset = 0;
      model_edge(o);
    endfunction

    // Features the parameters enable that the run did not reach
    function int unsigned missing(bit full);
      int unsigned m = 0;
      if (n_wr == 0 || n_irq_rise == 0) m++;
      if (full) begin
        if (n_wr_bad == 0 || n_rd_bad == 0 || n_partial == 0 || n_outside == 0 || n_soft == 0)
          m++;
        if (sticky != '0 && (n_setwins == 0 || n_ovf == 0 || n_swset == 0)) m++;
        if (mmask != '0 && n_miss == 0) m++;
        if (has_halt != 0 && n_abort == 0) m++;
        if (has_fe != 0 && n_fe == 0) m++;
        if (has_dma != 0 && n_ack == 0) m++;
      end
      return m;
    endfunction
  endclass

  // ---------------------------------------------------------------------------
  // Environment and tests
  // ---------------------------------------------------------------------------
  class std_env extends uvm_env;
    `uvm_component_utils(std_env)
    uvm_sequencer #(std_item) sqr;
    std_driver                drv;
    std_monitor               mon;
    std_scoreboard            scb;
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
    function void build_phase(uvm_phase phase);
      sqr = uvm_sequencer #(std_item)::type_id::create("sqr", this);
      drv = std_driver::type_id::create("drv", this);
      mon = std_monitor::type_id::create("mon", this);
      scb = std_scoreboard::type_id::create("scb", this);
    endfunction
    function void connect_phase(uvm_phase phase);
      drv.seq_item_port.connect(sqr.seq_item_export);
      mon.ap.connect(scb.imp);
    endfunction
  endclass

  class std_base_test extends uvm_test;
    `uvm_component_utils(std_base_test)
    std_env env;
    sq_e    kind = SQ_RANDOM;
    bit     need_cov = 0;
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
    function void build_phase(uvm_phase phase);
      env = std_env::type_id::create("env", this);
    endfunction
    task run_phase(uvm_phase phase);
      std_seq s = std_seq::type_id::create("s");
      phase.raise_objection(this);
      repeat (10) @(posedge env.drv.vif.clk);    // power-on reset
      s.kind = kind;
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
      n_err += env.scb.missing(need_cov);
      if (need_cov && cov < 100.0) begin
        $display("coverage %0.1f %% < 100 %%", cov);
        n_err++;
      end
      $display("[std_regs] %s: %0d cycles, %0d writes, set-wins %0d, ovf %0d, soft %0d (tm %0d), %0d mismatches, coverage %0.1f %%",
               get_type_name(), env.scb.n_cycles, env.scb.n_wr, env.scb.n_setwins,
               env.scb.n_ovf, env.scb.n_soft, env.scb.n_soft_tm, env.scb.n_bad, cov);
      if (n_err == 0) $display("TEST PASSED: %s", get_type_name());
      else            $display("TEST FAILED: %s (%0d errors)", get_type_name(), n_err);
    endfunction
  endclass

  class std_random_test extends std_base_test;
    `uvm_component_utils(std_random_test)
    function new(string name, uvm_component parent);
      super.new(name, parent);
      kind = SQ_RANDOM;
      need_cov = 1;
    endfunction
  endclass

  class std_irq_test extends std_base_test;
    `uvm_component_utils(std_irq_test)
    function new(string name, uvm_component parent);
      super.new(name, parent);
      kind = SQ_IRQ;
    endfunction
    function int unsigned extra_errors();
      if (env.scb.sticky != '0 && (env.scb.n_setwins == 0 || env.scb.n_ovf == 0)) return 1;
      return 0;
    endfunction
  endclass

  class std_soft_test extends std_base_test;
    `uvm_component_utils(std_soft_test)
    function new(string name, uvm_component parent);
      super.new(name, parent);
      kind = SQ_SOFT;
    endfunction
    function int unsigned extra_errors();
      return (env.scb.n_soft < 20 || env.scb.n_soft_tm == 0) ? 1 : 0;
    endfunction
  endclass

  class std_decode_test extends std_base_test;
    `uvm_component_utils(std_decode_test)
    function new(string name, uvm_component parent);
      super.new(name, parent);
      kind = SQ_DECODE;
    endfunction
    function int unsigned extra_errors();
      return (env.scb.n_wr_bad == 0 || env.scb.n_outside == 0 || env.scb.n_rd_bad == 0) ? 1 : 0;
    endfunction
  endclass

  class std_reset_test extends std_base_test;
    `uvm_component_utils(std_reset_test)
    function new(string name, uvm_component parent);
      super.new(name, parent);
      kind = SQ_RESET;
    endfunction
  endclass

endpackage : std_regs_uvm_pkg
