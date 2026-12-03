# Alternative Architecture Plan: 4-Lane Programmable SIMD Shader GPU

This document proposes upgrading the Zybo Z7-10 project from **hardwired VHDL animation modules** ([PLAN-FINPRO-DSG.md](PLAN-FINPRO-DSG.md)) to a **true programmable 4-Lane 16-Bit SIMD Shader GPU** with a custom Instruction Set Architecture (ISA), Python assembler, and real-time `1280×720 @ 60 Hz` HDMI output.

> **Zero Wasted Work for Member 1:** `constraints/zybo_z7_10.xdc`, `src/vtc_720p.vhd`, `src/tmds_encoder.vhd`, and `src/hdmi_tx.vhd` remain **100% unchanged**.

---

## 1. Architectural Concept: How a True SIMD GPU Fits on Zybo Z7-10

A full `1280×720` 24-bit framebuffer (`22.1 Mb`) exceeds the Zybo Z7-10's `2.1 Mb` Block RAM (`BRAM`) by `10×`. Instead, we exploit the `4×` upscale from logical **`320×180`** to physical **`1280×720`** using a **Ping-Pong Scanline Buffer**:

1. **Scanline Time Budget (`6,600` clocks per logical row):**
   * Each logical row `ys` (`0..179`) is repeated across **4 consecutive 720p scanlines** (`4 × 1650 = 6,600` `clk_pix` cycles).
   * While HDMI scans out **Line Buffer A** (`320 × 24-bit RGB`) 4 times, the **4-Lane SIMD Core** renders the *next* logical row `ys + 1` into **Line Buffer B**.
2. **4-Lane Lockstep SIMD Execution:**
   * A row of `320` pixels is divided into **`80` pixel-quads** (`4` adjacent pixels per quad: `x+0, x+1, x+2, x+3`).
   * **One Control/Decode Unit** fetches a `32-bit` instruction from `program_rom` and broadcasts it to **4 parallel `simd_lane` ALUs** simultaneously.
   * At the end of the shader (`OUTP`), all 4 lanes write `4 × 24-bit = 96 bits` into the Ping-Pong Line Buffer in **1 clock cycle**.
3. **Zero-Hazard Single-Cycle Pipeline:**
   * `program_rom` (`4 shaders × 64 instructions = 256 × 32-bit` = `1 KB`) fits in fast **Distributed LUT-ROM** (combinational read).
   * Every instruction executes in **1 `clk_pix` cycle (`13.47 ns`)**—eliminating pipeline forwarding, stall logic, and RAW data hazards.
   * **Performance:** `80 quads × 64 max instructions = 5,120 clocks` `< 6,600 available clocks` → **guaranteed locked `60.00 FPS`** in full 24-bit TrueColor using **< 2% of FPGA BRAM**!

```text
                        ┌──────────────────────┐
                        │  program_rom (256x32)│ (4 Shaders x 64 Insts)
                        └──────────┬───────────┘
                                   │ 32-bit Instruction (Broadcast)
                    ┌──────────────┴──────────────┐
                    ▼      Control & Decode       ▼
        ┌───────────┬─────────────┬───────────────┬───────────┐
        ▼           ▼             ▼               ▼           │
   ┌─────────┐ ┌─────────┐   ┌─────────┐     ┌─────────┐      │
   │ Lane 0  │ │ Lane 1  │   │ Lane 2  │     │ Lane 3  │   Shared
   │ x = 4q+0│ │ x = 4q+1│   │ x = 4q+2│     │ x = 4q+3│   SIN_LUT /
   │ R0..R15 │ │ R0..R15 │   │ R0..R15 │     │ R0..R15 │   RECIP_LUT /
   │ ALU+DSP │ │ ALU+DSP │   │ ALU+DSP │     │ ALU+DSP │   PALETTE_A/B
   └────┬────┘ └────┬────┘   └────┬────┘     └────┬────┘
        └───────────┴──────┬──────┴───────────────┘
                           │ 96-bit Quad RGB Write (1 clk)
                           ▼
             ┌───────────────────────────┐
             │ Ping-Pong Scanline Buffer │ (2 x 80 x 96-bit SDP RAM)
             └─────────────┬─────────────┘
                           │ 24-bit RGB @ 74.25 MHz (4x H/V Upscale)
                           ▼
             ┌───────────────────────────┐
             │  HUD/Title Mux -> hdmi_tx │ -> 1280x720 @ 60Hz HDMI
             └───────────────────────────┘
```

---

## 2. Custom 32-Bit SIMD Instruction Set (`16` Opcodes)

Fixed-width `32-bit` encoding keeps VHDL decoding trivial (pure bit-slicing, zero variable-length fields):

```text
 31    28 27    24 23    20 19    16 15                             0
┌────────┬────────┬────────┬────────┬────────────────────────────────┐
│ opcode │   rd   │  rs1   │  rs2   │             imm16              │
│ (4 b)  │ (4 b)  │ (4 b)  │ (4 b)  │       (16-bit signed)          │
└────────┴────────┴────────┴────────┴────────────────────────────────┘
```

### Per-Lane Vector Register File (`16 × 16-bit signed` + `1-bit` Predicate `P`)
* `R0` (`VX`, read-only): Lane X coordinate (`4*quad + lane_id`, i.e., `+0, +1, +2, +3`)
* `R1` (`VY`, read-only): Current logical row Y (`0..179`, broadcast)
* `R2` (`VT`, read-only): Frame counter `t_frame` (60 Hz, respects `SW0` pause & `SW1` speed)
* `R3` (`VSW`, read-only): Switch state `sw_mod(3 downto 0)` (`SW2` = palette, `SW3` = variant)
* `R4` (`VZERO`, read-only): Constant `0`
* `R5..R15` (read/write): 11 per-lane `16-bit` general-purpose shader registers
* `P` (`1-bit` per lane): Per-lane comparison flag enabling branchless `if/else` across lanes via `SEL`

### Instruction Table

| Opcode | Mnemonic | Operation (Executed Across All 4 Lanes in Parallel) |
| :--- | :--- | :--- |
| `0x0` | `NOP` | No operation |
| `0x1` | `LDI rd, imm16` | `rd <= imm16` |
| `0x2` | `ADD rd, rs1, rs2` | `rd <= rs1 + rs2` |
| `0x3` | `ADDI rd, rs1, imm16` | `rd <= rs1 + imm16` |
| `0x4` | `SUB rd, rs1, rs2` | `rd <= rs1 - rs2` |
| `0x5` | `MUL rd, rs1, rs2` | `rd <= (rs1 * rs2)[15:0]` *(uses 1 DSP48E1 per lane = 4 DSPs total)* |
| `0x6` | `MULS rd, rs1, rs2` | Fixed-point scaled multiply: `rd <= (rs1 * rs2)[22:7]` *(for 3D perspective)* |
| `0x7` | `SHL rd, rs1, imm4` | `rd <= shift_left(rs1, imm16[3:0])` |
| `0x8` | `SRA rd, rs1, imm4` | `rd <= shift_right(signed(rs1), imm16[3:0])` |
| `0x9` | `AND rd, rs1, rs2` | `rd <= rs1 and rs2` |
| `0xA` | `XOR rd, rs1, rs2` | `rd <= rs1 xor rs2` |
| `0xB` | `ABS rd, rs1` | `rd <= abs(rs1)` |
| `0xC` | `SIN rd, rs1` | `rd <= x"00" & SIN_LUT(rs1[7:0])` |
| `0xD` | `RCP rd, rs1` | `rd <= "0000" & RECIP_LUT(rs1[7:0])` *(1/y depth table, zero division)* |
| `0xE` | `CMP cond, rs1, rs2` | Per-lane flag `P <= '1'` (`cond=0`: `rs1 < rs2`, `cond=1`: `rs1 = rs2`, `cond=2`: `(rs1 & rs2) /= 0`) |
| `0xF` | `SEL / OUTP` | `imm16[0]=0` (`SEL`): `rd <= rs1 when P='1' else rs2`; `imm16[0]=1` (`OUTP`): map `rs1[7:0]` via `PALETTE_A/B` (or direct RGB `rs1,rs2,rd`), write 4 pixels to Line Buffer, finish quad! |

### Example Shader in Your Custom Assembly (`shaders/s1_plasma.asm` — 12 Instructions!)
```asm
; Multi-Wave Sine Plasma running on 4 SIMD pixel lanes simultaneously
; Inputs: R0=VX (x+0..3), R1=VY (y), R2=VT (t_frame), R3=VSW
LDI  R5, 8          ; R5 = bitmask for SW3 check (bit 3)
CMP  2,  R3, R5     ; P = 1 if (VSW & 8) != 0
SHL  R6, R0, 1      ; R6 = 2 * VX (high-frequency variant)
SEL  R6, R6, R0     ; R6 = (SW3 ? 2*VX : VX)
ADD  R7, R6, R2     ; idx1 = x' + t
SIN  R7, R7         ; v1 = SIN_LUT(idx1 & 0xFF)
SUB  R8, R1, R2     ; idx2 = y - t
SIN  R8, R8         ; v2 = SIN_LUT(idx2 & 0xFF)
ADD  R9, R6, R1     ; x' + y
ADD  R9, R9, R2     ; idx3 = x' + y + t
SIN  R9, R9         ; v3 = SIN_LUT(idx3 & 0xFF)
ADD  R7, R7, R8     ; v1 + v2
ADD  R7, R7, R9     ; sum = v1 + v2 + v3
SRA  R7, R7, 2      ; normalize to 8-bit palette index
OUTP R7             ; Lookup PALETTE_A/B across all 4 lanes, write 96b to LineBuf, next quad!
```

---

## 3. 4-Person Parallel Execution Breakdown

### Member 1: Display Backend & Scanline Ping-Pong Buffer (`feat/hdmi-phy`)
**Owned files:** `constraints/zybo_z7_10.xdc`, `src/vtc_720p.vhd`, `src/tmds_encoder.vhd`, `src/hdmi_tx.vhd`, `src/line_buf_pingpong.vhd`
1. **Steps 1–6 (Identical to original plan):** Bring up `720p60` HDMI on the Zybo Z7-10 with red/blue stripes (Gate 1).
2. **Step 7 (New — ~80 lines of VHDL):** Build `src/line_buf_pingpong.vhd`:
   * Two `80 × 96-bit` dual-port RAM banks (`bank_a`, `bank_b`), toggled every 4 scanlines (`ys` change).
   * **SIMD Write Port:** Writes `rgb_quad(95 downto 0)` at `quad_addr (0..79)` when `quad_we = '1'`.
   * **HDMI Read Port:** Reads `quad_addr = pix_x(10 downto 4)` and muxes `1` of the `4` pixels via `pix_x(3 downto 2)` (`4×` horizontal upscale) with `1`-cycle registered latency.

### Member 2: Title Screen UI & Live GPU Telemetry HUD (`feat/title-hud`)
**Owned files:** `src/font_rom.vhd`, `src/title_screen.vhd`, `src/hud_overlay.vhd`
1. **Steps 1–4 (Identical to original plan):** Build `font_rom.vhd` (`8×8` ASCII) and `title_screen.vhd` (`"When yah Simulator"` + blinking `"Click A Button to Start"`).
2. **Step 5 (New SIMD Showcase Feature):** Build a lightweight `hud_overlay.vhd` (`2×` scale `16×16` text banner in the top-left corner during active shaders, toggleable or always-on) displaying live GPU status, e.g.:
   * `"SIMD4 GPU | SHADER 1: PLASMA"` / `"SHADER 2: SYNTHGRID"` + `"PAUSED"` or `"TURBO"` indicator from `sw_mod(1 downto 0)`.
   * Proves on screen during your live demo that a single hardware processor is switching programs!

### Member 3: 4-Lane SIMD Processor Core, FSM & PPM Testbench (`feat/simd-core`)
**Owned files:** `src/simd_lane.vhd`, `src/simd_core.vhd`, `src/btn_sync_debounce.vhd`, `src/control_fsm.vhd`, `src/gpu_core.vhd`, `src/top_gpu.vhd`, `sim/tb_frame_ppm.vhd`
1. **Step 1:** Build `sim/tb_frame_ppm.vhd` (dumps `1280×720` `.ppm` image) + `btn_sync_debounce.vhd` + `control_fsm.vhd`.
2. **Step 2:** Build `src/simd_lane.vhd` (~120 lines):
   * `16 × 16-bit` register array, `1-bit` predicate `P`, and 1-cycle combinational ALU (`ADD`, `SUB`, `MUL`, `MULS`, `SHL`, `SRA`, `AND`, `XOR`, `ABS`, `CMP`, `SEL`).
3. **Step 3:** Build `src/simd_core.vhd` (~150 lines):
   * Row trigger FSM: starts rendering logical row `next_ys` whenever `pix_y` enters a new 4-line block (starting pre-render for `ys = 0` at `pix_y = 746` during V-blank).
   * Loops `quad_idx` from `0` to `79`, stepping `pc` (`0..63`) from `program_rom(shader_sel & pc)` until `OUTP` fires, then pulses `quad_we <= '1'` into `line_buf_pingpong`.
   * Instantiates `4× simd_lane` via `gen_lanes : for i in 0 to 3 generate`.
4. **Step 4:** Wire `gpu_core.vhd` (`vtc_720p` + `simd_core` + `line_buf_pingpong` + `title_screen` + `hud_overlay`) and `top_gpu.vhd`.

### Member 4: Custom Assembler, Python SIMD Emulator & 4 Shaders (`feat/isa-shaders`)
**Owned files:** `tools/simd_emu.py`, `tools/asm.py`, `src/lut_pkg.vhd`, `src/program_rom.vhd`, `shaders/s1_plasma.asm` .. `shaders/s4_starfield.asm`
1. **Step 1 (`tools/asm.py`):** Write a ~120-line Python assembler that parses `.asm` files, checks the `<= 64` instruction limit, and auto-generates `src/program_rom.vhd` (`256 × 32-bit` VHDL constant array) + `src/lut_pkg.vhd` (`SIN_LUT`, `RECIP_LUT`, `PALETTE_A`, `PALETTE_B`).
2. **Step 2 (`tools/simd_emu.py`):** Write a bit-exact Python 4-lane SIMD instruction interpreter that executes the assembled machine code at `320×180` in a live window—guaranteeing 100% parity with Member 3's VHDL `simd_lane.vhd`.
3. **Step 3 (`shaders/*.asm`):** Author the 4 assembly shaders (`<= 64` instructions each):
   * `s1_plasma.asm` — Multi-Wave Sine Plasma
   * `s2_synthwave.asm` — 3D Perspective Grid (`RCP` + `MULS` + `CMP`/`SEL` horizon split)
   * `s3_ripples.asm` — Dual-Source Interference Ripples (`MUL` squared distance + `SIN`)
   * `s4_starfield.asm` — 3-Layer Hash Starfield (`XOR`/`MUL` row hash + bouncing diamond via `ABS` + `CMP`/`SEL`)

---

## 4. Side-by-Side Comparison: Hardwired Plan vs. 4-Lane SIMD GPU Plan

| Criterion | Original Plan ([PLAN-FINPRO-DSG.md](PLAN-FINPRO-DSG.md)) | SIMD GPU Plan (`PLAN-FINPRO-SIMD-GPU.md`) |
| :--- | :--- | :--- |
| **True Architecture Classification** | Hardwired streaming pixel accelerator (5 fixed circuits) | **True 4-Lane SIMD Vector Processor** (Custom ISA + Assembler + ROM) |
| **Academic / Grading Impression** | Strong FPGA video/DSP project | **Standout computer-architecture + GPU design project** |
| **Member 1 Impact** | `vtc_720p` + `tmds` + `hdmi_tx` | **Same** + 1 small Dual-Port Scanline RAM (`~80` lines VHDL) |
| **Member 2 Impact** | Title Screen + Font ROM | **Same** + optional HUD text banner over shaders |
| **Member 3 Impact** | Simple mux + debounce + FSM *(lightest RTL)* | Builds `simd_lane` + `simd_core` *(more rewarding, moderate RTL)* |
| **Member 4 Impact** | Writes Python math **and** rewrites it 4× in VHDL | Writes Python assembler/emulator + **4 short `.asm` files** (zero repetitive VHDL!) |
| **Estimated Z7-10 LUT Usage** | ~1,800 LUTs (~10%) | ~2,400 LUTs (~14%) |
| **Estimated Z7-10 DSP Usage** | ~5 DSPs (6%) | **Exact 4 DSPs** (5% — 1 per SIMD lane, shared by all shaders!) |
| **Estimated Z7-10 BRAM Usage** | 1 BRAM (3%) | **2 BRAMs** (6% — Font ROM + Ping-Pong Scanline Buffer) |
| **Timing Closure (`74.25 MHz`)** | Very easy (`2`-stage pipeline) | Easy (`13.47 ns` clock period easily fits 16-bit ALU/DSP; can add 1 pipeline stage if needed) |
| **Primary Engineering Risk** | Very low (scenes are independent; 1 broken scene doesn't break others) | Medium (if `simd_core` has an opcode bug, shaders fail until fixed—mitigated by bit-exact `simd_emu.py` + `tb_frame_ppm.vhd`) |

---

## 5. Recommendation for Choosing Between the Two

* **Choose [PLAN-FINPRO-DSG.md](PLAN-FINPRO-DSG.md) (Hardwired)** if your deadline is very tight (< 1–2 weeks) and you want **maximum fault isolation** where Member 4's scenes cannot be blocked by Member 3's core.
* **Choose `PLAN-FINPRO-SIMD-GPU.md` (4-Lane SIMD GPU)** if you have **2+ weeks** and want to genuinely tell your lecturer/examiners: *"We designed a custom 32-bit GPU instruction set, wrote our own assembler and emulator in Python, and built a 4-lane parallel SIMD vector processor on the Zynq-7010 rendering real-time 720p60 shaders."*
