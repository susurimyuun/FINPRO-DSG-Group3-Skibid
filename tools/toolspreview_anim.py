#!/usr/bin/env python3
"""Hardware-native 320x180 integer sandbox matching anim_1.vhd through anim_4.vhd."""

import numpy as np
import pygame
from gen_luts import build_gradient, generate_recip_lut, generate_sin_lut

W, H = 320, 180
SCALE = 4

SIN_LUT = np.array(generate_sin_lut(), dtype=np.int32)
RECIP_LUT = np.array(generate_recip_lut(), dtype=np.int32)

PAL_A_INT = build_gradient([
    (0.00, (8, 10, 36)),
    (0.25, (0, 140, 255)),
    (0.50, (0, 255, 190)),
    (0.75, (255, 30, 170)),
    (1.00, (255, 250, 255)),
])
PAL_B_INT = build_gradient([
    (0.00, (18, 4, 42)),
    (0.28, (165, 18, 95)),
    (0.55, (255, 78, 32)),
    (0.82, (255, 205, 45)),
    (1.00, (255, 252, 220)),
])


def to_rgb_array(pal_int: list[int]) -> np.ndarray:
    arr = np.zeros((256, 3), dtype=np.uint8)
    for i, val in enumerate(pal_int):
        arr[i, 0] = (val >> 16) & 0xFF
        arr[i, 1] = (val >> 8) & 0xFF
        arr[i, 2] = val & 0xFF
    return arr


PAL_A = to_rgb_array(PAL_A_INT)
PAL_B = to_rgb_array(PAL_B_INT)

XS, YS = np.meshgrid(np.arange(W, dtype=np.int32), np.arange(H, dtype=np.int32))


def render_anim_1(t_frame: int, sw3: bool, pal: np.ndarray) -> np.ndarray:
    t8 = t_frame & 0xFF
    if not sw3:
        a1 = (XS + t8) & 0xFF
        a2 = (YS - t8) & 0xFF
        a3 = (XS + YS + t8) & 0xFF
    else:
        a1 = ((XS << 1) - t8) & 0xFF
        a2 = ((YS << 1) + t8) & 0xFF
        a3 = (XS - YS + t8) & 0xFF

    v1 = SIN_LUT[a1]
    v2 = SIN_LUT[a2]
    v3 = SIN_LUT[a3]
    color_idx = ((v1 + v2 + v3) >> 1) & 0xFF
    return pal[color_idx]


def render_anim_2(t_frame: int, sw3: bool, pal: np.ndarray) -> np.ndarray:
    t8 = t_frame & 0xFF
    idx = np.zeros((H, W), dtype=np.int32)

    sky_mask = YS < 75
    sdx = XS - 160
    sdy = YS - 52
    sun_r2 = sdx * sdx + sdy * sdy
    sun_disc = sky_mask & (sun_r2 < 1225) & ~((YS > 46) & ((YS & 3) == 0))

    idx[sky_mask] = (YS[sky_mask] + 10) & 0xFF
    idx[sun_disc] = ((YS[sun_disc] << 1) + 40) & 0xFF

    gnd_mask = ~sky_mask
    dy = YS[gnd_mask] - 75
    z = RECIP_LUT[dy]
    u = ((XS[gnd_mask] - 160) * z) >> 7
    v = (z & 0xFF) + (t8 << 2)
    depth = (z >> 4) & 0xFF

    grid_line = ((u & 0x1F) < 2) | ((v & 0x1F) < 2)
    checker = (((u >> 5) ^ (v >> 5)) & 1) == 1

    gnd_idx = depth >> 2
    if sw3:
        gnd_idx = np.where(checker, np.minimum(220, 40 + (depth >> 1)), gnd_idx)
    gnd_idx = np.where(grid_line, np.minimum(255, 96 + depth), gnd_idx)

    idx[gnd_mask] = gnd_idx & 0xFF
    return pal[idx]


def render_anim_3(t_frame: int, sw3: bool, pal: np.ndarray) -> np.ndarray:
    t8 = t_frame & 0xFF
    cx1 = 64 + ((SIN_LUT[t8] * 192) >> 8)
    cy1 = 36 + ((SIN_LUT[(t8 + 64) & 0xFF] * 108) >> 8)
    cx2 = 64 + ((SIN_LUT[(t8 + 128) & 0xFF] * 192) >> 8)
    cy2 = 36 + ((SIN_LUT[(t8 * 2) & 0xFF] * 108) >> 8)

    dx1, dy1 = XS - cx1, YS - cy1
    dx2, dy2 = XS - cx2, YS - cy2
    d1 = dx1 * dx1 + dy1 * dy1
    d2 = dx2 * dx2 + dy2 * dy2

    if not sw3:
        idx1 = ((d1 >> 5) - t8) & 0xFF
        idx2 = ((d2 >> 5) - t8) & 0xFF
    else:
        idx1 = ((d1 >> 5) + t8) & 0xFF
        idx2 = ((d2 >> 4) - (t8 << 1)) & 0xFF

    mix = ((SIN_LUT[idx1] + SIN_LUT[idx2]) >> 1) & 0xFF
    return pal[mix]


class BouncerState:
    def __init__(self) -> None:
        self.bx = 160
        self.by = 90
        self.vx = 2
        self.vy = 1
        self.col = 180

    def step(self) -> None:
        nx = self.bx + self.vx
        ny = self.by + self.vy
        hit = False
        if nx <= 24 or nx >= W - 25:
            self.vx = -self.vx
            hit = True
        else:
            self.bx = nx
        if ny <= 24 or ny >= H - 25:
            self.vy = -self.vy
            hit = True
        else:
            self.by = ny
        if hit:
            self.col = (self.col + 37) & 0xFF


def render_anim_4(t_frame: int, sw3: bool, pal: np.ndarray, bouncer: BouncerState) -> np.ndarray:
    row_hash = ((YS * 73) ^ (YS * 151)) & 0xFFFF

    star_fast = (((XS + t_frame + (row_hash & 0x7F)) & 0x7F) == 0) & (((row_hash >> 7) & 1) == 1)
    star_mid = (((XS + (t_frame >> 1) + ((row_hash >> 3) & 0x7F)) & 0x7F) == 0) & (((row_hash >> 10) & 1) == 1)
    star_slow = (((XS + (t_frame >> 2) + ((row_hash >> 6) & 0x7F)) & 0x7F) == 0)

    adx = np.abs(XS - bouncer.bx)
    ady = np.abs(YS - bouncer.by)
    if not sw3:
        dist = adx + ady
        shape_hit = dist < 24
        shape_edge = shape_hit & (dist >= 19)
    else:
        shape_hit = (adx < 20) & (ady < 20)
        shape_edge = shape_hit & ((adx >= 16) | (ady >= 16))

    idx = np.full((H, W), 4, dtype=np.int32)
    idx[star_slow] = 64
    idx[star_mid] = 136
    idx[star_fast] = 224
    idx[shape_hit] = bouncer.col
    idx[shape_edge] = 252
    return pal[idx]


def main() -> None:
    pygame.init()
    screen = pygame.display.set_mode((W * SCALE, H * SCALE))
    clock = pygame.time.Clock()

    scene = 1
    sw0_pause = False
    sw1_fast = False
    sw2_pal = False
    sw3_var = False
    t_frame = 0
    bouncer = BouncerState()

    running = True
    while running:
        for event in pygame.event.get():
            if event.type == pygame.QUIT:
                running = False
            elif event.type == pygame.KEYDOWN:
                if event.key == pygame.K_1:
                    scene = 1
                elif event.key == pygame.K_2:
                    scene = 2
                elif event.key == pygame.K_3:
                    scene = 3
                elif event.key == pygame.K_4:
                    scene = 4
                elif event.key == pygame.K_p:
                    sw0_pause = not sw0_pause
                elif event.key == pygame.K_f:
                    sw1_fast = not sw1_fast
                elif event.key == pygame.K_c:
                    sw2_pal = not sw2_pal
                elif event.key == pygame.K_v:
                    sw3_var = not sw3_var

        if not sw0_pause:
            steps = 2 if sw1_fast else 1
            for _ in range(steps):
                t_frame = (t_frame + 1) & 0xFFFF
                bouncer.step()

        pal = PAL_B if sw2_pal else PAL_A
        if scene == 1:
            frame = render_anim_1(t_frame, sw3_var, pal)
        elif scene == 2:
            frame = render_anim_2(t_frame, sw3_var, pal)
        elif scene == 3:
            frame = render_anim_3(t_frame, sw3_var, pal)
        else:
            frame = render_anim_4(t_frame, sw3_var, pal, bouncer)

        surf = pygame.surfarray.make_surface(np.transpose(frame, (1, 0, 2)))
        pygame.transform.scale(surf, (W * SCALE, H * SCALE), screen)
        pygame.display.set_caption(
            f"Scene {scene} | SW0(Pause)={int(sw0_pause)} SW1(2x)={int(sw1_fast)} "
            f"SW2(Pal)={int(sw2_pal)} SW3(Var)={int(sw3_var)}"
        )
        pygame.display.flip()
        clock.tick(60)

    pygame.quit()


if __name__ == "__main__":
    main()