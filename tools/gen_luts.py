#!/usr/bin/env python3
"""Generates src/anim_pkg.vhd with 256-entry SIN_LUT, RECIP_LUT, PALETTE_A, and PALETTE_B."""

import math
from pathlib import Path


def generate_sin_lut() -> list[int]:
    # Full-wave unsigned sine mapped to 0..255
    return [int(round((math.sin(2.0 * math.pi * i / 256.0) + 1.0) * 127.5)) for i in range(256)]


def generate_recip_lut() -> list[int]:
    # 12-bit unsigned inverse perspective depth: round(4096 / (y + 8)), clamped to 4095
    return [min(4095, int(round(4096.0 / (y + 8)))) for y in range(256)]


def lerp_rgb(c0: tuple[int, int, int], c1: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    return (
        int(round(c0[0] + (c1[0] - c0[0]) * t)),
        int(round(c0[1] + (c1[1] - c0[1]) * t)),
        int(round(c0[2] + (c1[2] - c0[2]) * t)),
    )


def build_gradient(stops: list[tuple[float, tuple[int, int, int]]]) -> list[int]:
    palette = []
    for i in range(256):
        pos = i / 255.0
        for s_idx in range(len(stops) - 1):
            p0, c0 = stops[s_idx]
            p1, c1 = stops[s_idx + 1]
            if p0 <= pos <= p1:
                local_t = (pos - p0) / (p1 - p0) if p1 > p0 else 0.0
                r, g, b = lerp_rgb(c0, c1, local_t)
                palette.append((r << 16) | (g << 8) | b)
                break
    return palette


def format_vhdl_array(name: str, type_name: str, values: list[int], fmt: str, per_line: int = 8) -> str:
    lines = [f"    constant {name} : {type_name} := ("]
    for i in range(0, len(values), per_line):
        chunk = ", ".join(fmt.format(v) for v in values[i : i + per_line])
        suffix = "," if i + per_line < len(values) else ""
        lines.append(f"        {chunk}{suffix}")
    lines.append("    );")
    return "\n".join(lines)


def main() -> None:
    sin_lut = generate_sin_lut()
    recip_lut = generate_recip_lut()

    # PALETTE_A: Cyber Neon (Deep Indigo -> Electric Cyan -> Emerald -> Hot Magenta -> White)
    palette_a = build_gradient([
        (0.00, (8, 10, 36)),
        (0.25, (0, 140, 255)),
        (0.50, (0, 255, 190)),
        (0.75, (255, 30, 170)),
        (1.00, (255, 250, 255)),
    ])

    # PALETTE_B: Synthwave Sunset (Midnight Purple -> Crimson -> Tangerine -> Solar Gold -> Cream)
    palette_b = build_gradient([
        (0.00, (18, 4, 42)),
        (0.28, (165, 18, 95)),
        (0.55, (255, 78, 32)),
        (0.82, (255, 205, 45)),
        (1.00, (255, 252, 220)),
    ])

    vhdl = f"""library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package anim_pkg is
    type lut8_t  is array (0 to 255) of unsigned(7 downto 0);
    type lut12_t is array (0 to 255) of unsigned(11 downto 0);
    type pal24_t is array (0 to 255) of std_logic_vector(23 downto 0);

{format_vhdl_array("SIN_LUT", "lut8_t", sin_lut, 'x"{:02X}"', 16)}

{format_vhdl_array("RECIP_LUT", "lut12_t", recip_lut, 'x"{:03X}"', 12)}

{format_vhdl_array("PALETTE_A", "pal24_t", palette_a, 'x"{:06X}"', 8)}

{format_vhdl_array("PALETTE_B", "pal24_t", palette_b, 'x"{:06X}"', 8)}
end package anim_pkg;
"""

    out_path = Path(__file__).resolve().parent.parent / "src" / "anim_pkg.vhd"
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(vhdl, encoding="utf-8")
    print(f"Generated {out_path} ({len(sin_lut)} LUT entries, 2x256 RGB palettes).")


if __name__ == "__main__":
    main()