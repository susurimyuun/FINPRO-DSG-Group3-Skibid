library ieee;
use ieee.std_logic_1164.all;

entity top_gpu is
    port (
        sysclk        : in  std_logic;
        btn           : in  std_logic_vector(3 downto 0);
        sw            : in  std_logic_vector(3 downto 0);
        led           : out std_logic_vector(3 downto 0);
        hdmi_tx_clk_p : out std_logic;
        hdmi_tx_clk_n : out std_logic;
        hdmi_tx_p     : out std_logic_vector(2 downto 0);
        hdmi_tx_n     : out std_logic_vector(2 downto 0)
    );
end entity top_gpu;

architecture rtl of top_gpu is
    component clk_wiz_0 is
        port (
            clk_in1 : in  std_logic;
            clk_pix : out std_logic;
            clk_5x  : out std_logic;
            locked  : out std_logic
        );
    end component clk_wiz_0;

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

    component hdmi_tx is
        port (
            clk_pix       : in  std_logic;
            clk_5x        : in  std_logic;
            mmcm_locked   : in  std_logic;
            rgb           : in  std_logic_vector(23 downto 0);
            hsync         : in  std_logic;
            vsync         : in  std_logic;
            vde           : in  std_logic;
            hdmi_tx_clk_p : out std_logic;
            hdmi_tx_clk_n : out std_logic;
            hdmi_tx_p     : out std_logic_vector(2 downto 0);
            hdmi_tx_n     : out std_logic_vector(2 downto 0)
        );
    end component hdmi_tx;

    signal clk_pix     : std_logic;
    signal clk_5x      : std_logic;
    signal mmcm_locked : std_logic;
    signal sys_rst     : std_logic;

    signal rgb_core    : std_logic_vector(23 downto 0);
    signal hsync_core  : std_logic;
    signal vsync_core  : std_logic;
    signal vde_core    : std_logic;
    signal scene_sel   : std_logic_vector(2 downto 0);
begin
    u_mmcm : clk_wiz_0
        port map (
            clk_in1 => sysclk,
            clk_pix => clk_pix,
            clk_5x  => clk_5x,
            locked  => mmcm_locked
        );

    sys_rst <= not mmcm_locked;

    u_core : gpu_core
        generic map (
            DEBOUNCE_MAX => 1_500_000
        )
        port map (
            clk_pix        => clk_pix,
            rst            => sys_rst,
            btn_raw        => btn,
            sw_raw         => sw,
            rgb_out        => rgb_core,
            hsync_out      => hsync_core,
            vsync_out      => vsync_core,
            vde_out        => vde_core,
            frame_tick_out => open,
            scene_sel_out  => scene_sel
        );

    u_hdmi_tx : hdmi_tx
        port map (
            clk_pix       => clk_pix,
            clk_5x        => clk_5x,
            mmcm_locked   => mmcm_locked,
            rgb           => rgb_core,
            hsync         => hsync_core,
            vsync         => vsync_core,
            vde           => vde_core,
            hdmi_tx_clk_p => hdmi_tx_clk_p,
            hdmi_tx_clk_n => hdmi_tx_clk_n,
            hdmi_tx_p     => hdmi_tx_p,
            hdmi_tx_n     => hdmi_tx_n
        );

    -- Live board debug indicators
    led(3)          <= mmcm_locked;
    led(2 downto 0) <= scene_sel;
end architecture rtl;
