#!/usr/bin/env python3
"""
pixel_forge.py — Industrial Tactical Pixel Art Generator (DESIGN.md v1.2)
Generates multi-layer RGBA8 Nearest-Neighbor pixel art sprites:
  - <id>_idle.png      (Base Hull with 315-deg 4-tier lighting, bevels, seams, rivets)
  - <id>_active.png    (Active Hull state)
  - <id>_top.png       (Animated rotor / drill / core cap)
  - <id>_turret.png    (Rotating turret barrel pointing East +X)
  - <id>_emissive.png  (100% transparent background, HDR glow mask)
  - Tiles, auto-tile water shores, ore deposits, environmental props, contact sheets.

Usage:
  python tools/art_gen/pixel_forge.py --scope wave1
"""

from __future__ import annotations

import argparse
import collections
import math
import random
from pathlib import Path
from typing import Callable, Iterable, List, Optional, Tuple

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
ASSETS_DIR = ROOT / "assets"
BUILDINGS_DIR = ASSETS_DIR / "sprites" / "buildings"
UNITS_DIR = ASSETS_DIR / "sprites" / "units"
TILES_DIR = ASSETS_DIR / "tiles"
PREVIEWS_DIR = ASSETS_DIR / "previews"
FONTS_DIR = ASSETS_DIR / "fonts"

OUTLINE_RGBA = (0x0E, 0x13, 0x1A, 255)  # #0E131A


def hex_rgb(h: str) -> Tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def hex_rgba(h: str, a: int = 255) -> Tuple[int, int, int, int]:
    r, g, b = hex_rgb(h)
    return (r, g, b, a)


def clamp_u8(v: float) -> int:
    return max(0, min(255, int(round(v))))


def shade_rgb(rgb: Tuple[int, int, int], factor: float) -> Tuple[int, int, int]:
    """Adjust brightness by factor: +0.22 => +22% brighter, -0.22 => -22% darker."""
    r, g, b = rgb
    if factor >= 0.0:
        return (
            clamp_u8(r + (255 - r) * factor * 0.55 + r * factor * 0.45),
            clamp_u8(g + (255 - g) * factor * 0.55 + g * factor * 0.45),
            clamp_u8(b + (255 - b) * factor * 0.55 + b * factor * 0.45),
        )
    scale = max(0.0, 1.0 + factor)
    return (clamp_u8(r * scale), clamp_u8(g * scale), clamp_u8(b * scale))


def shade_rgba(rgba: Tuple[int, int, int, int], factor: float) -> Tuple[int, int, int, int]:
    r, g, b, a = rgba
    sr, sg, sb = shade_rgb((r, g, b), factor)
    return (sr, sg, sb, a)


def mix_rgb(c1: Tuple[int, int, int], c2: Tuple[int, int, int], t: float) -> Tuple[int, int, int]:
    t = max(0.0, min(1.0, t))
    return (
        clamp_u8(c1[0] * (1.0 - t) + c2[0] * t),
        clamp_u8(c1[1] * (1.0 - t) + c2[1] * t),
        clamp_u8(c1[2] * (1.0 - t) + c2[2] * t),
    )


def bayer2x2(x: int, y: int) -> int:
    return ((y & 1) << 1) | ((x ^ y) & 1)


def point_in_poly(x: float, y: float, poly: List[Tuple[float, float]]) -> bool:
    inside = False
    n = len(poly)
    j = n - 1
    for i in range(n):
        xi, yi = poly[i]
        xj, yj = poly[j]
        if ((yi > y) != (yj > y)) and (x < (xj - xi) * (y - yi) / ((yj - yi) if (yj != yi) else 1e-9) + xi):
            inside = not inside
        j = i
    return inside


class PixelCanvas:
    """Crisp pixel-art canvas with zero anti-aliasing."""

    def __init__(self, width: int, height: int, bg: Tuple[int, int, int, int] = (0, 0, 0, 0)):
        self.w = width
        self.h = height
        self.img = Image.new("RGBA", (width, height), bg)
        self.px = self.img.load()

    def in_bounds(self, x: int, y: int) -> bool:
        return 0 <= x < self.w and 0 <= y < self.h

    def get(self, x: int, y: int) -> Tuple[int, int, int, int]:
        if not self.in_bounds(x, y):
            return (0, 0, 0, 0)
        return self.px[x, y]

    def set(self, x: int, y: int, col: Tuple[int, int, int, int]) -> None:
        if self.in_bounds(x, y):
            self.px[x, y] = col

    def fill_rect(self, x0: int, y0: int, x1: int, y1: int, col: Tuple[int, int, int, int]) -> None:
        for y in range(max(0, y0), min(self.h, y1 + 1)):
            for x in range(max(0, x0), min(self.w, x1 + 1)):
                self.px[x, y] = col

    def fill_chamfer_rect(
        self,
        x0: int,
        y0: int,
        x1: int,
        y1: int,
        chamfer: int,
        fill_fn: Callable[[int, int], Tuple[int, int, int, int]],
        outline: Optional[Tuple[int, int, int, int]] = OUTLINE_RGBA,
    ) -> None:
        inside = set()
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                dx = min(x - x0, x1 - x)
                dy = min(y - y0, y1 - y)
                if dx + dy >= chamfer:
                    inside.add((x, y))
        for (x, y) in inside:
            if not self.in_bounds(x, y):
                continue
            is_edge = any((x + nx, y + ny) not in inside for nx, ny in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            if outline is not None and is_edge:
                self.px[x, y] = outline
            else:
                self.px[x, y] = fill_fn(x, y)

    def fill_octagon(
        self,
        cx: int,
        cy: int,
        rx: int,
        ry: int,
        chamfer: int,
        fill_fn: Callable[[int, int], Tuple[int, int, int, int]],
        outline: Optional[Tuple[int, int, int, int]] = OUTLINE_RGBA,
    ) -> None:
        self.fill_chamfer_rect(cx - rx, cy - ry, cx + rx, cy + ry, chamfer, fill_fn, outline)

    def fill_circle(
        self,
        cx: float,
        cy: float,
        radius: float,
        fill_fn: Callable[[int, int], Tuple[int, int, int, int]],
        outline: Optional[Tuple[int, int, int, int]] = OUTLINE_RGBA,
    ) -> None:
        r2 = radius * radius
        x_min = max(0, int(math.floor(cx - radius - 1)))
        x_max = min(self.w - 1, int(math.ceil(cx + radius + 1)))
        y_min = max(0, int(math.floor(cy - radius - 1)))
        y_max = min(self.h - 1, int(math.ceil(cy + radius + 1)))
        inside = set()
        for y in range(y_min, y_max + 1):
            for x in range(x_min, x_max + 1):
                if (x - cx) ** 2 + (y - cy) ** 2 <= r2:
                    inside.add((x, y))
        for (x, y) in inside:
            is_edge = any((x + nx, y + ny) not in inside for nx, ny in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            if outline is not None and is_edge:
                self.px[x, y] = outline
            else:
                self.px[x, y] = fill_fn(x, y)

    def fill_polygon_315(
        self,
        poly: List[Tuple[float, float]],
        hi_col: Tuple[int, int, int, int],
        mid1_col: Tuple[int, int, int, int],
        mid2_col: Tuple[int, int, int, int],
        sh_col: Tuple[int, int, int, int],
        deep_col: Tuple[int, int, int, int],
        outline: Optional[Tuple[int, int, int, int]] = OUTLINE_RGBA,
    ) -> None:
        xs = [p[0] for p in poly]
        ys = [p[1] for p in poly]
        cx = sum(xs) / len(xs)
        cy = sum(ys) / len(ys)
        inside = set()
        for y in range(max(0, int(math.floor(min(ys))) - 1), min(self.h, int(math.ceil(max(ys))) + 2)):
            for x in range(max(0, int(math.floor(min(xs))) - 1), min(self.w, int(math.ceil(max(xs))) + 2)):
                if point_in_poly(x + 0.5, y + 0.5, poly):
                    inside.add((x, y))
        for (x, y) in inside:
            is_edge = any((x + nx, y + ny) not in inside for nx, ny in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            if outline is not None and is_edge:
                self.px[x, y] = outline
                continue
            tl_edge = (x - 1, y) not in inside or (x, y - 1) not in inside
            br_edge = (x + 1, y) not in inside or (x, y + 1) not in inside
            if tl_edge and not br_edge:
                self.px[x, y] = hi_col
            elif br_edge and not tl_edge:
                self.px[x, y] = deep_col
            else:
                proj = (x - cx) + (y - cy)
                if proj < -1.5:
                    self.px[x, y] = hi_col if bayer2x2(x, y) == 0 else mid1_col
                elif proj > 2.2:
                    self.px[x, y] = sh_col
                else:
                    self.px[x, y] = mid1_col if bayer2x2(x, y) in (0, 1) else mid2_col

    def draw_rivets(self, coords: Iterable[Tuple[int, int]], light_col: Tuple[int, int, int, int], dark_col: Tuple[int, int, int, int]) -> None:
        for x, y in coords:
            self.set(x, y, light_col)
            self.set(x + 1, y + 1, dark_col)

    def draw_vents(
        self,
        x0: int,
        y0: int,
        w: int,
        count: int,
        step: int,
        horizontal: bool = True,
        slit_col: Tuple[int, int, int, int] = (0x0E, 0x13, 0x1A, 255),
        lip_col: Tuple[int, int, int, int] = (0x64, 0x74, 0x8B, 255),
    ) -> None:
        for i in range(count):
            if horizontal:
                yy = y0 + i * step
                self.fill_rect(x0, yy, x0 + w - 1, yy, slit_col)
                self.fill_rect(x0, yy + 1, x0 + w - 1, yy + 1, lip_col)
            else:
                xx = x0 + i * step
                self.fill_rect(xx, y0, xx, y0 + w - 1, slit_col)
                self.fill_rect(xx + 1, y0, xx + 1, y0 + w - 1, lip_col)

    def draw_hazard_stripe(self, x0: int, y0: int, x1: int, y1: int, stripe_w: int = 3) -> None:
        yellow = hex_rgba("#E5A93C")
        yellow_hi = hex_rgba("#F5C85C")
        dark = hex_rgba("#181E27")
        for y in range(max(0, y0), min(self.h, y1 + 1)):
            for x in range(max(0, x0), min(self.w, x1 + 1)):
                phase = ((x + y) // stripe_w) % 2
                if phase == 0:
                    self.px[x, y] = yellow_hi if (x + y) % stripe_w == 0 else yellow
                else:
                    self.px[x, y] = dark

    def draw_ao_corner(self, x: int, y: int, dx: int, dy: int, size: int = 3) -> None:
        for i in range(size):
            for j in range(size - i):
                px = x + i * dx
                py = y + j * dy
                cur = self.get(px, py)
                if cur[3] > 0:
                    factor = -0.35 if (i + j) == 0 else -0.18
                    self.set(px, py, shade_rgba(cur, factor))

    def draw_port_socket(self, cx: int, cy: int, side: str, accent: Tuple[int, int, int, int]) -> None:
        recess = hex_rgba("#0E131A")
        lip_hi = hex_rgba("#8A99AD")
        lip_lo = hex_rgba("#2B3543")
        if side in ("N", "S"):
            y_dir = 1 if side == "N" else -1
            self.fill_rect(cx - 5, cy - 2, cx + 5, cy + 2, lip_lo)
            self.fill_rect(cx - 4, cy - 1, cx + 4, cy + 1, recess)
            self.fill_rect(cx - 5, cy - 2, cx + 5, cy - 2, lip_hi)
            self.fill_rect(cx - 2, cy + y_dir, cx + 2, cy + y_dir, accent)
        else:
            x_dir = 1 if side == "W" else -1
            self.fill_rect(cx - 2, cy - 5, cx + 2, cy + 5, lip_lo)
            self.fill_rect(cx - 1, cy - 4, cx + 1, cy + 4, recess)
            self.fill_rect(cx - 2, cy - 5, cx - 2, cy + 5, lip_hi)
            self.fill_rect(cx + x_dir, cy - 2, cx + x_dir, cy + 2, accent)

    def save(self, path: Path) -> None:
        path.parent.mkdir(parents=True, exist_ok=True)
        self.img.save(path, format="PNG")


def dither_metal(x: int, y: int, base_hex: str, seam_step: int = 16, alt_hex: Optional[str] = None) -> Tuple[int, int, int, int]:
    """4-tier surface texture with subtle Bayer 2x2 modulation and panel seams so no dead flat > 35%."""
    base = hex_rgb(base_hex)
    alt = hex_rgb(alt_hex) if alt_hex else shade_rgb(base, -0.08)
    if seam_step > 0 and (x % seam_step == 0 or y % seam_step == 0):
        return (*shade_rgb(base, -0.18), 255)
    if seam_step > 0 and (x % seam_step == 1 or y % seam_step == 1):
        return (*shade_rgb(base, 0.14), 255)
    b = bayer2x2(x, y)
    tile_flip = ((x // max(1, seam_step)) + (y // max(1, seam_step))) & 1
    tone = base if tile_flip == 0 else mix_rgb(base, alt, 0.45)
    if b == 0:
        return (*shade_rgb(tone, 0.05), 255)
    if b == 3:
        return (*shade_rgb(tone, -0.06), 255)
    return (*tone, 255)


# ==============================================================================
# CORE SLICE BUILDERS (WAVE 1 — V-03)
# ==============================================================================

def build_c1() -> None:
    """C1 (160x160, 5x5): Octagonal T3 Fortress + 20 Ports + Rotating Top + Cyan Emissive."""
    for state in ("idle", "active"):
        c = PixelCanvas(160, 160)

        def hull_fill(x: int, y: int) -> Tuple[int, int, int, int]:
            base_col = dither_metal(x, y, "#323E4E", seam_step=16, alt_hex="#3A4759")
            if x <= 6 or y <= 6 or (x + y) <= 26:
                return shade_rgba(base_col, 0.22)
            if x >= 153 or y >= 153 or (x + y) >= 292:
                return shade_rgba(base_col, -0.22)
            return base_col

        c.fill_chamfer_rect(3, 3, 156, 156, 20, hull_fill, outline=OUTLINE_RGBA)

        def deck_fill(x: int, y: int) -> Tuple[int, int, int, int]:
            col = dither_metal(x, y, "#435164", seam_step=14, alt_hex="#2E3947")
            if x <= 20 or y <= 20:
                return shade_rgba(col, 0.18)
            if x >= 139 or y >= 139:
                return shade_rgba(col, -0.18)
            return col

        c.fill_chamfer_rect(18, 18, 141, 141, 24, deck_fill, outline=OUTLINE_RGBA)

        def rim_fill(x: int, y: int) -> Tuple[int, int, int, int]:
            col = dither_metal(x, y, "#99A8BA", seam_step=12, alt_hex="#C7D2DF")
            if x < 80 and y < 80:
                return shade_rgba(col, 0.18)
            if x > 80 and y > 80:
                return shade_rgba(col, -0.22)
            return col

        c.fill_chamfer_rect(34, 34, 125, 125, 22, rim_fill, outline=OUTLINE_RGBA)

        def pit_fill(x: int, y: int) -> Tuple[int, int, int, int]:
            dist = math.hypot(x - 80, y - 80)
            if dist > 32:
                return hex_rgba("#1A222D")
            if dist > 23:
                return dither_metal(x, y, "#131922", seam_step=8, alt_hex="#1D2633")
            return dither_metal(x, y, "#0E141C", seam_step=6, alt_hex="#16202C")

        c.fill_circle(80, 80, 36, pit_fill, outline=OUTLINE_RGBA)

        for dx, dy in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
            for step in range(36, 56):
                px = 80 + dx * step
                py = 80 + dy * step
                c.fill_rect(px - 2, py - 2, px + 2, py + 2, hex_rgba("#18212C"))
                c.set(px, py, hex_rgba("#296B8A") if state == "idle" else hex_rgba("#38BDF8"))

        bastions = [(10, 10, 36, 36), (123, 10, 149, 36), (10, 123, 36, 149), (123, 123, 149, 149)]
        for bx0, by0, bx1, by1 in bastions:
            c.fill_chamfer_rect(
                bx0, by0, bx1, by1, 5,
                lambda x, y, x0=bx0, y0=by0, x1=bx1, y1=by1: (
                    hex_rgba("#76869A") if (x <= x0 + 2 or y <= y0 + 2)
                    else (hex_rgba("#252F3D") if (x >= x1 - 2 or y >= y1 - 2)
                          else dither_metal(x, y, "#4B596B", seam_step=8))
                ),
                outline=OUTLINE_RGBA,
            )
            cx_b, cy_b = (bx0 + bx1) // 2, (by0 + by1) // 2
            c.draw_rivets(
                [(bx0 + 4, by0 + 4), (bx1 - 5, by0 + 4), (bx0 + 4, by1 - 5), (bx1 - 5, by1 - 5)],
                hex_rgba("#C7D2DF"), hex_rgba("#1A222D"),
            )
            beacon = hex_rgba("#38BDF8") if state == "active" else hex_rgba("#22688A")
            c.fill_rect(cx_b - 2, cy_b - 2, cx_b + 2, cy_b + 2, OUTLINE_RGBA)
            c.fill_rect(cx_b - 1, cy_b - 1, cx_b + 1, cy_b + 1, beacon)

        c.draw_vents(66, 22, 28, 3, 3, horizontal=True)
        c.draw_vents(66, 131, 28, 3, 3, horizontal=True)
        c.draw_vents(22, 66, 28, 3, 3, horizontal=False)
        c.draw_vents(131, 66, 28, 3, 3, horizontal=False)

        port_accent = hex_rgba("#38BDF8") if state == "active" else hex_rgba("#F5B73B")
        for p in (16, 48, 80, 112, 144):
            c.draw_port_socket(p, 5, "N", port_accent)
            c.draw_port_socket(p, 154, "S", port_accent)
            c.draw_port_socket(5, p, "W", port_accent)
            c.draw_port_socket(154, p, "E", port_accent)

        c.fill_circle(80, 80, 16, lambda x, y: hex_rgba("#1E4E68") if state == "idle" else hex_rgba("#2B8CB8"), outline=OUTLINE_RGBA)
        c.save(BUILDINGS_DIR / f"C1_{state}.png")

    top = PixelCanvas(160, 160)
    for ang_deg in (0, 90, 180, 270):
        rad = math.radians(ang_deg)
        ca, sa = math.cos(rad), math.sin(rad)
        for u in range(14, 34):
            for v in range(-6, 7):
                px = int(round(80 + u * ca - v * sa))
                py = int(round(80 + u * sa + v * ca))
                is_border = u in (14, 33) or abs(v) == 6
                if is_border:
                    top.set(px, py, OUTLINE_RGBA)
                elif v < -1:
                    top.set(px, py, hex_rgba("#C7D2DF"))
                elif v > 2:
                    top.set(px, py, hex_rgba("#3D4856"))
                else:
                    top.set(px, py, dither_metal(px, py, "#7C8C9E", seam_step=6))
    for y in range(46, 115):
        for x in range(46, 115):
            d = math.hypot(x - 80, y - 80)
            if 22.0 <= d <= 29.0:
                if d < 23.2 or d > 27.8:
                    top.set(x, y, OUTLINE_RGBA)
                elif x - 80 + y - 80 < 0:
                    top.set(x, y, hex_rgba("#B8C7D9"))
                else:
                    top.set(x, y, hex_rgba("#4A596B"))
    top.fill_circle(80, 80, 13, lambda x, y: (0, 0, 0, 0) if math.hypot(x - 80, y - 80) < 8 else hex_rgba("#8A9BAE"), outline=OUTLINE_RGBA)
    top.draw_rivets([(80, 54), (80, 105), (54, 80), (105, 80)], hex_rgba("#E2E8F0"), hex_rgba("#1E293B"))
    top.save(BUILDINGS_DIR / "C1_top.png")

    em = PixelCanvas(160, 160)
    for y in range(160):
        for x in range(160):
            d = math.hypot(x - 80, y - 80)
            if d <= 12.0:
                if d <= 5.0:
                    em.set(x, y, hex_rgba("#E0F7FF"))
                elif d <= 9.0:
                    em.set(x, y, hex_rgba("#38BDF8"))
                else:
                    em.set(x, y, hex_rgba("#1692D1", 190))
            elif 24.0 <= d <= 26.5 and (abs(x - 80) <= 2 or abs(y - 80) <= 2):
                em.set(x, y, hex_rgba("#56CCF2", 220))
    for dx, dy in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
        for step in range(36, 56):
            px = 80 + dx * step
            py = 80 + dy * step
            em.set(px, py, hex_rgba("#56CCF2"))
            em.set(px + dx, py, hex_rgba("#1D8AC4", 150))
            em.set(px, py + dy, hex_rgba("#1D8AC4", 150))
    for cx_b, cy_b in ((23, 23), (136, 23), (23, 136), (136, 136)):
        em.fill_rect(cx_b - 1, cy_b - 1, cx_b + 1, cy_b + 1, hex_rgba("#56CCF2"))
    em.save(BUILDINGS_DIR / "C1_emissive.png")


def build_k1() -> None:
    """K1 (64x64, 2x2): Open 4-leg truss frame seeing ore beneath + rotating drill _top."""
    for state in ("idle", "active"):
        c = PixelCanvas(64, 64)
        for y in range(2, 62):
            for x in range(2, 62):
                dx, dy = abs(x - 31.5), abs(y - 31.5)
                in_leg = (x <= 17 or x >= 46) and (y <= 17 or y >= 46) and (min(x - 2, 61 - x) + min(y - 2, 61 - y) >= 3)
                in_outer_beam = ((x <= 8 or x >= 55) and 15 <= y <= 48) or ((y <= 8 or y >= 55) and 15 <= x <= 48)
                in_diag = abs(dx - dy) <= 2.8 and 11.0 <= math.hypot(dx, dy) <= 28.0
                in_ring = 10.5 <= math.hypot(dx, dy) <= 15.5
                if in_leg or in_outer_beam or in_diag or in_ring:
                    if in_leg:
                        col = dither_metal(x, y, "#7C5338", seam_step=7, alt_hex="#68442D")
                    elif in_outer_beam:
                        col = dither_metal(x, y, "#596573", seam_step=8, alt_hex="#47515E")
                    else:
                        col = dither_metal(x, y, "#64748B", seam_step=6, alt_hex="#475569")
                    c.set(x, y, col)

        opaque_pts = {(x, y) for y in range(64) for x in range(64) if c.get(x, y)[3] > 0}
        for (x, y) in opaque_pts:
            if any((x + nx, y + ny) not in opaque_pts for nx, ny in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                c.set(x, y, OUTLINE_RGBA)
            else:
                tl = (x - 1, y) not in opaque_pts or (x, y - 1) not in opaque_pts
                br = (x + 1, y) not in opaque_pts or (x, y + 1) not in opaque_pts
                if tl and not br:
                    c.set(x, y, shade_rgba(c.get(x, y), 0.22))
                elif br and not tl:
                    c.set(x, y, shade_rgba(c.get(x, y), -0.22))

        c.draw_hazard_stripe(11, 5, 16, 8, stripe_w=2)
        c.draw_hazard_stripe(47, 55, 52, 58, stripe_w=2)

        c.draw_rivets([(6, 6), (56, 6), (6, 56), (56, 56)], hex_rgba("#D6C3A5"), hex_rgba("#2B1C12"))
        ind = hex_rgba("#2ED573") if state == "active" else hex_rgba("#E5A93C")
        for lx, ly in ((13, 13), (50, 13), (13, 50), (50, 50)):
            c.fill_rect(lx - 1, ly - 1, lx + 1, ly + 1, OUTLINE_RGBA)
            c.set(lx, ly, ind)

        c.save(BUILDINGS_DIR / f"K1_{state}.png")

    top = PixelCanvas(64, 64)
    for ang_deg in (0, 90, 180, 270):
        rad = math.radians(ang_deg)
        for r in range(3, 15):
            theta = rad + r * 0.09
            for w in (-2, -1, 0, 1, 2):
                px = int(round(32 + r * math.cos(theta) - w * math.sin(theta)))
                py = int(round(32 + r * math.sin(theta) + w * math.cos(theta)))
                if abs(w) == 2 or r == 14:
                    top.set(px, py, OUTLINE_RGBA)
                elif w < 0:
                    top.set(px, py, hex_rgba("#E2E8F0"))
                elif w > 0:
                    top.set(px, py, hex_rgba("#475569"))
                else:
                    top.set(px, py, hex_rgba("#94A3B8"))
    top.fill_circle(32, 32, 7.5, lambda x, y: (
        hex_rgba("#F5C85C") if (x < 32 and y < 32) else (hex_rgba("#A8731E") if (x > 32 and y > 32) else hex_rgba("#E5A93C"))
    ), outline=OUTLINE_RGBA)
    top.fill_circle(32, 32, 3.2, lambda x, y: hex_rgba("#CBD5E1") if x <= 32 else hex_rgba("#475569"), outline=OUTLINE_RGBA)
    top.save(BUILDINGS_DIR / "K1_top.png")


def build_v1() -> None:
    """V1 (32x32, 1x1, default +X East): Wood-iron side rails + deep dark trough, ZERO static chevrons."""
    for state in ("idle", "active"):
        c = PixelCanvas(32, 32)
        for y in range(0, 7):
            for x in range(0, 32):
                if y in (0, 6):
                    c.set(x, y, OUTLINE_RGBA)
                elif y == 1:
                    c.set(x, y, hex_rgba("#A67550") if x % 8 != 0 else hex_rgba("#8C9BAE"))
                elif y == 5:
                    c.set(x, y, hex_rgba("#4E321F"))
                else:
                    c.set(x, y, dither_metal(x, y, "#7C5338", seam_step=8, alt_hex="#68442C"))
        for y in range(25, 32):
            for x in range(0, 32):
                if y in (25, 31):
                    c.set(x, y, OUTLINE_RGBA)
                elif y == 26:
                    c.set(x, y, hex_rgba("#996B48"))
                elif y == 30:
                    c.set(x, y, hex_rgba("#3D2617"))
                else:
                    c.set(x, y, dither_metal(x, y, "#6D4830", seam_step=8, alt_hex="#593A25"))

        for rx in (4, 15, 26):
            for ry in (1, 26):
                c.fill_rect(rx, ry, rx + 2, ry + 4, hex_rgba("#596573"))
                c.set(rx + 1, ry + 1, hex_rgba("#CBD5E1"))
                c.set(rx + 1, ry + 3, hex_rgba("#2D3748"))
            if state == "active" and rx == 15:
                c.set(rx + 1, 3, hex_rgba("#F5B73B"))
                c.set(rx + 1, 28, hex_rgba("#F5B73B"))

        # Deep conveyor belt trough y=7..24 — STRICTLY horizontal slat grain, ZERO chevrons!
        for y in range(7, 25):
            for x in range(0, 32):
                if y in (7, 24):
                    c.set(x, y, hex_rgba("#0F141B"))
                elif y % 3 == 0:
                    c.set(x, y, hex_rgba("#232B36") if (x & 1) == 0 else hex_rgba("#1E2630"))
                elif y % 3 == 1:
                    c.set(x, y, hex_rgba("#1A2028") if ((x + y) & 1) == 0 else hex_rgba("#171C24"))
                else:
                    c.set(x, y, hex_rgba("#141920") if (x & 1) == 0 else hex_rgba("#1A2028"))

        c.save(BUILDINGS_DIR / f"V1_{state}.png")


def build_m1() -> None:
    """M1 (64x64, 2x2): Chamfered brick-steel smelter with open glowing hearth & vents."""
    for state in ("idle", "active"):
        c = PixelCanvas(64, 64)

        def body_fill(x: int, y: int) -> Tuple[int, int, int, int]:
            col = dither_metal(x, y, "#8A4B3C", seam_step=12, alt_hex="#733D30")
            if x <= 6 or y <= 6 or (x + y) <= 18:
                return shade_rgba(col, 0.22)
            if x >= 57 or y >= 57 or (x + y) >= 108:
                return shade_rgba(col, -0.22)
            return col

        c.fill_chamfer_rect(3, 3, 60, 60, 8, body_fill, outline=OUTLINE_RGBA)

        c.fill_chamfer_rect(
            10, 10, 53, 53, 6,
            lambda x, y: (
                hex_rgba("#7C8C9E") if (x <= 12 or y <= 12)
                else (hex_rgba("#38424E") if (x >= 51 or y >= 51)
                      else dither_metal(x, y, "#596573", seam_step=10, alt_hex="#4A5563"))
            ),
            outline=OUTLINE_RGBA,
        )

        for cx0, cy0 in ((4, 4), (47, 4), (4, 47), (47, 47)):
            c.fill_chamfer_rect(
                cx0, cy0, cx0 + 12, cy0 + 12, 2,
                lambda x, y, x0=cx0, y0=cy0: hex_rgba("#8A9BAE") if (x == x0 + 1 or y == y0 + 1) else dither_metal(x, y, "#4A5563", seam_step=6),
                outline=OUTLINE_RGBA,
            )
            c.draw_rivets([(cx0 + 3, cy0 + 3), (cx0 + 8, cy0 + 8)], hex_rgba("#CBD5E1"), hex_rgba("#1E293B"))

        c.draw_vents(22, 6, 20, 2, 2, horizontal=True)
        c.draw_vents(22, 54, 20, 2, 2, horizontal=True)
        c.draw_vents(6, 22, 20, 2, 2, horizontal=False)
        c.draw_vents(54, 22, 20, 2, 2, horizontal=False)

        c.fill_chamfer_rect(19, 19, 44, 44, 4, lambda x, y: hex_rgba("#1A1416"), outline=OUTLINE_RGBA)
        for y in range(22, 42):
            for x in range(22, 42):
                dist = math.hypot(x - 31.5, y - 31.5)
                if (x + y) % 5 == 0:
                    c.set(x, y, hex_rgba("#383E47"))
                elif state == "idle":
                    c.set(x, y, hex_rgba("#6E2A1A") if dist < 6 else (hex_rgba("#421E18") if dist < 10 else hex_rgba("#24191B")))
                else:
                    c.set(x, y, hex_rgba("#FFD23F") if dist < 4.5 else (hex_rgba("#FF6B2B") if dist < 8.5 else hex_rgba("#A83214")))

        c.fill_circle(46, 18, 6.5, lambda x, y: hex_rgba("#151920") if math.hypot(x - 46, y - 18) < 3.5 else hex_rgba("#64748B"), outline=OUTLINE_RGBA)
        c.save(BUILDINGS_DIR / f"M1_{state}.png")

    em = PixelCanvas(64, 64)
    for y in range(21, 43):
        for x in range(21, 43):
            if (x + y) % 5 == 0:
                continue
            d = math.hypot(x - 31.5, y - 31.5)
            if d < 4.5:
                em.set(x, y, hex_rgba("#FFD23F"))
            elif d < 8.5:
                em.set(x, y, hex_rgba("#FF6B2B"))
            elif d < 11.5:
                em.set(x, y, hex_rgba("#D94E1F", 160))
    for y in range(14, 23):
        for x in range(42, 51):
            d = math.hypot(x - 46, y - 18)
            if d < 3.2:
                em.set(x, y, hex_rgba("#FF8C3B", 220))
    em.save(BUILDINGS_DIR / "M1_emissive.png")


def build_w1() -> None:
    """W1 (32x32 base, 20x20 turret facing East +X): Octagonal stone-steel base + crimson turret."""
    for state in ("idle", "active"):
        c = PixelCanvas(32, 32)
        c.fill_octagon(
            16, 16, 13, 13, 6,
            lambda x, y: (
                hex_rgba("#909AA8") if (x <= 5 or y <= 5)
                else (hex_rgba("#3E4652") if (x >= 26 or y >= 26)
                      else dither_metal(x, y, "#646E7C", seam_step=7, alt_hex="#545D6A"))
            ),
            outline=OUTLINE_RGBA,
        )
        c.fill_circle(16, 16, 8.5, lambda x, y: hex_rgba("#1E2530") if math.hypot(x - 16, y - 16) < 6.5 else hex_rgba("#475261"), outline=OUTLINE_RGBA)
        c.fill_circle(16, 16, 3.5, lambda x, y: hex_rgba("#384250"), outline=OUTLINE_RGBA)
        c.draw_rivets([(8, 8), (23, 8), (8, 23), (23, 23)], hex_rgba("#CBD5E1"), hex_rgba("#18202B"))
        led = hex_rgba("#FF5252") if state == "active" else hex_rgba("#B33939")
        c.set(6, 15, led)
        c.set(6, 16, led)
        c.set(25, 15, led)
        c.set(25, 16, led)
        c.save(BUILDINGS_DIR / f"W1_{state}.png")

    # W1_turret.png (20x20, fuller armored housing + stepped East barrel so outline <= 35%)
    t = PixelCanvas(20, 20)
    t.fill_chamfer_rect(
        2, 4, 13, 15, 3,
        lambda x, y: (
            hex_rgba("#FF8282") if y <= 5
            else (hex_rgba("#8F2626") if y >= 14
                  else (hex_rgba("#CBD5E1") if (4 <= x <= 6 and 7 <= y <= 12)
                        else dither_metal(x, y, "#E64B4B", seam_step=4, alt_hex="#C0392B")))
        ),
        outline=OUTLINE_RGBA,
    )
    # Rear counterweight ammo clip
    t.fill_rect(2, 7, 4, 12, hex_rgba("#475569"))
    t.set(3, 8, hex_rgba("#94A3B8"))
    # Stepped gun barrel pointing East (+X)
    t.fill_rect(12, 7, 19, 12, OUTLINE_RGBA)
    t.fill_rect(12, 8, 18, 11, hex_rgba("#64748B"))
    t.fill_rect(12, 8, 17, 8, hex_rgba("#CBD5E1"))
    t.fill_rect(12, 11, 17, 11, hex_rgba("#334155"))
    t.fill_rect(17, 8, 18, 11, hex_rgba("#94A3B8"))
    t.set(18, 8, hex_rgba("#E2E8F0"))
    t.save(BUILDINGS_DIR / "W1_turret.png")

    em = PixelCanvas(32, 32)
    em.fill_rect(6, 15, 6, 16, hex_rgba("#FF5252"))
    em.fill_rect(25, 15, 25, 16, hex_rgba("#FF8A3B"))
    em.save(BUILDINGS_DIR / "W1_emissive.png")


def build_t1b() -> None:
    """T1b (32x32, 1x1): Seamless 3D chamfered stone wall covering x=1..30, y=1..30, 3 staggered brick rows."""
    for state in ("idle", "active"):
        c = PixelCanvas(32, 32)
        mortar = hex_rgba("#4A4F57")
        hi = hex_rgba("#8F96A0")
        mid1 = hex_rgba("#70757D")
        mid2 = hex_rgba("#656B73")
        mid3 = hex_rgba("#787E87")
        sh = hex_rgba("#525760")

        for y in range(1, 31):
            for x in range(1, 31):
                if x in (1, 30) or y in (1, 30):
                    c.set(x, y, OUTLINE_RGBA)
                    continue
                if y in (10, 20):
                    c.set(x, y, mortar)
                    continue
                if 2 <= y <= 9:
                    row_idx = 0
                    vx = (x == 15)
                    r_top, r_bot = 2, 9
                elif 11 <= y <= 19:
                    row_idx = 1
                    vx = (x in (9, 22))
                    r_top, r_bot = 11, 19
                else:
                    row_idx = 2
                    vx = (x == 16)
                    r_top, r_bot = 21, 29

                if vx:
                    c.set(x, y, mortar)
                    continue

                b = bayer2x2(x, y)
                if y == r_top or x == 2 or (row_idx == 0 and x == 16) or (row_idx == 1 and x in (10, 23)) or (row_idx == 2 and x == 17):
                    c.set(x, y, hi)
                elif y == r_bot or x == 29 or (row_idx == 0 and x == 14) or (row_idx == 1 and x in (8, 21)) or (row_idx == 2 and x == 15):
                    c.set(x, y, sh)
                else:
                    c.set(x, y, mid3 if b == 0 else (mid1 if ((b + row_idx) & 1) == 0 else mid2))

        # Subtle masonry chiseling cracks
        c.set(7, 5, sh)
        c.set(8, 6, sh)
        c.set(16, 15, sh)
        c.set(25, 25, sh)
        if state == "active":
            c.set(3, 3, hex_rgba("#A6B0BD"))
        c.save(BUILDINGS_DIR / f"T1b_{state}.png")


def build_player_drone() -> None:
    """player_drone (22x22, facing East +X = 0 rad): Full armored scout chassis + 2 amber clamps + thrusters."""
    c = PixelCanvas(22, 22)
    seam_dark = hex_rgba("#1E2633")
    # Chunkier delta wing hull (keeps crisp silhouette & outline < 35% of opaque area)
    for x in range(2, 16):
        span = 8 - abs(x - 8) // 2
        for y in range(11 - span, 11 + span + 1):
            if y in (11 - span, 11 + span) or x in (2, 15):
                c.set(x, y, OUTLINE_RGBA)
            elif y <= 6:
                c.set(x, y, hex_rgba("#94A3B8"))
            elif y >= 15:
                c.set(x, y, hex_rgba("#334155"))
            else:
                c.set(x, y, dither_metal(x, y, "#64748B", seam_step=4, alt_hex="#475569"))

    # Rear thruster pods
    c.fill_rect(1, 5, 5, 8, OUTLINE_RGBA)
    c.fill_rect(2, 6, 4, 7, hex_rgba("#475569"))
    c.set(5, 6, seam_dark)
    c.set(5, 7, seam_dark)
    c.fill_rect(1, 13, 5, 16, OUTLINE_RGBA)
    c.fill_rect(2, 14, 4, 15, hex_rgba("#334155"))
    c.set(5, 14, seam_dark)
    c.set(5, 15, seam_dark)

    # Central rounded fuselage pointing East (+X) with internal seam shading
    c.fill_chamfer_rect(
        5, 6, 16, 15, 2,
        lambda x, y: (
            hex_rgba("#F1F5F9") if y == 7
            else (hex_rgba("#475569") if y >= 14
                  else dither_metal(x, y, "#CBD5E1", seam_step=4, alt_hex="#94A3B8"))
        ),
        outline=seam_dark,
    )
    # Crisp outer #0E131A edge only at nose tip
    for y in range(8, 14):
        c.set(16, y, OUTLINE_RGBA)

    # 2 front amber beam clamps (x=15..20, y=5..7 & y=14..16)
    for y0 in (5, 14):
        c.fill_rect(14, y0, 20, y0 + 2, OUTLINE_RGBA)
        c.fill_rect(15, y0 + 1, 19, y0 + 1, hex_rgba("#F5B73B"))
        c.set(18, y0 + 1, hex_rgba("#FFE082"))

    # Core eye socket
    c.fill_rect(9, 9, 13, 12, seam_dark)
    c.fill_rect(10, 10, 12, 11, hex_rgba("#38BDF8"))
    c.set(11, 10, hex_rgba("#BAE6FD"))
    c.save(UNITS_DIR / "player_drone.png")

    em = PixelCanvas(22, 22)
    em.fill_rect(10, 10, 12, 11, hex_rgba("#56CCF2"))
    em.set(11, 10, hex_rgba("#E0F7FF"))
    em.fill_rect(1, 6, 2, 7, hex_rgba("#56CCF2", 220))
    em.fill_rect(1, 14, 2, 15, hex_rgba("#56CCF2", 220))
    em.set(19, 10, hex_rgba("#38BDF8"))
    em.set(19, 11, hex_rgba("#38BDF8"))
    em.save(UNITS_DIR / "player_drone_emissive.png")


def build_wave1_tiles() -> None:
    """Biomes plains_forest {a,b}, water_deep, water_shore_{n,e,s,w}, 5 deposits, 3 props."""
    for variant, base_hex, rng_seed in (("a", "#4A5943", 101), ("b", "#52624A", 202)):
        rng = random.Random(rng_seed)
        c = PixelCanvas(32, 32)
        base = hex_rgb(base_hex)
        soft_hi = shade_rgb(base, 0.06)
        soft_lo = shade_rgb(base, -0.06)
        grass_blade = hex_rgb("#3E5C3A")
        clover_hi = hex_rgb("#5D7352")

        for y in range(32):
            for x in range(32):
                n = math.sin(2 * math.pi * x / 32.0) * math.cos(2 * math.pi * y / 32.0)
                b = bayer2x2(x, y)
                if n > 0.35 and b == 0:
                    c.set(x, y, (*soft_hi, 255))
                elif n < -0.35 and b == 3:
                    c.set(x, y, (*soft_lo, 255))
                else:
                    c.set(x, y, (*base, 255))
        for _ in range(9):
            gx = rng.randrange(32)
            gy = rng.randrange(32)
            c.set(gx % 32, gy % 32, (*grass_blade, 255))
            c.set((gx + 1) % 32, (gy - 1) % 32, (*clover_hi, 255))
            c.set((gx - 1) % 32, (gy - 1) % 32, (*grass_blade, 255))
        c.save(TILES_DIR / f"biome_plains_forest_{variant}.png")

    w = PixelCanvas(32, 32)
    deep = hex_rgb("#2C5970")
    ripple = hex_rgb("#3A7CA0")
    trough = hex_rgb("#22475A")
    for y in range(32):
        for x in range(32):
            wave = math.sin(2 * math.pi * (x + y * 0.5) / 16.0)
            if wave > 0.72 and (y % 4 == 1):
                w.set(x, y, (*ripple, 255))
            elif wave < -0.70 and (y % 4 == 3):
                w.set(x, y, (*trough, 255))
            else:
                w.set(x, y, (*deep, 255))
    w.save(TILES_DIR / "water_deep.png")

    sand_dark = hex_rgba("#6E6957")
    sand_mid = hex_rgba("#877F69")
    sand_light = hex_rgba("#9A927A")
    foam = hex_rgba("#7AC7E8", 215)
    foam_soft = hex_rgba("#5EA5C9", 150)

    def shore_thickness(pos: int, seed: int) -> int:
        return 4 + ((pos * 7 + seed * 3) % 3)

    for side, seed in (("n", 11), ("e", 22), ("s", 33), ("w", 44)):
        sh = PixelCanvas(32, 32)
        for p in range(32):
            t = shore_thickness(p, seed)
            for d in range(t + 2):
                if side == "n":
                    x, y = p, d
                elif side == "s":
                    x, y = p, 31 - d
                elif side == "w":
                    x, y = d, p
                else:
                    x, y = 31 - d, p

                if d == 0:
                    sh.set(x, y, sand_dark)
                elif d < t - 1:
                    sh.set(x, y, sand_light if (p + d) % 3 == 0 else sand_mid)
                elif d == t - 1:
                    sh.set(x, y, sand_dark)
                elif d == t:
                    sh.set(x, y, foam if (p % 4 != 0) else foam_soft)
                elif d == t + 1 and (p % 3 == 1):
                    sh.set(x, y, foam_soft)
        sh.save(TILES_DIR / f"water_shore_{side}.png")

    # 4) 5 Deposits with distinct silhouettes & >= 6 opaque colors each
    # deposit_stone.png: Rugged pentagon boulder + 2 satellite shards
    st = PixelCanvas(32, 32)
    st.fill_polygon_315(
        [(8, 12), (14, 7), (22, 10), (23, 20), (14, 24), (7, 19)],
        hex_rgba("#CBD2D9"), hex_rgba("#9AA0A6"), hex_rgba("#838A91"), hex_rgba("#6E747B"), hex_rgba("#525860"),
    )
    st.fill_polygon_315(
        [(18, 17), (25, 14), (28, 21), (22, 26), (17, 23)],
        hex_rgba("#D8DFE6"), hex_rgba("#9AA0A6"), hex_rgba("#838A91"), hex_rgba("#646B73"), hex_rgba("#4C525A"),
    )
    st.fill_polygon_315(
        [(5, 20), (10, 18), (12, 24), (7, 26)],
        hex_rgba("#B8C0C8"), hex_rgba("#8E959E"), hex_rgba("#767D85"), hex_rgba("#5C626A"), hex_rgba("#4C525A"),
    )
    st.set(13, 12, hex_rgba("#E2E8F0"))
    st.set(14, 15, hex_rgba("#4C525A"))
    st.save(TILES_DIR / "deposit_stone.png")

    # deposit_iron_ore.png: Angular V-shaped rust-iron chunks with bright steel veins
    fe = PixelCanvas(32, 32)
    fe.fill_polygon_315(
        [(6, 10), (12, 6), (18, 12), (15, 22), (8, 20)],
        hex_rgba("#D98A68"), hex_rgba("#B86B4B"), hex_rgba("#9A583E"), hex_rgba("#6D737C"), hex_rgba("#4E4244"),
    )
    fe.fill_polygon_315(
        [(16, 11), (24, 8), (27, 17), (22, 25), (14, 22)],
        hex_rgba("#D98A68"), hex_rgba("#B86B4B"), hex_rgba("#8F543D"), hex_rgba("#6D737C"), hex_rgba("#4E4244"),
    )
    for vx, vy in ((11, 11), (12, 12), (20, 13), (21, 14), (21, 15)):
        fe.set(vx, vy, hex_rgba("#CBD5E1"))
        fe.set(vx + 1, vy, hex_rgba("#6D737C"))
    fe.save(TILES_DIR / "deposit_iron_ore.png")

    # deposit_copper_ore.png: Y-branched crystalline spikes + verdigris green oxidation
    cu = PixelCanvas(32, 32)
    cu.fill_polygon_315(
        [(11, 6), (16, 4), (19, 12), (15, 21), (9, 18)],
        hex_rgba("#FFB37A"), hex_rgba("#E87A3E"), hex_rgba("#C25E2C"), hex_rgba("#8E411E"), hex_rgba("#5C2B14"),
    )
    cu.fill_polygon_315(
        [(17, 12), (25, 9), (27, 18), (21, 25), (15, 22)],
        hex_rgba("#FFA76B"), hex_rgba("#E87A3E"), hex_rgba("#C25E2C"), hex_rgba("#8E411E"), hex_rgba("#5C2B14"),
    )
    cu.fill_polygon_315(
        [(5, 15), (11, 13), (13, 23), (7, 25)],
        hex_rgba("#FFA76B"), hex_rgba("#D46D35"), hex_rgba("#B05324"), hex_rgba("#7D391A"), hex_rgba("#5C2B14"),
    )
    for gx, gy in ((14, 11), (15, 12), (21, 16), (9, 19)):
        cu.set(gx, gy, hex_rgba("#4FB286"))
        cu.set(gx + 1, gy, hex_rgba("#2E7D5B"))
    cu.save(TILES_DIR / "deposit_copper_ore.png")

    # deposit_coal.png: Sharp faceted anthracite diamonds
    co = PixelCanvas(32, 32)
    co.fill_polygon_315(
        [(14, 6), (21, 11), (18, 21), (9, 20), (7, 12)],
        hex_rgba("#6E7B8F"), hex_rgba("#3D4450"), hex_rgba("#2B303A"), hex_rgba("#1E222A"), hex_rgba("#15181E"),
    )
    co.fill_polygon_315(
        [(18, 15), (26, 14), (27, 23), (20, 26), (15, 22)],
        hex_rgba("#5A6473"), hex_rgba("#353B45"), hex_rgba("#262A30"), hex_rgba("#1A1D24"), hex_rgba("#14171C"),
    )
    co.set(13, 10, hex_rgba("#8B99B0"))
    co.set(14, 11, hex_rgba("#5A6473"))
    co.set(22, 17, hex_rgba("#7A8699"))
    co.save(TILES_DIR / "deposit_coal.png")

    # deposit_wood.png: Fallen timber log + mossy stump with age rings
    wd = PixelCanvas(32, 32)
    wd.fill_chamfer_rect(
        5, 13, 25, 22, 2,
        lambda x, y: (
            hex_rgba("#B5784A") if y <= 15
            else (hex_rgba("#59361E") if y >= 20
                  else (hex_rgba("#7A4B2A") if (x % 4 == 0 or bayer2x2(x, y) == 3) else hex_rgba("#8C5832")))
        ),
        outline=OUTLINE_RGBA,
    )
    wd.fill_rect(22, 15, 24, 20, hex_rgba("#D4A373"))
    wd.set(23, 17, hex_rgba("#8C5832"))
    wd.set(23, 18, hex_rgba("#8C5832"))
    wd.fill_chamfer_rect(
        9, 7, 17, 14, 2,
        lambda x, y: hex_rgba("#D4A373") if (11 <= x <= 15 and 9 <= y <= 12) else hex_rgba("#7C4E2D"),
        outline=OUTLINE_RGBA,
    )
    wd.set(13, 10, hex_rgba("#6E4224"))
    wd.save(TILES_DIR / "deposit_wood.png")

    # 5) 3 Environmental Props (32x32 transparent bg)
    for fname, r1, r2, c_hi, c_mid, c_sh in (
        ("prop_tree_a.png", 9.0, 5.2, "#5D874E", "#3E5C3A", "#283D27"),
        ("prop_tree_b.png", 8.2, 5.5, "#6A9455", "#466840", "#2C4229"),
    ):
        pt = PixelCanvas(32, 32)
        pt.fill_circle(17, 19, r1, lambda x, y: hex_rgba("#0B1016", 90), outline=None)
        pt.fill_circle(
            15, 15, r1,
            lambda x, y, ch=c_hi, cm=c_mid, cs=c_sh: (
                hex_rgba(ch) if (x + y < 27 and bayer2x2(x, y) != 3)
                else (hex_rgba(cs) if (x + y > 33) else (hex_rgba(ch) if bayer2x2(x, y) == 0 else hex_rgba(cm)))
            ),
            outline=OUTLINE_RGBA,
        )
        pt.fill_circle(
            12, 12, r2,
            lambda x, y, ch=c_hi, cm=c_mid: hex_rgba(ch) if (x + y < 23 or bayer2x2(x, y) == 0) else hex_rgba(cm),
            outline=None,
        )
        pt.fill_circle(18, 17, 3.2, lambda x, y, cs=c_sh, cm=c_mid: hex_rgba(cs) if y > 17 else hex_rgba(cm), outline=None)
        pt.save(TILES_DIR / fname)

    pr = PixelCanvas(32, 32)
    pr.fill_polygon_315(
        [(8, 14), (14, 9), (22, 12), (24, 20), (16, 23), (9, 20)],
        hex_rgba("#9AA3AE"), hex_rgba("#767E8A"), hex_rgba("#626973"), hex_rgba("#4A515B"), hex_rgba("#383E47"),
    )
    pr.set(11, 18, hex_rgba("#4E7044"))
    pr.set(12, 19, hex_rgba("#4E7044"))
    pr.set(11, 19, hex_rgba("#3A5732"))
    pr.save(TILES_DIR / "prop_rock_a.png")


# ==============================================================================
# QUALITY AUDIT & CONTACT SHEET
# ==============================================================================

def audit_image(path: Path, check_v1_no_chevron: bool = False) -> dict:
    im = Image.open(path)
    assert im.mode == "RGBA", f"{path.name}: expected RGBA, got {im.mode}"
    w, h = im.size
    px = im.load()
    opaque_pixels = {}
    color_counts = collections.Counter()
    for y in range(h):
        for x in range(w):
            col = px[x, y]
            if col[3] > 0:
                opaque_pixels[(x, y)] = col
                color_counts[col] += 1

    total_opaque = len(opaque_pixels)
    unique_colors = len(color_counts)
    max_single_pct = (color_counts.most_common(1)[0][1] / total_opaque * 100.0) if total_opaque else 0.0

    visited = set()
    max_cc = 0
    for pos, col in opaque_pixels.items():
        if pos in visited:
            continue
        q = collections.deque([pos])
        visited.add(pos)
        sz = 0
        while q:
            cx, cy = q.popleft()
            sz += 1
            for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                npos = (nx, ny)
                if npos not in visited and opaque_pixels.get(npos) == col:
                    visited.add(npos)
                    q.append(npos)
        if sz > max_cc:
            max_cc = sz
    max_cc_pct = (max_cc / total_opaque * 100.0) if total_opaque else 0.0

    if check_v1_no_chevron:
        for y in range(7, 25):
            row_cols = {px[x, y] for x in range(32)}
            assert len(row_cols) <= 2, f"{path.name} row y={y} has {len(row_cols)} colors (possible chevron!)"

    return {
        "file": path.name,
        "size": f"{w}x{h}",
        "opaque": total_opaque,
        "colors": unique_colors,
        "max_cc_pct": round(max_cc_pct, 2),
        "max_single_pct": round(max_single_pct, 2),
    }


def composite_layers(*paths: Path) -> Image.Image:
    base = Image.open(paths[0]).convert("RGBA")
    for p in paths[1:]:
        if p.exists():
            layer = Image.open(p).convert("RGBA")
            if layer.size == base.size:
                base = Image.alpha_composite(base, layer)
            else:
                ox = (base.width - layer.width) // 2
                oy = (base.height - layer.height) // 2
                tmp = Image.new("RGBA", base.size, (0, 0, 0, 0))
                tmp.paste(layer, (ox, oy))
                base = Image.alpha_composite(base, tmp)
    return base


def build_contact_sheet_wave1() -> Path:
    PREVIEWS_DIR.mkdir(parents=True, exist_ok=True)
    sheet_w, sheet_h = 1600, 1280
    canvas = Image.new("RGBA", (sheet_w, sheet_h), hex_rgba("#121821"))
    draw = ImageDraw.Draw(canvas)
    font_path = FONTS_DIR / "BeVietnamPro-SemiBold.ttf"
    font = ImageFont.truetype(str(font_path), 16) if font_path.exists() else ImageFont.load_default()
    title_font = ImageFont.truetype(str(FONTS_DIR / "BeVietnamPro-Bold.ttf"), 22) if (FONTS_DIR / "BeVietnamPro-Bold.ttf").exists() else font

    draw.text((24, 16), "MInd — Wave 1 Core Slice Contact Sheet (Nearest-Neighbor)", fill=hex_rgba("#F1F5F9"), font=title_font)

    def paste_scaled(im: Image.Image, x: int, y: int, scale: int, label: str, backdrop: Optional[Tuple[int, int, int, int]] = None) -> int:
        sw, sh = im.width * scale, im.height * scale
        draw.rectangle([x - 4, y - 4, x + sw + 4, y + sh + 4], fill=backdrop or hex_rgba("#0E141C"), outline=hex_rgba("#2A3647"))
        scaled = im.resize((sw, sh), Image.Resampling.NEAREST)
        canvas.paste(scaled, (x, y), scaled)
        draw.text((x, y + sh + 6), label, fill=hex_rgba("#A8B6C8"), font=font)
        return x + sw + 24

    y_cursor = 58
    x_cursor = 24
    draw.text((24, y_cursor), "C1 (2x scale = 320px): idle / top / emissive / composite", fill=hex_rgba("#56CCF2"), font=font)
    y_cursor += 24
    c1_items = [
        (Image.open(BUILDINGS_DIR / "C1_idle.png"), "C1_idle"),
        (Image.open(BUILDINGS_DIR / "C1_top.png"), "C1_top"),
        (Image.open(BUILDINGS_DIR / "C1_emissive.png"), "C1_emissive"),
        (composite_layers(BUILDINGS_DIR / "C1_active.png", BUILDINGS_DIR / "C1_top.png", BUILDINGS_DIR / "C1_emissive.png"), "C1 Composite"),
    ]
    for im, lbl in c1_items:
        x_cursor = paste_scaled(im, x_cursor, y_cursor, 2, lbl)

    y_cursor += 356
    x_cursor = 24
    draw.text((24, y_cursor), "K1 & M1 (3x scale = 192px): layers + K1-over-Iron composite", fill=hex_rgba("#56CCF2"), font=font)
    y_cursor += 24
    k1_bg = Image.open(TILES_DIR / "biome_plains_forest_a.png").resize((64, 64), Image.Resampling.NEAREST)
    iron = Image.open(TILES_DIR / "deposit_iron_ore.png")
    k1_bg.paste(iron, (16, 16), iron)
    k1_comp = Image.alpha_composite(k1_bg, composite_layers(BUILDINGS_DIR / "K1_active.png", BUILDINGS_DIR / "K1_top.png"))
    row2 = [
        (Image.open(BUILDINGS_DIR / "K1_idle.png"), "K1_idle"),
        (Image.open(BUILDINGS_DIR / "K1_top.png"), "K1_top"),
        (k1_comp, "K1 + Iron Ore"),
        (Image.open(BUILDINGS_DIR / "M1_active.png"), "M1_active"),
        (Image.open(BUILDINGS_DIR / "M1_emissive.png"), "M1_emissive"),
        (composite_layers(BUILDINGS_DIR / "M1_active.png", BUILDINGS_DIR / "M1_emissive.png"), "M1 Composite"),
    ]
    for im, lbl in row2:
        x_cursor = paste_scaled(im, x_cursor, y_cursor, 3, lbl)

    y_cursor += 232
    x_cursor = 24
    draw.text((24, y_cursor), "1x1 Buildings & PlayerDrone (4x scale)", fill=hex_rgba("#56CCF2"), font=font)
    y_cursor += 24
    row3 = [
        (Image.open(BUILDINGS_DIR / "V1_idle.png"), "V1_idle"),
        (Image.open(BUILDINGS_DIR / "T1b_idle.png"), "T1b_idle"),
        (Image.open(BUILDINGS_DIR / "W1_idle.png"), "W1_idle"),
        (Image.open(BUILDINGS_DIR / "W1_turret.png"), "W1_turret"),
        (composite_layers(BUILDINGS_DIR / "W1_active.png", BUILDINGS_DIR / "W1_turret.png", BUILDINGS_DIR / "W1_emissive.png"), "W1 Comp"),
        (Image.open(UNITS_DIR / "player_drone.png"), "Drone"),
        (Image.open(UNITS_DIR / "player_drone_emissive.png"), "Drone_em"),
        (composite_layers(UNITS_DIR / "player_drone.png", UNITS_DIR / "player_drone_emissive.png"), "Drone Comp"),
    ]
    for im, lbl in row3:
        x_cursor = paste_scaled(im, x_cursor, y_cursor, 4, lbl)

    y_cursor += 168
    x_cursor = 24
    draw.text((24, y_cursor), "Tiles, Auto-Tile Water Shores, 5 Deposits & 3 Props (4x scale = 128px)", fill=hex_rgba("#56CCF2"), font=font)
    y_cursor += 24
    water_n = composite_layers(TILES_DIR / "water_deep.png", TILES_DIR / "water_shore_n.png")
    water_e = composite_layers(TILES_DIR / "water_deep.png", TILES_DIR / "water_shore_e.png")
    row4 = [
        (Image.open(TILES_DIR / "biome_plains_forest_a.png"), "plains_a", False),
        (Image.open(TILES_DIR / "water_deep.png"), "water", False),
        (water_n, "shore_n", False),
        (water_e, "shore_e", False),
        (Image.open(TILES_DIR / "deposit_stone.png"), "stone", True),
        (Image.open(TILES_DIR / "deposit_iron_ore.png"), "iron", True),
        (Image.open(TILES_DIR / "deposit_copper_ore.png"), "copper", True),
        (Image.open(TILES_DIR / "deposit_coal.png"), "coal", True),
        (Image.open(TILES_DIR / "deposit_wood.png"), "wood", True),
        (Image.open(TILES_DIR / "prop_tree_a.png"), "tree_a", True),
        (Image.open(TILES_DIR / "prop_tree_b.png"), "tree_b", True),
        (Image.open(TILES_DIR / "prop_rock_a.png"), "rock_a", True),
    ]
    for im, lbl, on_grass in row4:
        sw, sh = im.width * 3, im.height * 3
        draw.rectangle([x_cursor - 3, y_cursor - 3, x_cursor + sw + 3, y_cursor + sh + 3], fill=hex_rgba("#4A5943") if on_grass else hex_rgba("#0E141C"), outline=hex_rgba("#2A3647"))
        sc = im.resize((sw, sh), Image.Resampling.NEAREST)
        canvas.paste(sc, (x_cursor, y_cursor), sc)
        draw.text((x_cursor, y_cursor + sh + 6), lbl, fill=hex_rgba("#A8B6C8"), font=font)
        x_cursor += sw + 16

    out = PREVIEWS_DIR / "contact_sheet_wave1.png"
    canvas.save(out, format="PNG")
    return out


def run_wave1() -> None:
    build_c1()
    build_k1()
    build_v1()
    build_m1()
    build_w1()
    build_t1b()
    build_player_drone()
    build_wave1_tiles()
    sheet = build_contact_sheet_wave1()

    hero_checks = [
        (BUILDINGS_DIR / "C1_idle.png", False),
        (BUILDINGS_DIR / "C1_active.png", False),
        (BUILDINGS_DIR / "K1_idle.png", False),
        (BUILDINGS_DIR / "K1_active.png", False),
        (BUILDINGS_DIR / "V1_idle.png", True),
        (BUILDINGS_DIR / "V1_active.png", True),
        (BUILDINGS_DIR / "M1_idle.png", False),
        (BUILDINGS_DIR / "M1_active.png", False),
        (BUILDINGS_DIR / "W1_idle.png", False),
        (BUILDINGS_DIR / "W1_active.png", False),
        (BUILDINGS_DIR / "W1_turret.png", False),
        (BUILDINGS_DIR / "T1b_idle.png", False),
        (BUILDINGS_DIR / "T1b_active.png", False),
        (UNITS_DIR / "player_drone.png", False),
        (TILES_DIR / "deposit_stone.png", False),
        (TILES_DIR / "deposit_iron_ore.png", False),
        (TILES_DIR / "deposit_copper_ore.png", False),
        (TILES_DIR / "deposit_coal.png", False),
        (TILES_DIR / "deposit_wood.png", False),
    ]

    all_ok = True
    print(f"{'FILE':<24} {'SIZE':<9} {'OPAQUE':>7} {'COLORS':>6} {'MAX_CC%':>8} {'MAX_1COL%':>10} {'STATUS'}")
    print("-" * 80)
    for path, is_v1 in hero_checks:
        res = audit_image(path, check_v1_no_chevron=is_v1)
        ok = res["colors"] >= 6 and res["max_cc_pct"] <= 35.0 and res["max_single_pct"] <= 35.0
        if not ok:
            all_ok = False
        status = "PASS" if ok else "FAIL"
        print(f"{res['file']:<24} {res['size']:<9} {res['opaque']:>7} {res['colors']:>6} {res['max_cc_pct']:>7.2f}% {res['max_single_pct']:>9.2f}% {status}")

    extra_files = [
        BUILDINGS_DIR / "C1_top.png",
        BUILDINGS_DIR / "C1_emissive.png",
        BUILDINGS_DIR / "K1_top.png",
        BUILDINGS_DIR / "M1_emissive.png",
        BUILDINGS_DIR / "W1_emissive.png",
        UNITS_DIR / "player_drone_emissive.png",
        TILES_DIR / "biome_plains_forest_a.png",
        TILES_DIR / "biome_plains_forest_b.png",
        TILES_DIR / "water_deep.png",
        TILES_DIR / "water_shore_n.png",
        TILES_DIR / "water_shore_e.png",
        TILES_DIR / "water_shore_s.png",
        TILES_DIR / "water_shore_w.png",
        TILES_DIR / "prop_tree_a.png",
        TILES_DIR / "prop_tree_b.png",
        TILES_DIR / "prop_rock_a.png",
        sheet,
    ]
    for p in extra_files:
        im = Image.open(p)
        assert im.mode == "RGBA", f"{p} is not RGBA"
    print(f"\nExtra layers/tiles/preview verified: {len(extra_files)} files (RGBA8).")
    print(f"Contact sheet: {sheet}")
    if not all_ok:
        raise SystemExit(1)


def main() -> None:
    parser = argparse.ArgumentParser(description="MInd Industrial Pixel Art Forge")
    parser.add_argument("--scope", choices=["wave1"], default="wave1")
    args = parser.parse_args()
    if args.scope == "wave1":
        run_wave1()


if __name__ == "__main__":
    main()
