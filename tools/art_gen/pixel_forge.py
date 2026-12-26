#!/usr/bin/env python3
"""
pixel_forge.py — Industrial Tactical Pixel Art Generator (DESIGN.md v1.2)
Generates multi-layer RGBA8 Nearest-Neighbor pixel art sprites for MInd:
  --scope wave1                  : 6 Hero buildings + player_drone + Wave 1 tiles/deposits/props
  --scope buildings              : All 81 buildings (C, K, V, M, D, T, W, R) + contact_sheet_buildings.png
  --scope resources_units_biomes : 6 Biomes, water/lava shores, 7 props, 19 deposits, 108 resource icons,
                                   17 units + emissives, 2 contact sheets
  --scope all                    : Everything above + updates MANIFEST.json visual layer paths
"""

from __future__ import annotations

import argparse
import collections
import json
import math
import random
from pathlib import Path
from typing import Callable, Dict, Iterable, List, Optional, Tuple

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
DATA_DIR = ROOT / "data"
ASSETS_DIR = ROOT / "assets"
MANIFEST_PATH = ASSETS_DIR / "MANIFEST.json"
BUILDINGS_DIR = ASSETS_DIR / "sprites" / "buildings"
UNITS_DIR = ASSETS_DIR / "sprites" / "units"
ICONS_DIR = ASSETS_DIR / "icons" / "resources"
TILES_DIR = ASSETS_DIR / "tiles"
PREVIEWS_DIR = ASSETS_DIR / "previews"
FONTS_DIR = ASSETS_DIR / "fonts"

OUTLINE_RGBA = (0x0E, 0x13, 0x1A, 255)
SEAM_DARK = (0x1E, 0x26, 0x33, 255)


def hex_rgb(h: str) -> Tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def hex_rgba(h: str, a: int = 255) -> Tuple[int, int, int, int]:
    r, g, b = hex_rgb(h)
    return (r, g, b, a)


def clamp_u8(v: float) -> int:
    return max(0, min(255, int(round(v))))


def shade_rgb(rgb: Tuple[int, int, int], factor: float) -> Tuple[int, int, int]:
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
                    self.px[x, y] = hi_col if bayer2x2(x, y) in (0, 1) else mid1_col
                elif proj > 2.2:
                    self.px[x, y] = sh_col if bayer2x2(x, y) != 0 else mid2_col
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

    def apply_315_outline_bevel(self, outline: Tuple[int, int, int, int] = OUTLINE_RGBA) -> None:
        pts = {(x, y) for y in range(self.h) for x in range(self.w) if self.get(x, y)[3] > 0}
        for (x, y) in pts:
            if any((x + nx, y + ny) not in pts for nx, ny in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                self.set(x, y, outline)
            else:
                tl = (x - 1, y) not in pts or (x, y - 1) not in pts
                br = (x + 1, y) not in pts or (x, y + 1) not in pts
                if tl and not br:
                    self.set(x, y, shade_rgba(self.get(x, y), 0.22))
                elif br and not tl:
                    self.set(x, y, shade_rgba(self.get(x, y), -0.22))

    def save(self, path: Path) -> None:
        path.parent.mkdir(parents=True, exist_ok=True)
        self.img.save(path, format="PNG")


def dither_metal(x: int, y: int, base_hex: str, seam_step: int = 16, alt_hex: Optional[str] = None) -> Tuple[int, int, int, int]:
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


def tier_colors(tier: int) -> dict[str, str]:
    if tier <= 0:
        return {"hull": "#7C5338", "alt": "#68442C", "plate": "#70757D", "trim": "#9AA0A6", "rivet": "#D6C3A5"}
    if tier == 1:
        return {"hull": "#596573", "alt": "#495461", "plate": "#8A4B3C", "trim": "#B87344", "rivet": "#CBD5E1"}
    if tier == 2:
        return {"hull": "#475261", "alt": "#3D4856", "plate": "#7A828C", "trim": "#E5A93C", "rivet": "#E2E8F0"}
    return {"hull": "#2E3947", "alt": "#242D38", "plate": "#435164", "trim": "#C7D2DF", "rivet": "#38F2D6"}


def group_accent(group: str) -> str:
    return {
        "C": "#38BDF8",
        "K": "#E5A93C",
        "V": "#7A93AC",
        "M": "#E87A3E",
        "D": "#FFE047",
        "T": "#94A3B8",
        "W": "#E64B4B",
        "R": "#38BDF8",
    }.get(group, "#94A3B8")


# ==============================================================================
# WAVE 1 CORE SLICE HERO BUILDERS (PRESERVED)
# ==============================================================================

def build_c1() -> None:
    for state in ("idle", "active"):
        c = PixelCanvas(160, 160)
        c.fill_chamfer_rect(
            3, 3, 156, 156, 20,
            lambda x, y: (
                shade_rgba(dither_metal(x, y, "#323E4E", 16, "#3A4759"), 0.22)
                if (x <= 6 or y <= 6 or x + y <= 26)
                else (shade_rgba(dither_metal(x, y, "#323E4E", 16, "#3A4759"), -0.22)
                      if (x >= 153 or y >= 153 or x + y >= 292)
                      else dither_metal(x, y, "#323E4E", 16, "#3A4759"))
            ),
            outline=OUTLINE_RGBA,
        )
        c.fill_chamfer_rect(
            18, 18, 141, 141, 24,
            lambda x, y: (
                shade_rgba(dither_metal(x, y, "#435164", 14, "#2E3947"), 0.18)
                if (x <= 20 or y <= 20)
                else (shade_rgba(dither_metal(x, y, "#435164", 14, "#2E3947"), -0.18)
                      if (x >= 139 or y >= 139)
                      else dither_metal(x, y, "#435164", 14, "#2E3947"))
            ),
            outline=OUTLINE_RGBA,
        )
        c.fill_chamfer_rect(
            34, 34, 125, 125, 22,
            lambda x, y: (
                shade_rgba(dither_metal(x, y, "#99A8BA", 12, "#C7D2DF"), 0.18)
                if (x < 80 and y < 80)
                else (shade_rgba(dither_metal(x, y, "#99A8BA", 12, "#C7D2DF"), -0.22)
                      if (x > 80 and y > 80)
                      else dither_metal(x, y, "#99A8BA", 12, "#C7D2DF"))
            ),
            outline=OUTLINE_RGBA,
        )
        c.fill_circle(
            80, 80, 36,
            lambda x, y: (
                hex_rgba("#1A222D") if math.hypot(x - 80, y - 80) > 32
                else (dither_metal(x, y, "#131922", 8, "#1D2633") if math.hypot(x - 80, y - 80) > 23
                      else dither_metal(x, y, "#0E141C", 6, "#16202C"))
            ),
            outline=OUTLINE_RGBA,
        )
        for dx, dy in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
            for step in range(36, 56):
                px, py = 80 + dx * step, 80 + dy * step
                c.fill_rect(px - 2, py - 2, px + 2, py + 2, hex_rgba("#18212C"))
                c.set(px, py, hex_rgba("#296B8A") if state == "idle" else hex_rgba("#38BDF8"))
        for bx0, by0, bx1, by1 in ((10, 10, 36, 36), (123, 10, 149, 36), (10, 123, 36, 149), (123, 123, 149, 149)):
            c.fill_chamfer_rect(
                bx0, by0, bx1, by1, 5,
                lambda x, y, x0=bx0, y0=by0, x1=bx1, y1=by1: (
                    hex_rgba("#76869A") if (x <= x0 + 2 or y <= y0 + 2)
                    else (hex_rgba("#252F3D") if (x >= x1 - 2 or y >= y1 - 2) else dither_metal(x, y, "#4B596B", 8))
                ),
                outline=OUTLINE_RGBA,
            )
            cx_b, cy_b = (bx0 + bx1) // 2, (by0 + by1) // 2
            c.draw_rivets([(bx0 + 4, by0 + 4), (bx1 - 5, by0 + 4), (bx0 + 4, by1 - 5), (bx1 - 5, by1 - 5)], hex_rgba("#C7D2DF"), hex_rgba("#1A222D"))
            c.fill_rect(cx_b - 2, cy_b - 2, cx_b + 2, cy_b + 2, OUTLINE_RGBA)
            c.fill_rect(cx_b - 1, cy_b - 1, cx_b + 1, cy_b + 1, hex_rgba("#38BDF8") if state == "active" else hex_rgba("#22688A"))
        c.draw_vents(66, 22, 28, 3, 3, True)
        c.draw_vents(66, 131, 28, 3, 3, True)
        c.draw_vents(22, 66, 28, 3, 3, False)
        c.draw_vents(131, 66, 28, 3, 3, False)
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
                px, py = int(round(80 + u * ca - v * sa)), int(round(80 + u * sa + v * ca))
                if u in (14, 33) or abs(v) == 6:
                    top.set(px, py, OUTLINE_RGBA)
                elif v < -1:
                    top.set(px, py, hex_rgba("#C7D2DF"))
                elif v > 2:
                    top.set(px, py, hex_rgba("#3D4856"))
                else:
                    top.set(px, py, dither_metal(px, py, "#7C8C9E", 6))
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
                em.set(x, y, hex_rgba("#E0F7FF") if d <= 5.0 else (hex_rgba("#38BDF8") if d <= 9.0 else hex_rgba("#1692D1", 190)))
            elif 24.0 <= d <= 26.5 and (abs(x - 80) <= 2 or abs(y - 80) <= 2):
                em.set(x, y, hex_rgba("#56CCF2", 220))
    for dx, dy in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
        for step in range(36, 56):
            px, py = 80 + dx * step, 80 + dy * step
            em.set(px, py, hex_rgba("#56CCF2"))
            em.set(px + dx, py, hex_rgba("#1D8AC4", 150))
            em.set(px, py + dy, hex_rgba("#1D8AC4", 150))
    for cx_b, cy_b in ((23, 23), (136, 23), (23, 136), (136, 136)):
        em.fill_rect(cx_b - 1, cy_b - 1, cx_b + 1, cy_b + 1, hex_rgba("#56CCF2"))
    em.save(BUILDINGS_DIR / "C1_emissive.png")


def build_k_family(bid: str, size: int, tier: int) -> None:
    """Silhouette 2: Open 4-leg truss frame seeing ore beneath + rotating _top (K1..K9)."""
    tc = tier_colors(tier)
    half = (size - 1) / 2.0
    m = 2 if size == 64 else 3
    leg_span = 16 if size == 64 else 22
    beam_w = 7 if size == 64 else 9
    ring_in = 10.5 if size == 64 else 14.5
    ring_out = 15.5 if size == 64 else 21.0

    for state in ("idle", "active"):
        c = PixelCanvas(size, size)
        for y in range(m, size - m):
            for x in range(m, size - m):
                dx, dy = abs(x - half), abs(y - half)
                in_leg = (x <= m + leg_span or x >= size - 1 - m - leg_span) and (y <= m + leg_span or y >= size - 1 - m - leg_span) and (min(x - m, size - 1 - m - x) + min(y - m, size - 1 - m - y) >= 3)
                in_outer = ((x <= m + beam_w or x >= size - 1 - m - beam_w) and (m + leg_span - 2 <= y <= size - 1 - m - leg_span + 2)) or ((y <= m + beam_w or y >= size - 1 - m - beam_w) and (m + leg_span - 2 <= x <= size - 1 - m - leg_span + 2))
                in_diag = abs(dx - dy) <= (2.8 if size == 64 else 3.6) and ring_in <= math.hypot(dx, dy) <= (half - 4)
                in_ring = ring_in <= math.hypot(dx, dy) <= ring_out
                if in_leg or in_outer or in_diag or in_ring:
                    if bid == "K5" and in_ring:
                        col = dither_metal(x, y, "#1FB89A", 6, "#0F6E5C")
                    elif bid == "K7" and in_diag:
                        col = dither_metal(x, y, "#8A4B3C", 6, "#4A261E")
                    elif in_leg:
                        col = dither_metal(x, y, tc["hull"], 7, tc["alt"])
                    elif in_outer:
                        col = dither_metal(x, y, tc["plate"], 8, tc["hull"])
                    else:
                        col = dither_metal(x, y, tc["trim"], 6, tc["hull"])
                    c.set(x, y, col)
        c.apply_315_outline_bevel()
        if tier >= 1 or bid in ("K1", "K7", "K8", "K9"):
            c.draw_hazard_stripe(m + 8, m + 3, m + 15, m + 6, 2)
            c.draw_hazard_stripe(size - m - 16, size - m - 7, size - m - 9, size - m - 4, 2)
        c.draw_rivets([(m + 4, m + 4), (size - m - 6, m + 4), (m + 4, size - m - 6), (size - m - 6, size - m - 6)], hex_rgba(tc["rivet"]), OUTLINE_RGBA)
        ind = hex_rgba("#2ED573") if state == "active" else hex_rgba("#E5A93C")
        for lx, ly in ((m + 10, m + 10), (size - m - 11, m + 10), (m + 10, size - m - 11), (size - m - 11, size - m - 11)):
            c.fill_rect(lx - 1, ly - 1, lx + 1, ly + 1, OUTLINE_RGBA)
            c.set(lx, ly, ind)
        c.save(BUILDINGS_DIR / f"{bid}_{state}.png")

    # _top.png (rotating drill / harvester / impeller / pumpjack)
    top = PixelCanvas(size, size)
    cx = cy = size // 2
    max_r = 14 if size == 64 else 21
    collar_hex = {"K2": "#529E3B", "K3": "#2FA8FF", "K5": "#1FB89A", "K6": "#38BDF8", "K7": "#FF6B2B", "K8": "#A855F7", "K9": "#38F2D6"}.get(bid, "#E5A93C")
    blade_twist = 0.04 if bid in ("K3", "K5") else (0.0 if bid == "K2" else 0.09)
    num_blades = 3 if bid == "K2" else (6 if bid in ("K8", "K9") else 4)
    for idx in range(num_blades):
        rad = math.radians(idx * (360.0 / num_blades))
        for r in range(3, max_r + 1):
            theta = rad + r * blade_twist
            for w in (-2, -1, 0, 1, 2):
                px, py = int(round(cx + r * math.cos(theta) - w * math.sin(theta))), int(round(cy + r * math.sin(theta) + w * math.cos(theta)))
                if abs(w) == 2 or r == max_r:
                    top.set(px, py, OUTLINE_RGBA)
                elif w < 0:
                    top.set(px, py, hex_rgba("#E2E8F0"))
                elif w > 0:
                    top.set(px, py, hex_rgba("#475569"))
                else:
                    top.set(px, py, hex_rgba("#94A3B8"))
    top.fill_circle(cx, cy, 7.5 if size == 64 else 10.5, lambda x, y: (
        shade_rgba(hex_rgba(collar_hex), 0.22) if (x < cx and y < cy)
        else (shade_rgba(hex_rgba(collar_hex), -0.22) if (x > cx and y > cy) else hex_rgba(collar_hex))
    ), outline=OUTLINE_RGBA)
    top.fill_circle(cx, cy, 3.2 if size == 64 else 4.5, lambda x, y: hex_rgba("#CBD5E1") if x <= cx else hex_rgba("#475569"), outline=OUTLINE_RGBA)
    top.save(BUILDINGS_DIR / f"{bid}_top.png")

    if bid in ("K4", "K5", "K7", "K8", "K9"):
        em = PixelCanvas(size, size)
        ecol = {"K4": "#FFE047", "K5": "#38F2D6", "K7": "#FF6B2B", "K8": "#F5B73B", "K9": "#38BDF8"}[bid]
        for y in range(size):
            for x in range(size):
                d = math.hypot(x - cx, y - cy)
                if 4.5 <= d <= 7.0:
                    em.set(x, y, hex_rgba(ecol, 220))
        em.fill_rect(m + 9, m + 9, m + 11, m + 11, hex_rgba(ecol))
        em.fill_rect(size - m - 12, size - m - 12, size - m - 10, size - m - 10, hex_rgba(ecol))
        em.save(BUILDINGS_DIR / f"{bid}_emissive.png")


def build_v_family(bid: str, size: int, tier: int) -> None:
    """Group V (V1..V14): Belts (0 chevrons), Pipes (V8a ceramic vs V8b glass, V9, V13), Tanks (V10), Logistics."""
    if bid in ("V1", "V3", "V12"):
        rail_hex, rail_alt, hi_hex, sh_hex, bracket_hex, trough_a, trough_b, trim = {
            "V1": ("#7C5338", "#68442C", "#A67550", "#4E321F", "#596573", "#1A2028", "#232B36", "#F5B73B"),
            "V3": ("#64748B", "#4E5C6E", "#CBD5E1", "#334155", "#94A3B8", "#161C24", "#1F2733", "#38BDF8"),
            "V12": ("#2E3947", "#232C38", "#C7D2DF", "#192029", "#38F2D6", "#12171F", "#1B222E", "#38F2D6"),
        }[bid]
        for state in ("idle", "active"):
            c = PixelCanvas(32, 32)
            for y in range(0, 7):
                for x in range(0, 32):
                    if y in (0, 6):
                        c.set(x, y, OUTLINE_RGBA)
                    elif y == 1:
                        c.set(x, y, hex_rgba(hi_hex) if x % 8 != 0 else hex_rgba(bracket_hex))
                    elif y == 5:
                        c.set(x, y, hex_rgba(sh_hex))
                    else:
                        c.set(x, y, dither_metal(x, y, rail_hex, 8, rail_alt))
            for y in range(25, 32):
                for x in range(0, 32):
                    if y in (25, 31):
                        c.set(x, y, OUTLINE_RGBA)
                    elif y == 26:
                        c.set(x, y, hex_rgba(hi_hex))
                    elif y == 30:
                        c.set(x, y, hex_rgba(sh_hex))
                    else:
                        c.set(x, y, dither_metal(x, y, rail_alt, 8, rail_hex))
            for rx in (4, 15, 26):
                for ry in (1, 26):
                    c.fill_rect(rx, ry, rx + 2, ry + 4, hex_rgba(bracket_hex))
                    c.set(rx + 1, ry + 1, hex_rgba("#E2E8F0"))
                    c.set(rx + 1, ry + 3, hex_rgba("#1E293B"))
                if state == "active" and rx == 15:
                    c.set(rx + 1, 3, hex_rgba(trim))
                    c.set(rx + 1, 28, hex_rgba(trim))
            # ZERO static chevrons in y=7..24! Only horizontal slat grain < lum 115
            for y in range(7, 25):
                for x in range(0, 32):
                    if y in (7, 24):
                        c.set(x, y, hex_rgba("#0F141B"))
                    elif y % 3 == 0:
                        c.set(x, y, hex_rgba(trough_b) if (x & 1) == 0 else hex_rgba(trough_a))
                    elif y % 3 == 1:
                        c.set(x, y, hex_rgba(trough_a) if ((x + y) & 1) == 0 else hex_rgba("#151A21"))
                    else:
                        c.set(x, y, hex_rgba("#141920") if (x & 1) == 0 else hex_rgba(trough_a))
            c.save(BUILDINGS_DIR / f"{bid}_{state}.png")
        return

    if bid in ("V8a", "V8b", "V9", "V13"):
        for state in ("idle", "active"):
            c = PixelCanvas(32, 32)
            # Horizontal cylindrical pipe (y=8..23) + vertical flanges at x=1..4 & 27..30
            for y in range(8, 24):
                for x in range(0, 32):
                    if y in (8, 23):
                        c.set(x, y, OUTLINE_RGBA)
                    elif bid == "V8a":  # Matte ceramic terracotta pipe
                        col = dither_metal(x, y, "#A86446", 8, "#8F5134")
                        c.set(x, y, shade_rgba(col, 0.22) if y <= 11 else (shade_rgba(col, -0.22) if y >= 20 else col))
                    elif bid == "V8b":  # Transparent glass pipe showing bright cyan fluid core inside!
                        if y in (9, 10, 21, 22):
                            c.set(x, y, hex_rgba("#D8F3FF") if y == 9 else hex_rgba("#64748B"))
                        elif 11 <= y <= 20:
                            c.set(x, y, hex_rgba("#A6ECFF") if y <= 13 else (hex_rgba("#156594") if y >= 19 else (hex_rgba("#38BDF8") if (x + y) % 5 != 0 else hex_rgba("#7DD3FC"))))
                    elif bid == "V9":  # Check valve + booster pump
                        col = dither_metal(x, y, "#596573", 8, "#475261")
                        c.set(x, y, shade_rgba(col, 0.22) if y <= 11 else (shade_rgba(col, -0.22) if y >= 20 else col))
                    else:  # V13 pressure dark steel pipe
                        col = dither_metal(x, y, "#3D4856", 8, "#2E3947")
                        c.set(x, y, shade_rgba(col, 0.22) if y <= 11 else (shade_rgba(col, -0.22) if y >= 20 else col))
            # End flanges
            flange_hex = "#6E747B" if bid == "V8a" else ("#475569" if bid == "V8b" else "#8A99AD")
            for fx in (0, 28):
                c.fill_rect(fx, 6, fx + 3, 25, OUTLINE_RGBA)
                c.fill_rect(fx + 1, 7, fx + 2, 24, hex_rgba(flange_hex))
                c.set(fx + 1, 8, hex_rgba("#E2E8F0"))
                c.set(fx + 2, 23, hex_rgba("#2D3748"))
            if bid == "V9":
                c.fill_circle(16, 16, 6.5, lambda x, y: hex_rgba("#F5B73B") if (x + y) % 2 == 0 else hex_rgba("#E64B4B"), outline=OUTLINE_RGBA)
                c.fill_circle(16, 16, 2.5, lambda x, y: hex_rgba("#CBD5E1"), outline=OUTLINE_RGBA)
            elif bid == "V13":
                c.fill_rect(9, 8, 11, 23, hex_rgba("#E5A93C"))
                c.fill_rect(20, 8, 22, 23, hex_rgba("#E5A93C"))
                c.fill_rect(10, 8, 10, 23, hex_rgba("#FFE047"))
                c.fill_rect(21, 8, 21, 23, hex_rgba("#FFE047"))
            c.save(BUILDINGS_DIR / f"{bid}_{state}.png")
        return

    if bid == "V10":
        # Silhouette 3: Cylindrical liquid storage tank (64x64) with sight glass
        for state in ("idle", "active"):
            c = PixelCanvas(64, 64)
            c.fill_chamfer_rect(4, 4, 59, 59, 6, lambda x, y: dither_metal(x, y, "#3D4856", 10, "#2E3947"), outline=OUTLINE_RGBA)
            c.fill_circle(
                32, 32, 24.5,
                lambda x, y: (
                    hex_rgba("#94A3B8") if (x - 32 + y - 32 < -14)
                    else (hex_rgba("#334155") if (x - 32 + y - 32 > 14)
                          else dither_metal(x, y, "#64748B", 8, "#4E5C6E"))
                ),
                outline=OUTLINE_RGBA,
            )
            c.fill_rect(28, 14, 35, 49, OUTLINE_RGBA)
            c.fill_rect(29, 15, 34, 48, hex_rgba("#1E3A5F"))
            c.fill_rect(29, 25 if state == "active" else 35, 34, 48, hex_rgba("#38BDF8"))
            c.fill_rect(30, 16, 30, 47, hex_rgba("#BAE6FD"))
            c.draw_rivets([(8, 8), (54, 8), (8, 54), (54, 54)], hex_rgba("#CBD5E1"), OUTLINE_RGBA)
            c.save(BUILDINGS_DIR / f"{bid}_{state}.png")
        return

    # V2, V14 (Storage vaults) & V4, V5, V6, V7, V11 (1x1 Logistics)
    tc = tier_colors(tier)
    for state in ("idle", "active"):
        c = PixelCanvas(size, size)
        m = 2 if size == 32 else (3 if size == 64 else 4)
        ch = 4 if size == 32 else (8 if size == 64 else 12)
        c.fill_chamfer_rect(
            m, m, size - 1 - m, size - 1 - m, ch,
            lambda x, y: (
                shade_rgba(dither_metal(x, y, tc["hull"], 8, tc["alt"]), 0.22) if (x <= m + 2 or y <= m + 2)
                else (shade_rgba(dither_metal(x, y, tc["hull"], 8, tc["alt"]), -0.22) if (x >= size - m - 3 or y >= size - m - 3)
                      else dither_metal(x, y, tc["hull"], 8, tc["alt"]))
            ),
            outline=OUTLINE_RGBA,
        )
        cx = cy = size // 2
        if bid in ("V2", "V14"):
            pad = 12 if size == 64 else 16
            c.fill_chamfer_rect(pad, pad, size - 1 - pad, size - 1 - pad, 4, lambda x, y: dither_metal(x, y, tc["plate"], 10, tc["hull"]), outline=OUTLINE_RGBA)
            c.fill_rect(cx - 2, pad + 2, cx + 2, size - pad - 3, hex_rgba("#1E2633"))
            c.fill_rect(pad + 2, cy - 2, size - pad - 3, cy + 2, hex_rgba("#1E2633"))
            c.fill_rect(cx - 4, cy - 4, cx + 4, cy + 4, hex_rgba("#F5B73B") if state == "active" else hex_rgba("#8A99AD"))
            c.draw_rivets([(m + 5, m + 5), (size - m - 7, m + 5), (m + 5, size - m - 7), (size - m - 7, size - m - 7)], hex_rgba(tc["rivet"]), OUTLINE_RGBA)
        elif bid == "V4":
            c.fill_rect(cx - 4, 3, cx + 4, 28, hex_rgba("#384352"))
            c.fill_rect(3, cy - 4, 28, cy + 4, hex_rgba("#4A586B"))
            c.fill_chamfer_rect(10, 10, 21, 21, 3, lambda x, y: hex_rgba("#8A99AD") if (x + y) % 2 == 0 else hex_rgba("#64748B"), outline=OUTLINE_RGBA)
        elif bid == "V5":
            c.fill_chamfer_rect(8, 8, 23, 23, 3, lambda x, y: hex_rgba("#E5A93C") if abs(x - 16) + abs(y - 16) < 4 else hex_rgba("#3D4856"), outline=OUTLINE_RGBA)
            c.fill_rect(14, 14, 17, 17, hex_rgba("#56CCF2"))
        elif bid == "V6":
            c.fill_rect(2, 9, 29, 22, hex_rgba("#7C8C9E"))
            c.fill_rect(2, 10, 29, 10, hex_rgba("#CBD5E1"))
            c.fill_rect(2, 21, 29, 21, hex_rgba("#334155"))
            c.fill_rect(8, 12, 23, 19, hex_rgba("#2B3543"))
        elif bid == "V7":
            c.fill_chamfer_rect(7, 7, 24, 24, 3, lambda x, y: hex_rgba("#1E293B"), outline=OUTLINE_RGBA)
            c.fill_rect(11, 11, 20, 20, hex_rgba("#38BDF8") if state == "active" else hex_rgba("#2B7A9E"))
            c.fill_rect(14, 14, 17, 17, hex_rgba("#E0F7FF"))
        elif bid == "V11":
            c.fill_chamfer_rect(7, 7, 24, 24, 3, lambda x, y: hex_rgba("#FF6B2B") if ((x + y) % 3 != 0) else hex_rgba("#1A1416"), outline=OUTLINE_RGBA)
            c.draw_hazard_stripe(6, 4, 25, 6, 2)
        c.save(BUILDINGS_DIR / f"{bid}_{state}.png")


def build_m_family(bid: str, size: int, tier: int) -> None:
    """Silhouette 4 (chamfered workshops) + M8 Silhouette 3 (3 distillation columns)."""
    if bid == "M8":
        for state in ("idle", "active"):
            c = PixelCanvas(96, 96)
            c.fill_chamfer_rect(4, 4, 91, 91, 10, lambda x, y: dither_metal(x, y, "#3D4856", 12, "#2E3947"), outline=OUTLINE_RGBA)
            c.draw_hazard_stripe(14, 6, 81, 10, 3)
            c.draw_hazard_stripe(14, 85, 81, 89, 3)
            # Overhead pipe bridge connecting 3 columns
            c.fill_rect(16, 44, 79, 51, OUTLINE_RGBA)
            c.fill_rect(17, 45, 78, 50, hex_rgba("#8A99AD"))
            c.fill_rect(17, 46, 78, 46, hex_rgba("#CBD5E1"))
            # 3 Distillation columns: Orange fuel | Olive lubricant | White plastic
            cols = [(22, 48, "#FF6B2B"), (48, 48, "#B5C43B"), (74, 48, "#E2E8F0")]
            for cx_col, cy_col, seg_hex in cols:
                c.fill_circle(
                    cx_col, cy_col, 13.5,
                    lambda x, y, bx=cx_col, by=cy_col: (
                        hex_rgba("#94A3B8") if (x - bx < -5)
                        else (hex_rgba("#334155") if (x - bx > 5) else dither_metal(x, y, "#64748B", 6, "#4E5C6E"))
                    ),
                    outline=OUTLINE_RGBA,
                )
                c.fill_circle(cx_col, cy_col, 6.5, lambda x, y, sh=seg_hex: hex_rgba(sh) if state == "active" else shade_rgba(hex_rgba(sh), -0.30), outline=OUTLINE_RGBA)
                c.set(cx_col - 2, cy_col - 2, hex_rgba("#FFFFFF"))
            c.draw_rivets([(8, 8), (86, 8), (8, 86), (86, 86)], hex_rgba("#E2E8F0"), OUTLINE_RGBA)
            c.save(BUILDINGS_DIR / f"M8_{state}.png")
        em = PixelCanvas(96, 96)
        for cx_col, seg_hex in ((22, "#FF6B2B"), (48, "#B5C43B"), (74, "#F8FAFC")):
            em.fill_circle(cx_col, 48, 5.0, lambda x, y, sh=seg_hex: hex_rgba(sh), outline=None)
        em.save(BUILDINGS_DIR / "M8_emissive.png")
        return

    tc = tier_colors(tier)
    glow_hex = {
        "M2": "#F5B73B", "M3": "#FFE047", "M4": "#F5B73B", "M5": "#76FF03", "M6": "#38BDF8",
        "M7": "#60A5FA", "M9": "#2ED573", "M10": "#22C55E", "M11": "#FF5252", "M12": "#38BDF8",
        "M13": "#38BDF8", "M14": "#38F2D6", "M15": "#FFE047", "M16": "#FF6B2B",
    }.get(bid, "#FF6B2B")

    m = 3 if size == 64 else 4
    ch = 8 if size == 64 else 12
    cx = cy = size // 2
    for state in ("idle", "active"):
        c = PixelCanvas(size, size)
        c.fill_chamfer_rect(
            m, m, size - 1 - m, size - 1 - m, ch,
            lambda x, y: (
                shade_rgba(dither_metal(x, y, tc["plate"], 12, tc["hull"]), 0.22) if (x <= m + 2 or y <= m + 2)
                else (shade_rgba(dither_metal(x, y, tc["plate"], 12, tc["hull"]), -0.22) if (x >= size - m - 3 or y >= size - m - 3)
                      else dither_metal(x, y, tc["plate"], 12, tc["hull"]))
            ),
            outline=OUTLINE_RGBA,
        )
        inset = 10 if size == 64 else 14
        c.fill_chamfer_rect(
            inset, inset, size - 1 - inset, size - 1 - inset, ch - 2,
            lambda x, y: dither_metal(x, y, tc["hull"], 10, tc["alt"]),
            outline=OUTLINE_RGBA,
        )
        # Vents & corner clamps
        c.draw_vents(cx - 10, m + 2, 20, 2, 2, True)
        c.draw_vents(cx - 10, size - m - 6, 20, 2, 2, True)
        c.draw_rivets([(m + 5, m + 5), (size - m - 7, m + 5), (m + 5, size - m - 7), (size - m - 7, size - m - 7)], hex_rgba(tc["rivet"]), OUTLINE_RGBA)
        if tier >= 2:
            c.draw_hazard_stripe(inset + 4, inset - 3, size - inset - 5, inset - 1, 3)

        # Exposed functional chamber with distinct silhouette per machine (M2..M16)
        pit_r = 12 if size == 64 else 20
        c.fill_chamfer_rect(cx - pit_r, cy - pit_r, cx + pit_r, cy + pit_r, 4, lambda x, y: hex_rgba("#141920"), outline=OUTLINE_RGBA)
        core_col = hex_rgba(glow_hex) if state == "active" else shade_rgba(hex_rgba(glow_hex), -0.40)
        if bid in ("M2", "M4"):
            # Twin counter-rotating crusher rollers / drum
            for ry_off in (-pit_r // 2, pit_r // 2 - 2):
                c.fill_rect(cx - pit_r + 3, cy + ry_off - 3, cx + pit_r - 3, cy + ry_off + 3, hex_rgba("#64748B"))
                for tx in range(cx - pit_r + 4, cx + pit_r - 3, 4):
                    c.fill_rect(tx, cy + ry_off - 3, tx + 1, cy + ry_off + 3, hex_rgba("#CBD5E1"))
            c.fill_rect(cx - 4, cy - 2, cx + 4, cy + 2, core_col)
        elif bid == "M3":
            # Crucible furnace + dual side alloy ingots
            c.fill_chamfer_rect(cx - 9, cy - 9, cx + 9, cy + 9, 3, lambda x, y: core_col if (x + y) % 3 != 0 else hex_rgba("#FF6B2B"), outline=OUTLINE_RGBA)
            c.fill_rect(cx - pit_r + 2, cy - 4, cx - 10, cy + 4, hex_rgba("#CBD5E1"))
            c.fill_rect(cx + 10, cy - 4, cx + pit_r - 2, cy + 4, hex_rgba("#CBD5E1"))
        elif bid in ("M5", "M9"):
            # Twin chemical/biomass vats + copper/steel electrodes
            for vx_off in (-6, 6):
                c.fill_circle(cx + vx_off, cy, 5.5, lambda x, y: core_col if ((x + y) % 3 != 0) else hex_rgba("#B8EEFF"), outline=OUTLINE_RGBA)
            c.fill_rect(cx - 1, cy - pit_r + 2, cx + 1, cy + pit_r - 2, hex_rgba("#B87344"))
        elif bid in ("M6", "M12"):
            # Cryo cooling coil + 4-blade condenser fan
            for ang in (0, 45, 90, 135):
                rad = math.radians(ang)
                for r in range(-pit_r + 4, pit_r - 3):
                    c.set(int(round(cx + r * math.cos(rad))), int(round(cy + r * math.sin(rad))), hex_rgba("#94A3B8"))
            c.fill_circle(cx, cy, 5.0, lambda x, y: core_col, outline=OUTLINE_RGBA)
        elif bid == "M7":
            # 3 graphite arc electrodes forming triangle around electric plasma
            c.fill_circle(cx, cy, 7.0, lambda x, y: core_col, outline=None)
            for ex, ey in ((cx, cy - 8), (cx - 7, cy + 6), (cx + 7, cy + 6)):
                c.fill_circle(ex, ey, 3.2, lambda x, y: hex_rgba("#334155"), outline=OUTLINE_RGBA)
        elif bid in ("M10", "M13"):
            # Precision green/cyan PCB wafer tray + gold trace bus
            c.fill_rect(cx - pit_r + 4, cy - pit_r + 4, cx + pit_r - 4, cy + pit_r - 4, hex_rgba("#166534") if bid == "M10" else hex_rgba("#0E4F6E"))
            for gx in range(cx - pit_r + 6, cx + pit_r - 4, 5):
                c.fill_rect(gx, cy - pit_r + 5, gx, cy + pit_r - 5, hex_rgba("#FACC15") if bid == "M10" else hex_rgba("#38BDF8"))
            c.fill_rect(cx - 4, cy - 4, cx + 4, cy + 4, core_col)
        elif bid == "M14":
            # X-truss superframe assembly jig
            for step in range(-pit_r + 4, pit_r - 3):
                c.fill_rect(cx + step - 1, cy + step - 1, cx + step + 1, cy + step + 1, hex_rgba("#C7D2DF"))
                c.fill_rect(cx + step - 1, cy - step - 1, cx + step + 1, cy - step + 1, hex_rgba("#C7D2DF"))
            c.fill_rect(cx - 4, cy - 4, cx + 4, cy + 4, core_col)
        elif bid == "M15":
            # Magnetic containment ring around energy core
            c.fill_circle(cx, cy, 13.0, lambda x, y: hex_rgba("#C7D2DF") if math.hypot(x - cx, y - cy) > 8.5 else core_col, outline=OUTLINE_RGBA)
        else:
            # M11 / M16 munitions & explosive press: twin shell casings + warning core
            for sx in (cx - 8, cx + 4):
                c.fill_rect(sx, cy - 8, sx + 4, cy + 8, hex_rgba("#EF4444") if bid == "M11" else hex_rgba("#94A3B8"))
                c.fill_rect(sx, cy - 2, sx + 4, cy + 2, hex_rgba("#181E27"))
            c.fill_rect(cx - 3, cy - 3, cx + 3, cy + 3, core_col)
        c.save(BUILDINGS_DIR / f"{bid}_{state}.png")

    em = PixelCanvas(size, size)
    em_r = 8 if size == 64 else 14
    em.fill_circle(cx, cy, em_r, lambda x, y: hex_rgba("#FFFFFF") if math.hypot(x - cx, y - cy) < 3.5 else hex_rgba(glow_hex, 220), outline=None)
    em.save(BUILDINGS_DIR / f"{bid}_emissive.png")


def build_d_family(bid: str, size: int, tier: int) -> None:
    """Group D (D1..D8): Power generators, pylons (D2a/D2b), solar, geothermal, 4x4 core reactor."""
    tc = tier_colors(tier)
    cx = cy = size // 2
    if bid in ("D2a", "D2b"):
        for state in ("idle", "active"):
            c = PixelCanvas(size, size)
            if bid == "D2a":  # 1x1 single pole + 2 yellow insulators
                c.fill_chamfer_rect(6, 6, 25, 25, 4, lambda x, y: dither_metal(x, y, "#4A5563", 6, "#38424E"), outline=OUTLINE_RGBA)
                c.fill_circle(16, 16, 6.5, lambda x, y: hex_rgba("#8A99AD") if x < 16 else hex_rgba("#3D4856"), outline=OUTLINE_RGBA)
                for ix in (11, 21):
                    c.fill_circle(ix, 16, 3.0, lambda x, y: hex_rgba("#FFE047") if state == "active" else hex_rgba("#C9A82C"), outline=OUTLINE_RGBA)
            else:  # 2x2 X-truss pylon tower + 4 large insulators
                c.fill_chamfer_rect(6, 6, 57, 57, 8, lambda x, y: dither_metal(x, y, "#3D4856", 8, "#2E3947") if (abs(x - 32) <= 5 or abs(y - 32) <= 5 or abs(abs(x - 32) - abs(y - 32)) <= 4) else (0, 0, 0, 0), outline=OUTLINE_RGBA)
                c.apply_315_outline_bevel()
                for ix, iy in ((14, 14), (49, 14), (14, 49), (49, 49)):
                    c.fill_circle(ix, iy, 5.5, lambda x, y: hex_rgba("#FFE047"), outline=OUTLINE_RGBA)
                c.fill_circle(32, 32, 9.0, lambda x, y: hex_rgba("#FFE047") if math.hypot(x - 32, y - 32) < 5 else hex_rgba("#64748B"), outline=OUTLINE_RGBA)
            c.save(BUILDINGS_DIR / f"{bid}_{state}.png")
        em = PixelCanvas(size, size)
        if bid == "D2a":
            em.fill_rect(10, 15, 12, 17, hex_rgba("#FFE047"))
            em.fill_rect(20, 15, 22, 17, hex_rgba("#FFE047"))
        else:
            for ix, iy in ((14, 14), (49, 14), (14, 49), (49, 49)):
                em.fill_circle(ix, iy, 3.0, lambda x, y: hex_rgba("#FFE047"), outline=None)
            em.fill_circle(32, 32, 4.5, lambda x, y: hex_rgba("#FFF7CC"), outline=None)
        em.save(BUILDINGS_DIR / f"{bid}_emissive.png")
        return

    for state in ("idle", "active"):
        c = PixelCanvas(size, size)
        m = 2 if size == 32 else (3 if size == 64 else 4)
        ch = 4 if size == 32 else (8 if size == 64 else 16)
        c.fill_chamfer_rect(
            m, m, size - 1 - m, size - 1 - m, ch,
            lambda x, y: (
                shade_rgba(dither_metal(x, y, tc["hull"], 12, tc["alt"]), 0.22) if (x <= m + 2 or y <= m + 2)
                else (shade_rgba(dither_metal(x, y, tc["hull"], 12, tc["alt"]), -0.22) if (x >= size - m - 3 or y >= size - m - 3)
                      else dither_metal(x, y, tc["hull"], 12, tc["alt"]))
            ),
            outline=OUTLINE_RGBA,
        )
        if bid == "D1":
            c.fill_circle(cx, cy, 22, lambda x, y: dither_metal(x, y, "#8A4B3C", 8, "#B87344"), outline=OUTLINE_RGBA)
            c.fill_circle(cx, cy, 14, lambda x, y: hex_rgba("#1A222D"), outline=OUTLINE_RGBA)
        elif bid == "D3":
            for bx in (14, 34):
                for by in (14, 34):
                    c.fill_chamfer_rect(bx, by, bx + 15, by + 15, 2, lambda x, y: hex_rgba("#22C55E") if state == "active" else hex_rgba("#166534"), outline=OUTLINE_RGBA)
                    c.fill_rect(bx + 5, by + 2, bx + 10, by + 4, hex_rgba("#FFE047"))
        elif bid == "D4":
            c.fill_chamfer_rect(8, 8, 23, 23, 3, lambda x, y: hex_rgba("#FFE047") if (abs(x - 16) + abs(y - 16) <= 4 and x >= 14) else hex_rgba("#2E3947"), outline=OUTLINE_RGBA)
        elif bid == "D5":
            for px0 in (8, 34):
                for py0 in (8, 34):
                    c.fill_rect(px0, py0, px0 + 21, py0 + 21, OUTLINE_RGBA)
                    for y in range(py0 + 1, py0 + 21):
                        for x in range(px0 + 1, px0 + 21):
                            c.set(x, y, hex_rgba("#38BDF8") if (x % 5 == 0 or y % 5 == 0) else hex_rgba("#1E3A5F"))
        elif bid == "D6":
            c.fill_circle(cx, cy, 34, lambda x, y: dither_metal(x, y, "#3B3438", 10, "#4A3F40"), outline=OUTLINE_RGBA)
            c.fill_circle(cx, cy, 22, lambda x, y: hex_rgba("#FF6B2B") if ((x + y) % 4 == 0) else hex_rgba("#D94E1F"), outline=OUTLINE_RGBA)
        elif bid == "D7":
            for dy_off in (-20, 20):
                c.fill_chamfer_rect(16, cy + dy_off - 12, 79, cy + dy_off + 12, 4, lambda x, y: dither_metal(x, y, "#64748B", 8, "#475569"), outline=OUTLINE_RGBA)
            c.fill_circle(cx, cy, 18, lambda x, y: hex_rgba("#FFE047") if math.hypot(x - cx, y - cy) < 8 else hex_rgba("#334155"), outline=OUTLINE_RGBA)
        elif bid == "D8":
            c.fill_chamfer_rect(14, 14, 113, 113, 18, lambda x, y: dither_metal(x, y, "#435164", 12, "#2E3947"), outline=OUTLINE_RGBA)
            c.fill_circle(64, 64, 34, lambda x, y: hex_rgba("#131922"), outline=OUTLINE_RGBA)
            c.fill_circle(64, 64, 22, lambda x, y: hex_rgba("#38BDF8") if state == "active" else hex_rgba("#1E4E68"), outline=OUTLINE_RGBA)
            c.draw_hazard_stripe(22, 6, 105, 10, 4)
            c.draw_hazard_stripe(22, 117, 105, 121, 4)
        c.draw_rivets([(m + 5, m + 5), (size - m - 7, m + 5), (m + 5, size - m - 7), (size - m - 7, size - m - 7)], hex_rgba(tc["rivet"]), OUTLINE_RGBA)
        c.save(BUILDINGS_DIR / f"{bid}_{state}.png")

    if bid in ("D1", "D6", "D8"):
        top = PixelCanvas(size, size)
        rad_len = 13 if size == 64 else (20 if size == 96 else 28)
        for idx in range(6):
            ang = math.radians(idx * 60)
            for r in range(4, rad_len + 1):
                for w in (-2, -1, 0, 1, 2):
                    px, py = int(round(cx + r * math.cos(ang) - w * math.sin(ang))), int(round(cy + r * math.sin(ang) + w * math.cos(ang)))
                    top.set(px, py, OUTLINE_RGBA if abs(w) == 2 or r == rad_len else (hex_rgba("#E2E8F0") if w < 0 else hex_rgba("#64748B")))
        top.fill_circle(cx, cy, 7 if size < 128 else 11, lambda x, y: hex_rgba("#FFE047") if bid != "D8" else hex_rgba("#C7D2DF"), outline=OUTLINE_RGBA)
        top.save(BUILDINGS_DIR / f"{bid}_top.png")

    em = PixelCanvas(size, size)
    ecol = "#38F2D6" if bid == "D8" else ("#FF6B2B" if bid == "D6" else ("#22C55E" if bid == "D3" else "#FFE047"))
    em_r = 16 if bid == "D8" else (12 if size == 96 else (8 if size == 64 else 4))
    em.fill_circle(cx, cy, em_r, lambda x, y: hex_rgba("#FFFFFF") if math.hypot(x - cx, y - cy) < 4 else hex_rgba(ecol, 220), outline=None)
    em.save(BUILDINGS_DIR / f"{bid}_emissive.png")


def build_t_family(bid: str, size: int, tier: int) -> None:
    """Group T (T1a..T11): 3D beveled walls, traps, radar, repair, shield."""
    tc = tier_colors(tier)
    cx = cy = size // 2
    for state in ("idle", "active"):
        c = PixelCanvas(size, size)
        if bid == "T1a":
            c.fill_chamfer_rect(1, 1, 30, 30, 1, lambda x, y: (
                hex_rgba("#A67550") if abs(x - y) <= 1 or abs(x + y - 31) <= 1
                else (hex_rgba("#59361E") if x % 7 == 0 else dither_metal(x, y, "#8C5832", 7, "#734626"))
            ), outline=OUTLINE_RGBA)
            c.draw_rivets([(3, 3), (27, 3), (3, 27), (27, 27)], hex_rgba("#CBD5E1"), OUTLINE_RGBA)
        elif bid == "T2":
            c.fill_chamfer_rect(1, 1, 30, 30, 2, lambda x, y: dither_metal(x, y, "#8A4B3C", 8, "#596573") if (6 <= x <= 25 and 6 <= y <= 25) else dither_metal(x, y, "#596573", 6, "#475261"), outline=OUTLINE_RGBA)
        elif bid == "T3":
            c.fill_chamfer_rect(1, 1, 30, 30, 2, lambda x, y: (
                hex_rgba("#2ED573") if (state == "active" and 14 <= x <= 17 and 5 <= y <= 26)
                else (hex_rgba("#181E27") if (state == "idle" and 15 <= x <= 16) else dither_metal(x, y, "#64748B", 7, "#475569"))
            ), outline=OUTLINE_RGBA)
        elif bid == "T4a":
            c.fill_chamfer_rect(2, 2, 29, 29, 3, lambda x, y: (
                hex_rgba("#FFE7A8") if math.hypot(x - 15.5, y - 15.5) < 3.5
                else (hex_rgba("#FFD580") if math.hypot(x - 15.5, y - 15.5) < 6.5
                      else (dither_metal(x, y, "#E8921F", 6, "#C46E10") if (x % 5 != 0 and y % 5 != 0)
                            else dither_metal(x, y, "#596573", 6, "#3D4856")))
            ), outline=OUTLINE_RGBA)
            c.draw_rivets([(5, 5), (25, 5), (5, 25), (25, 25)], hex_rgba("#CBD5E1"), SEAM_DARK)
        elif bid == "T4b":
            c.fill_circle(16, 16, 12.5, lambda x, y: dither_metal(x, y, "#3D4856", 5, "#2E3947"), outline=OUTLINE_RGBA)
            c.fill_circle(16, 16, 4.0, lambda x, y: hex_rgba("#FF5252") if state == "active" else hex_rgba("#A83232"), outline=OUTLINE_RGBA)
            c.draw_rivets([(9, 9), (22, 9), (9, 22), (22, 22)], hex_rgba("#E5A93C"), OUTLINE_RGBA)
        elif bid in ("T6a", "T6b"):
            m = 1 if size == 32 else 2
            c.fill_chamfer_rect(m, m, size - 1 - m, size - 1 - m, 3 if size == 32 else 6, lambda x, y: (
                hex_rgba("#B2BAC4") if (x <= m + 2 or y <= m + 2)
                else (hex_rgba("#5C646E") if (x >= size - m - 3 or y >= size - m - 3)
                      else (hex_rgba("#475261") if (size == 64 and (abs(x - 32) <= 2 or abs(y - 32) <= 2)) else dither_metal(x, y, "#8C949E", 10, "#767E88")))
            ), outline=OUTLINE_RGBA)
            c.draw_rivets([(m + 3, m + 3), (size - m - 5, m + 3), (m + 3, size - m - 5), (size - m - 5, size - m - 5)], hex_rgba("#CBD5E1"), OUTLINE_RGBA)
        elif bid in ("T7a", "T7b"):
            m = 1 if size == 32 else 2
            c.fill_chamfer_rect(m, m, size - 1 - m, size - 1 - m, 3 if size == 32 else 6, lambda x, y: dither_metal(x, y, "#465566", 8, "#334155"), outline=OUTLINE_RGBA)
            pts = [(16, 16)] if size == 32 else [(14, 14), (49, 14), (14, 49), (49, 49)]
            for px_r, py_r in pts:
                c.fill_circle(px_r, py_r, 3.5, lambda x, y: hex_rgba("#FF9F5A"), outline=OUTLINE_RGBA)
        elif bid == "T8":
            c.fill_chamfer_rect(1, 1, 30, 30, 3, lambda x, y: hex_rgba("#1A2028") if (10 <= y <= 21 and 4 <= x <= 27) else dither_metal(x, y, "#596573", 8, "#475261"), outline=OUTLINE_RGBA)
        elif bid in ("T10a", "T10b"):
            m = 1 if size == 32 else 2
            c.fill_chamfer_rect(m, m, size - 1 - m, size - 1 - m, 4 if size == 32 else 8, lambda x, y: (
                hex_rgba("#C7D2DF") if (x <= m + 2 or y <= m + 2)
                else (hex_rgba("#1E2633") if (x >= size - m - 3 or y >= size - m - 3) else dither_metal(x, y, "#2E3947", 8, "#435164"))
            ), outline=OUTLINE_RGBA)
            c.fill_circle(cx, cy, 4.5 if size == 32 else 10.0, lambda x, y: hex_rgba("#38F2D6"), outline=OUTLINE_RGBA)
        else:  # T5 (64), T9 (64), T11 (96)
            m = 3 if size == 64 else 4
            c.fill_chamfer_rect(m, m, size - 1 - m, size - 1 - m, 8 if size == 64 else 14, lambda x, y: dither_metal(x, y, tc["hull"], 10, tc["alt"]), outline=OUTLINE_RGBA)
            col = "#2ED573" if bid == "T5" else ("#22C55E" if bid == "T9" else "#38F2D6")
            c.fill_circle(cx, cy, 14 if size == 64 else 22, lambda x, y, ch=col: hex_rgba(ch) if math.hypot(x - cx, y - cy) < 6 else hex_rgba("#1A222D"), outline=OUTLINE_RGBA)
        c.save(BUILDINGS_DIR / f"{bid}_{state}.png")

    if bid == "T5":
        top = PixelCanvas(64, 64)
        top.fill_circle(32, 32, 16, lambda x, y: hex_rgba("#CBD5E1") if x >= 32 else hex_rgba("#475569"), outline=OUTLINE_RGBA)
        top.fill_rect(32, 30, 50, 33, hex_rgba("#2ED573"))
        top.save(BUILDINGS_DIR / "T5_top.png")

    if bid in ("T4b", "T5", "T7b", "T9", "T10a", "T10b", "T11"):
        em = PixelCanvas(size, size)
        ecol = {"T4b": "#FF5252", "T5": "#2ED573", "T7b": "#7DD3FC", "T9": "#22C55E", "T10a": "#38F2D6", "T10b": "#38F2D6", "T11": "#38F2D6"}[bid]
        em.fill_circle(cx, cy, 4 if size == 32 else (8 if size == 64 else 16), lambda x, y: hex_rgba(ecol), outline=None)
        em.save(BUILDINGS_DIR / f"{bid}_emissive.png")


def build_w_family(bid: str, size: int, t_size: int, tier: int) -> None:
    """Group W (W2..W9): Octagonal base + East-facing _turret.png + _emissive.png."""
    tc = tier_colors(tier)
    cx = cy = size // 2
    for state in ("idle", "active"):
        c = PixelCanvas(size, size)
        m = 2 if size == 32 else (4 if size == 64 else 6)
        ch = 6 if size == 32 else (12 if size == 64 else 18)
        c.fill_chamfer_rect(
            m, m, size - 1 - m, size - 1 - m, ch,
            lambda x, y: (
                shade_rgba(dither_metal(x, y, tc["hull"], 9, tc["alt"]), 0.22) if (x <= m + 2 or y <= m + 2)
                else (shade_rgba(dither_metal(x, y, tc["hull"], 9, tc["alt"]), -0.22) if (x >= size - m - 3 or y >= size - m - 3)
                      else dither_metal(x, y, tc["hull"], 9, tc["alt"]))
            ),
            outline=OUTLINE_RGBA,
        )
        c.fill_circle(cx, cy, size * 0.28, lambda x, y: hex_rgba("#1A222D") if math.hypot(x - cx, y - cy) < size * 0.20 else hex_rgba("#475569"), outline=OUTLINE_RGBA)
        c.draw_rivets([(m + 4, m + 4), (size - m - 6, m + 4), (m + 4, size - m - 6), (size - m - 6, size - m - 6)], hex_rgba(tc["rivet"]), OUTLINE_RGBA)
        c.save(BUILDINGS_DIR / f"{bid}_{state}.png")

    # Turret pointing East (+X)
    t = PixelCanvas(t_size, t_size)
    tc_x = tc_y = t_size // 2
    body_r = int(t_size * 0.30)
    trim_hex = {"W2": "#F5B73B", "W5": "#FF6B2B", "W7": "#38BDF8", "W8": "#2ED573", "W9": "#FF4D4F"}.get(bid, "#E64B4B")
    t.fill_chamfer_rect(
        max(1, tc_x - body_r - 2), tc_y - body_r, tc_x + body_r - 2, tc_y + body_r, max(2, body_r // 2),
        lambda x, y: (
            shade_rgba(hex_rgba(trim_hex), 0.25) if y <= tc_y - body_r + 2
            else (shade_rgba(hex_rgba(trim_hex), -0.30) if y >= tc_y + body_r - 2
                  else dither_metal(x, y, trim_hex, 5))
        ),
        outline=OUTLINE_RGBA,
    )
    # Barrel geometry by weapon type
    if bid == "W2":
        t.fill_chamfer_rect(3, 4, 15, 15, 2, lambda x, y: hex_rgba("#F5B73B") if y <= 5 else (hex_rgba("#8A6218") if y >= 14 else dither_metal(x, y, "#64748B", 4, "#475569")), outline=OUTLINE_RGBA)
        t.fill_circle(tc_x, tc_y, 4.5, lambda x, y: hex_rgba("#E2E8F0") if x < tc_x else hex_rgba("#94A3B8"), outline=SEAM_DARK)
        t.fill_rect(14, 7, 18, 12, OUTLINE_RGBA)
        t.fill_rect(14, 8, 17, 11, hex_rgba("#CBD5E1"))
    elif bid in ("W3", "W4", "W9"):
        offsets = (-4, 4) if bid in ("W3", "W9") else (-6, -2, 2, 6)
        bw = 2 if bid != "W4" else 1
        for off in offsets:
            t.fill_rect(tc_x, tc_y + off - bw, t_size - 2, tc_y + off + bw, OUTLINE_RGBA)
            t.fill_rect(tc_x + 1, tc_y + off - bw + 1, t_size - 3, tc_y + off + bw - 1, hex_rgba("#94A3B8"))
    elif bid == "W7":
        for off in (-4, 4):
            t.fill_rect(tc_x, tc_y + off - 2, t_size - 3, tc_y + off + 2, OUTLINE_RGBA)
            t.fill_rect(tc_x + 1, tc_y + off - 1, t_size - 4, tc_y + off + 1, hex_rgba("#38BDF8"))
    else:
        t.fill_rect(tc_x, tc_y - 4, t_size - 2, tc_y + 4, OUTLINE_RGBA)
        t.fill_rect(tc_x + 1, tc_y - 3, t_size - 3, tc_y + 3, hex_rgba("#64748B"))
        t.fill_rect(tc_x + 1, tc_y - 3, t_size - 3, tc_y - 2, hex_rgba("#CBD5E1"))
    t.save(BUILDINGS_DIR / f"{bid}_turret.png")

    em = PixelCanvas(size, size)
    em.fill_rect(4, cy - 1, 5, cy + 1, hex_rgba(trim_hex))
    em.fill_rect(size - 6, cy - 1, size - 5, cy + 1, hex_rgba(trim_hex))
    em.save(BUILDINGS_DIR / f"{bid}_emissive.png")


def build_r_family(bid: str, size: int, tier: int) -> None:
    """Group R (R1..R6): Robot assembly bays with hazard pad, blueprint cross & R6 4x4 East entry gate."""
    tc = tier_colors(tier)
    cx = cy = size // 2
    m = 3 if size == 64 else (4 if size == 96 else 5)
    ch = 8 if size == 64 else (12 if size == 96 else 16)
    for state in ("idle", "active"):
        c = PixelCanvas(size, size)
        c.fill_chamfer_rect(
            m, m, size - 1 - m, size - 1 - m, ch,
            lambda x, y: dither_metal(x, y, tc["hull"], 12, tc["alt"]),
            outline=OUTLINE_RGBA,
        )
        pad = 12 if size == 64 else (16 if size == 96 else 20)
        c.fill_chamfer_rect(pad, pad, size - 1 - pad, size - 1 - pad, 6, lambda x, y: (
            hex_rgba("#38BDF8") if (abs(x - cx) <= 1 or abs(y - cy) <= 1)
            else dither_metal(x, y, "#132133", 8, "#1A2E47")
        ), outline=OUTLINE_RGBA)
        c.draw_hazard_stripe(pad, m + 2, size - 1 - pad, m + 6, 3)
        c.draw_hazard_stripe(pad, size - 1 - m - 6, size - 1 - pad, size - 1 - m - 2, 3)
        if bid == "R6":
            # Open East entry gate + runway chevrons pointing West into bay
            c.fill_rect(size - 24, cy - 22, size - 1, cy + 22, hex_rgba("#1A222D"))
            c.draw_hazard_stripe(size - 24, cy - 24, size - 4, cy - 20, 3)
            c.draw_hazard_stripe(size - 24, cy + 20, size - 4, cy + 24, 3)
        c.draw_rivets([(m + 5, m + 5), (size - m - 7, m + 5), (m + 5, size - m - 7), (size - m - 7, size - m - 7)], hex_rgba(tc["rivet"]), OUTLINE_RGBA)
        c.save(BUILDINGS_DIR / f"{bid}_{state}.png")

    em = PixelCanvas(size, size)
    ecol = "#FFE047" if bid == "R5" else "#56CCF2"
    em.fill_circle(cx, cy, 6 if size < 128 else 12, lambda x, y: hex_rgba(ecol, 220), outline=None)
    em.fill_rect(m + 6, m + 6, m + 8, m + 8, hex_rgba("#F5B73B"))
    em.fill_rect(size - m - 9, size - m - 9, size - m - 7, size - m - 7, hex_rgba("#F5B73B"))
    em.save(BUILDINGS_DIR / f"{bid}_emissive.png")


def build_all_buildings() -> None:
    man = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    for b in man["buildings"]:
        bid = b["building_id"]
        grp = b["group"]
        tier = int(b["tier"])
        size = int(b["canvas_px"])
        if bid == "C1":
            build_c1()
        elif bid == "V1":
            build_v_family("V1", 32, 0)
        elif bid == "T1b":
            # Wave 1 stone wall
            for state in ("idle", "active"):
                c = PixelCanvas(32, 32)
                mortar, hi, mid1, mid2, mid3, sh = hex_rgba("#4A4F57"), hex_rgba("#8F96A0"), hex_rgba("#70757D"), hex_rgba("#656B73"), hex_rgba("#787E87"), hex_rgba("#525760")
                for y in range(1, 31):
                    for x in range(1, 31):
                        if x in (1, 30) or y in (1, 30):
                            c.set(x, y, OUTLINE_RGBA)
                        elif y in (10, 20):
                            c.set(x, y, mortar)
                        else:
                            row_idx, vx, r_top, r_bot = (0, x == 15, 2, 9) if y <= 9 else ((1, x in (9, 22), 11, 19) if y <= 19 else (2, x == 16, 21, 29))
                            if vx:
                                c.set(x, y, mortar)
                            elif y == r_top or x == 2 or (row_idx == 0 and x == 16) or (row_idx == 1 and x in (10, 23)) or (row_idx == 2 and x == 17):
                                c.set(x, y, hi)
                            elif y == r_bot or x == 29 or (row_idx == 0 and x == 14) or (row_idx == 1 and x in (8, 21)) or (row_idx == 2 and x == 15):
                                c.set(x, y, sh)
                            else:
                                bb = bayer2x2(x, y)
                                c.set(x, y, mid3 if bb == 0 else (mid1 if ((bb + row_idx) & 1) == 0 else mid2))
                c.set(7, 5, sh); c.set(8, 6, sh); c.set(16, 15, sh); c.set(25, 25, sh)
                if state == "active":
                    c.set(3, 3, hex_rgba("#A6B0BD"))
                c.save(BUILDINGS_DIR / f"T1b_{state}.png")
        elif bid == "M1":
            # Wave 1 brick-steel smelter
            for state in ("idle", "active"):
                c = PixelCanvas(64, 64)
                c.fill_chamfer_rect(3, 3, 60, 60, 8, lambda x, y: shade_rgba(dither_metal(x, y, "#8A4B3C", 12, "#733D30"), 0.22) if (x <= 6 or y <= 6) else (shade_rgba(dither_metal(x, y, "#8A4B3C", 12, "#733D30"), -0.22) if (x >= 57 or y >= 57) else dither_metal(x, y, "#8A4B3C", 12, "#733D30")), outline=OUTLINE_RGBA)
                c.fill_chamfer_rect(10, 10, 53, 53, 6, lambda x, y: hex_rgba("#7C8C9E") if (x <= 12 or y <= 12) else (hex_rgba("#38424E") if (x >= 51 or y >= 51) else dither_metal(x, y, "#596573", 10, "#4A5563")), outline=OUTLINE_RGBA)
                c.draw_vents(22, 6, 20, 2, 2, True); c.draw_vents(22, 54, 20, 2, 2, True)
                c.fill_chamfer_rect(19, 19, 44, 44, 4, lambda x, y: hex_rgba("#1A1416"), outline=OUTLINE_RGBA)
                for y in range(22, 42):
                    for x in range(22, 42):
                        d = math.hypot(x - 31.5, y - 31.5)
                        if (x + y) % 5 == 0:
                            c.set(x, y, hex_rgba("#383E47"))
                        elif state == "idle":
                            c.set(x, y, hex_rgba("#6E2A1A") if d < 6 else (hex_rgba("#421E18") if d < 10 else hex_rgba("#24191B")))
                        else:
                            c.set(x, y, hex_rgba("#FFD23F") if d < 4.5 else (hex_rgba("#FF6B2B") if d < 8.5 else hex_rgba("#A83214")))
                c.fill_circle(46, 18, 6.5, lambda x, y: hex_rgba("#151920") if math.hypot(x - 46, y - 18) < 3.5 else hex_rgba("#64748B"), outline=OUTLINE_RGBA)
                c.save(BUILDINGS_DIR / f"M1_{state}.png")
            em = PixelCanvas(64, 64)
            for y in range(21, 43):
                for x in range(21, 43):
                    if (x + y) % 5 == 0: continue
                    d = math.hypot(x - 31.5, y - 31.5)
                    if d < 4.5: em.set(x, y, hex_rgba("#FFD23F"))
                    elif d < 8.5: em.set(x, y, hex_rgba("#FF6B2B"))
                    elif d < 11.5: em.set(x, y, hex_rgba("#D94E1F", 160))
            em.fill_circle(46, 18, 3.0, lambda x, y: hex_rgba("#FF8C3B", 220), outline=None)
            em.save(BUILDINGS_DIR / "M1_emissive.png")
        elif grp == "K":
            build_k_family(bid, size, tier)
        elif grp == "V":
            build_v_family(bid, size, tier)
        elif grp == "M":
            build_m_family(bid, size, tier)
        elif grp == "D":
            build_d_family(bid, size, tier)
        elif grp == "T":
            build_t_family(bid, size, tier)
        elif grp == "W":
            t_sz = int(b.get("turret_size_px", [size, size])[0])
            build_w_family(bid, size, t_sz, tier)
        elif grp == "R":
            build_r_family(bid, size, tier)


# ==============================================================================
# BIOMES, SHORES, PROPS, 19 DEPOSITS & 108 RESOURCE ICONS
# ==============================================================================

def build_biomes_and_props() -> None:
    biomes = [
        ("plains_forest", "#4A5943", "#52624A", "#3E5C3A", "#5D7352", 101),
        ("rocky_hills", "#4C515A", "#565C66", "#393E46", "#6A717D", 102),
        ("desert_salt_flats", "#7D6B52", "#88755A", "#685842", "#9A886D", 103),
        ("swamp_wetlands", "#374B45", "#40564E", "#293B36", "#4E6A60", 104),
        ("volcanic_belt", "#2E2A2D", "#383236", "#1F1B1D", "#4A3F40", 105),
        ("polar_tundra", "#6C7E8C", "#788B9A", "#586A78", "#8CA0AE", 106),
    ]
    for bid, col_a, col_b, fleck_lo, fleck_hi, seed in biomes:
        for variant, b_hex, s_off in (("a", col_a, 0), ("b", col_b, 17)):
            rng = random.Random(seed + s_off)
            c = PixelCanvas(32, 32)
            base = hex_rgb(b_hex)
            soft_hi = shade_rgb(base, 0.06)
            soft_lo = shade_rgb(base, -0.06)
            for y in range(32):
                for x in range(32):
                    n = math.sin(2 * math.pi * x / 32.0) * math.cos(2 * math.pi * y / 32.0)
                    bb = bayer2x2(x, y)
                    if n > 0.35 and bb == 0:
                        c.set(x, y, (*soft_hi, 255))
                    elif n < -0.35 and bb == 3:
                        c.set(x, y, (*soft_lo, 255))
                    else:
                        c.set(x, y, (*base, 255))
            for _ in range(9):
                gx, gy = rng.randrange(32), rng.randrange(32)
                c.set(gx % 32, gy % 32, hex_rgba(fleck_lo))
                c.set((gx + 1) % 32, (gy - 1) % 32, hex_rgba(fleck_hi))
            c.save(TILES_DIR / f"biome_{bid}_{variant}.png")

    # Gravel road (32x32 transparent bg with pebbles in center)
    gr = PixelCanvas(32, 32)
    rng = random.Random(777)
    for _ in range(42):
        px, py = rng.randint(4, 27), rng.randint(4, 27)
        gr.set(px, py, hex_rgba("#888E96") if _ % 3 == 0 else (hex_rgba("#A2A8B0") if _ % 3 == 1 else hex_rgba("#5E646C")))
        if _ % 4 == 0:
            gr.set(px + 1, py, hex_rgba("#767D85"))
    gr.save(TILES_DIR / "gravel_road.png")

    # Water & Lava deep + 4-dir auto-tile shores
    for liquid, deep_hex, rip_hex, tr_hex, shore_d, shore_m, shore_l, foam_hi, foam_lo in (
        ("water", "#2C5970", "#3A7CA0", "#22475A", "#6E6957", "#877F69", "#9A927A", "#7AC7E8", "#5EA5C9"),
        ("lava", "#D94E1F", "#FF9A2E", "#8F2A10", "#1A1416", "#2E2326", "#4A3B3D", "#FF6B2B", "#B83B14"),
    ):
        lw = PixelCanvas(32, 32)
        for y in range(32):
            for x in range(32):
                wave = math.sin(2 * math.pi * (x + y * 0.5) / 16.0)
                if wave > 0.72 and (y % 4 == 1):
                    lw.set(x, y, hex_rgba(rip_hex))
                elif wave < -0.70 and (y % 4 == 3):
                    lw.set(x, y, hex_rgba(tr_hex))
                else:
                    lw.set(x, y, hex_rgba(deep_hex))
        lw.save(TILES_DIR / f"{liquid}_deep.png")

        for side, seed in (("n", 11), ("e", 22), ("s", 33), ("w", 44)):
            sh = PixelCanvas(32, 32)
            for p in range(32):
                t = 4 + ((p * 7 + seed * 3) % 3)
                for d in range(t + 2):
                    x, y = (p, d) if side == "n" else ((p, 31 - d) if side == "s" else ((d, p) if side == "w" else (31 - d, p)))
                    if d == 0 or d == t - 1:
                        sh.set(x, y, hex_rgba(shore_d))
                    elif d < t - 1:
                        sh.set(x, y, hex_rgba(shore_l if (p + d) % 3 == 0 else shore_m))
                    elif d == t:
                        sh.set(x, y, hex_rgba(foam_hi if p % 4 != 0 else foam_lo, 215))
                    elif d == t + 1 and (p % 3 == 1):
                        sh.set(x, y, hex_rgba(foam_lo, 150))
            sh.save(TILES_DIR / f"{liquid}_shore_{side}.png")

    # 7 Props (tree_a, tree_b, rock_a, cactus_a, swamp_moss_a, volcanic_vent_a, ice_crystal_a)
    for fname, r1, r2, ch, cm, cs in (
        ("prop_tree_a.png", 9.0, 5.2, "#5D874E", "#3E5C3A", "#283D27"),
        ("prop_tree_b.png", 8.2, 5.5, "#6A9455", "#466840", "#2C4229"),
        ("prop_swamp_moss_a.png", 8.0, 4.5, "#32A88D", "#1FB89A", "#0F6E5C"),
    ):
        pt = PixelCanvas(32, 32)
        pt.fill_circle(17, 19, r1, lambda x, y: hex_rgba("#0B1016", 90), outline=None)
        pt.fill_circle(15, 15, r1, lambda x, y, a=ch, b=cm, c=cs: hex_rgba(a) if (x + y < 27 and bayer2x2(x, y) != 3) else (hex_rgba(c) if x + y > 33 else (hex_rgba(a) if bayer2x2(x, y) == 0 else hex_rgba(b))), outline=OUTLINE_RGBA)
        pt.fill_circle(12, 12, r2, lambda x, y, a=ch, b=cm: hex_rgba(a) if (x + y < 23 or bayer2x2(x, y) == 0) else hex_rgba(b), outline=None)
        pt.save(TILES_DIR / fname)

    pr = PixelCanvas(32, 32)
    pr.fill_polygon_315([(8, 14), (14, 9), (22, 12), (24, 20), (16, 23), (9, 20)], hex_rgba("#9AA3AE"), hex_rgba("#767E8A"), hex_rgba("#626973"), hex_rgba("#4A515B"), hex_rgba("#383E47"))
    pr.set(11, 18, hex_rgba("#4E7044")); pr.set(12, 19, hex_rgba("#4E7044"))
    pr.save(TILES_DIR / "prop_rock_a.png")

    ca = PixelCanvas(32, 32)
    ca.fill_chamfer_rect(13, 6, 18, 25, 2, lambda x, y: hex_rgba("#6CC24A") if x <= 14 else (hex_rgba("#2B5C1E") if x >= 17 else hex_rgba("#4A8E34")), outline=OUTLINE_RGBA)
    ca.fill_chamfer_rect(8, 12, 13, 18, 1, lambda x, y: hex_rgba("#529E3B"), outline=OUTLINE_RGBA)
    ca.fill_chamfer_rect(18, 10, 23, 16, 1, lambda x, y: hex_rgba("#529E3B"), outline=OUTLINE_RGBA)
    ca.save(TILES_DIR / "prop_cactus_a.png")

    vv = PixelCanvas(32, 32)
    vv.fill_circle(16, 16, 9.5, lambda x, y: hex_rgba("#4A3F40") if math.hypot(x - 16, y - 16) > 4.5 else hex_rgba("#FF6B2B"), outline=OUTLINE_RGBA)
    vv.set(15, 15, hex_rgba("#FFD23F"))
    vv.save(TILES_DIR / "prop_volcanic_vent_a.png")

    ic = PixelCanvas(32, 32)
    ic.fill_polygon_315([(15, 4), (20, 11), (18, 24), (11, 22), (10, 12)], hex_rgba("#FFFFFF"), hex_rgba("#B8EEFF"), hex_rgba("#8CD8F5"), hex_rgba("#58B2D6"), hex_rgba("#3985A8"))
    ic.fill_polygon_315([(19, 13), (25, 15), (24, 24), (18, 25)], hex_rgba("#E0F7FF"), hex_rgba("#9CE3FA"), hex_rgba("#70C4E8"), hex_rgba("#4B9EC2"), hex_rgba("#3985A8"))
    ic.save(TILES_DIR / "prop_ice_crystal_a.png")


def draw_resource_shape(c: PixelCanvas, rid: str, col_hex: str, acc_hex: str, size: int) -> None:
    """Draws distinct silhouette for any of the 54 resources at 12x12, 24x24, or 32x32."""
    col = hex_rgb(col_hex)
    acc = hex_rgb(acc_hex)
    hi = (*shade_rgb(col, 0.28), 255)
    mid1 = (*col, 255)
    mid2 = (*shade_rgb(col, -0.09), 255)
    sh = (*shade_rgb(col, -0.24), 255)
    deep = (*shade_rgb(col, -0.45), 255)
    acc_hi = (*shade_rgb(acc, 0.22), 255)
    acc_c = (*acc, 255)
    acc_lo = (*shade_rgb(acc, -0.22), 255)
    s = size / 24.0  # Scale relative to 24x24 design grid

    def pt(x: float, y: float) -> Tuple[float, float]:
        return (x * s, y * s)

    def poly_s(pts: List[Tuple[float, float]]) -> None:
        p_scaled = [pt(px, py) for px, py in pts]
        c.fill_polygon_315(p_scaled, hi, mid1, mid2, sh, deep, outline=OUTLINE_RGBA)

    def rect_315(x0: int, y0: int, x1: int, y1: int, ch: int = 1) -> None:
        c.fill_chamfer_rect(
            x0, y0, x1, y1, ch,
            lambda x, y: (
                hi if (x <= x0 + 1 or y <= y0 + 1)
                else (sh if (x >= x1 - 1 or y >= y1 - 1) else (mid2 if bayer2x2(x, y) in (0, 3) else mid1))
            ),
            outline=OUTLINE_RGBA,
        )

    if rid in ("iron_ingot", "copper_ingot"):
        poly_s([(2, 7), (21, 7), (23, 17), (1, 17)])
        c.fill_rect(int(5 * s), int(10 * s), int(18 * s), int(12 * s), acc_hi)
        c.fill_rect(int(6 * s), int(13 * s), int(17 * s), int(14 * s), acc_c)
    elif rid == "steel":
        # Distinct H / I-beam girder (full 20x18 footprint + >=6 colors)
        rect_315(int(2 * s), int(3 * s), int(21 * s), int(8 * s), 1)
        rect_315(int(2 * s), int(15 * s), int(21 * s), int(20 * s), 1)
        c.fill_rect(int(8 * s), int(8 * s), int(15 * s), int(15 * s), acc_c)
        c.fill_rect(int(9 * s), int(9 * s), int(11 * s), int(14 * s), acc_hi)
        c.fill_rect(int(13 * s), int(9 * s), int(14 * s), int(14 * s), deep)
    elif rid == "tin_ore":
        for cx, cy, r in ((7, 9, 4.8), (17, 9, 4.6), (12, 16, 5.0)):
            c.fill_circle(cx * s, cy * s, r * s, lambda x, y, bx=cx * s, by=cy * s: hi if x + y < bx + by - 1 else (sh if x + y > bx + by + 1 else (mid2 if bayer2x2(x, y) in (0, 3) else mid1)), outline=OUTLINE_RGBA)
        c.set(int(6 * s), int(8 * s), acc_hi); c.set(int(16 * s), int(8 * s), acc_c); c.set(int(11 * s), int(15 * s), acc_lo)
    elif rid == "tin_ingot":
        rect_315(int(2 * s), int(4 * s), int(21 * s), int(10 * s), 1)
        rect_315(int(2 * s), int(13 * s), int(21 * s), int(19 * s), 1)
        c.fill_rect(int(6 * s), int(6 * s), int(15 * s), int(7 * s), acc_hi)
        c.fill_rect(int(6 * s), int(15 * s), int(15 * s), int(16 * s), acc_lo)
    elif rid in ("lead_ore", "lead_ingot"):
        poly_s([(2, 4), (20, 4), (22, 19), (4, 21), (2, 16)])
        c.fill_rect(int(6 * s), int(8 * s), int(16 * s), int(11 * s), acc_hi)
        c.fill_rect(int(7 * s), int(13 * s), int(15 * s), int(15 * s), acc_lo)
    elif rid in ("water", "coolant", "liquid_fuel", "crude_oil", "lubricant", "resin"):
        if rid == "coolant":
            poly_s([(12, 2), (21, 7), (21, 17), (12, 22), (3, 17), (3, 7)])
            c.fill_rect(int(11 * s), int(5 * s), int(12 * s), int(18 * s), acc_hi)
            c.fill_rect(int(5 * s), int(11 * s), int(18 * s), int(12 * s), acc_hi)
        elif rid == "lubricant":
            c.fill_circle(12 * s, 12 * s, 9.5 * s, lambda x, y: (
                acc_hi if (math.hypot(x - 12 * s, y - 12 * s) > 5.0 * s and x + y < 22 * s)
                else (acc_lo if math.hypot(x - 12 * s, y - 12 * s) > 5.0 * s
                      else (hi if x + y < 21 * s else (sh if x + y > 26 * s else (mid2 if bayer2x2(x, y) == 3 else mid1))))
            ), outline=OUTLINE_RGBA)
        elif rid == "liquid_fuel":
            poly_s([(12, 2), (20, 12), (19, 20), (12, 22), (5, 20), (4, 12)])
            c.fill_circle(12 * s, 15 * s, 3.0 * s, lambda x, y: acc_hi, outline=None)
        else:
            poly_s([(12, 2), (20, 12), (20, 19), (12, 22), (4, 19), (4, 12)])
            c.fill_rect(int(9 * s), int(10 * s), int(10 * s), int(13 * s), acc_hi)
            c.set(int(14 * s), int(15 * s), acc_c)
            for y in range(size):
                for x in range(size):
                    if c.get(x, y) == OUTLINE_RGBA and (x + y) < size - 1:
                        c.set(x, y, SEAM_DARK)
    elif rid in ("wood", "charcoal"):
        rect_315(int(2 * s), int(6 * s), int(21 * s), int(17 * s), 2)
        c.fill_rect(int(16 * s), int(9 * s), int(18 * s), int(14 * s), acc_c)
        c.set(int(17 * s), int(11 * s), acc_hi)
    elif rid in ("copper_wire", "synthetic_rubber", "power_core"):
        c.fill_circle(12 * s, 12 * s, 9.5 * s, lambda x, y: (
            (0, 0, 0, 0) if (rid != "power_core" and math.hypot(x - 12 * s, y - 12 * s) < 3.0 * s)
            else (acc_hi if math.hypot(x - 12 * s, y - 12 * s) < 3.8 * s
                  else (acc_c if math.hypot(x - 12 * s, y - 12 * s) < 5.2 * s
                        else (hi if x + y < 20 * s else (sh if x + y > 27 * s else (mid2 if bayer2x2(x, y) == 3 else mid1)))))
        ), outline=OUTLINE_RGBA)
    elif rid in ("sulfur", "copper_ore"):
        poly_s([(3, 21), (6, 4), (10, 12), (14, 2), (18, 12), (21, 6), (20, 21)])
        c.fill_rect(int(10 * s), int(14 * s), int(13 * s), int(16 * s), acc_c)
        c.set(int(11 * s), int(13 * s), acc_hi)
        c.set(int(15 * s), int(15 * s), acc_lo)
    elif rid in ("microchip", "circuit_board", "battery", "super_frame", "explosive"):
        rect_315(int(2 * s), int(2 * s), int(21 * s), int(21 * s), 2)
        c.fill_rect(int(7 * s), int(7 * s), int(16 * s), int(16 * s), acc_c)
        c.fill_rect(int(8 * s), int(8 * s), int(11 * s), int(11 * s), acc_hi)
        c.fill_rect(int(13 * s), int(13 * s), int(15 * s), int(15 * s), acc_lo)
    elif rid == "heavy_ammo":
        poly_s([(3, 18), (16, 5), (21, 3), (19, 8), (6, 21)])
        c.fill_rect(int(16 * s), int(6 * s), int(18 * s), int(8 * s), acc_hi)
        c.set(int(11 * s), int(12 * s), acc_c)
        c.set(int(9 * s), int(14 * s), acc_lo)
    elif rid in ("acid", "sand", "gunpowder", "natural_gas"):
        poly_s([(12, 2), (22, 21), (2, 21)])
        c.fill_rect(int(11 * s), int(12 * s), int(13 * s), int(16 * s), acc_hi)
        c.set(int(12 * s), int(18 * s), acc_c)
    else:
        # Larger faceted crystal/mineral polygon so outline ratio <= 32%
        poly_s([(4, 8), (12, 2), (21, 7), (22, 17), (13, 22), (3, 17)])
        c.fill_rect(int(9 * s), int(9 * s), int(11 * s), int(11 * s), acc_hi)
        c.fill_rect(int(13 * s), int(13 * s), int(15 * s), int(14 * s), acc_c)
        c.set(int(11 * s), int(15 * s), acc_lo)

    # For 12x12 belt icons, soften top-left outline slightly to SEAM_DARK so outer border <= 40% while keeping 1px dark framing
    if size <= 12:
        for y in range(size):
            for x in range(size):
                if c.get(x, y) == OUTLINE_RGBA and (x + y) < size - 1:
                    c.set(x, y, SEAM_DARK)


def build_resources_and_deposits() -> None:
    man = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    for res in man["resources"]:
        rid = res["id"]
        col_hex = res["color_hex"]
        acc_hex = res["accent_hex"]

        # 24x24 UI icon
        ui = PixelCanvas(24, 24)
        draw_resource_shape(ui, rid, col_hex, acc_hex, 24)
        ui.save(ICONS_DIR / f"{rid}.png")

        # 12x12 Belt icon
        belt = PixelCanvas(12, 12)
        draw_resource_shape(belt, rid, col_hex, acc_hex, 12)
        belt.save(ICONS_DIR / f"{rid}_belt.png")

        # 32x32 Deposit for tier == 0 (excluding water/lava)
        if int(res["tier"]) == 0 and rid not in ("water", "lava"):
            if rid in ("stone", "iron_ore", "copper_ore", "coal", "wood"):
                # Keep our ultra-crisp Wave 1 cluster deposits
                continue
            dep = PixelCanvas(32, 32)
            col = hex_rgb(col_hex)
            acc = hex_rgb(acc_hex)
            hi, mid1, mid2, sh, deep = (*shade_rgb(col, 0.25), 255), (*col, 255), (*shade_rgb(col, -0.09), 255), (*shade_rgb(col, -0.24), 255), (*shade_rgb(col, -0.45), 255)
            dep.fill_polygon_315([(7, 11), (14, 6), (22, 10), (20, 22), (10, 23)], hi, mid1, mid2, sh, deep)
            dep.fill_polygon_315([(17, 15), (25, 13), (27, 21), (20, 26), (15, 22)], hi, mid1, mid2, sh, deep)
            dep.fill_polygon_315([(5, 18), (11, 16), (13, 24), (7, 26)], hi, mid1, mid2, sh, deep)
            dep.set(13, 12, (*acc, 255)); dep.set(14, 13, (*shade_rgb(acc, 0.2), 255)); dep.set(21, 18, (*acc, 255))
            dep.save(TILES_DIR / f"deposit_{rid}.png")


# ==============================================================================
# 17 UNITS + EMISSIVES
# ==============================================================================

def build_all_units() -> None:
    man = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    for u in man["units"]:
        uid = u["unit_id"]
        fac = u["faction"]
        w, h = int(u["size_px"][0]), int(u["size_px"][1])
        cx, cy = w // 2, h // 2

        if uid == "player_drone":
            c = PixelCanvas(22, 22)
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
                        c.set(x, y, dither_metal(x, y, "#64748B", 4, "#475569"))
            c.fill_rect(1, 5, 5, 8, OUTLINE_RGBA); c.fill_rect(2, 6, 4, 7, hex_rgba("#475569")); c.set(5, 6, SEAM_DARK); c.set(5, 7, SEAM_DARK)
            c.fill_rect(1, 13, 5, 16, OUTLINE_RGBA); c.fill_rect(2, 14, 4, 15, hex_rgba("#334155")); c.set(5, 14, SEAM_DARK); c.set(5, 15, SEAM_DARK)
            c.fill_chamfer_rect(5, 6, 16, 15, 2, lambda x, y: hex_rgba("#F1F5F9") if y == 7 else (hex_rgba("#475569") if y >= 14 else dither_metal(x, y, "#CBD5E1", 4, "#94A3B8")), outline=SEAM_DARK)
            for y in range(8, 14): c.set(16, y, OUTLINE_RGBA)
            for y0 in (5, 14):
                c.fill_rect(14, y0, 20, y0 + 2, OUTLINE_RGBA); c.fill_rect(15, y0 + 1, 19, y0 + 1, hex_rgba("#F5B73B")); c.set(18, y0 + 1, hex_rgba("#FFE082"))
            c.fill_rect(9, 9, 13, 12, SEAM_DARK); c.fill_rect(10, 10, 12, 11, hex_rgba("#38BDF8")); c.set(11, 10, hex_rgba("#BAE6FD"))
            c.save(UNITS_DIR / "player_drone.png")
            em = PixelCanvas(22, 22)
            em.fill_rect(10, 10, 12, 11, hex_rgba("#56CCF2")); em.set(11, 10, hex_rgba("#E0F7FF"))
            em.fill_rect(1, 6, 2, 7, hex_rgba("#56CCF2", 220)); em.fill_rect(1, 14, 2, 15, hex_rgba("#56CCF2", 220))
            em.set(19, 10, hex_rgba("#38BDF8")); em.set(19, 11, hex_rgba("#38BDF8"))
            em.save(UNITS_DIR / "player_drone_emissive.png")
            continue

        c = PixelCanvas(w, h)
        em = PixelCanvas(w, h)
        if fac == "ally":
            hull_hex, trim_hex, glow_hex = ("#4B5B6E", "#E5A93C", "#56CCF2") if "drone" in uid else ("#596573", "#38BDF8", "#38BDF8")
            if uid == "drone_fighter":
                trim_hex, glow_hex = "#E64B4B", "#FF5252"
            elif uid == "gunship_t3":
                hull_hex, trim_hex, glow_hex = "#334155", "#C7D2DF", "#38F2D6"

            if uid in ("drone_miner", "drone_builder"):
                # Compact square chassis + 4 corners + drill prong (miner) or articulated cyan weld arm (builder)
                c.fill_chamfer_rect(3, 3, 13, 14, 2, lambda x, y: dither_metal(x, y, "#4B5B6E", 4, "#334155"), outline=OUTLINE_RGBA)
                if uid == "drone_miner":
                    c.draw_hazard_stripe(4, 4, 12, 6, 2)
                    c.fill_rect(12, 7, 17, 10, OUTLINE_RGBA); c.fill_rect(13, 8, 16, 9, hex_rgba("#E5A93C"))
                    em.fill_rect(7, 8, 9, 9, hex_rgba("#FFE047")); em.set(16, 8, hex_rgba("#FFE047"))
                else:
                    c.fill_rect(12, 4, 16, 6, hex_rgba("#38BDF8")); c.fill_rect(12, 11, 16, 13, hex_rgba("#38BDF8"))
                    em.fill_rect(7, 8, 9, 9, hex_rgba("#56CCF2")); em.set(16, 5, hex_rgba("#E0F7FF")); em.set(16, 12, hex_rgba("#E0F7FF"))
            elif uid == "bot_gunner":
                # Tracked light chassis + single long front rifle
                c.fill_rect(2, 2, 14, 5, OUTLINE_RGBA); c.fill_rect(3, 3, 13, 4, hex_rgba("#2B3543"))
                c.fill_rect(2, 14, 14, 17, OUTLINE_RGBA); c.fill_rect(3, 15, 13, 16, hex_rgba("#2B3543"))
                c.fill_chamfer_rect(4, 5, 13, 14, 2, lambda x, y: dither_metal(x, y, "#64748B", 4, "#475569"), outline=OUTLINE_RGBA)
                c.fill_rect(12, 8, 19, 11, OUTLINE_RGBA); c.fill_rect(12, 9, 18, 10, hex_rgba("#CBD5E1"))
                em.fill_rect(7, 9, 9, 10, hex_rgba("#38BDF8"))
            elif uid == "bot_vanguard":
                # Bipedal + curved heavy front riot shield + short blade
                c.fill_chamfer_rect(3, 5, 12, 14, 2, lambda x, y: dither_metal(x, y, "#475569", 4, "#334155"), outline=OUTLINE_RGBA)
                c.fill_chamfer_rect(12, 3, 17, 16, 2, lambda x, y: hex_rgba("#CBD5E1") if x == 14 else hex_rgba("#94A3B8"), outline=OUTLINE_RGBA)
                c.fill_rect(14, 1, 18, 3, hex_rgba("#38BDF8"))
                em.fill_rect(14, 8, 15, 11, hex_rgba("#38BDF8"))
            elif uid == "drone_fighter":
                # Swept delta-wing + crimson gun pod + quad rotors
                c.fill_polygon_315([(3, 2), (16, 9), (16, 11), (3, 18), (6, 10)], hex_rgba("#CBD5E1"), hex_rgba("#64748B"), hex_rgba("#475569"), hex_rgba("#334155"), hex_rgba("#1E293B"))
                c.fill_rect(11, 8, 18, 11, hex_rgba("#E64B4B"))
                c.set(14, 9, hex_rgba("#FF9E9E"))
                c.fill_rect(7, 9, 10, 10, hex_rgba("#38BDF8"))
                em.fill_rect(2, 5, 4, 6, hex_rgba("#FF5252")); em.fill_rect(2, 13, 4, 14, hex_rgba("#FF5252")); em.set(17, 9, hex_rgba("#FFD23F"))
            elif uid == "drone_cargo":
                # Wide 24x24 quad-rotor + belly crate bay
                for rx, ry in ((2, 2), (17, 2), (2, 17), (17, 17)):
                    c.fill_circle(rx + 2, ry + 2, 3.0, lambda x, y: hex_rgba("#94A3B8"), outline=OUTLINE_RGBA)
                c.fill_chamfer_rect(5, 6, 18, 17, 2, lambda x, y: dither_metal(x, y, "#E5A93C", 4, "#B88225"), outline=OUTLINE_RGBA)
                c.fill_rect(8, 9, 15, 14, hex_rgba("#475569"))
                em.fill_rect(10, 11, 13, 12, hex_rgba("#38BDF8"))
            elif uid == "tank_t2":
                # 40x40 wide armored tread hull + twin siege cannons
                c.fill_rect(3, 3, 33, 9, OUTLINE_RGBA); c.fill_rect(4, 4, 32, 8, hex_rgba("#2B3543"))
                c.fill_rect(3, 30, 33, 36, OUTLINE_RGBA); c.fill_rect(4, 31, 32, 35, hex_rgba("#2B3543"))
                c.fill_chamfer_rect(6, 9, 30, 30, 4, lambda x, y: dither_metal(x, y, "#596573", 8, "#3D4856"), outline=OUTLINE_RGBA)
                c.fill_chamfer_rect(12, 13, 24, 26, 3, lambda x, y: dither_metal(x, y, "#94A3B8", 6, "#64748B"), outline=OUTLINE_RGBA)
                for off in (-3, 3):
                    c.fill_rect(22, 20 + off - 1, 38, 20 + off + 1, OUTLINE_RGBA)
                    c.fill_rect(23, 20 + off, 37, 20 + off, hex_rgba("#CBD5E1"))
                em.fill_rect(15, 18, 18, 21, hex_rgba("#38BDF8")); em.fill_rect(4, 18, 5, 21, hex_rgba("#FFE047"))
            else:  # gunship_t3 (40x40)
                c.fill_polygon_315([(4, 3), (26, 12), (37, 19), (37, 21), (26, 28), (4, 37), (10, 20)], hex_rgba("#C7D2DF"), hex_rgba("#435164"), hex_rgba("#2E3947"), hex_rgba("#1E2633"), hex_rgba("#141920"))
                c.fill_rect(18, 8, 28, 12, hex_rgba("#E64B4B")); c.fill_rect(18, 27, 28, 31, hex_rgba("#E64B4B"))
                em.fill_rect(4, 11, 7, 14, hex_rgba("#38F2D6")); em.fill_rect(4, 25, 7, 28, hex_rgba("#38F2D6"))
                em.fill_rect(22, 18, 27, 21, hex_rgba("#E0F7FF"))
        else:
            chitin_hi, chitin_m, chitin_sh, core_hex = "#B83B3B", "#7A2025", "#3A161E", "#FF5252"
            if uid == "boss_juggernaut":
                core_hex = "#FF9A2E"
                c.fill_chamfer_rect(6, 8, 72, 71, 14, lambda x, y: dither_metal(x, y, "#3B1B24", 10, "#59222C"), outline=OUTLINE_RGBA)
                for seg_x in (16, 32, 48):
                    c.fill_chamfer_rect(seg_x, 12, seg_x + 14, 67, 4, lambda x, y: dither_metal(x, y, "#8F2626", 8, "#5C1B22"), outline=OUTLINE_RGBA)
                for cy_c in (14, 65):
                    c.fill_rect(44, cy_c - 4, 77, cy_c + 4, OUTLINE_RGBA); c.fill_rect(45, cy_c - 3, 76, cy_c + 3, hex_rgba("#64748B"))
                c.fill_circle(40, 40, 14, lambda x, y: hex_rgba("#FFD23F") if math.hypot(x - 40, y - 40) < 7 else hex_rgba("#FF6B2B"), outline=OUTLINE_RGBA)
                em.fill_circle(40, 40, 10, lambda x, y: hex_rgba("#FFD23F") if math.hypot(x - 40, y - 40) < 5 else hex_rgba("#FF6B2B"), outline=None)
                em.fill_rect(73, 13, 76, 15, hex_rgba("#FF5252")); em.fill_rect(73, 64, 76, 66, hex_rgba("#FF5252"))
            elif uid in ("flier_scout", "bomber_air"):
                # Crescent wasp / mantis wings
                c.fill_polygon_315([(2, 2), (w - 3, cy - 2), (w - 2, cy + 2), (2, h - 3), (w // 3, cy)], hex_rgba(chitin_hi), hex_rgba(chitin_m), hex_rgba("#5C1820"), hex_rgba(chitin_sh), hex_rgba("#240E14"))
                c.set(w - 5, cy, hex_rgba("#FF8282"))
                if uid == "bomber_air":
                    c.fill_circle(cx - 2, cy, 4.5, lambda x, y: hex_rgba("#FF9A2E"), outline=OUTLINE_RGBA)
                    em.fill_circle(cx - 2, cy, 3.0, lambda x, y: hex_rgba("#FFD23F"), outline=None)
                else:
                    c.fill_rect(w - 4, cy - 1, w - 3, cy + 1, hex_rgba("#FF5252"))
                    em.fill_rect(w - 5, cy - 1, w - 3, cy + 1, hex_rgba("#FF5252"))
            elif uid in ("swarmer_ground", "ranger_ground"):
                # 4-legged crawler / spined stinger walker
                for ly in (1, h - 3):
                    for lx in (3, w - 6):
                        c.fill_rect(lx, ly, lx + 2, ly + 2, OUTLINE_RGBA)
                c.fill_polygon_315([(3, 4), (w - 5, 3), (w - 2, cy), (w - 5, h - 4), (3, h - 5)], hex_rgba(chitin_hi), hex_rgba(chitin_m), hex_rgba("#591820"), hex_rgba(chitin_sh), hex_rgba("#240E14"))
                st_col = "#FFE047" if uid == "ranger_ground" else "#FF5252"
                c.fill_rect(w - 5, cy - 1, w - 2, cy + 1, hex_rgba(st_col))
                em.fill_rect(w - 4, cy - 1, w - 2, cy + 1, hex_rgba(st_col))
            else:
                # bruiser_ground / artillery_ground / heavy_tank_ground
                pad = 3 if w <= 24 else 4
                c.fill_chamfer_rect(pad, pad, w - 1 - pad, h - 1 - pad, max(3, w // 5), lambda x, y: (
                    hex_rgba(chitin_hi) if y <= pad + 2 else (hex_rgba(chitin_sh) if y >= h - 1 - pad - 2 else dither_metal(x, y, chitin_m, 4, "#4A1822"))
                ), outline=SEAM_DARK)
                # Twin forward horns / dorsal mortar
                c.fill_rect(w - 6, pad + 1, w - 1, pad + 3, hex_rgba("#CBD5E1"))
                c.fill_rect(w - 6, h - pad - 4, w - 1, h - pad - 2, hex_rgba("#CBD5E1"))
                c.apply_315_outline_bevel()
                if uid == "artillery_ground":
                    c.fill_circle(cx, cy, 5.5, lambda x, y: hex_rgba("#FF9A2E") if math.hypot(x - cx, y - cy) < 3 else hex_rgba("#334155"), outline=OUTLINE_RGBA)
                    em.fill_circle(cx, cy, 2.5, lambda x, y: hex_rgba("#FFD23F"), outline=None)
                else:
                    em.fill_rect(cx, cy - 1, w - 4, cy + 1, hex_rgba("#FF5252"))

        c.save(UNITS_DIR / f"{uid}.png")
        em.save(UNITS_DIR / f"{uid}_emissive.png")


# ==============================================================================
# CONTACT SHEETS & MANIFEST SYNC
# ==============================================================================

def composite_layers(*paths: Path) -> Image.Image:
    base = Image.open(paths[0]).convert("RGBA")
    for p in paths[1:]:
        if p.exists():
            layer = Image.open(p).convert("RGBA")
            if layer.size == base.size:
                base = Image.alpha_composite(base, layer)
            else:
                ox, oy = (base.width - layer.width) // 2, (base.height - layer.height) // 2
                tmp = Image.new("RGBA", base.size, (0, 0, 0, 0))
                tmp.paste(layer, (ox, oy))
                base = Image.alpha_composite(base, tmp)
    return base


def build_wave2_contact_sheets() -> Tuple[Path, Path, Path]:
    PREVIEWS_DIR.mkdir(parents=True, exist_ok=True)
    man = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    font = ImageFont.truetype(str(FONTS_DIR / "BeVietnamPro-SemiBold.ttf"), 14)
    title_font = ImageFont.truetype(str(FONTS_DIR / "BeVietnamPro-Bold.ttf"), 20)

    # 1) contact_sheet_buildings.png
    b_sheet = Image.new("RGBA", (2100, 1500), hex_rgba("#121821"))
    bd = ImageDraw.Draw(b_sheet)
    bd.text((20, 14), "MInd Wave 2 — All 81 Buildings (Composite: _active + _top/_turret + _emissive)", fill=hex_rgba("#F1F5F9"), font=title_font)
    x_cur, y_cur, row_h = 20, 52, 0
    for b in man["buildings"]:
        bid = b["building_id"]
        parts = [BUILDINGS_DIR / f"{bid}_active.png"]
        for suf in ("_top.png", "_turret.png", "_emissive.png"):
            sp = BUILDINGS_DIR / f"{bid}{suf}"
            if sp.exists():
                parts.append(sp)
        comp = composite_layers(*parts)
        sc = 1 if comp.width >= 128 else (1 if comp.width == 96 else 2)
        sw, sh = comp.width * sc, comp.height * sc
        if x_cur + sw + 24 > 2080:
            x_cur = 20
            y_cur += row_h + 26
            row_h = 0
        bd.rectangle([x_cur - 2, y_cur - 2, x_cur + sw + 2, y_cur + sh + 2], fill=hex_rgba("#0E141C"), outline=hex_rgba("#2A3647"))
        b_sheet.paste(comp.resize((sw, sh), Image.Resampling.NEAREST), (x_cur, y_cur), comp.resize((sw, sh), Image.Resampling.NEAREST))
        bd.text((x_cur, y_cur + sh + 3), bid, fill=hex_rgba("#A8B6C8"), font=font)
        x_cur += sw + 16
        row_h = max(row_h, sh)
    p_b = PREVIEWS_DIR / "contact_sheet_buildings.png"
    b_sheet.save(p_b, format="PNG")

    # 2) contact_sheet_resources.png
    r_sheet = Image.new("RGBA", (1700, 1100), hex_rgba("#121821"))
    rd = ImageDraw.Draw(r_sheet)
    rd.text((20, 14), "MInd Wave 2 — 54 Resources (24x24 UI + 12x12 Belt) & 19 Deposits (32x32)", fill=hex_rgba("#F1F5F9"), font=title_font)
    x_cur, y_cur = 20, 56
    for res in man["resources"]:
        rid = res["id"]
        ui = Image.open(ICONS_DIR / f"{rid}.png").resize((48, 48), Image.Resampling.NEAREST)
        blt = Image.open(ICONS_DIR / f"{rid}_belt.png").resize((24, 24), Image.Resampling.NEAREST)
        if x_cur + 170 > 1680:
            x_cur = 20
            y_cur += 82
        rd.rectangle([x_cur - 2, y_cur - 2, x_cur + 50, y_cur + 50], fill=hex_rgba("#0E141C"), outline=hex_rgba("#2A3647"))
        r_sheet.paste(ui, (x_cur, y_cur), ui)
        r_sheet.paste(blt, (x_cur + 54, y_cur + 12), blt)
        rd.text((x_cur, y_cur + 52), rid[:14], fill=hex_rgba("#A8B6C8"), font=font)
        x_cur += 148
    y_cur += 96
    x_cur = 20
    rd.text((20, y_cur), "19 Tier-0 Resource Deposits (on Plains Grass):", fill=hex_rgba("#56CCF2"), font=font)
    y_cur += 24
    for res in man["resources"]:
        if int(res["tier"]) == 0 and res["id"] not in ("water", "lava"):
            dp = Image.open(TILES_DIR / f"deposit_{res['id']}.png").resize((64, 64), Image.Resampling.NEAREST)
            if x_cur + 84 > 1680:
                x_cur = 20
                y_cur += 88
            rd.rectangle([x_cur - 2, y_cur - 2, x_cur + 66, y_cur + 66], fill=hex_rgba("#4A5943"), outline=hex_rgba("#2A3647"))
            r_sheet.paste(dp, (x_cur, y_cur), dp)
            rd.text((x_cur, y_cur + 68), res["id"][:9], fill=hex_rgba("#A8B6C8"), font=font)
            x_cur += 84
    p_r = PREVIEWS_DIR / "contact_sheet_resources.png"
    r_sheet.save(p_r, format="PNG")

    # 3) contact_sheet_units_biomes.png
    ub_sheet = Image.new("RGBA", (1700, 1050), hex_rgba("#121821"))
    ud = ImageDraw.Draw(ub_sheet)
    ud.text((20, 14), "MInd Wave 2 — 17 Units (+Emissives), 6 Biomes, Shores & 7 Props", fill=hex_rgba("#F1F5F9"), font=title_font)
    x_cur, y_cur, row_h = 20, 56, 0
    for u in man["units"]:
        uid = u["unit_id"]
        comp = composite_layers(UNITS_DIR / f"{uid}.png", UNITS_DIR / f"{uid}_emissive.png")
        sc = 2 if comp.width >= 40 else 3
        sw, sh = comp.width * sc, comp.height * sc
        if x_cur + sw + 24 > 1680:
            x_cur = 20
            y_cur += row_h + 30
            row_h = 0
        ud.rectangle([x_cur - 2, y_cur - 2, x_cur + sw + 2, y_cur + sh + 2], fill=hex_rgba("#0E141C"), outline=hex_rgba("#2A3647"))
        ub_sheet.paste(comp.resize((sw, sh), Image.Resampling.NEAREST), (x_cur, y_cur), comp.resize((sw, sh), Image.Resampling.NEAREST))
        ud.text((x_cur, y_cur + sh + 4), uid[:14], fill=hex_rgba("#A8B6C8"), font=font)
        x_cur += max(sw, 96) + 18
        row_h = max(row_h, sh)
    y_cur += row_h + 44
    x_cur = 20
    tile_list = [f"biome_{b['id']}_a.png" for b in man["biomes"]] + [
        "water_deep.png", "water_shore_n.png", "lava_deep.png", "lava_shore_n.png",
        "gravel_road.png", "prop_tree_a.png", "prop_rock_a.png", "prop_cactus_a.png",
        "prop_swamp_moss_a.png", "prop_volcanic_vent_a.png", "prop_ice_crystal_a.png",
    ]
    for tf in tile_list:
        im = Image.open(TILES_DIR / tf).resize((64, 64), Image.Resampling.NEAREST)
        if x_cur + 110 > 1680:
            x_cur = 20
            y_cur += 98
        ud.rectangle([x_cur - 2, y_cur - 2, x_cur + 66, y_cur + 66], fill=hex_rgba("#0E141C"), outline=hex_rgba("#2A3647"))
        ub_sheet.paste(im, (x_cur, y_cur), im)
        ud.text((x_cur, y_cur + 68), tf.replace(".png", "")[:12], fill=hex_rgba("#A8B6C8"), font=font)
        x_cur += 108
    p_ub = PREVIEWS_DIR / "contact_sheet_units_biomes.png"
    ub_sheet.save(p_ub, format="PNG")
    return p_b, p_r, p_ub


def sync_manifest_layers() -> None:
    man = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    for b in man["buildings"]:
        bid = b["building_id"]
        for k, suf in (("top", "_top.png"), ("emissive", "_emissive.png")):
            if (BUILDINGS_DIR / f"{bid}{suf}").is_file():
                b["layers"][k] = f"assets/sprites/buildings/{bid}{suf}"
    for u in man["units"]:
        uid = u["unit_id"]
        if (UNITS_DIR / f"{uid}_emissive.png").is_file():
            u["emissive_path"] = f"assets/sprites/units/{uid}_emissive.png"
    MANIFEST_PATH.write_text(json.dumps(man, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def main() -> None:
    parser = argparse.ArgumentParser(description="MInd Industrial Pixel Art Forge")
    parser.add_argument("--scope", choices=["wave1", "buildings", "resources_units_biomes", "all"], default="all")
    args = parser.parse_args()

    if args.scope == "wave1":
        build_all_buildings()
        build_biomes_and_props()
        build_resources_and_deposits()
        build_all_units()
        print("Generated Wave 1 + full assets.")
    if args.scope in ("buildings", "all"):
        build_all_buildings()
        print("Generated all 81 buildings (+ _top / _turret / _emissive).")
    if args.scope in ("resources_units_biomes", "all"):
        build_biomes_and_props()
        build_resources_and_deposits()
        build_all_units()
        print("Generated 6 biomes, shores, 7 props, 19 deposits, 108 resource icons, 17 units.")
    if args.scope in ("buildings", "resources_units_biomes", "all"):
        sync_manifest_layers()
        p_b, p_r, p_ub = build_wave2_contact_sheets()
        print(f"Contact sheets: {p_b}, {p_r}, {p_ub}")


if __name__ == "__main__":
    main()
