"""
Procedural Cycles PBR Material Library for MInd Factorio HD (100% procedural, CC0-safe).
Provides painted industrial steel with AO crevice grime & bevel edge-wear, machined metals,
hazard stripes, dark rubber, concrete, copper/brass, kiln brick, organic terrain/ores,
and Holdout-isolated emissive shaders.
"""
from __future__ import annotations

import bpy


def _new_mat(name: str) -> tuple[bpy.types.Material, bpy.types.NodeTree, bpy.types.Node, bpy.types.Node]:
    if name in bpy.data.materials:
        mat = bpy.data.materials[name]
    else:
        mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (350, 0)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (680, 0)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat, nt, bsdf, out


def _add_coord_and_noise(
    nt: bpy.types.NodeTree,
    scale: float = 12.0,
    detail: float = 8.0,
    roughness: float = 0.62,
    distortion: float = 0.15,
    loc: tuple[float, float] = (-900, 0),
) -> tuple[bpy.types.Node, bpy.types.Node]:
    tc = nt.nodes.new("ShaderNodeTexCoord")
    tc.location = (loc[0] - 200, loc[1])
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.location = loc
    noise.inputs["Scale"].default_value = scale
    noise.inputs["Detail"].default_value = detail
    noise.inputs["Roughness"].default_value = roughness
    noise.inputs["Distortion"].default_value = distortion
    nt.links.new(tc.outputs["Object"], noise.inputs["Vector"])
    return tc, noise


def make_holdout(name: str = "Mat_Holdout") -> bpy.types.Material:
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    ho = nt.nodes.new("ShaderNodeHoldout")
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(ho.outputs["Holdout"], out.inputs["Surface"])
    return mat


def make_emissive(
    name: str,
    color_rgb: tuple[float, float, float],
    strength: float = 4.5,
) -> bpy.types.Material:
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat["is_emissive"] = True
    nt = mat.node_tree
    nt.nodes.clear()
    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Color"].default_value = (*color_rgb, 1.0)
    em.inputs["Strength"].default_value = strength
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    return mat


def make_emissive_core_plasma(
    name: str,
    inner_rgb: tuple[float, float, float] = (0.85, 0.99, 1.0),
    outer_rgb: tuple[float, float, float] = (0.06, 0.68, 1.0),
    strength: float = 6.0,
) -> bpy.types.Material:
    """Energy plasma shader with Fresnel / noise swirl so cores look alive and hot."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat["is_emissive"] = True
    nt = mat.node_tree
    nt.nodes.clear()

    lw = nt.nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.42
    tc, noise = _add_coord_and_noise(nt, scale=9.0, detail=6.0, roughness=0.55, distortion=1.2)

    mix_fac = nt.nodes.new("ShaderNodeMath")
    mix_fac.operation = "MULTIPLY_ADD"
    mix_fac.inputs[1].default_value = 0.45
    nt.links.new(noise.outputs["Fac"], mix_fac.inputs[0])
    nt.links.new(lw.outputs["Facing"], mix_fac.inputs[2])

    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.28
    ramp.color_ramp.elements[0].color = (*inner_rgb, 1.0)
    ramp.color_ramp.elements[1].position = 0.82
    ramp.color_ramp.elements[1].color = (*outer_rgb, 1.0)
    nt.links.new(mix_fac.outputs["Value"], ramp.inputs["Fac"])

    em = nt.nodes.new("ShaderNodeEmission")
    em.inputs["Strength"].default_value = strength
    nt.links.new(ramp.outputs["Color"], em.inputs["Color"])
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    return mat


def make_painted_steel(
    name: str,
    base_rgb: tuple[float, float, float],
    grime_rgb: tuple[float, float, float] = (0.045, 0.052, 0.06),
    wear_rgb: tuple[float, float, float] = (0.68, 0.72, 0.76),
    metallic: float = 0.48,
    roughness: float = 0.40,
    ao_dist: float = 0.26,
    grime_strength: float = 0.55,
    edge_wear: float = 0.45,
    noise_scale: float = 16.0,
    bump_strength: float = 0.14,
) -> bpy.types.Material:
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat, nt, bsdf, _ = _new_mat(name)

    tc, noise = _add_coord_and_noise(nt, scale=noise_scale, detail=9.0, roughness=0.65, distortion=0.2)
    fine_noise = nt.nodes.new("ShaderNodeTexNoise")
    fine_noise.location = (-900, -240)
    fine_noise.inputs["Scale"].default_value = noise_scale * 4.5
    fine_noise.inputs["Detail"].default_value = 6.0
    nt.links.new(tc.outputs["Object"], fine_noise.inputs["Vector"])

    # Mottled base color variation
    darken = tuple(max(0.0, c * 0.76) for c in base_rgb)
    lighten = tuple(min(1.0, c * 1.12) for c in base_rgb)
    base_mix = nt.nodes.new("ShaderNodeMix")
    base_mix.data_type = "RGBA"
    base_mix.location = (-520, 220)
    base_mix.inputs["A"].default_value = (*darken, 1.0)
    base_mix.inputs["B"].default_value = (*lighten, 1.0)
    nt.links.new(noise.outputs["Fac"], base_mix.inputs["Factor"])

    # AO crevice grime
    ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
    ao.location = (-700, 420)
    ao.samples = 8
    ao.inputs["Distance"].default_value = ao_dist

    ao_ramp = nt.nodes.new("ShaderNodeValToRGB")
    ao_ramp.location = (-480, 420)
    ao_ramp.color_ramp.elements[0].position = 0.25
    ao_ramp.color_ramp.elements[0].color = (grime_strength, grime_strength, grime_strength, 1.0)
    ao_ramp.color_ramp.elements[1].position = 0.88
    ao_ramp.color_ramp.elements[1].color = (0.0, 0.0, 0.0, 1.0)
    nt.links.new(ao.outputs["AO"], ao_ramp.inputs["Fac"])

    grime_mix = nt.nodes.new("ShaderNodeMix")
    grime_mix.data_type = "RGBA"
    grime_mix.location = (-250, 240)
    grime_mix.inputs["B"].default_value = (*grime_rgb, 1.0)
    nt.links.new(ao_ramp.outputs["Color"], grime_mix.inputs["Factor"])
    nt.links.new(base_mix.outputs["Result"], grime_mix.inputs["A"])

    # Procedural bevel normal edge-wear (crisp metallic scratches on sharp corners!)
    geom = nt.nodes.new("ShaderNodeNewGeometry")
    geom.location = (-900, 620)
    bevel = nt.nodes.new("ShaderNodeBevel")
    bevel.location = (-900, 460)
    bevel.samples = 4
    bevel.inputs["Radius"].default_value = 0.028

    dot = nt.nodes.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    dot.location = (-680, 560)
    nt.links.new(geom.outputs["Normal"], dot.inputs[0])
    nt.links.new(bevel.outputs["Normal"], dot.inputs[1])

    wear_ramp = nt.nodes.new("ShaderNodeValToRGB")
    wear_ramp.location = (-480, 600)
    wear_ramp.color_ramp.elements[0].position = 0.65
    wear_ramp.color_ramp.elements[0].color = (1.0, 1.0, 1.0, 1.0)
    wear_ramp.color_ramp.elements[1].position = 0.96
    wear_ramp.color_ramp.elements[1].color = (0.0, 0.0, 0.0, 1.0)
    nt.links.new(dot.outputs["Value"], wear_ramp.inputs["Fac"])

    wear_mod = nt.nodes.new("ShaderNodeMath")
    wear_mod.operation = "MULTIPLY"
    wear_mod.location = (-260, 540)
    nt.links.new(wear_ramp.outputs["Color"], wear_mod.inputs[0])
    nt.links.new(fine_noise.outputs["Fac"], wear_mod.inputs[1])

    wear_scale = nt.nodes.new("ShaderNodeMath")
    wear_scale.operation = "MULTIPLY"
    wear_scale.use_clamp = True
    wear_scale.location = (-80, 540)
    wear_scale.inputs[1].default_value = edge_wear * 2.1
    nt.links.new(wear_mod.outputs["Value"], wear_scale.inputs[0])

    final_col = nt.nodes.new("ShaderNodeMix")
    final_col.data_type = "RGBA"
    final_col.location = (90, 260)
    final_col.inputs["B"].default_value = (*wear_rgb, 1.0)
    nt.links.new(wear_scale.outputs["Value"], final_col.inputs["Factor"])
    nt.links.new(grime_mix.outputs["Result"], final_col.inputs["A"])
    nt.links.new(final_col.outputs["Result"], bsdf.inputs["Base Color"])

    # Metallic increases along worn ridges
    met_map = nt.nodes.new("ShaderNodeMapRange")
    met_map.location = (90, 60)
    met_map.inputs["From Min"].default_value = 0.0
    met_map.inputs["From Max"].default_value = 1.0
    met_map.inputs["To Min"].default_value = metallic
    met_map.inputs["To Max"].default_value = 0.95
    nt.links.new(wear_scale.outputs["Value"], met_map.inputs["Value"])
    nt.links.new(met_map.outputs["Result"], bsdf.inputs["Metallic"])

    # Roughness variation from noise + subtle grime
    rough_map = nt.nodes.new("ShaderNodeMapRange")
    rough_map.location = (90, -130)
    rough_map.inputs["From Min"].default_value = 0.25
    rough_map.inputs["From Max"].default_value = 0.75
    rough_map.inputs["To Min"].default_value = max(0.18, roughness - 0.14)
    rough_map.inputs["To Max"].default_value = min(0.88, roughness + 0.18)
    nt.links.new(noise.outputs["Fac"], rough_map.inputs["Value"])
    nt.links.new(rough_map.outputs["Result"], bsdf.inputs["Roughness"])

    # Micro paint-pebble / scratch bump
    bump = nt.nodes.new("ShaderNodeBump")
    bump.location = (90, -340)
    bump.inputs["Strength"].default_value = bump_strength
    bump.inputs["Distance"].default_value = 0.015
    nt.links.new(fine_noise.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def make_machined_metal(
    name: str,
    base_rgb: tuple[float, float, float] = (0.52, 0.56, 0.61),
    roughness: float = 0.28,
    metallic: float = 0.92,
    ao_dist: float = 0.20,
    bump_strength: float = 0.09,
) -> bpy.types.Material:
    return make_painted_steel(
        name=name,
        base_rgb=base_rgb,
        grime_rgb=(0.06, 0.065, 0.075),
        wear_rgb=tuple(min(1.0, c * 1.32) for c in base_rgb),
        metallic=metallic,
        roughness=roughness,
        ao_dist=ao_dist,
        grime_strength=0.45,
        edge_wear=0.35,
        noise_scale=28.0,
        bump_strength=bump_strength,
    )


def make_hazard_stripes(
    name: str = "Mat_HazardStripes",
    yellow_rgb: tuple[float, float, float] = (0.94, 0.66, 0.06),
    black_rgb: tuple[float, float, float] = (0.045, 0.05, 0.058),
    stripe_scale: float = 7.5,
) -> bpy.types.Material:
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat, nt, bsdf, _ = _new_mat(name)
    tc, noise = _add_coord_and_noise(nt, scale=22.0, detail=7.0, roughness=0.6)

    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.location = (-860, 260)
    mapping.inputs["Rotation"].default_value = (0.0, 0.0, 0.785398)  # 45 deg
    nt.links.new(tc.outputs["Object"], mapping.inputs["Vector"])

    wave = nt.nodes.new("ShaderNodeTexWave")
    wave.location = (-650, 260)
    wave.wave_type = "BANDS"
    wave.bands_direction = "X"
    wave.wave_profile = "SAW"
    wave.inputs["Scale"].default_value = stripe_scale
    wave.inputs["Distortion"].default_value = 0.0
    nt.links.new(mapping.outputs["Vector"], wave.inputs["Vector"])

    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.location = (-400, 260)
    ramp.color_ramp.interpolation = "CONSTANT"
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = (*black_rgb, 1.0)
    ramp.color_ramp.elements[1].position = 0.50
    ramp.color_ramp.elements[1].color = (*yellow_rgb, 1.0)
    nt.links.new(wave.outputs["Fac"], ramp.inputs["Fac"])

    ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
    ao.location = (-400, 480)
    ao.inputs["Distance"].default_value = 0.18
    nt.links.new(ramp.outputs["Color"], ao.inputs["Color"])

    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.location = (-100, 280)
    mix.inputs["Factor"].default_value = 0.55
    nt.links.new(ramp.outputs["Color"], mix.inputs["A"])
    nt.links.new(ao.outputs["AO"], mix.inputs["B"])

    nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
    bsdf.inputs["Metallic"].default_value = 0.22
    bsdf.inputs["Roughness"].default_value = 0.44

    bump = nt.nodes.new("ShaderNodeBump")
    bump.location = (80, -240)
    bump.inputs["Strength"].default_value = 0.12
    bump.inputs["Distance"].default_value = 0.01
    nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_dark_rubber(
    name: str = "Mat_DarkRubber",
    base_rgb: tuple[float, float, float] = (0.048, 0.052, 0.060),
    roughness: float = 0.72,
) -> bpy.types.Material:
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat, nt, bsdf, _ = _new_mat(name)
    _, noise = _add_coord_and_noise(nt, scale=42.0, detail=8.0, roughness=0.72)

    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.location = (-200, 180)
    mix.inputs["A"].default_value = (*base_rgb, 1.0)
    mix.inputs["B"].default_value = (0.11, 0.12, 0.135, 1.0)
    nt.links.new(noise.outputs["Fac"], mix.inputs["Factor"])
    nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
    bsdf.inputs["Metallic"].default_value = 0.05
    bsdf.inputs["Roughness"].default_value = roughness

    bump = nt.nodes.new("ShaderNodeBump")
    bump.location = (80, -200)
    bump.inputs["Strength"].default_value = 0.22
    bump.inputs["Distance"].default_value = 0.01
    nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_concrete(
    name: str = "Mat_Concrete",
    base_rgb: tuple[float, float, float] = (0.31, 0.33, 0.36),
    dark_rgb: tuple[float, float, float] = (0.16, 0.175, 0.195),
    ao_dist: float = 0.22,
    noise_scale: float = 14.0,
) -> bpy.types.Material:
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat, nt, bsdf, _ = _new_mat(name)
    tc, noise = _add_coord_and_noise(nt, scale=noise_scale, detail=10.0, roughness=0.72, distortion=0.12)

    vor = nt.nodes.new("ShaderNodeTexVoronoi")
    vor.location = (-900, -260)
    vor.feature = "DISTANCE_TO_EDGE"
    vor.inputs["Scale"].default_value = 9.0
    nt.links.new(tc.outputs["Object"], vor.inputs["Vector"])

    crack_ramp = nt.nodes.new("ShaderNodeValToRGB")
    crack_ramp.location = (-650, -260)
    crack_ramp.color_ramp.elements[0].position = 0.0
    crack_ramp.color_ramp.elements[0].color = (0.35, 0.35, 0.35, 1.0)
    crack_ramp.color_ramp.elements[1].position = 0.06
    crack_ramp.color_ramp.elements[1].color = (1.0, 1.0, 1.0, 1.0)
    nt.links.new(vor.outputs["Distance"], crack_ramp.inputs["Fac"])

    base_mix = nt.nodes.new("ShaderNodeMix")
    base_mix.data_type = "RGBA"
    base_mix.location = (-450, 160)
    base_mix.inputs["A"].default_value = (*dark_rgb, 1.0)
    base_mix.inputs["B"].default_value = (*base_rgb, 1.0)
    nt.links.new(noise.outputs["Fac"], base_mix.inputs["Factor"])

    ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
    ao.location = (-450, 380)
    ao.inputs["Distance"].default_value = ao_dist

    ao_mul = nt.nodes.new("ShaderNodeMix")
    ao_mul.data_type = "RGBA"
    ao_mul.blend_type = "MULTIPLY"
    ao_mul.location = (-160, 220)
    ao_mul.inputs["Factor"].default_value = 0.65
    nt.links.new(base_mix.outputs["Result"], ao_mul.inputs["A"])
    nt.links.new(ao.outputs["AO"], ao_mul.inputs["B"])

    crack_mul = nt.nodes.new("ShaderNodeMix")
    crack_mul.data_type = "RGBA"
    crack_mul.blend_type = "MULTIPLY"
    crack_mul.location = (80, 220)
    crack_mul.inputs["Factor"].default_value = 0.40
    nt.links.new(ao_mul.outputs["Result"], crack_mul.inputs["A"])
    nt.links.new(crack_ramp.outputs["Color"], crack_mul.inputs["B"])
    nt.links.new(crack_mul.outputs["Result"], bsdf.inputs["Base Color"])

    bsdf.inputs["Metallic"].default_value = 0.05
    bsdf.inputs["Roughness"].default_value = 0.84

    bump = nt.nodes.new("ShaderNodeBump")
    bump.location = (80, -240)
    bump.inputs["Strength"].default_value = 0.30
    bump.inputs["Distance"].default_value = 0.02
    nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_rock_mineral(
    name: str,
    color_a: tuple[float, float, float],
    color_b: tuple[float, float, float],
    metallic: float = 0.15,
    roughness: float = 0.72,
    bump_strength: float = 0.38,
    scale: float = 11.0,
) -> bpy.types.Material:
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat, nt, bsdf, _ = _new_mat(name)
    tc, noise = _add_coord_and_noise(nt, scale=scale, detail=10.0, roughness=0.72, distortion=0.35)

    vor = nt.nodes.new("ShaderNodeTexVoronoi")
    vor.location = (-900, -250)
    vor.inputs["Scale"].default_value = scale * 1.4
    nt.links.new(tc.outputs["Object"], vor.inputs["Vector"])

    col_mix = nt.nodes.new("ShaderNodeMix")
    col_mix.data_type = "RGBA"
    col_mix.location = (-400, 180)
    col_mix.inputs["A"].default_value = (*color_a, 1.0)
    col_mix.inputs["B"].default_value = (*color_b, 1.0)
    nt.links.new(noise.outputs["Fac"], col_mix.inputs["Factor"])

    ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
    ao.location = (-400, 380)
    ao.inputs["Distance"].default_value = 0.16

    mul = nt.nodes.new("ShaderNodeMix")
    mul.data_type = "RGBA"
    mul.blend_type = "MULTIPLY"
    mul.location = (-100, 220)
    mul.inputs["Factor"].default_value = 0.65
    nt.links.new(col_mix.outputs["Result"], mul.inputs["A"])
    nt.links.new(ao.outputs["AO"], mul.inputs["B"])
    nt.links.new(mul.outputs["Result"], bsdf.inputs["Base Color"])

    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness

    bump = nt.nodes.new("ShaderNodeBump")
    bump.location = (80, -220)
    bump.inputs["Strength"].default_value = bump_strength
    bump.inputs["Distance"].default_value = 0.03
    nt.links.new(vor.outputs["Distance"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_wood_bark(
    name: str = "Mat_WoodBark",
    dark_rgb: tuple[float, float, float] = (0.14, 0.078, 0.038),
    light_rgb: tuple[float, float, float] = (0.29, 0.17, 0.088),
) -> bpy.types.Material:
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat, nt, bsdf, _ = _new_mat(name)
    tc = nt.nodes.new("ShaderNodeTexCoord")
    tc.location = (-1100, 0)
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.location = (-900, 0)
    mapping.inputs["Scale"].default_value = (12.0, 2.8, 2.8)
    nt.links.new(tc.outputs["Object"], mapping.inputs["Vector"])

    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.location = (-680, 0)
    noise.inputs["Scale"].default_value = 4.5
    noise.inputs["Detail"].default_value = 10.0
    noise.inputs["Roughness"].default_value = 0.72
    nt.links.new(mapping.outputs["Vector"], noise.inputs["Vector"])

    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.location = (-360, 140)
    mix.inputs["A"].default_value = (*dark_rgb, 1.0)
    mix.inputs["B"].default_value = (*light_rgb, 1.0)
    nt.links.new(noise.outputs["Fac"], mix.inputs["Factor"])
    nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.85

    bump = nt.nodes.new("ShaderNodeBump")
    bump.location = (80, -200)
    bump.inputs["Strength"].default_value = 0.35
    bump.inputs["Distance"].default_value = 0.02
    nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_wood_endgrain(name: str = "Mat_WoodEnd") -> bpy.types.Material:
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat, nt, bsdf, _ = _new_mat(name)
    tc = nt.nodes.new("ShaderNodeTexCoord")
    tc.location = (-1000, 0)
    wave = nt.nodes.new("ShaderNodeTexWave")
    wave.location = (-740, 0)
    wave.wave_type = "RINGS"
    wave.rings_direction = "X"
    wave.inputs["Scale"].default_value = 14.0
    wave.inputs["Distortion"].default_value = 2.5
    nt.links.new(tc.outputs["Object"], wave.inputs["Vector"])

    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.location = (-400, 120)
    mix.inputs["A"].default_value = (0.34, 0.21, 0.11, 1.0)
    mix.inputs["B"].default_value = (0.62, 0.43, 0.25, 1.0)
    nt.links.new(wave.outputs["Fac"], mix.inputs["Factor"])
    nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.78
    return mat


def get_palette() -> dict[str, bpy.types.Material]:
    """Builds and returns the shared Gate 0 industrial material palette."""
    return {
        "holdout": make_holdout(),
        # Group hull painted steels (matching DESIGN.md identities)
        "steel_dark": make_painted_steel("Mat_SteelDark", (0.125, 0.15, 0.19), metallic=0.62, roughness=0.44, grime_strength=0.60, edge_wear=0.52),
        "steel_slate": make_painted_steel("Mat_SteelSlate", (0.24, 0.29, 0.36), metallic=0.55, roughness=0.38, grime_strength=0.50, edge_wear=0.50),
        "steel_light": make_painted_steel("Mat_SteelLight", (0.58, 0.64, 0.71), metallic=0.46, roughness=0.34, grime_strength=0.40, edge_wear=0.42),
        "steel_white": make_painted_steel("Mat_SteelWhite", (0.76, 0.80, 0.85), metallic=0.22, roughness=0.32, grime_strength=0.30, edge_wear=0.32),
        "hull_C": make_painted_steel("Mat_Hull_C", (0.20, 0.34, 0.46), metallic=0.55, roughness=0.36, grime_strength=0.48, edge_wear=0.50),
        "hull_K": make_painted_steel("Mat_Hull_K", (0.72, 0.46, 0.11), metallic=0.35, roughness=0.40, grime_strength=0.55, edge_wear=0.52),
        "hull_V": make_painted_steel("Mat_Hull_V", (0.29, 0.35, 0.42), metallic=0.58, roughness=0.38, grime_strength=0.52, edge_wear=0.48),
        "hull_M": make_painted_steel("Mat_Hull_M", (0.58, 0.24, 0.11), metallic=0.35, roughness=0.46, grime_strength=0.65, edge_wear=0.50),
        "hull_W": make_painted_steel("Mat_Hull_W", (0.64, 0.14, 0.14), metallic=0.42, roughness=0.36, grime_strength=0.52, edge_wear=0.52),
        # Bare machined metals
        "metal_machined": make_machined_metal("Mat_Machined", (0.56, 0.60, 0.66), roughness=0.25, metallic=0.94),
        "metal_chrome": make_machined_metal("Mat_Chrome", (0.78, 0.82, 0.87), roughness=0.14, metallic=0.98),
        "metal_gunmetal": make_machined_metal("Mat_Gunmetal", (0.19, 0.22, 0.26), roughness=0.30, metallic=0.90),
        "metal_carbide": make_machined_metal("Mat_Carbide", (0.78, 0.66, 0.34), roughness=0.22, metallic=0.95),
        "copper": make_machined_metal("Mat_Copper", (0.78, 0.38, 0.18), roughness=0.28, metallic=0.92),
        "brass": make_machined_metal("Mat_Brass", (0.76, 0.58, 0.22), roughness=0.26, metallic=0.94),
        # Industrial accents
        "hazard": make_hazard_stripes("Mat_Hazard", stripe_scale=6.5),
        "hazard_fine": make_hazard_stripes("Mat_HazardFine", stripe_scale=11.0),
        "rubber": make_dark_rubber("Mat_Rubber"),
        "concrete": make_concrete("Mat_Concrete", (0.36, 0.38, 0.40), (0.18, 0.20, 0.22)),
        "concrete_dark": make_concrete("Mat_ConcreteDark", (0.20, 0.21, 0.23), (0.09, 0.10, 0.11)),
        "brick_kiln": make_rock_mineral("Mat_KilnBrick", (0.28, 0.11, 0.065), (0.12, 0.06, 0.045), metallic=0.05, roughness=0.86, bump_strength=0.35, scale=14.0),
        # Wood
        "wood_bark": make_wood_bark(),
        "wood_end": make_wood_endgrain(),
        "wood_plank": make_wood_bark("Mat_WoodPlank", (0.20, 0.12, 0.06), (0.37, 0.23, 0.12)),
        # Emissives (isolated via Holdout mask on _emissive pass with Standard view transform!)
        "em_cyan": make_emissive_core_plasma("Mat_EmCyan", (0.55, 0.96, 1.0), (0.02, 0.56, 0.98), strength=1.45),
        "em_cyan_line": make_emissive("Mat_EmCyanLine", (0.08, 0.80, 1.0), strength=1.35),
        "em_forge": make_emissive_core_plasma("Mat_EmForge", (1.0, 0.82, 0.16), (0.98, 0.22, 0.01), strength=1.65),
        "em_amber": make_emissive("Mat_EmAmber", (1.0, 0.62, 0.05), strength=1.40),
        "em_red": make_emissive("Mat_EmRed", (1.0, 0.12, 0.08), strength=1.45),
        # Organic rocks & ores (preserving DESIGN.md silhouettes/colors)
        "stone_rock": make_rock_mineral("Mat_StoneRock", (0.24, 0.26, 0.28), (0.48, 0.51, 0.54), metallic=0.05, roughness=0.80, bump_strength=0.45, scale=10.0),
        "iron_vein": make_rock_mineral("Mat_IronOreVein", (0.42, 0.18, 0.10), (0.68, 0.34, 0.18), metallic=0.55, roughness=0.52, bump_strength=0.42, scale=12.0),
        "iron_host": make_rock_mineral("Mat_IronHost", (0.17, 0.18, 0.21), (0.29, 0.31, 0.35), metallic=0.22, roughness=0.76, bump_strength=0.42, scale=14.0),
        "copper_vein": make_rock_mineral("Mat_CopperVein", (0.76, 0.33, 0.12), (0.95, 0.52, 0.22), metallic=0.82, roughness=0.34, bump_strength=0.35, scale=12.0),
        "copper_patina": make_rock_mineral("Mat_CopperPatina", (0.13, 0.42, 0.32), (0.25, 0.62, 0.48), metallic=0.28, roughness=0.62, bump_strength=0.35, scale=15.0),
        "coal_rock": make_rock_mineral("Mat_CoalRock", (0.025, 0.028, 0.035), (0.095, 0.105, 0.125), metallic=0.18, roughness=0.38, bump_strength=0.48, scale=13.0),
        "iron_ingot": make_machined_metal("Mat_IronIngot", (0.70, 0.74, 0.80), roughness=0.24, metallic=0.95),
    }
