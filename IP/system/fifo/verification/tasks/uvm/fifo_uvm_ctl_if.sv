// fifo_uvm_ctl_if.sv - Native side, side-band pins and reset request of the fifo_sync_<proto>
// UVM benches (fifo_uvm_pkg; tops tb_fifo_uvm_<proto>.sv).
//
// UVM exception (.agents/uvm.md): SV interfaces are allowed in verification/tasks/uvm/ only.
// The bench drives the DUT inputs from here (fifo_native_drv and the tests) and copies the
// DUT outputs in (zero-extended to 64 bits). The DFT inputs are tied 0 in the tops
// (functional mode only, uvm.md).

interface fifo_uvm_ctl_if (
  input logic clk
);

  // driven by the bench (classes)
  logic        rst_req      = 1'b0;   // reset request (with por: rst_n)
  logic        fifo_wr_en   = 1'b0;
  logic [63:0] fifo_wr_data = '0;
  logic        fifo_rd_en   = 1'b0;
  logic        dbg_freeze_i = 1'b0;
  logic        dma_tx_ack_i = 1'b0;
  logic        dma_rx_ack_i = 1'b0;
  // driven by the top (DUT outputs, reset)
  logic        rst_n;
  logic        fifo_full;
  logic        fifo_empty;
  logic [63:0] fifo_rd_data;
  logic        fifo_ecc_uncorr;
  logic        irq_o;
  logic        idle_o;
  logic        dma_tx_req_o;
  logic        dma_rx_req_o;

endinterface : fifo_uvm_ctl_if
