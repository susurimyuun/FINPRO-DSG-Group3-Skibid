library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity tb_title_local is
end entity tb_title_local;

architecture sim of tb_title_local is
    constant CLK_PERIOD : time := 13.474 ns;

    signal clk_pix    : std_logic := '0';
    signal rst        : std_logic := '1';
    signal h_cnt      : unsigned(10 downto 0) := (others => '0');
    signal v_cnt      : unsigned(9 downto 0) := (others => '0');
    signal vde_raw    : std_logic := '0';
    signal frame_tick : std_logic := '0';
    signal sw_mod     : std_logic_vector(3 downto 0) := "0000";
    signal rgb_out    : std_logic_vector(23 downto 0);

    signal vde_d1 : std_logic := '0';
    signal vde_d2 : std_logic := '0';
begin
    clk_pix <= not clk_pix after CLK_PERIOD / 2;
    vde_raw <= '1' when (
        h_cnt < to_unsigned(1280, 11) and
        v_cnt < to_unsigned(720, 10)
    ) else '0';
    
    p_rst : process
    begin
    
        rst <= '1';

        for i in 1 to 10 loop
            wait until rising_edge(clk_pix);
        end loop;

        rst <= '0';
        wait;
    end process p_rst;

       p_vtc : process(clk_pix)
    begin
        if rising_edge(clk_pix) then
            if rst = '1' then
                h_cnt      <= (others => '0');
                v_cnt      <= (others => '0');
                frame_tick <= '0';
            else
                if h_cnt = 1649 then
                    h_cnt <= (others => '0');
    
                    if v_cnt = 749 then
                        v_cnt <= (others => '0');
                    else
                        v_cnt <= v_cnt + 1;
                    end if;
                else
                    h_cnt <= h_cnt + 1;
                end if;
    
                if h_cnt = 0 and v_cnt = 720 then
                    frame_tick <= '1';
                else
                    frame_tick <= '0';
                end if;
            end if;
        end if;
    end process p_vtc;

    u_dut : entity work.title_screen
        port map (
            clk_pix    => clk_pix,
            rst        => rst,
            pix_x      => h_cnt,
            pix_y      => v_cnt,
            frame_tick => frame_tick,
            sw_mod     => sw_mod,
            rgb_out    => rgb_out
        );

    p_ppm_dump : process(clk_pix)
        file ppm_file : text open write_mode is "frame_title.ppm";

        variable ln       : line;
        variable hdr_done : boolean := false;
        variable px_count : integer := 0;
        variable r_int    : integer;
        variable g_int    : integer;
        variable b_int    : integer;
    begin
        if rising_edge(clk_pix) then
            if not hdr_done then
                write(ln, string'("P3"));
                writeline(ppm_file, ln);

                write(ln, string'("1280 720"));
                writeline(ppm_file, ln);

                write(ln, string'("255"));
                writeline(ppm_file, ln);

                hdr_done := true;
            end if;

            if rst = '1' then
                vde_d1 <= '0';
                vde_d2 <= '0';
            else
                vde_d1 <= vde_raw;
                vde_d2 <= vde_d1;

                if vde_d2 = '1' then
                    r_int := to_integer(unsigned(rgb_out(23 downto 16)));
                    g_int := to_integer(unsigned(rgb_out(15 downto 8)));
                    b_int := to_integer(unsigned(rgb_out(7 downto 0)));

                    write(ln, r_int);
                    write(ln, string'(" "));
                    write(ln, g_int);
                    write(ln, string'(" "));
                    write(ln, b_int);
                    writeline(ppm_file, ln);

                    px_count := px_count + 1;
                end if;

                if v_cnt = 720 and h_cnt = 10 then
                    file_close(ppm_file);

                    assert px_count = 921600
                        report "We need 921600 Pixel, But we got"
                               & integer'image(px_count)
                        severity error;

                    assert false
                        report "Frame Dump is Complete "
                               & integer'image(px_count)
                               & " pixels to frame_title.ppm"
                        severity failure;
                end if;
            end if;
        end if;
    end process p_ppm_dump;
end architecture sim;