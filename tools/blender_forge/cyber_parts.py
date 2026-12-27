"""
20 Dense High-Detail Parametric Cyber Sub-Assemblies for MInd (Blender 4.5.18 LTS).
Every part attaches cleanly to a target collection (BuildRoot) for warm-session clearing.
"""
from __future__ import annotations

import math
import random
import bmesh
import bpy
from mathutils import Matrix, Vector


# ---------------------------------------------------------------------------
# Internal collection & bmesh helpers
# ---------------------------------------------------------------------------

def _link_obj(obj: bpy.types.Object, col: bpy.types.Collection | None = None) -> bpy.types.Object:
    target = col if col is not None else bpy.context.scene.collection
    if obj.name not in target.objects:
        target.objects.link(obj)
    return obj


def _finish_mesh(name: str, bm: bmesh.types.BMesh, mat: bpy.types.Material, col: bpy.types.Collection | None = None, smooth: bool = False) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()
    if smooth:
        for p in mesh.polygons:
            p.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    return _link_obj(obj, col)


def _bevel_bm(bm: bmesh.types.BMesh, width: float, segments: int = 2) -> None:
    if width <= 0.0:
        return
    edges = [e for e in bm.edges if e.is_contiguous]
    if edges:
        bmesh.ops.bevel(bm, geom=edges, offset=width, segments=segments, affect="EDGES", clamp_overlap=True)


def add_box(
    name: str,
    size: tuple[float, float, float],
    loc: tuple[float, float, float],
    mat: bpy.types.Material,
    bevel: float = 0.025,
    taper_top: float = 1.0,
    rot_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
    col: bpy.types.Collection | None = None,
    segments: int = 2,
) -> bpy.types.Object:
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    sx, sy, sz = size
    for v in bm.verts:
        t = taper_top if v.co.z > 0 else 1.0
        v.co.x *= sx * t
        v.co.y *= sy * t
        v.co.z *= sz
    _bevel_bm(bm, bevel, segments=segments)
    obj = _finish_mesh(name, bm, mat, col=col, smooth=False)
    obj.location = loc
    obj.rotation_euler = rot_euler
    return obj


def add_cyl(
    name: str,
    r_bot: float,
    r_top: float,
    depth: float,
    verts: int,
    loc: tuple[float, float, float],
    mat: bpy.types.Material,
    bevel: float = 0.012,
    rot_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
    col: bpy.types.Collection | None = None,
    smooth: bool = True,
) -> bpy.types.Object:
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=verts, radius1=r_bot, radius2=r_top, depth=depth)
    if bevel > 0.0:
        _bevel_bm(bm, bevel, segments=2)
    obj = _finish_mesh(name, bm, mat, col=col, smooth=smooth)
    obj.location = loc
    obj.rotation_euler = rot_euler
    return obj


def add_ring(
    name: str,
    r_outer: float,
    r_inner: float,
    height: float,
    segs: int,
    loc: tuple[float, float, float],
    mat: bpy.types.Material,
    bevel: float = 0.01,
    rot_euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
    col: bpy.types.Collection | None = None,
) -> bpy.types.Object:
    bm = bmesh.new()
    top_o, top_i, bot_o, bot_i = [], [], [], []
    hz = height * 0.5
    for i in range(segs):
        a = (i / segs) * math.tau
        ca, sa = math.cos(a), math.sin(a)
        top_o.append(bm.verts.new((ca * r_outer, sa * r_outer, hz)))
        top_i.append(bm.verts.new((ca * r_inner, sa * r_inner, hz)))
        bot_o.append(bm.verts.new((ca * r_outer, sa * r_outer, -hz)))
        bot_i.append(bm.verts.new((ca * r_inner, sa * r_inner, -hz)))
    for i in range(segs):
        j = (i + 1) % segs
        bm.faces.new((top_o[i], top_o[j], top_i[j], top_i[i]))
        bm.faces.new((bot_i[i], bot_i[j], bot_o[j], bot_o[i]))
        bm.faces.new((bot_o[i], bot_o[j], top_o[j], top_o[i]))
        bm.faces.new((top_i[i], top_i[j], bot_i[j], bot_i[i]))
    if bevel > 0.0:
        _bevel_bm(bm, bevel, segments=1)
    obj = _finish_mesh(name, bm, mat, col=col, smooth=False)
    obj.location = loc
    obj.rotation_euler = rot_euler
    return obj


def _add_oct_prism(
    name: str,
    radius: float,
    height: float,
    chamfer: float,
    loc: tuple[float, float, float],
    mat: bpy.types.Material,
    taper_top: float = 1.0,
    bevel: float = 0.025,
    col: bpy.types.Collection | None = None,
) -> bpy.types.Object:
    bm = bmesh.new()
    pts_2d = [
        (-radius + chamfer, -radius), (radius - chamfer, -radius),
        (radius, -radius + chamfer), (radius, radius - chamfer),
        (radius - chamfer, radius), (-radius + chamfer, radius),
        (-radius, radius - chamfer), (-radius, -radius + chamfer),
    ]
    hz = height * 0.5
    bot = [bm.verts.new((x, y, -hz)) for x, y in pts_2d]
    top = [bm.verts.new((x * taper_top, y * taper_top, hz)) for x, y in pts_2d]
    bm.faces.new(list(reversed(bot)))
    bm.faces.new(top)
    n = len(pts_2d)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((bot[i], bot[j], top[j], top[i]))
    if bevel > 0.0:
        _bevel_bm(bm, bevel, segments=2)
    obj = _finish_mesh(name, bm, mat, col=col, smooth=False)
    obj.location = loc
    return obj


# ---------------------------------------------------------------------------
# 20 Parametric High-Detail Cyber Sub-Assemblies
# ---------------------------------------------------------------------------

# 1. chamfer_chassis
def chamfer_chassis(
    name: str,
    footprint: float,
    height: float,
    loc: tuple[float, float, float],
    mat_body: bpy.types.Material,
    mat_trim: bpy.types.Material,
    mat_bolt: bpy.types.Material,
    chamfer_frac: float = 0.14,
    col: bpy.types.Collection | None = None,
) -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []
    r = footprint * 0.5
    ch = footprint * chamfer_frac
    objs.append(_add_oct_prism(f"{name}_Base", r, height, ch, (loc[0], loc[1], loc[2] + height * 0.5), mat_body, taper_top=0.86, bevel=0.024, col=col))
    # Subtle stepped upper rim plate (steeper bevel for crisp 2.5D sculptural depth!)
    objs.append(_add_oct_prism(f"{name}_Deck", r * 0.86, height * 0.24, ch * 0.92, (loc[0], loc[1], loc[2] + height * 0.98), mat_trim, taper_top=0.88, bevel=0.015, col=col))
    # 4 corner armor bolts
    bo = r * 0.72
    for i, (sx, sy) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1))):
        objs.append(add_cyl(f"{name}_Bolt_{i}", 0.032, 0.028, 0.035, 6, (loc[0] + sx * bo, loc[1] + sy * bo, loc[2] + height * 1.11), mat_bolt, bevel=0.004, col=col, smooth=False))
    return objs


# 2. hex_grate_deck
def hex_grate_deck(
    name: str,
    width: float,
    depth: float,
    loc: tuple[float, float, float],
    mat_frame: bpy.types.Material,
    mat_glow: bpy.types.Material,
    bars: int = 5,
    col: bpy.types.Collection | None = None,
) -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []
    x, y, z = loc
    # Recessed narrow glow strips (wide enough to shine crisply through protective steel ribs!)
    for i in range(bars):
        t = (i / max(1, bars - 1) - 0.5) * (width * 0.70)
        objs.append(add_box(f"{name}_EmBar_{i}", (width * 0.088, depth * 0.74, 0.045), (x + t, y, z - 0.008), mat_glow, bevel=0.0, col=col))
    # Protective machined steel grate ribs crossing over glow bay
    for j in range(bars + 1):
        t = (j / bars - 0.5) * (width * 0.86)
        objs.append(add_box(f"{name}_RibX_{j}", (width * 0.062, depth * 0.88, 0.042), (x + t, y, z + 0.022), mat_frame, bevel=0.006, col=col, segments=1))
    objs.append(add_box(f"{name}_CrossRib", (width * 0.90, depth * 0.095, 0.045), (x, y, z + 0.026), mat_frame, bevel=0.006, col=col, segments=1))
    return objs


# 3. louver_cooling_bank
def louver_cooling_bank(
    name: str,
    length: float,
    width: float,
    loc: tuple[float, float, float],
    mat_frame: bpy.types.Material,
    mat_fin: bpy.types.Material,
    fins: int = 7,
    rot_z: float = 0.0,
    col: bpy.types.Collection | None = None,
) -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []
    ca, sa = math.cos(rot_z), math.sin(rot_z)
    x, y, z = loc
    objs.append(add_box(f"{name}_Housing", (length, width, 0.09), (x, y, z), mat_frame, bevel=0.012, rot_euler=(0, 0, rot_z), col=col))
    for i in range(fins):
        off = (i / max(1, fins - 1) - 0.5) * (length * 0.82)
        fx, fy = x + off * ca, y + off * sa
        objs.append(add_box(f"{name}_Fin_{i}", (length / (fins * 2.2), width * 0.82, 0.125), (fx, fy, z + 0.032), mat_fin, bevel=0.004, rot_euler=(0, 0.25, rot_z), col=col, segments=1))
    return objs


# 4. braided_cable_harness
def braided_cable_harness(
    name: str,
    points: list[tuple[float, float, float]],
    radius: float,
    mat_cable: bpy.types.Material,
    mat_clamp: bpy.types.Material | None = None,
    col: bpy.types.Collection | None = None,
) -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []
    curve = bpy.data.curves.new(f"{name}_Curve", type="CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = radius
    curve.bevel_resolution = 4
    spline = curve.splines.new("POLY")
    spline.points.add(len(points) - 1)
    for idx, p in enumerate(points):
        spline.points[idx].co = (p[0], p[1], p[2], 1.0)
    c_obj = bpy.data.objects.new(name, curve)
    c_obj.data.materials.append(mat_cable)
    objs.append(_link_obj(c_obj, col))
    if mat_clamp is not None and len(points) >= 2:
        mid = points[len(points) // 2]
        objs.append(add_cyl(f"{name}_Clamp", radius * 1.45, radius * 1.45, radius * 2.2, 8, mid, mat_clamp, bevel=0.004, col=col))
    return objs


# 5. hydraulic_strut_pair
def hydraulic_strut_pair(
    name: str,
    p0: tuple[float, float, float],
    p1: tuple[float, float, float],
    mat_housing: bpy.types.Material,
    mat_rod: bpy.types.Material,
    radius: float = 0.042,
    spacing: float = 0.11,
    col: bpy.types.Collection | None = None,
) -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []
    v0, v1 = Vector(p0), Vector(p1)
    d = v1 - v0
    length = d.length
    if length < 1e-4:
        return objs
    mid = (v0 + v1) * 0.5
    perp = Vector((-d.y, d.x, 0.0))
    if perp.length < 1e-4:
        perp = Vector((1.0, 0.0, 0.0))
    perp.normalize()
    rot = d.normalized().to_track_quat("Z", "Y").to_euler()
    for i, sgn in enumerate((-0.5, 0.5)):
        off = perp * (sgn * spacing)
        objs.append(add_cyl(f"{name}_Rod_{i}", radius * 0.62, radius * 0.62, length, 10, tuple(mid + off), mat_rod, bevel=0.003, rot_euler=tuple(rot), col=col))
        objs.append(add_cyl(f"{name}_Body_{i}", radius, radius, length * 0.56, 10, tuple(v0 + d * 0.30 + off), mat_housing, bevel=0.005, rot_euler=tuple(rot), col=col))
    return objs


# 6. capacitor_cell_array
def capacitor_cell_array(
    name: str,
    count: int,
    loc: tuple[float, float, float],
    mat_shell: bpy.types.Material,
    mat_cap: bpy.types.Material,
    mat_led: bpy.types.Material,
    radius: float = 0.068,
    spacing: float = 0.17,
    rot_z: float = 0.0,
    col: bpy.types.Collection | None = None,
) -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []
    ca, sa = math.cos(rot_z), math.sin(rot_z)
    x, y, z = loc
    for i in range(count):
        off = (i - (count - 1) * 0.5) * spacing
        cx, cy = x + off * ca, y + off * sa
        objs.append(add_cyl(f"{name}_Cell_{i}", radius, radius * 0.94, 0.28, 10, (cx, cy, z + 0.14), mat_shell, bevel=0.008, col=col))
        objs.append(add_cyl(f"{name}_Cap_{i}", radius * 0.72, radius * 0.72, 0.04, 10, (cx, cy, z + 0.29), mat_cap, bevel=0.005, col=col))
        # Tiny crisp indicator dot
        objs.append(add_cyl(f"{name}_Led_{i}", radius * 0.24, radius * 0.24, 0.02, 8, (cx, cy, z + 0.315), mat_led, bevel=0.0, col=col))
    return objs


# 7. holo_emitter_ring
def holo_emitter_ring(
    name: str,
    r_outer: float,
    r_inner: float,
    loc: tuple[float, float, float],
    mat_frame: bpy.types.Material,
    mat_glow: bpy.types.Material,
    segs: int = 24,
    col: bpy.types.Collection | None = None,
) -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []
    x, y, z = loc
    objs.append(add_ring(f"{name}_Bezel", r_outer, r_inner, 0.075, segs, (x, y, z), mat_frame, bevel=0.008, col=col))
    # Thin razor-crisp glowing seam tucked inside bezel
    mid_r = (r_outer + r_inner) * 0.5
    objs.append(add_ring(f"{name}_Seam", mid_r + (r_outer - r_inner) * 0.13, mid_r - (r_outer - r_inner) * 0.13, 0.032, segs, (x, y, z + 0.032), mat_glow, bevel=0.0, col=col))
    return objs


# 8. armored_dock_chute
def armored_dock_chute(
    name: str,
    loc: tuple[float, float, float],
    rot_z: float,
    mat_armor: bpy.types.Material,
    mat_trim: bpy.types.Material,
    mat_slot: bpy.types.Material,
    width: float = 0.72,
    col: bpy.types.Collection | None = None,
) -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []
    ca, sa = math.cos(rot_z), math.sin(rot_z)
    x, y, z = loc

    def local(lx, ly, lz):
        return (x + lx * ca - ly * sa, y + lx * sa + ly * ca, z + lz)

    objs.append(add_box(f"{name}_Tunnel", (0.52, width, 0.28), local(0.0, 0.0, 0.14), mat_armor, bevel=0.02, rot_euler=(0, 0, rot_z), col=col))
    objs.append(add_box(f"{name}_Slot", (0.34, width * 0.62, 0.14), local(0.11, 0.0, 0.14), mat_slot, bevel=0.008, rot_euler=(0, 0, rot_z), col=col))
    for i, sgn in enumerate((-1, 1)):
        objs.append(add_box(f"{name}_Guide_{i}", (0.48, 0.11, 0.34), local(0.03, sgn * width * 0.44, 0.17), mat_trim, bevel=0.014, rot_euler=(0, 0, rot_z), col=col))
    return objs


# 9. cryo_heatpipe_bundle
def cryo_heatpipe_bundle(
    name: str,
    p0: tuple[float, float, float],
    p1: tuple[float, float, float],
    mat_pipe: bpy.types.Material,
    mat_collar: bpy.types.Material,
    count: int = 3,
    radius: float = 0.032,
    col: bpy.types.Collection | None = None,
) -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []
    v0, v1 = Vector(p0), Vector(p1)
    d = v1 - v0
    length = d.length
    if length < 1e-4:
        return objs
    mid = (v0 + v1) * 0.5
    perp = Vector((-d.y, d.x, 0.0)).normalized() if (abs(d.x) + abs(d.y)) > 1e-4 else Vector((1.0, 0.0, 0.0))
    rot = d.normalized().to_track_quat("Z", "Y").to_euler()
    for i in range(count):
        off = perp * ((i - (count - 1) * 0.5) * radius * 2.45)
        objs.append(add_cyl(f"{name}_Pipe_{i}", radius, radius, length, 10, tuple(mid + off), mat_pipe, bevel=0.003, rot_euler=tuple(rot), col=col))
    for t in (0.28, 0.72):
        cp = v0 + d * t
        objs.append(add_box(f"{name}_Collar_{t:.2f}", (radius * 2.8, radius * 2.6 * count, radius * 2.0), tuple(cp), mat_collar, bevel=0.006, rot_euler=(0, 0, math.atan2(d.y, d.x)), col=col))
    return objs


# 10. maglev_track_segment (seamless along X, ZERO static arrows!)
def maglev_track_segment(
    name: str,
    length: float,
    loc: tuple[float, float, float],
    mat_carbon: bpy.types.Material,
    mat_rail: bpy.types.Material,
    mat_coil: bpy.types.Material,
    mat_em: bpy.types.Material,
    col: bpy.types.Collection | None = None,
) -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []
    x, y, z = loc
    # Dark carbon recessed channel bed
    objs.append(add_box(f"{name}_Bed", (length, 0.64, 0.08), (x, y, z + 0.04), mat_carbon, bevel=0.008, col=col))
    # Subtle longitudinal induction coils inside channel (purely symmetric, no directional arrows!)
    for i in range(4):
        cx = x + (i / 4.0 - 0.375) * length
        objs.append(add_box(f"{name}_Coil_{i}", (0.11, 0.34, 0.03), (cx, y, z + 0.088), mat_coil, bevel=0.004, col=col))
    # Ultra-thin twin center guide seam (slimmed for strict <= 4.2% emissive budget!)
    for sgn in (-1, 1):
        objs.append(add_box(f"{name}_Guide_{sgn}", (length, 0.012, 0.016), (x, y + sgn * 0.165, z + 0.095), mat_em, bevel=0.0, col=col))
    # Sleek beveled outer twin mag-lev rails
    for sgn in (-1, 1):
        objs.append(add_box(f"{name}_Rail_{sgn}", (length, 0.15, 0.17), (x, y + sgn * 0.34, z + 0.085), mat_rail, bevel=0.016, taper_top=0.80, col=col))
        objs.append(add_box(f"{name}_Lip_{sgn}", (length, 0.048, 0.048), (x, y + sgn * 0.275, z + 0.175), mat_coil, bevel=0.006, col=col))
    return objs


# 11. auger_drill_head
def auger_drill_head(
    name: str,
    radius: float,
    loc: tuple[float, float, float],
    mat_body: bpy.types.Material,
    mat_blade: bpy.types.Material,
    mat_core: bpy.types.Material,
    blades: int = 4,
    col: bpy.types.Collection | None = None,
) -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []
    x, y, z = loc
    objs.append(add_cyl(f"{name}_Hub", radius * 0.42, radius * 0.28, 0.34, 12, (x, y, z), mat_body, bevel=0.012, col=col))
    objs.append(add_cyl(f"{name}_Core", radius * 0.16, radius * 0.16, 0.37, 10, (x, y, z + 0.01), mat_core, bevel=0.004, col=col))
    for i in range(blades):
        a = (i / blades) * math.tau
        ca, sa = math.cos(a), math.sin(a)
        objs.append(add_box(
            f"{name}_Blade_{i}",
            (radius * 0.72, radius * 0.22, 0.16),
            (x + ca * radius * 0.48, y + sa * radius * 0.48, z - 0.02),
            mat_blade, bevel=0.012, taper_top=0.72, rot_euler=(0.24, 0.0, a + 0.22), col=col,
        ))
        # Carbide tooth tip
        objs.append(add_box(
            f"{name}_Tooth_{i}",
            (radius * 0.18, radius * 0.16, 0.19),
            (x + ca * radius * 0.80, y + sa * radius * 0.80, z - 0.01),
            mat_body, bevel=0.008, rot_euler=(0, 0, a + 0.22), col=col,
        ))
    return objs


# 12. toroidal_reactor_coil
def toroidal_reactor_coil(
    name: str,
    r_major: float,
    r_minor: float,
    loc: tuple[float, float, float],
    mat_coil: bpy.types.Material,
    mat_glow: bpy.types.Material,
    clamps: int = 8,
    col: bpy.types.Collection | None = None,
) -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []
    x, y, z = loc
    bpy.ops.mesh.primitive_torus_add(major_radius=r_major, minor_radius=r_minor, major_segments=32, minor_segments=12, location=(x, y, z))
    tor = bpy.context.active_object
    tor.name = f"{name}_Torus"
    tor.data.materials.append(mat_glow)
    if col is not None and tor.name not in col.objects:
        bpy.context.scene.collection.objects.unlink(tor)
        col.objects.link(tor)
    objs.append(tor)
    for i in range(clamps):
        a = (i / clamps) * math.tau
        ca, sa = math.cos(a), math.sin(a)
        objs.append(add_box(
            f"{name}_Clamp_{i}",
            (r_minor * 2.6, r_minor * 1.4, r_minor * 2.8),
            (x + ca * r_major, y + sa * r_major, z),
            mat_coil, bevel=0.01, rot_euler=(0, 0, a), col=col,
        ))
    return objs


# 13. solar_hex_array
def solar_hex_array(
    name: str,
    radius: float,
    loc: tuple[float, float, float],
    mat_frame: bpy.types.Material,
    mat_cell: bpy.types.Material,
    col: bpy.types.Collection | None = None,
) -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []
    x, y, z = loc
    for i in range(6):
        a = (i / 6.0) * math.tau
        cx, cy = x + math.cos(a) * radius * 0.56, y + math.sin(a) * radius * 0.56
        objs.append(add_cyl(f"{name}_HexF_{i}", radius * 0.36, radius * 0.36, 0.06, 6, (cx, cy, z), mat_frame, bevel=0.008, col=col, smooth=False))
        objs.append(add_cyl(f"{name}_HexC_{i}", radius * 0.28, radius * 0.28, 0.072, 6, (cx, cy, z + 0.006), mat_cell, bevel=0.004, col=col, smooth=False))
    return objs


# 14. turret_ring_socket
def turret_ring_socket(
    name: str,
    r_outer: float,
    r_inner: float,
    loc: tuple[float, float, float],
    mat_armor: bpy.types.Material,
    mat_race: bpy.types.Material,
    mat_led: bpy.types.Material,
    col: bpy.types.Collection | None = None,
) -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []
    x, y, z = loc
    objs.append(add_ring(f"{name}_Ring", r_outer, r_inner, 0.14, 24, (x, y, z + 0.07), mat_armor, bevel=0.012, col=col))
    objs.append(add_ring(f"{name}_Race", r_inner * 1.04, r_inner * 0.80, 0.11, 24, (x, y, z + 0.055), mat_race, bevel=0.006, col=col))
    for i in range(4):
        a = math.radians(45 + i * 90)
        objs.append(add_box(f"{name}_Led_{i}", (0.048, 0.048, 0.025), (x + math.cos(a) * r_outer * 1.08, y + math.sin(a) * r_outer * 1.08, z + 0.13), mat_led, bevel=0.0, rot_euler=(0, 0, a), col=col))
    return objs


# 15. railgun_barrel_assembly (facing East +X!)
def railgun_barrel_assembly(
    name: str,
    loc: tuple[float, float, float],
    mat_armor: bpy.types.Material,
    mat_rail: bpy.types.Material,
    mat_coil: bpy.types.Material,
    mat_em: bpy.types.Material,
    length: float = 0.44,
    spread: float = 0.068,
    col: bpy.types.Collection | None = None,
) -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []
    x, y, z = loc
    for sgn in (-1, 1):
        objs.append(add_box(f"{name}_Rail_{sgn}", (length, 0.052, 0.075), (x + length * 0.5, y + sgn * spread, z), mat_rail, bevel=0.008, col=col))
    objs.append(add_box(f"{name}_CoreGlow", (length * 0.72, 0.022, 0.032), (x + length * 0.42, y, z), mat_em, bevel=0.0, col=col))
    for t in (0.28, 0.62, 0.90):
        objs.append(add_box(f"{name}_Collar_{t:.2f}", (0.052, spread * 2.7, 0.095), (x + length * t, y, z), mat_armor if t < 0.85 else mat_coil, bevel=0.008, col=col))
    return objs


# 16. vls_missile_pod
def vls_missile_pod(
    name: str,
    loc: tuple[float, float, float],
    mat_armor: bpy.types.Material,
    mat_silo: bpy.types.Material,
    rows: int = 2,
    cols: int = 2,
    col: bpy.types.Collection | None = None,
) -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []
    x, y, z = loc
    w, d = cols * 0.14 + 0.08, rows * 0.14 + 0.08
    objs.append(add_box(f"{name}_Pod", (w, d, 0.22), (x, y, z + 0.11), mat_armor, bevel=0.014, col=col))
    for r in range(rows):
        for c in range(cols):
            cx = x + (c - (cols - 1) * 0.5) * 0.14
            cy = y + (r - (rows - 1) * 0.5) * 0.14
            objs.append(add_cyl(f"{name}_Cell_{r}_{c}", 0.048, 0.048, 0.05, 8, (cx, cy, z + 0.215), mat_silo, bevel=0.004, col=col))
    return objs


# 17. interlocking_cyber_wall
def interlocking_cyber_wall(
    name: str,
    size: float,
    loc: tuple[float, float, float],
    mat_carbon: bpy.types.Material,
    mat_gunmetal: bpy.types.Material,
    mat_seam: bpy.types.Material,
    col: bpy.types.Collection | None = None,
) -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []
    x, y, z = loc
    # Tight 98% footprint seamless interlocking armor plate (steeper chamfer for 2.5D depth!)
    objs.append(add_box(f"{name}_Base", (size * 0.98, size * 0.98, 0.42), (x, y, z + 0.21), mat_carbon, bevel=0.030, taper_top=0.85, col=col))
    # Angled cross-braced raised titanium/gunmetal cap plates
    objs.append(add_box(f"{name}_CapCrossA", (size * 0.86, size * 0.26, 0.12), (x, y, z + 0.44), mat_gunmetal, bevel=0.018, taper_top=0.80, col=col))
    objs.append(add_box(f"{name}_CapCrossB", (size * 0.26, size * 0.86, 0.12), (x, y, z + 0.44), mat_gunmetal, bevel=0.018, taper_top=0.80, col=col))
    # Corner faceted buttresses
    off = size * 0.29
    for i, (sx, sy) in enumerate(((-1, -1), (1, -1), (1, 1), (-1, 1))):
        objs.append(add_box(f"{name}_Butt_{i}", (size * 0.26, size * 0.26, 0.15), (x + sx * off, y + sy * off, z + 0.45), mat_gunmetal, bevel=0.018, taper_top=0.76, col=col))
    # Sleeker recessed steel-cyan tactical armor core (no bright white repeating dots!)
    objs.append(add_box(f"{name}_Seam", (size * 0.12, size * 0.12, 0.03), (x, y, z + 0.49), mat_seam, bevel=0.004, rot_euler=(0, 0, math.pi * 0.25), col=col))
    objs.append(add_box(f"{name}_SeamCap", (size * 0.075, size * 0.075, 0.036), (x, y, z + 0.502), mat_carbon, bevel=0.004, rot_euler=(0, 0, math.pi * 0.25), col=col))
    return objs


# 18. radar_sensor_dish
def radar_sensor_dish(
    name: str,
    radius: float,
    loc: tuple[float, float, float],
    mat_armor: bpy.types.Material,
    mat_chrome: bpy.types.Material,
    mat_led: bpy.types.Material,
    col: bpy.types.Collection | None = None,
) -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []
    x, y, z = loc
    objs.append(add_cyl(f"{name}_Mast", radius * 0.22, radius * 0.18, 0.24, 10, (x, y, z + 0.12), mat_armor, bevel=0.008, col=col))
    objs.append(add_cyl(f"{name}_Dish", radius, radius * 0.35, 0.12, 16, (x, y, z + 0.28), mat_chrome, bevel=0.01, rot_euler=(0.35, 0.0, 0.5), col=col))
    objs.append(add_cyl(f"{name}_Feed", radius * 0.12, radius * 0.08, 0.18, 8, (x, y - radius * 0.15, z + 0.36), mat_led, bevel=0.0, rot_euler=(0.35, 0.0, 0.5), col=col))
    return objs


# 19. distillation_silo_tower
def distillation_silo_tower(
    name: str,
    radius: float,
    height: float,
    loc: tuple[float, float, float],
    mat_body: bpy.types.Material,
    mat_band: bpy.types.Material,
    col: bpy.types.Collection | None = None,
) -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []
    x, y, z = loc
    objs.append(add_cyl(f"{name}_Shell", radius, radius * 0.94, height, 16, (x, y, z + height * 0.5), mat_body, bevel=0.018, col=col))
    for t in (0.28, 0.58, 0.88):
        objs.append(add_ring(f"{name}_Band_{t:.2f}", radius * 1.07, radius * 0.92, 0.065, 16, (x, y, z + height * t), mat_band, bevel=0.008, col=col))
    objs.append(add_cyl(f"{name}_Dome", radius * 0.84, radius * 0.42, 0.14, 16, (x, y, z + height + 0.06), mat_band, bevel=0.012, col=col))
    return objs


# 20. thruster_duct_pod
def thruster_duct_pod(
    name: str,
    loc: tuple[float, float, float],
    mat_shroud: bpy.types.Material,
    mat_hub: bpy.types.Material,
    mat_glow: bpy.types.Material,
    radius: float = 0.095,
    col: bpy.types.Collection | None = None,
) -> list[bpy.types.Object]:
    objs: list[bpy.types.Object] = []
    x, y, z = loc
    objs.append(add_ring(f"{name}_Shroud", radius, radius * 0.68, 0.072, 16, (x, y, z), mat_shroud, bevel=0.009, col=col))
    objs.append(add_cyl(f"{name}_Hub", radius * 0.24, radius * 0.24, 0.075, 10, (x, y, z), mat_hub, bevel=0.004, col=col))
    # Tiny crisp glow ring inside duct
    objs.append(add_ring(f"{name}_RingGlow", radius * 0.56, radius * 0.44, 0.024, 16, (x, y, z + 0.005), mat_glow, bevel=0.0, col=col))
    return objs


# Helper: Angular faceted mineral crystal chunk (for cyber deposits!)
def add_faceted_crystal(
    name: str,
    radius: float,
    loc: tuple[float, float, float],
    mat: bpy.types.Material,
    seed: int = 1,
    scale: tuple[float, float, float] = (1.0, 1.0, 1.0),
    jagged: float = 0.28,
    col: bpy.types.Collection | None = None,
) -> bpy.types.Object:
    rng = random.Random(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=radius)
    for v in bm.verts:
        f = 1.0 + rng.uniform(-jagged, jagged)
        v.co.x *= f * scale[0]
        v.co.y *= f * scale[1]
        v.co.z *= f * scale[2]
        if v.co.z < -radius * 0.35:
            v.co.z = -radius * 0.35  # Seat flat onto ground!
    obj = _finish_mesh(name, bm, mat, col=col, smooth=False)  # flat-shaded razor facets!
    obj.location = loc
    return obj
