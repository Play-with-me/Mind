"""
JX-04 Ultra-HD (128px/tile) Connected Network Kits for Blender 4.5.18 LTS Cycles.
Builds high-detail Tactical Neo-Cyber (80/15/5) geometry strictly inside `col` (BuildRoot).

Coordinate Convention (Top-down Ortho, +X = East, +Y = North = Godot -Y, -Y = South = Godot +Y):
- straight (_idle) : West (-X)  -> East (+X)
- bend_l           : North (+Y) -> East (+X)  (left relative to East = North)
- bend_r           : South (-Y) -> East (+X)  (right relative to East = South)
- t_l              : West (-X) + North (+Y) -> East (+X)
- t_r              : West (-X) + South (-Y) -> East (+X)
- cross            : West (-X) + North (+Y) + South (-Y) -> East (+X)

Bitmask Convention (4x4 Atlas, N=1, E=2, S=4, W=8):
- bit 1 (N): +Y in Blender
- bit 2 (E): +X in Blender
- bit 4 (S): -Y in Blender
- bit 8 (W): -X in Blender
"""
from __future__ import annotations

import math
import bmesh
import bpy
from mathutils import Vector
import cyber_parts as cp


# ---------------------------------------------------------------------------
# Internal Curve / Sweep Helpers for Razor-Sharp Seamless Bends & Flanges
# ---------------------------------------------------------------------------

def _sweep_profile(
    name: str,
    center_pts: list[tuple[float, float]],
    profile_yz: list[tuple[float, float]],
    mat: bpy.types.Material,
    col: bpy.types.Collection,
    closed_profile: bool = True,
    cap_ends: bool = True,
    smooth: bool = False,
) -> bpy.types.Object:
    """
    Sweeps a 2D cross-section (lateral offset, Z height) along a 2D XY centerline.
    Lateral offset is +left of tangent direction.
    """
    n_pts = len(center_pts)
    n_prof = len(profile_yz)
    bm = bmesh.new()
    rings: list[list[bmesh.types.BMVert]] = []

    for i in range(n_pts):
        p = Vector((center_pts[i][0], center_pts[i][1], 0.0))
        if i == 0:
            t = Vector((center_pts[1][0] - center_pts[0][0], center_pts[1][1] - center_pts[0][1], 0.0))
        elif i == n_pts - 1:
            t = Vector((center_pts[-1][0] - center_pts[-2][0], center_pts[-1][1] - center_pts[-2][1], 0.0))
        else:
            t = Vector((center_pts[i + 1][0] - center_pts[i - 1][0], center_pts[i + 1][1] - center_pts[i - 1][1], 0.0))
        if t.length < 1e-6:
            t = Vector((1.0, 0.0, 0.0))
        else:
            t.normalize()
        left = Vector((-t.y, t.x, 0.0))
        ring = []
        for lat, z in profile_yz:
            v = p + left * lat + Vector((0.0, 0.0, z))
            ring.append(bm.verts.new((v.x, v.y, v.z)))
        rings.append(ring)

    limit = n_prof if closed_profile else n_prof - 1
    for i in range(n_pts - 1):
        r0 = rings[i]
        r1 = rings[i + 1]
        for j in range(limit):
            jn = (j + 1) % n_prof
            bm.faces.new((r0[j], r1[j], r1[jn], r0[jn]))

    if cap_ends and closed_profile and n_prof >= 3:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])

    return cp._finish_mesh(name, bm, mat, col=col, smooth=smooth)


def _arc_points(cx: float, cy: float, r: float, a0: float, a1: float, segs: int = 18) -> list[tuple[float, float]]:
    pts = []
    for i in range(segs + 1):
        a = a0 + (a1 - a0) * (i / segs)
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return pts


def _straight_points(x0: float, y0: float, x1: float, y1: float, segs: int = 8) -> list[tuple[float, float]]:
    return [(x0 + (x1 - x0) * (i / segs), y0 + (y1 - y0) * (i / segs)) for i in range(segs + 1)]


def _sample_polyline_at_s(pts: list[tuple[float, float]], s: float) -> tuple[float, float, float]:
    """Returns (x, y, heading_rad) at normalized arclength s in [0, 1] along polyline (extrapolates cleanly outside [0, 1])."""
    if len(pts) < 2:
        return (0.0, 0.0, 0.0)
    dists = [0.0]
    for i in range(1, len(pts)):
        dx = pts[i][0] - pts[i - 1][0]
        dy = pts[i][1] - pts[i - 1][1]
        dists.append(dists[-1] + math.hypot(dx, dy))
    total = dists[-1]
    if total < 1e-6:
        return (pts[0][0], pts[0][1], 0.0)
    target = s * total
    if target < 0.0:
        ang = math.atan2(pts[1][1] - pts[0][1], pts[1][0] - pts[0][0])
        return (pts[0][0] + math.cos(ang) * target, pts[0][1] + math.sin(ang) * target, ang)
    if target > total:
        ang = math.atan2(pts[-1][1] - pts[-2][1], pts[-1][0] - pts[-2][0])
        overshoot = target - total
        return (pts[-1][0] + math.cos(ang) * overshoot, pts[-1][1] + math.sin(ang) * overshoot, ang)
    for i in range(1, len(pts)):
        if target <= dists[i] or i == len(pts) - 1:
            seg = max(1e-6, dists[i] - dists[i - 1])
            u = (target - dists[i - 1]) / seg
            x = pts[i - 1][0] + (pts[i][0] - pts[i - 1][0]) * u
            y = pts[i - 1][1] + (pts[i][1] - pts[i - 1][1]) * u
            ang = math.atan2(pts[i][1] - pts[i - 1][1], pts[i][0] - pts[i - 1][0])
            return (x, y, ang)
    return (pts[-1][0], pts[-1][1], 0.0)


def _v1_rail_profile(side: int) -> list[tuple[float, float]]:
    """Beveled outer twin mag-lev rail cross section (side = +1 left or -1 right)."""
    s = float(side)
    pts = [
        (s * 0.265, 0.00),
        (s * 0.415, 0.00),
        (s * 0.415, 0.14),
        (s * 0.375, 0.18),
        (s * 0.285, 0.18),
        (s * 0.265, 0.14),
    ]
    return pts if side > 0 else list(reversed(pts))


def _v1_lip_profile(side: int) -> list[tuple[float, float]]:
    s = float(side)
    pts = [
        (s * 0.252, 0.155),
        (s * 0.298, 0.155),
        (s * 0.298, 0.202),
        (s * 0.252, 0.202),
    ]
    return pts if side > 0 else list(reversed(pts))


def _v1_guide_profile(side: int) -> list[tuple[float, float]]:
    s = float(side)
    pts = [
        (s * 0.162, 0.088),
        (s * 0.170, 0.088),
        (s * 0.170, 0.102),
        (s * 0.162, 0.102),
    ]
    return pts if side > 0 else list(reversed(pts))


def _v1_bed_profile(half_w: float = 0.32) -> list[tuple[float, float]]:
    return [(-half_w, 0.0), (half_w, 0.0), (half_w, 0.082), (-half_w, 0.082)]


# ---------------------------------------------------------------------------
# 1. V1 Mag-Lev Conveyor (6 Shapes + 8-Frame Curved Slat Strips + Dock)
# ---------------------------------------------------------------------------

def _add_v1_branch_bed(name: str, pts: list[tuple[float, float]], pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    _sweep_profile(f"{name}_Bed", pts, _v1_bed_profile(0.32), pal["carbon_hex"], col)
    # Recessed guide seams (<= 4.2% emissive total!)
    for sgn in (-1, 1):
        _sweep_profile(f"{name}_Guide_{sgn}", pts, _v1_guide_profile(sgn), pal["emissive_V"], col)


def _add_v1_edge_clamp(name: str, x: float, y: float, rot_z: float, pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    cp.add_box(f"{name}_Clamp", (0.10, 0.065, 0.095), (x, y, 0.048), pal["anodized_V"], bevel=0.008, rot_euler=(0, 0, rot_z), col=col)


def build_v1_shape(shape: str, pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    """
    6-shape Mag-Lev Conveyor, edge-to-edge flush at ±0.50 BU, ZERO baked static arrows,
    NO silhouette rim so connected chains seal cleanly!
    """
    if shape == "straight":
        pts = _straight_points(-0.56, 0.0, 0.56, 0.0, segs=6)
        _add_v1_branch_bed("V1S", pts, pal, col)
        for sgn in (-1, 1):
            _sweep_profile(f"V1S_Rail_{sgn}", pts, _v1_rail_profile(sgn), pal["armor_slate"], col)
            _sweep_profile(f"V1S_Lip_{sgn}", pts, _v1_lip_profile(sgn), pal["gunmetal_dark"], col)
        for sx in (-0.34, 0.34):
            for sy in (-0.435, 0.435):
                _add_v1_edge_clamp(f"V1S_{sx}_{sy}", sx, sy, 0.0, pal, col)
        return

    if shape in ("bend_l", "bend_r"):
        # bend_l: enters North (+Y=0.5), exits East (+X=0.5), arc center (0.5, 0.5), radius 0.5
        # bend_r: enters South (-Y=-0.5), exits East (+X=0.5), arc center (0.5, -0.5), radius 0.5
        cy = 0.5 if shape == "bend_l" else -0.5
        a0 = math.pi
        a1 = 1.5 * math.pi if shape == "bend_l" else 0.5 * math.pi
        # Extend straight stubs slightly past ±0.50 for zero AA edge gap
        arc = _arc_points(0.5, cy, 0.5, a0, a1, segs=22)
        if shape == "bend_l":
            pts = [(0.0, 0.56)] + arc + [(0.56, 0.0)]
        else:
            pts = [(0.0, -0.56)] + arc + [(0.56, 0.0)]
        _add_v1_branch_bed(f"V1_{shape}", pts, pal, col)
        for sgn in (-1, 1):
            _sweep_profile(f"V1_{shape}_Rail_{sgn}", pts, _v1_rail_profile(sgn), pal["armor_slate"], col)
            _sweep_profile(f"V1_{shape}_Lip_{sgn}", pts, _v1_lip_profile(sgn), pal["gunmetal_dark"], col)
        # Outer corner armored gusset housing
        gx = -0.34
        gy = -0.34 if shape == "bend_l" else 0.34
        cp.add_box(f"V1_{shape}_CornerBracket", (0.28, 0.28, 0.14), (gx, gy, 0.07), pal["carbon_hex"], bevel=0.018, taper_top=0.82, col=col)
        cp.add_box(f"V1_{shape}_CornerTrim", (0.14, 0.14, 0.05), (gx, gy, 0.155), pal["anodized_V"], bevel=0.008, rot_euler=(0, 0, math.pi * 0.25), col=col)
        # Inner corner pivot post kept strictly inside port boundary (<= 0.44 BU)
        ix, iy = 0.37, (0.37 if shape == "bend_l" else -0.37)
        cp.add_cyl(f"V1_{shape}_Pivot", 0.068, 0.060, 0.22, 12, (ix, iy, 0.11), pal["gunmetal_dark"], bevel=0.01, col=col)
        cp.add_cyl(f"V1_{shape}_PivotCap", 0.036, 0.036, 0.24, 10, (ix, iy, 0.12), pal["machined_chrome"], bevel=0.005, col=col)
        return

    if shape in ("t_l", "t_r", "cross"):
        has_n = shape in ("t_l", "cross")
        has_s = shape in ("t_r", "cross")
        # Main West -> East dark bed
        pts_we = _straight_points(-0.56, 0.0, 0.56, 0.0, segs=6)
        _add_v1_branch_bed(f"V1_{shape}_WE", pts_we, pal, col)

        # Open side rails cleanly ONLY where there is NO branch!
        if not has_n:
            _sweep_profile(f"V1_{shape}_RailN", pts_we, _v1_rail_profile(1), pal["armor_slate"], col)
            _sweep_profile(f"V1_{shape}_LipN", pts_we, _v1_lip_profile(1), pal["gunmetal_dark"], col)
            for sx in (-0.34, 0.34):
                _add_v1_edge_clamp(f"V1_{shape}_CN_{sx}", sx, 0.435, 0.0, pal, col)
        if not has_s:
            _sweep_profile(f"V1_{shape}_RailS", pts_we, _v1_rail_profile(-1), pal["armor_slate"], col)
            _sweep_profile(f"V1_{shape}_LipS", pts_we, _v1_lip_profile(-1), pal["gunmetal_dark"], col)
            for sx in (-0.34, 0.34):
                _add_v1_edge_clamp(f"V1_{shape}_CS_{sx}", sx, -0.435, 0.0, pal, col)

        # North branch bed & short corner rail bollards
        if has_n:
            pts_n = _straight_points(0.0, 0.56, 0.0, 0.0, segs=4)
            _sweep_profile(f"V1_{shape}_BedN", pts_n, _v1_bed_profile(0.32), pal["carbon_hex"], col)
            pts_ng = _straight_points(0.0, 0.56, 0.0, 0.22, segs=3)
            for sgn in (-1, 1):
                _sweep_profile(f"V1_{shape}_NG_{sgn}", pts_ng, _v1_guide_profile(sgn), pal["emissive_V"], col)
            # Corner armored rail stubs framing North mouth (leaving 0.53 BU inner channel completely open!)
            for sx in (-1, 1):
                cp.add_box(f"V1_{shape}_NStubY_{sx}", (0.15, 0.28, 0.175), (sx * 0.34, 0.42, 0.088), pal["armor_slate"], bevel=0.015, taper_top=0.84, col=col)
                cp.add_box(f"V1_{shape}_NStubX_{sx}", (0.28, 0.15, 0.175), (sx * 0.42, 0.34, 0.088), pal["armor_slate"], bevel=0.015, taper_top=0.84, col=col)
                cp.add_cyl(f"V1_{shape}_NBoll_{sx}", 0.068, 0.056, 0.22, 8, (sx * 0.34, 0.34, 0.11), pal["gunmetal_dark"], bevel=0.01, col=col)
                cp.add_cyl(f"V1_{shape}_NCap_{sx}", 0.032, 0.032, 0.24, 8, (sx * 0.34, 0.34, 0.12), pal["anodized_V"], bevel=0.004, col=col)

        # South branch bed & short corner rail bollards
        if has_s:
            pts_s = _straight_points(0.0, -0.56, 0.0, 0.0, segs=4)
            _sweep_profile(f"V1_{shape}_BedS", pts_s, _v1_bed_profile(0.32), pal["carbon_hex"], col)
            pts_sg = _straight_points(0.0, -0.56, 0.0, -0.22, segs=3)
            for sgn in (-1, 1):
                _sweep_profile(f"V1_{shape}_SG_{sgn}", pts_sg, _v1_guide_profile(sgn), pal["emissive_V"], col)
            for sx in (-1, 1):
                cp.add_box(f"V1_{shape}_SStubY_{sx}", (0.15, 0.28, 0.175), (sx * 0.34, -0.42, 0.088), pal["armor_slate"], bevel=0.015, taper_top=0.84, col=col)
                cp.add_box(f"V1_{shape}_SStubX_{sx}", (0.28, 0.15, 0.175), (sx * 0.42, -0.34, 0.088), pal["armor_slate"], bevel=0.015, taper_top=0.84, col=col)
                cp.add_cyl(f"V1_{shape}_SBoll_{sx}", 0.068, 0.056, 0.22, 8, (sx * 0.34, -0.34, 0.11), pal["gunmetal_dark"], bevel=0.01, col=col)
                cp.add_cyl(f"V1_{shape}_SCap_{sx}", 0.032, 0.032, 0.24, 8, (sx * 0.34, -0.34, 0.12), pal["anodized_V"], bevel=0.004, col=col)
        return


def _add_single_tread_slat(name: str, x: float, y: float, ang: float, pal: dict[str, bpy.types.Material], col: bpy.types.Collection, scale_len: float = 1.0) -> None:
    """Single crisp dark-toned roller slat + recessed grip + subtle accent chevron pointing +local X (0 white stripes)."""
    ca, sa = math.cos(ang), math.sin(ang)

    def lpos(lx: float, ly: float, lz: float) -> tuple[float, float, float]:
        return (x + lx * ca - ly * sa, y + lx * sa + ly * ca, lz)

    slat_mat = pal.get("tread_base", pal["slate_1"])
    rib_mat = pal.get("tread_rib", pal["slate_2"])
    cp.add_box(f"{name}_S", (0.105, 0.42 * scale_len, 0.042), lpos(0.0, 0.0, 0.046), slat_mat, bevel=0.007, taper_top=0.82, rot_euler=(0, 0, ang), col=col)
    cp.add_box(f"{name}_G", (0.036, 0.34 * scale_len, 0.024), lpos(-0.014, 0.0, 0.072), rib_mat, bevel=0.004, rot_euler=(0, 0, ang), col=col)
    for sgn in (-1, 1):
        cp.add_box(
            f"{name}_C_{sgn}",
            (0.062, 0.016, 0.016),
            lpos(0.022, sgn * 0.088 * scale_len, 0.076),
            pal["emissive_V"],
            bevel=0.0,
            rot_euler=(0.0, 0.0, ang - sgn * math.radians(32.0)),
            col=col,
        )


def build_v1_tread_frame(shape: str, frame: int, pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    """
    Renders ONE animation frame (frame in 0..7) of the transparent scrolling slats.
    Uses S = 4 slats per 1.0 BU tile (0.25 BU slat pitch), advancing smoothly by 1/8 pitch
    per frame with zero endpoint clamping (0 frozen edge slats).
    """
    phase = (frame % 8) / 8.0

    def place_along(pts: list[tuple[float, float]], prefix: str, count: int = 4, scale_len: float = 1.0, clip_box: float = 0.54) -> None:
        step = 1.0 / float(count)
        for i in range(-1, count + 2):
            s = (i + phase) * step
            px, py, ang = _sample_polyline_at_s(pts, s)
            if abs(px) <= clip_box and abs(py) <= clip_box:
                _add_single_tread_slat(f"{prefix}_{i}", px, py, ang, pal, col, scale_len=scale_len)

    if shape == "straight":
        place_along(_straight_points(-0.5, 0.0, 0.5, 0.0, 8), "VT_S", count=4)
    elif shape == "bend_l":
        pts = _arc_points(0.5, 0.5, 0.5, math.pi, 1.5 * math.pi, segs=24)
        place_along(pts, "VT_BL", count=4, scale_len=0.90)
    elif shape == "bend_r":
        pts = _arc_points(0.5, -0.5, 0.5, math.pi, 0.5 * math.pi, segs=24)
        place_along(pts, "VT_BR", count=4, scale_len=0.90)
    elif shape == "t_l":
        place_along(_straight_points(-0.5, 0.0, 0.5, 0.0, 8), "VT_TL_WE", count=4)
        place_along(_straight_points(0.0, 0.5, 0.0, 0.0, 6), "VT_TL_N", count=2, scale_len=0.86, clip_box=0.52)
    elif shape == "t_r":
        place_along(_straight_points(-0.5, 0.0, 0.5, 0.0, 8), "VT_TR_WE", count=4)
        place_along(_straight_points(0.0, -0.5, 0.0, 0.0, 6), "VT_TR_S", count=2, scale_len=0.86, clip_box=0.52)
    elif shape == "cross":
        place_along(_straight_points(-0.5, 0.0, 0.5, 0.0, 8), "VT_X_WE", count=4)
        place_along(_straight_points(0.0, 0.5, 0.0, 0.0, 6), "VT_X_N", count=2, scale_len=0.84, clip_box=0.52)
        place_along(_straight_points(0.0, -0.5, 0.0, 0.0, 6), "VT_X_S", count=2, scale_len=0.84, clip_box=0.52)


def build_v1_dock(pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    """Sleek chamfered magnetic coupler collar seated at East (+X = +0.44) dock edge."""
    # Main collar bar spanning conveyor width across East face
    cp.add_box("V1D_Frame", (0.20, 0.86, 0.25), (0.41, 0.0, 0.125), pal["gunmetal_dark"], bevel=0.018, taper_top=0.88, col=col)
    cp.add_box("V1D_Arch", (0.14, 0.62, 0.28), (0.42, 0.0, 0.14), pal["carbon_hex"], bevel=0.012, col=col)
    # Recessed dark dock mouth
    cp.add_box("V1D_Mouth", (0.12, 0.48, 0.14), (0.43, 0.0, 0.10), pal["dark_glass"], bevel=0.004, col=col)
    # Side magnetic jaw clamps
    for sgn in (-1, 1):
        cp.add_box(f"V1D_Jaw_{sgn}", (0.28, 0.14, 0.27), (0.37, sgn * 0.35, 0.135), pal["armor_slate"], bevel=0.014, taper_top=0.82, col=col)
        cp.add_cyl(f"V1D_Bolt_{sgn}", 0.045, 0.038, 0.30, 8, (0.41, sgn * 0.35, 0.15), pal["machined_chrome"], bevel=0.005, col=col)
    # Thin anodized teal status strip along coupler crown
    cp.add_box("V1D_Strip", (0.045, 0.46, 0.025), (0.38, 0.0, 0.275), pal["anodized_V"], bevel=0.004, col=col)
    cp.add_box("V1D_Led", (0.024, 0.18, 0.018), (0.39, 0.0, 0.292), pal["emissive_V"], bevel=0.0, col=col)


# ---------------------------------------------------------------------------
# 2. Junctions & Logistics (V4 Overpass, V5 Distributor, V6 Bridge, V7 Unloader)
# ---------------------------------------------------------------------------

def build_v4_bridge_cross(pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    """Unmistakable 2-level orthogonal overpass (West-East elevated deck over North-South underpass)."""
    # Lower North-South recessed underpass channel
    pts_ns = _straight_points(0.0, -0.54, 0.0, 0.54, 4)
    _sweep_profile("V4_NS_Bed", pts_ns, _v1_bed_profile(0.30), pal["carbon_hex"], col)
    for sgn in (-1, 1):
        _sweep_profile(f"V4_NS_Rail_{sgn}", pts_ns, [
            (sgn * 0.25, 0.0), (sgn * 0.36, 0.0), (sgn * 0.36, 0.11), (sgn * 0.26, 0.11)
        ] if sgn > 0 else [
            (sgn * 0.26, 0.11), (sgn * 0.36, 0.11), (sgn * 0.36, 0.0), (sgn * 0.25, 0.0)
        ], pal["gunmetal_dark"], col)
        # Subtle amber underpass strip peeking out N & S
        cp.add_box(f"V4_UnderGlow_{sgn}", (0.14, 0.10, 0.02), (0.0, sgn * 0.43, 0.088), pal["emissive_K"], bevel=0.0, col=col)

    # 4 corner concrete/steel pier footings supporting elevated overpass
    for i, (sx, sy) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1))):
        cp.add_box(f"V4_Pier_{i}", (0.24, 0.24, 0.26), (sx * 0.37, sy * 0.37, 0.13), pal["carbon_hex"], bevel=0.016, taper_top=0.84, col=col)
        cp.add_cyl(f"V4_Bolt_{i}", 0.042, 0.036, 0.28, 6, (sx * 0.37, sy * 0.37, 0.14), pal["machined_chrome"], bevel=0.005, col=col, smooth=False)

    # Elevated West-East armored cyber overpass deck crossing cleanly ABOVE N-S channel
    cp.add_box("V4_DeckBase", (1.08, 0.56, 0.09), (0.0, 0.0, 0.25), pal["armor_slate"], bevel=0.012, col=col)
    cp.add_box("V4_DeckRecess", (1.08, 0.34, 0.04), (0.0, 0.0, 0.295), pal["carbon_hex"], bevel=0.004, col=col)
    for sgn in (-1, 1):
        # High overpass guard rails
        cp.add_box(f"V4_OverRail_{sgn}", (1.08, 0.11, 0.13), (0.0, sgn * 0.255, 0.325), pal["titanium_ceramic"], bevel=0.014, taper_top=0.80, col=col)
        cp.add_box(f"V4_OverTrim_{sgn}", (0.48, 0.035, 0.025), (0.0, sgn * 0.255, 0.398), pal["anodized_V"], bevel=0.004, col=col)
        cp.add_box(f"V4_OverLed_{sgn}", (0.28, 0.016, 0.018), (0.0, sgn * 0.175, 0.320), pal["emissive_V"], bevel=0.0, col=col)


def build_v5_distributor(pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    """1-in West / 3-out East+North+South manifold with sloped deflector fins & recessed dorsal status display slot."""
    cp.chamfer_chassis("V5_Body", 0.90, 0.32, (0.0, 0.0, 0.0), pal["carbon_hex"], pal["gunmetal_dark"], pal["machined_chrome"], chamfer_frac=0.14, col=col)
    # West intake mouth (wide chamfered hopper)
    cp.armored_dock_chute("V5_InW", (-0.42, 0.0, 0.0), math.pi, pal["gunmetal_dark"], pal["armor_slate"], pal["dark_glass"], width=0.58, col=col)
    # 3 armored output chutes (East, North, South)
    for lbl, loc, rz in (
        ("E", (0.42, 0.0, 0.0), 0.0),
        ("N", (0.0, 0.42, 0.0), math.pi * 0.5),
        ("S", (0.0, -0.42, 0.0), -math.pi * 0.5),
    ):
        cp.armored_dock_chute(f"V5_Out{lbl}", loc, rz, pal["gunmetal_dark"], pal["anodized_V"], pal["dark_glass"], width=0.52, col=col)
    # Sloped internal deflector fins on upper shoulders
    for sgn in (-1, 1):
        cp.add_box(f"V5_Fin_{sgn}", (0.34, 0.09, 0.11), (-0.06, sgn * 0.28, 0.41), pal["titanium_ceramic"], bevel=0.012, rot_euler=(0, 0, sgn * 0.48), col=col)
    # Central recessed dorsal status display slot (leaves clean dark glass square for renderer.gd live badge!)
    cp.add_box("V5_SlotBezel", (0.44, 0.44, 0.08), (0.0, 0.0, 0.40), pal["armor_slate"], bevel=0.014, taper_top=0.88, col=col)
    cp.add_box("V5_SlotScreen", (0.30, 0.30, 0.04), (0.0, 0.0, 0.432), pal["dark_glass"], bevel=0.004, col=col)
    # Tiny status tick LEDs around bezel corners
    for i, (sx, sy) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1))):
        cp.add_box(f"V5_Led_{i}", (0.045, 0.045, 0.022), (sx * 0.18, sy * 0.18, 0.448), pal["emissive_V"], bevel=0.0, col=col)


def build_v6_bridge(pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    """Magnetic bridge pylon / launchpad with armored emitter ring & directional East launch rails."""
    cp.chamfer_chassis("V6_Base", 0.90, 0.28, (0.0, 0.0, 0.0), pal["carbon_hex"], pal["gunmetal_dark"], pal["machined_chrome"], chamfer_frac=0.16, col=col)
    # Armored emitter ring crowning the pylon (slimmed seam for <= 3.8% emissive!)
    cp.add_ring("V6_RingBezel", 0.34, 0.22, 0.08, 24, (-0.04, 0.0, 0.33), pal["armor_slate"], bevel=0.008, col=col)
    cp.add_ring("V6_RingSeam", 0.292, 0.268, 0.032, 24, (-0.04, 0.0, 0.362), pal["emissive_V"], bevel=0.0, col=col)
    # Core dark glass lens inside emitter
    cp.add_cyl("V6_Lens", 0.21, 0.19, 0.10, 20, (-0.04, 0.0, 0.30), pal["dark_glass"], bevel=0.008, col=col)
    # Directional East launch rails pointing +X
    for sgn in (-1, 1):
        cp.add_box(f"V6_LaunchRail_{sgn}", (0.48, 0.085, 0.12), (0.24, sgn * 0.19, 0.36), pal["titanium_ceramic"], bevel=0.012, taper_top=0.80, col=col)
        cp.add_box(f"V6_AccelCoil_{sgn}", (0.12, 0.05, 0.15), (0.34, sgn * 0.19, 0.37), pal["anodized_V"], bevel=0.008, col=col)
    # Rear stabilizer fin bank (-X)
    cp.louver_cooling_bank("V6_Cool", 0.22, 0.44, (-0.34, 0.0, 0.31), pal["gunmetal_dark"], pal["machined_chrome"], fins=4, rot_z=math.pi * 0.5, col=col)


def build_v7_unloader(pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    """Unloader station with rear West extraction clamp mouth + front East chute + recessed dorsal filter screen."""
    cp.chamfer_chassis("V7_Base", 0.90, 0.30, (0.0, 0.0, 0.0), pal["carbon_hex"], pal["gunmetal_dark"], pal["machined_chrome"], chamfer_frac=0.14, col=col)
    # Rear West extraction clamp pincers grabbing neighboring Core/storage (-X)
    for sgn in (-1, 1):
        cp.add_box(f"V7_ClampArm_{sgn}", (0.32, 0.11, 0.24), (-0.36, sgn * 0.25, 0.18), pal["armor_slate"], bevel=0.014, taper_top=0.84, rot_euler=(0, 0, sgn * 0.14), col=col)
        cp.add_box(f"V7_ClampTip_{sgn}", (0.10, 0.09, 0.26), (-0.48, sgn * 0.22, 0.18), pal["anodized_K"], bevel=0.01, col=col)
    cp.add_box("V7_Mouth", (0.20, 0.38, 0.18), (-0.36, 0.0, 0.16), pal["dark_glass"], bevel=0.008, col=col)
    # Front East output chute (+X)
    cp.armored_dock_chute("V7_OutE", (0.42, 0.0, 0.0), 0.0, pal["gunmetal_dark"], pal["anodized_V"], pal["dark_glass"], width=0.52, col=col)
    # Recessed dorsal filter screen for renderer.gd live resource icon
    cp.add_box("V7_ScreenBezel", (0.44, 0.44, 0.10), (0.02, 0.0, 0.37), pal["titanium_ceramic"], bevel=0.016, taper_top=0.88, col=col)
    cp.add_box("V7_Screen", (0.30, 0.30, 0.04), (0.02, 0.0, 0.415), pal["dark_glass"], bevel=0.004, col=col)
    # Side dual status LEDs
    for sgn in (-1, 1):
        cp.add_box(f"V7_Led_{sgn}", (0.12, 0.03, 0.022), (0.02, sgn * 0.20, 0.425), pal["emissive_K"], bevel=0.0, col=col)


# ---------------------------------------------------------------------------
# 3. V8b Underground Glass Pipes (6 Shapes, Edge-to-Edge ±0.50) + V9 Valve
# ---------------------------------------------------------------------------

def _add_pipe_flange(name: str, edge: str, pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    """Sleek bolted titanium flange collar sitting flush right at tile boundary (±0.50 BU)."""
    pos_map = {
        "n": ((0.0, 0.455, 0.16), math.pi * 0.5),
        "s": ((0.0, -0.455, 0.16), -math.pi * 0.5),
        "e": ((0.455, 0.0, 0.16), 0.0),
        "w": ((-0.455, 0.0, 0.16), math.pi),
    }
    loc, rz = pos_map[edge]
    cp.add_box(f"{name}_Collar", (0.09, 0.46, 0.26), loc, pal["titanium_ceramic"], bevel=0.012, rot_euler=(0, 0, rz), col=col)
    cp.add_box(f"{name}_Gasket", (0.11, 0.36, 0.22), loc, pal["gunmetal_dark"], bevel=0.006, rot_euler=(0, 0, rz), col=col)


def _add_pipe_stub(name: str, edge: str, pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    """Clean glass chamber tube with matte-slate cradle reaching flush to tile edge (±0.50)."""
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
    rz = {"e": 0.0, "w": math.pi, "n": math.pi * 0.5, "s": -math.pi * 0.5}[edge]
    # Matte carbon base cradle underneath glass tube for crisp silhouette separation
    cp.add_box(f"{name}_Cradle", (0.50, 0.38, 0.10), (loc_map[edge][0], loc_map[edge][1], 0.05), pal["carbon_hex"], bevel=0.01, rot_euler=(0, 0, rz), col=col)
    # Clear dark glass inner tube
    cp.add_cyl(f"{name}_Glass", 0.175, 0.175, 0.54, 24, loc_map[edge], pal["dark_glass"], bevel=0.0, rot_euler=rot_map[edge], col=col)
    # Sleek center steel retention band
    mid_map = {
        "e": (0.24, 0.0, 0.16),
        "w": (-0.24, 0.0, 0.16),
        "n": (0.0, 0.24, 0.16),
        "s": (0.0, -0.24, 0.16),
    }
    cp.add_box(f"{name}_Band", (0.055, 0.38, 0.24), mid_map[edge], pal["armor_slate"], bevel=0.008, rot_euler=(0, 0, rz), col=col)
    _add_pipe_flange(f"{name}_Fl", edge, pal, col)


def build_v8b_shape(shape: str, pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    """
    6-shape Underground Glass Pipe manifold (V8b) — flush edge-to-edge (±0.50) with heavy titanium flanges.
    """
    edges_map = {
        "straight": ("w", "e"),
        "bend_l": ("n", "e"),
        "bend_r": ("s", "e"),
        "t_l": ("w", "n", "e"),
        "t_r": ("w", "s", "e"),
        "cross": ("w", "n", "s", "e"),
    }
    # Central reinforced glass manifold chamber hub
    cp.add_cyl(f"V8b_{shape}_HubG", 0.22, 0.22, 0.30, 20, (0.0, 0.0, 0.16), pal["dark_glass"], bevel=0.01, col=col)
    cp.add_ring(f"V8b_{shape}_HubR", 0.255, 0.185, 0.08, 20, (0.0, 0.0, 0.30), pal["armor_slate"], bevel=0.008, col=col)
    for e in edges_map[shape]:
        _add_pipe_stub(f"V8b_{shape}_{e}", e, pal, col)


def build_v9_valve(pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    """Distinct 1-way pump / check-valve facing East (+X) with armored directional flow cone & pressure gauge."""
    # West & East pipe stubs only (ZERO side ports!)
    _add_pipe_stub("V9_W", "w", pal, col)
    _add_pipe_stub("V9_E", "e", pal, col)
    # Heavy armored pump housing wrapping center
    cp.add_box("V9_Housing", (0.58, 0.62, 0.34), (0.0, 0.0, 0.17), pal["gunmetal_dark"], bevel=0.025, taper_top=0.88, col=col)
    # Directional conical flow arrow pointing East (+X) carved onto top plate!
    cp.add_cyl("V9_FlowCone", 0.19, 0.03, 0.34, 4, (0.04, 0.0, 0.365), pal["anodized_T"], bevel=0.01, rot_euler=(0, math.pi * 0.5, 0), col=col, smooth=False)
    cp.add_box("V9_FlowLed", (0.14, 0.04, 0.022), (0.02, 0.0, 0.425), pal["emissive_T"], bevel=0.0, col=col)
    # Side brass/amber analog pressure gauge dial
    cp.add_cyl("V9_GaugeRim", 0.11, 0.11, 0.08, 16, (-0.12, -0.22, 0.36), pal["titanium_ceramic"], bevel=0.008, col=col)
    cp.add_cyl("V9_GaugeFace", 0.08, 0.08, 0.09, 16, (-0.12, -0.22, 0.365), pal["dark_glass"], bevel=0.002, col=col)
    cp.add_box("V9_Needle", (0.06, 0.014, 0.02), (-0.11, -0.21, 0.415), pal["emissive_K"], bevel=0.0, rot_euler=(0, 0, 0.65), col=col)


# ---------------------------------------------------------------------------
# 4. 4x4 Bitmask States: T1b Bunker Wall & gravel_road Tech-Pavement
# ---------------------------------------------------------------------------

def build_t1b_mask(mask: int, pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    """
    Interlocking Cyber Bunker Wall state for bitmask `mask` (N=1 +Y, E=2 +X, S=4 -Y, W=8 -X).
    Flush to ±0.50 BU on connected edges, beveled chamfer armor on exposed exterior edges!
    """
    has_n = bool(mask & 1)
    has_e = bool(mask & 2)
    has_s = bool(mask & 4)
    has_w = bool(mask & 8)

    # Core bunker body scaled outward flush to connected edges
    x_min = -0.53 if has_w else -0.44
    x_max = 0.53 if has_e else 0.44
    y_min = -0.53 if has_s else -0.44
    y_max = 0.53 if has_n else 0.44
    cx = (x_min + x_max) * 0.5
    cy = (y_min + y_max) * 0.5
    sx = x_max - x_min
    sy = y_max - y_min

    cp.add_box("T1bM_Base", (sx, sy, 0.42), (cx, cy, 0.21), pal["carbon_hex"], bevel=0.026, taper_top=0.90, col=col)

    # Raised armor cap plates along connected arms (forms continuous unbroken parapet!)
    if has_n or has_s:
        yn = 0.54 if has_n else 0.26
        ys = -0.54 if has_s else -0.26
        cp.add_box("T1bM_CapY", (0.34, yn - ys, 0.13), (0.0, (yn + ys) * 0.5, 0.44), pal["armor_slate"], bevel=0.016, taper_top=0.84, col=col)
    if has_e or has_w:
        xe = 0.54 if has_e else 0.26
        xw = -0.54 if has_w else -0.26
        cp.add_box("T1bM_CapX", (xe - xw, 0.34, 0.13), ((xe + xw) * 0.5, 0.0, 0.44), pal["armor_slate"], bevel=0.016, taper_top=0.84, col=col)

    # Central octagonal raised armor bastion
    cp.add_box("T1bM_Hub", (0.48, 0.48, 0.15), (0.0, 0.0, 0.45), pal["armor_slate"], bevel=0.020, taper_top=0.82, col=col)

    # Corner faceted buttresses on exposed corners
    for i, (sx_i, sy_i, cx_b, cy_b) in enumerate((
        (-1, 1, has_w, has_n),
        (1, 1, has_e, has_n),
        (1, -1, has_e, has_s),
        (-1, -1, has_w, has_s),
    )):
        if not (cx_b and cy_b):
            cp.add_box(f"T1bM_Butt_{i}", (0.24, 0.24, 0.12), (sx_i * 0.26, sy_i * 0.26, 0.44), pal["gunmetal_dark"], bevel=0.016, taper_top=0.78, col=col)

    # Subtle recessed tactical diamond seam at hub center (ultra-low emissive!)
    cp.add_box("T1bM_Seam", (0.11, 0.11, 0.028), (0.0, 0.0, 0.525), pal["emissive_T"], bevel=0.004, rot_euler=(0, 0, math.pi * 0.25), col=col)
    cp.add_box("T1bM_SeamCap", (0.068, 0.068, 0.036), (0.0, 0.0, 0.535), pal["carbon_hex"], bevel=0.004, rot_euler=(0, 0, math.pi * 0.25), col=col)


def build_gravel_mask(mask: int, pal: dict[str, bpy.types.Material], col: bpy.types.Collection) -> None:
    """
    Connected cyber tech-pavement slab for bitmask `mask` (N=1 +Y, E=2 +X, S=4 -Y, W=8 -X).
    Beveled titanium curb borders strictly on exposed edges; seamless riveted plates on connected edges!
    """
    has_n = bool(mask & 1)
    has_e = bool(mask & 2)
    has_s = bool(mask & 4)
    has_w = bool(mask & 8)

    x_min = -0.54 if has_w else -0.44
    x_max = 0.54 if has_e else 0.44
    y_min = -0.54 if has_s else -0.44
    y_max = 0.54 if has_n else 0.44
    cx = (x_min + x_max) * 0.5
    cy = (y_min + y_max) * 0.5
    sx = x_max - x_min
    sy = y_max - y_min

    # Main matte slate tech-pavement slab
    cp.add_box("GR_Slab", (sx, sy, 0.055), (cx, cy, 0.0275), pal["gunmetal_dark"], bevel=0.008, col=col)
    # Slightly raised inner textured deck plate
    cp.add_box("GR_Deck", (sx - 0.08, sy - 0.08, 0.018), (cx, cy, 0.060), pal["armor_slate"], bevel=0.004, col=col)

    # Beveled curb rails strictly along disconnected sides
    if not has_n:
        cp.add_box("GR_CurbN", (sx, 0.075, 0.08), (cx, y_max - 0.038, 0.04), pal["titanium_ceramic"], bevel=0.008, col=col)
    if not has_s:
        cp.add_box("GR_CurbS", (sx, 0.075, 0.08), (cx, y_min + 0.038, 0.04), pal["titanium_ceramic"], bevel=0.008, col=col)
    if not has_e:
        cp.add_box("GR_CurbE", (0.075, sy, 0.08), (x_max - 0.038, cy, 0.04), pal["titanium_ceramic"], bevel=0.008, col=col)
    if not has_w:
        cp.add_box("GR_CurbW", (0.075, sy, 0.08), (x_min + 0.038, cy, 0.04), pal["titanium_ceramic"], bevel=0.008, col=col)

    # Corner micro-rivets + subtle expansion seam
    for i, (rx, ry) in enumerate(((-0.28, -0.28), (0.28, -0.28), (0.28, 0.28), (-0.28, 0.28))):
        cp.add_cyl(f"GR_Rivet_{i}", 0.024, 0.020, 0.022, 6, (rx, ry, 0.070), pal["machined_chrome"], bevel=0.002, col=col, smooth=False)
