-- ============================================================================
-- Testbench   : tb_tmds_encoder
-- Owner       : Member 1 (feat/hdmi-phy)
-- Description : Unit testbench for DVI 1.0 8b/10b TMDS Encoder
-- ============================================================================

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_tmds_encoder is
end entity tb_tmds_encoder;

architecture sim of tb_tmds_encoder is
  constant CLK_PERIOD : time := 13.47 ns;

  signal clk_pix  : std_logic := '0';
  signal rst      : std_logic := '1';
  signal d_in     : std_logic_vector(7 downto 0) := (others => '0');
  signal c0       : std_logic := '0';
  signal c1       : std_logic := '0';
  signal vde      : std_logic := '0';
  signal tmds_out : std_logic_vector(9 downto 0);
  signal sim_done : boolean := false;

  -- Reference DVI 1.0 TMDS decoder for round-trip verification
  function tmds_decode(sym : std_logic_vector(9 downto 0)) return std_logic_vector is
    variable tmp  : std_logic_vector(7 downto 0);
    variable dout : std_logic_vector(7 downto 0);
  begin
    if sym(9) = '1' then
      tmp := not sym(7 downto 0);
    else
      tmp := sym(7 downto 0);
    end if;

    dout(0) := tmp(0);
    if sym(8) = '1' then
      for i in 1 to 7 loop
        dout(i) := tmp(i) xor tmp(i - 1);
      end loop;
    else
      for i in 1 to 7 loop
        dout(i) := tmp(i) xnor tmp(i - 1);
      end loop;
    end if;
    return dout;
  end function;

  -- Word disparity: count('1') - count('0') in 10-bit symbol
  function word_disparity(sym : std_logic_vector(9 downto 0)) return integer is
    variable ones : integer := 0;
  begin
    for i in 0 to 9 loop
      if sym(i) = '1' then
        ones := ones + 1;
      end if;
    end loop;
    return 2 * ones - 10;
  end function;

begin

  clk_pix <= not clk_pix after CLK_PERIOD / 2 when not sim_done else '0';

  dut : entity work.tmds_encoder
    port map (
      clk_pix  => clk_pix,
      rst      => rst,
      d_in     => d_in,
      c0       => c0,
      c1       => c1,
      vde      => vde,
      tmds_out => tmds_out
    );

  stim_proc : process
    type token_array_t is array (0 to 3) of std_logic_vector(9 downto 0);
    constant EXPECTED_TOKENS : token_array_t := (
      0 => "1101010100",
      1 => "0010101011",
      2 => "0101010100",
      3 => "1010101011"
    );

    variable cum_disp : integer := 0;
    variable ctrl_vec : unsigned(1 downto 0);
    variable lfsr     : std_logic_vector(15 downto 0) := x"ACE1";
    variable px_byte  : std_logic_vector(7 downto 0);
    variable decoded  : std_logic_vector(7 downto 0);
  begin
    -- TODO 1: Pulse rst = '1' for a few cycles, then release rst <= '0'
    rst <= '1';
    for i in 1 to 4 loop
      wait until rising_edge(clk_pix);
    end loop;
    wait for 1 ns;
    rst <= '0';

    -- TODO 2 (Control Period Test): With vde = '0', sweep (c1 & c0) across "00".."11"
    --         and assert tmds_out matches:
    --   * "00" -> "1101010100"
    --   * "01" -> "0010101011"
    --   * "10" -> "0101010100"
    --   * "11" -> "1010101011"
    vde <= '0';
    for k in 0 to 3 loop
      ctrl_vec := to_unsigned(k, 2);
      c0       <= ctrl_vec(0);
      c1       <= ctrl_vec(1);
      wait until rising_edge(clk_pix);
      wait for 1 ns;
      assert tmds_out = EXPECTED_TOKENS(k)
        report "Control token mismatch for index " & integer'image(k)
        severity failure;
    end loop;

    -- TODO 3 (Video Period Disparity Test): Set vde = '1', feed >= 1,000 random pixel bytes
    --         on d_in, track cumulative (ones - zeros) across tmds_out(9 downto 0), and
    --         assert cumulative DC disparity stays bounded within [-8, +8].
    vde      <= '1';
    c0       <= '0';
    c1       <= '0';
    cum_disp := 0;

    for step in 0 to 2300 loop
      if step < 256 then
        px_byte := std_logic_vector(to_unsigned(step, 8));
      elsif step < 300 then
        case step mod 4 is
          when 0      => px_byte := x"00";
          when 1      => px_byte := x"FF";
          when 2      => px_byte := x"01";
          when others => px_byte := x"FE";
        end case;
      else
        lfsr    := lfsr(14 downto 0) & (lfsr(15) xor lfsr(13) xor lfsr(12) xor lfsr(10));
        px_byte := lfsr(7 downto 0);
      end if;

      d_in <= px_byte;
      wait until rising_edge(clk_pix);
      wait for 1 ns;

      decoded := tmds_decode(tmds_out);
      assert decoded = px_byte
        report "TMDS round-trip decode mismatch at step " & integer'image(step)
        severity failure;

      cum_disp := cum_disp + word_disparity(tmds_out);
      assert cum_disp >= -8 and cum_disp <= 8
        report "Cumulative DC disparity out of [-8, +8] bounds: " & integer'image(cum_disp)
        severity failure;
    end loop;

    report "PASS: tb_tmds_encoder verified 4 control tokens, lossless 8b/10b round-trip, and [-8, +8] DC disparity."
      severity note;

    sim_done <= true;
    wait;
  end process;

end architecture sim;
