"""
Nordic Slate & Copper Clockwork — Gate B Vertical Slice Driver (NC-04).

Renders via Blender 4.5.18 LTS Cycles OptiX (Zero-AA 3x supersample) and post-processes
with pixel_shaper_v6.py (0% Bayer, 4 brightness tiers >= 36 L, 1px #1A2129 outline,
1px #E2ECF2 NW bevel, binary alpha 0/255, <= 5% emissive):
  - 20 Primary M1 Buildings + 64x64 UI icons:
      C1 (_idle, _top, _emissive)
      K1, K2, K3, K6 (_idle, _top, _emissive)
      V1 (6 shapes, _dock, _tread, 6x 8-frame strips 512x64, _emissive)
      V4, V5, V6 (_idle, _emissive)
      V8b (6 shapes w/ clear copper-rimmed sight-glass interior)
      V9 (_idle, _emissive)
      M1 (_idle, _active, _emissive), M2 (_idle, _top, _emissive)
      D1 (_idle, _active, _top, _emissive), D2a (_idle, _emissive)
      T1b, T2 (_idle, _emissive + 256x256 4x4 _atlas)
      W1, W3 (_idle, _turret, _emissive)
      R2 (_idle, _active, _emissive)
  - player_drone (44x44 + _emissive)
  - 8 Gate B Resource Icons (64x64 + 32x32 _belt):
      stone, iron_ore, copper_ore, coal, wood, water, iron_ingot, copper_ingot
  - Contact Sheet: c:/MInd/qa-reports/previews/v6_gate_b_sheet.png

Usage:
  blender.exe -b -P tools/blender_forge/render_v6_gate_b.py -- --all --render-only
  python tools/blender_forge/render_v6_gate_b.py --skip-render
"""
from __future__ import annotations

import argparse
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
    from mathutils import Vector
    import setup_env
    import cyber_parts as cp
    import network_kits as nk
    import nordic_materials as nm
    import nordic_clockwork as nc
    import render_cyber as rc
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
ASSETS_DIR = ROOT_DIR / "assets"
CACHE_DIR = Path(SCRIPT_DIR) / "_cache_v6"
BLDG_DIR = ASSETS_DIR / "sprites" / "buildings"
UNITS_DIR = ASSETS_DIR / "sprites" / "units"
ICON_BLDG_DIR = ASSETS_DIR / "icons" / "buildings"
ICON_RES_DIR = ASSETS_DIR / "icons" / "resources"
PREVIEW_SHEET = ROOT_DIR / "qa-reports" / "previews" / "v6_gate_b_sheet.png"

SHAPES = ("straight", "bend_l", "bend_r", "t_l", "t_r", "cross")
V1_SHAPE_FILE = {
    "straight": "V1_idle",
    "bend_l": "V1_bend_l",
    "bend_r": "V1_bend_r",
    "t_l": "V1_t_l",
    "t_r": "V1_t_r",
    "cross": "V1_cross",
}
V8B_SHAPE_FILE = {
    "straight": "V8b_idle",
    "bend_l": "V8b_bend_l",
    "bend_r": "V8b_bend_r",
    "t_l": "V8b_t_l",
    "t_r": "V8b_t_r",
    "cross": "V8b_cross",
}
GATE_B_BUILDINGS = (
    "C1", "K1", "K2", "K3", "K6",
    "V1", "V4", "V5", "V6", "V8b", "V9",
    "M1", "M2", "D1", "D2a",
    "T1b", "T2", "W1", "W3", "R2",
)
GATE_B_RESOURCES = (
    "stone", "iron_ore", "copper_ore", "coal",
    "wood", "water", "iron_ingot", "copper_ingot",
)


def _ensure_cache_gdignore() -> None:
    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    gd = CACHE_DIR / ".gdignore"
    if not gd.exists():
        gd.write_text("# Ignore v6 Blender raw cache in Godot\n", encoding="utf-8")
    for d in Path(SCRIPT_DIR).iterdir():
        if d.is_dir() and d.name.startswith("_cache"):
            for imp in d.rglob("*.import"):
                imp.unlink(missing_ok=True)


def _setup_nordic_lights(scale: float = 1.0) -> list:
    objs = []
    # 1. Crisp NW 315° Nordic Daylight Key Sun (narrow angle for clean stepped planes!)
    sun_d = bpy.data.lights.new("NordicKeySun", type="SUN")
    sun_d.energy = 4.6
    sun_d.color = (0.98, 0.99, 1.0)
    sun_d.angle = math.radians(1.6)
    sun_o = bpy.data.objects.new("NordicKeySun", sun_d)
    bpy.context.scene.collection.objects.link(sun_o)
    sun_o.location = (-7.5 * scale, 7.5 * scale, 7.2 * scale)
    sun_o.rotation_euler = (Vector((0, 0, 0)) - sun_o.location).to_track_quat("-Z", "Y").to_euler()
    objs.append(sun_o)

    # 2. Cool Arctic Sky Fill (SE)
    fill_d = bpy.data.lights.new("NordicSkyFill", type="AREA")
    fill_d.energy = 85.0 * (scale ** 2)
    fill_d.color = (0.68, 0.80, 0.94)
    fill_d.size = 7.0 * scale
    fill_o = bpy.data.objects.new("NordicSkyFill", fill_d)
    bpy.context.scene.collection.objects.link(fill_o)
    fill_o.location = (5.5 * scale, -5.0 * scale, 6.2 * scale)
    fill_o.rotation_euler = (Vector((0, 0, 0)) - fill_o.location).to_track_quat("-Z", "Y").to_euler()
    objs.append(fill_o)

    # 3. Subtle Copper Rim Bounce (NE)
    rim_d = bpy.data.lights.new("NordicRim", type="AREA")
    rim_d.energy = 55.0 * (scale ** 2)
    rim_d.color = (0.94, 0.86, 0.80)
    rim_d.size = 5.5 * scale
    rim_o = bpy.data.objects.new("NordicRim", rim_d)
    bpy.context.scene.collection.objects.link(rim_o)
    rim_o.location = (4.0 * scale, 6.0 * scale, 4.8 * scale)
    rim_o.rotation_euler = (Vector((0, 0, 0)) - rim_o.location).to_track_quat("-Z", "Y").to_euler()
    objs.append(rim_o)

    return objs


def _scale_nordic_lights(lights: list, scale: float) -> None:
    locs = {
        "NordicKeySun": (-7.5, 7.5, 7.2),
        "NordicSkyFill": (5.5, -5.0, 6.2),
        "NordicRim": (4.0, 6.0, 4.8),
    }
    energies = {"NordicKeySun": 4.6, "NordicSkyFill": 85.0, "NordicRim": 55.0}
    for o in lights:
        loc = locs.get(o.name)
        if loc:
            o.location = (loc[0] * scale, loc[1] * scale, loc[2] * scale)
            o.rotation_euler = (Vector((0, 0, 0)) - o.location).to_track_quat("-Z", "Y").to_euler()
        if o.data.type == "SUN":
            o.data.energy = energies[o.name]
        else:
            o.data.energy = energies[o.name] * (scale ** 2)
            o.data.size = (7.0 if o.name == "NordicSkyFill" else 5.5) * scale


def _build_nordic_resource_icon(res_id: str, pal: dict, col) -> None:
    if res_id == "stone":
        cp.add_faceted_crystal("Res_Stone_0", 0.34, (-0.04, 0.0, 0.14), pal["slate_3"], seed=11, scale=(1.05, 0.92, 0.72), jagged=0.14, col=col)
        cp.add_faceted_crystal("Res_Stone_1", 0.20, (0.20, -0.14, 0.08), pal["slate_4"], seed=23, scale=(0.95, 0.95, 0.68), jagged=0.12, col=col)
    elif res_id == "iron_ore":
        cp.add_faceted_crystal("Res_Iron_0", 0.30, (-0.12, -0.04, 0.14), pal["copper_dark"], seed=31, scale=(1.15, 0.72, 0.85), jagged=0.22, col=col)
        cp.add_faceted_crystal("Res_Iron_1", 0.26, (0.16, 0.10, 0.12), pal["slate_3"], seed=47, scale=(0.82, 1.12, 0.80), jagged=0.20, col=col)
    elif res_id == "copper_ore":
        cp.add_faceted_crystal("Res_Cu_0", 0.30, (0.0, -0.06, 0.14), pal["copper"], seed=53, scale=(0.85, 1.15, 0.90), jagged=0.24, col=col)
        cp.add_faceted_crystal("Res_Cu_1", 0.22, (0.18, 0.14, 0.12), pal["copper_hi"], seed=67, scale=(0.90, 0.85, 0.82), jagged=0.20, col=col)
        cp.add_faceted_crystal("Res_Cu_2", 0.16, (-0.18, 0.14, 0.10), pal["patina"], seed=71, scale=(0.85, 0.90, 0.75), jagged=0.18, col=col)
    elif res_id == "coal":
        cp.add_faceted_crystal("Res_Coal_0", 0.32, (0.0, 0.0, 0.16), pal["slate_1"], seed=83, scale=(1.08, 0.92, 0.82), jagged=0.22, col=col)
        cp.add_faceted_crystal("Res_Coal_1", 0.18, (-0.16, 0.16, 0.14), pal["slate_2"], seed=89, scale=(0.85, 0.85, 0.72), jagged=0.18, col=col)
    elif res_id == "wood":
        cp.add_cyl("Res_WoodLog", 0.18, 0.18, 0.62, 12, (0.0, 0.0, 0.18), pal["timber"], bevel=0.015, rot_euler=(0, math.pi * 0.5, 0.28), col=col)
        cp.add_cyl("Res_WoodCore", 0.13, 0.13, 0.64, 12, (0.0, 0.0, 0.18), pal["copper_hi"], bevel=0.005, rot_euler=(0, math.pi * 0.5, 0.28), col=col)
        cp.add_cyl("Res_WoodBranch", 0.07, 0.05, 0.22, 8, (-0.04, 0.16, 0.26), pal["timber_dark"], bevel=0.006, rot_euler=(0.4, 0.4, 0.2), col=col)
    elif res_id == "water":
        cp.add_cyl("Res_WaterBase", 0.28, 0.06, 0.38, 16, (0.0, -0.04, 0.18), pal["blue_glass"], bevel=0.04, col=col)
        cp.add_cyl("Res_WaterHi", 0.14, 0.04, 0.18, 12, (-0.06, 0.04, 0.26), pal["blue_hi"], bevel=0.02, col=col)
    elif res_id == "iron_ingot":
        cp.add_box("Res_IronBar", (0.58, 0.30, 0.18), (0.0, 0.0, 0.12), pal["slate_4"], bevel=0.03, taper_top=0.78, rot_euler=(0, 0, 0.25), col=col)
        cp.add_box("Res_IronRib", (0.14, 0.32, 0.20), (0.0, 0.0, 0.12), pal["slate_3"], bevel=0.01, rot_euler=(0, 0, 0.25), col=col)
    elif res_id == "copper_ingot":
        cp.add_box("Res_CuBar", (0.58, 0.30, 0.18), (0.0, 0.0, 0.12), pal["copper"], bevel=0.03, taper_top=0.78, rot_euler=(0, 0, 0.25), col=col)
        cp.add_box("Res_CuHi", (0.44, 0.18, 0.06), (-0.02, 0.02, 0.21), pal["copper_hi"], bevel=0.01, rot_euler=(0, 0, 0.25), col=col)


def _v_neutral_pal(pal: dict) -> dict:
    p = dict(pal)
    p["anodized_V"] = pal["blue_glass"]
    p["anodized_T"] = pal["blue_glass"]
    return p


def _v1_pal_override(pal: dict) -> dict:
    p = dict(pal)
    p["carbon_hex"] = pal["slate_1"]
    p["armor_slate"] = pal["slate_2"]
    p["gunmetal_dark"] = pal["slate_1"]
    p["anodized_V"] = pal["slate_3"]
    p["machined_chrome"] = pal["slate_3"]
    p["tread_base"] = pal["slate_1"]
    p["tread_rib"] = pal["slate_2"]
    return p


def render_all(*, resume: bool = True, only_set: set[str] | None = None) -> float:
    _ensure_cache_gdignore()
    t_total = time.perf_counter()

    setup_env.clear_scene()
    backend = setup_env.configure_cycles(samples=40, res_x=192, res_y=192, use_denoise=True)
    scene = bpy.context.scene
    # Zero-AA Crisp Filter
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
    rig_lights = _setup_nordic_lights(scale=1.0)
    pal = nm.get_nordic_palette()

    build_col = bpy.data.collections.new("BuildRoot")
    scene.collection.children.link(build_col)

    def job(
        name: str,
        res: int,
        ortho_scale: float,
        build_fn,
        *,
        samples: int = 36,
        emissive: bool = False,
        tilted: bool = False,
        light_scale: float = 1.0,
    ) -> None:
        if only_set is not None and name not in only_set:
            return
        out_png = CACHE_DIR / f"{name}.png"
        em_png = CACHE_DIR / f"{name}_emissive.png"
        if resume and out_png.exists() and (not emissive or em_png.exists()):
            return
        t0 = time.perf_counter()
        rc._clear_build_root(build_col)
        scene.render.resolution_x = res
        scene.render.resolution_y = res
        scene.cycles.samples = samples
        cam = icon_cam if tilted else ortho_cam
        cam.data.ortho_scale = ortho_scale
        scene.camera = cam
        _scale_nordic_lights(rig_lights, light_scale)
        build_fn(pal, build_col)
        setup_env.render_to_file(str(out_png))
        if emissive:
            rc._render_emissive_clean(str(em_png), build_col, pal["holdout"], rig_lights, samples=16)
        print(f"[V6 RENDER] {name:<28} ({res:3d}px, {backend}) {time.perf_counter() - t0:.2f}s")

    # 1. Core & Extraction (C1, K1, K2, K3, K6)
    job("C1_idle", 960, 5.0, lambda p, c: nc.build_c1(p, c, True, False), samples=56, emissive=True, light_scale=1.6)
    job("C1_top", 960, 5.0, lambda p, c: nc.build_c1(p, c, False, True), samples=40, light_scale=1.6)
    for kname, kfn in (("K1", nc.build_k1), ("K2", nc.build_k2), ("K3", nc.build_k3), ("K6", nc.build_k6)):
        job(f"{kname}_idle", 384, 2.0, lambda p, c, fn=kfn: fn(p, c, True, False), samples=44, emissive=True, light_scale=1.0)
        job(f"{kname}_top", 384, 2.0, lambda p, c, fn=kfn: fn(p, c, False, True), samples=36, light_scale=1.0)

    # 2. Logistics (V1, V4, V5, V6, V8b, V9)
    for sh in SHAPES:
        job(V1_SHAPE_FILE[sh], 192, 1.0, lambda p, c, s=sh: nc.build_v1_nordic(s, _v1_pal_override(p), c), samples=32, emissive=True, light_scale=0.8)
        for fr in range(8):
            job(f"V1_tread_{sh}_f{fr}", 192, 1.0, lambda p, c, s=sh, f=fr: nk.build_v1_tread_frame(s, f, _v1_pal_override(p), c), samples=20, light_scale=0.8)
    job("V1_dock", 192, 1.0, lambda p, c: nk.build_v1_dock(_v1_pal_override(p), c), samples=32, emissive=True, light_scale=0.8)
    job("V4_idle", 192, 1.0, nk.build_v4_bridge_cross, samples=36, emissive=True, light_scale=0.8)
    job("V5_idle", 192, 1.0, lambda p, c: nk.build_v5_distributor(_v_neutral_pal(p), c), samples=36, emissive=True, light_scale=0.8)
    job("V6_idle", 192, 1.0, nk.build_v6_bridge, samples=36, emissive=True, light_scale=0.8)
    for sh in SHAPES:
        job(V8B_SHAPE_FILE[sh], 192, 1.0, lambda p, c, s=sh: nc.build_v8b_sightglass(s, p, c), samples=36, light_scale=0.8)
    job("V9_idle", 192, 1.0, lambda p, c: nk.build_v9_valve(_v_neutral_pal(p), c), samples=36, emissive=True, light_scale=0.8)

    # 3. Processing & Power (M1, M2, D1, D2a)
    job("M1_idle", 384, 2.0, lambda p, c: nc.build_m1(p, c, active=False), samples=40, light_scale=1.0)
    job("M1_active", 384, 2.0, lambda p, c: nc.build_m1(p, c, active=True), samples=44, emissive=True, light_scale=1.0)
    job("M2_idle", 384, 2.0, lambda p, c: nc.build_m2(p, c, True, False), samples=40, emissive=True, light_scale=1.0)
    job("M2_top", 384, 2.0, lambda p, c: nc.build_m2(p, c, False, True), samples=36, light_scale=1.0)
    job("D1_idle", 384, 2.0, lambda p, c: nc.build_d1(p, c, False, True, False), samples=40, light_scale=1.0)
    job("D1_active", 384, 2.0, lambda p, c: nc.build_d1(p, c, True, True, False), samples=44, emissive=True, light_scale=1.0)
    job("D1_top", 384, 2.0, lambda p, c: nc.build_d1(p, c, False, False, True), samples=36, light_scale=1.0)
    job("D2a_idle", 192, 1.0, nc.build_d2a, samples=36, emissive=True, light_scale=0.8)

    # 4. Walls (T1b, T2)
    for wid in ("T1b", "T2"):
        job(f"{wid}_idle", 192, 1.0, lambda p, c, b=wid: nc.build_t_wall_mask(b, 0, p, c), samples=36, emissive=True, light_scale=0.8)
        for m in range(16):
            job(f"{wid}_mask_{m}", 192, 1.0, lambda p, c, b=wid, mm=m: nc.build_t_wall_mask(b, mm, p, c), samples=28, light_scale=0.8)

    # 5. Turrets, Command Bay & PlayerDrone (W1, W3, R2, player_drone)
    job("W1_idle", 192, 1.0, nc.build_w1_base, samples=36, emissive=True, light_scale=0.8)
    job("W1_turret", 120, 0.65, nc.build_w1_turret, samples=36, light_scale=0.75)
    job("W3_idle", 384, 2.0, nc.build_w3_base, samples=44, emissive=True, light_scale=1.0)
    job("W3_turret", 216, 1.15, nc.build_w3_turret, samples=40, light_scale=0.9)
    job("R2_idle", 384, 2.0, lambda p, c: nc.build_r2(p, c, active=False), samples=40, light_scale=1.0)
    job("R2_active", 384, 2.0, lambda p, c: nc.build_r2(p, c, active=True), samples=44, emissive=True, light_scale=1.0)
    job("player_drone", 132, 0.68, nc.build_player_drone, samples=44, emissive=True, light_scale=0.75)

    # 6. 20 Building Icons (3/4 tilted)
    icon_jobs = {
        "C1": (5.15, lambda p, c: nc.build_c1(p, c, True, True)),
        "K1": (2.10, lambda p, c: nc.build_k1(p, c, True, True)),
        "K2": (2.10, lambda p, c: nc.build_k2(p, c, True, True)),
        "K3": (2.10, lambda p, c: nc.build_k3(p, c, True, True)),
        "K6": (2.10, lambda p, c: nc.build_k6(p, c, True, True)),
        "V1": (1.06, lambda p, c: nk.build_v1_shape("straight", p, c)),
        "V4": (1.06, nk.build_v4_bridge_cross),
        "V5": (1.06, nk.build_v5_distributor),
        "V6": (1.06, nk.build_v6_bridge),
        "V8b": (1.06, lambda p, c: nc.build_v8b_sightglass("straight", p, c)),
        "V9": (1.06, nk.build_v9_valve),
        "M1": (2.10, lambda p, c: nc.build_m1(p, c, active=True)),
        "M2": (2.10, lambda p, c: nc.build_m2(p, c, True, True)),
        "D1": (2.10, lambda p, c: nc.build_d1(p, c, True, True, True)),
        "D2a": (1.06, nc.build_d2a),
        "T1b": (1.06, lambda p, c: nc.build_t_wall_mask("T1b", 0, p, c)),
        "T2": (1.06, lambda p, c: nc.build_t_wall_mask("T2", 0, p, c)),
        "W1": (1.08, lambda p, c: (nc.build_w1_base(p, c), nc.build_w1_turret(p, c))),
        "W3": (2.12, lambda p, c: (nc.build_w3_base(p, c), nc.build_w3_turret(p, c))),
        "R2": (2.10, lambda p, c: nc.build_r2(p, c, active=True)),
    }
    for bid, (oscale, bfn) in icon_jobs.items():
        job(f"icon_bldg_{bid}", 192, oscale, bfn, samples=32, tilted=False, light_scale=1.1 if oscale > 1.5 else 0.85)

    # 7. 8 Gate B Resource Icons
    for rid in GATE_B_RESOURCES:
        job(f"icon_res_{rid}", 192, 0.94, lambda p, c, r=rid: _build_nordic_resource_icon(r, p, c), samples=32, tilted=True, light_scale=0.85)

    elapsed = time.perf_counter() - t_total
    print(f"[V6 RENDER] All Gate B renders complete via {backend} in {elapsed:.2f}s")
    return elapsed


def postprocess_all() -> list[Path]:
    written: list[Path] = []

    def load(name: str) -> Image.Image:
        return Image.open(CACHE_DIR / f"{name}.png").convert("RGBA")

    # Per-asset tone overrides so #C8D4DC <= 22% while preserving 4-tier Nordic Slate contrast
    tone_ov: dict[str, tuple[float, float]] = {
        "C1_idle": (0.88, 1.06),
        "C1_top": (0.80, 1.10),
        "K1_top": (0.84, 1.08),
        "K2_idle": (0.88, 1.06),
        "K2_top": (0.88, 1.06),
        "K3_idle": (0.88, 1.06),
        "K3_top": (0.92, 1.04),
        "K6_idle": (0.84, 1.08),
        "M1_idle": (0.84, 1.08),
        "M1_active": (0.84, 1.08),
        "M2_idle": (0.84, 1.08),
        "D2a_idle": (0.92, 1.04),
        "W1_idle": (0.86, 1.06),
        "W1_turret": (0.84, 1.08),
        "W3_idle": (0.86, 1.06),
        "R2_idle": (0.84, 1.08),
        "R2_active": (0.86, 1.06),
        "player_drone": (0.84, 1.08),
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

    # 1. Core & Extraction
    proc("C1_idle", BLDG_DIR / "C1_idle.png", (320, 320), em_name="C1_idle_emissive", em_dst=BLDG_DIR / "C1_emissive.png", em_tint="#86C3DE")
    proc("C1_top", BLDG_DIR / "C1_top.png", (320, 320))
    for kname, em_hex in (("K1", "#EB9C49"), ("K2", "#83C2BA"), ("K3", "#86C3DE"), ("K6", "#86C3DE")):
        proc(f"{kname}_idle", BLDG_DIR / f"{kname}_idle.png", (128, 128), em_name=f"{kname}_idle_emissive", em_dst=BLDG_DIR / f"{kname}_emissive.png", em_tint=em_hex)
        proc(f"{kname}_top", BLDG_DIR / f"{kname}_top.png", (128, 128))

    # 2. Logistics (V1, V4, V5, V6, V8b, V9)
    for sh in SHAPES:
        fn = V1_SHAPE_FILE[sh]
        extra = (BLDG_DIR / "V1_emissive.png") if sh == "straight" else None
        proc(fn, BLDG_DIR / f"{fn}.png", (64, 64), outline=False, nw_bevel=False, em_name=f"{fn}_emissive", em_dst=BLDG_DIR / f"{fn}_emissive.png", em_extra=extra, em_tint="#86C3DE", contrast=1.10, brightness=1.02, gamma=0.96)
        frames = [
            ps6.quantize_nordic_pixel_art(load(f"V1_tread_{sh}_f{fr}"), (64, 64), outline=False, nw_bevel=False, contrast=1.10, brightness=1.02, gamma=0.96)
            for fr in range(8)
        ]
        written.append(ps6.save_pixel_png(ps6.build_strip_8f(frames, 64), BLDG_DIR / f"V1_tread_{sh}.png"))
        if sh == "straight":
            written.append(ps6.save_pixel_png(frames[0], BLDG_DIR / "V1_tread.png"))
    proc("V1_dock", BLDG_DIR / "V1_dock.png", (64, 64), outline=False, nw_bevel=False, em_name="V1_dock_emissive", em_dst=BLDG_DIR / "V1_dock_emissive.png", em_tint="#83C2BA")

    for bid, em_hex in (("V4", "#E8A080"), ("V5", "#83C2BA"), ("V6", "#86C3DE"), ("V9", "#EB9C49")):
        proc(f"{bid}_idle", BLDG_DIR / f"{bid}_idle.png", (64, 64), em_name=f"{bid}_idle_emissive", em_dst=BLDG_DIR / f"{bid}_emissive.png", em_tint=em_hex)

    for sh in SHAPES:
        fn = V8B_SHAPE_FILE[sh]
        proc(fn, BLDG_DIR / f"{fn}.png", (64, 64), outline=False, nw_bevel=False, contrast=1.10, brightness=1.02, gamma=0.96)

    # 3. Processing & Power (M1, M2, D1, D2a)
    proc("M1_idle", BLDG_DIR / "M1_idle.png", (128, 128))
    proc("M1_active", BLDG_DIR / "M1_active.png", (128, 128), em_name="M1_active_emissive", em_dst=BLDG_DIR / "M1_emissive.png", em_tint="#F5C270")
    proc("M2_idle", BLDG_DIR / "M2_idle.png", (128, 128), em_name="M2_idle_emissive", em_dst=BLDG_DIR / "M2_emissive.png", em_tint="#EB9C49")
    proc("M2_top", BLDG_DIR / "M2_top.png", (128, 128))
    proc("D1_idle", BLDG_DIR / "D1_idle.png", (128, 128))
    proc("D1_active", BLDG_DIR / "D1_active.png", (128, 128), em_name="D1_active_emissive", em_dst=BLDG_DIR / "D1_emissive.png", em_tint="#F5C270")
    proc("D1_top", BLDG_DIR / "D1_top.png", (128, 128))
    proc("D2a_idle", BLDG_DIR / "D2a_idle.png", (64, 64), em_name="D2a_idle_emissive", em_dst=BLDG_DIR / "D2a_emissive.png", em_tint="#EB9C49")

    # 4. Walls (T1b, T2)
    for wid, em_hex in (("T1b", "#83C2BA"), ("T2", "#EB9C49")):
        proc(f"{wid}_idle", BLDG_DIR / f"{wid}_idle.png", (64, 64), outline=True, nw_bevel=True, em_name=f"{wid}_idle_emissive", em_dst=BLDG_DIR / f"{wid}_emissive.png", em_tint=em_hex)
        tiles = [
            ps6.quantize_nordic_pixel_art(load(f"{wid}_mask_{m}"), (64, 64), outline=False, nw_bevel=False, contrast=1.10, brightness=1.02, gamma=0.96)
            for m in range(16)
        ]
        written.append(ps6.save_pixel_png(ps6.build_atlas_4x4(tiles, 64), BLDG_DIR / f"{wid}_atlas.png"))

    # 5. Turrets, Command Bay & PlayerDrone
    proc("W1_idle", BLDG_DIR / "W1_idle.png", (64, 64), em_name="W1_idle_emissive", em_dst=BLDG_DIR / "W1_emissive.png", em_tint="#C85E54")
    proc("W1_turret", BLDG_DIR / "W1_turret.png", (40, 40))
    proc("W3_idle", BLDG_DIR / "W3_idle.png", (128, 128), em_name="W3_idle_emissive", em_dst=BLDG_DIR / "W3_emissive.png", em_tint="#C85E54")
    proc("W3_turret", BLDG_DIR / "W3_turret.png", (72, 72))
    proc("R2_idle", BLDG_DIR / "R2_idle.png", (128, 128))
    proc("R2_active", BLDG_DIR / "R2_active.png", (128, 128), em_name="R2_active_emissive", em_dst=BLDG_DIR / "R2_emissive.png", em_tint="#83C2BA")
    proc("player_drone", UNITS_DIR / "player_drone.png", (44, 44), em_name="player_drone_emissive", em_dst=UNITS_DIR / "player_drone_emissive.png", em_tint="#86C3DE")

    # 6. 20 Building Icons (64x64, 0-deg Top-Down matching _idle.png 1:1)
    for bid in GATE_B_BUILDINGS:
        layers = [load(f"{bid}_idle")]
        if (CACHE_DIR / f"{bid}_top.png").exists():
            layers.append(load(f"{bid}_top"))
        if (CACHE_DIR / f"{bid}_turret.png").exists():
            layers.append(load(f"{bid}_turret"))
        if bid == "V1":
            layers.append(load("V1_tread_straight_f0"))
        b_ic, g_ic = tone_ov.get(f"{bid}_idle", (1.02, 0.96))
        ic_im = ps6.quantize_topdown_icon_64(layers, contrast=1.12, brightness=b_ic, gamma=g_ic)
        written.append(ps6.save_pixel_png(ic_im, ICON_BLDG_DIR / f"{bid}.png"))

    # 7. 8 Resource Icons (64x64 + 32x32 _belt)
    pale_belt_b = {"stone": (0.90, 1.02), "iron_ingot": (0.80, 1.08)}
    for rid in GATE_B_RESOURCES:
        proc(f"icon_res_{rid}", ICON_RES_DIR / f"{rid}.png", (64, 64), contrast=1.12)
        bb, gg = pale_belt_b.get(rid, (1.02, 0.96))
        belt_im = ps6.quantize_belt_item_32(load(f"icon_res_{rid}"), contrast=1.12, brightness=bb, gamma=gg)
        written.append(ps6.save_pixel_png(belt_im, ICON_RES_DIR / f"{rid}_belt.png"))

    # 8. Re-quantize shared overlays (warning_overlay.png & K2_fill_gauge.png) strictly to Nordic palette
    legacy_remap = {
        (18, 21, 25): npal.hex_to_rgb("#1A2129"),    # #121519 -> #1A2129
        (47, 52, 58): npal.hex_to_rgb("#4E5B69"),    # #2F343A -> #4E5B69
        (201, 91, 78): npal.hex_to_rgb("#C85E54"),   # #C95B4E -> #C85E54
        (240, 192, 90): npal.hex_to_rgb("#F5C270"),  # #F0C05A -> #F5C270
    }
    for ov_name in ("warning_overlay.png", "K2_fill_gauge.png"):
        ov_p = BLDG_DIR / ov_name
        if ov_p.exists():
            ov_im = Image.open(ov_p).convert("RGBA")
            ov_px = ov_im.load()
            for yy in range(ov_im.height):
                for xx in range(ov_im.width):
                    r, g, b, a = ov_px[xx, yy]
                    if a < 128:
                        ov_px[xx, yy] = (0, 0, 0, 0)
                    else:
                        nr, ng, nb = legacy_remap.get((r, g, b), npal.nearest_rgb(r, g, b, npal.PALETTE_RGB))
                        ov_px[xx, yy] = (nr, ng, nb, 255)
            written.append(ps6.save_pixel_png(ov_im, ov_p))

    return written


def verify_silhouettes() -> dict[str, float]:
    """Checks Anti-Clone Test 1 architectural silhouette fill ratio (0.42 <= ratio <= 0.92)."""
    hero_ids = ("C1", "K1", "K2", "K3", "K6", "M1", "M2", "D1", "D2a", "W1", "W3", "R2")
    ratios: dict[str, float] = {}
    bad: list[tuple[str, float]] = []
    for bid in hero_ids:
        p = BLDG_DIR / f"{bid}_idle.png"
        with Image.open(p) as im:
            r = round(ps6.opaque_fill_ratio(im), 3)
            ratios[bid] = r
            if not (0.42 <= r <= 0.92):
                bad.append((bid, r))
    assert not bad, f"Silhouette fill ratio out of [0.42..0.92]: {bad}"
    return ratios


def build_gate_b_contact_sheet() -> Path:
    PREVIEW_SHEET.parent.mkdir(parents=True, exist_ok=True)
    W, H = 1600, 1080
    bg = npal.hex_to_rgb("#171E26")
    panel = npal.hex_to_rgb("#222B34")
    copper = npal.hex_to_rgb("#C87654")
    text_p = npal.hex_to_rgb("#E8EEF2")
    text_m = npal.hex_to_rgb("#B8C5CE")
    border = npal.hex_to_rgb("#384757")

    sheet = Image.new("RGBA", (W, H), (*bg, 255))
    draw = ImageDraw.Draw(sheet)

    font_path = r"c:/MInd/assets/fonts/BeVietnamPro-SemiBold.ttf"
    f_hdr = ImageFont.truetype(font_path, 16) if os.path.exists(font_path) else ImageFont.load_default()
    f_lbl = ImageFont.truetype(font_path, 11) if os.path.exists(font_path) else ImageFont.load_default()

    def load_a(rel: str) -> Image.Image:
        return Image.open(ASSETS_DIR / rel).convert("RGBA")

    draw.rectangle([0, 0, W, 44], fill=(*npal.hex_to_rgb("#0C1015"), 255))
    draw.line([(0, 44), (W, 44)], fill=(*copper, 255), width=2)
    draw.text((16, 12), "MInd v6.0 GATE B VERTICAL SLICE — NORDIC SLATE & COPPER CLOCKWORK (64x64, 0% Bayer, 4-Tier >= 36L)", fill=(*text_p, 255), font=f_hdr)

    # Box 1: 6 Biomes + Water + Lava + Ores + Props
    draw.rectangle([16, 58, 780, 350], fill=(*panel, 255), outline=(*border, 255), width=2)
    draw.text((28, 66), "1. 6 NORDIC BIOMES, WATER/LAVA, 4 CORE ORES & 3 PROPS (64x64, 0% Bayer)", fill=(*copper, 255), font=f_lbl)
    tiles_row = [
        ("plains", "tiles/biome_plains_forest_a.png"),
        ("rocky", "tiles/biome_rocky_hills_a.png"),
        ("desert", "tiles/biome_desert_salt_flats_a.png"),
        ("swamp", "tiles/biome_swamp_wetlands_a.png"),
        ("volcanic", "tiles/biome_volcanic_belt_a.png"),
        ("polar", "tiles/biome_polar_tundra_a.png"),
        ("water", "tiles/water_deep.png"),
        ("lava", "tiles/lava_deep.png"),
        ("gravel", "tiles/gravel_road.png"),
        ("stone", "tiles/deposit_stone.png"),
    ]
    for i, (lbl, rel) in enumerate(tiles_row):
        px, py = 28 + i * 74, 90
        sheet.alpha_composite(load_a(rel), (px, py))
        draw.text((px + 4, py + 68), lbl, fill=(*text_m, 255), font=f_lbl)

    row2 = [
        ("iron_ore", "tiles/deposit_iron_ore.png"),
        ("copper_ore", "tiles/deposit_copper_ore.png"),
        ("coal", "tiles/deposit_coal.png"),
        ("tree_a", "tiles/prop_tree_a.png"),
        ("tree_b", "tiles/prop_tree_b.png"),
        ("rock_a", "tiles/prop_rock_a.png"),
        ("w_shore_n", "tiles/water_shore_n.png"),
        ("l_shore_n", "tiles/lava_shore_n.png"),
    ]
    for i, (lbl, rel) in enumerate(row2):
        px, py = 28 + i * 74, 196
        sheet.alpha_composite(load_a("tiles/biome_plains_forest_a.png"), (px, py))
        sheet.alpha_composite(load_a(rel), (px, py))
        draw.text((px + 2, py + 68), lbl, fill=(*text_m, 255), font=f_lbl)

    # Box 2: 20 Primary M1 Buildings + PlayerDrone over plains_forest
    draw.rectangle([796, 58, 1584, 740], fill=(*panel, 255), outline=(*border, 255), width=2)
    draw.text((808, 66), "2. 20 PRIMARY M1 CLOCKWORK BUILDINGS + PLAYER DRONE (Over Nordic Plains Turf)", fill=(*copper, 255), font=f_lbl)
    bg_tile = load_a("tiles/biome_plains_forest_a.png")
    for r in range(10):
        for c in range(12):
            sheet.alpha_composite(bg_tile, (808 + c * 64, 90 + r * 64))

    sheet.alpha_composite(load_a("sprites/buildings/C1_idle.png"), (816, 98))
    sheet.alpha_composite(load_a("sprites/buildings/C1_top.png"), (816, 98))

    # 2x2 buildings
    b2x2 = [
        ("K1", 1152, 98, True), ("K2", 1296, 98, True), ("K3", 1440, 98, True),
        ("K6", 1152, 242, True), ("M1", 1296, 242, False), ("M2", 1440, 242, True),
        ("D1", 1152, 386, True), ("W3", 1296, 386, False), ("R2", 1440, 386, False),
    ]
    for bid, px, py, has_top in b2x2:
        if bid in ("M1", "D1", "R2"):
            sheet.alpha_composite(load_a(f"sprites/buildings/{bid}_active.png"), (px, py))
        else:
            sheet.alpha_composite(load_a(f"sprites/buildings/{bid}_idle.png"), (px, py))
        if has_top:
            sheet.alpha_composite(load_a(f"sprites/buildings/{bid}_top.png"), (px, py))
        if bid == "W3":
            sheet.alpha_composite(load_a("sprites/buildings/W3_turret.png"), (px + 28, py + 28))

    # 1x1 buildings + drone
    b1x1 = [
        ("V1", 816, 446), ("V1_bend_l", 888, 446), ("V4", 960, 446), ("V5", 1032, 446),
        ("V6", 816, 526), ("V8b", 888, 526), ("V8b_bend_r", 960, 526), ("V9", 1032, 526),
        ("D2a", 816, 606), ("T1b", 888, 606), ("T2", 960, 606), ("W1", 1032, 606),
    ]
    for name, px, py in b1x1:
        fn = name if "_" in name else f"{name}_idle"
        sheet.alpha_composite(load_a(f"sprites/buildings/{fn}.png"), (px, py))
        if name == "V1":
            tr = load_a("sprites/buildings/V1_tread.png")
            sheet.alpha_composite(tr, (px, py))
        if name == "W1":
            sheet.alpha_composite(load_a("sprites/buildings/W1_turret.png"), (px + 12, py + 12))
    sheet.alpha_composite(load_a("sprites/units/player_drone.png"), (1160, 560))

    # Box 3: UI 9-Slice + 5 HUD Icons + 20 Building Icons + 8 Resource Icons
    draw.rectangle([16, 366, 780, 1064], fill=(*panel, 255), outline=(*border, 255), width=2)
    draw.text((28, 374), "3. NORDIC UI 9-SLICE, 5 HUD ICONS, 20 BLDG ICONS & 8 RES ICONS", fill=(*copper, 255), font=f_lbl)
    ui_list = ["panel_cyber", "panel_cyber_elevated", "card_cyber", "card_cyber_selected", "btn_cyber_normal", "btn_cyber_hover", "btn_cyber_active"]
    for i, u in enumerate(ui_list):
        sheet.alpha_composite(load_a(f"ui/{u}.png"), (28 + i * 74, 404))
    for i, ic in enumerate(("tech", "xray", "map", "pause", "menu")):
        px, py = 560 + i * 38, 424
        draw.rectangle([px - 4, py - 4, px + 24, py + 24], fill=(*npal.hex_to_rgb("#222B34"), 255), outline=(*border, 255))
        sheet.alpha_composite(load_a(f"ui/icon_hud_{ic}.png"), (px, py))

    for i, bid in enumerate(GATE_B_BUILDINGS):
        gx, gy = i % 10, i // 10
        px, py = 28 + gx * 74, 492 + gy * 92
        sheet.alpha_composite(load_a("ui/card_cyber.png"), (px, py))
        sheet.alpha_composite(load_a(f"icons/buildings/{bid}.png"), (px, py))
        draw.text((px + 18, py + 66), bid, fill=(*text_p, 255), font=f_lbl)

    for i, rid in enumerate(GATE_B_RESOURCES):
        px, py = 28 + i * 86, 704
        sheet.alpha_composite(load_a("ui/card_cyber.png"), (px, py))
        sheet.alpha_composite(load_a(f"icons/resources/{rid}.png"), (px, py))
        sheet.alpha_composite(load_a(f"icons/resources/{rid}_belt.png"), (px + 18, py + 72))
        draw.text((px, py + 104), rid[:10], fill=(*text_m, 255), font=f_lbl)

    sheet.save(PREVIEW_SHEET, format="PNG", optimize=True)
    print(f"[SHEET] Saved {PREVIEW_SHEET} ({PREVIEW_SHEET.stat().st_size // 1024} KB)")
    return PREVIEW_SHEET


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    ap = argparse.ArgumentParser()
    ap.add_argument("--all", action="store_true")
    ap.add_argument("--only", type=str, default="")
    ap.add_argument("--no-resume", action="store_true")
    ap.add_argument("--render-only", action="store_true")
    ap.add_argument("--skip-render", action="store_true")
    args = ap.parse_args(argv)

    render_time = 0.0
    if not args.skip_render:
        if not HAS_BPY:
            raise RuntimeError("Blender bpy required for --render-only; use --skip-render in system Python.")
        only_set = {s.strip() for s in args.only.split(",") if s.strip()} if args.only else None
        render_time = render_all(resume=not args.no_resume, only_set=only_set)

    if args.render_only:
        print(f"[V6] --render-only finished in {render_time:.2f}s.")
        return

    written = postprocess_all()
    ratios = verify_silhouettes()
    sheet = build_gate_b_contact_sheet()
    _ensure_cache_gdignore()
    rep = ps6.verify_v6_assets(written)
    print("=" * 72)
    print(f"[V6 GATE B] Files quantized & verified: {rep['checked_files']}")
    print(f"[V6 GATE B] ALPHA_FRINGE px:            {rep['alpha_fringe_total_px']}")
    print(f"[V6 GATE B] Off-palette files:          {len(rep['off_palette_files'])}")
    print(f"[V6 GATE B] Bayer warnings:             {len(rep['bayer_warnings'])} {rep['bayer_warnings'][:5]}")
    print(f"[V6 GATE B] Max emissive %:             {rep['max_emissive_pct']:.2f}% (over: {rep['emissive_over']})")
    print(f"[V6 GATE B] Silhouette fill ratios:     {ratios}")
    print(f"[V6 GATE B] Total assets/ MB:           {rep['assets_total_mb']:.2f} MB (limit 45.0)")
    print(f"[V6 GATE B] Contact Sheet:              {sheet}")
    print(f"[V6 GATE B] OVERALL OK:                 {rep['ok']}")
    print("=" * 72)
    assert rep["ok"], f"Gate B verification failed: {rep}"


if __name__ == "__main__":
    main()
