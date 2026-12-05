// if_err_uvm_pkg.sv — UVM environment and tests for the error-capable bridges
// claude_<proto>_if_err (spec .agents/IP_SPEC_if_err.md, "Verification plan / UVM").
//
// Benches tb_if_err_uvm_<proto>.sv, one per protocol:
//
//   bus agent (claude_uvm_bus_pkg) ─ APB4 / AHB-Lite / AXI4-Lite / WB ─► claude_<proto>_if_err
//     (DUT, SV or VHDL) ─ wr_* / rd_* ─► claude_regfile_model (map, err_en; if_err_uvm_ctl_if)
//        mon (one item per transfer) ─► scoreboard + coverage
//
// Every transfer is a single full-width access (the bridges ignore HSIZE) with random write
// strobes, at word address idx * 4 (the bridges decode ADDR[ADDR_W+1:2] whatever DATA_W);
// APB / AHB / Wishbone also set random bits above the decoded field (aliases of the same word;
// AXI does not, as the agent's same-word read / write ordering compares full addresses).
// The AXI bridge holds AWREADY / WREADY / ARREADY high and keeps one transfer per channel
// (as claude_axi4l_if); the AXI top's shim (p_one_xfer) withholds the READYs until the
// response, so the agent's queued requests (up to 4 per direction) see legal back-pressure;
// reads and writes still overlap.
//
// Scoreboard: a shadow of the regfile (reset values as claude_regfile_model's init_word) and
// the test's map / err_en. Per transfer: response = bad access & err_en, where bad = write to
// RO / unmapped or read of WO / unmapped; bad writes are dropped, good writes update the
// shadow on their strobes; reads compared on the whole word (a bad read returns 0 whatever
// err_en is; AHB bad reads not compared, as HRDATA is defined only in the first ERROR cycle).
// At every check point: the model's write / read / bad counts equal the scoreboard's, the
// sticky reg_err equals the prediction, and the model counted no access-bus rule violation.
// End of every test: the map set all RW and every word read back. Slave-side bus rules the
// monitor does not see (Wishbone ACK_O with ERR_O, AHB two-cycle ERROR, AXI response codes,
// APB PREADY / PSLVERR) are checked in each top (p_bus_chk).
// Coverage: direction x word class (RW / RO / WO / unmapped) x err_en, and response of the
// previous transfer x response of this one (an error next to an OKAY transfer, both orders,
// and two errors in a row); the random test requires every bin.
//
// Tests (each prints TEST PASSED / TEST FAILED):
//   iferr_random_test   random maps, err_en on / off by round, random idle cycles, reg_err cleared
//   iferr_error_test    maps mostly bad, err_en on / off / on, no idle cycles
//   iferr_b2b_test      back to back (no idle), every word class present
//   iferr_reset_test    reset between traffic rounds (bus idle, after errors): reset values,
//                       counters and reg_err restart

package if_err_uvm_pkg;

  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import claude_uvm_bus_pkg::*;

  localparam logic [1:0] MAP_RW = 2'b00;
  localparam logic [1:0] MAP_RO = 2'b01;
  localparam logic [1:0] MAP_WO = 2'b10;
  localparam logic [1:0] MAP_UN = 2'b11;

  class iferr_bench extends uvm_object;
    `uvm_object_utils(iferr_bench)

    string       proto;
    int unsigned dw;
    int unsigned aw;

    function new(string name = "iferr_bench");
      super.new(name);
    endfunction

    function int unsigned words();
      return 1 << aw;
    endfunction

    function int unsigned max_size();
      return (dw > 8) ? $clog2(dw / 8) : 0;
    endfunction

    // Byte address of word idx; with alias, random bits above the decoded field
    // (ADDR[ADDR_W+1:2]) up to bit 15 (the bridges take ADDR[11:0]).
    function logic [31:0] addr_of(int unsigned idx, bit alias_ok);
      logic [31:0] a;
      a = 32'(idx) << 2;
      if (alias_ok && proto != "axi4l" && aw + 2 < 16) begin
        a = a | ((32'($urandom()) << (aw + 2)) & 32'h0000_FFFF);
      end
      return a;
    endfunction

    function int unsigned idx_of(logic [31:0] a);
      return (a >> 2) & (words() - 1);
    endfunction

    function logic [63:0] mask();
      return (dw >= 64) ? '1 : ((64'h1 << dw) - 1);
    endfunction

    // claude_regfile_model reset value: byte b of word a = (37a + 101b + 90) mod 256.
    function logic [63:0] init_word(int unsigned a);
      logic [63:0] w;
      w = '0;
      for (int unsigned b = 0; b < dw / 8; b++) w[8 * b +: 8] = 8'((37 * a + 101 * b + 90) % 256);
      return w;
    endfunction
  endclass

  // -------------------------------------------------------------------------
  // Sequences
  // -------------------------------------------------------------------------
  class iferr_base_seq extends uvm_sequence #(claude_uvm_bus_item);
    `uvm_object_utils(iferr_base_seq)

    iferr_bench  bench;
    int unsigned max_idle  = 3;
    int unsigned p_sparse  = 25;   // % of writes with a random strobe subset
    int unsigned p_alias   = 25;   // % of addresses with random bits above the decoded field

    function new(string name = "iferr_base_seq");
      super.new(name);
    endfunction

    function bit [7:0] strobes();
      bit [7:0] all, s;
      all = (bench.dw >= 64) ? 8'hFF : 8'((1 << (bench.dw / 8)) - 1);
      if ($urandom_range(99, 0) >= p_sparse) return all;
      s = 8'h00;
      while (s == 8'h00) begin
        for (int b = 0; b < 8; b++) s[b] = all[b] && ($urandom_range(1, 0) == 1);
      end
      return s;
    endfunction

    task req(bit we, int unsigned idx);
      claude_uvm_bus_item it;
      it = claude_uvm_bus_item::type_id::create("it");
      start_item(it);
      it.we       = we;
      it.addr     = bench.addr_of(idx, $urandom_range(99, 0) < p_alias);
      it.size     = bench.max_size();
      it.max_size = bench.max_size();
      it.strb     = we ? strobes() : 8'h00;
      it.kind     = BurstSingle;
      it.beats    = 1;
      it.wdata    = new [1];
      it.busy     = new [1];
      it.wdata[0] = {$urandom(), $urandom()};
      it.busy[0]  = 0;
      it.idle     = (max_idle == 0) ? 0 : $urandom_range(max_idle, 0);
      finish_item(it);
    endtask
  endclass

  class iferr_rand_seq extends iferr_base_seq;
    `uvm_object_utils(iferr_rand_seq)

    int unsigned n       = 300;
    int unsigned p_write = 50;

    function new(string name = "iferr_rand_seq");
      super.new(name);
    endfunction

    task body();
      for (int unsigned k = 0; k < n; k++) begin
        req($urandom_range(99, 0) < p_write, $urandom_range(bench.words() - 1, 0));
      end
    endtask
  endclass

  // Read every word once, in order, no idle cycles.
  class iferr_sweep_seq extends iferr_base_seq;
    `uvm_object_utils(iferr_sweep_seq)

    function new(string name = "iferr_sweep_seq");
      super.new(name);
    endfunction

    task body();
      for (int unsigned k = 0; k < bench.words(); k++) req(1'b0, k);
    endtask
  endclass

  // -------------------------------------------------------------------------
  // Scoreboard and coverage
  // -------------------------------------------------------------------------
  class iferr_scoreboard extends uvm_subscriber #(claude_uvm_bus_item);
    `uvm_component_utils(iferr_scoreboard)

    iferr_bench               bench;
    virtual if_err_uvm_ctl_if ctl;
    logic [63:0]              shadow [1024];
    // since the last reset (compared with the model's counters)
    int unsigned              n_wr, n_rd, n_wr_bad, n_rd_bad;
    bit                       reg_err_pred;
    bit                       prev_err;
    // whole test
    int unsigned              n_xfer, n_err, n_checked;
    int unsigned              hits_cls [2][4][2];   // we x class x err_en
    int unsigned              hits_nb  [2][2];      // previous err x this err

    covergroup cg with function sample(bit we, int unsigned cls, bit en, bit err, bit prv);
      option.per_instance = 1;
      cp_we:  coverpoint we;
      cp_cls: coverpoint cls {
        bins rw = {0};
        bins ro = {1};
        bins wo = {2};
        bins un = {3};
      }
      cp_en:  coverpoint en;
      cp_err: coverpoint err;
      cp_prv: coverpoint prv;
      x_we_cls_en: cross cp_we, cp_cls, cp_en;
      x_neighbour: cross cp_prv, cp_err;
    endgroup

    function new(string name, uvm_component parent);
      super.new(name, parent);
      cg = new();
    endfunction

    function void reset_state();
      for (int unsigned k = 0; k < 1024; k++) shadow[k] = bench.init_word(k);
      n_wr         = 0;
      n_rd         = 0;
      n_wr_bad     = 0;
      n_rd_bad     = 0;
      reg_err_pred = 1'b0;
      prev_err     = 1'b0;
    endfunction

    function void write(claude_uvm_bus_item t);
      int unsigned idx;
      logic [1:0]  cls;
      bit          bad, en, e;
      logic [63:0] exp_d, got_d;
      idx = bench.idx_of(t.addr);
      cls = ctl.map[2 * idx +: 2];
      en  = (ctl.err_en === 1'b1);
      bad = t.we ? (cls == MAP_RO || cls == MAP_UN) : (cls == MAP_WO || cls == MAP_UN);
      e   = bad && en;
      n_xfer++;
      if (t.err) n_err++;
      cg.sample(t.we, cls, en, t.err, prev_err);
      hits_cls[t.we][cls][en]++;
      hits_nb[prev_err][t.err]++;
      prev_err = t.err;
      if (t.we) begin
        n_wr++;
        if (bad) n_wr_bad++;
      end else begin
        n_rd++;
        if (bad) n_rd_bad++;
      end
      if (bad) reg_err_pred = 1'b1;
      if (t.err !== e) begin
        `uvm_error("SCB", $sformatf("word %0d class %0d err_en %0b: response err %0b, expected %0b: %s",
                                    idx, cls, en, t.err, e, t.convert2string()))
      end
      if (t.we) begin
        if (!bad) begin
          for (int b = 0; b < bench.dw / 8; b++) begin
            if (t.be[b]) shadow[idx][8 * b +: 8] = t.wdata[0][8 * b +: 8];
          end
        end
        n_checked++;
        return;
      end
      if (bad && bench.proto == "ahb") return;
      exp_d = bad ? 64'h0 : (shadow[idx] & bench.mask());
      got_d = t.rdata & bench.mask();
      if (got_d !== exp_d) begin
        `uvm_error("SCB", $sformatf("word %0d class %0d: read 0x%0h, expected 0x%0h: %s", idx, cls,
                                    got_d, exp_d, t.convert2string()))
      end
      n_checked++;
    endfunction

    function int unsigned missing_bins();
      int unsigned m;
      m = 0;
      for (int we = 0; we < 2; we++)
        for (int c = 0; c < 4; c++)
          for (int en = 0; en < 2; en++)
            if (hits_cls[we][c][en] == 0) m++;
      for (int p = 0; p < 2; p++)
        for (int e = 0; e < 2; e++)
          if (hits_nb[p][e] == 0) m++;
      return m;
    endfunction

    function void report_phase(uvm_phase phase);
      `uvm_info("SCB", $sformatf("%s DATA_W %0d ADDR_W %0d: %0d transfers, %0d errors, %0d checked, coverage %0.1f %%, missing bins %0d",
                                 bench.proto, bench.dw, bench.aw, n_xfer, n_err, n_checked,
                                 cg.get_inst_coverage(), missing_bins()), UVM_NONE)
    endfunction
  endclass

  // -------------------------------------------------------------------------
  // Environment
  // -------------------------------------------------------------------------
  class iferr_env extends uvm_env;
    `uvm_component_utils(iferr_env)

    claude_uvm_bus_agent      agt;
    iferr_scoreboard          scb;
    claude_uvm_bus_cfg        cfg;
    iferr_bench               bench;
    virtual claude_uvm_bus_if vif;
    virtual if_err_uvm_ctl_if ctl;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      int unsigned dw, aw;
      string       proto;
      super.build_phase(phase);
      if (!uvm_config_db #(virtual claude_uvm_bus_if)::get(this, "", "vif", vif) ||
          !uvm_config_db #(virtual if_err_uvm_ctl_if)::get(this, "", "iferr_ctl", ctl)) begin
        `uvm_fatal("ENV", "virtual interfaces not set")
      end
      void'(uvm_config_db #(int unsigned)::get(this, "", "DATA_W", dw));
      void'(uvm_config_db #(int unsigned)::get(this, "", "ADDR_W", aw));
      void'(uvm_config_db #(string)::get(this, "", "PROTO", proto));
      bench       = iferr_bench::type_id::create("bench");
      bench.dw    = dw;
      bench.aw    = aw;
      bench.proto = proto;
      cfg         = claude_uvm_bus_cfg::type_id::create("cfg");
      cfg.proto   = proto;
      cfg.width   = '{dw, dw};
      cfg.stride  = '{4, 4};          // word address = ADDR[ADDR_W+1:2] at every DATA_W
      uvm_config_db #(claude_uvm_bus_cfg)::set(this, "*", "cfg", cfg);
      agt = claude_uvm_bus_agent::type_id::create("agt", this);
      scb = iferr_scoreboard::type_id::create("scb", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      agt.mon.ap.connect(scb.analysis_export);
      scb.bench = bench;
      scb.ctl   = ctl;
      scb.reset_state();
    endfunction
  endclass

  // -------------------------------------------------------------------------
  // Tests
  // -------------------------------------------------------------------------
  class iferr_base_test extends uvm_test;
    `uvm_component_utils(iferr_base_test)

    iferr_env env;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      env = iferr_env::type_id::create("env", this);
    endfunction

    task idle(int unsigned n = 3);
      env.agt.sqr.wait_idle();
      repeat (n) @(posedge env.vif.clk);
    endtask

    // New map (bus idle): each word RW with probability p_rw %, else RO / WO / unmapped
    // evenly; with rot >= 0, words k = 0..3 (as far as they exist) get class (k + rot) % 4.
    task set_map(int unsigned p_rw, bit en, int rot = -1);
      logic [2047:0] m;
      idle();
      m = '0;
      for (int unsigned k = 0; k < env.bench.words(); k++) begin
        if ($urandom_range(99, 0) >= p_rw) m[2 * k +: 2] = 2'($urandom_range(3, 1));
        if (rot >= 0 && k < 4) m[2 * k +: 2] = 2'((int'(k) + rot) % 4);
      end
      env.ctl.map    <= m;
      env.ctl.err_en <= en;
      repeat (2) @(posedge env.vif.clk);
    endtask

    task set_err_en(bit en);
      idle();
      env.ctl.err_en <= en;
      repeat (2) @(posedge env.vif.clk);
    endtask

    // Counters, sticky reg_err and model rule checks against the scoreboard (bus idle).
    task check_status(string where);
      idle();
      if (env.ctl.n_wr != env.scb.n_wr || env.ctl.n_rd != env.scb.n_rd ||
          env.ctl.n_wr_bad != env.scb.n_wr_bad || env.ctl.n_rd_bad != env.scb.n_rd_bad) begin
        `uvm_error("CNT", $sformatf("%s: model wr %0d rd %0d wr_bad %0d rd_bad %0d, scoreboard %0d %0d %0d %0d",
                                    where, env.ctl.n_wr, env.ctl.n_rd, env.ctl.n_wr_bad,
                                    env.ctl.n_rd_bad, env.scb.n_wr, env.scb.n_rd,
                                    env.scb.n_wr_bad, env.scb.n_rd_bad))
      end
      if (env.ctl.reg_err !== env.scb.reg_err_pred) begin
        `uvm_error("REGERR", $sformatf("%s: reg_err %b, expected %b", where, env.ctl.reg_err,
                                       env.scb.reg_err_pred))
      end
      if (env.ctl.proto_errors != 0) begin
        `uvm_error("RF", $sformatf("%s: claude_regfile_model counted %0d access-bus rule violations",
                                   where, env.ctl.proto_errors))
      end
    endtask

    task clear_reg_err();
      idle();
      env.ctl.reg_err_clr <= 1'b1;
      @(posedge env.vif.clk);
      env.ctl.reg_err_clr <= 1'b0;
      @(posedge env.vif.clk);
      env.scb.reg_err_pred = 1'b0;
    endtask

    // Reset with the bus idle (the agent does not restart a transfer cut by reset).
    task do_reset();
      idle();
      env.ctl.rst_req <= 1'b1;
      repeat (3) @(posedge env.vif.clk);
      env.scb.reset_state();
      env.ctl.rst_req <= 1'b0;
      repeat (3) @(posedge env.vif.clk);
    endtask

    task run_rand(int unsigned n, int unsigned max_idle = 3, int unsigned p_write = 50);
      iferr_rand_seq seq;
      seq          = iferr_rand_seq::type_id::create("seq");
      seq.bench    = env.bench;
      seq.n        = n;
      seq.max_idle = max_idle;
      seq.p_write  = p_write;
      seq.start(env.agt.sqr);
      env.agt.sqr.wait_idle();
    endtask

    task sweep();
      iferr_sweep_seq seq;
      seq          = iferr_sweep_seq::type_id::create("sweep");
      seq.bench    = env.bench;
      seq.max_idle = 0;
      seq.start(env.agt.sqr);
      env.agt.sqr.wait_idle();
    endtask

    virtual task traffic();
    endtask

    task run_phase(uvm_phase phase);
      phase.raise_objection(this);
      wait (env.vif.rst_n === 1'b1);
      repeat (3) @(posedge env.vif.clk);
      traffic();
      check_status("end of traffic");
      set_map(100, 1'b1);      // all RW: read every word back
      sweep();
      check_status("read-back");
      phase.drop_objection(this);
    endtask

    function void check_phase(uvm_phase phase);
      if (env.scb.n_checked == 0) `uvm_error("SCB", "no transfer checked")
    endfunction

    function void report_phase(uvm_phase phase);
      uvm_report_server srv;
      int unsigned      n_bad;
      srv   = uvm_report_server::get_server();
      n_bad = srv.get_severity_count(UVM_ERROR) + srv.get_severity_count(UVM_FATAL);
      if (n_bad == 0) $display("TEST PASSED: %s", get_type_name());
      else            $display("TEST FAILED: %s (%0d errors)", get_type_name(), n_bad);
    endfunction
  endclass

  class iferr_random_test extends iferr_base_test;
    `uvm_component_utils(iferr_random_test)

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task traffic();
      for (int k = 0; k < 8; k++) begin
        set_map(k % 4 * 20 + 20, k % 2 == 0, k / 2);   // err_en on / off, every rotation
        run_rand(300, k % 4);
        check_status($sformatf("round %0d", k));
        if (k % 2 == 1) clear_reg_err();
      end
    endtask

    function void check_phase(uvm_phase phase);
      super.check_phase(phase);
      if (env.scb.missing_bins() != 0) begin
        `uvm_error("COV", $sformatf("%0d direction x class x err_en / neighbour bins never hit",
                                    env.scb.missing_bins()))
      end
    endfunction
  endclass

  class iferr_error_test extends iferr_base_test;
    `uvm_component_utils(iferr_error_test)

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task traffic();
      set_map(10, 1'b1, 0);
      run_rand(600, 0);
      check_status("err_en on");
      set_err_en(1'b0);
      run_rand(300, 0);
      check_status("err_en off");
      clear_reg_err();
      set_err_en(1'b1);
      set_map(30, 1'b1);
      run_rand(400, 1);
    endtask
  endclass

  class iferr_b2b_test extends iferr_base_test;
    `uvm_component_utils(iferr_b2b_test)

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task traffic();
      set_map(40, 1'b1, 0);
      run_rand(1500, 0);
      check_status("b2b");
      set_map(40, 1'b1, 2);
      run_rand(500, 0, 80);
    endtask
  endclass

  class iferr_reset_test extends iferr_base_test;
    `uvm_component_utils(iferr_reset_test)

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task traffic();
      for (int k = 0; k < 4; k++) begin
        set_map(30, 1'b1, k);
        run_rand(200, k % 2, 70);
        check_status($sformatf("before reset %0d", k));
        do_reset();
        check_status($sformatf("after reset %0d", k));   // counters 0, reg_err 0
        set_map(100, 1'b1);
        sweep();                                         // reset values
        check_status($sformatf("reset values %0d", k));
      end
    endtask
  endclass

endpackage : if_err_uvm_pkg
