-- ============================================================================
-- Testbench   : tb_vtc_720p (SKELETON)
-- Owner       : Member 1 (feat/hdmi-phy)
-- Description : Unit testbench for 1280x720@60Hz Video Timing Controller
-- ============================================================================

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_vtc_720p is
end entity tb_vtc_720p;

architecture sim of tb_vtc_720p is
  constant CLK_PERIOD : time := 13.47 ns; -- ~74.24 MHz

  signal clk_pix    : std_logic := '0';
  signal rst        : std_logic := '1';
  signal pix_x      : unsigned(10 downto 0);
  signal pix_y      : unsigned(9 downto 0);
  signal vde        : std_logic;
  signal hsync      : std_logic;
  signal vsync      : std_logic;
  signal frame_tick : std_logic;
  signal sim_done   : boolean := false;
begin

  clk_pix <= not clk_pix after CLK_PERIOD / 2 when not sim_done else '0';

  dut : entity work.vtc_720p
    port map (
      clk_pix    => clk_pix,
      rst        => rst,
      pix_x      => pix_x,
      pix_y      => pix_y,
      vde        => vde,
      hsync      => hsync,
      vsync      => vsync,
      frame_tick => frame_tick
    );

  stim_proc : process
  begin
    -- TODO 1: Hold rst = '1' for a few clk_pix cycles, then release rst <= '0'

    -- TODO 2: Simulate at least 1-2 full frames (1 frame = 1650 * 750 = 1,237,500 cycles)
    --         and verify via assertions / waveform inspection:
    --   * hsync pulse width is exactly 40 clk_pix cycles (pix_x = 1390..1429)
    --   * vsync pulse width is exactly 5 lines = 8,250 clk_pix cycles (pix_y = 725..729)
    --   * frame_tick pulses high for 1 cycle at (pix_x=0, pix_y=720) every 1,237,500 cycles

    sim_done <= true;
    wait;
  end process;

end architecture sim;
