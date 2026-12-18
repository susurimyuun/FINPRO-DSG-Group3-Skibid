library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity gpu_core is
    generic (
        DEBOUNCE_MAX : integer := 1_500_000 -- ~20.2 ms at 74.219 MHz (use 4 in sim)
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
end entity gpu_core;

architecture rtl of gpu_core is
    component vtc_720p is
        port (
            clk_pix    : in  std_logic;
            rst        : in  std_logic;
            pix_x      : out unsigned(10 downto 0);
            pix_y      : out unsigned(9 downto 0);
            hsync      : out std_logic;
            vsync      : out std_logic;
            vde        : out std_logic;
            frame_tick : out std_logic
        );
    end component vtc_720p;

    component btn_sync_debounce is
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
    end component btn_sync_debounce;

    component control_fsm is
        port (
            clk_pix    : in  std_logic;
            rst        : in  std_logic;
            btn0_pulse : in  std_logic;
            btn1_pulse : in  std_logic;
            btn2_pulse : in  std_logic;
            scene_sel  : out std_logic_vector(2 downto 0)
        );
    end component control_fsm;

    component title_screen is
        port (
            clk_pix    : in  std_logic;
            rst        : in  std_logic;
            pix_x      : in  unsigned(10 downto 0);
            pix_y      : in  unsigned(9 downto 0);
            -- vde        : in  std_logic;
            frame_tick : in  std_logic;
            sw_mod     : in  std_logic_vector(3 downto 0);
            rgb_out    : out std_logic_vector(23 downto 0)
        );
    end component title_screen;

    component anim_1 is
        port (
            clk_pix    : in  std_logic;
            rst        : in  std_logic;
            pix_x      : in  unsigned(10 downto 0);
            pix_y      : in  unsigned(9 downto 0);
            -- vde        : in  std_logic;
            frame_tick : in  std_logic;
            sw_mod     : in  std_logic_vector(3 downto 0);
            rgb_out    : out std_logic_vector(23 downto 0)
        );
    end component anim_1;

    component anim_2 is
        port (
            clk_pix    : in  std_logic;
            rst        : in  std_logic;
            pix_x      : in  unsigned(10 downto 0);
            pix_y      : in  unsigned(9 downto 0);
            -- vde        : in  std_logic;
            frame_tick : in  std_logic;
            sw_mod     : in  std_logic_vector(3 downto 0);
            rgb_out    : out std_logic_vector(23 downto 0)
        );
    end component anim_2;

    component anim_3 is
        port (
            clk_pix    : in  std_logic;
            rst        : in  std_logic;
            pix_x      : in  unsigned(10 downto 0);
            pix_y      : in  unsigned(9 downto 0);
            -- vde        : in  std_logic;
            frame_tick : in  std_logic;
            sw_mod     : in  std_logic_vector(3 downto 0);
            rgb_out    : out std_logic_vector(23 downto 0)
        );
    end component anim_3;

    component anim_4 is
        port (
            clk_pix    : in  std_logic;
            rst        : in  std_logic;
            pix_x      : in  unsigned(10 downto 0);
            pix_y      : in  unsigned(9 downto 0);
            -- vde        : in  std_logic;
            frame_tick : in  std_logic;
            sw_mod     : in  std_logic_vector(3 downto 0);
            rgb_out    : out std_logic_vector(23 downto 0)
        );
    end component anim_4;

    component anim_5 is
        port (
            clk_pix    : in  std_logic;
            rst        : in  std_logic;
            pix_x      : in  unsigned(10 downto 0);
            pix_y      : in  unsigned(9 downto 0);
            frame_tick : in  std_logic;
            sw_mod     : in  std_logic_vector(3 downto 0);
            rgb_out    : out std_logic_vector(23 downto 0)
        );
    end component anim_5;

    component anim_6 is
        port (
            clk_pix    : in  std_logic;
            rst        : in  std_logic;
            pix_x      : in  unsigned(10 downto 0);
            pix_y      : in  unsigned(9 downto 0);
            frame_tick : in  std_logic;
            sw_mod     : in  std_logic_vector(3 downto 0);
            rgb_out    : out std_logic_vector(23 downto 0)
        );
    end component anim_6;

    -- Video timing signals (Stage 0)
    signal pix_x          : unsigned(10 downto 0);
    signal pix_y          : unsigned(9 downto 0);
    signal hsync_raw      : std_logic;
    signal vsync_raw      : std_logic;
    signal vde_raw        : std_logic;
    signal frame_tick_raw : std_logic;

    -- Conditioned user inputs
    signal btn_clean      : std_logic_vector(3 downto 0);
    signal btn_pulse      : std_logic_vector(3 downto 0);
    signal sw_sync        : std_logic_vector(3 downto 0);

    -- Scene control
    signal fsm_rst        : std_logic;
    signal scene_sel      : std_logic_vector(2 downto 0);

    -- Stage 2 renderer outputs (strict 2-cycle latency from Stage 0)
    signal rgb_title      : std_logic_vector(23 downto 0);
    signal rgb_anim1      : std_logic_vector(23 downto 0);
    signal rgb_anim2      : std_logic_vector(23 downto 0);
    signal rgb_anim3      : std_logic_vector(23 downto 0);
    signal rgb_anim4      : std_logic_vector(23 downto 0);
    signal rgb_anim5      : std_logic_vector(23 downto 0);
    signal rgb_anim6      : std_logic_vector(23 downto 0);

    -- Stage 3 registered mux & 3-stage sync alignment
    signal hsync_sr       : std_logic_vector(2 downto 0) := (others => '0');
    signal vsync_sr       : std_logic_vector(2 downto 0) := (others => '0');
    signal vde_sr         : std_logic_vector(2 downto 0) := (others => '0');
    signal rgb_final      : std_logic_vector(23 downto 0) := (others => '0');
begin
    u_vtc : vtc_720p
        port map (
            clk_pix    => clk_pix,
            rst        => rst,
            pix_x      => pix_x,
            pix_y      => pix_y,
            hsync      => hsync_raw,
            vsync      => vsync_raw,
            vde        => vde_raw,
            frame_tick => frame_tick_raw
        );

    u_btn_cond : btn_sync_debounce
        generic map (
            DEBOUNCE_MAX => DEBOUNCE_MAX
        )
        port map (
            clk_pix   => clk_pix,
            rst       => rst,
            btn_raw   => btn_raw,
            sw_raw    => sw_raw,
            btn_clean => btn_clean,
            btn_pulse => btn_pulse,
            sw_sync   => sw_sync
        );

    -- BTN3 resets only the control FSM to Title without touching VTC or HDMI lock
    fsm_rst <= rst or btn_clean(3);

    u_fsm : control_fsm
        port map (
            clk_pix    => clk_pix,
            rst        => fsm_rst,
            btn0_pulse => btn_pulse(0),
            btn1_pulse => btn_pulse(1),
            btn2_pulse => btn_pulse(2),
            scene_sel  => scene_sel
        );

    u_title : title_screen
        port map (
            clk_pix    => clk_pix,
            rst        => rst,
            pix_x      => pix_x,
            pix_y      => pix_y,
            -- vde        => vde_raw,
            frame_tick => frame_tick_raw,
            sw_mod     => sw_sync,
            rgb_out    => rgb_title
        );

    u_anim1 : anim_1
        port map (
            clk_pix    => clk_pix,
            rst        => rst,
            pix_x      => pix_x,
            pix_y      => pix_y,
            -- vde        => vde_raw,
            frame_tick => frame_tick_raw,
            sw_mod     => sw_sync,
            rgb_out    => rgb_anim1
        );

    u_anim2 : anim_2
        port map (
            clk_pix    => clk_pix,
            rst        => rst,
            pix_x      => pix_x,
            pix_y      => pix_y,
            -- vde        => vde_raw,
            frame_tick => frame_tick_raw,
            sw_mod     => sw_sync,
            rgb_out    => rgb_anim2
        );

    u_anim3 : anim_3
        port map (
            clk_pix    => clk_pix,
            rst        => rst,
            pix_x      => pix_x,
            pix_y      => pix_y,
            -- vde        => vde_raw,
            frame_tick => frame_tick_raw,
            sw_mod     => sw_sync,
            rgb_out    => rgb_anim3
        );

    u_anim4 : anim_4
        port map (
            clk_pix    => clk_pix,
            rst        => rst,
            pix_x      => pix_x,
            pix_y      => pix_y,
            -- vde        => vde_raw,
            frame_tick => frame_tick_raw,
            sw_mod     => sw_sync,
            rgb_out    => rgb_anim4
        );

    u_anim5 : anim_5
        port map (
            clk_pix    => clk_pix,
            rst        => rst,
            pix_x      => pix_x,
            pix_y      => pix_y,
            frame_tick => frame_tick_raw,
            sw_mod     => sw_sync,
            rgb_out    => rgb_anim5
        );

    u_anim6 : anim_6
        port map (
            clk_pix    => clk_pix,
            rst        => rst,
            pix_x      => pix_x,
            pix_y      => pix_y,
            frame_tick => frame_tick_raw,
            sw_mod     => sw_sync,
            rgb_out    => rgb_anim6
        );

    -- Cycle 3: Registered scene multiplexer + 3-cycle sync delay alignment
    p_mux_align : process(clk_pix)
    begin
        if rising_edge(clk_pix) then
            if rst = '1' then
                hsync_sr  <= (others => '0');
                vsync_sr  <= (others => '0');
                vde_sr    <= (others => '0');
                rgb_final <= (others => '0');
            else
                hsync_sr <= hsync_sr(1 downto 0) & hsync_raw;
                vsync_sr <= vsync_sr(1 downto 0) & vsync_raw;
                vde_sr   <= vde_sr(1 downto 0)   & vde_raw;

                if vde_sr(1) = '0' then
                    rgb_final <= (others => '0');
                else
                    case scene_sel is
                        when "000"  => rgb_final <= rgb_title;
                        when "001"  => rgb_final <= rgb_anim1;
                        when "010"  => rgb_final <= rgb_anim2;
                        when "011"  => rgb_final <= rgb_anim3;
                        when "100"  => rgb_final <= rgb_anim4;
                        when "101"  => rgb_final <= rgb_anim5;
                        when "110"  => rgb_final <= rgb_anim6;
                        when others => rgb_final <= (others => '0');
                    end case;
                end if;
            end if;
        end if;
    end process p_mux_align;

    rgb_out        <= rgb_final;
    hsync_out      <= hsync_sr(2);
    vsync_out      <= vsync_sr(2);
    vde_out        <= vde_sr(2);
    frame_tick_out <= frame_tick_raw;
    scene_sel_out  <= scene_sel;
end architecture rtl;
