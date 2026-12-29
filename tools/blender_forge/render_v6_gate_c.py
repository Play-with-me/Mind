"""
Nordic Slate & Copper Clockwork — Gate C Complete Asset Driver (NC-08a, NC-08b, NC-09).

Renders all remaining v6.0 assets via Blender 4.5.18 LTS Cycles OptiX + pixel_shaper_v6.py:
  - NC-08a: K4,K5,K7,K8,K9 | D2b,D3..D8 (+D6_fill_gauge) | V2,V3(6sh+8f),V7,V8a(6sh),V10,V11,V12(6sh+8f),V13(6sh),V14 + icons
  - NC-08b: M3..M16 (+M8_fill_gauge) | T1a,T3,T4a,T4b,T5,T6a,T6b,T7a,T7b,T8,T9,T10a,T10b,T11 (+5 atlases) | W2(no turret),W4..W9 | R1,R3..R6 + icons
  - Contact Sheet #1: qa-reports/previews/v6_buildings_81_sheet.png
  - NC-09: 16 remaining units (17/17) | 7 cluster deposits (19/19 w/ terrain_v6) | 46 remaining resource icons (54/54, 64x64 + 32x32 _belt)
  - Contact Sheet #2: qa-reports/previews/v6_world_units_sheet.png

Usage:
  blender.exe -b -P tools/blender_forge/render_v6_gate_c.py -- --batch nc08a --render-only
  python tools/blender_forge/render_v6_gate_c.py --batch nc08a --skip-render
  blender.exe -b -P tools/blender_forge/render_v6_gate_c.py -- --all --render-only
  python tools/blender_forge/render_v6_gate_c.py --all --skip-render
"""
from __future__ import annotations

import argparse
import json
import math
import os
from pathlib import Path
import sys
import time

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

try:
    import bpy
    import setup_env
    import cyber_parts as cp
    import network_kits as nk
    import earthy_kitbash as ek
    import earthy_deposits as ed04
    import nordic_materials as nm
    import nordic_clockwork as nc
    import render_cyber as rc
    import render_earthy_ed07a as ed07a
    import render_earthy_ed07b as ed07b
    import render_earthy_ed07c as ed07c
    import render_earthy_ed08 as ed08
    import render_v6_gate_b as gb
    HAS_BPY = True
except ImportError:
    bpy = None
    HAS_BPY = False

try:
    from PIL import Image, ImageDraw, ImageFont
    import nordic_palette as npal
    import pixel_shaper_v6 as ps6
    HAS_PIL = True
except ImportError:
    Image = None
    ps6 = None
    HAS_PIL = False


ROOT_DIR = Path(r"c:/MInd")
DATA_DIR = ROOT_DIR / "data"
ASSETS_DIR = ROOT_DIR / "assets"
CACHE_DIR = Path(SCRIPT_DIR) / "_cache_v6_c"
BLDG_DIR = ASSETS_DIR / "sprites" / "buildings"
TILES_DIR = ASSETS_DIR / "tiles"
UNITS_DIR = ASSETS_DIR / "sprites" / "units"
ICON_BLDG_DIR = ASSETS_DIR / "icons" / "buildings"
ICON_RES_DIR = ASSETS_DIR / "icons" / "resources"
SHEET_81 = ROOT_DIR / "qa-reports" / "previews" / "v6_buildings_81_sheet.png"
SHEET_WORLD = ROOT_DIR / "qa-reports" / "previews" / "v6_world_units_sheet.png"

SHAPES = ("straight", "bend_l", "bend_r", "t_l", "t_r", "cross")
SHAPE_SUFFIX = {
    "straight": "idle",
    "bend_l": "bend_l",
    "bend_r": "bend_r",
    "t_l": "t_l",
    "t_r": "t_r",
    "cross": "cross",
}

GATE_B_RESOURCES = {
    "stone", "iron_ore", "copper_ore", "coal",
    "wood", "water", "iron_ingot", "copper_ingot",
}

EAR_DEPOSIT_ICONS = {
    "clay", "sand", "limestone", "salt", "sulfur",
    "tin_ore", "lead_ore", "plant_fiber", "resin",
    "seeds", "algae", "ice", "crude_oil", "natural_gas",
}

CLUSTER_DEPOSITS_7 = (
    "wood", "plant_fiber", "resin", "seeds",
    "algae", "crude_oil", "natural_gas",
)

REMAINING_UNITS_16: dict[str, int] = {
    "drone_miner": 36,
    "drone_builder": 36,
    "bot_gunner": 40,
    "bot_vanguard": 40,
    "drone_fighter": 40,
    "drone_cargo": 48,
    "tank_t2": 80,
    "gunship_t3": 80,
    "swarmer_ground": 32,
    "bruiser_ground": 44,
    "ranger_ground": 36,
    "flier_scout": 40,
    "artillery_ground": 52,
    "heavy_tank_ground": 64,
    "bomber_air": 56,
    "boss_juggernaut": 144,
}


def _ensure_cache_gdignore() -> None:
    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    gd = CACHE_DIR / ".gdignore"
    if not gd.exists():
        gd.write_text("# Ignore v6 Gate C Blender raw cache in Godot\n", encoding="utf-8")
    for d in Path(SCRIPT_DIR).iterdir():
        if d.is_dir() and d.name.startswith("_cache"):
            for imp in d.rglob("*.import"):
                imp.unlink(missing_ok=True)


# ---------------------------------------------------------------------------
# Clean Nordic Geometry Wrappers (fixing V3/V12 elbows, V8a vs V8b, V13, T1a..T10a)
# ---------------------------------------------------------------------------
def _pal_override(pal: dict, overrides: dict[str, str]) -> dict:
    p = dict(pal)
    for k, target_k in overrides.items():
        p[k] = pal[target_k]
    return p


def _belt_pal_override(bid: str, pal: dict) -> dict:
    if bid == "V3":
        ov = {
            "carbon_hex": "slate_1",
            "armor_slate": "copper",
            "gunmetal_dark": "copper_dark",
            "anodized_V": "amber",
            "machined_chrome": "copper_hi",
            "tread_base": "slate_1",
            "tread_rib": "copper_dark",
            "emissive_V": "emissive_K",
        }
    else:  # V12 (Titanium & North Sea Blue Express)
        ov = {
            "carbon_hex": "slate_2",
            "armor_slate": "slate_3",
            "gunmetal_dark": "blue_deep",
            "anodized_V": "blue_glass",
            "machined_chrome": "blue_hi",
            "tread_base": "slate_1",
            "tread_rib": "blue_deep",
            "emissive_V": "emissive_V",
        }
    return _pal_override(pal, ov)


def build_belt_nordic(bid: str, shape: str, pal: dict, col) -> None:
    """Clean Nordic V3 (Brushed Copper Fast) / V12 (Titanium-Patina Express) conveyor with aligned bends."""
    nc.build_v1_nordic(shape, _belt_pal_override(bid, pal), col)


def build_belt_tread_nordic(bid: str, shape: str, frame: int, pal: dict, col) -> None:
    nk.build_v1_tread_frame(shape, frame, _belt_pal_override(bid, pal), col)


def build_belt_dock_nordic(bid: str, pal: dict, col) -> None:
    nk.build_v1_dock(_belt_pal_override(bid, pal), col)


def build_pipe_nordic(bid: str, shape: str, pal: dict, col) -> None:
    """
    Distinct Nordic V8a (Matte Terracotta + Copper Ceramic Pipe) and
    V13 (Heavy Slate-Titanium + Patina/Glass Pressurized Pipe).
    Completely distinct from V8b (North Sea Blue clear sight-glass).
    """
    edges_map = {
        "straight": ("w", "e"),
        "bend_l": ("n", "e"),
        "bend_r": ("s", "e"),
        "t_l": ("w", "n", "e"),
        "t_r": ("w", "s", "e"),
        "cross": ("w", "n", "s", "e"),
    }
    rot_map = {"e": (0.0, math.pi * 0.5, 0.0), "w": (0.0, math.pi * 0.5, 0.0), "n": (math.pi * 0.5, 0.0, 0.0), "s": (math.pi * 0.5, 0.0, 0.0)}
    loc_map = {"e": (0.26, 0.0, 0.16), "w": (-0.26, 0.0, 0.16), "n": (0.0, 0.26, 0.16), "s": (0.0, -0.26, 0.16)}
    fl_map = {"e": ((0.455, 0.0, 0.16), 0.0), "w": ((-0.455, 0.0, 0.16), math.pi), "n": ((0.0, 0.455, 0.16), math.pi * 0.5), "s": ((0.0, -0.455, 0.16), -math.pi * 0.5)}

    if bid == "V8a":
        barrel_mat = pal["copper_dark"]
        cradle_mat = pal["timber_dark"]
        flange_mat = pal["copper"]
        cap_mat = pal["copper_hi"]
        rad = 0.155
    else:  # V13
        barrel_mat = pal["slate_3"]
        cradle_mat = pal["slate_1"]
        flange_mat = pal["slate_2"]
        cap_mat = pal["slate_2"]
        rad = 0.185

    for e in edges_map[shape]:
        rz = fl_map[e][1]
        cp.add_box(f"{bid}_{shape}_{e}_Cradle", (0.50, 0.36, 0.09), (loc_map[e][0], loc_map[e][1], 0.045), cradle_mat, bevel=0.01, rot_euler=(0, 0, rz), col=col)
        cp.add_cyl(f"{bid}_{shape}_{e}_Pipe", rad, rad, 0.54, 16 if bid == "V8a" else 8, loc_map[e], barrel_mat, bevel=0.0, rot_euler=rot_map[e], col=col)
        fl_loc, fl_rz = fl_map[e]
        cp.add_box(f"{bid}_{shape}_{e}_Flange", (0.095, 0.44, 0.26), fl_loc, flange_mat, bevel=0.012, rot_euler=(0, 0, fl_rz), col=col)

    if bid == "V8a":
        cp.add_cyl(f"{bid}_{shape}_Hub", 0.24, 0.22, 0.28, 12, (0.0, 0.0, 0.18), pal["copper"], bevel=0.015, col=col)
        cp.add_cyl(f"{bid}_{shape}_Cap", 0.14, 0.14, 0.08, 10, (0.0, 0.0, 0.33), cap_mat, bevel=0.008, col=col)
    else:
        cp.add_box(f"{bid}_{shape}_ArmoredHub", (0.46, 0.46, 0.32), (0.0, 0.0, 0.18), cap_mat, bevel=0.02, taper_top=0.88, col=col)
        cp.add_box(f"{bid}_{shape}_Collar", (0.24, 0.24, 0.08), (0.0, 0.0, 0.35), pal["blue_deep"], bevel=0.01, col=col)
        cp.add_cyl(f"{bid}_{shape}_Gauge", 0.06, 0.06, 0.05, 8, (0.0, 0.0, 0.40), pal["emissive_V"], bevel=0.0, col=col)


def build_t_wall_nordic(bid: str, mask: int, pal: dict, col) -> None:
    """Delegates directly to interlocking fortress bastion wall builder for T1a, T3, T6a, T7a, T10a."""
    nc.build_t_wall_mask(bid, mask, pal, col)


# ---------------------------------------------------------------------------
# Render Job Collection per Batch
# ---------------------------------------------------------------------------
def _all_building_jobs(pal, col) -> dict[str, tuple[int, float, object, int, bool, bool, float]]:
    """
    Returns dict: job_name -> (res_px, ortho_scale, build_fn(pal, col), samples, emissive, tilted, light_scale)
    Covers all NC-08a + NC-08b buildings and icons.
    """
    jobs: dict[str, tuple] = {}

    def add(name, res, oscale, fn, samples=36, em=False, tilted=False, ls=1.0):
        jobs[name] = (res, oscale, fn, samples, em, tilted, ls)

    # --- NC-08a: K4, K5, K7, K8, K9 ---
    k_specs = [
        ("K4", 2, 384, 2.0, 1.0, ed07a.build_k4),
        ("K5", 2, 384, 2.0, 1.0, ed07a.build_k5),
        ("K7", 2, 384, 2.0, 1.0, ed07a.build_k7),
        ("K8", 3, 576, 3.0, 1.25, ed07a.build_k8),
        ("K9", 3, 576, 3.0, 1.25, ed07a.build_k9),
    ]
    for kid, tiles, rpx, osc, ls, kfn in k_specs:
        add(f"{kid}_idle", rpx, osc, lambda p, c, fn=kfn: fn(p, c, True, False), samples=42, em=True, ls=ls)
        add(f"{kid}_top", rpx, osc, lambda p, c, fn=kfn: fn(p, c, False, True), samples=34, em=False, ls=ls)
        add(f"icon_bldg_{kid}", 192, osc + 0.10, lambda p, c, fn=kfn: fn(p, c, True, True), samples=32, tilted=False, ls=ls)

    # --- NC-08a: D2b, D3, D4, D5, D6, D7, D8 ---
    add("D2b_idle", 384, 2.0, ed07a.build_d2b, samples=40, em=True, ls=1.0)
    add("icon_bldg_D2b", 192, 2.10, ed07a.build_d2b, samples=32, tilted=False, ls=1.0)
    add("D3_idle", 384, 2.0, ed07a.build_d3, samples=40, em=True, ls=1.0)
    add("icon_bldg_D3", 192, 2.10, ed07a.build_d3, samples=32, tilted=False, ls=1.0)
    add("D4_idle", 192, 1.0, ed07a.build_d4, samples=36, em=True, ls=0.8)
    add("icon_bldg_D4", 192, 1.06, ed07a.build_d4, samples=32, tilted=False, ls=0.85)

    for did, tiles, rpx, osc, ls, dfn in (
        ("D5", 2, 384, 2.0, 1.0, ed07a.build_d5),
        ("D6", 3, 576, 3.0, 1.25, ed07a.build_d6),
        ("D7", 3, 576, 3.0, 1.25, ed07a.build_d7),
        ("D8", 4, 768, 4.0, 1.45, ed07a.build_d8),
    ):
        add(f"{did}_idle", rpx, osc, lambda p, c, fn=dfn: fn(p, c, False, True, False), samples=40, em=False, ls=ls)
        add(f"{did}_active", rpx, osc, lambda p, c, fn=dfn: fn(p, c, True, True, False), samples=44, em=True, ls=ls)
        add(f"{did}_top", rpx, osc, lambda p, c, fn=dfn: fn(p, c, False, False, True), samples=34, em=False, ls=ls)
        add(f"icon_bldg_{did}", 192, osc + 0.12, lambda p, c, fn=dfn: fn(p, c, True, True, True), samples=32, tilted=False, ls=ls)

    # --- NC-08a: V2, V3, V7, V8a, V10, V11, V12, V13, V14 ---
    add("V2_idle", 384, 2.0, ek.build_v2_storage, samples=40, em=True, ls=1.0)
    add("icon_bldg_V2", 192, 2.10, ek.build_v2_storage, samples=32, tilted=False, ls=1.0)
    add("V7_idle", 192, 1.0, lambda p, c: nk.build_v7_unloader(gb._v_neutral_pal(p), c), samples=36, em=True, ls=0.8)
    add("icon_bldg_V7", 192, 1.06, nk.build_v7_unloader, samples=32, tilted=False, ls=0.85)
    add("V10_idle", 384, 2.0, ek.build_v10_fluid_tank, samples=40, em=True, ls=1.0)
    add("icon_bldg_V10", 192, 2.10, ek.build_v10_fluid_tank, samples=32, tilted=False, ls=1.0)
    add("V11_idle", 192, 1.0, lambda p, c: ek.build_v11_incinerator(p, c, False), samples=36, em=False, ls=0.8)
    add("V11_active", 192, 1.0, lambda p, c: ek.build_v11_incinerator(p, c, True), samples=38, em=True, ls=0.8)
    add("icon_bldg_V11", 192, 1.06, lambda p, c: ek.build_v11_incinerator(p, c, True), samples=32, tilted=False, ls=0.85)
    add("V14_idle", 576, 3.0, ek.build_v14_warehouse, samples=44, em=True, ls=1.25)
    add("icon_bldg_V14", 192, 3.12, ek.build_v14_warehouse, samples=32, tilted=False, ls=1.25)

    for vbid in ("V3", "V12"):
        for sh in SHAPES:
            suf = SHAPE_SUFFIX[sh]
            add(f"{vbid}_{suf}", 192, 1.0, lambda p, c, b=vbid, s=sh: build_belt_nordic(b, s, p, c), samples=32, em=True, ls=0.8)
            for fr in range(8):
                add(f"{vbid}_tread_{sh}_f{fr}", 192, 1.0, lambda p, c, b=vbid, s=sh, f=fr: build_belt_tread_nordic(b, s, f, p, c), samples=20, em=False, ls=0.8)
        add(f"{vbid}_dock", 192, 1.0, lambda p, c, b=vbid: build_belt_dock_nordic(b, p, c), samples=32, em=False, ls=0.8)
        add(f"icon_bldg_{vbid}", 192, 1.06, lambda p, c, b=vbid: build_belt_nordic(b, "straight", p, c), samples=32, tilted=False, ls=0.85)

    for pbid in ("V8a", "V13"):
        for sh in SHAPES:
            suf = SHAPE_SUFFIX[sh]
            add(f"{pbid}_{suf}", 192, 1.0, lambda p, c, b=pbid, s=sh: build_pipe_nordic(b, s, p, c), samples=34, em=(sh == "straight"), ls=0.8)
        add(f"icon_bldg_{pbid}", 192, 1.06, lambda p, c, b=pbid: build_pipe_nordic(b, "straight", p, c), samples=32, tilted=False, ls=0.85)

    # --- NC-08b: M3..M16 ---
    m_specs = [
        ("M3", 2, True, False, ed07b.build_m3),
        ("M4", 3, False, True, ed07b.build_m4),
        ("M5", 2, True, False, ed07b.build_m5),
        ("M6", 2, False, True, ed07b.build_m6),
        ("M7", 2, True, False, ed07b.build_m7),
        ("M8", 3, True, False, ed07b.build_m8),
        ("M9", 2, False, False, ed07b.build_m9),
        ("M10", 2, False, False, ed07b.build_m10),
        ("M11", 2, False, True, ed07b.build_m11),
        ("M12", 2, True, True, ed07b.build_m12),
        ("M13", 3, True, False, ed07b.build_m13),
        ("M14", 3, True, False, ed07b.build_m14),
        ("M15", 3, True, True, ed07b.build_m15),
        ("M16", 3, True, False, ed07b.build_m16),
    ]
    for mid, tiles, has_act, has_top, mfn in m_specs:
        rpx = tiles * 192
        osc = float(tiles)
        ls = 1.0 if tiles == 2 else 1.25
        if has_act and has_top:
            add(f"{mid}_idle", rpx, osc, lambda p, c, fn=mfn: fn(p, c, False, True, False), samples=40, em=False, ls=ls)
            add(f"{mid}_active", rpx, osc, lambda p, c, fn=mfn: fn(p, c, True, True, False), samples=44, em=True, ls=ls)
            add(f"{mid}_top", rpx, osc, lambda p, c, fn=mfn: fn(p, c, False, False, True), samples=34, em=False, ls=ls)
            add(f"icon_bldg_{mid}", 192, osc + 0.12, lambda p, c, fn=mfn: fn(p, c, True, True, True), samples=32, tilted=False, ls=ls)
        elif has_act and not has_top:
            add(f"{mid}_idle", rpx, osc, lambda p, c, fn=mfn: fn(p, c, False), samples=40, em=False, ls=ls)
            add(f"{mid}_active", rpx, osc, lambda p, c, fn=mfn: fn(p, c, True), samples=44, em=True, ls=ls)
            add(f"icon_bldg_{mid}", 192, osc + 0.12, lambda p, c, fn=mfn: fn(p, c, True), samples=32, tilted=False, ls=ls)
        elif (not has_act) and has_top:
            add(f"{mid}_idle", rpx, osc, lambda p, c, fn=mfn: fn(p, c, True, False), samples=40, em=True, ls=ls)
            add(f"{mid}_top", rpx, osc, lambda p, c, fn=mfn: fn(p, c, False, True), samples=34, em=False, ls=ls)
            add(f"icon_bldg_{mid}", 192, osc + 0.12, lambda p, c, fn=mfn: fn(p, c, True, True), samples=32, tilted=False, ls=ls)
        else:
            add(f"{mid}_idle", rpx, osc, mfn, samples=40, em=True, ls=ls)
            add(f"icon_bldg_{mid}", 192, osc + 0.12, mfn, samples=32, tilted=False, ls=ls)

    # --- NC-08b: Walls T1a..T11 ---
    for wid in ("T1a", "T3", "T6a", "T7a", "T10a"):
        add(f"{wid}_idle", 192, 1.0, lambda p, c, b=wid: build_t_wall_nordic(b, 0, p, c), samples=34, em=True, ls=0.8)
        for m in range(16):
            add(f"{wid}_mask_{m}", 192, 1.0, lambda p, c, b=wid, mm=m: build_t_wall_nordic(b, mm, p, c), samples=26, em=False, ls=0.8)
        add(f"icon_bldg_{wid}", 192, 1.06, lambda p, c, b=wid: build_t_wall_nordic(b, 0, p, c), samples=32, tilted=False, ls=0.85)

    add("T4a_idle", 192, 1.0, ed07c.build_t4a, samples=36, em=True, ls=0.8)
    add("icon_bldg_T4a", 192, 1.06, ed07c.build_t4a, samples=32, tilted=False, ls=0.85)
    add("T4b_idle", 192, 1.0, ed07c.build_t4b, samples=36, em=True, ls=0.8)
    add("icon_bldg_T4b", 192, 1.06, ed07c.build_t4b, samples=32, tilted=False, ls=0.85)
    add("T8_idle", 192, 1.0, ek.build_t8_passthrough_wall, samples=36, em=True, ls=0.8)
    add("icon_bldg_T8", 192, 1.06, ek.build_t8_passthrough_wall, samples=32, tilted=False, ls=0.85)

    for wid, wfn in (("T5", ed07c.build_t5), ("T9", ed07c.build_t9)):
        add(f"{wid}_idle", 384, 2.0, lambda p, c, fn=wfn: fn(p, c, True, False), samples=40, em=True, ls=1.0)
        add(f"{wid}_top", 384, 2.0, lambda p, c, fn=wfn: fn(p, c, False, True), samples=34, em=False, ls=1.0)
        add(f"icon_bldg_{wid}", 192, 2.10, lambda p, c, fn=wfn: fn(p, c, True, True), samples=32, tilted=False, ls=1.0)

    for wid in ("T6b", "T7b", "T10b"):
        add(f"{wid}_idle", 384, 2.0, lambda p, c, b=wid: ek.build_wall_2x2(b, p, c), samples=40, em=True, ls=1.0)
        add(f"icon_bldg_{wid}", 192, 2.10, lambda p, c, b=wid: ek.build_wall_2x2(b, p, c), samples=32, tilted=False, ls=1.0)

    add("T11_idle", 576, 3.0, lambda p, c: ed07c.build_t11(p, c, False), samples=42, em=False, ls=1.25)
    add("T11_active", 576, 3.0, lambda p, c: ed07c.build_t11(p, c, True), samples=44, em=True, ls=1.25)
    add("icon_bldg_T11", 192, 3.12, lambda p, c: ed07c.build_t11(p, c, True), samples=32, tilted=False, ls=1.25)

    # --- NC-08b: Turrets W2, W4..W9 ---
    add("W2_idle", 192, 1.0, ek.build_w2_ammo_relay, samples=36, em=True, ls=0.8)
    add("icon_bldg_W2", 192, 1.06, ek.build_w2_ammo_relay, samples=32, tilted=False, ls=0.85)
    w_turrets = [
        ("W4", 2, 1, 216, 1.15, ed07c.build_w4_turret),
        ("W5", 2, 2, 216, 1.15, ed07c.build_w5_turret),
        ("W6", 2, 2, 216, 1.15, ed07c.build_w6_turret),
        ("W7", 2, 2, 216, 1.15, ed07c.build_w7_turret),
        ("W8", 2, 3, 216, 1.15, ed07c.build_w8_turret),
        ("W9", 3, 3, 336, 1.75, ed07c.build_w9_turret),
    ]
    for wid, tiles, tier, trpx, tosc, tfn in w_turrets:
        rpx = tiles * 192
        osc = float(tiles)
        ls = 1.0 if tiles == 2 else 1.25
        add(f"{wid}_idle", rpx, osc, lambda p, c, b=wid, ts=tiles, tr=tier: ed07c.build_w_base(b, ts, tr, p, c), samples=42, em=True, ls=ls)
        add(f"{wid}_turret", trpx, tosc, tfn, samples=40, em=False, ls=0.9 if tiles == 2 else 1.1)
        add(f"icon_bldg_{wid}", 192, osc + 0.14, lambda p, c, b=wid, ts=tiles, tr=tier, fn=tfn: (ed07c.build_w_base(b, ts, tr, p, c), fn(p, c)), samples=32, tilted=False, ls=ls)

    # --- NC-08b: Command / Robot Bays R1, R3, R4, R5, R6 ---
    r_specs = [
        ("R1", 2, ed07c.build_r1),
        ("R3", 3, ed07c.build_r3),
        ("R4", 3, ed07c.build_r4),
        ("R5", 2, ed07c.build_r5),
        ("R6", 4, ed07c.build_r6),
    ]
    for rid, tiles, rfn in r_specs:
        rpx = tiles * 192
        osc = float(tiles)
        ls = 1.0 if tiles == 2 else (1.25 if tiles == 3 else 1.45)
        add(f"{rid}_idle", rpx, osc, lambda p, c, fn=rfn: fn(p, c, False), samples=40, em=False, ls=ls)
        add(f"{rid}_active", rpx, osc, lambda p, c, fn=rfn: fn(p, c, True), samples=44, em=True, ls=ls)
        add(f"icon_bldg_{rid}", 192, osc + 0.12, lambda p, c, fn=rfn: fn(p, c, True), samples=32, tilted=False, ls=ls)

    return jobs


def _batch_job_prefixes(batch: str) -> tuple[set[str], bool]:
    """Returns exact building job prefixes for nc08a / nc08b, plus include_nc09 bool."""
    nc08a_bids = {
        "K4", "K5", "K7", "K8", "K9",
        "D2b", "D3", "D4", "D5", "D6", "D7", "D8",
        "V2", "V3", "V7", "V8a", "V10", "V11", "V12", "V13", "V14",
    }
    nc08b_bids = {
        "M3", "M4", "M5", "M6", "M7", "M8", "M9", "M10", "M11", "M12", "M13", "M14", "M15", "M16",
        "T1a", "T3", "T4a", "T4b", "T5", "T6a", "T6b", "T7a", "T7b", "T8", "T9", "T10a", "T10b", "T11",
        "W2", "W4", "W5", "W6", "W7", "W8", "W9",
        "R1", "R3", "R4", "R5", "R6",
    }
    if batch == "nc08a":
        return nc08a_bids, False
    if batch == "nc08b":
        return nc08b_bids, False
    if batch == "nc09":
        return set(), True
    return nc08a_bids | nc08b_bids, True


def _remaining_resources() -> list[str]:
    rdata = json.loads((DATA_DIR / "resources.json").read_text(encoding="utf-8"))
    return [r["id"] for r in rdata["resources"] if r["id"] not in GATE_B_RESOURCES]


def render_batch(batch: str, *, resume: bool = True, only_bids: set[str] | None = None) -> float:
    _ensure_cache_gdignore()
    t_total = time.perf_counter()

    setup_env.clear_scene()
    backend = setup_env.configure_cycles(samples=40, res_x=192, res_y=192, use_denoise=True)
    scene = bpy.context.scene
    scene.cycles.pixel_filter_type = "BOX"
    scene.cycles.filter_width = 0.60
    for n in scene.world.node_tree.nodes:
        if n.type == "BACKGROUND":
            n.inputs["Color"].default_value = (0.34, 0.40, 0.46, 1.0)
            n.inputs["Strength"].default_value = 0.72
    scene.view_settings.exposure = 0.25

    ortho_cam = setup_env.add_ortho_camera(ortho_scale=1.0)
    icon_cam = setup_env.add_tilted_icon_camera(ortho_scale=0.92)
    scene.camera = ortho_cam
    rig_lights = gb._setup_nordic_lights(scale=1.0)
    pal = nm.get_nordic_palette()

    build_col = bpy.data.collections.new("BuildRoot")
    scene.collection.children.link(build_col)

    def run_job(name: str, res: int, oscale: float, bfn, *, samples: int = 36, em: bool = False, tilted: bool = False, ls: float = 1.0) -> None:
        out_png = CACHE_DIR / f"{name}.png"
        em_png = CACHE_DIR / f"{name}_emissive.png"
        if resume and out_png.exists() and (not em or em_png.exists()):
            return
        t0 = time.perf_counter()
        rc._clear_build_root(build_col)
        scene.render.resolution_x = res
        scene.render.resolution_y = res
        scene.cycles.samples = samples
        cam = icon_cam if tilted else ortho_cam
        cam.data.ortho_scale = oscale
        scene.camera = cam
        gb._scale_nordic_lights(rig_lights, ls)
        bfn(pal, build_col)
        setup_env.render_to_file(str(out_png))
        if em:
            rc._render_emissive_clean(str(em_png), build_col, pal["holdout"], rig_lights, samples=16)
        print(f"[V6-C RENDER] {name:<30} ({res:3d}px, {backend}) {time.perf_counter() - t0:.2f}s")

    bids, do_nc09 = _batch_job_prefixes(batch)
    if only_bids is not None:
        bids = bids & only_bids
    if bids:
        all_jobs = _all_building_jobs(pal, build_col)
        for jname, (res, oscale, fn, samples, em, tilted, ls) in all_jobs.items():
            # Match building prefix
            if jname.startswith("icon_bldg_"):
                bid = jname[len("icon_bldg_"):]
            else:
                bid = jname.split("_", 1)[0]
            if bid in bids:
                run_job(jname, res, oscale, fn, samples=samples, em=em, tilted=tilted, ls=ls)

    if do_nc09:
        # 1. 16 remaining units (3x supersample -> exact MANIFEST size_px)
        for uid, px_sz in REMAINING_UNITS_16.items():
            r_res = max(96, px_sz * 3)
            oscale = max(0.55, (px_sz / 64.0) * 1.05)
            ls = max(0.65, min(1.35, oscale * 0.85))
            run_job(f"unit_{uid}", r_res, oscale, lambda p, c, u=uid: ed08._build_unit(u, p, c), samples=40, em=True, ls=ls)

        # 2. 7 cluster deposits (64x64 transparent 3D dioramas)
        for did in CLUSTER_DEPOSITS_7:
            run_job(f"deposit_{did}", 192, 0.96, lambda p, c, d=did: ed04.build_cluster_deposit(d, p, c), samples=36, em=False, ls=0.8)

        # 3. 46 remaining resource icons (3/4 tilted)
        for rid in _remaining_resources():
            if rid in EAR_DEPOSIT_ICONS:
                fn = lambda p, c, r=rid: ed04.build_earthy_icon(r, p, c)
            else:
                fn = lambda p, c, r=rid: ed08._build_res_icon(r, p, c)
            run_job(f"icon_res_{rid}", 192, 0.94, fn, samples=32, tilted=True, ls=0.85)

    elapsed = time.perf_counter() - t_total
    print(f"[V6-C RENDER] Batch '{batch}' finished in {elapsed:.2f}s")
    return elapsed


# ---------------------------------------------------------------------------
# Postprocess + Silhouette & Palette Verification
# ---------------------------------------------------------------------------
def _requantize_legacy_overlay(path: Path) -> Path | None:
    if not path.exists():
        return None
    legacy_remap = {
        (18, 21, 25): npal.hex_to_rgb("#1A2129"),
        (47, 52, 58): npal.hex_to_rgb("#4E5B69"),
        (201, 91, 78): npal.hex_to_rgb("#C85E54"),
        (240, 192, 90): npal.hex_to_rgb("#F5C270"),
    }
    im = Image.open(path).convert("RGBA")
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a < 128:
                px[x, y] = (0, 0, 0, 0)
            else:
                nr, ng, nb = legacy_remap.get((r, g, b), npal.nearest_rgb(r, g, b, npal.PALETTE_RGB))
                px[x, y] = (nr, ng, nb, 255)
    return ps6.save_pixel_png(im, path)


def postprocess_batch(batch: str) -> list[Path]:
    written: list[Path] = []
    bids, do_nc09 = _batch_job_prefixes(batch)

    def load(name: str) -> Image.Image:
        return Image.open(CACHE_DIR / f"{name}.png").convert("RGBA")

    # Per-asset tone overrides so #C8D4DC <= 22% while preserving 4-tier Nordic Slate contrast
    tone_ov: dict[str, tuple[float, float]] = {
        "K9_top": (0.92, 1.04),
        "D6_top": (0.92, 1.04),
        "D8_top": (0.80, 1.10),
        "M15_top": (0.80, 1.10),
        "T5_top": (0.84, 1.08),
        "T10b_idle": (0.84, 1.08),
        "T11_active": (0.92, 1.04),
        "V13_t_l": (0.94, 1.02),
        "V12_dock": (0.94, 1.02),
        "unit_drone_fighter": (0.84, 1.08),
        "unit_gunship_t3": (0.86, 1.06),
    }

    def proc(
        raw_name: str,
        dst_path: Path,
        size: tuple[int, int],
        *,
        outline: bool = True,
        nw_bevel: bool = True,
        em_name: str | None = None,
        em_dst: Path | None = None,
        em_extra: Path | None = None,
        em_tint: str | None = None,
        contrast: float = 1.10,
        brightness: float | None = None,
        gamma: float | None = None,
    ) -> Image.Image:
        b_def, g_def = tone_ov.get(raw_name, (1.02, 0.96))
        b_val = b_def if brightness is None else brightness
        g_val = g_def if gamma is None else gamma
        im = ps6.quantize_nordic_pixel_art(
            load(raw_name), size,
            outline=outline, nw_bevel=nw_bevel,
            contrast=contrast, brightness=b_val, gamma=g_val,
        )
        written.append(ps6.save_pixel_png(im, dst_path))
        if em_name and em_dst and (CACHE_DIR / f"{em_name}.png").exists():
            em = ps6.quantize_nordic_emissive(load(em_name), im, size, max_pct=4.4, luma_threshold=36, tint_hex=em_tint)
            written.append(ps6.save_pixel_png(em, em_dst))
            if em_extra is not None:
                written.append(ps6.save_pixel_png(em, em_extra))
        return im

    def save_topdown_icon(bid: str, extra_layers: list[str] | None = None) -> None:
        layers = [load(f"{bid}_idle")]
        for lname in (extra_layers or []):
            if (CACHE_DIR / f"{lname}.png").exists():
                layers.append(load(lname))
        b_ic, g_ic = tone_ov.get(f"{bid}_idle", (1.02, 0.96))
        ic_im = ps6.quantize_topdown_icon_64(layers, contrast=1.12, brightness=b_ic, gamma=g_ic)
        written.append(ps6.save_pixel_png(ic_im, ICON_BLDG_DIR / f"{bid}.png"))

    if "K4" in bids:
        # NC-08a
        for kid, tiles, em_hex in (("K4", 2, "#EB9C49"), ("K5", 2, "#83C2BA"), ("K7", 2, "#86C3DE"), ("K8", 3, "#83C2BA"), ("K9", 3, "#F5C270")):
            sz = (tiles * 64, tiles * 64)
            proc(f"{kid}_idle", BLDG_DIR / f"{kid}_idle.png", sz, em_name=f"{kid}_idle_emissive", em_dst=BLDG_DIR / f"{kid}_emissive.png", em_tint=em_hex)
            proc(f"{kid}_top", BLDG_DIR / f"{kid}_top.png", sz)
            save_topdown_icon(kid, [f"{kid}_top"])

        for did, sz, em_hex in (("D2b", (128, 128), "#EB9C49"), ("D3", (128, 128), "#83C2BA"), ("D4", (64, 64), "#F5C270")):
            proc(f"{did}_idle", BLDG_DIR / f"{did}_idle.png", sz, em_name=f"{did}_idle_emissive", em_dst=BLDG_DIR / f"{did}_emissive.png", em_tint=em_hex)
            save_topdown_icon(did)

        for did, tiles, em_hex in (("D5", 2, "#83C2BA"), ("D6", 3, "#EB9C49"), ("D7", 3, "#86C3DE"), ("D8", 4, "#F5C270")):
            sz = (tiles * 64, tiles * 64)
            proc(f"{did}_idle", BLDG_DIR / f"{did}_idle.png", sz)
            proc(f"{did}_active", BLDG_DIR / f"{did}_active.png", sz, em_name=f"{did}_active_emissive", em_dst=BLDG_DIR / f"{did}_emissive.png", em_tint=em_hex)
            proc(f"{did}_top", BLDG_DIR / f"{did}_top.png", sz)
            save_topdown_icon(did, [f"{did}_top"])
        p_d6g = _requantize_legacy_overlay(BLDG_DIR / "D6_fill_gauge.png")
        if p_d6g:
            written.append(p_d6g)

        for bid, sz, em_hex in (("V2", (128, 128), "#83C2BA"), ("V7", (64, 64), "#E8A080"), ("V10", (128, 128), "#86C3DE"), ("V14", (192, 192), "#EB9C49")):
            proc(f"{bid}_idle", BLDG_DIR / f"{bid}_idle.png", sz, em_name=f"{bid}_idle_emissive", em_dst=BLDG_DIR / f"{bid}_emissive.png", em_tint=em_hex)
            save_topdown_icon(bid)

        proc("V11_idle", BLDG_DIR / "V11_idle.png", (64, 64))
        proc("V11_active", BLDG_DIR / "V11_active.png", (64, 64), em_name="V11_active_emissive", em_dst=BLDG_DIR / "V11_emissive.png", em_tint="#C85E54")
        save_topdown_icon("V11")

        for vbid, em_hex in (("V3", "#EB9C49"), ("V12", "#4A8CAD")):
            for sh in SHAPES:
                suf = SHAPE_SUFFIX[sh]
                extra = (BLDG_DIR / f"{vbid}_emissive.png") if sh == "straight" else None
                proc(
                    f"{vbid}_{suf}", BLDG_DIR / f"{vbid}_{suf}.png", (64, 64),
                    outline=False, nw_bevel=False,
                    em_name=f"{vbid}_{suf}_emissive",
                    em_dst=BLDG_DIR / f"{vbid}_{suf}_emissive.png",
                    em_extra=extra,
                    em_tint=em_hex, contrast=1.10, brightness=1.02, gamma=0.96,
                )
                frames = [
                    ps6.quantize_nordic_pixel_art(load(f"{vbid}_tread_{sh}_f{fr}"), (64, 64), outline=False, nw_bevel=False, contrast=1.10, brightness=1.02, gamma=0.96)
                    for fr in range(8)
                ]
                written.append(ps6.save_pixel_png(ps6.build_strip_8f(frames, 64), BLDG_DIR / f"{vbid}_tread_{sh}.png"))
                if sh == "straight":
                    written.append(ps6.save_pixel_png(frames[0], BLDG_DIR / f"{vbid}_tread.png"))
            proc(f"{vbid}_dock", BLDG_DIR / f"{vbid}_dock.png", (64, 64), outline=False, nw_bevel=False)
            save_topdown_icon(vbid, [f"{vbid}_tread_straight_f0"])

        for pbid, em_hex in (("V8a", "#E8A080"), ("V13", "#86C3DE")):
            for sh in SHAPES:
                suf = SHAPE_SUFFIX[sh]
                proc(
                    f"{pbid}_{suf}", BLDG_DIR / f"{pbid}_{suf}.png", (64, 64),
                    outline=False, nw_bevel=False,
                    em_name=f"{pbid}_{suf}_emissive" if sh == "straight" else None,
                    em_dst=BLDG_DIR / f"{pbid}_emissive.png" if sh == "straight" else None,
                    em_tint=em_hex, contrast=1.10,
                )
            save_topdown_icon(pbid)

    if "M3" in bids:
        # NC-08b
        m_post = [
            ("M3", 2, True, False, "#EB9C49"), ("M4", 3, False, True, "#83C2BA"),
            ("M5", 2, True, False, "#F5C270"), ("M6", 2, False, True, "#86C3DE"),
            ("M7", 2, True, False, "#83C2BA"), ("M8", 3, True, False, "#EB9C49"),
            ("M9", 2, False, False, "#F5C270"), ("M10", 2, False, False, "#83C2BA"),
            ("M11", 2, False, True, "#EB9C49"), ("M12", 2, True, True, "#86C3DE"),
            ("M13", 3, True, False, "#F5C270"), ("M14", 3, True, False, "#83C2BA"),
            ("M15", 3, True, True, "#EB9C49"), ("M16", 3, True, False, "#86C3DE"),
        ]
        for mid, tiles, has_act, has_top, em_hex in m_post:
            sz = (tiles * 64, tiles * 64)
            if has_act:
                proc(f"{mid}_idle", BLDG_DIR / f"{mid}_idle.png", sz)
                proc(f"{mid}_active", BLDG_DIR / f"{mid}_active.png", sz, em_name=f"{mid}_active_emissive", em_dst=BLDG_DIR / f"{mid}_emissive.png", em_tint=em_hex)
            else:
                proc(f"{mid}_idle", BLDG_DIR / f"{mid}_idle.png", sz, em_name=f"{mid}_idle_emissive", em_dst=BLDG_DIR / f"{mid}_emissive.png", em_tint=em_hex)
            if has_top:
                proc(f"{mid}_top", BLDG_DIR / f"{mid}_top.png", sz)
            save_topdown_icon(mid, [f"{mid}_top"] if has_top else None)
        p_m8g = _requantize_legacy_overlay(BLDG_DIR / "M8_fill_gauge.png")
        if p_m8g:
            written.append(p_m8g)

        for wid, em_hex in (("T1a", "#EB9C49"), ("T3", "#E8A080"), ("T6a", "#83C2BA"), ("T7a", "#86C3DE"), ("T10a", "#F5C270")):
            proc(f"{wid}_idle", BLDG_DIR / f"{wid}_idle.png", (64, 64), em_name=f"{wid}_idle_emissive", em_dst=BLDG_DIR / f"{wid}_emissive.png", em_tint=em_hex)
            tiles_a = [
                ps6.quantize_nordic_pixel_art(load(f"{wid}_mask_{m}"), (64, 64), outline=False, nw_bevel=False, contrast=1.10, brightness=1.02, gamma=0.96)
                for m in range(16)
            ]
            written.append(ps6.save_pixel_png(ps6.build_atlas_4x4(tiles_a, 64), BLDG_DIR / f"{wid}_atlas.png"))
            save_topdown_icon(wid)

        for wid, em_hex in (("T4a", "#EB9C49"), ("T4b", "#C85E54"), ("T8", "#86C3DE")):
            proc(f"{wid}_idle", BLDG_DIR / f"{wid}_idle.png", (64, 64), em_name=f"{wid}_idle_emissive", em_dst=BLDG_DIR / f"{wid}_emissive.png", em_tint=em_hex)
            save_topdown_icon(wid)

        for wid, em_hex in (("T5", "#83C2BA"), ("T9", "#B0B8E3")):
            proc(f"{wid}_idle", BLDG_DIR / f"{wid}_idle.png", (128, 128), em_name=f"{wid}_idle_emissive", em_dst=BLDG_DIR / f"{wid}_emissive.png", em_tint=em_hex)
            proc(f"{wid}_top", BLDG_DIR / f"{wid}_top.png", (128, 128))
            save_topdown_icon(wid, [f"{wid}_top"])

        for wid, em_hex in (("T6b", "#83C2BA"), ("T7b", "#B0B8E3"), ("T10b", "#F5C270")):
            proc(f"{wid}_idle", BLDG_DIR / f"{wid}_idle.png", (128, 128), em_name=f"{wid}_idle_emissive", em_dst=BLDG_DIR / f"{wid}_emissive.png", em_tint=em_hex)
            save_topdown_icon(wid)

        proc("T11_idle", BLDG_DIR / "T11_idle.png", (192, 192))
        proc("T11_active", BLDG_DIR / "T11_active.png", (192, 192), em_name="T11_active_emissive", em_dst=BLDG_DIR / "T11_emissive.png", em_tint="#83C2BA")
        save_topdown_icon("T11")

        # W2 (NO turret!) + W4..W9
        proc("W2_idle", BLDG_DIR / "W2_idle.png", (64, 64), em_name="W2_idle_emissive", em_dst=BLDG_DIR / "W2_emissive.png", em_tint="#EB9C49")
        save_topdown_icon("W2")
        for stale in (BLDG_DIR / "W2_turret.png", BLDG_DIR / "W2_turret.png.import"):
            stale.unlink(missing_ok=True)

        for wid, bsz, tsz in (("W4", 128, 72), ("W5", 128, 72), ("W6", 128, 72), ("W7", 128, 72), ("W8", 128, 72), ("W9", 192, 112)):
            proc(f"{wid}_idle", BLDG_DIR / f"{wid}_idle.png", (bsz, bsz), em_name=f"{wid}_idle_emissive", em_dst=BLDG_DIR / f"{wid}_emissive.png", em_tint="#C85E54")
            proc(f"{wid}_turret", BLDG_DIR / f"{wid}_turret.png", (tsz, tsz))
            save_topdown_icon(wid, [f"{wid}_turret"])

        for rid, tiles, em_hex in (("R1", 2, "#83C2BA"), ("R3", 3, "#86C3DE"), ("R4", 3, "#EB9C49"), ("R5", 2, "#83C2BA"), ("R6", 4, "#86C3DE")):
            sz = (tiles * 64, tiles * 64)
            proc(f"{rid}_idle", BLDG_DIR / f"{rid}_idle.png", sz)
            proc(f"{rid}_active", BLDG_DIR / f"{rid}_active.png", sz, em_name=f"{rid}_active_emissive", em_dst=BLDG_DIR / f"{rid}_emissive.png", em_tint=em_hex)
            save_topdown_icon(rid)

    if do_nc09:
        # 16 remaining units
        for uid, px_sz in REMAINING_UNITS_16.items():
            tint = "#86C3DE" if not uid.endswith(("ground", "scout", "air", "juggernaut")) else "#C85E54"
            proc(f"unit_{uid}", UNITS_DIR / f"{uid}.png", (px_sz, px_sz), em_name=f"unit_{uid}_emissive", em_dst=UNITS_DIR / f"{uid}_emissive.png", em_tint=tint)

        # 7 cluster deposits
        for did in CLUSTER_DEPOSITS_7:
            proc(f"deposit_{did}", TILES_DIR / f"deposit_{did}.png", (64, 64), outline=True, nw_bevel=True, contrast=1.12)

        # 46 remaining resource icons (64x64 + 32x32 _belt)
        pale_belt_tone = {
            "battery": (0.84, 1.06),
            "sand": (0.84, 1.06),
            "salt": (0.84, 1.06),
            "fabric": (0.84, 1.06),
            "tin_ore": (0.84, 1.06),
            "concrete": (0.84, 1.06),
            "cement": (0.84, 1.06),
            "tin_ingot": (0.80, 1.08),
            "limestone": (0.88, 1.04),
            "plastic": (0.88, 1.04),
            "liquid_fuel": (0.90, 1.03),
            "lava": (0.90, 1.03),
        }
        for rid in _remaining_resources():
            proc(f"icon_res_{rid}", ICON_RES_DIR / f"{rid}.png", (64, 64), contrast=1.12)
            bb, gg = pale_belt_tone.get(rid, (1.02, 0.96))
            belt_im = ps6.quantize_belt_item_32(load(f"icon_res_{rid}"), contrast=1.12, brightness=bb, gamma=gg)
            written.append(ps6.save_pixel_png(belt_im, ICON_RES_DIR / f"{rid}_belt.png"))

    return written


def check_hero_silhouettes() -> dict[str, float]:
    """Verify Anti-Clone Test 1 fill ratio [0.42..0.92] across ALL C, K, M, D, W, R buildings."""
    mdata = json.loads((ASSETS_DIR / "MANIFEST.json").read_text(encoding="utf-8"))
    bad: list[tuple[str, float]] = []
    ratios: dict[str, float] = {}
    for b in mdata["buildings"]:
        bid = b["building_id"]
        if bid[0] not in ("C", "K", "M", "D", "W", "R"):
            continue
        p = BLDG_DIR / f"{bid}_idle.png"
        if not p.exists():
            continue
        with Image.open(p) as im:
            r = round(ps6.opaque_fill_ratio(im), 3)
            ratios[bid] = r
            if not (0.42 <= r <= 0.92):
                bad.append((bid, r))
    if bad:
        print("[SILHOUETTE WARN/ERR]", bad)
    assert not bad, f"Hero silhouettes out of [0.42..0.92]: {bad}"
    return ratios


# ---------------------------------------------------------------------------
# Contact Sheets (#1: 81/81 Buildings | #2: World, Terrain, Deposits, Props, Units, Icons)
# ---------------------------------------------------------------------------
def build_buildings_81_sheet() -> Path:
    SHEET_81.parent.mkdir(parents=True, exist_ok=True)
    mdata = json.loads((ASSETS_DIR / "MANIFEST.json").read_text(encoding="utf-8"))
    bids = [b["building_id"] for b in mdata["buildings"]]

    W, H = 2160, 1480
    bg = npal.hex_to_rgb("#171E26")
    panel = npal.hex_to_rgb("#222B34")
    copper = npal.hex_to_rgb("#C87654")
    text_p = npal.hex_to_rgb("#E8EEF2")
    text_m = npal.hex_to_rgb("#B8C5CE")
    border = npal.hex_to_rgb("#384757")

    sheet = Image.new("RGBA", (W, H), (*bg, 255))
    draw = ImageDraw.Draw(sheet)
    font_path = r"c:/MInd/assets/fonts/BeVietnamPro-SemiBold.ttf"
    f_hdr = ImageFont.truetype(font_path, 18) if os.path.exists(font_path) else ImageFont.load_default()
    f_lbl = ImageFont.truetype(font_path, 11) if os.path.exists(font_path) else ImageFont.load_default()

    draw.rectangle([0, 0, W, 46], fill=(*npal.hex_to_rgb("#0C1015"), 255))
    draw.line([(0, 46), (W, 46)], fill=(*copper, 255), width=2)
    draw.text((16, 12), "MInd v6.0 CONTACT SHEET #1 — ALL 81/81 NORDIC CLOCKWORK BUILDINGS (SPRITE + 64x64 UI ICON)", fill=(*text_p, 255), font=f_hdr)

    turf = Image.open(TILES_DIR / "biome_plains_forest_a.png").convert("RGBA")
    cols = 11
    cell_w, cell_h = 190, 170
    ox, oy = 32, 64

    for idx, bid in enumerate(bids):
        gx, gy = idx % cols, idx // cols
        px = ox + gx * cell_w
        py = oy + gy * cell_h
        draw.rectangle([px, py, px + cell_w - 8, py + cell_h - 8], fill=(*panel, 255), outline=(*border, 255), width=1)

        # Composite sprite fit to 112x112 preview over Nordic turf
        prev = Image.new("RGBA", (112, 112), (0, 0, 0, 0))
        for ty in range(2):
            for tx in range(2):
                prev.paste(turf, (tx * 64, ty * 64))
        act_p = BLDG_DIR / f"{bid}_active.png"
        idle_p = BLDG_DIR / f"{bid}_idle.png"
        base_im = Image.open(act_p if act_p.exists() else idle_p).convert("RGBA").copy()
        top_p = BLDG_DIR / f"{bid}_top.png"
        if top_p.exists():
            base_im.alpha_composite(Image.open(top_p).convert("RGBA"))
        tur_p = BLDG_DIR / f"{bid}_turret.png"
        if tur_p.exists():
            tur_im = Image.open(tur_p).convert("RGBA")
            base_im.alpha_composite(tur_im, ((base_im.width - tur_im.width) // 2, (base_im.height - tur_im.height) // 2))
        if base_im.width > 112:
            scale = 112 / float(base_im.width)
            base_im = base_im.resize((112, max(1, int(round(base_im.height * scale)))), Image.Resampling.NEAREST)
        sx = (112 - base_im.width) // 2
        sy = (112 - base_im.height) // 2
        prev.alpha_composite(base_im, (sx, sy))
        sheet.alpha_composite(prev, (px + 6, py + 24))

        # 64x64 UI Icon thumbnail right beside sprite
        ic_p = ICON_BLDG_DIR / f"{bid}.png"
        if ic_p.exists():
            ic = Image.open(ic_p).convert("RGBA").resize((54, 54), Image.Resampling.NEAREST)
            draw.rectangle([px + 122, py + 24, px + 178, py + 80], fill=(*npal.hex_to_rgb("#121820"), 255), outline=(*copper, 255), width=1)
            sheet.alpha_composite(ic, (px + 123, py + 25))

        draw.text((px + 8, py + 4), f"{bid} ({base_im.width}px)", fill=(*text_p, 255), font=f_lbl)
        draw.text((px + 8, py + 142), "sprite + icon", fill=(*text_m, 255), font=f_lbl)

    sheet.save(SHEET_81)
    print(f"[SHEET #1] Saved 81/81 Buildings Contact Sheet -> {SHEET_81}")
    return SHEET_81


def build_world_units_sheet() -> Path:
    SHEET_WORLD.parent.mkdir(parents=True, exist_ok=True)
    rdata = json.loads((DATA_DIR / "resources.json").read_text(encoding="utf-8"))
    rids = [r["id"] for r in rdata["resources"]]
    all_units = ["player_drone"] + list(REMAINING_UNITS_16.keys())
    all_deposits = [
        "stone", "clay", "sand", "limestone", "coal", "iron_ore", "copper_ore",
        "tin_ore", "lead_ore", "salt", "sulfur", "wood", "plant_fiber", "resin",
        "seeds", "algae", "ice", "crude_oil", "natural_gas",
    ]
    all_biomes = [
        "plains_forest", "rocky_hills", "desert_salt_flats",
        "swamp_wetlands", "volcanic_belt", "polar_tundra",
    ]

    W, H = 2000, 1420
    bg = npal.hex_to_rgb("#171E26")
    panel = npal.hex_to_rgb("#222B34")
    copper = npal.hex_to_rgb("#C87654")
    text_p = npal.hex_to_rgb("#E8EEF2")
    text_m = npal.hex_to_rgb("#B8C5CE")
    border = npal.hex_to_rgb("#384757")

    sheet = Image.new("RGBA", (W, H), (*bg, 255))
    draw = ImageDraw.Draw(sheet)
    font_path = r"c:/MInd/assets/fonts/BeVietnamPro-SemiBold.ttf"
    f_hdr = ImageFont.truetype(font_path, 18) if os.path.exists(font_path) else ImageFont.load_default()
    f_lbl = ImageFont.truetype(font_path, 11) if os.path.exists(font_path) else ImageFont.load_default()

    draw.rectangle([0, 0, W, 46], fill=(*npal.hex_to_rgb("#0C1015"), 255))
    draw.line([(0, 46), (W, 46)], fill=(*copper, 255), width=2)
    draw.text((16, 12), "MInd v6.0 CONTACT SHEET #2 — 17 UNITS, 19 ORES, 18 BIOME PROPS, BIOMES & 54 RESOURCE ICONS", fill=(*text_p, 255), font=f_hdr)

    turf = Image.open(TILES_DIR / "biome_plains_forest_a.png").convert("RGBA")

    # Panel 1: 17/17 Units
    draw.rectangle([16, 60, 1984, 340], fill=(*panel, 255), outline=(*border, 255), width=2)
    draw.text((28, 68), "1. 17/17 NORDIC UNITS (2x SCALE: PLAYER DRONE + 8 ROBOTS + 8 ENEMIES)", fill=(*copper, 255), font=f_lbl)
    for i, uid in enumerate(all_units):
        px = 28 + i * 114
        py = 96
        uim = Image.open(UNITS_DIR / f"{uid}.png").convert("RGBA")
        # Fit into 96x96 cell (scale down only if boss_juggernaut 144px)
        box = Image.new("RGBA", (96, 96), (*npal.hex_to_rgb("#121820"), 255))
        box.alpha_composite(turf.resize((96, 96), Image.Resampling.NEAREST))
        disp = uim.resize((96, 96), Image.Resampling.NEAREST) if uim.width > 96 else uim
        box.alpha_composite(disp, ((96 - disp.width) // 2, (96 - disp.height) // 2))
        sheet.alpha_composite(box, (px, py))
        draw.text((px, py + 102), uid[:14], fill=(*text_p, 255), font=f_lbl)
        draw.text((px, py + 116), f"{uim.width}x{uim.height}", fill=(*text_m, 255), font=f_lbl)

    # Panel 2: 19/19 Deposits
    draw.rectangle([16, 354, 1984, 494], fill=(*panel, 255), outline=(*border, 255), width=2)
    draw.text((28, 362), "2. 19/19 ORE DEPOSITS (12 SEAMLESS MINERAL BEDS + 7 CLUSTER DEPOSITS, 64x64)", fill=(*copper, 255), font=f_lbl)
    for i, did in enumerate(all_deposits):
        px = 28 + i * 102
        py = 388
        dim = Image.open(TILES_DIR / f"deposit_{did}.png").convert("RGBA")
        bg_c = turf.copy()
        bg_c.alpha_composite(dim)
        sheet.alpha_composite(bg_c, (px, py))
        draw.text((px, py + 68), did[:12], fill=(*text_m, 255), font=f_lbl)

    # Panel 3: 6 Biomes + Water/Lava + 18 Biome Props
    draw.rectangle([16, 508, 1984, 720], fill=(*panel, 255), outline=(*border, 255), width=2)
    draw.text((28, 516), "3. 6 NORDIC BIOMES + 18 BIOME PROPS (prop_<biome>_{a,b,c}.png) + WATER/LAVA/GRAVEL", fill=(*copper, 255), font=f_lbl)
    for bi, bid in enumerate(all_biomes):
        bx = 28 + bi * 282
        by = 544
        bt = Image.open(TILES_DIR / f"biome_{bid}_a.png").convert("RGBA")
        sheet.alpha_composite(bt, (bx, by))
        for vi, sfx in enumerate(("a", "b", "c")):
            pr = Image.open(TILES_DIR / f"prop_{bid}_{sfx}.png").convert("RGBA")
            tile = bt.copy()
            tile.alpha_composite(pr)
            sheet.alpha_composite(tile, (bx + (vi + 1) * 66, by))
        draw.text((bx, by + 68), f"{bid} (tile + a,b,c props)", fill=(*text_p, 255), font=f_lbl)
    for li, (lbl, fn) in enumerate((("water", "water_deep.png"), ("lava", "lava_deep.png"), ("gravel", "gravel_road.png"))):
        lx = 1730 + li * 78
        ly = 544
        sheet.alpha_composite(Image.open(TILES_DIR / fn).convert("RGBA"), (lx, ly))
        draw.text((lx + 8, ly + 68), lbl, fill=(*text_m, 255), font=f_lbl)

    # Panel 4: 54/54 Resource Icons (64x64 + 28x28 _belt)
    draw.rectangle([16, 734, 1984, 1404], fill=(*panel, 255), outline=(*border, 255), width=2)
    draw.text((28, 742), "4. ALL 54/54 RESOURCE ICONS (64x64 UI + 32x32 BELT)", fill=(*copper, 255), font=f_lbl)
    cols = 14
    for i, rid in enumerate(rids):
        gx, gy = i % cols, i // cols
        px = 28 + gx * 139
        py = 772 + gy * 150
        draw.rectangle([px, py, px + 130, py + 138], fill=(*npal.hex_to_rgb("#121820"), 255), outline=(*border, 255))
        ic = Image.open(ICON_RES_DIR / f"{rid}.png").convert("RGBA")
        bl = Image.open(ICON_RES_DIR / f"{rid}_belt.png").convert("RGBA")
        sheet.alpha_composite(ic, (px + 10, py + 12))
        sheet.alpha_composite(bl, (px + 84, py + 32))
        draw.text((px + 8, py + 94), rid[:16], fill=(*text_p, 255), font=f_lbl)

    sheet.save(SHEET_WORLD)
    print(f"[SHEET #2] Saved World/Units/Icons Contact Sheet -> {SHEET_WORLD}")
    return SHEET_WORLD


def main() -> None:
    parser = argparse.ArgumentParser(description="Nordic v6.0 Gate C Driver")
    parser.add_argument("--batch", choices=("nc08a", "nc08b", "nc09", "all"), default="all")
    parser.add_argument("--all", action="store_true", help="Alias for --batch all")
    parser.add_argument("--only", type=str, default="", help="Comma-separated building IDs to re-render")
    parser.add_argument("--render-only", action="store_true")
    parser.add_argument("--skip-render", action="store_true")
    parser.add_argument("--no-resume", action="store_true")
    parser.add_argument("--sheets-only", action="store_true")
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    args = parser.parse_args(argv)
    batch = "all" if args.all else args.batch
    only_bids = {s.strip() for s in args.only.split(",") if s.strip()} if args.only else None

    if args.sheets_only:
        build_buildings_81_sheet()
        build_world_units_sheet()
        return

    if not args.skip_render:
        if not HAS_BPY:
            raise RuntimeError("Run render step inside Blender (-b -P render_v6_gate_c.py) or pass --skip-render")
        render_batch(batch, resume=not args.no_resume, only_bids=only_bids)
        if args.render_only:
            return

    if not HAS_PIL:
        raise RuntimeError("Pillow + pixel_shaper_v6 required for postprocess")

    _ensure_cache_gdignore()
    written = postprocess_batch(batch)
    rep = ps6.verify_v6_assets(written)
    print(
        f"[V6-C POST] Batch '{batch}': {len(written)} PNGs | Fringe={rep['alpha_fringe_total_px']}px | "
        f"OffPal={len(rep['off_palette_files'])} | Bayer={len(rep['bayer_warnings'])} | "
        f"EmissiveOver={len(rep['emissive_over'])} | MaxEm={rep['max_emissive_pct']:.2f}% | Assets={rep['assets_total_mb']:.2f}MB"
    )
    if rep["off_palette_files"]:
        print("  Off-palette sample:", rep["off_palette_files"][:8])
    if rep["bayer_warnings"]:
        print("  Bayer warnings:", rep["bayer_warnings"][:8])
    if rep["emissive_over"]:
        print("  Emissive over 5%:", rep["emissive_over"][:8])
    assert rep["ok"], f"Gate C postprocess verification failed: {rep}"

    if batch in ("nc08a", "nc08b", "all"):
        ratios = check_hero_silhouettes()
        print(f"[V6-C SILHOUETTES] Verified {len(ratios)} hero buildings in [0.42..0.92]: min={min(ratios.values()):.3f}, max={max(ratios.values()):.3f}")

    if batch in ("nc08b", "all"):
        build_buildings_81_sheet()
    if batch in ("nc09", "all"):
        build_world_units_sheet()


if __name__ == "__main__":
    main()
