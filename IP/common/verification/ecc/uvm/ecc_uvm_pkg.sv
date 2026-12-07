// ecc_uvm_pkg.sv - UVM environment and tests for claude_ecc_enc / claude_ecc_dec
// (.agents/IP_SPEC_ecc.md). Bench top: tb_ecc_uvm.sv (DUT SV or VHDL).
//
//   ecc_item       data word + error mask (weight 0, 1 or 2) over the codeword
//   ecc_driver     applies one item per clock (negedge) on ecc_uvm_if
//   ecc_monitor    samples data / mask / codeword / decoded outputs at posedge
//   ecc_scoreboard own SECDED model (spec "Code", independent of the RTL): codeword,
//                  decoded data, single, double for every item; coverage of the error
//                  weight, the kind of bit hit (data / check / parity) and corner data
//   tests          ecc_random_test (mixed weights), ecc_single_test (every codeword bit,
//                  several words), ecc_double_test (random pairs), ecc_corner_test
//                  (corner data, no error). Each prints TEST PASSED / TEST FAILED; the
//                  random test also requires every coverage bin it can reach.
// Widths: the interface is MAX_K / MAX_N wide; K and N come from the top (config_db).

package ecc_uvm_pkg;

  import uvm_pkg::*;
  `include "uvm_macros.svh"

  localparam int unsigned MAX_K = 4096;
  localparam int unsigned MAX_N = 4096 + 14;

  // ---------------------------------------------------------------------------
  // Reference model (spec "Code")
  // ---------------------------------------------------------------------------
  class ecc_model;
    int unsigned k, r, n;
    int unsigned pos[];

    function new(int unsigned k_);
      int unsigned p;
      k = k_;
      r = 1;
      while ((1 << r) < k + r + 1) r++;
      n = k + r + 1;
      pos = new[k];
      p = 2;
      for (int unsigned j = 0; j < k; j++) begin
        p++;
        if ((p & (p - 1)) == 0) p++;
        pos[j] = p;
      end
    endfunction

    function logic [MAX_N-1:0] encode(logic [MAX_K-1:0] d);
      logic [MAX_N-1:0] cw;
      int unsigned      c;
      bit               par;
      c   = 0;
      par = 0;
      for (int unsigned j = 0; j < k; j++) if (d[j]) begin c ^= pos[j]; par ^= 1; end
      cw = '0;
      for (int unsigned j = 0; j < k; j++) cw[j] = d[j];
      for (int unsigned i = 0; i < r; i++) begin
        cw[k + i] = c[i];
        par ^= c[i];
      end
      cw[k + r] = par;
      return cw;
    endfunction

    // Returns decoded data; single / double by reference.
    function logic [MAX_K-1:0] decode(logic [MAX_N-1:0] cw, output bit single, output bit dbl);
      logic [MAX_K-1:0] d;
      logic [MAX_N-1:0] re;
      int unsigned      syn;
      bit               par;
      d = '0;
      for (int unsigned j = 0; j < k; j++) d[j] = cw[j];
      re  = encode(d);
      syn = 0;
      for (int unsigned i = 0; i < r; i++) if (cw[k + i] != re[k + i]) syn |= (1 << i);
      par = 0;
      for (int unsigned i = 0; i < n; i++) par ^= cw[i];
      single = par;
      dbl    = !par && (syn != 0);
      if (par) for (int unsigned j = 0; j < k; j++) if (pos[j] == syn) d[j] = !d[j];
      return d;
    endfunction
  endclass

  // ---------------------------------------------------------------------------
  // Item, sequences
  // ---------------------------------------------------------------------------
  class ecc_item extends uvm_sequence_item;
    `uvm_object_utils(ecc_item)
    logic [MAX_K-1:0] data;
    logic [MAX_N-1:0] err;
    int unsigned      weight;
    function new(string name = "ecc_item");
      super.new(name);
    endfunction
  endclass

  typedef enum int { SEQ_MIXED, SEQ_SINGLE_SWEEP, SEQ_DOUBLE, SEQ_CORNER } seq_kind_e;

  class ecc_seq extends uvm_sequence #(ecc_item);
    `uvm_object_utils(ecc_seq)
    int unsigned k, n;
    int unsigned count = 500;
    seq_kind_e   kind = SEQ_MIXED;

    function new(string name = "ecc_seq");
      super.new(name);
    endfunction

    function automatic logic [MAX_K-1:0] rand_word();
      logic [MAX_K-1:0] d;
      d = '0;
      for (int unsigned b = 0; b < k; b += 32) begin
        bit [31:0] x = $urandom;
        for (int unsigned i = 0; i < 32; i++) if (b + i < k) d[b + i] = x[i];
      end
      return d;
    endfunction

    task send(logic [MAX_K-1:0] d, logic [MAX_N-1:0] e, int unsigned w);
      ecc_item it = ecc_item::type_id::create("it");
      start_item(it);
      it.data   = d;
      it.err    = e;
      it.weight = w;
      finish_item(it);
    endtask

    task body();
      logic [MAX_K-1:0] d;
      logic [MAX_N-1:0] e;
      int unsigned      a, b, w;
      case (kind)
        SEQ_SINGLE_SWEEP: begin
          for (int unsigned word = 0; word < 3; word++) begin
            d = (word == 0) ? '0 : rand_word();
            for (int unsigned i = 0; i < n; i++) begin
              e = '0;
              e[i] = 1'b1;
              send(d, e, 1);
            end
          end
        end
        SEQ_CORNER: begin
          e = '0;
          send('0, e, 0);
          d = '0;
          for (int unsigned i = 0; i < k; i++) d[i] = 1'b1;
          send(d, e, 0);
          for (int unsigned j = 0; j < k; j++) begin
            d = '0;
            d[j] = 1'b1;
            send(d, e, 0);
          end
        end
        default: begin
          for (int unsigned c = 0; c < count; c++) begin
            d = rand_word();
            e = '0;
            w = (kind == SEQ_DOUBLE) ? 2 : $urandom_range(2, 0);
            a = $urandom_range(n - 1, 0);
            b = $urandom_range(n - 1, 0);
            if (b == a) b = (a + 1) % n;
            if (w >= 1) e[a] = 1'b1;
            if (w == 2) e[b] = 1'b1;
            send(d, e, w);
          end
        end
      endcase
    endtask
  endclass

  // ---------------------------------------------------------------------------
  // Driver, monitor
  // ---------------------------------------------------------------------------
  class ecc_driver extends uvm_driver #(ecc_item);
    `uvm_component_utils(ecc_driver)
    virtual ecc_uvm_if vif;
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
    function void build_phase(uvm_phase phase);
      if (!uvm_config_db #(virtual ecc_uvm_if)::get(this, "", "vif", vif))
        `uvm_fatal("NOVIF", "no ecc_uvm_if")
    endfunction
    task run_phase(uvm_phase phase);
      vif.valid <= 1'b0;
      forever begin
        seq_item_port.get_next_item(req);
        @(negedge vif.clk);
        vif.data  <= req.data;
        vif.err   <= req.err;
        vif.valid <= 1'b1;
        seq_item_port.item_done();
      end
    endtask
  endclass

  class ecc_obs extends uvm_sequence_item;
    `uvm_object_utils(ecc_obs)
    logic [MAX_K-1:0] data, dec_data;
    logic [MAX_N-1:0] err, code;
    logic             single, dbl;
    function new(string name = "ecc_obs");
      super.new(name);
    endfunction
  endclass

  class ecc_monitor extends uvm_monitor;
    `uvm_component_utils(ecc_monitor)
    virtual ecc_uvm_if             vif;
    uvm_analysis_port #(ecc_obs)   ap;
    function new(string name, uvm_component parent);
      super.new(name, parent);
      ap = new("ap", this);
    endfunction
    function void build_phase(uvm_phase phase);
      if (!uvm_config_db #(virtual ecc_uvm_if)::get(this, "", "vif", vif))
        `uvm_fatal("NOVIF", "no ecc_uvm_if")
    endfunction
    task run_phase(uvm_phase phase);
      forever begin
        @(posedge vif.clk);
        if (vif.valid) begin
          ecc_obs o = ecc_obs::type_id::create("o");
          o.data     = vif.data;
          o.err      = vif.err;
          o.code     = vif.code;
          o.dec_data = vif.dec_data;
          o.single   = vif.single;
          o.dbl      = vif.dbl;
          ap.write(o);
        end
      end
    endtask
  endclass

  // ---------------------------------------------------------------------------
  // Scoreboard with coverage
  // ---------------------------------------------------------------------------
  class ecc_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(ecc_scoreboard)
    uvm_analysis_imp #(ecc_obs, ecc_scoreboard) imp;
    ecc_model    m;
    int unsigned k, n;
    int unsigned n_seen, n_bad;
    int unsigned cv_weight;   // sampled values for the covergroup
    int unsigned cv_kind;     // 0 none, 1 data, 2 check, 3 parity, 4 two bits
    int unsigned cv_data;     // 0 zero, 1 all ones, 2 other

    covergroup cg;
      option.per_instance = 1;  // VCS: get_inst_coverage() is 0 without it
      cp_weight : coverpoint cv_weight { bins w0 = {0}; bins w1 = {1}; bins w2 = {2}; }
      cp_kind   : coverpoint cv_kind {
        bins none = {0}; bins data = {1}; bins check = {2}; bins parity = {3}; bins two = {4};
      }
      cp_data   : coverpoint cv_data { bins zero = {0}; bins ones = {1}; bins other = {2}; }
    endgroup

    function new(string name, uvm_component parent);
      super.new(name, parent);
      imp = new("imp", this);
      // The covergroup is built here (xsim: only in new()); K is in config_db already
      // (set by the top before run_test).
      if (!uvm_config_db #(int unsigned)::get(this, "", "K", k)) k = 32;
      cg = new();
      // K = 1: every word is 0 or all ones, so the "other" data bin cannot be hit.
      if (k == 1) cg.cp_data.option.weight = 0;
    endfunction

    function void build_phase(uvm_phase phase);
      if (!uvm_config_db #(int unsigned)::get(this, "", "K", k)) `uvm_fatal("NOK", "no K")
      m = new(k);
      n = m.n;
    endfunction

    function void write(ecc_obs o);
      logic [MAX_N-1:0] exp_code;
      logic [MAX_K-1:0] exp_data, kmask;
      bit               es, ed;
      int unsigned      w, at;
      n_seen++;
      kmask = '0;
      for (int unsigned j = 0; j < k; j++) kmask[j] = 1'b1;
      exp_code = m.encode(o.data & kmask);
      exp_data = m.decode(exp_code ^ o.err, es, ed);
      if (o.code !== exp_code || (o.dec_data & kmask) !== exp_data ||
          o.single !== es || o.dbl !== ed) begin
        n_bad++;
        if (n_bad <= 10)
          `uvm_error("SCB", $sformatf("data %h err %h: code %h (exp %h) dec %h (exp %h) s %b/%b d %b/%b",
                     o.data & kmask, o.err, o.code, exp_code, o.dec_data & kmask, exp_data,
                     o.single, es, o.dbl, ed))
      end
      w  = 0;
      at = 0;
      for (int unsigned i = 0; i < n; i++) if (o.err[i]) begin w++; at = i; end
      cv_weight = w;
      cv_kind   = (w == 0) ? 0 : (w == 2) ? 4 : (at < k) ? 1 : (at < n - 1) ? 2 : 3;
      cv_data   = ((o.data & kmask) == '0) ? 0 : ((o.data & kmask) == kmask) ? 1 : 2;
      cg.sample();
    endfunction
  endclass

  // ---------------------------------------------------------------------------
  // Environment, tests
  // ---------------------------------------------------------------------------
  class ecc_env extends uvm_env;
    `uvm_component_utils(ecc_env)
    uvm_sequencer #(ecc_item) sqr;
    ecc_driver                drv;
    ecc_monitor               mon;
    ecc_scoreboard            scb;
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
    function void build_phase(uvm_phase phase);
      sqr = uvm_sequencer #(ecc_item)::type_id::create("sqr", this);
      drv = ecc_driver::type_id::create("drv", this);
      mon = ecc_monitor::type_id::create("mon", this);
      scb = ecc_scoreboard::type_id::create("scb", this);
    endfunction
    function void connect_phase(uvm_phase phase);
      drv.seq_item_port.connect(sqr.seq_item_export);
      mon.ap.connect(scb.imp);
    endfunction
  endclass

  class ecc_base_test extends uvm_test;
    `uvm_component_utils(ecc_base_test)
    ecc_env      env;
    seq_kind_e   kind = SEQ_MIXED;
    int unsigned count = 500;
    bit          need_cov = 0;
    function new(string name, uvm_component parent);
      super.new(name, parent);
    endfunction
    function void build_phase(uvm_phase phase);
      env = ecc_env::type_id::create("env", this);
    endfunction
    task run_phase(uvm_phase phase);
      ecc_seq s = ecc_seq::type_id::create("s");
      phase.raise_objection(this);
      s.k     = env.scb.k;
      s.n     = env.scb.n;
      s.kind  = kind;
      s.count = count;
      s.start(env.sqr);
      repeat (3) @(posedge env.drv.vif.clk);
      phase.drop_objection(this);
    endtask
    function void report_phase(uvm_phase phase);
      uvm_report_server rs = uvm_report_server::get_server();
      int unsigned n_err = rs.get_severity_count(UVM_ERROR) + rs.get_severity_count(UVM_FATAL);
      real cov = env.scb.cg.get_inst_coverage();
      if (env.scb.n_seen == 0) n_err++;
      if (need_cov && cov < 100.0) begin
        $display("coverage %0.1f %% < 100 %%", cov);
        n_err++;
      end
      $display("[ecc] %s: %0d items, %0d mismatches, coverage %0.1f %%", get_type_name(),
               env.scb.n_seen, env.scb.n_bad, cov);
      if (n_err == 0) $display("TEST PASSED: %s", get_type_name());
      else            $display("TEST FAILED: %s (%0d errors)", get_type_name(), n_err);
    endfunction
  endclass

  class ecc_random_test extends ecc_base_test;
    `uvm_component_utils(ecc_random_test)
    function new(string name, uvm_component parent);
      super.new(name, parent);
      kind     = SEQ_MIXED;
      count    = 2000;
      need_cov = 1;
    endfunction
    task run_phase(uvm_phase phase);
      ecc_seq c = ecc_seq::type_id::create("c");
      phase.raise_objection(this);
      c.k    = env.scb.k;
      c.n    = env.scb.n;
      c.kind = SEQ_CORNER;      // corner words first: every coverage bin is reachable
      c.start(env.sqr);
      super.run_phase(phase);
      phase.drop_objection(this);
    endtask
  endclass

  class ecc_single_test extends ecc_base_test;
    `uvm_component_utils(ecc_single_test)
    function new(string name, uvm_component parent);
      super.new(name, parent);
      kind = SEQ_SINGLE_SWEEP;
    endfunction
  endclass

  class ecc_double_test extends ecc_base_test;
    `uvm_component_utils(ecc_double_test)
    function new(string name, uvm_component parent);
      super.new(name, parent);
      kind = SEQ_DOUBLE;
      count = 1000;
    endfunction
  endclass

  class ecc_corner_test extends ecc_base_test;
    `uvm_component_utils(ecc_corner_test)
    function new(string name, uvm_component parent);
      super.new(name, parent);
      kind = SEQ_CORNER;
    endfunction
  endclass

endpackage : ecc_uvm_pkg
