"""
Tactical Neo-Cyber PBR Material Library (80/15/5 + Real CC0 ambientCG 1K PBR Maps)
for Blender 4.5.18 LTS Cycles (Sharp Studio Neo-Cyber).

Key visual craft:
- Loads CC0-1.0 1K JPG maps from tools/blender_forge/_cache_pbr/ (index.json) via
  BOX projection + Height->ShaderNodeBump (NEVER tangent NormalMap on UV-less bmesh!).
- Automatic multi-octave procedural fallback if any PBR image is missing.
- 80% Matte Carbon/Gunmetal/Titanium-Ceramic + ray-traced ShaderNodeBevel edge-wear.
- 15% Machined Greebles (chrome, copper busbars, dark glass, cyber hazard stripes).
- 5% Strict Semantic HDR Emissives tagged mat["is_emissive"] = True for Holdout pass.
"""
from __future__ import annotations

import json
import math
from pathlib import Path
import bpy

PBR_CACHE_DIR = Path(__file__).resolve().parent / "_cache_pbr"
_PBR_INDEX_CACHE: dict[str, dict[str, Path]] | None = None
_IMG_CACHE: dict[str, bpy.types.Image] = {}


def _load_pbr_index() -> dict[str, dict[str, Path]]:
    global _PBR_INDEX_CACHE
    if _PBR_INDEX_CACHE is not None:
        return _PBR_INDEX_CACHE
    out: dict[str, dict[str, Path]] = {}
    idx_path = PBR_CACHE_DIR / "index.json"
    if idx_path.exists():
        try:
            data = json.loads(idx_path.read_text(encoding="utf-8"))
            for item in data.get("materials", []):
                role = item.get("role")
                maps = item.get("maps") or {}
                if role and maps:
                    out[role] = {k: PBR_CACHE_DIR / rel for k, rel in maps.items()}
        except Exception:
            pass
    _PBR_INDEX_CACHE = out
    return out


def _get_pbr_image(role: str, map_name: str, non_color: bool = False) -> bpy.types.Image | None:
    idx = _load_pbr_index()
    path = idx.get(role, {}).get(map_name)
    if path is None or not path.exists():
        return None
    key = f"{role}:{map_name}:{'nc' if non_color else 'sr'}"
    cached = _IMG_CACHE.get(key)
    if cached is not None and cached.name in bpy.data.images:
        return cached
    img = bpy.data.images.load(str(path), check_existing=True)
    try:
        img.colorspace_settings.name = "Non-Color" if non_color else "sRGB"
    except Exception:
        pass
    img.pack()
    _IMG_CACHE[key] = img
    return img


def _srgb_to_linear(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_rgba(hex_str: str, alpha: float = 1.0) -> tuple[float, float, float, float]:
    h = hex_str.lstrip("#")
    r = _srgb_to_linear(int(h[0:2], 16) / 255.0)
    g = _srgb_to_linear(int(h[2:4], 16) / 255.0)
    b = _srgb_to_linear(int(h[4:6], 16) / 255.0)
    return (r, g, b, alpha)


def _new_mat(name: str) -> tuple[bpy.types.Material, bpy.types.NodeTree, bpy.types.Node, bpy.types.Node]:
    existing = bpy.data.materials.get(name)
    if existing is not None:
        return existing, existing.node_tree, existing.node_tree.nodes.get("Principled BSDF"), existing.node_tree.nodes.get("Material Output")
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (900, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (550, 0)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat, nt, bsdf, out


def _add_box_tex_node(
    nt: bpy.types.NodeTree,
    img: bpy.types.Image,
    vec_socket,
    blend: float = 0.25,
    loc: tuple[int, int] = (-620, -260),
) -> bpy.types.Node:
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.projection = "BOX"
    tex.projection_blend = blend
    tex.extension = "REPEAT"
    tex.location = loc
    nt.links.new(vec_socket, tex.inputs["Vector"])
    return tex


def _add_edge_wear_mix(
    nt: bpy.types.NodeTree,
    base_socket,
    edge_hex: str,
    bevel_radius: float = 0.030,
    strength: float = 0.78,
    loc_x: int = -180,
):
    """True ray-traced chamfer edge-wear detector using ShaderNodeBevel vs Geometry.Normal."""
    geom = nt.nodes.new("ShaderNodeNewGeometry")
    geom.location = (loc_x - 520, 260)

    bevel = nt.nodes.new("ShaderNodeBevel")
    bevel.samples = 4
    bevel.inputs["Radius"].default_value = bevel_radius
    bevel.location = (loc_x - 520, 120)

    dot = nt.nodes.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    dot.location = (loc_x - 320, 200)
    nt.links.new(geom.outputs["Normal"], dot.inputs[0])
    nt.links.new(bevel.outputs["Normal"], dot.inputs[1])

    inv = nt.nodes.new("ShaderNodeMath")
    inv.operation = "SUBTRACT"
    inv.use_clamp = True
    inv.inputs[0].default_value = 1.0
    inv.location = (loc_x - 160, 200)
    nt.links.new(dot.outputs["Value"], inv.inputs[1])

    mult = nt.nodes.new("ShaderNodeMath")
    mult.operation = "MULTIPLY"
    mult.use_clamp = True
    mult.inputs[1].default_value = 5.8
    mult.location = (loc_x - 10, 200)
    nt.links.new(inv.outputs["Value"], mult.inputs[0])

    ramp = nt.nodes.new("ShaderNodeMapRange")
    ramp.clamp = True
    ramp.inputs["From Min"].default_value = 0.06
    ramp.inputs["From Max"].default_value = 0.54
    ramp.inputs["To Min"].default_value = 0.0
    ramp.inputs["To Max"].default_value = strength
    ramp.location = (loc_x + 140, 200)
    nt.links.new(mult.outputs["Value"], ramp.inputs["Value"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    tc.location = (loc_x - 520, -40)
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 32.0
    noise.inputs["Detail"].default_value = 6.0
    noise.location = (loc_x - 320, -40)
    nt.links.new(tc.outputs["Object"], noise.inputs["Vector"])

    wear_mod = nt.nodes.new("ShaderNodeMath")
    wear_mod.operation = "MULTIPLY"
    wear_mod.use_clamp = True
    wear_mod.location = (loc_x + 300, 140)
    nt.links.new(ramp.outputs["Result"], wear_mod.inputs[0])

    nramp = nt.nodes.new("ShaderNodeMapRange")
    nramp.clamp = True
    nramp.inputs["From Min"].default_value = 0.22
    nramp.inputs["From Max"].default_value = 0.78
    nramp.inputs["To Min"].default_value = 0.56
    nramp.inputs["To Max"].default_value = 1.0
    nramp.location = (loc_x + 140, -40)
    nt.links.new(noise.outputs["Fac"], nramp.inputs["Value"])
    nt.links.new(nramp.outputs["Result"], wear_mod.inputs[1])

    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.location = (loc_x + 440, 160)
    mix.inputs["B"].default_value = hex_rgba(edge_hex)
    nt.links.new(wear_mod.outputs["Value"], mix.inputs["Factor"])
    nt.links.new(base_socket, mix.inputs["A"])

    return mix.outputs["Result"], wear_mod.outputs["Value"], bevel.outputs["Normal"]


def _make_armor_mat(
    name: str,
    dark_hex: str,
    light_hex: str,
    edge_hex: str,
    metallic: float = 0.72,
    rough_min: float = 0.30,
    rough_max: float = 0.50,
    noise_scale: float = 18.0,
    bump_strength: float = 0.09,
    bevel_radius: float = 0.028,
    wear_strength: float = 0.80,
    coat_weight: float = 0.0,
    hex_weave: bool = False,
    pbr_role: str | None = "concrete_slate",
    pbr_scale: float = 0.85,
    pbr_bump_weight: float = 0.65,
    pbr_col_influence: float = 0.22,
) -> bpy.types.Material:
    mat, nt, bsdf, _ = _new_mat(name)
    if bsdf is None or len(nt.nodes) > 4:
        return mat

    tc = nt.nodes.new("ShaderNodeTexCoord")
    tc.location = (-1200, 0)

    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (pbr_scale, pbr_scale, pbr_scale)
    mapping.location = (-1000, -180)
    nt.links.new(tc.outputs["Object"], mapping.inputs["Vector"])

    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = noise_scale
    noise.inputs["Detail"].default_value = 8.0
    noise.inputs["Roughness"].default_value = 0.62
    noise.location = (-820, 40)
    nt.links.new(tc.outputs["Object"], noise.inputs["Vector"])

    # AO darkening in crevices (crisper depth under raking sun!)
    ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
    ao.samples = 8
    ao.inputs["Distance"].default_value = 0.32
    ao.location = (-820, 280)

    col_mix = nt.nodes.new("ShaderNodeMix")
    col_mix.data_type = "RGBA"
    col_mix.location = (-580, 100)
    col_mix.inputs["A"].default_value = hex_rgba(dark_hex)
    col_mix.inputs["B"].default_value = hex_rgba(light_hex)
    nt.links.new(noise.outputs["Fac"], col_mix.inputs["Factor"])

    base_col_sock = col_mix.outputs["Result"]

    # Optional CC0 PBR BOX-projected roughness/height/albedo micro-variation!
    pbr_rough_img = _get_pbr_image(pbr_role, "roughness", non_color=True) if pbr_role else None
    pbr_disp_img = _get_pbr_image(pbr_role, "displacement", non_color=True) if pbr_role else None
    pbr_col_img = _get_pbr_image(pbr_role, "color", non_color=False) if pbr_role else None

    if pbr_col_img is not None and pbr_col_influence > 0.0:
        ptex_c = _add_box_tex_node(nt, pbr_col_img, mapping.outputs["Vector"], blend=0.25, loc=(-820, -220))
        bw = nt.nodes.new("ShaderNodeRGBToBW")
        bw.location = (-560, -220)
        nt.links.new(ptex_c.outputs["Color"], bw.inputs["Color"])
        cm_mod = nt.nodes.new("ShaderNodeMix")
        cm_mod.data_type = "RGBA"
        cm_mod.blend_type = "OVERLAY"
        cm_mod.inputs["Factor"].default_value = pbr_col_influence
        cm_mod.location = (-400, 100)
        nt.links.new(base_col_sock, cm_mod.inputs["A"])
        nt.links.new(bw.outputs["Val"], cm_mod.inputs["B"])
        base_col_sock = cm_mod.outputs["Result"]

    ao_mix = nt.nodes.new("ShaderNodeMix")
    ao_mix.data_type = "RGBA"
    ao_mix.blend_type = "MULTIPLY"
    ao_mix.inputs["Factor"].default_value = 0.62
    ao_mix.location = (-260, 140)
    nt.links.new(base_col_sock, ao_mix.inputs["A"])
    nt.links.new(ao.outputs["AO"], ao_mix.inputs["B"])

    worn_col, wear_fac, bevel_norm = _add_edge_wear_mix(
        nt,
        ao_mix.outputs["Result"],
        edge_hex=edge_hex,
        bevel_radius=bevel_radius,
        strength=wear_strength,
        loc_x=-80,
    )
    nt.links.new(worn_col, bsdf.inputs["Base Color"])

    # Roughness variation (combine CC0 roughness map if present, else procedural noise)
    rough_src = noise.outputs["Fac"]
    if pbr_rough_img is not None:
        ptex_r = _add_box_tex_node(nt, pbr_rough_img, mapping.outputs["Vector"], blend=0.25, loc=(-820, -470))
        rmix_src = nt.nodes.new("ShaderNodeMath")
        rmix_src.operation = "MULTIPLY_ADD"
        rmix_src.inputs[1].default_value = 0.70
        rmix_src.location = (-460, -340)
        nt.links.new(ptex_r.outputs["Color"], rmix_src.inputs[0])
        n_scale = nt.nodes.new("ShaderNodeMath")
        n_scale.operation = "MULTIPLY"
        n_scale.inputs[1].default_value = 0.30
        n_scale.location = (-600, -340)
        nt.links.new(noise.outputs["Fac"], n_scale.inputs[0])
        nt.links.new(n_scale.outputs["Value"], rmix_src.inputs[2])
        rough_src = rmix_src.outputs["Value"]

    rmap = nt.nodes.new("ShaderNodeMapRange")
    rmap.clamp = True
    rmap.inputs["From Min"].default_value = 0.22
    rmap.inputs["From Max"].default_value = 0.80
    rmap.inputs["To Min"].default_value = rough_min
    rmap.inputs["To Max"].default_value = rough_max
    rmap.location = (-160, -220)
    nt.links.new(rough_src, rmap.inputs["Value"])

    rwear = nt.nodes.new("ShaderNodeMapRange")
    rwear.clamp = True
    rwear.inputs["From Min"].default_value = 0.0
    rwear.inputs["From Max"].default_value = 1.0
    rwear.inputs["To Min"].default_value = 0.0
    rwear.inputs["To Max"].default_value = 0.18
    rwear.location = (60, -280)
    nt.links.new(wear_fac, rwear.inputs["Value"])

    rsub = nt.nodes.new("ShaderNodeMath")
    rsub.operation = "SUBTRACT"
    rsub.use_clamp = True
    rsub.location = (240, -200)
    nt.links.new(rmap.outputs["Result"], rsub.inputs[0])
    nt.links.new(rwear.outputs["Result"], rsub.inputs[1])
    nt.links.new(rsub.outputs["Value"], bsdf.inputs["Roughness"])

    bsdf.inputs["Metallic"].default_value = metallic
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat_weight
        bsdf.inputs["Coat Roughness"].default_value = 0.20

    # Height -> ShaderNodeBump (chained directly after ShaderNodeBevel.Normal, NEVER NormalMap!)
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = bump_strength
    bump.inputs["Distance"].default_value = 0.016
    bump.location = (240, -400)

    if hex_weave:
        brick = nt.nodes.new("ShaderNodeTexVoronoi")
        brick.feature = "DISTANCE_TO_EDGE"
        brick.inputs["Scale"].default_value = 40.0
        brick.inputs["Randomness"].default_value = 0.0
        brick.location = (-560, -580)
        nt.links.new(tc.outputs["Object"], brick.inputs["Vector"])
        wramp = nt.nodes.new("ShaderNodeMapRange")
        wramp.clamp = True
        wramp.inputs["From Min"].default_value = 0.0
        wramp.inputs["From Max"].default_value = 0.14
        wramp.inputs["To Min"].default_value = 0.0
        wramp.inputs["To Max"].default_value = 1.0
        wramp.location = (-300, -580)
        nt.links.new(brick.outputs["Distance"], wramp.inputs["Value"])
        if pbr_disp_img is not None:
            ptex_d = _add_box_tex_node(nt, pbr_disp_img, mapping.outputs["Vector"], blend=0.25, loc=(-820, -720))
            dmix = nt.nodes.new("ShaderNodeMix")
            dmix.data_type = "FLOAT"
            dmix.inputs["Factor"].default_value = pbr_bump_weight
            dmix.location = (-60, -580)
            nt.links.new(wramp.outputs["Result"], dmix.inputs["A"])
            nt.links.new(ptex_d.outputs["Color"], dmix.inputs["B"])
            nt.links.new(dmix.outputs["Result"], bump.inputs["Height"])
        else:
            nt.links.new(wramp.outputs["Result"], bump.inputs["Height"])
    elif pbr_disp_img is not None:
        ptex_d = _add_box_tex_node(nt, pbr_disp_img, mapping.outputs["Vector"], blend=0.25, loc=(-820, -720))
        dmix = nt.nodes.new("ShaderNodeMix")
        dmix.data_type = "FLOAT"
        dmix.inputs["Factor"].default_value = pbr_bump_weight
        dmix.location = (-60, -500)
        nt.links.new(noise.outputs["Fac"], dmix.inputs["A"])
        nt.links.new(ptex_d.outputs["Color"], dmix.inputs["B"])
        nt.links.new(dmix.outputs["Result"], bump.inputs["Height"])
    else:
        nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])

    nt.links.new(bevel_norm, bump.inputs["Normal"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def _make_emissive_mat(name: str, color_hex: str, strength: float = 5.8) -> bpy.types.Material:
    existing = bpy.data.materials.get(name)
    if existing is not None:
        return existing
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (300, 0)
    em = nt.nodes.new("ShaderNodeEmission")
    em.location = (0, 0)
    em.inputs["Color"].default_value = hex_rgba(color_hex)
    em.inputs["Strength"].default_value = strength
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    mat["is_emissive"] = True
    return mat


def _make_hazard_cyber_mat() -> bpy.types.Material:
    mat, nt, bsdf, _ = _new_mat("Cyber_Hazard")
    if bsdf is None or len(nt.nodes) > 4:
        return mat
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.inputs["Rotation"].default_value = (0.0, 0.0, math.radians(45.0))
    nt.links.new(tc.outputs["Object"], mapping.inputs["Vector"])
    wave = nt.nodes.new("ShaderNodeTexWave")
    wave.wave_type = "BANDS"
    wave.bands_direction = "X"
    wave.inputs["Scale"].default_value = 9.0
    wave.inputs["Distortion"].default_value = 0.0
    nt.links.new(mapping.outputs["Vector"], wave.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = hex_rgba("#18202C")
    ramp.color_ramp.elements[1].position = 0.52
    ramp.color_ramp.elements[1].color = hex_rgba("#E09F1F")
    nt.links.new(wave.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Metallic"].default_value = 0.25
    bsdf.inputs["Roughness"].default_value = 0.42
    return mat


def _make_holdout_mat() -> bpy.types.Material:
    existing = bpy.data.materials.get("Cyber_Holdout")
    if existing is not None:
        return existing
    mat = bpy.data.materials.new("Cyber_Holdout")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    ho = nt.nodes.new("ShaderNodeHoldout")
    nt.links.new(ho.outputs["Holdout"], out.inputs["Surface"])
    return mat


def _make_dark_glass_mat() -> bpy.types.Material:
    mat, nt, bsdf, _ = _new_mat("Cyber_DarkGlass")
    if bsdf is None or len(nt.nodes) > 4:
        return mat
    bsdf.inputs["Base Color"].default_value = hex_rgba("#09111C")
    bsdf.inputs["Metallic"].default_value = 0.16
    bsdf.inputs["Roughness"].default_value = 0.06
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.95
        bsdf.inputs["Coat Roughness"].default_value = 0.04
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.88
    return mat


def _build_seamless_rock_biome_mat(
    name: str,
    dark_hex: str,
    mid_hex: str,
    moss_hex: str | None = None,
    moss_seed: float = 0.0,
    moss_strength: float = 0.0,
    rock_scale: float = 1.0,
    bump_strength: float = 0.48,
    pbr_role: str = "basalt_rock",
    rough_min: float = 0.62,
    rough_max: float = 0.90,
) -> bpy.types.Material:
    """
    Razor-sharp seamless tileable biome ground powered by real CC0 ambientCG Rock030!
    Uses unit-periodic coordinates on the 1x1 BU ground plane so ALL 4 variants (a..d)
    share IDENTICAL tile edges (ZERO blur crossfade needed!), while interior-masked
    organic moss/strata variation adds natural richness with zero grid tiling repetition.
    """
    mat, nt, bsdf, _ = _new_mat(name)
    if bsdf is None or len(nt.nodes) > 4:
        return mat

    tc = nt.nodes.new("ShaderNodeTexCoord")
    tc.location = (-1300, 0)

    # Shift Object coords (-0.5..+0.5) to exact (0..1) unit tile space!
    tile_map = nt.nodes.new("ShaderNodeMapping")
    tile_map.inputs["Location"].default_value = (0.5, 0.5, 0.0)
    tile_map.inputs["Scale"].default_value = (rock_scale, rock_scale, 1.0)
    tile_map.location = (-1080, 0)
    nt.links.new(tc.outputs["Object"], tile_map.inputs["Vector"])

    pbr_col = _get_pbr_image(pbr_role, "color", non_color=False)
    pbr_rgh = _get_pbr_image(pbr_role, "roughness", non_color=True)
    pbr_dsp = _get_pbr_image(pbr_role, "displacement", non_color=True)
    pbr_ao = _get_pbr_image(pbr_role, "ambientocclusion", non_color=True)

    # Fallback procedural multi-octave rock noise if PBR cache missing
    if pbr_col is not None and pbr_dsp is not None:
        tex_c = nt.nodes.new("ShaderNodeTexImage")
        tex_c.image = pbr_col
        tex_c.extension = "REPEAT"
        tex_c.location = (-840, 260)
        nt.links.new(tile_map.outputs["Vector"], tex_c.inputs["Vector"])

        bw = nt.nodes.new("ShaderNodeRGBToBW")
        bw.location = (-580, 260)
        nt.links.new(tex_c.outputs["Color"], bw.inputs["Color"])
        rock_fac = bw.outputs["Val"]

        tex_d = nt.nodes.new("ShaderNodeTexImage")
        tex_d.image = pbr_dsp
        tex_d.extension = "REPEAT"
        tex_d.location = (-840, -280)
        nt.links.new(tile_map.outputs["Vector"], tex_d.inputs["Vector"])
        disp_sock = tex_d.outputs["Color"]

        if pbr_ao is not None:
            tex_ao = nt.nodes.new("ShaderNodeTexImage")
            tex_ao.image = pbr_ao
            tex_ao.extension = "REPEAT"
            tex_ao.location = (-840, 0)
            nt.links.new(tile_map.outputs["Vector"], tex_ao.inputs["Vector"])
            ao_sock = tex_ao.outputs["Color"]
        else:
            ao_sock = None

        if pbr_rgh is not None:
            tex_r = nt.nodes.new("ShaderNodeTexImage")
            tex_r.image = pbr_rgh
            tex_r.extension = "REPEAT"
            tex_r.location = (-840, -560)
            nt.links.new(tile_map.outputs["Vector"], tex_r.inputs["Vector"])
            rgh_sock = tex_r.outputs["Color"]
        else:
            rgh_sock = rock_fac
    else:
        n1 = nt.nodes.new("ShaderNodeTexNoise")
        n1.inputs["Scale"].default_value = 9.0
        n1.inputs["Detail"].default_value = 10.0
        n1.inputs["Roughness"].default_value = 0.65
        n1.location = (-840, 120)
        nt.links.new(tile_map.outputs["Vector"], n1.inputs["Vector"])
        rock_fac = n1.outputs["Fac"]
        disp_sock = n1.outputs["Fac"]
        ao_sock = None
        rgh_sock = n1.outputs["Fac"]

    # Contrast-stretch Rock030 luminance into deep alien slate-basalt L* 28-38%!
    ramp = nt.nodes.new("ShaderNodeMapRange")
    ramp.clamp = True
    ramp.inputs["From Min"].default_value = 0.08
    ramp.inputs["From Max"].default_value = 0.48
    ramp.inputs["To Min"].default_value = 0.0
    ramp.inputs["To Max"].default_value = 1.0
    ramp.location = (-400, 260)
    nt.links.new(rock_fac, ramp.inputs["Value"])

    col_mix = nt.nodes.new("ShaderNodeMix")
    col_mix.data_type = "RGBA"
    col_mix.location = (-200, 260)
    col_mix.inputs["A"].default_value = hex_rgba(dark_hex)
    col_mix.inputs["B"].default_value = hex_rgba(mid_hex)
    nt.links.new(ramp.outputs["Result"], col_mix.inputs["Factor"])

    cur_col = col_mix.outputs["Result"]

    # Multiply in real Rock030 crevice AO so fractured rocks pop with razor crispness!
    if ao_sock is not None:
        ao_mix = nt.nodes.new("ShaderNodeMix")
        ao_mix.data_type = "RGBA"
        ao_mix.blend_type = "MULTIPLY"
        ao_mix.inputs["Factor"].default_value = 0.65
        ao_mix.location = (-10, 240)
        nt.links.new(cur_col, ao_mix.inputs["A"])
        nt.links.new(ao_sock, ao_mix.inputs["B"])
        cur_col = ao_mix.outputs["Result"]

    # Interior-masked organic moss / dry ridge patch so a..d stay 100% seamless on ALL edges!
    if moss_hex is not None and moss_strength > 0.0:
        # Radial falloff: 1.0 inside center, 0.0 near borders (|x|,|y| >= 0.44)
        sep = nt.nodes.new("ShaderNodeSeparateXYZ")
        sep.location = (-840, 560)
        nt.links.new(tc.outputs["Object"], sep.inputs["Vector"])

        ax = nt.nodes.new("ShaderNodeMath")
        ax.operation = "ABSOLUTE"
        ax.location = (-660, 620)
        nt.links.new(sep.outputs["X"], ax.inputs[0])
        ay = nt.nodes.new("ShaderNodeMath")
        ay.operation = "ABSOLUTE"
        ay.location = (-660, 500)
        nt.links.new(sep.outputs["Y"], ay.inputs[0])

        mx = nt.nodes.new("ShaderNodeMath")
        mx.operation = "MAXIMUM"
        mx.location = (-500, 560)
        nt.links.new(ax.outputs["Value"], mx.inputs[0])
        nt.links.new(ay.outputs["Value"], mx.inputs[1])

        border_mask = nt.nodes.new("ShaderNodeMapRange")
        border_mask.clamp = True
        border_mask.inputs["From Min"].default_value = 0.24
        border_mask.inputs["From Max"].default_value = 0.45
        border_mask.inputs["To Min"].default_value = 1.0
        border_mask.inputs["To Max"].default_value = 0.0
        border_mask.location = (-320, 560)
        nt.links.new(mx.outputs["Value"], border_mask.inputs["Value"])

        mn_map = nt.nodes.new("ShaderNodeMapping")
        mn_map.inputs["Location"].default_value = (moss_seed * 4.3, moss_seed * 2.9, 0.0)
        mn_map.location = (-840, 780)
        nt.links.new(tc.outputs["Object"], mn_map.inputs["Vector"])

        mnoise = nt.nodes.new("ShaderNodeTexNoise")
        mnoise.inputs["Scale"].default_value = 5.5
        mnoise.inputs["Detail"].default_value = 7.0
        mnoise.inputs["Roughness"].default_value = 0.65
        mnoise.location = (-620, 780)
        nt.links.new(mn_map.outputs["Vector"], mnoise.inputs["Vector"])

        mramp = nt.nodes.new("ShaderNodeMapRange")
        mramp.clamp = True
        mramp.inputs["From Min"].default_value = 0.46
        mramp.inputs["From Max"].default_value = 0.66
        mramp.inputs["To Min"].default_value = 0.0
        mramp.inputs["To Max"].default_value = moss_strength
        mramp.location = (-400, 780)
        nt.links.new(mnoise.outputs["Fac"], mramp.inputs["Value"])

        mmult = nt.nodes.new("ShaderNodeMath")
        mmult.operation = "MULTIPLY"
        mmult.use_clamp = True
        mmult.location = (-120, 620)
        nt.links.new(mramp.outputs["Result"], mmult.inputs[0])
        nt.links.new(border_mask.outputs["Result"], mmult.inputs[1])

        moss_mix = nt.nodes.new("ShaderNodeMix")
        moss_mix.data_type = "RGBA"
        moss_mix.location = (180, 260)
        moss_mix.inputs["B"].default_value = hex_rgba(moss_hex)
        nt.links.new(mmult.outputs["Value"], moss_mix.inputs["Factor"])
        nt.links.new(cur_col, moss_mix.inputs["A"])
        cur_col = moss_mix.outputs["Result"]

    nt.links.new(cur_col, bsdf.inputs["Base Color"])

    rmap = nt.nodes.new("ShaderNodeMapRange")
    rmap.clamp = True
    rmap.inputs["From Min"].default_value = 0.0
    rmap.inputs["From Max"].default_value = 1.0
    rmap.inputs["To Min"].default_value = rough_min
    rmap.inputs["To Max"].default_value = rough_max
    rmap.location = (120, -180)
    nt.links.new(rgh_sock, rmap.inputs["Value"])
    nt.links.new(rmap.outputs["Result"], bsdf.inputs["Roughness"])
    bsdf.inputs["Metallic"].default_value = 0.06

    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = bump_strength
    bump.inputs["Distance"].default_value = 0.045
    bump.location = (260, -360)
    nt.links.new(disp_sock, bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def _make_cyber_water_mat(name: str, deep_hex: str, crest_hex: str, roughness: float = 0.14) -> bpy.types.Material:
    mat, nt, bsdf, _ = _new_mat(name)
    if bsdf is None or len(nt.nodes) > 4:
        return mat
    tc = nt.nodes.new("ShaderNodeTexCoord")
    n1 = nt.nodes.new("ShaderNodeTexNoise")
    n1.inputs["Scale"].default_value = 7.5
    n1.inputs["Detail"].default_value = 5.0
    n1.inputs["Roughness"].default_value = 0.55
    nt.links.new(tc.outputs["Object"], n1.inputs["Vector"])

    wave = nt.nodes.new("ShaderNodeTexWave")
    wave.wave_type = "BANDS"
    wave.bands_direction = "DIAGONAL"
    wave.inputs["Scale"].default_value = 6.5
    wave.inputs["Distortion"].default_value = 5.5
    wave.inputs["Detail"].default_value = 4.0
    nt.links.new(tc.outputs["Object"], wave.inputs["Vector"])

    mix_fac = nt.nodes.new("ShaderNodeMath")
    mix_fac.operation = "MULTIPLY_ADD"
    mix_fac.inputs[1].default_value = 0.55
    nt.links.new(wave.outputs["Fac"], mix_fac.inputs[0])
    n_sc = nt.nodes.new("ShaderNodeMath")
    n_sc.operation = "MULTIPLY"
    n_sc.inputs[1].default_value = 0.45
    nt.links.new(n1.outputs["Fac"], n_sc.inputs[0])
    nt.links.new(n_sc.outputs["Value"], mix_fac.inputs[2])

    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs["A"].default_value = hex_rgba(deep_hex)
    mix.inputs["B"].default_value = hex_rgba(crest_hex)
    nt.links.new(mix_fac.outputs["Value"], mix.inputs["Factor"])
    nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = 0.20
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.80
        bsdf.inputs["Coat Roughness"].default_value = 0.08

    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.20
    bump.inputs["Distance"].default_value = 0.025
    nt.links.new(mix_fac.outputs["Value"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def _make_mineral_mat(name: str, dark_hex: str, bright_hex: str, metallic: float = 0.35, roughness: float = 0.30, bump_strength: float = 0.28) -> bpy.types.Material:
    mat, nt, bsdf, _ = _new_mat(name)
    if bsdf is None or len(nt.nodes) > 4:
        return mat
    tc = nt.nodes.new("ShaderNodeTexCoord")
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 18.0
    noise.inputs["Detail"].default_value = 8.0
    noise.inputs["Roughness"].default_value = 0.65
    nt.links.new(tc.outputs["Object"], noise.inputs["Vector"])

    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs["A"].default_value = hex_rgba(dark_hex)
    mix.inputs["B"].default_value = hex_rgba(bright_hex)
    nt.links.new(noise.outputs["Fac"], mix.inputs["Factor"])
    nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness

    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = bump_strength
    bump.inputs["Distance"].default_value = 0.025
    nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def _make_vein_substrate_mat(
    name: str,
    rock_dark_hex: str,
    rock_mid_hex: str,
    vein_dark_hex: str,
    vein_bright_hex: str,
    vein_metallic: float = 0.78,
    vein_roughness: float = 0.26,
    vein_scale: float = 5.6,
    vein_threshold: float = 0.56,
    rim_hex: str | None = None,
    seed: float = 0.0,
) -> bpy.types.Material:
    """
    Full-bleed opaque mineral vein embedded straight into CC0 Rock030 basalt substrate!
    Zero floating pebble clusters — renders razor-sharp angular fractures & gleaming ore veins
    ready for terrain_splat.gdshader SDF connected ore fields.
    """
    mat, nt, bsdf, _ = _new_mat(name)
    if bsdf is None or len(nt.nodes) > 4:
        return mat

    tc = nt.nodes.new("ShaderNodeTexCoord")
    tc.location = (-1350, 0)

    tile_map = nt.nodes.new("ShaderNodeMapping")
    tile_map.inputs["Location"].default_value = (0.5, 0.5, 0.0)
    tile_map.location = (-1140, 0)
    nt.links.new(tc.outputs["Object"], tile_map.inputs["Vector"])

    # Base rock via Rock030 (matches ground palette seamlessly!)
    pbr_col = _get_pbr_image("basalt_rock", "color", non_color=False)
    pbr_dsp = _get_pbr_image("basalt_rock", "displacement", non_color=True)
    if pbr_col is not None and pbr_dsp is not None:
        tc_img = nt.nodes.new("ShaderNodeTexImage")
        tc_img.image = pbr_col
        tc_img.extension = "REPEAT"
        tc_img.location = (-900, 120)
        nt.links.new(tile_map.outputs["Vector"], tc_img.inputs["Vector"])
        bw = nt.nodes.new("ShaderNodeRGBToBW")
        bw.location = (-660, 120)
        nt.links.new(tc_img.outputs["Color"], bw.inputs["Color"])
        rock_fac = bw.outputs["Val"]

        td_img = nt.nodes.new("ShaderNodeTexImage")
        td_img.image = pbr_dsp
        td_img.extension = "REPEAT"
        td_img.location = (-900, -180)
        nt.links.new(tile_map.outputs["Vector"], td_img.inputs["Vector"])
        rock_disp = td_img.outputs["Color"]
    else:
        rn = nt.nodes.new("ShaderNodeTexNoise")
        rn.inputs["Scale"].default_value = 9.0
        rn.inputs["Detail"].default_value = 8.0
        rn.location = (-900, 0)
        nt.links.new(tile_map.outputs["Vector"], rn.inputs["Vector"])
        rock_fac = rn.outputs["Fac"]
        rock_disp = rn.outputs["Fac"]

    rmap_c = nt.nodes.new("ShaderNodeMapRange")
    rmap_c.clamp = True
    rmap_c.inputs["From Min"].default_value = 0.08
    rmap_c.inputs["From Max"].default_value = 0.46
    rmap_c.location = (-460, 120)
    nt.links.new(rock_fac, rmap_c.inputs["Value"])

    rock_mix = nt.nodes.new("ShaderNodeMix")
    rock_mix.data_type = "RGBA"
    rock_mix.inputs["A"].default_value = hex_rgba(rock_dark_hex)
    rock_mix.inputs["B"].default_value = hex_rgba(rock_mid_hex)
    rock_mix.location = (-240, 140)
    nt.links.new(rmap_c.outputs["Result"], rock_mix.inputs["Factor"])

    # Angular crystalline/metallic vein mask (Voronoi F1 facets + high-detail distortion)
    vmap = nt.nodes.new("ShaderNodeMapping")
    vmap.inputs["Location"].default_value = (seed * 3.1, seed * 1.9, 0.0)
    vmap.location = (-1140, 420)
    nt.links.new(tc.outputs["Object"], vmap.inputs["Vector"])

    vor = nt.nodes.new("ShaderNodeTexVoronoi")
    vor.feature = "DISTANCE_TO_EDGE"
    vor.inputs["Scale"].default_value = vein_scale
    vor.inputs["Randomness"].default_value = 0.65
    vor.location = (-900, 420)
    nt.links.new(vmap.outputs["Vector"], vor.inputs["Vector"])

    vnoise = nt.nodes.new("ShaderNodeTexNoise")
    vnoise.inputs["Scale"].default_value = vein_scale * 2.1
    vnoise.inputs["Detail"].default_value = 7.0
    vnoise.inputs["Roughness"].default_value = 0.60
    vnoise.location = (-900, 620)
    nt.links.new(vmap.outputs["Vector"], vnoise.inputs["Vector"])

    # Combine crisp fracture ribbons + mineral blobs
    edge_inv = nt.nodes.new("ShaderNodeMapRange")
    edge_inv.clamp = True
    edge_inv.inputs["From Min"].default_value = 0.0
    edge_inv.inputs["From Max"].default_value = 0.16
    edge_inv.inputs["To Min"].default_value = 1.0
    edge_inv.inputs["To Max"].default_value = 0.0
    edge_inv.location = (-660, 420)
    nt.links.new(vor.outputs["Distance"], edge_inv.inputs["Value"])

    comb = nt.nodes.new("ShaderNodeMath")
    comb.operation = "MULTIPLY_ADD"
    comb.inputs[1].default_value = 0.52
    comb.location = (-460, 480)
    nt.links.new(edge_inv.outputs["Result"], comb.inputs[0])
    nt.links.new(vnoise.outputs["Fac"], comb.inputs[2])

    vein_mask = nt.nodes.new("ShaderNodeMapRange")
    vein_mask.clamp = True
    vein_mask.inputs["From Min"].default_value = vein_threshold
    vein_mask.inputs["From Max"].default_value = vein_threshold + 0.14
    vein_mask.location = (-260, 480)
    nt.links.new(comb.outputs["Value"], vein_mask.inputs["Value"])

    vein_col = nt.nodes.new("ShaderNodeMix")
    vein_col.data_type = "RGBA"
    vein_col.inputs["A"].default_value = hex_rgba(vein_dark_hex)
    vein_col.inputs["B"].default_value = hex_rgba(vein_bright_hex)
    vein_col.location = (-240, 320)
    nt.links.new(vnoise.outputs["Fac"], vein_col.inputs["Factor"])

    cur_base = rock_mix.outputs["Result"]
    if rim_hex is not None:
        rim_mask = nt.nodes.new("ShaderNodeMapRange")
        rim_mask.clamp = True
        rim_mask.inputs["From Min"].default_value = vein_threshold - 0.12
        rim_mask.inputs["From Max"].default_value = vein_threshold + 0.04
        rim_mask.location = (-260, 660)
        nt.links.new(comb.outputs["Value"], rim_mask.inputs["Value"])
        rim_mix = nt.nodes.new("ShaderNodeMix")
        rim_mix.data_type = "RGBA"
        rim_mix.inputs["B"].default_value = hex_rgba(rim_hex)
        rim_mix.location = (-20, 200)
        nt.links.new(rim_mask.outputs["Result"], rim_mix.inputs["Factor"])
        nt.links.new(cur_base, rim_mix.inputs["A"])
        cur_base = rim_mix.outputs["Result"]

    final_col = nt.nodes.new("ShaderNodeMix")
    final_col.data_type = "RGBA"
    final_col.location = (180, 260)
    nt.links.new(vein_mask.outputs["Result"], final_col.inputs["Factor"])
    nt.links.new(cur_base, final_col.inputs["A"])
    nt.links.new(vein_col.outputs["Result"], final_col.inputs["B"])
    nt.links.new(final_col.outputs["Result"], bsdf.inputs["Base Color"])

    # Metallic & roughness split: shiny metallic veins protruding out of matte basalt!
    met_mix = nt.nodes.new("ShaderNodeMapRange")
    met_mix.clamp = True
    met_mix.inputs["To Min"].default_value = 0.08
    met_mix.inputs["To Max"].default_value = vein_metallic
    met_mix.location = (180, 20)
    nt.links.new(vein_mask.outputs["Result"], met_mix.inputs["Value"])
    nt.links.new(met_mix.outputs["Result"], bsdf.inputs["Metallic"])

    rgh_mix = nt.nodes.new("ShaderNodeMapRange")
    rgh_mix.clamp = True
    rgh_mix.inputs["To Min"].default_value = 0.84
    rgh_mix.inputs["To Max"].default_value = vein_roughness
    rgh_mix.location = (180, -180)
    nt.links.new(vein_mask.outputs["Result"], rgh_mix.inputs["Value"])
    nt.links.new(rgh_mix.outputs["Result"], bsdf.inputs["Roughness"])

    # Raised vein relief over Rock030 displacement
    height_mix = nt.nodes.new("ShaderNodeMath")
    height_mix.operation = "MULTIPLY_ADD"
    height_mix.inputs[1].default_value = 0.68
    height_mix.location = (120, -380)
    nt.links.new(vein_mask.outputs["Result"], height_mix.inputs[0])
    nt.links.new(rock_disp, height_mix.inputs[2])

    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.62
    bump.inputs["Distance"].default_value = 0.06
    bump.location = (320, -380)
    nt.links.new(height_mix.outputs["Value"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def get_cyber_palette() -> dict[str, bpy.types.Material]:
    """Builds and caches all Tactical Neo-Cyber PBR materials ONCE per warm Blender session."""
    pal: dict[str, bpy.types.Material] = {}

    # --- 80% Matte Armor / Structural Core (CC0 BOX PBR + Machined Edge-Wear!) ---
    pal["carbon_hex"] = _make_armor_mat(
        "Cyber_CarbonHex", "#18202C", "#222D3E", "#758BA6",
        metallic=0.40, rough_min=0.36, rough_max=0.56,
        bump_strength=0.14, bevel_radius=0.026, wear_strength=0.76, hex_weave=True,
        pbr_role="metal_plates", pbr_scale=1.1, pbr_bump_weight=0.32, pbr_col_influence=0.14,
    )
    pal["gunmetal_dark"] = _make_armor_mat(
        "Cyber_GunmetalDark", "#283344", "#37465C", "#91A9C7",
        metallic=0.78, rough_min=0.26, rough_max=0.44,
        bump_strength=0.09, bevel_radius=0.030, wear_strength=0.88,
        pbr_role="concrete_slate", pbr_scale=1.35, pbr_bump_weight=0.55, pbr_col_influence=0.20,
    )
    pal["titanium_ceramic"] = _make_armor_mat(
        "Cyber_TitaniumCeramic", "#9BAAB9", "#BCC9D6", "#E8EFF6",
        metallic=0.28, rough_min=0.24, rough_max=0.38,
        bump_strength=0.06, bevel_radius=0.026, wear_strength=0.74, coat_weight=0.30,
        pbr_role="concrete_slate", pbr_scale=1.2, pbr_bump_weight=0.45, pbr_col_influence=0.14,
    )
    pal["armor_slate"] = _make_armor_mat(
        "Cyber_ArmorSlate", "#3C4B60", "#51637C", "#A6BBD6",
        metallic=0.64, rough_min=0.30, rough_max=0.48,
        bump_strength=0.09, bevel_radius=0.028, wear_strength=0.84,
        pbr_role="concrete_slate", pbr_scale=1.45, pbr_bump_weight=0.58, pbr_col_influence=0.22,
    )
    pal["machined_chrome"] = _make_armor_mat(
        "Cyber_MachinedChrome", "#9AAAB8", "#C8D5E3", "#F4F8FC",
        metallic=0.96, rough_min=0.12, rough_max=0.24,
        bump_strength=0.03, bevel_radius=0.020, wear_strength=0.62,
        pbr_role=None,
    )
    pal["copper_busbar"] = _make_armor_mat(
        "Cyber_CopperBusbar", "#B56A3A", "#DF8E56", "#F7C08B",
        metallic=0.92, rough_min=0.18, rough_max=0.32,
        bump_strength=0.04, bevel_radius=0.018, wear_strength=0.52,
        pbr_role=None,
    )
    pal["dark_glass"] = _make_dark_glass_mat()
    pal["hazard_cyber"] = _make_hazard_cyber_mat()
    pal["obsidian_chitin"] = _make_armor_mat(
        "Cyber_ObsidianChitin", "#17111A", "#261B29", "#5D3A4E",
        metallic=0.32, rough_min=0.28, rough_max=0.45,
        bump_strength=0.12, bevel_radius=0.024, wear_strength=0.70, coat_weight=0.45,
        pbr_role="basalt_rock", pbr_scale=1.2, pbr_bump_weight=0.40, pbr_col_influence=0.15,
    )

    # --- 15% Group Anodized Trim Plates ---
    anodized_specs = {
        "anodized_C": ("#1D4E66", "#2B6E8C", "#6CC8EC"),
        "anodized_K": ("#8F5C14", "#C2801E", "#F5C25C"),
        "anodized_V": ("#245669", "#36768F", "#80D8F0"),
        "anodized_M": ("#8A431B", "#BE5D27", "#F7A56B"),
        "anodized_D": ("#877213", "#BAA01D", "#F7DE60"),
        "anodized_T": ("#314E6B", "#4A739C", "#92C8F7"),
        "anodized_W": ("#7A2436", "#AC344D", "#F57D96"),
        "anodized_R": ("#165466", "#207891", "#6AD6F0"),
    }
    for key, (d_hex, l_hex, e_hex) in anodized_specs.items():
        pal[key] = _make_armor_mat(
            f"Cyber_{key}", d_hex, l_hex, e_hex,
            metallic=0.70, rough_min=0.26, rough_max=0.40,
            bump_strength=0.06, bevel_radius=0.024, wear_strength=0.80,
            pbr_role="concrete_slate", pbr_scale=1.5, pbr_bump_weight=0.35, pbr_col_influence=0.12,
        )

    # --- 5% Strict Semantic HDR Emissives ---
    em_specs = {
        "emissive_C": ("#22D3EE", 5.8),
        "emissive_K": ("#F59E0B", 5.5),
        "emissive_V": ("#67E8F9", 4.8),
        "emissive_M": ("#FB923C", 6.5),
        "emissive_D": ("#FACC15", 5.8),
        "emissive_D8": ("#A855F7", 6.4),
        "emissive_T": ("#38BDF8", 2.2),
        "emissive_W": ("#F43F5E", 6.2),
        "emissive_R": ("#06B6D4", 5.6),
    }
    for key, (col_hex, strength) in em_specs.items():
        pal[key] = _make_emissive_mat(f"Cyber_{key}", col_hex, strength=strength)

    # --- Real CC0 Biome Terrain: plains_forest (L* 26-30% Rich Slate-Moss!) & rocky_hills (Fractured Slate) ---
    moss_cfg = {"a": (1.1, 0.42), "b": (2.7, 0.62), "c": (4.3, 0.24), "d": (6.1, 0.72)}
    for v, (sd, ms) in moss_cfg.items():
        pal[f"basalt_{v}"] = _build_seamless_rock_biome_mat(
            f"Cyber_Basalt_{v.upper()}",
            dark_hex="#28353B", mid_hex="#40545C",
            moss_hex="#2E5B44", moss_seed=sd, moss_strength=ms,
            rock_scale=1.0, bump_strength=0.44, pbr_role="basalt_rock",
            rough_min=0.70, rough_max=0.92,
        )

    ridge_cfg = {"a": (0.8, 0.22), "b": (3.2, 0.34), "c": (5.4, 0.16), "d": (7.9, 0.30)}
    for v, (sd, rs) in ridge_cfg.items():
        pal[f"rocky_{v}"] = _build_seamless_rock_biome_mat(
            f"Cyber_Rocky_{v.upper()}",
            dark_hex="#252C36", mid_hex="#434E5C",
            moss_hex="#36404D", moss_seed=sd, moss_strength=rs,
            rock_scale=1.0, bump_strength=0.58, pbr_role="basalt_rock",
            rough_min=0.60, rough_max=0.88,
        )

    pal["basalt_bank"] = _make_armor_mat(
        "Cyber_BasaltBank", "#1A232B", "#2C3843", "#586B7D",
        metallic=0.06, rough_min=0.70, rough_max=0.90,
        bump_strength=0.32, bevel_radius=0.030, wear_strength=0.45,
        pbr_role="basalt_rock", pbr_scale=1.1, pbr_bump_weight=0.78, pbr_col_influence=0.25,
    )

    # Deeper, richer glossy cyber water (less harsh stripes!)
    pal["water_deep"] = _make_cyber_water_mat("Cyber_WaterDeep", "#09212E", "#123C50", roughness=0.14)
    pal["water_shallow"] = _make_cyber_water_mat("Cyber_WaterShallow", "#113A4D", "#1E5B70", roughness=0.16)
    pal["water_foam"] = _make_cyber_water_mat("Cyber_WaterFoam", "#3F879D", "#78C2D6", roughness=0.26)

    # --- Clean Matte Rock Substrates for Sculpted 3D Ore Outcrops (QA-SD-02, NO spiderwebs/honeycombs!) ---
    pal["vein_stone"] = _build_seamless_rock_biome_mat(
        "Cyber_SubStone", dark_hex="#283038", mid_hex="#3A444E",
        rock_scale=1.0, bump_strength=0.38, pbr_role="basalt_rock", rough_min=0.74, rough_max=0.92,
    )
    pal["vein_iron_ore"] = _build_seamless_rock_biome_mat(
        "Cyber_SubIron", dark_hex="#242C34", mid_hex="#35404B",
        rock_scale=1.0, bump_strength=0.38, pbr_role="basalt_rock", rough_min=0.72, rough_max=0.92,
    )
    pal["vein_copper_ore"] = _build_seamless_rock_biome_mat(
        "Cyber_SubCopper", dark_hex="#222E30", mid_hex="#324244",
        rock_scale=1.0, bump_strength=0.38, pbr_role="basalt_rock", rough_min=0.72, rough_max=0.92,
    )
    pal["vein_coal"] = _build_seamless_rock_biome_mat(
        "Cyber_SubCoal", dark_hex="#2D3640", mid_hex="#414B57",
        rock_scale=1.0, bump_strength=0.36, pbr_role="basalt_rock", rough_min=0.74, rough_max=0.94,
    )

    # Sculpted 3D Ore Boulder / Nugget Materials (consistent with icon_res_*!)
    pal["nug_stone_a"] = _make_mineral_mat("Cyber_NugStoneA", "#68717A", "#8A949E", metallic=0.10, roughness=0.66, bump_strength=0.32)
    pal["nug_stone_b"] = _make_mineral_mat("Cyber_NugStoneB", "#7E8891", "#9FA9B3", metallic=0.12, roughness=0.58, bump_strength=0.28)
    pal["nug_iron_steel"] = _make_mineral_mat("Cyber_NugIronSteel", "#57687A", "#7F93A8", metallic=0.74, roughness=0.32, bump_strength=0.26)
    pal["nug_iron_rust"] = _make_mineral_mat("Cyber_NugIronRust", "#7E4B32", "#C47750", metallic=0.52, roughness=0.42, bump_strength=0.30)
    pal["nug_copper_a"] = _make_mineral_mat("Cyber_NugCopperA", "#9E562E", "#D98A52", metallic=0.86, roughness=0.24, bump_strength=0.24)
    pal["nug_copper_ox"] = _make_mineral_mat("Cyber_NugCopperOx", "#2C5956", "#46807A", metallic=0.28, roughness=0.54, bump_strength=0.28)
    pal["nug_coal_a"] = _make_mineral_mat("Cyber_NugCoalA", "#14181E", "#2C343E", metallic=0.42, roughness=0.22, bump_strength=0.30)
    pal["nug_coal_b"] = _make_mineral_mat("Cyber_NugCoalB", "#222830", "#424B57", metallic=0.48, roughness=0.26, bump_strength=0.26)

    # --- Isolated 3/4 UI/Belt Icon Minerals ---
    pal["ore_stone_host"] = _make_mineral_mat("Cyber_OreStoneHost", "#697585", "#99A6B5", metallic=0.12, roughness=0.62)
    pal["ore_stone_crystal"] = _make_mineral_mat("Cyber_OreStoneCrystal", "#95A8BA", "#D4E0EC", metallic=0.28, roughness=0.28)
    pal["ore_iron_host"] = _make_mineral_mat("Cyber_OreIronHost", "#38414C", "#525D6B", metallic=0.44, roughness=0.56)
    pal["ore_iron_vein"] = _make_mineral_mat("Cyber_OreIronVein", "#A35C3A", "#EB9162", metallic=0.84, roughness=0.24)
    pal["ore_copper_host"] = _make_mineral_mat("Cyber_OreCopperHost", "#2E5B59", "#468C85", metallic=0.28, roughness=0.52)
    pal["ore_copper_vein"] = _make_mineral_mat("Cyber_OreCopperVein", "#CE6B30", "#FFA45E", metallic=0.90, roughness=0.20)
    pal["ore_coal"] = _make_mineral_mat("Cyber_OreCoal", "#0D1117", "#323D4D", metallic=0.52, roughness=0.20)
    pal["wood_composite"] = _make_armor_mat(
        "Cyber_WoodComposite", "#5E3F29", "#875B3A", "#B8865E",
        metallic=0.05, rough_min=0.56, rough_max=0.74,
        bump_strength=0.14, bevel_radius=0.015, wear_strength=0.35, pbr_role=None,
    )
    pal["wood_core"] = _make_mineral_mat("Cyber_WoodCore", "#A6764C", "#D6A574", metallic=0.0, roughness=0.66)
    pal["ingot_iron"] = _make_armor_mat(
        "Cyber_IngotIron", "#8C9EAE", "#C8D6E4", "#F4F8FC",
        metallic=0.94, rough_min=0.16, rough_max=0.28,
        bump_strength=0.04, bevel_radius=0.024, wear_strength=0.68, pbr_role=None,
    )

    # --- Layered 3D Alien Forest Bio-Canopy & HD Props (rich lush forest emerald!) ---
    pal["canopy_dark"] = _make_armor_mat(
        "Cyber_CanopyDark", "#0D2418", "#163B27", "#2B5E3D",
        metallic=0.02, rough_min=0.68, rough_max=0.86,
        bump_strength=0.22, bevel_radius=0.008, wear_strength=0.18, coat_weight=0.05, pbr_role=None,
    )
    pal["canopy_mid"] = _make_armor_mat(
        "Cyber_CanopyMid", "#184227", "#276138", "#438750",
        metallic=0.02, rough_min=0.62, rough_max=0.80,
        bump_strength=0.20, bevel_radius=0.008, wear_strength=0.22, coat_weight=0.06, pbr_role=None,
    )
    pal["canopy_bright"] = _make_armor_mat(
        "Cyber_CanopyBright", "#2A6636", "#3E8748", "#65B368",
        metallic=0.02, rough_min=0.56, rough_max=0.74,
        bump_strength=0.18, bevel_radius=0.008, wear_strength=0.24, coat_weight=0.08, pbr_role=None,
    )
    pal["trunk_bark"] = _make_mineral_mat("Cyber_TrunkBark", "#261E1A", "#44362E", metallic=0.04, roughness=0.80, bump_strength=0.36)
    pal["prop_rock_mat"] = _make_armor_mat(
        "Cyber_PropRock", "#28323D", "#455362", "#869BB0",
        metallic=0.10, rough_min=0.60, rough_max=0.86,
        bump_strength=0.28, bevel_radius=0.018, wear_strength=0.62,
        pbr_role="basalt_rock", pbr_scale=1.2, pbr_bump_weight=0.75, pbr_col_influence=0.25,
    )

    pal["holdout"] = _make_holdout_mat()
    return pal
