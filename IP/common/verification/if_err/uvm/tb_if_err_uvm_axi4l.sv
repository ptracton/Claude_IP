// tb_if_err_uvm_axi4l.sv — UVM testbench top for claude_axi4l_if_err (if_err_uvm_pkg).
//
// Generated layout shared by tb_if_err_uvm_{apb,ahb,axi4l,wb}.sv (edit all four alike):
//   claude_uvm_bus_if (AXI4-Lite) ─► claude_axi4l_if_err (DUT) ─ wr_* / rd_* ─► claude_regfile_model
// The DUT may be the SV or the VHDL bridge (the runner's file list picks it). Clock 10 ns,
// reset 8 cycles (plus ctl.rst_req); the regfile's map / err_en / reg_err_clr come from
// if_err_uvm_ctl_if, its status and counters go back there every clock. Slave-side bus
// checks (p_bus_chk) report UVM errors.
// AXI4-Lite only: the bridge holds AWREADY / WREADY / ARREADY high and keeps one transfer per
// channel (as claude_axi4l_if), while the shared agent keeps up to 4 requests per direction in
// flight. A bench shim (p_one_xfer) therefore withholds AWREADY / WREADY until the B handshake
// and ARREADY until the R handshake: one transfer per direction, as the bridge expects, seen
// by the agent as legal back-pressure (the shared agent is not changed).
// Parameters (set per run with -generic_top / -pvalue): DATA_W (8, 16, 32, 64), ADDR_W (1..10).

`timescale 1ns / 1ps

module tb_if_err_uvm_axi4l #(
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

  // One transfer per direction (see header): *_done = accepted, response not yet taken.
  logic aw_done, w_done, ar_done;
  logic d_awvalid, d_awready, d_wvalid, d_wready, d_arvalid, d_arready;

  always_ff @(posedge clk) begin : p_one_xfer
    if (!rst_n) begin
      aw_done <= 1'b0;
      w_done  <= 1'b0;
      ar_done <= 1'b0;
    end else begin
      if (b.BVALID && b.BREADY) begin
        aw_done <= 1'b0;
        w_done  <= 1'b0;
      end else begin
        if (b.AWVALID && b.AWREADY) aw_done <= 1'b1;
        if (b.WVALID && b.WREADY)   w_done  <= 1'b1;
      end
      if (b.RVALID && b.RREADY)        ar_done <= 1'b0;
      else if (b.ARVALID && b.ARREADY) ar_done <= 1'b1;
    end
  end

  assign d_awvalid = b.AWVALID & ~aw_done;
  assign b.AWREADY = d_awready & ~aw_done;
  assign d_wvalid  = b.WVALID & ~w_done;
  assign b.WREADY  = d_wready & ~w_done;
  assign d_arvalid = b.ARVALID & ~ar_done;
  assign b.ARREADY = d_arready & ~ar_done;

  claude_axi4l_if_err #(.DATA_W(DATA_W), .ADDR_W(ADDR_W)) u_dut (
    .ACLK   (clk),
    .ARESETn(rst_n),
    .AWVALID(d_awvalid),
    .AWREADY(d_awready),
    .AWADDR (b.AWADDR[11:0]),
    .WVALID (d_wvalid),
    .WREADY (d_wready),
    .WDATA  (b.WDATA[DATA_W-1:0]),
    .WSTRB  (b.WSTRB[StrbW-1:0]),
    .BVALID (b.BVALID),
    .BREADY (b.BREADY),
    .BRESP  (b.BRESP),
    .ARVALID(d_arvalid),
    .ARREADY(d_arready),
    .ARADDR (b.ARADDR[11:0]),
    .RVALID (b.RVALID),
    .RREADY (b.RREADY),
    .RDATA  (rdata),
    .RRESP  (b.RRESP),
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
  assign b.RDATA = rdata;   // zero-extended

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

  // Slave-side bus checks (the agent's monitor reports responses only). AXI4-Lite: BRESP / RRESP only OKAY or SLVERR while valid; BVALID / RVALID never X.
  always @(posedge clk) begin : p_bus_chk
    if (rst_n === 1'b1) begin
      if ($isunknown(b.BVALID) || $isunknown(b.RVALID))
        uvm_report_error("BUS", "AXI: BVALID / RVALID unknown");
      if (b.BVALID === 1'b1 && !(b.BRESP === 2'b00 || b.BRESP === 2'b10))
        uvm_report_error("BUS", $sformatf("AXI: BRESP %b", b.BRESP));
      if (b.RVALID === 1'b1 && !(b.RRESP === 2'b00 || b.RRESP === 2'b10))
        uvm_report_error("BUS", $sformatf("AXI: RRESP %b", b.RRESP));
    end
  end

  initial begin
    uvm_config_db #(virtual claude_uvm_bus_if)::set(null, "*", "vif", b);
    uvm_config_db #(virtual if_err_uvm_ctl_if)::set(null, "*", "iferr_ctl", ctl);
    uvm_config_db #(int unsigned)::set(null, "*", "DATA_W", DATA_W);
    uvm_config_db #(int unsigned)::set(null, "*", "ADDR_W", ADDR_W);
    uvm_config_db #(string)::set(null, "*", "PROTO", "axi4l");
    run_test();
  end

endmodule : tb_if_err_uvm_axi4l
