// claude_clk_pll.sv - PLL / MMCM wrapper (shared clock cell).
//
// clk_o[k] = f(clk_i) * MULT / (DIVIN * DIVOUT<k>), k < NOUT; locked_o = 1 while the PLL is
// locked (asynchronous: synchronize it before use). Spec: .agents/IP_SPEC_clk.md
// ("claude_clk_pll"); DFT rule 1: .agents/IP_PLAN.md §3.9 (no test-mode port: in test the SoC
// muxes a test clock after the PLL with claude_clk_mux2).
//
// Elaboration checks per leaf (spec table; frequencies in integer kHz, f(clk_i) =
// 1e9 / CLKIN_PERIOD_PS truncated, the same in the VHDL twin):
//   TECH_XILINX (7-series MMCME2_ADV, -1): clk_i 10..800 MHz, PFD 10..450 MHz,
//     VCO 600..1200 MHz, MULT 2..64, DIVIN 1..106, DIVOUT 1..128
//   TECH_ALTERA (Cyclone V altera_pll): clk_i 5..800 MHz, PFD 5..325 MHz, VCO 600..1300 MHz,
//     MULT / DIVIN / DIVOUT 1..512
//   generic and ASIC: VCO 100..5000 MHz, MULT 1..256, DIVIN 1..128, DIVOUT 1..256
// Only DIVOUT<k> with k < NOUT is checked.
//
// Leaves (TECH, one if-generate each; no else generate: Design Compiler's VHDL-2008 subset):
//   GENERIC          claude_clk_pll_generic: behavioral model, simulation only
//   XILINX           claude_clk_pll_xilinx: MMCME2_ADV (Vivado only)
//   ALTERA           claude_clk_pll_altera: altera_pll (Quartus only)
//   SAED90 .. SKY130 claude_clk_pll_asic: the SoC's hard PLL macro, parameters as constant
//                    pins (this IP ships no RTL for it; DC / PrimeTime use the pin-only
//                    Liberty model IP/common/synthesis/clk/claude_clk_pll_asic.lib)
// Constraints (ASIC): IP/common/synthesis/clk/claude_clk_pll.sdc.
//
// Parameters:
//   TECH            : technology, 0..6 (claude_tech_pkg, default TECH_GENERIC)
//   NOUT            : output clocks, 1..4 (default 1)
//   CLKIN_PERIOD_PS : reference period in ps, 1000..1000000 (default 10000)
//   MULT            : feedback multiplier (default 8)
//   DIVIN           : reference divider (default 1)
//   DIVOUT0..3      : output dividers (default 8)
//   SIM_LOCK_CYCLES : generic model: good reference periods to lock, 1..65535 (default 64)

module claude_clk_pll #(  // package names qualified: Yosys rejects an import
  parameter int unsigned TECH            = claude_tech_pkg::TECH_GENERIC,  // technology
  parameter int unsigned NOUT            = 1,      // output clocks
  parameter int unsigned CLKIN_PERIOD_PS = 10000,  // reference period (ps)
  parameter int unsigned MULT            = 8,      // feedback multiplier
  parameter int unsigned DIVIN           = 1,      // reference divider
  parameter int unsigned DIVOUT0         = 8,      // clk_o[0] divider
  parameter int unsigned DIVOUT1         = 8,      // clk_o[1] divider
  parameter int unsigned DIVOUT2         = 8,      // clk_o[2] divider
  parameter int unsigned DIVOUT3         = 8,      // clk_o[3] divider
  parameter int unsigned SIM_LOCK_CYCLES = 64      // generic model: periods to lock
) (
  input  logic            clk_i,     // reference clock
  input  logic            rst_i,     // active-high PLL reset (asynchronous)
  input  logic            pwrdn_i,   // power down (active high)
  output logic [NOUT-1:0] clk_o,     // output clocks
  output logic            locked_o   // lock indicator (asynchronous)
);

  // -------------------------------------------------------------------------
  // Parameter checks (rtl.md 4f)
  // -------------------------------------------------------------------------
  localparam bit IsX = (TECH == claude_tech_pkg::TECH_XILINX);
  localparam bit IsA = (TECH == claude_tech_pkg::TECH_ALTERA);
  // Limits of the selected leaf (kHz for frequencies).
  localparam int unsigned FinMin    = IsX ? 10000  : (IsA ? 5000   : 1000);
  localparam int unsigned FinMax    = IsX ? 800000 : (IsA ? 800000 : 1000000);
  localparam int unsigned PfdMin    = IsX ? 10000  : (IsA ? 5000   : 0);
  localparam int unsigned PfdMax    = IsX ? 450000 : (IsA ? 325000 : 1000000);
  localparam int unsigned VcoMin    = IsX ? 600000 : (IsA ? 600000 : 100000);
  localparam int unsigned VcoMax    = IsX ? 1200000 : (IsA ? 1300000 : 5000000);
  localparam int unsigned MultMin   = IsX ? 2 : 1;
  localparam int unsigned MultMax   = IsX ? 64 : (IsA ? 512 : 256);
  localparam int unsigned DivinMax  = IsX ? 106 : (IsA ? 512 : 128);
  localparam int unsigned DivoutMax = IsX ? 128 : (IsA ? 512 : 256);
  // Frequencies (64-bit: an out-of-range parameter must not wrap into range).
  localparam int unsigned PerNz = (CLKIN_PERIOD_PS == 0) ? 1 : CLKIN_PERIOD_PS;
  localparam logic [63:0] FinKhz = 64'(1000000000) / 64'(PerNz);
  localparam logic [63:0] PfdKhz = FinKhz / 64'((DIVIN == 0) ? 1 : DIVIN);
  localparam logic [63:0] VcoKhz = FinKhz * 64'(MULT) / 64'((DIVIN == 0) ? 1 : DIVIN);

  localparam bit TechOk = (TECH <= claude_tech_pkg::TECH_MAX);
  localparam bit NoutOk = (NOUT >= 1) && (NOUT <= 4);
  localparam bit PerOk  = (CLKIN_PERIOD_PS >= 1000) && (CLKIN_PERIOD_PS <= 1000000);
  localparam bit FinOk  = (FinKhz >= 64'(FinMin)) && (FinKhz <= 64'(FinMax));
  localparam bit MultOk = (MULT >= MultMin) && (MULT <= MultMax);
  localparam bit DivinOk = (DIVIN >= 1) && (DIVIN <= DivinMax);
  localparam bit Dout0Ok = (DIVOUT0 >= 1) && (DIVOUT0 <= DivoutMax);
  localparam bit Dout1Ok = (NOUT < 2) || ((DIVOUT1 >= 1) && (DIVOUT1 <= DivoutMax));
  localparam bit Dout2Ok = (NOUT < 3) || ((DIVOUT2 >= 1) && (DIVOUT2 <= DivoutMax));
  localparam bit Dout3Ok = (NOUT < 4) || ((DIVOUT3 >= 1) && (DIVOUT3 <= DivoutMax));
  localparam bit DoutOk = Dout0Ok && Dout1Ok && Dout2Ok && Dout3Ok;
  localparam bit PfdOk  = (PfdKhz >= 64'(PfdMin)) && (PfdKhz <= 64'(PfdMax));
  localparam bit VcoOk  = (VcoKhz >= 64'(VcoMin)) && (VcoKhz <= 64'(VcoMax));
  localparam bit LockOk = (SIM_LOCK_CYCLES >= 1) && (SIM_LOCK_CYCLES <= 65535);

  generate                                  // explicit generate: Quartus needs it
    if (!TechOk) begin : g_chk_tech
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_tech ();  // Quartus has no elaboration $error
`else
      $error("claude_clk_pll: TECH = %0d out of range [0, 6]", TECH);
`endif
    end
    if (!NoutOk) begin : g_chk_nout
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_nout ();
`else
      $error("claude_clk_pll: NOUT = %0d out of range [1, 4]", NOUT);
`endif
    end
    if (!PerOk) begin : g_chk_per
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_per ();
`else
      $error("claude_clk_pll: CLKIN_PERIOD_PS = %0d out of range [1000, 1000000]",
             CLKIN_PERIOD_PS);
`endif
    end
    if (!FinOk) begin : g_chk_fin
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_fin ();
`else
      $error("claude_clk_pll: clk_i = %0d kHz out of range [%0d, %0d] (TECH %0d)",
             FinKhz, FinMin, FinMax, TECH);
`endif
    end
    if (!MultOk) begin : g_chk_mult
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_mult ();
`else
      $error("claude_clk_pll: MULT = %0d out of range [%0d, %0d] (TECH %0d)",
             MULT, MultMin, MultMax, TECH);
`endif
    end
    if (!DivinOk) begin : g_chk_divin
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_divin ();
`else
      $error("claude_clk_pll: DIVIN = %0d out of range [1, %0d] (TECH %0d)",
             DIVIN, DivinMax, TECH);
`endif
    end
    if (!DoutOk) begin : g_chk_divout
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_divout ();
`else
      $error(
        "claude_clk_pll: DIVOUT = %0d/%0d/%0d/%0d out of range [1, %0d] (NOUT %0d, TECH %0d)",
        DIVOUT0, DIVOUT1, DIVOUT2, DIVOUT3, DivoutMax, NOUT, TECH);
`endif
    end
    if (!PfdOk) begin : g_chk_pfd
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_pfd ();
`else
      $error("claude_clk_pll: PFD = %0d kHz out of range [%0d, %0d] (TECH %0d)",
             PfdKhz, PfdMin, PfdMax, TECH);
`endif
    end
    if (!VcoOk) begin : g_chk_vco
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_vco ();
`else
      $error("claude_clk_pll: VCO = %0d kHz out of range [%0d, %0d] (TECH %0d)",
             VcoKhz, VcoMin, VcoMax, TECH);
`endif
    end
    if (!LockOk) begin : g_chk_lock
`ifdef ALTERA_RESERVED_QIS
      claude_param_out_of_range u_lock ();
`else
      $error("claude_clk_pll: SIM_LOCK_CYCLES = %0d out of range [1, 65535]",
             SIM_LOCK_CYCLES);
`endif
    end
  endgenerate
`ifdef __ICARUS__
  initial begin : p_chk_icarus              // Icarus 12 ignores $error in generate
    if (!TechOk) $fatal(1, "claude_clk_pll: TECH = %0d out of range [0, 6]", TECH);
    if (!NoutOk) $fatal(1, "claude_clk_pll: NOUT = %0d out of range [1, 4]", NOUT);
    if (!PerOk)
      $fatal(1, "claude_clk_pll: CLKIN_PERIOD_PS = %0d out of range [1000, 1000000]",
             CLKIN_PERIOD_PS);
    if (!FinOk)
      $fatal(1, "claude_clk_pll: clk_i = %0d kHz out of range [%0d, %0d] (TECH %0d)",
             FinKhz, FinMin, FinMax, TECH);
    if (!MultOk)
      $fatal(1, "claude_clk_pll: MULT = %0d out of range [%0d, %0d] (TECH %0d)",
             MULT, MultMin, MultMax, TECH);
    if (!DivinOk)
      $fatal(1, "claude_clk_pll: DIVIN = %0d out of range [1, %0d] (TECH %0d)",
             DIVIN, DivinMax, TECH);
    if (!DoutOk)
      $fatal(1,
        "claude_clk_pll: DIVOUT = %0d/%0d/%0d/%0d out of range [1, %0d] (NOUT %0d, TECH %0d)",
        DIVOUT0, DIVOUT1, DIVOUT2, DIVOUT3, DivoutMax, NOUT, TECH);
    if (!PfdOk)
      $fatal(1, "claude_clk_pll: PFD = %0d kHz out of range [%0d, %0d] (TECH %0d)",
             PfdKhz, PfdMin, PfdMax, TECH);
    if (!VcoOk)
      $fatal(1, "claude_clk_pll: VCO = %0d kHz out of range [%0d, %0d] (TECH %0d)",
             VcoKhz, VcoMin, VcoMax, TECH);
    if (!LockOk)
      $fatal(1, "claude_clk_pll: SIM_LOCK_CYCLES = %0d out of range [1, 65535]",
             SIM_LOCK_CYCLES);
  end
`endif

  // -------------------------------------------------------------------------
  // Leaf per technology
  // -------------------------------------------------------------------------
  generate
    if (TECH == claude_tech_pkg::TECH_GENERIC) begin : g_generic
      claude_clk_pll_generic #(
        .NOUT            (NOUT),
        .CLKIN_PERIOD_PS (CLKIN_PERIOD_PS),
        .MULT            (MULT),
        .DIVIN           (DIVIN),
        .DIVOUT0         (DIVOUT0),
        .DIVOUT1         (DIVOUT1),
        .DIVOUT2         (DIVOUT2),
        .DIVOUT3         (DIVOUT3),
        .SIM_LOCK_CYCLES (SIM_LOCK_CYCLES)
      ) u_leaf (
        .clk_i    (clk_i),
        .rst_i    (rst_i),
        .pwrdn_i  (pwrdn_i),
        .clk_o    (clk_o),
        .locked_o (locked_o)
      );
    end
    if (TECH == claude_tech_pkg::TECH_XILINX) begin : g_xilinx
      claude_clk_pll_xilinx #(
        .NOUT            (NOUT),
        .CLKIN_PERIOD_PS (CLKIN_PERIOD_PS),
        .MULT            (MULT),
        .DIVIN           (DIVIN),
        .DIVOUT0         (DIVOUT0),
        .DIVOUT1         (DIVOUT1),
        .DIVOUT2         (DIVOUT2),
        .DIVOUT3         (DIVOUT3)
      ) u_leaf (
        .clk_i    (clk_i),
        .rst_i    (rst_i),
        .pwrdn_i  (pwrdn_i),
        .clk_o    (clk_o),
        .locked_o (locked_o)
      );
    end
    if (TECH == claude_tech_pkg::TECH_ALTERA) begin : g_altera
      claude_clk_pll_altera #(
        .NOUT            (NOUT),
        .CLKIN_PERIOD_PS (CLKIN_PERIOD_PS),
        .MULT            (MULT),
        .DIVIN           (DIVIN),
        .DIVOUT0         (DIVOUT0),
        .DIVOUT1         (DIVOUT1),
        .DIVOUT2         (DIVOUT2),
        .DIVOUT3         (DIVOUT3)
      ) u_leaf (
        .clk_i    (clk_i),
        .rst_i    (rst_i),
        .pwrdn_i  (pwrdn_i),
        .clk_o    (clk_o),
        .locked_o (locked_o)
      );
    end
    if (TECH >= claude_tech_pkg::TECH_SAED90 && TECH <= claude_tech_pkg::TECH_MAX) begin : g_asic
      // The SoC's hard PLL: the parameters as constant pins (binary; output dividers beyond
      // NOUT tied 0), four outputs.
      localparam logic [8:0] MultP    = 9'(MULT);
      localparam logic [7:0] DivinP   = 8'(DIVIN);
      localparam logic [8:0] Divout0P = 9'(DIVOUT0);
      localparam logic [8:0] Divout1P = (NOUT > 1) ? 9'(DIVOUT1) : 9'd0;
      localparam logic [8:0] Divout2P = (NOUT > 2) ? 9'(DIVOUT2) : 9'd0;
      localparam logic [8:0] Divout3P = (NOUT > 3) ? 9'(DIVOUT3) : 9'd0;
      logic [3:0] clk4;  // macro outputs; clk4[3:NOUT] unused
      claude_clk_pll_asic u_leaf (
        .clk_i     (clk_i),
        .rst_i     (rst_i),
        .pwrdn_i   (pwrdn_i),
        .mult_i    (MultP),
        .divin_i   (DivinP),
        .divout0_i (Divout0P),
        .divout1_i (Divout1P),
        .divout2_i (Divout2P),
        .divout3_i (Divout3P),
        .clk_o     (clk4),
        .locked_o  (locked_o)
      );
      assign clk_o = clk4[NOUT-1:0];
      if (NOUT < 4) begin : g_unused
        // Macro outputs beyond NOUT: read here so lint sees them used.
        //spyglass disable_block W528
        logic unused_clk;
        assign unused_clk = |clk4[3:NOUT];
        //spyglass enable_block W528
      end
    end
  endgenerate

endmodule : claude_clk_pll
