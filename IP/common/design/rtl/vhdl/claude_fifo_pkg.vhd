-- claude_fifo_pkg.vhd - Sizing helpers for the claude FIFOs (shared component).
--
-- Spec: .agents/IP_SPEC_fifo.md. Used by claude_fifo_sync (and claude_fifo_async)
-- for the widths that SystemVerilog computes with $clog2 in the port list.
--
--   fifo_clog2(n) : ceil(log2(n)) for n >= 1 (0 for n = 1)
--   fifo_cw(d)    : width of a fill count 0..d = fifo_clog2(d + 1)
--
-- Fixed loop bounds only (rtl.md 4g).

package claude_fifo_pkg is

  function fifo_clog2(n : positive) return natural;
  function fifo_cw(d : positive) return positive;

end package claude_fifo_pkg;

package body claude_fifo_pkg is

  function fifo_clog2(n : positive) return natural is
    variable r : natural := 0;
  begin
    for i in 0 to 30 loop                  -- the smallest i with 2**i >= n
      if 2 ** i < n then
        r := i + 1;
      end if;
    end loop;
    return r;
  end function fifo_clog2;

  function fifo_cw(d : positive) return positive is
  begin
    return fifo_clog2(d + 1);
  end function fifo_cw;

end package body claude_fifo_pkg;
