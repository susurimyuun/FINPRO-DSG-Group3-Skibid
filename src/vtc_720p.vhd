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
  constant H_Active : natural := 1280;
  constant H_FP : natural := 110;
  constant H_Sync : natural := 40;
  constant H_BP : natural := 220;
  constant H_Tot : natural := 1650;

  constant V_Active : natural := 720;
  constant V_FP : natural := 5;
  constant V_Sync : natural := 5;
  constant V_BP : natural := 20;
  constant V_Tot : natural := 750;  
  -- TODO 3: Declare horizontal counter h_cnt (unsigned 10 downto 0) and vertical counter v_cnt (unsigned 9 downto 0)
  signal h_cnt : unsigned(10 downto 0) := (others => '0');
  signal v_cnt : unsigned(9 downto 0) := (others => '0');
begin
  

  process(clk_pix)
  begin
    if rising_edge(clk_pix) then
      if rst = '1' then
        -- TODO 4: Reset counters and all registered outputs to 0
        h_cnt <= (others => '0');
        v_cnt <= (others => '0');
        pix_x      <= (others => '0');
        pix_y      <= (others => '0');
        vde        <= '0';
        hsync      <= '0';
        vsync      <= '0';
        frame_tick <= '0';
      else
        -- TODO 5: Increment h_cnt from 0 to 1649 (wrap to 0 at 1649).
        --         When h_cnt wraps at 1649, increment v_cnt from 0 to 749 (wrap to 0 at 749).
        if (h_cnt = H_Tot - 1) then
          h_cnt <= (others => '0');
          if (v_cnt = V_Tot - 1) then
            v_cnt <= (others => '0');
          else 
            v_cnt <= v_cnt + 1;
          end if;
        else 
          h_cnt <= h_cnt + 1;
        end if;
        -- TODO 6: Register synchronized outputs from h_cnt and v_cnt so they align cycle-for-cycle:
        --   * pix_x      <= h_cnt
        --   * pix_y      <= v_cnt
        --   * vde        <= '1' when (h_cnt < 1280 and v_cnt < 720) else '0'
        --   * hsync      <= '1' when (h_cnt >= 1390 and h_cnt < 1430) else '0'
        --   * vsync      <= '1' when (v_cnt >= 725 and v_cnt < 730) else '0'
        --   * frame_tick <= '1' when (h_cnt = 0 and v_cnt = 720) else '0'
        pix_x <= h_cnt;
        pix_y <= v_cnt;
        if (h_cnt < 1280 AND v_cnt < 720) then 
          vde <= '1';
        else 
          vde <= '0';
        end if;
        if (h_cnt >= 1390 AND h_cnt < 1430) then 
          hsync <= '1';
        else 
          hsync <= '0';
        end if;
        if (v_cnt >= 725 AND v_cnt < 730) then 
          vsync <= '1';
        else 
          vsync <= '0';
        end if;
        if (h_cnt = 0 AND v_cnt = 720) then 
          frame_tick <= '1';
        else 
          frame_tick <= '0';
        end if;
        
      end if;
    end if;
  end process;

end architecture rtl;
