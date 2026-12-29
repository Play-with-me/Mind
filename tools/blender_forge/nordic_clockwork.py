"""
Nordic Slate & Copper Clockwork 3D Architectural Builders (v6.0).
Implements 6 distinct non-Mindustry silhouettes with clean cutout proportions
(0.42 <= opaque_fill_ratio <= 0.92), strong Tier 3/4 slate upper decks,
Brushed Copper (#C87654/#E8A080) & Aged Patina (#4E8E87/#83C2BA) accents.
"""
from __future__ import annotations

import math
import bpy
import cyber_parts as cp
import network_kits as nk


# ---------------------------------------------------------------------------
# Silhouette 1: C1 — Octagonal Vault + 4 Protruding Cardinal Ports (5x5)
# ---------------------------------------------------------------------------
def build_c1(pal: dict, col: bpy.types.Collection, include_base: bool = True, include_top: bool = True) -> None:
    if include_base:
        # Octagonal chamfered vault (smaller radius so 4 cardinal ports protrude cleanly!)
        cp.chamfer_chassis("C1_VaultBase", 3.92, 0.50, (0.0, 0.0, 0.0), pal["slate_1"], pal["slate_2"], pal["copper"], chamfer_frac=0.28, col=col)
        cp.chamfer_chassis("C1_VaultDeck", 3.24, 0.28, (0.0, 0.0, 0.48), pal["slate_3"], pal["slate_4"], pal["copper"], chamfer_frac=0.28, col=col)

        # 4 Protruding Cardinal Conveyor/Pipe Dock Wings (creates cross+octagon silhouette!)
        for i in range(4):
            a = i * math.pi * 0.5
            ca, sa = math.cos(a), math.sin(a)
            cp.add_box(f"C1_PortArm_{i}", (1.15, 0.92, 0.44), (ca * 1.92, sa * 1.92, 0.22), pal["slate_2"], bevel=0.03, taper_top=0.88, rot_euler=(0, 0, a), col=col)
            cp.add_box(f"C1_PortCap_{i}", (0.76, 0.78, 0.14), (ca * 1.88, sa * 1.88, 0.48), pal["slate_4"], bevel=0.02, rot_euler=(0, 0, a), col=col)
            cp.add_box(f"C1_PortCollar_{i}", (0.24, 0.84, 0.28), (ca * 2.34, sa * 2.34, 0.26), pal["copper"], bevel=0.015, rot_euler=(0, 0, a), col=col)
            cp.add_box(f"C1_PortMouth_{i}", (0.14, 0.52, 0.20), (ca * 2.40, sa * 2.40, 0.20), pal["blue_deep"], bevel=0.006, rot_euler=(0, 0, a), col=col)

        # 4 Diagonal Aged Patina Instrument Domes & Copper Conduit Struts
        for i in range(4):
            a = math.radians(45 + i * 90)
            ca, sa = math.cos(a), math.sin(a)
            cp.add_cyl(f"C1_Dome_{i}", 0.34, 0.24, 0.28, 12, (ca * 1.42, sa * 1.42, 0.76), pal["patina"], bevel=0.02, col=col)
            cp.add_ring(f"C1_DomeRing_{i}", 0.37, 0.28, 0.08, 12, (ca * 1.42, sa * 1.42, 0.78), pal["copper"], bevel=0.01, col=col)
            cp.add_box(f"C1_Led_{i}", (0.09, 0.20, 0.04), (ca * 1.66, sa * 1.66, 0.82), pal["emissive_C"], bevel=0.0, rot_euler=(0, 0, a), col=col)

        # Central recessed North Sea Blue Core Well + Brushed Copper Clockwork Bezel
        cp.add_ring("C1_CoreBezel", 1.08, 0.80, 0.26, 24, (0.0, 0.0, 0.80), pal["copper"], bevel=0.02, col=col)
        cp.add_cyl("C1_CoreGlass", 0.78, 0.78, 0.16, 24, (0.0, 0.0, 0.78), pal["blue_glass"], bevel=0.01, col=col)
        cp.add_ring("C1_CoreEm", 0.72, 0.64, 0.04, 24, (0.0, 0.0, 0.88), pal["emissive_coolant"], bevel=0.0, col=col)
        cp.add_cyl("C1_CoreIris", 0.24, 0.18, 0.12, 16, (0.0, 0.0, 0.86), pal["emissive_C"], bevel=0.0, col=col)

    if include_top:
        # Rotating Clockwork Escapement Ring + 4 Copper Counterweights
        cp.add_ring("C1Top_Ring", 0.88, 0.74, 0.10, 24, (0.0, 0.0, 1.06), pal["slate_4"], bevel=0.014, col=col)
        for i in range(4):
            a = i * math.pi * 0.5
            ca, sa = math.cos(a), math.sin(a)
            cp.add_box(f"C1Top_Tooth_{i}", (0.28, 0.14, 0.12), (ca * 0.84, sa * 0.84, 1.08), pal["copper"], bevel=0.012, rot_euler=(0, 0, a), col=col)
            cp.add_cyl(f"C1Top_Pin_{i}", 0.06, 0.06, 0.16, 10, (ca * 0.78, sa * 0.78, 1.10), pal["patina_hi"], bevel=0.006, col=col)


# ---------------------------------------------------------------------------
# Silhouette 2: K1, K2, K3 — Open 4-Leg Derrick (2x2, clear center bore)
# ---------------------------------------------------------------------------
def _open_derrick_legs(prefix: str, pal: dict, col: bpy.types.Collection, *, foot_mat, strut_mat, collar_mat, led_mat) -> None:
    for i, (sx, sy) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1))):
        px, py = sx * 0.74, sy * 0.74
        cp.add_box(f"{prefix}_Foot_{i}", (0.44, 0.44, 0.22), (px, py, 0.11), foot_mat, bevel=0.02, taper_top=0.86, col=col)
        cp.add_box(f"{prefix}_Cap_{i}", (0.34, 0.34, 0.10), (px, py, 0.26), pal["slate_4"], bevel=0.012, col=col)
        cp.add_box(f"{prefix}_Led_{i}", (0.07, 0.07, 0.03), (px + sx * 0.08, py + sy * 0.08, 0.32), led_mat, bevel=0.0, col=col)
        cp.hydraulic_strut_pair(f"{prefix}_Arm_{i}", (px * 0.86, py * 0.86, 0.24), (sx * 0.38, sy * 0.38, 0.74), strut_mat, pal["copper_hi"], radius=0.038, spacing=0.09, col=col)
    # Narrow perimeter tie-bars leaving huge open interior window!
    for sgn in (-1, 1):
        cp.add_box(f"{prefix}_TieX_{sgn}", (1.06, 0.12, 0.11), (0.0, sgn * 0.78, 0.19), pal["slate_3"], bevel=0.01, col=col)
        cp.add_box(f"{prefix}_TieY_{sgn}", (0.12, 1.06, 0.11), (sgn * 0.78, 0.0, 0.19), pal["slate_3"], bevel=0.01, col=col)
    cp.add_ring(f"{prefix}_Collar", 0.58, 0.40, 0.14, 20, (0.0, 0.0, 0.74), collar_mat, bevel=0.014, col=col)


def build_k1(pal: dict, col: bpy.types.Collection, include_base: bool = True, include_top: bool = True) -> None:
    if include_base:
        _open_derrick_legs("K1", pal, col, foot_mat=pal["slate_3"], strut_mat=pal["slate_3"], collar_mat=pal["copper_hi"], led_mat=pal["emissive_K"])
    if include_top:
        cp.auger_drill_head("K1_Auger", 0.44, (0.0, 0.0, 0.78), pal["slate_4"], pal["slate_4"], pal["copper_hi"], blades=4, col=col)


def build_k2(pal: dict, col: bpy.types.Collection, include_base: bool = True, include_top: bool = True) -> None:
    if include_base:
        _open_derrick_legs("K2", pal, col, foot_mat=pal["slate_3"], strut_mat=pal["patina"], collar_mat=pal["patina_hi"], led_mat=pal["emissive_sage"])
        for sgn in (-1, 1):
            cp.add_box(f"K2_Hopper_{sgn}", (0.46, 0.20, 0.16), (0.0, sgn * 0.80, 0.28), pal["slate_4"], bevel=0.012, col=col)
            cp.add_box(f"K2_Band_{sgn}", (0.10, 0.22, 0.18), (0.0, sgn * 0.80, 0.28), pal["copper_hi"], bevel=0.006, col=col)
    if include_top:
        cp.auger_drill_head("K2_Sickle", 0.44, (0.0, 0.0, 0.78), pal["patina_hi"], pal["slate_4"], pal["copper_hi"], blades=3, col=col)


def build_k3(pal: dict, col: bpy.types.Collection, include_base: bool = True, include_top: bool = True) -> None:
    if include_base:
        _open_derrick_legs("K3", pal, col, foot_mat=pal["slate_3"], strut_mat=pal["slate_4"], collar_mat=pal["blue_hi"], led_mat=pal["emissive_coolant"])
        for sgn in (-1, 1):
            cp.add_cyl(f"K3_Pipe_{sgn}", 0.11, 0.11, 0.56, 12, (sgn * 0.72, 0.0, 0.28), pal["copper_hi"], bevel=0.008, rot_euler=(0, math.pi * 0.5, 0), col=col)
        cp.add_cyl("K3_AirDome", 0.19, 0.14, 0.22, 12, (0.0, 0.76, 0.30), pal["patina_hi"], bevel=0.012, col=col)
    if include_top:
        cp.auger_drill_head("K3_Impeller", 0.45, (0.0, 0.0, 0.78), pal["copper_hi"], pal["slate_4"], pal["blue_hi"], blades=6, col=col)


# ---------------------------------------------------------------------------
# Silhouette 3A: K6 — Copper-Banded Cylindrical Vat / Well (2x2)
# ---------------------------------------------------------------------------
def build_k6(pal: dict, col: bpy.types.Collection, include_base: bool = True, include_top: bool = True) -> None:
    if include_base:
        # Circular slate plinth + copper bands (distinct round vat silhouette, NOT a square!)
        cp.add_cyl("K6_VatBase", 0.84, 0.78, 0.28, 20, (0.0, 0.0, 0.14), pal["slate_2"], bevel=0.02, col=col)
        cp.add_ring("K6_CopperBand", 0.86, 0.76, 0.10, 20, (0.0, 0.0, 0.24), pal["copper"], bevel=0.01, col=col)
        cp.add_ring("K6_StoneRim", 0.74, 0.48, 0.18, 20, (0.0, 0.0, 0.34), pal["slate_4"], bevel=0.016, col=col)
        cp.add_cyl("K6_SightGlass", 0.46, 0.46, 0.10, 20, (0.0, 0.0, 0.32), pal["blue_glass"], bevel=0.0, col=col)
        # 2 small protruding anchor lugs + East copper water outlet
        for sgn in (-1, 1):
            cp.add_box(f"K6_Lug_{sgn}", (0.28, 0.24, 0.20), (0.0, sgn * 0.82, 0.12), pal["slate_1"], bevel=0.015, col=col)
        cp.add_cyl("K6_OutPipe", 0.12, 0.11, 0.56, 12, (0.74, 0.0, 0.26), pal["copper"], bevel=0.01, rot_euler=(0, math.pi * 0.5, 0), col=col)
        cp.add_cyl("K6_ValveWheel", 0.09, 0.09, 0.06, 10, (0.64, 0.0, 0.42), pal["patina_hi"], bevel=0.005, col=col)
        cp.add_box("K6_Led", (0.08, 0.08, 0.04), (-0.70, 0.0, 0.30), pal["emissive_coolant"], bevel=0.0, col=col)
    if include_top:
        cp.add_box("K6_CamArm", (0.74, 0.18, 0.10), (0.0, 0.0, 0.54), pal["slate_4"], bevel=0.01, col=col)
        cp.add_cyl("K6_CamHub", 0.20, 0.18, 0.16, 12, (0.0, 0.0, 0.56), pal["copper"], bevel=0.01, col=col)
        cp.add_cyl("K6_Weight", 0.12, 0.12, 0.14, 10, (0.28, 0.0, 0.58), pal["patina"], bevel=0.006, col=col)


# ---------------------------------------------------------------------------
# Silhouette 3B: M1 & M2 — L-Wing Foundry + Offset Chimney (2x2)
# ---------------------------------------------------------------------------
def build_m1(pal: dict, col: bpy.types.Collection, active: bool = False) -> None:
    """Asymmetric L-wing foundry + offset cylindrical copper-banded smokestack + exposed hearth."""
    # Main West vertical wing + South horizontal wing (leaves NE corner cutout!)
    cp.add_box("M1_WingW", (1.02, 1.82, 0.34), (-0.42, 0.0, 0.17), pal["slate_2"], bevel=0.025, taper_top=0.92, col=col)
    cp.add_box("M1_WingS", (1.82, 0.96, 0.34), (0.0, -0.43, 0.17), pal["slate_2"], bevel=0.025, taper_top=0.92, col=col)
    # Tier 4 dressed slate top armor plates
    cp.add_box("M1_TopW", (0.90, 1.66, 0.14), (-0.42, 0.0, 0.39), pal["slate_4"], bevel=0.016, col=col)
    cp.add_box("M1_TopS", (1.62, 0.82, 0.14), (0.04, -0.43, 0.39), pal["slate_4"], bevel=0.016, col=col)

    # Exposed rectangular hearth furnace bay in SW wing
    cp.add_box("M1_HearthRim", (0.78, 0.78, 0.14), (-0.28, -0.28, 0.48), pal["copper_hi"], bevel=0.014, col=col)
    hearth_mat = pal["emissive_M"] if active else pal["slate_1"]
    cp.hex_grate_deck("M1_Hearth", 0.56, 0.56, (-0.28, -0.28, 0.56), pal["slate_1"], hearth_mat, bars=4, col=col)

    # Offset cylindrical smokestack in NE corner pocket!
    cp.add_cyl("M1_ChimneyBase", 0.38, 0.34, 0.54, 16, (0.50, 0.50, 0.27), pal["slate_3"], bevel=0.018, col=col)
    cp.add_ring("M1_ChimneyBand", 0.41, 0.31, 0.10, 16, (0.50, 0.50, 0.44), pal["copper_hi"], bevel=0.008, col=col)
    cp.add_cyl("M1_ChimneyFlue", 0.22, 0.22, 0.12, 16, (0.50, 0.50, 0.52), pal["slate_1"], bevel=0.0, col=col)
    # Copper heatpipe linking hearth to chimney
    cp.cryo_heatpipe_bundle("M1_FluePipe", (-0.06, 0.12, 0.46), (0.42, 0.44, 0.46), pal["copper"], pal["slate_4"], count=2, radius=0.045, col=col)
    # Protruding East output dock
    cp.add_box("M1_OutDock", (0.28, 0.52, 0.24), (0.86, -0.42, 0.14), pal["copper"], bevel=0.012, col=col)


def build_m2(pal: dict, col: bpy.types.Collection, include_base: bool = True, include_top: bool = True) -> None:
    """Asymmetric L-wing Crusher & Mill + offset dust-cyclone stack + exposed twin rollers."""
    if include_base:
        cp.add_box("M2_WingW", (1.02, 1.82, 0.30), (-0.42, 0.0, 0.15), pal["slate_3"], bevel=0.024, taper_top=0.92, col=col)
        cp.add_box("M2_WingS", (1.82, 0.96, 0.30), (0.0, -0.43, 0.15), pal["slate_4"], bevel=0.024, taper_top=0.92, col=col)
        cp.add_box("M2_Hopper", (0.78, 1.08, 0.24), (-0.42, -0.06, 0.38), pal["slate_4"], bevel=0.016, col=col)
        cp.add_box("M2_Well", (0.58, 0.86, 0.12), (-0.42, -0.06, 0.48), pal["slate_1"], bevel=0.008, col=col)
        for sgn in (-1, 1):
            cp.add_cyl(f"M2_Roller_{sgn}", 0.14, 0.14, 0.74, 12, (-0.42 + sgn * 0.16, -0.06, 0.54), pal["copper_hi"], bevel=0.01, rot_euler=(math.pi * 0.5, 0, 0), col=col)
        # Offset cylindrical dust cyclone stack in NE
        cp.add_cyl("M2_Cyclone", 0.34, 0.28, 0.46, 14, (0.48, 0.48, 0.23), pal["patina_hi"], bevel=0.015, col=col)
        cp.add_ring("M2_CycloneCap", 0.36, 0.22, 0.08, 14, (0.48, 0.48, 0.46), pal["slate_4"], bevel=0.008, col=col)
        cp.add_box("M2_Led", (0.08, 0.08, 0.03), (0.48, -0.78, 0.34), pal["emissive_K"], bevel=0.0, col=col)
    if include_top:
        cp.auger_drill_head("M2_Flywheel", 0.34, (0.46, -0.44, 0.44), pal["copper_hi"], pal["slate_4"], pal["copper"], blades=4, col=col)


# ---------------------------------------------------------------------------
# Silhouette 4: D1 & D2a — H-Waist Pylon / Coil (2x2 & 1x1)
# ---------------------------------------------------------------------------
def build_d1(pal: dict, col: bpy.types.Collection, active: bool = False, include_base: bool = True, include_top: bool = True) -> None:
    """2x2 H-waist Steam Dynamo — flared N/S copper-slate shoulders + cinched central waist + turbine."""
    if include_base:
        # Flared North & South H-shoulders
        for sgn in (-1, 1):
            cp.add_box(f"D1_Shoulder_{sgn}", (1.82, 0.60, 0.34), (0.0, sgn * 0.60, 0.17), pal["slate_2"], bevel=0.025, taper_top=0.90, col=col)
            cp.add_box(f"D1_Cap_{sgn}", (1.64, 0.46, 0.10), (0.0, sgn * 0.60, 0.38), pal["slate_4"], bevel=0.014, col=col)
        # Narrow cinched central waist bridge (creates clear H-waist silhouette!)
        cp.add_box("D1_Waist", (1.12, 0.96, 0.30), (0.0, 0.0, 0.15), pal["slate_1"], bevel=0.02, col=col)
        # Exposed copper boiler drum + firebox
        cp.add_cyl("D1_Boiler", 0.32, 0.32, 1.36, 16, (0.0, 0.60, 0.46), pal["copper"], bevel=0.014, rot_euler=(0, math.pi * 0.5, 0), col=col)
        for sx in (-0.42, 0.0, 0.42):
            cp.add_ring(f"D1_Band_{sx}", 0.35, 0.30, 0.07, 16, (sx, 0.60, 0.46), pal["slate_4"], bevel=0.005, rot_euler=(0, math.pi * 0.5, 0), col=col)
        fire_mat = pal["emissive_M"] if active else pal["slate_1"]
        cp.add_box("D1_Firebox", (0.56, 0.44, 0.16), (-0.44, -0.60, 0.42), pal["copper_dark"], bevel=0.01, col=col)
        cp.hex_grate_deck("D1_Grate", 0.42, 0.32, (-0.44, -0.60, 0.52), pal["slate_1"], fire_mat, bars=3, col=col)
        cp.add_ring("D1_TurbineRing", 0.44, 0.32, 0.14, 18, (0.0, 0.0, 0.36), pal["slate_3"], bevel=0.01, col=col)
    if include_top:
        cp.auger_drill_head("D1_Rotor", 0.36, (0.0, 0.0, 0.46), pal["copper"], pal["slate_4"], pal["patina_hi"], blades=6, col=col)


def build_d2a(pal: dict, col: bpy.types.Collection) -> None:
    """1x1 H-waist Power Pole — flared slate shoulders + cinched copper coil waist + patina insulators."""
    for sgn in (-1, 1):
        cp.add_box(f"D2a_Foot_{sgn}", (0.76, 0.26, 0.22), (0.0, sgn * 0.30, 0.11), pal["slate_2"], bevel=0.02, col=col)
        cp.add_box(f"D2a_Cap_{sgn}", (0.64, 0.20, 0.10), (0.0, sgn * 0.30, 0.26), pal["slate_4"], bevel=0.012, col=col)
        cp.add_cyl(f"D2a_Ins_{sgn}", 0.09, 0.08, 0.22, 10, (sgn * 0.20, sgn * 0.30, 0.38), pal["patina_hi"], bevel=0.008, col=col)
    cp.add_box("D2a_Waist", (0.38, 0.48, 0.26), (0.0, 0.0, 0.14), pal["slate_1"], bevel=0.016, col=col)
    cp.add_cyl("D2a_Coil", 0.18, 0.16, 0.36, 12, (0.0, 0.0, 0.32), pal["copper"], bevel=0.01, col=col)
    cp.add_cyl("D2a_Core", 0.075, 0.075, 0.08, 8, (0.0, 0.0, 0.52), pal["emissive_amber"], bevel=0.0, col=col)


# ---------------------------------------------------------------------------
# Silhouette 5: Modular Walls (T1b, T2) & Networks (V1, V4, V5, V6, V8b, V9)
# ---------------------------------------------------------------------------
def build_t_wall_mask(bid: str, mask: int, pal: dict, col: bpy.types.Collection) -> None:
    """
    True interlocking fortress bastion wall (4x4 bitmask atlas + _idle) for
    T1a (Timber Palisade), T1b (Dressed Nordic Stone), T2 (Brick & Iron),
    T3 (Mechanical Blast Gate), T6a (Reinforced Concrete), T7a (Lightning-Rod Steel),
    and T10a (Titanium Super-Frame). Zero pipe-cross geometry, #C8D4DC <= 22%.
    """
    has_n, has_e, has_s, has_w = bool(mask & 1), bool(mask & 2), bool(mask & 4), bool(mask & 8)
    x0 = -0.54 if has_w else -0.44
    x1 = 0.54 if has_e else 0.44
    y0 = -0.54 if has_s else -0.44
    y1 = 0.54 if has_n else 0.44
    cx, cy = (x0 + x1) * 0.5, (y0 + y1) * 0.5
    sx, sy = x1 - x0, y1 - y0

    # Full-width interlocking masonry/armor parapet bounds (NO narrow 0.36 cross tubes!)
    px0 = -0.54 if has_w else -0.36
    px1 = 0.54 if has_e else 0.36
    py0 = -0.54 if has_s else -0.36
    py1 = 0.54 if has_n else 0.36
    pcx, pcy = (px0 + px1) * 0.5, (py0 + py1) * 0.5
    psx, psy = px1 - px0, py1 - py0

    if bid == "T1a":
        # Timber Palisade: dark log base + rounded log posts + X-iron straps
        cp.add_box("T1a_Plinth", (sx, sy, 0.28), (cx, cy, 0.14), pal["timber_dark"], bevel=0.025, taper_top=0.92, col=col)
        cp.add_box("T1a_Deck", (psx, psy, 0.16), (pcx, pcy, 0.34), pal["timber"], bevel=0.02, col=col)
        for lx in (-0.28, 0.0, 0.28):
            cp.add_cyl(f"T1a_Log_{lx}", 0.11, 0.10, 0.46, 10, (lx, 0.0, 0.25), pal["timber"], bevel=0.01, col=col)
        for ang in (math.pi * 0.25, -math.pi * 0.25):
            cp.add_box(f"T1a_Strap_{ang:.2f}", (0.64, 0.09, 0.07), (0.0, 0.0, 0.46), pal["slate_1"], bevel=0.008, rot_euler=(0, 0, ang), col=col)
        cp.add_cyl("T1a_Pin", 0.08, 0.07, 0.10, 8, (0.0, 0.0, 0.52), pal["copper_dark"], bevel=0.005, col=col)
        cp.add_box("T1a_Em", (0.07, 0.07, 0.025), (0.0, 0.0, 0.58), pal["emissive_K"], bevel=0.0, col=col)
        return

    if bid == "T1b":
        # Dressed Nordic Stone Bastion: stepped slate masonry blocks + corner merlons
        cp.add_box("T1b_Base", (sx, sy, 0.34), (cx, cy, 0.17), pal["slate_1"], bevel=0.028, taper_top=0.92, col=col)
        cp.add_box("T1b_Masonry", (psx, psy, 0.16), (pcx, pcy, 0.38), pal["slate_2"], bevel=0.018, col=col)
        # Staggered ashlar cap blocks (distinct brick/stone coursing)
        for r_idx, oy in enumerate((-0.18, 0.18)):
            for c_idx, ox in enumerate((-0.19, 0.19)):
                shift = 0.06 if r_idx % 2 == 0 else -0.06
                cp.add_box(f"T1b_Ash_{r_idx}_{c_idx}", (0.30, 0.26, 0.08), (ox + shift, oy, 0.48), pal["slate_3"], bevel=0.012, col=col)
        if has_e or has_w:
            cp.add_box("T1b_SpanX", (px1 - px0, 0.44, 0.09), (pcx, 0.0, 0.47), pal["slate_3"], bevel=0.012, col=col)
        if has_n or has_s:
            cp.add_box("T1b_SpanY", (0.44, py1 - py0, 0.09), (0.0, pcy, 0.47), pal["slate_3"], bevel=0.012, col=col)
        cp.add_box("T1b_Em", (0.09, 0.09, 0.03), (0.0, 0.0, 0.54), pal["emissive_T"], bevel=0.0, rot_euler=(0, 0, math.pi * 0.25), col=col)
        return

    if bid == "T2":
        # Kiln Brick & Riveted Iron Wall: copper-brick core + iron corner buttresses
        cp.add_box("T2_Base", (sx, sy, 0.36), (cx, cy, 0.18), pal["copper_dark"], bevel=0.028, taper_top=0.90, col=col)
        cp.add_box("T2_BrickCap", (psx, psy, 0.14), (pcx, pcy, 0.41), pal["copper"], bevel=0.016, col=col)
        for i, (bx, by) in enumerate(((-0.28, -0.28), (0.28, -0.28), (0.28, 0.28), (-0.28, 0.28))):
            cp.add_box(f"T2_IronCorner_{i}", (0.24, 0.24, 0.18), (bx, by, 0.42), pal["slate_2"], bevel=0.014, col=col)
        cp.add_cyl("T2_IronBoss", 0.22, 0.18, 0.12, 8, (0.0, 0.0, 0.52), pal["slate_3"], bevel=0.01, col=col, smooth=False)
        cp.add_box("T2_Em", (0.09, 0.09, 0.03), (0.0, 0.0, 0.59), pal["emissive_amber"], bevel=0.0, col=col)
        return

    if bid == "T3":
        # Mechanical Blast Gate: recessed track + twin copper-trimmed sliding gate leaves
        cp.add_box("T3_Frame", (sx, sy, 0.32), (cx, cy, 0.16), pal["slate_1"], bevel=0.024, col=col)
        cp.add_box("T3_Sill", (psx, psy, 0.10), (pcx, pcy, 0.35), pal["slate_2"], bevel=0.012, col=col)
        for sgn in (-1, 1):
            cp.add_box(f"T3_Leaf_{sgn}", (0.31, 0.64, 0.14), (sgn * 0.20, 0.0, 0.44), pal["slate_3"], bevel=0.014, col=col)
            cp.add_box(f"T3_Piston_{sgn}", (0.22, 0.20, 0.10), (sgn * 0.28, 0.0, 0.52), pal["copper"], bevel=0.01, col=col)
        cp.add_box("T3_Seam", (0.06, 0.58, 0.04), (0.0, 0.0, 0.51), pal["slate_1"], bevel=0.0, col=col)
        cp.add_box("T3_Em", (0.06, 0.18, 0.03), (0.0, 0.0, 0.54), pal["emissive_K"], bevel=0.0, col=col)
        return

    if bid == "T6a":
        # Cast Concrete Monolith: heavy slate_3 slab + recessed X-groove + patina plate
        cp.add_box("T6a_Monolith", (sx, sy, 0.42), (cx, cy, 0.21), pal["slate_2"], bevel=0.030, taper_top=0.92, col=col)
        cp.add_box("T6a_Slab", (psx, psy, 0.12), (pcx, pcy, 0.46), pal["slate_3"], bevel=0.016, col=col)
        for i, (bx, by) in enumerate(((-0.27, -0.27), (0.27, -0.27), (0.27, 0.27), (-0.27, 0.27))):
            cp.add_cyl(f"T6a_Anchor_{i}", 0.075, 0.065, 0.10, 6, (bx, by, 0.52), pal["slate_1"], bevel=0.006, col=col, smooth=False)
        cp.add_box("T6a_PatinaPlate", (0.36, 0.36, 0.08), (0.0, 0.0, 0.53), pal["patina"], bevel=0.012, col=col)
        cp.add_box("T6a_Em", (0.10, 0.10, 0.03), (0.0, 0.0, 0.58), pal["emissive_T"], bevel=0.0, col=col)
        return

    if bid == "T7a":
        # Lightning-Rod Steel Wall: deep slate armor + copper busbars + arrestor spire
        cp.add_box("T7a_Armor", (sx, sy, 0.38), (cx, cy, 0.19), pal["slate_1"], bevel=0.028, taper_top=0.90, col=col)
        cp.add_box("T7a_Deck", (psx, psy, 0.14), (pcx, pcy, 0.43), pal["slate_2"], bevel=0.016, col=col)
        for ang in (math.pi * 0.25, -math.pi * 0.25):
            cp.add_box(f"T7a_Bus_{ang:.2f}", (0.72, 0.10, 0.06), (0.0, 0.0, 0.51), pal["copper_hi"], bevel=0.006, rot_euler=(0, 0, ang), col=col)
        cp.add_cyl("T7a_Insulator", 0.20, 0.18, 0.14, 12, (0.0, 0.0, 0.54), pal["blue_deep"], bevel=0.01, col=col)
        cp.add_cyl("T7a_Spire", 0.09, 0.04, 0.24, 10, (0.0, 0.0, 0.64), pal["copper"], bevel=0.005, col=col)
        cp.add_cyl("T7a_Em", 0.055, 0.055, 0.06, 8, (0.0, 0.0, 0.77), pal["emissive_V"], bevel=0.0, col=col)
        return

    # T10a: Titanium Super-Frame Bastion (heavy chamfered frame + blue_glass shock core + dark steel gussets)
    cp.add_box("T10a_Base", (sx, sy, 0.42), (cx, cy, 0.21), pal["slate_2"], bevel=0.032, taper_top=0.90, col=col)
    cp.add_box("T10a_Deck", (psx, psy, 0.14), (pcx, pcy, 0.46), pal["slate_3"], bevel=0.016, col=col)
    for i, (bx, by) in enumerate(((-0.27, -0.27), (0.27, -0.27), (0.27, 0.27), (-0.27, 0.27))):
        cp.add_box(f"T10a_Gusset_{i}", (0.24, 0.24, 0.12), (bx, by, 0.53), pal["blue_deep"], bevel=0.014, col=col)
    cp.add_ring("T10a_Bezel", 0.28, 0.18, 0.12, 8, (0.0, 0.0, 0.54), pal["copper_hi"], bevel=0.01, col=col)
    cp.add_cyl("T10a_Core", 0.16, 0.16, 0.10, 8, (0.0, 0.0, 0.54), pal["blue_glass"], bevel=0.0, col=col)
    cp.add_cyl("T10a_Em", 0.075, 0.075, 0.04, 8, (0.0, 0.0, 0.60), pal["emissive_M"], bevel=0.0, col=col)


def build_v1_nordic(shape: str, pal: dict, col: bpy.types.Collection) -> None:
    """Clean V1/V3/V12 Nordic belt geometry with aligned bend_l/bend_r ports (<= 1px error)."""
    if shape not in ("bend_l", "bend_r"):
        nk.build_v1_shape(shape, pal, col)
        return
    cy = 0.5 if shape == "bend_l" else -0.5
    a0 = math.pi
    a1 = 1.5 * math.pi if shape == "bend_l" else 0.5 * math.pi
    arc = nk._arc_points(0.5, cy, 0.5, a0, a1, segs=22)
    pts = ([(0.0, 0.56)] + arc + [(0.56, 0.0)]) if shape == "bend_l" else ([(0.0, -0.56)] + arc + [(0.56, 0.0)])
    nk._add_v1_branch_bed(f"V1_{shape}", pts, pal, col)
    for sgn in (-1, 1):
        nk._sweep_profile(f"V1_{shape}_Rail_{sgn}", pts, nk._v1_rail_profile(sgn), pal["armor_slate"], col)
        nk._sweep_profile(f"V1_{shape}_Lip_{sgn}", pts, nk._v1_lip_profile(sgn), pal["gunmetal_dark"], col)
    # Snug outer elbow gusset hugging the outer arc (zero floating pieces!)
    gx = -0.09
    gy = -0.09 if shape == "bend_l" else 0.09
    cp.add_box(f"V1_{shape}_Elbow", (0.24, 0.24, 0.14), (gx, gy, 0.07), pal["carbon_hex"], bevel=0.016, rot_euler=(0, 0, math.pi * 0.25), col=col)
    cp.add_box(f"V1_{shape}_ElbowTrim", (0.13, 0.13, 0.05), (gx, gy, 0.15), pal["anodized_V"], bevel=0.008, rot_euler=(0, 0, math.pi * 0.25), col=col)
    ix, iy = 0.37, (0.37 if shape == "bend_l" else -0.37)
    cp.add_cyl(f"V1_{shape}_Pivot", 0.068, 0.060, 0.22, 12, (ix, iy, 0.11), pal["gunmetal_dark"], bevel=0.01, col=col)
    cp.add_cyl(f"V1_{shape}_PivotCap", 0.036, 0.036, 0.24, 10, (ix, iy, 0.12), pal["machined_chrome"], bevel=0.005, col=col)


def build_v8b_sightglass(shape: str, pal: dict, col: bpy.types.Collection) -> None:
    """
    V8b Glass Pipe with clear copper-rimmed sight-glass interior!
    Renders clean slate cradle, copper end-flanges, central copper sight-glass bezel,
    and bright North Sea Blue glass interior.
    """
    edges_map = {
        "straight": ("w", "e"),
        "bend_l": ("n", "e"),
        "bend_r": ("s", "e"),
        "t_l": ("w", "n", "e"),
        "t_r": ("w", "s", "e"),
        "cross": ("w", "n", "s", "e"),
    }
    rot_map = {"e": (0.0, math.pi * 0.5, 0.0), "w": (0.0, math.pi * 0.5, 0.0), "n": (math.pi * 0.5, 0.0, 0.0), "s": (math.pi * 0.5, 0.0, 0.0)}
    loc_map = {"e": (0.26, 0.0, 0.16), "w": (-0.26, 0.0, 0.16), "n": (0.0, 0.26, 0.16), "s": (0.0, -0.26, 0.16)}
    fl_map = {"e": ((0.455, 0.0, 0.16), 0.0), "w": ((-0.455, 0.0, 0.16), math.pi), "n": ((0.0, 0.455, 0.16), math.pi * 0.5), "s": ((0.0, -0.455, 0.16), -math.pi * 0.5)}

    for e in edges_map[shape]:
        rz = fl_map[e][1]
        cp.add_box(f"V8b_{shape}_{e}_Cradle", (0.50, 0.38, 0.10), (loc_map[e][0], loc_map[e][1], 0.05), pal["slate_1"], bevel=0.01, rot_euler=(0, 0, rz), col=col)
        cp.add_cyl(f"V8b_{shape}_{e}_Glass", 0.175, 0.175, 0.54, 24, loc_map[e], pal["blue_glass"], bevel=0.0, rot_euler=rot_map[e], col=col)
        fl_loc, fl_rz = fl_map[e]
        cp.add_box(f"V8b_{shape}_{e}_Flange", (0.09, 0.46, 0.26), fl_loc, pal["copper"], bevel=0.012, rot_euler=(0, 0, fl_rz), col=col)

    # Central copper-rimmed circular sight-glass chamber!
    cp.add_ring(f"V8b_{shape}_SightRim", 0.29, 0.20, 0.16, 24, (0.0, 0.0, 0.24), pal["copper"], bevel=0.012, col=col)
    cp.add_cyl(f"V8b_{shape}_SightPool", 0.195, 0.195, 0.22, 24, (0.0, 0.0, 0.20), pal["blue_hi"], bevel=0.0, col=col)


# ---------------------------------------------------------------------------
# Silhouette 6: Turrets (W1, W3), Command Bay (R2), PlayerDrone
# ---------------------------------------------------------------------------
def build_w1_base(pal: dict, col: bpy.types.Collection) -> None:
    cp.chamfer_chassis("W1_Base", 0.84, 0.26, (0.0, 0.0, 0.0), pal["slate_2"], pal["slate_4"], pal["copper_hi"], chamfer_frac=0.25, col=col)
    cp.add_ring("W1_Collar", 0.34, 0.24, 0.10, 16, (0.0, 0.0, 0.28), pal["copper_hi"], bevel=0.01, col=col)
    cp.add_box("W1_Led", (0.08, 0.16, 0.03), (-0.28, 0.0, 0.28), pal["emissive_W"], bevel=0.0, col=col)


def build_w1_turret(pal: dict, col: bpy.types.Collection) -> None:
    """1x1 Offset Copper Barrel Turret facing East (+X)."""
    cp.add_box("W1T_Breech", (0.38, 0.34, 0.18), (-0.08, 0.0, 0.18), pal["slate_4"], bevel=0.02, taper_top=0.86, col=col)
    cp.add_box("W1T_Side", (0.28, 0.12, 0.14), (-0.06, -0.14, 0.20), pal["patina_hi"], bevel=0.01, col=col)
    # Distinct offset single copper barrel (+Y offset)
    cp.add_cyl("W1T_Barrel", 0.058, 0.050, 0.56, 12, (0.28, 0.05, 0.18), pal["copper_hi"], bevel=0.008, rot_euler=(0, math.pi * 0.5, 0), col=col)
    cp.add_ring("W1T_Muzzle", 0.072, 0.044, 0.08, 12, (0.54, 0.05, 0.18), pal["copper_hi"], bevel=0.006, rot_euler=(0, math.pi * 0.5, 0), col=col)


def build_w3_base(pal: dict, col: bpy.types.Collection) -> None:
    cp.chamfer_chassis("W3_Base", 1.72, 0.30, (0.0, 0.0, 0.0), pal["slate_2"], pal["slate_4"], pal["copper_hi"], chamfer_frac=0.25, col=col)
    for sgn in (-1, 1):
        cp.add_box(f"W3_Plate_{sgn}", (0.76, 0.22, 0.12), (0.0, sgn * 0.68, 0.32), pal["patina_hi"], bevel=0.012, col=col)
        cp.add_box(f"W3_Led_{sgn}", (0.10, 0.06, 0.03), (0.0, sgn * 0.78, 0.36), pal["emissive_W"], bevel=0.0, col=col)
    cp.add_ring("W3_Collar", 0.58, 0.42, 0.14, 20, (0.0, 0.0, 0.32), pal["copper_hi"], bevel=0.014, col=col)


def build_w3_turret(pal: dict, col: bpy.types.Collection) -> None:
    """2x2 Twin Copper Barrel Autocannon facing East (+X)."""
    cp.add_box("W3T_Breech", (0.50, 0.46, 0.24), (-0.10, 0.0, 0.22), pal["slate_4"], bevel=0.022, taper_top=0.86, col=col)
    for sgn in (-1, 1):
        cp.add_box(f"W3T_Cheek_{sgn}", (0.34, 0.10, 0.18), (-0.08, sgn * 0.24, 0.22), pal["patina_hi"], bevel=0.012, col=col)
        cp.add_cyl(f"W3T_Barrel_{sgn}", 0.052, 0.044, 0.64, 12, (0.36, sgn * 0.11, 0.22), pal["copper_hi"], bevel=0.006, rot_euler=(0, math.pi * 0.5, 0), col=col)
        cp.add_ring(f"W3T_Tip_{sgn}", 0.064, 0.040, 0.07, 10, (0.66, sgn * 0.11, 0.22), pal["copper_hi"], bevel=0.004, rot_euler=(0, math.pi * 0.5, 0), col=col)
    cp.add_cyl("W3T_Drum", 0.17, 0.17, 0.12, 12, (-0.20, 0.0, 0.36), pal["copper"], bevel=0.008, col=col)


def build_r2(pal: dict, col: bpy.types.Collection, active: bool = False) -> None:
    """2x2 Command & Rally Bay — notched octagonal slate bay + patina repair cross + copper beacon."""
    cp.chamfer_chassis("R2_Base", 1.72, 0.28, (0.0, 0.0, 0.0), pal["slate_1"], pal["slate_3"], pal["copper"], chamfer_frac=0.22, col=col)
    cp.add_box("R2_Deck", (1.12, 1.12, 0.08), (0.0, 0.0, 0.30), pal["slate_4"], bevel=0.012, col=col)
    cp.add_box("R2_CrossX", (0.72, 0.18, 0.05), (0.0, 0.0, 0.36), pal["patina"], bevel=0.008, col=col)
    cp.add_box("R2_CrossY", (0.18, 0.72, 0.05), (0.0, 0.0, 0.36), pal["patina"], bevel=0.008, col=col)
    cp.add_cyl("R2_Beacon", 0.16, 0.12, 0.34, 12, (-0.54, 0.54, 0.44), pal["copper"], bevel=0.01, col=col)
    em_mat = pal["emissive_sage"] if active else pal["blue_deep"]
    cp.add_cyl("R2_Tip", 0.075, 0.075, 0.05, 10, (-0.54, 0.54, 0.62), em_mat, bevel=0.0, col=col)


def build_player_drone(pal: dict, col: bpy.types.Collection) -> None:
    """44x44 Nordic Scout Drone facing East (+X) — slate-4 body + patina wings + copper prongs + blue eye."""
    cp.add_box("PD_Hull", (0.42, 0.30, 0.14), (-0.04, 0.0, 0.14), pal["slate_4"], bevel=0.03, taper_top=0.84, col=col)
    for sgn in (-1, 1):
        cp.add_box(f"PD_Wing_{sgn}", (0.24, 0.16, 0.08), (-0.06, sgn * 0.22, 0.14), pal["patina"], bevel=0.012, rot_euler=(0, 0, sgn * 0.32), col=col)
        cp.add_box(f"PD_Prong_{sgn}", (0.18, 0.05, 0.06), (0.22, sgn * 0.10, 0.13), pal["copper"], bevel=0.006, col=col)
    cp.add_cyl("PD_Eye", 0.11, 0.10, 0.08, 12, (0.04, 0.0, 0.21), pal["emissive_coolant"], bevel=0.0, col=col)
    cp.add_box("PD_Thruster", (0.08, 0.16, 0.06), (-0.26, 0.0, 0.14), pal["emissive_amber"], bevel=0.0, col=col)
