// fifo_model_defs.svh - Register map and constants of the FIFO register IP
// (fifo_sync_<proto>), shared by the behavioral model (fifo_model.sv) and the directed
// benches (verification/testbench/fifo_tb_common.svh).
//
// Included inside a module that has the parameters DATA_W, DEPTH, BUS_SIDE, FWFT, MEM_STYLE,
// ECC_EN, HAS_DMA. Spec: .agents/IP_SPEC_fifo.md v1.3 (register map, implementation notes
// v1.2, D-F9, D-F10).

localparam int unsigned STRB_W   = DATA_W / 8;
localparam int unsigned RL       = (ECC_EN != 0) ? 2 : 1;     // native read latency (FWFT 0)
localparam int unsigned POP_AGE  = 6;                          // see header
localparam int unsigned SETTLE   = 10;                         // quiet cycles before a check
localparam int unsigned IDLE_WIN = 8;                          // idle_o after 8 quiet cycles
localparam bit          BUS_PUSH = (BUS_SIDE != 2);
localparam bit          BUS_POP  = (BUS_SIDE != 1);
localparam bit          HAS_HEAD = (BUS_SIDE != 1) || (FWFT != 0);  // PEEK shows the head

// Word addresses (fifo_reg_pkg)
localparam int unsigned A_DATA = 'h000, A_STATUS = 'h001, A_LEVEL = 'h002, A_CTRL = 'h003,
                        A_THRESH = 'h004, A_PEEK = 'h005, A_CONFIG = 'h006, A_ECC_CNT = 'h007;
localparam int unsigned A_STD_ID = 'h3F0, A_STD_VER = 'h3F1, A_STD_PAR = 'h3F2,
                        A_STD_CTRL = 'h3F3, A_IRQ_STATUS = 'h3F4, A_IRQ_ENABLE = 'h3F5,
                        A_IRQ_SET = 'h3F6, A_IRQ_OVF = 'h3F7, A_EVT_EN = 'h3F8,
                        A_EVT_MISS = 'h3F9, A_DMA_CTRL = 'h3FA, A_DMA_STAT = 'h3FB,
                        A_OWNER = 'h3FC, A_STD_STAT = 'h3FD;

// Expected constant registers (IP_SPEC_fifo.md v1.2 notes, D-F10)
localparam logic [31:0] EXP_CONFIG = {10'd0, 1'(ECC_EN), 2'(MEM_STYLE), 1'(FWFT),
                                      2'(BUS_SIDE), 16'(DEPTH)};
localparam logic [31:0] EXP_STD_ID = {16'h0010, 8'd0, 1'(HAS_DMA), 1'(DATA_W == 64),
                                      1'(ECC_EN), 2'(MEM_STYLE), 1'(FWFT), 2'(BUS_SIDE)};
localparam logic [31:0] EXP_STD_VER = 32'h0001_0000;          // 1.0.0
localparam logic [31:0] EXP_STD_PAR = {16'd0, 8'd1, 7'd0, 1'(HAS_DMA)};

// Interrupt causes
localparam int unsigned IRQ_NOT_EMPTY = 0, IRQ_AF = 1, IRQ_AE = 2, IRQ_OVF = 3, IRQ_UNF = 4,
                        IRQ_CORR = 5, IRQ_UNCORR = 6;
localparam logic [6:0]  IRQ_STICKY = 7'h78;
