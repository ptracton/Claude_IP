// sram_regmap_fv.sv - protocol-neutral register-map checker of sram_<proto>[_dp] (VC Formal).
//
// Added with the side-band retrofit (2026-12-16), after timer_regmap_fv. Driven by the
// transaction observer (obs_*) of the common claude_<proto>_fv on the register port
// (R_*), so the same checks run on every bus top, SV and VHDL. One claude_reg_fv per word
// address (IP/common/verification/formal/claude_reg_fv.sv): read-back of the bits only
// software writes, reset values, and bits that always read 0. Hardware-owned fields
// (STATUS, PWR_ACK, BIST_FAIL_ADDR, IRQ_STATUS, STD_STAT) are checked for their
// always-zero bits only; their values are covered by the simulations (test_sideband).
//
// Register map: doc/spec.md (sram.rdl), standard block .agents/IP_SPEC_sideband.md
// (claude_std_regs.rdl). Word addresses (ADDR_W = 10):
//   0x000 CTRL        command pulses (CLR, BIST_START, ECC_INJ1/2): always reads 0
//   0x001 STATUS      [3:2] ECC_ARMED, [1] BIST_FAIL, [0] BUSY (hardware); other bits 0
//   0x002 PWR_ACK     [2*NPD-1:0] (hardware); other bits 0
//   0x003 BIST_FAIL_ADDR  [IDX_W-1:0] (hardware); other bits 0
//   0x3F0..0x3F2      STD_ID / STD_VERSION / STD_PARAMS: RO constants
//   0x3F3 STD_CTRL    RW [0] DBG_FREEZE_EN, [3] ERR_EN (reset 1, 1); SOFT_RST reads 0
//   0x3F4 IRQ_STATUS  [4:0] (hardware, W1C); other bits 0
//   0x3F5 IRQ_ENABLE  RW [4:0]
//   0x3F6 IRQ_SET     write-only: a read is an error and returns 0
//   0x3F7 IRQ_OVF     [4:0] (hardware, W1C); other bits 0
//   0x3F8 EVT_EN      RW [3:0]
//   0x3FD STD_STAT    [3] REG_ERR, [1] SOFT_RST_BUSY (hardware); other bits 0
//   0x3F9 EVT_MISS, 0x3FA DMA_CTRL, 0x3FB DMA_STAT, 0x3FC OWNER, 0x3FE,
//   0x3FF: read 0; unmapped words 0x004, 0x0FF, 0x200, 0x3EF: read 0 (error response)

module sram_regmap_fv #(
  parameter int unsigned DATA_W = 32,
  parameter int unsigned ADDR_W = 10,
  parameter int unsigned NPD    = 1,   // power domains (PWR_ACK width / 2)
  parameter int unsigned IDX_W  = 10   // BIST_FAIL_ADDR width (log2 DEPTH)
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

  // STD_ID / STD_VERSION / STD_PARAMS from the spec's register map, not from sram_reg_pkg:
  // the VHDL jobs analyze the VHDL package of that name, which an SV checker cannot
  // reference (VC Formal SV-EEM-SRE). Keep in step with sram_reg_pkg / sram_regfile.
  localparam logic [31:0] StdIdVal  = 32'h0002_0000;  // type code 0x0002 (sram), no options
  localparam logic [31:0] StdVerVal = 32'h0002_0000;  // 2.0.0
  localparam logic [31:0] StdParVal = 32'h0004_0100;  // 4 event outputs, IRQ_W 1
  localparam logic [31:0] PwrAckBits  = (NPD >= 16) ? 32'hFFFF_FFFF : ((32'd1 << (2 * NPD)) - 1);
  localparam logic [31:0] FailAddrBits = (IDX_W >= 32) ? 32'hFFFF_FFFF :
                                         ((32'd1 << IDX_W) - 1);

  // Constant registers: the value before any write, and its 0 bits at any time
  `define SRAM_FV_CONST(VAL) \
    .RESET_VAL(DATA_W'(VAL)), .RESET_MASK(All), .RW_MASK('0), .ZERO_MASK(~DATA_W'(VAL))

  // Hardware registers: only their always-zero bits
  `define SRAM_FV_HW(BITS) \
    .RESET_VAL('0), .RESET_MASK('0), .RW_MASK('0), .ZERO_MASK(~DATA_W'(BITS))

  `define SRAM_FV_OBS \
    .clk(clk), .rst_n(rst_n), \
    .obs_wr_vld(obs_wr_vld), .obs_wr_addr(obs_wr_addr), \
    .obs_wr_data(obs_wr_data), .obs_wr_strb(obs_wr_strb), \
    .obs_wr_busy(obs_wr_busy), .obs_rd_req(obs_rd_req), \
    .obs_rd_vld(obs_rd_vld), .obs_rd_addr(obs_rd_addr), \
    .obs_rd_data(obs_rd_data)

  // ---- sram registers ---------------------------------------------------------------------
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h000)),
                  .RESET_VAL('0), .RESET_MASK(All), .RW_MASK('0),
                  .ZERO_MASK(All)) u_ctrl (`SRAM_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h001)),
                  `SRAM_FV_HW(32'hF)) u_status (`SRAM_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h002)),
                  `SRAM_FV_HW(PwrAckBits)) u_pwr_ack (`SRAM_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h003)),
                  `SRAM_FV_HW(FailAddrBits)) u_fail_addr (`SRAM_FV_OBS);

  // ---- Standard block ---------------------------------------------------------------------
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h3F0)),
                  `SRAM_FV_CONST(StdIdVal)) u_std_id (`SRAM_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h3F1)),
                  `SRAM_FV_CONST(StdVerVal)) u_std_ver (`SRAM_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h3F2)),
                  `SRAM_FV_CONST(StdParVal)) u_std_par (`SRAM_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h3F3)),
                  .RESET_VAL(DATA_W'(32'h9)), .RESET_MASK(All),
                  .RW_MASK(DATA_W'(32'h9)), .ZERO_MASK(~DATA_W'(32'h9))) u_std_ctrl (`SRAM_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h3F4)),
                  `SRAM_FV_HW(32'h1F)) u_irq_stat (`SRAM_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h3F5)),
                  .RESET_VAL('0), .RESET_MASK(All), .RW_MASK(DATA_W'(32'h1F)),
                  .ZERO_MASK(~DATA_W'(32'h1F))) u_irq_en (`SRAM_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h3F6)),
                  .RESET_VAL('0), .RESET_MASK('0), .RW_MASK('0),
                  .ZERO_MASK(All)) u_irq_set (`SRAM_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h3F7)),
                  `SRAM_FV_HW(32'h1F)) u_irq_ovf (`SRAM_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h3F8)),
                  .RESET_VAL('0), .RESET_MASK(All), .RW_MASK(DATA_W'(32'hF)),
                  .ZERO_MASK(~DATA_W'(32'hF))) u_evt_en (`SRAM_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h3FD)),
                  `SRAM_FV_HW(32'hA)) u_std_stat (`SRAM_FV_OBS);

  // ---- Words that read 0 ------------------------------------------------------------------
  localparam int unsigned NZero = 10;
  localparam logic [9:0] ZeroAddr [NZero] = '{10'h004, 10'h0FF, 10'h200, 10'h3EF,
                                              10'h3F9, 10'h3FA, 10'h3FB, 10'h3FC,
                                              10'h3FE, 10'h3FF};
  for (genvar i = 0; i < NZero; i++) begin : g_zero
    claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(ZeroAddr[i])),
                    .RESET_VAL('0), .RESET_MASK('0), .RW_MASK('0),
                    .ZERO_MASK(All)) u_zero (`SRAM_FV_OBS);
  end

  `undef SRAM_FV_OBS
  `undef SRAM_FV_HW
  `undef SRAM_FV_CONST

endmodule : sram_regmap_fv
