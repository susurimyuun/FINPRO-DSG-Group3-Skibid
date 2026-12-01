-- ============================================================================
-- Module      : oserdes_10to1 & hdmi_tx (SKELETON)
-- Owner       : Member 1 (feat/hdmi-phy)
-- Description : 3x TMDS Encoders + 4x 10:1 DDR OSERDESE2 + 4x OBUFDS
-- Contract    : DO NOT change hdmi_tx entity/port names (locked in AGENTS.md).
-- ============================================================================

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library unisim;
use unisim.vcomponents.all;

entity oserdes_10to1 is
  port (
    clk_pix    : in  std_logic;
    clk_5x     : in  std_logic;
    rst_sync   : in  std_logic;
    data_10b   : in  std_logic_vector(9 downto 0); -- bit 0 transmitted first
    serial_out : out std_logic
  );
end entity oserdes_10to1;

architecture rtl of oserdes_10to1 is
  -- TODO 1: Declare cascade shift wires (shift1, shift2) between Slave and Master OSERDESE2
begin

  -- TODO 2: Instantiate Master OSERDESE2:
  --   * DATA_RATE_OQ => "DDR", DATA_WIDTH => 10, SERDES_MODE => "MASTER"
  --   * CLK => clk_5x, CLKDIV => clk_pix, RST => rst_sync, OCE => '1'
  --   * D1..D8 <= data_10b(0..7), SHIFTIN1/2 <= shift1/shift2, OQ => serial_out

  -- TODO 3: Instantiate Slave OSERDESE2:
  --   * DATA_RATE_OQ => "DDR", DATA_WIDTH => 10, SERDES_MODE => "SLAVE"
  --   * CRITICAL UG471 RULE: Wire data_10b(8) -> D3 and data_10b(9) -> D4!
  --     (Leave D1, D2, D5..D8 tied to '0'). Connect SHIFTOUT1/2 => shift1/shift2.

  serial_out <= '0'; -- remove placeholder once Master OSERDESE2 drives serial_out

end architecture rtl;

-- ============================================================================

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library unisim;
use unisim.vcomponents.all;

entity hdmi_tx is
  port (
    clk_pix       : in  std_logic;
    clk_5x        : in  std_logic;
    mmcm_locked   : in  std_logic;
    rgb           : in  std_logic_vector(23 downto 0); -- [23:16]=R, [15:8]=G, [7:0]=B
    vde           : in  std_logic;
    hsync         : in  std_logic;
    vsync         : in  std_logic;
    hdmi_tx_clk_p : out std_logic;
    hdmi_tx_clk_n : out std_logic;
    hdmi_tx_p     : out std_logic_vector(2 downto 0);
    hdmi_tx_n     : out std_logic_vector(2 downto 0)
  );
end entity hdmi_tx;

architecture rtl of hdmi_tx is
  -- TODO 4: Synchronize (not mmcm_locked) onto clk_pix to generate rst_sync for OSERDESE2
  -- TODO 5: Declare 10-bit TMDS word signals for Blue (lane 0), Green (lane 1), Red (lane 2)
begin

  -- TODO 6: Instantiate 3x work.tmds_encoder:
  --   * Lane 0 (Blue)  : d_in => rgb(7 downto 0),   c0 => hsync, c1 => vsync
  --   * Lane 1 (Green) : d_in => rgb(15 downto 8),  c0 => '0',   c1 => '0'
  --   * Lane 2 (Red)   : d_in => rgb(23 downto 16), c0 => '0',   c1 => '0'

  -- TODO 7: Instantiate 3x work.oserdes_10to1 + OBUFDS (IOSTANDARD => "TMDS_33")
  --         driving hdmi_tx_p(2 downto 0) and hdmi_tx_n(2 downto 0)

  -- TODO 8: Instantiate 1x work.oserdes_10to1 + OBUFDS (IOSTANDARD => "TMDS_33")
  --         for the TMDS clock lane fed with constant "0000011111"
  --         driving hdmi_tx_clk_p and hdmi_tx_clk_n

end architecture rtl;
