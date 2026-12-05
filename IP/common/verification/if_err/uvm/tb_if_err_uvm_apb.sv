// tb_if_err_uvm_apb.sv — UVM testbench top for claude_apb_if_err (if_err_uvm_pkg).
//
// Generated layout shared by tb_if_err_uvm_{apb,ahb,axi4l,wb}.sv (edit all four alike):
//   claude_uvm_bus_if (APB4) ─► claude_apb_if_err (DUT) ─ wr_* / rd_* ─► claude_regfile_model
// The DUT may be the SV or the VHDL bridge (the runner's file list picks it). Clock 10 ns,
// reset 8 cycles (plus ctl.rst_req); the regfile's map / err_en / reg_err_clr come from
// if_err_uvm_ctl_if, its status and counters go back there every clock. Slave-side bus
// checks (p_bus_chk) report UVM errors.
// Parameters (set per run with -generic_top / -pvalue): DATA_W (8, 16, 32, 64), ADDR_W (1..10).

`timescale 1ns / 1ps

module tb_if_err_uvm_apb #(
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

  claude_apb_if_err #(.DATA_W(DATA_W), .ADDR_W(ADDR_W)) u_dut (
    .PCLK   (clk),
    .PRESETn(rst_n),
    .PSEL   (b.PSEL),
    .PENABLE(b.PENABLE),
    .PADDR  (b.PADDR[11:0]),
    .PWRITE (b.PWRITE),
    .PWDATA (b.PWDATA[DATA_W-1:0]),
    .PSTRB  (b.PSTRB[StrbW-1:0]),
    .PRDATA (rdata),
    .PREADY (b.PREADY),
    .PSLVERR(b.PSLVERR),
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
  assign b.PRDATA = rdata;   // zero-extended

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

  // Slave-side bus checks (the agent's monitor reports responses only). APB4: PREADY = 1 whenever PSEL (zero wait states); PSLVERR only in the ACCESS cycle.
  always @(posedge clk) begin : p_bus_chk
    if (rst_n === 1'b1) begin
      if (b.PSEL === 1'b1 && b.PREADY !== 1'b1)
        uvm_report_error("BUS", $sformatf("APB: PREADY %b with PSEL", b.PREADY));
      if (b.PSLVERR === 1'b1 && !(b.PSEL === 1'b1 && b.PENABLE === 1'b1))
        uvm_report_error("BUS", "APB: PSLVERR outside an ACCESS cycle");
    end
  end

  initial begin
    uvm_config_db #(virtual claude_uvm_bus_if)::set(null, "*", "vif", b);
    uvm_config_db #(virtual if_err_uvm_ctl_if)::set(null, "*", "iferr_ctl", ctl);
    uvm_config_db #(int unsigned)::set(null, "*", "DATA_W", DATA_W);
    uvm_config_db #(int unsigned)::set(null, "*", "ADDR_W", ADDR_W);
    uvm_config_db #(string)::set(null, "*", "PROTO", "apb");
    run_test();
  end

endmodule : tb_if_err_uvm_apb
