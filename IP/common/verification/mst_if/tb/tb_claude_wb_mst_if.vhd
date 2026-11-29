-- tb_claude_wb_mst_if.vhd — Pure-VHDL loopback testbench for claude_wb_mst_if (GHDL).
--
--   mst_if_stim ─ mem_* ─► claude_wb_mst_if (DUT) ─ Wishbone ─► retry injector
--                 ─► claude_wb_mem_if ─ mem_* ─► claude_mem_model
--
-- VHDL twin of tb_claude_wb_mst_if.sv, so the VHDL adapters are verified on GHDL with no
-- SV. mst_if_stim runs the tests and checks the DUT's mem_* side; the monitor below checks
-- the Wishbone B4 classic master rules (STB only with CYC, a cycle held with the same fields
-- until ACK / ERR / RTY, the bus idle for a clock after every termination, SEL = mem_be on
-- reads and writes) and, end to end, that each accepted request appears on the bus with
-- the same direction, address, selects and data, and that every retry repeats it.
--
-- Retry injector: the signed-off slave adapter never answers RTY, so for an attempt the
-- injector has chosen it hides STB from the slave and answers RTY itself one clock later.
-- It is driven by mst_if_stim's throttle knob (0 in the first pass: no retries; N: about
-- 1 attempt in N+1 retried), never more than MAX_RETRY in a row, so every request
-- completes. Exhausting the retries (mem_err, no further cycle) is a directed test of the
-- SV testbench (test_retry), which is not protocol-neutral, and is proven by formal.
--
-- Generics: DATA_W (8, 16, 32 or 64), ADDR_W (32), MAX_RETRY (0..255).

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;

entity tb_claude_wb_mst_if is
  generic (
    DATA_W    : positive := 32;
    ADDR_W    : positive := 32;
    MAX_RETRY : natural  := 4
  );
end entity tb_claude_wb_mst_if;

architecture sim of tb_claude_wb_mst_if is

  constant STRB_W     : positive := DATA_W / 8;
  constant CLK_PERIOD : time     := 10 ns;

  signal clk   : std_ulogic := '0';
  signal rst_n : std_ulogic;
  signal rst   : std_ulogic;

  signal mem_req, mem_gnt, mem_we, mem_rvalid, mem_err : std_ulogic;
  signal mem_addr  : std_ulogic_vector(ADDR_W - 1 downto 0);
  signal mem_be    : std_ulogic_vector(STRB_W - 1 downto 0);
  signal mem_wdata : std_ulogic_vector(DATA_W - 1 downto 0);
  signal mem_rdata : std_ulogic_vector(DATA_W - 1 downto 0);
  signal mem_prot  : std_ulogic_vector(2 downto 0);

  signal CYC, STB, WE, ACK, ERR, RTY : std_ulogic;
  signal ADR   : std_ulogic_vector(ADDR_W - 1 downto 0);
  signal DAT_W : std_ulogic_vector(DATA_W - 1 downto 0);  -- master to slave
  signal DAT_R : std_ulogic_vector(DATA_W - 1 downto 0);  -- slave to master
  signal SEL   : std_ulogic_vector(STRB_W - 1 downto 0);
  signal s_stb : std_ulogic;                              -- STB as the slave adapter sees it

  -- retry injector
  signal stb_q      : std_ulogic := '0';  -- STB at the previous edge
  signal inj_q      : std_ulogic := '0';  -- the attempt in progress is retried
  signal inj_next_q : std_ulogic := '0';  -- decision for an attempt that starts in this cycle
  signal rty_q      : std_ulogic := '0';  -- RTY to the DUT
  signal inj_cur    : std_ulogic;

  signal t_req, t_gnt, t_we, t_rvalid, t_err : std_ulogic;
  signal t_addr  : std_ulogic_vector(ADDR_W - 1 downto 0);
  signal t_be    : std_ulogic_vector(STRB_W - 1 downto 0);
  signal t_wdata : std_ulogic_vector(DATA_W - 1 downto 0);
  signal t_rdata : std_ulogic_vector(DATA_W - 1 downto 0);

  signal max_gnt, max_rsp, throttle, n_fail, tgt_errors : natural;
  signal done       : std_ulogic;
  signal err_lo_bit : natural := 0;        -- memory-model error window (mst_if_stim)
  signal bus_junk   : std_ulogic := '0';   -- randomize don't-care bus values (mst_if_stim)
  signal bus_errors : natural := 0;
  signal bus_xfers  : natural := 0;
  signal n_retries  : natural := 0;

begin

  clk <= not clk after CLK_PERIOD / 2;
  rst <= not rst_n;

  u_stim : entity work.mst_if_stim
    generic map (DATA_W => DATA_W, ADDR_W => ADDR_W, SPARSE_WR_OK => 1,
                 LAT_EXP => 3, PERIOD_EXP => 4, CLK_PERIOD => CLK_PERIOD, SEED => 11)
    port map (clk => clk, rst_n => rst_n, mem_req => mem_req, mem_gnt => mem_gnt,
              mem_we => mem_we, mem_addr => mem_addr, mem_be => mem_be, mem_wdata => mem_wdata,
              mem_prot => mem_prot, mem_rvalid => mem_rvalid, mem_rdata => mem_rdata,
              mem_err => mem_err, max_gnt => max_gnt, max_rsp => max_rsp, throttle => throttle,
              err_lo_bit => err_lo_bit, bus_junk => bus_junk,
              done => done, n_fail => n_fail);

  u_dut : entity work.claude_wb_mst_if
    generic map (DATA_W => DATA_W, ADDR_W => ADDR_W, MAX_RETRY => MAX_RETRY)
    port map (CLK_I => clk, RST_I => rst, CYC_O => CYC, STB_O => STB, WE_O => WE, ADR_O => ADR,
              DAT_O => DAT_W, SEL_O => SEL, DAT_I => DAT_R, ACK_I => ACK, ERR_I => ERR,
              RTY_I => RTY,
              mem_req_i => mem_req, mem_gnt_o => mem_gnt, mem_we_i => mem_we,
              mem_addr_i => mem_addr, mem_be_i => mem_be, mem_wdata_i => mem_wdata,
              mem_prot_i => mem_prot, mem_rvalid_o => mem_rvalid, mem_rdata_o => mem_rdata,
              mem_err_o => mem_err);

  u_slv : entity work.claude_wb_mem_if
    generic map (DATA_W => DATA_W, ADDR_W => ADDR_W)
    port map (CLK_I => clk, RST_I => rst, CYC_I => CYC, STB_I => s_stb, WE_I => WE,
              ADR_I => ADR, DAT_I => DAT_W, SEL_I => SEL, DAT_O => DAT_R, ACK_O => ACK,
              ERR_O => ERR,
              mem_req_o => t_req, mem_gnt_i => t_gnt, mem_we_o => t_we, mem_addr_o => t_addr,
              mem_be_o => t_be, mem_wdata_o => t_wdata, mem_rvalid_i => t_rvalid,
              mem_rdata_i => t_rdata, mem_err_i => t_err);

  u_tgt : entity work.claude_mem_model
    generic map (DATA_W => DATA_W, ADDR_W => ADDR_W, SIZE => 1024 * STRB_W, ERR_MSB => 1, SEED => 11)
    port map (clk => clk, rst_n => rst_n, mem_req => t_req, mem_gnt => t_gnt, mem_we => t_we,
              mem_addr => t_addr, mem_be => t_be, mem_wdata => t_wdata, mem_rvalid => t_rvalid,
              mem_rdata => t_rdata, mem_err => t_err, max_gnt => max_gnt, max_rsp => max_rsp,
              err_lo_bit => err_lo_bit, proto_errors => tgt_errors);

  -- Retry injector. An attempt starts when STB rises (the DUT drops STB for at least a
  -- clock after every termination; the monitor checks it).
  inj_cur <= inj_next_q when STB = '1' and stb_q = '0' else inj_q;
  s_stb   <= STB and not inj_cur;
  RTY     <= rty_q;

  p_inj : process (clk) is
    variable x   : unsigned(31 downto 0) := to_unsigned(91, 32);
    variable run : natural := 0;   -- consecutive retried attempts so far
    impure function draw return boolean is
    begin
      x := x xor shift_left(x, 13);
      x := x xor shift_right(x, 17);
      x := x xor shift_left(x, 5);
      return throttle > 0 and to_integer(x mod to_unsigned(throttle + 1, 32)) = 0;
    end function;
  begin
    if rising_edge(clk) then
      if rst_n = '0' then
        stb_q      <= '0';
        inj_q      <= '0';
        rty_q      <= '0';
        inj_next_q <= '0';
        run        := 0;
      else
        if STB = '1' and stb_q = '0' then
          if inj_cur = '1' then
            run := run + 1;
          else
            run := 0;
          end if;
        end if;
        stb_q <= STB;
        inj_q <= STB and inj_cur;
        rty_q <= STB and inj_cur and not rty_q;
        if draw and run < MAX_RETRY then
          inj_next_q <= '1';
        else
          inj_next_q <= '0';
        end if;
      end if;
    end if;
  end process p_inj;

  -- Wishbone master-rule monitor and end-to-end check.
  p_mon : process (clk) is
    constant DEPTH : positive := 16;
    type addr_a is array (0 to DEPTH - 1) of std_ulogic_vector(ADDR_W - 1 downto 0);
    type data_a is array (0 to DEPTH - 1) of std_ulogic_vector(DATA_W - 1 downto 0);
    type be_a   is array (0 to DEPTH - 1) of std_ulogic_vector(STRB_W - 1 downto 0);
    type bit_a  is array (0 to DEPTH - 1) of std_ulogic;
    variable q_we   : bit_a;
    variable q_addr : addr_a;
    variable q_data : data_a;
    variable q_be   : be_a;
    variable wr_p, rd_p : natural := 0;
    variable started, completed, aborted, flushed, errs, retries : natural := 0;
    variable in_xfer   : boolean := false;
    variable seen      : boolean := false;   -- rst_n high at the previous edge
    variable was_rst   : boolean := false;   -- rst_n low at the previous edge
    variable retry_due : boolean := false;
    variable c_rty     : natural := 0;
    variable p_stb, p_term, p_we : std_ulogic := '0';
    variable p_adr, c_adr : std_ulogic_vector(ADDR_W - 1 downto 0);
    variable p_dat, c_dat : std_ulogic_vector(DATA_W - 1 downto 0);
    variable p_sel, c_sel : std_ulogic_vector(STRB_W - 1 downto 0);
    variable c_we : std_ulogic;
    variable k : natural;

    procedure bad(msg : string) is
    begin
      report "ERROR [wb mon] " & msg severity error;
      errs := errs + 1;
    end procedure;

    impure function same_payload return boolean is
    begin
      return WE = p_we and ADR = p_adr and SEL = p_sel and DAT_W = p_dat;
    end function;
  begin
    if rising_edge(clk) then
      if rst_n = '0' then
        -- the DUT resets at the first edge of a reset: checked from the second edge on
        if was_rst and (CYC = '1' or STB = '1') then
          bad("CYC / STB high in reset");
        end if;
        if in_xfer then
          aborted := aborted + 1;
        end if;
        in_xfer   := false;
        retry_due := false;
        flushed   := flushed + (wr_p - rd_p);
        rd_p      := wr_p;
        seen      := false;
        was_rst   := true;
      else
        -- requests the bus should see
        if mem_req = '1' and mem_gnt = '1' then
          q_we(wr_p mod DEPTH)   := mem_we;
          q_addr(wr_p mod DEPTH) := mem_addr;
          q_data(wr_p mod DEPTH) := mem_wdata;
          q_be(wr_p mod DEPTH)   := mem_be;
          wr_p := wr_p + 1;
        end if;
        if STB = '1' and CYC = '0' then bad("STB without CYC"); end if;
        if CYC /= STB then bad("CYC and STB differ (classic single cycles)"); end if;
        if seen then
          if p_stb = '1' and p_term = '0' then
            if STB = '0' then bad("STB dropped before ACK / ERR / RTY"); end if;
            if not same_payload then bad("fields changed during a cycle"); end if;
          end if;
          if p_stb = '1' and p_term = '1' and STB = '1' then
            bad("STB high in the clock after a termination");
          end if;
        end if;
        -- a new attempt: a retry of the current request, or the next accepted one
        if STB = '1' and not (seen and p_stb = '1') then
          if retry_due then
            if WE /= c_we or ADR /= c_adr or SEL /= c_sel or DAT_W /= c_dat then
              bad("retry with different fields");
            end if;
            retry_due := false;
          elsif rd_p = wr_p then
            bad("bus cycle without an accepted request");
          else
            k := rd_p mod DEPTH;
            if WE /= q_we(k) or ADR /= q_addr(k) then
              bad("cycle " & to_string(WE) & " 0x" & to_hstring(ADR) & ", expected " &
                  to_string(q_we(k)) & " 0x" & to_hstring(q_addr(k)));
            end if;
            if SEL /= q_be(k) then bad("SEL differs from mem_be"); end if;
            if q_we(k) = '1' then
              for b in 0 to STRB_W - 1 loop
                if q_be(k)(b) = '1' and DAT_W(8 * b + 7 downto 8 * b) /= q_data(k)(8 * b + 7 downto 8 * b) then
                  bad("DAT_O differs from mem_wdata");
                end if;
              end loop;
            end if;
            c_we := WE; c_adr := ADR; c_sel := SEL; c_dat := DAT_W;
            c_rty   := 0;
            rd_p    := rd_p + 1;
            started := started + 1;
            in_xfer := true;
          end if;
        end if;
        -- terminations seen by the DUT at this edge
        if STB = '1' and (ACK = '1' or ERR = '1') then
          completed := completed + 1;
          in_xfer   := false;
        elsif STB = '1' and RTY = '1' then
          retries := retries + 1;
          c_rty   := c_rty + 1;
          if c_rty > MAX_RETRY then
            completed := completed + 1;   -- retries exhausted: answered with mem_err
            in_xfer   := false;
          else
            retry_due := true;
          end if;
        end if;
        seen    := true;
        was_rst := false;
      end if;
      p_stb := STB;
      if STB = '1' and (ACK = '1' or ERR = '1' or RTY = '1') then p_term := '1'; else p_term := '0'; end if;
      p_we := WE; p_adr := ADR; p_dat := DAT_W; p_sel := SEL;
      -- accounting (published every cycle; judged at the end)
      if done = '1' then
        if rd_p /= wr_p then
          bad(integer'image(wr_p - rd_p) & " accepted requests never appeared on the bus");
          rd_p := wr_p;
        end if;
        if completed + aborted /= started then
          bad(integer'image(started) & " requests started, " & integer'image(completed) &
              " completed, " & integer'image(aborted) & " aborted");
          completed := started - aborted;
        end if;
        if retry_due then
          bad("a retried request was never issued again");
          retry_due := false;
        end if;
      end if;
      bus_errors <= errs;
      bus_xfers  <= completed;
      n_retries  <= retries;
    end if;
  end process p_mon;

  p_end : process is
  begin
    wait until done = '1';
    wait until rising_edge(clk);
    wait until rising_edge(clk);
    report "[mst_if] bus transfers " & integer'image(bus_xfers) & ", attempts retried " &
           integer'image(n_retries) severity note;
    if MAX_RETRY > 0 and n_retries = 0 then
      report "ERROR [wb mon] no attempt was retried (injector inactive?)" severity error;
    end if;
    if n_fail = 0 and bus_errors = 0 and tgt_errors = 0 and (MAX_RETRY = 0 or n_retries > 0) then
      report "PASS tb_claude_wb_mst_if" severity note;
    else
      report "FAIL tb_claude_wb_mst_if: " & integer'image(n_fail) & " test / mem_* failures, " &
             integer'image(bus_errors) & " bus violations, " & integer'image(tgt_errors) &
             " memory-model violations" severity error;
    end if;
    finish;
  end process p_end;

  p_timeout : process is
  begin
    wait for 5 ms;
    report "FAIL tb_claude_wb_mst_if: timeout" severity failure;
  end process p_timeout;

end architecture sim;
