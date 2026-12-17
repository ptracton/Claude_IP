// sram_sb_agent.sv — Side-band agent: driver (power modes, clear, ECC
// injection, BIST start, BIST fault knob), monitor (requests, acks, done /
// status pulses) and sequencer. All on port A's clock.
// Side-band retrofit (2026-12-16): clear and ECC injection are CTRL register writes
// (sram_sb_if.reg_xfer); the driver sets EVT_EN = 0xF after reset so the evt_*_o
// outputs carry the done / status pulses. BIST start stays a pin.

`ifndef SRAM_SB_AGENT_SV
`define SRAM_SB_AGENT_SV

class sram_sb_driver extends uvm_driver #(sram_sb_item);
  `uvm_component_utils(sram_sb_driver)

  localparam int unsigned TMO = 50000;   // cycles to wait for an ack / done

  virtual sram_sb_if vif;
  sram_uvm_cfg       cfg;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db #(virtual sram_sb_if)::get(this, "", "sb_vif", vif)) begin
      `uvm_fatal("SBDRV", "no virtual interface (sb_vif)")
    end
    if (!uvm_config_db #(sram_uvm_cfg)::get(this, "", "cfg", cfg)) begin
      `uvm_fatal("SBDRV", "no sram_uvm_cfg (cfg)")
    end
  endfunction


  // Register write; an ERROR response is fatal.
  task reg_wr(input logic [11:0] a, input logic [31:0] d);
    logic [31:0] rd;
    logic        er;
    vif.reg_xfer(1'b1, a, d, rd, er);
    if (er !== 1'b0) `uvm_fatal("SBDRV", $sformatf("register write 0x%03h answered ERROR", a))
  endtask

  // Register-port sweep after reset (code coverage of the register port, sram_regfile
  // and claude_std_regs): the four sram registers, walking-one word addresses and the
  // standard block are read; all-ones then zeros are written to the same words except
  // CTRL (commands), STD_CTRL, IRQ_STATUS, IRQ_SET and EVT_EN, which keep their reset
  // values; each all-ones write is read back. Reserved words may answer ERROR
  // (STD_STAT.REG_ERR, cleared at the end). Then: CTRL strobes and the commands of
  // absent features, irq_o through IRQ_SET, ERR_EN = 0, SOFT_RST, and the
  // dbg_freeze_i / test_mode_i / bist_start_i pins (coverage decision 2026-12-17).
  task reg_sweep();
    logic [31:0] rd;
    logic        er;
    logic [11:0] a [$];
    for (int unsigned w = 0; w < 4; w++) a.push_back(12'(w * 4));
    for (int unsigned k = 2; k < 12; k++) a.push_back(12'(1 << k));
    for (int unsigned w = 12'hFC0; w <= 12'hFFC; w += 4) a.push_back(12'(w));
    foreach (a[i]) vif.reg_xfer(1'b0, a[i], '0, rd, er);
    foreach (a[i]) begin
      if (!(a[i] inside {12'h000, 12'hFCC, 12'hFD0, 12'hFD8, 12'hFE0})) begin
        vif.reg_xfer(1'b1, a[i], 32'hFFFF_FFFF, rd, er);
        vif.reg_xfer(1'b0, a[i], '0, rd, er);       // read back the writable bits
        vif.reg_xfer(1'b1, a[i], 32'h0000_0000, rd, er);
      end
    end
    reg_wr(12'hFF4, 32'hFFFF_FFFF);   // STD_STAT: clear REG_ERR
    // CTRL: command bits with their byte strobe low (no command), and a zero write.
    // BIST_START / ECC_INJ1 / ECC_INJ2 are written only where the feature is absent
    // (no effect there); CLR is left to the clear sequences (it changes the array).
    vif.reg_xfer_strb(1'b1, 12'h000, 32'hFFFF_FFFF, 4'h0, rd, er);
    reg_wr(12'h000, 32'h0);
    if (!cfg.bist) reg_wr(12'h000, 32'h2);
    if (!cfg.ecc)  reg_wr(12'h000, 32'h30);
    // Interrupt: IRQ_SET raises irq_o, W1C lowers it
    reg_wr(12'hFD4, 32'h1F);
    reg_wr(12'hFD8, 32'h1);
    repeat (3) @(posedge vif.clk);
    if (vif.irq !== 1'b1) `uvm_error("SBDRV", "irq_o not high after IRQ_SET")
    reg_wr(12'hFD0, 32'h1F);
    reg_wr(12'hFD4, 32'h0);
    // STD_CTRL.ERR_EN = 0: reserved read and write answer OKAY
    reg_wr(12'hFCC, 32'h1);
    vif.reg_xfer(1'b0, 12'h010, '0, rd, er);
    if (er !== 1'b0) `uvm_error("SBDRV", "reserved read with ERR_EN = 0 answered ERROR")
    vif.reg_xfer(1'b1, 12'h010, '0, rd, er);
    if (er !== 1'b0) `uvm_error("SBDRV", "reserved write with ERR_EN = 0 answered ERROR")
    reg_wr(12'hFCC, 32'h109);         // SOFT_RST (status only), ERR_EN / DBG_FREEZE_EN back
    reg_wr(12'hFF4, 32'hFFFF_FFFF);
    // dbg_freeze_i (no effect) and test_mode_i (while idle; idle_o reads 0 in test mode)
    vif.dbg_freeze <= 1'b1;
    repeat (2) @(posedge vif.clk);
    vif.dbg_freeze <= 1'b0;
    while (vif.busy !== 1'b0) @(posedge vif.clk);   // ECC builds: reset clear pass
    vif.test_mode  <= 1'b1;
    repeat (4) @(posedge vif.clk);
    if (vif.idle !== 1'b0) `uvm_error("SBDRV", "idle_o high in test mode")
    vif.test_mode  <= 1'b0;
    repeat (4) @(posedge vif.clk);
    if (!cfg.bist) begin              // bist_start_i: no effect without BIST
      vif.bist_start <= 1'b1;
      @(posedge vif.clk);
      vif.bist_start <= 1'b0;
      @(posedge vif.clk);
    end
  endtask

  task run_phase(uvm_phase phase);
    sram_sb_item it;
    int unsigned w;
    bit          seen;      // clr_done seen since the CTRL.CLR write began
    process      watcher;
    vif.idle_all();
    @(posedge vif.rst_n);
    @(posedge vif.clk);
    reg_sweep();
    reg_wr(12'hFE0, 32'hF);   // EVT_EN: every event output
    uvm_event_pool::get_global("sram_sb_ready").trigger();   // bus drivers may start
    forever begin
      seq_item_port.get_next_item(it);
      `uvm_info("SBDRV", it.convert2string(), UVM_MEDIUM)
      case (it.op)
        SbMode: begin
          vif.pwr_mode_req[2*it.dom +: 2] <= 2'(it.mode);
          @(posedge vif.clk);
          if (it.wait_done) begin
            w = 0;
            while (vif.pwr_mode_ack[2*it.dom +: 2] !== 2'(it.mode)) begin
              @(posedge vif.clk);
              if (++w > TMO) `uvm_fatal("SBDRV", $sformatf("no ack: %s", it.convert2string()))
            end
          end
        end
        SbClear: begin
          // Watch from before the write: a pass with every domain asleep ends at once
          seen = 1'b0;
          fork
            begin
              watcher = process::self();
              forever begin
                @(posedge vif.clk);
                if (vif.clr_done === 1'b1) seen = 1'b1;
              end
            end
          join_none
          reg_wr(12'h000, 32'h1);   // CTRL.CLR
          if (it.wait_done) begin
            w = 0;
            while (!seen) begin
              @(posedge vif.clk);
              if (++w > TMO) `uvm_fatal("SBDRV", "no clr_done")
            end
          end
          watcher.kill();
        end
        SbInject: begin
          reg_wr(12'h000, 32'(it.inj) << 4);   // CTRL.ECC_INJ1 / ECC_INJ2
          @(posedge vif.clk);                  // the core sees the pulse now
        end
        SbBist: begin
          vif.bist_start <= 1'b1;
          @(posedge vif.clk);
          vif.bist_start <= 1'b0;
          if (it.wait_done) begin
            w = 0;
            while (vif.bist_done !== 1'b1) begin
              @(posedge vif.clk);
              if (++w > 4 * TMO) `uvm_fatal("SBDRV", "no bist_done")
            end
          end
        end
        SbFault: begin
          vif.bf_addr = it.fault_addr;
          vif.bf_bit  = it.fault_bit;
          vif.bf_val  = it.fault_val;
          vif.bf_on   = it.fault_on;
        end
        SbWait: begin
          repeat (it.cycles) @(posedge vif.clk);
        end
        default: `uvm_fatal("SBDRV", "unknown op")
      endcase
      seq_item_port.item_done();
    end
  endtask

endclass : sram_sb_driver

class sram_sb_monitor extends uvm_monitor;
  `uvm_component_utils(sram_sb_monitor)

  virtual sram_sb_if vif;
  sram_uvm_cfg       cfg;

  uvm_analysis_port #(sram_sb_event) ap;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    ap = new("ap", this);
    if (!uvm_config_db #(virtual sram_sb_if)::get(this, "", "sb_vif", vif)) begin
      `uvm_fatal("SBMON", "no virtual interface (sb_vif)")
    end
    if (!uvm_config_db #(sram_uvm_cfg)::get(this, "", "cfg", cfg)) begin
      `uvm_fatal("SBMON", "no sram_uvm_cfg (cfg)")
    end
  endfunction

  function void send(sram_sb_ev_e k, int unsigned d = 0, int unsigned v = 0,
                     int unsigned o = 0);
    sram_sb_event e;
    e      = sram_sb_event::type_id::create("ev");
    e.kind = k;
    e.dom  = d;
    e.val  = v;
    e.old  = o;
    e.t    = $realtime;
    if (k == EvBistDone) begin
      e.fail      = (vif.bist_fail === 1'b1);
      e.fail_addr = vif.bist_fail_addr;
    end
    `uvm_info("SBMON", e.convert2string(), UVM_HIGH)
    ap.write(e);
  endfunction

  task run_phase(uvm_phase phase);
    logic [7:0] req_q;
    logic [7:0] ack_q;
    bit [63:0]  bf_q;        // {on, val, bit, word} as last reported
    bit [63:0]  bf_now;
    sram_sb_event e;
    req_q = '0;
    ack_q = '0;
    bf_q  = '0;
    @(posedge vif.rst_n);
    forever begin
      @(posedge vif.clk);
      if (vif.rst_n !== 1'b1) continue;
      // Requests first: they are inputs sampled at this edge.
      for (int unsigned d = 0; d < cfg.npd; d++) begin
        if (vif.pwr_mode_req[2*d +: 2] !== req_q[2*d +: 2]) begin
          send(EvReq, d, vif.pwr_mode_req[2*d +: 2], req_q[2*d +: 2]);
        end
      end
      if (vif.clr_req === 1'b1) send(EvClrReq);
      if (vif.bist_start === 1'b1) send(EvBistStart);
      if (vif.ecc_inj !== 2'b00) send(EvInj, 0, vif.ecc_inj);
      for (int unsigned d = 0; d < cfg.npd; d++) begin
        if (vif.pwr_mode_ack[2*d +: 2] !== ack_q[2*d +: 2]) begin
          send(EvAck, d, vif.pwr_mode_ack[2*d +: 2], ack_q[2*d +: 2]);
        end
      end
      if (vif.clr_done === 1'b1) send(EvClrDone);
      if (vif.bist_done === 1'b1) send(EvBistDone);
      if (vif.err_irq === 1'b1) send(EvIrq);
      if (vif.ecc_corr === 1'b1) send(EvCorr);
      if (vif.ecc_uncorr === 1'b1) send(EvUncorr);
      // Any change of the knob (off and on again with another bit or value can
      // happen between two edges, so compare all of it).
      bf_now = {vif.bf_on, vif.bf_val, 30'(vif.bf_bit), 32'(vif.bf_addr)};
      if (bf_now != bf_q) begin
        e      = sram_sb_event::type_id::create("ev");
        e.kind = EvFault;
        e.val  = vif.bf_on;
        e.dom  = vif.bf_addr;
        e.old  = vif.bf_bit;
        e.fail = vif.bf_val;
        e.t    = $realtime;
        ap.write(e);
        bf_q   = bf_now;
      end
      req_q = vif.pwr_mode_req;
      ack_q = vif.pwr_mode_ack;
    end
  endtask

endclass : sram_sb_monitor

class sram_sb_agent extends uvm_agent;
  `uvm_component_utils(sram_sb_agent)

  uvm_sequencer #(sram_sb_item) sqr;
  sram_sb_driver                drv;
  sram_sb_monitor               mon;

  function new(string name, uvm_component parent);
    super.new(name, parent);
  endfunction

  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    sqr = uvm_sequencer #(sram_sb_item)::type_id::create("sqr", this);
    drv = sram_sb_driver::type_id::create("drv", this);
    mon = sram_sb_monitor::type_id::create("mon", this);
  endfunction

  function void connect_phase(uvm_phase phase);
    drv.seq_item_port.connect(sqr.seq_item_export);
  endfunction

endclass : sram_sb_agent

`endif // SRAM_SB_AGENT_SV
