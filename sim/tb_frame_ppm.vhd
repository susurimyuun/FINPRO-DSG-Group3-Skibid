library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity tb_frame_ppm is
    generic (
        TARGET_FRAME   : natural := 0;
        PPM_FILENAME   : string  := "frame_out.ppm";
        INIT_BTN_PRESS : integer := -1; -- -1: stay S_TITLE; 0..2: pulse btn_raw(i) once after reset
        SW_INIT        : std_logic_vector(3 downto 0) := "0000"
    );
end entity tb_frame_ppm;

architecture sim of tb_frame_ppm is
    constant CLK_PERIOD : time := 13.474 ns; -- ~74.219 MHz pixel clock

    component gpu_core is
        generic (
            DEBOUNCE_MAX : integer := 1_500_000
        );
        port (
            clk_pix        : in  std_logic;
            rst            : in  std_logic;
            btn_raw        : in  std_logic_vector(3 downto 0);
            sw_raw         : in  std_logic_vector(3 downto 0);
            rgb_out        : out std_logic_vector(23 downto 0);
            hsync_out      : out std_logic;
            vsync_out      : out std_logic;
            vde_out        : out std_logic;
            frame_tick_out : out std_logic;
            scene_sel_out  : out std_logic_vector(2 downto 0)
        );
    end component gpu_core;

    signal clk_pix        : std_logic := '0';
    signal rst            : std_logic := '1';
    signal btn_raw        : std_logic_vector(3 downto 0) := "0000";
    signal sw_raw         : std_logic_vector(3 downto 0) := SW_INIT;

    signal rgb_aligned    : std_logic_vector(23 downto 0);
    signal hsync_aligned  : std_logic;
    signal vsync_aligned  : std_logic;
    signal vde_aligned    : std_logic;
    signal frame_tick_sig : std_logic;
    signal scene_sel_sig  : std_logic_vector(2 downto 0);

    ----------------------------------------------------------------------------
    -- Standalone Single-Renderer Harness Signals (uncomment when testing a
    -- single 2-cycle module such as title_screen or anim_1 in isolation):
    ----------------------------------------------------------------------------
    -- component title_screen is
    --     port (
    --         clk_pix    : in  std_logic;
    --         rst        : in  std_logic;
    --         pix_x      : in  unsigned(10 downto 0);
    --         pix_y      : in  unsigned(9 downto 0);
    --         vde        : in  std_logic;
    --         frame_tick : in  std_logic;
    --         sw_mod     : in  std_logic_vector(3 downto 0);
    --         rgb_out    : out std_logic_vector(23 downto 0)
    --     );
    -- end component title_screen;
    --
    -- signal st_h_cnt   : unsigned(10 downto 0) := (others => '0');
    -- signal st_v_cnt   : unsigned(9 downto 0)  := (others => '0');
    -- signal st_pix_x   : unsigned(10 downto 0) := (others => '0');
    -- signal st_pix_y   : unsigned(9 downto 0)  := (others => '0');
    -- signal st_vde_raw : std_logic := '0';
    -- signal st_vde_sr  : std_logic_vector(1 downto 0) := "00";
begin
    -- 74.219 MHz pixel clock generator
    clk_pix <= not clk_pix after CLK_PERIOD / 2;

    -- Reset and optional post-reset button press stimulus
    p_stim : process
    begin
        rst     <= '1';
        btn_raw <= "0000";
        sw_raw  <= SW_INIT;

        for i in 1 to 10 loop
            wait until rising_edge(clk_pix);
        end loop;
        rst <= '0';

        if (INIT_BTN_PRESS >= 0) and (INIT_BTN_PRESS <= 2) then
            for i in 1 to 2 loop
                wait until rising_edge(clk_pix);
            end loop;
            btn_raw(INIT_BTN_PRESS) <= '1';
            for i in 1 to 10 loop
                wait until rising_edge(clk_pix);
            end loop;
            btn_raw(INIT_BTN_PRESS) <= '0';
        end if;

        wait;
    end process p_stim;

    ----------------------------------------------------------------------------
    -- Default DUT: Full gpu_core (VTC + Debouncer + FSM + Renderers + 3-cycle Mux)
    ----------------------------------------------------------------------------
    u_dut : gpu_core
        generic map (
            DEBOUNCE_MAX => 4
        )
        port map (
            clk_pix        => clk_pix,
            rst            => rst,
            btn_raw        => btn_raw,
            sw_raw         => sw_raw,
            rgb_out        => rgb_aligned,
            hsync_out      => hsync_aligned,
            vsync_out      => vsync_aligned,
            vde_out        => vde_aligned,
            frame_tick_out => frame_tick_sig,
            scene_sel_out  => scene_sel_sig
        );

    ----------------------------------------------------------------------------
    -- Standalone Single-Renderer Mode (comment out u_dut above and uncomment
    -- this block + the declarations above to test title_screen / anim_X solo):
    ----------------------------------------------------------------------------
    -- p_standalone_vtc : process(clk_pix)
    -- begin
    --     if rising_edge(clk_pix) then
    --         if rst = '1' then
    --             st_h_cnt       <= (others => '0');
    --             st_v_cnt       <= (others => '0');
    --             st_pix_x       <= (others => '0');
    --             st_pix_y       <= (others => '0');
    --             st_vde_raw     <= '0';
    --             frame_tick_sig <= '0';
    --             st_vde_sr      <= "00";
    --         else
    --             st_pix_x <= st_h_cnt;
    --             st_pix_y <= st_v_cnt;
    --             if (st_h_cnt < 1280) and (st_v_cnt < 720) then
    --                 st_vde_raw <= '1';
    --             else
    --                 st_vde_raw <= '0';
    --             end if;
    --
    --             if (st_h_cnt = 0) and (st_v_cnt = 720) then
    --                 frame_tick_sig <= '1';
    --             else
    --                 frame_tick_sig <= '0';
    --             end if;
    --
    --             if st_h_cnt = 1649 then
    --                 st_h_cnt <= (others => '0');
    --                 if st_v_cnt = 749 then
    --                     st_v_cnt <= (others => '0');
    --                 else
    --                     st_v_cnt <= st_v_cnt + 1;
    --                 end if;
    --             else
    --                 st_h_cnt <= st_h_cnt + 1;
    --             end if;
    --
    --             -- 2-stage VDE delay matching strict 2-cycle renderer latency
    --             st_vde_sr <= st_vde_sr(0) & st_vde_raw;
    --         end if;
    --     end if;
    -- end process p_standalone_vtc;
    --
    -- vde_aligned <= st_vde_sr(1);
    --
    -- u_solo_renderer : title_screen
    --     port map (
    --         clk_pix    => clk_pix,
    --         rst        => rst,
    --         pix_x      => st_pix_x,
    --         pix_y      => st_pix_y,
    --         vde        => st_vde_raw,
    --         frame_tick => frame_tick_sig,
    --         sw_mod     => sw_raw,
    --         rgb_out    => rgb_aligned
    --     );

    ----------------------------------------------------------------------------
    -- ASCII PPM (P3) Frame Capture Process
    ----------------------------------------------------------------------------
    p_ppm_writer : process
        file ppm_file : text open write_mode is PPM_FILENAME;
        variable l_out     : line;
        variable r_int     : integer;
        variable g_int     : integer;
        variable b_int     : integer;
        variable f_cnt     : natural := 0;
        variable px_cnt    : natural := 0;
    begin
        write(l_out, string'("P3"));
        writeline(ppm_file, l_out);
        write(l_out, string'("1280 720"));
        writeline(ppm_file, l_out);
        write(l_out, string'("255"));
        writeline(ppm_file, l_out);

        wait until rst = '0';

        loop
            wait until rising_edge(clk_pix);
            if rst = '0' then
                if (f_cnt = TARGET_FRAME) and (vde_aligned = '1') then
                    r_int := to_integer(unsigned(rgb_aligned(23 downto 16)));
                    g_int := to_integer(unsigned(rgb_aligned(15 downto 8)));
                    b_int := to_integer(unsigned(rgb_aligned(7 downto 0)));
                    write(l_out, r_int);
                    write(l_out, string'(" "));
                    write(l_out, g_int);
                    write(l_out, string'(" "));
                    write(l_out, b_int);
                    writeline(ppm_file, l_out);
                    px_cnt := px_cnt + 1;
                end if;

                if frame_tick_sig = '1' then
                    if f_cnt = TARGET_FRAME then
                        file_close(ppm_file);
                        assert px_cnt = 1280 * 720
                            report "Unexpected active pixel count in PPM dump (expected 921600)"
                            severity error;
                        assert false
                            report "Frame dump complete"
                            severity failure;
                    else
                        f_cnt := f_cnt + 1;
                    end if;
                end if;
            end if;
        end loop;
    end process p_ppm_writer;
end architecture sim;
