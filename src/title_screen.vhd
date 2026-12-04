
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity title_screen is
    port (
        clk_pix    : in  std_logic;
        rst        : in  std_logic;
        pix_x      : in  unsigned(10 downto 0);
        pix_y      : in  unsigned(9 downto 0);
        frame_tick : in  std_logic;
        sw_mod     : in  std_logic_vector(3 downto 0);
        rgb_out    : out std_logic_vector(23 downto 0)
    );
end entity title_screen;

architecture rtl of title_screen is

    type ascii7_arr_t is array (natural range <>) of std_logic_vector(6 downto 0);

    function str_to_ascii7(s : string) return ascii7_arr_t is
        variable res : ascii7_arr_t(0 to s'length - 1);
    begin
        for i in 0 to s'length - 1 loop
            res(i) := std_logic_vector(to_unsigned(character'pos(s(s'low + i)), 7));
        end loop;
        return res;
    end function;

    constant TITLE_CHARS : ascii7_arr_t(0 to 17) :=
        str_to_ascii7("When yah Simulator  (When will it happen Simulator)");

    constant PROMPT_CHARS : ascii7_arr_t(0 to 22) :=
        str_to_ascii7("Press to Ponder");

    signal t_frame  : unsigned(15 downto 0) := (others => '0');
    signal blink_on : std_logic;

    signal char_code_c : std_logic_vector(6 downto 0);
    signal row_idx_c   : std_logic_vector(2 downto 0);
    signal glyph_x_c   : unsigned(2 downto 0);

    signal is_title_c  : std_logic;
    signal is_prompt_c : std_logic;
    signal bg_rgb_c    : std_logic_vector(23 downto 0);

    signal row_bits_s1 : std_logic_vector(7 downto 0);

    signal glyph_x_s1   : unsigned(2 downto 0) := (others => '0');
    signal is_title_s1  : std_logic := '0';
    signal is_prompt_s1 : std_logic := '0';
    signal blink_s1     : std_logic := '0';
    signal bg_rgb_s1    : std_logic_vector(23 downto 0) := (others => '0');

begin

    u_font_rom : entity work.font_rom
        port map (
            clk_pix   => clk_pix,
            char_code => char_code_c,
            row_idx   => row_idx_c,
            row_bits  => row_bits_s1
        );

    p_frame_timer : process(clk_pix)
    begin
        if rising_edge(clk_pix) then
            if rst = '1' then
                t_frame <= (others => '0');
            elsif frame_tick = '1' and sw_mod(0) = '0' then
                t_frame <= t_frame + 1;
            end if;
        end if;
    end process;

    blink_on <= not t_frame(5);

    p_stage0_comb : process(pix_x, pix_y)
        variable dx_t : unsigned(10 downto 0);
        variable dy_t : unsigned(9 downto 0);
        variable dx_p : unsigned(10 downto 0);
        variable dy_p : unsigned(9 downto 0);
    begin
        char_code_c <= (others => '0');
        row_idx_c   <= (others => '0');
        glyph_x_c   <= (others => '0');
        is_title_c  <= '0';
        is_prompt_c <= '0';
        bg_rgb_c    <= x"000000";

        if pix_x >= 64 and pix_x < 1216 and
           pix_y >= 200 and pix_y < 264 then

            dx_t := pix_x - to_unsigned(64, 11);
            dy_t := pix_y - to_unsigned(200, 10);

            char_code_c <= TITLE_CHARS(to_integer(dx_t(10 downto 6)));
            glyph_x_c   <= dx_t(5 downto 3);
            row_idx_c   <= std_logic_vector(dy_t(5 downto 3));
            is_title_c  <= '1';

        elsif pix_x >= 272 and pix_x < 1008 and
              pix_y >= 420 and pix_y < 452 then

            dx_p := pix_x - to_unsigned(272, 11);
            dy_p := pix_y - to_unsigned(420, 10);

            char_code_c <= PROMPT_CHARS(to_integer(dx_p(9 downto 5)));
            glyph_x_c   <= dx_p(4 downto 2);
            row_idx_c   <= std_logic_vector(dy_p(4 downto 2));
            is_prompt_c <= '1';
        end if;

        if pix_x < 16 or pix_x >= 1264 or
           pix_y < 16 or pix_y >= 704 then

            bg_rgb_c <= x"FFFFFF";

        elsif pix_y >= 320 and pix_y < 328 and
              pix_x >= 160 and pix_x < 1120 then

            bg_rgb_c <= x"FFFFFF";
        end if;

    end process p_stage0_comb;

    p_stage1_reg : process(clk_pix)
    begin
        if rising_edge(clk_pix) then
            if rst = '1' then
                glyph_x_s1   <= (others => '0');
                is_title_s1  <= '0';
                is_prompt_s1 <= '0';
                blink_s1     <= '0';
                bg_rgb_s1    <= (others => '0');
            else
                glyph_x_s1   <= glyph_x_c;
                is_title_s1  <= is_title_c;
                is_prompt_s1 <= is_prompt_c;
                blink_s1     <= blink_on;
                bg_rgb_s1    <= bg_rgb_c;
            end if;
        end if;
    end process p_stage1_reg;

    p_stage2_out : process(clk_pix)
        variable pixel_on : std_logic;
    begin
        if rising_edge(clk_pix) then
            if rst = '1' then
                rgb_out <= x"000000";
            else
                pixel_on := row_bits_s1(7 - to_integer(glyph_x_s1));

                if is_title_s1 = '1' and pixel_on = '1' then
                    rgb_out <= x"FFFFFF";

                elsif is_prompt_s1 = '1' and
                      blink_s1 = '1' and pixel_on = '1' then
                    rgb_out <= x"FFFFFF";

                else
                    rgb_out <= bg_rgb_s1;
                end if;
            end if;
        end if;
    end process p_stage2_out;

end architecture rtl;
