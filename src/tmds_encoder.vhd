-- ============================================================================
-- Module      : tmds_encoder (SKELETON)
-- Owner       : Member 1 (feat/hdmi-phy)
-- Description : Pure-VHDL DVI 1.0 8b/10b TMDS Encoder with DC Disparity Balance
-- Contract    : DO NOT change entity/port names (locked in AGENTS.md).
-- ============================================================================

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tmds_encoder is
  port (
    clk_pix  : in  std_logic;
    rst      : in  std_logic := '0';
    d_in     : in  std_logic_vector(7 downto 0);
    c0       : in  std_logic;
    c1       : in  std_logic;
    vde      : in  std_logic;
    tmds_out : out std_logic_vector(9 downto 0) -- bit 0 transmitted first
  );
end entity tmds_encoder;

architecture rtl of tmds_encoder is
  -- TODO 1: Declare signed running DC disparity register dc_bias (e.g., signed(4 downto 0) := (others => '0'))
  signal dc_bias : signed(4 downto 0) := (others => '0');
begin

  process(clk_pix)
    -- Hint: local variables for ones-count n1_d, 9-bit transition-minimized word q_m(8 downto 0),
    --       and ones-count n1_qm in q_m(7 downto 0) work cleanly inside a single clocked process.
    variable n1_d  : integer range 0 to 8;
    variable n1_qm : integer range 0 to 8;
    variable diff  : integer range -8 to 8;
    variable q_m   : std_logic_vector(8 downto 0);
    variable ctrl  : std_logic_vector(1 downto 0);
  begin
    if rising_edge(clk_pix) then
      if rst = '1' then
        -- TODO 2: Reset dc_bias to 0 and tmds_out to default control token ("1101010100")
        tmds_out <= "1101010100";
        dc_bias  <= (others => '0');

      elsif vde = '0' then
        -- TODO 3 (Control Period):
        --   1. Reset dc_bias <= 0
        --   2. Output 10-bit control token based on (c1 & c0):
        --        "00" -> "1101010100"
        --        "01" -> "0010101011"
        --        "10" -> "0101010100"
        --        "11" -> "1010101011"
        dc_bias <= (others => '0');
        ctrl    := c1 & c0;
        case ctrl is
          when "00"   => tmds_out <= "1101010100";
          when "01"   => tmds_out <= "0010101011";
          when "10"   => tmds_out <= "0101010100";
          when others => tmds_out <= "1010101011";
        end case;

      else
        -- TODO 4 (Video Period - Stage 1 Transition Minimization):
        --   1. Count number of '1's (n1_d) in d_in(7 downto 0).
        --   2. Set q_m(0) := d_in(0).
        --   3. If n1_d > 4 or (n1_d = 4 and d_in(0) = '0'):
        --        chain XNOR for q_m(1..7) and set q_m(8) := '0'
        --      Else:
        --        chain XOR  for q_m(1..7) and set q_m(8) := '1'
        n1_d := 0;
        for i in 0 to 7 loop
          if d_in(i) = '1' then
            n1_d := n1_d + 1;
          end if;
        end loop;

        q_m(0) := d_in(0);
        if (n1_d > 4) or (n1_d = 4 and d_in(0) = '0') then
          for i in 1 to 7 loop
            q_m(i) := q_m(i - 1) xnor d_in(i);
          end loop;
          q_m(8) := '0';
        else
          for i in 1 to 7 loop
            q_m(i) := q_m(i - 1) xor d_in(i);
          end loop;
          q_m(8) := '1';
        end if;

        -- TODO 5 (Video Period - Stage 2 Running DC Disparity Balancing):
        --   1. Count number of '1's (n1_qm) in q_m(7 downto 0).
        --   2. Follow the DVI 1.0 disparity flowchart:
        --      - Branch A: (dc_bias = 0 or n1_qm = 4)
        --      - Branch B: same-sign excess vs opposite-sign excess
        --   3. Register 10-bit tmds_out and update dc_bias.
        n1_qm := 0;
        for i in 0 to 7 loop
          if q_m(i) = '1' then
            n1_qm := n1_qm + 1;
          end if;
        end loop;

        diff := (2 * n1_qm) - 8;

        if (dc_bias = 0) or (n1_qm = 4) then
          tmds_out(9) <= not q_m(8);
          tmds_out(8) <= q_m(8);
          if q_m(8) = '0' then
            tmds_out(7 downto 0) <= not q_m(7 downto 0);
            dc_bias              <= dc_bias - to_signed(diff, dc_bias'length);
          else
            tmds_out(7 downto 0) <= q_m(7 downto 0);
            dc_bias              <= dc_bias + to_signed(diff, dc_bias'length);
          end if;

        elsif (dc_bias > 0 and n1_qm > 4) or (dc_bias < 0 and n1_qm < 4) then
          tmds_out(9)          <= '1';
          tmds_out(8)          <= q_m(8);
          tmds_out(7 downto 0) <= not q_m(7 downto 0);
          if q_m(8) = '1' then
            dc_bias <= dc_bias + to_signed(2 - diff, dc_bias'length);
          else
            dc_bias <= dc_bias - to_signed(diff, dc_bias'length);
          end if;

        else
          tmds_out(9)          <= '0';
          tmds_out(8)          <= q_m(8);
          tmds_out(7 downto 0) <= q_m(7 downto 0);
          if q_m(8) = '0' then
            dc_bias <= dc_bias + to_signed(diff - 2, dc_bias'length);
          else
            dc_bias <= dc_bias + to_signed(diff, dc_bias'length);
          end if;
        end if;

      end if;
    end if;
  end process;

end architecture rtl;