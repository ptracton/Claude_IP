// tb_if_err_uvm_ahb.sv — UVM testbench top for claude_ahb_if_err (if_err_uvm_pkg).
//
// Generated layout shared by tb_if_err_uvm_{apb,ahb,axi4l,wb}.sv (edit all four alike):
//   claude_uvm_bus_if (AHB-Lite) ─► claude_ahb_if_err (DUT) ─ wr_* / rd_* ─► claude_regfile_model
// The DUT may be the SV or the VHDL bridge (the runner's file list picks it). Clock 10 ns,
// reset 8 cycles (plus ctl.rst_req); the regfile's map / err_en / reg_err_clr come from
// if_err_uvm_ctl_if, its status and counters go back there every clock. Slave-side bus
// checks (p_bus_chk) report UVM errors.
// Parameters (set per run with -generic_top / -pvalue): DATA_W (8, 16, 32, 64), ADDR_W (1..10).

`timescale 1ns / 1ps

module tb_if_err_uvm_ahb #(
  parameter int unsigned DATA_W = 32,
  parameter int unsigned ADDR_W = 4
);

  import uvm_pkg::*;
  import if_err_uvm_pkg::*;

  localparam int unsigned StrbW = DATA_W / 8;
  localparam int unsigned MapW  = 2 * (2 ** ADDR_W);

  logic clk = 1'b0;
  logic por_n = 1'b0;
  logic rst_n;
  always #5 clk = ~clk;

  if_err_uvm_ctl_if ctl (.clk(clk));
  claude_uvm_bus_if b (.clk(clk), .rst_n(rst_n));

  initial begin
    repeat (8) @(posedge clk);
    por_n <= 1'b1;
  end
  assign rst_n = por_n & ~ctl.rst_req;

  logic                wr_en, rd_en, wr_err, rd_err, reg_err;
  logic [ADDR_W-1:0]   wr_addr, rd_addr;
  logic [DATA_W-1:0]   wr_data, rd_data, rdata;
  logic [StrbW-1:0]    wr_strb;
  int unsigned         n_wr, n_rd, n_wr_bad, n_rd_bad, proto_errors;

  claude_ahb_if_err #(.DATA_W(DATA_W), .ADDR_W(ADDR_W)) u_dut (
    .HCLK   (clk),
    .HRESETn(rst_n),
    .HSEL   (b.HSEL),
    .HADDR  (b.HADDR[11:0]),
    .HTRANS (b.HTRANS),
    .HWRITE (b.HWRITE),
    .HWDATA (b.HWDATA[DATA_W-1:0]),
    .HWSTRB (b.HWSTRB[StrbW-1:0]),
    .HRDATA (rdata),
    .HREADY (b.HREADY),          // the only slave: HREADY = its own ready
    .HRESP  (b.HRESP),
    .wr_en  (wr_en),
    .wr_addr(wr_addr),
    .wr_data(wr_data),
    .wr_strb(wr_strb),
    .rd_en  (rd_en),
    .rd_addr(rd_addr),
    .rd_data(rd_data),
    .wr_err (wr_err),
    .rd_err (rd_err)
  );
  assign b.HRDATA = rdata;   // zero-extended

  claude_regfile_model #(.DATA_W(DATA_W), .ADDR_W(ADDR_W), .XPROP(1'b1)) u_rf (
    .clk         (clk),
    .rst_n       (rst_n),
    .wr_en       (wr_en),
    .wr_addr     (wr_addr),
    .wr_data     (wr_data),
    .wr_strb     (wr_strb),
    .wr_err      (wr_err),
    .rd_en       (rd_en),
    .rd_addr     (rd_addr),
    .rd_data     (rd_data),
    .rd_err      (rd_err),
    .map_i       (ctl.map[MapW-1:0]),
    .err_en      (ctl.err_en),
    .reg_err_clr (ctl.reg_err_clr),
    .reg_err     (reg_err),
    .n_wr        (n_wr),
    .n_rd        (n_rd),
    .n_wr_bad    (n_wr_bad),
    .n_rd_bad    (n_rd_bad),
    .proto_errors(proto_errors)
  );

  always @(posedge clk) begin : p_ctl
    ctl.reg_err      <= reg_err;
    ctl.n_wr         <= n_wr;
    ctl.n_rd         <= n_rd;
    ctl.n_wr_bad     <= n_wr_bad;
    ctl.n_rd_bad     <= n_rd_bad;
    ctl.proto_errors <= proto_errors;
  end

  // Slave-side bus checks (the agent's monitor reports responses only). AHB-Lite: HREADY / HRESP never X; HRESP = 1 with HREADY = 0 must be followed by HRESP = 1 with HREADY = 1 (two-cycle ERROR).
  logic err1_q = 1'b0;    // last cycle was the first ERROR cycle (HRESP = 1, HREADY = 0)
  always @(posedge clk) err1_q <= (rst_n === 1'b1) && b.HRESP === 1'b1 && b.HREADY === 1'b0;

  always @(posedge clk) begin : p_bus_chk
    if (rst_n === 1'b1) begin
      if ($isunknown(b.HREADY) || $isunknown(b.HRESP))
        uvm_report_error("BUS", $sformatf("AHB: HREADY / HRESP unknown (%b / %b)", b.HREADY, b.HRESP));
      if (err1_q && !(b.HRESP === 1'b1 && b.HREADY === 1'b1))
        uvm_report_error("BUS", "AHB: ERROR first cycle not followed by HRESP = 1, HREADY = 1");
      if (b.HRESP === 1'b1 && b.HREADY === 1'b1 && !err1_q)
        uvm_report_error("BUS", "AHB: ERROR with HREADY = 1 without the HREADY = 0 cycle");
    end
  end

  initial begin
    uvm_config_db #(virtual claude_uvm_bus_if)::set(null, "*", "vif", b);
    uvm_config_db #(virtual if_err_uvm_ctl_if)::set(null, "*", "iferr_ctl", ctl);
    uvm_config_db #(int unsigned)::set(null, "*", "DATA_W", DATA_W);
    uvm_config_db #(int unsigned)::set(null, "*", "ADDR_W", ADDR_W);
    uvm_config_db #(string)::set(null, "*", "PROTO", "ahb");
    run_test();
  end

endmodule : tb_if_err_uvm_ahb
