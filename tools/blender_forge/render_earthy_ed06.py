"""
ED-06 Wave 1 Driver (Crisp Earthy Pixel-Diorama 64 px/tile).

Produces:
  - V3 (T1 steel-brass belt) & V12 (T2 electro-mechanical belt):
      6 shapes + _dock + 6x 8-frame strips (512x64) + _tread (64x64) + _emissive masks
  - V8a (T1 clay pipe) & V13 (T2 high-pressure pipe):
      6 shapes + _emissive masks
  - 6 Logistics & Support: V2 (128), V10 (128), V11 (64 + _active), V14 (192), W2 (64, NO _turret), T8 (64)
  - 6 Wall 4x4 Atlases (256x256): T1a, T2, T3, T6a, T7a, T10a (+ _idle + _emissive)
  - 3 2x2 Walls (128x128): T6b, T7b, T10b (+ _emissive)
  - Gravel road polish: gravel_road_atlas.png (-12% brightness + coarse gravel pixels) & gravel_road.png (64x64)
  - Trap R1 Cleanup: deletes legacy 32px *_active.png, *_arrow.png, and W2_turret.png for ED-04 + ED-06

Usage:
  blender.exe -b -P tools/blender_forge/render_earthy_ed06.py -- --all
  blender.exe -b -P tools/blender_forge/render_earthy_ed06.py -- --all --no-resume
  python tools/blender_forge/render_earthy_ed06.py --skip-render
"""
from __future__ import annotations

import argparse
import os
import random
import sys
import time
from pathlib import Path

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

try:
    import bpy
    import earthy_kitbash as ek
    HAS_BPY = True
except ImportError:
    ek = None
    HAS_BPY = False

try:
    from PIL import Image, ImageEnhance
    import postprocess_pixel as pp
    HAS_PIL = True
except ImportError:
    Image = None
    ImageEnhance = None
    pp = None
    HAS_PIL = False

import earthy_palette as ep


ASSETS_DIR = Path(r"c:\MInd\assets")
CACHE_DIR = Path(SCRIPT_DIR) / "_cache_earthy"
BLDG_DIR = ASSETS_DIR / "sprites" / "buildings"
TILES_DIR = ASSETS_DIR / "tiles"

SHAPES = ("straight", "bend_l", "bend_r", "t_l", "t_r", "cross")
WALL_ATLAS_ED06 = ("T1a", "T2", "T3", "T6a", "T7a", "T10a")
WALL_2X2_ED06 = ("T6b", "T7b", "T10b")

R1_CLEANUP_IDS = (
    "C1", "K1", "M1", "W1",
    "V1", "V2", "V3", "V4", "V5", "V6", "V7", "V8a", "V8b", "V9", "V10", "V11", "V12", "V13", "V14",
    "W2",
    "T1a", "T1b", "T2", "T3", "T6a", "T6b", "T7a", "T7b", "T8", "T10a", "T10b",
)
KEEP_ACTIVE_IDS = {"M1", "V11"}


def _shape_fname(bid: str, sh: str) -> str:
    return f"{bid}_idle" if sh == "straight" else f"{bid}_{sh}"


def render_ed06(*, resume: bool = True) -> float:
    t0 = time.perf_counter()
    sess = ek.EarthyRenderSession(resume=resume, samples_default=40)

    # 1. V3 (T1) & V12 (T2) Conveyors: 6 shapes + dock + 6x8f treads
    for bid, builder_fn, tread_fn, dock_fn in (
        ("V3", ek.build_v3_shape, ek.build_v3_tread_frame, ek.build_v3_dock),
        ("V12", ek.build_v12_shape, ek.build_v12_tread_frame, ek.build_v12_dock),
    ):
        for sh in SHAPES:
            sess.run_job(
                _shape_fname(bid, sh), 192, 1.0,
                lambda p, c, fn=builder_fn, s=sh: fn(s, p, c),
                samples=36, emissive=True, light_scale=0.8,
            )
            for fr in range(8):
                sess.run_job(
                    f"{bid}_tread_{sh}_f{fr}", 192, 1.0,
                    lambda p, c, fn=tread_fn, s=sh, f=fr: fn(s, f, p, c),
                    samples=20, light_scale=0.8,
                )
        sess.run_job(f"{bid}_dock", 192, 1.0, dock_fn, samples=36, emissive=True, light_scale=0.8)

    # 2. V8a (T1 clay pipe) & V13 (T2 high-pressure pipe): 6 shapes + emissive
    for bid, builder_fn in (("V8a", ek.build_v8a_shape), ("V13", ek.build_v13_shape)):
        for sh in SHAPES:
            sess.run_job(
                _shape_fname(bid, sh), 192, 1.0,
                lambda p, c, fn=builder_fn, s=sh: fn(s, p, c),
                samples=36, emissive=True, light_scale=0.8,
            )

    # 3. 6 Logistics & Support buildings
    sess.run_job("V2_idle", 384, 2.0, ek.build_v2_storage, samples=44, emissive=True, light_scale=1.0)
    sess.run_job("V10_idle", 384, 2.0, ek.build_v10_fluid_tank, samples=48, emissive=True, light_scale=1.0)
    sess.run_job("V11_idle", 192, 1.0, lambda p, c: ek.build_v11_incinerator(p, c, active=False), samples=40, light_scale=0.8)
    sess.run_job("V11_active", 192, 1.0, lambda p, c: ek.build_v11_incinerator(p, c, active=True), samples=44, emissive=True, light_scale=0.8,
                 glow_lights=[("V11Warm", (0.0, 0.0, 0.55), (0.96, 0.62, 0.25), 14.0, 0.22)])
    sess.run_job("V14_idle", 576, 3.0, ek.build_v14_warehouse, samples=48, emissive=True, light_scale=1.2)
    sess.run_job("W2_idle", 192, 1.0, ek.build_w2_ammo_relay, samples=40, emissive=True, light_scale=0.8)
    sess.run_job("T8_idle", 192, 1.0, ek.build_t8_passthrough_wall, samples=40, emissive=True, light_scale=0.8)

    # 4. 6 remaining 4x4 Wall Atlases (mask 0..15)
    for bid in WALL_ATLAS_ED06:
        for m in range(16):
            sess.run_job(
                f"{bid}_mask_{m}", 192, 1.0,
                lambda p, c, b=bid, mm=m: ek.build_wall_atlas_mask(b, mm, p, c),
                samples=28, emissive=(m == 0), light_scale=0.8,
            )

    # 5. 3 2x2 Walls (128x128)
    for bid in WALL_2X2_ED06:
        sess.run_job(
            f"{bid}_idle", 384, 2.0,
            lambda p, c, b=bid: ek.build_wall_2x2(b, p, c),
            samples=44, emissive=True, light_scale=1.0,
        )

    elapsed = time.perf_counter() - t0
    print(f"[ED-06] Blender render stage finished via {sess.backend} in {elapsed:.2f}s")
    return elapsed


def polish_gravel_road() -> list[Path]:
    """
    Darkens assets/tiles/gravel_road_atlas.png by -12% brightness (muted earthy stone/sand)
    and adds crisp coarse pixel gravel pebbles across each bitmask cell.
    Also updates assets/tiles/gravel_road.png (64x64) to match.
    """
    written: list[Path] = []
    atlas_path = TILES_DIR / "gravel_road_atlas.png"
    # Step 1: Rebuild cleanly from raw cache (idempotent -12% darker than ED-04 brightness=1.18 -> 1.04)
    if (CACHE_DIR / "gravel_mask_0.png").exists():
        gravel_tiles = [
            pp.quantize_pixel_art(
                Image.open(CACHE_DIR / f"gravel_mask_{m}.png").convert("RGBA"),
                (64, 64), dither_strength=0.16, outline=False,
                contrast=1.10, brightness=1.04, gamma=0.80,
            )
            for m in range(16)
        ]
        out_atlas = pp.build_atlas_4x4(gravel_tiles, 64)
    else:
        src = Image.open(atlas_path).convert("RGBA")
        rgb = ImageEnhance.Brightness(src.convert("RGB")).enhance(0.88)
        r_ch, g_ch, b_ch = rgb.split()
        a_ch = src.split()[3]
        darkened = Image.merge("RGBA", (r_ch, g_ch, b_ch, a_ch))
        out_atlas = pp.quantize_pixel_art(
            darkened, (256, 256),
            dither_strength=0.14, outline=False, contrast=1.06, sharpen_pct=20,
        )
    ap = out_atlas.load()

    # Palette tones for coarse gravel pixels (muted earthy slate + sand-brown)
    def _rgba(hx: str) -> tuple[int, int, int, int]:
        r, g, b = ep._hex_to_rgb(hx)
        return (r, g, b, 255)

    g_dark = _rgba("#2F343A")
    g_mid = _rgba("#464E56")
    g_light = _rgba("#5E666E")
    g_sand = _rgba("#6F624E")
    g_pale = _rgba("#7B838A")
    curb_mute = _rgba("#B09F83")
    curb_shadow = _rgba("#8F7E64")
    bright_cream = ep._hex_to_rgb("#EAE5DA")
    mid_cream = ep._hex_to_rgb("#CFC2A8")

    # Step 2: Tone down overly bright cream curbs and add crisp coarse gravel clusters inside each 64x64 cell
    for mask in range(16):
        gx0 = (mask % 4) * 64
        gy0 = (mask // 4) * 64
        has_n = bool(mask & 1)
        has_e = bool(mask & 2)
        has_s = bool(mask & 4)
        has_w = bool(mask & 8)

        # Mute any surviving bright parchment pixels on curbs
        for y in range(64):
            for x in range(64):
                pr, pg, pb, pa = ap[gx0 + x, gy0 + y]
                if pa == 0:
                    continue
                if (pr, pg, pb) == bright_cream:
                    ap[gx0 + x, gy0 + y] = curb_mute
                elif (pr, pg, pb) == mid_cream:
                    ap[gx0 + x, gy0 + y] = curb_shadow

        # Scatter crisp coarse gravel pebbles inside the slab interior (avoiding rivets at ~(13,13), (50,13), etc.)
        x_lo = 2 if has_w else 9
        x_hi = 61 if has_e else 54
        y_lo = 2 if has_n else 9
        y_hi = 61 if has_s else 54

        rng = random.Random(60600 + mask * 97)
        for _ in range(58):
            px = rng.randint(x_lo, x_hi - 3)
            py = rng.randint(y_lo, y_hi - 2)
            # Keep corner rivets clear
            if (px < 19 or px > 44) and (py < 19 or py > 44):
                continue
            # Ensure target pixels are opaque slab
            if ap[gx0 + px, gy0 + py][3] == 0:
                continue
            kind = rng.random()
            if kind < 0.35:
                # 3x2 coarse gravel stone with top-left highlight
                ap[gx0 + px, gy0 + py] = g_pale
                ap[gx0 + px + 1, gy0 + py] = g_light
                ap[gx0 + px + 2, gy0 + py] = g_mid
                ap[gx0 + px, gy0 + py + 1] = g_mid
                ap[gx0 + px + 1, gy0 + py + 1] = g_dark
                ap[gx0 + px + 2, gy0 + py + 1] = g_dark
            elif kind < 0.72:
                # Warm earthy grit cluster 2x2
                ap[gx0 + px, gy0 + py] = g_sand
                ap[gx0 + px + 1, gy0 + py] = g_light
                ap[gx0 + px, gy0 + py + 1] = g_mid
                ap[gx0 + px + 1, gy0 + py + 1] = g_dark
            else:
                # Coarse dark pit + pebble speck
                ap[gx0 + px, gy0 + py] = g_dark
                ap[gx0 + px + 1, gy0 + py] = g_sand

    written.append(pp.save_pixel_png(out_atlas, atlas_path))

    # Step 3: Build clean 64x64 seamless coarse gravel tile (no rivets, no edge seam, organic scatter)
    cell15 = Image.new("RGBA", (64, 64), g_mid)
    cp15 = cell15.load()
    rng15 = random.Random(60699)
    for y in range(64):
        for x in range(64):
            r_v = rng15.random()
            if r_v < 0.14:
                cp15[x, y] = g_light
            elif r_v < 0.28:
                cp15[x, y] = g_dark
            elif r_v < 0.34:
                cp15[x, y] = g_sand
    for _ in range(72):
        px = rng15.randrange(64)
        py = rng15.randrange(64)
        cp15[px, py] = g_pale if rng15.random() < 0.4 else g_sand
        cp15[(px + 1) % 64, py] = g_light
        cp15[px, (py + 1) % 64] = g_dark
        if rng15.random() < 0.55:
            cp15[(px + 1) % 64, (py + 1) % 64] = g_dark
    written.append(pp.save_pixel_png(cell15, TILES_DIR / "gravel_road.png"))
    return written


def postprocess_ed06() -> list[Path]:
    written: list[Path] = []

    def load(name: str) -> Image.Image:
        return Image.open(CACHE_DIR / f"{name}.png").convert("RGBA")

    def save_sprite(
        raw_name: str,
        dst_rel: str,
        size: tuple[int, int],
        *,
        outline: bool,
        dither: float = 0.14,
        emissive_name: str | None = None,
        em_dst_rel: str | None = None,
        em_tint: str | None = None,
        em_extra_rel: str | None = None,
        contrast: float = 1.12,
        sat_boost: float = 1.04,
        brightness: float = 1.0,
        gamma: float = 1.0,
    ) -> None:
        base = pp.quantize_pixel_art(
            load(raw_name), size,
            dither_strength=dither, outline=outline, opaque_full=False,
            contrast=contrast, sat_boost=sat_boost, brightness=brightness, gamma=gamma,
        )
        written.append(pp.save_pixel_png(base, ASSETS_DIR / dst_rel))
        if emissive_name and em_dst_rel and (CACHE_DIR / f"{emissive_name}.png").exists():
            em = pp.quantize_emissive_mask(
                load(emissive_name), base, size, max_pct=4.4, luma_threshold=38, tint_hex=em_tint,
            )
            written.append(pp.save_pixel_png(em, ASSETS_DIR / em_dst_rel))
            if em_extra_rel:
                written.append(pp.save_pixel_png(em, ASSETS_DIR / em_extra_rel))

    # 1. V3 (T1) & V12 (T2) Conveyors (tiling -> outline=False)
    for bid, em_tint in (("V3", "#F0C05A"), ("V12", "#91B3BE")):
        for sh in SHAPES:
            fn = _shape_fname(bid, sh)
            extra = f"sprites/buildings/{bid}_emissive.png" if sh == "straight" else None
            save_sprite(
                fn, f"sprites/buildings/{fn}.png", (64, 64),
                outline=False, dither=0.12,
                emissive_name=f"{fn}_emissive", em_dst_rel=f"sprites/buildings/{fn}_emissive.png",
                em_tint=em_tint, em_extra_rel=extra,
                contrast=1.12, brightness=1.12, gamma=0.84,
            )
            frames = [
                pp.quantize_pixel_art(
                    load(f"{bid}_tread_{sh}_f{fr}"), (64, 64),
                    dither_strength=0.08, outline=False, contrast=1.12, brightness=1.14, gamma=0.82,
                )
                for fr in range(8)
            ]
            strip = pp.build_strip_8f(frames, 64)
            written.append(pp.save_pixel_png(strip, BLDG_DIR / f"{bid}_tread_{sh}.png"))
            if sh == "straight":
                written.append(pp.save_pixel_png(frames[0], BLDG_DIR / f"{bid}_tread.png"))

        save_sprite(
            f"{bid}_dock", f"sprites/buildings/{bid}_dock.png", (64, 64),
            outline=False, dither=0.10,
            emissive_name=f"{bid}_dock_emissive", em_dst_rel=f"sprites/buildings/{bid}_dock_emissive.png",
            em_tint=em_tint, brightness=1.12, gamma=0.84,
        )

    # 2. V8a (T1 clay pipe) & V13 (T2 pressure pipe)
    for bid, em_tint in (("V8a", "#E68B3A"), ("V13", "#91B3BE")):
        for sh in SHAPES:
            fn = _shape_fname(bid, sh)
            extra = f"sprites/buildings/{bid}_emissive.png" if sh == "straight" else None
            save_sprite(
                fn, f"sprites/buildings/{fn}.png", (64, 64),
                outline=False, dither=0.12,
                emissive_name=f"{fn}_emissive", em_dst_rel=f"sprites/buildings/{fn}_emissive.png",
                em_tint=em_tint, em_extra_rel=extra,
                contrast=1.14, brightness=1.10, gamma=0.86,
            )

    # 3. 6 Logistics & Support buildings (non-tiling -> outline=True)
    save_sprite("V2_idle", "sprites/buildings/V2_idle.png", (128, 128), outline=True, dither=0.14,
                emissive_name="V2_idle_emissive", em_dst_rel="sprites/buildings/V2_emissive.png", em_tint="#E68B3A", contrast=1.14)
    save_sprite("V10_idle", "sprites/buildings/V10_idle.png", (128, 128), outline=True, dither=0.14,
                emissive_name="V10_idle_emissive", em_dst_rel="sprites/buildings/V10_emissive.png", em_tint="#91B3BE", contrast=1.14)
    save_sprite("V11_idle", "sprites/buildings/V11_idle.png", (64, 64), outline=True, dither=0.12, contrast=1.14)
    save_sprite("V11_active", "sprites/buildings/V11_active.png", (64, 64), outline=True, dither=0.12,
                emissive_name="V11_active_emissive", em_dst_rel="sprites/buildings/V11_emissive.png", em_tint="#F0C05A", contrast=1.14)
    save_sprite("V14_idle", "sprites/buildings/V14_idle.png", (192, 192), outline=True, dither=0.14,
                emissive_name="V14_idle_emissive", em_dst_rel="sprites/buildings/V14_emissive.png", em_tint="#91B3BE", contrast=1.14)
    save_sprite("W2_idle", "sprites/buildings/W2_idle.png", (64, 64), outline=True, dither=0.12,
                emissive_name="W2_idle_emissive", em_dst_rel="sprites/buildings/W2_emissive.png", em_tint="#C95B4E", contrast=1.14)
    save_sprite("T8_idle", "sprites/buildings/T8_idle.png", (64, 64), outline=False, dither=0.12,
                emissive_name="T8_idle_emissive", em_dst_rel="sprites/buildings/T8_emissive.png", em_tint="#6B9E68", contrast=1.12, brightness=1.12, gamma=0.84)

    # 4. 6 Wall 4x4 Atlases (256x256, outline=False)
    wall_em_tints = {
        "T1a": "#E68B3A",
        "T2": "#E68B3A",
        "T3": "#6B9E68",
        "T6a": "#91B3BE",
        "T7a": "#91B3BE",
        "T10a": "#91B3BE",
    }
    for bid in WALL_ATLAS_ED06:
        save_sprite(
            f"{bid}_mask_0", f"sprites/buildings/{bid}_idle.png", (64, 64),
            outline=False, dither=0.14,
            emissive_name=f"{bid}_mask_0_emissive", em_dst_rel=f"sprites/buildings/{bid}_emissive.png",
            em_tint=wall_em_tints[bid], contrast=1.12, brightness=1.12, gamma=0.84,
        )
        cells = [
            pp.quantize_pixel_art(
                load(f"{bid}_mask_{m}"), (64, 64),
                dither_strength=0.14, outline=False, contrast=1.12, brightness=1.12, gamma=0.84,
            )
            for m in range(16)
        ]
        written.append(pp.save_pixel_png(pp.build_atlas_4x4(cells, 64), BLDG_DIR / f"{bid}_atlas.png"))

    # 5. 3 2x2 Heavy Walls (128x128, outline=True)
    for bid in WALL_2X2_ED06:
        save_sprite(
            f"{bid}_idle", f"sprites/buildings/{bid}_idle.png", (128, 128),
            outline=True, dither=0.14,
            emissive_name=f"{bid}_idle_emissive", em_dst_rel=f"sprites/buildings/{bid}_emissive.png",
            em_tint="#91B3BE", contrast=1.14,
        )

    # 6. Polish gravel_road_atlas.png & gravel_road.png
    written.extend(polish_gravel_road())
    return written


def cleanup_trap_r1() -> list[str]:
    """Deletes all legacy 32px *_active.png, *_arrow.png, and W2_turret.png for ED-04 + ED-06."""
    deleted: list[str] = []

    def _rm(p: Path) -> None:
        if p.exists():
            p.unlink()
            deleted.append(str(p.relative_to(Path(r"c:\MInd"))))
        imp = p.with_name(p.name + ".import")
        if imp.exists():
            imp.unlink()
            deleted.append(str(imp.relative_to(Path(r"c:\MInd"))))

    for bid in R1_CLEANUP_IDS:
        _rm(BLDG_DIR / f"{bid}_arrow.png")
        if bid not in KEEP_ACTIVE_IDS:
            _rm(BLDG_DIR / f"{bid}_active.png")
    _rm(BLDG_DIR / "W2_turret.png")
    return deleted


def build_ed06_cache_preview() -> Path:
    """Writes a preview sheet inside _cache_earthy/ (NOT qa-reports/) for visual inspection."""
    from PIL import ImageDraw
    W, H = 1440, 960
    sheet = Image.new("RGBA", (W, H), (*ep._hex_to_rgb("#1D2126"), 255))
    draw = ImageDraw.Draw(sheet)

    def paste(rel: str, x: int, y: int) -> None:
        p = ASSETS_DIR / rel
        if p.exists():
            im = Image.open(p).convert("RGBA")
            sheet.alpha_composite(im, (x, y))

    # Row 1: V3 & V12 6 shapes + dock + tread[0]
    for row_idx, bid in enumerate(("V3", "V12")):
        y = 20 + row_idx * 90
        for i, sh in enumerate(SHAPES):
            fn = _shape_fname(bid, sh)
            paste(f"sprites/buildings/{fn}.png", 20 + i * 74, y)
            tr = Image.open(BLDG_DIR / f"{bid}_tread_{sh}.png").convert("RGBA").crop((0, 0, 64, 64))
            sheet.alpha_composite(tr, (20 + i * 74, y))
        paste(f"sprites/buildings/{bid}_dock.png", 20 + 6 * 74, y)

    # Row 3: V8a & V13 6 shapes
    for row_idx, bid in enumerate(("V8a", "V13")):
        y = 200 + row_idx * 80
        for i, sh in enumerate(SHAPES):
            fn = _shape_fname(bid, sh)
            paste(f"sprites/buildings/{fn}.png", 20 + i * 74, y)

    # Logistics & Support: V2, V10, V11 idle/active, V14, W2, T8, T6b, T7b, T10b
    paste("sprites/buildings/V2_idle.png", 560, 20)
    paste("sprites/buildings/V10_idle.png", 700, 20)
    paste("sprites/buildings/V11_idle.png", 840, 20)
    paste("sprites/buildings/V11_active.png", 920, 20)
    paste("sprites/buildings/W2_idle.png", 1000, 20)
    paste("sprites/buildings/T8_idle.png", 1080, 20)
    paste("sprites/buildings/V14_idle.png", 1180, 20)

    paste("sprites/buildings/T6b_idle.png", 560, 170)
    paste("sprites/buildings/T7b_idle.png", 700, 170)
    paste("sprites/buildings/T10b_idle.png", 840, 170)

    # Gravel road atlas & 64x64 tile
    paste("tiles/gravel_road_atlas.png", 1020, 240)
    paste("tiles/gravel_road.png", 1300, 240)

    # 6 Wall 4x4 Atlases
    for idx, bid in enumerate(WALL_ATLAS_ED06):
        gx = 20 + (idx % 3) * 280
        gy = 380 + (idx // 3) * 280
        paste(f"sprites/buildings/{bid}_atlas.png", gx, gy)

    out = CACHE_DIR / "ed06_preview.png"
    sheet.save(out, format="PNG", optimize=True)
    return out


def verify_ed06(written: list[Path]) -> dict:
    # Expected sizes check
    expected: dict[str, tuple[int, int]] = {}
    for bid in ("V3", "V12"):
        for sh in SHAPES:
            fn = _shape_fname(bid, sh)
            expected[f"{fn}.png"] = (64, 64)
            expected[f"{fn}_emissive.png"] = (64, 64)
            expected[f"{bid}_tread_{sh}.png"] = (512, 64)
        expected[f"{bid}_emissive.png"] = (64, 64)
        expected[f"{bid}_tread.png"] = (64, 64)
        expected[f"{bid}_dock.png"] = (64, 64)
        expected[f"{bid}_dock_emissive.png"] = (64, 64)
    for bid in ("V8a", "V13"):
        for sh in SHAPES:
            fn = _shape_fname(bid, sh)
            expected[f"{fn}.png"] = (64, 64)
            expected[f"{fn}_emissive.png"] = (64, 64)
        expected[f"{bid}_emissive.png"] = (64, 64)
    for bid, sz in (("V2", 128), ("V10", 128), ("V11", 64), ("V14", 192), ("W2", 64), ("T8", 64)):
        expected[f"{bid}_idle.png"] = (sz, sz)
        expected[f"{bid}_emissive.png"] = (sz, sz)
    expected["V11_active.png"] = (64, 64)
    for bid in WALL_ATLAS_ED06:
        expected[f"{bid}_idle.png"] = (64, 64)
        expected[f"{bid}_emissive.png"] = (64, 64)
        expected[f"{bid}_atlas.png"] = (256, 256)
    for bid in WALL_2X2_ED06:
        expected[f"{bid}_idle.png"] = (128, 128)
        expected[f"{bid}_emissive.png"] = (128, 128)
    expected["gravel_road_atlas.png"] = (256, 256)
    expected["gravel_road.png"] = (64, 64)

    size_errors: list[str] = []
    for name, exp_sz in expected.items():
        p = (TILES_DIR / name) if name.startswith("gravel_") else (BLDG_DIR / name)
        if not p.exists():
            size_errors.append(f"MISSING: {p.name}")
            continue
        with Image.open(p) as im:
            if im.size != exp_sz:
                size_errors.append(f"SIZE: {p.name} expected {exp_sz}, got {im.size}")

    # Belt no-static-chevron check on V3_idle.png & V12_idle.png
    chevron_errors: list[str] = []
    for bid in ("V3", "V12"):
        p = BLDG_DIR / f"{bid}_idle.png"
        with Image.open(p).convert("RGBA") as im:
            px = im.load()
            w, h = im.size
            bad = 0
            for y in range(int(h * 10 / 32), int(h * 22 / 32)):
                for x in range(w):
                    r, g, b, a = px[x, y]
                    if a <= 10:
                        continue
                    lum = 0.299 * r + 0.587 * g + 0.114 * b
                    mx = max(r, g, b)
                    mn = min(r, g, b)
                    sat = (mx - mn) / float(mx) if mx > 0 else 0.0
                    if lum > 90.0 and sat > 0.35:
                        bad += 1
            if bad > 0:
                chevron_errors.append(f"BELT_CHEVRON: {p.name} has {bad} bright/saturated trough px")

    # Trap R1 check: no legacy *_active/*_arrow or W2_turret remaining
    r1_leftovers: list[str] = []
    for bid in R1_CLEANUP_IDS:
        if (BLDG_DIR / f"{bid}_arrow.png").exists():
            r1_leftovers.append(f"{bid}_arrow.png")
        if bid not in KEEP_ACTIVE_IDS and (BLDG_DIR / f"{bid}_active.png").exists():
            r1_leftovers.append(f"{bid}_active.png")
    if (BLDG_DIR / "W2_turret.png").exists():
        r1_leftovers.append("W2_turret.png")

    unique_paths = sorted({p for p in written if p.exists()})
    rep = pp.verify_pixel_art(unique_paths)
    rep["size_errors"] = size_errors
    rep["chevron_errors"] = chevron_errors
    rep["r1_leftovers"] = r1_leftovers
    rep["ok"] = bool(rep["ok"] and not size_errors and not chevron_errors and not r1_leftovers)
    return rep


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    ap = argparse.ArgumentParser()
    ap.add_argument("--all", action="store_true")
    ap.add_argument("--skip-render", action="store_true")
    ap.add_argument("--render-only", action="store_true")
    ap.add_argument("--no-resume", action="store_true")
    args = ap.parse_args(argv)

    render_time = 0.0
    if not args.skip_render:
        if not HAS_BPY:
            raise RuntimeError("Blender bpy required for rendering. Pass --skip-render to postprocess from cache.")
        render_time = render_ed06(resume=not args.no_resume)

    if args.render_only:
        print(f"[ED-06] --render-only complete in {render_time:.2f}s.")
        return

    if not HAS_PIL:
        raise RuntimeError("System Python with Pillow required for postprocessing. Run with --skip-render.")

    written = postprocess_ed06()
    deleted = cleanup_trap_r1()
    preview = build_ed06_cache_preview()
    rep = verify_ed06(written)

    print("=" * 72)
    print(f"[ED-06] Render time:         {render_time:.2f}s")
    print(f"[ED-06] Files written/mod:   {len(set(written))}")
    print(f"[ED-06] Trap R1 deleted:     {len(deleted)} files")
    print(f"[ED-06] Verified PNGs:       {rep['checked_files']}")
    print(f"[ED-06] ALPHA_FRINGE px:     {rep['alpha_fringe_total_px']} (files: {len(rep['alpha_fringe_files'])})")
    print(f"[ED-06] Off-palette files:   {len(rep['off_palette_files'])}")
    print(f"[ED-06] Max emissive %:      {rep['max_emissive_pct']:.2f}% (over: {rep['emissive_over']})")
    print(f"[ED-06] Size errors:         {len(rep['size_errors'])}")
    print(f"[ED-06] Belt chevron errors: {len(rep['chevron_errors'])}")
    print(f"[ED-06] R1 leftovers:        {len(rep['r1_leftovers'])}")
    print(f"[ED-06] Total assets/ MB:    {rep['assets_total_mb']:.2f} MB (limit 45.0 MB)")
    print(f"[ED-06] Preview sheet:       {preview}")
    print(f"[ED-06] OVERALL OK:          {rep['ok']}")
    if rep["alpha_fringe_files"]:
        print("[FAIL] Fringe:", rep["alpha_fringe_files"][:10])
    if rep["off_palette_files"]:
        print("[FAIL] Off-palette:", rep["off_palette_files"][:10])
    if rep["emissive_over"]:
        print("[FAIL] Emissive over:", rep["emissive_over"])
    if rep["size_errors"]:
        print("[FAIL] Size errors:", rep["size_errors"])
    if rep["chevron_errors"]:
        print("[FAIL] Belt chevron:", rep["chevron_errors"])
    if rep["r1_leftovers"]:
        print("[FAIL] R1 leftovers:", rep["r1_leftovers"])
    print("=" * 72)
    if not rep["ok"]:
        sys.exit(1)


if __name__ == "__main__":
    main()
