"""
Headless Blender 4.5.18 LTS Cycles CLI driver for MInd Factorio HD assets.
Usage:
  blender.exe -b -P tools/blender_forge/render_assets.py -- --scope gate0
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
import materials
import kitbash_modules as kb

CACHE_DIR = os.path.join(SCRIPT_DIR, "_cache")


def _ensure_dir(path: str) -> None:
    os.makedirs(path, exist_ok=True)


def _render_asset(
    name: str,
    res: int,
    ortho_scale: float,
    build_fn,
    samples: int = 48,
    shadow_catcher: bool = True,
    emissive: bool = False,
    tilted_icon: bool = False,
    light_scale: float = 1.0,
    crisp_shadows: bool = True,
    glow_lights: list[tuple[str, tuple[float, float, float], tuple[float, float, float], float, float]] | None = None,
) -> str:
    t0 = time.perf_counter()
    setup_env.clear_scene()
    backend = setup_env.configure_cycles(samples=samples, res_x=res, res_y=res, use_denoise=True)
    pal = materials.get_palette()

    if tilted_icon:
        setup_env.add_tilted_icon_camera(ortho_scale=ortho_scale)
    else:
        setup_env.add_ortho_camera(ortho_scale=ortho_scale)

    setup_env.setup_industrial_lights(scale=light_scale, crisp_shadows=crisp_shadows)

    if shadow_catcher:
        setup_env.add_shadow_catcher(size=ortho_scale * 2.5, z=-0.002)

    if glow_lights:
        for lname, loc, col, energy, rad in glow_lights:
            setup_env.add_local_glow_light(lname, loc, col, energy, rad)

    build_fn(pal)

    out_path = os.path.join(CACHE_DIR, f"{name}.png")
    setup_env.render_to_file(out_path)

    if emissive:
        em_path = os.path.join(CACHE_DIR, f"{name}_emissive.png")
        setup_env.render_emissive_pass(em_path, pal["holdout"], samples=24)

    dt = time.perf_counter() - t0
    print(f"[FORGE] {name} ({res}px, {backend}) done in {dt:.2f}s")
    return backend


def render_gate0() -> None:
    _ensure_dir(CACHE_DIR)
    t_start = time.perf_counter()
    backend = "UNKNOWN"

    # ------------------------------------------------------------------
    # 1. C1 — Command Core (5x5 -> raw 640x640 -> final 320x320)
    # ------------------------------------------------------------------
    backend = _render_asset(
        name="C1_idle",
        res=640,
        ortho_scale=5.0,
        build_fn=lambda pal: kb.build_c1_core(pal, include_top=False),
        samples=64,
        shadow_catcher=True,
        emissive=True,
        light_scale=1.6,
        glow_lights=[("CoreBounce", (0.0, 0.0, 1.35), (0.14, 0.85, 1.0), 18.0, 0.45)],
    )
    # Fix: render C1_top and K1_top cleanly by removing base objs before render
    def _build_c1_top_only(pal):
        res_d = kb.build_c1_core(pal, include_top=True)
        for o in res_d["base"]:
            bpy.data.objects.remove(o, do_unlink=True)
        return res_d["top"]

    _render_asset(
        name="C1_top",
        res=640,
        ortho_scale=5.0,
        build_fn=_build_c1_top_only,
        samples=48,
        shadow_catcher=False,
        emissive=False,
        light_scale=1.6,
    )

    # ------------------------------------------------------------------
    # 2. K1 — Basic Mining Drill (2x2 -> raw 256x256 -> final 128x128)
    # ------------------------------------------------------------------
    _render_asset(
        name="K1_idle",
        res=256,
        ortho_scale=2.0,
        build_fn=lambda pal: kb.build_k1_drill(pal, include_top=False),
        samples=56,
        shadow_catcher=True,
        emissive=True,
        light_scale=1.0,
        crisp_shadows=False,
    )

    def _build_k1_top_only(pal):
        res_d = kb.build_k1_drill(pal, include_top=True)
        for o in res_d["base"]:
            bpy.data.objects.remove(o, do_unlink=True)
        return res_d["top"]

    _render_asset(
        name="K1_top",
        res=256,
        ortho_scale=2.0,
        build_fn=_build_k1_top_only,
        samples=48,
        shadow_catcher=False,
        emissive=False,
        light_scale=1.0,
    )

    # ------------------------------------------------------------------
    # 3. V1 — Basic Conveyor (1x1 -> raw 128x128 -> final 64x64, seamless!)
    # ------------------------------------------------------------------
    _render_asset(
        name="V1_idle",
        res=128,
        ortho_scale=1.0,
        build_fn=lambda pal: kb.build_v1_conveyor(pal),
        samples=48,
        shadow_catcher=False,
        emissive=False,
        light_scale=0.8,
    )

    # ------------------------------------------------------------------
    # 4. M1 — Basic Kiln & Smelter (2x2 -> raw 256x256 -> final 128x128)
    # ------------------------------------------------------------------
    _render_asset(
        name="M1_idle",
        res=256,
        ortho_scale=2.0,
        build_fn=lambda pal: kb.build_m1_smelter(pal, active=False),
        samples=48,
        shadow_catcher=True,
        emissive=False,
        light_scale=1.0,
    )
    _render_asset(
        name="M1_active",
        res=256,
        ortho_scale=2.0,
        build_fn=lambda pal: kb.build_m1_smelter(pal, active=True),
        samples=56,
        shadow_catcher=True,
        emissive=True,
        light_scale=1.0,
        glow_lights=[("KilnGlow", (-0.04, -0.02, 0.92), (1.0, 0.42, 0.08), 16.0, 0.25)],
    )

    # ------------------------------------------------------------------
    # 5. T1b — Stone Bunker Wall (1x1 -> raw 128x128 -> final 64x64)
    # ------------------------------------------------------------------
    _render_asset(
        name="T1b_idle",
        res=128,
        ortho_scale=1.0,
        build_fn=lambda pal: kb.build_t1b_wall(pal),
        samples=48,
        shadow_catcher=False,
        emissive=False,
        light_scale=0.8,
    )

    # ------------------------------------------------------------------
    # 6. W1 — Basic Mechanical Turret (Base 64x64 + Turret 40x40 East)
    # ------------------------------------------------------------------
    _render_asset(
        name="W1_idle",
        res=128,
        ortho_scale=1.0,
        build_fn=lambda pal: kb.build_w1_base(pal),
        samples=48,
        shadow_catcher=True,
        emissive=True,
        light_scale=0.8,
    )
    _render_asset(
        name="W1_turret",
        res=80,
        ortho_scale=0.60,
        build_fn=lambda pal: kb.build_w1_turret(pal),
        samples=48,
        shadow_catcher=False,
        emissive=False,
        light_scale=0.75,
    )

    # ------------------------------------------------------------------
    # 7. PlayerDrone (44x44 final = 2x logical 22x22, facing East +X)
    # ------------------------------------------------------------------
    _render_asset(
        name="player_drone",
        res=88,
        ortho_scale=0.66,
        build_fn=lambda pal: kb.build_player_drone(pal),
        samples=56,
        shadow_catcher=False,
        emissive=True,
        light_scale=0.75,
    )

    # ------------------------------------------------------------------
    # 8. Gate 0 Terrain: plains_forest (a..d), water_deep, water_shore (n/e/s/w)
    # ------------------------------------------------------------------
    for v in ("a", "b", "c", "d"):
        _render_asset(
            name=f"biome_plains_forest_{v}",
            res=128,
            ortho_scale=1.0,
            build_fn=lambda pal, v=v: kb.build_plains_tile(v, pal),
            samples=32,
            shadow_catcher=False,
            emissive=False,
            light_scale=0.85,
            crisp_shadows=False,
        )

    _render_asset(
        name="water_deep",
        res=128,
        ortho_scale=1.0,
        build_fn=lambda pal: kb.build_water_deep(),
        samples=24,
        shadow_catcher=False,
        emissive=False,
        light_scale=0.85,
        crisp_shadows=False,
    )

    for d in ("n", "e", "s", "w"):
        _render_asset(
            name=f"water_shore_{d}",
            res=128,
            ortho_scale=1.0,
            build_fn=lambda pal, d=d: kb.build_water_shore(d, pal),
            samples=32,
            shadow_catcher=False,
            emissive=False,
            light_scale=0.85,
            crisp_shadows=False,
        )

    # ------------------------------------------------------------------
    # 9. Organic 3D Ore & Resource Deposits (64x64 transparent)
    # ------------------------------------------------------------------
    for kind in ("stone", "iron_ore", "copper_ore", "coal", "wood"):
        _render_asset(
            name=f"deposit_{kind}",
            res=128,
            ortho_scale=1.0,
            build_fn=lambda pal, k=kind: kb.build_deposit(k, pal, icon_mode=False),
            samples=40,
            shadow_catcher=True,
            emissive=False,
            light_scale=0.8,
        )

    # ------------------------------------------------------------------
    # 10. Crisp 3/4 Tilted HD Resource Icons (64x64 transparent)
    # ------------------------------------------------------------------
    for kind in ("stone", "iron_ore", "copper_ore", "coal", "wood", "iron_ingot"):
        _render_asset(
            name=f"icon_res_{kind}",
            res=128,
            ortho_scale=0.92,
            build_fn=lambda pal, k=kind: kb.build_deposit(k, pal, icon_mode=True),
            samples=48,
            shadow_catcher=False,
            emissive=False,
            tilted_icon=True,
            light_scale=0.85,
        )

    total = time.perf_counter() - t_start
    print(f"[FORGE] GATE 0 COMPLETE via {backend} in {total:.2f}s total.")


def main() -> None:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--scope", default="gate0", choices=["gate0"])
    args = parser.parse_args(argv)
    if args.scope == "gate0":
        render_gate0()


if __name__ == "__main__":
    main()
