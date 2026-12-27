"""
WARM-SESSION Cycles OptiX Driver for MInd Tactical Neo-Cyber Gate 0 (3x Supersample = 192 px/tile).

Optimizations:
- Initializes Blender Cycles OptiX + World + Cameras + Lights + PBR Materials ONCE!
- Clears ONLY objects inside the `BuildRoot` collection between assets.
- Zero `read_factory_settings` rebuild overhead -> blazing fast RTX 5070 renders.

Usage:
  blender.exe -b -P tools/blender_forge/render_cyber.py -- --scope gate0
"""
from __future__ import annotations

import argparse
import os
import sys
import time

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import bpy
import setup_env
import cyber_materials
import hero_buildings as hb
import network_kits as nk

CACHE_DIR = os.path.join(SCRIPT_DIR, "_cache_cyber")


def _clear_build_root(col: bpy.types.Collection) -> None:
    objs = list(col.objects)
    meshes_to_drop = set()
    curves_to_drop = set()
    lights_to_drop = set()
    for obj in objs:
        data = obj.data
        if obj.type == "MESH" and data is not None:
            meshes_to_drop.add(data)
        elif obj.type == "CURVE" and data is not None:
            curves_to_drop.add(data)
        elif obj.type == "LIGHT" and data is not None:
            lights_to_drop.add(data)
        bpy.data.objects.remove(obj, do_unlink=True)
    for m in meshes_to_drop:
        if m.users == 0:
            bpy.data.meshes.remove(m)
    for c in curves_to_drop:
        if c.users == 0:
            bpy.data.curves.remove(c)
    for l in lights_to_drop:
        if l.users == 0:
            bpy.data.lights.remove(l)


def _set_rig_scale(lights: list[bpy.types.Object], scale: float, crisp: bool) -> None:
    base_locs = {
        "KeySun": (-8.0, 8.0, 6.5),
        "FillArea": (5.5, -5.0, 6.0),
        "RimArea": (4.5, 6.5, 4.2),
        "BounceArea": (-5.5, -4.5, 3.0),
    }
    base_energies = {
        "KeySun": 4.8,
        "FillArea": 125.0,
        "RimArea": 135.0,
        "BounceArea": 48.0,
    }
    for obj in lights:
        loc = base_locs.get(obj.name)
        if loc is not None:
            obj.location = (loc[0] * scale, loc[1] * scale, loc[2] * scale)
        if obj.data.type == "SUN":
            obj.data.energy = base_energies[obj.name]
            import math
            from mathutils import Vector
            vec = Vector((0.0, 0.0, 0.0)) - obj.location
            obj.rotation_euler = vec.to_track_quat("-Z", "Y").to_euler()
            obj.data.angle = math.radians(3.2 if crisp else 10.0)
        else:
            obj.data.energy = base_energies.get(obj.name, 80.0) * (scale ** 2)
            obj.data.size = (7.0 if obj.name == "FillArea" else 5.5) * scale


def _render_emissive_clean(filepath: str, col: bpy.types.Collection, holdout_mat: bpy.types.Material, lights: list[bpy.types.Object], samples: int = 20) -> None:
    scene = bpy.context.scene
    orig_samples = scene.cycles.samples
    orig_exposure = scene.view_settings.exposure
    orig_transform = scene.view_settings.view_transform
    orig_look = scene.view_settings.look

    world_bg = None
    orig_world_strength = 0.0
    if scene.world and scene.world.use_nodes:
        for node in scene.world.node_tree.nodes:
            if node.type == "BACKGROUND":
                world_bg = node
                orig_world_strength = node.inputs["Strength"].default_value
                node.inputs["Strength"].default_value = 0.0

    for lo in lights:
        lo.hide_render = True
    hidden_local_lights = []
    hidden_catchers = []
    saved_mats = []

    for obj in col.objects:
        if obj.type == "LIGHT" and not obj.hide_render:
            obj.hide_render = True
            hidden_local_lights.append(obj)
        elif obj.type in ("MESH", "CURVE") and not obj.hide_render:
            if obj.is_shadow_catcher:
                obj.hide_render = True
                hidden_catchers.append(obj)
                continue
            orig_slots = [s.material for s in obj.material_slots]
            saved_mats.append((obj, orig_slots))
            if not orig_slots:
                obj.data.materials.append(holdout_mat)
            else:
                for i, mat in enumerate(orig_slots):
                    if not (mat and mat.get("is_emissive", False)):
                        obj.material_slots[i].material = holdout_mat

    scene.cycles.samples = samples
    scene.cycles.use_denoising = False
    scene.view_settings.view_transform = "Standard"
    try:
        scene.view_settings.look = "None"
    except Exception:
        pass
    scene.view_settings.exposure = 0.0

    try:
        setup_env.render_to_file(filepath)
    finally:
        for obj, orig_slots in saved_mats:
            for i, mat in enumerate(orig_slots):
                if i < len(obj.material_slots):
                    obj.material_slots[i].material = mat
        for obj in hidden_catchers:
            obj.hide_render = False
        for obj in hidden_local_lights:
            obj.hide_render = False
        for lo in lights:
            lo.hide_render = False
        if world_bg is not None:
            world_bg.inputs["Strength"].default_value = orig_world_strength
        scene.cycles.samples = orig_samples
        scene.cycles.use_denoising = True
        scene.view_settings.view_transform = orig_transform
        try:
            scene.view_settings.look = orig_look
        except Exception:
            pass
        scene.view_settings.exposure = orig_exposure


def render_gate0_cyber(only_set: set[str] | None = None) -> None:
    os.makedirs(CACHE_DIR, exist_ok=True)
    t_total = time.perf_counter()

    # ONCE per warm session! (Sharp Studio Neo-Cyber settings)
    setup_env.clear_scene()
    backend = setup_env.configure_cycles(samples=64, res_x=192, res_y=192, use_denoise=True)
    # Cool-steel world bounce calibrated so matte carbon #18202C bevels & raking self-shadows POP!
    scene = bpy.context.scene
    for n in scene.world.node_tree.nodes:
        if n.type == "BACKGROUND":
            n.inputs["Color"].default_value = (0.26, 0.32, 0.42, 1.0)
            n.inputs["Strength"].default_value = 0.85
    scene.view_settings.exposure = 0.30

    ortho_cam = setup_env.add_ortho_camera(ortho_scale=1.0)
    icon_cam = setup_env.add_tilted_icon_camera(ortho_scale=0.92)
    scene.camera = ortho_cam
    rig_lights = setup_env.setup_industrial_lights(scale=1.0, crisp_shadows=True)
    pal = cyber_materials.get_cyber_palette()

    build_col = bpy.data.collections.new("BuildRoot")
    scene.collection.children.link(build_col)

    def run_job(
        name: str,
        res: int,
        ortho_scale: float,
        build_fn,
        samples: int = 64,
        shadow_catcher: bool = False,
        emissive: bool = False,
        tilted: bool = False,
        light_scale: float = 1.0,
        crisp_shadows: bool = True,
        glow_lights: list[tuple[str, tuple[float, float, float], tuple[float, float, float], float, float]] | None = None,
    ) -> None:
        if only_set is not None and name not in only_set:
            return
        t0 = time.perf_counter()
        _clear_build_root(build_col)
        scene.render.resolution_x = res
        scene.render.resolution_y = res
        scene.cycles.samples = samples
        cam = icon_cam if tilted else ortho_cam
        cam.data.ortho_scale = ortho_scale
        scene.camera = cam
        _set_rig_scale(rig_lights, light_scale, crisp_shadows)

        # SD-03: shadow_catcher forced OFF on all renders (no clipped grey squares!)
        if shadow_catcher and False:
            pass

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
        out_path = os.path.join(CACHE_DIR, f"{name}.png")
        setup_env.render_to_file(out_path)

        if emissive:
            em_path = os.path.join(CACHE_DIR, f"{name}_emissive.png")
            _render_emissive_clean(em_path, build_col, pal["holdout"], rig_lights, samples=20)

        print(f"[CYBER] {name:<26} ({res:3d}px, {backend}) {time.perf_counter() - t0:.2f}s")

    # --- 3x Supersample (192 px/tile -> downscale to 64 px/tile!) ---
    # 1. C1 Core (5x5 -> raw 960 -> final 320)
    run_job("C1_idle", 960, 5.0, lambda p, c: hb.build_c1_core(p, c, True, False), samples=96, emissive=True, light_scale=1.6, glow_lights=[("C1Glow", (0, 0, 1.35), (0.13, 0.83, 0.93), 18.0, 0.42)])
    run_job("C1_top", 960, 5.0, lambda p, c: hb.build_c1_core(p, c, False, True), samples=80, light_scale=1.6)

    # 2. K1 Drill (2x2 -> raw 384 -> final 128)
    run_job("K1_idle", 384, 2.0, lambda p, c: hb.build_k1_drill(p, c, True, False), samples=80, emissive=True, light_scale=1.0)
    run_job("K1_top", 384, 2.0, lambda p, c: hb.build_k1_drill(p, c, False, True), samples=64, light_scale=1.0)

    # 3. V1 Mag-Lev Conveyor + Scrolling Tread Strip (1x1 -> raw 192 -> final 64)
    run_job("V1_idle", 192, 1.0, hb.build_v1_conveyor, samples=64, emissive=True, light_scale=0.8)
    run_job("V1_tread", 192, 1.0, hb.build_v1_tread, samples=64, light_scale=0.8)

    # 4. M1 Plasma Furnace (2x2 -> raw 384 -> final 128)
    run_job("M1_idle", 384, 2.0, lambda p, c: hb.build_m1_smelter(p, c, active=False), samples=64, light_scale=1.0)
    run_job("M1_active", 384, 2.0, lambda p, c: hb.build_m1_smelter(p, c, active=True), samples=80, emissive=True, light_scale=1.0, glow_lights=[("M1Glow", (-0.32, -0.08, 0.88), (0.98, 0.57, 0.24), 16.0, 0.24)])

    # 5. T1b Cyber Bunker Wall (1x1 -> raw 192 -> final 64)
    run_job("T1b_idle", 192, 1.0, hb.build_t1b_wall, samples=64, emissive=True, light_scale=0.8)

    # 6. W1 Pulse Turret (Base 192 -> 64, Turret 120 -> 40)
    run_job("W1_idle", 192, 1.0, hb.build_w1_base, samples=64, emissive=True, light_scale=0.8)
    run_job("W1_turret", 120, 0.60, hb.build_w1_turret, samples=64, light_scale=0.75)

    # 7. PlayerDrone (132 -> 44)
    run_job("player_drone", 132, 0.66, hb.build_player_drone, samples=80, emissive=True, light_scale=0.75)

    # 8. Gate 0+ CC0 PBR Cyber Terrain: plains_forest (a..d), rocky_hills (a..d), water_deep, water_shore (n/e/s/w)
    for v in ("a", "b", "c", "d"):
        run_job(f"biome_plains_forest_{v}", 192, 1.0, lambda p, c, v=v: hb.build_plains_tile(v, p, c), samples=48, light_scale=0.85, crisp_shadows=True)
    for v in ("a", "b", "c", "d"):
        run_job(f"biome_rocky_hills_{v}", 192, 1.0, lambda p, c, v=v: hb.build_rocky_tile(v, p, c), samples=48, light_scale=0.85, crisp_shadows=True)
    run_job("water_deep", 192, 1.0, hb.build_water_deep, samples=48, light_scale=0.85, crisp_shadows=False)
    for d in ("n", "e", "s", "w"):
        run_job(f"water_shore_{d}", 192, 1.0, lambda p, c, d=d: hb.build_water_shore(d, p, c), samples=48, light_scale=0.85, crisp_shadows=True)

    # 9. Full-Bleed Embedded Mineral Veins + Layered 3D Bio-Canopy Wood (192 -> 64)
    for kind in ("stone", "iron_ore", "copper_ore", "coal", "wood"):
        run_job(f"deposit_{kind}", 192, 1.0, lambda p, c, k=kind: hb.build_deposit(k, p, c, icon_mode=False), samples=56, light_scale=0.82)

    # 10. HD 3D Environmental Props (192 -> 64 transparent + crisp rim)
    run_job("prop_tree_a", 192, 1.0, hb.build_prop_tree_a, samples=56, light_scale=0.82)
    run_job("prop_tree_b", 192, 1.0, hb.build_prop_tree_b, samples=56, light_scale=0.82)
    run_job("prop_rock_a", 192, 1.0, hb.build_prop_rock_a, samples=56, light_scale=0.82)

    # 11. Crisp 3/4 Tilted HD Resource Icons (192 -> 64)
    for kind in ("stone", "iron_ore", "copper_ore", "coal", "wood", "iron_ingot"):
        run_job(f"icon_res_{kind}", 192, 0.92, lambda p, c, k=kind: hb.build_deposit(k, p, c, icon_mode=True), samples=64, tilted=True, light_scale=0.85)

    print(f"[CYBER] WARM-SESSION GATE 0+ (SD-03) COMPLETE via {backend} in {time.perf_counter() - t_total:.2f}s total!")


def render_jx128_cyber(only_set: set[str] | None = None) -> None:
    """JX-04 Gate 0++ Ultra-HD 128x128 px/tile + ALL 6-shape belts/pipes + 8-frame strips + 4x4 bitmask atlases."""
    os.makedirs(CACHE_DIR, exist_ok=True)
    t_total = time.perf_counter()

    setup_env.clear_scene()
    backend = setup_env.configure_cycles(samples=64, res_x=256, res_y=256, use_denoise=True)
    scene = bpy.context.scene
    for n in scene.world.node_tree.nodes:
        if n.type == "BACKGROUND":
            n.inputs["Color"].default_value = (0.26, 0.32, 0.42, 1.0)
            n.inputs["Strength"].default_value = 0.85
    scene.view_settings.exposure = 0.30

    ortho_cam = setup_env.add_ortho_camera(ortho_scale=1.0)
    icon_cam = setup_env.add_tilted_icon_camera(ortho_scale=0.92)
    scene.camera = ortho_cam
    rig_lights = setup_env.setup_industrial_lights(scale=1.0, crisp_shadows=True)
    pal = cyber_materials.get_cyber_palette()

    build_col = bpy.data.collections.new("BuildRoot")
    scene.collection.children.link(build_col)

    def run_job(
        name: str,
        res: int,
        ortho_scale: float,
        build_fn,
        samples: int = 64,
        emissive: bool = False,
        tilted: bool = False,
        light_scale: float = 1.0,
        crisp_shadows: bool = True,
        glow_lights: list[tuple[str, tuple[float, float, float], tuple[float, float, float], float, float]] | None = None,
    ) -> None:
        if only_set is not None and name not in only_set:
            return
        t0 = time.perf_counter()
        _clear_build_root(build_col)
        scene.render.resolution_x = res
        scene.render.resolution_y = res
        scene.cycles.samples = samples
        cam = icon_cam if tilted else ortho_cam
        cam.data.ortho_scale = ortho_scale
        scene.camera = cam
        _set_rig_scale(rig_lights, light_scale, crisp_shadows)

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
        out_path = os.path.join(CACHE_DIR, f"{name}.png")
        setup_env.render_to_file(out_path)

        if emissive:
            em_path = os.path.join(CACHE_DIR, f"{name}_emissive.png")
            _render_emissive_clean(em_path, build_col, pal["holdout"], rig_lights, samples=16)

        print(f"[JX128] {name:<28} ({res:3d}px, {backend}) {time.perf_counter() - t0:.2f}s")

    # 1. Core Heroes (2x supersample -> 128px/tile; C1 960 -> 640px!)
    run_job("C1_idle", 960, 5.0, lambda p, c: hb.build_c1_core(p, c, True, False), samples=96, emissive=True, light_scale=1.6, glow_lights=[("C1Glow", (0, 0, 1.35), (0.13, 0.83, 0.93), 18.0, 0.42)])
    run_job("C1_top", 960, 5.0, lambda p, c: hb.build_c1_core(p, c, False, True), samples=80, light_scale=1.6)
    run_job("K1_idle", 512, 2.0, lambda p, c: hb.build_k1_drill(p, c, True, False), samples=80, emissive=True, light_scale=1.0)
    run_job("K1_top", 512, 2.0, lambda p, c: hb.build_k1_drill(p, c, False, True), samples=64, light_scale=1.0)
    run_job("M1_idle", 512, 2.0, lambda p, c: hb.build_m1_smelter(p, c, active=False), samples=64, light_scale=1.0)
    run_job("M1_active", 512, 2.0, lambda p, c: hb.build_m1_smelter(p, c, active=True), samples=80, emissive=True, light_scale=1.0, glow_lights=[("M1Glow", (-0.32, -0.08, 0.88), (0.98, 0.57, 0.24), 16.0, 0.24)])
    run_job("W1_idle", 256, 1.0, hb.build_w1_base, samples=64, emissive=True, light_scale=0.8)
    run_job("W1_turret", 160, 0.60, hb.build_w1_turret, samples=64, light_scale=0.75)
    run_job("player_drone", 176, 0.66, hb.build_player_drone, samples=80, emissive=True, light_scale=0.75)

    # 2. 6-Shape V1 Mag-Lev Conveyor + V1_dock (256 -> 128)
    v1_shapes = ("straight", "bend_l", "bend_r", "t_l", "t_r", "cross")
    for shp in v1_shapes:
        out_name = "V1_idle" if shp == "straight" else f"V1_{shp}"
        run_job(out_name, 256, 1.0, lambda p, c, s=shp: nk.build_v1_shape(s, p, c), samples=64, emissive=True, light_scale=0.8)
    run_job("V1_dock", 256, 1.0, nk.build_v1_dock, samples=64, emissive=True, light_scale=0.8)

    # 3. 8-Frame Curved Slat Strips (6 shapes x 8 frames = 48 frames, 192 -> 128 @ 32 spp)
    for shp in v1_shapes:
        for fr in range(8):
            run_job(f"V1_tread_{shp}_f{fr}", 192, 1.0, lambda p, c, s=shp, f=fr: nk.build_v1_tread_frame(s, f, p, c), samples=32, light_scale=0.8)

    # 4. Junctions & Logistics (V4, V5, V6, V7 -> 256 -> 128)
    run_job("V4_idle", 256, 1.0, nk.build_v4_bridge_cross, samples=64, emissive=True, light_scale=0.8)
    run_job("V5_idle", 256, 1.0, nk.build_v5_distributor, samples=64, emissive=True, light_scale=0.8)
    run_job("V6_idle", 256, 1.0, nk.build_v6_bridge, samples=64, emissive=True, light_scale=0.8)
    run_job("V7_idle", 256, 1.0, nk.build_v7_unloader, samples=64, emissive=True, light_scale=0.8)

    # 5. 6-Shape V8b Underground Glass Pipes + V9 1-Way Check Valve (256 -> 128)
    for shp in v1_shapes:
        out_name = "V8b_idle" if shp == "straight" else f"V8b_{shp}"
        run_job(out_name, 256, 1.0, lambda p, c, s=shp: nk.build_v8b_shape(s, p, c), samples=64, light_scale=0.8)
    run_job("V9_idle", 256, 1.0, nk.build_v9_valve, samples=64, emissive=True, light_scale=0.8)

    # 6. 4x4 Bitmask Atlas Cells (16 T1b + 16 gravel_road -> 256 -> 128, zero cross-shadow bleed!)
    for mask in range(16):
        run_job(f"T1b_m{mask:02d}", 256, 1.0, lambda p, c, m=mask: nk.build_t1b_mask(m, p, c), samples=64, emissive=(mask == 0), light_scale=0.8)
    for mask in range(16):
        run_job(f"gravel_m{mask:02d}", 256, 1.0, lambda p, c, m=mask: nk.build_gravel_mask(m, p, c), samples=48, light_scale=0.8)

    # 7. Terrain, Water, Deposits, Props (256 -> 128)
    for v in ("a", "b", "c", "d"):
        run_job(f"biome_plains_forest_{v}", 256, 1.0, lambda p, c, v=v: hb.build_plains_tile(v, p, c), samples=48, light_scale=0.85, crisp_shadows=True)
    for v in ("a", "b", "c", "d"):
        run_job(f"biome_rocky_hills_{v}", 256, 1.0, lambda p, c, v=v: hb.build_rocky_tile(v, p, c), samples=48, light_scale=0.85, crisp_shadows=True)
    run_job("water_deep", 256, 1.0, hb.build_water_deep, samples=48, light_scale=0.85, crisp_shadows=False)
    for d in ("n", "e", "s", "w"):
        run_job(f"water_shore_{d}", 256, 1.0, lambda p, c, d=d: hb.build_water_shore(d, p, c), samples=48, light_scale=0.85, crisp_shadows=True)
    for kind in ("stone", "iron_ore", "copper_ore", "coal", "wood"):
        run_job(f"deposit_{kind}", 256, 1.0, lambda p, c, k=kind: hb.build_deposit(k, p, c, icon_mode=False), samples=56, light_scale=0.82)
    run_job("prop_tree_a", 256, 1.0, hb.build_prop_tree_a, samples=56, light_scale=0.82)
    run_job("prop_tree_b", 256, 1.0, hb.build_prop_tree_b, samples=56, light_scale=0.82)
    run_job("prop_rock_a", 256, 1.0, hb.build_prop_rock_a, samples=56, light_scale=0.82)

    # 8. Resource Icons (192 -> 64 UI + 48x48 belt items)
    for kind in ("stone", "iron_ore", "copper_ore", "coal", "wood", "iron_ingot"):
        run_job(f"icon_res_{kind}", 192, 0.92, lambda p, c, k=kind: hb.build_deposit(k, p, c, icon_mode=True), samples=64, tilted=True, light_scale=0.85)

    print(f"[JX128] WARM-SESSION GATE 0++ COMPLETE via {backend} in {time.perf_counter() - t_total:.2f}s total!")


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--scope", default="jx128", choices=["gate0", "jx128"])
    parser.add_argument("--only", default="", help="Comma-separated asset names to re-render")
    args = parser.parse_args(argv)
    only_set = {s.strip() for s in args.only.split(",") if s.strip()} if args.only else None
    if args.scope == "gate0":
        render_gate0_cyber(only_set=only_set)
    elif args.scope == "jx128":
        render_jx128_cyber(only_set=only_set)


if __name__ == "__main__":
    main()
