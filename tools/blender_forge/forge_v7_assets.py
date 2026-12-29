"""
Wave 3 (V7-13 & V7-14) Procedural Pixel Art Forge — Nordic Slate & Copper Clockwork (v6.0 / MANIFEST 4.0.0).
Generates:
  - 6 new biomes (4 seamless 64x64 variants + 3 64x64 props each)
  - Softened biome_plains_forest_{a..d}.png (lower checkerboard contrast, GroundEdge <= 22)
  - 6 new base ore/fluid deposits (64x64 RGBA8)
  - 16 new resource icons (64x64) + belt icons (32x32)
  - 9 new buildings (K10, V15, M17..M21, R7, W10 + W10_turret + _emissive + 64x64 UI icons)
  - 4 naval units + 1 enemy portal (+ _emissive)
  - Updates assets/MANIFEST.json to schema_version "4.0.0" (preserving all 58/58 audio entries)
  - Generates qa-reports/previews/v7_additions_sheet.png

Style invariants:
  - 64x64 px/tile, 0% Bayer dithering, crisp flat pixel clusters
  - 1px #1A2129 outline (NEVER #000000) + 1px NW rim bevel on discrete sprites
  - Binary alpha (a < 128 -> 0, else 255) -> 0 ALPHA_FRINGE
  - Zero Serpulo colors within RGB dist < 18 of #FFD37F, #BF92F9, #00FFFF
  - No purple/teal corruption, no #C8D4DC white-wash on ground tiles
"""
from __future__ import annotations

import json
import math
import os
import random
from pathlib import Path
from typing import Sequence

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
ASSETS = ROOT / "assets"
TILES = ASSETS / "tiles"
ICONS_RES = ASSETS / "icons" / "resources"
ICONS_BLD = ASSETS / "icons" / "buildings"
SPR_BLD = ASSETS / "sprites" / "buildings"
SPR_UNIT = ASSETS / "sprites" / "units"
PREVIEW_DIR = ROOT / "qa-reports" / "previews"

for d in (TILES, ICONS_RES, ICONS_BLD, SPR_BLD, SPR_UNIT, PREVIEW_DIR):
    d.mkdir(parents=True, exist_ok=True)


# ---------------------------------------------------------------------------
# Nordic Slate & Copper Palette Helpers
# ---------------------------------------------------------------------------
def hx(h: str, a: int = 255) -> tuple[int, int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def lerp_rgb(c1: tuple[int, int, int, int], c2: tuple[int, int, int, int], t: float) -> tuple[int, int, int, int]:
    t = max(0.0, min(1.0, t))
    return (
        int(round(c1[0] + (c2[0] - c1[0]) * t)),
        int(round(c1[1] + (c2[1] - c1[1]) * t)),
        int(round(c1[2] + (c2[2] - c1[2]) * t)),
        255,
    )


OUTLINE = hx("#1A2129")
NW_BEVEL = hx("#E2ECF2")
CAST_SHADOW = hx("#151D24", 255)

# 4 structural slate tiers
S1 = hx("#27303A")  # Recess / Base
S2 = hx("#4E5B69")  # Dark Hull
S3 = hx("#82919E")  # Light Hull
S4 = hx("#C8D4DC")  # Top Plate (discrete accents only, NEVER ground fill)

# Brushed Copper
C_DARK = hx("#5E3323")
C_MID = hx("#8A4C34")
C_HI = hx("#C87654")
C_RIM = hx("#E8A080")

# Aged Patina
P_DARK = hx("#2D5954")
P_MID = hx("#4E8E87")
P_HI = hx("#83C2BA")

# Furnace Amber
A_DARK = hx("#7D4216")
A_MID = hx("#B86A24")
A_HI = hx("#EB9C49")
A_HOT = hx("#F5C270")

# North Sea Blue
B_DEEP = hx("#1E4054")
B_DARK = hx("#2B5B75")
B_MID = hx("#3A6982")
B_HI = hx("#4A8CAD")
B_FOAM = hx("#86C3DE")

# Arctic / Slate Mineral (muted blue-slate, zero purple corruption)
M_DARK = hx("#4E5580")
M_MID = hx("#697396")
M_HI = hx("#8D99B5")

# Crimson Hazard / Portal Rift
R_DARK = hx("#4A1E1B")
R_MID = hx("#6E2B25")
R_HI = hx("#C85E54")
R_HOT = hx("#EE9287")

# Nordic Timber
T_DARK = hx("#382920")
T_MID = hx("#563F30")
T_HI = hx("#755742")
T_LIGHT = hx("#96745A")

# Muted Ochre / Savanna / Moss
G_MOSS_D = hx("#3B5242")
G_MOSS_M = hx("#4D6853")
G_MOSS_H = hx("#627F67")
G_SAV_D = hx("#8E8360")
G_SAV_M = hx("#A69973")
G_SAV_H = hx("#BCAE88")

TRANSPARENT = (0, 0, 0, 0)


# ---------------------------------------------------------------------------
# Crisp Pixel Helpers (0% Bayer, Binary Alpha, 1px Outline & NW Bevel)
# ---------------------------------------------------------------------------
def enforce_binary_alpha(img: Image.Image) -> Image.Image:
    im = img.convert("RGBA")
    px = im.load()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 128:
                px[x, y] = (0, 0, 0, 0)
            else:
                px[x, y] = (r, g, b, 255)
    return im


def add_outline_and_bevel(
    img: Image.Image,
    outline_col: tuple[int, int, int, int] = OUTLINE,
    bevel_col: tuple[int, int, int, int] | None = NW_BEVEL,
    bevel_strength: float = 0.55,
) -> Image.Image:
    """Applies crisp 1px outer outline (4-neighbor) and subtle 1px NW rim bevel."""
    im = enforce_binary_alpha(img)
    w, h = im.size
    src = im.load()
    out = im.copy()
    dst = out.load()

    # Collect interior NW bevel pixels first
    if bevel_col is not None:
        for y in range(h):
            for x in range(w):
                if src[x, y][3] == 0:
                    continue
                n_empty = (y == 0) or (src[x, y - 1][3] == 0)
                w_empty = (x == 0) or (src[x - 1, y][3] == 0)
                if n_empty or w_empty:
                    # Only highlight non-dark interior pixels
                    r, g, b, _ = src[x, y]
                    if (r, g, b) != outline_col[:3]:
                        dst[x, y] = lerp_rgb((r, g, b, 255), bevel_col, bevel_strength)

    # Outer 1px outline around opaque silhouette
    for y in range(h):
        for x in range(w):
            if src[x, y][3] > 0:
                continue
            has_neighbor = False
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 0:
                    has_neighbor = True
                    break
            if has_neighbor:
                dst[x, y] = outline_col
    return out


def clamp_emissive_area(em: Image.Image, max_ratio: float = 0.048) -> Image.Image:
    """Ensures emissive mask stays <= 5% of canvas area."""
    im = enforce_binary_alpha(em)
    w, h = im.size
    px = im.load()
    pts = [(x, y) for y in range(h) for x in range(w) if px[x, y][3] > 0]
    limit = int(w * h * max_ratio)
    if len(pts) > limit:
        # Keep every Nth pixel symmetrically by dropping outer ones
        cx, cy = w * 0.5, h * 0.5
        pts.sort(key=lambda p: abs(p[0] - cx) + abs(p[1] - cy))
        for x, y in pts[limit:]:
            px[x, y] = TRANSPARENT
    return im


def tile_edge_score(img: Image.Image) -> float:
    im = img.convert("RGB")
    px = im.load()
    w, h = im.size
    total = 0.0
    cnt = 0
    for y in range(h):
        for x in range(w):
            r0, g0, b0 = px[x, y]
            r1, g1, b1 = px[(x + 1) % w, y]
            r2, g2, b2 = px[x, (y + 1) % h]
            total += (abs(r0 - r1) + abs(g0 - g1) + abs(b0 - b1)) / 3.0
            total += (abs(r0 - r2) + abs(g0 - g2) + abs(b0 - b2)) / 3.0
            cnt += 2
    return total / max(1, cnt)


def draw_rivets(d: ImageDraw.ImageDraw, pts: Sequence[tuple[int, int]], col: tuple[int, int, int, int] = S1, hi: tuple[int, int, int, int] = S4) -> None:
    for x, y in pts:
        d.rectangle([x, y, x + 2, y + 2], fill=col)
        d.point((x, y), fill=hi)


def draw_plate(
    d: ImageDraw.ImageDraw,
    box: tuple[int, int, int, int],
    fill: tuple[int, int, int, int],
    hi: tuple[int, int, int, int],
    sh: tuple[int, int, int, int],
    outline: tuple[int, int, int, int] = OUTLINE,
) -> None:
    x0, y0, x1, y1 = box
    d.rectangle([x0, y0, x1, y1], fill=fill, outline=outline)
    if x1 - x0 >= 4 and y1 - y0 >= 4:
        d.line([(x0 + 1, y0 + 1), (x1 - 2, y0 + 1)], fill=hi)
        d.line([(x0 + 1, y0 + 1), (x0 + 1, y1 - 2)], fill=hi)
        d.line([(x0 + 2, y1 - 1), (x1 - 1, y1 - 1)], fill=sh)
        d.line([(x1 - 1, y0 + 2), (x1 - 1, y1 - 1)], fill=sh)


def draw_oct_plate(
    d: ImageDraw.ImageDraw,
    cx: int,
    cy: int,
    r: int,
    cut: int,
    fill: tuple[int, int, int, int],
    outline: tuple[int, int, int, int] = OUTLINE,
) -> None:
    pts = [
        (cx - r + cut, cy - r),
        (cx + r - cut, cy - r),
        (cx + r, cy - r + cut),
        (cx + r, cy + r - cut),
        (cx + r - cut, cy + r),
        (cx - r + cut, cy + r),
        (cx - r, cy + r - cut),
        (cx - r, cy - r + cut),
    ]
    d.polygon(pts, fill=fill, outline=outline)


def draw_port_stub(d: ImageDraw.ImageDraw, cx: int, cy: int, dx: int, dy: int, w_half: int, length: int, col: tuple[int, int, int, int] = C_HI) -> None:
    if dx != 0:
        x0 = cx if dx > 0 else cx - length
        x1 = cx + length if dx > 0 else cx
        draw_plate(d, (x0, cy - w_half, x1, cy + w_half), S2, S4, S1)
        mx = (x0 + x1) // 2
        d.rectangle([mx - 2, cy - w_half + 2, mx + 2, cy + w_half - 2], fill=col)
    else:
        y0 = cy if dy > 0 else cy - length
        y1 = cy + length if dy > 0 else cy
        draw_plate(d, (cx - w_half, y0, cx + w_half, y1), S2, S4, S1)
        my = (y0 + y1) // 2
        d.rectangle([cx - w_half + 2, my - 2, cx + w_half - 2, my + 2], fill=col)


# ---------------------------------------------------------------------------
# 1. Seamless 64x64 Biomes & Props (0% Bayer, soft flat clusters)
# ---------------------------------------------------------------------------
NEW_BIOME_PALETTES = {
    "polar_ice_cap": {
        "base": hx("#9FB3C0"),
        "alt": hx("#B2C4D0"),
        "mid": hx("#A8BCC8"),
        "dark": hx("#849AA9"),
        "accent": hx("#7A98AC"),
        "prop": (hx("#5D7D94"), hx("#84A4BA"), hx("#B8CCD8")),
        "style": "ice",
    },
    "boreal_taiga": {
        "base": hx("#4E6359"),
        "alt": hx("#5B7166"),
        "mid": hx("#546A60"),
        "dark": hx("#3F5249"),
        "accent": hx("#6A7D70"),
        "prop": (hx("#2E443B"), hx("#3F5E51"), hx("#587868")),
        "style": "taiga",
    },
    "savanna_steppe": {
        "base": hx("#9E9472"),
        "alt": hx("#ABA280"),
        "mid": hx("#A49B79"),
        "dark": hx("#897F60"),
        "accent": hx("#B5AC8B"),
        "prop": (hx("#6A6144"), hx("#847855"), hx("#9E9067")),
        "style": "savanna",
    },
    "tropical_jungle": {
        "base": hx("#3F614E"),
        "alt": hx("#4B6F5A"),
        "mid": hx("#456854"),
        "dark": hx("#314E3E"),
        "accent": hx("#5B7D66"),
        "prop": (hx("#254233"), hx("#355B45"), hx("#4F7B60")),
        "style": "jungle",
    },
    "coastal_shallows": {
        "base": hx("#39738E"),
        "alt": hx("#43809C"),
        "mid": hx("#3E7995"),
        "dark": hx("#2E6078"),
        "accent": hx("#6CA4BC"),
        "prop": (hx("#5F6F78"), hx("#8898A2"), hx("#B5B19D")),
        "style": "shallows",
    },
    "deep_ocean": {
        "base": hx("#1E4158"),
        "alt": hx("#254C66"),
        "mid": hx("#21465F"),
        "dark": hx("#173347"),
        "accent": hx("#336280"),
        "prop": (hx("#183244"), hx("#284B63"), hx("#4A8CAD")),
        "style": "ocean",
    },
}


def make_seamless_biome_tile(biome_id: str, variant_idx: int) -> Image.Image:
    spec = NEW_BIOME_PALETTES[biome_id]
    rng = random.Random(hash((biome_id, variant_idx, 7701)) & 0xFFFFFFFF)
    w, h = 64, 64
    img = Image.new("RGBA", (w, h), spec["base"])
    px = img.load()

    def put_wrap(x: int, y: int, col: tuple[int, int, int, int]) -> None:
        px[x % w, y % h] = col

    def blob_wrap(cx: int, cy: int, rx: int, ry: int, col: tuple[int, int, int, int]) -> None:
        for dy in range(-ry, ry + 1):
            for dx in range(-rx, rx + 1):
                if (dx * dx) / max(1.0, rx * rx) + (dy * dy) / max(1.0, ry * ry) <= 1.0:
                    put_wrap(cx + dx, cy + dy, col)

    # Broad calm clusters (low edge contrast, zero Bayer)
    style = spec["style"]
    for _ in range(5 + variant_idx % 2):
        cx, cy = rng.randint(0, 63), rng.randint(0, 63)
        rx = rng.randint(10, 18)
        ry = rng.randint(6, 12) if style in ("savanna", "shallows", "ocean") else rng.randint(8, 15)
        blob_wrap(cx, cy, rx, ry, spec["mid"])

    for _ in range(3):
        cx, cy = rng.randint(0, 63), rng.randint(0, 63)
        rx = rng.randint(6, 12)
        ry = rng.randint(4, 9) if style in ("shallows", "ocean") else rng.randint(6, 11)
        blob_wrap(cx, cy, rx, ry, spec["alt"])

    for _ in range(2 + (variant_idx % 2)):
        cx, cy = rng.randint(0, 63), rng.randint(0, 63)
        rx, ry = rng.randint(5, 9), rng.randint(3, 6)
        blob_wrap(cx, cy, rx, ry, spec["dark"])

    # Subtle biome-specific readable motif (strictly low contrast)
    if style == "ice":
        # Subtle glacial fracture streaks
        for _ in range(2):
            sx, sy = rng.randint(0, 63), rng.randint(0, 63)
            length = rng.randint(10, 20)
            for i in range(length):
                put_wrap(sx + i, sy + (i // 3), spec["accent"])
        for _ in range(2):
            sx, sy = rng.randint(0, 63), rng.randint(0, 63)
            for i in range(rng.randint(6, 12)):
                put_wrap(sx + i, sy, spec["alt"])
    elif style == "taiga":
        # Pine needle tufts & moss flecks
        for _ in range(6):
            sx, sy = rng.randint(0, 63), rng.randint(0, 63)
            for dx, dy in ((0, 0), (1, 0), (2, 0), (1, -1)):
                put_wrap(sx + dx, sy + dy, spec["accent"] if rng.random() > 0.4 else spec["dark"])
    elif style == "savanna":
        # Dry grass horizontal wisps
        for _ in range(7):
            sx, sy = rng.randint(0, 63), rng.randint(0, 63)
            for i in range(rng.randint(4, 9)):
                put_wrap(sx + i, sy, spec["accent"] if rng.random() > 0.35 else spec["dark"])
    elif style == "jungle":
        # Broad leafy undergrowth patches
        for _ in range(5):
            sx, sy = rng.randint(0, 63), rng.randint(0, 63)
            blob_wrap(sx, sy, rng.randint(2, 4), rng.randint(2, 3), spec["accent"])
            put_wrap(sx + 1, sy + 1, spec["dark"])
    elif style == "shallows":
        # Gentle shallow wave crests + faint sandbar glint
        for _ in range(5):
            sx, sy = rng.randint(0, 63), rng.randint(0, 63)
            for i in range(rng.randint(8, 16)):
                wy = sy + int(round(math.sin(i * 0.5) * 0.8))
                put_wrap(sx + i, wy, spec["accent"])
    elif style == "ocean":
        # Deep ocean calm horizontal swell bands
        for _ in range(4):
            sx, sy = rng.randint(0, 63), rng.randint(0, 63)
            for i in range(rng.randint(12, 24)):
                put_wrap(sx + i, sy, spec["accent"])
                if i % 3 == 0:
                    put_wrap(sx + i, sy + 1, spec["dark"])

    return img


def make_biome_prop(biome_id: str, variant_idx: int) -> Image.Image:
    spec = NEW_BIOME_PALETTES[biome_id]
    p_dark, p_mid, p_hi = spec["prop"]
    img = Image.new("RGBA", (64, 64), TRANSPARENT)
    d = ImageDraw.Draw(img)
    style = spec["style"]
    v = variant_idx

    if style == "ice":
        # Glacial ice crystals / snow boulders
        if v == 0:
            d.polygon([(18, 44), (24, 18), (34, 12), (44, 24), (48, 44), (32, 50)], fill=p_mid)
            d.polygon([(24, 18), (34, 12), (34, 46), (18, 44)], fill=p_hi)
            d.polygon([(34, 12), (44, 24), (48, 44), (34, 46)], fill=p_dark)
        elif v == 1:
            d.polygon([(14, 42), (22, 26), (34, 30), (30, 46)], fill=p_hi)
            d.polygon([(28, 46), (36, 16), (48, 22), (50, 44)], fill=p_mid)
            d.polygon([(36, 16), (48, 22), (50, 44), (38, 44)], fill=p_dark)
        else:
            d.ellipse([16, 28, 48, 48], fill=p_mid)
            d.ellipse([18, 29, 40, 40], fill=p_hi)
            d.ellipse([26, 36, 46, 46], fill=p_dark)
    elif style == "taiga":
        # Top-down Nordic spruce trees & moss stone
        if v == 0:
            d.polygon([(32, 8), (44, 20), (52, 34), (44, 48), (28, 54), (16, 44), (12, 28), (22, 16)], fill=p_dark)
            d.polygon([(32, 12), (42, 24), (46, 36), (34, 46), (20, 38), (18, 24)], fill=p_mid)
            d.polygon([(30, 16), (38, 24), (34, 34), (24, 30)], fill=p_hi)
            d.ellipse([29, 25, 35, 31], fill=hx("#755742"))
        elif v == 1:
            for ox, oy, rad in ((22, 30, 11), (40, 26, 13), (34, 42, 10)):
                d.ellipse([ox - rad, oy - rad, ox + rad, oy + rad], fill=p_dark)
                d.ellipse([ox - rad + 2, oy - rad + 2, ox + rad - 3, oy + rad - 3], fill=p_mid)
                d.ellipse([ox - rad + 3, oy - rad + 3, ox, oy], fill=p_hi)
        else:
            d.polygon([(18, 44), (22, 24), (36, 20), (48, 30), (46, 44), (32, 48)], fill=S2)
            d.polygon([(22, 24), (36, 20), (32, 36), (18, 40)], fill=S3)
            d.rectangle([22, 22, 32, 28], fill=p_hi)
    elif style == "savanna":
        # Flat-top acacia canopy / dry grass tuft / sandstone outcrop
        if v == 0:
            d.ellipse([12, 16, 52, 46], fill=p_dark)
            d.ellipse([14, 14, 48, 40], fill=p_mid)
            d.ellipse([18, 16, 40, 30], fill=p_hi)
            d.rectangle([29, 28, 35, 36], fill=T_DARK)
        elif v == 1:
            for dx, h_bar in ((-12, 14), (-4, 20), (4, 18), (12, 12)):
                d.polygon([(32 + dx, 48), (32 + dx - 4, 48 - h_bar), (32 + dx + 3, 48 - h_bar + 2)], fill=p_hi if dx < 0 else p_mid)
        else:
            d.polygon([(16, 44), (22, 26), (40, 24), (48, 38), (40, 48)], fill=p_dark)
            d.polygon([(22, 26), (40, 24), (36, 36), (20, 38)], fill=p_mid)
            d.polygon([(22, 26), (34, 25), (30, 32)], fill=p_hi)
    elif style == "jungle":
        # Lush palm/fern rosette / moss boulder
        if v == 0:
            for ang in range(0, 360, 45):
                ra = math.radians(ang)
                x1 = 32 + int(math.cos(ra) * 20)
                y1 = 32 + int(math.sin(ra) * 20)
                x2 = 32 + int(math.cos(ra + 0.32) * 11)
                y2 = 32 + int(math.sin(ra + 0.32) * 11)
                x3 = 32 + int(math.cos(ra - 0.32) * 11)
                y3 = 32 + int(math.sin(ra - 0.32) * 11)
                col = p_hi if ang in (180, 225, 270) else (p_mid if ang in (135, 315) else p_dark)
                d.polygon([(32, 32), (x2, y2), (x1, y1), (x3, y3)], fill=col)
            d.ellipse([28, 28, 36, 36], fill=T_LIGHT)
        elif v == 1:
            d.ellipse([14, 18, 50, 48], fill=p_dark)
            d.ellipse([16, 16, 44, 42], fill=p_mid)
            d.ellipse([20, 18, 38, 34], fill=p_hi)
            d.ellipse([30, 24, 38, 32], fill=p_dark)
        else:
            d.ellipse([18, 24, 46, 48], fill=S2)
            d.ellipse([20, 26, 38, 40], fill=p_mid)
            d.ellipse([22, 27, 32, 34], fill=p_hi)
    elif style == "shallows":
        # Coral reef shelf / sea stack rock / sandbar foam
        if v == 0:
            d.ellipse([14, 24, 50, 48], fill=p_dark)
            d.ellipse([18, 20, 44, 40], fill=p_mid)
            d.ellipse([22, 22, 36, 32], fill=p_hi)
        elif v == 1:
            # Subtle muted copper-ochre coral clusters (no neon pink/teal)
            for cx, cy, r in ((24, 32, 8), (38, 30, 7), (32, 42, 6)):
                d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=C_MID)
                d.ellipse([cx - r + 2, cy - r + 2, cx + 1, cy + 1], fill=C_HI)
        else:
            d.polygon([(18, 40), (26, 26), (40, 24), (48, 36), (38, 46)], fill=p_hi)
            d.polygon([(26, 26), (40, 24), (38, 36), (24, 38)], fill=B_FOAM)
    elif style == "ocean":
        # Sea buoy / rocky skerry / kelp float
        if v == 0:
            # Steel & copper navigation buoy
            d.ellipse([22, 22, 42, 42], fill=p_dark)
            d.ellipse([24, 24, 40, 40], fill=C_MID)
            d.ellipse([27, 27, 37, 37], fill=S3)
            d.ellipse([30, 30, 34, 34], fill=A_HOT)
        elif v == 1:
            d.polygon([(18, 42), (24, 24), (40, 22), (48, 38), (36, 46)], fill=p_dark)
            d.polygon([(24, 24), (38, 22), (34, 34), (20, 38)], fill=S2)
            d.line([(20, 40), (46, 40)], fill=B_FOAM, width=2)
        else:
            d.ellipse([20, 28, 44, 40], fill=p_mid)
            d.line([(22, 34), (42, 34)], fill=B_FOAM, width=2)

    return add_outline_and_bevel(img, OUTLINE, NW_BEVEL, 0.40)


def soften_plains_forest() -> list[tuple[str, float, float]]:
    """Slightly softens checkerboard contrast on existing biome_plains_forest_{a..d}.png."""
    results = []
    target_mean = (103, 126, 117)  # Calm Nordic sage-slate
    for v in ("a", "b", "c", "d"):
        p = TILES / f"biome_plains_forest_{v}.png"
        if not p.exists():
            continue
        im = Image.open(p).convert("RGBA")
        before = tile_edge_score(im)
        px = im.load()
        w, h = im.size
        # Blend 28% toward smooth Nordic sage midpoint to soften checkerboard while preserving subtle motif
        for y in range(h):
            for x in range(w):
                r, g, b, a = px[x, y]
                nr = int(round(r * 0.72 + target_mean[0] * 0.28))
                ng = int(round(g * 0.72 + target_mean[1] * 0.28))
                nb = int(round(b * 0.72 + target_mean[2] * 0.28))
                px[x, y] = (nr, ng, nb, 255)
        im.save(p)
        after = tile_edge_score(im)
        results.append((p.name, round(before, 2), round(after, 2)))
    return results


# ---------------------------------------------------------------------------
# 2. 6 New Base Ore/Fluid Deposits (64x64 RGBA8)
# ---------------------------------------------------------------------------
def make_deposit(res_id: str) -> Image.Image:
    img = Image.new("RGBA", (64, 64), TRANSPARENT)
    d = ImageDraw.Draw(img)

    if res_id == "quartz":
        # Crisp white-slate quartz shards
        shards = [
            [(18, 44), (24, 16), (34, 24), (28, 46)],
            [(30, 48), (38, 12), (48, 22), (42, 48)],
            [(12, 36), (18, 26), (26, 36), (20, 46)],
        ]
        for s in shards:
            d.polygon(s, fill=S3)
            d.line([s[0], s[1], s[2]], fill=S4, width=2)
    elif res_id == "bauxite":
        # Terracotta/copper-rust bauxite nodules
        for cx, cy, rx, ry, col in (
            (22, 30, 10, 8, C_DARK),
            (38, 26, 12, 9, C_MID),
            (32, 42, 13, 8, C_HI),
            (20, 40, 7, 6, C_MID),
        ):
            d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=col)
            d.ellipse([cx - rx + 2, cy - ry + 2, cx, cy], fill=C_RIM)
    elif res_id == "titanium_ore":
        # Cool metallic blue-slate faceted veins
        d.polygon([(14, 40), (22, 18), (44, 16), (52, 34), (42, 50), (20, 48)], fill=S1)
        d.polygon([(20, 38), (26, 22), (40, 22), (46, 34), (38, 44), (24, 42)], fill=S2)
        for pts in ([(24, 30), (32, 22), (38, 30)], [(32, 42), (40, 34), (44, 40)]):
            d.polygon(pts, fill=S4)
            d.line(pts, fill=B_FOAM, width=1)
    elif res_id == "uranium_ore":
        # Nordic patina-amber ore vein (no garish neon green)
        d.ellipse([14, 18, 50, 48], fill=S1)
        d.polygon([(22, 42), (26, 20), (38, 18), (44, 38), (34, 46)], fill=P_DARK)
        for cx, cy, r in ((26, 30, 5), (38, 28, 4), (33, 38, 5)):
            d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=P_MID)
            d.ellipse([cx - 2, cy - 2, cx + 1, cy + 1], fill=A_HOT)
    elif res_id == "seawater":
        # Crisp circular coastal water pool patch
        d.ellipse([8, 12, 56, 52], fill=B_DEEP)
        d.ellipse([12, 16, 52, 48], fill=B_DARK)
        d.ellipse([16, 20, 48, 44], fill=B_HI)
        d.arc([18, 22, 44, 38], start=190, end=330, fill=B_FOAM, width=2)
        d.arc([24, 32, 46, 44], start=20, end=150, fill=B_FOAM, width=2)
    elif res_id == "rare_earth":
        # Nordic mineral slate + copper-amber crystalline flakes (zero purple corruption)
        d.polygon([(14, 42), (22, 20), (42, 16), (50, 36), (38, 50), (20, 48)], fill=S1)
        for pts, c in (
            ([(20, 36), (26, 18), (34, 28), (26, 40)], M_MID),
            ([(32, 26), (42, 16), (46, 34), (36, 42)], M_HI),
            ([(24, 42), (34, 34), (42, 44), (30, 48)], C_HI),
        ):
            d.polygon(pts, fill=c)
        d.rectangle([30, 26, 34, 30], fill=A_HOT)

    return add_outline_and_bevel(img, OUTLINE, NW_BEVEL, 0.35)


# ---------------------------------------------------------------------------
# 3. 16 New Resource Icons (64x64 UI + 32x32 belt)
# ---------------------------------------------------------------------------
def make_resource_icon(res_id: str) -> Image.Image:
    img = Image.new("RGBA", (64, 64), TRANSPARENT)
    d = ImageDraw.Draw(img)

    if res_id == "quartz":
        d.polygon([(32, 8), (46, 22), (42, 50), (32, 56), (20, 48), (18, 24)], fill=S3)
        d.polygon([(32, 8), (32, 56), (20, 48), (18, 24)], fill=S4)
        d.polygon([(32, 8), (46, 22), (42, 50), (32, 34)], fill=B_FOAM)
    elif res_id == "bauxite":
        d.polygon([(14, 36), (22, 16), (42, 14), (50, 30), (46, 48), (24, 50)], fill=C_DARK)
        d.polygon([(18, 34), (24, 18), (40, 18), (44, 32), (34, 44), (20, 42)], fill=C_MID)
        d.polygon([(22, 26), (32, 18), (38, 28), (28, 36)], fill=C_HI)
        d.rectangle([24, 22, 29, 27], fill=C_RIM)
    elif res_id == "titanium_ore":
        d.polygon([(14, 40), (20, 18), (38, 12), (50, 26), (46, 48), (24, 52)], fill=S1)
        d.polygon([(20, 38), (26, 20), (40, 18), (44, 34), (34, 46)], fill=S3)
        d.polygon([(26, 20), (36, 18), (34, 32), (24, 30)], fill=S4)
        d.line([(28, 38), (42, 28)], fill=B_FOAM, width=2)
    elif res_id == "uranium_ore":
        d.polygon([(16, 42), (20, 20), (36, 12), (48, 24), (46, 46), (28, 52)], fill=S1)
        d.polygon([(22, 38), (26, 22), (40, 22), (42, 40), (28, 46)], fill=P_DARK)
        for cx, cy, r in ((28, 28, 5), (38, 32, 5), (30, 40, 4)):
            d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=P_HI)
            d.rectangle([cx - 1, cy - 1, cx + 1, cy + 1], fill=A_HOT)
    elif res_id == "seawater":
        d.polygon([(32, 10), (46, 30), (46, 44), (38, 52), (26, 52), (18, 44), (18, 30)], fill=B_DARK)
        d.polygon([(32, 14), (42, 32), (40, 44), (32, 48), (22, 42), (22, 32)], fill=B_HI)
        d.polygon([(28, 22), (26, 34), (30, 36), (32, 24)], fill=B_FOAM)
    elif res_id == "rare_earth":
        d.polygon([(14, 38), (22, 16), (40, 14), (50, 32), (42, 50), (22, 50)], fill=S1)
        d.polygon([(20, 36), (26, 18), (38, 20), (36, 42)], fill=M_MID)
        d.polygon([(34, 22), (46, 26), (42, 44), (32, 40)], fill=M_HI)
        d.polygon([(22, 40), (34, 36), (38, 48), (24, 48)], fill=C_HI)
        d.rectangle([28, 24, 33, 29], fill=A_HOT)
    elif res_id == "optical_crystal":
        # Faceted North Sea glass prism
        d.polygon([(32, 8), (50, 26), (40, 54), (24, 54), (14, 26)], fill=B_DARK)
        d.polygon([(32, 10), (46, 26), (32, 50), (18, 26)], fill=B_HI)
        d.polygon([(32, 10), (32, 36), (18, 26)], fill=B_FOAM)
        d.polygon([(32, 36), (46, 26), (32, 50)], fill=P_HI)
    elif res_id == "aluminum_ingot":
        # Bright brushed slate ingot bar
        d.polygon([(10, 36), (22, 18), (54, 18), (46, 44), (14, 44)], fill=S2)
        d.polygon([(14, 34), (24, 20), (50, 20), (42, 34)], fill=S4)
        d.line([(20, 24), (44, 24)], fill=NW_BEVEL, width=2)
    elif res_id == "aluminum_frame":
        # Hollow riveted slate truss frame
        draw_plate(d, (10, 10, 54, 54), S3, S4, S2)
        d.rectangle([20, 20, 44, 44], fill=TRANSPARENT, outline=OUTLINE)
        d.line([(12, 12), (20, 20)], fill=S4, width=2)
        d.line([(52, 12), (44, 20)], fill=S2, width=2)
        d.line([(12, 52), (20, 44)], fill=S2, width=2)
        d.line([(52, 52), (44, 44)], fill=S1, width=2)
        draw_rivets(d, [(13, 13), (48, 13), (13, 48), (48, 48)])
    elif res_id == "titanium_ingot":
        # Heavy dark-slate + blue sheen chamfered bar
        d.polygon([(10, 38), (20, 16), (54, 16), (48, 46), (14, 46)], fill=S1)
        d.polygon([(14, 36), (22, 18), (50, 18), (44, 36)], fill=S2)
        d.line([(18, 22), (46, 22)], fill=S4, width=2)
        d.line([(18, 26), (40, 26)], fill=B_HI, width=2)
    elif res_id == "titanium_armor":
        # Overlapping beveled armor shield plate
        d.polygon([(12, 14), (52, 14), (52, 36), (32, 54), (12, 36)], fill=S2)
        d.polygon([(18, 18), (46, 18), (46, 34), (32, 46), (18, 34)], fill=S3)
        d.line([(32, 16), (32, 48)], fill=C_HI, width=3)
        draw_rivets(d, [(16, 18), (44, 18), (20, 34), (40, 34)])
    elif res_id == "uranium_powder":
        # Steel canister dish heaped with patina-amber powder
        d.polygon([(14, 44), (18, 34), (46, 34), (50, 44), (44, 52), (20, 52)], fill=S2)
        d.polygon([(18, 34), (32, 16), (46, 34)], fill=P_MID)
        d.polygon([(22, 34), (32, 20), (36, 34)], fill=P_HI)
        d.rectangle([29, 26, 33, 30], fill=A_HOT)
    elif res_id == "nuclear_fuel":
        # Clockwork fuel rod cylinder with glowing patina/amber core slits
        draw_plate(d, (20, 8, 44, 56), S2, S4, S1)
        draw_plate(d, (16, 10, 48, 18), C_MID, C_RIM, C_DARK)
        draw_plate(d, (16, 46, 48, 54), C_MID, C_RIM, C_DARK)
        for yy in (23, 31, 39):
            d.rectangle([24, yy, 40, yy + 4], fill=P_HI)
            d.rectangle([28, yy + 1, 36, yy + 3], fill=A_HOT)
    elif res_id == "uranium_ammo":
        # Copper-jacketed heavy shell with patina band
        d.polygon([(22, 52), (22, 24), (32, 10), (42, 24), (42, 52)], fill=C_MID)
        d.polygon([(24, 50), (24, 24), (32, 12), (32, 50)], fill=C_HI)
        d.rectangle([22, 32, 42, 40], fill=P_MID)
        d.rectangle([24, 34, 34, 38], fill=A_HOT)
        d.rectangle([20, 48, 44, 54], fill=S2)
    elif res_id == "rare_oxide":
        # Glass flask filled with Nordic slate-mineral oxide & copper cap
        d.rectangle([26, 10, 38, 22], fill=S3)
        d.rectangle([24, 8, 40, 13], fill=C_HI)
        d.polygon([(26, 22), (38, 22), (50, 46), (44, 54), (20, 54), (14, 46)], fill=S1)
        d.polygon([(22, 34), (42, 34), (47, 46), (42, 51), (22, 51), (17, 46)], fill=M_MID)
        d.polygon([(22, 36), (34, 36), (30, 50), (20, 48)], fill=M_HI)
        d.rectangle([26, 40, 32, 44], fill=C_RIM)
    elif res_id == "quantum_chip":
        # Precision Nordic clockwork processor: slate die, copper pins, patina/amber core
        for i in range(4):
            pos = 18 + i * 8
            d.rectangle([pos, 6, pos + 4, 14], fill=C_HI)
            d.rectangle([pos, 50, pos + 4, 58], fill=C_MID)
            d.rectangle([6, pos, 14, pos + 4], fill=C_HI)
            d.rectangle([50, pos, 58, pos + 4], fill=C_MID)
        draw_plate(d, (14, 14, 50, 50), S1, S3, S1)
        draw_plate(d, (20, 20, 44, 44), P_DARK, P_HI, P_DARK)
        d.rectangle([26, 26, 38, 38], fill=C_MID)
        d.rectangle([29, 29, 35, 35], fill=A_HOT)

    return add_outline_and_bevel(img, OUTLINE, NW_BEVEL, 0.35)


# ---------------------------------------------------------------------------
# 4. 9 New Building Sprites + Emissive + W10 Turret + 64x64 UI Icons
# ---------------------------------------------------------------------------
def make_building(bid: str) -> tuple[Image.Image, Image.Image, Image.Image | None]:
    """Returns (idle_rgba, emissive_rgba, optional_turret_rgba)."""
    sizes = {
        "K10": 192,
        "V15": 64,
        "M17": 192,
        "M18": 192,
        "M19": 192,
        "M20": 192,
        "M21": 256,
        "R7": 256,
        "W10": 192,
    }
    sz = sizes[bid]
    cx, cy = sz // 2, sz // 2
    img = Image.new("RGBA", (sz, sz), TRANSPARENT)
    em = Image.new("RGBA", (sz, sz), TRANSPARENT)
    d = ImageDraw.Draw(img)
    de = ImageDraw.Draw(em)
    turret: Image.Image | None = None

    if bid == "V15":
        # 1x1 Pontoon Bridge Deck (no outline needed around tile edge for seamless bridging)
        draw_plate(d, (0, 2, 63, 61), S1, S2, S1)
        # Dual steel pontoons underneath edges
        draw_plate(d, (2, 4, 61, 13), S2, S4, S1)
        draw_plate(d, (2, 50, 61, 59), S2, S4, S1)
        # Cross timber deck planks
        for x in range(4, 60, 8):
            col = T_HI if ((x // 8) % 2 == 0) else T_MID
            draw_plate(d, (x, 12, x + 6, 51), col, T_LIGHT, T_DARK, OUTLINE)
        # Copper corner cleats
        draw_rivets(d, [(5, 7), (54, 7), (5, 54), (54, 54)], C_DARK, C_RIM)
        # Subtle lantern pips
        de.rectangle([30, 6, 33, 9], fill=A_HOT)
        de.rectangle([30, 54, 33, 57], fill=A_HOT)
        return enforce_binary_alpha(img), clamp_emissive_area(em), None

    if bid == "K10":
        # 3x3 Offshore Oil Rig (192x192)
        # Corner buoyant pontoons
        for px0, py0 in ((14, 14), (138, 14), (14, 138), (138, 138)):
            draw_plate(d, (px0, py0, px0 + 40, py0 + 40), S2, S4, S1)
            d.ellipse([px0 + 8, py0 + 8, px0 + 32, py0 + 32], fill=C_MID, outline=OUTLINE)
        # Cross truss deck
        draw_plate(d, (26, 26, 166, 166), S1, S2, S1)
        draw_plate(d, (38, 38, 154, 154), S2, S3, S1)
        # Port stubs (4 sides)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            draw_port_stub(d, cx + dx * 60, cy + dy * 60, dx, dy, 10, 26, C_HI)
        # Crude storage tanks
        for tx, ty in ((56, 62), (56, 130)):
            d.ellipse([tx - 18, ty - 18, tx + 18, ty + 18], fill=S3, outline=OUTLINE)
            d.ellipse([tx - 12, ty - 12, tx + 12, ty + 12], fill=S1, outline=OUTLINE)
        # Central derrick tower
        draw_plate(d, (72, 72, 120, 120), S3, S4, S2)
        d.line([(72, 72), (120, 120)], fill=S1, width=4)
        d.line([(120, 72), (72, 120)], fill=S1, width=4)
        draw_plate(d, (84, 84, 108, 108), C_MID, C_RIM, C_DARK)
        # Flare stack
        d.ellipse([126, 46, 148, 68], fill=S2, outline=OUTLINE)
        d.ellipse([132, 52, 142, 62], fill=A_HI)
        de.ellipse([133, 53, 141, 61], fill=A_HOT)
        de.rectangle([92, 92, 100, 100], fill=A_HOT)
        draw_rivets(d, [(32, 32), (156, 32), (32, 156), (156, 156)])

    elif bid == "M17":
        # 3x3 Coastal Desalination Plant (192x192)
        draw_oct_plate(d, cx, cy, 80, 18, S2)
        draw_plate(d, (28, 28, 164, 164), S2, S4, S1)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            draw_port_stub(d, cx + dx * 68, cy + dy * 68, dx, dy, 12, 22, B_HI)
        # Dual membrane tanks
        for bx in (62, 130):
            d.ellipse([bx - 24, 48, bx + 24, 96], fill=B_DEEP, outline=OUTLINE)
            d.ellipse([bx - 18, 54, bx + 18, 90], fill=B_HI, outline=OUTLINE)
            d.arc([bx - 14, 58, bx + 14, 86], 200, 340, fill=B_FOAM, width=2)
        # Evaporator manifold + copper condenser pipes
        draw_plate(d, (46, 108, 146, 148), S3, S4, S2)
        draw_plate(d, (58, 116, 134, 140), P_MID, P_HI, P_DARK)
        draw_plate(d, (88, 66, 104, 114), C_MID, C_RIM, C_DARK)
        de.rectangle([62, 124, 70, 132], fill=B_FOAM)
        de.rectangle([122, 124, 130, 132], fill=B_FOAM)
        draw_rivets(d, [(36, 36), (152, 36), (36, 152), (152, 152)])

    elif bid == "M18":
        # 3x3 Optics & Aluminum Foundry (192x192)
        draw_oct_plate(d, cx, cy, 80, 20, S2)
        draw_plate(d, (32, 32, 160, 160), S3, S4, S2)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            draw_port_stub(d, cx + dx * 64, cy + dy * 64, dx, dy, 12, 24, C_HI)
        # Optical lens chamber (left)
        draw_plate(d, (44, 52, 92, 140), S1, S2, S1)
        d.ellipse([50, 74, 86, 118], fill=B_DARK, outline=OUTLINE)
        d.ellipse([56, 80, 80, 112], fill=B_FOAM, outline=OUTLINE)
        # Aluminum crucible furnace (right)
        draw_plate(d, (104, 48, 150, 144), C_DARK, C_RIM, C_DARK)
        draw_plate(d, (112, 62, 142, 130), S2, S4, S1)
        d.rectangle([118, 76, 136, 116], fill=A_MID)
        d.rectangle([122, 84, 132, 108], fill=A_HOT)
        de.rectangle([123, 86, 131, 106], fill=A_HOT)
        de.rectangle([64, 92, 72, 100], fill=B_FOAM)

    elif bid == "M19":
        # 3x3 Titanium Arc Furnace (192x192)
        draw_oct_plate(d, cx, cy, 82, 16, S1)
        draw_plate(d, (26, 26, 166, 166), S2, S4, S1)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            draw_port_stub(d, cx + dx * 70, cy + dy * 70, dx, dy, 12, 20, A_HI)
        # Outer copper busbars
        for bx in (42, 134):
            draw_plate(d, (bx, 42, bx + 16, 150), C_MID, C_RIM, C_DARK)
        # Central arc crucible ring
        d.ellipse([58, 58, 134, 134], fill=S3, outline=OUTLINE)
        d.ellipse([68, 68, 124, 124], fill=S1, outline=OUTLINE)
        d.ellipse([78, 78, 114, 114], fill=A_DARK, outline=OUTLINE)
        # 3 arc electrodes
        for ang in (30, 150, 270):
            ra = math.radians(ang)
            ex = int(cx + math.cos(ra) * 28)
            ey = int(cy + math.sin(ra) * 28)
            d.ellipse([ex - 8, ey - 8, ex + 8, ey + 8], fill=S4, outline=OUTLINE)
        d.ellipse([cx - 10, cy - 10, cx + 10, cy + 10], fill=A_HOT)
        de.ellipse([cx - 9, cy - 9, cx + 9, cy + 9], fill=A_HOT)
        draw_rivets(d, [(32, 32), (156, 32), (32, 156), (156, 156)])

    elif bid == "M20":
        # 3x3 Nuclear Centrifuge (192x192)
        draw_oct_plate(d, cx, cy, 82, 22, S2)
        draw_plate(d, (30, 30, 162, 162), S2, S4, S1)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            draw_port_stub(d, cx + dx * 66, cy + dy * 66, dx, dy, 11, 22, P_HI)
        # 4 centrifuge drums
        for tx, ty in ((66, 66), (126, 66), (66, 126), (126, 126)):
            d.ellipse([tx - 22, ty - 22, tx + 22, ty + 22], fill=S3, outline=OUTLINE)
            d.ellipse([tx - 16, ty - 16, tx + 16, ty + 16], fill=P_DARK, outline=OUTLINE)
            d.ellipse([tx - 10, ty - 10, tx + 10, ty + 10], fill=P_MID, outline=OUTLINE)
            d.ellipse([tx - 4, ty - 4, tx + 4, ty + 4], fill=A_HOT)
            de.ellipse([tx - 3, ty - 3, tx + 3, ty + 3], fill=P_HI)
        # Central copper manifold
        d.ellipse([cx - 18, cy - 18, cx + 18, cy + 18], fill=C_MID, outline=OUTLINE)
        d.ellipse([cx - 10, cy - 10, cx + 10, cy + 10], fill=C_RIM, outline=OUTLINE)
        de.ellipse([cx - 4, cy - 4, cx + 4, cy + 4], fill=A_HOT)

    elif bid == "M21":
        # 4x4 Rare-Earth Semiconductor / Quantum Fab (256x256)
        draw_oct_plate(d, cx, cy, 112, 24, S1)
        draw_plate(d, (28, 28, 228, 228), S2, S4, S1)
        # 8 port stubs (2 per edge)
        for off in (-40, 40):
            draw_port_stub(d, 228, cy + off, 1, 0, 10, 20, C_HI)
            draw_port_stub(d, 28, cy + off, -1, 0, 10, 20, C_HI)
            draw_port_stub(d, cx + off, 228, 0, 1, 10, 20, C_HI)
            draw_port_stub(d, cx + off, 28, 0, -1, 10, 20, C_HI)
        # Cleanroom corner blocks
        for bx, by in ((44, 44), (168, 44), (44, 168), (168, 168)):
            draw_plate(d, (bx, by, bx + 44, by + 44), S3, S4, S2)
            draw_plate(d, (bx + 10, by + 10, bx + 34, by + 34), M_DARK, M_HI, S1)
        # Central clockwork wafer ring
        d.ellipse([80, 80, 176, 176], fill=C_MID, outline=OUTLINE)
        d.ellipse([92, 92, 164, 164], fill=S1, outline=OUTLINE)
        d.ellipse([104, 104, 152, 152], fill=P_DARK, outline=OUTLINE)
        # Precision gold-copper cross traces
        d.rectangle([124, 54, 132, 202], fill=C_HI, outline=OUTLINE)
        d.rectangle([54, 124, 202, 132], fill=C_HI, outline=OUTLINE)
        d.ellipse([114, 114, 142, 142], fill=P_HI, outline=OUTLINE)
        d.ellipse([122, 122, 134, 134], fill=A_HOT)
        de.ellipse([120, 120, 136, 136], fill=A_HOT)
        for lx, ly in ((64, 64), (188, 64), (64, 188), (188, 188)):
            de.rectangle([lx, ly, lx + 4, ly + 4], fill=B_FOAM)

    elif bid == "R7":
        # 4x4 Coastal Shipyard (256x256)
        # Concrete & slate drydock basin walls
        draw_plate(d, (16, 16, 240, 240), S2, S4, S1)
        # Flooded launch channel down center
        draw_plate(d, (64, 20, 192, 236), B_DEEP, B_MID, B_DEEP)
        for y in range(36, 224, 28):
            d.line([(76, y), (180, y)], fill=B_HI, width=2)
        # Left & right gantry crane piers
        draw_plate(d, (24, 24, 68, 232), S3, S4, S2)
        draw_plate(d, (188, 24, 232, 232), S3, S4, S2)
        # Overhead copper crane bridge
        draw_plate(d, (20, 96, 236, 132), C_MID, C_RIM, C_DARK)
        draw_plate(d, (88, 86, 168, 142), S2, S4, S1)
        d.rectangle([104, 102, 152, 126], fill=S3, outline=OUTLINE)
        # Hazard dock stripes on launch lip
        for i in range(0, 4):
            y0 = 188 + i * 10
            d.rectangle([58, y0, 68, y0 + 5], fill=A_HI)
            d.rectangle([188, y0, 198, y0 + 5], fill=A_HI)
        # Beacon lights
        for bx, by in ((42, 42), (210, 42), (42, 210), (210, 210)):
            de.rectangle([bx, by, bx + 6, by + 6], fill=A_HOT)
        draw_rivets(d, [(32, 60), (220, 60), (32, 170), (220, 170)])

    elif bid == "W10":
        # 3x3 Coastal Torpedo Battery Base (192x192) + rotating turret (112x112)
        draw_oct_plate(d, cx, cy, 80, 22, S1)
        draw_oct_plate(d, cx, cy, 70, 18, S2)
        draw_oct_plate(d, cx, cy, 56, 14, S3)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            draw_port_stub(d, cx + dx * 64, cy + dy * 64, dx, dy, 10, 22, B_HI)
        # Copper recoil ring
        d.ellipse([cx - 42, cy - 42, cx + 42, cy + 42], fill=C_MID, outline=OUTLINE)
        d.ellipse([cx - 32, cy - 32, cx + 32, cy + 32], fill=S1, outline=OUTLINE)
        draw_rivets(d, [(48, 48), (140, 48), (48, 140), (140, 140)])
        de.rectangle([cx - 4, 30, cx + 4, 36], fill=A_HOT)
        de.rectangle([cx - 4, 156, cx + 4, 162], fill=A_HOT)

        # Turret (112x112, pointing EAST = +X)
        turret = Image.new("RGBA", (112, 112), TRANSPARENT)
        dt = ImageDraw.Draw(turret)
        # Twin heavy torpedo launch tubes pointing +X
        draw_plate(dt, (44, 30, 104, 46), S3, S4, S1)
        draw_plate(dt, (44, 66, 104, 82), S3, S4, S1)
        dt.rectangle([94, 32, 104, 44], fill=C_HI, outline=OUTLINE)
        dt.rectangle([94, 68, 104, 80], fill=C_HI, outline=OUTLINE)
        # Armored housing
        draw_oct_plate(dt, 48, 56, 28, 8, S2)
        draw_plate(dt, (28, 36, 70, 76), S3, S4, S2)
        draw_plate(dt, (36, 44, 58, 68), C_MID, C_RIM, C_DARK)
        dt.rectangle([42, 52, 52, 60], fill=B_FOAM)
        turret = add_outline_and_bevel(turret, OUTLINE, NW_BEVEL, 0.50)

    img = add_outline_and_bevel(img, OUTLINE, NW_BEVEL, 0.48)
    em = clamp_emissive_area(em, 0.045)
    return img, em, turret


def make_building_icon(idle: Image.Image, turret: Image.Image | None = None) -> Image.Image:
    comp = idle.copy()
    if turret is not None:
        tw, th = turret.size
        cw, ch = comp.size
        comp.alpha_composite(turret, ((cw - tw) // 2, (ch - th) // 2))
    icon = comp.resize((64, 64), Image.NEAREST)
    return enforce_binary_alpha(icon)


# ---------------------------------------------------------------------------
# 5. 4 Naval Units + 1 Enemy Portal (+ Emissive)
# ---------------------------------------------------------------------------
def make_unit(unit_id: str) -> tuple[Image.Image, Image.Image]:
    sizes = {
        "ship_patrol": 96,
        "ship_destroyer": 128,
        "raider_boat": 80,
        "dreadnought_ship": 144,
        "enemy_portal": 160,
    }
    sz = sizes[unit_id]
    cx, cy = sz // 2, sz // 2
    img = Image.new("RGBA", (sz, sz), TRANSPARENT)
    em = Image.new("RGBA", (sz, sz), TRANSPARENT)
    d = ImageDraw.Draw(img)
    de = ImageDraw.Draw(em)

    if unit_id == "ship_patrol":
        # Facing EAST (+X), sleek Nordic patrol boat
        hull = [(12, 34), (58, 26), (86, 48), (58, 70), (12, 62)]
        d.polygon(hull, fill=S2)
        d.polygon([(18, 38), (56, 32), (76, 48), (56, 64), (18, 58)], fill=S3)
        draw_plate(d, (26, 38, 52, 58), S4, NW_BEVEL, S2)
        draw_plate(d, (38, 42, 50, 54), B_HI, B_FOAM, B_DEEP)
        # Forward light gun turret
        d.ellipse([54, 42, 68, 54], fill=C_MID, outline=OUTLINE)
        d.rectangle([62, 46, 78, 50], fill=C_RIM, outline=OUTLINE)
        de.rectangle([42, 45, 48, 51], fill=B_FOAM)

    elif unit_id == "ship_destroyer":
        # Heavy allied destroyer with twin turrets & copper funnels
        hull = [(12, 44), (36, 30), (88, 32), (118, 64), (88, 96), (36, 98), (12, 84)]
        d.polygon(hull, fill=S1)
        d.polygon([(18, 48), (38, 36), (86, 38), (108, 64), (86, 90), (38, 92), (18, 80)], fill=S3)
        # Superstructure deck
        draw_plate(d, (34, 46, 76, 82), S2, S4, S1)
        draw_plate(d, (46, 52, 68, 76), S4, NW_BEVEL, S2)
        d.rectangle([58, 56, 66, 72], fill=B_HI, outline=OUTLINE)
        # Twin copper smokestacks
        d.ellipse([36, 56, 48, 72], fill=C_MID, outline=OUTLINE)
        # Fore & aft turrets
        for tx in (86, 26):
            d.ellipse([tx - 10, cy - 10, tx + 10, cy + 10], fill=S2, outline=OUTLINE)
            d.rectangle([tx + 2, cy - 4, tx + 20, cy - 1], fill=C_HI)
            d.rectangle([tx + 2, cy + 1, tx + 20, cy + 4], fill=C_HI)
        de.rectangle([60, 58, 64, 70], fill=B_FOAM)
        de.rectangle([16, 62, 20, 66], fill=A_HOT)

    elif unit_id == "raider_boat":
        # Fast enemy raider boat: sharp angular crimson-copper wedge
        hull = [(10, 26), (48, 18), (72, 40), (48, 62), (10, 54), (18, 40)]
        d.polygon(hull, fill=R_DARK)
        d.polygon([(18, 30), (46, 24), (64, 40), (46, 56), (18, 50)], fill=S1)
        d.polygon([(26, 34), (48, 30), (58, 40), (48, 50), (26, 46)], fill=R_HI)
        d.rectangle([42, 37, 68, 43], fill=C_HI, outline=OUTLINE)
        de.rectangle([34, 37, 40, 43], fill=R_HOT)

    elif unit_id == "dreadnought_ship":
        # Boss enemy dreadnought: armored dark iron hull, crimson-copper trim, triple bow cannon
        hull = [(10, 46), (34, 24), (102, 24), (136, 72), (102, 120), (34, 120), (10, 98)]
        d.polygon(hull, fill=S1)
        d.polygon([(18, 50), (38, 32), (98, 32), (124, 72), (98, 112), (38, 112), (18, 94)], fill=R_DARK)
        # Side armor sponsons
        draw_plate(d, (32, 36, 98, 52), S2, S3, S1)
        draw_plate(d, (32, 92, 98, 108), S2, S3, S1)
        # Citadel
        draw_plate(d, (36, 52, 88, 92), S1, S3, S1)
        draw_plate(d, (46, 58, 76, 86), R_MID, R_HI, R_DARK)
        # Twin heavy broadside batteries
        for ty in (44, 100):
            d.ellipse([60, ty - 8, 76, ty + 8], fill=C_MID, outline=OUTLINE)
        # Bow triple siege turret
        d.ellipse([86, 54, 114, 90], fill=S2, outline=OUTLINE)
        for dy in (-10, 0, 10):
            d.rectangle([104, 70 + dy, 132, 74 + dy], fill=C_HI, outline=OUTLINE)
        # Glowing furnace vents
        de.rectangle([48, 66, 56, 78], fill=R_HOT)
        de.rectangle([66, 68, 74, 76], fill=A_HOT)

    elif unit_id == "enemy_portal":
        # Ominous crimson-copper crystalline rift (160x160)
        # Outer fractured slate stone anchor ring
        for ang in range(0, 360, 30):
            ra = math.radians(ang)
            rx = int(cx + math.cos(ra) * 58)
            ry = int(cy + math.sin(ra) * 58)
            d.polygon([
                (rx - 12, ry - 8),
                (rx + 10, ry - 12),
                (rx + 14, ry + 8),
                (rx - 8, ry + 12),
            ], fill=S1 if ang % 60 == 0 else S2)
        # Inner copper-crimson containment ring
        d.ellipse([28, 28, 132, 132], fill=R_DARK, outline=OUTLINE)
        d.ellipse([38, 38, 122, 122], fill=C_DARK, outline=OUTLINE)
        # Jagged crystal spikes pointing inward
        for ang in range(0, 360, 45):
            ra = math.radians(ang)
            p_out1 = (int(cx + math.cos(ra - 0.18) * 52), int(cy + math.sin(ra - 0.18) * 52))
            p_out2 = (int(cx + math.cos(ra + 0.18) * 52), int(cy + math.sin(ra + 0.18) * 52))
            p_tip = (int(cx + math.cos(ra) * 26), int(cy + math.sin(ra) * 26))
            col = C_HI if ang % 90 == 0 else R_HI
            d.polygon([p_out1, p_tip, p_out2], fill=col)
        # Deep void rift core
        d.polygon([
            (cx, 44), (cx + 18, 66), (cx + 34, cy),
            (cx + 18, 94), (cx, 116), (cx - 18, 94),
            (cx - 34, cy), (cx - 18, 66),
        ], fill=OUTLINE)
        d.polygon([
            (cx, 54), (cx + 12, 70), (cx + 22, cy),
            (cx + 12, 90), (cx, 106), (cx - 12, 90),
            (cx - 22, cy), (cx - 12, 70),
        ], fill=R_MID)
        # Sharp emissive rift slit & runes (<= 5% area)
        de.polygon([(cx, 58), (cx + 7, cy), (cx, 102), (cx - 7, cy)], fill=R_HOT)
        de.ellipse([cx - 5, cy - 5, cx + 5, cy + 5], fill=A_HOT)

    img = add_outline_and_bevel(img, OUTLINE, NW_BEVEL, 0.45)
    em = clamp_emissive_area(em, 0.048)
    return img, em


# ---------------------------------------------------------------------------
# 6. Contact Sheet Generator
# ---------------------------------------------------------------------------
def build_contact_sheet() -> Path:
    bg = hx("#171E26")
    panel = hx("#222B34")
    border = hx("#384757")
    txt = hx("#E8EEF2")
    accent = hx("#E8A88A")

    sheet_w, sheet_h = 1280, 920
    sheet = Image.new("RGBA", (sheet_w, sheet_h), bg)
    d = ImageDraw.Draw(sheet)

    try:
        font = ImageFont.truetype("C:/Windows/Fonts/consola.ttf", 14)
        font_h = ImageFont.truetype("C:/Windows/Fonts/consolab.ttf", 18)
    except Exception:
        font = ImageFont.load_default()
        font_h = font

    d.text((24, 16), "V7-13 / V7-14 ART FORGE — NORDIC SLATE & COPPER (64px/tile, 0% Bayer)", fill=accent, font=font_h)

    def paste_cell(im: Image.Image, x: int, y: int, box_s: int, label: str) -> None:
        d.rectangle([x, y, x + box_s, y + box_s], fill=panel, outline=border)
        if im.size[0] <= box_s - 8 and im.size[1] <= box_s - 8:
            tw, th = im.size
            disp = im
        else:
            disp = im.copy()
            disp.thumbnail((box_s - 8, box_s - 8), Image.NEAREST)
            tw, th = disp.size
        sheet.alpha_composite(disp, (x + (box_s - tw) // 2, y + (box_s - th) // 2))
        d.text((x, y + box_s + 4), label[:16], fill=txt, font=font)

    # Row 1: 6 new biomes (tiled 2x2 preview) + softened plains_forest
    y = 56
    d.text((24, y - 20), "1. BIOMES (6 new + softened plains_forest)", fill=accent, font=font)
    biomes = list(NEW_BIOME_PALETTES.keys()) + ["plains_forest"]
    for i, bid in enumerate(biomes):
        t = Image.new("RGBA", (64, 64))
        for j, v in enumerate(("a", "b", "c", "d")):
            src = Image.open(TILES / f"biome_{bid}_{v}.png").convert("RGBA").resize((32, 32), Image.NEAREST)
            t.paste(src, ((j % 2) * 32, (j // 2) * 32))
        paste_cell(t, 24 + i * 170, y, 88, bid.replace("_", " "))

    # Row 2: 6 new deposits + 6 base icons
    y = 200
    d.text((24, y - 20), "2. NEW DEPOSITS (6) & PROPS SAMPLE", fill=accent, font=font)
    new_ores = ["quartz", "bauxite", "titanium_ore", "uranium_ore", "seawater", "rare_earth"]
    for i, oid in enumerate(new_ores):
        paste_cell(Image.open(TILES / f"deposit_{oid}.png").convert("RGBA"), 24 + i * 110, y, 76, oid)
    for i, bid in enumerate(NEW_BIOME_PALETTES.keys()):
        paste_cell(Image.open(TILES / f"prop_{bid}_a.png").convert("RGBA"), 710 + i * 90, y, 72, bid[:9])

    # Row 3: 16 resource icons
    y = 330
    d.text((24, y - 20), "3. NEW RESOURCE ICONS (16 @ 64x64)", fill=accent, font=font)
    new_res = [
        "quartz", "bauxite", "titanium_ore", "uranium_ore", "seawater", "rare_earth",
        "optical_crystal", "aluminum_ingot", "aluminum_frame", "titanium_ingot",
        "titanium_armor", "uranium_powder", "nuclear_fuel", "uranium_ammo",
        "rare_oxide", "quantum_chip",
    ]
    for i, rid in enumerate(new_res):
        row = i // 8
        col = i % 8
        paste_cell(Image.open(ICONS_RES / f"{rid}.png").convert("RGBA"), 24 + col * 152, y + row * 102, 70, rid)

    # Row 4: 9 new buildings
    y = 560
    d.text((24, y - 20), "4. NEW BUILDINGS (9: K10, V15, M17..M21, R7, W10+turret)", fill=accent, font=font)
    new_blds = ["K10", "V15", "M17", "M18", "M19", "M20", "M21", "R7", "W10"]
    for i, bid in enumerate(new_blds):
        im = Image.open(SPR_BLD / f"{bid}_idle.png").convert("RGBA")
        if bid == "W10":
            tur = Image.open(SPR_BLD / "W10_turret.png").convert("RGBA")
            im.alpha_composite(tur, ((im.width - tur.width) // 2, (im.height - tur.height) // 2))
        paste_cell(im, 24 + i * 136, y, 112, bid)

    # Row 5: 4 naval units + enemy portal
    y = 735
    d.text((24, y - 20), "5. NAVAL UNITS (4) & ENEMY PORTAL (1)", fill=accent, font=font)
    new_units = ["ship_patrol", "ship_destroyer", "raider_boat", "dreadnought_ship", "enemy_portal"]
    for i, uid in enumerate(new_units):
        im = Image.open(SPR_UNIT / f"{uid}.png").convert("RGBA")
        paste_cell(im, 24 + i * 190, y, 136, uid)

    out_path = PREVIEW_DIR / "v7_additions_sheet.png"
    sheet.save(out_path)
    return out_path


# ---------------------------------------------------------------------------
# 7. Update assets/MANIFEST.json -> schema_version "4.0.0"
# ---------------------------------------------------------------------------
def update_manifest() -> dict[str, int]:
    mp = ASSETS / "MANIFEST.json"
    m = json.loads(mp.read_text(encoding="utf-8"))

    # Read authoritative data metadata (read-only)
    data_biomes = {b["id"]: b for b in json.loads((ROOT / "data" / "biomes.json").read_text(encoding="utf-8"))["biomes"]}
    data_res = {r["id"]: r for r in json.loads((ROOT / "data" / "resources.json").read_text(encoding="utf-8"))["resources"]}
    data_blds = {b["building_id"]: b for b in json.loads((ROOT / "data" / "buildings.json").read_text(encoding="utf-8"))["buildings"]}

    m["schema_version"] = "4.0.0"
    m["source_of_truth"] = "DESIGN.md v6.0 + data/biomes.json + data/resources.json + data/buildings.json + data/combat.json + data/robots.json (V7 Earth Planet)"

    # 1. Biomes (12 total)
    existing_biomes = {b["id"] for b in m["biomes"]}
    for idx, (bid, spec) in enumerate(NEW_BIOME_PALETTES.items(), start=7):
        if bid in existing_biomes:
            continue
        db = data_biomes[bid]
        def _hex(rgba: tuple[int, int, int, int]) -> str:
            return f"#{rgba[0]:02X}{rgba[1]:02X}{rgba[2]:02X}"
        m["biomes"].append({
            "id": bid,
            "index": idx,
            "name_vi": db["name_vi"],
            "name_en": db["name_en"],
            "milestone": db["milestone"],
            "size_px": [64, 64],
            "palette_hex": {
                "ground_a": _hex(spec["base"]),
                "ground_b": _hex(spec["alt"]),
                "accent": _hex(spec["accent"]),
            },
            "tiles": {
                "ground_a": f"assets/tiles/biome_{bid}_a.png",
                "ground_b": f"assets/tiles/biome_{bid}_b.png",
                "ground_c": f"assets/tiles/biome_{bid}_c.png",
                "ground_d": f"assets/tiles/biome_{bid}_d.png",
                "gravel_road": "assets/tiles/gravel_road.png",
                "gravel_road_atlas": "assets/tiles/gravel_road_atlas.png",
            },
        })

    # 2. Props & deposits
    props_set = set(m["world_tiles"]["props"])
    for bid in NEW_BIOME_PALETTES:
        for v in ("a", "b", "c"):
            rel = f"assets/tiles/prop_{bid}_{v}.png"
            if rel not in props_set:
                m["world_tiles"]["props"].append(rel)
                props_set.add(rel)

    new_ores = ["quartz", "bauxite", "titanium_ore", "uranium_ore", "seawater", "rare_earth"]
    dep_set = set(m["world_tiles"]["deposits"])
    for oid in new_ores:
        rel = f"assets/tiles/deposit_{oid}.png"
        if rel not in dep_set:
            m["world_tiles"]["deposits"].append(rel)
            dep_set.add(rel)

    # 3. Resources (70 total)
    new_res = [
        "quartz", "bauxite", "titanium_ore", "uranium_ore", "seawater", "rare_earth",
        "optical_crystal", "aluminum_ingot", "aluminum_frame", "titanium_ingot",
        "titanium_armor", "uranium_powder", "nuclear_fuel", "uranium_ammo",
        "rare_oxide", "quantum_chip",
    ]
    existing_res = {r["id"] for r in m["resources"]}
    for rid in new_res:
        if rid in existing_res:
            continue
        dr = data_res[rid]
        m["resources"].append({
            "id": rid,
            "code": dr["code"],
            "name_vi": dr["name_vi"],
            "name_en": dr["name_en"],
            "tier": dr["tier"],
            "state": dr["state"],
            "transport_layer": dr["transport_layer"],
            "color_hex": dr["color_hex"],
            "accent_hex": "#4E5B69",
            "silhouette": f"v7_{rid}",
            "pipe_pattern": "north_sea_wave" if dr["state"] == "liquid" else None,
            "belt_size_px": [32, 32],
            "icon_size_px": [64, 64],
            "belt_sprite_path": f"assets/icons/resources/{rid}_belt.png",
            "ui_icon_path": f"assets/icons/resources/{rid}.png",
            "deposit_path": f"assets/tiles/deposit_{rid}.png" if rid in new_ores else None,
        })

    # 4. Buildings (90 total)
    new_blds = ["K10", "V15", "M17", "M18", "M19", "M20", "M21", "R7", "W10"]
    existing_blds = {b["building_id"] for b in m["buildings"]}
    for bid in new_blds:
        if bid in existing_blds:
            continue
        db = data_blds[bid]
        sz_tiles = db["size"]
        canvas_px = sz_tiles * 64
        layers = {
            "idle": f"assets/sprites/buildings/{bid}_idle.png",
            "emissive": f"assets/sprites/buildings/{bid}_emissive.png",
            "warning": "assets/sprites/buildings/warning_overlay.png",
        }
        entry = {
            "building_id": bid,
            "gdd_code": db["gdd_code"],
            "group": db["group"],
            "tier": db["tier"],
            "milestone": db["milestone"],
            "layer": db["layer"],
            "size_tiles": sz_tiles,
            "canvas_px": canvas_px,
            "size_px": [canvas_px, canvas_px],
            "pivot_px": [canvas_px // 2, canvas_px // 2],
            "icon_size_px": [64, 64],
            "ui_icon_path": f"assets/icons/buildings/{bid}.png",
            "layers": layers,
        }
        if bid == "W10":
            entry["turret_size_px"] = [112, 112]
            layers["turret"] = "assets/sprites/buildings/W10_turret.png"
        m["buildings"].append(entry)

    # 5. Units / structures (22 total)
    new_unit_specs = [
        ("ship_patrol", "ally", "M2", 1, 96, True, "R7", "sleek_nordic_patrol_boat_bow_gun"),
        ("ship_destroyer", "ally", "M2", 1, 128, True, "R7", "allied_destroyer_twin_turrets_copper_stack"),
        ("raider_boat", "enemy", "M2", 1, 80, True, None, "enemy_raider_angular_crimson_wedge"),
        ("dreadnought_ship", "enemy", "M3", 1, 144, True, None, "boss_enemy_dreadnought_triple_bow_cannon"),
        ("enemy_portal", "enemy", "M2", 1, 160, False, None, "ominous_crimson_copper_crystalline_rift"),
    ]
    existing_units = {u["unit_id"] for u in m["units"]}
    for uid, faction, ms, layer, sz, has_wpn, src_b, sil in new_unit_specs:
        if uid in existing_units:
            continue
        u = {
            "unit_id": uid,
            "faction": faction,
            "milestone": ms,
            "layer": layer,
            "size_px": [sz, sz],
            "has_weapon": has_wpn,
            "sprite_path": f"assets/sprites/units/{uid}.png",
            "silhouette": sil,
            "emissive_path": f"assets/sprites/units/{uid}_emissive.png",
            "logical_size_px": [sz // 2, sz // 2],
            "layers": {
                "idle": f"assets/sprites/units/{uid}.png",
                "emissive": f"assets/sprites/units/{uid}_emissive.png",
            },
        }
        if src_b is not None:
            u["source_building"] = src_b
        m["units"].append(u)

    # Update summary (preserve audio 58/58 untouched)
    m["summary"]["biome_count"] = len(m["biomes"])
    m["summary"]["resource_count"] = len(m["resources"])
    m["summary"]["building_count"] = len(m["buildings"])
    m["summary"]["unit_count"] = len(m["units"])
    m["summary"]["prop_count"] = len(m["world_tiles"]["props"])
    m["summary"]["deposit_count"] = len(m["world_tiles"]["deposits"])

    mp.write_text(json.dumps(m, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    return m["summary"]


def main() -> None:
    created = 0
    # 1. Soften plains_forest
    softened = soften_plains_forest()
    print("Softened plains_forest:", softened)

    # 2. 6 new biomes (tiles + props)
    max_edge = 0.0
    for bid in NEW_BIOME_PALETTES:
        for i, v in enumerate(("a", "b", "c", "d")):
            tile = make_seamless_biome_tile(bid, i)
            es = tile_edge_score(tile)
            max_edge = max(max_edge, es)
            tile.save(TILES / f"biome_{bid}_{v}.png")
            created += 1
        for i, v in enumerate(("a", "b", "c")):
            prop = make_biome_prop(bid, i)
            prop.save(TILES / f"prop_{bid}_{v}.png")
            created += 1
    print(f"Biomes generated: 6 biomes (24 tiles + 18 props), max seamless edge={max_edge:.2f}")

    # 3. 6 new deposits
    new_ores = ["quartz", "bauxite", "titanium_ore", "uranium_ore", "seawater", "rare_earth"]
    for oid in new_ores:
        make_deposit(oid).save(TILES / f"deposit_{oid}.png")
        created += 1

    # 4. 16 new resource icons + belt icons
    new_res = [
        "quartz", "bauxite", "titanium_ore", "uranium_ore", "seawater", "rare_earth",
        "optical_crystal", "aluminum_ingot", "aluminum_frame", "titanium_ingot",
        "titanium_armor", "uranium_powder", "nuclear_fuel", "uranium_ammo",
        "rare_oxide", "quantum_chip",
    ]
    for rid in new_res:
        icon = make_resource_icon(rid)
        icon.save(ICONS_RES / f"{rid}.png")
        belt = icon.resize((32, 32), Image.NEAREST)
        enforce_binary_alpha(belt).save(ICONS_RES / f"{rid}_belt.png")
        created += 2

    # 5. 9 new buildings
    for bid in ("K10", "V15", "M17", "M18", "M19", "M20", "M21", "R7", "W10"):
        idle, em, turret = make_building(bid)
        idle.save(SPR_BLD / f"{bid}_idle.png")
        em.save(SPR_BLD / f"{bid}_emissive.png")
        created += 2
        if turret is not None:
            turret.save(SPR_BLD / f"{bid}_turret.png")
            created += 1
        make_building_icon(idle, turret).save(ICONS_BLD / f"{bid}.png")
        created += 1

    # 6. 4 naval units + enemy portal
    for uid in ("ship_patrol", "ship_destroyer", "raider_boat", "dreadnought_ship", "enemy_portal"):
        idle, em = make_unit(uid)
        idle.save(SPR_UNIT / f"{uid}.png")
        em.save(SPR_UNIT / f"{uid}_emissive.png")
        created += 2

    # 7. Update MANIFEST.json
    summary = update_manifest()
    print("MANIFEST updated to 4.0.0:", summary)

    # 8. Contact sheet
    sheet_path = build_contact_sheet()
    print(f"Contact sheet: {sheet_path}")
    print(f"Total new/generated PNGs: {created}")


if __name__ == "__main__":
    main()
