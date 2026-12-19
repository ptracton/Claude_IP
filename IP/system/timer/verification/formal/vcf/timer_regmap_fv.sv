// timer_regmap_fv.sv - protocol-neutral register-map checker of timer_<proto> (VC Formal).
//
// Driven by the transaction observer (obs_*) of the common claude_<proto>_fv, so the same
// checks run on every bus top, SV and VHDL. One claude_reg_fv per word address
// (IP/common/verification/formal/claude_reg_fv.sv): read-back of the bits only software
// writes, reset values, and bits that always read 0. Hardware-owned fields (STATUS.ACTIVE,
// COUNT, CAPTURE, IRQ_STATUS, IRQ_OVF, STD_STAT) and the access errors are checked through
// the regfile ports by timer_regfile_fv.
//
// Register map: doc/spec.md (timer.rdl), standard block .agents/IP_SPEC_sideband.md
// (claude_std_regs.rdl). Word addresses (ADDR_W = 10):
//   0x000 CTRL        RW [11:4] PRESCALE, [1] MODE, [0] EN; RESTART [12] and SNAPSHOT [14]
//                     are write-1 pulses that read 0; other bits 0
//   0x001 STATUS      [1] ACTIVE (hardware); other bits 0
//   0x002 LOAD        RW all bits
//   0x003 COUNT, 0x004 CAPTURE   hardware (timer_regfile_fv)
//   0x3F0..0x3F2      STD_ID / STD_VERSION / STD_PARAMS: RO constants
//   0x3F3 STD_CTRL    RW [0] DBG_FREEZE_EN, [3] ERR_EN (reset 1, 1); SOFT_RST reads 0
//   0x3F5 IRQ_ENABLE  RW [0]
//   0x3F6 IRQ_SET     write-only: a read is an error and returns 0
//   0x3F8 EVT_EN      RW [0]
//   0x3F9 EVT_MISS, 0x3FA DMA_CTRL, 0x3FB DMA_STAT, 0x3FC OWNER, 0x3FE, 0x3FF: read 0
//   unmapped words 0x005, 0x0FF, 0x200, 0x3EF: read 0 (with an error response)

module timer_regmap_fv #(
  parameter int unsigned DATA_W = 32,
  parameter int unsigned ADDR_W = 10
) (
  input  logic                  clk,
  input  logic                  rst_n,
  input  logic                  obs_wr_vld,
  input  logic [ADDR_W-1:0]     obs_wr_addr,
  input  logic [DATA_W-1:0]     obs_wr_data,
  input  logic [DATA_W/8-1:0]   obs_wr_strb,
  input  logic                  obs_wr_busy,
  input  logic                  obs_rd_req,
  input  logic                  obs_rd_vld,
  input  logic [ADDR_W-1:0]     obs_rd_addr,
  input  logic [DATA_W-1:0]     obs_rd_data
);

  localparam logic [DATA_W-1:0] All = '1;

  // STD_ID / STD_VERSION / STD_PARAMS from the spec's register map, not from timer_reg_pkg:
  // the VHDL jobs analyze the VHDL package of that name, which an SV checker cannot
  // reference (VC Formal SV-EEM-SRE). Keep in step with timer_reg_pkg.
  localparam logic [31:0] StdIdVal  = 32'h0001_0000;  // type code 0x0001 (timer), no options
  localparam logic [31:0] StdVerVal = 32'h0001_0000;  // 1.0.0
  localparam logic [31:0] StdParVal = 32'h0001_0100;  // 1 event output, IRQ_W 1
  localparam logic [31:0] CtrlRw    = 32'h0000_0FF3;  // EN, MODE, PRESCALE

  // Constant registers: the value before any write, and its 0 bits at any time
  `define TIMER_FV_CONST(VAL) \
    .RESET_VAL(DATA_W'(VAL)), .RESET_MASK(All), .RW_MASK('0), .ZERO_MASK(~DATA_W'(VAL))

  `define TIMER_FV_OBS \
    .clk(clk), .rst_n(rst_n), \
    .obs_wr_vld(obs_wr_vld), .obs_wr_addr(obs_wr_addr), \
    .obs_wr_data(obs_wr_data), .obs_wr_strb(obs_wr_strb), \
    .obs_wr_busy(obs_wr_busy), .obs_rd_req(obs_rd_req), \
    .obs_rd_vld(obs_rd_vld), .obs_rd_addr(obs_rd_addr), \
    .obs_rd_data(obs_rd_data)

  // ---- Timer registers ------------------------------------------------------------------
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h000)),
                  .RESET_VAL('0), .RESET_MASK(All), .RW_MASK(DATA_W'(CtrlRw)),
                  .ZERO_MASK(~DATA_W'(CtrlRw))) u_ctrl (`TIMER_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h001)),
                  .RESET_VAL('0), .RESET_MASK('0), .RW_MASK('0),
                  .ZERO_MASK(~DATA_W'(32'h2))) u_status (`TIMER_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h002)),
                  .RESET_VAL('0), .RESET_MASK(All), .RW_MASK(All),
                  .ZERO_MASK('0)) u_load (`TIMER_FV_OBS);

  // ---- Standard block ---------------------------------------------------------------------
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h3F0)),
                  `TIMER_FV_CONST(StdIdVal)) u_std_id (`TIMER_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h3F1)),
                  `TIMER_FV_CONST(StdVerVal)) u_std_ver (`TIMER_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h3F2)),
                  `TIMER_FV_CONST(StdParVal)) u_std_par (`TIMER_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h3F3)),
                  .RESET_VAL(DATA_W'(32'h9)), .RESET_MASK(All),
                  .RW_MASK(DATA_W'(32'h9)), .ZERO_MASK(~DATA_W'(32'h9))) u_std_ctrl (`TIMER_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h3F5)),
                  .RESET_VAL('0), .RESET_MASK(All), .RW_MASK(DATA_W'(32'h1)),
                  .ZERO_MASK(~DATA_W'(32'h1))) u_irq_en (`TIMER_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h3F6)),
                  .RESET_VAL('0), .RESET_MASK('0), .RW_MASK('0),
                  .ZERO_MASK(All)) u_irq_set (`TIMER_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h3F8)),
                  .RESET_VAL('0), .RESET_MASK(All), .RW_MASK(DATA_W'(32'h1)),
                  .ZERO_MASK(~DATA_W'(32'h1))) u_evt_en (`TIMER_FV_OBS);

  // ---- Words that read 0 ------------------------------------------------------------------
  localparam int unsigned NZero = 10;
  localparam logic [9:0] ZeroAddr [NZero] = '{10'h005, 10'h0FF, 10'h200, 10'h3EF,
                                              10'h3F9, 10'h3FA, 10'h3FB, 10'h3FC,
                                              10'h3FE, 10'h3FF};
  for (genvar i = 0; i < NZero; i++) begin : g_zero
    claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(ZeroAddr[i])),
                    .RESET_VAL('0), .RESET_MASK('0), .RW_MASK('0),
                    .ZERO_MASK(All)) u_zero (`TIMER_FV_OBS);
  end

  `undef TIMER_FV_OBS
  `undef TIMER_FV_CONST

endmodule : timer_regmap_fv
