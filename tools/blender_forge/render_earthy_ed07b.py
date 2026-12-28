"""
ED-07b Wave 2 Batch 2 Driver: 15 Manufacturing Buildings (M2..M16).

Sizes (64 px/tile, 57-color Earthy palette, Bayer 4x4, Anuken 1px outline, 0 ALPHA_FRINGE, <= 5% emissive):
  - 2x2 (128x128): M2, M3, M5, M6, M7, M9, M10, M11, M12
  - 3x3 (192x192): M4, M8, M13, M14, M15, M16

Usage:
  blender.exe -b -P tools/blender_forge/render_earthy_ed07b.py -- --all --render-only
  python tools/blender_forge/render_earthy_ed07b.py --skip-render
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
    import cyber_parts as cp
    import earthy_kitbash as ek
    HAS_BPY = True
except ImportError:
    bpy = None
    cp = None
    ek = None
    HAS_BPY = False

try:
    from PIL import Image
    import postprocess_pixel as pp
    HAS_PIL = True
except ImportError:
    Image = None
    pp = None
    HAS_PIL = False

import earthy_palette as ep


ASSETS_DIR = Path(r"c:\MInd\assets")
CACHE_DIR = Path(SCRIPT_DIR) / "_cache_earthy"
BLDG_DIR = ASSETS_DIR / "sprites" / "buildings"

M_ED07B_IDS = (
    "M2", "M3", "M4", "M5", "M6", "M7", "M8", "M9",
    "M10", "M11", "M12", "M13", "M14", "M15", "M16",
)
KEEP_ACTIVE_ED07B = {"M3", "M5", "M7", "M8", "M12", "M13", "M14", "M15", "M16"}


# ---------------------------------------------------------------------------
# M2..M16 Builders
# ---------------------------------------------------------------------------
def build_m2(pal, col, base=True, top=True):
    """M2 (2x2, T0) Crusher & Rough Mill — timber/stone chassis + exposed twin iron crushing rollers + hopper."""
    if base:
        ek.silhouette_chamfered_box_bay("M2", 1.88, 0.30, pal, col, tier=0, has_louver=False, dock_dirs=(0.0, math.pi))
        cp.add_box("M2_Hopper", (0.76, 1.18, 0.32), (-0.36, 0.0, 0.44), pal["t0_stone"], bevel=0.02, taper_top=1.10, col=col)
        cp.add_box("M2_Well", (0.58, 0.96, 0.16), (-0.36, 0.0, 0.56), pal["carbon_hex"], bevel=0.008, col=col)
        for sgn in (-1, 1):
            cp.add_cyl(f"M2_Roller_{sgn}", 0.16, 0.16, 0.84, 12, (-0.36 + sgn * 0.17, 0.0, 0.62), pal["t1_steel"], bevel=0.01, rot_euler=(math.pi * 0.5, 0, 0), col=col)
        cp.add_ring("M2_GearBase", 0.38, 0.22, 0.14, 12, (0.42, 0.0, 0.36), pal["t0_timber"], bevel=0.01, col=col)
        cp.add_box("M2_Lamp", (0.08, 0.08, 0.03), (0.42, -0.64, 0.32), pal["emissive_K"], bevel=0.0, col=col)
    if top:
        cp.auger_drill_head("M2_Flywheel", 0.34, (0.42, 0.0, 0.50), pal["t2_brass"], pal["t1_steel"], pal["t0_timber"], blades=4, col=col)


def build_m3(pal, col, active=False):
    """M3 (2x2, T1) Alloy Blast Furnace — brick/steel tall crucible stack + air-blast tuyeres + glowing slag bay."""
    ek.silhouette_chamfered_box_bay("M3", 1.88, 0.34, pal, col, tier=1, has_louver=True, dock_dirs=(0.0, math.pi))
    cp.distillation_silo_tower("M3_BlastStack", 0.44, 0.72, (-0.28, 0.16, 0.34), pal["t1_brick"], pal["t1_steel"], col=col)
    cp.cryo_heatpipe_bundle("M3_Tuyere", (-0.64, -0.48, 0.42), (-0.36, -0.10, 0.64), pal["t1_copper"], pal["t2_brass"], count=2, radius=0.04, col=col)
    hearth_mat = pal["emissive_M"] if active else pal["dark_glass"]
    cp.add_box("M3_SlagFrame", (0.64, 0.64, 0.22), (0.36, -0.22, 0.42), pal["t1_steel"], bevel=0.014, col=col)
    cp.hex_grate_deck("M3_SlagPit", 0.48, 0.48, (0.36, -0.22, 0.54), pal["carbon_hex"], hearth_mat, bars=4, col=col)


def build_m4(pal, col, base=True, top=True):
    """M4 (3x3, T1) Concrete Batch Mixer — brick/steel frame + dual aggregate silos + rotating central drum."""
    if base:
        ek.silhouette_chamfered_box_bay("M4", 2.84, 0.36, pal, col, tier=1, has_louver=True, dock_dirs=(0.0, math.pi))
        for sgn in (-1, 1):
            cp.distillation_silo_tower(f"M4_Silo_{sgn}", 0.38, 0.56, (-0.78, sgn * 0.76, 0.36), pal["t2_concrete"], pal["t1_brick"], col=col)
        cp.add_ring("M4_MixerRim", 0.76, 0.54, 0.22, 20, (0.20, 0.0, 0.46), pal["t1_steel"], bevel=0.016, col=col)
        cp.add_cyl("M4_MixerFloor", 0.52, 0.52, 0.08, 16, (0.20, 0.0, 0.40), pal["t2_concrete"], bevel=0.0, col=col)
        cp.add_box("M4_Led", (0.12, 0.08, 0.03), (0.88, -0.88, 0.40), pal["emissive_K"], bevel=0.0, col=col)
    if top:
        cp.auger_drill_head("M4_Paddles", 0.52, (0.20, 0.0, 0.60), pal["t1_copper"], pal["t2_brass"], pal["t1_steel"], blades=4, col=col)


def build_m5(pal, col, active=False):
    """M5 (2x2, T1) Chemical & Electrolysis Vat — twin glass reaction basins + copper electrode bridge."""
    ek.silhouette_chamfered_box_bay("M5", 1.88, 0.30, pal, col, tier=1, has_louver=False, dock_dirs=(0.0, math.pi))
    bath_mat = pal["emissive_coolant"] if active else pal["t3_coolant_glass"]
    for sgn in (-1, 1):
        cp.add_box(f"M5_VatRim_{sgn}", (0.64, 1.18, 0.24), (sgn * 0.42, 0.0, 0.38), pal["t1_steel"], bevel=0.014, col=col)
        cp.add_box(f"M5_Bath_{sgn}", (0.46, 0.98, 0.14), (sgn * 0.42, 0.0, 0.44), pal["dark_glass"], bevel=0.004, col=col)
        cp.add_box(f"M5_Cathode_{sgn}", (0.10, 0.72, 0.06), (sgn * 0.42, 0.0, 0.50), bath_mat, bevel=0.0, col=col)
    cp.add_box("M5_BusBridge", (1.28, 0.20, 0.10), (0.0, 0.0, 0.56), pal["t1_copper"], bevel=0.01, col=col)
    cp.add_cyl("M5_Dial", 0.12, 0.12, 0.10, 12, (0.0, -0.62, 0.38), pal["t2_brass"], bevel=0.006, col=col)


def build_m6(pal, col, base=True, top=True):
    """M6 (2x2, T1) Cryo Cooler Station — slate-blue heat exchanger coils + dual louver condensers + fan."""
    if base:
        ek.silhouette_chamfered_box_bay("M6", 1.88, 0.32, pal, col, tier=1, has_louver=False, dock_dirs=(0.0, math.pi))
        for sgn in (-1, 1):
            cp.louver_cooling_bank(f"M6_Cond_{sgn}", 1.24, 0.30, (0.0, sgn * 0.62, 0.38), pal["t3_titan"], pal["t3_silver"], fins=6, col=col)
        cp.add_ring("M6_FanShroud", 0.48, 0.36, 0.22, 18, (0.0, 0.0, 0.42), pal["t1_steel"], bevel=0.012, col=col)
        cp.add_ring("M6_ColdRing", 0.34, 0.28, 0.05, 18, (0.0, 0.0, 0.40), pal["emissive_coolant"], bevel=0.0, col=col)
    if top:
        cp.auger_drill_head("M6_Fan", 0.34, (0.0, 0.0, 0.54), pal["t3_titan"], pal["t3_silver"], pal["t2_brass"], blades=6, col=col)


def build_m7(pal, col, active=False):
    """M7 (2x2, T2) Silicon Arc Furnace — concrete/steel 3-electrode arc smelter with central glowing pot."""
    ek.silhouette_chamfered_box_bay("M7", 1.88, 0.36, pal, col, tier=2, has_louver=True, dock_dirs=(0.0, math.pi))
    cp.add_ring("M7_Crucible", 0.58, 0.38, 0.24, 16, (0.0, -0.06, 0.46), pal["t2_steel"], bevel=0.016, col=col)
    arc_mat = pal["emissive_amber"] if active else pal["dark_glass"]
    cp.add_cyl("M7_ArcPool", 0.36, 0.36, 0.10, 16, (0.0, -0.06, 0.44), arc_mat, bevel=0.0, col=col)
    # 3 radial graphite electrode clamps converging into crucible
    for i in range(3):
        a = (i / 3.0) * math.tau + math.pi * 0.16
        ca, sa = math.cos(a), math.sin(a)
        cp.add_box(f"M7_Arm_{i}", (0.44, 0.12, 0.10), (ca * 0.44, -0.06 + sa * 0.44, 0.60), pal["t2_concrete"], bevel=0.01, rot_euler=(0, 0, a), col=col)
        cp.add_cyl(f"M7_Elec_{i}", 0.08, 0.07, 0.20, 10, (ca * 0.24, -0.06 + sa * 0.24, 0.62), pal["obsidian_chitin"], bevel=0.006, col=col)


def build_m8(pal, col, active=False):
    """M8 (3x3, T2) Petrochemical Distillation Tower — 3 stepped fractionation columns + pipe bridges."""
    ek.silhouette_chamfered_box_bay("M8", 2.84, 0.36, pal, col, tier=2, has_louver=True, dock_dirs=(0.0, math.pi * 0.5, -math.pi * 0.5))
    # 3 distinct stepped cylindrical columns
    cp.distillation_silo_tower("M8_ColTall", 0.42, 1.05, (-0.54, 0.34, 0.36), pal["t2_steel"], pal["t2_brass"], col=col)
    cp.distillation_silo_tower("M8_ColMid", 0.36, 0.78, (0.48, 0.40, 0.36), pal["t2_concrete"], pal["t1_copper"], col=col)
    cp.distillation_silo_tower("M8_ColLow", 0.32, 0.54, (0.28, -0.52, 0.36), pal["t2_steel"], pal["anodized_C"], col=col)
    # Overhead pipe bridges linking columns
    cp.cryo_heatpipe_bundle("M8_BridgeA", (-0.34, 0.36, 0.96), (0.34, 0.40, 0.88), pal["t3_silver"], pal["t2_brass"], count=2, radius=0.04, col=col)
    cp.cryo_heatpipe_bundle("M8_BridgeB", (0.44, 0.20, 0.82), (0.30, -0.36, 0.72), pal["t1_copper"], pal["t2_steel"], count=2, radius=0.038, col=col)
    # Reboiler furnace indicator grate
    reb_mat = pal["emissive_amber"] if active else pal["dark_glass"]
    cp.hex_grate_deck("M8_Reboiler", 0.56, 0.56, (-0.52, -0.52, 0.44), pal["t2_steel"], reb_mat, bars=4, col=col)


def build_m9(pal, col):
    """M9 (2x2, T2) Biomass & Composite Autoclave — olive bio-vat + hydraulic press bridge + sight glass."""
    ek.silhouette_chamfered_box_bay("M9", 1.88, 0.32, pal, col, tier=2, has_louver=False, dock_dirs=(0.0, math.pi))
    cp.distillation_silo_tower("M9_BioVat", 0.42, 0.54, (-0.36, 0.0, 0.32), pal["anodized_T"], pal["t2_brass"], col=col)
    cp.add_box("M9_PressBed", (0.68, 0.98, 0.24), (0.40, 0.0, 0.40), pal["t2_concrete"], bevel=0.016, col=col)
    cp.hydraulic_strut_pair("M9_Ram", (0.40, -0.54, 0.48), (0.40, 0.54, 0.48), pal["t2_steel"], pal["t3_silver"], radius=0.045, spacing=0.14, col=col)
    cp.add_box("M9_Led", (0.10, 0.16, 0.03), (0.40, 0.0, 0.54), pal["emissive_sage"], bevel=0.0, col=col)


def build_m10(pal, col):
    """M10 (2x2, T2) Circuit Board Etcher — precision dark-glass PCB bed + brass twin-axis gantry + chemical tank."""
    ek.silhouette_chamfered_box_bay("M10", 1.88, 0.32, pal, col, tier=2, has_louver=True, dock_dirs=(0.0, math.pi))
    cp.add_box("M10_Bed", (0.98, 0.98, 0.14), (0.0, -0.10, 0.38), pal["t3_titan"], bevel=0.014, col=col)
    cp.add_box("M10_Glass", (0.76, 0.76, 0.05), (0.0, -0.10, 0.46), pal["dark_glass"], bevel=0.004, col=col)
    cp.add_box("M10_Gantry", (1.18, 0.16, 0.14), (0.0, -0.10, 0.54), pal["t2_brass"], bevel=0.012, col=col)
    cp.add_box("M10_Head", (0.22, 0.22, 0.12), (-0.12, -0.10, 0.58), pal["t3_silver"], bevel=0.008, col=col)
    cp.add_box("M10_Laser", (0.06, 0.06, 0.03), (-0.12, -0.10, 0.65), pal["emissive_sage"], bevel=0.0, col=col)


def build_m11(pal, col, base=True, top=True):
    """M11 (2x2, T2) Explosive Mixer — oxide-crimson armored blast walls + hazard trim + rotary bowl."""
    if base:
        ek.silhouette_chamfered_box_bay("M11", 1.88, 0.34, pal, col, tier=2, has_louver=False, dock_dirs=(0.0, math.pi))
        for sgn in (-1, 1):
            cp.add_box(f"M11_BlastWall_{sgn}", (1.32, 0.22, 0.28), (0.0, sgn * 0.62, 0.46), pal["anodized_W"], bevel=0.016, col=col)
        cp.add_box("M11_Hazard", (0.64, 0.18, 0.06), (0.0, -0.78, 0.34), pal["hazard_cyber"], bevel=0.006, col=col)
        cp.add_ring("M11_Bowl", 0.48, 0.34, 0.20, 16, (0.0, 0.0, 0.42), pal["t2_steel"], bevel=0.012, col=col)
        cp.add_box("M11_WarnLed", (0.08, 0.08, 0.03), (0.62, -0.62, 0.42), pal["emissive_crimson"], bevel=0.0, col=col)
    if top:
        cp.auger_drill_head("M11_Blades", 0.34, (0.0, 0.0, 0.54), pal["t2_brass"], pal["t1_copper"], pal["anodized_W"], blades=4, col=col)


def build_m12(pal, col, active=False, base=True, top=True):
    """M12 (2x2, T2) Cooling Tower — cylindrical concrete shroud + louver vents + rotating 6-blade fan."""
    if base:
        ek.silhouette_cylindrical_tank_tower("M12", 1.88, 0.68, 0.52, pal, col, tier=2, sight_glass=False, em_mat=pal["emissive_coolant"])
        cp.add_ring("M12_ShroudLip", 0.72, 0.52, 0.16, 20, (0.0, 0.0, 0.78), pal["t2_concrete"], bevel=0.016, col=col)
        mist_mat = pal["emissive_coolant"] if active else pal["dark_glass"]
        cp.add_ring("M12_MistRing", 0.50, 0.42, 0.05, 20, (0.0, 0.0, 0.72), mist_mat, bevel=0.0, col=col)
    if top:
        cp.auger_drill_head("M12_Fan", 0.48, (0.0, 0.0, 0.84), pal["t2_steel"], pal["t3_silver"], pal["t2_brass"], blades=6, col=col)


def build_m13(pal, col, active=False):
    """M13 (3x3, T3) Microchip Cleanroom Fab — titanium-silver chassis + cryo pipes + lithography lens."""
    ek.silhouette_chamfered_box_bay("M13", 2.84, 0.44, pal, col, tier=3, has_louver=True, dock_dirs=(0.0, math.pi))
    for i in range(4):
        a = math.radians(45 + i * 90)
        ca, sa = math.cos(a), math.sin(a)
        cp.cryo_heatpipe_bundle(f"M13_Cryo_{i}", (ca * 0.58, sa * 0.58, 0.62), (ca * 1.16, sa * 1.16, 0.44), pal["t3_silver"], pal["t2_brass"], count=2, radius=0.04, col=col)
    cp.add_ring("M13_LensRing", 0.68, 0.48, 0.22, 24, (0.0, -0.06, 0.56), pal["t3_silver"], bevel=0.016, col=col)
    cp.add_cyl("M13_Wafer", 0.46, 0.46, 0.12, 24, (0.0, -0.06, 0.52), pal["dark_glass"], bevel=0.004, col=col)
    em_m = pal["emissive_coolant"] if active else pal["t3_coolant_glass"]
    cp.add_ring("M13_Litho", 0.34, 0.26, 0.05, 24, (0.0, -0.06, 0.60), em_m, bevel=0.0, col=col)


def build_m14(pal, col, active=False):
    """M14 (3x3, T3) Super-Frame Structural Forge — 4 massive hydraulic stamping rams + X-truss weld pit."""
    ek.silhouette_chamfered_box_bay("M14", 2.84, 0.44, pal, col, tier=3, has_louver=True, dock_dirs=(0.0, math.pi))
    for i in range(4):
        a = math.radians(45 + i * 90)
        ca, sa = math.cos(a), math.sin(a)
        cp.add_box(f"M14_Press_{i}", (0.58, 0.58, 0.34), (ca * 0.88, sa * 0.88, 0.56), pal["t3_silver"], bevel=0.02, taper_top=0.86, rot_euler=(0, 0, a), col=col)
        cp.hydraulic_strut_pair(f"M14_Ram_{i}", (ca * 0.88, sa * 0.88, 0.66), (ca * 0.34, sa * 0.34, 0.58), pal["t3_titan"], pal["t2_brass"], radius=0.045, spacing=0.14, col=col)
    weld_mat = pal["emissive_amber"] if active else pal["dark_glass"]
    cp.hex_grate_deck("M14_WeldPit", 0.72, 0.72, (0.0, 0.0, 0.50), pal["t3_titan"], weld_mat, bars=5, col=col)


def build_m15(pal, col, active=False, base=True, top=True):
    """M15 (3x3, T3) Power-Core Synthesizer — 4 brass induction pylons + toroidal cradle + gimbal."""
    if base:
        ek.silhouette_octagonal_fortress("M15", 2.84, 0.46, pal, col, tier=3, socket_radius=0.0, corner_pylons=True, em_mat=pal["emissive_brass"])
        cp.add_ring("M15_Well", 0.82, 0.62, 0.28, 24, (0.0, 0.0, 0.56), pal["t3_titan"], bevel=0.018, col=col)
        tor_m = pal["emissive_brass"] if active else pal["t3_coolant_glass"]
        cp.toroidal_reactor_coil("M15_Coil", 0.48, 0.09, (0.0, 0.0, 0.64), pal["t2_brass"], tor_m, clamps=6, col=col)
    if top:
        cp.add_ring("M15_Gimbal", 0.68, 0.56, 0.09, 24, (0.0, 0.0, 0.82), pal["t3_silver"], bevel=0.01, col=col)
        for i in range(4):
            a = i * math.pi * 0.5
            cp.add_box(f"M15_Pin_{i}", (0.22, 0.10, 0.10), (math.cos(a) * 0.62, math.sin(a) * 0.62, 0.84), pal["t2_brass"], bevel=0.008, rot_euler=(0, 0, a), col=col)


def build_m16(pal, col, active=False):
    """M16 (3x3, T3) Heavy Ordnance Arsenal — oxide-crimson & titanium bunker + twin shell presses + loader."""
    ek.silhouette_chamfered_box_bay("M16", 2.84, 0.44, pal, col, tier=3, has_louver=True, dock_dirs=(0.0, math.pi))
    for sgn in (-1, 1):
        cp.add_box(f"M16_BlastArm_{sgn}", (1.96, 0.34, 0.28), (0.0, sgn * 0.84, 0.56), pal["anodized_W"], bevel=0.02, col=col)
        cp.vls_missile_pod(f"M16_Rack_{sgn}", (sgn * 0.66, 0.0, 0.44), pal["t3_titan"], pal["t2_brass"], rows=2, cols=2, col=col)
    cp.add_box("M16_Press", (0.72, 0.88, 0.28), (0.0, 0.0, 0.54), pal["t3_silver"], bevel=0.018, col=col)
    ind_m = pal["emissive_crimson"] if active else pal["dark_glass"]
    cp.add_box("M16_Strip", (0.42, 0.08, 0.04), (0.0, 0.0, 0.69), ind_m, bevel=0.0, col=col)


# ---------------------------------------------------------------------------
# Render, Postprocess, Trap R1 Cleanup & Verification
# ---------------------------------------------------------------------------
def render_ed07b(*, resume: bool = True) -> float:
    t0 = time.perf_counter()
    sess = ek.EarthyRenderSession(resume=resume, samples_default=44)

    # 2x2 non-active + top
    sess.run_job("M2_idle", 384, 2.0, lambda p, c: build_m2(p, c, True, False), samples=48, emissive=True, light_scale=1.0)
    sess.run_job("M2_top", 384, 2.0, lambda p, c: build_m2(p, c, False, True), samples=40, light_scale=1.0)

    sess.run_job("M3_idle", 384, 2.0, lambda p, c: build_m3(p, c, False), samples=48, light_scale=1.0)
    sess.run_job("M3_active", 384, 2.0, lambda p, c: build_m3(p, c, True), samples=52, emissive=True, light_scale=1.0,
                 glow_lights=[("M3Glow", (0.36, -0.22, 0.72), (0.96, 0.62, 0.25), 16.0, 0.24)])

    sess.run_job("M4_idle", 576, 3.0, lambda p, c: build_m4(p, c, True, False), samples=52, emissive=True, light_scale=1.2)
    sess.run_job("M4_top", 576, 3.0, lambda p, c: build_m4(p, c, False, True), samples=40, light_scale=1.2)

    sess.run_job("M5_idle", 384, 2.0, lambda p, c: build_m5(p, c, False), samples=48, light_scale=1.0)
    sess.run_job("M5_active", 384, 2.0, lambda p, c: build_m5(p, c, True), samples=52, emissive=True, light_scale=1.0)

    sess.run_job("M6_idle", 384, 2.0, lambda p, c: build_m6(p, c, True, False), samples=48, emissive=True, light_scale=1.0)
    sess.run_job("M6_top", 384, 2.0, lambda p, c: build_m6(p, c, False, True), samples=40, light_scale=1.0)

    sess.run_job("M7_idle", 384, 2.0, lambda p, c: build_m7(p, c, False), samples=48, light_scale=1.0)
    sess.run_job("M7_active", 384, 2.0, lambda p, c: build_m7(p, c, True), samples=52, emissive=True, light_scale=1.0)

    sess.run_job("M8_idle", 576, 3.0, lambda p, c: build_m8(p, c, False), samples=52, light_scale=1.2)
    sess.run_job("M8_active", 576, 3.0, lambda p, c: build_m8(p, c, True), samples=56, emissive=True, light_scale=1.2)

    sess.run_job("M9_idle", 384, 2.0, build_m9, samples=48, emissive=True, light_scale=1.0)
    sess.run_job("M10_idle", 384, 2.0, build_m10, samples=48, emissive=True, light_scale=1.0)

    sess.run_job("M11_idle", 384, 2.0, lambda p, c: build_m11(p, c, True, False), samples=48, emissive=True, light_scale=1.0)
    sess.run_job("M11_top", 384, 2.0, lambda p, c: build_m11(p, c, False, True), samples=40, light_scale=1.0)

    sess.run_job("M12_idle", 384, 2.0, lambda p, c: build_m12(p, c, False, True, False), samples=48, light_scale=1.0)
    sess.run_job("M12_active", 384, 2.0, lambda p, c: build_m12(p, c, True, True, False), samples=52, emissive=True, light_scale=1.0)
    sess.run_job("M12_top", 384, 2.0, lambda p, c: build_m12(p, c, False, False, True), samples=40, light_scale=1.0)

    sess.run_job("M13_idle", 576, 3.0, lambda p, c: build_m13(p, c, False), samples=52, light_scale=1.2)
    sess.run_job("M13_active", 576, 3.0, lambda p, c: build_m13(p, c, True), samples=56, emissive=True, light_scale=1.2)

    sess.run_job("M14_idle", 576, 3.0, lambda p, c: build_m14(p, c, False), samples=52, light_scale=1.2)
    sess.run_job("M14_active", 576, 3.0, lambda p, c: build_m14(p, c, True), samples=56, emissive=True, light_scale=1.2)

    sess.run_job("M15_idle", 576, 3.0, lambda p, c: build_m15(p, c, False, True, False), samples=52, light_scale=1.2)
    sess.run_job("M15_active", 576, 3.0, lambda p, c: build_m15(p, c, True, True, False), samples=56, emissive=True, light_scale=1.2)
    sess.run_job("M15_top", 576, 3.0, lambda p, c: build_m15(p, c, False, False, True), samples=40, light_scale=1.2)

    sess.run_job("M16_idle", 576, 3.0, lambda p, c: build_m16(p, c, False), samples=52, light_scale=1.2)
    sess.run_job("M16_active", 576, 3.0, lambda p, c: build_m16(p, c, True), samples=56, emissive=True, light_scale=1.2)

    elapsed = time.perf_counter() - t0
    print(f"[ED-07b] Blender render stage finished via {sess.backend} in {elapsed:.2f}s")
    return elapsed


def postprocess_ed07b() -> list[Path]:
    written: list[Path] = []

    def load(name: str):
        return Image.open(CACHE_DIR / f"{name}.png").convert("RGBA")

    def save_sprite(raw_name: str, dst_name: str, px_sz: int, *, emissive_name: str | None = None, em_dst: str | None = None, em_tint: str = "#F0C05A", dither: float = 0.14) -> None:
        base = pp.quantize_pixel_art(
            load(raw_name), (px_sz, px_sz),
            dither_strength=dither, outline=True, opaque_full=False,
            contrast=1.14, sat_boost=1.06,
        )
        written.append(pp.save_pixel_png(base, BLDG_DIR / dst_name))
        if emissive_name and em_dst and (CACHE_DIR / f"{emissive_name}.png").exists():
            em = pp.quantize_emissive_mask(load(emissive_name), base, (px_sz, px_sz), max_pct=4.4, luma_threshold=38, tint_hex=em_tint)
            written.append(pp.save_pixel_png(em, BLDG_DIR / em_dst))

    specs = [
        ("M2", 128, False, True, "#E68B3A"),
        ("M3", 128, True, False, "#F0C05A"),
        ("M4", 192, False, True, "#E68B3A"),
        ("M5", 128, True, False, "#91B3BE"),
        ("M6", 128, False, True, "#91B3BE"),
        ("M7", 128, True, False, "#F0C05A"),
        ("M8", 192, True, False, "#F0C05A"),
        ("M9", 128, False, False, "#6B9E68"),
        ("M10", 128, False, False, "#6B9E68"),
        ("M11", 128, False, True, "#C95B4E"),
        ("M12", 128, True, True, "#91B3BE"),
        ("M13", 192, True, False, "#91B3BE"),
        ("M14", 192, True, False, "#F0C05A"),
        ("M15", 192, True, True, "#EBD296"),
        ("M16", 192, True, False, "#C95B4E"),
    ]
    for bid, sz, has_act, has_top, em_tint in specs:
        if has_act:
            save_sprite(f"{bid}_idle", f"{bid}_idle.png", sz)
            save_sprite(f"{bid}_active", f"{bid}_active.png", sz, emissive_name=f"{bid}_active_emissive", em_dst=f"{bid}_emissive.png", em_tint=em_tint)
        else:
            save_sprite(f"{bid}_idle", f"{bid}_idle.png", sz, emissive_name=f"{bid}_idle_emissive", em_dst=f"{bid}_emissive.png", em_tint=em_tint)
        if has_top:
            save_sprite(f"{bid}_top", f"{bid}_top.png", sz, dither=0.10)

    return written


def cleanup_trap_r1_ed07b() -> list[str]:
    deleted: list[str] = []

    def _rm(p: Path) -> None:
        if p.exists():
            p.unlink()
            deleted.append(str(p.relative_to(Path(r"c:\MInd"))))
        imp = p.with_name(p.name + ".import")
        if imp.exists():
            imp.unlink()
            deleted.append(str(imp.relative_to(Path(r"c:\MInd"))))

    for bid in M_ED07B_IDS:
        _rm(BLDG_DIR / f"{bid}_arrow.png")
        if bid not in KEEP_ACTIVE_ED07B:
            _rm(BLDG_DIR / f"{bid}_active.png")
    return deleted


def build_ed07b_preview() -> Path:
    sheet = Image.new("RGBA", (1520, 740), (*ep._hex_to_rgb("#1D2126"), 255))

    def paste_combo(bid: str, x: int, y: int) -> None:
        act = BLDG_DIR / f"{bid}_active.png"
        idle = BLDG_DIR / f"{bid}_idle.png"
        base_f = act if act.exists() else idle
        if base_f.exists():
            sheet.alpha_composite(Image.open(base_f).convert("RGBA"), (x, y))
        top_f = BLDG_DIR / f"{bid}_top.png"
        if top_f.exists():
            sheet.alpha_composite(Image.open(top_f).convert("RGBA"), (x, y))

    # Row 1: 9x 2x2 (128x128)
    for i, bid in enumerate(("M2", "M3", "M5", "M6", "M7", "M9", "M10", "M11", "M12")):
        paste_combo(bid, 24 + i * 160, 24)
    # Row 2: 6x 3x3 (192x192)
    for i, bid in enumerate(("M4", "M8", "M13", "M14", "M15", "M16")):
        paste_combo(bid, 24 + i * 230, 220)

    out = CACHE_DIR / "ed07b_preview.png"
    sheet.save(out, format="PNG", optimize=True)
    return out


def verify_ed07b(written: list[Path]) -> dict:
    expected_sz = {
        "M2": 128, "M3": 128, "M4": 192, "M5": 128, "M6": 128, "M7": 128, "M8": 192, "M9": 128,
        "M10": 128, "M11": 128, "M12": 128, "M13": 192, "M14": 192, "M15": 192, "M16": 192,
    }
    size_errors: list[str] = []
    for p in written:
        bid = p.stem.split("_")[0]
        exp = expected_sz.get(bid)
        if exp is None:
            continue
        with Image.open(p) as im:
            if im.size != (exp, exp):
                size_errors.append(f"SIZE: {p.name} expected {(exp, exp)}, got {im.size}")

    r1_leftovers: list[str] = []
    for bid in M_ED07B_IDS:
        if (BLDG_DIR / f"{bid}_arrow.png").exists():
            r1_leftovers.append(f"{bid}_arrow.png")
        if bid not in KEEP_ACTIVE_ED07B and (BLDG_DIR / f"{bid}_active.png").exists():
            r1_leftovers.append(f"{bid}_active.png")

    rep = pp.verify_pixel_art(sorted({p for p in written if p.exists()}))
    rep["size_errors"] = size_errors
    rep["r1_leftovers"] = r1_leftovers
    rep["ok"] = bool(rep["ok"] and not size_errors and not r1_leftovers)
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
        render_time = render_ed07b(resume=not args.no_resume)

    if args.render_only:
        print(f"[ED-07b] --render-only complete in {render_time:.2f}s.")
        return

    if not HAS_PIL:
        raise RuntimeError("System Python with Pillow required for postprocessing.")

    written = postprocess_ed07b()
    deleted = cleanup_trap_r1_ed07b()
    preview = build_ed07b_preview()
    rep = verify_ed07b(written)

    print("=" * 72)
    print(f"[ED-07b] Render time:       {render_time:.2f}s")
    print(f"[ED-07b] Files written:     {len(set(written))}")
    print(f"[ED-07b] Trap R1 deleted:   {len(deleted)} files")
    print(f"[ED-07b] Verified PNGs:     {rep['checked_files']}")
    print(f"[ED-07b] ALPHA_FRINGE px:   {rep['alpha_fringe_total_px']} (files: {len(rep['alpha_fringe_files'])})")
    print(f"[ED-07b] Off-palette files: {len(rep['off_palette_files'])}")
    print(f"[ED-07b] Max emissive %:    {rep['max_emissive_pct']:.2f}% (over: {rep['emissive_over']})")
    print(f"[ED-07b] Size errors:       {len(rep['size_errors'])}")
    print(f"[ED-07b] R1 leftovers:      {len(rep['r1_leftovers'])}")
    print(f"[ED-07b] Total assets/ MB:  {rep['assets_total_mb']:.2f} MB (limit 45.0 MB)")
    print(f"[ED-07b] Preview sheet:     {preview}")
    print(f"[ED-07b] OVERALL OK:        {rep['ok']}")
    print("=" * 72)
    if not rep["ok"]:
        print("Errors:", rep)
        sys.exit(1)


if __name__ == "__main__":
    main()
