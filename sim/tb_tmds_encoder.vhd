-- ============================================================================
-- Testbench   : tb_tmds_encoder (SKELETON)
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
  begin
    -- TODO 1: Pulse rst = '1' for a few cycles, then release rst <= '0'

    -- TODO 2 (Control Period Test): With vde = '0', sweep (c1 & c0) across "00".."11"
    --         and assert tmds_out matches:
    --   * "00" -> "1101010100"
    --   * "01" -> "0010101011"
    --   * "10" -> "0101010100"
    --   * "11" -> "1010101011"

    -- TODO 3 (Video Period Disparity Test): Set vde = '1', feed >= 1,000 random pixel bytes
    --         on d_in, track cumulative (ones - zeros) across tmds_out(9 downto 0), and
    --         assert cumulative DC disparity stays bounded within [-8, +8].

    sim_done <= true;
    wait;
  end process;

end architecture sim;
