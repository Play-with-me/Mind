"""
Reusable Blender 4.5.18 LTS Parametric Kitbash Library for Crisp Earthy Pixel-Diorama (v5.1).

Implements:
  - 6 Architectural Silhouettes (DESIGN.md §9.2):
      1. Octagonal Beveled Fortress (C1, W1..W9)
      2. Open 4-Leg Truss Frame (K1..K9)
      3. Cylindrical Tank / Silo Tower with Pipe Bridges (V10, M8, D1, D7)
      4. Chamfered Workshop Box with Exposed Hearth / Bay (M1..M16, V2, V11, V14, W2)
      5. Connected Networks & Modular Walls (V1/V3/V12 belts, V8a/V8b/V13 pipes, T* 4x4 & 2x2 walls, T8)
      6. Mechanical Craft Units (17 units: drones, bots, tanks, enemies, boss)
  - T0 -> T3 Material Evolution (DESIGN.md §5.1):
      T0: Warm timber planks + rough stone + forged iron rivets
      T1: Terracotta brick + slate steel + hammered copper
      T2: Cast concrete + dark charcoal steel + safety brass/hazard trim
      T3: Deep slate-titanium + dressed silver armor + coolant glass + burnished brass
  - Warm-session Cycles OptiX rendering + `--resume` cache skip + `.gdignore` enforcement.
"""
from __future__ import annotations

import math
import os
import random
from pathlib import Path
from typing import Callable

import bpy
import bmesh
from mathutils import Vector

import cyber_materials as cm
import cyber_parts as cp
import earthy_materials as em
import network_kits as nk
import setup_env


SCRIPT_DIR = Path(__file__).resolve().parent
CACHE_DIR = SCRIPT_DIR / "_cache_earthy"


def ensure_cache_gdignore() -> None:
    """Guarantees every _cache* folder under tools/blender_forge/ has .gdignore."""
    for d in SCRIPT_DIR.iterdir():
        if d.is_dir() and d.name.startswith("_cache"):
            gd = d / ".gdignore"
            if not gd.exists():
                gd.write_text("# Ignore Blender raw render cache in Godot\n", encoding="utf-8")


def get_kitbash_palette() -> dict[str, bpy.types.Material]:
    """Extends the canonical Earthy PBR palette with dedicated T0->T3 architectural materials."""
    pal = dict(em.get_earthy_palette())

    # T0: Timber & Rough Dressed Stone
    pal["t0_timber"] = cm._make_mineral_mat(
        "Earthy_T0_Timber", "#5E4532", "#7D5E43", metallic=0.02, roughness=0.78, bump_strength=0.22
    )
    pal["t0_timber_dark"] = cm._make_mineral_mat(
        "Earthy_T0_TimberDark", "#281E17", "#423024", metallic=0.02, roughness=0.84, bump_strength=0.24
    )
    pal["t0_stone"] = cm._make_armor_mat(
        "Earthy_T0_Stone", "#464E56", "#5E666E", "#7B838A",
        metallic=0.06, rough_min=0.70, rough_max=0.88, bump_strength=0.26, bevel_radius=0.024, wear_strength=0.65,
    )

    # T1: Terracotta Brick + Slate Steel + Copper
    pal["t1_brick"] = cm._make_mineral_mat(
        "Earthy_T1_Brick", "#5C3427", "#8A4E38", metallic=0.04, roughness=0.76, bump_strength=0.24
    )
    pal["t1_brick_hi"] = cm._make_mineral_mat(
        "Earthy_T1_BrickHi", "#8A4E38", "#AD6B4B", metallic=0.06, roughness=0.70, bump_strength=0.20
    )
    pal["t1_steel"] = pal["gunmetal_dark"]
    pal["t1_copper"] = pal["copper_busbar"]

    # T2: Cast Concrete + Charcoal Steel + Safety Brass
    pal["t2_concrete"] = cm._make_armor_mat(
        "Earthy_T2_Concrete", "#5E666E", "#7B838A", "#9BA2A8",
        metallic=0.06, rough_min=0.64, rough_max=0.84, bump_strength=0.20, bevel_radius=0.022, wear_strength=0.62,
    )
    pal["t2_steel"] = cm._make_armor_mat(
        "Earthy_T2_Steel", "#262A30", "#363B42", "#5E666E",
        metallic=0.52, rough_min=0.40, rough_max=0.60, bump_strength=0.14, bevel_radius=0.022, wear_strength=0.76,
    )
    pal["t2_brass"] = pal["machined_chrome"]

    # T3: Deep Slate-Titanium + Silver Armor + Coolant Glass + Burnished Brass
    pal["t3_titan"] = cm._make_armor_mat(
        "Earthy_T3_Titan", "#1E2E3E", "#223C4D", "#4B758A",
        metallic=0.55, rough_min=0.30, rough_max=0.48, bump_strength=0.12, bevel_radius=0.022, wear_strength=0.78,
    )
    pal["t3_silver"] = cm._make_armor_mat(
        "Earthy_T3_Silver", "#7B838A", "#9BA2A8", "#BABDBB",
        metallic=0.72, rough_min=0.24, rough_max=0.42, bump_strength=0.10, bevel_radius=0.020, wear_strength=0.80,
    )
    pal["t3_coolant_glass"] = cm._make_mineral_mat(
        "Earthy_T3_Coolant", "#4B758A", "#91B3BE", metallic=0.15, roughness=0.18, bump_strength=0.06
    )

    # Extra semantic restrained emissives (all tagged is_emissive=True)
    pal["emissive_amber"] = cm._make_emissive_mat("Earthy_Em_Amber", "#F0C05A", strength=5.0)
    pal["emissive_coolant"] = cm._make_emissive_mat("Earthy_Em_Coolant", "#91B3BE", strength=4.2)
    pal["emissive_crimson"] = cm._make_emissive_mat("Earthy_Em_Crimson", "#C95B4E", strength=4.6)
    pal["emissive_sage"] = cm._make_emissive_mat("Earthy_Em_Sage", "#6B9E68", strength=3.8)
    pal["emissive_brass"] = cm._make_emissive_mat("Earthy_Em_Brass", "#EBD296", strength=4.4)
    return pal


def tier_materials(pal: dict[str, bpy.types.Material], tier: int) -> dict[str, bpy.types.Material]:
    """Returns standardized material roles for tier in {0, 1, 2, 3}."""
    if tier <= 0:
        return {
            "primary": pal["t0_timber"],
            "secondary": pal["t0_stone"],
            "dark": pal["t0_timber_dark"],
            "trim": pal["carbon_hex"],
            "accent": pal["anodized_V"],
            "pipe": pal["t0_stone"],
            "em": pal["emissive_K"],
        }
    if tier == 1:
        return {
            "primary": pal["t1_steel"],
            "secondary": pal["t1_brick"],
            "dark": pal["carbon_hex"],
            "trim": pal["t2_brass"],
            "accent": pal["t1_copper"],
            "pipe": pal["t1_copper"],
            "em": pal["emissive_M"],
        }
    if tier == 2:
        return {
            "primary": pal["t2_concrete"],
            "secondary": pal["t2_steel"],
            "dark": pal["obsidian_chitin"],
            "trim": pal["t2_brass"],
            "accent": pal["anodized_C"],
            "pipe": pal["armor_slate"],
            "em": pal["emissive_coolant"],
        }
    return {
        "primary": pal["t3_titan"],
        "secondary": pal["t3_silver"],
        "dark": pal["obsidian_chitin"],
        "trim": pal["t2_brass"],
        "accent": pal["t3_coolant_glass"],
        "pipe": pal["t3_coolant_glass"],
        "em": pal["emissive_coolant"],
    }


# ---------------------------------------------------------------------------
# Silhouette 1: Octagonal Beveled Fortress (C1, W1..W9)
# ---------------------------------------------------------------------------
def silhouette_octagonal_fortress(
    prefix: str,
    footprint: float,
    height: float,
    pal: dict[str, bpy.types.Material],
    col: bpy.types.Collection,
    *,
    tier: int = 1,
    socket_radius: float = 0.0,
    corner_pylons: bool = True,
    em_mat: bpy.types.Material | None = None,
) -> None:
    tm = tier_materials(pal, tier)
    em_m = em_mat or tm["em"]
    cp.chamfer_chassis(
        f"{prefix}_Plinth", footprint, height, (0.0, 0.0, 0.0),
        tm["dark"], tm["primary"], tm["trim"], chamfer_frac=0.18, col=col,
    )
    if corner_pylons:
        off = footprint * 0.36
        for i, (sx, sy) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1))):
            cp.add_box(
                f"{prefix}_Pylon_{i}", (footprint * 0.22, footprint * 0.22, height * 1.15),
                (sx * off, sy * off, height * 0.56), tm["secondary"], bevel=0.018, taper_top=0.84, col=col,
            )
            cp.add_cyl(
                f"{prefix}_Cap_{i}", footprint * 0.07, footprint * 0.055, 0.08, 8,
                (sx * off, sy * off, height * 1.16), tm["trim"], bevel=0.006, col=col,
            )
    if socket_radius > 0.0:
        cp.turret_ring_socket(
            f"{prefix}_Socket", socket_radius, socket_radius * 0.68,
            (0.0, 0.0, height * 0.96), tm["secondary"], tm["dark"], em_m, col=col,
        )


# ---------------------------------------------------------------------------
# Silhouette 2: Open 4-Leg Truss Frame (K1..K9)
# ---------------------------------------------------------------------------
def silhouette_open_truss_frame(
    prefix: str,
    size_tiles: int,
    pal: dict[str, bpy.types.Material],
    col: bpy.types.Collection,
    *,
    tier: int = 1,
    collar_radius: float = 0.56,
    em_mat: bpy.types.Material | None = None,
) -> None:
    tm = tier_materials(pal, tier)
    em_m = em_mat or tm["em"]
    half = size_tiles * 0.5
    leg_off = half - 0.28
    leg_h = 0.26 + tier * 0.05
    for i, (sx, sy) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1))):
        px, py = sx * leg_off, sy * leg_off
        cp.add_box(f"{prefix}_Foot_{i}", (0.46, 0.46, 0.22), (px, py, 0.11), tm["dark"], bevel=0.022, taper_top=0.88, col=col)
        cp.add_box(f"{prefix}_Pad_{i}", (0.34, 0.34, 0.10), (px, py, 0.26), tm["primary"], bevel=0.012, taper_top=0.84, col=col)
        cp.add_box(f"{prefix}_Led_{i}", (0.065, 0.065, 0.028), (px + sx * 0.08, py + sy * 0.08, 0.32), em_m, bevel=0.0, col=col)
        cp.hydraulic_strut_pair(
            f"{prefix}_Arm_{i}", (px * 0.86, py * 0.86, leg_h),
            (sx * collar_radius * 0.72, sy * collar_radius * 0.72, 0.78),
            tm["primary"], tm["trim"], radius=0.040, spacing=0.11, col=col,
        )
    span = size_tiles * 0.56
    for sgn in (-1, 1):
        cp.add_box(f"{prefix}_BeamX_{sgn}", (span, 0.15, 0.13), (0.0, sgn * (leg_off + 0.03), 0.19), tm["secondary"], bevel=0.014, col=col)
        cp.add_box(f"{prefix}_BeamY_{sgn}", (0.15, span, 0.13), (sgn * (leg_off + 0.03), 0.0, 0.19), tm["secondary"], bevel=0.014, col=col)
    cp.add_ring(f"{prefix}_Collar", collar_radius + 0.06, collar_radius - 0.08, 0.15, 24, (0.0, 0.0, 0.78), tm["primary"], bevel=0.014, col=col)
    cp.add_ring(f"{prefix}_CollarTrim", collar_radius, collar_radius - 0.04, 0.045, 24, (0.0, 0.0, 0.86), tm["trim"], bevel=0.004, col=col)


# ---------------------------------------------------------------------------
# Silhouette 3: Cylindrical Tank / Silo Tower (V10, M8, D1, D7)
# ---------------------------------------------------------------------------
def silhouette_cylindrical_tank_tower(
    prefix: str,
    footprint: float,
    tank_radius: float,
    tank_height: float,
    pal: dict[str, bpy.types.Material],
    col: bpy.types.Collection,
    *,
    tier: int = 1,
    sight_glass: bool = True,
    em_mat: bpy.types.Material | None = None,
) -> None:
    tm = tier_materials(pal, tier)
    em_m = em_mat or tm["em"]
    cp.chamfer_chassis(
        f"{prefix}_Base", footprint, 0.24, (0.0, 0.0, 0.0),
        tm["dark"], tm["secondary"], tm["trim"], chamfer_frac=0.16, col=col,
    )
    cp.distillation_silo_tower(
        f"{prefix}_Drum", tank_radius, tank_height, (0.0, 0.0, 0.22),
        tm["primary"], tm["trim"], col=col,
    )
    # 4 structural buttress ribs + bridge pipes
    for i in range(4):
        a = i * math.pi * 0.5 + math.pi * 0.25
        ca, sa = math.cos(a), math.sin(a)
        cp.add_box(
            f"{prefix}_Rib_{i}", (0.14, 0.12, tank_height * 0.85),
            (ca * (tank_radius + 0.03), sa * (tank_radius + 0.03), 0.22 + tank_height * 0.42),
            tm["secondary"], bevel=0.012, rot_euler=(0, 0, a), col=col,
        )
    if sight_glass:
        cp.add_box(f"{prefix}_SightFrame", (0.14, 0.24, tank_height * 0.56), (0.0, -tank_radius - 0.02, 0.24 + tank_height * 0.42), tm["dark"], bevel=0.01, col=col)
        cp.add_box(f"{prefix}_SightGlass", (0.06, 0.14, tank_height * 0.44), (0.0, -tank_radius - 0.06, 0.24 + tank_height * 0.42), pal["dark_glass"], bevel=0.004, col=col)
        cp.add_box(f"{prefix}_SightLed", (0.04, 0.04, 0.04), (0.0, -tank_radius - 0.04, 0.26 + tank_height * 0.72), em_m, bevel=0.0, col=col)


# ---------------------------------------------------------------------------
# Silhouette 4: Chamfered Workshop Box with Exposed Bay (M1..M16, V2, V11, V14, W2)
# ---------------------------------------------------------------------------
def silhouette_chamfered_box_bay(
    prefix: str,
    footprint: float,
    height: float,
    pal: dict[str, bpy.types.Material],
    col: bpy.types.Collection,
    *,
    tier: int = 1,
    has_louver: bool = True,
    dock_dirs: tuple[float, ...] = (0.0, math.pi),
) -> None:
    tm = tier_materials(pal, tier)
    cp.chamfer_chassis(
        f"{prefix}_Chassis", footprint, height, (0.0, 0.0, 0.0),
        tm["dark"], tm["primary"], tm["trim"], chamfer_frac=0.14, col=col,
    )
    if has_louver:
        cp.louver_cooling_bank(
            f"{prefix}_Louver", footprint * 0.44, footprint * 0.20,
            (0.0, footprint * 0.26, height * 1.08),
            tm["secondary"], tm["trim"], fins=5, col=col,
        )
    for idx, rz in enumerate(dock_dirs):
        ca, sa = math.cos(rz), math.sin(rz)
        cp.armored_dock_chute(
            f"{prefix}_Dock_{idx}", (ca * (footprint * 0.46), sa * (footprint * 0.46), 0.0),
            rz, tm["secondary"], tm["trim"], pal["dark_glass"], width=min(0.76, footprint * 0.46), col=col,
        )


# ---------------------------------------------------------------------------
# Silhouette 5a: Conveyors V3 (T1 steel-brass) & V12 (T2 electro-mechanical)
# ---------------------------------------------------------------------------
_SHAPE_LIST = ("straight", "bend_l", "bend_r", "t_l", "t_r", "cross")


def _build_belt_shape_generic(
    bid: str,
    shape: str,
    pal: dict[str, bpy.types.Material],
    col: bpy.types.Collection,
    *,
    tier: int,
) -> None:
    tm = tier_materials(pal, tier)
    bed_mat = pal["carbon_hex"] if tier == 1 else pal["obsidian_chitin"]
    rail_mat = pal["t1_steel"] if tier == 1 else pal["t2_steel"]
    lip_mat = pal["t2_brass"] if tier == 1 else pal["t3_silver"]
    clamp_mat = pal["t1_copper"] if tier == 1 else pal["anodized_C"]
    guide_mat = pal["emissive_amber"] if tier == 1 else pal["emissive_coolant"]

    def add_bed_and_guides(prefix: str, pts: list[tuple[float, float]]) -> None:
        nk._sweep_profile(f"{prefix}_Bed", pts, nk._v1_bed_profile(0.32), bed_mat, col)
        # Keep emissive guide seams along outer rail shoulders (|lat| ~ 0.27) so center trough stays 100% chevron-free
        for sgn in (-1, 1):
            s = float(sgn)
            outer_guide = [(s * 0.268, 0.145), (s * 0.280, 0.145), (s * 0.280, 0.165), (s * 0.268, 0.165)]
            if sgn < 0:
                outer_guide = list(reversed(outer_guide))
            nk._sweep_profile(f"{prefix}_Guide_{sgn}", pts, outer_guide, guide_mat, col)

    def add_rails(prefix: str, pts: list[tuple[float, float]]) -> None:
        for sgn in (-1, 1):
            nk._sweep_profile(f"{prefix}_Rail_{sgn}", pts, nk._v1_rail_profile(sgn), rail_mat, col)
            nk._sweep_profile(f"{prefix}_Lip_{sgn}", pts, nk._v1_lip_profile(sgn), lip_mat, col)

    if shape == "straight":
        pts = nk._straight_points(-0.56, 0.0, 0.56, 0.0, segs=6)
        add_bed_and_guides(f"{bid}S", pts)
        add_rails(f"{bid}S", pts)
        for sx in (-0.34, 0.0, 0.34) if tier >= 2 else (-0.34, 0.34):
            for sy in (-0.435, 0.435):
                cp.add_box(f"{bid}S_Cl_{sx}_{sy}", (0.10, 0.070, 0.115), (sx, sy, 0.058), clamp_mat, bevel=0.008, col=col)
        if tier >= 2:
            # T2 outer rail brass induction caps (outside center trough)
            for sy in (-0.36, 0.36):
                cp.add_box(f"{bid}S_Ind_{sy}", (0.16, 0.07, 0.05), (0.0, sy, 0.21), tm["trim"], bevel=0.006, col=col)
        return

    if shape in ("bend_l", "bend_r"):
        cy = 0.5 if shape == "bend_l" else -0.5
        a0 = math.pi
        a1 = 1.5 * math.pi if shape == "bend_l" else 0.5 * math.pi
        arc = nk._arc_points(0.5, cy, 0.5, a0, a1, segs=22)
        pts = ([(0.0, 0.56)] + arc + [(0.56, 0.0)]) if shape == "bend_l" else ([(0.0, -0.56)] + arc + [(0.56, 0.0)])
        add_bed_and_guides(f"{bid}_{shape}", pts)
        add_rails(f"{bid}_{shape}", pts)
        gx = -0.34
        gy = -0.34 if shape == "bend_l" else 0.34
        cp.add_box(f"{bid}_{shape}_Gus", (0.30, 0.30, 0.15), (gx, gy, 0.075), rail_mat, bevel=0.018, taper_top=0.82, col=col)
        cp.add_box(f"{bid}_{shape}_Trim", (0.15, 0.15, 0.055), (gx, gy, 0.165), clamp_mat, bevel=0.008, rot_euler=(0, 0, math.pi * 0.25), col=col)
        ix, iy = 0.43, (0.43 if shape == "bend_l" else -0.43)
        cp.add_cyl(f"{bid}_{shape}_Piv", 0.09, 0.08, 0.23, 12, (ix, iy, 0.115), rail_mat, bevel=0.01, col=col)
        cp.add_cyl(f"{bid}_{shape}_Cap", 0.05, 0.05, 0.25, 10, (ix, iy, 0.125), lip_mat, bevel=0.005, col=col)
        return

    has_n = shape in ("t_l", "cross")
    has_s = shape in ("t_r", "cross")
    pts_we = nk._straight_points(-0.56, 0.0, 0.56, 0.0, segs=6)
    add_bed_and_guides(f"{bid}_{shape}_WE", pts_we)
    if not has_n:
        nk._sweep_profile(f"{bid}_{shape}_RN", pts_we, nk._v1_rail_profile(1), rail_mat, col)
        nk._sweep_profile(f"{bid}_{shape}_LN", pts_we, nk._v1_lip_profile(1), lip_mat, col)
    if not has_s:
        nk._sweep_profile(f"{bid}_{shape}_RS", pts_we, nk._v1_rail_profile(-1), rail_mat, col)
        nk._sweep_profile(f"{bid}_{shape}_LS", pts_we, nk._v1_lip_profile(-1), lip_mat, col)
    if has_n:
        pts_n = nk._straight_points(0.0, 0.56, 0.0, 0.0, segs=4)
        nk._sweep_profile(f"{bid}_{shape}_BedN", pts_n, nk._v1_bed_profile(0.32), bed_mat, col)
        pts_ng = nk._straight_points(0.0, 0.56, 0.0, 0.22, segs=3)
        for sgn in (-1, 1):
            nk._sweep_profile(f"{bid}_{shape}_NG_{sgn}", pts_ng, nk._v1_guide_profile(sgn), guide_mat, col)
        for sx in (-1, 1):
            cp.add_box(f"{bid}_{shape}_NStubY_{sx}", (0.15, 0.28, 0.18), (sx * 0.34, 0.42, 0.09), rail_mat, bevel=0.015, taper_top=0.84, col=col)
            cp.add_box(f"{bid}_{shape}_NStubX_{sx}", (0.28, 0.15, 0.18), (sx * 0.42, 0.34, 0.09), rail_mat, bevel=0.015, taper_top=0.84, col=col)
            cp.add_cyl(f"{bid}_{shape}_NCap_{sx}", 0.042, 0.042, 0.24, 8, (sx * 0.34, 0.34, 0.12), clamp_mat, bevel=0.004, col=col)
    if has_s:
        pts_s = nk._straight_points(0.0, -0.56, 0.0, 0.0, segs=4)
        nk._sweep_profile(f"{bid}_{shape}_BedS", pts_s, nk._v1_bed_profile(0.32), bed_mat, col)
        pts_sg = nk._straight_points(0.0, -0.56, 0.0, -0.22, segs=3)
        for sgn in (-1, 1):
            nk._sweep_profile(f"{bid}_{shape}_SG_{sgn}", pts_sg, nk._v1_guide_profile(sgn), guide_mat, col)
        for sx in (-1, 1):
            cp.add_box(f"{bid}_{shape}_SStubY_{sx}", (0.15, 0.28, 0.18), (sx * 0.34, -0.42, 0.09), rail_mat, bevel=0.015, taper_top=0.84, col=col)
            cp.add_box(f"{bid}_{shape}_SStubX_{sx}", (0.28, 0.15, 0.18), (sx * 0.42, -0.34, 0.09), rail_mat, bevel=0.015, taper_top=0.84, col=col)
            cp.add_cyl(f"{bid}_{shape}_SCap_{sx}", 0.042, 0.042, 0.24, 8, (sx * 0.34, -0.34, 0.12), clamp_mat, bevel=0.004, col=col)


def _build_belt_tread_frame_generic(
    bid: str,
    shape: str,
    frame: int,
    pal: dict[str, bpy.types.Material],
    col: bpy.types.Collection,
    *,
    tier: int,
) -> None:
    slat_mat = pal["t1_steel"] if tier == 1 else pal["t2_steel"]
    grip_mat = pal["t2_brass"] if tier == 1 else pal["t3_silver"]
    em_mat = pal["emissive_amber"] if tier == 1 else pal["emissive_coolant"]
    phase = (frame % 8) / 8.0

    def draw_slat(name: str, x: float, y: float, ang: float, scale_len: float = 1.0) -> None:
        ca, sa = math.cos(ang), math.sin(ang)

        def lpos(lx: float, ly: float, lz: float) -> tuple[float, float, float]:
            return (x + lx * ca - ly * sa, y + lx * sa + ly * ca, lz)

        cp.add_box(f"{name}_S", (0.11, 0.42 * scale_len, 0.042), lpos(0.0, 0.0, 0.046), slat_mat, bevel=0.007, taper_top=0.82, rot_euler=(0, 0, ang), col=col)
        cp.add_box(f"{name}_G", (0.042, 0.34 * scale_len, 0.025), lpos(-0.014, 0.0, 0.073), grip_mat, bevel=0.004, rot_euler=(0, 0, ang), col=col)
        for sgn in (-1, 1):
            cp.add_box(
                f"{name}_C_{sgn}", (0.068, 0.019, 0.018),
                lpos(0.024, sgn * 0.092 * scale_len, 0.078), em_mat,
                bevel=0.0, rot_euler=(0.0, 0.0, ang - sgn * math.radians(32.0)), col=col,
            )

    def place_along(pts: list[tuple[float, float]], prefix: str, count: int = 4, scale_len: float = 1.0) -> None:
        step = 1.0 / float(count)
        for i in range(-1, count + 1):
            s = (i + phase) * step
            if -0.08 <= s <= 1.08:
                px, py, ang = nk._sample_polyline_at_s(pts, s)
                draw_slat(f"{prefix}_{i}", px, py, ang, scale_len=scale_len)

    if shape == "straight":
        place_along(nk._straight_points(-0.5, 0.0, 0.5, 0.0, 8), f"{bid}T_S", count=4)
    elif shape == "bend_l":
        place_along(nk._arc_points(0.5, 0.5, 0.5, math.pi, 1.5 * math.pi, segs=24), f"{bid}T_BL", count=3, scale_len=0.92)
    elif shape == "bend_r":
        place_along(nk._arc_points(0.5, -0.5, 0.5, math.pi, 0.5 * math.pi, segs=24), f"{bid}T_BR", count=3, scale_len=0.92)
    elif shape == "t_l":
        place_along(nk._straight_points(-0.5, 0.0, 0.5, 0.0, 8), f"{bid}T_TL_WE", count=4)
        place_along(nk._straight_points(0.0, 0.5, 0.0, 0.06, 6), f"{bid}T_TL_N", count=2, scale_len=0.88)
    elif shape == "t_r":
        place_along(nk._straight_points(-0.5, 0.0, 0.5, 0.0, 8), f"{bid}T_TR_WE", count=4)
        place_along(nk._straight_points(0.0, -0.5, 0.0, -0.06, 6), f"{bid}T_TR_S", count=2, scale_len=0.88)
    elif shape == "cross":
        place_along(nk._straight_points(-0.5, 0.0, 0.5, 0.0, 8), f"{bid}T_X_WE", count=4)
        place_along(nk._straight_points(0.0, 0.5, 0.0, 0.14, 6), f"{bid}T_X_N", count=2, scale_len=0.84)
        place_along(nk._straight_points(0.0, -0.5, 0.0, -0.14, 6), f"{bid}T_X_S", count=2, scale_len=0.84)


def _build_belt_dock_generic(bid: str, pal: dict[str, bpy.types.Material], col: bpy.types.Collection, *, tier: int) -> None:
    tm = tier_materials(pal, tier)
    em_m = pal["emissive_amber"] if tier == 1 else pal["emissive_coolant"]
    cp.add_box(f"{bid}D_Frame", (0.20, 0.86, 0.25), (0.41, 0.0, 0.125), tm["primary"], bevel=0.018, taper_top=0.88, col=col)
    cp.add_box(f"{bid}D_Arch", (0.14, 0.62, 0.28), (0.42, 0.0, 0.14), tm["dark"], bevel=0.012, col=col)
    cp.add_box(f"{bid}D_Mouth", (0.12, 0.48, 0.14), (0.43, 0.0, 0.10), pal["dark_glass"], bevel=0.004, col=col)
    for sgn in (-1, 1):
        cp.add_box(f"{bid}D_Jaw_{sgn}", (0.28, 0.14, 0.27), (0.37, sgn * 0.35, 0.135), tm["secondary"], bevel=0.014, taper_top=0.82, col=col)
        cp.add_cyl(f"{bid}D_Bolt_{sgn}", 0.045, 0.038, 0.30, 8, (0.41, sgn * 0.35, 0.15), tm["trim"], bevel=0.005, col=col)
    cp.add_box(f"{bid}D_Strip", (0.045, 0.46, 0.025), (0.38, 0.0, 0.275), tm["accent"], bevel=0.004, col=col)
    cp.add_box(f"{bid}D_Led", (0.024, 0.18, 0.018), (0.39, 0.0, 0.292), em_m, bevel=0.0, col=col)


def build_v3_shape(shape: str, pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    _build_belt_shape_generic("V3", shape, pal, col, tier=1)


def build_v3_tread_frame(shape: str, frame: int, pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    _build_belt_tread_frame_generic("V3", shape, frame, pal, col, tier=1)


def build_v3_dock(pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    _build_belt_dock_generic("V3", pal, col, tier=1)


def build_v12_shape(shape: str, pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    _build_belt_shape_generic("V12", shape, pal, col, tier=2)


def build_v12_tread_frame(shape: str, frame: int, pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    _build_belt_tread_frame_generic("V12", shape, frame, pal, col, tier=2)


def build_v12_dock(pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    _build_belt_dock_generic("V12", pal, col, tier=2)


# ---------------------------------------------------------------------------
# Silhouette 5b: Pipes V8a (T1 Clay/Terracotta) & V13 (T2 High-Pressure Steel)
# ---------------------------------------------------------------------------
def _build_pipe_shape_generic(
    bid: str,
    shape: str,
    pal: dict[str, bpy.types.Material],
    col: bpy.types.Collection,
    *,
    kind: str,  # "clay" or "pressure"
) -> None:
    edges_map = {
        "straight": ("w", "e"),
        "bend_l": ("n", "e"),
        "bend_r": ("s", "e"),
        "t_l": ("w", "n", "e"),
        "t_r": ("w", "s", "e"),
        "cross": ("w", "n", "s", "e"),
    }
    is_clay = (kind == "clay")
    tube_mat = pal["t1_brick_hi"] if is_clay else pal["t2_steel"]
    cradle_mat = pal["t0_stone"] if is_clay else pal["obsidian_chitin"]
    collar_mat = pal["t1_brick"] if is_clay else pal["t2_brass"]
    band_mat = pal["armor_slate"] if is_clay else pal["t3_silver"]
    em_mat = pal["emissive_amber"] if is_clay else pal["emissive_coolant"]

    # Central manifold hub
    hub_r = 0.22 if is_clay else 0.25
    cp.add_cyl(f"{bid}_{shape}_Hub", hub_r, hub_r, 0.30, 20, (0.0, 0.0, 0.16), tube_mat, bevel=0.012, col=col)
    cp.add_ring(f"{bid}_{shape}_HubRing", hub_r + 0.04, hub_r - 0.03, 0.08, 20, (0.0, 0.0, 0.30), band_mat, bevel=0.008, col=col)
    if is_clay:
        # Subtle warm kiln seal pip on hub top
        cp.add_cyl(f"{bid}_{shape}_Pip", 0.045, 0.045, 0.03, 10, (0.0, 0.0, 0.32), em_mat, bevel=0.0, col=col)
    else:
        # High-pressure sight slot + tiny coolant/pressure indicator
        cp.add_cyl(f"{bid}_{shape}_GaugeRim", 0.11, 0.11, 0.06, 14, (0.0, 0.0, 0.33), collar_mat, bevel=0.006, col=col)
        cp.add_cyl(f"{bid}_{shape}_GaugeLed", 0.048, 0.048, 0.04, 12, (0.0, 0.0, 0.355), em_mat, bevel=0.0, col=col)

    rot_map = {
        "e": (0.0, math.pi * 0.5, 0.0),
        "w": (0.0, math.pi * 0.5, 0.0),
        "n": (math.pi * 0.5, 0.0, 0.0),
        "s": (math.pi * 0.5, 0.0, 0.0),
    }
    loc_map = {
        "e": (0.26, 0.0, 0.16),
        "w": (-0.26, 0.0, 0.16),
        "n": (0.0, 0.26, 0.16),
        "s": (0.0, -0.26, 0.16),
    }
    flange_map = {
        "n": ((0.0, 0.455, 0.16), math.pi * 0.5),
        "s": ((0.0, -0.455, 0.16), -math.pi * 0.5),
        "e": ((0.455, 0.0, 0.16), 0.0),
        "w": ((-0.455, 0.0, 0.16), math.pi),
    }
    for e in edges_map[shape]:
        rz = {"e": 0.0, "w": math.pi, "n": math.pi * 0.5, "s": -math.pi * 0.5}[e]
        cp.add_box(f"{bid}_{shape}_{e}_Cradle", (0.50, 0.38, 0.10), (loc_map[e][0], loc_map[e][1], 0.05), cradle_mat, bevel=0.01, rot_euler=(0, 0, rz), col=col)
        rad = 0.175 if is_clay else 0.195
        cp.add_cyl(f"{bid}_{shape}_{e}_Tube", rad, rad, 0.54, 20, loc_map[e], tube_mat, bevel=0.0, rot_euler=rot_map[e], col=col)
        mid = (loc_map[e][0] * 0.92, loc_map[e][1] * 0.92, 0.16)
        cp.add_box(f"{bid}_{shape}_{e}_Band", (0.06, 0.40, 0.26), mid, band_mat if is_clay else collar_mat, bevel=0.008, rot_euler=(0, 0, rz), col=col)
        fl_loc, fl_rz = flange_map[e]
        cp.add_box(f"{bid}_{shape}_{e}_Fl", (0.095, 0.46, 0.28), fl_loc, collar_mat if is_clay else band_mat, bevel=0.012, rot_euler=(0, 0, fl_rz), col=col)


def build_v8a_shape(shape: str, pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    _build_pipe_shape_generic("V8a", shape, pal, col, kind="clay")


def build_v13_shape(shape: str, pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    _build_pipe_shape_generic("V13", shape, pal, col, kind="pressure")


# ---------------------------------------------------------------------------
# Silhouette 5c: 6 Logistics & Support Buildings (V2, V10, V11, V14, W2, T8)
# ---------------------------------------------------------------------------
def build_v2_storage(pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    """V2 (2x2) Rough Timber & Stone Storage Warehouse (T0)."""
    silhouette_chamfered_box_bay("V2", 1.88, 0.34, pal, col, tier=0, has_louver=False, dock_dirs=(0.0, math.pi * 0.5, math.pi, -math.pi * 0.5))
    # Plank timber roof panels + stone corner blocks + central skylight hatch
    cp.add_box("V2_Roof", (1.42, 1.42, 0.24), (0.0, 0.0, 0.44), pal["t0_timber"], bevel=0.025, taper_top=0.90, col=col)
    for i in (-0.42, 0.0, 0.42):
        cp.add_box(f"V2_Beam_{i}", (1.36, 0.09, 0.06), (0.0, i, 0.58), pal["t0_timber_dark"], bevel=0.008, col=col)
    cp.add_box("V2_HatchFrame", (0.54, 0.54, 0.10), (0.0, 0.0, 0.60), pal["t0_stone"], bevel=0.015, col=col)
    cp.add_box("V2_Hatch", (0.36, 0.36, 0.06), (0.0, 0.0, 0.64), pal["carbon_hex"], bevel=0.008, col=col)
    cp.add_box("V2_Lantern", (0.09, 0.09, 0.04), (0.0, 0.0, 0.68), pal["emissive_K"], bevel=0.0, col=col)


def build_v10_fluid_tank(pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    """V10 (2x2) Fluid Storage Tank (T1 riveted steel & copper)."""
    silhouette_cylindrical_tank_tower("V10", 1.88, 0.68, 0.62, pal, col, tier=1, sight_glass=True, em_mat=pal["emissive_coolant"])
    # 4 NSEW fluid port flanges
    for i, a in enumerate((0.0, math.pi * 0.5, math.pi, -math.pi * 0.5)):
        ca, sa = math.cos(a), math.sin(a)
        cp.add_box(f"V10_Port_{i}", (0.28, 0.42, 0.24), (ca * 0.80, sa * 0.80, 0.14), pal["t1_copper"], bevel=0.012, rot_euler=(0, 0, a), col=col)
    # Top inspection hatch + pressure relief valve
    cp.add_cyl("V10_TopValve", 0.18, 0.14, 0.14, 12, (0.22, 0.18, 0.96), pal["t2_brass"], bevel=0.01, col=col)


def build_v11_incinerator(pal: dict[str, bpy.types.Material], col: bpy.types.Collection, active: bool = False) -> None:
    """V11 (1x1) Incinerator / Overflow Burner (T1)."""
    cp.chamfer_chassis("V11_Base", 0.90, 0.26, (0.0, 0.0, 0.0), pal["carbon_hex"], pal["t1_brick"], pal["t2_brass"], chamfer_frac=0.16, col=col)
    cp.add_ring("V11_Ring", 0.34, 0.20, 0.16, 12, (0.0, 0.0, 0.34), pal["t1_steel"], bevel=0.014, col=col)
    pit_mat = pal["emissive_M"] if active else pal["dark_glass"]
    cp.add_cyl("V11_Pit", 0.22, 0.22, 0.08, 12, (0.0, 0.0, 0.30), pit_mat, bevel=0.0, col=col)
    # Protective cast-iron grate bars across mouth
    for i in (-0.10, 0.0, 0.10):
        cp.add_box(f"V11_Bar_{i}", (0.36, 0.042, 0.045), (0.0, i, 0.41), pal["carbon_hex"], bevel=0.005, col=col)
    # Small side exhaust chimney stack
    cp.add_cyl("V11_Stack", 0.09, 0.075, 0.28, 10, (-0.26, 0.26, 0.34), pal["t1_steel"], bevel=0.008, col=col)
    cp.add_box("V11_PilotLed", (0.055, 0.055, 0.03), (0.28, -0.28, 0.28), pal["emissive_M"], bevel=0.0, col=col)


def build_v14_warehouse(pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    """V14 (3x3) Industrial Warehouse Vault (T2 concrete + charcoal steel + brass gantry)."""
    silhouette_chamfered_box_bay("V14", 2.86, 0.46, pal, col, tier=2, has_louver=True, dock_dirs=(0.0, math.pi * 0.5, math.pi, -math.pi * 0.5))
    # Heavy ribbed concrete roof bays
    cp.add_box("V14_Vault", (2.22, 2.22, 0.30), (0.0, 0.0, 0.60), pal["t2_concrete"], bevel=0.03, taper_top=0.92, col=col)
    for sx in (-0.65, 0.0, 0.65):
        cp.add_box(f"V14_Rib_{sx}", (0.16, 2.16, 0.10), (sx, 0.0, 0.78), pal["t2_steel"], bevel=0.012, col=col)
    # Corner gantry hoists + central bay status skylight
    for i, (sx, sy) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1))):
        cp.add_box(f"V14_Hoist_{i}", (0.36, 0.36, 0.24), (sx * 1.02, sy * 1.02, 0.56), pal["t2_steel"], bevel=0.016, taper_top=0.84, col=col)
        cp.add_cyl(f"V14_Pin_{i}", 0.08, 0.065, 0.12, 8, (sx * 1.02, sy * 1.02, 0.72), pal["t2_brass"], bevel=0.008, col=col)
    cp.add_box("V14_Skylight", (0.52, 0.52, 0.06), (0.0, 0.0, 0.78), pal["dark_glass"], bevel=0.008, col=col)
    for sgn in (-1, 1):
        cp.add_box(f"V14_Led_{sgn}", (0.28, 0.04, 0.03), (0.0, sgn * 0.30, 0.80), pal["emissive_coolant"], bevel=0.0, col=col)


def build_w2_ammo_relay(pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    """W2 (1x1) Ammo Relay Block (NO _turret.png! Oxide crimson + iron feed manifold)."""
    cp.chamfer_chassis("W2_Base", 0.90, 0.28, (0.0, 0.0, 0.0), pal["carbon_hex"], pal["t1_steel"], pal["t2_brass"], chamfer_frac=0.16, col=col)
    # Cross-axis armored ammo chutes (W->E, N, S)
    for lbl, loc, rz in (
        ("W", (-0.40, 0.0, 0.0), math.pi),
        ("E", (0.40, 0.0, 0.0), 0.0),
        ("N", (0.0, 0.40, 0.0), math.pi * 0.5),
        ("S", (0.0, -0.40, 0.0), -math.pi * 0.5),
    ):
        cp.armored_dock_chute(f"W2_Chute_{lbl}", loc, rz, pal["t1_steel"], pal["anodized_W"], pal["dark_glass"], width=0.46, col=col)
    # Raised oxide-crimson ammo drum core
    cp.add_cyl("W2_Drum", 0.24, 0.21, 0.22, 8, (0.0, 0.0, 0.36), pal["anodized_W"], bevel=0.014, col=col, smooth=False)
    cp.add_cyl("W2_Cap", 0.14, 0.14, 0.06, 8, (0.0, 0.0, 0.48), pal["t2_brass"], bevel=0.008, col=col, smooth=False)
    cp.add_cyl("W2_Led", 0.05, 0.05, 0.03, 8, (0.0, 0.0, 0.515), pal["emissive_crimson"], bevel=0.0, col=col)


def build_t8_passthrough_wall(pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    """T8 (1x1) Fortified Pass-Through Wall (T2 concrete + arched belt/pipe tunnels)."""
    # Corner fortified piers leaving orthogonal pass-through tunnels E/W and N/S
    for i, (sx, sy) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1))):
        cp.add_box(f"T8_Pier_{i}", (0.34, 0.34, 0.48), (sx * 0.31, sy * 0.31, 0.24), pal["t2_concrete"], bevel=0.020, taper_top=0.86, col=col)
        cp.add_box(f"T8_Cap_{i}", (0.22, 0.22, 0.10), (sx * 0.31, sy * 0.31, 0.51), pal["t2_steel"], bevel=0.012, col=col)
    # Dark recessed tunnel floor & roof lintel bridge
    cp.add_box("T8_Floor", (0.96, 0.96, 0.06), (0.0, 0.0, 0.03), pal["obsidian_chitin"], bevel=0.004, col=col)
    cp.add_box("T8_RoofX", (0.96, 0.36, 0.14), (0.0, 0.0, 0.44), pal["t2_steel"], bevel=0.014, col=col)
    cp.add_box("T8_RoofY", (0.36, 0.96, 0.14), (0.0, 0.0, 0.44), pal["t2_steel"], bevel=0.014, col=col)
    cp.add_box("T8_CenterHub", (0.44, 0.44, 0.18), (0.0, 0.0, 0.47), pal["t2_concrete"], bevel=0.018, taper_top=0.84, col=col)
    cp.add_box("T8_BrassRing", (0.20, 0.20, 0.05), (0.0, 0.0, 0.57), pal["t2_brass"], bevel=0.006, col=col)
    cp.add_box("T8_Led", (0.075, 0.075, 0.025), (0.0, 0.0, 0.60), pal["emissive_sage"], bevel=0.0, col=col)


# ---------------------------------------------------------------------------
# Silhouette 5d: 6 Remaining 4x4 Wall Atlases + 3 2x2 Heavy Walls
# ---------------------------------------------------------------------------
def _wall_arms_bbox(mask: int) -> tuple[float, float, float, float, float, float]:
    has_n = bool(mask & 1)
    has_e = bool(mask & 2)
    has_s = bool(mask & 4)
    has_w = bool(mask & 8)
    x_min = -0.53 if has_w else -0.45
    x_max = 0.53 if has_e else 0.45
    y_min = -0.53 if has_s else -0.45
    y_max = 0.53 if has_n else 0.45
    return (x_min, x_max, y_min, y_max, (x_min + x_max) * 0.5, (y_min + y_max) * 0.5)


def build_wall_atlas_mask(bid: str, mask: int, pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    """Builds 1 bitmask state (0..15) for T1a, T2, T3, T6a, T7a, T10a."""
    has_n, has_e, has_s, has_w = bool(mask & 1), bool(mask & 2), bool(mask & 4), bool(mask & 8)
    x0, x1, y0, y1, cx, cy = _wall_arms_bbox(mask)
    sx, sy = x1 - x0, y1 - y0

    if bid == "T1a":
        # T0 Timber Palisade: vertical plank log stakes + horizontal cross brace + iron nail pins
        cp.add_box("T1a_Base", (sx, sy, 0.34), (cx, cy, 0.17), pal["t0_timber_dark"], bevel=0.018, taper_top=0.92, col=col)
        # Timber planks
        for k in (-0.28, -0.10, 0.10, 0.28):
            cp.add_box(f"T1a_Plank_{k}", (0.14, sy * 0.92, 0.10), (k, cy, 0.38), pal["t0_timber"], bevel=0.010, col=col)
        if has_e or has_w:
            cp.add_box("T1a_BraceX", (sx, 0.22, 0.12), (cx, 0.0, 0.42), pal["t0_timber_dark"], bevel=0.012, col=col)
        if has_n or has_s:
            cp.add_box("T1a_BraceY", (0.22, sy, 0.12), (0.0, cy, 0.42), pal["t0_timber_dark"], bevel=0.012, col=col)
        cp.add_box("T1a_Hub", (0.36, 0.36, 0.08), (0.0, 0.0, 0.46), pal["t0_timber"], bevel=0.010, col=col)
        cp.add_box("T1a_Band", (0.14, 0.14, 0.04), (0.0, 0.0, 0.51), pal["carbon_hex"], bevel=0.005, rot_euler=(0, 0, math.pi * 0.25), col=col)
        cp.add_box("T1a_Pin", (0.055, 0.055, 0.03), (0.0, 0.0, 0.53), pal["emissive_K"], bevel=0.0, col=col)
        return

    if bid == "T2":
        # T1 Terracotta Brick & Iron Wall
        cp.add_box("T2_Base", (sx, sy, 0.40), (cx, cy, 0.20), pal["t1_brick"], bevel=0.022, taper_top=0.90, col=col)
        cp.add_box("T2_Course", (sx * 0.90, sy * 0.90, 0.10), (cx, cy, 0.43), pal["t1_brick_hi"], bevel=0.014, col=col)
        if has_n or has_s:
            yn = 0.54 if has_n else 0.22
            ys = -0.54 if has_s else -0.22
            cp.add_box("T2_IronY", (0.28, yn - ys, 0.12), (0.0, (yn + ys) * 0.5, 0.46), pal["t1_steel"], bevel=0.012, col=col)
        if has_e or has_w:
            xe = 0.54 if has_e else 0.22
            xw = -0.54 if has_w else -0.22
            cp.add_box("T2_IronX", (xe - xw, 0.28, 0.12), ((xe + xw) * 0.5, 0.0, 0.46), pal["t1_steel"], bevel=0.012, col=col)
        cp.add_box("T2_Cap", (0.42, 0.42, 0.14), (0.0, 0.0, 0.48), pal["t1_steel"], bevel=0.014, col=col)
        cp.add_box("T2_Rivet", (0.08, 0.08, 0.03), (0.0, 0.0, 0.56), pal["emissive_K"], bevel=0.0, col=col)
        return

    if bid == "T3":
        # T1 Mechanical Blast Door: steel frame + brass interlocking sliding shutters
        cp.add_box("T3_Base", (sx, sy, 0.40), (cx, cy, 0.20), pal["t1_steel"], bevel=0.022, taper_top=0.92, col=col)
        cp.add_box("T3_Well", (0.64, 0.64, 0.12), (0.0, 0.0, 0.40), pal["carbon_hex"], bevel=0.01, col=col)
        for sgn in (-1, 1):
            cp.add_box(f"T3_Leaf_{sgn}", (0.26, 0.56, 0.12), (sgn * 0.16, 0.0, 0.45), pal["t2_brass"], bevel=0.012, col=col)
        if has_n or has_s:
            yn = 0.54 if has_n else 0.24
            ys = -0.54 if has_s else -0.24
            cp.add_box("T3_RailY", (0.22, yn - ys, 0.10), (0.0, (yn + ys) * 0.5, 0.44), pal["armor_slate"], bevel=0.01, col=col)
        if has_e or has_w:
            xe = 0.54 if has_e else 0.24
            xw = -0.54 if has_w else -0.24
            cp.add_box("T3_RailX", (xe - xw, 0.22, 0.10), ((xe + xw) * 0.5, 0.0, 0.44), pal["armor_slate"], bevel=0.01, col=col)
        cp.add_box("T3_Beacon", (0.08, 0.08, 0.03), (0.0, 0.0, 0.52), pal["emissive_sage"], bevel=0.0, col=col)
        return

    if bid == "T6a":
        # T2 1x1 Concrete Wall: cast concrete slab + 4 rebar studs + steel parapet
        cp.add_box("T6a_Base", (sx, sy, 0.44), (cx, cy, 0.22), pal["t2_steel"], bevel=0.024, taper_top=0.90, col=col)
        cp.add_box("T6a_Slab", (sx * 0.88, sy * 0.88, 0.14), (cx, cy, 0.46), pal["t2_concrete"], bevel=0.018, taper_top=0.88, col=col)
        if has_n or has_s:
            yn = 0.54 if has_n else 0.20
            ys = -0.54 if has_s else -0.20
            cp.add_box("T6a_RibY", (0.28, yn - ys, 0.10), (0.0, (yn + ys) * 0.5, 0.52), pal["t2_concrete"], bevel=0.012, col=col)
        if has_e or has_w:
            xe = 0.54 if has_e else 0.20
            xw = -0.54 if has_w else -0.20
            cp.add_box("T6a_RibX", (xe - xw, 0.28, 0.10), ((xe + xw) * 0.5, 0.0, 0.52), pal["t2_concrete"], bevel=0.012, col=col)
        for i, (rx, ry) in enumerate(((-0.24, -0.24), (0.24, -0.24), (0.24, 0.24), (-0.24, 0.24))):
            cp.add_cyl(f"T6a_Stud_{i}", 0.042, 0.036, 0.06, 6, (rx, ry, 0.55), pal["t2_brass"], bevel=0.004, col=col, smooth=False)
        cp.add_box("T6a_Led", (0.07, 0.07, 0.025), (0.0, 0.0, 0.56), pal["emissive_coolant"], bevel=0.0, col=col)
        return

    if bid == "T7a":
        # T2 1x1 Surge / Anti-Lightning Steel Wall: dark slate steel + copper lightning rod
        cp.add_box("T7a_Base", (sx, sy, 0.44), (cx, cy, 0.22), pal["t2_steel"], bevel=0.024, taper_top=0.88, col=col)
        if has_n or has_s:
            yn = 0.54 if has_n else 0.22
            ys = -0.54 if has_s else -0.22
            cp.add_box("T7a_BusY", (0.24, yn - ys, 0.10), (0.0, (yn + ys) * 0.5, 0.47), pal["anodized_C"], bevel=0.01, col=col)
        if has_e or has_w:
            xe = 0.54 if has_e else 0.22
            xw = -0.54 if has_w else -0.22
            cp.add_box("T7a_BusX", (xe - xw, 0.24, 0.10), ((xe + xw) * 0.5, 0.0, 0.47), pal["anodized_C"], bevel=0.01, col=col)
        cp.add_cyl("T7a_Insul", 0.22, 0.18, 0.12, 12, (0.0, 0.0, 0.50), pal["armor_slate"], bevel=0.01, col=col)
        cp.add_cyl("T7a_Rod", 0.09, 0.03, 0.18, 8, (0.0, 0.0, 0.60), pal["t1_copper"], bevel=0.006, col=col)
        cp.add_cyl("T7a_Tip", 0.045, 0.045, 0.04, 8, (0.0, 0.0, 0.69), pal["emissive_coolant"], bevel=0.0, col=col)
        return

    # T10a: T3 1x1 Super-Frame Wall
    cp.add_box("T10a_Base", (sx, sy, 0.46), (cx, cy, 0.23), pal["t3_titan"], bevel=0.026, taper_top=0.88, col=col)
    if has_n or has_s:
        yn = 0.54 if has_n else 0.22
        ys = -0.54 if has_s else -0.22
        cp.add_box("T10a_ArmY", (0.28, yn - ys, 0.12), (0.0, (yn + ys) * 0.5, 0.49), pal["t3_silver"], bevel=0.014, col=col)
    if has_e or has_w:
        xe = 0.54 if has_e else 0.22
        xw = -0.54 if has_w else -0.22
        cp.add_box("T10a_ArmX", (xe - xw, 0.28, 0.12), ((xe + xw) * 0.5, 0.0, 0.49), pal["t3_silver"], bevel=0.014, col=col)
    cp.add_box("T10a_CoreBezel", (0.44, 0.44, 0.14), (0.0, 0.0, 0.50), pal["t3_silver"], bevel=0.016, taper_top=0.84, col=col)
    cp.add_box("T10a_CoreJewel", (0.14, 0.14, 0.05), (0.0, 0.0, 0.58), pal["emissive_coolant"], bevel=0.004, rot_euler=(0, 0, math.pi * 0.25), col=col)


def build_wall_2x2(bid: str, pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    """Builds 2x2 heavy wall blocks: T6b, T7b, T10b (128x128)."""
    if bid == "T6b":
        cp.chamfer_chassis("T6b_Base", 1.92, 0.44, (0.0, 0.0, 0.0), pal["t2_steel"], pal["t2_concrete"], pal["t2_brass"], chamfer_frac=0.12, col=col)
        # Cruciform heavy concrete ribs
        cp.add_box("T6b_RibX", (1.74, 0.44, 0.18), (0.0, 0.0, 0.50), pal["t2_concrete"], bevel=0.022, taper_top=0.86, col=col)
        cp.add_box("T6b_RibY", (0.44, 1.74, 0.18), (0.0, 0.0, 0.50), pal["t2_concrete"], bevel=0.022, taper_top=0.86, col=col)
        for i, (sx, sy) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1))):
            cp.add_box(f"T6b_Bast_{i}", (0.56, 0.56, 0.20), (sx * 0.56, sy * 0.56, 0.50), pal["t2_steel"], bevel=0.022, taper_top=0.82, col=col)
            cp.add_cyl(f"T6b_Bolt_{i}", 0.08, 0.07, 0.08, 6, (sx * 0.56, sy * 0.56, 0.62), pal["t2_brass"], bevel=0.006, col=col, smooth=False)
        cp.add_box("T6b_Hub", (0.54, 0.54, 0.16), (0.0, 0.0, 0.58), pal["t2_concrete"], bevel=0.018, col=col)
        cp.add_box("T6b_Led", (0.12, 0.12, 0.03), (0.0, 0.0, 0.67), pal["emissive_coolant"], bevel=0.0, col=col)
        return

    if bid == "T7b":
        cp.chamfer_chassis("T7b_Base", 1.92, 0.44, (0.0, 0.0, 0.0), pal["t2_steel"], pal["anodized_C"], pal["t2_brass"], chamfer_frac=0.14, col=col)
        # Diagonal V-armor struts + 4 corner copper arrestor rods
        for i in range(4):
            a = math.radians(45 + i * 90)
            ca, sa = math.cos(a), math.sin(a)
            cp.add_box(f"T7b_V_{i}", (0.66, 0.22, 0.16), (ca * 0.52, sa * 0.52, 0.50), pal["armor_slate"], bevel=0.016, rot_euler=(0, 0, a), col=col)
            cp.add_cyl(f"T7b_Ins_{i}", 0.14, 0.12, 0.14, 12, (ca * 0.72, sa * 0.72, 0.52), pal["t2_concrete"], bevel=0.01, col=col)
            cp.add_cyl(f"T7b_Rod_{i}", 0.065, 0.025, 0.24, 8, (ca * 0.72, sa * 0.72, 0.66), pal["t1_copper"], bevel=0.005, col=col)
            cp.add_cyl(f"T7b_Tip_{i}", 0.035, 0.035, 0.04, 8, (ca * 0.72, sa * 0.72, 0.78), pal["emissive_coolant"], bevel=0.0, col=col)
        cp.add_cyl("T7b_CenterCoil", 0.36, 0.30, 0.18, 16, (0.0, 0.0, 0.52), pal["t1_copper"], bevel=0.012, col=col)
        cp.add_cyl("T7b_CoreLed", 0.11, 0.11, 0.04, 12, (0.0, 0.0, 0.62), pal["emissive_coolant"], bevel=0.0, col=col)
        return

    # T10b: 2x2 Super-Frame Fortress
    cp.chamfer_chassis("T10b_Base", 1.92, 0.48, (0.0, 0.0, 0.0), pal["t3_titan"], pal["t3_silver"], pal["t2_brass"], chamfer_frac=0.16, col=col)
    for i in range(4):
        a = math.radians(45 + i * 90)
        ca, sa = math.cos(a), math.sin(a)
        cp.add_box(f"T10b_Wing_{i}", (0.76, 0.32, 0.20), (ca * 0.56, sa * 0.56, 0.54), pal["t3_silver"], bevel=0.020, taper_top=0.84, rot_euler=(0, 0, a), col=col)
        cp.add_box(f"T10b_Chn_{i}", (0.28, 0.05, 0.03), (ca * 0.44, sa * 0.44, 0.65), pal["emissive_coolant"], bevel=0.0, rot_euler=(0, 0, a), col=col)
    cp.add_ring("T10b_Ring", 0.50, 0.34, 0.16, 16, (0.0, 0.0, 0.58), pal["t3_titan"], bevel=0.014, col=col)
    cp.add_box("T10b_Core", (0.26, 0.26, 0.10), (0.0, 0.0, 0.60), pal["emissive_coolant"], bevel=0.008, rot_euler=(0, 0, math.pi * 0.25), col=col)


# ---------------------------------------------------------------------------
# Warm-Session Driver Helpers with `--resume` Support
# ---------------------------------------------------------------------------
class EarthyRenderSession:
    """Keeps Cycles OptiX, lights, and materials warm across arbitrary batches."""

    def __init__(self, *, resume: bool = True, samples_default: int = 44) -> None:
        ensure_cache_gdignore()
        CACHE_DIR.mkdir(parents=True, exist_ok=True)
        self.resume = resume
        self.samples_default = samples_default

        setup_env.clear_scene()
        self.backend = setup_env.configure_cycles(samples=samples_default, res_x=192, res_y=192, use_denoise=True)
        self.scene = bpy.context.scene
        for n in self.scene.world.node_tree.nodes:
            if n.type == "BACKGROUND":
                n.inputs["Color"].default_value = (0.30, 0.35, 0.40, 1.0)
                n.inputs["Strength"].default_value = 0.72
        self.scene.view_settings.exposure = 0.32

        self.ortho_cam = setup_env.add_ortho_camera(ortho_scale=1.0)
        self.icon_cam = setup_env.add_tilted_icon_camera(ortho_scale=0.92)
        self.scene.camera = self.ortho_cam
        self.lights = self._setup_lights()
        self.pal = get_kitbash_palette()
        self.build_col = bpy.data.collections.new("BuildRoot")
        self.scene.collection.children.link(self.build_col)

    def _setup_lights(self) -> list[bpy.types.Object]:
        objs: list[bpy.types.Object] = []
        sun_d = bpy.data.lights.new("EarthyKeySun", type="SUN")
        sun_d.energy = 4.5
        sun_d.color = (1.0, 0.94, 0.83)
        sun_d.angle = math.radians(2.6)
        sun_o = bpy.data.objects.new("EarthyKeySun", sun_d)
        self.scene.collection.objects.link(sun_o)
        sun_o.location = (-7.5, 7.5, 6.8)
        sun_o.rotation_euler = (Vector((0, 0, 0)) - sun_o.location).to_track_quat("-Z", "Y").to_euler()
        objs.append(sun_o)

        fill_d = bpy.data.lights.new("EarthyFill", type="AREA")
        fill_d.energy = 95.0
        fill_d.color = (0.58, 0.68, 0.78)
        fill_d.size = 7.5
        fill_o = bpy.data.objects.new("EarthyFill", fill_d)
        self.scene.collection.objects.link(fill_o)
        fill_o.location = (5.5, -5.0, 6.5)
        fill_o.rotation_euler = (Vector((0, 0, 0)) - fill_o.location).to_track_quat("-Z", "Y").to_euler()
        objs.append(fill_o)

        rim_d = bpy.data.lights.new("EarthyBounce", type="AREA")
        rim_d.energy = 52.0
        rim_d.color = (0.90, 0.82, 0.68)
        rim_d.size = 5.5
        rim_o = bpy.data.objects.new("EarthyBounce", rim_d)
        self.scene.collection.objects.link(rim_o)
        rim_o.location = (4.0, 6.0, 4.5)
        rim_o.rotation_euler = (Vector((0, 0, 0)) - rim_o.location).to_track_quat("-Z", "Y").to_euler()
        objs.append(rim_o)
        return objs

    def _scale_lights(self, scale: float, crisp: bool = True) -> None:
        locs = {
            "EarthyKeySun": (-7.5, 7.5, 6.8),
            "EarthyFill": (5.5, -5.0, 6.5),
            "EarthyBounce": (4.0, 6.0, 4.5),
        }
        energies = {"EarthyKeySun": 4.5, "EarthyFill": 95.0, "EarthyBounce": 52.0}
        for o in self.lights:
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

    def _clear_build_root(self) -> None:
        objs = list(self.build_col.objects)
        meshes, curves, lights = set(), set(), set()
        for obj in objs:
            if obj.type == "MESH" and obj.data is not None:
                meshes.add(obj.data)
            elif obj.type == "CURVE" and obj.data is not None:
                curves.add(obj.data)
            elif obj.type == "LIGHT" and obj.data is not None:
                lights.add(obj.data)
            bpy.data.objects.remove(obj, do_unlink=True)
        for m in meshes:
            if m.users == 0:
                bpy.data.meshes.remove(m)
        for c in curves:
            if c.users == 0:
                bpy.data.curves.remove(c)
        for l in lights:
            if l.users == 0:
                bpy.data.lights.remove(l)

    def _render_emissive_clean(self, out_path: Path, samples: int = 16) -> None:
        scene = self.scene
        holdout_mat = self.pal["holdout"]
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

        for lo in self.lights:
            lo.hide_render = True
        hidden_local_lights = []
        saved_mats = []
        for obj in self.build_col.objects:
            if obj.type == "LIGHT" and not obj.hide_render:
                obj.hide_render = True
                hidden_local_lights.append(obj)
            elif obj.type in ("MESH", "CURVE") and not obj.hide_render:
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
            setup_env.render_to_file(str(out_path))
        finally:
            for obj, orig_slots in saved_mats:
                for i, mat in enumerate(orig_slots):
                    if i < len(obj.material_slots):
                        obj.material_slots[i].material = mat
            for obj in hidden_local_lights:
                obj.hide_render = False
            for lo in self.lights:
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

    def run_job(
        self,
        name: str,
        res: int,
        ortho_scale: float,
        build_fn: Callable[[dict[str, bpy.types.Material], bpy.types.Collection], None],
        *,
        samples: int | None = None,
        emissive: bool = False,
        tilted: bool = False,
        light_scale: float = 1.0,
        crisp: bool = True,
        glow_lights=None,
    ) -> None:
        base_out = CACHE_DIR / f"{name}.png"
        em_out = CACHE_DIR / f"{name}_emissive.png"
        if self.resume and base_out.exists() and base_out.stat().st_size > 256:
            if not emissive or (em_out.exists() and em_out.stat().st_size > 128):
                return

        self._clear_build_root()
        self.scene.render.resolution_x = res
        self.scene.render.resolution_y = res
        self.scene.cycles.samples = samples or self.samples_default
        cam = self.icon_cam if tilted else self.ortho_cam
        cam.data.ortho_scale = ortho_scale
        self.scene.camera = cam
        self._scale_lights(light_scale, crisp=crisp)

        if glow_lights:
            for lname, loc, col_rgb, energy, rad in glow_lights:
                ld = bpy.data.lights.new(lname, type="POINT")
                ld.color = col_rgb
                ld.energy = energy
                ld.shadow_soft_size = rad
                lo = bpy.data.objects.new(lname, ld)
                self.build_col.objects.link(lo)
                lo.location = loc

        build_fn(self.pal, self.build_col)
        setup_env.render_to_file(str(base_out))
        if emissive:
            self._render_emissive_clean(em_out, samples=16)
        print(f"[KITBASH] {name:<28} ({res:3d}px, {self.backend})")
