-- claude_ecc_enc.vhd - SECDED (extended Hamming) encoder (shared component).
--
-- VHDL-2008 twin of claude_ecc_enc.sv. Spec: .agents/IP_SPEC_ecc.md.
-- Combinational: no clock, no reset, no flops.
--
-- Codeword layout: code_o = overall & check(R-1 downto 0) & data(K-1 downto 0).
-- Data bit j sits at Hamming position p(j), the (j+1)-th integer >= 3 that is not
-- a power of two; check(i) is the XOR of the data bits whose position has bit i
-- set; the overall parity covers data and check bits. All-zero data encodes to
-- the all-zero codeword. Bit-identical to sram_ecc_enc for every K the sram uses.
--
-- Generics:
--   K : data bits, 1..4096 (default 32)

library ieee;
use ieee.std_logic_1164.all;
use work.claude_ecc_pkg.all;

entity claude_ecc_enc is
  generic (
    K : positive := 32  -- data bits (1..4096)
  );
  port (
    data_i : in  std_ulogic_vector(K - 1 downto 0);                     -- data to protect
    code_o : out std_ulogic_vector(K + ecc_check_bits(K) - 1 downto 0)  -- codeword
  );
end entity claude_ecc_enc;

architecture rtl of claude_ecc_enc is

  constant R_C : natural := ecc_hamming_bits(K);  -- Hamming check bits

  type cover_t is array (0 to R_C - 1) of std_ulogic_vector(K - 1 downto 0);

  -- COVER_C(i) = the data bits whose Hamming position has bit i set, computed at
  -- elaboration in O(K * R), so no tool runs a search per bit.
  function cover_masks return cover_t is
    variable m   : cover_t := (others => (others => '0'));
    variable pos : natural := 2;
  begin
    for j in 0 to K - 1 loop
      pos := pos + 1;                       -- next position ...
      if ecc_is_pow2(pos) then              -- ... that is not a power of two
        pos := pos + 1;
      end if;
      for i in 0 to R_C - 1 loop
        if (pos / 2 ** i) mod 2 = 1 then
          m(i)(j) := '1';
        end if;
      end loop;
    end loop;
    return m;
  end function cover_masks;

  constant COVER_C : cover_t := cover_masks;

  signal check   : std_ulogic_vector(R_C - 1 downto 0);  -- Hamming check bits
  signal overall : std_ulogic;                           -- overall parity

begin

  -----------------------------------------------------------------------------
  -- Parameter check (rtl.md 4f)
  -----------------------------------------------------------------------------
  assert K >= 1 and K <= 4096
    report "claude_ecc_enc: K = " & integer'image(K) & " out of range [1, 4096]"
    severity failure;

  -- Hamming check bits and overall parity.
  g_check : for i in 0 to R_C - 1 generate
    check(i) <= ecc_red_xor(data_i and COVER_C(i));
  end generate g_check;
  overall <= ecc_red_xor(data_i) xor ecc_red_xor(check);

  code_o <= overall & check & data_i;

end architecture rtl;
