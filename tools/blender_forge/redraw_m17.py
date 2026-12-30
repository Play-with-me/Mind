"""Redraw M17 (Coastal Desalination & Evaporation Plant) in strict Nordic Slate & Copper pixel art.

Outputs:
  - assets/sprites/buildings/M17_idle.png      (192x192 RGBA8, binary alpha)
  - assets/sprites/buildings/M17_emissive.png  (192x192 RGBA8, binary alpha, <= 5% coverage)
  - assets/icons/buildings/M17.png             (64x64 RGBA8, NEAREST downscale, binary alpha)

Style invariants:
  - 0% Bayer dithering, crisp flat pixel clusters
  - 1px #1A2129 outline (NEVER #000000) + NW 315° chamfer highlight
  - Binary alpha (a in {0, 255}) -> 0 ALPHA_FRINGE
  - 0 Serpulo-near colors (#FFD37F, #BF92F9, #00FFFF)
"""

from __future__ import annotations

import math
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUT_IDLE = ROOT / "assets" / "sprites" / "buildings" / "M17_idle.png"
OUT_EM = ROOT / "assets" / "sprites" / "buildings" / "M17_emissive.png"
OUT_ICON = ROOT / "assets" / "icons" / "buildings" / "M17.png"

# --- Nordic Slate & Copper Palette (strict, 0 pure black, 0 Serpulo) ---
OUTLINE = (26, 33, 41, 255)       # #1A2129
SHADOW = (21, 29, 36, 255)        # #151D24

S1 = (39, 48, 58, 255)            # #27303A dark slate
S2 = (78, 91, 105, 255)           # #4E5B69 mid slate
S3 = (130, 145, 158, 255)         # #82919E light slate
S4 = (200, 212, 220, 255)         # #C8D4DC bright steel / salt
S5 = (226, 236, 242, 255)         # #E2ECF2 NW rim bevel / salt peak
SALT_MID = (176, 192, 204, 255)   # #B0C0CC shaded salt crystal

# Copper (Brushed Copper)
C_DARK = (138, 76, 52, 255)       # #8A4C34
C_MID = (200, 118, 84, 255)       # #C87654
C_HI = (232, 160, 128, 255)       # #E8A080

# Patina (Aged Patina)
P_DARK = (45, 89, 84, 255)        # #2D5954
P_MID = (78, 142, 135, 255)       # #4E8E87
P_HI = (131, 194, 186, 255)       # #83C2BA

# North Sea Blue (Water)
W_DEEP = (34, 72, 94, 255)        # #22485E deep basin edge
W_DARK = (43, 91, 117, 255)       # #2B5B75
W_MID = (74, 140, 173, 255)       # #4A8CAD
W_HI = (134, 195, 222, 255)       # #86C3DE
W_FOAM = (182, 220, 235, 255)     # #B6DCEB crisp ripple highlight

# Subtle amber indicator
A_MID = (235, 156, 73, 255)       # #EB9C49

TRANSP = (0, 0, 0, 0)


def oct_points(cx: int, cy: int, half: int, ch: int) -> list[tuple[int, int]]:
    return [
        (cx - half + ch, cy - half),
        (cx + half - ch, cy - half),
        (cx + half, cy - half + ch),
        (cx + half, cy + half - ch),
        (cx + half - ch, cy + half),
        (cx - half + ch, cy + half),
        (cx - half, cy + half - ch),
        (cx - half, cy - half + ch),
    ]


def draw_bevel_rect(
    d: ImageDraw.ImageDraw,
    box: tuple[int, int, int, int],
    fill: tuple[int, int, int, int],
    hi: tuple[int, int, int, int] = S4,
    lo: tuple[int, int, int, int] = S1,
    outline: tuple[int, int, int, int] | None = OUTLINE,
) -> None:
    x0, y0, x1, y1 = box
    d.rectangle([x0, y0, x1, y1], fill=fill)
    if outline is not None:
        d.rectangle([x0, y0, x1, y1], outline=outline)
        ix0, iy0, ix1, iy1 = x0 + 1, y0 + 1, x1 - 1, y1 - 1
    else:
        ix0, iy0, ix1, iy1 = x0, y0, x1, y1
    d.line([(ix0, iy0), (ix1 - 1, iy0)], fill=hi)
    d.line([(ix0, iy0), (ix0, iy1 - 1)], fill=hi)
    d.line([(ix0 + 1, iy1), (ix1, iy1)], fill=lo)
    d.line([(ix1, iy0 + 1), (ix1, iy1)], fill=lo)


def draw_rivet(d: ImageDraw.ImageDraw, x: int, y: int) -> None:
    d.point((x, y), fill=S1)
    d.point((x + 1, y), fill=S1)
    d.point((x, y + 1), fill=S1)
    d.point((x + 1, y + 1), fill=S3)


def draw_copper_pipe_h(
    d: ImageDraw.ImageDraw, x0: int, x1: int, yc: int, half_h: int = 3
) -> None:
    """Horizontal brushed-copper pipe with 1px outline, shadow, and NW highlight."""
    if x0 > x1:
        x0, x1 = x1, x0
    # Drop shadow underneath
    d.rectangle([x0, yc + half_h + 1, x1, yc + half_h + 2], fill=SHADOW)
    d.rectangle([x0, yc - half_h, x1, yc + half_h], fill=C_MID)
    d.line([(x0, yc - half_h), (x1, yc - half_h)], fill=OUTLINE)
    d.line([(x0, yc + half_h), (x1, yc + half_h)], fill=OUTLINE)
    if half_h >= 2:
        d.line([(x0, yc - half_h + 1), (x1, yc - half_h + 1)], fill=C_HI)
        d.line([(x0, yc + half_h - 1), (x1, yc + half_h - 1)], fill=C_DARK)


def draw_copper_pipe_v(
    d: ImageDraw.ImageDraw, xc: int, y0: int, y1: int, half_w: int = 3
) -> None:
    """Vertical brushed-copper pipe with 1px outline, shadow, and NW highlight."""
    if y0 > y1:
        y0, y1 = y1, y0
    # Drop shadow right side
    d.rectangle([xc + half_w + 1, y0, xc + half_w + 2, y1], fill=SHADOW)
    d.rectangle([xc - half_w, y0, xc + half_w, y1], fill=C_MID)
    d.line([(xc - half_w, y0), (xc - half_w, y1)], fill=OUTLINE)
    d.line([(xc + half_w, y0), (xc + half_w, y1)], fill=OUTLINE)
    if half_w >= 2:
        d.line([(xc - half_w + 1, y0), (xc - half_w + 1, y1)], fill=C_HI)
        d.line([(xc + half_w - 1, y0), (xc + half_w - 1, y1)], fill=C_DARK)


def draw_flange_h(d: ImageDraw.ImageDraw, xc: int, yc: int, half_h: int = 5) -> None:
    """Copper/slate bolted pipe flange on a horizontal pipe."""
    d.rectangle([xc - 2, yc - half_h, xc + 2, yc + half_h], fill=S3, outline=OUTLINE)
    d.line([(xc - 1, yc - half_h + 1), (xc - 1, yc + half_h - 1)], fill=S5)
    d.line([(xc + 1, yc - half_h + 1), (xc + 1, yc + half_h - 1)], fill=S1)
    d.point((xc, yc - half_h + 2), fill=OUTLINE)
    d.point((xc, yc + half_h - 2), fill=OUTLINE)


def draw_flange_v(d: ImageDraw.ImageDraw, xc: int, yc: int, half_w: int = 5) -> None:
    """Copper/slate bolted pipe flange on a vertical pipe."""
    d.rectangle([xc - half_w, yc - 2, xc + half_w, yc + 2], fill=S3, outline=OUTLINE)
    d.line([(xc - half_w + 1, yc - 1), (xc + half_w - 1, yc - 1)], fill=S5)
    d.line([(xc - half_w + 1, yc + 1), (xc + half_w - 1, yc + 1)], fill=S1)
    d.point((xc - half_w + 2, yc), fill=OUTLINE)
    d.point((xc + half_w - 2, yc), fill=OUTLINE)


def draw_copper_elbow(d: ImageDraw.ImageDraw, xc: int, yc: int, r: int = 4) -> None:
    d.rectangle([xc - r, yc - r, xc + r, yc + r], fill=C_MID, outline=OUTLINE)
    d.line([(xc - r + 1, yc - r + 1), (xc + r - 1, yc - r + 1)], fill=C_HI)
    d.line([(xc - r + 1, yc - r + 1), (xc - r + 1, yc + r - 1)], fill=C_HI)
    d.line([(xc - r + 2, yc + r - 1), (xc + r - 1, yc + r - 1)], fill=C_DARK)
    d.line([(xc + r - 1, yc - r + 2), (xc + r - 1, yc + r - 1)], fill=C_DARK)
    d.point((xc, yc), fill=C_HI)


def draw_port_stub(
    d: ImageDraw.ImageDraw,
    cx: int,
    cy: int,
    dx: int,
    dy: int,
    half_len: int,
    half_wid: int,
    band_col: tuple[int, int, int, int],
    band_hi: tuple[int, int, int, int],
    copper_collar: bool = False,
) -> None:
    if dx != 0:
        box = (cx - half_len, cy - half_wid, cx + half_len, cy + half_wid)
        draw_bevel_rect(d, box, S2, S4, S1, OUTLINE)
        bx0 = cx - 4 if dx < 0 else cx + 0
        bx1 = bx0 + 4
        d.rectangle([bx0, cy - half_wid + 1, bx1, cy + half_wid - 1], fill=band_col)
        d.line([(bx0, cy - half_wid + 2), (bx1, cy - half_wid + 2)], fill=band_hi)
        if copper_collar:
            cx_edge = cx + half_len - 2 if dx < 0 else cx - half_len + 1
            d.rectangle([cx_edge, cy - half_wid + 2, cx_edge + 2, cy + half_wid - 2], fill=C_MID, outline=OUTLINE)
    else:
        box = (cx - half_wid, cy - half_len, cx + half_wid, cy + half_len)
        draw_bevel_rect(d, box, S2, S4, S1, OUTLINE)
        by0 = cy - 4 if dy < 0 else cy + 0
        by1 = by0 + 4
        d.rectangle([cx - half_wid + 1, by0, cx + half_wid - 1, by1], fill=band_col)
        d.line([(cx - half_wid + 2, by0), (cx - half_wid + 2, by1)], fill=band_hi)


def draw_settling_basin(
    d: ImageDraw.ImageDraw,
    de: ImageDraw.ImageDraw,
    box: tuple[int, int, int, int],
    clean: bool = False,
    with_catwalk: bool = False,
) -> None:
    """Crisp top-down industrial water basin with thick slate wall, inner depth shadow, and ripples."""
    x0, y0, x1, y1 = box
    # Outer raised rim
    draw_bevel_rect(d, box, S3, S5, S1, OUTLINE)
    # Recessed inner trough rim
    t = 5
    ix0, iy0, ix1, iy1 = x0 + t, y0 + t, x1 - t, y1 - t
    d.rectangle([ix0 - 1, iy0 - 1, ix1 + 1, iy1 + 1], fill=OUTLINE)

    # Water base fill (slightly darker deep seawater on intake basin, brighter on RO clean basin)
    if clean:
        base_col, band_col, rip_col, glint_col = W_MID, W_HI, W_FOAM, S5
    else:
        base_col, band_col, rip_col, glint_col = W_DARK, W_MID, W_HI, W_FOAM

    d.rectangle([ix0, iy0, ix1, iy1], fill=base_col)

    # Inner wall cast shadow (top & left, 3px deep)
    d.rectangle([ix0, iy0, ix1, iy0 + 3], fill=W_DEEP)
    d.rectangle([ix0, iy0, ix0 + 3, iy1], fill=W_DEEP)
    # Shallow shelf band on south/east side
    d.rectangle([ix0 + 4, iy1 - 4, ix1, iy1], fill=band_col)
    d.rectangle([ix1 - 4, iy0 + 4, ix1, iy1], fill=band_col)

    # Flat stepped water band for subtle depth (0% Bayer)
    mid_y = (iy0 + iy1) // 2
    d.rectangle([ix0 + 5, mid_y - 4, ix1 - 5, mid_y + 7], fill=band_col)

    # Clean horizontal pixel ripples (hand-placed asymmetric clusters)
    ripples = [
        (ix0 + 8, iy0 + 9, 14),
        (ix0 + 28, iy0 + 13, 18),
        (ix0 + 14, iy0 + 20, 20),
        (ix0 + 38, iy0 + 24, 12),
    ]
    for rx, ry, rw in ripples:
        if iy0 + 5 <= ry <= iy1 - 5 and rx + rw <= ix1 - 3:
            d.line([(rx, ry), (rx + rw, ry)], fill=rip_col)
            if rw >= 16:
                d.line([(rx + 3, ry - 1), (rx + 9, ry - 1)], fill=glint_col)

    if with_catwalk:
        # Slotted industrial slate catwalk spanning across basin vertically
        cw0 = (ix0 + ix1) // 2 - 5
        cw1 = cw0 + 10
        # Shadow cast SE onto water
        d.rectangle([cw1 + 1, iy0, cw1 + 4, iy1], fill=W_DEEP)
        draw_bevel_rect(d, (cw0, y0 + 2, cw1, y1 - 2), S2, S4, S1, OUTLINE)
        # Grating slots
        for sy in range(iy0 + 3, iy1 - 2, 5):
            d.line([(cw0 + 2, sy), (cw1 - 2, sy)], fill=S1)
            d.line([(cw0 + 2, sy + 1), (cw1 - 2, sy + 1)], fill=S3)
        # Corner safety posts (copper)
        for py in (iy0 + 2, iy1 - 3):
            d.point((cw0 + 1, py), fill=C_HI)
            d.point((cw1 - 1, py), fill=C_HI)
        # Subtle emissive water shimmer strips (left & right of catwalk)
        de.line([(ix0 + 10, mid_y + 12), (ix0 + 18, mid_y + 12)], fill=W_HI)
        de.line([(cw1 + 8, iy0 + 14), (cw1 + 17, iy0 + 14)], fill=W_HI)
    else:
        # Diagonal intake baffle fin on settling basin
        bx = ix0 + 20
        d.rectangle([bx, iy0, bx + 4, iy1 - 9], fill=S2, outline=OUTLINE)
        d.line([(bx + 1, iy0 + 1), (bx + 1, iy1 - 10)], fill=S4)
        # Subtle emissive shimmer strip
        de.line([(ix0 + 30, iy0 + 16), (ix0 + 39, iy0 + 16)], fill=W_HI)

    # Corner rivets on basin frame
    draw_rivet(d, x0 + 2, y0 + 2)
    draw_rivet(d, x1 - 3, y0 + 2)
    draw_rivet(d, x0 + 2, y1 - 3)
    draw_rivet(d, x1 - 3, y1 - 3)


def draw_salt_tray(d: ImageDraw.ImageDraw, box: tuple[int, int, int, int]) -> None:
    """Crystalline salt-drying evaporation tray with riveted frame & crisp crystal mounds."""
    x0, y0, x1, y1 = box
    # Riveted steel outer frame
    draw_bevel_rect(d, box, S2, S4, S1, OUTLINE)
    ix0, iy0, ix1, iy1 = x0 + 5, y0 + 5, x1 - 5, y1 - 5
    d.rectangle([ix0 - 1, iy0 - 1, ix1 + 1, iy1 + 1], fill=OUTLINE)
    # Brine evaporation bed (muted patina-slate shallow floor)
    d.rectangle([ix0, iy0, ix1, iy1], fill=P_DARK)
    d.rectangle([ix0 + 2, iy0 + 2, ix1 - 2, iy1 - 2], fill=P_MID)
    # Inner wall shadow
    d.line([(ix0, iy0), (ix1, iy0)], fill=OUTLINE)
    d.line([(ix0, iy0 + 1), (ix1, iy0 + 1)], fill=P_DARK)
    d.line([(ix0, iy0), (ix0, iy1)], fill=OUTLINE)
    d.line([(ix0 + 1, iy0), (ix0 + 1, iy1)], fill=P_DARK)

    # Divider bar halfway down tray (evaporation stage 1 -> stage 2)
    div_y = (iy0 + iy1) // 2 - 2
    d.rectangle([ix0, div_y, ix1, div_y + 3], fill=S2, outline=OUTLINE)
    d.line([(ix0 + 1, div_y + 1), (ix1 - 1, div_y + 1)], fill=S4)

    # Upper bed: wet slushy salt crust clusters (inner box width is ~28px)
    crust_upper = [
        (ix0 + 2, iy0 + 4, ix0 + 13, iy0 + 11),
        (ix0 + 15, iy0 + 3, ix1 - 2, iy0 + 12),
        (ix0 + 4, iy0 + 13, ix0 + 16, div_y - 2),
        (ix0 + 18, iy0 + 14, ix1 - 3, div_y - 3),
    ]
    for cx0, cy0, cx1, cy1 in crust_upper:
        if cx1 - cx0 >= 3 and cy1 - cy0 >= 3:
            d.rectangle([cx0, cy0, cx1, cy1], fill=SALT_MID)
            d.rectangle([cx0 + 1, cy0 + 1, cx1 - 2, cy1 - 2], fill=S4)
            d.line([(cx0 + 1, cy0 + 1), (cx1 - 3, cy0 + 1)], fill=S5)

    # Lower bed: dry harvested white crystalline salt mounds
    mounds = [
        (ix0 + 9, div_y + 12, 6),
        (ix0 + 21, div_y + 10, 7),
        (ix0 + 15, div_y + 20, 8),
        (ix0 + 25, div_y + 22, 5),
    ]
    for mx, my, mr in mounds:
        # Crisp octagonal salt pyramid base
        pts = oct_points(mx, my, mr, 2)
        d.polygon(pts, fill=SALT_MID, outline=S3)
        # Mid crystalline facet
        pts_m = oct_points(mx - 1, my - 1, max(2, mr - 2), 1)
        d.polygon(pts_m, fill=S4)
        # Bright NW crystal peak
        d.rectangle([mx - 2, my - 3, mx, my - 1], fill=S5)
        d.point((mx + 2, my + 2), fill=S3)

    # Frame rivets along perimeter
    for rx in range(x0 + 3, x1 - 2, 10):
        d.point((rx, y0 + 2), fill=S1)
        d.point((rx, y1 - 2), fill=S1)
    for ry in range(y0 + 10, y1 - 6, 12):
        d.point((x0 + 2, ry), fill=S1)
        d.point((x1 - 2, ry), fill=S1)


def draw_ro_pump_deck(
    d: ImageDraw.ImageDraw,
    de: ImageDraw.ImageDraw,
    box: tuple[int, int, int, int],
) -> None:
    """Lower-right reverse-osmosis membrane cylinder deck + status LEDs."""
    x0, y0, x1, y1 = box
    draw_bevel_rect(d, box, S2, S4, S1, OUTLINE)
    # Two horizontal RO membrane pressure vessels
    for vy in (y0 + 11, y0 + 26):
        vx0, vx1 = x0 + 5, x1 - 5
        d.rectangle([vx0, vy - 5, vx1, vy + 5], fill=P_MID, outline=OUTLINE)
        d.line([(vx0 + 1, vy - 4), (vx1 - 1, vy - 4)], fill=P_HI)
        d.line([(vx0 + 1, vy + 4), (vx1 - 1, vy + 4)], fill=P_DARK)
        # Copper end-cap collars
        for ex in (vx0 + 1, vx1 - 4):
            d.rectangle([ex, vy - 5, ex + 3, vy + 5], fill=C_MID, outline=OUTLINE)
            d.line([(ex + 1, vy - 4), (ex + 1, vy - 2)], fill=C_HI)
        # Center steel mounting strap
        mx = (vx0 + vx1) // 2
        d.rectangle([mx - 2, vy - 6, mx + 2, vy + 6], fill=S3, outline=OUTLINE)
        d.line([(mx - 1, vy - 5), (mx - 1, vy + 5)], fill=S5)

    # Small recessed control panel strip at bottom with 3 tiny status LEDs
    py0, py1 = y1 - 8, y1 - 3
    d.rectangle([x0 + 6, py0, x1 - 6, py1], fill=S1, outline=OUTLINE)
    leds = [(x0 + 10, P_HI), (x0 + 16, P_HI), (x0 + 22, A_MID)]
    for lx, lcol in leds:
        d.rectangle([lx, py0 + 2, lx + 2, py0 + 3], fill=lcol)
        de.rectangle([lx, py0 + 2, lx + 2, py0 + 3], fill=lcol)


def build_m17() -> tuple[Image.Image, Image.Image, Image.Image]:
    sz = 192
    cx, cy = sz // 2, sz // 2
    img = Image.new("RGBA", (sz, sz), TRANSP)
    em = Image.new("RGBA", (sz, sz), TRANSP)
    d = ImageDraw.Draw(img)
    de = ImageDraw.Draw(em)

    # 1. Outer chamfered Nordic Slate steel base (matches M18..M20 3x3 silhouette)
    pts_outer = oct_points(cx, cy, 80, 18)
    d.polygon(pts_outer, fill=S2, outline=OUTLINE)
    # 1px NW chamfer highlight on outer base
    d.line([(cx - 62, cy - 79), (cx + 62, cy - 79)], fill=S3)
    d.line([(cx - 79, cy - 62), (cx - 79, cy + 62)], fill=S3)
    d.line([(cx - 78, cy - 63), (cx - 63, cy - 78)], fill=S4)
    # Inner deck recessed plate
    draw_bevel_rect(d, (26, 26, 166, 166), S2, S4, S1, OUTLINE)

    # Subtle flat deck panel seam lines (gives industrial floor structure, 0% Bayer)
    d.line([(27, 86), (165, 86)], fill=S1)
    d.line([(27, 87), (165, 87)], fill=S3)
    d.line([(114, 27), (114, 165)], fill=S1)
    d.line([(115, 27), (115, 165)], fill=S3)

    # 2. Directional port stubs (West seawater intake, East fresh water output, N/S aux)
    draw_port_stub(d, 20, cy, -1, 0, 12, 22, W_DARK, W_MID, copper_collar=True)
    draw_port_stub(d, 172, cy, 1, 0, 12, 22, W_MID, W_HI, copper_collar=True)
    draw_port_stub(d, cx, 20, 0, -1, 12, 18, P_MID, P_HI)
    draw_port_stub(d, cx, 172, 0, 1, 12, 18, P_DARK, P_MID)

    # 3. Left half: TWO vertically stacked rectangular water basins (NO robot-face symmetry!)
    draw_settling_basin(d, de, (34, 34, 102, 80), clean=False, with_catwalk=False)
    draw_settling_basin(d, de, (34, 96, 102, 156), clean=True, with_catwalk=True)

    # 4. Right half: Crystalline Salt-Drying Tray (top) & RO Pump/Control Deck (bottom)
    draw_salt_tray(d, (122, 34, 160, 104))
    draw_ro_pump_deck(d, de, (120, 114, 160, 158))

    # 5. Brushed Copper Piping Manifold connecting intake -> basins -> salt tray -> RO pumps -> output
    # Main vertical copper header running between left basins and right units
    draw_copper_pipe_v(d, 111, 48, 146, half_w=3)
    # West intake feeder branch right through the gap (y=88) splitting to Basin A & Basin B
    draw_copper_pipe_h(d, 24, 56, 88, half_h=3)
    draw_copper_pipe_v(d, 56, 80, 96, half_w=3)
    draw_copper_elbow(d, 56, 88, r=4)
    # Basin A (upper-left) overflow into main copper header
    draw_copper_pipe_h(d, 102, 111, 56, half_h=3)
    # Basin B (lower-left) output into main copper header
    draw_copper_pipe_h(d, 102, 111, 126, half_h=3)
    # Brine feed branch to salt-drying tray (upper-right)
    draw_copper_pipe_h(d, 111, 122, 68, half_h=3)
    # Pressurized feed branch into RO membrane deck (lower-right)
    draw_copper_pipe_h(d, 111, 120, 140, half_h=3)
    # Fresh-water outflow pipe to East port stub
    draw_copper_pipe_h(d, 160, 168, 125, half_h=3)
    # North port clean aux vent/brine return into top of main copper header (along top edge, never crossing basin)
    draw_copper_pipe_h(d, cx, 111, 29, half_h=3)
    draw_copper_pipe_v(d, 111, 29, 48, half_w=3)
    draw_copper_elbow(d, 111, 29, r=4)
    # Corner elbows & bolted flanges
    draw_copper_elbow(d, 111, 56, r=4)
    draw_copper_elbow(d, 111, 68, r=4)
    draw_copper_elbow(d, 111, 126, r=4)
    draw_copper_elbow(d, 111, 140, r=4)
    draw_flange_v(d, 111, 90, half_w=5)
    draw_flange_h(d, 116, 68, half_h=5)

    # Small brass valve wheel on central header (y=106)
    vx, vy = 111, 106
    d.ellipse([vx - 5, vy - 5, vx + 5, vy + 5], fill=C_DARK, outline=OUTLINE)
    d.ellipse([vx - 3, vy - 3, vx + 3, vy + 3], fill=C_MID)
    d.line([(vx - 3, vy), (vx + 3, vy)], fill=C_HI)
    d.line([(vx, vy - 3), (vx, vy + 3)], fill=C_HI)
    d.point((vx, vy), fill=S5)

    # Outer deck corner rivets
    for rx, ry in [(30, 30), (160, 30), (30, 160), (160, 160)]:
        draw_rivet(d, rx, ry)

    # Enforce strict binary alpha on both images
    def binarize(im: Image.Image) -> Image.Image:
        px = im.load()
        for y in range(im.height):
            for x in range(im.width):
                r, g, b, a = px[x, y]
                if a < 128:
                    px[x, y] = (0, 0, 0, 0)
                else:
                    if r == 0 and g == 0 and b == 0:
                        r, g, b = 26, 33, 41
                    px[x, y] = (r, g, b, 255)
        return im

    img = binarize(img)
    em = binarize(em)

    # Downscaled crisp NEAREST UI icon (64x64)
    icon = binarize(img.resize((64, 64), Image.Resampling.NEAREST))
    return img, em, icon


def audit(name: str, im: Image.Image, is_emissive: bool = False) -> None:
    forbidden = [(255, 211, 127), (191, 146, 249), (0, 255, 255)]
    data = list(im.getdata())
    fringe = sum(1 for _, _, _, a in data if 0 < a < 255)
    black = sum(1 for r, g, b, a in data if a > 0 and r == 0 and g == 0 and b == 0)
    serp = 0
    for r, g, b, a in data:
        if a == 0:
            continue
        for fr, fg, fb in forbidden:
            if math.sqrt((r - fr) ** 2 + (g - fg) ** 2 + (b - fb) ** 2) < 18.0:
                serp += 1
                break
    opaque = sum(1 for _, _, _, a in data if a > 0)
    ratio = opaque / len(data)
    extra = f", em_ratio={ratio*100:.2f}%" if is_emissive else f", opaque={opaque}/{len(data)} ({ratio*100:.1f}%)"
    print(f"{name}: size={im.size}, fringe={fringe}, pure_black={black}, serpulo_near={serp}{extra}")


def main() -> None:
    idle, em, icon = build_m17()
    idle.save(OUT_IDLE)
    em.save(OUT_EM)
    icon.save(OUT_ICON)
    audit("M17_idle.png", idle)
    audit("M17_emissive.png", em, is_emissive=True)
    audit("M17.png (icon)", icon)


if __name__ == "__main__":
    main()
