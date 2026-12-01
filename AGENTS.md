# Architecture & Integration Contract (`AGENTS.md`)

Shared hardware/RTL specification for the **4-Person Zybo Z7-10 Procedural GPU ("When yah Simulator")**. Every module must adhere strictly to the port interfaces and pipeline latencies below so branches merge cleanly without glue-logic rewrites.

---

## 1. Locked Toolchain & Target Hardware

| Parameter | Locked Value |
| :--- | :--- |
| **Vivado Version** | `2026.1` |
| **FPGA Part** | `xc7z010clg400-1` (Digilent Zybo Z7-10) |
| **Board Clock (`sysclk`)** | `125.000 MHz` (`Pin K17`, `LVCMOS33`, `8.00 ns`) |
| **Pixel Clock (`clk_pix`)** | `74.250 MHz` target (`74.219 MHz` actual MMCM output) |
| **TMDS DDR Clock (`clk_5x`)** | `371.250 MHz` target (`371.094 MHz` actual, exact `5x` phase-aligned) |
| **Video Mode** | `1280x720 @ 60 Hz` (`1650 x 750` total, active-high `hsync`/`vsync`) |
| **HDL Standard** | VHDL-2008 / IEEE `std_logic_1164`, `numeric_std` (`UNISIM` allowed **only** in `hdmi_tx.vhd` and `top_gpu.vhd`) |

---

## 2. Repository Folder Layout & Branch Ownership

* `main` — Protected integration branch (`AGENTS.md`, `PLAN-FINPRO-DSG.md`, `.gitignore`)
* `feat/hdmi-phy` — **Member 1** (Display Backend: Constraints, VTC, TMDS, HDMI TX)
* `feat/title-ui` — **Member 2** (8x8 Font ROM & Title Screen UI)
* `feat/control-sim` — **Member 3** (Debouncer, FSM, `gpu_core`, `top_gpu`, PPM Testbench)
* `feat/animations` — **Member 4** (Python Sandbox, LUT Generator, `anim_1`..`anim_4`)

```text
├── AGENTS.md
├── PLAN-FINPRO-DSG.md
├── .gitignore
├── constraints/
│   └── zybo_z7_10.xdc          # [M1] Official Zybo Z7-10 pinout & 125 MHz clock
├── scripts/
│   └── build_gate1.tcl         # [M1] Reproducible Vivado 2026.1 Gate-1 project & clk_wiz_0 builder
├── src/
│   ├── vtc_720p.vhd            # [M1] 1280x720@60Hz Video Timing Controller
│   ├── tmds_encoder.vhd        # [M1] Pure-VHDL DVI 1.0 8b/10b TMDS Encoder
│   ├── hdmi_tx.vhd             # [M1] 3x TMDS + 4x 10:1 DDR OSERDESE2 + OBUFDS
│   ├── top_gate1_test.vhd      # [M1] Standalone Gate-1 hardware test wrapper
│   ├── font_rom.vhd            # [M2] 8x8 ASCII bitmap ROM (1-cycle sync read)
│   ├── title_screen.vhd        # [M2] "When yah Simulator" UI (strict 2-cycle latency)
│   ├── btn_sync_debounce.vhd   # [M3] 2-FF sync + counter debounce + 1-cycle pulse
│   ├── control_fsm.vhd         # [M3] Master scene selector FSM
│   ├── gpu_core.vhd            # [M3] Pure-VHDL synthesizable/simulatable GPU core
│   ├── top_gpu.vhd             # [M3] Full board top (clk_wiz_0 + gpu_core + hdmi_tx)
│   ├── anim_pkg.vhd            # [M4] Auto-generated SIN_LUT, RECIP_LUT, PALETTE_A/B
│   ├── anim_1.vhd              # [M4] Multi-Wave Sine Plasma (strict 2-cycle latency)
│   ├── anim_2.vhd              # [M4] 3D Synthwave Perspective Grid (strict 2-cycle latency)
│   ├── anim_3.vhd              # [M4] Dual-Source Interference Ripples (strict 2-cycle latency)
│   └── anim_4.vhd              # [M4] 3-Layer Parallax Starfield + Bounce (strict 2-cycle latency)
├── sim/
│   ├── tb_vtc_720p.vhd         # [M1] Timing & sync width unit testbench
│   ├── tb_tmds_encoder.vhd     # [M1] Disparity & control token unit testbench
│   └── tb_frame_ppm.vhd        # [M3] Full-frame 1280x720 ASCII PPM dump testbench
└── tools/
    ├── preview_anim.py         # [M4] 320x180 @ 60 FPS integer-exact Python previewer
    └── gen_luts.py             # [M4] Generates src/anim_pkg.vhd
```

---

## 3. Pipeline Latency & Timing Contract

To prevent horizontal wraparound tearing or sync skew at `74.25 MHz`:

1. **Cycle 0 (`vtc_720p` outputs):** `pix_x`, `pix_y`, `vde`, `hsync`, `vsync`, `frame_tick` are registered on `clk_pix`.
2. **Cycles 1–2 (All Renderers: `title_screen`, `anim_1`..`anim_4`):** Every renderer **must** take **exactly 2 rising edges of `clk_pix`** from `(pix_x, pix_y)` input to registered `rgb_out(23 downto 0)`.
3. **Cycle 3 (`gpu_core` Output Mux):** `gpu_core` registers `rgb_final` via `scene_sel` (+1 cycle) and delays `hsync`, `vsync`, and `vde` through a **3-stage shift register** (`sr(2)`) so video sync aligns cycle-for-cycle with `rgb_final`.
4. **Black Blanking Guard:** `hdmi_tx` ignores `rgb` when `vde = '0'` and transmits DVI control tokens instead, and `gpu_core` forces `rgb_final <= x"000000"` whenever `vde_sr(1) = '0'`.

---

## 4. Hardware Control Mapping (Zybo Z7-10)

* **Buttons (`btn(3 downto 0)`):**
  * `btn(0)`: Next scene (`S_TITLE -> S_ANIM1 -> S_ANIM2 -> S_ANIM3 -> S_ANIM4 -> S_ANIM1`)
  * `btn(1)`: Previous scene (`S_ANIM1 <- S_ANIM2 <- S_ANIM3 <- S_ANIM4 <- S_ANIM1`; no-op in `S_TITLE`)
  * `btn(2)`: Return immediately to `S_TITLE`
  * `btn(3)`: Synchronous logic reset (`rst`) for `gpu_core` (**never** resets `clk_wiz_0` so HDMI lock stays alive)
* **Switches (`sw_mod(3 downto 0)` after 2-FF sync):**
  * `sw_mod(0)`: Pause (`'1'` freezes `t_frame` animation updates; `'0'` runs at 60 Hz)
  * `sw_mod(1)`: Speed boost (`'1'` increments `t_frame` by `2` or `4` per `frame_tick`; `'0'` increments by `1`)
  * `sw_mod(2)`: Palette select (`'0'` = `PALETTE_A`, `'1'` = `PALETTE_B`)
  * `sw_mod(3)`: Scene effect variant toggle
* **LEDs (`led(3 downto 0)`):**
  * `led(3)`: `mmcm_locked`
  * `led(2 downto 0)`: `scene_sel` (`"000"` = Title, `"001"`..`"100"` = Anim 1..4)

---

## 5. Exact VHDL Entity Declarations

### Member 1 — Display Backend

```vhdl
-- src/vtc_720p.vhd
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity vtc_720p is
  port (
    clk_pix    : in  std_logic;
    rst        : in  std_logic := '0';
    pix_x      : out unsigned(10 downto 0); -- 0..1649 (active: 0..1279)
    pix_y      : out unsigned(9 downto 0);  -- 0..749  (active: 0..719)
    vde        : out std_logic;             -- '1' when active video
    hsync      : out std_logic;             -- '1' for 1390..1429
    vsync      : out std_logic;             -- '1' for 725..729
    frame_tick : out std_logic              -- 1-cycle pulse at h_cnt=0, v_cnt=720
  );
end entity vtc_720p;
```

```vhdl
-- src/tmds_encoder.vhd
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
    tmds_out : out std_logic_vector(9 downto 0)
  );
end entity tmds_encoder;
```

```vhdl
-- src/hdmi_tx.vhd
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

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
```

### Member 2 — Font ROM & Title UI

```vhdl
-- src/font_rom.vhd (1-cycle synchronous read)
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity font_rom is
  port (
    clk_pix   : in  std_logic;
    char_code : in  unsigned(6 downto 0);
    row_idx   : in  unsigned(2 downto 0);
    row_bits  : out std_logic_vector(7 downto 0) -- bit 7 = leftmost pixel
  );
end entity font_rom;
```

```vhdl
-- src/title_screen.vhd (strict 2-cycle latency from pix_x/pix_y to rgb_out)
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
```

### Member 3 — Control, Core & Board Top

```vhdl
-- src/btn_sync_debounce.vhd
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity btn_sync_debounce is
  generic (
    DEBOUNCE_MAX : integer := 1_500_000 -- ~20.2 ms at 74.219 MHz (override to 4 in sim)
  );
  port (
    clk_pix   : in  std_logic;
    btn_raw   : in  std_logic_vector(3 downto 0);
    sw_raw    : in  std_logic_vector(3 downto 0);
    btn_pulse : out std_logic_vector(3 downto 0);
    btn_level : out std_logic_vector(3 downto 0);
    sw_sync   : out std_logic_vector(3 downto 0)
  );
end entity btn_sync_debounce;
```

```vhdl
-- src/control_fsm.vhd
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity control_fsm is
  port (
    clk_pix    : in  std_logic;
    rst        : in  std_logic; -- driven by btn_level(3)
    btn0_pulse : in  std_logic;
    btn1_pulse : in  std_logic;
    btn2_pulse : in  std_logic;
    scene_sel  : out std_logic_vector(2 downto 0) -- "000"=Title, "001".."100"=Anim1..4
  );
end entity control_fsm;
```

```vhdl
-- src/gpu_core.vhd (Simulation-clean core: zero Xilinx UNISIM primitives)
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity gpu_core is
  generic (
    DEBOUNCE_MAX : integer := 1_500_000
  );
  port (
    clk_pix        : in  std_logic;
    btn_raw        : in  std_logic_vector(3 downto 0);
    sw_raw         : in  std_logic_vector(3 downto 0);
    scene_sel_out  : out std_logic_vector(2 downto 0);
    rgb_out        : out std_logic_vector(23 downto 0);
    vde_out        : out std_logic;
    hsync_out      : out std_logic;
    vsync_out      : out std_logic;
    frame_tick_out : out std_logic
  );
end entity gpu_core;
```

```vhdl
-- src/top_gpu.vhd (Matches constraints/zybo_z7_10.xdc port names)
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
```

### Member 4 — 2-Cycle Animation Base Template (`anim_1` .. `anim_4`)

All 4 animation entities (`anim_1`, `anim_2`, `anim_3`, `anim_4`) expose the **exact same port signature** as `title_screen` and operate on `4x`-upscaled `320x180` logical coordinates (`xs = pix_x(10 downto 2)`, `ys = pix_y(9 downto 2)`):

```vhdl
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.anim_pkg.all;

entity anim_X is -- rename to anim_1, anim_2, anim_3, anim_4
  port (
    clk_pix    : in  std_logic;
    rst        : in  std_logic;
    pix_x      : in  unsigned(10 downto 0);
    pix_y      : in  unsigned(9 downto 0);
    frame_tick : in  std_logic;
    sw_mod     : in  std_logic_vector(3 downto 0);
    rgb_out    : out std_logic_vector(23 downto 0)
  );
end entity anim_X;

architecture rtl of anim_X is
  signal t_frame  : unsigned(15 downto 0) := (others => '0');
  signal xs       : unsigned(8 downto 0); -- 0..319 when active
  signal ys       : unsigned(7 downto 0); -- 0..179 when active

  -- Stage 1 pipeline registers
  signal pal_s1   : std_logic := '0';
  signal idx_s1   : unsigned(7 downto 0) := (others => '0');
begin
  xs <= pix_x(10 downto 2);
  ys <= pix_y(9 downto 2);

  -- Frame counter update (60 Hz)
  process(clk_pix)
  begin
    if rising_edge(clk_pix) then
      if rst = '1' then
        t_frame <= (others => '0');
      elsif frame_tick = '1' and sw_mod(0) = '0' then
        if sw_mod(1) = '1' then
          t_frame <= t_frame + 4;
        else
          t_frame <= t_frame + 1;
        end if;
      end if;
    end if;
  end process;

  -- Strict 2-Stage Pixel Pipeline
  process(clk_pix)
  begin
    if rising_edge(clk_pix) then
      -- Stage 1: Coordinate math & index generation
      pal_s1 <= sw_mod(2);
      idx_s1 <= (others => '0'); -- replace with Stage 1 integer/LUT math

      -- Stage 2: Palette lookup / color compositing
      if pal_s1 = '0' then
        rgb_out <= PALETTE_A(to_integer(idx_s1));
      else
        rgb_out <= PALETTE_B(to_integer(idx_s1));
      end if;
    end if;
  end process;
end architecture rtl;
```
