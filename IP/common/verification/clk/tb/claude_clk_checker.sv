// claude_clk_checker.sv - shared bench clock checker for the claude_clk_* clock cells
// (.agents/IP_SPEC_clk.md, "Verification plan": the clock checker).
//
// Watches one clock (clk) while en = 1:
//   - every high phase must last at least MIN_HIGH ns and every low phase at least MIN_LOW
//     ns (glitch check: a runt pulse from a gate or a mux shows up as a short phase);
//   - the clock must never be X or Z;
//   - rises counts the rising edges (the bench compares it with its model).
// A phase that began while en = 0 is not judged. Errors are counted in errors and the first
// ten are printed with NAME.

`timescale 1ns/1ps

module claude_clk_checker #(
  parameter real   MIN_HIGH = 4.0,      // shortest allowed high phase (ns)
  parameter real   MIN_LOW  = 4.0,      // shortest allowed low phase (ns)
  parameter string NAME     = "clk_o"   // name in messages
) (
  input  logic        clk,      // clock under check
  input  logic        en,       // 1 = check
  output int unsigned rises,    // rising edges seen while en = 1
  output int unsigned errors    // phase / X errors
);

  realtime t_last;   // time of the last edge (0 = none judged yet)
  logic    judged;   // the phase now ending began while en = 1

  initial begin : p_init
    rises  = 0;
    errors = 0;
    t_last = 0.0;
    judged = 1'b0;
  end

  always @(clk) begin : p_watch
    if (en === 1'b1) begin
      if (clk !== 1'b0 && clk !== 1'b1) begin
        errors = errors + 1;
        if (errors <= 10) $display("ERROR %0t: %s = %b", $time, NAME, clk);
      end else begin
        if (judged && clk === 1'b0 && ($realtime - t_last) < MIN_HIGH) begin
          errors = errors + 1;
          if (errors <= 10)
            $display("ERROR %0t: %s high for %0.3f ns (min %0.3f)", $time, NAME,
                     $realtime - t_last, MIN_HIGH);
        end
        if (judged && clk === 1'b1 && ($realtime - t_last) < MIN_LOW) begin
          errors = errors + 1;
          if (errors <= 10)
            $display("ERROR %0t: %s low for %0.3f ns (min %0.3f)", $time, NAME,
                     $realtime - t_last, MIN_LOW);
        end
        if (clk === 1'b1) rises = rises + 1;
      end
    end
    judged = (en === 1'b1);
    t_last = $realtime;
  end

endmodule : claude_clk_checker
