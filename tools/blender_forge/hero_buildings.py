"""
Gate 0 Tactical Neo-Cyber Hero Builders (80/15/5) for Blender 4.5.18 LTS.
All builders place geometry strictly inside the provided `col` (BuildRoot)
so the warm-session Cycles OptiX driver clears only BuildRoot between assets.
"""
from __future__ import annotations

import math
import random
import bmesh
import bpy
import cyber_parts as cp


# ---------------------------------------------------------------------------
# 1. C1 — Command Core Citadel (5x5 -> raw 960 -> final 320px)
# ---------------------------------------------------------------------------
def build_c1_core(pal: dict[str, bpy.types.Material], col: bpy.types.Collection, include_base: bool = True, include_top: bool = True) -> None:
    if include_base:
        # Layered matte carbon & gunmetal octagonal citadel plinth (4.84 BU wide inside 5.0)
        cp.chamfer_chassis("C1_Main", 4.76, 0.56, (0.0, 0.0, 0.0), pal["carbon_hex"], pal["gunmetal_dark"], pal["machined_chrome"], chamfer_frac=0.18, col=col)
        # Upper titanium-ceramic stealth deck plates (signature C1 accent + dark structural ribs!)
        cp.chamfer_chassis("C1_Upper", 3.68, 0.34, (0.0, 0.0, 0.54), pal["gunmetal_dark"], pal["titanium_ceramic"], pal["machined_chrome"], chamfer_frac=0.20, col=col)
        # Tactical dark carbon armor cross-ribs dividing the upper deck cleanly
        for i in range(4):
            a = i * math.pi * 0.5
            ca, sa = math.cos(a), math.sin(a)
            cp.add_box(f"C1_DeckRib_{i}", (0.86, 0.22, 0.055), (ca * 1.24, sa * 1.24, 0.94), pal["carbon_hex"], bevel=0.012, rot_euler=(0, 0, a), col=col)

        # 4 heavy diagonal armored buttress wings with titanium-ceramic shields + cooling louvers + capacitors
        for i in range(4):
            a = math.radians(45 + i * 90)
            ca, sa = math.cos(a), math.sin(a)
            # Outer buttress bastion
            cp.add_box(f"C1_Bastion_{i}", (1.05, 0.88, 0.78), (ca * 1.98, sa * 1.98, 0.39), pal["carbon_hex"], bevel=0.04, taper_top=0.84, rot_euler=(0, 0, a), col=col)
            # Satin titanium-ceramic dorsal armor shield
            cp.add_box(f"C1_Shield_{i}", (0.76, 0.62, 0.14), (ca * 1.94, sa * 1.94, 0.80), pal["titanium_ceramic"], bevel=0.025, taper_top=0.88, rot_euler=(0, 0, a), col=col)
            # Thin anodized cyan ID trim strip
            cp.add_box(f"C1_Trim_{i}", (0.20, 0.56, 0.06), (ca * 1.62, sa * 1.62, 0.88), pal["anodized_C"], bevel=0.01, rot_euler=(0, 0, a), col=col)
            # Cooling louver bank flanked along wing
            cp.louver_cooling_bank(f"C1_Louver_{i}", 0.72, 0.32, (ca * 1.32, sa * 1.32, 0.96), pal["gunmetal_dark"], pal["machined_chrome"], fins=6, rot_z=a + math.pi * 0.5, col=col)
            # Dual hydraulic struts linking bastion to central reactor ring
            cp.hydraulic_strut_pair(f"C1_Strut_{i}", (ca * 1.56, sa * 1.56, 0.74), (ca * 0.96, sa * 0.96, 1.02), pal["gunmetal_dark"], pal["machined_chrome"], radius=0.055, spacing=0.18, col=col)
            # Tiny corner beacon LED (keeps total emissive <= 4%!)
            cp.add_box(f"C1_CornerLed_{i}", (0.09, 0.24, 0.035), (ca * 2.22, sa * 2.22, 0.81), pal["emissive_C"], bevel=0.0, rot_euler=(0, 0, a), col=col)
            # Cryo heatpipe bundles running from inner deck to outer docks
            a_off = a + 0.24
            cp.cryo_heatpipe_bundle(f"C1_Cryo_{i}", (math.cos(a_off) * 1.08, math.sin(a_off) * 1.08, 0.98), (math.cos(a_off) * 1.85, math.sin(a_off) * 1.85, 0.70), pal["machined_chrome"], pal["anodized_C"], count=3, radius=0.034, col=col)

        # 4 NSEW armored docking chutes + capacitor cell arrays flanking each chute
        for i in range(4):
            a = i * math.pi * 0.5
            ca, sa = math.cos(a), math.sin(a)
            cp.armored_dock_chute(f"C1_Dock_{i}", (ca * 2.16, sa * 2.16, 0.0), a, pal["gunmetal_dark"], pal["armor_slate"], pal["dark_glass"], width=0.92, col=col)
            # Braid optic cable from upper deck into dock shoulder
            a_c = a - 0.26
            cp.braided_cable_harness(
                f"C1_Cable_{i}",
                [
                    (math.cos(a_c) * 1.15, math.sin(a_c) * 1.15, 0.98),
                    (math.cos(a_c) * 1.65, math.sin(a_c) * 1.65, 0.90),
                    (math.cos(a_c) * 2.02, math.sin(a_c) * 2.02, 0.62),
                ],
                radius=0.036, mat_cable=pal["copper_busbar"], mat_clamp=pal["gunmetal_dark"], col=col,
            )
            # Flanking mini capacitor arrays
            perp_x, perp_y = -sa, ca
            for sgn in (-1, 1):
                cx = ca * 1.72 + perp_x * sgn * 0.62
                cy = sa * 1.72 + perp_y * sgn * 0.62
                cp.capacitor_cell_array(f"C1_Cap_{i}_{sgn}", 2, (cx, cy, 0.56), pal["gunmetal_dark"], pal["titanium_ceramic"], pal["emissive_C"], radius=0.068, spacing=0.17, rot_z=a + math.pi * 0.5, col=col)

        # Central recessed dark-glass reactor well + razor-crisp thin cyan holo ring!
        cp.add_cyl("C1_WellWall", 0.98, 0.92, 0.42, 24, (0.0, 0.0, 0.92), pal["carbon_hex"], bevel=0.025, col=col)
        cp.add_cyl("C1_WellGlass", 0.80, 0.80, 0.22, 24, (0.0, 0.0, 0.86), pal["dark_glass"], bevel=0.01, col=col)
        cp.holo_emitter_ring("C1_HoloRing", 0.96, 0.78, (0.0, 0.0, 1.14), pal["gunmetal_dark"], pal["emissive_C"], segs=32, col=col)
        # Subtle inner cross-turbine baffle blades inside dark glass well
        for i in range(6):
            a = (i / 6.0) * math.tau
            cp.add_box(f"C1_Baffle_{i}", (0.64, 0.09, 0.08), (math.cos(a) * 0.42, math.sin(a) * 0.42, 0.98), pal["armor_slate"], bevel=0.008, rot_euler=(0, 0, a + 0.15), col=col)
        # Very compact glowing reactor iris dot (keeps total emissive ~2-4%!)
        cp.add_cyl("C1_CoreIris", 0.22, 0.16, 0.14, 16, (0.0, 0.0, 1.00), pal["emissive_C"], bevel=0.0, col=col)

    if include_top:
        # Rotating C1_top gyro reticle ring (titanium-ceramic + anodized cyan fins + chrome pivots)
        cp.add_ring("C1Top_Outer", 0.88, 0.74, 0.12, 28, (0.0, 0.0, 1.28), pal["titanium_ceramic"], bevel=0.014, col=col)
        cp.add_ring("C1Top_Inner", 0.68, 0.60, 0.08, 28, (0.0, 0.0, 1.30), pal["gunmetal_dark"], bevel=0.008, col=col)
        for i in range(4):
            a = i * math.pi * 0.5
            ca, sa = math.cos(a), math.sin(a)
            cp.add_box(f"C1Top_Tab_{i}", (0.28, 0.14, 0.14), (ca * 0.82, sa * 0.82, 1.30), pal["anodized_C"], bevel=0.014, rot_euler=(0, 0, a), col=col)
            cp.add_cyl(f"C1Top_Pin_{i}", 0.045, 0.045, 0.18, 10, (ca * 0.81, sa * 0.81, 1.32), pal["machined_chrome"], bevel=0.006, col=col)
        for i in range(4):
            a = math.radians(45 + i * 90)
            cp.add_box(f"C1Top_Cross_{i}", (0.22, 0.055, 0.06), (math.cos(a) * 0.54, math.sin(a) * 0.54, 1.31), pal["machined_chrome"], bevel=0.006, rot_euler=(0, 0, a), col=col)


# ---------------------------------------------------------------------------
# 2. K1 — Open 4-Leg Truss Cyber Drill (2x2 -> raw 384 -> final 128px)
# ---------------------------------------------------------------------------
def build_k1_drill(pal: dict[str, bpy.types.Material], col: bpy.types.Collection, include_base: bool = True, include_top: bool = True) -> None:
    if include_base:
        # Open perimeter steel gantry frame — center hole wide open so ore deposit shows right through!
        for i, (sx, sy) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1))):
            px, py = sx * 0.72, sy * 0.72
            cp.add_box(f"K1_Foot_{i}", (0.48, 0.48, 0.24), (px, py, 0.12), pal["carbon_hex"], bevel=0.025, taper_top=0.88, col=col)
            cp.add_box(f"K1_Pad_{i}", (0.34, 0.34, 0.10), (px, py, 0.28), pal["anodized_K"], bevel=0.014, taper_top=0.86, col=col)
            # Corner amber micro-LED
            cp.add_box(f"K1_Led_{i}", (0.075, 0.075, 0.03), (px + sx * 0.08, py + sy * 0.08, 0.34), pal["emissive_K"], bevel=0.0, col=col)
            # Angled hydraulic gantry truss arms arching toward central drill ring
            cp.hydraulic_strut_pair(f"K1_Arm_{i}", (px * 0.88, py * 0.88, 0.26), (sx * 0.44, sy * 0.44, 0.78), pal["gunmetal_dark"], pal["machined_chrome"], radius=0.042, spacing=0.11, col=col)

        # Open outer rail cross-beams (leave huge clear interior window!)
        for sgn in (-1, 1):
            cp.add_box(f"K1_RailX_{sgn}", (1.10, 0.16, 0.14), (0.0, sgn * 0.76, 0.20), pal["gunmetal_dark"], bevel=0.016, col=col)
            cp.add_box(f"K1_RailY_{sgn}", (0.16, 1.10, 0.14), (sgn * 0.76, 0.0, 0.20), pal["gunmetal_dark"], bevel=0.016, col=col)
        # Hazard cyber stripes on south front beam + cooling louver on north
        cp.add_box("K1_Hazard", (0.58, 0.18, 0.06), (0.0, -0.76, 0.28), pal["hazard_cyber"], bevel=0.008, col=col)
        cp.louver_cooling_bank("K1_Louver", 0.56, 0.20, (0.0, 0.76, 0.28), pal["gunmetal_dark"], pal["machined_chrome"], fins=5, col=col)
        # Braided copper busbar power loop on east corner
        cp.braided_cable_harness(
            "K1_Cable",
            [(0.72, -0.58, 0.30), (0.82, 0.0, 0.34), (0.72, 0.58, 0.30)],
            radius=0.026, mat_cable=pal["copper_busbar"], mat_clamp=pal["gunmetal_dark"], col=col,
        )
        # Overhead circular collar ring framing the open drill bore
        cp.add_ring("K1_Collar", 0.62, 0.48, 0.14, 24, (0.0, 0.0, 0.78), pal["gunmetal_dark"], bevel=0.015, col=col)
        cp.add_ring("K1_CollarTrim", 0.56, 0.52, 0.04, 24, (0.0, 0.0, 0.855), pal["anodized_K"], bevel=0.004, col=col)

    if include_top:
        # Rotating multi-blade laser/carbide auger drill head
        cp.auger_drill_head("K1_Auger", 0.46, (0.0, 0.0, 0.80), pal["gunmetal_dark"], pal["machined_chrome"], pal["anodized_K"], blades=4, col=col)


# ---------------------------------------------------------------------------
# 3. V1 — Sleek Mag-Lev Twin Carbon Rail (1x1 -> raw 192 -> final 64px)
# ---------------------------------------------------------------------------
def build_v1_conveyor(pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    # Seamless along X (-0.5..+0.5), zero baked static arrows!
    cp.maglev_track_segment(
        "V1_MagLev", 1.16, (0.0, 0.0, 0.0),
        pal["carbon_hex"], pal["armor_slate"], pal["gunmetal_dark"], pal["emissive_V"],
        col=col,
    )
    # Side coupling clamps (symmetric, subtle micro detail)
    for sx in (-0.36, 0.36):
        for sy in (-0.43, 0.43):
            cp.add_box(f"V1_Clamp_{sx}_{sy}", (0.10, 0.06, 0.09), (sx, sy, 0.045), pal["anodized_V"], bevel=0.008, col=col)


# ---------------------------------------------------------------------------
# 3b. V1_tread — Seamless East-West Scrolling Mag-Lev Roller Strip (64x64)
# ---------------------------------------------------------------------------
def build_v1_tread(pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    """
    Periodic along X in [-0.5, +0.5] (4 exact slats spaced by 0.25 BU).
    Occupies |y| <= 0.24 BU (pixel rows ~16..48) so it scrolls cleanly INSIDE V1_idle's twin rails!
    Transparent outside rails (alpha = 0).
    """
    # Thin dark recessed strip backing (no glow bleed)
    cp.add_box("V1T_Back", (1.20, 0.46, 0.03), (0.0, 0.0, 0.015), pal["carbon_hex"], bevel=0.0, col=col)
    # 6 periodic ribbed carbon slats + micro pulse-teal induction ticks (wrapped across [-0.5, +0.5])
    spacing = 0.25
    for i in range(-2, 4):
        cx = (i - 0.5) * spacing
        # Main ribbed roller slat
        cp.add_box(f"V1T_Slat_{i}", (0.115, 0.42, 0.045), (cx, 0.0, 0.048), pal["gunmetal_dark"], bevel=0.008, taper_top=0.82, col=col)
        # Raised brushed chrome grip bar
        cp.add_box(f"V1T_Grip_{i}", (0.038, 0.34, 0.025), (cx - 0.015, 0.0, 0.075), pal["armor_slate"], bevel=0.004, col=col)
        # Subtle chevron pulse-teal magnetic coil pair pointing East (+X direction hint!)
        for sgn in (-1, 1):
            cp.add_box(
                f"V1T_Coil_{i}_{sgn}",
                (0.068, 0.018, 0.018),
                (cx + 0.025, sgn * 0.092, 0.078),
                pal["emissive_V"],
                bevel=0.0,
                rot_euler=(0.0, 0.0, -sgn * math.radians(32.0)),
                col=col,
            )


# ---------------------------------------------------------------------------
# 4. M1 — Asymmetric Cyber Plasma Furnace (2x2 -> raw 384 -> final 128px)
# ---------------------------------------------------------------------------
def build_m1_smelter(pal: dict[str, bpy.types.Material], col: bpy.types.Collection, active: bool = True) -> None:
    cp.chamfer_chassis("M1_Chassis", 1.88, 0.36, (0.0, 0.0, 0.0), pal["carbon_hex"], pal["gunmetal_dark"], pal["machined_chrome"], chamfer_frac=0.14, col=col)

    # Asymmetric armored smelting deck (left-front plasma chamber + right-rear silo hopper)
    cp.add_box("M1_DeckLeft", (1.06, 1.38, 0.28), (-0.34, -0.10, 0.50), pal["armor_slate"], bevel=0.028, taper_top=0.92, col=col)
    cp.add_box("M1_DeckTrim", (1.08, 0.16, 0.08), (-0.34, -0.70, 0.66), pal["anodized_M"], bevel=0.012, col=col)
    cp.add_box("M1_SideAccent", (0.14, 1.24, 0.10), (-0.82, -0.10, 0.66), pal["anodized_M"], bevel=0.012, col=col)

    # Recessed hex-grate plasma furnace bay (raised cleanly above bezel so emissive orange bars POP!)
    mat_bay = pal["emissive_M"] if active else pal["dark_glass"]
    cp.add_ring("M1_BayBezel", 0.44, 0.30, 0.14, 8, (-0.32, -0.08, 0.69), pal["gunmetal_dark"], bevel=0.014, col=col)
    cp.add_cyl("M1_BayPit", 0.33, 0.33, 0.08, 8, (-0.32, -0.08, 0.66), pal["dark_glass"], bevel=0.0, col=col, smooth=False)
    cp.hex_grate_deck("M1_Grate", 0.50, 0.50, (-0.32, -0.08, 0.75), pal["gunmetal_dark"], mat_bay, bars=5, col=col)

    # Silo hopper tower on upper-right corner (asymmetric iconic silhouette!)
    cp.distillation_silo_tower("M1_Silo", 0.32, 0.68, (0.50, 0.38, 0.36), pal["gunmetal_dark"], pal["anodized_M"], col=col)
    # Twin smaller thermal exhaust vents on lower-right
    cp.louver_cooling_bank("M1_Louvers", 0.62, 0.42, (0.48, -0.36, 0.48), pal["carbon_hex"], pal["machined_chrome"], fins=6, rot_z=0.0, col=col)
    # Braided optic/power cable harness wrapping chamber to silo
    cp.braided_cable_harness(
        "M1_Cable",
        [(-0.08, 0.52, 0.66), (0.20, 0.60, 0.68), (0.46, 0.52, 0.72)],
        radius=0.030, mat_cable=pal["copper_busbar"], mat_clamp=pal["gunmetal_dark"], col=col,
    )
    # Hydraulic clamp pair on left rear
    cp.hydraulic_strut_pair("M1_Hydr", (-0.64, 0.54, 0.44), (-0.42, 0.24, 0.70), pal["gunmetal_dark"], pal["machined_chrome"], radius=0.034, spacing=0.10, col=col)
    # Armored output chute on east edge
    cp.armored_dock_chute("M1_Out", (0.86, -0.10, 0.0), 0.0, pal["gunmetal_dark"], pal["anodized_M"], pal["dark_glass"], width=0.58, col=col)


# ---------------------------------------------------------------------------
# 5. T1b — Interlocking Angled Armor Cyber Bunker Wall (1x1 -> final 64px)
# ---------------------------------------------------------------------------
def build_t1b_wall(pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    cp.interlocking_cyber_wall("T1b_Wall", 1.0, (0.0, 0.0, 0.0), pal["carbon_hex"], pal["armor_slate"], pal["emissive_T"], col=col)


# ---------------------------------------------------------------------------
# 6. W1 — Cyber Pulse Turret (Base 64px + Turret 40px facing East +X)
# ---------------------------------------------------------------------------
def build_w1_base(pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    cp.chamfer_chassis("W1_Base", 0.92, 0.22, (0.0, 0.0, 0.0), pal["carbon_hex"], pal["gunmetal_dark"], pal["machined_chrome"], chamfer_frac=0.18, col=col)
    cp.turret_ring_socket("W1_Socket", 0.36, 0.24, (0.0, 0.0, 0.20), pal["armor_slate"], pal["gunmetal_dark"], pal["emissive_W"], col=col)


def build_w1_turret(pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    # Armored turret breech facing East (+X)
    cp.add_box("W1T_Breech", (0.34, 0.30, 0.16), (-0.04, 0.0, 0.18), pal["gunmetal_dark"], bevel=0.022, taper_top=0.86, col=col)
    # Anodized crimson cheek armor plates
    for sgn in (-1, 1):
        cp.add_box(f"W1T_Cheek_{sgn}", (0.24, 0.065, 0.14), (-0.02, sgn * 0.165, 0.18), pal["anodized_W"], bevel=0.012, col=col)
    # Optical sensor visor dome
    cp.add_box("W1T_Optic", (0.09, 0.12, 0.06), (0.04, 0.0, 0.275), pal["dark_glass"], bevel=0.008, col=col)
    cp.add_box("W1T_OpticDot", (0.025, 0.065, 0.02), (0.07, 0.0, 0.285), pal["emissive_W"], bevel=0.0, col=col)
    # Twin-rail pulse cannon extending East (+X)
    cp.railgun_barrel_assembly("W1T_Rail", (0.08, 0.0, 0.18), pal["armor_slate"], pal["machined_chrome"], pal["anodized_W"], pal["emissive_W"], length=0.38, spread=0.062, col=col)


# ---------------------------------------------------------------------------
# 7. PlayerDrone (44x44 final, facing East +X, titanium-ceramic + carbon)
# ---------------------------------------------------------------------------
def build_player_drone(pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    # Sleek diamond-swept titanium-ceramic dorsal shell over carbon core
    cp.add_box("PD_Hull", (0.36, 0.28, 0.12), (-0.02, 0.0, 0.14), pal["carbon_hex"], bevel=0.028, taper_top=0.82, col=col)
    cp.add_box("PD_Shell", (0.30, 0.22, 0.075), (-0.01, 0.0, 0.215), pal["titanium_ceramic"], bevel=0.022, taper_top=0.72, col=col)
    # Swept wing arms leading to 4 thruster duct pods (ultra-thin glow seams -> <= 5% emissive!)
    pod_coords = [(0.15, 0.21), (0.15, -0.21), (-0.18, 0.19), (-0.18, -0.19)]
    for i, (px, py) in enumerate(pod_coords):
        cp.add_box(f"PD_Arm_{i}", (0.18, 0.055, 0.045), (px * 0.55, py * 0.58, 0.15), pal["gunmetal_dark"], bevel=0.008, rot_euler=(0, 0, math.atan2(py, px)), col=col)
        cp.add_ring(f"PD_Shroud_{i}", 0.092, 0.062, 0.072, 16, (px, py, 0.14), pal["titanium_ceramic"], bevel=0.009, col=col)
        cp.add_cyl(f"PD_Hub_{i}", 0.024, 0.024, 0.075, 10, (px, py, 0.14), pal["gunmetal_dark"], bevel=0.004, col=col)
        cp.add_ring("PD_Glow_" + str(i), 0.050, 0.0465, 0.020, 16, (px, py, 0.145), pal["emissive_C"], bevel=0.0, col=col)
    # Crisp dorsal cyan core strip (<= 4.0% total emissive under strict validator!)
    cp.add_box("PD_CoreStrip", (0.055, 0.026, 0.024), (-0.03, 0.0, 0.258), pal["emissive_C"], bevel=0.0, col=col)
    # Forward twin utility pincers + nose pulse emitter (+X)
    for sgn in (-1, 1):
        cp.add_box(f"PD_Pincer_{sgn}", (0.15, 0.036, 0.045), (0.20, sgn * 0.078, 0.135), pal["machined_chrome"], bevel=0.006, rot_euler=(0, 0, -sgn * 0.18), col=col)
    cp.add_cyl("PD_Nose", 0.036, 0.022, 0.11, 10, (0.21, 0.0, 0.14), pal["anodized_C"], bevel=0.004, rot_euler=(0, math.pi * 0.5, 0), col=col)


# ---------------------------------------------------------------------------
# 8. Gate 0+ Cyber Terrain — CC0 Rock030 Basalt & Rocky Hills + Water/Shores
# ---------------------------------------------------------------------------
def build_plains_tile(variant: str, pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    mat = pal[f"basalt_{variant}"]
    bpy.ops.mesh.primitive_plane_add(size=1.2, location=(0.0, 0.0, 0.0))
    ground = bpy.context.active_object
    ground.name = f"BasaltGround_{variant}"
    ground.data.materials.append(mat)
    if ground.name not in col.objects:
        bpy.context.scene.collection.objects.unlink(ground)
        col.objects.link(ground)
    # Zero center-clumped pebbles so 4x2 / large maps never read as repeating polka-dots!


def build_rocky_tile(variant: str, pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    mat = pal[f"rocky_{variant}"]
    bpy.ops.mesh.primitive_plane_add(size=1.2, location=(0.0, 0.0, 0.0))
    ground = bpy.context.active_object
    ground.name = f"RockyGround_{variant}"
    ground.data.materials.append(mat)
    if ground.name not in col.objects:
        bpy.context.scene.collection.objects.unlink(ground)
        col.objects.link(ground)
    # Pure crisp CC0 Rock030 fractured slate (zero repeating center dots!)


def build_water_deep(pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    bpy.ops.mesh.primitive_plane_add(size=2.4, location=(0.0, 0.0, 0.0))
    obj = bpy.context.active_object
    obj.name = "CyberWaterDeep"
    obj.data.materials.append(pal["water_deep"])
    if obj.name not in col.objects:
        bpy.context.scene.collection.objects.unlink(obj)
        col.objects.link(obj)


def _add_armored_bank(name: str, y_edge: float, y_back: float, z_top: float, mat: bpy.types.Material, rz: float, phase: float, amp: float, col: bpy.types.Collection) -> bpy.types.Object:
    bm = bmesh.new()
    segs = 28
    ca, sa = math.cos(rz), math.sin(rz)

    def xform(x, y, z):
        return (x * ca - y * sa, x * sa + y * ca, z)

    top_f, top_b, bot_f = [], [], []
    for i in range(segs + 1):
        t = i / segs
        x = -0.62 + 1.24 * t
        ang = t * math.tau + phase
        wy = y_edge + amp * math.sin(ang) + amp * 0.4 * math.sin(ang * 2.0 + 0.7)
        top_f.append(bm.verts.new(xform(x, wy, z_top)))
        top_b.append(bm.verts.new(xform(x, y_back, z_top)))
        bot_f.append(bm.verts.new(xform(x, wy - 0.035, -0.02)))
    for i in range(segs):
        bm.faces.new((top_f[i], top_f[i + 1], top_b[i + 1], top_b[i]))
        bm.faces.new((bot_f[i], bot_f[i + 1], top_f[i + 1], top_f[i]))
    return cp._finish_mesh(name, bm, mat, col=col, smooth=False)


def build_water_shore(direction: str, pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    bpy.ops.mesh.primitive_plane_add(size=2.4, location=(0.0, 0.0, 0.0))
    water = bpy.context.active_object
    water.name = f"CyberShoreWater_{direction}"
    water.data.materials.append(pal["water_shallow"])
    if water.name not in col.objects:
        bpy.context.scene.collection.objects.unlink(water)
        col.objects.link(water)

    rot_map = {"n": 0.0, "w": math.pi * 0.5, "s": math.pi, "e": -math.pi * 0.5}
    phase_map = {"n": 0.2, "e": 1.3, "s": 2.4, "w": 3.6}
    rz = rot_map[direction]
    ph = phase_map[direction]
    ca, sa = math.cos(rz), math.sin(rz)

    def place(x, y, z):
        return (x * ca - y * sa, x * sa + y * ca, z)

    _add_armored_bank(f"ShoreFoam_{direction}", 0.14, 0.34, 0.012, pal["water_foam"], rz, ph, 0.045, col)
    _add_armored_bank(f"ShoreRock_{direction}", 0.22, 0.52, 0.042, pal["basalt_bank"], rz, ph + 0.1, 0.040, col)
    _add_armored_bank(f"ShoreTop_{direction}", 0.32, 0.72, 0.068, pal[f"basalt_{'abcd'['nesw'.index(direction)]}"], rz, ph + 0.2, 0.036, col)

    # Angular basalt shore rocks (periodic along edge!)
    rng = random.Random(hash(direction) & 0xFFFF)
    for i in range(6):
        bx = rng.uniform(-0.42, 0.42)
        by = rng.uniform(0.20, 0.34)
        r = rng.uniform(0.030, 0.058)
        for ox in (-1.0, 0.0, 1.0):
            cp.add_faceted_crystal(f"ShoreStone_{direction}_{i}_{ox}", r, place(bx + ox, by, 0.048), pal["basalt_bank"], seed=i * 19, scale=(1.15, 0.85, 0.46), jagged=0.30, col=col)


# ---------------------------------------------------------------------------
# 9. Full-Bleed Embedded Mineral Veins + 3D Bio-Canopy Wood + HD Props + Icons
# ---------------------------------------------------------------------------
def _add_leaf_puff(
    name: str,
    radius: float,
    loc: tuple[float, float, float],
    mat: bpy.types.Material,
    seed: int,
    col: bpy.types.Collection,
) -> bpy.types.Object:
    """Organic bumpy foliage crown puff (subdiv 2, soft-shaded organic leaf lobes)."""
    rng = random.Random(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=radius)
    for v in bm.verts:
        ang = math.atan2(v.co.y, v.co.x)
        lobe = 1.0 + 0.16 * math.sin(ang * 5.0 + seed * 0.7) + rng.uniform(-0.10, 0.12)
        v.co.x *= lobe
        v.co.y *= lobe
        v.co.z *= 0.52 * (0.90 + rng.uniform(-0.10, 0.12))
    return cp._finish_mesh(name, bm, mat, col=col, smooth=True)


def _build_canopy_cluster(
    prefix: str,
    crowns: list[tuple[float, float, float, float, bpy.types.Material, int]],
    pal: dict[str, bpy.types.Material],
    col: bpy.types.Collection,
) -> None:
    """Builds a lush, self-shadowed multi-lobe organic alien forest canopy cluster."""
    for idx, (cx, cy, cz, rad, mat, sd) in enumerate(crowns):
        cp.add_cyl(f"{prefix}_Stem_{idx}", rad * 0.20, rad * 0.14, max(0.08, cz), 7, (cx, cy, cz * 0.45), pal["trunk_bark"], bevel=0.004, col=col, smooth=False)
        # Ring of 4–5 overlapping bumpy leaf lobes for organic foliage silhouette!
        obj_b = _add_leaf_puff(f"{prefix}_Base_{idx}", rad * 0.92, (cx, cy, cz), pal["canopy_dark"], sd, col)
        obj_b.location = (cx, cy, cz)
        for j in range(4):
            ang = (j / 4.0) * math.tau + sd * 0.37
            ox, oy = math.cos(ang) * rad * 0.38, math.sin(ang) * rad * 0.38
            p = _add_leaf_puff(f"{prefix}_Lobe_{idx}_{j}", rad * 0.54, (0, 0, 0), mat if j != 1 else pal["canopy_dark"], sd + j * 11, col)
            p.location = (cx + ox, cy + oy, cz + rad * 0.18 + (0.02 if j % 2 == 0 else -0.01))
        top = _add_leaf_puff(f"{prefix}_Top_{idx}", rad * 0.52, (0, 0, 0), pal["canopy_bright"], sd + 43, col)
        top.location = (cx - rad * 0.14, cy + rad * 0.12, cz + rad * 0.36)


def build_vein_tile(kind: str, pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    """
    QA-SD-02: Full-bleed opaque 64x64 sculpted 3D ore outcrops embedded into matte
    dark basalt substrate — ZERO Voronoi spiderwebs or honeycomb cracks!
    Uses 26 overlapping medium-to-large angular chunks wrapped toroidally (3x3 copies)
    for 100% mathematically seamless edges.
    """
    bpy.ops.mesh.primitive_plane_add(size=1.2, location=(0.0, 0.0, 0.0))
    slab = bpy.context.active_object
    slab.name = f"OreSub_{kind}"
    slab.data.materials.append(pal[f"vein_{kind}"])
    if slab.name not in col.objects:
        bpy.context.scene.collection.objects.unlink(slab)
        col.objects.link(slab)

    # Pair of natural ore chunk materials matching resource icon palette!
    mat_pairs = {
        "stone": (pal["nug_stone_a"], pal["nug_stone_b"], 0.45, 107),
        "iron_ore": (pal["nug_iron_steel"], pal["nug_iron_rust"], 0.48, 211),
        "copper_ore": (pal["nug_copper_a"], pal["nug_copper_ox"], 0.28, 313),
        "coal": (pal["nug_coal_a"], pal["nug_coal_b"], 0.40, 419),
    }
    m_pri, m_sec, sec_prob, seed_base = mat_pairs[kind]
    rng = random.Random(seed_base)

    # Stratified jittered grid (5x5 + 2 hero chunks = 27 nuggets) for even organic density!
    centers: list[tuple[float, float, float, float, float, bpy.types.Material, int]] = []
    for gy in range(5):
        for gx in range(5):
            cx = -0.40 + gx * 0.20 + rng.uniform(-0.065, 0.065)
            cy = -0.40 + gy * 0.20 + rng.uniform(-0.065, 0.065)
            rad = rng.uniform(0.088, 0.148)
            sx = rng.uniform(0.95, 1.32)
            sy = rng.uniform(0.75, 1.05)
            rz = rng.uniform(0.0, math.tau)
            mat = m_sec if rng.random() < sec_prob else m_pri
            centers.append((cx, cy, rad, sx, sy, mat, seed_base + gy * 37 + gx * 17))
            # Slightly overlap a smaller companion chip next to every 3rd boulder
            if (gx + gy * 5) % 3 == 0:
                centers.append((
                    (cx + rng.uniform(-0.09, 0.09) + 0.5) % 1.0 - 0.5,
                    (cy + rng.uniform(-0.09, 0.09) + 0.5) % 1.0 - 0.5,
                    rng.uniform(0.055, 0.082),
                    rng.uniform(0.9, 1.25),
                    rng.uniform(0.75, 1.1),
                    m_pri if mat is m_sec else m_sec,
                    seed_base + 500 + gx * 19 + gy * 29,
                ))

    # Wrap chunks across boundaries (-1, 0, +1) so edges are 100% seamless!
    for idx, (cx, cy, rad, sx, sy, mat, sd) in enumerate(centers):
        rz = (sd * 1.17) % math.tau
        sz = 0.42 if rad > 0.11 else 0.36
        cz = 0.008 - rad * 0.06  # Partially buried naturally into rock substrate!
        ox_list = [0.0]
        if cx < -0.28:
            ox_list.append(1.0)
        elif cx > 0.28:
            ox_list.append(-1.0)
        oy_list = [0.0]
        if cy < -0.28:
            oy_list.append(1.0)
        elif cy > 0.28:
            oy_list.append(-1.0)
        for ox in ox_list:
            for oy in oy_list:
                obj = cp.add_faceted_crystal(
                    f"OreNug_{kind}_{idx}_{int(ox)}_{int(oy)}",
                    rad, (cx + ox, cy + oy, cz), mat,
                    seed=sd, scale=(sx, sy, sz), jagged=0.30, col=col,
                )
                obj.rotation_euler = (0.0, 0.0, rz)


def build_prop_tree_a(pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    """HD 3D lush multi-tier pine/conifer prop (64x64 transparent + crisp rim)."""
    cp.add_cyl("PTreeA_Trunk", 0.075, 0.04, 0.34, 8, (0.0, 0.0, 0.12), pal["trunk_bark"], bevel=0.005, col=col, smooth=False)
    for tier, (rad, z, mat, sd, n_lobes) in enumerate([
        (0.32, 0.14, pal["canopy_dark"], 101, 7),
        (0.25, 0.24, pal["canopy_mid"], 117, 6),
        (0.17, 0.33, pal["canopy_bright"], 131, 5),
    ]):
        core = _add_leaf_puff(f"PTreeA_Core_{tier}", rad * 0.68, (0, 0, 0), mat, sd, col)
        core.location = (-tier * 0.015, tier * 0.015, z)
        for j in range(n_lobes):
            ang = (j / n_lobes) * math.tau + tier * 0.55
            p = _add_leaf_puff(f"PTreeA_B_{tier}_{j}", rad * 0.42, (0, 0, 0), mat if j % 2 == 0 else pal["canopy_dark"], sd + j * 9, col)
            p.location = (-tier * 0.015 + math.cos(ang) * rad * 0.54, tier * 0.015 + math.sin(ang) * rad * 0.54, z)
    tip = _add_leaf_puff("PTreeA_Tip", 0.11, (0, 0, 0), pal["canopy_bright"], 157, col)
    tip.location = (-0.03, 0.03, 0.41)


def build_prop_tree_b(pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    """HD 3D mossy twin-crown shrub/canopy prop (64x64 transparent + crisp rim)."""
    crowns = [
        (-0.14, -0.06, 0.12, 0.24, pal["canopy_mid"], 201),
        (0.16, 0.08, 0.11, 0.21, pal["canopy_dark"], 221),
        (0.04, -0.14, 0.09, 0.15, pal["canopy_mid"], 241),
    ]
    _build_canopy_cluster("PTreeB", crowns, pal, col)


def build_prop_rock_a(pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    """HD 3D angular fractured basalt rock outcrop prop (64x64 transparent + crisp rim)."""
    rocks = [
        (-0.04, 0.02, 0.10, 0.26, (1.24, 0.92, 0.72), 301, pal["prop_rock_mat"]),
        (0.20, -0.12, 0.07, 0.17, (1.05, 0.88, 0.62), 317, pal["basalt_bank"]),
        (-0.22, -0.14, 0.06, 0.13, (0.96, 1.12, 0.56), 331, pal["prop_rock_mat"]),
    ]
    for i, (rx, ry, rz, rad, scl, sd, mat) in enumerate(rocks):
        cp.add_faceted_crystal(f"PRockA_{i}", rad, (rx, ry, rz), mat, seed=sd, scale=scl, jagged=0.36, col=col)


def build_deposit(kind: str, pal: dict[str, bpy.types.Material], col: bpy.types.Collection, icon_mode: bool = False) -> None:
    # Full-bleed opaque floor-embedded mineral veins for map tiles!
    if not icon_mode and kind in ("stone", "iron_ore", "copper_ore", "coal"):
        build_vein_tile(kind, pal, col)
        return

    # Layered 3D bio-canopy cluster for wood resource deposit on map!
    if not icon_mode and kind == "wood":
        crowns = [
            (-0.15, 0.12, 0.13, 0.24, pal["canopy_mid"], 401),
            (0.18, 0.08, 0.12, 0.21, pal["canopy_mid"], 419),
            (-0.06, -0.18, 0.11, 0.20, pal["canopy_mid"], 439),
            (0.17, -0.18, 0.09, 0.15, pal["canopy_dark"], 457),
        ]
        _build_canopy_cluster("DepWood", crowns, pal, col)
        return

    # Isolated 3/4 tilted objects for crisp UI & belt icons!
    sc = 1.08 if icon_mode else 0.94

    if kind == "stone":
        specs = [
            (0.0, 0.02, 0.09, 0.22, (1.12, 0.92, 0.74), 11, pal["ore_stone_host"]),
            (-0.22, -0.13, 0.07, 0.16, (0.94, 1.06, 0.72), 22, pal["ore_stone_crystal"]),
            (0.23, -0.10, 0.06, 0.15, (1.06, 0.88, 0.68), 33, pal["ore_stone_host"]),
            (-0.15, 0.21, 0.06, 0.14, (0.92, 1.04, 0.70), 44, pal["ore_stone_crystal"]),
            (0.19, 0.19, 0.05, 0.12, (1.02, 0.92, 0.64), 55, pal["ore_stone_host"]),
        ]
        for i, (x, y, z, r, scl, sd, m) in enumerate(specs):
            cp.add_faceted_crystal(f"Stone_{i}", r * sc, (x * sc, y * sc, z * sc), m, seed=sd, scale=scl, jagged=0.28, col=col)

    elif kind == "iron_ore":
        host = [
            (-0.08, -0.02, 0.08, 0.21, (1.12, 0.92, 0.72), 101),
            (0.20, -0.12, 0.06, 0.15, (0.95, 1.05, 0.66), 102),
            (-0.20, 0.19, 0.05, 0.13, (1.02, 0.92, 0.64), 103),
        ]
        veins = [
            (0.05, 0.05, 0.13, 0.14, (1.20, 0.78, 0.92), 111),
            (0.18, 0.13, 0.09, 0.12, (0.90, 1.12, 0.86), 112),
            (-0.19, -0.15, 0.08, 0.12, (1.08, 0.84, 0.82), 113),
            (0.04, -0.24, 0.06, 0.09, (1.0, 0.92, 0.80), 114),
        ]
        for i, (x, y, z, r, scl, sd) in enumerate(host):
            cp.add_faceted_crystal(f"IronHost_{i}", r * sc, (x * sc, y * sc, z * sc), pal["ore_iron_host"], seed=sd, scale=scl, jagged=0.30, col=col)
        for i, (x, y, z, r, scl, sd) in enumerate(veins):
            cp.add_faceted_crystal(f"IronVein_{i}", r * sc, (x * sc, y * sc, z * sc), pal["ore_iron_vein"], seed=sd, scale=scl, jagged=0.36, col=col)

    elif kind == "copper_ore":
        host = [
            (-0.08, -0.04, 0.07, 0.21, (1.10, 0.96, 0.68), 201),
            (0.20, -0.14, 0.06, 0.15, (0.95, 1.05, 0.66), 202),
            (-0.20, 0.18, 0.05, 0.13, (1.0, 0.90, 0.62), 203),
        ]
        veins = [
            (0.03, 0.05, 0.13, 0.14, (1.18, 0.80, 0.90), 211),
            (0.18, 0.14, 0.09, 0.12, (0.90, 1.12, 0.85), 212),
            (-0.18, -0.15, 0.08, 0.12, (1.08, 0.82, 0.82), 213),
            (0.06, -0.24, 0.06, 0.09, (1.0, 0.92, 0.78), 214),
        ]
        for i, (x, y, z, r, scl, sd) in enumerate(host):
            cp.add_faceted_crystal(f"CopperHost_{i}", r * sc, (x * sc, y * sc, z * sc), pal["ore_copper_host"], seed=sd, scale=scl, jagged=0.32, col=col)
        for i, (x, y, z, r, scl, sd) in enumerate(veins):
            cp.add_faceted_crystal(f"CopperVein_{i}", r * sc, (x * sc, y * sc, z * sc), pal["ore_copper_vein"], seed=sd, scale=scl, jagged=0.38, col=col)

    elif kind == "coal":
        specs = [
            (0.0, 0.02, 0.10, 0.21, (1.12, 0.86, 0.82), 301),
            (-0.22, -0.12, 0.07, 0.15, (0.88, 1.15, 0.74), 302),
            (0.22, -0.09, 0.07, 0.15, (1.05, 0.82, 0.76), 303),
            (-0.13, 0.22, 0.06, 0.13, (0.92, 1.04, 0.72), 304),
            (0.18, 0.20, 0.05, 0.12, (1.08, 0.85, 0.70), 305),
        ]
        for i, (x, y, z, r, scl, sd) in enumerate(specs):
            cp.add_faceted_crystal(f"Coal_{i}", r * sc, (x * sc, y * sc, z * sc), pal["ore_coal"], seed=sd, scale=scl, jagged=0.38, col=col)

    elif kind == "wood":
        # Engineered composite-timber bundle strapped with dark steel bands!
        logs = [
            ((0.0, -0.05, 0.095), 0.102, 0.64, 0.20),
            ((-0.02, 0.15, 0.092), 0.094, 0.56, -0.16),
            ((0.03, -0.14, 0.195 if icon_mode else 0.090), 0.088, 0.52, 0.08),
        ]
        for i, ((lx, ly, lz), rad, ln, rz) in enumerate(logs):
            x, y, z = lx * sc, ly * sc, lz * sc
            r, length = rad * sc, ln * sc
            cp.add_cyl(f"CompLog_{i}", r, r, length, 8, (x, y, z), pal["wood_composite"], bevel=0.008, rot_euler=(0, math.pi * 0.5, rz), col=col, smooth=False)
            # Steel strap band around log middle
            cp.add_cyl(f"Strap_{i}", r * 1.06, r * 1.06, 0.065 * sc, 8, (x, y, z), pal["gunmetal_dark"], bevel=0.004, rot_euler=(0, math.pi * 0.5, rz), col=col, smooth=False)
            ca, sa = math.cos(rz), math.sin(rz)
            for sgn in (-1, 1):
                cp.add_cyl(f"LogEnd_{i}_{sgn}", r * 0.80, r * 0.80, 0.012, 8, (x + sgn * ca * length * 0.502, y + sgn * sa * length * 0.502, z), pal["wood_core"], bevel=0.0, rot_euler=(0, math.pi * 0.5, rz), col=col, smooth=False)

    elif kind == "iron_ingot":
        # 3 precision-machined chamfered titanium-iron ingots with recessed cyber stamp groove
        bars = [
            ((0.0, -0.14, 0.075), 0.04),
            ((0.0, 0.14, 0.075), -0.05),
            ((0.0, 0.0, 0.215), 0.14),
        ]
        for i, ((bx, by, bz), rz) in enumerate(bars):
            cp.add_box(f"Ingot_{i}", (0.58, 0.23, 0.135), (bx, by, bz), pal["ingot_iron"], bevel=0.024, taper_top=0.76, rot_euler=(0, 0, rz), col=col)
            cp.add_box(f"IngotGroove_{i}", (0.30, 0.072, 0.022), (bx, by, bz + 0.068), pal["gunmetal_dark"], bevel=0.005, rot_euler=(0, 0, rz), col=col)
