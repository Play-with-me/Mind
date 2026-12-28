"""
ED-07a Wave 2 Batch 1 Driver: 17 Buildings (K2..K9 Extraction + D1..D8 Power).

Sizes (64 px/tile, 57-color Earthy palette, Bayer 4x4, Anuken 1px outline, 0 ALPHA_FRINGE, <= 5% emissive):
  - K2..K7: 128x128 (_idle, _top, _emissive)
  - K8, K9: 192x192 (_idle, _top, _emissive)
  - D2a, D4: 64x64 (_idle, _emissive)
  - D1, D5: 128x128 (_idle, _active, _top, _emissive)
  - D2b, D3: 128x128 (_idle, _emissive)
  - D6, D7: 192x192 (_idle, _active, _top, _emissive)
  - D8: 256x256 (_idle, _active, _top, _emissive)

Usage:
  blender.exe -b -P tools/blender_forge/render_earthy_ed07a.py -- --all --render-only
  python tools/blender_forge/render_earthy_ed07a.py --skip-render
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

K_IDS = ("K2", "K3", "K4", "K5", "K6", "K7", "K8", "K9")
D_IDS = ("D1", "D2a", "D2b", "D3", "D4", "D5", "D6", "D7", "D8")
ALL_ED07A_IDS = K_IDS + D_IDS
KEEP_ACTIVE_ED07A = {"D1", "D5", "D6", "D7", "D8"}


# ---------------------------------------------------------------------------
# K2..K9 Extraction Builders
# ---------------------------------------------------------------------------
def build_k2(pal, col, base=True, top=True):
    """K2 (2x2, T0) Botanical Harvester — open timber-stone truss over forest floor + rotary sickle head."""
    if base:
        ek.silhouette_open_truss_frame("K2", 2, pal, col, tier=0, collar_radius=0.50, em_mat=pal["emissive_K"])
        for sgn in (-1, 1):
            cp.add_box(f"K2_Crate_{sgn}", (0.48, 0.20, 0.14), (0.0, sgn * 0.78, 0.30), pal["t0_timber"], bevel=0.012, col=col)
            cp.add_box(f"K2_Strap_{sgn}", (0.10, 0.22, 0.16), (0.0, sgn * 0.78, 0.30), pal["carbon_hex"], bevel=0.006, col=col)
    if top:
        cp.auger_drill_head("K2_Cutter", 0.44, (0.0, 0.0, 0.80), pal["t0_timber_dark"], pal["t2_brass"], pal["t0_timber"], blades=4, col=col)


def build_k3(pal, col, base=True, top=True):
    """K3 (2x2, T1) Mechanical Water Pump (no power) — open brick-iron frame + copper pipes + paddle wheel."""
    if base:
        ek.silhouette_open_truss_frame("K3", 2, pal, col, tier=1, collar_radius=0.50, em_mat=pal["emissive_coolant"])
        for sgn in (-1, 1):
            cp.add_cyl(f"K3_Pipe_{sgn}", 0.11, 0.11, 0.56, 12, (sgn * 0.68, 0.0, 0.30), pal["t1_copper"], bevel=0.008, rot_euler=(0, math.pi * 0.5, 0), col=col)
        cp.add_cyl("K3_Dome", 0.18, 0.14, 0.20, 12, (0.0, 0.74, 0.34), pal["t2_brass"], bevel=0.012, col=col)
    if top:
        cp.auger_drill_head("K3_Wheel", 0.45, (0.0, 0.0, 0.80), pal["t1_copper"], pal["t2_brass"], pal["t1_steel"], blades=6, col=col)


def build_k4(pal, col, base=True, top=True):
    """K4 (2x2, T1) Electric Drill — slate-steel truss + copper induction coils + carbide auger."""
    if base:
        ek.silhouette_open_truss_frame("K4", 2, pal, col, tier=1, collar_radius=0.54, em_mat=pal["emissive_amber"])
        for sgn in (-1, 1):
            cp.capacitor_cell_array(f"K4_Coil_{sgn}", 2, (sgn * 0.76, 0.0, 0.22), pal["t1_steel"], pal["t1_copper"], pal["emissive_amber"], radius=0.07, spacing=0.22, rot_z=math.pi * 0.5, col=col)
        cp.louver_cooling_bank("K4_Louver", 0.60, 0.22, (0.0, 0.76, 0.28), pal["t1_steel"], pal["t2_brass"], fins=5, col=col)
    if top:
        cp.auger_drill_head("K4_Auger", 0.48, (0.0, 0.0, 0.80), pal["t1_steel"], pal["t3_silver"], pal["t2_brass"], blades=4, col=col)


def build_k5(pal, col, base=True, top=True):
    """K5 (2x2, T1) Glasshouse & Algae Tank — timber-brass conservatory with algae glass basins."""
    if base:
        cp.chamfer_chassis("K5_Frame", 1.88, 0.28, (0.0, 0.0, 0.0), pal["t0_timber_dark"], pal["t0_timber"], pal["t2_brass"], chamfer_frac=0.14, col=col)
        # Twin recessed algae bio-tanks under slate glass
        for sgn in (-1, 1):
            cp.add_box(f"K5_Basin_{sgn}", (0.58, 1.24, 0.16), (sgn * 0.42, 0.0, 0.30), pal["algae_bright"], bevel=0.012, col=col)
            cp.add_box(f"K5_Glass_{sgn}", (0.52, 1.18, 0.04), (sgn * 0.42, 0.0, 0.40), pal["dark_glass"], bevel=0.004, col=col)
            cp.add_box(f"K5_Led_{sgn}", (0.08, 0.16, 0.025), (sgn * 0.42, -0.52, 0.43), pal["emissive_sage"], bevel=0.0, col=col)
        # Timber/brass conservatory roof mullions + central collar
        for y in (-0.35, 0.35):
            cp.add_box(f"K5_Mullion_{y}", (1.68, 0.08, 0.08), (0.0, y, 0.44), pal["t2_brass"], bevel=0.006, col=col)
        cp.add_ring("K5_Hub", 0.38, 0.24, 0.12, 16, (0.0, 0.0, 0.50), pal["t1_copper"], bevel=0.01, col=col)
    if top:
        cp.auger_drill_head("K5_Aerator", 0.34, (0.0, 0.0, 0.56), pal["t2_brass"], pal["t3_silver"], pal["algae_bright"], blades=4, col=col)


def build_k6(pal, col, base=True, top=True):
    """K6 (2x2, T1) Groundwater Well Pump — circular dressed stone well shaft + iron piston cam."""
    if base:
        ek.silhouette_open_truss_frame("K6", 2, pal, col, tier=1, collar_radius=0.52, em_mat=pal["emissive_coolant"])
        cp.add_ring("K6_WellCurb", 0.58, 0.38, 0.24, 16, (0.0, 0.0, 0.12), pal["t0_stone"], bevel=0.016, col=col)
        cp.add_cyl("K6_WaterCore", 0.36, 0.36, 0.08, 16, (0.0, 0.0, 0.06), pal["water_shallow"], bevel=0.0, col=col)
        cp.add_cyl("K6_OutPipe", 0.10, 0.10, 0.62, 10, (0.64, 0.0, 0.32), pal["t1_copper"], bevel=0.008, rot_euler=(0, math.pi * 0.5, 0), col=col)
    if top:
        cp.add_box("K6_CamBar", (0.72, 0.18, 0.12), (0.0, 0.0, 0.80), pal["t1_steel"], bevel=0.012, col=col)
        cp.add_cyl("K6_CamHub", 0.20, 0.18, 0.20, 12, (0.0, 0.0, 0.82), pal["t2_brass"], bevel=0.01, col=col)
        cp.add_cyl("K6_CamWeight", 0.12, 0.12, 0.16, 10, (0.28, 0.0, 0.84), pal["t1_copper"], bevel=0.008, col=col)


def build_k7(pal, col, base=True, top=True):
    """K7 (2x2, T2) Heat-Resistant Lava Pump — obsidian/charcoal armor + cooling fins + thermal core."""
    if base:
        ek.silhouette_open_truss_frame("K7", 2, pal, col, tier=2, collar_radius=0.54, em_mat=pal["emissive_crimson"])
        for sgn in (-1, 1):
            cp.louver_cooling_bank(f"K7_Fin_{sgn}", 0.66, 0.22, (0.0, sgn * 0.76, 0.30), pal["t2_steel"], pal["t1_copper"], fins=5, col=col)
        cp.add_ring("K7_LavaRing", 0.42, 0.34, 0.06, 16, (0.0, 0.0, 0.66), pal["emissive_crimson"], bevel=0.0, col=col)
    if top:
        cp.auger_drill_head("K7_Impeller", 0.46, (0.0, 0.0, 0.80), pal["obsidian_chitin"], pal["t1_copper"], pal["t2_brass"], blades=4, col=col)


def build_k8(pal, col, base=True, top=True):
    """K8 (3x3, T2) Oil & Gas Derrick — 3x3 open 4-leg truss + dual horizontal pressure tanks + kelly bit."""
    if base:
        ek.silhouette_open_truss_frame("K8", 3, pal, col, tier=2, collar_radius=0.72, em_mat=pal["emissive_amber"])
        for sgn in (-1, 1):
            cp.add_cyl(f"K8_Tank_{sgn}", 0.24, 0.24, 1.38, 14, (0.0, sgn * 1.12, 0.34), pal["t2_steel"], bevel=0.014, rot_euler=(0, math.pi * 0.5, 0), col=col)
            cp.add_ring(f"K8_BandA_{sgn}", 0.27, 0.23, 0.08, 14, (-0.36, sgn * 1.12, 0.34), pal["t2_brass"], bevel=0.006, rot_euler=(0, math.pi * 0.5, 0), col=col)
            cp.add_ring(f"K8_BandB_{sgn}", 0.27, 0.23, 0.08, 14, (0.36, sgn * 1.12, 0.34), pal["t2_brass"], bevel=0.006, rot_euler=(0, math.pi * 0.5, 0), col=col)
        cp.cryo_heatpipe_bundle("K8_Pipes", (-1.10, 0.0, 0.36), (-0.68, 0.0, 0.70), pal["t1_copper"], pal["t2_brass"], count=2, radius=0.045, col=col)
    if top:
        cp.auger_drill_head("K8_Kelly", 0.64, (0.0, 0.0, 0.80), pal["t2_steel"], pal["t2_brass"], pal["t3_silver"], blades=6, col=col)


def build_k9(pal, col, base=True, top=True):
    """K9 (3x3, T2) Industrial Super-Drill — massive 3x3 concrete/steel gantry + hydraulic rams + 6-blade auger."""
    if base:
        ek.silhouette_open_truss_frame("K9", 3, pal, col, tier=2, collar_radius=0.78, em_mat=pal["emissive_coolant"])
        for i in range(4):
            a = i * math.pi * 0.5
            ca, sa = math.cos(a), math.sin(a)
            cp.louver_cooling_bank(f"K9_Rad_{i}", 0.78, 0.26, (ca * 1.14, sa * 1.14, 0.30), pal["t2_concrete"], pal["t2_steel"], fins=6, rot_z=a + math.pi * 0.5, col=col)
    if top:
        cp.auger_drill_head("K9_Planetary", 0.70, (0.0, 0.0, 0.80), pal["t2_steel"], pal["t3_silver"], pal["t2_brass"], blades=6, col=col)


# ---------------------------------------------------------------------------
# D1..D8 Power Builders
# ---------------------------------------------------------------------------
def build_d1(pal, col, active=False, base=True, top=True):
    """D1 (2x2, T1) Steam Boiler — brick firebox + horizontal riveted drum + copper chimney + flywheel."""
    if base:
        cp.chamfer_chassis("D1_Base", 1.88, 0.30, (0.0, 0.0, 0.0), pal["carbon_hex"], pal["t1_brick"], pal["t2_brass"], chamfer_frac=0.14, col=col)
        # Firebox hearth on front-left
        cp.add_box("D1_Firebox", (0.76, 0.76, 0.38), (-0.42, -0.34, 0.46), pal["t1_brick_hi"], bevel=0.022, col=col)
        hearth_mat = pal["emissive_amber"] if active else pal["dark_glass"]
        cp.hex_grate_deck("D1_Grate", 0.48, 0.48, (-0.42, -0.34, 0.67), pal["t1_steel"], hearth_mat, bars=4, col=col)
        # Horizontal steam boiler drum on rear
        cp.add_cyl("D1_Boiler", 0.34, 0.34, 1.32, 16, (0.08, 0.40, 0.52), pal["t1_steel"], bevel=0.016, rot_euler=(0, math.pi * 0.5, 0), col=col)
        for sx in (-0.34, 0.34):
            cp.add_ring(f"D1_Band_{sx}", 0.37, 0.33, 0.07, 16, (0.08 + sx, 0.40, 0.52), pal["t2_brass"], bevel=0.006, rot_euler=(0, math.pi * 0.5, 0), col=col)
        # Copper smokestack + turbine cradle
        cp.add_cyl("D1_Stack", 0.16, 0.13, 0.42, 12, (-0.54, 0.46, 0.66), pal["t1_copper"], bevel=0.01, col=col)
        cp.add_ring("D1_TurbineSocket", 0.38, 0.24, 0.16, 16, (0.44, -0.32, 0.38), pal["t1_steel"], bevel=0.012, col=col)
        cp.add_box("D1_PilotLed", (0.08, 0.08, 0.03), (0.44, -0.70, 0.34), pal["emissive_amber"], bevel=0.0, col=col)
    if top:
        cp.auger_drill_head("D1_Flywheel", 0.34, (0.44, -0.32, 0.52), pal["t2_brass"], pal["t3_silver"], pal["t1_copper"], blades=5, col=col)


def build_d2a(pal, col):
    """D2a (1x1, T1, L2) Single Power Pole — compact iron footing + timber/steel mast + 2 brass insulators."""
    cp.chamfer_chassis("D2a_Foot", 0.66, 0.20, (0.0, 0.0, 0.0), pal["carbon_hex"], pal["t1_steel"], pal["t2_brass"], chamfer_frac=0.18, col=col)
    cp.add_cyl("D2a_Mast", 0.15, 0.12, 0.46, 10, (0.0, 0.0, 0.42), pal["t0_timber"], bevel=0.01, col=col)
    cp.add_box("D2a_Crossarm", (0.16, 0.72, 0.11), (0.0, 0.0, 0.62), pal["t1_steel"], bevel=0.012, col=col)
    for sgn in (-1, 1):
        cp.add_cyl(f"D2a_Ins_{sgn}", 0.09, 0.075, 0.12, 10, (0.0, sgn * 0.28, 0.72), pal["t2_brass"], bevel=0.008, col=col)
        cp.add_cyl(f"D2a_Tip_{sgn}", 0.045, 0.045, 0.04, 8, (0.0, sgn * 0.28, 0.79), pal["emissive_amber"], bevel=0.0, col=col)


def build_d2b(pal, col):
    """D2b (2x2, T1, L2) Long-Range Transmission Pylon — 4-leg lattice tower + 4 insulators + brass ring."""
    ek.silhouette_open_truss_frame("D2b", 2, pal, col, tier=1, collar_radius=0.46, em_mat=pal["emissive_amber"])
    cp.add_box("D2b_XArmA", (1.36, 0.16, 0.10), (0.0, 0.0, 0.84), pal["t1_steel"], bevel=0.01, rot_euler=(0, 0, math.pi * 0.25), col=col)
    cp.add_box("D2b_XArmB", (1.36, 0.16, 0.10), (0.0, 0.0, 0.84), pal["t1_steel"], bevel=0.01, rot_euler=(0, 0, -math.pi * 0.25), col=col)
    for i, (sx, sy) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1))):
        cp.add_cyl(f"D2b_Ins_{i}", 0.10, 0.08, 0.14, 10, (sx * 0.44, sy * 0.44, 0.92), pal["t2_brass"], bevel=0.008, col=col)
        cp.add_cyl(f"D2b_Tip_{i}", 0.045, 0.045, 0.04, 8, (sx * 0.44, sy * 0.44, 1.00), pal["emissive_amber"], bevel=0.0, col=col)
    cp.add_cyl("D2b_Beacon", 0.14, 0.10, 0.16, 12, (0.0, 0.0, 0.88), pal["t2_brass"], bevel=0.008, col=col)


def build_d3(pal, col):
    """D3 (2x2, T1) Battery / Capacitor Bank — 4 heavy cells + copper busbar bridge + charge ticks."""
    cp.chamfer_chassis("D3_Base", 1.88, 0.30, (0.0, 0.0, 0.0), pal["carbon_hex"], pal["t1_steel"], pal["t2_brass"], chamfer_frac=0.14, col=col)
    for row_sgn in (-1, 1):
        cp.capacitor_cell_array(f"D3_Cells_{row_sgn}", 3, (0.0, row_sgn * 0.44, 0.32), pal["t1_steel"], pal["t2_brass"], pal["emissive_sage"], radius=0.18, spacing=0.50, col=col)
    cp.add_box("D3_Busbar", (1.42, 0.22, 0.10), (0.0, 0.0, 0.60), pal["t1_copper"], bevel=0.012, col=col)
    cp.add_box("D3_Meter", (0.34, 0.18, 0.08), (0.0, 0.0, 0.66), pal["dark_glass"], bevel=0.006, col=col)
    cp.add_box("D3_MeterBar", (0.20, 0.05, 0.03), (0.0, 0.0, 0.705), pal["emissive_sage"], bevel=0.0, col=col)


def build_d4(pal, col):
    """D4 (1x1, T1, L2) Switch & One-Way Diode (faces East +X) — slate ceramic panel + directional brass busbar."""
    cp.chamfer_chassis("D4_Base", 0.84, 0.24, (0.0, 0.0, 0.0), pal["carbon_hex"], pal["t1_steel"], pal["t2_brass"], chamfer_frac=0.16, col=col)
    cp.add_box("D4_Cell", (0.64, 0.54, 0.10), (0.0, 0.0, 0.26), pal["t3_titan"], bevel=0.012, col=col)
    # Directional brass diode arrow pointing East (+X)
    cp.add_box("D4_Bar", (0.44, 0.12, 0.10), (-0.08, 0.0, 0.35), pal["t2_brass"], bevel=0.008, col=col)
    cp.add_cyl("D4_Cone", 0.17, 0.03, 0.26, 4, (0.18, 0.0, 0.36), pal["t2_brass"], bevel=0.008, rot_euler=(0, math.pi * 0.5, 0), col=col, smooth=False)
    cp.add_box("D4_Led", (0.08, 0.05, 0.03), (0.06, 0.0, 0.42), pal["emissive_amber"], bevel=0.0, col=col)


def build_d5(pal, col, active=False, base=True, top=True):
    """D5 (2x2, T1) Passive Wind/Solar Starter — flanking ceramic-slate solar hexes + wind rotor."""
    if base:
        cp.chamfer_chassis("D5_Base", 1.88, 0.26, (0.0, 0.0, 0.0), pal["carbon_hex"], pal["t0_timber"], pal["t2_brass"], chamfer_frac=0.16, col=col)
        for sgn in (-1, 1):
            cp.solar_hex_array(f"D5_Solar_{sgn}", 0.46, (sgn * 0.52, 0.0, 0.30), pal["t1_steel"], pal["t3_titan"], col=col)
        cp.add_cyl("D5_Tower", 0.26, 0.20, 0.38, 12, (0.0, 0.0, 0.44), pal["t1_steel"], bevel=0.012, col=col)
        ring_mat = pal["emissive_amber"] if active else pal["t2_brass"]
        cp.add_ring("D5_CoilRing", 0.28, 0.22, 0.06, 16, (0.0, 0.0, 0.62), ring_mat, bevel=0.0, col=col)
    if top:
        cp.auger_drill_head("D5_WindRotor", 0.52, (0.0, 0.0, 0.72), pal["t2_brass"], pal["titanium_ceramic"], pal["t1_copper"], blades=3, col=col)


def build_d6(pal, col, active=False, base=True, top=True):
    """D6 (3x3, T2) Geothermal Station — 3x3 concrete-steel base + radial steam pipes + thermal well + turbine."""
    if base:
        cp.chamfer_chassis("D6_Base", 2.84, 0.36, (0.0, 0.0, 0.0), pal["obsidian_chitin"], pal["t2_concrete"], pal["t2_brass"], chamfer_frac=0.16, col=col)
        for i in range(4):
            a = math.radians(45 + i * 90)
            ca, sa = math.cos(a), math.sin(a)
            cp.cryo_heatpipe_bundle(f"D6_Steam_{i}", (ca * 0.55, sa * 0.55, 0.50), (ca * 1.18, sa * 1.18, 0.26), pal["t1_copper"], pal["t2_steel"], count=2, radius=0.045, col=col)
        for sgn in (-1, 1):
            cp.louver_cooling_bank(f"D6_Cool_{sgn}", 1.12, 0.34, (0.0, sgn * 1.06, 0.42), pal["t2_steel"], pal["t3_silver"], fins=7, col=col)
        cp.add_ring("D6_WellRim", 0.66, 0.48, 0.22, 20, (0.0, 0.0, 0.46), pal["t2_steel"], bevel=0.015, col=col)
        core_mat = pal["emissive_amber"] if active else pal["dark_glass"]
        cp.add_ring("D6_CoreGlow", 0.46, 0.38, 0.06, 20, (0.0, 0.0, 0.48), core_mat, bevel=0.0, col=col)
    if top:
        cp.auger_drill_head("D6_Turbine", 0.54, (0.0, 0.0, 0.62), pal["t2_brass"], pal["t3_silver"], pal["t1_copper"], blades=6, col=col)


def build_d7(pal, col, active=False, base=True, top=True):
    """D7 (3x3, T2) Gas/Oil Turbine Generator — twin fuel drums + central combustion fan + exhaust manifold."""
    if base:
        cp.chamfer_chassis("D7_Base", 2.84, 0.36, (0.0, 0.0, 0.0), pal["obsidian_chitin"], pal["t2_steel"], pal["t2_brass"], chamfer_frac=0.14, col=col)
        for sgn in (-1, 1):
            cp.add_cyl(f"D7_Drum_{sgn}", 0.34, 0.34, 1.54, 16, (-0.72, sgn * 0.72, 0.58), pal["t2_concrete"], bevel=0.016, rot_euler=(0, math.pi * 0.5, 0), col=col)
            cp.add_ring(f"D7_DrumBand_{sgn}", 0.37, 0.33, 0.08, 16, (-0.72, sgn * 0.72, 0.58), pal["t2_brass"], bevel=0.006, rot_euler=(0, math.pi * 0.5, 0), col=col)
        comb_mat = pal["emissive_amber"] if active else pal["dark_glass"]
        cp.hex_grate_deck("D7_Exhaust", 0.62, 1.38, (0.86, 0.0, 0.44), pal["t2_steel"], comb_mat, bars=4, col=col)
        cp.add_ring("D7_TurbineRim", 0.58, 0.44, 0.22, 20, (0.14, 0.0, 0.50), pal["t1_copper"], bevel=0.014, col=col)
    if top:
        cp.auger_drill_head("D7_Fan", 0.46, (0.14, 0.0, 0.64), pal["t2_steel"], pal["t2_brass"], pal["t3_silver"], blades=8, col=col)


def build_d8(pal, col, active=False, base=True, top=True):
    """D8 (4x4, T3) Toroidal Energy-Core Reactor — titanium-silver octagonal citadel + cryo pipes + toroidal core."""
    if base:
        ek.silhouette_octagonal_fortress("D8", 3.84, 0.52, pal, col, tier=3, socket_radius=0.0, corner_pylons=True, em_mat=pal["emissive_coolant"])
        for i in range(4):
            a = i * math.pi * 0.5
            ca, sa = math.cos(a), math.sin(a)
            cp.louver_cooling_bank(f"D8_Rad_{i}", 1.18, 0.34, (ca * 1.44, sa * 1.44, 0.56), pal["t3_titan"], pal["t3_silver"], fins=7, rot_z=a + math.pi * 0.5, col=col)
            a2 = a + math.pi * 0.25
            cp.cryo_heatpipe_bundle(f"D8_Cryo_{i}", (math.cos(a2) * 0.88, math.sin(a2) * 0.88, 0.72), (math.cos(a2) * 1.42, math.sin(a2) * 1.42, 0.56), pal["t3_silver"], pal["t2_brass"], count=3, radius=0.04, col=col)
        cp.add_ring("D8_WellWall", 0.94, 0.74, 0.36, 24, (0.0, 0.0, 0.68), pal["t3_titan"], bevel=0.022, col=col)
        cp.add_cyl("D8_WellGlass", 0.72, 0.72, 0.16, 24, (0.0, 0.0, 0.58), pal["dark_glass"], bevel=0.008, col=col)
        tor_mat = pal["emissive_brass"] if active else pal["t3_coolant_glass"]
        cp.toroidal_reactor_coil("D8_Torus", 0.52, 0.10, (0.0, 0.0, 0.74), pal["t2_brass"], tor_mat, clamps=8, col=col)
    if top:
        cp.add_ring("D8Top_Gyro", 0.76, 0.64, 0.10, 24, (0.0, 0.0, 0.96), pal["t3_silver"], bevel=0.012, col=col)
        for i in range(4):
            a = i * math.pi * 0.5
            ca, sa = math.cos(a), math.sin(a)
            cp.add_box(f"D8Top_Arm_{i}", (0.26, 0.12, 0.10), (ca * 0.68, sa * 0.68, 0.98), pal["t2_brass"], bevel=0.01, rot_euler=(0, 0, a), col=col)


# ---------------------------------------------------------------------------
# Render, Postprocess, Trap R1 Cleanup & Verification
# ---------------------------------------------------------------------------
def render_ed07a(*, resume: bool = True) -> float:
    t0 = time.perf_counter()
    sess = ek.EarthyRenderSession(resume=resume, samples_default=44)

    # Extraction K2..K9
    k_specs = [
        ("K2", 2, build_k2, True),
        ("K3", 2, build_k3, True),
        ("K4", 2, build_k4, True),
        ("K5", 2, build_k5, True),
        ("K6", 2, build_k6, True),
        ("K7", 2, build_k7, True),
        ("K8", 3, build_k8, True),
        ("K9", 3, build_k9, True),
    ]
    for bid, sz, fn, has_em in k_specs:
        res = sz * 192
        ls = 0.9 + (sz - 2) * 0.3
        sess.run_job(f"{bid}_idle", res, float(sz), lambda p, c, f=fn: f(p, c, True, False), samples=48, emissive=has_em, light_scale=ls)
        sess.run_job(f"{bid}_top", res, float(sz), lambda p, c, f=fn: f(p, c, False, True), samples=40, light_scale=ls)

    # Power D1..D8
    sess.run_job("D1_idle", 384, 2.0, lambda p, c: build_d1(p, c, False, True, False), samples=48, light_scale=1.0)
    sess.run_job("D1_active", 384, 2.0, lambda p, c: build_d1(p, c, True, True, False), samples=52, emissive=True, light_scale=1.0,
                 glow_lights=[("D1Fire", (-0.42, -0.34, 0.85), (0.96, 0.65, 0.25), 16.0, 0.25)])
    sess.run_job("D1_top", 384, 2.0, lambda p, c: build_d1(p, c, False, False, True), samples=40, light_scale=1.0)

    sess.run_job("D2a_idle", 192, 1.0, build_d2a, samples=44, emissive=True, light_scale=0.8)
    sess.run_job("D2b_idle", 384, 2.0, build_d2b, samples=48, emissive=True, light_scale=1.0)
    sess.run_job("D3_idle", 384, 2.0, build_d3, samples=48, emissive=True, light_scale=1.0)
    sess.run_job("D4_idle", 192, 1.0, build_d4, samples=44, emissive=True, light_scale=0.8)

    sess.run_job("D5_idle", 384, 2.0, lambda p, c: build_d5(p, c, False, True, False), samples=48, light_scale=1.0)
    sess.run_job("D5_active", 384, 2.0, lambda p, c: build_d5(p, c, True, True, False), samples=52, emissive=True, light_scale=1.0)
    sess.run_job("D5_top", 384, 2.0, lambda p, c: build_d5(p, c, False, False, True), samples=40, light_scale=1.0)

    sess.run_job("D6_idle", 576, 3.0, lambda p, c: build_d6(p, c, False, True, False), samples=52, light_scale=1.2)
    sess.run_job("D6_active", 576, 3.0, lambda p, c: build_d6(p, c, True, True, False), samples=56, emissive=True, light_scale=1.2)
    sess.run_job("D6_top", 576, 3.0, lambda p, c: build_d6(p, c, False, False, True), samples=44, light_scale=1.2)

    sess.run_job("D7_idle", 576, 3.0, lambda p, c: build_d7(p, c, False, True, False), samples=52, light_scale=1.2)
    sess.run_job("D7_active", 576, 3.0, lambda p, c: build_d7(p, c, True, True, False), samples=56, emissive=True, light_scale=1.2)
    sess.run_job("D7_top", 576, 3.0, lambda p, c: build_d7(p, c, False, False, True), samples=44, light_scale=1.2)

    sess.run_job("D8_idle", 768, 4.0, lambda p, c: build_d8(p, c, False, True, False), samples=56, light_scale=1.4)
    sess.run_job("D8_active", 768, 4.0, lambda p, c: build_d8(p, c, True, True, False), samples=64, emissive=True, light_scale=1.4,
                 glow_lights=[("D8Glow", (0.0, 0.0, 1.05), (0.95, 0.80, 0.45), 22.0, 0.42)])
    sess.run_job("D8_top", 768, 4.0, lambda p, c: build_d8(p, c, False, False, True), samples=44, light_scale=1.4)

    elapsed = time.perf_counter() - t0
    print(f"[ED-07a] Blender render stage finished via {sess.backend} in {elapsed:.2f}s")
    return elapsed


def postprocess_ed07a() -> list[Path]:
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

    # K2..K9
    k_meta = [
        ("K2", 128, "K2_idle_emissive", "#F0C05A"),
        ("K3", 128, "K3_idle_emissive", "#91B3BE"),
        ("K4", 128, "K4_idle_emissive", "#F0C05A"),
        ("K5", 128, "K5_idle_emissive", "#6B9E68"),
        ("K6", 128, "K6_idle_emissive", "#91B3BE"),
        ("K7", 128, "K7_idle_emissive", "#C95B4E"),
        ("K8", 192, "K8_idle_emissive", "#F0C05A"),
        ("K9", 192, "K9_idle_emissive", "#91B3BE"),
    ]
    for bid, sz, em_raw, em_tint in k_meta:
        save_sprite(f"{bid}_idle", f"{bid}_idle.png", sz, emissive_name=em_raw, em_dst=f"{bid}_emissive.png" if em_raw else None, em_tint=em_tint)
        save_sprite(f"{bid}_top", f"{bid}_top.png", sz, dither=0.10)

    # D1..D8
    save_sprite("D1_idle", "D1_idle.png", 128)
    save_sprite("D1_active", "D1_active.png", 128, emissive_name="D1_active_emissive", em_dst="D1_emissive.png", em_tint="#F0C05A")
    save_sprite("D1_top", "D1_top.png", 128, dither=0.10)

    save_sprite("D2a_idle", "D2a_idle.png", 64, emissive_name="D2a_idle_emissive", em_dst="D2a_emissive.png", em_tint="#F0C05A", dither=0.10)
    save_sprite("D2b_idle", "D2b_idle.png", 128, emissive_name="D2b_idle_emissive", em_dst="D2b_emissive.png", em_tint="#F0C05A")
    save_sprite("D3_idle", "D3_idle.png", 128, emissive_name="D3_idle_emissive", em_dst="D3_emissive.png", em_tint="#6B9E68")
    save_sprite("D4_idle", "D4_idle.png", 64, emissive_name="D4_idle_emissive", em_dst="D4_emissive.png", em_tint="#F0C05A", dither=0.10)

    save_sprite("D5_idle", "D5_idle.png", 128)
    save_sprite("D5_active", "D5_active.png", 128, emissive_name="D5_active_emissive", em_dst="D5_emissive.png", em_tint="#F0C05A")
    save_sprite("D5_top", "D5_top.png", 128, dither=0.10)

    save_sprite("D6_idle", "D6_idle.png", 192)
    save_sprite("D6_active", "D6_active.png", 192, emissive_name="D6_active_emissive", em_dst="D6_emissive.png", em_tint="#F0C05A")
    save_sprite("D6_top", "D6_top.png", 192, dither=0.10)

    save_sprite("D7_idle", "D7_idle.png", 192)
    save_sprite("D7_active", "D7_active.png", 192, emissive_name="D7_active_emissive", em_dst="D7_emissive.png", em_tint="#F0C05A")
    save_sprite("D7_top", "D7_top.png", 192, dither=0.10)

    save_sprite("D8_idle", "D8_idle.png", 256)
    save_sprite("D8_active", "D8_active.png", 256, emissive_name="D8_active_emissive", em_dst="D8_emissive.png", em_tint="#EBD296")
    save_sprite("D8_top", "D8_top.png", 256, dither=0.10)

    return written


def cleanup_trap_r1_ed07a() -> list[str]:
    deleted: list[str] = []

    def _rm(p: Path) -> None:
        if p.exists():
            p.unlink()
            deleted.append(str(p.relative_to(Path(r"c:\MInd"))))
        imp = p.with_name(p.name + ".import")
        if imp.exists():
            imp.unlink()
            deleted.append(str(imp.relative_to(Path(r"c:\MInd"))))

    for bid in ALL_ED07A_IDS:
        _rm(BLDG_DIR / f"{bid}_arrow.png")
        if bid not in KEEP_ACTIVE_ED07A:
            _rm(BLDG_DIR / f"{bid}_active.png")
    return deleted


def build_ed07a_preview() -> Path:
    sheet = Image.new("RGBA", (1440, 880), (*ep._hex_to_rgb("#1D2126"), 255))

    def paste_combo(bid: str, x: int, y: int, use_active: bool = False) -> None:
        base_f = BLDG_DIR / f"{bid}_{'active' if use_active else 'idle'}.png"
        if base_f.exists():
            sheet.alpha_composite(Image.open(base_f).convert("RGBA"), (x, y))
        top_f = BLDG_DIR / f"{bid}_top.png"
        if top_f.exists():
            sheet.alpha_composite(Image.open(top_f).convert("RGBA"), (x, y))

    # Row 1: K2..K7 (128x128)
    for i, bid in enumerate(("K2", "K3", "K4", "K5", "K6", "K7")):
        paste_combo(bid, 24 + i * 144, 24)
    # K8, K9 (192x192)
    paste_combo("K8", 920, 24)
    paste_combo("K9", 1136, 24)

    # Row 2: D2a, D4 (64), D1, D2b, D3, D5 (128)
    paste_combo("D2a", 24, 240)
    paste_combo("D4", 104, 240)
    paste_combo("D1", 192, 240, use_active=True)
    paste_combo("D2b", 336, 240)
    paste_combo("D3", 480, 240)
    paste_combo("D5", 624, 240, use_active=True)

    # Row 3: D6 (192), D7 (192), D8 (256)
    paste_combo("D6", 24, 420, use_active=True)
    paste_combo("D7", 240, 420, use_active=True)
    paste_combo("D8", 464, 420, use_active=True)

    out = CACHE_DIR / "ed07a_preview.png"
    sheet.save(out, format="PNG", optimize=True)
    return out


def verify_ed07a(written: list[Path]) -> dict:
    expected_sz = {
        "K2": 128, "K3": 128, "K4": 128, "K5": 128, "K6": 128, "K7": 128, "K8": 192, "K9": 192,
        "D1": 128, "D2a": 64, "D2b": 128, "D3": 128, "D4": 64, "D5": 128, "D6": 192, "D7": 192, "D8": 256,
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
    for bid in ALL_ED07A_IDS:
        if (BLDG_DIR / f"{bid}_arrow.png").exists():
            r1_leftovers.append(f"{bid}_arrow.png")
        if bid not in KEEP_ACTIVE_ED07A and (BLDG_DIR / f"{bid}_active.png").exists():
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
        render_time = render_ed07a(resume=not args.no_resume)

    if args.render_only:
        print(f"[ED-07a] --render-only complete in {render_time:.2f}s.")
        return

    if not HAS_PIL:
        raise RuntimeError("System Python with Pillow required for postprocessing.")

    written = postprocess_ed07a()
    deleted = cleanup_trap_r1_ed07a()
    preview = build_ed07a_preview()
    rep = verify_ed07a(written)

    print("=" * 72)
    print(f"[ED-07a] Render time:       {render_time:.2f}s")
    print(f"[ED-07a] Files written:     {len(set(written))}")
    print(f"[ED-07a] Trap R1 deleted:   {len(deleted)} files")
    print(f"[ED-07a] Verified PNGs:     {rep['checked_files']}")
    print(f"[ED-07a] ALPHA_FRINGE px:   {rep['alpha_fringe_total_px']} (files: {len(rep['alpha_fringe_files'])})")
    print(f"[ED-07a] Off-palette files: {len(rep['off_palette_files'])}")
    print(f"[ED-07a] Max emissive %:    {rep['max_emissive_pct']:.2f}% (over: {rep['emissive_over']})")
    print(f"[ED-07a] Size errors:       {len(rep['size_errors'])}")
    print(f"[ED-07a] R1 leftovers:      {len(rep['r1_leftovers'])}")
    print(f"[ED-07a] Total assets/ MB:  {rep['assets_total_mb']:.2f} MB (limit 45.0 MB)")
    print(f"[ED-07a] Preview sheet:     {preview}")
    print(f"[ED-07a] OVERALL OK:        {rep['ok']}")
    print("=" * 72)
    if not rep["ok"]:
        print("Errors:", rep)
        sys.exit(1)


if __name__ == "__main__":
    main()
