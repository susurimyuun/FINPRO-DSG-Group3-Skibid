-- ============================================================================
-- Testbench   : tb_vtc_720p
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
    variable hsync_width      : integer := 0;
    variable vsync_width      : integer := 0;
    variable active_px_cnt    : integer := 0;
    variable hsync_pulse_cnt  : integer := 0;
    variable frame_tick_cnt   : integer := 0;
    variable cycle_since_tick : integer := 0;
    variable hsync_prev       : std_logic := '0';
    variable vsync_prev       : std_logic := '0';
    variable tick_prev        : std_logic := '0';
  begin
    -- TODO 1: Hold rst = '1' for a few clk_pix cycles, then release rst <= '0'
    rst <= '1';
    for i in 1 to 5 loop
      wait until rising_edge(clk_pix);
    end loop;
    wait for 1 ns;
    rst <= '0';

    -- TODO 2: Simulate at least 1-2 full frames (1 frame = 1650 * 750 = 1,237,500 cycles)
    --         and verify via assertions / waveform inspection:
    --   * hsync pulse width is exactly 40 clk_pix cycles (pix_x = 1390..1429)
    --   * vsync pulse width is exactly 5 lines = 8,250 clk_pix cycles (pix_y = 725..729)
    --   * frame_tick pulses high for 1 cycle at (pix_x=0, pix_y=720) every 1,237,500 cycles
    for cyc in 0 to 2_485_000 loop
      wait until rising_edge(clk_pix);
      wait for 1 ns;

      assert to_integer(pix_x) <= 1649
        report "pix_x exceeded 1649!" severity failure;
      assert to_integer(pix_y) <= 749
        report "pix_y exceeded 749!" severity failure;

      if vde = '1' then
        assert to_integer(pix_x) < 1280 and to_integer(pix_y) < 720
          report "vde='1' outside active 1280x720 region!" severity failure;
        active_px_cnt := active_px_cnt + 1;
      else
        assert to_integer(pix_x) >= 1280 or to_integer(pix_y) >= 720
          report "vde='0' inside active 1280x720 region!" severity failure;
      end if;

      if hsync = '1' then
        assert to_integer(pix_x) >= 1390 and to_integer(pix_x) < 1430
          report "hsync='1' outside 1390..1429!" severity failure;
        hsync_width := hsync_width + 1;
      elsif hsync_prev = '1' then
        assert hsync_width = 40
          report "Expected hsync width 40, got " & integer'image(hsync_width)
          severity failure;
        hsync_width     := 0;
        hsync_pulse_cnt := hsync_pulse_cnt + 1;
      end if;

      if vsync = '1' then
        assert to_integer(pix_y) >= 725 and to_integer(pix_y) < 730
          report "vsync='1' outside 725..729!" severity failure;
        vsync_width := vsync_width + 1;
      elsif vsync_prev = '1' then
        assert vsync_width = 5 * 1650
          report "Expected vsync width 8250, got " & integer'image(vsync_width)
          severity failure;
        vsync_width := 0;
      end if;

      if frame_tick_cnt > 0 then
        cycle_since_tick := cycle_since_tick + 1;
      end if;

      if frame_tick = '1' then
        assert tick_prev = '0'
          report "frame_tick lasted more than 1 cycle!" severity failure;
        assert to_integer(pix_x) = 0 and to_integer(pix_y) = 720
          report "frame_tick fired at wrong coordinates!" severity failure;

        if frame_tick_cnt = 0 then
          assert active_px_cnt = 1280 * 720
            report "Active pixel count before first frame_tick mismatch: " &
                   integer'image(active_px_cnt) severity failure;
        else
          assert cycle_since_tick = 1_237_500
            report "frame_tick period mismatch! Expected 1237500, got " &
                   integer'image(cycle_since_tick) severity failure;
          assert active_px_cnt = 1280 * 720
            report "Active pixels per frame mismatch: " &
                   integer'image(active_px_cnt) severity failure;
          assert hsync_pulse_cnt = 750
            report "Expected 750 hsync pulses per frame, got " &
                   integer'image(hsync_pulse_cnt) severity failure;
        end if;

        frame_tick_cnt   := frame_tick_cnt + 1;
        cycle_since_tick := 0;
        active_px_cnt    := 0;
        hsync_pulse_cnt  := 0;
      end if;

      hsync_prev := hsync;
      vsync_prev := vsync;
      tick_prev  := frame_tick;
    end loop;

    assert frame_tick_cnt >= 2
      report "Did not observe 2 full frames!" severity failure;

    report "PASS: tb_vtc_720p verified 2 full 720p60 frames (hsync=40, vsync=5 lines, frame_tick=1,237,500 cycles)."
      severity note;

    sim_done <= true;
    wait;
  end process;

end architecture sim;
