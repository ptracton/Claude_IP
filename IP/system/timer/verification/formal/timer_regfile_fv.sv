// timer_regfile_fv.sv - formal checker for timer_regfile (SV module or VHDL entity).
//
// Spec: IP/system/timer/doc/spec.md (register map), .agents/IP_SPEC_sideband.md (standard
// block, interrupts, debug freeze, access errors, soft reset). Bound into every timer_regfile
// by the VC Formal flow (vcf/timer_block_binds.svh) and instantiated in the SymbiYosys flat
// wrappers that formal_timer.py writes. Ports only, every port an input, no assumptions: the
// bus strobes and the core's hw_* / ev_underflow inputs are free.
//
// A shadow model written from the spec, clocked with the DUT, in the style of
// fifo_regfile_fv (immediate assertions in clocked blocks):
//   a_wr_err           write error = access-map error & STD_CTRL.ERR_EN, with wr_en
//   a_rd_data / a_rd_err
//                      the cycle after rd_en: rd_data = the register's value (CTRL, STATUS,
//                      LOAD, COUNT, CAPTURE, STD_ID, STD_VERSION, STD_PARAMS, STD_CTRL,
//                      IRQ_STATUS, IRQ_ENABLE, IRQ_OVF, EVT_EN; unmapped / error reads 0),
//                      held until the next read; rd_err = access-map error & ERR_EN.
//                      STD_STAT is left to claude_std_regs' own harness.
//   a_ctrl / a_restart / a_load
//                      EN, MODE, PRESCALE byte-strobed; RESTART a pulse the cycle after the
//                      write; LOAD byte-strobed
//   a_freeze           freeze = dbg_freeze_i & DBG_FREEZE_EN
//   a_soft             soft_rst = the cycle after STD_CTRL.SOFT_RST is written, unless
//                      test_mode_i
//   a_evt_en           evt_en = EVT_EN[0]
//   a_bus_act          bus_act = wr_en | rd_en
//   a_irq              irq_o = registered IRQ_STATUS[0] & IRQ_ENABLE[0]; IRQ_STATUS[0] sticky:
//                      set by ev_underflow or IRQ_SET, W1C, set wins; IRQ_OVF[0] set by an
//                      underflow while IRQ_STATUS[0] is set, W1C; both cleared by soft reset
//   covers             every register read, write / read errors, soft reset, IRQ_SET, irq_o,
//                      IRQ_OVF, set-wins, snapshot, freeze

module timer_regfile_fv (
  input  logic        clk,
  input  logic        rst_n,
  input  logic        wr_en,
  input  logic [9:0]  wr_addr,
  input  logic [31:0] wr_data,
  input  logic [3:0]  wr_strb,
  input  logic        rd_en,
  input  logic [9:0]  rd_addr,
  input  logic [31:0] rd_data,
  input  logic        wr_err,
  input  logic        rd_err,
  input  logic        ctrl_en,
  input  logic        ctrl_mode,
  input  logic [7:0]  ctrl_prescale,
  input  logic        ctrl_restart,
  input  logic [31:0] load_val,
  input  logic        freeze,
  input  logic        soft_rst,
  input  logic        evt_en,
  input  logic        bus_act,
  input  logic [31:0] hw_count_val,
  input  logic        hw_active,
  input  logic        ev_underflow,
  input  logic        irq_o,
  input  logic        dbg_freeze_i,
  input  logic        test_mode_i
);

  // Word addresses (timer.rdl, claude_std_regs.rdl). Written from the spec, not from
  // timer_reg_pkg: the VHDL jobs analyze the VHDL package of that name, which an SV checker
  // cannot reference (VC Formal SV-EEM-SRE, see fifo_regmap_fv).
  localparam logic [9:0] A_CTRL = 10'h000, A_STATUS = 10'h001, A_LOAD = 10'h002,
                         A_COUNT = 10'h003, A_CAPTURE = 10'h004;
  localparam logic [9:0] A_STD_ID = 10'h3F0, A_STD_VER = 10'h3F1, A_STD_PAR = 10'h3F2,
                         A_STD_CTRL = 10'h3F3, A_IRQ_STATUS = 10'h3F4,
                         A_IRQ_ENABLE = 10'h3F5, A_IRQ_SET = 10'h3F6, A_IRQ_OVF = 10'h3F7,
                         A_EVT_EN = 10'h3F8, A_STD_STAT = 10'h3FD;

  localparam logic [31:0] StdIdVal  = 32'h0001_0000;  // type code 0x0001, no options
  localparam logic [31:0] StdVerVal = 32'h0000_0100;  // 0.1.0
  localparam logic [31:0] StdParVal = 32'h0001_0100;  // 1 event output, IRQ_W 1
  localparam logic [31:0] CtrlMask  = 32'h0000_0FF3;  // EN, MODE, PRESCALE

  // ---------------------------------------------------------------------------------------
  // Check enable: after a reset has been seen, outside reset
  // ---------------------------------------------------------------------------------------
  logic seen_q;
  always @(posedge clk) begin
    if (!rst_n) seen_q <= 1'b1;
  end
  wire chk = rst_n && (seen_q === 1'b1);

  // ---------------------------------------------------------------------------------------
  // Access map (spec "Register map", sideband "Register access errors")
  // ---------------------------------------------------------------------------------------
  function automatic logic wr_bad_f(input logic [9:0] a);
    wr_bad_f = !((a == A_CTRL) || (a == A_LOAD) || (a >= A_STD_ID)) ||
               (a == A_STD_ID) || (a == A_STD_VER) || (a == A_STD_PAR);
  endfunction

  function automatic logic rd_bad_f(input logic [9:0] a);
    rd_bad_f = !((a <= A_CAPTURE) || (a >= A_STD_ID)) || (a == A_IRQ_SET);
  endfunction

  wire        wbad = wr_bad_f(wr_addr);
  wire        rbad = rd_bad_f(rd_addr);
  wire        we   = wr_en && !wbad;                              // effective write
  wire [31:0] wm   = {{8{wr_strb[3]}}, {8{wr_strb[2]}}, {8{wr_strb[1]}}, {8{wr_strb[0]}}};
  wire [31:0] w1   = wr_data & wm;

  // ---------------------------------------------------------------------------------------
  // Model state
  // ---------------------------------------------------------------------------------------
  logic        frz_en_q, err_en_q, soft_q;                        // STD_CTRL
  logic [31:0] ctrl_q, load_q;
  logic        restart_q, snapshot_q;
  logic        active_q;                                          // STATUS.ACTIVE copy
  logic [31:0] count_q, capture_q;
  logic        ien_q, stk_q, ovf_q, evt_en_q, irq_q;

  wire soft_p = soft_q && !test_mode_i;                           // soft reset pulse
  wire i_set  = we && (wr_addr == A_IRQ_SET)    && w1[0];
  wire i_clr  = we && (wr_addr == A_IRQ_STATUS) && w1[0];
  wire o_clr  = we && (wr_addr == A_IRQ_OVF)    && w1[0];

  always @(posedge clk) begin
    if (!rst_n) begin
      frz_en_q   <= 1'b1;
      err_en_q   <= 1'b1;
      soft_q     <= 1'b0;
      ctrl_q     <= 32'd0;
      load_q     <= 32'd0;
      restart_q  <= 1'b0;
      snapshot_q <= 1'b0;
      active_q   <= 1'b0;
      count_q    <= 32'd0;
      capture_q  <= 32'd0;
      ien_q      <= 1'b0;
      evt_en_q   <= 1'b0;
      irq_q      <= 1'b0;
    end else begin
      if (we && wr_addr == A_STD_CTRL && wr_strb[0]) begin
        frz_en_q <= wr_data[0];
        err_en_q <= wr_data[3];
      end
      soft_q <= we && (wr_addr == A_STD_CTRL) && w1[8];
      if (we && wr_addr == A_CTRL) ctrl_q <= ((ctrl_q & ~wm) | w1) & CtrlMask;
      if (we && wr_addr == A_LOAD) load_q <= (load_q & ~wm) | w1;
      restart_q  <= we && (wr_addr == A_CTRL) && w1[12];
      snapshot_q <= we && (wr_addr == A_CTRL) && w1[14];
      active_q   <= hw_active;
      count_q    <= hw_count_val;
      if (snapshot_q) capture_q <= hw_count_val;
      if (we && wr_addr == A_IRQ_ENABLE && wr_strb[0]) ien_q <= wr_data[0];
      if (we && wr_addr == A_EVT_EN && wr_strb[0]) evt_en_q <= wr_data[0];
      irq_q <= stk_q && ien_q;
    end
    if (!rst_n || soft_p) begin
      stk_q <= 1'b0;
      ovf_q <= 1'b0;
    end else begin
      stk_q <= (stk_q && !i_clr) || ev_underflow || i_set;
      ovf_q <= (ovf_q && !o_clr) || (ev_underflow && stk_q);
    end
  end

  // ---------------------------------------------------------------------------------------
  // Read data and read error, registered at rd_en and held
  // ---------------------------------------------------------------------------------------
  function automatic logic [31:0] rval_f(input logic [9:0] a);
    case (a)
      A_CTRL:       rval_f = ctrl_q;
      A_STATUS:     rval_f = {30'd0, active_q, 1'b0};
      A_LOAD:       rval_f = load_q;
      A_COUNT:      rval_f = count_q;
      A_CAPTURE:    rval_f = capture_q;
      A_STD_ID:     rval_f = StdIdVal;
      A_STD_VER:    rval_f = StdVerVal;
      A_STD_PAR:    rval_f = StdParVal;
      A_STD_CTRL:   rval_f = {28'd0, err_en_q, 2'b00, frz_en_q};
      A_IRQ_STATUS: rval_f = {31'd0, stk_q};
      A_IRQ_ENABLE: rval_f = {31'd0, ien_q};
      A_IRQ_OVF:    rval_f = {31'd0, ovf_q};
      A_EVT_EN:     rval_f = {31'd0, evt_en_q};
      default:      rval_f = 32'd0;                               // reserved, unmapped
    endcase
  endfunction

  logic [31:0] rexp_q;     // expected rd_data
  logic        rknown_q;   // the last read is modelled (not STD_STAT)
  logic        rerr_q;     // expected rd_err
  always @(posedge clk) begin
    if (!rst_n) begin
      rexp_q   <= 32'd0;
      rknown_q <= 1'b1;
      rerr_q   <= 1'b0;
    end else if (rd_en) begin
      rerr_q   <= rbad && err_en_q;
      rexp_q   <= rbad ? 32'd0 : rval_f(rd_addr);
      rknown_q <= rbad || (rd_addr != A_STD_STAT);
    end
  end

  // ---------------------------------------------------------------------------------------
  // Assertions
  // ---------------------------------------------------------------------------------------
  always @(posedge clk) begin
    if (chk) begin
      if (wr_en) begin
        a_wr_err  : assert (wr_err == (wbad && err_en_q));
      end
      if (rknown_q) begin
        a_rd_data : assert (rd_data == rexp_q);
      end
      a_rd_err    : assert (rd_err == rerr_q);
      a_ctrl      : assert ({ctrl_prescale, 2'b00, ctrl_mode, ctrl_en} == ctrl_q[11:0]);
      a_restart   : assert (ctrl_restart == restart_q);
      a_load      : assert (load_val == load_q);
      a_freeze    : assert (freeze == (dbg_freeze_i && frz_en_q));
      a_soft      : assert (soft_rst == soft_p);
      a_evt_en    : assert (evt_en == evt_en_q);
      a_bus_act   : assert (bus_act == (wr_en || rd_en));
      a_irq       : assert (irq_o == irq_q);
    end
  end

  // ---------------------------------------------------------------------------------------
  // Covers
  // ---------------------------------------------------------------------------------------
  always @(posedge clk) begin
    if (chk) begin
      c_wr_err      : cover (wr_en && wr_err);
      c_rd_err      : cover (rd_err);
      c_soft        : cover (soft_p);
      c_soft_test   : cover (soft_q && test_mode_i);
      c_irq_set     : cover (i_set);
      c_irq         : cover (irq_o);
      c_ovf         : cover (ev_underflow && stk_q);
      c_set_wins    : cover (ev_underflow && i_clr);
      c_snapshot    : cover (snapshot_q);
      c_restart     : cover (restart_q);
      c_freeze      : cover (freeze);
      c_rd_ctrl     : cover (rd_en && rd_addr == A_CTRL && ctrl_q != 32'd0);
      c_rd_status   : cover (rd_en && rd_addr == A_STATUS && active_q);
      c_rd_load     : cover (rd_en && rd_addr == A_LOAD && load_q != 32'd0);
      c_rd_count    : cover (rd_en && rd_addr == A_COUNT);
      c_rd_capture  : cover (rd_en && rd_addr == A_CAPTURE && capture_q != 32'd0);
      c_rd_irq_stat : cover (rd_en && rd_addr == A_IRQ_STATUS && stk_q);
      c_rd_irq_ovf  : cover (rd_en && rd_addr == A_IRQ_OVF && ovf_q);
      c_rd_evt_en   : cover (rd_en && rd_addr == A_EVT_EN && evt_en_q);
    end
  end

endmodule : timer_regfile_fv
