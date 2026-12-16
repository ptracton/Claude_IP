// timer_scoreboard.sv — UVM scoreboard for Timer APB4 testbench.
//
// Maintains a shadow register model of the Timer IP and checks every
// completed APB transaction observed by the monitor.
//
// Register map (APB byte addresses; doc/spec.md, standard block IP_SPEC_sideband.md):
//   CTRL       @ 0x000 : EN[0], MODE[1], PRESCALE[11:4]; RESTART[12], SNAPSHOT[14] pulses
//   STATUS     @ 0x004 : ACTIVE[1] RO
//   LOAD       @ 0x008 : VALUE[31:0]
//   COUNT      @ 0x00C : VALUE[31:0] RO
//   IRQ_STATUS @ 0xFD0 : UNDERFLOW[0] sticky, W1C
//   IRQ_ENABLE @ 0xFD4 : UNDERFLOW[0]
//
// Checking policy per register:
//   CTRL       : shadow updated on write (stored bits 0x00000FF3); read compared in full
//                (the pulse bits and reserved bits read 0).
//   LOAD       : shadow updated on write (full 32-bit); read compared in full.
//   IRQ_ENABLE : shadow bit 0; read compared in full.
//   IRQ_STATUS : W1C clears the shadow bit; hardware may set it at any time, so a read of
//                1 with a shadow of 0 syncs the shadow; other bits must read 0.
//   STATUS / COUNT / other addresses : logged only (hardware-driven, or not used here).
//
// NOTE: Requires a UVM-capable simulator (VCS, Questasim, or Riviera-PRO).
//       Not compatible with Icarus Verilog or GHDL.

class timer_scoreboard extends uvm_scoreboard;

  // -------------------------------------------------------------------------
  // UVM factory registration
  // -------------------------------------------------------------------------
  `uvm_component_utils(timer_scoreboard)

  // -------------------------------------------------------------------------
  // Analysis import — receives transactions from the monitor
  // -------------------------------------------------------------------------
  uvm_analysis_imp #(timer_seq_item, timer_scoreboard) apb_export;

  // -------------------------------------------------------------------------
  // Shadow register model
  // Associative array keyed on 12-bit byte address.
  // CTRL, LOAD, IRQ_STATUS and IRQ_ENABLE are shadowed.
  // -------------------------------------------------------------------------
  logic [31:0] shadow [logic [11:0]];

  // Register address constants
  localparam logic [11:0] ADDR_CTRL       = 12'h000;
  localparam logic [11:0] ADDR_STATUS     = 12'h004;
  localparam logic [11:0] ADDR_LOAD       = 12'h008;
  localparam logic [11:0] ADDR_COUNT      = 12'h00C;
  localparam logic [11:0] ADDR_IRQ_STATUS = 12'hFD0;
  localparam logic [11:0] ADDR_IRQ_ENABLE = 12'hFD4;

  // Masks
  localparam logic [31:0] MASK_CTRL = 32'h00000FF3; // stored bits EN, MODE, PRESCALE
  localparam logic [31:0] MASK_ALL  = 32'hFFFFFFFF;
  localparam logic [31:0] MASK_IRQ  = 32'h00000001; // UNDERFLOW

  // Counters for end-of-sim reporting
  int unsigned pass_count;
  int unsigned fail_count;

  // -------------------------------------------------------------------------
  // Constructor
  // -------------------------------------------------------------------------
  function new(string name = "timer_scoreboard", uvm_component parent = null);
    super.new(name, parent);
    pass_count = 0;
    fail_count = 0;
  endfunction

  // -------------------------------------------------------------------------
  // build_phase
  // -------------------------------------------------------------------------
  function void build_phase(uvm_phase phase);
    super.build_phase(phase);
    apb_export = new("apb_export", this);

    // Initialise shadow to reset values
    shadow[ADDR_CTRL]       = 32'h0;
    shadow[ADDR_LOAD]       = 32'h0;
    shadow[ADDR_IRQ_STATUS] = 32'h0;
    shadow[ADDR_IRQ_ENABLE] = 32'h0;
    // STATUS and COUNT are not shadowed (hardware-driven)
  endfunction

  // -------------------------------------------------------------------------
  // write — called by the analysis imp on every observed transaction
  // -------------------------------------------------------------------------
  function void write(timer_seq_item item);
    if (item.write) begin
      handle_write(item);
    end else begin
      handle_read(item);
    end
  endfunction

  // -------------------------------------------------------------------------
  // handle_write — update shadow model
  // -------------------------------------------------------------------------
  function void handle_write(timer_seq_item item);
    case (item.addr)
      ADDR_CTRL: begin
        shadow[ADDR_CTRL] = item.data & MASK_CTRL;
        `uvm_info("SB",
          $sformatf("WRITE CTRL shadow=0x%08X", shadow[ADDR_CTRL]), UVM_MEDIUM)
      end

      ADDR_LOAD: begin
        shadow[ADDR_LOAD] = item.data;
        `uvm_info("SB",
          $sformatf("WRITE LOAD shadow=0x%08X", shadow[ADDR_LOAD]), UVM_MEDIUM)
      end

      ADDR_IRQ_ENABLE: begin
        shadow[ADDR_IRQ_ENABLE] = item.data & MASK_IRQ;
        `uvm_info("SB",
          $sformatf("WRITE IRQ_ENABLE shadow=0x%08X", shadow[ADDR_IRQ_ENABLE]),
          UVM_MEDIUM)
      end

      // IRQ_STATUS — W1C
      ADDR_IRQ_STATUS: begin
        shadow[ADDR_IRQ_STATUS] = shadow[ADDR_IRQ_STATUS] & ~(item.data & MASK_IRQ);
        `uvm_info("SB",
          $sformatf("WRITE IRQ_STATUS (W1C) shadow=0x%08X", shadow[ADDR_IRQ_STATUS]),
          UVM_MEDIUM)
      end

      default: begin
        `uvm_info("SB",
          $sformatf("WRITE addr=0x%03X data=0x%08X (not shadowed)", item.addr, item.data),
          UVM_LOW)
      end
    endcase
  endfunction

  // -------------------------------------------------------------------------
  // handle_read — compare rdata against shadow where predictable
  // -------------------------------------------------------------------------
  function void handle_read(timer_seq_item item);
    case (item.addr)
      ADDR_CTRL:       compare("CTRL", item.addr, shadow[ADDR_CTRL], item.rdata, MASK_ALL);
      ADDR_LOAD:       compare("LOAD", item.addr, shadow[ADDR_LOAD], item.rdata, MASK_ALL);
      ADDR_IRQ_ENABLE: compare("IRQ_ENABLE", item.addr, shadow[ADDR_IRQ_ENABLE],
                               item.rdata, MASK_ALL);

      // IRQ_STATUS — hardware sets UNDERFLOW at any time: a read of 1 with a shadow of 0
      // is an underflow since the last W1C, so the shadow follows it. A read of 0 with a
      // shadow of 1 is a failure (sticky bit lost).
      ADDR_IRQ_STATUS: begin
        if ((item.rdata & MASK_IRQ) && !(shadow[ADDR_IRQ_STATUS] & MASK_IRQ)) begin
          shadow[ADDR_IRQ_STATUS] = shadow[ADDR_IRQ_STATUS] | MASK_IRQ;
          `uvm_info("SB", "READ IRQ_STATUS — hardware set UNDERFLOW, shadow updated",
                    UVM_LOW)
        end
        compare("IRQ_STATUS", item.addr, shadow[ADDR_IRQ_STATUS], item.rdata, MASK_ALL);
      end

      default: begin
        `uvm_info("SB",
          $sformatf("READ addr=0x%03X rdata=0x%08X (not predicted)", item.addr, item.rdata),
          UVM_LOW)
      end
    endcase
  endfunction

  // -------------------------------------------------------------------------
  // compare — masked comparison helper
  // -------------------------------------------------------------------------
  function void compare(
    string       reg_name,
    logic [11:0] addr,
    logic [31:0] expected,
    logic [31:0] actual,
    logic [31:0] mask
  );
    logic [31:0] exp_m = expected & mask;
    logic [31:0] act_m = actual   & mask;

    if (exp_m === act_m) begin
      pass_count++;
      `uvm_info("SB",
        $sformatf("PASS READ %s addr=0x%03X exp=0x%08X got=0x%08X mask=0x%08X",
                  reg_name, addr, exp_m, act_m, mask),
        UVM_MEDIUM)
    end else begin
      fail_count++;
      `uvm_error("SB",
        $sformatf("FAIL READ %s addr=0x%03X exp=0x%08X got=0x%08X mask=0x%08X",
                  reg_name, addr, exp_m, act_m, mask))
    end
  endfunction

  // -------------------------------------------------------------------------
  // report_phase — print final pass/fail summary
  // -------------------------------------------------------------------------
  function void report_phase(uvm_phase phase);
    `uvm_info("SB",
      $sformatf("Scoreboard summary: PASS=%0d FAIL=%0d",
                pass_count, fail_count),
      UVM_NONE)
    if (fail_count > 0) begin
      `uvm_error("SB", "One or more scoreboard checks FAILED")
    end
  endfunction

endclass : timer_scoreboard
