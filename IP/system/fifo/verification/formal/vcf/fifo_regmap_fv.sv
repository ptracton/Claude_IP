// fifo_regmap_fv.sv - protocol-neutral register-map checker of fifo_sync_<proto> (VC Formal).
//
// Driven by the transaction observer (obs_*) of the common claude_<proto>_fv, so the same
// checks run on every bus top, SV and VHDL. One claude_reg_fv per word address
// (IP/common/verification/formal/claude_reg_fv.sv): read-back of the bits only software
// writes, reset values, and bits that always read 0. Hardware-owned fields (STATUS flags,
// LEVEL, PEEK, ECC_CNT, IRQ_STATUS, DMA_STAT, STD_STAT) are checked through the regfile
// ports by fifo_regfile_fv (and claude_std_regs by its own harness).
//
// Register map: IP_SPEC_fifo.md v1.2 "Register map" (fifo.rdl), standard block
// IP_SPEC_sideband.md (claude_std_regs.rdl). Word addresses (ADDR_W = 10):
//   0x000 DATA      push / pop: not a register (fifo_core_fv, fifo_regfile_fv)
//   0x001 STATUS    [3:0] levels, [11:8] sticky W1C; other bits 0
//   0x002 LEVEL     [15:0] fill level; other bits 0
//   0x003 CTRL      write-1 pulses; reads 0
//   0x004 THRESH    RW [15:0] AE (reset 0), [31:16] AF (reset DEPTH)
//   0x005 PEEK      head entry
//   0x006 CONFIG    RO constant
//   0x007 ECC_CNT   counters (ECC_EN = 1); reads 0 with ECC_EN = 0
//   0x3F0..0x3F2    STD_ID / STD_VERSION / STD_PARAMS: RO constants
//   0x3F3 STD_CTRL  RW [0] DBG_FREEZE_EN, [3] ERR_EN (reset 1, 1); SOFT_RST reads 0
//   0x3F5 IRQ_EN    RW [6:0]
//   0x3F6 IRQ_SET   write-only: a read is an error and returns 0
//   0x3F8 EVT_EN, 0x3FC OWNER, 0x3FE, 0x3FF: unused, read 0
//   0x3FA DMA_CTRL  RW [27:0] (HAS_DMA = 1; 0 otherwise)
//   unmapped words 0x008, 0x0FF, 0x200, 0x3EF: read 0
// Bits above 31 read 0 except DATA / PEEK (DATA_W = 64, D-F9).

module fifo_regmap_fv #(
  parameter int unsigned DATA_W    = 32,
  parameter int unsigned ADDR_W    = 10,
  parameter int unsigned DEPTH     = 16,
  parameter int unsigned BUS_SIDE  = 0,
  parameter int unsigned FWFT      = 0,
  parameter int unsigned MEM_STYLE = 0,
  parameter int unsigned ECC_EN    = 0,
  parameter int unsigned HAS_DMA   = 0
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

  localparam logic [DATA_W-1:0] Hi    = ~DATA_W'(32'hFFFF_FFFF);  // bits above 31
  localparam logic [DATA_W-1:0] All   = '1;
  localparam logic [15:0]       Dep16 = 16'(DEPTH);

  localparam logic [31:0] ConfigVal = {10'd0, 1'(ECC_EN), 2'(MEM_STYLE), 1'(FWFT),
                                       2'(BUS_SIDE), Dep16};
  // STD_ID type code and STD_VER from the spec's register map, not from fifo_reg_pkg: the
  // VHDL jobs analyze the VHDL package of that name, which an SV checker cannot reference
  // (VC Formal SV-EEM-SRE, first csun.edu run 2026-12-08). Keep in step with fifo_reg_pkg.
  localparam logic [15:0] TypeCode  = 16'h0010;                     // fifo_sync
  localparam logic [23:0] Version   = {8'd0, 8'd1, 8'd0};           // 0.1.0
  localparam logic [31:0] StdIdVal  = {TypeCode, 8'd0, 1'(HAS_DMA),
                                       1'(DATA_W == 64), 1'(ECC_EN), 2'(MEM_STYLE),
                                       1'(FWFT), 2'(BUS_SIDE)};
  localparam logic [31:0] StdVerVal = {8'd0, Version};
  localparam logic [31:0] StdParVal = {16'd0, 8'd1, 7'd0, 1'(HAS_DMA)};

  // Constant registers: the value before any write, and its 0 bits at any time
  `define FIFO_FV_CONST(VAL) \
    .RESET_VAL(DATA_W'(VAL)), .RESET_MASK(All), .RW_MASK('0), .ZERO_MASK(~DATA_W'(VAL))

  `define FIFO_FV_OBS \
    .clk(clk), .rst_n(rst_n), \
    .obs_wr_vld(obs_wr_vld), .obs_wr_addr(obs_wr_addr), \
    .obs_wr_data(obs_wr_data), .obs_wr_strb(obs_wr_strb), \
    .obs_wr_busy(obs_wr_busy), .obs_rd_req(obs_rd_req), \
    .obs_rd_vld(obs_rd_vld), .obs_rd_addr(obs_rd_addr), \
    .obs_rd_data(obs_rd_data)

  // ---- FIFO registers -------------------------------------------------------------------
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h001)),
                  .RESET_VAL('0), .RESET_MASK('0), .RW_MASK('0),
                  .ZERO_MASK(Hi | DATA_W'(32'hFFFF_F0F0))) u_status (`FIFO_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h002)),
                  .RESET_VAL('0), .RESET_MASK('0), .RW_MASK('0),
                  .ZERO_MASK(Hi | DATA_W'(32'hFFFF_0000))) u_level (`FIFO_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h003)),
                  .RESET_VAL('0), .RESET_MASK('0), .RW_MASK('0),
                  .ZERO_MASK(All)) u_ctrl (`FIFO_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h004)),
                  .RESET_VAL(DATA_W'({Dep16, 16'd0})), .RESET_MASK(All),
                  .RW_MASK(DATA_W'(32'hFFFF_FFFF)), .ZERO_MASK(Hi)) u_thresh (`FIFO_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h006)),
                  `FIFO_FV_CONST(ConfigVal)) u_config (`FIFO_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h007)),
                  .RESET_VAL('0), .RESET_MASK('0), .RW_MASK('0),   // counts ECC events
                  .ZERO_MASK((ECC_EN != 0) ? Hi : All)) u_ecc_cnt (`FIFO_FV_OBS);

  // ---- Standard block ---------------------------------------------------------------------
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h3F0)),
                  `FIFO_FV_CONST(StdIdVal)) u_std_id (`FIFO_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h3F1)),
                  `FIFO_FV_CONST(StdVerVal)) u_std_ver (`FIFO_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h3F2)),
                  `FIFO_FV_CONST(StdParVal)) u_std_par (`FIFO_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h3F3)),
                  .RESET_VAL(DATA_W'(32'h9)), .RESET_MASK(All),
                  .RW_MASK(DATA_W'(32'h9)), .ZERO_MASK(~DATA_W'(32'h9))) u_std_ctrl (`FIFO_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h3F5)),
                  .RESET_VAL('0), .RESET_MASK(All), .RW_MASK(DATA_W'(32'h7F)),
                  .ZERO_MASK(~DATA_W'(32'h7F))) u_irq_en (`FIFO_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h3F6)),
                  .RESET_VAL('0), .RESET_MASK('0), .RW_MASK('0),
                  .ZERO_MASK(All)) u_irq_set (`FIFO_FV_OBS);
  claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(10'h3FA)),
                  .RESET_VAL('0), .RESET_MASK(All),
                  .RW_MASK((HAS_DMA != 0) ? DATA_W'(32'h0FFF_FFFF) : '0),
                  .ZERO_MASK((HAS_DMA != 0) ? ~DATA_W'(32'h0FFF_FFFF) : All)) u_dma_ctrl (`FIFO_FV_OBS);

  // ---- Words that read 0 ------------------------------------------------------------------
  localparam int unsigned NZero = 8;
  localparam logic [9:0] ZeroAddr [NZero] = '{10'h008, 10'h0FF, 10'h200, 10'h3EF,
                                              10'h3F8, 10'h3FC, 10'h3FE, 10'h3FF};
  for (genvar i = 0; i < NZero; i++) begin : g_zero
    claude_reg_fv #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .REG_ADDR(ADDR_W'(ZeroAddr[i])),
                    .RESET_VAL('0), .RESET_MASK('0), .RW_MASK('0),
                    .ZERO_MASK(All)) u_zero (`FIFO_FV_OBS);
  end

  `undef FIFO_FV_OBS
  `undef FIFO_FV_CONST

endmodule : fifo_regmap_fv
