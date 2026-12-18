library ieee;
use ieee.std_logic_1164.all;

entity control_fsm is
    port (
        clk_pix    : in  std_logic;
        rst        : in  std_logic;
        btn0_pulse : in  std_logic;
        btn1_pulse : in  std_logic;
        btn2_pulse : in  std_logic;
        scene_sel  : out std_logic_vector(2 downto 0)
    );
end entity control_fsm;

architecture rtl of control_fsm is
    type state_t is (S_TITLE, S_ANIM1, S_ANIM2, S_ANIM3, S_ANIM4, S_ANIM5, S_ANIM6);
    signal state : state_t := S_TITLE;
begin
    p_fsm : process(clk_pix)
    begin
        if rising_edge(clk_pix) then
            if rst = '1' then
                state <= S_TITLE;
            elsif btn2_pulse = '1' then
                state <= S_TITLE;
            elsif btn0_pulse = '1' then
                case state is
                    when S_TITLE => state <= S_ANIM1;
                    when S_ANIM1 => state <= S_ANIM2;
                    when S_ANIM2 => state <= S_ANIM3;
                    when S_ANIM3 => state <= S_ANIM4;
                    when S_ANIM4 => state <= S_ANIM5;
                    when S_ANIM5 => state <= S_ANIM6;
                    when S_ANIM6 => state <= S_ANIM1;
                end case;
            elsif btn1_pulse = '1' then
                case state is
                    when S_TITLE => state <= S_TITLE;
                    when S_ANIM1 => state <= S_ANIM6;
                    when S_ANIM2 => state <= S_ANIM1;
                    when S_ANIM3 => state <= S_ANIM2;
                    when S_ANIM4 => state <= S_ANIM3;
                    when S_ANIM5 => state <= S_ANIM4;
                    when S_ANIM6 => state <= S_ANIM5;
                end case;
            end if;
        end if;
    end process p_fsm;

    with state select scene_sel <=
        "000" when S_TITLE,
        "001" when S_ANIM1,
        "010" when S_ANIM2,
        "011" when S_ANIM3,
        "100" when S_ANIM4,
        "101" when S_ANIM5,
        "110" when S_ANIM6;
end architecture rtl;
