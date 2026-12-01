-- ============================================================================
-- Module      : vtc_720p (SKELETON)
-- Owner       : Member 1 (feat/hdmi-phy)
-- Description : 1280x720 @ 60 Hz Video Timing Controller (74.25 MHz clk_pix)
-- Contract    : DO NOT change entity/port names (locked in AGENTS.md).
-- ============================================================================

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity vtc_720p is
  port (
    clk_pix    : in  std_logic;
    rst        : in  std_logic := '0';
    pix_x      : out unsigned(10 downto 0); -- 0..1649 (active: 0..1279)
    pix_y      : out unsigned(9 downto 0);  -- 0..749  (active: 0..719)
    vde        : out std_logic;             -- '1' when in active 1280x720 area
    hsync      : out std_logic;             -- active-high for 1390..1429 (40 clocks)
    vsync      : out std_logic;             -- active-high for 725..729 (5 lines)
    frame_tick : out std_logic              -- 1-cycle pulse at h_cnt=0, v_cnt=720
  );
end entity vtc_720p;

architecture rtl of vtc_720p is
  -- TODO 1: Define 720p60 horizontal timing constants (Active=1280, FP=110, Sync=40, BP=220, Total=1650)
  -- TODO 2: Define 720p60 vertical timing constants   (Active=720,  FP=5,   Sync=5,  BP=20,  Total=750)

  -- TODO 3: Declare horizontal counter h_cnt (unsigned 10 downto 0) and vertical counter v_cnt (unsigned 9 downto 0)
begin

  process(clk_pix)
  begin
    if rising_edge(clk_pix) then
      if rst = '1' then
        -- TODO 4: Reset counters and all registered outputs to 0
        pix_x      <= (others => '0');
        pix_y      <= (others => '0');
        vde        <= '0';
        hsync      <= '0';
        vsync      <= '0';
        frame_tick <= '0';
      else
        -- TODO 5: Increment h_cnt from 0 to 1649 (wrap to 0 at 1649).
        --         When h_cnt wraps at 1649, increment v_cnt from 0 to 749 (wrap to 0 at 749).

        -- TODO 6: Register synchronized outputs from h_cnt and v_cnt so they align cycle-for-cycle:
        --   * pix_x      <= h_cnt
        --   * pix_y      <= v_cnt
        --   * vde        <= '1' when (h_cnt < 1280 and v_cnt < 720) else '0'
        --   * hsync      <= '1' when (h_cnt >= 1390 and h_cnt < 1430) else '0'
        --   * vsync      <= '1' when (v_cnt >= 725 and v_cnt < 730) else '0'
        --   * frame_tick <= '1' when (h_cnt = 0 and v_cnt = 720) else '0'
        null;
      end if;
    end if;
  end process;

end architecture rtl;
