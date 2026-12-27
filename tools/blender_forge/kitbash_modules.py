"""
High-detail parametric kitbash 3D builders for MInd Gate 0 (Factorio HD style).
All geometry follows `1 tile = 1.0 BU`, ground plane `Z = 0`, East = `+X`, North = `+Y`.
"""
from __future__ import annotations

import math
import random
import bmesh
import bpy
from mathutils import Matrix, Vector


# ---------------------------------------------------------------------------
# Low-level bmesh helpers (chamfered hard-surface craft, zero plain cubes!)
# ---------------------------------------------------------------------------

def _finish_mesh(name: str, bm: bmesh.types.BMesh, mat: bpy.types.Material, smooth: bool = False) -> bpy.types.Object:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    if smooth:
        for poly in mesh.polygons:
            poly.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def add_bevel_box(
    name: str,
    size: tuple[float, float, float],
    loc: tuple[float, float, float],
    mat: bpy.types.Material,
    bevel: float = 0.03,
    segments: int = 2,
    rot_z: float = 0.0,
    rot_euler: tuple[float, float, float] | None = None,
    taper_top: float = 1.0,
    smooth: bool = False,
) -> bpy.types.Object:
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    sx, sy, sz = size
    for v in bm.verts:
        t = taper_top if v.co.z > 0 else 1.0
        v.co.x *= sx * t
        v.co.y *= sy * t
        v.co.z *= sz
    if bevel > 0.0:
        safe_bev = min(bevel, min(sx, sy, sz) * 0.42)
        bmesh.ops.bevel(
            bm,
            geom=list(bm.edges),
            offset=safe_bev,
            segments=segments,
            profile=0.5,
            affect="EDGES",
            clamp_overlap=True,
        )
    obj = _finish_mesh(name, bm, mat, smooth=smooth)
    obj.location = loc
    if rot_euler is not None:
        obj.rotation_euler = rot_euler
    elif rot_z != 0.0:
        obj.rotation_euler = (0.0, 0.0, rot_z)
    return obj


def add_cylinder(
    name: str,
    radius1: float,
    radius2: float,
    depth: float,
    verts: int,
    loc: tuple[float, float, float],
    mat: bpy.types.Material,
    bevel: float = 0.015,
    rot_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
    smooth: bool = True,
) -> bpy.types.Object:
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=verts,
        radius1=radius1,
        radius2=radius2,
        depth=depth,
    )
    if bevel > 0.0:
        rim_edges = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-4]
        safe_bev = min(bevel, depth * 0.35, max(0.005, min(radius1, radius2) * 0.32))
        bmesh.ops.bevel(
            bm,
            geom=rim_edges,
            offset=safe_bev,
            segments=2,
            affect="EDGES",
            clamp_overlap=True,
        )
    obj = _finish_mesh(name, bm, mat, smooth=smooth)
    obj.location = loc
    obj.rotation_euler = rot_euler
    return obj


def add_hollow_ring(
    name: str,
    outer_r: float,
    inner_r: float,
    depth: float,
    segments: int,
    loc: tuple[float, float, float],
    mat: bpy.types.Material,
    bevel: float = 0.018,
    rot_z: float = 0.0,
    smooth: bool = False,
) -> bpy.types.Object:
    bm = bmesh.new()
    hz = depth * 0.5
    top_out, top_in, bot_out, bot_in = [], [], [], []
    for i in range(segments):
        a = rot_z + (2.0 * math.pi * i) / segments
        ca, sa = math.cos(a), math.sin(a)
        top_out.append(bm.verts.new((outer_r * ca, outer_r * sa, hz)))
        top_in.append(bm.verts.new((inner_r * ca, inner_r * sa, hz)))
        bot_out.append(bm.verts.new((outer_r * ca, outer_r * sa, -hz)))
        bot_in.append(bm.verts.new((inner_r * ca, inner_r * sa, -hz)))
    for i in range(segments):
        j = (i + 1) % segments
        bm.faces.new((top_out[i], top_out[j], top_in[j], top_in[i]))
        bm.faces.new((bot_in[i], bot_in[j], bot_out[j], bot_out[i]))
        bm.faces.new((bot_out[i], bot_out[j], top_out[j], top_out[i]))
        bm.faces.new((top_in[i], top_in[j], bot_in[j], bot_in[i]))
    if bevel > 0.0:
        safe_bev = min(bevel, depth * 0.30, (outer_r - inner_r) * 0.30)
        bmesh.ops.bevel(
            bm,
            geom=list(bm.edges),
            offset=safe_bev,
            segments=2,
            affect="EDGES",
            clamp_overlap=True,
        )
    obj = _finish_mesh(name, bm, mat, smooth=smooth)
    obj.location = loc
    return obj


def add_oct_plate(
    name: str,
    radius: float,
    depth: float,
    loc: tuple[float, float, float],
    mat: bpy.types.Material,
    taper_top: float = 0.94,
    bevel: float = 0.04,
) -> bpy.types.Object:
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=8,
        radius1=radius,
        radius2=radius * taper_top,
        depth=depth,
    )
    bmesh.ops.rotate(bm, verts=bm.verts, matrix=Matrix.Rotation(math.pi / 8.0, 3, "Z"))
    if bevel > 0.0:
        bmesh.ops.bevel(
            bm,
            geom=list(bm.edges),
            offset=min(bevel, depth * 0.35),
            segments=2,
            affect="EDGES",
            clamp_overlap=True,
        )
    obj = _finish_mesh(name, bm, mat, smooth=False)
    obj.location = loc
    return obj


def add_rivet_batch(
    name: str,
    positions: list[tuple[float, float, float]],
    radius: float,
    height: float,
    mat: bpy.types.Material,
    sides: int = 6,
) -> bpy.types.Object:
    """Combines many hex bolts into one mesh object for fast Cycles BVH build."""
    bm = bmesh.new()
    for px, py, pz in positions:
        mat_xform = Matrix.Translation((px, py, pz))
        bmesh.ops.create_cone(
            bm,
            cap_ends=True,
            cap_tris=False,
            segments=sides,
            radius1=radius,
            radius2=radius * 0.85,
            depth=height,
            matrix=mat_xform,
        )
    return _finish_mesh(name, bm, mat, smooth=False)


def add_sphere(
    name: str,
    radius: float,
    loc: tuple[float, float, float],
    mat: bpy.types.Material,
    subdivisions: int = 3,
    scale: tuple[float, float, float] = (1.0, 1.0, 1.0),
) -> bpy.types.Object:
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdivisions, radius=radius)
    for v in bm.verts:
        v.co.x *= scale[0]
        v.co.y *= scale[1]
        v.co.z *= scale[2]
    obj = _finish_mesh(name, bm, mat, smooth=True)
    obj.location = loc
    return obj


def add_rock_chunk(
    name: str,
    radius: float,
    loc: tuple[float, float, float],
    mat: bpy.types.Material,
    seed: int = 1,
    scale: tuple[float, float, float] = (1.0, 1.0, 0.72),
    subdivisions: int = 2,
    jagged: float = 0.28,
) -> bpy.types.Object:
    rng = random.Random(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdivisions, radius=radius)
    # Displace with simple deterministic multi-frequency directional planes for crisp facets
    axes = [Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-1, 1))).normalized() for _ in range(5)]
    freqs = [rng.uniform(2.0, 4.5) for _ in range(5)]
    phases = [rng.uniform(0, 6.28) for _ in range(5)]
    for v in bm.verts:
        n = v.co.normalized()
        disp = 1.0
        for ax, fr, ph in zip(axes, freqs, phases):
            disp += (jagged / 2.6) * math.sin(n.dot(ax) * fr + ph)
        v.co *= disp
        v.co.x *= scale[0]
        v.co.y *= scale[1]
        v.co.z *= scale[2]
        # Flatten underside slightly for grounded look
        if v.co.z < -radius * scale[2] * 0.45:
            v.co.z = -radius * scale[2] * 0.45
    obj = _finish_mesh(name, bm, mat, smooth=False)
    obj.location = loc
    obj.rotation_euler = (rng.uniform(-0.18, 0.18), rng.uniform(-0.18, 0.18), rng.uniform(0, math.tau))
    return obj


def add_pipe_between(
    name: str,
    p1: tuple[float, float, float],
    p2: tuple[float, float, float],
    radius: float,
    mat: bpy.types.Material,
    flange_mat: bpy.types.Material | None = None,
    segs: int = 12,
) -> list[bpy.types.Object]:
    v1, v2 = Vector(p1), Vector(p2)
    diff = v2 - v1
    length = diff.length
    mid = (v1 + v2) * 0.5
    rot = diff.normalized().to_track_quat("Z", "Y").to_euler()
    out = [add_cylinder(name, radius, radius, length, segs, tuple(mid), mat, bevel=0.0, rot_euler=tuple(rot))]
    if flange_mat is not None and length > radius * 3.0:
        for t in (0.14, 0.86):
            fp = v1.lerp(v2, t)
            out.append(add_cylinder(f"{name}_flange_{t:.2f}", radius * 1.42, radius * 1.42, radius * 0.75, 8, tuple(fp), flange_mat, bevel=0.008, rot_euler=tuple(rot), smooth=False))
    return out


# ---------------------------------------------------------------------------
# 1. C1 — Command Core (5x5 tiles = 320x320 px final)
# ---------------------------------------------------------------------------

def build_c1_core(pal: dict[str, bpy.types.Material], include_top: bool = True) -> dict[str, list[bpy.types.Object]]:
    base_objs: list[bpy.types.Object] = []
    top_objs: list[bpy.types.Object] = []

    # Heavy dark recessed foundation slab (4.80 BU inside 5.0 BU)
    base_objs.append(add_bevel_box("C1_Foundation", (4.76, 4.76, 0.24), (0, 0, 0.12), pal["concrete_dark"], bevel=0.06, taper_top=0.985))
    # Main octagonal fortress armored hull
    base_objs.append(add_oct_plate("C1_OctHull", 2.48, 0.44, (0, 0, 0.34), pal["steel_dark"], taper_top=0.93, bevel=0.06))
    # Mid raised deck plating
    base_objs.append(add_oct_plate("C1_MidDeck", 2.02, 0.22, (0, 0, 0.56), pal["hull_C"], taper_top=0.95, bevel=0.05))
    # Inner dark recess platform around reactor pit
    base_objs.append(add_hollow_ring("C1_DeckRing", 1.56, 1.06, 0.18, 16, (0, 0, 0.69), pal["steel_slate"], bevel=0.025))
    base_objs.append(add_hollow_ring("C1_PitRim", 1.14, 0.90, 0.24, 16, (0, 0, 0.72), pal["metal_gunmetal"], bevel=0.025))
    # Deep reactor well floor (matte dark)
    base_objs.append(add_cylinder("C1_PitFloor", 0.92, 0.92, 0.14, 20, (0, 0, 0.42), pal["rubber"], bevel=0.0))
    # Brass bus collar inside reactor pit
    base_objs.append(add_hollow_ring("C1_PitBrass", 0.95, 0.78, 0.08, 24, (0, 0, 0.60), pal["brass"], bevel=0.012))

    # 20 omni-in conveyor docking ports (5 per cardinal edge, recessed dark chutes + steel dividers)
    rivets: list[tuple[float, float, float]] = []
    for side in range(4):
        ang = side * (math.pi * 0.5)
        ca, sa = math.cos(ang), math.sin(ang)
        tx, ty = -sa, ca
        for offset in (-1.40, -0.70, 0.0, 0.70, 1.40):
            # Dock apron
            px = ca * 2.24 + tx * offset
            py = sa * 2.24 + ty * offset
            base_objs.append(add_bevel_box(f"C1_Dock_{side}_{offset}", (0.42, 0.48, 0.22), (px, py, 0.22), pal["steel_slate"], bevel=0.02, rot_z=ang))
            # Dark input throat inside dock
            ix = ca * 2.18 + tx * offset
            iy = sa * 2.18 + ty * offset
            base_objs.append(add_bevel_box(f"C1_Throat_{side}_{offset}", (0.34, 0.30, 0.12), (ix, iy, 0.30), pal["rubber"], bevel=0.01, rot_z=ang))
            # Mini brass roller lip
            lx = ca * 2.38 + tx * offset
            ly = sa * 2.38 + ty * offset
            base_objs.append(add_bevel_box(f"C1_Roller_{side}_{offset}", (0.06, 0.34, 0.05), (lx, ly, 0.33), pal["metal_machined"], bevel=0.01, rot_z=ang))
        # Cardinal radiator louver bank flanking reactor
        bx, by = ca * 1.72, sa * 1.72
        base_objs.append(add_bevel_box(f"C1_VentBase_{side}", (0.52, 0.88, 0.16), (bx, by, 0.68), pal["steel_dark"], bevel=0.02, rot_z=ang))
        for k in range(-2, 3):
            fx = ca * 1.72 + tx * (k * 0.15)
            fy = sa * 1.72 + ty * (k * 0.15)
            base_objs.append(add_bevel_box(f"C1_Fin_{side}_{k}", (0.36, 0.07, 0.07), (fx, fy, 0.78), pal["metal_machined"], bevel=0.008, rot_z=ang))
        # Cardinal cyan status LED strip
        ex, ey = ca * 2.02, sa * 2.02
        base_objs.append(add_bevel_box(f"C1_Led_{side}", (0.08, 0.42, 0.04), (ex, ey, 0.56), pal["em_cyan_line"], bevel=0.008, rot_z=ang))
        # Hazard warning stripe panel flanking center dock
        for sign in (-1, 1):
            hx = ca * 1.98 + tx * (sign * 0.68)
            hy = sa * 1.98 + ty * (sign * 0.68)
            base_objs.append(add_bevel_box(f"C1_Haz_{side}_{sign}", (0.14, 0.42, 0.05), (hx, hy, 0.56), pal["hazard_fine"], bevel=0.008, rot_z=ang))

    # 4 heavy diagonal corner fortress buttresses + glowing cyan power bus pylons
    for i in range(4):
        ang = math.pi * 0.25 + i * math.pi * 0.5
        ca, sa = math.cos(ang), math.sin(ang)
        # Corner bastion anchor block
        base_objs.append(add_bevel_box(f"C1_Corner_{i}", (0.98, 0.98, 0.56), (ca * 2.15, sa * 2.15, 0.34), pal["steel_dark"], bevel=0.05, rot_z=ang, taper_top=0.84))
        base_objs.append(add_bevel_box(f"C1_CornerCap_{i}", (0.64, 0.64, 0.16), (ca * 2.15, sa * 2.15, 0.66), pal["hull_C"], bevel=0.03, rot_z=ang, taper_top=0.88))
        base_objs.append(add_cylinder(f"C1_CornerTower_{i}", 0.24, 0.18, 0.26, 8, (ca * 2.15, sa * 2.15, 0.80), pal["metal_machined"], bevel=0.02, smooth=False))
        # Glowing power conduit bus bridging pylon to reactor bay
        base_objs.append(add_bevel_box(f"C1_PylonArm_{i}", (1.18, 0.30, 0.22), (ca * 1.56, sa * 1.56, 0.72), pal["steel_slate"], bevel=0.025, rot_z=ang))
        base_objs.append(add_bevel_box(f"C1_Conduit_{i}", (0.96, 0.085, 0.07), (ca * 1.54, sa * 1.54, 0.845), pal["em_cyan_line"], bevel=0.012, rot_z=ang))
        # Twin copper clamp rings over each conduit
        for dist in (1.28, 1.82):
            base_objs.append(add_bevel_box(f"C1_Clamp_{i}_{dist}", (0.12, 0.34, 0.12), (ca * dist, sa * dist, 0.82), pal["copper"], bevel=0.015, rot_z=ang))
        # Corner rivets
        for dx in (-0.34, 0.34):
            for dy in (-0.34, 0.34):
                rx = ca * 2.15 + dx * ca - dy * sa
                ry = sa * 2.15 + dx * sa + dy * ca
                rivets.append((rx, ry, 0.63))
        # Flank copper manifold pipes curving inside deck
        p_ang1 = ang + 0.22
        p_ang2 = ang - 0.22
        base_objs.extend(add_pipe_between(
            f"C1_Pipe_{i}",
            (math.cos(p_ang1) * 1.92, math.sin(p_ang1) * 1.92, 0.68),
            (math.cos(p_ang2) * 1.92, math.sin(p_ang2) * 1.92, 0.68),
            0.055,
            pal["copper"],
            pal["steel_dark"],
        ))

    # Central ring rivets
    for i in range(16):
        a = (i / 16.0) * math.tau
        rivets.append((math.cos(a) * 1.42, math.sin(a) * 1.42, 0.79))
    base_objs.append(add_rivet_batch("C1_Rivets", rivets, 0.042, 0.045, pal["metal_chrome"]))

    # Vibrant cyan reactor plasma core (emissive!)
    base_objs.append(add_sphere("C1_CorePlasma", 0.56, (0, 0, 0.74), pal["em_cyan"], subdivisions=3, scale=(1.0, 1.0, 0.68)))
    # Core inner containment arc ribs
    for i in range(4):
        a = i * math.pi * 0.5
        base_objs.append(add_bevel_box(f"C1_CoreRib_{i}", (0.30, 0.09, 0.14), (math.cos(a) * 0.72, math.sin(a) * 0.72, 0.80), pal["metal_chrome"], bevel=0.015, rot_z=a))

    # Rotating segmented turbine ring (`C1_top.png`)
    if include_top:
        top_objs.append(add_hollow_ring("C1_TopBearing", 1.18, 0.90, 0.14, 24, (0, 0, 0.92), pal["metal_machined"], bevel=0.02))
        top_objs.append(add_hollow_ring("C1_TopRingInner", 0.86, 0.70, 0.10, 24, (0, 0, 0.96), pal["steel_dark"], bevel=0.015))
        for i in range(8):
            a = i * (math.tau / 8.0)
            ca, sa = math.cos(a), math.sin(a)
            # Chunky angled turbine vane/armor segment
            top_objs.append(add_bevel_box(f"C1_TopVane_{i}", (0.36, 0.16, 0.14), (ca * 1.04, sa * 1.04, 1.00), pal["steel_light"] if i % 2 == 0 else pal["hull_C"], bevel=0.022, rot_z=a + 0.18))
            if i % 2 == 0:
                # Brass locking latch
                top_objs.append(add_bevel_box(f"C1_TopLatch_{i}", (0.14, 0.12, 0.09), (ca * 0.78, sa * 0.78, 1.01), pal["brass"], bevel=0.015, rot_z=a))

    return {"base": base_objs, "top": top_objs}


# ---------------------------------------------------------------------------
# 2. K1 — Basic Mining Drill (2x2 tiles = 128x128 px final)
# Open center gantry so the ore deposit beneath stays visible!
# ---------------------------------------------------------------------------

def build_k1_drill(pal: dict[str, bpy.types.Material], include_top: bool = True) -> dict[str, list[bpy.types.Object]]:
    base_objs: list[bpy.types.Object] = []
    top_objs: list[bpy.types.Object] = []

    # Open square steel gantry ring beams (leaves 1.08x1.08 center hole open!)
    beam_len = 1.66
    beam_off = 0.72
    for side in range(4):
        ang = side * (math.pi * 0.5)
        bx, by = math.cos(ang) * beam_off, math.sin(ang) * beam_off
        base_objs.append(add_bevel_box(f"K1_Beam_{side}", (0.28, beam_len, 0.24), (bx, by, 0.30), pal["steel_dark"], bevel=0.028, rot_z=ang))
        # Amber painted top rail cap
        base_objs.append(add_bevel_box(f"K1_Rail_{side}", (0.16, beam_len - 0.36, 0.09), (bx, by, 0.44), pal["hull_K"], bevel=0.015, rot_z=ang))

    # 4 heavy bolted corner steel-and-amber leg pads
    rivets: list[tuple[float, float, float]] = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            lx, ly = sx * 0.74, sy * 0.74
            # Grounded foot shoe
            base_objs.append(add_bevel_box(f"K1_Foot_{sx}_{sy}", (0.44, 0.44, 0.14), (lx, ly, 0.07), pal["metal_gunmetal"], bevel=0.025, taper_top=0.88))
            # Leg column
            base_objs.append(add_bevel_box(f"K1_Leg_{sx}_{sy}", (0.36, 0.36, 0.34), (lx, ly, 0.26), pal["hull_K"], bevel=0.028, taper_top=0.90))
            # Corner steel cap plate
            base_objs.append(add_bevel_box(f"K1_Cap_{sx}_{sy}", (0.28, 0.28, 0.09), (lx, ly, 0.46), pal["steel_slate"], bevel=0.018))
            # Diagonal hazard gusset bracket pointing into center pit
            ang = math.atan2(-sy, -sx)
            base_objs.append(add_bevel_box(f"K1_Strut_{sx}_{sy}", (0.44, 0.11, 0.11), (sx * 0.50, sy * 0.50, 0.36), pal["hazard_fine"], bevel=0.012, rot_z=ang))
            rivets.append((lx + sx * 0.08, ly + sy * 0.08, 0.51))
            rivets.append((lx - sx * 0.08, ly - sy * 0.08, 0.51))
            rivets.append((lx + sx * 0.08, ly - sy * 0.08, 0.51))
            rivets.append((lx - sx * 0.08, ly + sy * 0.08, 0.51))

    # Dual hydraulic pistons bridging frame to center auger collar (N & S)
    for sy in (-1, 1):
        base_objs.append(add_cylinder(f"K1_PistonHousing_{sy}", 0.075, 0.075, 0.26, 10, (0.0, sy * 0.58, 0.44), pal["steel_slate"], bevel=0.01, rot_euler=(math.pi * 0.5, 0, 0)))
        base_objs.append(add_cylinder(f"K1_PistonRod_{sy}", 0.040, 0.040, 0.26, 10, (0.0, sy * 0.38, 0.44), pal["metal_chrome"], bevel=0.0, rot_euler=(math.pi * 0.5, 0, 0)))

    # NW exhaust muffler & copper fuel feed pipe
    base_objs.append(add_cylinder("K1_Muffler", 0.14, 0.14, 0.36, 12, (-0.70, 0.22, 0.50), pal["metal_gunmetal"], bevel=0.018, rot_euler=(math.pi * 0.5, 0, 0)))
    base_objs.append(add_cylinder("K1_StackPipe", 0.075, 0.068, 0.22, 10, (-0.70, 0.42, 0.62), pal["steel_dark"], bevel=0.01))
    base_objs.append(add_cylinder("K1_StackHole", 0.048, 0.048, 0.06, 10, (-0.70, 0.42, 0.72), pal["rubber"], bevel=0.0))
    base_objs.extend(add_pipe_between("K1_FuelPipe", (-0.72, -0.18, 0.46), (-0.72, 0.12, 0.46), 0.036, pal["copper"]))

    # SW control box with subtle amber status LED (`K1_emissive`)
    base_objs.append(add_bevel_box("K1_CtrlBox", (0.22, 0.30, 0.18), (-0.72, -0.32, 0.48), pal["steel_slate"], bevel=0.018))
    base_objs.append(add_bevel_box("K1_StatusLed", (0.06, 0.14, 0.04), (-0.72, -0.32, 0.58), pal["em_amber"], bevel=0.006))

    # East directional output chute lip (<= 50% edge!)
    base_objs.append(add_bevel_box("K1_OutChute", (0.28, 0.56, 0.18), (0.86, 0.0, 0.20), pal["steel_slate"], bevel=0.018))
    base_objs.append(add_bevel_box("K1_OutLip", (0.14, 0.42, 0.06), (0.91, 0.0, 0.30), pal["hazard_fine"], bevel=0.008))

    # Thin diagonal cross-braces holding center bearing ring open
    for ang in (0.0, math.pi * 0.5):
        base_objs.append(add_bevel_box(f"K1_HubBrace_{ang:.2f}", (0.88, 0.09, 0.09), (0.0, 0.0, 0.38), pal["steel_dark"], bevel=0.01, rot_z=ang))
    base_objs.append(add_hollow_ring("K1_CenterSocket", 0.34, 0.21, 0.18, 12, (0, 0, 0.39), pal["metal_gunmetal"], bevel=0.015))
    base_objs.append(add_rivet_batch("K1_Rivets", rivets, 0.026, 0.032, pal["metal_chrome"]))

    # Rotating 4-blade carbide auger head (`K1_top.png`)
    if include_top:
        top_objs.append(add_cylinder("K1_AugerHub", 0.19, 0.15, 0.22, 8, (0, 0, 0.52), pal["metal_gunmetal"], bevel=0.018, smooth=False))
        top_objs.append(add_cylinder("K1_AugerNut", 0.09, 0.08, 0.12, 6, (0, 0, 0.64), pal["metal_chrome"], bevel=0.012, smooth=False))
        for i in range(4):
            a = i * (math.pi * 0.5)
            ca, sa = math.cos(a), math.sin(a)
            # Swept golden-carbide auger cutting blade
            blade = add_bevel_box(
                f"K1_Blade_{i}",
                (0.42, 0.16, 0.08),
                (ca * 0.31, sa * 0.31, 0.50),
                pal["metal_carbide"],
                bevel=0.016,
                rot_euler=(0.30, 0.0, a + 0.34),
            )
            top_objs.append(blade)
            # Carbide cutting tooth tip
            tooth = add_bevel_box(
                f"K1_Tooth_{i}",
                (0.11, 0.08, 0.09),
                (math.cos(a + 0.28) * 0.49, math.sin(a + 0.28) * 0.49, 0.50),
                pal["metal_chrome"],
                bevel=0.01,
                rot_z=a + 0.65,
            )
            top_objs.append(tooth)
        # Subtle status dot ring on hub
        top_objs.append(add_hollow_ring("K1_AugerRing", 0.27, 0.21, 0.06, 16, (0, 0, 0.50), pal["brass"], bevel=0.01))

    return {"base": base_objs, "top": top_objs}


# ---------------------------------------------------------------------------
# 3. V1 — Basic Conveyor Belt (1x1 tile = 64x64 px, East = +X, seamless!)
# NO static arrows! Ribbed dark rubber rollers for crisp runtime chevrons.
# ---------------------------------------------------------------------------

def build_v1_conveyor(pal: dict[str, bpy.types.Material]) -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []

    # Under-frame bed spanning exact X in [-0.5, +0.5] so tiles chain seamlessly
    objs.append(add_bevel_box("V1_Bed", (1.02, 0.90, 0.09), (0, 0, 0.045), pal["steel_dark"], bevel=0.0))

    # Subtle T0 wooden/steel sleeper ties beneath rails
    for x in (-0.375, -0.125, 0.125, 0.375):
        objs.append(add_bevel_box(f"V1_Tie_{x}", (0.10, 0.95, 0.06), (x, 0, 0.03), pal["wood_plank"], bevel=0.01))

    # Raised beveled industrial side rails (North & South edges, exact seamless X span)
    rivets: list[tuple[float, float, float]] = []
    for sy in (-1, 1):
        ry = sy * 0.415
        objs.append(add_bevel_box(f"V1_RailBase_{sy}", (1.04, 0.155, 0.17), (0, ry, 0.115), pal["hull_V"], bevel=0.012))
        objs.append(add_bevel_box(f"V1_RailLip_{sy}", (1.04, 0.075, 0.055), (0, sy * 0.425, 0.215), pal["metal_machined"], bevel=0.008))
        # Subtle brass guide pins along rails
        for x in (-0.34, 0.0, 0.34):
            rivets.append((x, sy * 0.36, 0.205))
            # Roller axle cap visible along inner rail wall
            objs.append(add_cylinder(f"V1_Axle_{sy}_{x}", 0.028, 0.028, 0.04, 8, (x, sy * 0.33, 0.14), pal["copper"], bevel=0.0, rot_euler=(math.pi * 0.5, 0, 0)))

    objs.append(add_rivet_batch("V1_Rivets", rivets, 0.021, 0.026, pal["brass"]))

    # Dark ribbed rubber belt tread slats (8 periodic slats per tile -> seamless!)
    n_slats = 8
    step = 1.0 / n_slats
    for i in range(n_slats):
        cx = -0.5 + (i + 0.5) * step
        objs.append(add_bevel_box(f"V1_Slat_{i}", (step * 0.78, 0.67, 0.065), (cx, 0, 0.125), pal["rubber"], bevel=0.014))
        # Tiny lighter center wear rib (keeps center neutral for crisp animated chevron overlay)
        objs.append(add_bevel_box(f"V1_Rib_{i}", (step * 0.20, 0.61, 0.02), (cx, 0, 0.16), pal["steel_dark"], bevel=0.004))

    return objs


# ---------------------------------------------------------------------------
# 4. M1 — Basic Kiln & Smelter (2x2 tiles = 128x128 px final)
# ---------------------------------------------------------------------------

def build_m1_smelter(pal: dict[str, bpy.types.Material], active: bool = True) -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []

    # Heavy concrete-and-steel base apron
    objs.append(add_bevel_box("M1_Base", (1.84, 1.84, 0.20), (0, 0, 0.10), pal["concrete_dark"], bevel=0.05, taper_top=0.97))
    # Armored forge-orange kiln body
    objs.append(add_bevel_box("M1_Body", (1.62, 1.62, 0.44), (0, 0, 0.36), pal["hull_M"], bevel=0.055, taper_top=0.93))
    # Dark iron bumper belt collar
    objs.append(add_hollow_ring("M1_TopCollar", 0.90, 0.60, 0.14, 8, (-0.04, -0.02, 0.60), pal["steel_dark"], bevel=0.02, rot_z=math.pi / 8.0))

    # 4 heavy corner steel bumper gussets
    rivets: list[tuple[float, float, float]] = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            cx, cy = sx * 0.71, sy * 0.71
            objs.append(add_bevel_box(f"M1_Corner_{sx}_{sy}", (0.34, 0.34, 0.50), (cx, cy, 0.36), pal["steel_dark"], bevel=0.03, taper_top=0.90))
            rivets.append((cx, cy, 0.625))

    # Recessed refractory brick hearth kiln ring + molten glowing forge pool!
    objs.append(add_hollow_ring("M1_BrickRim", 0.64, 0.44, 0.18, 12, (-0.04, -0.02, 0.60), pal["brick_kiln"], bevel=0.022))
    # Molten core bed
    molten_mat = pal["em_forge"] if active else pal["brick_kiln"]
    objs.append(add_cylinder("M1_MoltenBed", 0.46, 0.46, 0.08, 16, (-0.04, -0.02, 0.54), molten_mat, bevel=0.0))
    # Heavy cast-iron grate bars across the blazing hearth (instant smelter read!)
    for i in range(-2, 3):
        objs.append(add_bevel_box(f"M1_GrateBar_{i}", (0.068, 0.88, 0.075), (-0.04 + i * 0.16, -0.02, 0.61), pal["metal_gunmetal"], bevel=0.012))
    objs.append(add_bevel_box("M1_GrateCross", (0.88, 0.068, 0.068), (-0.04, -0.02, 0.62), pal["metal_gunmetal"], bevel=0.012))

    # Dual ribbed steel exhaust smokestacks (NE corner)
    for idx, (px, py) in enumerate(((0.56, 0.58), (0.56, 0.16))):
        objs.append(add_cylinder(f"M1_Stack_{idx}", 0.19, 0.16, 0.54, 14, (px, py, 0.62), pal["steel_slate"], bevel=0.016))
        objs.append(add_hollow_ring(f"M1_StackLip_{idx}", 0.185, 0.115, 0.08, 14, (px, py, 0.90), pal["metal_gunmetal"], bevel=0.012))
        objs.append(add_cylinder(f"M1_StackRib_{idx}", 0.195, 0.195, 0.05, 14, (px, py, 0.72), pal["copper"], bevel=0.008))
        # Subtle glowing ember deep inside stack chimney
        if active:
            objs.append(add_cylinder(f"M1_StackGlow_{idx}", 0.11, 0.11, 0.04, 12, (px, py, 0.86), pal["em_forge"], bevel=0.0))

    # West intake ore hopper chute
    objs.append(add_bevel_box("M1_HopperFrame", (0.36, 0.76, 0.30), (-0.74, 0.0, 0.44), pal["steel_slate"], bevel=0.025, taper_top=1.10))
    objs.append(add_bevel_box("M1_HopperPit", (0.24, 0.60, 0.12), (-0.74, 0.0, 0.56), pal["rubber"], bevel=0.01))

    # South copper pressure manifold + brass gauge dial
    objs.extend(add_pipe_between("M1_Pipe", (-0.42, -0.74, 0.46), (0.42, -0.74, 0.46), 0.052, pal["copper"], pal["steel_dark"]))
    objs.append(add_cylinder("M1_GaugeBody", 0.12, 0.12, 0.09, 14, (0.0, -0.74, 0.54), pal["brass"], bevel=0.01))
    objs.append(add_cylinder("M1_GaugeFace", 0.085, 0.085, 0.03, 14, (0.0, -0.74, 0.58), pal["steel_white"], bevel=0.0))
    objs.append(add_bevel_box("M1_GaugeNeedle", (0.02, 0.075, 0.015), (0.015, -0.725, 0.60), pal["hull_W"], bevel=0.0, rot_z=-0.5))

    # East directional output lip + hazard strip
    objs.append(add_bevel_box("M1_OutChute", (0.24, 0.54, 0.22), (0.86, -0.18, 0.22), pal["steel_dark"], bevel=0.02))
    objs.append(add_bevel_box("M1_OutHaz", (0.12, 0.46, 0.05), (0.90, -0.18, 0.34), pal["hazard_fine"], bevel=0.008))

    objs.append(add_rivet_batch("M1_Rivets", rivets, 0.042, 0.048, pal["metal_chrome"]))
    return objs


# ---------------------------------------------------------------------------
# 5. T1b — Stone Bunker Wall (1x1 tile = 64x64 px, interlocking ~96% tile)
# ---------------------------------------------------------------------------

def build_t1b_wall(pal: dict[str, bpy.types.Material]) -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []

    # Tight interlocking mortar base (0.985 BU so adjacent tiles lock cleanly as bunker wall!)
    objs.append(add_bevel_box("T1b_Base", (0.985, 0.985, 0.34), (0, 0, 0.17), pal["concrete_dark"], bevel=0.018, taper_top=0.985))

    # Staggered ashlar stone-concrete masonry blocks along perimeter
    block_coords = [
        # Row 1 (North)
        (-0.24, 0.28, 0.44, 0.37), (0.24, 0.28, 0.44, 0.37),
        # Row 2 (Center staggered)
        (-0.31, -0.02, 0.30, 0.22), (0.0, -0.02, 0.30, 0.22), (0.31, -0.02, 0.30, 0.22),
        # Row 3 (South)
        (-0.24, -0.30, 0.44, 0.32), (0.24, -0.30, 0.44, 0.32),
    ]
    for i, (bx, by, sx, sy) in enumerate(block_coords):
        mat = pal["stone_rock"] if i % 2 == 0 else pal["concrete"]
        objs.append(add_bevel_box(f"T1b_Block_{i}", (sx, sy, 0.18), (bx, by, 0.39), mat, bevel=0.025, taper_top=0.94))

    # Central chamfered reinforced steel-and-stone blast cap
    objs.append(add_bevel_box("T1b_Cap", (0.58, 0.58, 0.14), (0, 0, 0.48), pal["concrete"], bevel=0.04, taper_top=0.88))
    # Cross reinforcement ribs
    objs.append(add_bevel_box("T1b_RibX", (0.86, 0.08, 0.06), (0, 0, 0.51), pal["steel_slate"], bevel=0.012))
    objs.append(add_bevel_box("T1b_RibY", (0.08, 0.86, 0.06), (0, 0, 0.51), pal["steel_slate"], bevel=0.012))

    # 4 corner steel gusset plates with tie-down bolts
    rivets: list[tuple[float, float, float]] = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            objs.append(add_bevel_box(f"T1b_Gusset_{sx}_{sy}", (0.20, 0.20, 0.12), (sx * 0.37, sy * 0.37, 0.47), pal["steel_dark"], bevel=0.018))
            rivets.append((sx * 0.37, sy * 0.37, 0.545))
    objs.append(add_rivet_batch("T1b_Bolts", rivets, 0.036, 0.038, pal["metal_machined"]))

    return objs


# ---------------------------------------------------------------------------
# 6. W1 — Basic Mechanical Turret (Base 64x64 + Turret 40x40 facing East +X)
# ---------------------------------------------------------------------------

def build_w1_base(pal: dict[str, bpy.types.Material]) -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []

    # Octagonal armored pedestal base with crimson identity band
    objs.append(add_oct_plate("W1_BaseSkirt", 0.47, 0.22, (0, 0, 0.11), pal["steel_dark"], taper_top=0.92, bevel=0.03))
    objs.append(add_oct_plate("W1_BaseDeck", 0.40, 0.14, (0, 0, 0.25), pal["steel_slate"], taper_top=0.94, bevel=0.025))
    # Crimson tactical ring band
    objs.append(add_hollow_ring("W1_Band", 0.36, 0.28, 0.055, 16, (0, 0, 0.33), pal["hull_W"], bevel=0.01))
    # Recessed dark circular turret well & machined gear ring
    objs.append(add_cylinder("W1_Well", 0.28, 0.28, 0.09, 20, (0, 0, 0.31), pal["rubber"], bevel=0.0))
    objs.append(add_hollow_ring("W1_GearRing", 0.275, 0.21, 0.06, 20, (0, 0, 0.35), pal["metal_machined"], bevel=0.008))

    # 4 corner bolted tie-down lugs + tiny red perimeter status LEDs (`W1_emissive`)
    rivets: list[tuple[float, float, float]] = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            objs.append(add_bevel_box(f"W1_Lug_{sx}_{sy}", (0.20, 0.20, 0.18), (sx * 0.32, sy * 0.32, 0.12), pal["steel_dark"], bevel=0.02))
            rivets.append((sx * 0.34, sy * 0.34, 0.22))
            objs.append(add_cylinder(f"W1_Led_{sx}_{sy}", 0.032, 0.032, 0.035, 8, (sx * 0.30, sy * 0.30, 0.32), pal["em_red"], bevel=0.004))

    objs.append(add_rivet_batch("W1_Rivets", rivets, 0.026, 0.030, pal["metal_chrome"]))
    return objs


def build_w1_turret(pal: dict[str, bpy.types.Material]) -> list[bpy.types.Object]:
    """Points East (+X). Rendered inside 0.625 BU ortho frame -> 40x40 px final."""
    objs: list[bpy.types.Object] = []

    # Compact sloped crimson armored turret housing
    objs.append(add_bevel_box("W1T_Body", (0.30, 0.26, 0.17), (-0.02, 0.0, 0.14), pal["hull_W"], bevel=0.028, taper_top=0.86))
    # Rear counterweight bustle with dark steel vents
    objs.append(add_bevel_box("W1T_Bustle", (0.14, 0.22, 0.14), (-0.18, 0.0, 0.13), pal["steel_dark"], bevel=0.02))
    objs.append(add_bevel_box("W1T_Vent1", (0.04, 0.15, 0.03), (-0.19, 0.0, 0.205), pal["metal_machined"], bevel=0.004))
    # Top armored cupola hatch
    objs.append(add_cylinder("W1T_Hatch", 0.075, 0.068, 0.055, 10, (-0.03, 0.0, 0.24), pal["steel_slate"], bevel=0.01, smooth=False))
    # Side curved brass/gunmetal ammo drum (right / South cheek)
    objs.append(add_cylinder("W1T_AmmoDrum", 0.085, 0.085, 0.10, 14, (-0.02, -0.175, 0.14), pal["metal_gunmetal"], bevel=0.012, rot_euler=(math.pi * 0.5, 0, 0)))
    objs.append(add_cylinder("W1T_AmmoCap", 0.052, 0.052, 0.03, 12, (-0.02, -0.22, 0.14), pal["brass"], bevel=0.006, rot_euler=(math.pi * 0.5, 0, 0)))
    # Front-left targeting optic housing (glossy crimson lens)
    objs.append(add_bevel_box("W1T_OpticBox", (0.09, 0.075, 0.08), (0.05, 0.145, 0.16), pal["steel_dark"], bevel=0.012))
    objs.append(add_cylinder("W1T_OpticLens", 0.024, 0.024, 0.03, 10, (0.095, 0.145, 0.16), pal["em_red"], bevel=0.004, rot_euler=(0, math.pi * 0.5, 0)))

    # Heavy autocannon barrel pointing East (+X)
    # Perforated cooling jacket
    objs.append(add_cylinder("W1T_Jacket", 0.058, 0.052, 0.18, 12, (0.14, 0.0, 0.14), pal["steel_dark"], bevel=0.008, rot_euler=(0, math.pi * 0.5, 0)))
    for bx in (0.11, 0.17):
        objs.append(add_cylinder(f"W1T_JacketRing_{bx}", 0.066, 0.066, 0.028, 12, (bx, 0.0, 0.14), pal["metal_machined"], bevel=0.004, rot_euler=(0, math.pi * 0.5, 0)))
    # Inner steel barrel
    objs.append(add_cylinder("W1T_Barrel", 0.036, 0.032, 0.24, 12, (0.21, 0.0, 0.14), pal["metal_gunmetal"], bevel=0.004, rot_euler=(0, math.pi * 0.5, 0)))
    # Flared slotted muzzle brake
    objs.append(add_bevel_box("W1T_Muzzle", (0.075, 0.088, 0.075), (0.275, 0.0, 0.14), pal["metal_chrome"], bevel=0.010))
    objs.append(add_cylinder("W1T_Bore", 0.020, 0.020, 0.025, 10, (0.312, 0.0, 0.14), pal["rubber"], bevel=0.0, rot_euler=(0, math.pi * 0.5, 0)))

    return objs


# ---------------------------------------------------------------------------
# 7. PlayerDrone (44x44 px final = 2x logical 22x22, facing East +X)
# ---------------------------------------------------------------------------

def build_player_drone(pal: dict[str, bpy.types.Material]) -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []

    # Under-frame dark alloy chassis
    objs.append(add_bevel_box("PD_Chassis", (0.38, 0.30, 0.11), (-0.01, 0, 0.11), pal["steel_dark"], bevel=0.022))
    # Sleek white-slate swept hexagonal fuselage
    objs.append(add_bevel_box("PD_Hull", (0.36, 0.24, 0.12), (-0.01, 0, 0.18), pal["steel_white"], bevel=0.035, taper_top=0.78))
    # Forward tapered nose cowling pointing East (+X)
    objs.append(add_bevel_box("PD_Nose", (0.18, 0.17, 0.09), (0.16, 0, 0.17), pal["steel_light"], bevel=0.025, taper_top=0.72))
    # Recessed dorsal cyan reactor core
    objs.append(add_hollow_ring("PD_CoreBezel", 0.092, 0.058, 0.05, 12, (-0.03, 0, 0.24), pal["metal_gunmetal"], bevel=0.008))
    objs.append(add_sphere("PD_CoreGlow", 0.058, (-0.03, 0, 0.235), pal["em_cyan"], subdivisions=2, scale=(1.0, 1.0, 0.55)))

    # 4 shrouded corner VTOL rotor ducts + spinning dark blades + cyan thruster glow
    for sx in (-1, 1):
        for sy in (-1, 1):
            dx, dy = sx * 0.19 - 0.02, sy * 0.205
            # Support arm connecting fuselage to duct
            ang = math.atan2(dy, dx + 0.02)
            objs.append(add_bevel_box(f"PD_Arm_{sx}_{sy}", (0.20, 0.052, 0.052), (dx * 0.58, dy * 0.58, 0.145), pal["steel_slate"], bevel=0.01, rot_z=ang))
            # Shrouded duct ring
            objs.append(add_hollow_ring(f"PD_Duct_{sx}_{sy}", 0.096, 0.068, 0.075, 14, (dx, dy, 0.155), pal["steel_white"] if sx > 0 else pal["steel_light"], bevel=0.012))
            # Subtle inner cyan thruster ring glow
            objs.append(add_hollow_ring(f"PD_Thrust_{sx}_{sy}", 0.066, 0.044, 0.022, 12, (dx, dy, 0.14), pal["em_cyan_line"], bevel=0.003))
            # Hub + tiny rotor blades
            objs.append(add_cylinder(f"PD_Hub_{sx}_{sy}", 0.022, 0.018, 0.04, 8, (dx, dy, 0.16), pal["metal_gunmetal"], bevel=0.0))

    # Twin articulated forward mining/welding pincer arms
    for sy in (-1, 1):
        objs.append(add_bevel_box(f"PD_PincerBase_{sy}", (0.14, 0.046, 0.046), (0.21, sy * 0.095, 0.14), pal["metal_machined"], bevel=0.008, rot_z=-sy * 0.22))
        objs.append(add_cylinder(f"PD_Joint_{sy}", 0.026, 0.026, 0.055, 8, (0.16, sy * 0.095, 0.14), pal["brass"], bevel=0.004))
        objs.append(add_bevel_box(f"PD_Tip_{sy}", (0.065, 0.030, 0.032), (0.285, sy * 0.072, 0.14), pal["em_cyan_line"], bevel=0.005, rot_z=-sy * 0.45))

    return objs


# ---------------------------------------------------------------------------
# 8. Gate 0 Terrain (`plains_forest` 4 seamless variants, water, shores)
# Uses 3x3 periodic wrapping in XY so ground tiles are mathematically seamless!
# ---------------------------------------------------------------------------

def _make_grass_mat(name: str, soil_rgb, grass_a, grass_b, scale: float = 11.0, blade_detail: float = 0.0) -> bpy.types.Material:
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    # Multi-scale organic FBM meadow shader (rich micro-grass texture, low macro contrast!)
    tc = nt.nodes.new("ShaderNodeTexCoord")
    n1 = nt.nodes.new("ShaderNodeTexNoise")
    n1.inputs["Scale"].default_value = scale
    n1.inputs["Detail"].default_value = 10.0
    n1.inputs["Roughness"].default_value = 0.65
    n1.inputs["Distortion"].default_value = 0.35
    nt.links.new(tc.outputs["Object"], n1.inputs["Vector"])

    n2 = nt.nodes.new("ShaderNodeTexNoise")
    n2.inputs["Scale"].default_value = scale * 4.8
    n2.inputs["Detail"].default_value = 12.0
    n2.inputs["Roughness"].default_value = 0.78
    nt.links.new(tc.outputs["Object"], n2.inputs["Vector"])

    n3 = nt.nodes.new("ShaderNodeTexVoronoi")
    n3.inputs["Scale"].default_value = scale * 7.5
    nt.links.new(tc.outputs["Object"], n3.inputs["Vector"])

    mix_g = nt.nodes.new("ShaderNodeMix")
    mix_g.data_type = "RGBA"
    mix_g.inputs["A"].default_value = (*grass_a, 1.0)
    mix_g.inputs["B"].default_value = (*grass_b, 1.0)
    nt.links.new(n1.outputs["Fac"], mix_g.inputs["Factor"])

    ramp_soil = nt.nodes.new("ShaderNodeValToRGB")
    ramp_soil.color_ramp.elements[0].position = 0.34
    ramp_soil.color_ramp.elements[0].color = (0.0, 0.0, 0.0, 1.0)
    ramp_soil.color_ramp.elements[1].position = 0.74
    ramp_soil.color_ramp.elements[1].color = (0.42, 0.42, 0.42, 1.0)
    nt.links.new(n2.outputs["Fac"], ramp_soil.inputs["Fac"])

    mix_s = nt.nodes.new("ShaderNodeMix")
    mix_s.data_type = "RGBA"
    mix_s.inputs["B"].default_value = (*soil_rgb, 1.0)
    nt.links.new(ramp_soil.outputs["Color"], mix_s.inputs["Factor"])
    nt.links.new(mix_g.outputs["Result"], mix_s.inputs["A"])

    # Subtle micro-blade shading via fine Voronoi/Noise multiply
    blade_ramp = nt.nodes.new("ShaderNodeValToRGB")
    blade_ramp.color_ramp.elements[0].position = 0.15
    blade_ramp.color_ramp.elements[0].color = (0.76, 0.78, 0.74, 1.0)
    blade_ramp.color_ramp.elements[1].position = 0.85
    blade_ramp.color_ramp.elements[1].color = (1.08, 1.10, 1.05, 1.0)
    nt.links.new(n3.outputs["Distance"], blade_ramp.inputs["Fac"])

    final_mul = nt.nodes.new("ShaderNodeMix")
    final_mul.data_type = "RGBA"
    final_mul.blend_type = "MULTIPLY"
    final_mul.inputs["Factor"].default_value = 0.52 + blade_detail
    nt.links.new(mix_s.outputs["Result"], final_mul.inputs["A"])
    nt.links.new(blade_ramp.outputs["Color"], final_mul.inputs["B"])
    nt.links.new(final_mul.outputs["Result"], bsdf.inputs["Base Color"])

    bsdf.inputs["Roughness"].default_value = 0.94
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.36
    bump.inputs["Distance"].default_value = 0.015
    nt.links.new(n2.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def _make_water_mat(name: str, deep_rgb, light_rgb) -> bpy.types.Material:
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    wave = nt.nodes.new("ShaderNodeTexWave")
    wave.wave_type = "BANDS"
    wave.bands_direction = "DIAGONAL"
    wave.inputs["Scale"].default_value = 4.2
    wave.inputs["Distortion"].default_value = 3.8
    wave.inputs["Detail"].default_value = 4.0
    nt.links.new(tc.outputs["Object"], wave.inputs["Vector"])

    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs["A"].default_value = (*deep_rgb, 1.0)
    mix.inputs["B"].default_value = (*light_rgb, 1.0)
    nt.links.new(wave.outputs["Fac"], mix.inputs["Factor"])
    nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.24
    bsdf.inputs["Specular IOR Level"].default_value = 0.65

    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.14
    bump.inputs["Distance"].default_value = 0.015
    nt.links.new(wave.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def _add_periodic_obj(name: str, bm_fn, mat: bpy.types.Material, base_xy: tuple[float, float], z: float, tile_size: float = 1.0) -> None:
    """Places 3D geometry wrapped across 3x3 periodic copies if near border for seamless tiling."""
    x0, y0 = base_xy
    offsets_x = [0.0]
    offsets_y = [0.0]
    if x0 < -0.34 * tile_size:
        offsets_x.append(tile_size)
    elif x0 > 0.34 * tile_size:
        offsets_x.append(-tile_size)
    if y0 < -0.34 * tile_size:
        offsets_y.append(tile_size)
    elif y0 > 0.34 * tile_size:
        offsets_y.append(-tile_size)
    for ox in offsets_x:
        for oy in offsets_y:
            bm_fn(f"{name}_{ox:.1f}_{oy:.1f}", x0 + ox, y0 + oy, z, mat)


def build_plains_tile(variant: str, pal: dict[str, bpy.types.Material]) -> list[bpy.types.Object]:
    """Low-contrast organic plains_forest tile (Factorio-grade subtle mossy ground, NO blobby pancakes!)."""
    seed_map = {"a": 101, "b": 202, "c": 303, "d": 404}
    rng = random.Random(seed_map.get(variant, 101))

    # Rich matte olive-moss ground plane (matches DESIGN.md #4A5943/#55664C, low contrast so buildings pop!)
    # Shift shader offset per variant gently by varying scale/soil ratio
    soil_tint = {
        "a": (0.105, 0.095, 0.068),
        "b": (0.125, 0.112, 0.078),
        "c": (0.098, 0.092, 0.066),
        "d": (0.118, 0.105, 0.074),
    }.get(variant, (0.11, 0.10, 0.07))
    ground_mat = _make_grass_mat(
        f"Mat_Plains_{variant}",
        soil_rgb=soil_tint,
        grass_a=(0.078, 0.112, 0.058),
        grass_b=(0.115, 0.156, 0.080),
        scale=10.5,
        blade_detail=0.14,
    )
    blade_mat = _make_grass_mat(
        f"Mat_Blade_{variant}",
        soil_rgb=(0.065, 0.095, 0.045),
        grass_a=(0.095, 0.148, 0.068),
        grass_b=(0.148, 0.212, 0.095),
        scale=22.0,
    )
    pebble_mat = pal["stone_rock"]

    bpy.ops.mesh.primitive_plane_add(size=3.0, location=(0, 0, 0))
    plane = bpy.context.active_object
    plane.name = f"PlainsGround_{variant}"
    plane.data.materials.append(ground_mat)
    objs = [plane]

    # Fine clustered grass blades (tiny thin tilted tufts, NOT round pebbles/lilypads!)
    n_clusters = 8 if variant in ("a", "c") else 11
    for i in range(n_clusters):
        cx = rng.uniform(-0.44, 0.44)
        cy = rng.uniform(-0.44, 0.44)
        for b in range(3):
            ox = rng.uniform(-0.028, 0.028)
            oy = rng.uniform(-0.028, 0.028)
            ang = rng.uniform(0, math.tau)
            ln = rng.uniform(0.036, 0.062)
            def make_b(nm, px, py, pz, m, ang=ang, ln=ln):
                objs.append(add_bevel_box(nm, (ln, 0.014, 0.018), (px, py, pz), m, bevel=0.004, rot_euler=(0.35, -0.25, ang)))
            _add_periodic_obj(f"Blade_{i}_{b}", make_b, blade_mat, (cx + ox, cy + oy), 0.007)

    # Sparse tiny grounded grit pebbles
    n_pebbles = 3 if variant in ("a", "c") else 6
    for i in range(n_pebbles):
        px = rng.uniform(-0.45, 0.45)
        py = rng.uniform(-0.45, 0.45)
        r = rng.uniform(0.016, 0.029)
        def make_p(nm, x, y, z, m, r=r, sd=i + 91):
            objs.append(add_rock_chunk(nm, r, (x, y, z), m, seed=sd, scale=(1.1, 0.82, 0.48), subdivisions=1, jagged=0.32))
        _add_periodic_obj(f"Pebble_{i}", make_p, pebble_mat, (px, py), 0.005)

    return objs


def build_water_deep() -> list[bpy.types.Object]:
    water_mat = _make_water_mat("Mat_WaterDeep", (0.028, 0.095, 0.145), (0.048, 0.145, 0.205))
    bpy.ops.mesh.primitive_plane_add(size=3.0, location=(0, 0, 0))
    plane = bpy.context.active_object
    plane.name = "WaterDeep"
    plane.data.materials.append(water_mat)
    return [plane]


def _add_wavy_bank(name: str, y_edge: float, y_back: float, z_top: float, mat: bpy.types.Material, rz: float, phase: float = 0.0, amp: float = 0.055) -> bpy.types.Object:
    """Builds a periodic sinusoidal organic shoreline strip along X in [-1.0, 1.0] rotated by rz."""
    bm = bmesh.new()
    nx = 40
    top_front, top_back, bot_front, bot_back = [], [], [], []
    ca, sa = math.cos(rz), math.sin(rz)

    def xform(x: float, y: float, z: float) -> tuple[float, float, float]:
        return (x * ca - y * sa, x * sa + y * ca, z)

    for i in range(nx + 1):
        t = i / nx
        x = -1.0 + t * 2.0
        wave = amp * math.sin(x * math.tau + phase) + amp * 0.42 * math.sin(x * math.tau * 2.0 + phase * 1.7)
        ye = y_edge + wave
        top_front.append(bm.verts.new(xform(x, ye + 0.03, z_top)))
        top_back.append(bm.verts.new(xform(x, y_back, z_top)))
        bot_front.append(bm.verts.new(xform(x, ye - 0.02, -0.02)))
        bot_back.append(bm.verts.new(xform(x, y_back, -0.02)))
    for i in range(nx):
        bm.faces.new((top_front[i], top_front[i + 1], top_back[i + 1], top_back[i]))
        bm.faces.new((bot_front[i], bot_front[i + 1], top_front[i + 1], top_front[i]))
    return _finish_mesh(name, bm, mat, smooth=True)


def build_water_shore(direction: str, pal: dict[str, bpy.types.Material]) -> list[bpy.types.Object]:
    """
    direction in ('n', 'e', 's', 'w'): organic wavy shoreline earthen bank on that edge,
    beveling down into shallow turquoise foam edge and deep water (periodic along edge axis).
    """
    water_mat = _make_water_mat("Mat_WaterShallow", (0.032, 0.105, 0.155), (0.058, 0.165, 0.225))
    foam_mat = _make_water_mat("Mat_WaterFoam", (0.14, 0.28, 0.34), (0.24, 0.40, 0.45))
    mud_mat = _make_grass_mat("Mat_ShoreMud", (0.15, 0.135, 0.098), (0.18, 0.162, 0.118), (0.125, 0.112, 0.082), scale=12.0)
    grass_mat = _make_grass_mat("Mat_ShoreGrass", (0.105, 0.095, 0.068), (0.078, 0.112, 0.058), (0.115, 0.156, 0.080), scale=10.5, blade_detail=0.14)

    bpy.ops.mesh.primitive_plane_add(size=3.0, location=(0, 0, 0))
    water = bpy.context.active_object
    water.name = f"ShoreWater_{direction}"
    water.data.materials.append(water_mat)
    objs = [water]

    rot_map = {"n": 0.0, "w": math.pi * 0.5, "s": math.pi, "e": -math.pi * 0.5}
    phase_map = {"n": 0.2, "e": 1.3, "s": 2.4, "w": 3.6}
    rz = rot_map[direction]
    ph = phase_map[direction]
    ca, sa = math.cos(rz), math.sin(rz)

    def place(x, y, z):
        return (x * ca - y * sa, x * sa + y * ca, z)

    # Organic wavy layered bank strips (foam -> wet earth -> grassy top)
    objs.append(_add_wavy_bank(f"ShoreFoam_{direction}", 0.14, 0.32, 0.012, foam_mat, rz, phase=ph, amp=0.052))
    objs.append(_add_wavy_bank(f"ShoreMud_{direction}", 0.21, 0.44, 0.036, mud_mat, rz, phase=ph, amp=0.048))
    objs.append(_add_wavy_bank(f"ShoreGrass_{direction}", 0.31, 0.72, 0.062, grass_mat, rz, phase=ph + 0.15, amp=0.044))

    # Organic bank pebbles (periodic along bank axis)
    rng = random.Random(hash(direction) & 0xFFFF)
    for i in range(9):
        bx = rng.uniform(-0.44, 0.44)
        by = rng.uniform(0.20, 0.36)
        r = rng.uniform(0.024, 0.052)
        for ox in (-1.0, 0.0, 1.0):
            objs.append(add_rock_chunk(f"ShoreRock_{direction}_{i}_{ox}", r, place(bx + ox, by, 0.048), pal["stone_rock"], seed=i * 11, scale=(1.1, 0.85, 0.48), subdivisions=1))

    return objs


# ---------------------------------------------------------------------------
# 9. Organic 3D Ore & Resource Deposits (64x64 transparent) + 6 Resource Icons
# ---------------------------------------------------------------------------

def build_deposit(kind: str, pal: dict[str, bpy.types.Material], icon_mode: bool = False) -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []
    sc = 1.08 if icon_mode else 0.96

    if kind == "stone":
        specs = [
            (0.02, 0.02, 0.09, 0.23, (1.10, 0.92, 0.72), 11),
            (-0.22, -0.14, 0.07, 0.16, (0.95, 1.08, 0.68), 22),
            (0.24, -0.10, 0.06, 0.15, (1.05, 0.88, 0.65), 33),
            (-0.16, 0.22, 0.06, 0.14, (0.90, 1.02, 0.66), 44),
            (0.19, 0.20, 0.05, 0.12, (1.0, 0.92, 0.62), 55),
            (-0.34, 0.05, 0.04, 0.09, (1.0, 0.9, 0.6), 66),
            (0.04, -0.29, 0.04, 0.09, (1.1, 0.85, 0.6), 77),
        ]
        for i, (x, y, z, r, scl, sd) in enumerate(specs):
            objs.append(add_rock_chunk(f"Stone_{i}", r * sc, (x * sc, y * sc, z * sc), pal["stone_rock"], seed=sd, scale=scl, subdivisions=2, jagged=0.30))

    elif kind == "iron_ore":
        host_specs = [
            (0.0, 0.0, 0.08, 0.22, (1.08, 0.94, 0.70), 101),
            (-0.21, 0.15, 0.06, 0.15, (1.0, 0.9, 0.66), 102),
            (0.22, -0.13, 0.06, 0.16, (0.95, 1.08, 0.66), 103),
        ]
        vein_specs = [
            (0.04, 0.06, 0.13, 0.14, (1.2, 0.78, 0.82), 111),
            (-0.14, -0.18, 0.08, 0.13, (0.92, 1.05, 0.75), 112),
            (0.20, 0.16, 0.07, 0.12, (1.05, 0.85, 0.78), 113),
            (-0.26, -0.02, 0.05, 0.09, (0.9, 1.1, 0.72), 114),
            (0.08, -0.26, 0.05, 0.08, (1.1, 0.85, 0.7), 115),
        ]
        for i, (x, y, z, r, scl, sd) in enumerate(host_specs):
            objs.append(add_rock_chunk(f"IronHost_{i}", r * sc, (x * sc, y * sc, z * sc), pal["iron_host"], seed=sd, scale=scl, jagged=0.32))
        for i, (x, y, z, r, scl, sd) in enumerate(vein_specs):
            objs.append(add_rock_chunk(f"IronVein_{i}", r * sc, (x * sc, y * sc, z * sc), pal["iron_vein"], seed=sd, scale=scl, jagged=0.36))

    elif kind == "copper_ore":
        patina_specs = [
            (-0.08, -0.04, 0.07, 0.21, (1.1, 0.96, 0.68), 201),
            (0.20, -0.14, 0.06, 0.15, (0.95, 1.05, 0.66), 202),
            (-0.20, 0.18, 0.05, 0.13, (1.0, 0.9, 0.62), 203),
        ]
        vein_specs = [
            (0.03, 0.05, 0.12, 0.14, (1.18, 0.80, 0.85), 211),
            (0.18, 0.14, 0.08, 0.12, (0.90, 1.12, 0.82), 212),
            (-0.18, -0.15, 0.08, 0.12, (1.08, 0.82, 0.80), 213),
            (0.06, -0.24, 0.06, 0.09, (1.0, 0.92, 0.78), 214),
            (-0.28, 0.04, 0.05, 0.08, (0.85, 1.05, 0.75), 215),
        ]
        for i, (x, y, z, r, scl, sd) in enumerate(patina_specs):
            objs.append(add_rock_chunk(f"CopperPat_{i}", r * sc, (x * sc, y * sc, z * sc), pal["copper_patina"], seed=sd, scale=scl, jagged=0.34))
        for i, (x, y, z, r, scl, sd) in enumerate(vein_specs):
            objs.append(add_rock_chunk(f"CopperVein_{i}", r * sc, (x * sc, y * sc, z * sc), pal["copper_vein"], seed=sd, scale=scl, jagged=0.40))

    elif kind == "coal":
        specs = [
            (0.0, 0.02, 0.10, 0.21, (1.12, 0.86, 0.78), 301),
            (-0.22, -0.12, 0.07, 0.15, (0.88, 1.15, 0.72), 302),
            (0.22, -0.09, 0.07, 0.15, (1.05, 0.82, 0.74), 303),
            (-0.13, 0.22, 0.06, 0.13, (0.92, 1.04, 0.70), 304),
            (0.18, 0.20, 0.05, 0.12, (1.08, 0.85, 0.68), 305),
            (-0.02, -0.28, 0.04, 0.09, (1.0, 0.88, 0.65), 306),
        ]
        for i, (x, y, z, r, scl, sd) in enumerate(specs):
            objs.append(add_rock_chunk(f"Coal_{i}", r * sc, (x * sc, y * sc, z * sc), pal["coal_rock"], seed=sd, scale=scl, subdivisions=2, jagged=0.42))

    elif kind == "wood":
        # 3 natural bark-covered logs with visible wood-ring end-grain!
        log_specs = [
            ((0.0, -0.04, 0.095), 0.105, 0.66, 0.22),
            ((-0.02, 0.16, 0.090), 0.095, 0.58, -0.18),
            ((0.04, -0.18, 0.195 if icon_mode else 0.088), 0.088, 0.54, 0.06),
        ]
        for i, ((lx, ly, lz), rad, length, rz) in enumerate(log_specs):
            x, y, z = lx * sc, ly * sc, lz * sc
            r, ln = rad * sc, length * sc
            # Bark body along X
            objs.append(add_cylinder(f"LogBark_{i}", r, r * 0.96, ln, 14, (x, y, z), pal["wood_bark"], bevel=0.008, rot_euler=(0, math.pi * 0.5, rz)))
            # Concentric ring end-grain caps on both ends
            ca, sa = math.cos(rz), math.sin(rz)
            for sgn in (-1, 1):
                ex = x + sgn * ca * (ln * 0.502)
                ey = y + sgn * sa * (ln * 0.502)
                objs.append(add_cylinder(f"LogEnd_{i}_{sgn}", r * 0.88, r * 0.88, 0.012, 14, (ex, ey, z), pal["wood_end"], bevel=0.0, rot_euler=(0, math.pi * 0.5, rz)))

    elif kind == "iron_ingot":
        # Classic stacked industrial stamped iron/steel ingots (3 crisp trapezoidal bars!)
        bar_specs = [
            ((0.0, -0.14, 0.075), 0.04),
            ((0.0, 0.14, 0.075), -0.05),
            ((0.0, 0.0, 0.215), 0.14),
        ]
        for i, ((bx, by, bz), rz) in enumerate(bar_specs):
            objs.append(add_bevel_box(f"Ingot_{i}", (0.58, 0.23, 0.135), (bx, by, bz), pal["iron_ingot"], bevel=0.024, taper_top=0.76, rot_z=rz))
            # Recessed top stamp groove
            objs.append(add_bevel_box(f"IngotStamp_{i}", (0.30, 0.075, 0.022), (bx, by, bz + 0.068), pal["steel_slate"], bevel=0.006, rot_z=rz))

    return objs
