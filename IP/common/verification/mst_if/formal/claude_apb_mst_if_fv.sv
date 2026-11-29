// claude_apb_mst_if_fv.sv — Formal harness for claude_apb_mst_if (bound into it).
//
// Every port is an input (bind-friendly, SV and VHDL). Roles are the mirror
// image of claude_apb_mem_if_fv: the solver plays a legal initiator on mem_*
// (claude_mem_fv INITIATOR_IS_DUT=0, plus rules 6-9 in claude_mst_xfer_fv)
// and a legal APB4 slave (claude_apb_fv MASTER_IS_ENV=0). The adapter must
// obey the memory-bus target rules and the APB4 master rules, and issue every
// request as exactly one APB transfer with the request's fields
// (claude_mst_xfer_fv plus the field checks below).
//
// Parameters come from the bind (generated claude_mst_if_fv_cfg.svh): an SV
// bind cannot see VHDL generics.

module claude_apb_mst_if_fv #(
  parameter int unsigned DATA_W   = 32,
  parameter int unsigned ADDR_W   = 32,
  parameter int unsigned BUS_WAIT = 2    // PREADY bound (slave, assumed)
) (
  input  logic                  PCLK,
  input  logic                  PRESETn,
  input  logic                  PSEL,
  input  logic                  PENABLE,
  input  logic [ADDR_W-1:0]     PADDR,
  input  logic                  PWRITE,
  input  logic [DATA_W-1:0]     PWDATA,
  input  logic [DATA_W/8-1:0]   PSTRB,
  input  logic [2:0]            PPROT,
  input  logic [DATA_W-1:0]     PRDATA,
  input  logic                  PREADY,
  input  logic                  PSLVERR,
  input  logic                  mem_req_i,
  input  logic                  mem_gnt_o,
  input  logic                  mem_we_i,
  input  logic [ADDR_W-1:0]     mem_addr_i,
  input  logic [DATA_W/8-1:0]   mem_be_i,
  input  logic [DATA_W-1:0]     mem_wdata_i,
  input  logic [2:0]            mem_prot_i,
  input  logic                  mem_rvalid_o,
  input  logic [DATA_W-1:0]     mem_rdata_o,
  input  logic                  mem_err_o
);

  localparam int unsigned StrbW    = DATA_W / 8;
  localparam int unsigned ObsW     = 4;               // observer word address (unused)
  // hs, SETUP, ACCESS + BUS_WAIT wait states, then mem_rvalid_o
  localparam int unsigned MEM_WAIT = BUS_WAIT + 3;

  logic rst;
  assign rst = ~PRESETn;

  logic                obs_wr_vld, obs_wr_busy, obs_rd_req, obs_rd_vld;
  logic [ObsW-1:0]     obs_wr_addr, obs_rd_addr;
  logic [DATA_W-1:0]   obs_wr_data, obs_rd_data;
  logic [StrbW-1:0]    obs_wr_strb;
  logic                mem_outstanding;

  claude_apb_fv #(
    .DATA_W       (DATA_W),
    .ADDR_W       (ObsW),
    .PADDR_W      (ADDR_W),
    .MASTER_IS_ENV(1'b0),
    .MAX_WAIT     (BUS_WAIT)
  ) u_bus (
    .PCLK       (PCLK),
    .PRESETn    (PRESETn),
    .PSEL       (PSEL),
    .PENABLE    (PENABLE),
    .PADDR      (PADDR),
    .PWRITE     (PWRITE),
    .PWDATA     (PWDATA),
    .PSTRB      (PSTRB),
    .PRDATA     (PRDATA),
    .PREADY     (PREADY),
    .PSLVERR    (PSLVERR),
    .obs_wr_vld (obs_wr_vld),
    .obs_wr_addr(obs_wr_addr),
    .obs_wr_data(obs_wr_data),
    .obs_wr_strb(obs_wr_strb),
    .obs_wr_busy(obs_wr_busy),
    .obs_rd_req (obs_rd_req),
    .obs_rd_vld (obs_rd_vld),
    .obs_rd_addr(obs_rd_addr),
    .obs_rd_data(obs_rd_data)
  );

  claude_mem_fv #(
    .DATA_W          (DATA_W),
    .ADDR_W          (ADDR_W),
    .INITIATOR_IS_DUT(1'b0),
    .MAX_WAIT        (MEM_WAIT)
  ) u_mem (
    .clk        (PCLK),
    .rst        (rst),
    .mem_req    (mem_req_i),
    .mem_gnt    (mem_gnt_o),
    .mem_we     (mem_we_i),
    .mem_addr   (mem_addr_i),
    .mem_be     (mem_be_i),
    .mem_wdata  (mem_wdata_i),
    .mem_rvalid (mem_rvalid_o),
    .mem_rdata  (mem_rdata_o),
    .mem_err    (mem_err_o),
    .outstanding(mem_outstanding)
  );

  logic                cap_vld, cap_we, cap_nobus, started, done;
  logic [ADDR_W-1:0]   cap_addr;
  logic [StrbW-1:0]    cap_be;
  logic [DATA_W-1:0]   cap_wdata;
  logic [2:0]          cap_prot;
  logic [DATA_W-1:0]   be_mask;

  claude_mst_xfer_fv #(
    .DATA_W(DATA_W),
    .ADDR_W(ADDR_W)
  ) u_xfer (
    .clk       (PCLK),
    .rst       (rst),
    .mem_req   (mem_req_i),
    .mem_gnt   (mem_gnt_o),
    .mem_we    (mem_we_i),
    .mem_addr  (mem_addr_i),
    .mem_be    (mem_be_i),
    .mem_wdata (mem_wdata_i),
    .mem_prot  (mem_prot_i),
    .mem_rvalid(mem_rvalid_o),
    .mem_rdata (mem_rdata_o),
    .mem_err   (mem_err_o),
    .req_nobus (1'b0),
    .bus_busy  (PSEL),
    .bus_start (PSEL && !PENABLE),
    .bus_done  (PSEL && PENABLE && PREADY),
    .bus_rdata (PRDATA),
    .bus_err   (PSLVERR),
    .cap_vld   (cap_vld),
    .cap_we    (cap_we),
    .cap_addr  (cap_addr),
    .cap_be    (cap_be),
    .cap_wdata (cap_wdata),
    .cap_prot  (cap_prot),
    .cap_nobus (cap_nobus),
    .started   (started),
    .done      (done)
  );

  always_comb begin
    for (int b = 0; b < StrbW; b++) be_mask[8*b +: 8] = {8{cap_be[b]}};
  end

  default clocking cb @(posedge PCLK); endclocking
  default disable iff (rst);

  // Field mapping, in every cycle of the transfer (implies SETUP-to-ACCESS and
  // wait-state stability of PPROT, which claude_apb_fv does not check).
  a_paddr:  assert property (PSEL |-> (PADDR == cap_addr));
  a_pwrite: assert property (PSEL |-> (PWRITE == cap_we));
  a_pprot:  assert property (PSEL |-> (PPROT == cap_prot));
  a_pstrb:  assert property (PSEL |-> (PSTRB == (cap_we ? cap_be : '0)));
  a_pwdata: assert property ((PSEL && PWRITE) |-> (((PWDATA ^ cap_wdata) & be_mask) == '0));

  // Spec latency with a zero-wait slave: response in cycle 3 after the handshake.
  c_zero_wait: cover property ((mem_req_i && mem_gnt_o) ##1 PSEL ##1 (PENABLE && PREADY)
                               ##1 mem_rvalid_o);
  c_wait_state: cover property (PSEL && PENABLE && !PREADY);

endmodule : claude_apb_mst_if_fv
