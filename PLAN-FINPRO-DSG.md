# Step-by-Step Execution Guide (4-Person Parallel Build)

All four members work in parallel from Day 1 using Git branches (`feat/hdmi-phy`, `feat/title-ui`, `feat/control-sim`, `feat/animations`). Do not wait for hardware bring-up before simulating your module.

---

## Day-0 Setup (All 4 Members Together — 30 Minutes)

1. **Lock Vivado version:** Confirm identical Vivado version (e.g., `2023.2` or `2024.2`) and target part `xc7z010clg400-1` on all 4 laptops.
2. **Initialize Git repo:** Create the folder tree from `AGENTS.md` and commit `.gitignore` blocking `*.runs/`, `*.cache/`, `*.sim/`, `*.hw/`, `*.ip_user_files/`, `*.jou`, `*.log`, `*.str`.
3. **Create a simulation-clean split:** Agree that Member 3 will separate `top_gpu.vhd` (MMCM + `hdmi_tx` + pin I/O) from `gpu_core.vhd` (VTC + FSM + Title + Animations + Mux). This allows Vivado `xsim` to dump full 720p frames in seconds without simulating `OSERDESE2` or MMCM lock delays.

---

## Member 1: Display Backend (HDMI PHY & Timing)

**Owned files:** `constraints/zybo_z7_10.xdc`, `src/vtc_720p.vhd`, `src/tmds_encoder.vhd`, `src/hdmi_tx.vhd`  
**Critical path:** You are the hardware bring-up blocker. Prioritize getting a locked solid-color/checkerboard image on a real TV before polishing anything else.

### Step 1: Configure Constraints (`constraints/zybo_z7_10.xdc`)
1. Copy Digilent's official `Zybo-Z7-Master.xdc` (do **not** use the older non-Z7 Zybo XDC).
2. Uncomment and rename ports to match `top_gpu.vhd`:
   * `sysclk` (`K17`, `LVCMOS33`, `create_clock -period 8.00`)
   * `hdmi_tx_clk_p` / `hdmi_tx_clk_n` (`TMDS_33`)
   * `hdmi_tx_p[2:0]` / `hdmi_tx_n[2:0]` (`TMDS_33`)
   * `btn[3:0]`, `sw[3:0]`, and `led[3:0]` (`LVCMOS33`, for live hardware debug).

### Step 2: Generate MMCM Clocks (`clk_wiz_0`)
1. Open Vivado IP Catalog → **Clocking Wizard**.
2. Set Primary Input Clock = `125.000 MHz` (No Buffer / Single-ended clock capable pin).
3. Configure two phase-aligned outputs:
   * `clk_pix`: Request `74.250 MHz` (Vivado locks to `74.219 MHz`, `-0.042%` error — valid for HDMI).
   * `clk_5x`: Request `371.250 MHz` (`371.094 MHz` actual, exact `5×` ratio).
4. Enable `locked` output (`mmcm_locked`) and disable `reset` (or tie to `'0'` so `BTN3` never kills the HDMI link).

### Step 3: Build 720p60 Video Timing Controller (`src/vtc_720p.vhd`)
1. Clock exclusively on `clk_pix`. Implement two counters:
   * `h_cnt` (`unsigned(10 downto 0)`): `0` to `1649` (wrap to `0` at `1649`).
   * `v_cnt` (`unsigned(9 downto 0)`): increments when `h_cnt = 1649`, wraps to `0` at `749`.
2. Generate registered outputs:
   * `pix_x <= h_cnt;` (`0..1279` active)
   * `pix_y <= v_cnt;` (`0..719` active)
   * `vde <= '1'` when `h_cnt < 1280 and v_cnt < 720` else `'0'`
   * `hsync <= '1'` when `h_cnt >= 1390 and h_cnt < 1430` else `'0'` *(active-high)*
   * `vsync <= '1'` when `v_cnt >= 725 and v_cnt < 730` else `'0'` *(active-high)*
   * `frame_tick <= '1'` when `h_cnt = 0 and v_cnt = 720` else `'0'` *(1-cycle pulse at V-blank start)*
3. Verify in Vivado `xsim`: confirm `hsync` is exactly 40 cycles, `vsync` is exactly 5 lines, and `frame_tick` fires once every `1,237,500` cycles (`1650 × 750`).

### Step 4: Write Pure-VHDL 8b/10b TMDS Encoder (`src/tmds_encoder.vhd`)
1. Implement the standard DVI 1.0 TMDS encoding flowchart on `clk_pix`:
   * **Control Period (`vde = '0'`):** Reset disparity counter `dc_bias <= 0`, output exact 10-bit tokens based on `c1 & c0`:
     * `"00"` → `"1101010100"`
     * `"01"` → `"0010101011"`
     * `"10"` → `"0101010100"`
     * `"11"` → `"1010101011"`
   * **Video Period (`vde = '1'`):** Count ones `n1_d` in `d_in(7 downto 0)`; build 9-bit `q_m` using XNOR if `n1_d > 4 or (n1_d = 4 and d_in(0) = '0')`, else XOR; apply running disparity balancing to output `tmds_out(9 downto 0)` and update `dc_bias`.
2. Write a quick unit testbench verifying that over 1,000 random pixel bytes, cumulative DC disparity stays bounded within `[-8, +8]` and control tokens match the 4 constants above.

### Step 5: Build 10:1 DDR Serializer & HDMI TX (`src/hdmi_tx.vhd`)
1. Instantiate **3 `tmds_encoder` blocks**:
   * **Lane 0 (Blue):** `d_in => rgb(7 downto 0)`, `c0 => hsync`, `c1 => vsync`
   * **Lane 1 (Green):** `d_in => rgb(15 downto 8)`, `c0 => '0'`, `c1 => '0'`
   * **Lane 2 (Red):** `d_in => rgb(23 downto 16)`, `c0 => '0'`, `c1 => '0'`
2. Build a reusable `oserdes_10to1` wrapper using **2 cascaded Xilinx `OSERDESE2` primitives** (`library UNISIM; use UNISIM.VComponents.all;`):
   * Both set `DATA_RATE_OQ => "DDR"`, `DATA_WIDTH => 10`, `CLK => clk_5x`, `CLKDIV => clk_pix`.
   * **Master (`SERDES_MODE => "MASTER"`):** `D1..D8` <= `data_10b(0..7)` (LSB transmits first). Connect `SHIFTIN1/2` from Slave `SHIFTOUT1/2`.
   * **Slave (`SERDES_MODE => "SLAVE"`):** **Critical Xilinx hardware rule:** wire `data_10b(8)` to **`D3`** and `data_10b(9)` to **`D4`** (leave `D1, D2, D5..D8` at `'0'`). Wiring bits 8–9 to `D1/D2` breaks HDMI lock.
   * Reset `RST` of every `OSERDESE2` synchronously to `clk_pix` using `not mmcm_locked`.
3. Instantiate **4 `oserdes_10to1` + `OBUFDS` pairs**: 3 for TMDS data lanes `0..2`, and 1 for the TMDS clock lane fed with constant `"0000011111"`.

### Step 6: Hardware Bring-Up Proof (Gate 1 Sign-Off)
1. Temporarily drive `rgb` with a 3-line test pattern (`rgb <= x"FF0000"` if `pix_x(6) = '1'` else `x"0000FF"`).
2. Synthesize, check Timing Summary (`WNS > 0 ns` on both `clk_pix` and `clk_5x`), generate bitstream, and plug the Zybo Z7-10 into a real HDMI TV/monitor.
3. **Done when:** TV reports `720p 60Hz` and displays sharp vertical red/blue stripes with zero flicker or snow. Merge `feat/hdmi-phy`.

---

## Member 2: Title Screen, Font ROM & UI Engine

**Owned files:** `src/font_rom.vhd`, `src/title_screen.vhd`  
**Contract:** Must match the exact port interface and **strict 2-clock-cycle latency** defined in `AGENTS.md`.

### Step 1: Build the 8×8 Bitmap Font ROM (`src/font_rom.vhd`)
1. Use a standard public-domain 8×8 monochrome ASCII bitmap font (only printable ASCII `0x20`–`0x7E`, or even just the characters needed + digits `0–9` = ~95 chars × 8 bytes = **760 bytes**, fitting cleanly in 1 BRAM or distributed ROM).
2. Expose a **1-cycle synchronous read interface**:
   * **Inputs:** `clk_pix`, `char_code (6 downto 0)`, `row_idx (2 downto 0)`
   * **Output:** `row_bits (7 downto 0)` (MSB bit 7 = leftmost pixel of the 8-pixel glyph row).
3. Verify one letter (e.g., `'W'` = `0x57`) in `xsim` across `row_idx = 0..7` to confirm bit ordering is not mirrored left-to-right.

### Step 2: Lock Exact Power-of-2 Screen Coordinates (Zero Division)
Pre-calculate centered bounding boxes for `1280×720` so all character lookups use pure subtraction and bit-slicing:
1. **Main Title:** `"When yah Simulator"` (**18 characters**) at **8× scale** (`64×64` screen pixels per char):
   * Total width = `18 × 64 = 1152 px` → X range: **`64` to `1215`** (centered with `64 px` margin on both sides).
   * Y range: **`200` to `263`** (`64 px` tall).
   * Index math (zero division):
     * `dx_t := pix_x - 64;` → `char_idx := dx_t(10 downto 6);` (`0..17`), `glyph_x := dx_t(5 downto 3);` (`0..7`)
     * `dy_t := pix_y - 200;` → `glyph_y := dy_t(5 downto 3);` (`0..7`)
2. **Subtitle Prompt:** `"Click A Button to Start"` (**23 characters**) at **4× scale** (`32×32` screen pixels per char):
   * Total width = `23 × 32 = 736 px` → X range: **`272` to `1007`** (centered with `272 px` margin).
   * Y range: **`420` to `451`** (`32 px` tall).
   * Index math (zero division):
     * `dx_s := pix_x - 272;` → `char_idx := dx_s(9 downto 5);` (`0..22`), `glyph_x := dx_s(4 downto 2);` (`0..7`)
     * `dy_s := pix_y - 420;` → `glyph_y := dy_s(4 downto 2);` (`0..7`)

### Step 3: Build Hardcoded Backdrop & Blinking Timer (`src/title_screen.vhd`)
1. Increment a 16-bit `t_frame` counter on `frame_tick = '1'` (respecting `sw_mod(0)` pause if desired).
2. Create a clean blinking enable: `blink_on <= t_frame(5);` (~1 Hz blink: 32 frames ON, 32 frames OFF).
3. Design hardcoded geometric shapes for the backdrop (evaluated cheaply with integer comparisons):
   * Outer border frame (`pix_x < 16 or pix_x >= 1264 or pix_y < 16 or pix_y >= 704`).
   * Horizontal accent divider bar between Title and Prompt (e.g., `pix_y >= 320 and pix_y < 328` and `pix_x >= 160 and pix_x < 1120`).
   * Subtle diagonal stripe or dark gradient background using `pix_x(7 downto 0)` / `pix_y(7 downto 0)` so the title screen looks intentional, not empty black.

### Step 4: Enforce Strict 2-Cycle Pipeline Timing
Structure `title_screen.vhd` so every pixel takes **exactly 2 `clk_pix` edges**:
* **Cycle 1 (Address & Shape Eval):** Determine if `(pix_x, pix_y)` is inside the Title box, Subtitle box, Border, or Background. Drive `(char_code, row_idx)` into `font_rom` (which registers `row_bits` at the end of Cycle 1) and simultaneously register `glyph_x_s1`, `is_title_s1`, `is_sub_s1`, and `bg_rgb_s1`.
* **Cycle 2 (Pixel Compositing):** Check `pixel_on := row_bits(7 - to_integer(glyph_x_s1))`. Mux foreground text color (e.g., bright yellow/white for title, cyan when `blink_on = '1'` for prompt) over `bg_rgb_s1` and register directly into `rgb_out`.

### Step 5: Visual Verification via `.ppm` Testbench
1. Pull Member 3's `sim/tb_frame_ppm.vhd` and run 1 frame with `title_screen` connected.
2. Open the generated `frame.ppm` image and verify:
   * Spelling is exact (`"When yah Simulator"` and `"Click A Button to Start"`).
   * Characters are upright, non-mirrored, evenly spaced, and centered horizontally.
   * No 1-pixel wraparound artifacts at the right edge of the text boxes (which indicate a Cycle 1 / Cycle 2 misalignment).
3. **Done when:** `frame.ppm` looks crisp and clean, and Vivado synthesis reports `WNS > 0 ns`. Merge `feat/title-ui`.

---

## Member 3: Control FSM, Top-Level Integration & Simulation Lead

**Owned files:** `src/btn_sync_debounce.vhd`, `src/control_fsm.vhd`, `src/gpu_core.vhd`, `src/top_gpu.vhd`, `sim/tb_frame_ppm.vhd`  
**Critical path:** Build `sim/tb_frame_ppm.vhd` **first** (Day 1–2) so Members 2 and 4 can visually verify frames without touching hardware.

### Step 1: Build the `.ppm` Visual Frame-Dump Testbench (`sim/tb_frame_ppm.vhd`)
1. Use `std.textio.all` to open `"frame_out.ppm"` in write mode and emit the 3-line ASCII PPM header:
   ```text
   P3
   1280 720
   255
   ```
2. Generate a `clk_pix` toggle (`period = 13.474 ns`), hold `rst = '1'` for 10 cycles, then release.
3. Instantiate `gpu_core` (or any single renderer module during standalone testing).
4. On every rising edge of `clk_pix` where `vde_aligned = '1'`, write `integer(R) integer(G) integer(B)` to the file.
5. Count `frame_tick` pulses and stop simulation cleanly after 1 full frame (`assert false report "Frame dump complete" severity failure;`).
6. Commit `tb_frame_ppm.vhd` immediately so Members 2 and 4 can pull it.

### Step 2: Build Input Conditioning (`src/btn_sync_debounce.vhd`)
1. Add a generic `DEBOUNCE_MAX : integer := 1_500_000;` (`20.2 ms` at `74.219 MHz`). Override to `4` in simulation testbenches.
2. For each of `BTN0..3`:
   * **Stage 1 (Metastability guard):** 2-FF synchronizer (`btn_ff1 <= btn_raw; btn_ff2 <= btn_ff1;`).
   * **Stage 2 (Debouncer):** Counter increments while `btn_ff2 /= btn_clean`, resets to `0` if `btn_ff2 = btn_clean`. When counter hits `DEBOUNCE_MAX`, update `btn_clean <= btn_ff2`.
   * **Stage 3 (Edge detector):** `btn_pulse <= btn_clean and (not btn_clean_d1);` (guarantees exactly 1 `clk_pix` cycle pulse per human press).
3. For `SW0..3`: Pass through a 2-FF synchronizer only (no edge detect needed).

### Step 3: Build Master Control FSM (`src/control_fsm.vhd`)
1. Define state type: `type state_t is (S_TITLE, S_ANIM1, S_ANIM2, S_ANIM3, S_ANIM4);`
2. Implement synchronous transition rules on `clk_pix`:
   * If `rst = '1'` (`BTN3`): `state <= S_TITLE;`
   * Else if `btn2_pulse = '1'`: `state <= S_TITLE;` (highest priority navigation)
   * Else if `btn0_pulse = '1'`: `S_TITLE -> S_ANIM1`, `S_ANIM1 -> S_ANIM2`, `S_ANIM2 -> S_ANIM3`, `S_ANIM3 -> S_ANIM4`, `S_ANIM4 -> S_ANIM1`.
   * Else if `btn1_pulse = '1'`: `S_ANIM1 -> S_ANIM4`, `S_ANIM2 -> S_ANIM1`, `S_ANIM3 -> S_ANIM2`, `S_ANIM4 -> S_ANIM3` (no-op in `S_TITLE`).
3. Output `scene_sel (2 downto 0)`: `"000"` for `S_TITLE`, `"001"`..`"100"` for `S_ANIM1`..`S_ANIM4`.
4. Verify all state transitions and edge cases (simultaneous button presses, holding `BTN0` down for 1000 cycles) in a unit testbench.

### Step 4: Wire `gpu_core.vhd` and `top_gpu.vhd`
1. In `gpu_core.vhd`:
   * Instantiate `vtc_720p`, `btn_sync_debounce`, `control_fsm`, `title_screen`, and `anim_1`..`anim_4` (start with solid-color stub architectures for `anim_1..4` until Member 4 merges).
   * Register the final RGB multiplexer (adds +1 clock cycle):
     ```vhdl
     process(clk_pix) begin
       if rising_edge(clk_pix) then
         case scene_sel is
           when "000"  => rgb_final <= rgb_title;
           when "001"  => rgb_final <= rgb_anim1;
           when "010"  => rgb_final <= rgb_anim2;
           when "011"  => rgb_final <= rgb_anim3;
           when "100"  => rgb_final <= rgb_anim4;
           when others => rgb_final <= (others => '0');
         end case;
       end if;
     end process;
     ```
   * **Align sync signals with a 3-stage shift register** (2 cycles renderer + 1 cycle mux = 3 cycles total):
     ```vhdl
     hsync_sr <= hsync_sr(1 downto 0) & hsync_raw;
     vsync_sr <= vsync_sr(1 downto 0) & vsync_raw;
     vde_sr   <= vde_sr(1 downto 0)   & vde_raw;
     ```
     Output `hsync_sr(2)`, `vsync_sr(2)`, `vde_sr(2)` alongside `rgb_final`.
2. In `top_gpu.vhd`:
   * Instantiate `clk_wiz_0` (MMCM), `gpu_core`, and `hdmi_tx`.
   * Drive `led(3) <= mmcm_locked;` and `led(2 downto 0) <= std_logic_vector(scene_sel);` for instant visual board debugging.

### Step 5: Integration & Timing Sign-Off (Gates 2–4)
1. Merge Member 1 + Member 2 + Member 3 first (Gate 2) and test on the Zybo + TV using solid-color animation stubs.
2. Pull Member 4's `anim_1..4` one by one (Gate 3). After full implementation, inspect Vivado **Report Timing Summary** (`WNS > 0 ns`, `TNS = 0`) and **Report Utilization** (verify LUTs < 80%, DSPs < 80%, BRAM < 80%).

---

## Member 4: Algorithmic Animation Engine (All 4 Scenes)

**Owned files:** `tools/preview_anim.py`, `tools/gen_luts.py`, `src/anim_pkg.vhd`, `src/anim_1.vhd`, `src/anim_2.vhd`, `src/anim_3.vhd`, `src/anim_4.vhd`  
**Rule:** Prototype every single equation in integer Python first. Never invent math directly inside Vivado.

### Step 1: Build the Hardware-Native Python Sandbox (`tools/preview_anim.py`)
1. Write a Python script (`numpy` + `matplotlib` or `pygame`) that renders a `320×180` integer grid (`xs` in `0..319`, `ys` in `0..179`) at 60 FPS using an integer `t_frame`.
2. Enforce strict RTL parity rules inside your Python render loop:
   * Only use `+`, `-`, `<<`, `>>`, `&`, `|`, `^`, `abs()`, comparisons, integer multiplications (`dx * dx`), and 256-entry integer arrays (`SIN_LUT[i & 0xFF]`).
   * **Zero** `float`, `math.sin/sqrt` in the pixel loop, or `/` `%` by non-powers of 2.
3. Iterate visually in Python until all 4 animations look distinct, smooth, and responsive to `SW2` (palette swap) and `SW3` (effect variant).

### Step 2: Write the LUT Generator (`tools/gen_luts.py` → `src/anim_pkg.vhd`)
1. Generate `src/anim_pkg.vhd` automatically from Python containing:
   * `SIN_LUT`: 256-entry `unsigned(7 downto 0)` full-wave sine (`0..255`).
   * `RECIP_LUT`: 256-entry `unsigned(11 downto 0)` inverse depth table `round(4096 / (y + 8))` for 3D perspective floor projection without hardware division.
   * `PALETTE_A` and `PALETTE_B`: 256-entry `std_logic_vector(23 downto 0)` RGB color ramps (e.g., Cyber Neon vs. Synthwave Sunset) so `SW2` swaps vibrant color grading cleanly in 1 cycle.

### Step 3: Implement the 4 Animations Using `anim_base_template`
Copy the 2-cycle template from `AGENTS.md` for each file and implement one animation at a time:

1. **`src/anim_1.vhd` — Multi-Wave Sine Plasma:**
   * **Stage 1:** Compute `v1 := SIN_LUT((xs + t) mod 256)`, `v2 := SIN_LUT((ys - t) mod 256)`, `v3 := SIN_LUT((xs + ys + t) mod 256)` (using 8-bit unsigned wraparound—no actual `mod`). Register `color_idx <= (v1 + v2 + v3)` truncated/shifted to 8 bits. `SW3` flips wave signs/frequency (`xs*2`).
   * **Stage 2:** Look up `PALETTE_A(color_idx)` or `PALETTE_B(color_idx)` based on `pal_s1` → `rgb_out`.
2. **`src/anim_2.vhd` — 3D Synthwave Perspective Grid:**
   * **Stage 1:** Split screen at horizon `ys = 75`. Above horizon: sunset gradient + horizontal sun stripes. Below horizon: `dy := ys - 75`, look up `z := RECIP_LUT(dy)` (depth), compute `u := (signed(xs - 160) * signed(z)) >> 7` (uses 1 DSP slice) and `v := z + (t_frame << 2)`. Check grid lines via `u(4 downto 0) < 2 or v(4 downto 0) < 2`. Register grid/sky flags + depth. `SW3` toggles checkerboard fill vs. wireframe grid.
   * **Stage 2:** Map sky gradient / neon grid line / ground tint to `rgb_out` using `pal_s1`.
3. **`src/anim_3.vhd` — Dual-Source Interference Ripples:**
   * **Frame Update (`frame_tick`):** Move two emitter centers `(cx1, cy1)` and `(cx2, cy2)` along Lissajous paths using `SIN_LUT(t_frame)`.
   * **Stage 1:** Compute signed offsets `dx1 := xs - cx1`, `dy1 := ys - cy1`, and squared distances `d1 := dx1*dx1 + dy1*dy1` (2 DSP slices) and `d2 := dx2*dx2 + dy2*dy2` (2 DSP slices). Register `idx1 <= d1(13 downto 6) - t_frame(7 downto 0)` and `idx2 <= d2(13 downto 6) - t_frame(7 downto 0)`. (`SW3` switches single vs. dual interference or inward vs. outward wave).
   * **Stage 2:** Sum `SIN_LUT(idx1) + SIN_LUT(idx2)` and map top 8 bits to `rgb_out` via palette.
4. **`src/anim_4.vhd` — 3-Layer Parallax Starfield + Bouncing Geometry:**
   * **Frame Update (`frame_tick`):** Update bouncing box position `(bx, by)` and velocities `(vx, vy)` with boundary bounce checks (`0..319`, `0..179`), incrementing a `bounce_color` counter on every wall hit.
   * **Stage 1:** Compute deterministic per-row star hash from `ys` (e.g., `(ys * 73) xor (ys * 151)` — zero BRAM, pure integer hash) and check 3 parallax layers scrolling at `t_frame`, `t_frame >> 1`, and `t_frame >> 2`. Simultaneously check if `(xs, ys)` lies inside the bouncing shape (square or diamond via `abs(xs - bx) + abs(ys - by) < 24`, toggled by `SW3`). Register layer hit flags.
   * **Stage 2:** Priority-composite Bouncing Shape > Fast Bright Stars > Mid Stars > Slow Dim Stars > Deep Space Background into `rgb_out`.

### Step 4: Verify Every Animation Locally Before Merging
1. Run each `anim_X.vhd` individually through Member 3's `sim/tb_frame_ppm.vhd` and inspect the `.ppm` frame against your Python preview.
2. Run Vivado **Synthesis** on each module individually and verify:
   * Zero inferred latches (`Synth 8-327` warnings = 0).
   * Exact 2-cycle latency (no extra accidental registers or combinational bypasses).
   * Fits timing cleanly at `74.25 MHz` (`13.47 ns`).
3. **Done when:** All 4 `.ppm` dumps match Python prototypes, `SW0–SW3` work in simulation, and Member 3 merges `feat/animations` with `WNS > 0 ns`.