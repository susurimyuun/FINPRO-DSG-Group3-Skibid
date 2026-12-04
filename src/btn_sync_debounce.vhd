library ieee;
use ieee.std_logic_1164.all;

entity btn_sync_debounce is
    generic (
        DEBOUNCE_MAX : integer := 1_500_000
    );
    port (
        clk_pix   : in  std_logic;
        rst       : in  std_logic;
        btn_raw   : in  std_logic_vector(3 downto 0);
        sw_raw    : in  std_logic_vector(3 downto 0);
        btn_clean : out std_logic_vector(3 downto 0);
        btn_pulse : out std_logic_vector(3 downto 0);
        sw_sync   : out std_logic_vector(3 downto 0)
    );
end entity btn_sync_debounce;

architecture rtl of btn_sync_debounce is
    signal btn_ff1       : std_logic_vector(3 downto 0) := (others => '0');
    signal btn_ff2       : std_logic_vector(3 downto 0) := (others => '0');
    signal sw_ff1        : std_logic_vector(3 downto 0) := (others => '0');
    signal sw_ff2        : std_logic_vector(3 downto 0) := (others => '0');

    attribute ASYNC_REG : string;
    attribute ASYNC_REG of btn_ff1 : signal is "TRUE";
    attribute ASYNC_REG of btn_ff2 : signal is "TRUE";
    attribute ASYNC_REG of sw_ff1  : signal is "TRUE";
    attribute ASYNC_REG of sw_ff2  : signal is "TRUE";

    type cnt_array_t is array (0 to 3) of integer range 0 to DEBOUNCE_MAX;
    signal db_cnt        : cnt_array_t := (others => 0);

    signal btn_clean_reg : std_logic_vector(3 downto 0) := (others => '0');
    signal btn_clean_d1  : std_logic_vector(3 downto 0) := (others => '0');
begin
    p_cond : process(clk_pix)
    begin
        if rising_edge(clk_pix) then
            if rst = '1' then
                btn_ff1       <= (others => '0');
                btn_ff2       <= (others => '0');
                sw_ff1        <= (others => '0');
                sw_ff2        <= (others => '0');
                db_cnt        <= (others => 0);
                btn_clean_reg <= (others => '0');
                btn_clean_d1  <= (others => '0');
            else
                -- Stage 1: 2-FF metastability guard
                btn_ff1 <= btn_raw;
                btn_ff2 <= btn_ff1;
                sw_ff1  <= sw_raw;
                sw_ff2  <= sw_ff1;

                -- Stage 2: Per-button debounce filter
                for i in 0 to 3 loop
                    if btn_ff2(i) /= btn_clean_reg(i) then
                        if db_cnt(i) = DEBOUNCE_MAX then
                            btn_clean_reg(i) <= btn_ff2(i);
                            db_cnt(i)        <= 0;
                        else
                            db_cnt(i) <= db_cnt(i) + 1;
                        end if;
                    else
                        db_cnt(i) <= 0;
                    end if;
                end loop;

                -- Stage 3: Delay register for 1-cycle rising-edge pulse
                btn_clean_d1 <= btn_clean_reg;
            end if;
        end if;
    end process p_cond;

    btn_clean <= btn_clean_reg;
    btn_pulse <= btn_clean_reg and (not btn_clean_d1);
    sw_sync   <= sw_ff2;
end architecture rtl;
