-- claude_ecc_pkg.vhd - SECDED (extended Hamming) sizing functions (shared component).
--
-- VHDL-2008 twin of claude_ecc_pkg.sv. Spec: .agents/IP_SPEC_ecc.md.
--
--   ecc_hamming_bits(k) : r, the smallest value with 2**r >= k + r + 1
--   ecc_check_bits(k)   : r + 1 (Hamming check bits plus the overall parity bit)
--   ecc_is_pow2(n)      : n is a power of two (helper for the position tables)
--   ecc_red_xor / ecc_red_or : reductions (a function, not the VHDL-2008 unary
--                       operators, for Design Compiler)
--
-- Fixed loop bounds only (rtl.md 4g: GHDL --synth needs static bounds).

library ieee;
use ieee.std_logic_1164.all;

package claude_ecc_pkg is

  function ecc_hamming_bits(k : natural) return natural;
  function ecc_check_bits(k : natural) return natural;
  function ecc_is_pow2(n : natural) return boolean;
  function ecc_red_xor(v : std_ulogic_vector) return std_ulogic;
  function ecc_red_or(v : std_ulogic_vector) return std_ulogic;

end package claude_ecc_pkg;

package body claude_ecc_pkg is

  function ecc_hamming_bits(k : natural) return natural is
    variable r : natural := 0;
  begin
    for i in 1 to 16 loop                  -- the smallest i that fits (k <= 4096: 13)
      if r = 0 and 2 ** i >= k + i + 1 then
        r := i;
      end if;
    end loop;
    return r;
  end function ecc_hamming_bits;

  function ecc_check_bits(k : natural) return natural is
  begin
    return ecc_hamming_bits(k) + 1;
  end function ecc_check_bits;

  function ecc_is_pow2(n : natural) return boolean is
    variable p : boolean := false;
  begin
    for i in 0 to 30 loop
      if n = 2 ** i then
        p := true;
      end if;
    end loop;
    return p;
  end function ecc_is_pow2;

  function ecc_red_xor(v : std_ulogic_vector) return std_ulogic is
    variable r : std_ulogic := '0';
  begin
    for i in v'range loop
      r := r xor v(i);
    end loop;
    return r;
  end function ecc_red_xor;

  function ecc_red_or(v : std_ulogic_vector) return std_ulogic is
    variable r : std_ulogic := '0';
  begin
    for i in v'range loop
      r := r or v(i);
    end loop;
    return r;
  end function ecc_red_or;

end package body claude_ecc_pkg;
