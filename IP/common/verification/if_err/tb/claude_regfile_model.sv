// claude_regfile_model.sv - Behavioral register file behind a claude_<proto>_if_err bridge.
//
// Testbench only (not synthesizable). Specified in .agents/IP_SPEC_if_err.md (verification
// plan, "regfile model"); the error rules are IP_SPEC_sideband.md, "Register access errors".
// Plays the regfile side of the regfile access bus (wr_* / rd_*) and drives wr_err / rd_err.
// Reusable by any bench that needs a register file with an address map (the FIFO bus
// versions, register IP). VHDL-2008 twin: claude_regfile_model.vhd (same ports and behaviour).
//
// Behaviour:
//   - Storage: WORDS = 2**ADDR_W words, word a reset (rst_n = 0) to init_word(a):
//       byte b of word a = (37 * a + 101 * b + 90) mod 256
//     (benches compute the same value for read-only words).
//   - Address map: input map_i, 2 bits per word, word a at map_i[2a+1:2a] (may change at any
//     time; sampled in the access cycle):
//       MAP_RW (00) read / write          MAP_RO (01) read only: a write is an error
//       MAP_WO (10) write only: a read is an error
//       MAP_UN (11) unmapped: read and write are errors
//   - Write: in a cycle with wr_en = 1, a write to an RW / WO word merges the wr_strb byte
//     lanes; a write to an RO / unmapped word ("bad" write) changes nothing.
//     wr_err = err_en & bad, combinational from wr_addr in the wr_en cycle (D-E1).
//   - Read: rd_en = 1 registers the read: in the next cycle rd_data = the word (the value
//     before a write in the rd_en cycle), or 0 for a read of a WO / unmapped word ("bad" read,
//     D-E5, whatever err_en is), and rd_err = err_en (at rd_en) & bad.
//   - Outside their valid cycles wr_err, rd_err and rd_data are X when XPROP = 1 (default), so
//     a bridge that uses them at the wrong time shows X on the bus; 0 / held when XPROP = 0.
//   - reg_err: sticky, set by every bad access whatever err_en is (STD_STAT.REG_ERR); cleared
//     by reset or reg_err_clr.
//   - Counters (outputs): n_wr / n_rd (wr_en / rd_en cycles), n_wr_bad / n_rd_bad (bad
//     accesses among them), proto_errors (checks below).
//   - Checks on the bridge (counted in proto_errors and printed): wr_en / rd_en not X / Z out
//     of reset; wr_addr, wr_strb and the strobed wr_data bytes not X / Z with wr_en; rd_addr not
//     X / Z with rd_en.

`timescale 1ns / 1ps

module claude_regfile_model #(
  parameter int unsigned DATA_W = 32, // regfile data width (8 / 16 / 32 / 64)
  parameter int unsigned ADDR_W = 4,  // word-address width (1..10)
  parameter bit          XPROP  = 1'b1 // 1: X outside the valid cycles
) (
  input  logic                    clk,
  input  logic                    rst_n,        // active-low, synchronous
  // write channel
  input  logic                    wr_en,
  input  logic [ADDR_W-1:0]       wr_addr,
  input  logic [DATA_W-1:0]       wr_data,
  input  logic [DATA_W/8-1:0]     wr_strb,
  output logic                    wr_err,
  // read channel
  input  logic                    rd_en,
  input  logic [ADDR_W-1:0]       rd_addr,
  output logic [DATA_W-1:0]       rd_data,
  output logic                    rd_err,
  // configuration and status
  input  logic [2*(2**ADDR_W)-1:0] map_i,       // 2 bits per word (MAP_*)
  input  logic                    err_en,       // STD_CTRL.ERR_EN
  input  logic                    reg_err_clr,  // clears reg_err
  output logic                    reg_err,      // STD_STAT.REG_ERR (sticky)
  output int unsigned             n_wr,
  output int unsigned             n_rd,
  output int unsigned             n_wr_bad,
  output int unsigned             n_rd_bad,
  output int unsigned             proto_errors
);

  localparam int unsigned WORDS = 2 ** ADDR_W;
  localparam int unsigned STRB_W = DATA_W / 8;

  // MAP_RW = 2'b00 (not a bad access)
  localparam logic [1:0] MAP_RO = 2'b01;
  localparam logic [1:0] MAP_WO = 2'b10;
  localparam logic [1:0] MAP_UN = 2'b11;

  logic [DATA_W-1:0] mem [WORDS];

  logic              rd_valid_q;  // rd_data / rd_err valid this cycle
  logic [DATA_W-1:0] rd_data_q;
  logic              rd_err_q;

  // Reset value of word a (also used by the benches for RO words).
  function automatic logic [DATA_W-1:0] init_word(input int unsigned a);
    logic [DATA_W-1:0] w;
    for (int b = 0; b < STRB_W; b++)
      w[8*b +: 8] = 8'((37 * a + 101 * b + 90) % 256);
    return w;
  endfunction

  function automatic logic [1:0] map_of(input logic [ADDR_W-1:0] a);
    return map_i[2*a +: 2];
  endfunction

  function automatic logic is_bad_wr(input logic [1:0] m);
    return (m == MAP_RO) || (m == MAP_UN);
  endfunction

  function automatic logic is_bad_rd(input logic [1:0] m);
    return (m == MAP_WO) || (m == MAP_UN);
  endfunction

  // Write error: combinational decode in the wr_en cycle.
  always_comb begin : p_wr_err
    if (wr_en === 1'b1) begin
      if ($isunknown(wr_addr))
        wr_err = 1'bx;
      else
        wr_err = err_en & is_bad_wr(map_i[2*wr_addr +: 2]); // map read inline (sensitivity)
    end else begin
      wr_err = XPROP ? 1'bx : 1'b0;
    end
  end

  assign rd_data = rd_valid_q ? rd_data_q : (XPROP ? {DATA_W{1'bx}} : rd_data_q);
  assign rd_err  = rd_valid_q ? rd_err_q  : (XPROP ? 1'bx : 1'b0);

  // Storage uses blocking writes (older Verilator: no delayed array writes in loops); the
  // read above the write in code order returns the old word.
  /* verilator lint_off BLKSEQ */
  always @(posedge clk) begin : p_regs
    if (rst_n !== 1'b1) begin
      for (int a = 0; a < WORDS; a++)
        mem[a] = init_word(a);
      rd_valid_q <= 1'b0;
      rd_data_q  <= '0;
      rd_err_q   <= 1'b0;
      reg_err    <= 1'b0;
      n_wr       <= 0;
      n_rd       <= 0;
      n_wr_bad   <= 0;
      n_rd_bad   <= 0;
    end else begin
      rd_valid_q <= 1'b0;
      if (reg_err_clr === 1'b1)
        reg_err <= 1'b0;
      // read first: returns the value before a write in the same cycle
      if (rd_en === 1'b1 && !$isunknown(rd_addr)) begin
        n_rd       <= n_rd + 1;
        rd_valid_q <= 1'b1;
        if (is_bad_rd(map_of(rd_addr))) begin
          n_rd_bad  <= n_rd_bad + 1;
          rd_data_q <= '0;
          rd_err_q  <= err_en;
          reg_err   <= 1'b1;
        end else begin
          rd_data_q <= mem[rd_addr];
          rd_err_q  <= 1'b0;
        end
      end
      if (wr_en === 1'b1 && !$isunknown(wr_addr)) begin
        n_wr <= n_wr + 1;
        if (is_bad_wr(map_of(wr_addr))) begin
          n_wr_bad <= n_wr_bad + 1;
          reg_err  <= 1'b1;
        end else begin
          for (int b = 0; b < STRB_W; b++)
            if (wr_strb[b] === 1'b1)
              mem[wr_addr][8*b +: 8] = wr_data[8*b +: 8]; // blocking: after the read above
        end
      end
    end
  end

  /* verilator lint_on BLKSEQ */

  // Checks on the bridge.
  int unsigned perr = 0;
  assign proto_errors = perr;
  always @(posedge clk) begin : p_check
    if (rst_n === 1'b1) begin
      if ($isunknown(wr_en) || $isunknown(rd_en)) begin
        perr <= perr + 1;
        $error("claude_regfile_model: wr_en / rd_en unknown (%b / %b) at %0t", wr_en, rd_en,
               $time);
      end
      if (wr_en === 1'b1) begin
        logic data_x;
        data_x = 1'b0;
        for (int b = 0; b < STRB_W; b++)
          if (wr_strb[b] === 1'b1 && $isunknown(wr_data[8*b +: 8]))
            data_x = 1'b1;
        if ($isunknown(wr_addr) || $isunknown(wr_strb) || data_x) begin
          perr <= perr + 1;
          $error("claude_regfile_model: write with unknown addr / strb / data (%h / %b / %h) at %0t",
                 wr_addr, wr_strb, wr_data, $time);
        end
      end
      if (rd_en === 1'b1 && $isunknown(rd_addr)) begin
        perr <= perr + 1;
        $error("claude_regfile_model: read with unknown addr %h at %0t", rd_addr, $time);
      end
    end
  end

endmodule : claude_regfile_model
