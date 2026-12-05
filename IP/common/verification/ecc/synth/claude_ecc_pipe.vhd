-- claude_ecc_pipe.vhd - registered wrapper of claude_ecc_enc / claude_ecc_dec for synthesis,
-- STA and gate-level simulation. VHDL-2008 twin of claude_ecc_pipe.sv (latency 2,
-- err_i XORed onto the codeword before the decoder). Verification only.
--
-- Generics:
--   K : data bits (as the cells)

library ieee;
use ieee.std_logic_1164.all;
use work.claude_ecc_pkg.all;

entity claude_ecc_pipe is
  generic (
    K : positive := 32  -- data bits
  );
  port (
    clk      : in  std_ulogic;                                          -- clock
    rst_n    : in  std_ulogic;                                          -- sync active-low reset
    data_i   : in  std_ulogic_vector(K - 1 downto 0);                   -- data to encode
    err_i    : in  std_ulogic_vector(K + ecc_check_bits(K) - 1 downto 0); -- error mask
    code_o   : out std_ulogic_vector(K + ecc_check_bits(K) - 1 downto 0); -- codeword
    data_o   : out std_ulogic_vector(K - 1 downto 0);                   -- decoded data
    single_o : out std_ulogic;                                          -- corrected
    double_o : out std_ulogic                                           -- uncorrectable
  );
end entity claude_ecc_pipe;

architecture rtl of claude_ecc_pipe is

  constant N_C : natural := K + ecc_check_bits(K);

  signal data_q     : std_ulogic_vector(K - 1 downto 0);
  signal err_q      : std_ulogic_vector(N_C - 1 downto 0);
  signal code       : std_ulogic_vector(N_C - 1 downto 0);
  signal code_bad   : std_ulogic_vector(N_C - 1 downto 0);
  signal dec_data   : std_ulogic_vector(K - 1 downto 0);
  signal dec_single : std_ulogic;
  signal dec_double : std_ulogic;

begin

  u_enc : entity work.claude_ecc_enc
    generic map (K => K)
    port map (data_i => data_q, code_o => code);

  code_bad <= code xor err_q;

  u_dec : entity work.claude_ecc_dec
    generic map (K => K)
    port map (code_i => code_bad, data_o => dec_data, single_o => dec_single,
              double_o => dec_double);

  -- Input and output registers.
  p_regs : process (clk)
  begin
    if rising_edge(clk) then
      if rst_n = '0' then
        data_q   <= (others => '0');
        err_q    <= (others => '0');
        code_o   <= (others => '0');
        data_o   <= (others => '0');
        single_o <= '0';
        double_o <= '0';
      else
        data_q   <= data_i;
        err_q    <= err_i;
        code_o   <= code;
        data_o   <= dec_data;
        single_o <= dec_single;
        double_o <= dec_double;
      end if;
    end if;
  end process p_regs;

end architecture rtl;
