library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.env.all;

entity tb_font_rom is
end entity tb_font_rom;

architecture sim of tb_font_rom is
    signal clk_pix   : std_logic := '0';
    signal char_code : std_logic_vector(6 downto 0) := (others => '0');
    signal row_idx   : std_logic_vector(2 downto 0) := (others => '0');
    signal row_bits  : std_logic_vector(7 downto 0);
begin
    clk_pix <= not clk_pix after 5 ns;

    dut : entity work.font_rom
        port map (
            clk_pix   => clk_pix,
            char_code => char_code,
            row_idx   => row_idx,
            row_bits  => row_bits
        );

    stimulus : process
        type rows_t is array (0 to 7) of std_logic_vector(7 downto 0);
        constant expected_w : rows_t := (
            x"82", x"82", x"82", x"92",
            x"92", x"AA", x"44", x"00"
        );
    begin
        char_code <= std_logic_vector(to_unsigned(16#57#, 7));

        for i in 0 to 7 loop
            row_idx <= std_logic_vector(to_unsigned(i, 3));

            wait until rising_edge(clk_pix);
            wait for 1 ns;

            assert row_bits = expected_w(i)
                report "Font ROM W row MISMATCH BTW (at row)" & integer'image(i)
                severity error;
        end loop;

        report "font_rom W glyph test passed" severity note;
        stop;
        wait;
    end process;
end architecture sim;