// mst_if_uvm_pkg.sv — UVM environment and tests for the master adapters claude_<proto>_mst_if.
//
// Spec: .agents/IP_SPEC_mem_bus.md ("Initiator side"). Benches: tb_mst_if_uvm_<proto>.sv, one
// per protocol, all built the same way:
//
//   mem agent ─ mem_* ─► claude_<proto>_mst_if (DUT, SV or VHDL) ─ bus ─► claude_<proto>_mem_if
//      (claude_uvm_mem_pkg)                                              ─ mem_* ─► claude_mem_model
//        mon ─► scoreboard (reference memory) + coverage
//
// The slave adapter and claude_mem_model are the signed-off ones; the model's delays and
// error range are set by the tests through claude_uvm_ctl_if, and its rule-violation count
// (the slave adapter as an initiator) must stay 0. Bus-protocol rules on the DUT's master
// side are proven by formal (mst_if/formal) and checked by the directed benches' monitors;
// here every transfer is checked end to end against the reference memory.
//
// Scoreboard: 1024-word reference memory indexed like claude_mem_model (OffW + 10 address
// bits; the model wraps above), compared with the whole model through its backdoor at the
// end of every test; predicted mem_err = address in the error range, or a write
// whose byte enables are not a naturally aligned block on an adapter without sparse writes
// (AHB-Lite with HAS_HWSTRB = 0, initiator rule 8). Errored writes are dropped; reads are
// compared on the enabled lanes.
//
// Tests: mst_rw_test, mst_random_test (coverage gate), mst_error_test, mst_stall_test,
// mst_b2b_test. Each prints TEST PASSED / TEST FAILED.

package mst_if_uvm_pkg;

  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import claude_uvm_mem_pkg::*;

  localparam int unsigned REF_WORDS = 1024;
  localparam int unsigned IDX_W     = 10;
  localparam int unsigned N_SIZE    = 5;      // coverage size bins: 1, 2, 4, 8 bytes, sparse

  // -------------------------------------------------------------------------
  // Shared knowledge of the bench (set by the env from uvm_config_db)
  // -------------------------------------------------------------------------
  class mst_bench extends uvm_object;
    `uvm_object_utils(mst_bench)

    int unsigned dw;
    int unsigned aw;
    bit          sparse_ok;
    string       proto;
    logic [63:0] err_bit;      // address bit that selects the model's error range

    function new(string name = "mst_bench");
      super.new(name);
    endfunction

    function int unsigned sw();
      return dw / 8;
    endfunction

    function int unsigned off_w();
      return (sw() > 1) ? $clog2(sw()) : 0;
    endfunction

    function int unsigned max_size();       // log2 of the bus width in bytes
      return off_w();
    endfunction

    // A naturally aligned power-of-two block of lanes (rule 7)?
    function bit aligned(logic [MAX_SW-1:0] be);
      int unsigned lo, n;
      bit          gap, ok;
      lo = MAX_SW; n = 0; gap = 1'b0; ok = 1'b1;
      for (int b = 0; b < sw(); b++) begin
        if (be[b]) begin
          if (lo == MAX_SW) lo = b;
          if (gap) ok = 1'b0;
          n++;
        end else if (lo != MAX_SW) begin
          gap = 1'b1;
        end
      end
      if (n == 0 || (n & (n - 1)) != 0 || (lo % n) != 0) ok = 1'b0;
      return ok;
    endfunction

    function int unsigned size_bin(logic [MAX_SW-1:0] be);
      int unsigned n;
      if (!aligned(be)) return N_SIZE - 1;
      n = $countones(be);
      return $clog2(n);
    endfunction

    function int unsigned ref_idx(logic [MAX_AW-1:0] a);
      return int'((a >> off_w()) & (REF_WORDS - 1));
    endfunction
  endclass

  // -------------------------------------------------------------------------
  // Sequences
  // -------------------------------------------------------------------------
  class mst_base_seq extends uvm_sequence #(claude_uvm_mem_item);
    `uvm_object_utils(mst_base_seq)

    mst_bench bench;

    function new(string name = "mst_base_seq");
      super.new(name);
    endfunction

    // One transfer: word index, byte enables, write or read, error-range address or not.
    task xfer(bit we, int unsigned idx, logic [MAX_SW-1:0] be, bit to_err,
              logic [MAX_AW-1:0] high = '0);
      claude_uvm_mem_item it;
      logic [MAX_AW-1:0]  a;
      it = claude_uvm_mem_item::type_id::create("it");
      start_item(it);
      // Address bits above the storage (the model wraps there) exercise the address path;
      // the error bit and everything above the bus address width stay clear unless asked.
      a = (high & (bench.err_bit - 1)) & ~((64'(REF_WORDS) << bench.off_w()) - 1);
      a = a | (64'(idx % REF_WORDS) << bench.off_w())
            | 64'(claude_uvm_mem_item::lowest_lane(be));
      if (to_err) a = a | bench.err_bit;
      it.we    = we;
      it.addr  = a;
      it.be    = be;
      it.wdata = {$urandom(), $urandom()};
      it.prot  = $urandom_range(7, 0);
      finish_item(it);
    endtask

    // Aligned byte enables of 2**size bytes at a random aligned lane offset.
    function logic [MAX_SW-1:0] rand_aligned(int unsigned size);
      int unsigned n, off;
      logic [MAX_SW-1:0] be;
      n   = 1 << size;
      off = n * $urandom_range(bench.sw() / n - 1, 0);
      be  = '0;
      for (int b = 0; b < n; b++) be[off + b] = 1'b1;
      return be;
    endfunction

    // Any non-zero pattern of the bus's lanes (rule 9: never all zeros).
    function logic [MAX_SW-1:0] rand_any();
      logic [MAX_SW-1:0] be;
      be = '0;
      while (be == '0) begin
        for (int b = 0; b < bench.sw(); b++) be[b] = ($urandom_range(1, 0) == 1);
      end
      return be;
    endfunction
  endclass

  class mst_rand_seq extends mst_base_seq;
    `uvm_object_utils(mst_rand_seq)

    int unsigned n          = 500;
    int unsigned p_write    = 50;
    int unsigned p_err      = 5;
    int unsigned p_sparse   = 15;     // writes with any byte-enable pattern
    int unsigned n_words    = REF_WORDS;

    function new(string name = "mst_rand_seq");
      super.new(name);
    endfunction

    task body();
      bit we;
      logic [MAX_SW-1:0] be;
      for (int unsigned i = 0; i < n; i++) begin
        we = ($urandom_range(99, 0) < p_write);
        if (we && $urandom_range(99, 0) < p_sparse) be = rand_any();
        else be = rand_aligned($urandom_range(bench.max_size(), 0));
        xfer(we, $urandom_range(n_words - 1, 0), be, ($urandom_range(99, 0) < p_err),
             {$urandom(), $urandom()});
      end
    endtask
  endclass

  // Every size and lane on a few words: write, then read back each sub-block.
  class mst_sweep_seq extends mst_base_seq;
    `uvm_object_utils(mst_sweep_seq)

    function new(string name = "mst_sweep_seq");
      super.new(name);
    endfunction

    task body();
      logic [MAX_SW-1:0] be;
      for (int unsigned w = 0; w < 8; w++) begin
        for (int unsigned s = 0; s <= bench.max_size(); s++) begin
          for (int unsigned off = 0; off < bench.sw(); off += (1 << s)) begin
            be = '0;
            for (int b = 0; b < (1 << s); b++) be[off + b] = 1'b1;
            xfer(1'b1, 16 * w + s, be, 1'b0);
            xfer(1'b0, 16 * w + s, be, 1'b0);
          end
        end
      end
    endtask
  endclass

  // -------------------------------------------------------------------------
  // Scoreboard and coverage
  // -------------------------------------------------------------------------
  class mst_scoreboard extends uvm_subscriber #(claude_uvm_mem_item);
    `uvm_component_utils(mst_scoreboard)

    mst_bench                 bench;
    virtual claude_uvm_ctl_if ctl;
    logic [MAX_DW-1:0]        ref_mem [REF_WORDS];
    int unsigned              n_xfers, n_err, n_checked;
    int unsigned              hits [2][N_SIZE][2];     // we x size bin x err

    covergroup cg with function sample(bit we, int unsigned size, bit err);
      option.per_instance = 1;
      cp_we:   coverpoint we;
      cp_size: coverpoint size {
        bins b1     = {0};
        bins b2     = {1};
        bins b4     = {2};
        bins b8     = {3};
        bins sparse = {4};
      }
      cp_err:  coverpoint err;
      x_we_size_err: cross cp_we, cp_size, cp_err;
    endgroup

    function new(string name, uvm_component parent);
      super.new(name, parent);
      cg = new();
      foreach (ref_mem[k]) ref_mem[k] = '0;   // claude_mem_model INIT
    endfunction

    function bit exp_err(claude_uvm_mem_item it);
      logic [63:0] a;
      a = it.addr & ((bench.aw >= 64) ? '1 : ((64'h1 << bench.aw) - 1));
      return (a >= ctl.err_lo && a <= ctl.err_hi) ||
             (it.we && !bench.sparse_ok && !bench.aligned(it.be));
    endfunction

    function void write(claude_uvm_mem_item t);
      bit          e;
      int unsigned idx, sb;
      e   = exp_err(t);
      idx = bench.ref_idx(t.addr);
      sb  = bench.size_bin(t.be);
      n_xfers++;
      if (t.err) n_err++;
      `uvm_info("SCB", $sformatf("idx 0x%0h exp_err %0b: %s", idx, e, t.convert2string()), UVM_HIGH)
      cg.sample(t.we, sb, t.err);
      hits[t.we][sb][t.err]++;
      if (t.err !== e) begin
        `uvm_error("SCB", $sformatf("err %b, expected %b: %s", t.err, e, t.convert2string()))
        return;
      end
      if (e) return;                         // errored write dropped; read data don't care
      for (int b = 0; b < bench.sw(); b++) begin
        if (!t.be[b]) continue;
        if (t.we) begin
          ref_mem[idx][8 * b +: 8] = t.wdata[8 * b +: 8];
        end else if (t.rdata[8 * b +: 8] !== ref_mem[idx][8 * b +: 8]) begin
          `uvm_error("SCB", $sformatf("lane %0d: 0x%02h, expected 0x%02h: %s", b,
                                      t.rdata[8 * b +: 8], ref_mem[idx][8 * b +: 8],
                                      t.convert2string()))
        end
      end
      n_checked++;
    endfunction

    // Every (direction, size) the adapter can see, OK and error; sparse writes too.
    function int unsigned missing_bins();
      int unsigned m;
      m = 0;
      for (int we = 0; we < 2; we++) begin
        for (int s = 0; s <= bench.max_size(); s++) begin
          for (int e = 0; e < 2; e++) if (hits[we][s][e] == 0) m++;
        end
      end
      // Sparse (non-aligned) patterns exist from 4 lanes on (2 lanes: 01, 10, 11 are all
      // aligned blocks).
      if (bench.sw() > 2) begin
        if (hits[1][N_SIZE - 1][bench.sparse_ok ? 0 : 1] == 0) m++;
      end
      return m;
    endfunction

    function void report_phase(uvm_phase phase);
      `uvm_info("SCB", $sformatf("%s DATA_W %0d: %0d transfers, %0d errors, %0d checked, coverage %0.1f %%, missing bins %0d",
                                 bench.proto, bench.dw, n_xfers, n_err, n_checked,
                                 cg.get_inst_coverage(), missing_bins()), UVM_NONE)
    endfunction
  endclass

  // -------------------------------------------------------------------------
  // Environment
  // -------------------------------------------------------------------------
  class mst_env extends uvm_env;
    `uvm_component_utils(mst_env)

    claude_uvm_mem_agent      agt;
    mst_scoreboard            scb;
    claude_uvm_mem_cfg        cfg;
    mst_bench                 bench;
    virtual claude_uvm_mem_if vif;
    virtual claude_uvm_ctl_if ctl;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      int unsigned dw, aw, sp;
      string       proto;
      super.build_phase(phase);
      if (!uvm_config_db #(virtual claude_uvm_mem_if)::get(this, "", "mem_vif", vif) ||
          !uvm_config_db #(virtual claude_uvm_ctl_if)::get(this, "", "ctl_vif", ctl)) begin
        `uvm_fatal("ENV", "virtual interfaces not set")
      end
      void'(uvm_config_db #(int unsigned)::get(this, "", "DATA_W", dw));
      void'(uvm_config_db #(int unsigned)::get(this, "", "ADDR_W", aw));
      void'(uvm_config_db #(int unsigned)::get(this, "", "SPARSE_WR_OK", sp));
      void'(uvm_config_db #(string)::get(this, "", "PROTO", proto));
      bench           = mst_bench::type_id::create("bench");
      bench.dw        = dw;
      bench.aw        = aw;
      bench.sparse_ok = (sp != 0);
      bench.proto     = proto;
      bench.err_bit   = 64'h1 << (aw - 1);
      cfg    = claude_uvm_mem_cfg::type_id::create("cfg");
      cfg.dw = dw;
      cfg.aw = aw;
      agt    = claude_uvm_mem_agent::type_id::create("agt", this);
      agt.cfg = cfg;
      agt.vif = vif;
      scb    = mst_scoreboard::type_id::create("scb", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      agt.mon.ap.connect(scb.analysis_export);
      scb.bench = bench;
      scb.ctl   = ctl;
    endfunction
  endclass

  // -------------------------------------------------------------------------
  // Tests
  // -------------------------------------------------------------------------
  class mst_base_test extends uvm_test;
    `uvm_component_utils(mst_base_test)

    mst_env env;

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      env = mst_env::type_id::create("env", this);
    endfunction

    // Model timing and error range (the error range: address bit ADDR_W-1 set).
    function void set_target(int unsigned gnt_max, int unsigned rsp_max,
                             int unsigned gnt_min = 0, int unsigned rsp_min = 0);
      env.ctl.gnt_min = gnt_min;
      env.ctl.gnt_max = gnt_max;
      env.ctl.rsp_min = rsp_min;
      env.ctl.rsp_max = rsp_max;
    endfunction

    task run_rand(int unsigned n, int unsigned p_err = 5, int unsigned p_sparse = 15,
                  int unsigned p_write = 50, int unsigned n_words = REF_WORDS);
      mst_rand_seq seq;
      seq          = mst_rand_seq::type_id::create("seq");
      seq.bench    = env.bench;
      seq.n        = n;
      seq.p_err    = p_err;
      seq.p_sparse = p_sparse;
      seq.p_write  = p_write;
      seq.n_words  = n_words;
      seq.start(env.agt.sqr);
    endtask

    virtual task traffic();
    endtask

    task run_phase(uvm_phase phase);
      phase.raise_objection(this);
      env.ctl.err_lo = env.bench.err_bit;
      env.ctl.err_hi = (env.bench.err_bit << 1) - 1;
      set_target(0, 0);
      wait (env.vif.rst_n === 1'b1);
      repeat (3) @(posedge env.vif.clk);
      traffic();
      repeat (10) @(posedge env.vif.clk);
      check_backdoor();
      phase.drop_objection(this);
    endtask

    // Every model word against the reference memory, through the backdoor: catches
    // transfers that land on the wrong word (an address bit lost or flipped consistently
    // for reads and writes, which read-back alone cannot see).
    task check_backdoor();
      logic [MAX_DW-1:0] m, got;
      int unsigned       bad;
      m   = (env.bench.dw >= MAX_DW) ? '1 : ((64'h1 << env.bench.dw) - 1);
      bad = 0;
      for (int unsigned k = 0; k < REF_WORDS; k++) begin
        env.ctl.peek_addr = 64'(k) << env.bench.off_w();
        @(posedge env.vif.clk);
        @(negedge env.vif.clk);
        got = env.ctl.peek_data & m;
        if (got !== (env.scb.ref_mem[k] & m)) begin
          if (bad < 5) begin
            `uvm_error("BACKDOOR", $sformatf("word %0d: model 0x%0h, reference 0x%0h", k, got,
                                             env.scb.ref_mem[k] & m))
          end
          bad++;
        end
      end
      if (bad != 0) `uvm_error("BACKDOOR", $sformatf("%0d words differ", bad))
    endtask

    function void check_phase(uvm_phase phase);
      if (env.ctl.tgt_proto_err != 0) begin
        `uvm_error("TGT", $sformatf("claude_mem_model counted %0d rule violations by the slave adapter",
                                    env.ctl.tgt_proto_err))
      end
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

  // Every size and lane, write and read back.
  class mst_rw_test extends mst_base_test;
    `uvm_component_utils(mst_rw_test)

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task traffic();
      mst_sweep_seq seq;
      seq       = mst_sweep_seq::type_id::create("seq");
      seq.bench = env.bench;
      seq.start(env.agt.sqr);
      set_target(3, 3);
      seq.start(env.agt.sqr);
    endtask
  endclass

  // Constrained-random traffic, changing target timing and initiator idle time; every
  // coverage bin required.
  class mst_random_test extends mst_base_test;
    `uvm_component_utils(mst_random_test)

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task traffic();
      for (int k = 0; k < 6; k++) begin
        set_target(k % 3 * 2, (k + 1) % 3 * 2, 0, 0);
        env.cfg.max_idle = k % 3;
        run_rand(500, 8, 15, 50, (k % 2 == 0) ? 32 : REF_WORDS);   // small window: overlap
      end
    endtask

    function void check_phase(uvm_phase phase);
      super.check_phase(phase);
      if (env.scb.missing_bins() != 0) begin
        `uvm_error("COV", $sformatf("%0d direction x size x response bins never hit",
                                    env.scb.missing_bins()))
      end
    endfunction
  endclass

  // Errors mixed with OK transfers on the same words: errored writes leave memory alone.
  class mst_error_test extends mst_base_test;
    `uvm_component_utils(mst_error_test)

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task traffic();
      run_rand(600, 50, 25, 50, 16);
      set_target(4, 4);
      run_rand(400, 50, 25, 50, 16);
    endtask
  endclass

  // Long and random grant / response delays.
  class mst_stall_test extends mst_base_test;
    `uvm_component_utils(mst_stall_test)

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task traffic();
      set_target(12, 12);
      run_rand(400);
      set_target(12, 0, 6, 0);
      run_rand(200);
      set_target(0, 12, 0, 6);
      run_rand(200);
    endtask
  endclass

  // Back to back: no idle cycles, zero-wait target.
  class mst_b2b_test extends mst_base_test;
    `uvm_component_utils(mst_b2b_test)

    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction

    task traffic();
      env.cfg.max_idle = 0;
      run_rand(2000, 3, 10, 50, 64);
    endtask
  endclass

endpackage : mst_if_uvm_pkg
