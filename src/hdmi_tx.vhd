-- ============================================================================
-- Module      : oserdes_10to1 & hdmi_tx
-- Owner       : Member 1 (feat/hdmi-phy)
-- Description : 3x TMDS Encoders + 4x 10:1 DDR OSERDESE2 + 4x OBUFDS
-- Contract    : DO NOT change hdmi_tx entity/port names (locked in AGENTS.md).
-- ============================================================================

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library unisim;
use unisim.vcomponents.all;

entity oserdes_10to1 is
  port (
    clk_pix    : in  std_logic;
    clk_5x     : in  std_logic;
    rst_sync   : in  std_logic;
    data_10b   : in  std_logic_vector(9 downto 0); -- bit 0 transmitted first
    serial_out : out std_logic
  );
end entity oserdes_10to1;

architecture rtl of oserdes_10to1 is
  -- TODO 1: Declare cascade shift wires (shift1, shift2) between Slave and Master OSERDESE2
  signal shift1 : std_logic;
  signal shift2 : std_logic;
begin

  -- TODO 2: Instantiate Master OSERDESE2:
  --   * DATA_RATE_OQ => "DDR", DATA_WIDTH => 10, SERDES_MODE => "MASTER"
  --   * CLK => clk_5x, CLKDIV => clk_pix, RST => rst_sync, OCE => '1'
  --   * D1..D8 <= data_10b(0..7), SHIFTIN1/2 <= shift1/shift2, OQ => serial_out
  u_oserdes_master : OSERDESE2
    generic map (
      DATA_RATE_OQ   => "DDR",
      DATA_RATE_TQ   => "SDR",
      DATA_WIDTH     => 10,
      INIT_OQ        => '0',
      INIT_TQ        => '0',
      SERDES_MODE    => "MASTER",
      SRVAL_OQ       => '0',
      SRVAL_TQ       => '0',
      TBYTE_CTL      => "FALSE",
      TBYTE_SRC      => "FALSE",
      TRISTATE_WIDTH => 1
    )
    port map (
      OFB       => open,
      OQ        => serial_out,
      SHIFTOUT1 => open,
      SHIFTOUT2 => open,
      TBYTEOUT  => open,
      TFB       => open,
      TQ        => open,
      CLK       => clk_5x,
      CLKDIV    => clk_pix,
      D1        => data_10b(0),
      D2        => data_10b(1),
      D3        => data_10b(2),
      D4        => data_10b(3),
      D5        => data_10b(4),
      D6        => data_10b(5),
      D7        => data_10b(6),
      D8        => data_10b(7),
      OCE       => '1',
      RST       => rst_sync,
      SHIFTIN1  => shift1,
      SHIFTIN2  => shift2,
      T1        => '0',
      T2        => '0',
      T3        => '0',
      T4        => '0',
      TBYTEIN   => '0',
      TCE       => '0'
    );

  -- TODO 3: Instantiate Slave OSERDESE2:
  --   * DATA_RATE_OQ => "DDR", DATA_WIDTH => 10, SERDES_MODE => "SLAVE"
  --   * CRITICAL UG471 RULE: Wire data_10b(8) -> D3 and data_10b(9) -> D4!
  --     (Leave D1, D2, D5..D8 tied to '0'). Connect SHIFTOUT1/2 => shift1/shift2.
  u_oserdes_slave : OSERDESE2
    generic map (
      DATA_RATE_OQ   => "DDR",
      DATA_RATE_TQ   => "SDR",
      DATA_WIDTH     => 10,
      INIT_OQ        => '0',
      INIT_TQ        => '0',
      SERDES_MODE    => "SLAVE",
      SRVAL_OQ       => '0',
      SRVAL_TQ       => '0',
      TBYTE_CTL      => "FALSE",
      TBYTE_SRC      => "FALSE",
      TRISTATE_WIDTH => 1
    )
    port map (
      OFB       => open,
      OQ        => open,
      SHIFTOUT1 => shift1,
      SHIFTOUT2 => shift2,
      TBYTEOUT  => open,
      TFB       => open,
      TQ        => open,
      CLK       => clk_5x,
      CLKDIV    => clk_pix,
      D1        => '0',
      D2        => '0',
      D3        => data_10b(8),
      D4        => data_10b(9),
      D5        => '0',
      D6        => '0',
      D7        => '0',
      D8        => '0',
      OCE       => '1',
      RST       => rst_sync,
      SHIFTIN1  => '0',
      SHIFTIN2  => '0',
      T1        => '0',
      T2        => '0',
      T3        => '0',
      T4        => '0',
      TBYTEIN   => '0',
      TCE       => '0'
    );

end architecture rtl;

-- ============================================================================

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library unisim;
use unisim.vcomponents.all;

entity hdmi_tx is
  port (
    clk_pix       : in  std_logic;
    clk_5x        : in  std_logic;
    mmcm_locked   : in  std_logic;
    rgb           : in  std_logic_vector(23 downto 0); -- [23:16]=R, [15:8]=G, [7:0]=B
    vde           : in  std_logic;
    hsync         : in  std_logic;
    vsync         : in  std_logic;
    hdmi_tx_clk_p : out std_logic;
    hdmi_tx_clk_n : out std_logic;
    hdmi_tx_p     : out std_logic_vector(2 downto 0);
    hdmi_tx_n     : out std_logic_vector(2 downto 0)
  );
end entity hdmi_tx;

architecture rtl of hdmi_tx is
  constant TMDS_CLK_PATTERN : std_logic_vector(9 downto 0) := "0000011111";

  -- TODO 4: Synchronize (not mmcm_locked) onto clk_pix to generate rst_sync for OSERDESE2
  signal rst_sr   : std_logic_vector(2 downto 0) := (others => '1');
  signal rst_sync : std_logic;

  -- TODO 5: Declare 10-bit TMDS word signals for Blue (lane 0), Green (lane 1), Red (lane 2)
  type tmds_lanes_t is array (0 to 2) of std_logic_vector(9 downto 0);
  signal tmds_data   : tmds_lanes_t;
  signal serial_data : std_logic_vector(2 downto 0);
  signal serial_clk  : std_logic;
begin

  -- Synchronize OSERDESE2 reset deassertion to clk_pix (CLKDIV)
  process(clk_pix, mmcm_locked)
  begin
    if mmcm_locked = '0' then
      rst_sr <= (others => '1');
    elsif rising_edge(clk_pix) then
      rst_sr <= rst_sr(1 downto 0) & '0';
    end if;
  end process;

  rst_sync <= rst_sr(2);

  -- TODO 6: Instantiate 3x work.tmds_encoder:
  --   * Lane 0 (Blue)  : d_in => rgb(7 downto 0),   c0 => hsync, c1 => vsync
  --   * Lane 1 (Green) : d_in => rgb(15 downto 8),  c0 => '0',   c1 => '0'
  --   * Lane 2 (Red)   : d_in => rgb(23 downto 16), c0 => '0',   c1 => '0'
  u_enc_blue : entity work.tmds_encoder
    port map (
      clk_pix  => clk_pix,
      rst      => rst_sync,
      d_in     => rgb(7 downto 0),
      c0       => hsync,
      c1       => vsync,
      vde      => vde,
      tmds_out => tmds_data(0)
    );

  u_enc_green : entity work.tmds_encoder
    port map (
      clk_pix  => clk_pix,
      rst      => rst_sync,
      d_in     => rgb(15 downto 8),
      c0       => '0',
      c1       => '0',
      vde      => vde,
      tmds_out => tmds_data(1)
    );

  u_enc_red : entity work.tmds_encoder
    port map (
      clk_pix  => clk_pix,
      rst      => rst_sync,
      d_in     => rgb(23 downto 16),
      c0       => '0',
      c1       => '0',
      vde      => vde,
      tmds_out => tmds_data(2)
    );

  -- TODO 7: Instantiate 3x work.oserdes_10to1 + OBUFDS (IOSTANDARD => "TMDS_33")
  --         driving hdmi_tx_p(2 downto 0) and hdmi_tx_n(2 downto 0)
  gen_data_lanes : for i in 0 to 2 generate
    u_ser_data : entity work.oserdes_10to1
      port map (
        clk_pix    => clk_pix,
        clk_5x     => clk_5x,
        rst_sync   => rst_sync,
        data_10b   => tmds_data(i),
        serial_out => serial_data(i)
      );

    u_obufds_data : OBUFDS
      generic map (
        IOSTANDARD => "TMDS_33"
      )
      port map (
        I  => serial_data(i),
        O  => hdmi_tx_p(i),
        OB => hdmi_tx_n(i)
      );
  end generate gen_data_lanes;

  -- TODO 8: Instantiate 1x work.oserdes_10to1 + OBUFDS (IOSTANDARD => "TMDS_33")
  --         for the TMDS clock lane fed with constant "0000011111"
  --         driving hdmi_tx_clk_p and hdmi_tx_clk_n
  u_ser_clk : entity work.oserdes_10to1
    port map (
      clk_pix    => clk_pix,
      clk_5x     => clk_5x,
      rst_sync   => rst_sync,
      data_10b   => TMDS_CLK_PATTERN,
      serial_out => serial_clk
    );

  u_obufds_clk : OBUFDS
    generic map (
      IOSTANDARD => "TMDS_33"
    )
    port map (
      I  => serial_clk,
      O  => hdmi_tx_clk_p,
      OB => hdmi_tx_clk_n
    );

end architecture rtl;
