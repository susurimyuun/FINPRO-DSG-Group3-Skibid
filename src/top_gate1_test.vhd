-- ============================================================================
-- Module      : top_gate1_test (SKELETON)
-- Owner       : Member 1 (feat/hdmi-phy)
-- Description : Standalone Hardware Bring-Up Wrapper for Gate 1 Sign-Off.
--               Uses exact port names from constraints/zybo_z7_10.xdc.
-- ============================================================================

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity top_gate1_test is
  port (
    sysclk        : in  std_logic;
    btn           : in  std_logic_vector(3 downto 0);
    sw            : in  std_logic_vector(3 downto 0);
    led           : out std_logic_vector(3 downto 0);
    hdmi_tx_clk_p : out std_logic;
    hdmi_tx_clk_n : out std_logic;
    hdmi_tx_p     : out std_logic_vector(2 downto 0);
    hdmi_tx_n     : out std_logic_vector(2 downto 0)
  );
end entity top_gate1_test;

architecture rtl of top_gate1_test is
  -- TODO 1: Declare component clk_wiz_0 (generated via Vivado Clocking Wizard IP):
  --   * Primary input  : 125.000 MHz (clk_in1)
  --   * Output clk_pix : 74.250 MHz requested (74.219 MHz actual)
  --   * Output clk_5x  : 371.250 MHz requested (371.094 MHz actual)
  --   * Enable locked output; disable reset (or tie reset to '0')

  -- TODO 2: Declare interconnect signals (clk_pix, clk_5x, mmcm_locked, pix_x, pix_y, vde, hsync, vsync, rgb)
begin

  -- TODO 3: Instantiate clk_wiz_0

  -- TODO 4: Instantiate work.vtc_720p

  -- TODO 5: Generate Gate-1 test pattern:
  --   * rgb <= x"FF0000" when pix_x(6) = '1' else x"0000FF" (vertical red/blue stripes)
  --   * Hint: if registering rgb on clk_pix, delay vde/hsync/vsync by 1 cycle to stay aligned!

  -- TODO 6: Instantiate work.hdmi_tx

  -- TODO 7: Drive debug LEDs (e.g., led(3) <= mmcm_locked)
  led <= (others => '0');

end architecture rtl;
