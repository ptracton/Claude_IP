-- claude_fifo_sync.vhd - Single-clock FIFO, native (non-bus) interface (shared component).
--
-- VHDL-2008 twin of claude_fifo_sync.sv; ports, generics and behaviour are
-- identical. Spec: .agents/IP_SPEC_fifo.md ("claude_fifo_sync (native)").
--
-- Behaviour (see the SV header for the full description):
--   Any DEPTH; pointers wrap at DEPTH - 1 by compare; a separate fill counter
--   gives count / full / empty / almost_*, all from flops. A write when full or a
--   read when empty is refused and sets the sticky overflow / underflow flag.
--   clr flushes (wr_en / rd_en in the same cycle are ignored).
--   FWFT = 0: rd_data = entry popped RL cycles earlier (RL = 1, 2 with ECC),
--   held until the next pop. FWFT = 1: head while not empty, 0 while empty;
--   MEM_STYLE 0 without ECC reads the flop array directly, every other
--   configuration prefetches into an output buffer of RL + 1 entries.
--   Storage: 0 flops, 1 inferred two-port RAM, 2 sram_macro_dp (IP/system/sram;
--   bound through a component so the other styles need no sram files). Never
--   reset (spec D-F5). ECC_EN = 1: SECDED per entry (claude_ecc_enc / _dec), the
--   decoder in its own pipeline cycle; ecc_corr / ecc_uncorr one pulse per
--   delivered entry; ecc_inj as the sram's ecc_inj_i.
--   DFT: test_mode_i / scan_en_i present and unused (DFT0, see the SV header).
--
-- Generics:
--   W         : entry width, 1..65536 (default 32); MEM_STYLE 2: 1..128;
--               ECC_EN 1: 1..4096
--   DEPTH     : entries, 1..65535 (default 16), any value; FWFT 1 with MEM_STYLE 1 / 2
--               or ECC_EN 1 (prefetch): >= 2 + RL (3, or 4 with ECC)
--   FWFT      : 0 = standard read (default), 1 = first-word fall-through
--   MEM_STYLE : 0 = flops (default), 1 = inferred RAM, 2 = sram macro
--   TECH      : MEM_STYLE 2 only: sram_pkg TECH_* code, 0..6 (default 0 = GENERIC)
--   ECC_EN    : 1 = SECDED on every entry, 0 = none (default)
-- Fill-count / threshold width: fifo_cw(DEPTH) = ceil(log2(DEPTH + 1)) (no generic: Quartus
-- rejects a generic default that uses an earlier generic).

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.claude_ecc_pkg.all;
use work.claude_fifo_pkg.all;

entity claude_fifo_sync is
  generic (
    W         : positive := 32;            -- entry width
    DEPTH     : positive := 16;            -- entries (any value)
    FWFT      : natural  := 0;             -- 1 = first-word fall-through
    MEM_STYLE : natural  := 0;             -- 0 flops, 1 inferred RAM, 2 sram macro
    TECH      : natural  := 0;             -- MEM_STYLE 2: sram TECH_* (0 = GENERIC)
    ECC_EN    : natural  := 0              -- 1 = SECDED per entry
  );
  port (
    clk          : in  std_ulogic;                         -- clock
    rst_n        : in  std_ulogic;                         -- sync active-low reset
    clr          : in  std_ulogic;                         -- sync flush

    -- Write side
    wr_en        : in  std_ulogic;                         -- push wr_data (ignored while full)
    wr_data      : in  std_ulogic_vector(W - 1 downto 0);  -- entry to push
    full         : out std_ulogic;                         -- no room

    -- Read side
    rd_en        : in  std_ulogic;                         -- pop (ignored while empty)
    rd_data      : out std_ulogic_vector(W - 1 downto 0);  -- popped entry / head
    empty        : out std_ulogic;                         -- nothing to read

    -- Level and flags
    count        : out std_ulogic_vector(fifo_cw(DEPTH) - 1 downto 0); -- fill level, 0..DEPTH
    af_thresh    : in  std_ulogic_vector(fifo_cw(DEPTH) - 1 downto 0); -- almost_full threshold
    ae_thresh    : in  std_ulogic_vector(fifo_cw(DEPTH) - 1 downto 0); -- almost_empty threshold
    almost_full  : out std_ulogic;                         -- registered
    almost_empty : out std_ulogic;                         -- registered
    overflow     : out std_ulogic;                         -- sticky: wr_en while full
    underflow    : out std_ulogic;                         -- sticky: rd_en while empty

    -- ECC (ECC_EN = 1; otherwise inputs ignored, outputs 0)
    ecc_inj      : in  std_ulogic_vector(1 downto 0);      -- arm 1-bit (0) / 2-bit (1) error
    ecc_corr     : out std_ulogic;                         -- pulse: delivered entry corrected
    ecc_uncorr   : out std_ulogic;                         -- pulse: delivered entry uncorrectable

    -- DFT
    test_mode_i  : in  std_ulogic;                         -- test mode (unused)
    scan_en_i    : in  std_ulogic                          -- scan shift enable (unused)
  );
end entity claude_fifo_sync;

architecture rtl of claude_fifo_sync is

  -- Derived sizes (as the SV localparams).
  function ecc_bits(k : positive; en : natural) return natural is
  begin
    if en /= 0 then
      return ecc_check_bits(k);
    end if;
    return 0;
  end function ecc_bits;

  function sel(c : boolean; a : natural; b : natural) return natural is
  begin
    if c then
      return a;
    end if;
    return b;
  end function sel;

  constant CW       : positive := fifo_cw(DEPTH);                      -- fill-count width
  constant AW_C     : positive := sel(DEPTH > 1, fifo_clog2(DEPTH), 1);  -- storage address
  constant SW_C     : positive := W + ecc_bits(W, ECC_EN);               -- stored width
  constant DIRECT_C : boolean  := MEM_STYLE = 0 and ECC_EN = 0;          -- flop read, no pipe
  constant RL_C     : positive := 1 + ECC_EN;                            -- read pipeline stages
  constant PREF_C   : boolean  := FWFT /= 0 and not DIRECT_C;            -- FWFT prefetch
  constant OBD_C    : positive := RL_C + 1;                              -- output buffer depth

  constant LAST_ADDR_C : unsigned(AW_C - 1 downto 0) := to_unsigned(DEPTH - 1, AW_C);
  constant DEPTH_CNT_C : unsigned(CW - 1 downto 0)   := to_unsigned(DEPTH, CW);

  -- sram_macro_dp (IP/system/sram) through a component: only elaborated, and
  -- therefore only needed, when MEM_STYLE = 2. Port widths use the component's
  -- own D generic (clog2 as in sram_pkg).
  component sram_macro_dp is
    generic (
      TECH       : natural  := 0;
      W          : positive := 32;
      D          : positive := 1024;
      NLANES     : positive := 4;
      COMMON_CLK : natural  := 1
    );
    port (
      a_clk       : in  std_ulogic;
      a_cs_i      : in  std_ulogic;
      a_we_i      : in  std_ulogic;
      a_addr_i    : in  std_ulogic_vector(fifo_clog2(D) - 1 downto 0);
      a_wdata_i   : in  std_ulogic_vector(W - 1 downto 0);
      a_lane_we_i : in  std_ulogic_vector(NLANES - 1 downto 0);
      a_rdata_o   : out std_ulogic_vector(W - 1 downto 0);
      b_clk       : in  std_ulogic;
      b_cs_i      : in  std_ulogic;
      b_we_i      : in  std_ulogic;
      b_addr_i    : in  std_ulogic_vector(fifo_clog2(D) - 1 downto 0);
      b_wdata_i   : in  std_ulogic_vector(W - 1 downto 0);
      b_lane_we_i : in  std_ulogic_vector(NLANES - 1 downto 0);
      b_rdata_o   : out std_ulogic_vector(W - 1 downto 0);
      ls_i        : in  std_ulogic;
      ds_i        : in  std_ulogic;
      sd_i        : in  std_ulogic
    );
  end component sram_macro_dp;

  type mem_t is array (0 to DEPTH - 1) of std_ulogic_vector(SW_C - 1 downto 0);

  -- Control
  signal full_q         : std_ulogic;
  signal empty_q        : std_ulogic;
  signal wr_acc         : std_ulogic;              -- accepted write
  signal rd_acc         : std_ulogic;              -- accepted read
  signal st_re          : std_ulogic;              -- storage read issued
  signal adv_rd         : std_ulogic;              -- advance the storage read pointer
  signal wr_ptr_q       : unsigned(AW_C - 1 downto 0);
  signal rd_ptr_q       : unsigned(AW_C - 1 downto 0);
  signal wr_ptr_d       : unsigned(AW_C - 1 downto 0);
  signal rd_ptr_d       : unsigned(AW_C - 1 downto 0);
  signal count_q        : unsigned(CW - 1 downto 0);
  signal count_d        : unsigned(CW - 1 downto 0);
  signal empty_d        : std_ulogic;              -- empty next cycle (read-path generate)
  signal almost_full_q  : std_ulogic;
  signal af_zero        : std_ulogic;              -- af_thresh = 0 (reset value of almost_full)
  signal full_d         : std_ulogic;              -- flags for count_d
  signal almost_full_d  : std_ulogic;
  signal almost_empty_d : std_ulogic;
  signal cnt_empty_d    : std_ulogic;
  signal almost_empty_q : std_ulogic;
  signal overflow_q     : std_ulogic;
  signal underflow_q    : std_ulogic;

  -- Data path
  signal st_wdata   : std_ulogic_vector(SW_C - 1 downto 0);  -- stored word
  signal st_rdata   : std_ulogic_vector(SW_C - 1 downto 0);  -- word read, cycle after st_re
  signal mem_comb   : std_ulogic_vector(SW_C - 1 downto 0);  -- MEM_STYLE 0: word at rd_ptr
  signal v1_q       : std_ulogic;                            -- st_rdata valid
  signal res_v      : std_ulogic;                            -- result valid
  signal res_data   : std_ulogic_vector(W - 1 downto 0);
  signal res_corr   : std_ulogic;
  signal res_unc    : std_ulogic;
  signal ecc_corr_s : std_ulogic;
  signal ecc_unc_s  : std_ulogic;

begin

  -----------------------------------------------------------------------------
  -- Parameter checks (rtl.md 4f)
  -----------------------------------------------------------------------------
  assert W >= 1 and W <= 65536 and (MEM_STYLE /= 2 or W <= 128) and (ECC_EN = 0 or W <= 4096)
    report "claude_fifo_sync: W = " & integer'image(W) &
           " out of range [1, 65536] (MEM_STYLE 2: 128, ECC_EN 1: 4096)"
    severity failure;
  assert DEPTH >= 1 and DEPTH <= 65535
    report "claude_fifo_sync: DEPTH = " & integer'image(DEPTH) & " out of range [1, 65535]"
    severity failure;
  assert FWFT <= 1
    report "claude_fifo_sync: FWFT = " & integer'image(FWFT) & " out of range [0, 1]"
    severity failure;
  assert MEM_STYLE <= 2
    report "claude_fifo_sync: MEM_STYLE = " & integer'image(MEM_STYLE) & " out of range [0, 2]"
    severity failure;
  assert TECH <= 6
    report "claude_fifo_sync: TECH = " & integer'image(TECH) & " out of range [0, 6]"
    severity failure;
  assert ECC_EN <= 1
    report "claude_fifo_sync: ECC_EN = " & integer'image(ECC_EN) & " out of range [0, 1]"
    severity failure;
  -- FWFT prefetch: an entry needs 2 + RL edges to reach the output buffer, so a smaller
  -- DEPTH would be full and empty at once (spec v1.3, user decision 2026-12-08).
  assert not (FWFT = 1 and (MEM_STYLE /= 0 or ECC_EN /= 0) and DEPTH < 3 + ECC_EN)
    report "claude_fifo_sync: DEPTH = " & integer'image(DEPTH) & " below 2 + RL = " &
           integer'image(3 + ECC_EN) & " for FWFT with MEM_STYLE / ECC_EN"
    severity failure;

  -----------------------------------------------------------------------------
  -- Control: accepted accesses, pointers, fill count, flags
  -----------------------------------------------------------------------------
  wr_acc <= wr_en and not full_q and not clr;
  rd_acc <= rd_en and not empty_q and not clr;
  adv_rd <= st_re when PREF_C else rd_acc;

  -- Fill level: +1 per accepted write, -1 per accepted read.
  p_count_d : process (all)
  begin
    count_d <= count_q;
    if clr = '1' then
      count_d <= (others => '0');
    elsif wr_acc = '1' and rd_acc = '0' then
      count_d <= count_q + 1;
    elsif wr_acc = '0' and rd_acc = '1' then
      count_d <= count_q - 1;
    end if;
  end process p_count_d;

  -- Flag values for the next-state fill level (registered below).
  af_zero        <= '1' when unsigned(af_thresh) = 0 else '0';
  full_d         <= '1' when count_d = DEPTH_CNT_C else '0';
  almost_full_d  <= '1' when count_d >= unsigned(af_thresh) else '0';
  almost_empty_d <= '1' when count_d <= unsigned(ae_thresh) else '0';
  cnt_empty_d    <= '1' when count_d = 0 else '0';

  -- Fill level and flags, all registered from the next-state values.
  p_count : process (clk)
  begin
    if rising_edge(clk) then
      if rst_n = '0' then
        count_q        <= (others => '0');
        full_q         <= '0';
        almost_full_q  <= af_zero;
        almost_empty_q <= '1';
      else
        count_q        <= count_d;
        full_q         <= full_d;
        almost_full_q  <= almost_full_d;
        almost_empty_q <= almost_empty_d;
      end if;
    end if;
  end process p_count;

  -- Empty: fill level 0, or (FWFT prefetch) nothing in the output buffer;
  -- empty_d is decoded in the read-path generate (g_prefetch / g_direct_read).
  p_empty : process (clk)
  begin
    if rising_edge(clk) then
      if rst_n = '0' then
        empty_q <= '1';
      else
        empty_q <= empty_d;
      end if;
    end if;
  end process p_empty;

  -- Sticky refused-access flags.
  p_sticky : process (clk)
  begin
    if rising_edge(clk) then
      if rst_n = '0' or clr = '1' then
        overflow_q  <= '0';
        underflow_q <= '0';
      else
        overflow_q  <= overflow_q or (wr_en and full_q);
        underflow_q <= underflow_q or (rd_en and empty_q);
      end if;
    end if;
  end process p_sticky;

  -- Storage pointers, wrapping at DEPTH - 1: next-state decode (defaults hold) ...
  p_ptr_d : process (all)
  begin
    wr_ptr_d <= wr_ptr_q;
    rd_ptr_d <= rd_ptr_q;
    if clr = '1' then
      wr_ptr_d <= (others => '0');
      rd_ptr_d <= (others => '0');
    else
      if wr_acc = '1' then
        if wr_ptr_q = LAST_ADDR_C then
          wr_ptr_d <= (others => '0');
        else
          wr_ptr_d <= wr_ptr_q + 1;
        end if;
      end if;
      if adv_rd = '1' then
        if rd_ptr_q = LAST_ADDR_C then
          rd_ptr_d <= (others => '0');
        else
          rd_ptr_d <= rd_ptr_q + 1;
        end if;
      end if;
    end if;
  end process p_ptr_d;

  -- ... and the registers only.
  p_ptr : process (clk)
  begin
    if rising_edge(clk) then
      if rst_n = '0' then
        wr_ptr_q <= (others => '0');
        rd_ptr_q <= (others => '0');
      else
        wr_ptr_q <= wr_ptr_d;
        rd_ptr_q <= rd_ptr_d;
      end if;
    end if;
  end process p_ptr;

  full         <= full_q;
  empty        <= empty_q;
  count        <= std_ulogic_vector(count_q);
  almost_full  <= almost_full_q;
  almost_empty <= almost_empty_q;
  overflow     <= overflow_q;
  underflow    <= underflow_q;

  -----------------------------------------------------------------------------
  -- Write data: ECC encode and error injection
  -----------------------------------------------------------------------------
  g_enc : if ECC_EN /= 0 generate
    signal inj_q : std_ulogic_vector(1 downto 0);        -- armed injection
    signal code  : std_ulogic_vector(SW_C - 1 downto 0); -- encoded entry
    signal flip  : std_ulogic_vector(SW_C - 1 downto 0); -- injected bit flips
  begin
    u_enc : entity work.claude_ecc_enc
      generic map (
        K => W
      )
      port map (
        data_i => wr_data,
        code_o => code
      );

    p_flip : process (all)
    begin
      flip <= (others => '0');
      if inj_q(1) = '1' then
        flip(1 downto 0) <= "11";
      elsif inj_q(0) = '1' then
        flip(0) <= '1';
      end if;
    end process p_flip;
    st_wdata <= code xor flip;

    -- Armed error injection (as the sram's ecc_inj_i).
    p_inject : process (clk)
    begin
      if rising_edge(clk) then
        if rst_n = '0' or clr = '1' then
          inj_q <= "00";
        elsif wr_acc = '1' then
          inj_q <= ecc_inj;
        else
          inj_q <= inj_q or ecc_inj;
        end if;
      end if;
    end process p_inject;
  end generate g_enc;

  g_no_enc : if ECC_EN = 0 generate
    st_wdata <= wr_data;  -- ecc_inj is not read
  end generate g_no_enc;

  -----------------------------------------------------------------------------
  -- Storage
  -----------------------------------------------------------------------------
  g_flops : if MEM_STYLE = 0 generate
    signal mem_q : mem_t;                                 -- storage array, not reset
    signal raw_q : std_ulogic_vector(SW_C - 1 downto 0);  -- read register
  begin
    -- Storage array: written only on an accepted write.
    p_mem : process (clk)
    begin
      if rising_edge(clk) then
        if wr_acc = '1' then
          mem_q(to_integer(wr_ptr_q)) <= st_wdata;
        end if;
      end if;
    end process p_mem;

    mem_comb <= mem_q(to_integer(rd_ptr_q));

    -- Read register: loads only on a storage read; reset so it is never X.
    p_raw : process (clk)
    begin
      if rising_edge(clk) then
        if rst_n = '0' or clr = '1' then
          raw_q <= (others => '0');
        elsif st_re = '1' then
          raw_q <= mem_comb;
        end if;
      end if;
    end process p_raw;
    st_rdata <= raw_q;
  end generate g_flops;

  g_ram : if MEM_STYLE = 1 generate
    signal ram   : mem_t;                                 -- inferred two-port RAM
    signal ram_q : std_ulogic_vector(SW_C - 1 downto 0);  -- RAM read register (no reset)
  begin
    -- RAM write port.
    p_ram_wr : process (clk)
    begin
      if rising_edge(clk) then
        if wr_acc = '1' then
          ram(to_integer(wr_ptr_q)) <= st_wdata;
        end if;
      end if;
    end process p_ram_wr;

    -- RAM read port, synchronous read.
    p_ram_rd : process (clk)
    begin
      if rising_edge(clk) then
        if st_re = '1' then
          ram_q <= ram(to_integer(rd_ptr_q));
        end if;
      end if;
    end process p_ram_rd;

    st_rdata <= ram_q;
    mem_comb <= (others => '0');
  end generate g_ram;

  g_sram : if MEM_STYLE = 2 generate
    constant MD_C        : positive := 2 ** AW_C;  -- macro depth: DEPTH rounded up to 2**n
    signal unused_a_rdata : std_ulogic_vector(SW_C - 1 downto 0);  -- port A only writes
  begin
    u_mem : sram_macro_dp
      generic map (
        TECH       => TECH,
        W          => SW_C,
        D          => MD_C,
        NLANES     => 1,
        COMMON_CLK => 1
      )
      port map (
        a_clk       => clk,
        a_cs_i      => wr_acc,
        a_we_i      => '1',
        a_addr_i    => std_ulogic_vector(wr_ptr_q),
        a_wdata_i   => st_wdata,
        a_lane_we_i => "1",
        a_rdata_o   => unused_a_rdata,
        b_clk       => clk,
        b_cs_i      => st_re,
        b_we_i      => '0',
        b_addr_i    => std_ulogic_vector(rd_ptr_q),
        b_wdata_i   => (others => '0'),
        b_lane_we_i => "0",
        b_rdata_o   => st_rdata,
        ls_i        => '0',
        ds_i        => '0',
        sd_i        => '0'
      );

    mem_comb <= (others => '0');
  end generate g_sram;

  -----------------------------------------------------------------------------
  -- Read pipeline: storage read (v1) [-> ECC decode register (v2)] -> result
  -----------------------------------------------------------------------------

  -- Storage read valid.
  p_v1 : process (clk)
  begin
    if rising_edge(clk) then
      if rst_n = '0' or clr = '1' then
        v1_q <= '0';
      else
        v1_q <= st_re;
      end if;
    end if;
  end process p_v1;

  g_dec : if ECC_EN /= 0 generate
    signal dec_data   : std_ulogic_vector(W - 1 downto 0);
    signal dec_single : std_ulogic;
    signal dec_double : std_ulogic;
    signal v2_q       : std_ulogic;                         -- decoded result valid
    signal dec_q      : std_ulogic_vector(W - 1 downto 0);  -- decoded result
    signal corr_q     : std_ulogic;                         -- corrected (pulse with v2_q)
    signal unc_q      : std_ulogic;                         -- uncorrectable (pulse with v2_q)
  begin
    u_dec : entity work.claude_ecc_dec
      generic map (
        K => W
      )
      port map (
        code_i   => st_rdata,
        data_o   => dec_data,
        single_o => dec_single,
        double_o => dec_double
      );

    -- Decoder register: its own pipeline cycle; loads only on a valid read.
    p_dec : process (clk)
    begin
      if rising_edge(clk) then
        if rst_n = '0' or clr = '1' then
          dec_q <= (others => '0');
        elsif v1_q = '1' then
          dec_q <= dec_data;
        end if;
      end if;
    end process p_dec;

    -- Decoder flags: one-cycle pulses, valid with v2_q; and the result valid.
    p_dec_flags : process (clk)
    begin
      if rising_edge(clk) then
        if rst_n = '0' or clr = '1' then
          corr_q <= '0';
          unc_q  <= '0';
          v2_q   <= '0';
        else
          corr_q <= v1_q and dec_single;
          unc_q  <= v1_q and dec_double;
          v2_q   <= v1_q;
        end if;
      end if;
    end process p_dec_flags;

    res_v    <= v2_q;
    res_data <= dec_q;
    res_corr <= corr_q;
    res_unc  <= unc_q;
  end generate g_dec;

  g_no_dec : if ECC_EN = 0 generate
    res_v    <= v1_q;
    res_data <= st_rdata(W - 1 downto 0);
    res_corr <= '0';
    res_unc  <= '0';
  end generate g_no_dec;

  -----------------------------------------------------------------------------
  -- Read side
  -----------------------------------------------------------------------------
  g_prefetch : if PREF_C generate
    -- FWFT with a read pipeline: issue storage reads ahead into an output buffer
    -- of OBD_C = RL_C + 1 entries (pop-adjusted issue rule: one entry per clock).
    type ob_t is array (0 to OBD_C - 1) of std_ulogic_vector(W + 1 downto 0);  -- unc, corr, data
    signal ob_mem     : ob_t;
    signal ob_wp_q    : natural range 0 to OBD_C - 1;
    signal ob_rp_q    : natural range 0 to OBD_C - 1;
    signal ob_wp_d    : natural range 0 to OBD_C - 1;
    signal ob_rp_d    : natural range 0 to OBD_C - 1;
    signal ob_cnt_q   : unsigned(2 downto 0);   -- buffered entries
    signal ob_cnt_d   : unsigned(2 downto 0);
    signal infl_q     : unsigned(2 downto 0);   -- reads issued, result not yet buffered
    signal st_cnt_q   : unsigned(CW - 1 downto 0);  -- entries in storage not yet read
    signal head       : std_ulogic_vector(W + 1 downto 0);
    signal ecc_corr_q : std_ulogic;
    signal ecc_unc_q  : std_ulogic;
    signal rd_acc_n   : natural range 0 to 1;
  begin
    rd_acc_n <= 1 when rd_acc = '1' else 0;
    st_re    <= '1' when st_cnt_q /= 0 and
                         to_integer(ob_cnt_q) + to_integer(infl_q) - rd_acc_n < OBD_C
                else '0';

    -- Buffered-entry count next cycle (drives empty_q).
    p_ob_cnt_d : process (all)
    begin
      ob_cnt_d <= ob_cnt_q;
      if clr = '1' then
        ob_cnt_d <= (others => '0');
      elsif res_v = '1' and rd_acc = '0' then
        ob_cnt_d <= ob_cnt_q + 1;
      elsif res_v = '0' and rd_acc = '1' then
        ob_cnt_d <= ob_cnt_q - 1;
      end if;
    end process p_ob_cnt_d;
    empty_d <= '1' when ob_cnt_d = 0 else '0';

    -- Output buffer pointers, wrapping at OBD - 1: next-state decode.
    p_ob_ptr_d : process (all)
    begin
      ob_wp_d <= ob_wp_q;
      ob_rp_d <= ob_rp_q;
      if clr = '1' then
        ob_wp_d <= 0;
        ob_rp_d <= 0;
      else
        if res_v = '1' then
          if ob_wp_q = OBD_C - 1 then
            ob_wp_d <= 0;
          else
            ob_wp_d <= ob_wp_q + 1;
          end if;
        end if;
        if rd_acc = '1' then
          if ob_rp_q = OBD_C - 1 then
            ob_rp_d <= 0;
          else
            ob_rp_d <= ob_rp_q + 1;
          end if;
        end if;
      end if;
    end process p_ob_ptr_d;

    -- Prefetch bookkeeping.
    p_pref : process (clk)
    begin
      if rising_edge(clk) then
        if rst_n = '0' or clr = '1' then
          ob_wp_q  <= 0;
          ob_rp_q  <= 0;
          ob_cnt_q <= (others => '0');
          infl_q   <= (others => '0');
          st_cnt_q <= (others => '0');
        else
          ob_cnt_q <= ob_cnt_d;
          ob_wp_q  <= ob_wp_d;
          ob_rp_q  <= ob_rp_d;
          if st_re = '1' and res_v = '0' then
            infl_q <= infl_q + 1;
          elsif st_re = '0' and res_v = '1' then
            infl_q <= infl_q - 1;
          end if;
          if wr_acc = '1' and st_re = '0' then
            st_cnt_q <= st_cnt_q + 1;
          elsif wr_acc = '0' and st_re = '1' then
            st_cnt_q <= st_cnt_q - 1;
          end if;
        end if;
      end if;
    end process p_pref;

    -- Output buffer storage: loads only when a result arrives.
    p_ob : process (clk)
    begin
      if rising_edge(clk) then
        if rst_n = '0' then
          ob_mem <= (others => (others => '0'));
        elsif res_v = '1' then
          ob_mem(ob_wp_q) <= res_unc & res_corr & res_data;
        end if;
      end if;
    end process p_ob;

    head    <= ob_mem(ob_rp_q);
    rd_data <= (others => '0') when empty_q = '1' else head(W - 1 downto 0);

    -- ECC pulses: the cycle after the entry is popped.
    p_ecc_pulse : process (clk)
    begin
      if rising_edge(clk) then
        if rst_n = '0' or clr = '1' then
          ecc_corr_q <= '0';
          ecc_unc_q  <= '0';
        else
          ecc_corr_q <= rd_acc and head(W);
          ecc_unc_q  <= rd_acc and head(W + 1);
        end if;
      end if;
    end process p_ecc_pulse;
    ecc_corr_s <= ecc_corr_q;
    ecc_unc_s  <= ecc_unc_q;
  end generate g_prefetch;

  g_direct_read : if not PREF_C generate
    -- Standard read, or FWFT straight from the flop array.
    st_re      <= rd_acc when FWFT = 0 else '0';
    empty_d    <= cnt_empty_d;  -- no output buffer: empty with the fill level

    -- FWFT, MEM_STYLE 0, no ECC: head straight from the flop array.
    g_fwft_flops : if FWFT /= 0 generate
      rd_data <= (others => '0') when empty_q = '1' else mem_comb(W - 1 downto 0);
    end generate g_fwft_flops;

    -- The result register (decoder or flop read register) holds by itself.
    g_hold_self : if FWFT = 0 and (ECC_EN /= 0 or MEM_STYLE = 0) generate
      rd_data <= res_data;
    end generate g_hold_self;

    -- RAM / SRAM, no ECC: show the fresh read, then hold it.
    g_hold_mux : if FWFT = 0 and ECC_EN = 0 and MEM_STYLE /= 0 generate
      signal hold_q : std_ulogic_vector(W - 1 downto 0);  -- last delivered entry
    begin
      p_hold : process (clk)
      begin
        if rising_edge(clk) then
          if rst_n = '0' or clr = '1' then
            hold_q <= (others => '0');
          elsif res_v = '1' then
            hold_q <= res_data;
          end if;
        end if;
      end process p_hold;
      rd_data <= res_data when res_v = '1' else hold_q;
    end generate g_hold_mux;

    -- ECC pulses: the decoder's flag flops (0 without ECC).
    ecc_corr_s <= res_corr;
    ecc_unc_s  <= res_unc;
  end generate g_direct_read;

  ecc_corr   <= ecc_corr_s;
  ecc_uncorr <= ecc_unc_s;

end architecture rtl;
