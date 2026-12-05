-- claude_ecc_dec.vhd - SECDED (extended Hamming) decoder (shared component).
--
-- VHDL-2008 twin of claude_ecc_dec.sv. Spec: .agents/IP_SPEC_ecc.md.
-- Combinational: no clock, no reset, no flops.
--
-- Input layout as produced by claude_ecc_enc: overall & check & data.
--   parity = 0, syndrome = 0   no error
--   parity = 1                 single error, corrected
--   parity = 0, syndrome /= 0  double error: uncorrectable, data passed unchanged
-- Bit-identical to sram_ecc_dec for every K the sram uses.
--
-- Generics:
--   K : data bits, 1..4096 (default 32)

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.claude_ecc_pkg.all;

entity claude_ecc_dec is
  generic (
    K : positive := 32  -- data bits (1..4096)
  );
  port (
    code_i   : in  std_ulogic_vector(K + ecc_check_bits(K) - 1 downto 0);  -- stored codeword
    data_o   : out std_ulogic_vector(K - 1 downto 0);  -- corrected data
    single_o : out std_ulogic;                         -- a single error was corrected
    double_o : out std_ulogic                          -- uncorrectable (double) error
  );
end entity claude_ecc_dec;

architecture rtl of claude_ecc_dec is

  constant R_C : natural := ecc_hamming_bits(K);  -- Hamming check bits

  type pos_t   is array (0 to K - 1) of std_ulogic_vector(R_C - 1 downto 0);
  type cover_t is array (0 to R_C - 1) of std_ulogic_vector(K - 1 downto 0);

  -- POS_C(j) = Hamming position of data bit j, computed at elaboration.
  function data_positions return pos_t is
    variable p   : pos_t;
    variable pos : natural := 2;
  begin
    for j in 0 to K - 1 loop
      pos := pos + 1;                       -- next position ...
      if ecc_is_pow2(pos) then              -- ... that is not a power of two
        pos := pos + 1;
      end if;
      p(j) := std_ulogic_vector(to_unsigned(pos, R_C));
    end loop;
    return p;
  end function data_positions;

  constant POS_C : pos_t := data_positions;

  -- COVER_C(i) = data bits whose position has bit i set.
  function cover_masks return cover_t is
    variable m : cover_t := (others => (others => '0'));
  begin
    for j in 0 to K - 1 loop
      for i in 0 to R_C - 1 loop
        m(i)(j) := POS_C(j)(i);
      end loop;
    end loop;
    return m;
  end function cover_masks;

  constant COVER_C : cover_t := cover_masks;

  signal data     : std_ulogic_vector(K - 1 downto 0);    -- stored data bits
  signal syndrome : std_ulogic_vector(R_C - 1 downto 0);  -- recomputed XOR stored check
  signal parity   : std_ulogic;                           -- XOR of the whole codeword

begin

  -----------------------------------------------------------------------------
  -- Parameter check (rtl.md 4f)
  -----------------------------------------------------------------------------
  assert K >= 1 and K <= 4096
    report "claude_ecc_dec: K = " & integer'image(K) & " out of range [1, 4096]"
    severity failure;

  data <= code_i(K - 1 downto 0);

  -- Syndrome and overall parity.
  g_syn : for i in 0 to R_C - 1 generate
    syndrome(i) <= code_i(K + i) xor ecc_red_xor(data and COVER_C(i));
  end generate g_syn;
  parity <= ecc_red_xor(code_i);

  -- Single-bit correction: flip the data bit whose position equals the syndrome
  -- (a flipped check or parity bit leaves the data intact).
  g_fix : for j in 0 to K - 1 generate
    signal hit : std_ulogic;  -- syndrome points at data bit j
  begin
    hit       <= '1' when syndrome = POS_C(j) else '0';
    data_o(j) <= data(j) xor (parity and hit);
  end generate g_fix;

  single_o <= parity;
  double_o <= (not parity) and ecc_red_or(syndrome);

end architecture rtl;
