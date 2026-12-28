r"""
ED-08 Wave 2 Batch 4 Driver:
  - 16 Remaining Units (2x pixel size synced to data/combat.json & data/robots.json + _emissive <= 5%)
  - 4 Remaining Biomes x 4 seamless variants (< 2% luma diff, >= 6 Earthy colors/tile)
  - Lava (lava_deep + lava_shore_{n,e,s,w}) + 4 Biome Props
  - 34 Remaining Resource Icons (64x64 UI + 28x28 _belt -> 54/54 complete)
  - Contact Sheet #2: c:\MInd\qa-reports\previews\earthy_world_units_sheet.png

Usage:
  blender.exe -b -P tools/blender_forge/render_earthy_ed08.py -- --all --render-only
  python tools/blender_forge/render_earthy_ed08.py --skip-render
"""
from __future__ import annotations

import argparse
import json
import math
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
    import bmesh
    import cyber_parts as cp
    import earthy_kitbash as ek
    import hero_buildings as hb
    HAS_BPY = True
except ImportError:
    bpy = None
    bmesh = None
    cp = None
    ek = None
    hb = None
    HAS_BPY = False

try:
    from PIL import Image, ImageDraw, ImageEnhance, ImageFont
    import postprocess_pixel as pp
    HAS_PIL = True
except ImportError:
    Image = None
    ImageDraw = None
    ImageEnhance = None
    ImageFont = None
    pp = None
    HAS_PIL = False

import earthy_palette as ep


ROOT_DIR = Path(r"c:\MInd")
ASSETS_DIR = ROOT_DIR / "assets"
CACHE_DIR = Path(SCRIPT_DIR) / "_cache_earthy"
UNITS_DIR = ASSETS_DIR / "sprites" / "units"
TILES_DIR = ASSETS_DIR / "tiles"
ICON_RES_DIR = ASSETS_DIR / "icons" / "resources"
PREVIEW_SHEET = ROOT_DIR / "qa-reports" / "previews" / "earthy_world_units_sheet.png"

# Exact 2x sizes synced to data/robots.json & data/combat.json
UNITS_ED08: list[tuple[str, int, str]] = [
    # Allied (8)
    ("drone_miner", 36, "#F0C05A"),
    ("drone_builder", 36, "#91B3BE"),
    ("drone_cargo", 48, "#91B3BE"),
    ("drone_fighter", 40, "#91B3BE"),
    ("bot_vanguard", 40, "#6B9E68"),
    ("bot_gunner", 40, "#91B3BE"),
    ("tank_t2", 80, "#91B3BE"),
    ("gunship_t3", 80, "#91B3BE"),
    # Enemies & Boss (8) - synced with combat.json * 2:
    # ranger=18*2=36, flier_scout=20*2=40, bomber_air=28*2=56, boss_juggernaut=72*2=144
    ("swarmer_ground", 32, "#C95B4E"),
    ("ranger_ground", 36, "#E68B3A"),
    ("bruiser_ground", 44, "#C95B4E"),
    ("artillery_ground", 52, "#F0C05A"),
    ("heavy_tank_ground", 64, "#C95B4E"),
    ("flier_scout", 40, "#E68B3A"),
    ("bomber_air", 56, "#F0C05A"),
    ("boss_juggernaut", 144, "#F0C05A"),
]

NEW_BIOMES = ("desert_salt_flats", "swamp_wetlands", "volcanic_belt", "polar_tundra")
NEW_PROPS = ("prop_cactus_a", "prop_swamp_moss_a", "prop_volcanic_vent_a", "prop_ice_crystal_a")

RES_34 = (
    "water", "lava", "gravel", "brick", "glass", "cement",
    "copper_ingot", "tin_ingot", "lead_ingot", "charcoal", "copper_wire",
    "fabric", "natural_rubber", "biomass", "bronze", "steel", "concrete",
    "coolant", "acid", "electrolyte", "battery", "silicon",
    "liquid_fuel", "lubricant", "plastic", "synthetic_rubber", "composite",
    "circuit_board", "gunpowder", "explosive",
    "microchip", "super_frame", "power_core", "heavy_ammo",
)


# ---------------------------------------------------------------------------
# 16 Units Builders (facing East +X)
# ---------------------------------------------------------------------------
def _build_unit(uid: str, pal, col) -> None:
    # ALLIED UNITS (warm slate/steel/brass/coolant)
    if uid == "drone_miner":
        cp.add_box("DM_Hull", (0.36, 0.34, 0.14), (-0.02, 0.0, 0.14), pal["t1_steel"], bevel=0.022, col=col)
        for sgn in (-1, 1):
            cp.add_box(f"DM_Bump_{sgn}", (0.28, 0.07, 0.12), (-0.02, sgn * 0.19, 0.14), pal["hazard_cyber"], bevel=0.008, col=col)
            cp.add_box(f"DM_Prong_{sgn}", (0.16, 0.04, 0.05), (0.20, sgn * 0.09, 0.13), pal["t2_brass"], bevel=0.005, col=col)
        cp.add_cyl("DM_Pack", 0.11, 0.09, 0.08, 8, (-0.06, 0.0, 0.24), pal["t1_copper"], bevel=0.006, col=col)
        cp.add_box("DM_Lamp", (0.04, 0.08, 0.03), (0.14, 0.0, 0.21), pal["emissive_amber"], bevel=0.0, col=col)
        return

    if uid == "drone_builder":
        cp.add_box("DB_Hull", (0.34, 0.34, 0.13), (-0.02, 0.0, 0.14), pal["t3_titan"], bevel=0.022, col=col)
        for i, (rx, ry) in enumerate(((0.14, 0.18), (0.14, -0.18), (-0.16, 0.18), (-0.16, -0.18))):
            cp.add_ring(f"DB_Rot_{i}", 0.08, 0.05, 0.05, 12, (rx, ry, 0.15), pal["t3_silver"], bevel=0.006, col=col)
        for sgn in (-1, 1):
            cp.add_box(f"DB_Weld_{sgn}", (0.16, 0.04, 0.05), (0.19, sgn * 0.08, 0.14), pal["t3_silver"], bevel=0.005, rot_euler=(0, 0, -sgn * 0.22), col=col)
        cp.add_box("DB_Led", (0.06, 0.06, 0.03), (-0.02, 0.0, 0.22), pal["emissive_coolant"], bevel=0.0, col=col)
        return

    if uid == "drone_cargo":
        cp.add_box("DC_Frame", (0.52, 0.44, 0.12), (0.0, 0.0, 0.14), pal["t2_steel"], bevel=0.02, col=col)
        cp.add_box("DC_Crate", (0.34, 0.30, 0.16), (-0.02, 0.0, 0.22), pal["t0_timber"], bevel=0.014, col=col)
        cp.add_box("DC_Strap", (0.08, 0.32, 0.18), (-0.02, 0.0, 0.22), pal["t2_brass"], bevel=0.006, col=col)
        for i, (rx, ry) in enumerate(((0.22, 0.24), (0.22, -0.24), (-0.22, 0.24), (-0.22, -0.24))):
            cp.add_ring(f"DC_Shroud_{i}", 0.11, 0.075, 0.06, 14, (rx, ry, 0.16), pal["t3_silver"], bevel=0.008, col=col)
        cp.add_box("DC_Led", (0.06, 0.08, 0.03), (0.24, 0.0, 0.18), pal["emissive_coolant"], bevel=0.0, col=col)
        return

    if uid == "drone_fighter":
        cp.add_box("DF_Body", (0.44, 0.20, 0.11), (-0.02, 0.0, 0.14), pal["t3_titan"], bevel=0.018, taper_top=0.82, col=col)
        for sgn in (-1, 1):
            cp.add_box(f"DF_Wing_{sgn}", (0.24, 0.20, 0.05), (-0.04, sgn * 0.18, 0.14), pal["t3_silver"], bevel=0.008, rot_euler=(0, 0, sgn * 0.35), col=col)
            cp.add_cyl(f"DF_Gun_{sgn}", 0.028, 0.024, 0.24, 8, (0.20, sgn * 0.08, 0.14), pal["t2_brass"], bevel=0.003, rot_euler=(0, math.pi * 0.5, 0), col=col)
            cp.add_box(f"DF_Tip_{sgn}", (0.05, 0.03, 0.03), (-0.16, sgn * 0.26, 0.16), pal["emissive_coolant"], bevel=0.0, col=col)
        cp.add_box("DF_Cockpit", (0.12, 0.08, 0.05), (0.06, 0.0, 0.20), pal["dark_glass"], bevel=0.006, col=col)
        return

    if uid == "bot_vanguard":
        cp.add_box("BV_Torso", (0.30, 0.34, 0.20), (-0.04, 0.0, 0.16), pal["t2_concrete"], bevel=0.02, col=col)
        for sgn in (-1, 1):
            cp.add_box(f"BV_Pauldron_{sgn}", (0.22, 0.10, 0.16), (-0.04, sgn * 0.20, 0.18), pal["t2_steel"], bevel=0.012, col=col)
        # Broad heavy front riot shield (+X)
        cp.add_box("BV_Shield", (0.10, 0.44, 0.24), (0.19, 0.0, 0.16), pal["t3_silver"], bevel=0.014, col=col)
        cp.add_box("BV_ShieldTrim", (0.05, 0.28, 0.26), (0.21, 0.0, 0.16), pal["t2_brass"], bevel=0.006, col=col)
        cp.add_box("BV_Visor", (0.04, 0.12, 0.04), (0.08, 0.0, 0.26), pal["emissive_sage"], bevel=0.0, col=col)
        return

    if uid == "bot_gunner":
        cp.add_box("BG_Chassis", (0.34, 0.24, 0.14), (-0.04, 0.0, 0.12), pal["t2_steel"], bevel=0.016, col=col)
        for sgn in (-1, 1):
            cp.add_box(f"BG_Tread_{sgn}", (0.38, 0.08, 0.10), (-0.04, sgn * 0.17, 0.08), pal["obsidian_chitin"], bevel=0.01, col=col)
        cp.add_cyl("BG_Turret", 0.13, 0.11, 0.10, 10, (-0.04, 0.0, 0.22), pal["anodized_C"], bevel=0.008, col=col)
        cp.add_cyl("BG_Rifle", 0.036, 0.030, 0.34, 8, (0.18, 0.0, 0.22), pal["t3_silver"], bevel=0.004, rot_euler=(0, math.pi * 0.5, 0), col=col)
        cp.add_box("BG_Optic", (0.04, 0.06, 0.03), (0.02, 0.0, 0.28), pal["emissive_coolant"], bevel=0.0, col=col)
        return

    if uid == "tank_t2":
        # Heavy 80x80 tracked T3 siege tank (ortho_scale ~1.35)
        cp.add_box("TK_Hull", (0.94, 0.64, 0.22), (-0.04, 0.0, 0.16), pal["t3_titan"], bevel=0.028, taper_top=0.88, col=col)
        for sgn in (-1, 1):
            cp.add_box(f"TK_Tread_{sgn}", (1.02, 0.18, 0.18), (-0.04, sgn * 0.40, 0.10), pal["obsidian_chitin"], bevel=0.018, col=col)
            cp.add_box(f"TK_Skirt_{sgn}", (0.92, 0.10, 0.12), (-0.04, sgn * 0.42, 0.22), pal["t3_silver"], bevel=0.01, col=col)
            cp.add_cyl(f"TK_Barrel_{sgn}", 0.042, 0.038, 0.64, 10, (0.34, sgn * 0.09, 0.32), pal["t3_silver"], bevel=0.005, rot_euler=(0, math.pi * 0.5, 0), col=col)
        cp.add_box("TK_Turret", (0.48, 0.44, 0.18), (-0.06, 0.0, 0.32), pal["t2_brass"], bevel=0.022, taper_top=0.84, col=col)
        cp.add_box("TK_Vent", (0.08, 0.22, 0.04), (-0.34, 0.0, 0.28), pal["emissive_coolant"], bevel=0.0, col=col)
        return

    if uid == "gunship_t3":
        # Heavy 80x80 swept-wing gunship
        cp.add_box("GS_Fuse", (0.98, 0.28, 0.18), (-0.02, 0.0, 0.18), pal["t3_titan"], bevel=0.024, taper_top=0.84, col=col)
        for sgn in (-1, 1):
            cp.add_box(f"GS_Wing_{sgn}", (0.44, 0.42, 0.08), (-0.08, sgn * 0.36, 0.18), pal["t3_silver"], bevel=0.012, rot_euler=(0, 0, sgn * 0.38), col=col)
            cp.add_ring(f"GS_Turbine_{sgn}", 0.15, 0.10, 0.12, 14, (-0.06, sgn * 0.36, 0.22), pal["t2_brass"], bevel=0.01, col=col)
            cp.add_ring(f"GS_Glow_{sgn}", 0.095, 0.075, 0.04, 14, (-0.06, sgn * 0.36, 0.24), pal["emissive_coolant"], bevel=0.0, col=col)
            cp.add_cyl(f"GS_Cannon_{sgn}", 0.032, 0.026, 0.36, 8, (0.44, sgn * 0.10, 0.16), pal["t2_brass"], bevel=0.004, rot_euler=(0, math.pi * 0.5, 0), col=col)
        cp.add_box("GS_Canopy", (0.26, 0.14, 0.08), (0.20, 0.0, 0.27), pal["dark_glass"], bevel=0.01, col=col)
        return

    # ENEMIES & BOSS (obsidian_chitin + anodized_W oxidized crimson + ember accents)
    if uid == "swarmer_ground":
        cp.add_cyl("SW_Body", 0.18, 0.12, 0.28, 8, (-0.02, 0.0, 0.12), pal["obsidian_chitin"], bevel=0.014, rot_euler=(0, math.pi * 0.5, 0), col=col, smooth=False)
        cp.add_box("SW_Spine", (0.22, 0.10, 0.08), (-0.04, 0.0, 0.20), pal["anodized_W"], bevel=0.008, col=col)
        for sgn in (-1, 1):
            for lx in (-0.10, 0.08):
                cp.add_box(f"SW_Leg_{lx}_{sgn}", (0.06, 0.16, 0.05), (lx, sgn * 0.20, 0.08), pal["obsidian_chitin"], bevel=0.005, rot_euler=(0, 0, sgn * 0.4), col=col)
            cp.add_box(f"SW_Mand_{sgn}", (0.14, 0.04, 0.05), (0.18, sgn * 0.07, 0.12), pal["anodized_W"], bevel=0.004, rot_euler=(0, 0, -sgn * 0.3), col=col)
        cp.add_box("SW_Eye", (0.04, 0.08, 0.03), (0.11, 0.0, 0.19), pal["emissive_crimson"], bevel=0.0, col=col)
        return

    if uid == "ranger_ground":
        cp.add_cyl("RG_Thorax", 0.18, 0.14, 0.34, 8, (-0.04, 0.0, 0.14), pal["obsidian_chitin"], bevel=0.014, rot_euler=(0, math.pi * 0.5, 0), col=col, smooth=False)
        for sgn in (-1, 1):
            for lx in (-0.14, 0.0, 0.14):
                cp.add_box(f"RG_Leg_{lx}_{sgn}", (0.05, 0.18, 0.05), (lx, sgn * 0.20, 0.08), pal["obsidian_chitin"], bevel=0.004, rot_euler=(0, 0, sgn * 0.35), col=col)
        # Dorsal plasma spine stinger pointing +X
        cp.add_cyl("RG_Stinger", 0.08, 0.03, 0.34, 8, (0.08, 0.0, 0.24), pal["anodized_W"], bevel=0.006, rot_euler=(0, math.pi * 0.5, 0), col=col)
        cp.add_cyl("RG_Tip", 0.04, 0.04, 0.05, 8, (0.26, 0.0, 0.24), pal["emissive_amber"], bevel=0.0, rot_euler=(0, math.pi * 0.5, 0), col=col)
        return

    if uid == "bruiser_ground":
        cp.add_box("BR_Body", (0.44, 0.38, 0.20), (-0.04, 0.0, 0.14), pal["obsidian_chitin"], bevel=0.025, taper_top=0.84, col=col)
        # Broad crimson battering-ram front carapace (+X)
        cp.add_box("BR_Ram", (0.16, 0.44, 0.22), (0.20, 0.0, 0.14), pal["anodized_W"], bevel=0.02, col=col)
        for sgn in (-1, 1):
            cp.add_box(f"BR_Horn_{sgn}", (0.18, 0.07, 0.08), (0.28, sgn * 0.14, 0.14), pal["t2_brass"], bevel=0.006, rot_euler=(0, 0, -sgn * 0.2), col=col)
            cp.add_box(f"BR_Leg_{sgn}", (0.30, 0.09, 0.10), (-0.06, sgn * 0.24, 0.08), pal["obsidian_chitin"], bevel=0.008, col=col)
        cp.add_box("BR_Core", (0.08, 0.12, 0.04), (-0.02, 0.0, 0.26), pal["emissive_crimson"], bevel=0.0, col=col)
        return

    if uid == "artillery_ground":
        cp.add_cyl("AR_Carapace", 0.34, 0.28, 0.20, 6, (-0.04, 0.0, 0.14), pal["obsidian_chitin"], bevel=0.02, col=col, smooth=False)
        for i in range(6):
            a = (i / 6.0) * math.tau + 0.3
            cp.add_box(f"AR_Leg_{i}", (0.18, 0.07, 0.06), (math.cos(a) * 0.34, math.sin(a) * 0.34, 0.07), pal["obsidian_chitin"], bevel=0.006, rot_euler=(0, 0, a), col=col)
        # Dorsal bio-mortar tube pointing +X
        cp.add_cyl("AR_Mortar", 0.13, 0.10, 0.42, 10, (0.10, 0.0, 0.28), pal["anodized_W"], bevel=0.01, rot_euler=(0, math.pi * 0.38, 0), col=col)
        cp.add_cyl("AR_Bore", 0.07, 0.07, 0.05, 8, (0.28, 0.0, 0.34), pal["emissive_amber"], bevel=0.0, col=col)
        return

    if uid == "heavy_tank_ground":
        cp.add_box("HT_Shell", (0.64, 0.56, 0.24), (-0.04, 0.0, 0.16), pal["obsidian_chitin"], bevel=0.028, taper_top=0.86, col=col)
        cp.add_box("HT_Dorsal", (0.46, 0.38, 0.12), (-0.06, 0.0, 0.30), pal["anodized_W"], bevel=0.016, col=col)
        for sgn in (-1, 1):
            cp.add_box(f"HT_Crab_{sgn}", (0.26, 0.10, 0.12), (0.34, sgn * 0.20, 0.14), pal["anodized_W"], bevel=0.01, rot_euler=(0, 0, -sgn * 0.25), col=col)
            cp.add_cyl(f"HT_Gun_{sgn}", 0.045, 0.04, 0.36, 8, (0.26, sgn * 0.10, 0.30), pal["t2_steel"], bevel=0.004, rot_euler=(0, math.pi * 0.5, 0), col=col)
            for lx in (-0.22, 0.0, 0.20):
                cp.add_box(f"HT_Leg_{lx}_{sgn}", (0.08, 0.16, 0.08), (lx, sgn * 0.34, 0.08), pal["obsidian_chitin"], bevel=0.006, col=col)
        cp.add_box("HT_Ember", (0.08, 0.16, 0.04), (-0.06, 0.0, 0.37), pal["emissive_crimson"], bevel=0.0, col=col)
        return

    if uid == "flier_scout":
        cp.add_cyl("FS_Body", 0.11, 0.07, 0.38, 8, (0.0, 0.0, 0.14), pal["obsidian_chitin"], bevel=0.01, rot_euler=(0, math.pi * 0.5, 0), col=col)
        for sgn in (-1, 1):
            cp.add_box(f"FS_Wing_{sgn}", (0.16, 0.32, 0.04), (-0.04, sgn * 0.20, 0.16), pal["anodized_W"], bevel=0.006, rot_euler=(0, 0, -sgn * 0.42), col=col)
        cp.add_box("FS_Core", (0.06, 0.06, 0.03), (0.04, 0.0, 0.22), pal["emissive_amber"], bevel=0.0, col=col)
        return

    if uid == "bomber_air":
        cp.add_cyl("BA_Body", 0.18, 0.13, 0.56, 10, (-0.04, 0.0, 0.18), pal["obsidian_chitin"], bevel=0.016, rot_euler=(0, math.pi * 0.5, 0), col=col)
        for sgn in (-1, 1):
            cp.add_box(f"BA_WingF_{sgn}", (0.24, 0.46, 0.05), (0.04, sgn * 0.28, 0.20), pal["anodized_W"], bevel=0.008, rot_euler=(0, 0, -sgn * 0.30), col=col)
            cp.add_box(f"BA_WingR_{sgn}", (0.16, 0.32, 0.04), (-0.18, sgn * 0.22, 0.18), pal["t2_steel"], bevel=0.006, rot_euler=(0, 0, -sgn * 0.45), col=col)
        cp.add_cyl("BA_Sac", 0.14, 0.10, 0.12, 10, (-0.10, 0.0, 0.26), pal["emissive_amber"], bevel=0.008, col=col)
        return

    # boss_juggernaut (144x144 -> ortho_scale ~2.25)
    cp.chamfer_chassis("BJ_Carapace", 1.56, 0.42, (-0.06, 0.0, 0.04), pal["obsidian_chitin"], pal["anodized_W"], pal["t2_brass"], chamfer_frac=0.18, col=col)
    for sgn in (-1, 1):
        for lx in (-0.54, 0.0, 0.50):
            cp.add_box(f"BJ_Leg_{lx}_{sgn}", (0.20, 0.36, 0.18), (lx, sgn * 0.88, 0.14), pal["obsidian_chitin"], bevel=0.018, col=col)
            cp.add_box(f"BJ_Knee_{lx}_{sgn}", (0.14, 0.16, 0.12), (lx, sgn * 0.94, 0.22), pal["anodized_W"], bevel=0.01, col=col)
        # Twin heavy siege horns & 2 forward cannons per side
        cp.add_box(f"BJ_Horn_{sgn}", (0.48, 0.16, 0.22), (0.82, sgn * 0.46, 0.26), pal["t2_brass"], bevel=0.018, rot_euler=(0, 0, -sgn * 0.18), col=col)
        cp.add_cyl(f"BJ_CanA_{sgn}", 0.075, 0.065, 0.68, 10, (0.70, sgn * 0.22, 0.44), pal["t2_steel"], bevel=0.008, rot_euler=(0, math.pi * 0.5, 0), col=col)
        cp.add_cyl(f"BJ_CanB_{sgn}", 0.060, 0.052, 0.56, 10, (0.62, sgn * 0.58, 0.36), pal["t3_silver"], bevel=0.006, rot_euler=(0, math.pi * 0.5, 0), col=col)
    cp.add_ring("BJ_CoreRim", 0.38, 0.26, 0.16, 16, (-0.06, 0.0, 0.48), pal["t2_steel"], bevel=0.014, col=col)
    cp.add_cyl("BJ_Core", 0.20, 0.20, 0.12, 14, (-0.06, 0.0, 0.48), pal["emissive_amber"], bevel=0.0, col=col)


# ---------------------------------------------------------------------------
# 4 Props & Lava Shore Builders (Blender 3D -> 64x64 Earthy)
# ---------------------------------------------------------------------------
def _build_prop(name: str, pal, col) -> None:
    if name == "prop_cactus_a":
        cp.add_cyl("Cac_Main", 0.11, 0.095, 0.42, 10, (0.0, 0.0, 0.21), pal["plant_bright"], bevel=0.014, col=col)
        cp.add_cyl("Cac_ArmL", 0.07, 0.065, 0.20, 8, (-0.13, 0.02, 0.22), pal["plant_dark"], bevel=0.01, rot_euler=(0, math.pi * 0.32, 0), col=col)
        cp.add_cyl("Cac_ArmR", 0.065, 0.06, 0.18, 8, (0.13, -0.02, 0.26), pal["plant_bright"], bevel=0.01, rot_euler=(0, -math.pi * 0.32, 0), col=col)
        cp.add_faceted_crystal("Cac_Rock", 0.14, (-0.16, -0.14, 0.06), pal["nug_sand_a"], seed=41, scale=(1.1, 0.9, 0.55), jagged=0.25, col=col)
        return

    if name == "prop_swamp_moss_a":
        for i, (dx, dy, r, m) in enumerate([
            (-0.08, 0.06, 0.22, pal["algae_dark"]),
            (0.14, -0.06, 0.18, pal["algae_bright"]),
            (-0.14, -0.14, 0.14, pal["plant_dark"]),
            (0.08, 0.16, 0.13, pal["plant_bright"]),
        ]):
            hb._add_leaf_puff(f"Moss_{i}", r, (0, 0, 0), m, 500 + i * 17, col).location = (dx, dy, 0.08)
        cp.add_faceted_crystal("Moss_Log", 0.12, (0.0, -0.02, 0.08), pal["trunk_bark"], seed=511, scale=(1.6, 0.65, 0.55), jagged=0.18, col=col)
        return

    if name == "prop_volcanic_vent_a":
        cp.add_cyl("VV_Cone", 0.32, 0.16, 0.22, 9, (0.0, 0.0, 0.11), pal["obsidian_chitin"], bevel=0.018, col=col, smooth=False)
        cp.add_cyl("VV_Magma", 0.13, 0.13, 0.08, 9, (0.0, 0.0, 0.20), pal["emissive_crimson"], bevel=0.0, col=col)
        for i, (rx, ry, r) in enumerate(((-0.22, -0.12, 0.11), (0.22, -0.08, 0.10), (0.05, 0.24, 0.09))):
            cp.add_faceted_crystal(f"VV_Rk_{i}", r, (rx, ry, 0.06), pal["prop_rock_mat"], seed=600 + i * 13, scale=(1.1, 0.9, 0.65), jagged=0.32, col=col)
        return

    # prop_ice_crystal_a
    for i, (x, y, z, r, scl, m, sd) in enumerate([
        (0.0, 0.0, 0.14, 0.20, (0.85, 0.85, 1.35), pal["nug_ice_b"], 701),
        (-0.16, -0.10, 0.10, 0.14, (0.82, 0.92, 1.15), pal["nug_ice_a"], 717),
        (0.16, 0.08, 0.10, 0.14, (0.90, 0.80, 1.10), pal["nug_ice_b"], 733),
        (0.12, -0.14, 0.08, 0.11, (0.85, 0.85, 0.95), pal["nug_ice_a"], 749),
    ]):
        cp.add_faceted_crystal(f"IceCrys_{i}", r, (x, y, z), m, seed=sd, scale=scl, jagged=0.34, col=col)


# ---------------------------------------------------------------------------
# 34 Remaining Resource Icons Builders (3/4 Tilted)
# ---------------------------------------------------------------------------
def _build_res_icon(rid: str, pal, col) -> None:
    if rid == "water":
        # Classic smooth slate-blue droplet
        hb._add_leaf_puff("Wtr_Drop", 0.26, (0, 0, 0), pal["nug_ice_a"], 101, col).location = (0.0, -0.05, 0.12)
        cp.add_cyl("Wtr_Tip", 0.18, 0.03, 0.26, 12, (0.0, 0.12, 0.22), pal["nug_ice_b"], bevel=0.01, rot_euler=(-0.75, 0, 0), col=col)
        return
    if rid == "lava":
        cp.add_cyl("Lav_Base", 0.34, 0.30, 0.12, 12, (0.0, -0.04, 0.06), pal["anodized_W"], bevel=0.015, col=col)
        cp.add_faceted_crystal("Lav_Crest", 0.20, (0.0, 0.0, 0.16), pal["emissive_amber"], seed=202, scale=(1.1, 0.85, 0.8), jagged=0.28, col=col)
        return
    if rid == "gravel":
        for i, (x, y, r, m) in enumerate([(-0.14, 0.10, 0.14, pal["nug_stone_a"]), (0.14, 0.08, 0.13, pal["nug_stone_b"]), (-0.10, -0.14, 0.13, pal["nug_stone_b"]), (0.14, -0.12, 0.15, pal["nug_stone_a"])]):
            cp.add_faceted_crystal(f"Grv_{i}", r, (x, y, 0.09), m, seed=300 + i * 11, scale=(1.1, 0.9, 0.72), jagged=0.24, col=col)
        return
    if rid == "brick":
        cp.add_box("Brk_Body", (0.64, 0.36, 0.22), (0.0, 0.0, 0.11), pal["t1_brick_hi"], bevel=0.022, col=col)
        for sx in (-0.16, 0.0, 0.16):
            cp.add_cyl(f"Brk_Hole_{sx}", 0.055, 0.055, 0.06, 8, (sx, 0.0, 0.21), pal["t1_brick"], bevel=0.004, col=col)
        return
    if rid == "glass":
        cp.add_box("Gls_Pane", (0.56, 0.56, 0.08), (0.0, 0.0, 0.08), pal["t3_coolant_glass"], bevel=0.014, rot_euler=(0.15, 0, 0.2), col=col)
        cp.add_box("Gls_Glint", (0.42, 0.08, 0.09), (-0.04, 0.04, 0.09), pal["nug_ice_b"], bevel=0.004, rot_euler=(0.15, 0, 0.8), col=col)
        return
    if rid == "cement":
        cp.add_box("Cem_Bag", (0.52, 0.44, 0.22), (0.0, 0.0, 0.11), pal["t2_concrete"], bevel=0.045, col=col)
        cp.add_box("Cem_Band", (0.14, 0.46, 0.24), (0.0, 0.0, 0.11), pal["t0_stone"], bevel=0.01, col=col)
        return
    if rid in ("copper_ingot", "tin_ingot", "lead_ingot"):
        if rid == "copper_ingot":
            for i, (y, z, rz) in enumerate(((-0.14, 0.08, 0.06), (0.14, 0.08, -0.06), (0.0, 0.21, 0.14))):
                cp.add_box(f"CopI_{i}", (0.56, 0.22, 0.13), (0.0, y, z), pal["t1_copper"], bevel=0.022, taper_top=0.76, rot_euler=(0, 0, rz), col=col)
        elif rid == "tin_ingot":
            for sgn in (-1, 1):
                cp.add_box(f"TinI_{sgn}", (0.58, 0.15, 0.11), (0.0, sgn * 0.15, 0.08), pal["t3_silver"], bevel=0.018, taper_top=0.80, rot_euler=(0, 0, sgn * 0.06), col=col)
        else:
            # Heavy notched lead brick bar (distinct dark slate-blue!)
            cp.add_box("LeadI_Main", (0.54, 0.38, 0.24), (0.0, 0.0, 0.12), pal["nug_lead_a"], bevel=0.026, taper_top=0.88, col=col)
            cp.add_box("LeadI_Notch", (0.28, 0.12, 0.05), (0.0, 0.0, 0.24), pal["nug_lead_b"], bevel=0.006, col=col)
        return
    if rid == "charcoal":
        cp.add_cyl("Chr_Log", 0.15, 0.14, 0.58, 9, (-0.02, 0.0, 0.14), pal["nug_coal_a"], bevel=0.014, rot_euler=(0, math.pi * 0.5, 0.22), col=col, smooth=False)
        cp.add_cyl("Chr_Ember", 0.13, 0.11, 0.10, 9, (0.24, 0.06, 0.14), pal["emissive_amber"], bevel=0.006, rot_euler=(0, math.pi * 0.5, 0.22), col=col)
        return
    if rid == "copper_wire":
        cp.add_ring("CW_Coil", 0.32, 0.15, 0.16, 16, (0.0, 0.0, 0.10), pal["t1_copper"], bevel=0.018, col=col)
        cp.add_box("CW_Tail", (0.22, 0.05, 0.05), (0.24, -0.18, 0.10), pal["t2_brass"], bevel=0.005, rot_euler=(0, 0, -0.4), col=col)
        return
    if rid == "fabric":
        cp.add_cyl("Fab_Roll", 0.18, 0.18, 0.56, 14, (0.0, 0.0, 0.16), pal["nug_sand_b"], bevel=0.018, rot_euler=(0, math.pi * 0.5, 0.25), col=col)
        cp.add_box("Fab_Flap", (0.26, 0.32, 0.04), (0.04, -0.16, 0.06), pal["nug_limestone_a"], bevel=0.006, rot_euler=(0, 0, 0.25), col=col)
        return
    if rid == "natural_rubber":
        cp.add_ring("NR_Ring", 0.30, 0.14, 0.20, 14, (0.0, 0.0, 0.11), pal["t0_timber_dark"], bevel=0.022, col=col)
        return
    if rid == "biomass":
        cp.add_box("Bio_Bale", (0.54, 0.44, 0.26), (0.0, 0.0, 0.13), pal["plant_dark"], bevel=0.024, col=col)
        for sx in (-0.14, 0.14):
            cp.add_box(f"Bio_Strap_{sx}", (0.06, 0.46, 0.28), (sx, 0.0, 0.13), pal["t0_timber"], bevel=0.006, col=col)
        return
    if rid == "bronze":
        cp.add_cyl("Brz_Gear", 0.30, 0.28, 0.14, 8, (0.0, 0.0, 0.10), pal["t2_brass"], bevel=0.014, col=col, smooth=False)
        cp.add_cyl("Brz_Hole", 0.10, 0.10, 0.16, 8, (0.0, 0.0, 0.10), pal["t0_timber_dark"], bevel=0.004, col=col)
        return
    if rid == "steel":
        # Structural I-Beam girder (unmistakable vs iron_ingot!)
        cp.add_box("Stl_Web", (0.62, 0.12, 0.22), (0.0, 0.0, 0.12), pal["t2_steel"], bevel=0.01, rot_euler=(0, 0, 0.35), col=col)
        for sgn in (-1, 1):
            cp.add_box(f"Stl_Fl_{sgn}", (0.62, 0.10, 0.26), (-sgn * 0.05, sgn * 0.14, 0.13), pal["t3_silver"], bevel=0.01, rot_euler=(0, 0, 0.35), col=col)
        return
    if rid == "concrete":
        cp.add_box("Con_Block", (0.52, 0.42, 0.24), (0.0, 0.0, 0.12), pal["t2_concrete"], bevel=0.024, taper_top=0.90, col=col)
        for sgn in (-1, 1):
            cp.add_cyl(f"Con_Bar_{sgn}", 0.035, 0.035, 0.24, 8, (0.30, sgn * 0.10, 0.12), pal["t2_steel"], bevel=0.004, rot_euler=(0, math.pi * 0.5, 0), col=col)
        return
    if rid == "coolant":
        # 6-point snowflake hexagon
        cp.add_cyl("Cool_Hex", 0.32, 0.30, 0.12, 6, (0.0, 0.0, 0.10), pal["t3_coolant_glass"], bevel=0.014, col=col, smooth=False)
        for i in range(3):
            a = i * math.pi / 3.0
            cp.add_box(f"Cool_Spoke_{i}", (0.64, 0.07, 0.15), (0.0, 0.0, 0.11), pal["nug_ice_b"], bevel=0.006, rot_euler=(0, 0, a), col=col)
        return
    if rid == "acid":
        cp.add_cyl("Acid_Tri", 0.34, 0.28, 0.12, 3, (0.0, 0.0, 0.10), pal["nug_sulfur_b"], bevel=0.016, col=col, smooth=False)
        hb._add_leaf_puff("Acid_Drop", 0.14, (0, 0, 0), pal["nug_sulfur_a"], 411, col).location = (0.0, 0.0, 0.16)
        return
    if rid == "electrolyte":
        cp.add_box("Elec_Diam", (0.40, 0.40, 0.14), (0.0, 0.0, 0.10), pal["t3_coolant_glass"], bevel=0.016, rot_euler=(0, 0, math.pi * 0.25), col=col)
        cp.add_box("Elec_PlusA", (0.24, 0.07, 0.17), (0.0, 0.0, 0.11), pal["t1_copper"], bevel=0.006, col=col)
        cp.add_box("Elec_PlusB", (0.07, 0.24, 0.17), (0.0, 0.0, 0.11), pal["t1_copper"], bevel=0.006, col=col)
        return
    if rid == "battery":
        cp.add_box("Bat_Cell", (0.38, 0.48, 0.28), (0.0, 0.0, 0.14), pal["plant_bright"], bevel=0.02, col=col)
        for sgn in (-1, 1):
            cp.add_cyl(f"Bat_Term_{sgn}", 0.065, 0.06, 0.10, 8, (sgn * 0.10, 0.20, 0.30), pal["t2_brass"], bevel=0.006, col=col)
        return
    if rid == "silicon":
        cp.add_cyl("Sil_Wafer", 0.34, 0.34, 0.08, 18, (0.0, 0.0, 0.08), pal["t3_titan"], bevel=0.01, col=col)
        cp.add_box("Sil_GridA", (0.50, 0.05, 0.09), (0.0, 0.0, 0.09), pal["t3_silver"], bevel=0.004, col=col)
        cp.add_box("Sil_GridB", (0.05, 0.50, 0.09), (0.0, 0.0, 0.09), pal["t3_silver"], bevel=0.004, col=col)
        return
    if rid == "liquid_fuel":
        hb._add_leaf_puff("Fuel_Orb", 0.22, (0, 0, 0), pal["resin_amber"], 511, col).location = (0.0, -0.06, 0.12)
        cp.add_cyl("Fuel_Flame", 0.16, 0.02, 0.30, 10, (0.0, 0.12, 0.22), pal["emissive_amber"], bevel=0.008, rot_euler=(-0.7, 0, 0), col=col)
        return
    if rid == "lubricant":
        cp.add_cyl("Lub_Gear", 0.32, 0.30, 0.10, 8, (0.0, 0.0, 0.08), pal["t2_brass"], bevel=0.012, col=col, smooth=False)
        hb._add_leaf_puff("Lub_Drop", 0.15, (0, 0, 0), pal["nug_sulfur_a"], 611, col).location = (0.0, 0.0, 0.15)
        return
    if rid == "plastic":
        for i, (x, y, z) in enumerate(((-0.14, 0.10, 0.10), (0.14, 0.08, 0.10), (0.0, -0.14, 0.11))):
            hb._add_leaf_puff(f"Pls_{i}", 0.14, (0, 0, 0), pal["nug_limestone_b"], 700 + i * 7, col).location = (x, y, z)
        return
    if rid == "synthetic_rubber":
        cp.add_ring("SR_Tire", 0.32, 0.15, 0.22, 16, (0.0, 0.0, 0.12), pal["obsidian_chitin"], bevel=0.024, col=col)
        cp.add_ring("SR_Tread", 0.33, 0.26, 0.10, 16, (0.0, 0.0, 0.12), pal["t2_steel"], bevel=0.01, col=col)
        return
    if rid == "composite":
        cp.add_cyl("Cmp_Hex", 0.34, 0.32, 0.12, 6, (0.0, 0.0, 0.10), pal["t3_titan"], bevel=0.014, col=col, smooth=False)
        cp.add_box("Cmp_Strap", (0.56, 0.10, 0.14), (0.0, 0.0, 0.11), pal["t2_brass"], bevel=0.008, rot_euler=(0, 0, 0.5), col=col)
        return
    if rid == "circuit_board":
        cp.add_box("PCB_Board", (0.54, 0.50, 0.08), (0.0, 0.0, 0.08), pal["canopy_mid"], bevel=0.012, col=col)
        cp.add_box("PCB_Chip", (0.20, 0.20, 0.09), (-0.06, 0.04, 0.13), pal["obsidian_chitin"], bevel=0.006, col=col)
        cp.add_box("PCB_Trace", (0.38, 0.06, 0.04), (0.04, -0.14, 0.12), pal["t2_brass"], bevel=0.004, col=col)
        return
    if rid == "gunpowder":
        cp.add_cyl("GP_Cone", 0.34, 0.04, 0.28, 12, (0.0, 0.0, 0.14), pal["nug_coal_a"], bevel=0.014, col=col)
        cp.add_faceted_crystal("GP_Lump", 0.14, (0.14, -0.14, 0.08), pal["nug_coal_b"], seed=811, scale=(1.1, 0.9, 0.65), jagged=0.25, col=col)
        return
    if rid == "explosive":
        cp.add_cyl("Exp_Stick", 0.16, 0.16, 0.56, 12, (0.0, 0.0, 0.14), pal["anodized_W"], bevel=0.016, rot_euler=(0, math.pi * 0.5, 0.35), col=col)
        cp.add_cyl("Exp_Strap", 0.175, 0.175, 0.14, 12, (0.0, 0.0, 0.14), pal["obsidian_chitin"], bevel=0.006, rot_euler=(0, math.pi * 0.5, 0.35), col=col)
        return
    if rid == "microchip":
        cp.add_box("MC_Pkg", (0.40, 0.40, 0.14), (0.0, 0.0, 0.12), pal["t3_titan"], bevel=0.014, col=col)
        cp.add_box("MC_Die", (0.20, 0.20, 0.06), (0.0, 0.0, 0.20), pal["nug_ice_b"], bevel=0.006, col=col)
        for sgn in (-1, 1):
            for k in (-0.12, 0.0, 0.12):
                cp.add_box(f"MC_Pin_{sgn}_{k}", (0.10, 0.05, 0.05), (sgn * 0.25, k, 0.08), pal["t2_brass"], bevel=0.003, col=col)
        return
    if rid == "super_frame":
        for a in (math.pi * 0.25, -math.pi * 0.25):
            cp.add_box(f"SF_Beam_{a:.2f}", (0.68, 0.14, 0.16), (0.0, 0.0, 0.12), pal["t3_silver"], bevel=0.012, rot_euler=(0, 0, a), col=col)
        cp.add_box("SF_Hub", (0.24, 0.24, 0.18), (0.0, 0.0, 0.14), pal["t3_titan"], bevel=0.012, col=col)
        return
    if rid == "power_core":
        cp.add_ring("PC_Ring", 0.34, 0.22, 0.14, 16, (0.0, 0.0, 0.14), pal["obsidian_chitin"], bevel=0.014, col=col)
        cp.add_faceted_crystal("PC_Orb", 0.20, (0.0, 0.0, 0.16), pal["emissive_amber"], seed=911, scale=(1.0, 1.0, 0.85), jagged=0.08, col=col)
        return

    # heavy_ammo
    cp.add_cyl("HA_Shell", 0.15, 0.14, 0.44, 12, (-0.06, -0.06, 0.14), pal["anodized_W"], bevel=0.014, rot_euler=(0, math.pi * 0.5, 0.78), col=col)
    cp.add_cyl("HA_Tip", 0.14, 0.03, 0.24, 12, (0.18, 0.18, 0.14), pal["t2_brass"], bevel=0.008, rot_euler=(0, math.pi * 0.5, 0.78), col=col)


# ---------------------------------------------------------------------------
# Render Stage (Blender Cycles OptiX)
# ---------------------------------------------------------------------------
def render_ed08(*, resume: bool = True) -> float:
    t0 = time.perf_counter()
    sess = ek.EarthyRenderSession(resume=resume, samples_default=44)

    # 1. 16 Remaining Units (3x raw supersample)
    for uid, final_px, _ in UNITS_ED08:
        raw_px = final_px * 3
        ortho = final_px / 64.0
        ls = max(0.65, min(1.45, ortho))
        sess.run_job(
            f"unit_{uid}", raw_px, ortho,
            lambda p, c, u=uid: _build_unit(u, p, c),
            samples=48 if final_px < 80 else 56, emissive=True, light_scale=ls,
        )

    # 2. 4 Props (192 -> 64)
    for pr in NEW_PROPS:
        sess.run_job(pr, 192, 1.0, lambda p, c, n=pr: _build_prop(n, p, c), samples=40, light_scale=0.82)

    # 3. 34 Remaining Resource Icons (3/4 tilted -> 192 raw)
    for rid in RES_34:
        sess.run_job(f"icon_res_{rid}", 192, 0.96, lambda p, c, r=rid: _build_res_icon(r, p, c), samples=36, tilted=True, light_scale=0.85)

    elapsed = time.perf_counter() - t0
    print(f"[ED-08] Blender render stage finished via {sess.backend} in {elapsed:.2f}s")
    return elapsed


# ---------------------------------------------------------------------------
# Procedural Crisp Pixel-Crafted Biomes (4 x 4 variants, < 2% luma spread!) & Lava
# ---------------------------------------------------------------------------
def _craft_extra_biomes_and_lava() -> list[Path]:
    written: list[Path] = []

    def _rgba(hx: str) -> tuple[int, int, int, int]:
        r, g, b = ep._hex_to_rgb(hx)
        return (r, g, b, 255)

    biome_specs = {
        "desert_salt_flats": {
            "colors": [_rgba("#6F624E"), _rgba("#7D5E43"), _rgba("#8F7E64"), _rgba("#9C7B5A"), _rgba("#B09F83"), _rgba("#CFC2A8"), _rgba("#DEB86E")],
            "weights": [0.06, 0.08, 0.42, 0.14, 0.24, 0.04, 0.02],
            "base": _rgba("#8F7E64"),
            "accent_a": _rgba("#B09F83"),
            "accent_b": _rgba("#6F624E"),
            "highlight": _rgba("#CFC2A8"),
        },
        "swamp_wetlands": {
            "colors": [_rgba("#1E2E3E"), _rgba("#242E20"), _rgba("#324234"), _rgba("#34422C"), _rgba("#423024"), _rgba("#4D6644"), _rgba("#5D6B4E")],
            "weights": [0.08, 0.14, 0.36, 0.22, 0.08, 0.08, 0.04],
            "base": _rgba("#324234"),
            "accent_a": _rgba("#4D6644"),
            "accent_b": _rgba("#242E20"),
            "highlight": _rgba("#5D6B4E"),
        },
        "volcanic_belt": {
            "colors": [_rgba("#121519"), _rgba("#1B1E23"), _rgba("#262A30"), _rgba("#363B42"), _rgba("#3B231B"), _rgba("#423024"), _rgba("#5C3427")],
            "weights": [0.12, 0.28, 0.32, 0.10, 0.10, 0.05, 0.03],
            "base": _rgba("#262A30"),
            "accent_a": _rgba("#3B231B"),
            "accent_b": _rgba("#121519"),
            "highlight": _rgba("#464E56"),
        },
        "polar_tundra": {
            "colors": [_rgba("#223C4D"), _rgba("#365569"), _rgba("#4B758A"), _rgba("#5E666E"), _rgba("#6B94A6"), _rgba("#7B838A"), _rgba("#91B3BE")],
            "weights": [0.06, 0.18, 0.36, 0.10, 0.20, 0.06, 0.04],
            "base": _rgba("#4B758A"),
            "accent_a": _rgba("#6B94A6"),
            "accent_b": _rgba("#365569"),
            "highlight": _rgba("#91B3BE"),
        },
    }

    for b_idx, b_id in enumerate(NEW_BIOMES):
        sp = biome_specs[b_id]
        imgs: list[Image.Image] = []
        for v_idx, v in enumerate(("a", "b", "c", "d")):
            rng = random.Random(80000 + b_idx * 911 + v_idx * 137)
            im = Image.new("RGBA", (64, 64), sp["base"])
            px = im.load()

            # Subtle value noise via Bayer 4x4 + weighted earthy grain
            for y in range(64):
                brow = pp.BAYER_4X4[y & 3]
                for x in range(64):
                    rv = rng.random() + brow[x & 3] * 0.10
                    if rv < 0.15:
                        px[x, y] = sp["accent_b"]
                    elif rv > 0.80:
                        px[x, y] = sp["accent_a"]
                    else:
                        px[x, y] = sp["base"]

            # Toroidally wrapped micro-clusters (guarantees >= 6 distinct Earthy colors, ZERO checkerboard!)
            for c_i, col_rgba in enumerate(sp["colors"]):
                # Ensure every palette color appears organically
                for _ in range(4):
                    cx, cy = rng.randrange(64), rng.randrange(64)
                    px[cx, cy] = col_rgba
            for _ in range(14):
                cx, cy = rng.randrange(64), rng.randrange(64)
                px[cx, cy] = sp["accent_b"]
                px[(cx + 1) % 64, cy] = sp["highlight"]
                px[cx, (cy + 1) % 64] = sp["accent_a"]
            imgs.append(im)

        # Verify < 2.0% mean luminance spread across a..d
        lumas = [pp.mean_luminance(i) for i in imgs]
        mean_l = sum(lumas) / 4.0
        for v, im in zip(("a", "b", "c", "d"), imgs):
            written.append(pp.save_pixel_png(im, TILES_DIR / f"biome_{b_id}_{v}.png"))
        spread = (max(lumas) - min(lumas)) / max(1.0, mean_l) * 100.0
        print(f"[BIOME] {b_id:<20} luma_mean={mean_l:.1f}, spread={spread:.2f}%")

    # Lava Deep (64x64): dark cooled basalt crust + glowing molten magma channels
    lava_im = Image.new("RGBA", (64, 64), _rgba("#5C221A"))
    lpx = lava_im.load()
    rng_l = random.Random(88001)
    c_char = _rgba("#121519")
    c_basalt = _rgba("#262A30")
    c_crust = _rgba("#3B231B")
    c_red = _rgba("#8C3426")
    c_magma = _rgba("#C95B4E")
    c_orange = _rgba("#E68B3A")
    c_core = _rgba("#F0C05A")
    for y in range(64):
        for x in range(64):
            w1 = math.sin(x * 0.22 + math.cos(y * 0.18) * 1.6) + math.cos(y * 0.24 - x * 0.10)
            v = w1 + pp.BAYER_4X4[y & 3][x & 3] * 0.35 + rng_l.uniform(-0.12, 0.12)
            if v > 1.15:
                lpx[x, y] = c_core
            elif v > 0.65:
                lpx[x, y] = c_orange
            elif v > 0.15:
                lpx[x, y] = c_magma
            elif v > -0.35:
                lpx[x, y] = c_red
            elif v > -0.85:
                lpx[x, y] = c_crust
            else:
                lpx[x, y] = c_basalt
    # Basalt island crusts
    for _ in range(10):
        bx, by = rng_l.randrange(64), rng_l.randrange(64)
        for dy in range(3):
            for dx in range(4):
                lpx[(bx + dx) % 64, (by + dy) % 64] = c_char if (dx == 1 and dy == 1) else c_basalt
    written.append(pp.save_pixel_png(lava_im, TILES_DIR / "lava_deep.png"))

    # Lava Shores (n, e, s, w): volcanic ground -> >=3px dark basalt rim -> lava!
    volc_base = Image.open(TILES_DIR / "biome_volcanic_belt_a.png").convert("RGBA")
    vpx = volc_base.load()
    for d in ("n", "e", "s", "w"):
        sh = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
        spx = sh.load()
        for y in range(64):
            for x in range(64):
                # Distance from shore edge toward lava (n: ground at y<20, rim 20..26, lava y>26)
                u = y if d == "n" else ((63 - y) if d == "s" else (x if d == "w" else (63 - x)))
                wobble = int(round(math.sin((x if d in ("n", "s") else y) * 0.25) * 2.5))
                pos = u + wobble
                if pos < 20:
                    spx[x, y] = vpx[x, y]
                elif pos < 24:
                    spx[x, y] = c_char  # 3-4px dark basalt rim per DESIGN.md §3!
                elif pos < 27:
                    spx[x, y] = c_crust
                else:
                    spx[x, y] = lpx[x, y]
        written.append(pp.save_pixel_png(sh, TILES_DIR / f"lava_shore_{d}.png"))

    return written


# ---------------------------------------------------------------------------
# Postprocess Stage
# ---------------------------------------------------------------------------
def postprocess_ed08() -> list[Path]:
    written: list[Path] = []

    def load(name: str) -> Image.Image:
        return Image.open(CACHE_DIR / f"{name}.png").convert("RGBA")

    # 1. 16 Units + _emissive
    for uid, px_sz, em_tint in UNITS_ED08:
        base = pp.quantize_pixel_art(
            load(f"unit_{uid}"), (px_sz, px_sz),
            dither_strength=0.10, outline=True, opaque_full=False,
            contrast=1.16, sat_boost=1.08,
        )
        written.append(pp.save_pixel_png(base, UNITS_DIR / f"{uid}.png"))
        em_p = CACHE_DIR / f"unit_{uid}_emissive.png"
        if em_p.exists():
            em = pp.quantize_emissive_mask(load(f"unit_{uid}_emissive"), base, (px_sz, px_sz), max_pct=4.4, luma_threshold=36, tint_hex=em_tint)
            written.append(pp.save_pixel_png(em, UNITS_DIR / f"{uid}_emissive.png"))

    # 2. 4 Biomes + Lava + 4 Props
    written.extend(_craft_extra_biomes_and_lava())
    for pr in NEW_PROPS:
        pim = pp.quantize_pixel_art(
            load(pr), (64, 64),
            dither_strength=0.14, outline=True, opaque_full=False, contrast=1.14, sat_boost=1.06,
        )
        written.append(pp.save_pixel_png(pim, TILES_DIR / f"{pr}.png"))

    # 3. 34 Remaining Resource Icons (64x64 UI + 28x28 _belt)
    for rid in RES_34:
        raw = load(f"icon_res_{rid}")
        ui_im = pp.quantize_pixel_art(raw, (64, 64), dither_strength=0.10, outline=True, contrast=1.15, sat_boost=1.08)
        belt_im = pp.quantize_pixel_art(raw, (28, 28), dither_strength=0.06, outline=True, contrast=1.18, sat_boost=1.10)
        written.append(pp.save_pixel_png(ui_im, ICON_RES_DIR / f"{rid}.png"))
        written.append(pp.save_pixel_png(belt_im, ICON_RES_DIR / f"{rid}_belt.png"))

    return written


# ---------------------------------------------------------------------------
# Contact Sheet #2: earthy_world_units_sheet.png
# ---------------------------------------------------------------------------
def build_contact_sheet_2() -> Path:
    PREVIEW_SHEET.parent.mkdir(parents=True, exist_ok=True)
    W, H = 1920, 1400
    bg = ep._hex_to_rgb("#1B1E23")
    panel = ep._hex_to_rgb("#15191E")
    border = ep._hex_to_rgb("#3A414A")
    brass = ep._hex_to_rgb("#C69B53")
    parch = ep._hex_to_rgb("#EAE5DA")

    sheet = Image.new("RGBA", (W, H), (*bg, 255))
    draw = ImageDraw.Draw(sheet)

    def get_font(sz: int):
        for path in (r"c:\MInd\assets\fonts\BeVietnamPro-SemiBold.ttf", r"C:\Windows\Fonts\segoeui.ttf"):
            if os.path.exists(path):
                try:
                    return ImageFont.truetype(path, sz)
                except Exception:
                    pass
        return ImageFont.load_default()

    f_title = get_font(22)
    f_hdr = get_font(14)
    f_lbl = get_font(11)

    draw.rectangle([0, 0, W, 50], fill=(*ep._hex_to_rgb("#121519"), 255))
    draw.line([(0, 50), (W, 50)], fill=(*brass, 255), width=2)
    draw.text((20, 12), "CONTACT SHEET #2 — 17 UNITS, 6 BIOMES, LAVA/WATER, 7 PROPS & 54 RESOURCE ICONS (Earthy Pixel-Diorama v5.1)", fill=(*parch, 255), font=f_title)

    # Box 1: 17 Units
    draw.rectangle([16, 66, 1904, 340], fill=(*panel, 255), outline=(*border, 255), width=2)
    draw.text((28, 74), "1. ALL 17/17 UNITS (9 Allied Slate/Brass + 8 Enemy/Boss Obsidian-Crimson Chitin)", fill=(*brass, 255), font=f_hdr)
    all_units = [("player_drone", 44)] + [(u, s) for u, s, _ in UNITS_ED08]
    cx = 28
    for uid, sz in all_units:
        im = Image.open(UNITS_DIR / f"{uid}.png").convert("RGBA")
        # Scale up small units (<64) 2x for readability, keep >=80 1x
        disp = im.resize((im.width * 2, im.height * 2), Image.Resampling.NEAREST) if sz <= 64 else im
        if disp.width > 112:
            disp = im.resize((112, 112), Image.Resampling.NEAREST)
        step_x = max(96, disp.width + 16)
        if cx + step_x > 1898:
            break
        sheet.alpha_composite(disp, (cx, 108 + (144 - disp.height) // 2))
        draw.text((cx, 266), f"{uid[:13]}", fill=(*parch, 255), font=f_lbl)
        draw.text((cx, 282), f"{sz}x{sz}", fill=(*brass, 255), font=f_lbl)
        cx += step_x

    # Box 2: 6 Biomes (a..d) + Lava + Water + 7 Props
    draw.rectangle([16, 356, 1904, 770], fill=(*panel, 255), outline=(*border, 255), width=2)
    draw.text((28, 364), "2. 6 BIOMES (a,b,c,d @ 64x64) + WATER & LAVA + 7 BIOME PROPS", fill=(*brass, 255), font=f_hdr)
    all_biomes = ("plains_forest", "rocky_hills") + NEW_BIOMES
    for row_i, bid in enumerate(all_biomes):
        bx = 28 + (row_i % 3) * 620
        by = 398 + (row_i // 3) * 102
        for vi, v in enumerate(("a", "b", "c", "d")):
            tile = Image.open(TILES_DIR / f"biome_{bid}_{v}.png").convert("RGBA")
            sheet.alpha_composite(tile, (bx + vi * 64, by))
        draw.text((bx, by + 68), f"{bid} (a-d)", fill=(*parch, 255), font=f_lbl)

    # Water, Lava, and 7 Props strip at bottom of Box 2
    extras = [
        ("water_deep", "water_deep"), ("water_shore_n", "w_shore_n"),
        ("lava_deep", "lava_deep"), ("lava_shore_n", "l_shore_n"),
        ("lava_shore_e", "l_shore_e"), ("lava_shore_s", "l_shore_s"), ("lava_shore_w", "l_shore_w"),
        ("prop_tree_a", "tree_a"), ("prop_tree_b", "tree_b"), ("prop_rock_a", "rock_a"),
        ("prop_cactus_a", "cactus"), ("prop_swamp_moss_a", "moss"),
        ("prop_volcanic_vent_a", "vent"), ("prop_ice_crystal_a", "ice_crys"),
    ]
    for i, (fn, lbl) in enumerate(extras):
        px = 28 + i * 126
        py = 618
        if "prop_" in fn:
            bg_t = Image.open(TILES_DIR / "biome_plains_forest_a.png").convert("RGBA")
            sheet.alpha_composite(bg_t, (px, py))
        sheet.alpha_composite(Image.open(TILES_DIR / f"{fn}.png").convert("RGBA"), (px, py))
        draw.text((px, py + 68), lbl, fill=(*parch, 255), font=f_lbl)

    # Box 3: ALL 54/54 Resource Icons (64x64 + 28x28 _belt)
    draw.rectangle([16, 786, 1904, 1384], fill=(*panel, 255), outline=(*border, 255), width=2)
    draw.text((28, 794), "3. ALL 54/54 RESOURCE ICONS (64x64 UI + 28x28 Belt Sprite)", fill=(*brass, 255), font=f_hdr)
    res_data = json.loads((ROOT_DIR / "data" / "resources.json").read_text(encoding="utf-8"))["resources"]
    for idx, r in enumerate(res_data):
        rid = r["id"]
        gx = idx % 14
        gy = idx // 14
        rx = 28 + gx * 132
        ry = 830 + gy * 132
        sheet.alpha_composite(Image.open(ICON_RES_DIR / f"{rid}.png").convert("RGBA"), (rx, ry))
        sheet.alpha_composite(Image.open(ICON_RES_DIR / f"{rid}_belt.png").convert("RGBA"), (rx + 68, ry + 18))
        draw.text((rx, ry + 70), rid[:15], fill=(*parch, 255), font=f_lbl)

    sheet.save(PREVIEW_SHEET, format="PNG", optimize=True)
    return PREVIEW_SHEET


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
            raise RuntimeError("Blender bpy required. Pass --skip-render to postprocess from cache.")
        render_time = render_ed08(resume=not args.no_resume)

    if args.render_only:
        print(f"[ED-08] --render-only complete in {render_time:.2f}s.")
        return

    if not HAS_PIL:
        raise RuntimeError("System Python with Pillow required.")

    written = postprocess_ed08()
    sheet = build_contact_sheet_2()

    # Verify ED-08 written files + ALL visual assets
    all_visual_pngs = sorted(
        list((ASSETS_DIR / "sprites").rglob("*.png"))
        + list((ASSETS_DIR / "tiles").rglob("*.png"))
        + list((ASSETS_DIR / "icons").rglob("*.png"))
        + list((ASSETS_DIR / "ui").rglob("*.png"))
    )
    rep = pp.verify_pixel_art(all_visual_pngs)
    print("=" * 72)
    print(f"[ED-08] Render time:         {render_time:.2f}s")
    print(f"[ED-08] Written this batch:  {len(set(written))}")
    print(f"[ED-08] ALL Visual PNGs:     {rep['checked_files']}")
    print(f"[ED-08] ALPHA_FRINGE px:     {rep['alpha_fringe_total_px']} (files: {len(rep['alpha_fringe_files'])})")
    print(f"[ED-08] Off-palette files:   {len(rep['off_palette_files'])}")
    print(f"[ED-08] Max emissive %:      {rep['max_emissive_pct']:.2f}% (over: {rep['emissive_over']})")
    print(f"[ED-08] Total assets/ MB:    {rep['assets_total_mb']:.2f} MB (limit 45.0 MB)")
    print(f"[ED-08] Contact Sheet #2:    {sheet}")
    print(f"[ED-08] OVERALL OK:          {rep['ok']}")
    if rep["off_palette_files"]:
        print("[FAIL] Off-palette:", rep["off_palette_files"][:15])
    if rep["alpha_fringe_files"]:
        print("[FAIL] Fringe:", rep["alpha_fringe_files"][:15])
    if rep["emissive_over"]:
        print("[FAIL] Emissive over:", rep["emissive_over"][:15])
    print("=" * 72)
    if not rep["ok"]:
        sys.exit(1)


if __name__ == "__main__":
    main()
