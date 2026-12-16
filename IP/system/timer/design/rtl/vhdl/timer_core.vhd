-- timer_core.vhd — Timer IP core logic (VHDL-2008).
--
-- 32-bit down-counter with 8-bit pre-scaler, repeat / one-shot modes, RESTART
-- force-reload, LOAD=0 minimum-count protection, the underflow interrupt cause and
-- event, debug freeze, soft reset and idle_o (.agents/IP_SPEC_sideband.md,
-- IP_SPEC_event.md; side-band retrofit 2026-12-16).
--
-- Port-for-port and cycle-for-cycle equivalent to timer_core.sv; the behaviour is
-- documented there.

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity timer_core is
  generic (
    DATA_W : positive := 32  -- counter / load value width
  );
  port (
    -- Clock and synchronous active-low reset
    clk             : in  std_ulogic;                             -- system clock
    rst_n           : in  std_ulogic;                             -- sync active-low reset

    -- From the register file
    ctrl_en         : in  std_ulogic;                             -- CTRL.EN
    ctrl_mode       : in  std_ulogic;                             -- CTRL.MODE (0=repeat 1=oneshot)
    ctrl_prescale   : in  std_ulogic_vector(7 downto 0);          -- CTRL.PRESCALE
    ctrl_restart    : in  std_ulogic;                             -- CTRL.RESTART pulse
    load_val        : in  std_ulogic_vector(DATA_W - 1 downto 0); -- LOAD
    freeze          : in  std_ulogic;                             -- debug freeze
    soft_rst        : in  std_ulogic;                             -- soft reset pulse
    evt_en          : in  std_ulogic;                             -- EVT_EN(0)
    bus_act         : in  std_ulogic;                             -- register access

    -- To the register file
    hw_count_val    : out std_ulogic_vector(DATA_W - 1 downto 0); -- current count
    hw_active       : out std_ulogic;                             -- counter running
    ev_underflow    : out std_ulogic;                             -- underflow pulse

    -- Side-band outputs
    evt_underflow_o : out std_ulogic;                             -- event pulse
    idle_o          : out std_ulogic;                             -- idle (registered)
    test_mode_i     : in  std_ulogic                              -- DFT: idle_o = 0
  );
end entity timer_core;

architecture rtl of timer_core is

  signal prescale_cnt_q : unsigned(7 downto 0);
  signal count_q        : unsigned(DATA_W - 1 downto 0);
  signal active_q       : std_ulogic;
  signal en_prev_q      : std_ulogic;

  signal core_rst       : std_ulogic;
  signal tick           : std_ulogic;
  signal load_pulse     : std_ulogic;
  signal underflow      : std_ulogic;
  signal ev_q, evt_q    : std_ulogic;

  signal quiet          : std_ulogic;
  signal quiet_cnt      : unsigned(1 downto 0);
  signal idle_q         : std_ulogic;

  -- LOAD=0 protection: minimum reload value is 1 to prevent infinite underflow loops
  signal safe_load_val  : unsigned(DATA_W - 1 downto 0);

begin

  core_rst <= (not rst_n) or soft_rst;

  -- -------------------------------------------------------------------------
  -- EN rising-edge detection: reload counter when EN transitions 0->1
  -- -------------------------------------------------------------------------
  p_en_edge : process(clk) is
  begin
    if rising_edge(clk) then
      if core_rst = '1' then
        en_prev_q <= '0';
      else
        en_prev_q <= ctrl_en;
      end if;
    end if;
  end process p_en_edge;

  load_pulse <= ctrl_en and (not en_prev_q);

  safe_load_val <= to_unsigned(1, DATA_W)
                   when unsigned(load_val) = to_unsigned(0, DATA_W)
                   else unsigned(load_val);

  -- -------------------------------------------------------------------------
  -- Pre-scaler: counts from ctrl_prescale down to 0, wraps, and asserts tick.
  -- Holds at the reload value while disabled, on RESTART and while the counter is
  -- stopped; holds while frozen.
  -- -------------------------------------------------------------------------
  p_prescaler : process(clk) is
  begin
    if rising_edge(clk) then
      if core_rst = '1' then
        prescale_cnt_q <= (others => '0');
      elsif ctrl_en = '0' or ctrl_restart = '1' or
            (active_q = '0' and load_pulse = '0') then
        prescale_cnt_q <= unsigned(ctrl_prescale);
      elsif freeze = '0' then
        if prescale_cnt_q = to_unsigned(0, 8) then
          prescale_cnt_q <= unsigned(ctrl_prescale);
        else
          prescale_cnt_q <= prescale_cnt_q - to_unsigned(1, 8);
        end if;
      end if;
    end if;
  end process p_prescaler;

  tick <= ctrl_en and (not freeze) when prescale_cnt_q = to_unsigned(0, 8) else '0';

  -- -------------------------------------------------------------------------
  -- Main down-counter and active flag.
  -- -------------------------------------------------------------------------
  p_counter : process(clk) is
  begin
    if rising_edge(clk) then
      if core_rst = '1' then
        count_q  <= (others => '0');
        active_q <= '0';
      else
        if load_pulse = '1' then
          -- EN just asserted: load counter and mark as active.
          count_q  <= safe_load_val;
          active_q <= '1';
        elsif ctrl_en = '1' and ctrl_restart = '1' and active_q = '1' then
          -- Force-reload while running; a no-op when disabled.
          count_q <= safe_load_val;
        elsif active_q = '1' and tick = '1' then
          if count_q = to_unsigned(0, DATA_W) then
            if ctrl_mode = '0' then
              -- Repeat mode: reload with LOAD=0 protection and continue.
              count_q  <= safe_load_val;
              active_q <= '1';
            else
              -- One-shot mode: stop after underflow.
              count_q  <= (others => '0');
              active_q <= '0';
            end if;
          else
            count_q <= count_q - to_unsigned(1, DATA_W);
          end if;
        elsif ctrl_en = '0' then
          -- EN deasserted: stop counter.
          active_q <= '0';
        end if;
      end if;
    end if;
  end process p_counter;

  underflow <= active_q and tick
               when (count_q = to_unsigned(0, DATA_W))
               else '0';

  -- -------------------------------------------------------------------------
  -- Underflow pulses: interrupt cause and event (registered)
  -- -------------------------------------------------------------------------
  p_pulses : process(clk) is
  begin
    if rising_edge(clk) then
      if core_rst = '1' then
        ev_q  <= '0';
        evt_q <= '0';
      else
        ev_q  <= underflow;
        evt_q <= underflow and evt_en;
      end if;
    end if;
  end process p_pulses;

  ev_underflow    <= ev_q;
  evt_underflow_o <= evt_q;
  hw_count_val    <= std_ulogic_vector(count_q);
  hw_active       <= active_q;

  -- -------------------------------------------------------------------------
  -- idle_o: nothing in the IP will change without an input
  -- -------------------------------------------------------------------------
  quiet <= '1' when bus_act = '0' and active_q = '0' and ctrl_en = en_prev_q and
                    prescale_cnt_q = unsigned(ctrl_prescale) and ev_q = '0' and
                    evt_q = '0'
           else '0';

  p_idle : process(clk) is
  begin
    if rising_edge(clk) then
      if rst_n = '0' then
        quiet_cnt <= (others => '0');
        idle_q    <= '0';
      else
        if quiet = '0' then
          quiet_cnt <= (others => '0');
        elsif quiet_cnt /= 3 then
          quiet_cnt <= quiet_cnt + 1;
        end if;
        if quiet = '1' and quiet_cnt = 3 and test_mode_i = '0' then
          idle_q <= '1';
        else
          idle_q <= '0';
        end if;
      end if;
    end if;
  end process p_idle;

  idle_o <= idle_q;

end architecture rtl;
