// sram_sb_if.sv — UVM signal bundle of the sram side band (Step 6).
//
// Synchronous to port A's clock (clk), like the side-band pins themselves.
// Domain fields are sized for the largest power-domain count (MAX_PD = 4);
// the top-level connects the low 2*NPD bits.
//
// Side-band retrofit (2026-12-16): clear, ECC injection and the status pins are
// registers on the DUT's register port now. clr_req / ecc_inj are the core's command
// pulses (CTRL.CLR / ECC_INJ1 / ECC_INJ2 one cycle after the register write), observed
// by the top through the hierarchy; busy is the core's busy (STATUS.BUSY source);
// clr_done / ecc_corr / ecc_uncorr are the evt_*_o outputs (EVT_EN = 0xF, set by the
// side-band driver after reset); err_irq = evt_bus_err_o | evt_ecc_corr_o (the old
// err_irq_o). irq / idle are the standard irq_o / idle_o.
//
// Register access (reg_xfer): the top serves it with the directed bench's
// sram_tb_<proto>_master on the register port (reg_req / reg_ack handshake).
//
// Testbench knobs that are not DUT pins:
//   bf_on / bf_addr / bf_bit / bf_val  read-path fault: while bf_on, every
//                    array read of word bf_addr sees stored bit bf_bit stuck
//                    at bf_val (a force in the top; BIST and ECC tests)
//   n_checked / n_mismatch  the embedded sram_model's response counters
//
// UVM exception (.agents/uvm.md): SV interfaces are allowed in
// verification/tasks/uvm/ only.

`timescale 1ns / 1ps

interface sram_sb_if (
  input logic clk,
  input logic rst_n
);

  localparam int unsigned MAX_PD = 4;

  logic [2*MAX_PD-1:0] pwr_mode_req;
  logic [2*MAX_PD-1:0] pwr_mode_ack;
  logic                clr_req;      // observed: core command pulse
  logic                clr_done;
  logic                busy;
  logic                err_irq;
  logic [1:0]          ecc_inj;      // observed: core command pulse
  logic                ecc_corr;
  logic                ecc_uncorr;
  logic                irq;
  logic                idle;
  logic                bist_start;
  logic                bist_done;
  logic                bist_fail;
  logic [15:0]         bist_fail_addr;

  // Register-access handshake (driver -> top)
  bit                  reg_req;
  bit                  reg_ack;
  bit                  reg_we;
  logic [11:0]         reg_addr;
  logic [31:0]         reg_wdata;
  logic [3:0]          reg_strb;     // write byte strobes (reg_xfer: all four)
  logic [31:0]         reg_rdata;
  logic                reg_err;

  logic                dbg_freeze;   // dbg_freeze_i (no effect in the sram)
  logic                test_mode;    // test_mode_i (DFT; pulsed while idle only)

  bit                  bf_on;
  int unsigned         bf_addr;
  int unsigned         bf_bit;
  bit                  bf_val;
  int unsigned         n_checked;
  int unsigned         n_mismatch;

  function automatic void idle_all();
    pwr_mode_req = '0;
    reg_req      = 1'b0;
    bist_start   = 1'b0;
    reg_strb     = 4'hF;
    dbg_freeze   = 1'b0;
    test_mode    = 1'b0;
    bf_on        = 1'b0;
    bf_addr      = 0;
    bf_bit       = 3;
    bf_val       = 1'b0;
  endfunction

  // One 32-bit register access on the register port (byte address); returns at the
  // clock edge after the response.
  task automatic reg_xfer(input bit we, input logic [11:0] addr, input logic [31:0] wdata,
                          output logic [31:0] rdata, output logic err);
    reg_xfer_strb(we, addr, wdata, 4'hF, rdata, err);
  endtask

  // reg_xfer with the given write byte strobes
  task automatic reg_xfer_strb(input bit we, input logic [11:0] addr,
                               input logic [31:0] wdata, input logic [3:0] strb,
                               output logic [31:0] rdata, output logic err);
    reg_we    = we;
    reg_strb  = strb;
    reg_addr  = addr;
    reg_wdata = wdata;
    reg_req   = 1'b1;
    wait (reg_ack === 1'b1);
    rdata     = reg_rdata;
    err       = reg_err;
    reg_req   = 1'b0;
    wait (reg_ack === 1'b0);
    @(posedge clk);
  endtask

endinterface : sram_sb_if
