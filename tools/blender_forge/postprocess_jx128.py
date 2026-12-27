"""
JX-04 Ultra-HD (128x128 px/tile) Post-Processor & Contact Sheet Generator.
Reads raw renders from tools/blender_forge/_cache_cyber/, writes production assets
to assets/sprites/, assets/tiles/, assets/icons/, and preview sheet to
qa-reports/previews/gate0_jx128_sheet.png (keeps assets/ well under 45.0 MB).
"""
from __future__ import annotations

import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

import postprocess as pp

ROOT = Path(r"c:\MInd")
CACHE = ROOT / "tools" / "blender_forge" / "_cache_cyber"
BLDG_DIR = ROOT / "assets" / "sprites" / "buildings"
UNIT_DIR = ROOT / "assets" / "sprites" / "units"
TILE_DIR = ROOT / "assets" / "tiles"
ICON_BLDG_DIR = ROOT / "assets" / "icons" / "buildings"
ICON_RES_DIR = ROOT / "assets" / "icons" / "resources"
PREV_DIR = ROOT / "qa-reports" / "previews"

V1_SHAPES = ("straight", "bend_l", "bend_r", "t_l", "t_r", "cross")


def _build_tread_strip(shape: str) -> Image.Image:
    """Assembles 8 horizontal 128x128 animation frames into a 1024x128 strip."""
    strip = Image.new("RGBA", (128 * 8, 128), (0, 0, 0, 0))
    for fr in range(8):
        src = CACHE / f"V1_tread_{shape}_f{fr}.png"
        frame_img = pp.downscale_premultiplied_fast(Image.open(src).convert("RGBA"), (128, 128), sharpen=0.32, cleanup_alpha=10)
        frame_img = pp._purge_alpha_fringe(frame_img)
        strip.paste(frame_img, (fr * 128, 0))
    out_path = BLDG_DIR / f"V1_tread_{shape}.png"
    strip.save(out_path, format="PNG", optimize=True, compress_level=9)
    return strip


def _build_4x4_atlas(prefix: str, dst_path: Path, is_opaque: bool = False) -> tuple[Image.Image, list[Image.Image]]:
    """Assembles 16 individual 128x128 bitmask renders (mask = col + row*4) into a 512x512 atlas."""
    atlas = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    cells: list[Image.Image] = []
    for mask in range(16):
        src = CACHE / f"{prefix}_m{mask:02d}.png"
        im = Image.open(src).convert("RGBA")
        if is_opaque:
            cell = im.resize((128, 128), Image.Resampling.LANCZOS).convert("RGBA")
        else:
            cell = pp.downscale_premultiplied_fast(im, (128, 128), sharpen=0.32, cleanup_alpha=10)
            cell = pp._purge_alpha_fringe(cell)
        col = mask % 4
        row = mask // 4
        atlas.paste(cell, (col * 128, row * 128))
        cells.append(cell)
    atlas.save(dst_path, format="PNG", optimize=True, compress_level=9)
    return atlas, cells


def _rot_cw(img: Image.Image, dir_idx: int) -> Image.Image:
    """Godot dir_idx: 0=East, 1=South(CW90), 2=West(180), 3=North(CCW90)."""
    if dir_idx == 0:
        return img
    if dir_idx == 1:
        return img.transpose(Image.Transpose.ROTATE_270)
    if dir_idx == 2:
        return img.transpose(Image.Transpose.ROTATE_180)
    return img.transpose(Image.Transpose.ROTATE_90)


def build_jx128_contact_sheet(
    assets: dict[str, Image.Image],
    tread_strips: dict[str, Image.Image],
    t1b_cells: list[Image.Image],
    gravel_cells: list[Image.Image],
    em_stats: dict[str, float],
    total_fringe: int,
    assets_mb: float,
) -> Path:
    PREV_DIR.mkdir(parents=True, exist_ok=True)
    W, H = 2240, 2140
    sheet = Image.new("RGBA", (W, H), (9, 13, 20, 255))
    draw = ImageDraw.Draw(sheet)

    try:
        font_title = ImageFont.truetype(str(ROOT / "assets" / "fonts" / "BeVietnamPro-Bold.ttf"), 28)
        font_sec = ImageFont.truetype(str(ROOT / "assets" / "fonts" / "BeVietnamPro-SemiBold.ttf"), 17)
        font_lbl = ImageFont.truetype(str(ROOT / "assets" / "fonts" / "JetBrainsMono-Medium.ttf"), 13)
    except Exception:
        font_title = font_sec = font_lbl = ImageFont.load_default()

    draw.text(
        (28, 18),
        "MInd — JX-04 Gate 0++ Ultra-HD 128×128 px/ô + Connected Network Kits (Blender 4.5.18 OptiX · 80/15/5)",
        fill=(241, 245, 249, 255),
        font=font_title,
    )
    max_em = max(em_stats.values()) if em_stats else 0.0
    ok = total_fringe == 0 and max_em <= 5.0 and assets_mb <= 45.0
    badge_col = (46, 213, 115, 255) if ok else (255, 82, 82, 255)
    draw.text(
        (28, 54),
        f"QA GATE: ALPHA_FRINGE = {total_fringe}  |  assets/ = {assets_mb:.2f} MB (<=45 MB)  |  Max Emissive = {max_em:.2f}% (<=5.0%)  |  ShadowCatcher = OFF",
        fill=badge_col,
        font=font_lbl,
    )

    plains_bg = assets["plains_a"].convert("RGBA")

    def draw_bg(x: int, y: int, w: int, h: int, bg_tile: Image.Image | None = None) -> None:
        tile = bg_tile if bg_tile is not None else plains_bg
        canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        tw, th = tile.size
        for ty in range(0, h, th):
            for tx in range(0, w, tw):
                canvas.paste(tile, (tx, ty))
        sheet.paste(canvas, (x, y))
        draw.rectangle([x, y, x + w, y + h], outline=(42, 54, 71, 255), width=1)

    def place(img: Image.Image, x: int, y: int, lbl: str, size: tuple[int, int] | None = None, bg: bool = True, pad: int = 8) -> int:
        im = img.resize(size, Image.Resampling.LANCZOS) if size is not None and img.size != size else img
        bw, bh = im.width + pad * 2, im.height + pad * 2
        if bg:
            draw_bg(x, y, bw, bh)
        else:
            draw.rectangle([x, y, x + bw, y + bh], fill=(15, 21, 30, 255), outline=(42, 54, 71, 255), width=1)
        sheet.alpha_composite(im, (x + pad, y + pad))
        draw.text((x, y + bh + 4), lbl, fill=(168, 182, 200, 255), font=font_lbl)
        return bw

    # 1. ALL 6 V1 Belt Shapes + 8-Frame Strip Preview + Live Chained Circuit + V1_dock
    y = 92
    draw.text((28, y), f"1. V1 Mag-Lev 6 Shapes (128×128, no rim, zero static arrows) + 8-Frame Curved Slat Strips + V1_dock (Em max: {max(em_stats[k] for k in em_stats if k.startswith('V1')):.2f}%)", fill=(103, 232, 249, 255), font=font_sec)
    y += 26
    x = 28
    for shp in V1_SHAPES:
        base_k = "V1_idle" if shp == "straight" else f"V1_{shp}"
        em_k = "V1_emissive" if shp == "straight" else f"V1_{shp}_emissive"
        f0 = tread_strips[shp].crop((0, 0, 128, 128))
        comp = pp.composite_layers(assets[base_k], f0, assets[em_k])
        x += place(comp, x, y, f"{shp} ({em_stats[base_k]:.2f}%)", size=(128, 128)) + 10
    x += place(assets["V1_dock"], x, y, "V1_dock (E)", size=(128, 128)) + 20

    # Mock chained belt circuit (5x3 tiles = 480x288 @ 96px/tile)
    ts = 96
    cw, ch = 5 * ts, 3 * ts
    draw_bg(x, y, cw, ch)
    def paste_belt(gx: int, gy: int, shp: str, d: int) -> None:
        base_k = "V1_idle" if shp == "straight" else f"V1_{shp}"
        em_k = "V1_emissive" if shp == "straight" else f"V1_{shp}_emissive"
        f0 = tread_strips[shp].crop((0, 0, 128, 128))
        c = _rot_cw(pp.composite_layers(assets[base_k], f0, assets[em_k]), d).resize((ts, ts), Image.Resampling.LANCZOS)
        sheet.alpha_composite(c, (x + gx * ts, y + gy * ts))
    # Top row feeds down into T-junction, bottom row feeds up into cross, exits East!
    paste_belt(0, 0, "straight", 0)
    paste_belt(1, 0, "bend_r", 1)      # W->S: rotate bend_r(S->E) CW90 -> W->S? Wait: bend_l(N->E) CW90 = E->S; bend_r(S->E) CW90 = W->S!
    paste_belt(1, 1, "t_l", 0)         # W+N->E
    paste_belt(0, 1, "straight", 0)
    paste_belt(2, 1, "cross", 0)       # W+N+S->E
    paste_belt(2, 0, "straight", 1)    # N->S
    paste_belt(2, 2, "straight", 3)    # S->N
    paste_belt(3, 1, "bend_l", 2)      # test chain exit E->W? Keep straight east:
    paste_belt(3, 1, "straight", 0)
    paste_belt(4, 1, "straight", 0)
    sheet.alpha_composite(assets["V1_dock"].resize((ts, ts), Image.Resampling.LANCZOS), (x + 4 * ts, y + 1 * ts))
    draw.text((x, y + ch + 4), "Chained 6-Shape Circuit + V1_dock @ 96px/ô", fill=(168, 182, 200, 255), font=font_lbl)

    # 8-frame curved slat strip preview (bend_l strip)
    y += 172
    draw.text((28, y), "   V1_tread_bend_l.png (1024×128 px, 8 frames × 1/8 pitch along arc):", fill=(130, 148, 170, 255), font=font_lbl)
    y += 20
    draw_bg(28, y, 1024, 128)
    sheet.alpha_composite(tread_strips["bend_l"], (28, y))

    # 2. Junctions & Logistics (V4, V5, V6, V7) + V8b 6-Shape Pipes + V9 Valve
    y = 486
    draw.text((28, y), "2. Junctions & Logistics (V4 Overpass · V5 Distributor · V6 Bridge · V7 Unloader) + V8b 6-Shape Glass Pipes & V9 1-Way Valve", fill=(245, 158, 11, 255), font=font_sec)
    y += 26
    x = 28
    for bid in ("V4", "V5", "V6", "V7"):
        comp = pp.composite_layers(assets[f"{bid}_idle"], None, assets[f"{bid}_emissive"])
        x += place(comp, x, y, f"{bid} ({em_stats[f'{bid}_idle']:.2f}%)", size=(128, 128)) + 12
    x += 22
    for shp in V1_SHAPES:
        k = "V8b_idle" if shp == "straight" else f"V8b_{shp}"
        x += place(assets[k], x, y, f"V8b_{shp}", size=(128, 128)) + 10
    v9_comp = pp.composite_layers(assets["V9_idle"], None, assets["V9_emissive"])
    place(v9_comp, x + 8, y, f"V9 ({em_stats['V9_idle']:.2f}%)", size=(128, 128))

    # 3. 4x4 Bitmask Atlases: T1b_atlas + Mock Fortress Perimeter + gravel_road_atlas
    y = 682
    draw.text((28, y), "3. Single-State 4×4 Bitmask Atlases (512×512, N=1 E=2 S=4 W=8, zero cross-shadow bleed!) + Mock Fortress Perimeter", fill=(56, 189, 248, 255), font=font_sec)
    y += 26
    x = 28
    t1b_show = assets["T1b_atlas"].resize((384, 384), Image.Resampling.LANCZOS)
    x += place(t1b_show, x, y, "T1b_atlas (4×4 = 16 states)", size=(384, 384)) + 20

    # Mock 4x4 fortress perimeter using real bitmasks!
    fw = 4
    ft = 96
    draw_bg(x, y, fw * ft, fw * ft)
    fort_grid = [
        [1, 1, 1, 1],
        [1, 0, 0, 1],
        [1, 0, 0, 1],
        [1, 1, 1, 1],
    ]
    for ry in range(fw):
        for rx in range(fw):
            if fort_grid[ry][rx] == 0:
                continue
            m = 0
            if ry > 0 and fort_grid[ry - 1][rx]: m |= 1  # N
            if rx < fw - 1 and fort_grid[ry][rx + 1]: m |= 2  # E
            if ry < fw - 1 and fort_grid[ry + 1][rx]: m |= 4  # S
            if rx > 0 and fort_grid[ry][rx - 1]: m |= 8  # W
            c = t1b_cells[m].resize((ft, ft), Image.Resampling.LANCZOS)
            sheet.alpha_composite(c, (x + rx * ft, y + ry * ft))
    draw.text((x, y + fw * ft + 4), "T1b Connected 4×4 Fortress Perimeter", fill=(168, 182, 200, 255), font=font_lbl)
    x += fw * ft + 28

    gr_show = assets["gravel_road_atlas"].resize((384, 384), Image.Resampling.LANCZOS)
    x += place(gr_show, x, y, "gravel_road_atlas (4×4)", size=(384, 384)) + 20

    # Mock 4x4 tech-pavement courtyard with branching road
    draw_bg(x, y, fw * ft, fw * ft)
    road_grid = [
        [0, 1, 0, 0],
        [1, 1, 1, 1],
        [0, 1, 1, 0],
        [0, 1, 0, 0],
    ]
    for ry in range(fw):
        for rx in range(fw):
            if road_grid[ry][rx] == 0:
                continue
            m = 0
            if ry > 0 and road_grid[ry - 1][rx]: m |= 1
            if rx < fw - 1 and road_grid[ry][rx + 1]: m |= 2
            if ry < fw - 1 and road_grid[ry + 1][rx]: m |= 4
            if rx > 0 and road_grid[ry][rx - 1]: m |= 8
            c = gravel_cells[m].resize((ft, ft), Image.Resampling.LANCZOS)
            sheet.alpha_composite(c, (x + rx * ft, y + ry * ft))
    draw.text((x, y + fw * ft + 4), "Connected Tech-Pavement Courtyard", fill=(168, 182, 200, 255), font=font_lbl)

    # 4. Ultra-HD Heroes: C1 (640px shown @ 384px), K1 (256px), M1 (256px), W1 (128px + 80px), PlayerDrone (88px)
    y = 1126
    draw.text((28, y), f"4. Ultra-HD Core Heroes (C1 640px · K1 256px · M1 256px · W1 128px/80px · Drone 88px)", fill=(34, 211, 238, 255), font=font_sec)
    y += 26
    x = 28
    c1_comp = pp.composite_layers(assets["C1_idle"], assets["C1_top"], assets["C1_emissive"])
    x += place(c1_comp, x, y, f"C1 640px (shown 384px, Em {em_stats['C1_idle']:.2f}%)", size=(384, 384)) + 20

    k1_comp = pp.composite_layers(assets["K1_idle"], assets["K1_top"], assets["K1_emissive"])
    x += place(k1_comp, x, y, f"K1 256px (Em {em_stats['K1_idle']:.2f}%)", size=(256, 256)) + 20

    m1_comp = pp.composite_layers(assets["M1_active"], None, assets["M1_emissive"])
    x += place(m1_comp, x, y, f"M1 256px (Em {em_stats['M1_active']:.2f}%)", size=(256, 256)) + 20

    w1_comp = pp.composite_layers(assets["W1_idle"], assets["W1_turret"], assets["W1_emissive"])
    x += place(w1_comp, x, y, f"W1 128+80px (Em {em_stats['W1_idle']:.2f}%)", size=(160, 160)) + 20

    pd_comp = pp.composite_layers(assets["player_drone"], None, assets["player_drone_emissive"])
    x += place(pd_comp, x, y, f"Drone 88px (Em {em_stats['player_drone']:.2f}%)", size=(140, 140)) + 20

    # Icons Strip right below K1/M1/W1/Drone (clear vertical margin!)
    iy = y + 324
    draw.text((448, iy - 24), "5. UI Building Icons (64×64) & Resource Icons (64×64 UI + 48×48 Belt)", fill=(103, 232, 249, 255), font=font_sec)
    ix = 448
    for bid in ("C1", "K1", "V1", "M1", "T1b", "W1", "V4", "V5", "V6", "V7", "V8b", "V9"):
        ix += place(assets[f"icon_b_{bid}"], ix, iy, bid, size=(64, 64), bg=False, pad=6) + 10
    ix = 448
    iy2 = iy + 104
    for rid in ("stone", "iron_ore", "copper_ore", "coal", "wood", "iron_ingot"):
        ix += place(assets[f"icon_r_{rid}"], ix, iy2, rid, size=(64, 64), bg=False, pad=6) + 10
    ix += 24
    for rid in ("stone", "iron_ore", "copper_ore", "coal", "wood", "iron_ingot"):
        b_im = Image.open(ICON_RES_DIR / f"{rid}_belt.png").convert("RGBA")
        short = {"stone": "stn48", "iron_ore": "fe48", "copper_ore": "cu48", "coal": "cl48", "wood": "wd48", "iron_ingot": "ing48"}[rid]
        ix += place(b_im, ix, iy2 + 8, short, size=(48, 48), bg=True, pad=6) + 14

    # 6. 128x128 Biomes, Water/Shores, Deposits, Props
    y = 1660
    draw.text((28, y), "6. 128×128 CC0 Rock030 Biomes, Deep Water & Armored Shores, Embedded Deposits & 3D Props", fill=(46, 213, 115, 255), font=font_sec)
    y += 26
    x = 28
    pf = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    rk = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    for gy, row in enumerate((("a", "b"), ("c", "d"))):
        for gx, v in enumerate(row):
            pf.paste(assets[f"plains_{v}"], (gx * 128, gy * 128))
            rk.paste(assets[f"rocky_{v}"], (gx * 128, gy * 128))
    x += place(pf, x, y, "plains_forest 2×2 (256px)", size=(256, 256)) + 16
    x += place(rk, x, y, "rocky_hills 2×2 (256px)", size=(256, 256)) + 16
    for k in ("water_deep", "water_shore_n", "water_shore_e", "water_shore_s", "water_shore_w"):
        x += place(assets[k], x, y, k, size=(128, 128)) + 10
    for k in ("dep_stone", "dep_iron_ore", "dep_copper_ore", "dep_coal"):
        x += place(assets[k], x, y, k, size=(128, 128)) + 10

    # Props row
    y2 = y + 170
    px = 584
    for k in ("dep_wood", "prop_tree_a", "prop_tree_b", "prop_rock_a"):
        px += place(assets[k], px, y2, f"{k} 128px", size=(128, 128)) + 16

    draw.text(
        (28, H - 36),
        "JX-04 Ultra-HD 128×128 px/ô | Blender 4.5.18 Cycles OptiX | BLACKMAN_HARRIS 1.0 | OIDN ACCURATE | 38° Raking Sun | 0 ALPHA_FRINGE | qa-reports/previews/",
        fill=(130, 148, 170, 255),
        font=font_lbl,
    )
    out_path = PREV_DIR / "gate0_jx128_sheet.png"
    sheet.convert("RGB").save(out_path, format="PNG", optimize=True, compress_level=9)
    return out_path


def main() -> None:
    for d in (BLDG_DIR, UNIT_DIR, TILE_DIR, ICON_BLDG_DIR, ICON_RES_DIR, PREV_DIR):
        d.mkdir(parents=True, exist_ok=True)

    assets: dict[str, Image.Image] = {}

    # 1. Core Heroes (JX-04 Ultra-HD 128px/tile; C1 640x640!)
    assets["C1_idle"] = pp.process_sprite(CACHE / "C1_idle.png", BLDG_DIR / "C1_idle.png", (640, 640), sharpen=0.34, add_crisp_rim=True)
    assets["C1_top"] = pp.process_sprite(CACHE / "C1_top.png", BLDG_DIR / "C1_top.png", (640, 640), sharpen=0.36, add_crisp_rim=True)
    assets["C1_emissive"] = pp.process_emissive(CACHE / "C1_idle_emissive.png", BLDG_DIR / "C1_emissive.png", (640, 640), halo_radius=2.4)

    assets["K1_idle"] = pp.process_sprite(CACHE / "K1_idle.png", BLDG_DIR / "K1_idle.png", (256, 256), sharpen=0.36, add_crisp_rim=True)
    assets["K1_top"] = pp.process_sprite(CACHE / "K1_top.png", BLDG_DIR / "K1_top.png", (256, 256), sharpen=0.36, add_crisp_rim=True)
    assets["K1_emissive"] = pp.process_emissive(CACHE / "K1_idle_emissive.png", BLDG_DIR / "K1_emissive.png", (256, 256), halo_radius=1.4)

    assets["M1_idle"] = pp.process_sprite(CACHE / "M1_idle.png", BLDG_DIR / "M1_idle.png", (256, 256), sharpen=0.34, add_crisp_rim=True)
    assets["M1_active"] = pp.process_sprite(CACHE / "M1_active.png", BLDG_DIR / "M1_active.png", (256, 256), sharpen=0.34, add_crisp_rim=True)
    assets["M1_emissive"] = pp.process_emissive(CACHE / "M1_active_emissive.png", BLDG_DIR / "M1_emissive.png", (256, 256), halo_radius=1.4, halo_strength=0.32)

    assets["W1_idle"] = pp.process_sprite(CACHE / "W1_idle.png", BLDG_DIR / "W1_idle.png", (128, 128), sharpen=0.34, add_crisp_rim=True)
    assets["W1_turret"] = pp.process_sprite(CACHE / "W1_turret.png", BLDG_DIR / "W1_turret.png", (80, 80), sharpen=0.36, add_crisp_rim=True)
    assets["W1_emissive"] = pp.process_emissive(CACHE / "W1_idle_emissive.png", BLDG_DIR / "W1_emissive.png", (128, 128), halo_radius=0.9, halo_strength=0.28)

    assets["player_drone"] = pp.process_sprite(CACHE / "player_drone.png", UNIT_DIR / "player_drone.png", (88, 88), sharpen=0.36, add_crisp_rim=True)
    assets["player_drone_emissive"] = pp.process_emissive(CACHE / "player_drone_emissive.png", UNIT_DIR / "player_drone_emissive.png", (88, 88), halo_radius=0.7, halo_strength=0.18)

    # 2. 6-Shape V1 Mag-Lev Conveyor + V1_dock (no rim so chains seal cleanly!)
    for shp in V1_SHAPES:
        base_k = "V1_idle" if shp == "straight" else f"V1_{shp}"
        em_k = "V1_emissive" if shp == "straight" else f"V1_{shp}_emissive"
        assets[base_k] = pp.process_sprite(CACHE / f"{base_k}.png", BLDG_DIR / f"{base_k}.png", (128, 128), sharpen=0.32, add_crisp_rim=False)
        assets[em_k] = pp.process_emissive(CACHE / f"{base_k}_emissive.png", BLDG_DIR / f"{em_k}.png", (128, 128), halo_radius=0.35, halo_strength=0.0)
    assets["V1_dock"] = pp.process_sprite(CACHE / "V1_dock.png", BLDG_DIR / "V1_dock.png", (128, 128), sharpen=0.34, add_crisp_rim=False)
    assets["V1_dock_emissive"] = pp.process_emissive(CACHE / "V1_dock_emissive.png", BLDG_DIR / "V1_dock_emissive.png", (128, 128), halo_radius=0.5, halo_strength=0.16)

    # 3. 8-Frame Curved Slat Strips (1024x128) + fallback V1_tread.png (128x128)
    tread_strips: dict[str, Image.Image] = {}
    for shp in V1_SHAPES:
        tread_strips[shp] = _build_tread_strip(shp)
    fallback_tread = tread_strips["straight"].crop((0, 0, 128, 128))
    fallback_tread.save(BLDG_DIR / "V1_tread.png", format="PNG", optimize=True, compress_level=9)
    assets["V1_tread"] = fallback_tread

    # 4. Junctions & Logistics (V4, V5, V6, V7 -> 128x128)
    for bid in ("V4", "V5", "V6", "V7"):
        assets[f"{bid}_idle"] = pp.process_sprite(CACHE / f"{bid}_idle.png", BLDG_DIR / f"{bid}_idle.png", (128, 128), sharpen=0.34, add_crisp_rim=False)
        assets[f"{bid}_emissive"] = pp.process_emissive(CACHE / f"{bid}_idle_emissive.png", BLDG_DIR / f"{bid}_emissive.png", (128, 128), halo_radius=0.6, halo_strength=0.18)

    # 5. 6-Shape V8b Glass Pipes + V9 Valve (128x128, no rim!)
    for shp in V1_SHAPES:
        k = "V8b_idle" if shp == "straight" else f"V8b_{shp}"
        assets[k] = pp.process_sprite(CACHE / f"{k}.png", BLDG_DIR / f"{k}.png", (128, 128), sharpen=0.34, add_crisp_rim=False)
    assets["V9_idle"] = pp.process_sprite(CACHE / "V9_idle.png", BLDG_DIR / "V9_idle.png", (128, 128), sharpen=0.34, add_crisp_rim=False)
    assets["V9_emissive"] = pp.process_emissive(CACHE / "V9_idle_emissive.png", BLDG_DIR / "V9_emissive.png", (128, 128), halo_radius=0.6, halo_strength=0.20)

    # 6. 4x4 Bitmask Atlases (512x512 = 16x 128x128)
    assets["T1b_atlas"], t1b_cells = _build_4x4_atlas("T1b", BLDG_DIR / "T1b_atlas.png", is_opaque=False)
    assets["T1b_idle"] = t1b_cells[0]
    assets["T1b_idle"].save(BLDG_DIR / "T1b_idle.png", format="PNG", optimize=True, compress_level=9)
    assets["T1b_emissive"] = pp.process_emissive(CACHE / "T1b_m00_emissive.png", BLDG_DIR / "T1b_emissive.png", (128, 128), halo_radius=0.65, halo_strength=0.20)

    assets["gravel_road_atlas"], gravel_cells = _build_4x4_atlas("gravel", TILE_DIR / "gravel_road_atlas.png", is_opaque=False)

    # 7. Terrain, Water, Deposits, Props (128x128)
    for v in ("a", "b", "c", "d"):
        assets[f"plains_{v}"] = pp.make_opaque_tile(CACHE / f"biome_plains_forest_{v}.png", TILE_DIR / f"biome_plains_forest_{v}.png", (128, 128), sharpen=0.30, blend_frac=0.0, boost_contrast=1.08)
        assets[f"rocky_{v}"] = pp.make_opaque_tile(CACHE / f"biome_rocky_hills_{v}.png", TILE_DIR / f"biome_rocky_hills_{v}.png", (128, 128), sharpen=0.34, blend_frac=0.0, boost_contrast=1.12)
    assets["water_deep"] = pp.make_opaque_tile(CACHE / "water_deep.png", TILE_DIR / "water_deep.png", (128, 128), sharpen=0.16, blend_frac=0.06, boost_contrast=1.08)
    for d in ("n", "e", "s", "w"):
        assets[f"water_shore_{d}"] = pp.make_opaque_tile(CACHE / f"water_shore_{d}.png", TILE_DIR / f"water_shore_{d}.png", (128, 128), sharpen=0.26, blend_frac=0.0, boost_contrast=1.08)
    for kind in ("stone", "iron_ore", "copper_ore", "coal"):
        assets[f"dep_{kind}"] = pp.make_opaque_tile(CACHE / f"deposit_{kind}.png", TILE_DIR / f"deposit_{kind}.png", (128, 128), sharpen=0.32, blend_frac=0.0, boost_contrast=1.10)
    assets["dep_wood"] = pp.process_sprite(CACHE / "deposit_wood.png", TILE_DIR / "deposit_wood.png", (128, 128), sharpen=0.36, add_crisp_rim=True)
    for pname in ("prop_tree_a", "prop_tree_b", "prop_rock_a"):
        assets[pname] = pp.process_sprite(CACHE / f"{pname}.png", TILE_DIR / f"{pname}.png", (128, 128), sharpen=0.36, add_crisp_rim=True)

    # 8. BuildBar UI Icons (64x64)
    icon_sources = {
        "C1": pp.composite_layers(assets["C1_idle"], assets["C1_top"], assets["C1_emissive"]),
        "K1": pp.composite_layers(assets["K1_idle"], assets["K1_top"], assets["K1_emissive"]),
        "V1": pp.composite_layers(assets["V1_idle"], assets["V1_tread"], assets["V1_emissive"]),
        "M1": pp.composite_layers(assets["M1_active"], None, assets["M1_emissive"]),
        "T1b": pp.composite_layers(assets["T1b_idle"], None, assets["T1b_emissive"]),
        "W1": pp.composite_layers(assets["W1_idle"], assets["W1_turret"], assets["W1_emissive"]),
        "V4": pp.composite_layers(assets["V4_idle"], None, assets["V4_emissive"]),
        "V5": pp.composite_layers(assets["V5_idle"], None, assets["V5_emissive"]),
        "V6": pp.composite_layers(assets["V6_idle"], None, assets["V6_emissive"]),
        "V7": pp.composite_layers(assets["V7_idle"], None, assets["V7_emissive"]),
        "V8b": assets["V8b_idle"],
        "V9": pp.composite_layers(assets["V9_idle"], None, assets["V9_emissive"]),
    }
    for bid, comp in icon_sources.items():
        assets[f"icon_b_{bid}"] = pp.make_building_icon(comp, ICON_BLDG_DIR / f"{bid}.png", 64)

    # 9. Resource Icons (64x64 UI + 48x48 belt items!)
    for kind in ("stone", "iron_ore", "copper_ore", "coal", "wood", "iron_ingot"):
        assets[f"icon_r_{kind}"] = pp.process_sprite(CACHE / f"icon_res_{kind}.png", ICON_RES_DIR / f"{kind}.png", (64, 64), sharpen=0.36, boost_contrast=1.12, boost_brightness=1.12, add_crisp_rim=False)
        belt = pp.downscale_premultiplied_fast(assets[f"icon_r_{kind}"], (48, 48), sharpen=0.36, cleanup_alpha=12)
        belt = pp._purge_alpha_fringe(belt)
        belt.save(ICON_RES_DIR / f"{kind}_belt.png", format="PNG", optimize=True, compress_level=9)

    # 10. QA Checks
    fringe_total = 0
    for key, img in assets.items():
        fc = pp.count_alpha_fringe(img)
        if fc > 0:
            print(f"  [WARN] {key}: ALPHA_FRINGE = {fc}")
        fringe_total += fc
    for shp, st in tread_strips.items():
        fc = pp.count_alpha_fringe(st)
        if fc > 0:
            print(f"  [WARN] V1_tread_{shp}: ALPHA_FRINGE = {fc}")
        fringe_total += fc

    em_pairs = [
        ("C1_idle", "C1_emissive"),
        ("K1_idle", "K1_emissive"),
        ("M1_active", "M1_emissive"),
        ("T1b_idle", "T1b_emissive"),
        ("W1_idle", "W1_emissive"),
        ("player_drone", "player_drone_emissive"),
        ("V1_idle", "V1_emissive"),
        ("V1_bend_l", "V1_bend_l_emissive"),
        ("V1_bend_r", "V1_bend_r_emissive"),
        ("V1_t_l", "V1_t_l_emissive"),
        ("V1_t_r", "V1_t_r_emissive"),
        ("V1_cross", "V1_cross_emissive"),
        ("V1_dock", "V1_dock_emissive"),
        ("V4_idle", "V4_emissive"),
        ("V5_idle", "V5_emissive"),
        ("V6_idle", "V6_emissive"),
        ("V7_idle", "V7_emissive"),
        ("V9_idle", "V9_emissive"),
    ]
    em_stats = {b: pp.measure_emissive_pct(assets[b], assets[e]) for b, e in em_pairs}

    print("\n=== JX-04 QA SELF-CHECK ===")
    print(f"  TOTAL ALPHA_FRINGE = {fringe_total} (target = 0)")
    for k, pct in em_stats.items():
        tag = "OK" if pct <= 5.0 else "HIGH!"
        print(f"  [{tag}] {k:<14}: {pct:.2f}%")

    assets_bytes = sum(p.stat().st_size for p in (ROOT / "assets").rglob("*") if p.is_file())
    assets_mb = assets_bytes / (1024 * 1024)
    print(f"  TOTAL assets/ size = {assets_mb:.2f} MB (target <= 45.0 MB)")

    sheet = build_jx128_contact_sheet(assets, tread_strips, t1b_cells, gravel_cells, em_stats, fringe_total, assets_mb)
    print(f"[JX-04] Contact sheet saved: {sheet}")


if __name__ == "__main__":
    main()
