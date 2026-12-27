"""
WARM-SESSION Cycles OptiX Driver for ED-04 ART LOCK (Crisp Earthy Pixel-Diorama 64px/tile).

Usage:
  blender.exe -b -P tools/blender_forge/render_earthy.py -- --all
  blender.exe -b -P tools/blender_forge/render_earthy.py -- --only C1_idle,M1_active
  blender.exe -b -P tools/blender_forge/render_earthy.py -- --skip-render   # postprocess & sheet only
"""
from __future__ import annotations

import argparse
import math
import os
import sys
import time
from pathlib import Path

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

try:
    import bpy
    from mathutils import Vector
    import setup_env
    import earthy_materials
    import earthy_deposits as ed
    import hero_buildings as hb
    import network_kits as nk
    import render_cyber as rc
    HAS_BPY = True
except ImportError:
    HAS_BPY = False

try:
    import postprocess_pixel as pp
    HAS_PIL = True
except ImportError:
    pp = None
    HAS_PIL = False

FULL_BLEED_DEPOSITS = (
    "stone", "iron_ore", "copper_ore", "coal",
    "clay", "sand", "salt", "sulfur",
    "lead_ore", "tin_ore", "limestone", "ice",
)
CLUSTER_DEPOSITS = (
    "wood", "plant_fiber", "resin", "seeds",
    "algae", "crude_oil", "natural_gas",
)
ALL_DEPOSITS = FULL_BLEED_DEPOSITS + CLUSTER_DEPOSITS

CACHE_DIR = os.path.join(SCRIPT_DIR, "_cache_earthy")
ASSETS_DIR = Path(r"c:\MInd\assets")
PREVIEW_DIR = Path(r"c:\MInd\qa-reports\previews")

V1_SHAPES = ("straight", "bend_l", "bend_r", "t_l", "t_r", "cross")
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
SLICE_BUILDINGS = ("C1", "K1", "M1", "T1b", "V1", "V4", "V5", "V6", "V7", "V8b", "V9", "W1")
ALL_ICON_RES = list(ALL_DEPOSITS) + ["iron_ingot"]


def _setup_earthy_lights(scale: float = 1.0) -> list[bpy.types.Object]:
    """Warm natural daylight rig: golden-cream Sun + soft slate-blue sky fill + warm parchment bounce."""
    objs: list[bpy.types.Object] = []
    # 1. Warm golden-cream Sun from NW 315°, ~42° elevation
    sun_d = bpy.data.lights.new("EarthyKeySun", type="SUN")
    sun_d.energy = 4.5
    sun_d.color = (1.0, 0.94, 0.83)
    sun_d.angle = math.radians(2.6)
    sun_o = bpy.data.objects.new("EarthyKeySun", sun_d)
    bpy.context.scene.collection.objects.link(sun_o)
    sun_o.location = (-7.5 * scale, 7.5 * scale, 6.8 * scale)
    sun_o.rotation_euler = (Vector((0, 0, 0)) - sun_o.location).to_track_quat("-Z", "Y").to_euler()
    objs.append(sun_o)

    # 2. Soft cool slate-blue sky fill
    fill_d = bpy.data.lights.new("EarthyFill", type="AREA")
    fill_d.energy = 95.0 * (scale ** 2)
    fill_d.color = (0.58, 0.68, 0.78)
    fill_d.size = 7.5 * scale
    fill_o = bpy.data.objects.new("EarthyFill", fill_d)
    bpy.context.scene.collection.objects.link(fill_o)
    fill_o.location = (5.5 * scale, -5.0 * scale, 6.5 * scale)
    fill_o.rotation_euler = (Vector((0, 0, 0)) - fill_o.location).to_track_quat("-Z", "Y").to_euler()
    objs.append(fill_o)

    # 3. Gentle warm parchment bounce
    rim_d = bpy.data.lights.new("EarthyBounce", type="AREA")
    rim_d.energy = 52.0 * (scale ** 2)
    rim_d.color = (0.90, 0.82, 0.68)
    rim_d.size = 5.5 * scale
    rim_o = bpy.data.objects.new("EarthyBounce", rim_d)
    bpy.context.scene.collection.objects.link(rim_o)
    rim_o.location = (4.0 * scale, 6.0 * scale, 4.5 * scale)
    rim_o.rotation_euler = (Vector((0, 0, 0)) - rim_o.location).to_track_quat("-Z", "Y").to_euler()
    objs.append(rim_o)

    return objs


def _scale_earthy_lights(lights: list[bpy.types.Object], scale: float, crisp: bool = True) -> None:
    locs = {
        "EarthyKeySun": (-7.5, 7.5, 6.8),
        "EarthyFill": (5.5, -5.0, 6.5),
        "EarthyBounce": (4.0, 6.0, 4.5),
    }
    energies = {"EarthyKeySun": 4.5, "EarthyFill": 95.0, "EarthyBounce": 52.0}
    for o in lights:
        loc = locs.get(o.name)
        if loc:
            o.location = (loc[0] * scale, loc[1] * scale, loc[2] * scale)
            o.rotation_euler = (Vector((0, 0, 0)) - o.location).to_track_quat("-Z", "Y").to_euler()
        if o.data.type == "SUN":
            o.data.energy = energies[o.name]
            o.data.angle = math.radians(2.6 if crisp else 8.0)
        else:
            o.data.energy = energies[o.name] * (scale ** 2)
            o.data.size = (7.5 if o.name == "EarthyFill" else 5.5) * scale


def render_all(only_set: set[str] | None = None) -> float:
    os.makedirs(CACHE_DIR, exist_ok=True)
    t_total = time.perf_counter()

    setup_env.clear_scene()
    backend = setup_env.configure_cycles(samples=48, res_x=192, res_y=192, use_denoise=True)
    scene = bpy.context.scene
    for n in scene.world.node_tree.nodes:
        if n.type == "BACKGROUND":
            n.inputs["Color"].default_value = (0.30, 0.35, 0.40, 1.0)
            n.inputs["Strength"].default_value = 0.72
    scene.view_settings.exposure = 0.32

    ortho_cam = setup_env.add_ortho_camera(ortho_scale=1.0)
    icon_cam = setup_env.add_tilted_icon_camera(ortho_scale=0.92)
    scene.camera = ortho_cam
    rig_lights = _setup_earthy_lights(scale=1.0)
    pal = earthy_materials.get_earthy_palette()

    build_col = bpy.data.collections.new("BuildRoot")
    scene.collection.children.link(build_col)

    def job(
        name: str,
        res: int,
        ortho_scale: float,
        build_fn,
        *,
        samples: int = 44,
        emissive: bool = False,
        tilted: bool = False,
        light_scale: float = 1.0,
        crisp: bool = True,
        glow_lights=None,
    ) -> None:
        if only_set is not None and name not in only_set:
            return
        t0 = time.perf_counter()
        rc._clear_build_root(build_col)
        scene.render.resolution_x = res
        scene.render.resolution_y = res
        scene.cycles.samples = samples
        cam = icon_cam if tilted else ortho_cam
        cam.data.ortho_scale = ortho_scale
        scene.camera = cam
        _scale_earthy_lights(rig_lights, light_scale, crisp=crisp)
        if glow_lights:
            for lname, loc, col_rgb, energy, rad in glow_lights:
                ld = bpy.data.lights.new(lname, type="POINT")
                ld.color = col_rgb
                ld.energy = energy
                ld.shadow_soft_size = rad
                lo = bpy.data.objects.new(lname, ld)
                build_col.objects.link(lo)
                lo.location = loc

        build_fn(pal, build_col)
        setup_env.render_to_file(os.path.join(CACHE_DIR, f"{name}.png"))
        if emissive:
            rc._render_emissive_clean(
                os.path.join(CACHE_DIR, f"{name}_emissive.png"),
                build_col, pal["holdout"], rig_lights, samples=16,
            )
        print(f"[EARTHY] {name:<26} ({res:3d}px, {backend}) {time.perf_counter() - t0:.2f}s")

    # 1. Hero Buildings & Drone (3x supersample -> 64 px/tile final)
    job("C1_idle", 960, 5.0, lambda p, c: hb.build_c1_core(p, c, True, False), samples=64, emissive=True, light_scale=1.6, glow_lights=[("C1Warm", (0, 0, 1.35), (0.95, 0.78, 0.48), 16.0, 0.45)])
    job("C1_top", 960, 5.0, lambda p, c: hb.build_c1_core(p, c, False, True), samples=48, light_scale=1.6)
    job("K1_idle", 384, 2.0, lambda p, c: hb.build_k1_drill(p, c, True, False), samples=56, emissive=True, light_scale=1.0)
    job("K1_top", 384, 2.0, lambda p, c: hb.build_k1_drill(p, c, False, True), samples=48, light_scale=1.0)
    job("M1_idle", 384, 2.0, lambda p, c: hb.build_m1_smelter(p, c, active=False), samples=48, light_scale=1.0)
    job("M1_active", 384, 2.0, lambda p, c: hb.build_m1_smelter(p, c, active=True), samples=56, emissive=True, light_scale=1.0, glow_lights=[("M1Warm", (-0.32, -0.08, 0.88), (0.96, 0.62, 0.25), 18.0, 0.28)])
    job("W1_idle", 192, 1.0, hb.build_w1_base, samples=48, emissive=True, light_scale=0.8)
    job("W1_turret", 120, 0.60, hb.build_w1_turret, samples=48, light_scale=0.75)
    job("player_drone", 132, 0.66, hb.build_player_drone, samples=56, emissive=True, light_scale=0.75)

    # 2. Connected Networks: V1 (6 shapes + dock + 6x8f treads), V4..V7, V8b (6 shapes), V9
    for sh in V1_SHAPES:
        job(V1_SHAPE_FILE[sh], 192, 1.0, lambda p, c, s=sh: nk.build_v1_shape(s, p, c), samples=40, emissive=True, light_scale=0.8)
    job("V1_dock", 192, 1.0, nk.build_v1_dock, samples=40, emissive=True, light_scale=0.8)
    for sh in V1_SHAPES:
        for fr in range(8):
            job(f"V1_tread_{sh}_f{fr}", 192, 1.0, lambda p, c, s=sh, f=fr: nk.build_v1_tread_frame(s, f, p, c), samples=24, light_scale=0.8)

    job("V4_idle", 192, 1.0, nk.build_v4_bridge_cross, samples=44, emissive=True, light_scale=0.8)
    job("V5_idle", 192, 1.0, nk.build_v5_distributor, samples=44, emissive=True, light_scale=0.8)
    job("V6_idle", 192, 1.0, nk.build_v6_bridge, samples=44, emissive=True, light_scale=0.8)
    job("V7_idle", 192, 1.0, nk.build_v7_unloader, samples=44, emissive=True, light_scale=0.8)
    for sh in V1_SHAPES:
        job(V8B_SHAPE_FILE[sh], 192, 1.0, lambda p, c, s=sh: nk.build_v8b_shape(s, p, c), samples=40, light_scale=0.8)
    job("V9_idle", 192, 1.0, nk.build_v9_valve, samples=44, emissive=True, light_scale=0.8)

    # 3. 4x4 Bitmask Atlases: T1b Bunker Wall & Gravel/Cobblestone Tactical Road
    job("T1b_idle", 192, 1.0, lambda p, c: nk.build_t1b_mask(0, p, c), samples=44, emissive=True, light_scale=0.8)
    for m in range(16):
        job(f"T1b_mask_{m}", 192, 1.0, lambda p, c, mm=m: nk.build_t1b_mask(mm, p, c), samples=32, light_scale=0.8)
        job(f"gravel_mask_{m}", 192, 1.0, lambda p, c, mm=m: nk.build_gravel_mask(mm, p, c), samples=28, light_scale=0.8)

    # 4. Terrain & Props (mossy olive plains, desaturated stone gray hills, deep slate water)
    for v in ("a", "b", "c", "d"):
        job(f"biome_plains_forest_{v}", 192, 1.0, lambda p, c, vv=v: hb.build_plains_tile(vv, p, c), samples=36, light_scale=0.85, crisp=True)
        job(f"biome_rocky_hills_{v}", 192, 1.0, lambda p, c, vv=v: hb.build_rocky_tile(vv, p, c), samples=36, light_scale=0.85, crisp=True)
    job("water_deep", 192, 1.0, hb.build_water_deep, samples=32, light_scale=0.85, crisp=False)
    for d in ("n", "e", "s", "w"):
        job(f"water_shore_{d}", 192, 1.0, lambda p, c, dd=d: hb.build_water_shore(dd, p, c), samples=36, light_scale=0.85, crisp=True)
    job("prop_tree_a", 192, 1.0, hb.build_prop_tree_a, samples=40, light_scale=0.82)
    job("prop_tree_b", 192, 1.0, hb.build_prop_tree_b, samples=40, light_scale=0.82)
    job("prop_rock_a", 192, 1.0, hb.build_prop_rock_a, samples=40, light_scale=0.82)

    # 5. ALL 19/19 Deposits (12 full-bleed mineral beds + 7 distinct 3D clusters)
    for dep in ed.ALL_DEPOSITS:
        job(f"deposit_{dep}", 192, 1.0, lambda p, c, k=dep: ed.build_earthy_deposit(k, p, c), samples=40, light_scale=0.82)

    # 6. ALL 20 Tilted 3/4 Resource Icons (19 base + iron_ingot)
    for res_id in ALL_ICON_RES:
        job(f"icon_res_{res_id}", 192, 0.96, lambda p, c, k=res_id: ed.build_earthy_icon(k, p, c), samples=40, tilted=True, light_scale=0.85)

    # 7. Crisp 3/4 Tilted Building Icons for V1/V4/V5/V6/V7/V8b/V9/T1b/W1 (heroes reuse composited renders)
    job("icon_bldg_K1", 192, 2.05, lambda p, c: hb.build_k1_drill(p, c, True, True), samples=36, tilted=True, light_scale=1.0)
    job("icon_bldg_W1", 192, 1.06, lambda p, c: (hb.build_w1_base(p, c), hb.build_w1_turret(p, c)), samples=36, tilted=True, light_scale=0.85)
    job("icon_bldg_V1", 192, 1.05, lambda p, c: nk.build_v1_shape("straight", p, c), samples=32, tilted=True, light_scale=0.85)
    job("icon_bldg_V8b", 192, 1.05, lambda p, c: nk.build_v8b_shape("straight", p, c), samples=32, tilted=True, light_scale=0.85)
    job("icon_bldg_V9", 192, 1.05, nk.build_v9_valve, samples=32, tilted=True, light_scale=0.85)
    job("icon_bldg_V4", 192, 1.05, nk.build_v4_bridge_cross, samples=32, tilted=True, light_scale=0.85)
    job("icon_bldg_V5", 192, 1.05, nk.build_v5_distributor, samples=32, tilted=True, light_scale=0.85)
    job("icon_bldg_V6", 192, 1.05, nk.build_v6_bridge, samples=32, tilted=True, light_scale=0.85)
    job("icon_bldg_V7", 192, 1.05, nk.build_v7_unloader, samples=32, tilted=True, light_scale=0.85)
    job("icon_bldg_T1b", 192, 1.05, lambda p, c: nk.build_t1b_mask(0, p, c), samples=32, tilted=True, light_scale=0.85)
    job("icon_bldg_M1", 192, 2.05, lambda p, c: hb.build_m1_smelter(p, c, active=True), samples=36, tilted=True, light_scale=1.0)
    job("icon_bldg_C1", 192, 5.05, lambda p, c: hb.build_c1_core(p, c, True, True), samples=40, tilted=True, light_scale=1.6)

    elapsed = time.perf_counter() - t_total
    print(f"[EARTHY] ALL RENDERS COMPLETE via {backend} in {elapsed:.2f}s total!")
    return elapsed


def postprocess_all() -> list[Path]:
    """Quantizes every raw render in _cache_earthy/ into crisp 64px/tile earthy pixel art in assets/."""
    from PIL import Image
    written: list[Path] = []
    cache = Path(CACHE_DIR)

    def load(name: str) -> Image.Image:
        return Image.open(cache / f"{name}.png").convert("RGBA")

    def save_sprite(raw_name: str, dst_rel: str, size: tuple[int, int], *, outline: bool, opaque_full: bool = False, dither: float = 0.16, emissive_name: str | None = None, em_dst_rel: str | None = None, em_tint: str | None = None, em_extra_rel: str | None = None, contrast: float = 1.12, sat_boost: float = 1.04, brightness: float = 1.0, gamma: float = 1.0) -> None:
        base = pp.quantize_pixel_art(
            load(raw_name), size,
            dither_strength=dither, outline=outline, opaque_full=opaque_full,
            contrast=contrast, sat_boost=sat_boost, brightness=brightness, gamma=gamma,
        )
        p = pp.save_pixel_png(base, ASSETS_DIR / dst_rel)
        written.append(p)
        if emissive_name and em_dst_rel and (cache / f"{emissive_name}.png").exists():
            em = pp.quantize_emissive_mask(load(emissive_name), base, size, max_pct=4.4, luma_threshold=42, tint_hex=em_tint)
            ep_path = pp.save_pixel_png(em, ASSETS_DIR / em_dst_rel)
            written.append(ep_path)
            if em_extra_rel:
                written.append(pp.save_pixel_png(em, ASSETS_DIR / em_extra_rel))

    # 1. Hero Buildings & Drone (non-tiling -> crisp color-matched Anuken outline!)
    save_sprite("C1_idle", "sprites/buildings/C1_idle.png", (320, 320), outline=True, dither=0.14, emissive_name="C1_idle_emissive", em_dst_rel="sprites/buildings/C1_emissive.png", em_tint="#EBD296", contrast=1.14, sat_boost=1.06)
    save_sprite("C1_top", "sprites/buildings/C1_top.png", (320, 320), outline=True, dither=0.12, contrast=1.14)
    save_sprite("K1_idle", "sprites/buildings/K1_idle.png", (128, 128), outline=True, dither=0.14, emissive_name="K1_idle_emissive", em_dst_rel="sprites/buildings/K1_emissive.png", em_tint="#E68B3A", contrast=1.14)
    save_sprite("K1_top", "sprites/buildings/K1_top.png", (128, 128), outline=True, dither=0.12, contrast=1.14)
    save_sprite("M1_idle", "sprites/buildings/M1_idle.png", (128, 128), outline=True, dither=0.14, contrast=1.14, sat_boost=1.08)
    save_sprite("M1_active", "sprites/buildings/M1_active.png", (128, 128), outline=True, dither=0.14, emissive_name="M1_active_emissive", em_dst_rel="sprites/buildings/M1_emissive.png", em_tint="#F0C05A", contrast=1.14, sat_boost=1.08)
    save_sprite("W1_idle", "sprites/buildings/W1_idle.png", (64, 64), outline=True, dither=0.12, emissive_name="W1_idle_emissive", em_dst_rel="sprites/buildings/W1_emissive.png", em_tint="#C95B4E", contrast=1.15)
    save_sprite("W1_turret", "sprites/buildings/W1_turret.png", (40, 40), outline=True, dither=0.10, contrast=1.16)
    save_sprite("player_drone", "sprites/units/player_drone.png", (44, 44), outline=True, dither=0.10, emissive_name="player_drone_emissive", em_dst_rel="sprites/units/player_drone_emissive.png", em_tint="#DEB86E", contrast=1.16)

    # 2. Connected Networks: V1 (tiling -> NO outline! ED-04b midtone lift + overwrite legacy V1_emissive.png!)
    for sh in V1_SHAPES:
        fn = V1_SHAPE_FILE[sh]
        extra = "sprites/buildings/V1_emissive.png" if sh == "straight" else None
        save_sprite(fn, f"sprites/buildings/{fn}.png", (64, 64), outline=False, dither=0.12, emissive_name=f"{fn}_emissive", em_dst_rel=f"sprites/buildings/{fn}_emissive.png", em_tint="#91B3BE", em_extra_rel=extra, contrast=1.12, brightness=1.18, gamma=0.78)
        frames = [
            pp.quantize_pixel_art(load(f"V1_tread_{sh}_f{fr}"), (64, 64), dither_strength=0.08, outline=False, contrast=1.12, brightness=1.20, gamma=0.78)
            for fr in range(8)
        ]
        strip = pp.build_strip_8f(frames, 64)
        written.append(pp.save_pixel_png(strip, ASSETS_DIR / f"sprites/buildings/V1_tread_{sh}.png"))
        if sh == "straight":
            written.append(pp.save_pixel_png(frames[0], ASSETS_DIR / "sprites/buildings/V1_tread.png"))

    save_sprite("V1_dock", "sprites/buildings/V1_dock.png", (64, 64), outline=False, dither=0.10, emissive_name="V1_dock_emissive", em_dst_rel="sprites/buildings/V1_dock_emissive.png", em_tint="#91B3BE", brightness=1.16, gamma=0.80)
    em_tint_map = {"V4": "#DEB86E", "V5": "#91B3BE", "V6": "#91B3BE", "V7": "#E68B3A", "V9": "#6B9E68"}
    for b in ("V4", "V5", "V6", "V7", "V9"):
        save_sprite(f"{b}_idle", f"sprites/buildings/{b}_idle.png", (64, 64), outline=True, dither=0.12, emissive_name=f"{b}_idle_emissive", em_dst_rel=f"sprites/buildings/{b}_emissive.png", em_tint=em_tint_map[b], contrast=1.14, brightness=1.10, gamma=0.86)
    for sh in V1_SHAPES:
        fn = V8B_SHAPE_FILE[sh]
        save_sprite(fn, f"sprites/buildings/{fn}.png", (64, 64), outline=False, dither=0.12, contrast=1.14, brightness=1.10, gamma=0.86)

    # 3. 4x4 Bitmask Atlases: T1b_atlas.png & gravel_road_atlas.png (256x256, NO outline! ED-04b midtone lift!)
    save_sprite("T1b_idle", "sprites/buildings/T1b_idle.png", (64, 64), outline=False, dither=0.14, emissive_name="T1b_idle_emissive", em_dst_rel="sprites/buildings/T1b_emissive.png", em_tint="#6B9E68", brightness=1.18, gamma=0.78)
    t1b_tiles = [pp.quantize_pixel_art(load(f"T1b_mask_{m}"), (64, 64), dither_strength=0.14, outline=False, contrast=1.12, brightness=1.18, gamma=0.78) for m in range(16)]
    written.append(pp.save_pixel_png(pp.build_atlas_4x4(t1b_tiles, 64), ASSETS_DIR / "sprites/buildings/T1b_atlas.png"))

    gravel_tiles = [pp.quantize_pixel_art(load(f"gravel_mask_{m}"), (64, 64), dither_strength=0.16, outline=False, contrast=1.10, brightness=1.18, gamma=0.80) for m in range(16)]
    written.append(pp.save_pixel_png(pp.build_atlas_4x4(gravel_tiles, 64), ASSETS_DIR / "tiles/gravel_road_atlas.png"))

    # 4. Terrain & Props (ED-04b balanced luminance <1.5% spread + >=6 earthy colors per tile!)
    plains_raw = [load(f"biome_plains_forest_{v}") for v in ("a", "b", "c", "d")]
    for v, im in zip(("a", "b", "c", "d"), pp.craft_seamless_terrain_variants(plains_raw, "plains", 64)):
        written.append(pp.save_pixel_png(im, ASSETS_DIR / f"tiles/biome_plains_forest_{v}.png"))
    rocky_raw = [load(f"biome_rocky_hills_{v}") for v in ("a", "b", "c", "d")]
    for v, im in zip(("a", "b", "c", "d"), pp.craft_seamless_terrain_variants(rocky_raw, "rocky", 64)):
        written.append(pp.save_pixel_png(im, ASSETS_DIR / f"tiles/biome_rocky_hills_{v}.png"))
    water_im = pp.craft_seamless_terrain_variants([load("water_deep")], "water", 64)[0]
    written.append(pp.save_pixel_png(water_im, ASSETS_DIR / "tiles/water_deep.png"))
    for d in ("n", "e", "s", "w"):
        save_sprite(f"water_shore_{d}", f"tiles/water_shore_{d}.png", (64, 64), outline=False, opaque_full=True, dither=0.20, contrast=1.10)
    for prop in ("prop_tree_a", "prop_tree_b", "prop_rock_a"):
        save_sprite(prop, f"tiles/{prop}.png", (64, 64), outline=True, dither=0.14, contrast=1.12)

    # 5. ALL 19/19 Deposits (12 full-bleed beds NO outline + 7 cluster deposits WITH outline!)
    for dep in FULL_BLEED_DEPOSITS:
        save_sprite(f"deposit_{dep}", f"tiles/deposit_{dep}.png", (64, 64), outline=False, opaque_full=True, dither=0.18, contrast=1.14, sat_boost=1.06)
    for dep in CLUSTER_DEPOSITS:
        save_sprite(f"deposit_{dep}", f"tiles/deposit_{dep}.png", (64, 64), outline=True, opaque_full=False, dither=0.14, contrast=1.14, sat_boost=1.06)

    # 6. ALL 20 Resource Icons (64x64 UI + 28x28 crisp belt icons!)
    for res_id in ALL_ICON_RES:
        save_sprite(f"icon_res_{res_id}", f"icons/resources/{res_id}.png", (64, 64), outline=True, dither=0.10, contrast=1.15, sat_boost=1.08)
        save_sprite(f"icon_res_{res_id}", f"icons/resources/{res_id}_belt.png", (28, 28), outline=True, dither=0.06, contrast=1.18, sat_boost=1.10)

    # 7. All 12 Slice Building Icons (64x64 crisp pixel icons!)
    for bid in SLICE_BUILDINGS:
        save_sprite(f"icon_bldg_{bid}", f"icons/buildings/{bid}.png", (64, 64), outline=True, dither=0.10, contrast=1.16, sat_boost=1.06)

    return written


def build_contact_sheet() -> Path:
    """
    Assembles qa-reports/previews/art_lock_earthy_sheet.png showing the ENTIRE ED-04 ART LOCK
    slice at crisp nearest-neighbor pixel zoom over mossy plains_forest terrain!
    """
    from PIL import Image, ImageDraw, ImageFont
    import earthy_palette as ep

    PREVIEW_DIR.mkdir(parents=True, exist_ok=True)
    W, H = 1760, 1280
    bg = ep._hex_to_rgb("#1D2126")
    panel_bg = ep._hex_to_rgb("#262A30")
    brass = ep._hex_to_rgb("#C69B53")
    parch = ep._hex_to_rgb("#EAE5DA")
    muted = ep._hex_to_rgb("#9BA2A8")
    stone_ln = ep._hex_to_rgb("#464E56")

    sheet = Image.new("RGBA", (W, H), (*bg, 255))
    draw = ImageDraw.Draw(sheet)

    def get_font(sz: int):
        for path in (r"c:\MInd\assets\fonts\BeVietnamPro-SemiBold.ttf", r"C:\Windows\Fonts\segoeui.ttf", r"C:\Windows\Fonts\consola.ttf"):
            if os.path.exists(path):
                try:
                    return ImageFont.truetype(path, sz)
                except Exception:
                    pass
        return ImageFont.load_default()

    f_title = get_font(22)
    f_hdr = get_font(14)
    f_lbl = get_font(11)

    def load_a(rel: str) -> Image.Image:
        return Image.open(ASSETS_DIR / rel).convert("RGBA")

    def paste_near(im: Image.Image, x: int, y: int, scale: int = 1) -> None:
        if scale != 1:
            im = im.resize((im.width * scale, im.height * scale), Image.Resampling.NEAREST)
        sheet.alpha_composite(im, (x, y))

    def tile_bg(x: int, y: int, cols: int, rows: int, variants=("a", "b", "c", "d"), prefix="biome_plains_forest") -> None:
        tiles = [load_a(f"tiles/{prefix}_{v}.png") for v in variants]
        for r in range(rows):
            for c in range(cols):
                paste_near(tiles[(r * 3 + c * 5) % len(tiles)], x + c * 64, y + r * 64, 1)

    def box(x: int, y: int, w: int, h: int, title: str) -> None:
        draw.rectangle([x, y, x + w, y + h], fill=(*panel_bg, 255), outline=(*stone_ln, 255), width=2)
        draw.line([(x, y), (x + w, y)], fill=(*brass, 255), width=2)
        draw.text((x + 10, y + 6), title, fill=(*brass, 255), font=f_hdr)

    # Header banner
    draw.rectangle([0, 0, W, 50], fill=(*ep._hex_to_rgb("#121519"), 255))
    draw.line([(0, 50), (W, 50)], fill=(*brass, 255), width=2)
    draw.text((20, 12), "ED-04 ART LOCK — CRISP EARTHY PIXEL-DIORAMA (64x64 px/tile · Nearest-Neighbor · 57-Color Palette · Bayer 4x4 · 0 ALPHA_FRINGE)", fill=(*parch, 255), font=f_title)

    # 1. ALL 19/19 Deposits over plains_forest (top-left)
    box(16, 66, 860, 356, "1. ALL 19/19 DEPOSITS (12 Seamless Beds + 7 Outlined 3D Clusters @ 64x64) + iron_ingot Icon")
    plains_a = load_a("tiles/biome_plains_forest_a.png")
    for idx, dep in enumerate(ALL_DEPOSITS):
        gx = idx % 10
        gy = idx // 10
        tx = 30 + gx * 82
        ty = 104 + gy * 102
        paste_near(plains_a, tx, ty, 1)
        paste_near(load_a(f"tiles/deposit_{dep}.png"), tx, ty, 1)
        draw.text((tx, ty + 68), dep[:11], fill=(*parch, 255), font=f_lbl)
    # Show iron_ingot icon in slot 20
    tx, ty = 30 + 9 * 82, 104 + 1 * 102
    paste_near(load_a("icons/resources/iron_ingot.png"), tx, ty, 1)
    draw.text((tx, ty + 68), "iron_ingot", fill=(*brass, 255), font=f_lbl)

    # Terrain & Water strip inside bottom of section 1
    y_ter = 318
    for i, (lbl, rel) in enumerate([
        ("plains_a", "tiles/biome_plains_forest_a.png"),
        ("plains_b", "tiles/biome_plains_forest_b.png"),
        ("rocky_a", "tiles/biome_rocky_hills_a.png"),
        ("rocky_b", "tiles/biome_rocky_hills_b.png"),
        ("water", "tiles/water_deep.png"),
        ("shore_n", "tiles/water_shore_n.png"),
        ("shore_e", "tiles/water_shore_e.png"),
        ("tree_a", "tiles/prop_tree_a.png"),
        ("tree_b", "tiles/prop_tree_b.png"),
        ("rock_a", "tiles/prop_rock_a.png"),
    ]):
        px = 30 + i * 82
        paste_near(plains_a, px, y_ter, 1)
        paste_near(load_a(rel), px, y_ter, 1)
        draw.text((px, y_ter + 68), lbl, fill=(*muted, 255), font=f_lbl)

    # 2. Hero Buildings + Drone over mossy plains (top-right)
    box(892, 66, 852, 412, "2. HERO BUILDINGS & DRONE (C1 320px · K1 128px · M1 128px · W1 64px · Drone 44px)")
    tile_bg(908, 100, 13, 5)
    # C1 (320x320)
    paste_near(load_a("sprites/buildings/C1_idle.png"), 920, 104, 1)
    paste_near(load_a("sprites/buildings/C1_top.png"), 920, 104, 1)
    draw.text((1030, 428), "C1 Citadel (5x5)", fill=(*parch, 255), font=f_lbl)
    # K1 over iron_ore!
    for dy in range(2):
        for dx in range(2):
            paste_near(load_a("tiles/deposit_iron_ore.png"), 1268 + dx * 64, 128 + dy * 64, 1)
    paste_near(load_a("sprites/buildings/K1_idle.png"), 1268, 128, 1)
    paste_near(load_a("sprites/buildings/K1_top.png"), 1268, 128, 1)
    draw.text((1282, 260), "K1 Drill over iron", fill=(*parch, 255), font=f_lbl)
    # M1 active terracotta kiln
    paste_near(load_a("sprites/buildings/M1_active.png"), 1428, 128, 1)
    draw.text((1442, 260), "M1 Kiln (active)", fill=(*parch, 255), font=f_lbl)
    # M1 idle
    paste_near(load_a("sprites/buildings/M1_idle.png"), 1588, 128, 1)
    draw.text((1604, 260), "M1 Kiln (idle)", fill=(*parch, 255), font=f_lbl)
    # W1 + turret (2x zoom!) & PlayerDrone (2x zoom!)
    paste_near(load_a("sprites/buildings/W1_idle.png"), 1284, 300, 1)
    paste_near(load_a("sprites/buildings/W1_turret.png"), 1296, 312, 1)
    draw.text((1278, 372), "W1 (1x)", fill=(*parch, 255), font=f_lbl)
    paste_near(load_a("sprites/buildings/W1_idle.png"), 1368, 286, 2)
    paste_near(load_a("sprites/buildings/W1_turret.png"), 1392, 310, 2)
    draw.text((1396, 420), "W1 (2x zoom)", fill=(*brass, 255), font=f_lbl)
    paste_near(load_a("sprites/units/player_drone.png"), 1546, 304, 2)
    draw.text((1544, 404), "PlayerDrone (2x)", fill=(*brass, 255), font=f_lbl)

    # 3. V1 6-Shape Conveyor Circuit + Belt Items (middle-left)
    box(16, 438, 860, 240, "3. V1 CONVEYOR 6-SHAPE CIRCUIT + DOCK + 8-FRAME TREAD + 28px BELT ICONS")
    tile_bg(30, 472, 13, 3)
    def put_v1(col: int, row: int, fname: str, tread_name: str | None = None, rot: int = 0, dock: bool = False) -> None:
        base = load_a(f"sprites/buildings/{fname}.png").rotate(rot, expand=False)
        px, py = 30 + col * 64, 472 + row * 64
        paste_near(base, px, py, 1)
        if tread_name:
            tr = load_a(f"sprites/buildings/{tread_name}.png").crop((0, 0, 64, 64)).rotate(rot, expand=False)
            paste_near(tr, px, py, 1)
        if dock:
            dk = load_a("sprites/buildings/V1_dock.png").rotate(rot, expand=False)
            paste_near(dk, px, py, 1)

    for c in range(6):
        put_v1(c, 0, V1_SHAPE_FILE[V1_SHAPES[c]], f"V1_tread_{V1_SHAPES[c]}")
        draw.text((38 + c * 64, 540), V1_SHAPES[c], fill=(*parch, 255), font=f_lbl)
    # Continuous flush circuit demo: (7,1) S->N -> (7,0) bend_r -> (8,0) straight -> (9,0) bend_r(-90) -> (9,1) bend_l -> (10,1) -> (11,1) dock!
    put_v1(7, 1, "V1_idle", "V1_tread_straight", 90)
    put_v1(7, 0, "V1_bend_r", "V1_tread_bend_r", 0)
    put_v1(8, 0, "V1_idle", "V1_tread_straight", 0)
    put_v1(9, 0, "V1_bend_r", "V1_tread_bend_r", -90)
    put_v1(9, 1, "V1_bend_l", "V1_tread_bend_l", 0)
    put_v1(10, 1, "V1_idle", "V1_tread_straight", 0)
    put_v1(11, 1, "V1_idle", "V1_tread_straight", 0, dock=True)
    draw.text((484, 606), "Flush S->N->E->S->E + V1_dock", fill=(*brass, 255), font=f_lbl)
    # Junctions row
    for i, b in enumerate(("V4", "V5", "V6", "V7")):
        px, py = 30 + i * 74, 594
        paste_near(load_a(f"sprites/buildings/{b}_idle.png"), px, py, 1)
        draw.text((px + 18, py + 66), b, fill=(*parch, 255), font=f_lbl)
    # 28px belt items preview strip
    for i, r in enumerate(("iron_ore", "copper_ore", "coal", "stone", "wood", "iron_ingot", "clay", "sulfur", "ice")):
        paste_near(load_a(f"icons/resources/{r}_belt.png"), 360 + i * 48, 610, 1)

    # 4. V8b 6-Shape Pipes + V9 Valve (bottom-left)
    box(16, 694, 860, 200, "4. V8b SLATE-GLASS FLANGED PIPES (6 SHAPES) + V9 BRASS CHECK-VALVE")
    tile_bg(30, 728, 13, 2, prefix="biome_rocky_hills")
    for c, sh in enumerate(V1_SHAPES):
        paste_near(load_a(f"sprites/buildings/{V8B_SHAPE_FILE[sh]}.png"), 30 + c * 74, 738, 1)
        draw.text((38 + c * 74, 808), sh, fill=(*parch, 255), font=f_lbl)
    # Connected pipe chain with V9 valve
    paste_near(load_a("sprites/buildings/V8b_idle.png"), 504, 738, 1)
    paste_near(load_a("sprites/buildings/V9_idle.png"), 568, 738, 1)
    paste_near(load_a("sprites/buildings/V8b_idle.png"), 632, 738, 1)
    paste_near(load_a("sprites/buildings/V8b_cross.png"), 696, 738, 1)
    paste_near(load_a("sprites/buildings/V8b_idle.png"), 760, 738, 1)
    draw.text((540, 808), "Flush Flange Chain + V9 Valve", fill=(*brass, 255), font=f_lbl)

    # 5. T1b Fortress & Gravel Road Courtyard (middle-right)
    box(892, 494, 852, 400, "5. T1b MODULAR WALL ATLAS & GRAVEL ROAD COURTYARD (4x4 Bitmask @ 256x256)")
    tile_bg(908, 528, 13, 5, prefix="biome_plains_forest")
    gr_atlas = load_a("tiles/gravel_road_atlas.png")
    t1_atlas = load_a("sprites/buildings/T1b_atlas.png")
    def get_mask(atlas: Image.Image, m: int) -> Image.Image:
        gx, gy = (m % 4) * 64, (m // 4) * 64
        return atlas.crop((gx, gy, gx + 64, gy + 64))
    # Courtyard 5x3 gravel road
    gr_grid = [
        [6, 10, 14, 10, 12],
        [5,  0,  5,  0,  5],
        [3, 10, 11, 10,  9],
    ]
    for r in range(3):
        for c in range(5):
            m = gr_grid[r][c]
            if m > 0:
                paste_near(get_mask(gr_atlas, m), 972 + c * 64, 592 + r * 64, 1)
    # T1b fortress ring 5x3 around right side
    wall_grid = [
        [6, 10, 10, 10, 12],
        [5,  0,  0,  0,  5],
        [3, 10, 10, 10,  9],
    ]
    for r in range(3):
        for c in range(5):
            m = wall_grid[r][c]
            if m > 0:
                paste_near(get_mask(t1_atlas, m), 1356 + c * 64, 592 + r * 64, 1)
    # Put W1 inside fortress courtyard
    paste_near(load_a("sprites/buildings/W1_idle.png"), 1484, 656, 1)
    paste_near(load_a("sprites/buildings/W1_turret.png"), 1496, 668, 1)
    draw.text((1000, 800), "gravel_road_atlas (bitmask courtyard)", fill=(*parch, 255), font=f_lbl)
    draw.text((1380, 800), "T1b_atlas (bitmask bunker + W1)", fill=(*parch, 255), font=f_lbl)

    # 6. 9-Slice Earthy Brass UI Pack + 12 Building Icons + Palette Swatches (bottom)
    box(16, 910, 1728, 354, "6. EARTHY STONE/BRASS 9-SLICE UI PACK, 12 BUILDING ICONS & 57-COLOR EARTHY TACTICAL PALETTE")
    ui_names = [
        ("panel", "ui/panel_cyber.png"),
        ("elevated", "ui/panel_cyber_elevated.png"),
        ("card", "ui/card_cyber.png"),
        ("selected", "ui/card_cyber_selected.png"),
        ("btn_norm", "ui/btn_cyber_normal.png"),
        ("btn_hov", "ui/btn_cyber_hover.png"),
        ("btn_act", "ui/btn_cyber_active.png"),
    ]
    for i, (lbl, rel) in enumerate(ui_names):
        px = 34 + i * 100
        paste_near(load_a(rel), px, 948, 1)
        draw.text((px + 4, 1020), lbl, fill=(*parch, 255), font=f_lbl)

    # 12 slice building icons
    for i, bid in enumerate(SLICE_BUILDINGS):
        px = 780 + i * 78
        paste_near(load_a("ui/card_cyber.png"), px, 948, 1)
        paste_near(load_a(f"icons/buildings/{bid}.png"), px, 948, 1)
        draw.text((px + 20, 1020), bid, fill=(*brass, 255), font=f_lbl)

    # Full 57-color palette ramp swatches
    ry = 1054
    for ramp_name, colors in ep.PALETTE_RAMPS.items():
        draw.text((34, ry + 2), ramp_name, fill=(*muted, 255), font=f_lbl)
        for j, hx in enumerate(colors):
            rgb = ep._hex_to_rgb(hx)
            sx = 180 + j * 42
            draw.rectangle([sx, ry, sx + 38, ry + 16], fill=(*rgb, 255), outline=(*stone_ln, 255))
        ry += 20

    out = PREVIEW_DIR / "art_lock_earthy_sheet.png"
    sheet.save(out, format="PNG", optimize=True)
    print(f"[SHEET] Saved {out} ({out.stat().st_size // 1024} KB)")
    return out


def main() -> None:
    # Blender passes args after `--`
    argv = sys.argv
    if "--" in argv:
        argv = argv[argv.index("--") + 1:]
    else:
        argv = []
    ap = argparse.ArgumentParser()
    ap.add_argument("--all", action="store_true")
    ap.add_argument("--only", type=str, default="")
    ap.add_argument("--skip-render", action="store_true")
    ap.add_argument("--render-only", action="store_true")
    ap.add_argument("--sheet-only", action="store_true")
    args = ap.parse_args(argv)

    if args.sheet_only:
        build_contact_sheet()
        return

    render_time = 0.0
    if not args.skip_render:
        if not HAS_BPY:
            raise RuntimeError("Blender bpy is required for rendering. Use --skip-render for system Python postprocess.")
        only_set = {s.strip() for s in args.only.split(",") if s.strip()} if args.only else None
        render_time = render_all(only_set=only_set)

    if args.render_only:
        print(f"[EARTHY] --render-only complete in {render_time:.2f}s.")
        return

    written = postprocess_all()
    sheet = build_contact_sheet()

    # Add UI pack to verification pass
    ui_paths = list((ASSETS_DIR / "ui").glob("*.png"))
    rep = pp.verify_pixel_art(written + ui_paths)
    print("=" * 72)
    print(f"[VERIFY] Files checked:      {rep['checked_files']}")
    print(f"[VERIFY] ALPHA_FRINGE px:    {rep['alpha_fringe_total_px']} (files: {len(rep['alpha_fringe_files'])})")
    print(f"[VERIFY] Off-palette files:  {len(rep['off_palette_files'])}")
    print(f"[VERIFY] Max emissive %:     {rep['max_emissive_pct']:.2f}% (over: {rep['emissive_over']})")
    print(f"[VERIFY] Emissive map:       {rep['emissive_stats']}")
    print(f"[VERIFY] Total assets/ MB:   {rep['assets_total_mb']:.2f} MB (limit 45.0 MB)")
    print(f"[VERIFY] Render time:        {render_time:.2f}s")
    print(f"[VERIFY] Sheet:              {sheet}")
    print(f"[VERIFY] OVERALL OK:         {rep['ok']}")
    if rep["alpha_fringe_files"]:
        print("[FAIL] Fringe:", rep["alpha_fringe_files"][:10])
    if rep["off_palette_files"]:
        print("[FAIL] Off-palette:", rep["off_palette_files"][:10])
    print("=" * 72)


if __name__ == "__main__":
    main()
