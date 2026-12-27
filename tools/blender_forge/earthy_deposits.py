"""
ALL 19/19 Earthy Tactical Pixel-Diorama Deposit & Icon Builders (ED-04 ART LOCK v5.0).
- 12 Full-Bleed Seamless Mineral Beds (64x64, toroidally wrapped chunks — ZERO Voronoi cracks!):
    stone, iron_ore, copper_ore, coal, clay, sand, salt, sulfur, lead_ore, tin_ore, limestone, ice
- 7 Distinct 3D Transparent Cluster Deposits (64x64 + crisp Anuken outline):
    wood, plant_fiber, resin, seeds, algae, crude_oil, natural_gas
- 20 Tilted 3/4 Resource Icons (all 19 base + iron_ingot)
"""
from __future__ import annotations

import math
import random
import bmesh
import bpy
import cyber_parts as cp
import hero_buildings as hb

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


def _build_seamless_bed(
    kind: str,
    pal: dict[str, bpy.types.Material],
    col: bpy.types.Collection,
) -> None:
    """
    Renders a lush full-bleed seamless mineral bed with stratified medium/small rock clusters
    and toroidal boundary wrapping. Distinct silhouette density per mineral type!
    """
    bpy.ops.mesh.primitive_plane_add(size=1.2, location=(0.0, 0.0, 0.0))
    slab = bpy.context.active_object
    slab.name = f"BedSub_{kind}"
    slab.data.materials.append(pal[f"vein_{kind}"])
    if slab.name not in col.objects:
        bpy.context.scene.collection.objects.unlink(slab)
        col.objects.link(slab)

    # (mat_a, mat_b, sec_prob, seed, grid_n, rad_min, rad_max, sz, jagged)
    cfg = {
        "stone":     ("nug_stone_a", "nug_stone_b", 0.48, 101, 5, 0.082, 0.140, 0.40, 0.28),
        "iron_ore":  ("nug_iron_steel", "nug_iron_rust", 0.50, 211, 5, 0.082, 0.138, 0.44, 0.34),
        "copper_ore":("nug_copper_a", "nug_copper_ox", 0.34, 313, 5, 0.078, 0.134, 0.44, 0.36),
        "coal":      ("nug_coal_a", "nug_coal_b", 0.42, 419, 5, 0.082, 0.142, 0.44, 0.38),
        "clay":      ("nug_clay_a", "nug_clay_b", 0.45, 509, 4, 0.105, 0.165, 0.28, 0.16),
        "sand":      ("nug_sand_a", "nug_sand_b", 0.42, 607, 6, 0.048, 0.095, 0.20, 0.14),
        "salt":      ("nug_salt_a", "nug_salt_b", 0.38, 709, 5, 0.074, 0.128, 0.46, 0.32),
        "sulfur":    ("nug_sulfur_a", "nug_sulfur_b", 0.44, 811, 5, 0.072, 0.124, 0.50, 0.42),
        "lead_ore":  ("nug_lead_a", "nug_lead_b", 0.40, 907, 4, 0.095, 0.145, 0.48, 0.20),
        "tin_ore":   ("nug_tin_a", "nug_tin_b", 0.45, 1009, 6, 0.056, 0.096, 0.36, 0.18),
        "limestone": ("nug_limestone_a", "nug_limestone_b", 0.44, 1109, 4, 0.105, 0.160, 0.30, 0.22),
        "ice":       ("nug_ice_a", "nug_ice_b", 0.48, 1213, 5, 0.082, 0.138, 0.46, 0.30),
    }
    ma_k, mb_k, sec_prob, seed_base, gn, rmin, rmax, sz, jag = cfg[kind]
    m_pri, m_sec = pal[ma_k], pal[mb_k]
    rng = random.Random(seed_base)
    step = 1.0 / gn

    # Special tactile shape cues per mineral:
    # - lead_ore: chunky square bevel blocks
    # - limestone: flat layered horizontal slabs
    # - clay/sand: low rounded mounds
    # - sulfur/ice/salt: sharp crystalline clusters
    items = []
    for gy in range(gn):
        for gx in range(gn):
            cx = -0.5 + (gx + 0.5) * step + rng.uniform(-step * 0.32, step * 0.32)
            cy = -0.5 + (gy + 0.5) * step + rng.uniform(-step * 0.32, step * 0.32)
            rad = rng.uniform(rmin, rmax)
            sx = rng.uniform(0.92, 1.30)
            sy = rng.uniform(0.76, 1.08)
            mat = m_sec if rng.random() < sec_prob else m_pri
            items.append((cx, cy, rad, sx, sy, mat, seed_base + gy * 41 + gx * 19))
            if (gx + gy * gn) % 3 == 0:
                items.append((
                    (cx + rng.uniform(-0.10, 0.10) + 0.5) % 1.0 - 0.5,
                    (cy + rng.uniform(-0.10, 0.10) + 0.5) % 1.0 - 0.5,
                    rad * rng.uniform(0.56, 0.72),
                    rng.uniform(0.88, 1.24),
                    rng.uniform(0.76, 1.08),
                    m_pri if mat is m_sec else m_sec,
                    seed_base + 700 + gx * 23 + gy * 31,
                ))

    for idx, (cx, cy, rad, sx, sy, mat, sd) in enumerate(items):
        rz = (sd * 1.13) % math.tau
        ox_list = [0.0]
        if cx < -0.26:
            ox_list.append(1.0)
        elif cx > 0.26:
            ox_list.append(-1.0)
        oy_list = [0.0]
        if cy < -0.26:
            oy_list.append(1.0)
        elif cy > 0.26:
            oy_list.append(-1.0)
        for ox in ox_list:
            for oy in oy_list:
                px, py = cx + ox, cy + oy
                if kind == "lead_ore":
                    cp.add_box(f"Bed_{kind}_{idx}_{int(ox)}_{int(oy)}", (rad * 1.45 * sx, rad * 1.35 * sy, rad * 0.95), (px, py, rad * 0.26), mat, bevel=0.018, taper_top=0.86, rot_euler=(0, 0, rz), col=col)
                elif kind == "limestone":
                    cp.add_box(f"Bed_{kind}_{idx}_{int(ox)}_{int(oy)}", (rad * 1.75 * sx, rad * 1.10 * sy, rad * 0.45), (px, py, rad * 0.14), mat, bevel=0.014, taper_top=0.90, rot_euler=(0, 0, rz * 0.25), col=col)
                elif kind in ("clay", "sand"):
                    o = hb._add_leaf_puff(f"Bed_{kind}_{idx}_{int(ox)}_{int(oy)}", rad * 1.05, (0, 0, 0), mat, sd, col)
                    o.location = (px, py, rad * 0.04)
                    o.scale = (sx, sy, sz * 1.1)
                else:
                    obj = cp.add_faceted_crystal(f"Bed_{kind}_{idx}_{int(ox)}_{int(oy)}", rad, (px, py, 0.006 - rad * 0.04), mat, seed=sd, scale=(sx, sy, sz), jagged=jag, col=col)
                    obj.rotation_euler = (0.0, 0.0, rz)


def build_cluster_deposit(kind: str, pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    """7 distinct transparent 3D miniature-diorama cluster deposits."""
    if kind == "wood":
        crowns = [
            (-0.15, 0.12, 0.14, 0.24, pal["canopy_mid"], 401),
            (0.18, 0.08, 0.12, 0.22, pal["canopy_mid"], 419),
            (-0.06, -0.18, 0.11, 0.20, pal["canopy_mid"], 439),
            (0.17, -0.17, 0.09, 0.15, pal["canopy_dark"], 457),
        ]
        hb._build_canopy_cluster("DepWood", crowns, pal, col)
        return

    if kind == "plant_fiber":
        # Lush grassy reed & fern rosette cluster
        rng = random.Random(1301)
        for i in range(11):
            ang = (i / 11.0) * math.tau + rng.uniform(-0.18, 0.18)
            dist = rng.uniform(0.06, 0.22)
            ln = rng.uniform(0.24, 0.36)
            mat = pal["plant_bright"] if i % 2 == 0 else pal["plant_dark"]
            cp.add_box(
                f"FiberBlade_{i}",
                (ln, 0.082, 0.036),
                (math.cos(ang) * dist, math.sin(ang) * dist, 0.06 + (i % 3) * 0.03),
                mat,
                bevel=0.006,
                taper_top=0.55,
                rot_euler=(0.0, -0.28, ang),
                col=col,
            )
        # Central knotted fern heart
        hb._add_leaf_puff("FiberCore", 0.14, (0, 0, 0), pal["plant_bright"], 1317, col).location = (0, 0, 0.11)
        return

    if kind == "resin":
        # Pine branch stump with glossy amber sap droplets
        cp.add_cyl("ResinTrunk", 0.14, 0.11, 0.20, 9, (-0.04, 0.02, 0.10), pal["trunk_bark"], bevel=0.012, col=col, smooth=False)
        for i, (cx, cy, cz, r) in enumerate([
            (-0.16, 0.15, 0.17, 0.17),
            (0.16, 0.14, 0.14, 0.15),
            (-0.12, -0.17, 0.15, 0.14),
        ]):
            hb._add_leaf_puff(f"ResinPine_{i}", r, (0, 0, 0), pal["canopy_dark"] if i == 2 else pal["canopy_mid"], 1400 + i * 19, col).location = (cx, cy, cz)
        # Glowing amber resin sap globules
        for i, (dx, dy, dz, r) in enumerate([
            (0.06, -0.04, 0.20, 0.11),
            (0.18, -0.12, 0.14, 0.082),
            (-0.02, 0.10, 0.21, 0.075),
            (0.02, -0.19, 0.11, 0.068),
        ]):
            cp.add_faceted_crystal(f"ResinDrop_{i}", r, (dx, dy, dz), pal["resin_hi"] if i == 0 else pal["resin_amber"], seed=1450 + i, scale=(1.0, 1.0, 0.72), jagged=0.12, col=col)
        return

    if kind == "seeds":
        # Warm golden grain / flora pods nested in mossy leaves
        for i in range(6):
            ang = (i / 6.0) * math.tau + 0.3
            cp.add_box(f"SeedLeaf_{i}", (0.28, 0.10, 0.032), (math.cos(ang) * 0.18, math.sin(ang) * 0.18, 0.05), pal["plant_dark"], bevel=0.006, rot_euler=(0, -0.18, ang), col=col)
        for i, (dx, dy, dz, r) in enumerate([
            (-0.08, 0.06, 0.13, 0.12),
            (0.10, 0.08, 0.12, 0.11),
            (0.0, -0.11, 0.11, 0.11),
            (-0.15, -0.10, 0.09, 0.085),
            (0.16, -0.08, 0.09, 0.082),
            (0.02, 0.02, 0.18, 0.095),
        ]):
            m = pal["seeds_hi"] if i % 2 == 0 else pal["seeds_pod"]
            cp.add_faceted_crystal(f"SeedPod_{i}", r, (dx, dy, dz), m, seed=1510 + i * 7, scale=(1.25, 0.82, 0.72), jagged=0.10, col=col)
        return

    if kind == "algae":
        # Muted teal-olive pond blooms & mossy kelp lily pads
        for i, (dx, dy, r, mat) in enumerate([
            (-0.08, 0.05, 0.20, pal["algae_dark"]),
            (0.14, 0.08, 0.16, pal["algae_bright"]),
            (-0.14, -0.14, 0.14, pal["algae_bright"]),
            (0.12, -0.14, 0.15, pal["algae_dark"]),
            (0.0, 0.0, 0.11, pal["algae_bright"]),
        ]):
            cp.add_cyl(f"AlgaePad_{i}", r, r * 0.92, 0.048, 12, (dx, dy, 0.03 + i * 0.012), mat, bevel=0.008, col=col)
        for i, (dx, dy, r) in enumerate([(-0.05, 0.12, 0.055), (0.14, 0.02, 0.048), (-0.12, -0.10, 0.042)]):
            hb._add_leaf_puff(f"AlgaeBloom_{i}", r, (0, 0, 0), pal["plant_bright"], 1610 + i * 11, col).location = (dx, dy, 0.09)
        return

    if kind == "crude_oil":
        # Glossy dark tar seep pool ringed with weathered stone-mud lip
        cp.add_cyl("OilRimMain", 0.36, 0.38, 0.06, 14, (0.0, 0.0, 0.03), pal["oil_rim"], bevel=0.012, col=col, smooth=False)
        cp.add_cyl("OilRimLobe", 0.22, 0.24, 0.055, 12, (0.18, -0.14, 0.028), pal["oil_rim"], bevel=0.01, col=col, smooth=False)
        cp.add_cyl("OilPoolMain", 0.28, 0.28, 0.072, 16, (0.0, 0.0, 0.038), pal["oil_tar"], bevel=0.006, col=col)
        cp.add_cyl("OilPoolLobe", 0.15, 0.15, 0.070, 14, (0.18, -0.14, 0.036), pal["oil_tar"], bevel=0.006, col=col)
        # Tar bubble domes for clear 3D catchlights
        for i, (bx, by, r) in enumerate([(-0.06, 0.04, 0.072), (0.08, 0.08, 0.050), (0.16, -0.12, 0.046)]):
            cp.add_faceted_crystal(f"OilBub_{i}", r, (bx, by, 0.074), pal["oil_tar"], seed=1700 + i, scale=(1.0, 1.0, 0.55), jagged=0.06, col=col)
        return

    if kind == "natural_gas":
        # Slate stone fumarole crater vent with subtle muted slate-blue mist puffs
        cp.add_cyl("GasCone", 0.34, 0.19, 0.20, 10, (0.0, 0.0, 0.10), pal["gas_vent"], bevel=0.018, col=col, smooth=False)
        cp.add_cyl("GasCrater", 0.14, 0.12, 0.21, 10, (0.0, 0.0, 0.105), pal["nug_coal_a"], bevel=0.006, col=col, smooth=False)
        for i, (rx, ry, r) in enumerate([(-0.24, -0.12, 0.10), (0.24, -0.06, 0.09), (0.06, 0.26, 0.085)]):
            cp.add_faceted_crystal(f"GasRock_{i}", r, (rx, ry, 0.055), pal["prop_rock_mat"], seed=1800 + i * 13, scale=(1.1, 0.9, 0.68), jagged=0.30, col=col)
        # Muted slate-blue mist plumes floating upward
        for i, (mx, my, mz, r) in enumerate([(-0.02, 0.02, 0.25, 0.11), (0.07, 0.08, 0.31, 0.085), (-0.08, 0.09, 0.28, 0.072)]):
            hb._add_leaf_puff(f"GasMist_{i}", r, (0, 0, 0), pal["gas_mist"], 1850 + i * 9, col).location = (mx, my, mz)
        return


def build_earthy_deposit(kind: str, pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    if kind in FULL_BLEED_DEPOSITS:
        _build_seamless_bed(kind, pal, col)
    else:
        build_cluster_deposit(kind, pal, col)


def build_earthy_icon(kind: str, pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    """Crisp 3/4 tilted resource icon builders for all 19 base resources + iron_ingot."""
    # Reuse existing crisp icon silhouettes for the original 6 heroes
    if kind in ("stone", "iron_ore", "copper_ore", "coal", "wood", "iron_ingot"):
        hb.build_deposit(kind, pal, col, icon_mode=True)
        return
    if kind in CLUSTER_DEPOSITS:
        build_cluster_deposit(kind, pal, col)
        return

    # Crisp isolated nugget clusters for the remaining 8 mineral resources
    pair_map = {
        "clay":      ("nug_clay_a", "nug_clay_b", 0.28, 0.16, 11),
        "sand":      ("nug_sand_a", "nug_sand_b", 0.32, 0.14, 23),
        "salt":      ("nug_salt_a", "nug_salt_b", 0.88, 0.32, 37),
        "sulfur":    ("nug_sulfur_a", "nug_sulfur_b", 0.96, 0.44, 47),
        "lead_ore":  ("nug_lead_a", "nug_lead_b", 0.90, 0.20, 59),
        "tin_ore":   ("nug_tin_a", "nug_tin_b", 0.68, 0.18, 71),
        "limestone": ("nug_limestone_a", "nug_limestone_b", 0.45, 0.22, 83),
        "ice":       ("nug_ice_a", "nug_ice_b", 0.88, 0.30, 97),
    }
    ma_k, mb_k, sz, jag, sd = pair_map[kind]
    ma, mb = pal[ma_k], pal[mb_k]

    if kind == "lead_ore":
        cp.add_box("IconLead_0", (0.42, 0.40, 0.34), (-0.04, 0.0, 0.17), ma, bevel=0.032, taper_top=0.88, rot_euler=(0, 0, 0.22), col=col)
        cp.add_box("IconLead_1", (0.26, 0.24, 0.22), (0.22, -0.14, 0.11), mb, bevel=0.022, taper_top=0.86, rot_euler=(0, 0, -0.3), col=col)
    elif kind == "limestone":
        cp.add_box("IconLime_0", (0.58, 0.34, 0.14), (0.0, -0.06, 0.07), ma, bevel=0.022, taper_top=0.92, rot_euler=(0, 0, 0.12), col=col)
        cp.add_box("IconLime_1", (0.48, 0.28, 0.13), (-0.03, 0.06, 0.19), mb, bevel=0.020, taper_top=0.92, rot_euler=(0, 0, -0.10), col=col)
    elif kind == "clay":
        for i, (x, y, z, r, m) in enumerate([(0.0, 0.0, 0.08, 0.26, ma), (-0.18, -0.10, 0.06, 0.17, mb), (0.18, 0.10, 0.06, 0.16, ma)]):
            hb._add_leaf_puff(f"IconClay_{i}", r, (0, 0, 0), m, sd + i * 7, col).location = (x, y, z)
    elif kind == "sand":
        cp.add_cyl("IconSand_0", 0.36, 0.08, 0.24, 14, (0.0, 0.0, 0.12), ma, bevel=0.02, col=col)
        for i, (x, y, r) in enumerate([(-0.18, -0.18, 0.06), (0.19, -0.14, 0.05), (0.04, 0.20, 0.05)]):
            hb._add_leaf_puff(f"IconSandDot_{i}", r, (0, 0, 0), mb, sd + i * 5, col).location = (x, y, 0.04)
    elif kind == "tin_ore":
        for i, (x, y, z, r, m) in enumerate([(-0.14, 0.08, 0.10, 0.17, ma), (0.15, 0.06, 0.10, 0.16, mb), (0.0, -0.14, 0.11, 0.18, ma)]):
            cp.add_faceted_crystal(f"IconTin_{i}", r, (x, y, z), m, seed=sd + i * 11, scale=(1.05, 0.95, 0.72), jagged=0.14, col=col)
    else:
        # Crystalline clusters (salt, sulfur, ice)
        specs = [
            (0.0, 0.02, 0.10, 0.24, (1.0, 0.85, sz), ma, sd),
            (-0.20, -0.12, 0.08, 0.16, (0.85, 1.0, sz * 0.9), mb, sd + 13),
            (0.20, -0.08, 0.08, 0.15, (0.95, 0.85, sz * 0.82), ma, sd + 29),
            (0.04, 0.20, 0.07, 0.13, (0.85, 0.95, sz * 0.76), mb, sd + 43),
        ]
        for i, (x, y, z, r, scl, m, s) in enumerate(specs):
            cp.add_faceted_crystal(f"IconCrys_{kind}_{i}", r, (x, y, z), m, seed=s, scale=scl, jagged=jag, col=col)
