-- ============================================================================
-- Module      : top_gate1_test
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
  component clk_wiz_0
    port (
      clk_pix : out std_logic;
      clk_5x  : out std_logic;
      locked  : out std_logic;
      clk_in1 : in  std_logic
    );
  end component;

  -- TODO 2: Declare interconnect signals (clk_pix, clk_5x, mmcm_locked, pix_x, pix_y, vde, hsync, vsync, rgb)
  signal clk_pix     : std_logic;
  signal clk_5x      : std_logic;
  signal mmcm_locked : std_logic;

  signal btn3_ff1 : std_logic := '0';
  signal btn3_ff2 : std_logic := '0';
  signal sw_ff1   : std_logic_vector(3 downto 0) := (others => '0');
  signal sw_ff2   : std_logic_vector(3 downto 0) := (others => '0');

  signal pix_x      : unsigned(10 downto 0);
  signal pix_y      : unsigned(9 downto 0);
  signal vde_raw    : std_logic;
  signal hsync_raw  : std_logic;
  signal vsync_raw  : std_logic;
  signal frame_tick : std_logic;

  signal rgb_reg   : std_logic_vector(23 downto 0) := (others => '0');
  signal vde_reg   : std_logic := '0';
  signal hsync_reg : std_logic := '0';
  signal vsync_reg : std_logic := '0';

  signal frame_cnt : unsigned(10 downto 0) := (others => '0');
begin

  -- TODO 3: Instantiate clk_wiz_0
  u_clk_wiz : clk_wiz_0
    port map (
      clk_in1 => sysclk,
      clk_pix => clk_pix,
      clk_5x  => clk_5x,
      locked  => mmcm_locked
    );

  -- 2-FF input synchronizers for button reset & pattern switches
  process(clk_pix)
  begin
    if rising_edge(clk_pix) then
      btn3_ff1 <= btn(3);
      btn3_ff2 <= btn3_ff1;
      sw_ff1   <= sw;
      sw_ff2   <= sw_ff1;
    end if;
  end process;

  -- TODO 4: Instantiate work.vtc_720p
  u_vtc : entity work.vtc_720p
    port map (
      clk_pix    => clk_pix,
      rst        => btn3_ff2,
      pix_x      => pix_x,
      pix_y      => pix_y,
      vde        => vde_raw,
      hsync      => hsync_raw,
      vsync      => vsync_raw,
      frame_tick => frame_tick
    );

  -- TODO 5: Generate Gate-1 test pattern:
  --   * rgb <= x"FF0000" when pix_x(6) = '1' else x"0000FF" (vertical red/blue stripes)
  --   * Hint: if registering rgb on clk_pix, delay vde/hsync/vsync by 1 cycle to stay aligned!
  process(clk_pix)
    variable scroll_x : unsigned(10 downto 0);
  begin
    if rising_edge(clk_pix) then
      if frame_tick = '1' then
        frame_cnt <= frame_cnt + 1;
      end if;

      vde_reg   <= vde_raw;
      hsync_reg <= hsync_raw;
      vsync_reg <= vsync_raw;

      if vde_raw = '0' then
        rgb_reg <= x"000000";
      else
        case sw_ff2(1 downto 0) is
          when "00" =>
            -- Default Gate-1 pattern: Red / Blue 64px vertical stripes
            if pix_x(6) = '1' then
              rgb_reg <= x"FF0000";
            else
              rgb_reg <= x"0000FF";
            end if;

          when "01" =>
            -- 64x64 Checkerboard with 1px white border
            if pix_x = 0 or pix_x = 1279 or pix_y = 0 or pix_y = 719 then
              rgb_reg <= x"FFFFFF";
            elsif (pix_x(6) xor pix_y(6)) = '1' then
              rgb_reg <= x"00FFFF";
            else
              rgb_reg <= x"200040";
            end if;

          when "10" =>
            -- 8 Vertical Color Bars
            if    pix_x < 160  then rgb_reg <= x"FFFFFF";
            elsif pix_x < 320  then rgb_reg <= x"FFFF00";
            elsif pix_x < 480  then rgb_reg <= x"00FFFF";
            elsif pix_x < 640  then rgb_reg <= x"00FF00";
            elsif pix_x < 800  then rgb_reg <= x"FF00FF";
            elsif pix_x < 960  then rgb_reg <= x"FF0000";
            elsif pix_x < 1120 then rgb_reg <= x"0000FF";
            else                    rgb_reg <= x"181818";
            end if;

          when others =>
            -- 60 FPS moving vertical bar
            scroll_x := pix_x + (frame_cnt(8 downto 0) & "00");
            if scroll_x(7 downto 5) = "000" then
              rgb_reg <= x"00FF80";
            else
              rgb_reg <= x"101830";
            end if;
        end case;
      end if;
    end if;
  end process;

  -- TODO 6: Instantiate work.hdmi_tx
  u_hdmi_tx : entity work.hdmi_tx
    port map (
      clk_pix       => clk_pix,
      clk_5x        => clk_5x,
      mmcm_locked   => mmcm_locked,
      rgb           => rgb_reg,
      vde           => vde_reg,
      hsync         => hsync_reg,
      vsync         => vsync_reg,
      hdmi_tx_clk_p => hdmi_tx_clk_p,
      hdmi_tx_clk_n => hdmi_tx_clk_n,
      hdmi_tx_p     => hdmi_tx_p,
      hdmi_tx_n     => hdmi_tx_n
    );

  -- TODO 7: Drive debug LEDs (e.g., led(3) <= mmcm_locked)
  led(3)          <= mmcm_locked;
  led(2)          <= frame_cnt(5); -- ~1 Hz blink confirms 60 Hz frame_tick
  led(1 downto 0) <= sw_ff2(1 downto 0);

end architecture rtl;
