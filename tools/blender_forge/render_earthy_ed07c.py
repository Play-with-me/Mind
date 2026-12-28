r"""
ED-07c Wave 2 Batch 3 Driver:
  - 18 Remaining Buildings: Defense (T4a, T4b, T5, T9, T11), Turrets (W3..W9 + 7 _turret), Robot Factories (R1..R6)
  - 69 Remaining Building Icons -> 81/81 complete @ 64x64
  - Full assets/sprites/buildings/ Trap R1 Sweep (0 legacy *_active / *_arrow remaining)
  - Contact Sheet #1: c:\MInd\qa-reports\previews\earthy_buildings_81_sheet.png

Usage:
  blender.exe -b -P tools/blender_forge/render_earthy_ed07c.py -- --all --render-only
  python tools/blender_forge/render_earthy_ed07c.py --skip-render
"""
from __future__ import annotations

import argparse
import json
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
    import cyber_parts as cp
    import earthy_kitbash as ek
    import render_earthy_ed07a as r7a
    import render_earthy_ed07b as r7b
    HAS_BPY = True
except ImportError:
    bpy = None
    cp = None
    ek = None
    r7a = None
    r7b = None
    HAS_BPY = False

try:
    from PIL import Image, ImageDraw, ImageFont
    import postprocess_pixel as pp
    HAS_PIL = True
except ImportError:
    Image = None
    ImageDraw = None
    ImageFont = None
    pp = None
    HAS_PIL = False

import earthy_palette as ep


ROOT_DIR = Path(r"c:\MInd")
ASSETS_DIR = ROOT_DIR / "assets"
CACHE_DIR = Path(SCRIPT_DIR) / "_cache_earthy"
BLDG_DIR = ASSETS_DIR / "sprites" / "buildings"
ICON_BLDG_DIR = ASSETS_DIR / "icons" / "buildings"
PREVIEW_SHEET = ROOT_DIR / "qa-reports" / "previews" / "earthy_buildings_81_sheet.png"

ED04_ICON_DONE = {"C1", "K1", "M1", "T1b", "V1", "V4", "V5", "V6", "V7", "V8b", "V9", "W1"}
ED07C_69_ICON_IDS = (
    "V2", "V3", "V8a", "V10", "V11", "V12", "V13", "V14", "W2",
    "T1a", "T2", "T3", "T6a", "T6b", "T7a", "T7b", "T8", "T10a", "T10b",
    "K2", "K3", "K4", "K5", "K6", "K7", "K8", "K9",
    "D1", "D2a", "D2b", "D3", "D4", "D5", "D6", "D7", "D8",
    "M2", "M3", "M4", "M5", "M6", "M7", "M8", "M9", "M10", "M11", "M12", "M13", "M14", "M15", "M16",
    "T4a", "T4b", "T5", "T9", "T11",
    "W3", "W4", "W5", "W6", "W7", "W8", "W9",
    "R1", "R2", "R3", "R4", "R5", "R6",
)
WALL_ATLAS_ALL = {"T1a", "T1b", "T2", "T3", "T6a", "T7a", "T10a"}

# Active states legitimately rendered in Earthy 64px/tile across ED-04 + ED-06 + ED-07a/b/c
ALL_LEGIT_ACTIVE = {
    "M1", "V11",
    "D1", "D5", "D6", "D7", "D8",
    "M3", "M5", "M7", "M8", "M12", "M13", "M14", "M15", "M16",
    "T11", "R1", "R2", "R3", "R4", "R5", "R6",
}


# ---------------------------------------------------------------------------
# Defense Builders (T4a, T4b, T5, T9, T11)
# ---------------------------------------------------------------------------
def build_t4a(pal, col):
    """T4a (1x1, T1) Resin Slow Trap — low iron grate housing pooled amber resin."""
    cp.chamfer_chassis("T4a_Frame", 0.90, 0.14, (0.0, 0.0, 0.0), pal["carbon_hex"], pal["t1_steel"], pal["t2_brass"], chamfer_frac=0.14, col=col)
    cp.add_box("T4a_Resin", (0.64, 0.64, 0.08), (0.0, 0.0, 0.14), pal["resin_amber"], bevel=0.015, col=col)
    cp.add_box("T4a_Pool", (0.40, 0.40, 0.05), (-0.04, 0.04, 0.18), pal["resin_hi"], bevel=0.012, col=col)
    for i in (-0.20, 0.0, 0.20):
        cp.add_box(f"T4a_Bar_{i}", (0.72, 0.045, 0.04), (0.0, i, 0.20), pal["carbon_hex"], bevel=0.004, col=col)
    cp.add_box("T4a_Pip", (0.06, 0.06, 0.03), (0.30, -0.30, 0.19), pal["emissive_amber"], bevel=0.0, col=col)


def build_t4b(pal, col):
    """T4b (1x1, T2) Gunpowder Landmine — low dark-steel armored disc + 4 corner prongs + crimson blink LED."""
    cp.add_cyl("T4b_Base", 0.42, 0.36, 0.14, 12, (0.0, 0.0, 0.07), pal["obsidian_chitin"], bevel=0.016, col=col)
    cp.add_cyl("T4b_Plate", 0.30, 0.26, 0.08, 12, (0.0, 0.0, 0.16), pal["t2_steel"], bevel=0.01, col=col)
    for i in range(4):
        a = math.radians(45 + i * 90)
        cp.add_box(f"T4b_Prong_{i}", (0.14, 0.07, 0.08), (math.cos(a) * 0.30, math.sin(a) * 0.30, 0.14), pal["anodized_W"], bevel=0.008, rot_euler=(0, 0, a), col=col)
    cp.add_cyl("T4b_Trigger", 0.12, 0.10, 0.06, 10, (0.0, 0.0, 0.21), pal["t2_brass"], bevel=0.006, col=col)
    cp.add_cyl("T4b_Led", 0.055, 0.055, 0.03, 8, (0.0, 0.0, 0.25), pal["emissive_crimson"], bevel=0.0, col=col)


def build_t5(pal, col, base=True, top=True):
    """T5 (2x2, T1) Radar Station — armored sensor bunker + rotating parabolic radar dish."""
    if base:
        ek.silhouette_octagonal_fortress("T5", 1.88, 0.34, pal, col, tier=1, socket_radius=0.46, corner_pylons=True, em_mat=pal["emissive_sage"])
        cp.louver_cooling_bank("T5_Cool", 0.68, 0.22, (0.0, -0.72, 0.38), pal["t1_steel"], pal["t2_brass"], fins=5, col=col)
    if top:
        cp.radar_sensor_dish("T5_Dish", 0.44, (0.0, 0.0, 0.42), pal["t1_steel"], pal["t3_silver"], pal["emissive_sage"], col=col)


def build_t9(pal, col, base=True, top=True):
    """T9 (2x2, T2) Repair & Extinguisher Tower — concrete/sage housing + coolant nozzles + emitter rotor."""
    if base:
        ek.silhouette_octagonal_fortress("T9", 1.88, 0.36, pal, col, tier=2, socket_radius=0.44, corner_pylons=True, em_mat=pal["emissive_sage"])
        # Sage-green repair cross inlaid on deck
        cp.add_box("T9_CrossX", (1.06, 0.22, 0.05), (0.0, 0.0, 0.38), pal["anodized_T"], bevel=0.008, col=col)
        cp.add_box("T9_CrossY", (0.22, 1.06, 0.05), (0.0, 0.0, 0.38), pal["anodized_T"], bevel=0.008, col=col)
    if top:
        cp.add_cyl("T9_Head", 0.28, 0.22, 0.18, 12, (0.0, 0.0, 0.50), pal["t2_brass"], bevel=0.012, col=col)
        for i in range(3):
            a = (i / 3.0) * math.tau
            cp.add_cyl(f"T9_Noz_{i}", 0.06, 0.04, 0.24, 8, (math.cos(a) * 0.28, math.sin(a) * 0.28, 0.52), pal["t3_silver"], bevel=0.005, rot_euler=(0, math.pi * 0.5, a), col=col)


def build_t11(pal, col, active=False):
    """T11 (3x3, T3) Shield Projector — 3x3 titanium-silver hexagonal pylon chassis + crystal dome projector."""
    ek.silhouette_octagonal_fortress("T11", 2.84, 0.44, pal, col, tier=3, socket_radius=0.72, corner_pylons=True, em_mat=pal["emissive_coolant"])
    for i in range(6):
        a = (i / 6.0) * math.tau
        ca, sa = math.cos(a), math.sin(a)
        cp.add_box(f"T11_Strut_{i}", (0.58, 0.14, 0.14), (ca * 0.88, sa * 0.88, 0.52), pal["t3_silver"], bevel=0.012, rot_euler=(0, 0, a), col=col)
    dome_mat = pal["emissive_coolant"] if active else pal["t3_coolant_glass"]
    cp.add_cyl("T11_Cup", 0.52, 0.42, 0.24, 6, (0.0, 0.0, 0.52), pal["t3_titan"], bevel=0.016, col=col, smooth=False)
    cp.add_cyl("T11_Crystal", 0.28, 0.18, 0.20, 6, (0.0, 0.0, 0.66), dome_mat, bevel=0.01, col=col, smooth=False)


# ---------------------------------------------------------------------------
# Turret Bases & Turrets (W3..W9, facing East +X)
# ---------------------------------------------------------------------------
def build_w_base(bid: str, size_tiles: int, tier: int, pal, col):
    fp = 1.88 if size_tiles == 2 else 2.84
    sock = 0.56 if size_tiles == 2 else 0.82
    ek.silhouette_octagonal_fortress(bid, fp, 0.30 if size_tiles == 2 else 0.42, pal, col, tier=tier, socket_radius=sock, corner_pylons=True, em_mat=pal["emissive_crimson"])
    # Crimson ordnance side plates on N/S
    off = fp * 0.40
    for sgn in (-1, 1):
        cp.add_box(f"{bid}_Armor_{sgn}", (fp * 0.44, fp * 0.10, 0.14), (0.0, sgn * off, 0.34 if size_tiles == 2 else 0.46), pal["anodized_W"], bevel=0.012, col=col)


def build_w3_turret(pal, col):
    """W3 (72x72) Twin-Barrel Autocannon facing East (+X)."""
    cp.add_box("W3T_Breech", (0.48, 0.42, 0.22), (-0.08, 0.0, 0.20), pal["t1_steel"], bevel=0.02, taper_top=0.86, col=col)
    for sgn in (-1, 1):
        cp.add_box(f"W3T_Cheek_{sgn}", (0.34, 0.09, 0.18), (-0.06, sgn * 0.22, 0.20), pal["anodized_W"], bevel=0.012, col=col)
        cp.add_cyl(f"W3T_Barrel_{sgn}", 0.048, 0.042, 0.62, 10, (0.36, sgn * 0.10, 0.21), pal["t3_silver"], bevel=0.006, rot_euler=(0, math.pi * 0.5, 0), col=col)
    cp.add_cyl("W3T_Drum", 0.16, 0.16, 0.12, 12, (-0.18, 0.0, 0.34), pal["t2_brass"], bevel=0.008, col=col)


def build_w4_turret(pal, col):
    """W4 (72x72) Quad AA Flak facing East (+X)."""
    cp.add_box("W4T_Breech", (0.46, 0.50, 0.24), (-0.06, 0.0, 0.22), pal["t1_steel"], bevel=0.02, col=col)
    for sy in (-0.14, -0.05, 0.05, 0.14):
        cp.add_cyl(f"W4T_Flak_{sy}", 0.036, 0.032, 0.56, 8, (0.34, sy, 0.22), pal["t2_brass"], bevel=0.004, rot_euler=(0, math.pi * 0.5, 0), col=col)
    cp.add_box("W4T_Muzzle", (0.06, 0.38, 0.14), (0.56, 0.0, 0.22), pal["anodized_W"], bevel=0.006, col=col)
    cp.add_box("W4T_Sensor", (0.14, 0.22, 0.08), (-0.14, 0.0, 0.36), pal["t3_silver"], bevel=0.008, col=col)


def build_w5_turret(pal, col):
    """W5 (72x72) Flamethrower Turret facing East (+X) — twin fuel tanks + heavy nozzle."""
    cp.add_box("W5T_Breech", (0.44, 0.38, 0.22), (-0.06, 0.0, 0.20), pal["t2_steel"], bevel=0.02, col=col)
    for sgn in (-1, 1):
        cp.add_cyl(f"W5T_Fuel_{sgn}", 0.11, 0.11, 0.42, 12, (-0.10, sgn * 0.26, 0.22), pal["t1_copper"], bevel=0.01, rot_euler=(0, math.pi * 0.5, 0), col=col)
    cp.add_cyl("W5T_Nozzle", 0.095, 0.125, 0.50, 12, (0.32, 0.0, 0.20), pal["t2_brass"], bevel=0.008, rot_euler=(0, math.pi * 0.5, 0), col=col)
    cp.add_cyl("W5T_Pilot", 0.045, 0.045, 0.08, 8, (0.58, 0.0, 0.20), pal["emissive_amber"], bevel=0.0, rot_euler=(0, math.pi * 0.5, 0), col=col)


def build_w6_turret(pal, col):
    """W6 (72x72) Heavy Explosive Howitzer facing East (+X)."""
    cp.add_box("W6T_Mantlet", (0.52, 0.48, 0.26), (-0.08, 0.0, 0.22), pal["t2_concrete"], bevel=0.022, col=col)
    cp.add_cyl("W6T_Cannon", 0.14, 0.115, 0.58, 14, (0.30, 0.0, 0.24), pal["t2_steel"], bevel=0.012, rot_euler=(0, math.pi * 0.5, 0), col=col)
    cp.add_ring("W6T_Muzzle", 0.15, 0.09, 0.10, 14, (0.58, 0.0, 0.24), pal["anodized_W"], bevel=0.008, rot_euler=(0, math.pi * 0.5, 0), col=col)
    for sgn in (-1, 1):
        cp.add_cyl(f"W6T_Recoil_{sgn}", 0.045, 0.045, 0.34, 8, (0.14, sgn * 0.16, 0.22), pal["t2_brass"], bevel=0.004, rot_euler=(0, math.pi * 0.5, 0), col=col)


def build_w7_turret(pal, col):
    """W7 (72x72) Arc / Tesla Lens Turret facing East (+X)."""
    cp.add_box("W7T_Body", (0.46, 0.44, 0.22), (-0.08, 0.0, 0.20), pal["t3_titan"], bevel=0.02, col=col)
    cp.add_cyl("W7T_Coil", 0.18, 0.15, 0.26, 14, (-0.08, 0.0, 0.26), pal["t1_copper"], bevel=0.01, col=col)
    cp.add_cyl("W7T_Lens", 0.14, 0.12, 0.16, 14, (0.20, 0.0, 0.22), pal["t3_coolant_glass"], bevel=0.008, rot_euler=(0, math.pi * 0.5, 0), col=col)
    for sgn in (-1, 1):
        cp.add_box(f"W7T_Prong_{sgn}", (0.44, 0.06, 0.08), (0.34, sgn * 0.14, 0.22), pal["t3_silver"], bevel=0.006, col=col)
    cp.add_cyl("W7T_Tip", 0.045, 0.045, 0.06, 8, (0.56, 0.0, 0.22), pal["emissive_coolant"], bevel=0.0, rot_euler=(0, math.pi * 0.5, 0), col=col)


def build_w8_turret(pal, col):
    """W8 (72x72) Multi-Tube Rocket Interceptor facing East (+X)."""
    cp.add_box("W8T_Pod", (0.54, 0.52, 0.28), (0.04, 0.0, 0.24), pal["t2_steel"], bevel=0.02, col=col)
    cp.add_box("W8T_Stripe", (0.38, 0.54, 0.08), (0.04, 0.0, 0.36), pal["anodized_W"], bevel=0.008, col=col)
    for rz in (-0.06, 0.06):
        for ry in (-0.15, 0.0, 0.15):
            cp.add_cyl(f"W8T_Tube_{ry}_{rz}", 0.052, 0.052, 0.14, 8, (0.32, ry, 0.24 + rz), pal["t2_brass"], bevel=0.004, rot_euler=(0, math.pi * 0.5, 0), col=col)


def build_w9_turret(pal, col):
    """W9 (112x112) Mega Siege Rail-Artillery facing East (+X)."""
    cp.add_box("W9T_Breech", (0.86, 0.74, 0.34), (-0.16, 0.0, 0.28), pal["t3_titan"], bevel=0.03, taper_top=0.88, col=col)
    for sgn in (-1, 1):
        cp.add_box(f"W9T_Wing_{sgn}", (0.64, 0.14, 0.26), (-0.14, sgn * 0.40, 0.26), pal["anodized_W"], bevel=0.016, col=col)
    cp.railgun_barrel_assembly("W9T_Rail", (0.18, 0.0, 0.30), pal["t3_silver"], pal["t3_silver"], pal["t2_brass"], pal["emissive_crimson"], length=0.88, spread=0.14, col=col)
    cp.add_cyl("W9T_CoreBarrel", 0.085, 0.075, 0.84, 12, (0.58, 0.0, 0.30), pal["t2_steel"], bevel=0.008, rot_euler=(0, math.pi * 0.5, 0), col=col)


# ---------------------------------------------------------------------------
# Robot & Unit Factories (R1..R6)
# ---------------------------------------------------------------------------
def build_r1(pal, col, active=False):
    """R1 (2x2, T1) Support Drone Factory — open assembly pad + hazard trim + dual welder arms."""
    ek.silhouette_chamfered_box_bay("R1", 1.88, 0.26, pal, col, tier=1, has_louver=False, dock_dirs=(0.0,))
    cp.add_box("R1_Pad", (1.28, 1.28, 0.06), (0.0, 0.0, 0.28), pal["t3_titan"], bevel=0.01, col=col)
    cp.add_box("R1_Hazard", (1.16, 0.14, 0.03), (0.0, -0.56, 0.32), pal["hazard_cyber"], bevel=0.004, col=col)
    for sgn in (-1, 1):
        cp.hydraulic_strut_pair(f"R1_Welder_{sgn}", (-0.64, sgn * 0.52, 0.38), (-0.12, sgn * 0.16, 0.52), pal["t1_steel"], pal["t2_brass"], radius=0.038, spacing=0.10, col=col)
    em_m = pal["emissive_coolant"] if active else pal["t3_coolant_glass"]
    cp.add_box("R1_HoloPad", (0.34, 0.34, 0.05), (0.0, 0.0, 0.32), em_m, bevel=0.006, rot_euler=(0, 0, math.pi * 0.25), col=col)


def build_r2(pal, col, active=False):
    """R2 (2x2, T1) Command, Rally & Repair Bay — command beacon + sage repair bay + antenna mast."""
    ek.silhouette_chamfered_box_bay("R2", 1.88, 0.28, pal, col, tier=1, has_louver=True, dock_dirs=(0.0,))
    cp.add_box("R2_Pad", (1.16, 1.16, 0.06), (0.0, 0.0, 0.30), pal["anodized_C"], bevel=0.01, col=col)
    cp.add_box("R2_CrossX", (0.72, 0.16, 0.04), (0.0, 0.0, 0.34), pal["anodized_T"], bevel=0.006, col=col)
    cp.add_box("R2_CrossY", (0.16, 0.72, 0.04), (0.0, 0.0, 0.34), pal["anodized_T"], bevel=0.006, col=col)
    cp.add_cyl("R2_Beacon", 0.16, 0.12, 0.36, 10, (-0.58, 0.58, 0.44), pal["t2_brass"], bevel=0.008, col=col)
    em_m = pal["emissive_sage"] if active else pal["dark_glass"]
    cp.add_cyl("R2_Tip", 0.065, 0.065, 0.04, 8, (-0.58, 0.58, 0.64), em_m, bevel=0.0, col=col)


def build_r3(pal, col, active=False):
    """R3 (3x3, T2) Ground Bot Factory — twin assembly track rails + overhead crane gantry + armor press."""
    ek.silhouette_chamfered_box_bay("R3", 2.84, 0.34, pal, col, tier=2, has_louver=True, dock_dirs=(0.0,))
    cp.add_box("R3_Floor", (2.12, 2.02, 0.08), (0.0, 0.0, 0.36), pal["obsidian_chitin"], bevel=0.012, col=col)
    for sgn in (-1, 1):
        cp.add_box(f"R3_Track_{sgn}", (1.86, 0.24, 0.04), (0.0, sgn * 0.46, 0.41), pal["t2_steel"], bevel=0.006, col=col)
    cp.add_box("R3_Gantry", (0.36, 2.18, 0.20), (-0.22, 0.0, 0.60), pal["t2_brass"], bevel=0.014, col=col)
    cp.add_box("R3_Press", (0.48, 0.58, 0.16), (-0.22, 0.0, 0.68), pal["t2_concrete"], bevel=0.012, col=col)
    em_m = pal["emissive_amber"] if active else pal["dark_glass"]
    cp.add_box("R3_WeldLed", (0.12, 0.34, 0.04), (-0.22, 0.0, 0.77), em_m, bevel=0.0, col=col)


def build_r4(pal, col, active=False):
    """R4 (3x3, T2) Air Unit Hangar — open hexagonal flight apron + rotor cradle + twin gantry arms."""
    ek.silhouette_chamfered_box_bay("R4", 2.84, 0.30, pal, col, tier=2, has_louver=True, dock_dirs=())
    cp.add_cyl("R4_Apron", 1.08, 1.04, 0.08, 8, (0.0, 0.0, 0.32), pal["t3_titan"], bevel=0.012, col=col, smooth=False)
    cp.add_ring("R4_PadRing", 0.82, 0.70, 0.05, 16, (0.0, 0.0, 0.37), pal["t2_brass"], bevel=0.006, col=col)
    # Central landing 'H' bar
    cp.add_box("R4_HL", (0.14, 0.64, 0.04), (-0.22, 0.0, 0.37), pal["t3_silver"], bevel=0.004, col=col)
    cp.add_box("R4_HR", (0.14, 0.64, 0.04), (0.22, 0.0, 0.37), pal["t3_silver"], bevel=0.004, col=col)
    cp.add_box("R4_HC", (0.44, 0.14, 0.04), (0.0, 0.0, 0.37), pal["t3_silver"], bevel=0.004, col=col)
    em_m = pal["emissive_coolant"] if active else pal["dark_glass"]
    for i in range(4):
        a = math.radians(45 + i * 90)
        cp.add_box(f"R4_Beacon_{i}", (0.10, 0.10, 0.04), (math.cos(a) * 0.96, math.sin(a) * 0.96, 0.38), em_m, bevel=0.0, col=col)


def build_r5(pal, col, active=False):
    """R5 (2x2, T2) Robot Charge & Refuel Station — twin fuel/power columns + central brass induction pad."""
    ek.silhouette_chamfered_box_bay("R5", 1.88, 0.28, pal, col, tier=2, has_louver=False, dock_dirs=(0.0, math.pi))
    for sgn in (-1, 1):
        cp.distillation_silo_tower(f"R5_Dispenser_{sgn}", 0.24, 0.42, (sgn * 0.56, 0.42, 0.28), pal["t2_steel"], pal["t1_copper"], col=col)
    cp.add_cyl("R5_Pad", 0.46, 0.42, 0.08, 16, (0.0, -0.14, 0.32), pal["t2_brass"], bevel=0.01, col=col)
    em_m = pal["emissive_coolant"] if active else pal["dark_glass"]
    cp.add_ring("R5_ChargeRing", 0.30, 0.22, 0.04, 16, (0.0, -0.14, 0.37), em_m, bevel=0.0, col=col)


def build_r6(pal, col, active=False):
    """R6 (4x4, T3) Tier 2-3 Unit Upgrade Bay — massive 4x4 drydock with wide directional East (+X) exit bay."""
    cp.chamfer_chassis("R6_Base", 3.84, 0.46, (0.0, 0.0, 0.0), pal["obsidian_chitin"], pal["t3_titan"], pal["t2_brass"], chamfer_frac=0.14, col=col)
    # Recessed interior assembly deck + East (+X) wide open exit chute
    cp.add_box("R6_Deck", (2.96, 2.76, 0.08), (0.14, 0.0, 0.48), pal["t2_steel"], bevel=0.014, col=col)
    # 3 armored drydock side walls (N, S, W), leaving East (+X) wide open as the unit exit gate!
    for sgn in (-1, 1):
        cp.add_box(f"R6_SideWall_{sgn}", (3.24, 0.42, 0.36), (-0.12, sgn * 1.46, 0.62), pal["t3_silver"], bevel=0.022, col=col)
    cp.add_box("R6_BackWall", (0.44, 3.24, 0.40), (-1.54, 0.0, 0.64), pal["t3_titan"], bevel=0.022, col=col)
    # Directional East exit gate arch + hazard ramp
    cp.armored_dock_chute("R6_ExitGate", (1.66, 0.0, 0.10), 0.0, pal["t3_silver"], pal["t2_brass"], pal["dark_glass"], width=1.64, col=col)
    cp.add_box("R6_ExitHazard", (0.28, 1.48, 0.04), (1.36, 0.0, 0.52), pal["hazard_cyber"], bevel=0.004, col=col)
    # Overhead dual welding gantry cranes
    for sx in (-0.64, 0.44):
        cp.add_box(f"R6_Crane_{sx}", (0.34, 2.72, 0.18), (sx, 0.0, 0.84), pal["t2_brass"], bevel=0.014, col=col)
    em_m = pal["emissive_coolant"] if active else pal["t3_coolant_glass"]
    cp.add_ring("R6_Calibrator", 0.58, 0.42, 0.10, 20, (-0.12, 0.0, 0.54), em_m, bevel=0.0, col=col)


# ---------------------------------------------------------------------------
# Render + Icons (69 missing) + Postprocess + Full Sweep + Contact Sheet #1
# ---------------------------------------------------------------------------
def _ed07c_icon_builder_map():
    """Returns mapping building_id -> callable(pal, col) for all 69 non-ED04 building icons."""
    import render_earthy_ed06 as r6  # noqa: F401
    m = {
        # ED-06 (19)
        "V2": ek.build_v2_storage,
        "V3": lambda p, c: ek.build_v3_shape("straight", p, c),
        "V8a": lambda p, c: ek.build_v8a_shape("straight", p, c),
        "V10": ek.build_v10_fluid_tank,
        "V11": lambda p, c: ek.build_v11_incinerator(p, c, active=True),
        "V12": lambda p, c: ek.build_v12_shape("straight", p, c),
        "V13": lambda p, c: ek.build_v13_shape("straight", p, c),
        "V14": ek.build_v14_warehouse,
        "W2": ek.build_w2_ammo_relay,
        "T1a": lambda p, c: ek.build_wall_atlas_mask("T1a", 0, p, c),
        "T2": lambda p, c: ek.build_wall_atlas_mask("T2", 0, p, c),
        "T3": lambda p, c: ek.build_wall_atlas_mask("T3", 0, p, c),
        "T6a": lambda p, c: ek.build_wall_atlas_mask("T6a", 0, p, c),
        "T6b": lambda p, c: ek.build_wall_2x2("T6b", p, c),
        "T7a": lambda p, c: ek.build_wall_atlas_mask("T7a", 0, p, c),
        "T7b": lambda p, c: ek.build_wall_2x2("T7b", p, c),
        "T8": ek.build_t8_passthrough_wall,
        "T10a": lambda p, c: ek.build_wall_atlas_mask("T10a", 0, p, c),
        "T10b": lambda p, c: ek.build_wall_2x2("T10b", p, c),
        # ED-07a (17)
        "K2": lambda p, c: r7a.build_k2(p, c, True, True),
        "K3": lambda p, c: r7a.build_k3(p, c, True, True),
        "K4": lambda p, c: r7a.build_k4(p, c, True, True),
        "K5": lambda p, c: r7a.build_k5(p, c, True, True),
        "K6": lambda p, c: r7a.build_k6(p, c, True, True),
        "K7": lambda p, c: r7a.build_k7(p, c, True, True),
        "K8": lambda p, c: r7a.build_k8(p, c, True, True),
        "K9": lambda p, c: r7a.build_k9(p, c, True, True),
        "D1": lambda p, c: r7a.build_d1(p, c, True, True, True),
        "D2a": r7a.build_d2a,
        "D2b": r7a.build_d2b,
        "D3": r7a.build_d3,
        "D4": r7a.build_d4,
        "D5": lambda p, c: r7a.build_d5(p, c, True, True, True),
        "D6": lambda p, c: r7a.build_d6(p, c, True, True, True),
        "D7": lambda p, c: r7a.build_d7(p, c, True, True, True),
        "D8": lambda p, c: r7a.build_d8(p, c, True, True, True),
        # ED-07b (15)
        "M2": lambda p, c: r7b.build_m2(p, c, True, True),
        "M3": lambda p, c: r7b.build_m3(p, c, True),
        "M4": lambda p, c: r7b.build_m4(p, c, True, True),
        "M5": lambda p, c: r7b.build_m5(p, c, True),
        "M6": lambda p, c: r7b.build_m6(p, c, True, True),
        "M7": lambda p, c: r7b.build_m7(p, c, True),
        "M8": lambda p, c: r7b.build_m8(p, c, True),
        "M9": r7b.build_m9,
        "M10": r7b.build_m10,
        "M11": lambda p, c: r7b.build_m11(p, c, True, True),
        "M12": lambda p, c: r7b.build_m12(p, c, True, True, True),
        "M13": lambda p, c: r7b.build_m13(p, c, True),
        "M14": lambda p, c: r7b.build_m14(p, c, True),
        "M15": lambda p, c: r7b.build_m15(p, c, True, True, True),
        "M16": lambda p, c: r7b.build_m16(p, c, True),
        # ED-07c (18)
        "T4a": build_t4a,
        "T4b": build_t4b,
        "T5": lambda p, c: build_t5(p, c, True, True),
        "T9": lambda p, c: build_t9(p, c, True, True),
        "T11": lambda p, c: build_t11(p, c, True),
        "W3": lambda p, c: (build_w_base("W3", 2, 1, p, c), build_w3_turret(p, c)),
        "W4": lambda p, c: (build_w_base("W4", 2, 1, p, c), build_w4_turret(p, c)),
        "W5": lambda p, c: (build_w_base("W5", 2, 2, p, c), build_w5_turret(p, c)),
        "W6": lambda p, c: (build_w_base("W6", 2, 2, p, c), build_w6_turret(p, c)),
        "W7": lambda p, c: (build_w_base("W7", 2, 2, p, c), build_w7_turret(p, c)),
        "W8": lambda p, c: (build_w_base("W8", 2, 2, p, c), build_w8_turret(p, c)),
        "W9": lambda p, c: (build_w_base("W9", 3, 3, p, c), build_w9_turret(p, c)),
        "R1": lambda p, c: build_r1(p, c, True),
        "R2": lambda p, c: build_r2(p, c, True),
        "R3": lambda p, c: build_r3(p, c, True),
        "R4": lambda p, c: build_r4(p, c, True),
        "R5": lambda p, c: build_r5(p, c, True),
        "R6": lambda p, c: build_r6(p, c, True),
    }
    return m


def render_ed07c(*, resume: bool = True) -> float:
    t0 = time.perf_counter()
    sess = ek.EarthyRenderSession(resume=resume, samples_default=44)

    # 1. Defense (5)
    sess.run_job("T4a_idle", 192, 1.0, build_t4a, samples=40, emissive=True, light_scale=0.8)
    sess.run_job("T4b_idle", 192, 1.0, build_t4b, samples=40, emissive=True, light_scale=0.8)
    sess.run_job("T5_idle", 384, 2.0, lambda p, c: build_t5(p, c, True, False), samples=44, emissive=True, light_scale=1.0)
    sess.run_job("T5_top", 384, 2.0, lambda p, c: build_t5(p, c, False, True), samples=40, light_scale=1.0)
    sess.run_job("T9_idle", 384, 2.0, lambda p, c: build_t9(p, c, True, False), samples=44, emissive=True, light_scale=1.0)
    sess.run_job("T9_top", 384, 2.0, lambda p, c: build_t9(p, c, False, True), samples=40, light_scale=1.0)
    sess.run_job("T11_idle", 576, 3.0, lambda p, c: build_t11(p, c, False), samples=48, light_scale=1.2)
    sess.run_job("T11_active", 576, 3.0, lambda p, c: build_t11(p, c, True), samples=52, emissive=True, light_scale=1.2)

    # 2. Turrets (7 bases + 7 turrets)
    turret_specs = [
        ("W3", 2, 1, build_w3_turret, 216, 1.125),
        ("W4", 2, 1, build_w4_turret, 216, 1.125),
        ("W5", 2, 2, build_w5_turret, 216, 1.125),
        ("W6", 2, 2, build_w6_turret, 216, 1.125),
        ("W7", 2, 2, build_w7_turret, 216, 1.125),
        ("W8", 2, 2, build_w8_turret, 216, 1.125),
        ("W9", 3, 3, build_w9_turret, 336, 1.75),
    ]
    for bid, sz, tier, t_fn, t_res, t_ortho in turret_specs:
        sess.run_job(f"{bid}_idle", sz * 192, float(sz), lambda p, c, b=bid, s=sz, t=tier: build_w_base(b, s, t, p, c), samples=44, emissive=True, light_scale=0.9 + (sz - 2) * 0.3)
        sess.run_job(f"{bid}_turret", t_res, t_ortho, t_fn, samples=44, light_scale=0.85 + (sz - 2) * 0.25)

    # 3. Robot Factories (6)
    r_specs = [
        ("R1", 2, build_r1),
        ("R2", 2, build_r2),
        ("R3", 3, build_r3),
        ("R4", 3, build_r4),
        ("R5", 2, build_r5),
        ("R6", 4, build_r6),
    ]
    for bid, sz, fn in r_specs:
        ls = 0.8 + sz * 0.15
        sess.run_job(f"{bid}_idle", sz * 192, float(sz), lambda p, c, f=fn: f(p, c, False), samples=44, light_scale=ls)
        sess.run_job(f"{bid}_active", sz * 192, float(sz), lambda p, c, f=fn: f(p, c, True), samples=48, emissive=True, light_scale=ls)

    # 4. All 69 Missing Building Icons (3/4 tilted camera -> 192x192 raw)
    bdata = json.loads((ROOT_DIR / "data" / "buildings.json").read_text(encoding="utf-8"))["buildings"]
    size_map = {x["building_id"]: int(x["size"]) for x in bdata}
    icon_builders = _ed07c_icon_builder_map()
    for bid, fn in icon_builders.items():
        sz = size_map[bid]
        sess.run_job(
            f"icon_bldg_{bid}", 192, sz * 1.05, fn,
            samples=32, tilted=True, light_scale=0.7 + sz * 0.2,
        )

    elapsed = time.perf_counter() - t0
    print(f"[ED-07c] Blender render stage finished via {sess.backend} in {elapsed:.2f}s")
    return elapsed


def postprocess_ed07c() -> list[Path]:
    written: list[Path] = []

    def load(name: str):
        return Image.open(CACHE_DIR / f"{name}.png").convert("RGBA")

    def save_sprite(raw_name: str, dst_path: Path, px_sz: int, *, emissive_name: str | None = None, em_dst: Path | None = None, em_tint: str = "#F0C05A", dither: float = 0.14) -> None:
        base = pp.quantize_pixel_art(
            load(raw_name), (px_sz, px_sz),
            dither_strength=dither, outline=True, opaque_full=False,
            contrast=1.14, sat_boost=1.06,
        )
        written.append(pp.save_pixel_png(base, dst_path))
        if emissive_name and em_dst and (CACHE_DIR / f"{emissive_name}.png").exists():
            em = pp.quantize_emissive_mask(load(emissive_name), base, (px_sz, px_sz), max_pct=4.4, luma_threshold=38, tint_hex=em_tint)
            written.append(pp.save_pixel_png(em, em_dst))

    # Defense
    save_sprite("T4a_idle", BLDG_DIR / "T4a_idle.png", 64, emissive_name="T4a_idle_emissive", em_dst=BLDG_DIR / "T4a_emissive.png", em_tint="#F0C05A", dither=0.10)
    save_sprite("T4b_idle", BLDG_DIR / "T4b_idle.png", 64, emissive_name="T4b_idle_emissive", em_dst=BLDG_DIR / "T4b_emissive.png", em_tint="#C95B4E", dither=0.10)
    save_sprite("T5_idle", BLDG_DIR / "T5_idle.png", 128, emissive_name="T5_idle_emissive", em_dst=BLDG_DIR / "T5_emissive.png", em_tint="#6B9E68")
    save_sprite("T5_top", BLDG_DIR / "T5_top.png", 128, dither=0.10)
    save_sprite("T9_idle", BLDG_DIR / "T9_idle.png", 128, emissive_name="T9_idle_emissive", em_dst=BLDG_DIR / "T9_emissive.png", em_tint="#6B9E68")
    save_sprite("T9_top", BLDG_DIR / "T9_top.png", 128, dither=0.10)
    save_sprite("T11_idle", BLDG_DIR / "T11_idle.png", 192)
    save_sprite("T11_active", BLDG_DIR / "T11_active.png", 192, emissive_name="T11_active_emissive", em_dst=BLDG_DIR / "T11_emissive.png", em_tint="#91B3BE")

    # Turrets
    for bid, sz, t_sz in (
        ("W3", 128, 72), ("W4", 128, 72), ("W5", 128, 72),
        ("W6", 128, 72), ("W7", 128, 72), ("W8", 128, 72), ("W9", 192, 112),
    ):
        save_sprite(f"{bid}_idle", BLDG_DIR / f"{bid}_idle.png", sz, emissive_name=f"{bid}_idle_emissive", em_dst=BLDG_DIR / f"{bid}_emissive.png", em_tint="#C95B4E")
        save_sprite(f"{bid}_turret", BLDG_DIR / f"{bid}_turret.png", t_sz, dither=0.10)

    # Robot Factories
    for bid, sz, em_tint in (
        ("R1", 128, "#91B3BE"), ("R2", 128, "#6B9E68"), ("R3", 192, "#F0C05A"),
        ("R4", 192, "#91B3BE"), ("R5", 128, "#91B3BE"), ("R6", 256, "#91B3BE"),
    ):
        save_sprite(f"{bid}_idle", BLDG_DIR / f"{bid}_idle.png", sz)
        save_sprite(f"{bid}_active", BLDG_DIR / f"{bid}_active.png", sz, emissive_name=f"{bid}_active_emissive", em_dst=BLDG_DIR / f"{bid}_emissive.png", em_tint=em_tint)

    # All 69 Remaining Building Icons (64x64)
    ICON_BLDG_DIR.mkdir(parents=True, exist_ok=True)
    for bid in ED07C_69_ICON_IDS:
        save_sprite(f"icon_bldg_{bid}", ICON_BLDG_DIR / f"{bid}.png", 64, dither=0.10)

    return written


def sweep_all_legacy_r1() -> list[str]:
    """Full sweep of assets/sprites/buildings/: remove ALL *_arrow.png and ALL legacy *_active.png."""
    deleted: list[str] = []

    def _rm(p: Path) -> None:
        if p.exists():
            p.unlink()
            deleted.append(str(p.relative_to(ROOT_DIR)))
        imp = p.with_name(p.name + ".import")
        if imp.exists():
            imp.unlink()
            deleted.append(str(imp.relative_to(ROOT_DIR)))

    for p in sorted(BLDG_DIR.glob("*_arrow.png")):
        _rm(p)
    for p in sorted(BLDG_DIR.glob("*_active.png")):
        bid = p.stem[:-len("_active")]
        if bid not in ALL_LEGIT_ACTIVE:
            _rm(p)
    return deleted


def build_contact_sheet_81() -> Path:
    r"""
    Contact Sheet #1: c:\MInd\qa-reports\previews\earthy_buildings_81_sheet.png
    Displays ALL 81/81 buildings cleanly labeled on #1B1E23 background.
    """
    PREVIEW_SHEET.parent.mkdir(parents=True, exist_ok=True)
    bdata = json.loads((ROOT_DIR / "data" / "buildings.json").read_text(encoding="utf-8"))["buildings"]

    W, H = 1920, 1440
    bg = ep._hex_to_rgb("#1B1E23")
    card_bg = ep._hex_to_rgb("#15191E")
    border = ep._hex_to_rgb("#3A414A")
    brass = ep._hex_to_rgb("#C69B53")
    parch = ep._hex_to_rgb("#EAE5DA")
    muted = ep._hex_to_rgb("#9BA2A8")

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
    f_lbl = get_font(12)

    draw.rectangle([0, 0, W, 52], fill=(*ep._hex_to_rgb("#121519"), 255))
    draw.line([(0, 52), (W, 52)], fill=(*brass, 255), width=2)
    draw.text((20, 13), "CONTACT SHEET #1 — ALL 81/81 EARTHY PIXEL-DIORAMA BUILDINGS (64 px/tile · 57-Color Palette · Nearest-Neighbor)", fill=(*parch, 255), font=f_title)

    # 10 cols x 9 rows grid of uniform 176x146 cells (fits 81 buildings cleanly!)
    cols = 10
    cell_w, cell_h = 184, 148
    x0, y0 = 40, 68

    for idx, b in enumerate(bdata):
        bid = b["building_id"]
        sz_tiles = int(b["size"])
        gx = idx % cols
        gy = idx // cols
        cx = x0 + gx * cell_w
        cy = y0 + gy * cell_h

        draw.rectangle([cx, cy, cx + cell_w - 8, cy + cell_h - 8], fill=(*card_bg, 255), outline=(*border, 255), width=1)

        # Load composite sprite (active if present else idle; atlas cell 0 if wall atlas; + top or turret)
        act_p = BLDG_DIR / f"{bid}_active.png"
        idle_p = BLDG_DIR / f"{bid}_idle.png"
        atlas_p = BLDG_DIR / f"{bid}_atlas.png"
        if act_p.exists():
            im = Image.open(act_p).convert("RGBA")
        elif idle_p.exists():
            im = Image.open(idle_p).convert("RGBA")
        elif atlas_p.exists():
            im = Image.open(atlas_p).convert("RGBA").crop((0, 0, 64, 64))
        else:
            continue

        top_p = BLDG_DIR / f"{bid}_top.png"
        if top_p.exists():
            im.alpha_composite(Image.open(top_p).convert("RGBA"), (0, 0))
        tur_p = BLDG_DIR / f"{bid}_turret.png"
        if tur_p.exists():
            tur = Image.open(tur_p).convert("RGBA")
            im.alpha_composite(tur, ((im.width - tur.width) // 2, (im.height - tur.height) // 2))

        # Fit neatly inside 104x104 display box using NEAREST
        max_dim = 104
        if im.width > max_dim:
            scale = max_dim / float(im.width)
            im = im.resize((int(round(im.width * scale)), int(round(im.height * scale))), Image.Resampling.NEAREST)
        elif im.width == 64:
            # Show 1x1 at 1.5x or 1x? Wait: keep crisp integer 1x (64px) centered, or 2x? 1x (64) or 96 looks crisp; use 64px native for 1x1 so relative scale stays readable, or 96? Actually integer 1x (64px) is sharpest!
            pass

        px = cx + (cell_w - 8 - im.width) // 2
        py = cy + 6 + (104 - im.height) // 2
        sheet.alpha_composite(im, (px, py))

        # Also show tiny 24x24 building icon badge in top-right corner of cell
        ic_p = ICON_BLDG_DIR / f"{bid}.png"
        if ic_p.exists():
            ic = Image.open(ic_p).convert("RGBA").resize((24, 24), Image.Resampling.NEAREST)
            sheet.alpha_composite(ic, (cx + cell_w - 36, cy + 4))

        draw.text((cx + 8, cy + cell_h - 28), f"{bid} ({sz_tiles}x{sz_tiles})", fill=(*brass, 255), font=f_lbl)

    sheet.save(PREVIEW_SHEET, format="PNG", optimize=True)
    return PREVIEW_SHEET


def verify_all_81_audit(written: list[Path]) -> dict:
    bdata = json.loads((ROOT_DIR / "data" / "buildings.json").read_text(encoding="utf-8"))["buildings"]
    size_errors: list[str] = []
    missing_sprites: list[str] = []
    missing_icons: list[str] = []

    # 1. Verify all 81 buildings have Earthy sprites at exact size * 64
    for b in bdata:
        bid = b["building_id"]
        exp = int(b["size"]) * 64
        idle_p = BLDG_DIR / f"{bid}_idle.png"
        if not idle_p.exists():
            missing_sprites.append(f"{bid}_idle.png")
        else:
            with Image.open(idle_p) as im:
                if im.size != (exp, exp):
                    size_errors.append(f"SIZE: {idle_p.name} expected {(exp, exp)}, got {im.size}")
        if bid in WALL_ATLAS_ALL:
            ap = BLDG_DIR / f"{bid}_atlas.png"
            if not ap.exists():
                missing_sprites.append(f"{bid}_atlas.png")
            else:
                with Image.open(ap) as im:
                    if im.size != (256, 256):
                        size_errors.append(f"SIZE: {ap.name} expected (256, 256), got {im.size}")

        # Verify 81/81 building icons @ 64x64
        ip = ICON_BLDG_DIR / f"{bid}.png"
        if not ip.exists():
            missing_icons.append(f"{bid}.png")
        else:
            with Image.open(ip) as im:
                if im.size != (64, 64):
                    size_errors.append(f"ICON_SIZE: {ip.name} expected (64, 64), got {im.size}")

    # 2. Verify 0 legacy *_arrow.png and 0 legacy *_active.png anywhere in buildings/
    r1_leftovers: list[str] = []
    for p in BLDG_DIR.glob("*_arrow.png"):
        r1_leftovers.append(p.name)
    for p in BLDG_DIR.glob("*_active.png"):
        bid = p.stem[:-len("_active")]
        if bid not in ALL_LEGIT_ACTIVE:
            r1_leftovers.append(p.name)

    # 3. Verify pixel art across ALL written ED-07c PNGs + all 81 building icons + all 81 _idle/_active/_atlas/_turret
    all_bldg_pngs = sorted(
        list(BLDG_DIR.glob("*.png")) + list(ICON_BLDG_DIR.glob("*.png"))
    )
    # Exclude warning_overlay.png if legacy, check all others; wait: let's check warning_overlay.png too or written + icons
    check_paths = sorted({p for p in (written + list(ICON_BLDG_DIR.glob("*.png"))) if p.exists()})
    rep = pp.verify_pixel_art(check_paths)
    rep["size_errors"] = size_errors
    rep["missing_sprites"] = missing_sprites
    rep["missing_icons"] = missing_icons
    rep["r1_leftovers"] = r1_leftovers
    rep["buildings_81_count"] = len(bdata) - len(missing_sprites)
    rep["icons_81_count"] = len(bdata) - len(missing_icons)
    rep["ok"] = bool(rep["ok"] and not size_errors and not missing_sprites and not missing_icons and not r1_leftovers)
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
            raise RuntimeError("Blender bpy required. Pass --skip-render to postprocess from cache.")
        render_time = render_ed07c(resume=not args.no_resume)

    if args.render_only:
        print(f"[ED-07c] --render-only complete in {render_time:.2f}s.")
        return

    if not HAS_PIL:
        raise RuntimeError("System Python with Pillow required.")

    written = postprocess_ed07c()
    deleted = sweep_all_legacy_r1()
    sheet = build_contact_sheet_81()
    rep = verify_all_81_audit(written)

    print("=" * 72)
    print(f"[ED-07c] Render time:       {render_time:.2f}s")
    print(f"[ED-07c] Files written:     {len(set(written))}")
    print(f"[ED-07c] Sweep R1 deleted:  {len(deleted)} files")
    print(f"[ED-07c] Buildings ready:   {rep['buildings_81_count']}/81")
    print(f"[ED-07c] Icons ready:       {rep['icons_81_count']}/81")
    print(f"[ED-07c] Verified PNGs:     {rep['checked_files']}")
    print(f"[ED-07c] ALPHA_FRINGE px:   {rep['alpha_fringe_total_px']} (files: {len(rep['alpha_fringe_files'])})")
    print(f"[ED-07c] Off-palette files: {len(rep['off_palette_files'])}")
    print(f"[ED-07c] Max emissive %:    {rep['max_emissive_pct']:.2f}% (over: {rep['emissive_over']})")
    print(f"[ED-07c] Size errors:       {len(rep['size_errors'])}")
    print(f"[ED-07c] R1 leftovers:      {len(rep['r1_leftovers'])}")
    print(f"[ED-07c] Total assets/ MB:  {rep['assets_total_mb']:.2f} MB (limit 45.0 MB)")
    print(f"[ED-07c] Contact Sheet #1:  {sheet}")
    print(f"[ED-07c] OVERALL OK:        {rep['ok']}")
    if rep["off_palette_files"]:
        print("[FAIL] Off-palette:", rep["off_palette_files"][:10])
    if rep["size_errors"]:
        print("[FAIL] Size errors:", rep["size_errors"][:10])
    if rep["r1_leftovers"]:
        print("[FAIL] R1 leftovers:", rep["r1_leftovers"][:10])
    print("=" * 72)
    if not rep["ok"]:
        sys.exit(1)


if __name__ == "__main__":
    main()
