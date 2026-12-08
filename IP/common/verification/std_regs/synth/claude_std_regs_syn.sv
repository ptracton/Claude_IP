// claude_std_regs_syn.sv - Verification wrapper of claude_std_regs (verify_std_regs.py: every
// bench, lint, formal, DC / PrimeTime / gate level, UVM, FPGA).
//
// Pass-through with the DUT's ports. It only turns integer parameters into the DUT's 32-bit
// vector parameters, because GHDL, xsim, VCS-MX and the runner pass generics as integers
// and a VHDL natural cannot hold bit 31:
//   IRQ_STICKY    = {STICKY_HI[15:0], STICKY_LO[15:0]}
//   EVT_MISS_MASK = {MISS_HI[15:0],   MISS_LO[15:0]}
// STD_ID / STD_VERSION / STD_PARAMS are fixed test patterns (CLAUDE_STD_TB_* below; the
// benches expect the same values). No logic of its own, so the netlist has the DUT's
// timing; the bench instantiates the netlist with the same port names (CLAUDE_POSTSYN).

module claude_std_regs_syn #(
  parameter int unsigned IRQ_N          = 7,
  parameter int unsigned STICKY_LO      = 120,   // 0x0078
  parameter int unsigned STICKY_HI      = 0,
  parameter int unsigned HAS_DMA        = 1,
  parameter int unsigned HAS_FREEZE_ACT = 0,
  parameter int unsigned HAS_HALT       = 0,
  parameter int unsigned HAS_FRAME_ERR  = 0,
  parameter int unsigned EVT_N          = 0,
  parameter int unsigned MISS_LO        = 0,
  parameter int unsigned MISS_HI        = 0
) (
  input  logic             clk,
  input  logic             rst_n,
  input  logic             test_mode_i,
  input  logic             wr_en,
  input  logic [9:0]       wr_addr,
  input  logic [31:0]      wr_data,
  input  logic [3:0]       wr_strb,
  input  logic [9:0]       rd_addr,
  output logic [31:0]      rd_val,
  output logic             wr_bad,
  output logic             rd_bad,
  input  logic             reg_err_i,
  input  logic             dbg_freeze_i,
  output logic             freeze_o,
  output logic             err_en_o,
  output logic [1:0]       freeze_action_o,
  output logic             soft_rst_o,
  input  logic             soft_busy_i,
  output logic             halt_req_o,
  output logic             abort_o,
  input  logic             halted_i,
  input  logic             frame_err_i,
  input  logic [IRQ_N-1:0] irq_level_i,
  input  logic [IRQ_N-1:0] irq_event_i,
  output logic             irq_o,
  output logic [31:0]      evt_en_o,
  input  logic [31:0]      evt_miss_i,
  output logic             dma_tx_en_o,
  output logic             dma_rx_en_o,
  output logic [1:0]       dma_burst_o,
  output logic [11:0]      dma_tx_wm_o,
  output logic [11:0]      dma_rx_wm_o,
  input  logic             dma_tx_ack_err_i,
  input  logic             dma_rx_ack_err_i,
  input  logic [15:0]      dma_level_i
);

  localparam logic [31:0] StdId     = 32'h00FE_1234;  // CLAUDE_STD_TB_ID
  localparam logic [31:0] StdVer    = 32'h0001_0203;  // CLAUDE_STD_TB_VERSION
  localparam logic [31:0] StdPar    = 32'h4321_0100;  // CLAUDE_STD_TB_PARAMS
  localparam logic [15:0] StickyLo  = STICKY_LO[15:0];
  localparam logic [15:0] StickyHi  = STICKY_HI[15:0];
  localparam logic [15:0] MissLo    = MISS_LO[15:0];
  localparam logic [15:0] MissHi    = MISS_HI[15:0];

  claude_std_regs #(
    .STD_ID         (StdId),
    .STD_VERSION    (StdVer),
    .STD_PARAMS     (StdPar),
    .IRQ_N          (IRQ_N),
    .IRQ_STICKY     ({StickyHi, StickyLo}),
    .HAS_DMA        (HAS_DMA),
    .HAS_FREEZE_ACT (HAS_FREEZE_ACT),
    .HAS_HALT       (HAS_HALT),
    .HAS_FRAME_ERR  (HAS_FRAME_ERR),
    .EVT_N          (EVT_N),
    .EVT_MISS_MASK  ({MissHi, MissLo})
  ) u_std (
    .clk              (clk),
    .rst_n            (rst_n),
    .test_mode_i      (test_mode_i),
    .wr_en            (wr_en),
    .wr_addr          (wr_addr),
    .wr_data          (wr_data),
    .wr_strb          (wr_strb),
    .rd_addr          (rd_addr),
    .rd_val           (rd_val),
    .wr_bad           (wr_bad),
    .rd_bad           (rd_bad),
    .reg_err_i        (reg_err_i),
    .dbg_freeze_i     (dbg_freeze_i),
    .freeze_o         (freeze_o),
    .err_en_o         (err_en_o),
    .freeze_action_o  (freeze_action_o),
    .soft_rst_o       (soft_rst_o),
    .soft_busy_i      (soft_busy_i),
    .halt_req_o       (halt_req_o),
    .abort_o          (abort_o),
    .halted_i         (halted_i),
    .frame_err_i      (frame_err_i),
    .irq_level_i      (irq_level_i),
    .irq_event_i      (irq_event_i),
    .irq_o            (irq_o),
    .evt_en_o         (evt_en_o),
    .evt_miss_i       (evt_miss_i),
    .dma_tx_en_o      (dma_tx_en_o),
    .dma_rx_en_o      (dma_rx_en_o),
    .dma_burst_o      (dma_burst_o),
    .dma_tx_wm_o      (dma_tx_wm_o),
    .dma_rx_wm_o      (dma_rx_wm_o),
    .dma_tx_ack_err_i (dma_tx_ack_err_i),
    .dma_rx_ack_err_i (dma_rx_ack_err_i),
    .dma_level_i      (dma_level_i)
  );

endmodule : claude_std_regs_syn
