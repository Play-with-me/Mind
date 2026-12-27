"""
Earthy Tactical Pixel-Diorama PBR Material Library (ED-04 ART LOCK v5.0).
Provides every palette key expected by hero_buildings.py & network_kits.py,
re-skinned strictly into warm earthy diorama tones:
  - Mossy olives (#34422C .. #94A07E)
  - Desaturated stone grays (#2F343A .. #BABDBB)
  - Weathered terracotta / clay / copper (#5C3427 .. #D9AA88)
  - Warm timber browns (#423024 .. #BA9A76)
  - Deep slate blues (#1E2E3E .. #91B3BE)
  - Burnished brass / amber (#6D5224 .. #EBD296)
  - Parchment / salt / sand (#8F7E64 .. #EAE5DA)
  - Restrained warm embers & bio/sulfur accents
ZERO neon purple/cyan slop!
"""
from __future__ import annotations

import bpy
import cyber_materials as cm


def _make_earthy_glass_mat(name: str = "Earthy_SlateGlass") -> bpy.types.Material:
    mat, nt, bsdf, _ = cm._new_mat(name)
    if bsdf is None or len(nt.nodes) > 4:
        return mat
    bsdf.inputs["Base Color"].default_value = cm.hex_rgba("#223C4D")
    bsdf.inputs["Metallic"].default_value = 0.22
    bsdf.inputs["Roughness"].default_value = 0.14
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.72
        bsdf.inputs["Coat Roughness"].default_value = 0.08
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.75
    return mat


def _make_earthy_hazard_mat() -> bpy.types.Material:
    mat, nt, bsdf, _ = cm._new_mat("Earthy_Hazard")
    if bsdf is None or len(nt.nodes) > 4:
        return mat
    import math
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.inputs["Rotation"].default_value = (0.0, 0.0, math.radians(45.0))
    nt.links.new(tc.outputs["Object"], mapping.inputs["Vector"])
    wave = nt.nodes.new("ShaderNodeTexWave")
    wave.wave_type = "BANDS"
    wave.bands_direction = "X"
    wave.inputs["Scale"].default_value = 8.0
    wave.inputs["Distortion"].default_value = 0.0
    nt.links.new(mapping.outputs["Vector"], wave.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = cm.hex_rgba("#262A30")
    ramp.color_ramp.elements[1].position = 0.50
    ramp.color_ramp.elements[1].color = cm.hex_rgba("#C69B53")
    nt.links.new(wave.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Metallic"].default_value = 0.35
    bsdf.inputs["Roughness"].default_value = 0.45
    return mat


def _make_earthy_ground_mat(
    name: str,
    col_a: str,
    col_b: str,
    col_c: str,
    noise_scale: float = 6.5,
    bump_strength: float = 0.22,
    pbr_role: str | None = None,
    rough: float = 0.86,
) -> bpy.types.Material:
    mat, nt, bsdf, _ = cm._new_mat(name)
    if bsdf is None or len(nt.nodes) > 4:
        return mat
    tc = nt.nodes.new("ShaderNodeTexCoord")
    n1 = nt.nodes.new("ShaderNodeTexNoise")
    n1.inputs["Scale"].default_value = noise_scale
    n1.inputs["Detail"].default_value = 6.0
    n1.inputs["Roughness"].default_value = 0.62
    nt.links.new(tc.outputs["Object"], n1.inputs["Vector"])

    n2 = nt.nodes.new("ShaderNodeTexNoise")
    n2.inputs["Scale"].default_value = noise_scale * 2.7
    n2.inputs["Detail"].default_value = 4.0
    n2.inputs["Roughness"].default_value = 0.55
    nt.links.new(tc.outputs["Object"], n2.inputs["Vector"])

    mix1 = nt.nodes.new("ShaderNodeMix")
    mix1.data_type = "RGBA"
    mix1.inputs["A"].default_value = cm.hex_rgba(col_a)
    mix1.inputs["B"].default_value = cm.hex_rgba(col_b)
    nt.links.new(n1.outputs["Fac"], mix1.inputs["Factor"])

    ramp2 = nt.nodes.new("ShaderNodeMapRange")
    ramp2.clamp = True
    ramp2.inputs["From Min"].default_value = 0.54
    ramp2.inputs["From Max"].default_value = 0.80
    nt.links.new(n2.outputs["Fac"], ramp2.inputs["Value"])

    mix2 = nt.nodes.new("ShaderNodeMix")
    mix2.data_type = "RGBA"
    mix2.inputs["B"].default_value = cm.hex_rgba(col_c)
    nt.links.new(ramp2.outputs["Result"], mix2.inputs["Factor"])
    nt.links.new(mix1.outputs["Result"], mix2.inputs["A"])

    col_out = mix2.outputs["Result"]
    height_out = n2.outputs["Fac"]

    if pbr_role is not None:
        disp_img = cm._get_pbr_image(pbr_role, "displacement", non_color=True)
        if disp_img is not None:
            dt = cm._add_box_tex_node(nt, disp_img, tc.outputs["Object"], blend=0.30, loc=(-500, -320))
            height_out = dt.outputs["Color"]

    nt.links.new(col_out, bsdf.inputs["Base Color"])
    bsdf.inputs["Metallic"].default_value = 0.04
    bsdf.inputs["Roughness"].default_value = rough

    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = bump_strength
    bump.inputs["Distance"].default_value = 0.03
    nt.links.new(height_out, bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def get_earthy_palette() -> dict[str, bpy.types.Material]:
    pal: dict[str, bpy.types.Material] = {}

    # ------------------------------------------------------------------
    # Core Structural Earthy Materials (mapped to existing builder keys)
    # ------------------------------------------------------------------
    # Forged iron / dark weathered slate
    pal["carbon_hex"] = cm._make_armor_mat(
        "Earthy_ForgedIron", "#262A30", "#363B42", "#5E666E",
        metallic=0.58, rough_min=0.46, rough_max=0.66,
        bump_strength=0.14, bevel_radius=0.025, wear_strength=0.75,
        pbr_role="metal_plates", pbr_scale=1.1, pbr_col_influence=0.16,
    )
    # Tactical weathered stone / slate steel
    pal["gunmetal_dark"] = cm._make_armor_mat(
        "Earthy_SlateSteel", "#3A4148", "#505860", "#848C94",
        metallic=0.42, rough_min=0.42, rough_max=0.62,
        bump_strength=0.14, bevel_radius=0.026, wear_strength=0.78,
        pbr_role="concrete_slate", pbr_scale=0.95, pbr_col_influence=0.18,
    )
    # Dressed limestone / warm parchment stone (crisp highlights on C1/V4/V6/V7/Drone!)
    pal["titanium_ceramic"] = cm._make_armor_mat(
        "Earthy_DressedStone", "#8F8574", "#BFB39E", "#EAE5DA",
        metallic=0.06, rough_min=0.62, rough_max=0.82,
        bump_strength=0.18, bevel_radius=0.026, wear_strength=0.72,
        pbr_role="concrete_slate", pbr_scale=1.0, pbr_col_influence=0.14,
    )
    # Carved desaturated stone gray plates
    pal["armor_slate"] = cm._make_armor_mat(
        "Earthy_StoneGray", "#4E565E", "#6F777E", "#A4ABA8",
        metallic=0.12, rough_min=0.56, rough_max=0.78,
        bump_strength=0.20, bevel_radius=0.024, wear_strength=0.74,
        pbr_role="basalt_rock", pbr_scale=1.0, pbr_col_influence=0.16,
    )
    # Burnished brass / bronze trim, collars, bolts, struts
    pal["machined_chrome"] = cm._make_armor_mat(
        "Earthy_BurnishedBrass", "#8A672C", "#C69B53", "#EBD296",
        metallic=0.86, rough_min=0.24, rough_max=0.40,
        bump_strength=0.08, bevel_radius=0.022, wear_strength=0.80, pbr_role=None,
    )
    # Weathered hammered copper / terracotta piping
    pal["copper_busbar"] = cm._make_armor_mat(
        "Earthy_CopperClay", "#6E3E2D", "#AD6B4B", "#D9AA88",
        metallic=0.68, rough_min=0.32, rough_max=0.52,
        bump_strength=0.12, bevel_radius=0.018, wear_strength=0.72, pbr_role=None,
    )
    pal["dark_glass"] = _make_earthy_glass_mat()
    pal["hazard_cyber"] = _make_earthy_hazard_mat()
    pal["obsidian_chitin"] = cm._make_armor_mat(
        "Earthy_Obsidian", "#1B1E23", "#2F343A", "#5E666E",
        metallic=0.35, rough_min=0.30, rough_max=0.50,
        bump_strength=0.16, bevel_radius=0.02, wear_strength=0.65, pbr_role=None,
    )

    # Category Accents (Earthy Tactical — NO neon!)
    # C = Deep Slate Blue + Brass feel
    pal["anodized_C"] = cm._make_armor_mat(
        "Earthy_Cat_C", "#223C4D", "#3B6278", "#6B94A6",
        metallic=0.35, rough_min=0.42, rough_max=0.58, bump_strength=0.10, pbr_role=None,
    )
    # K = Burnished Amber Brass
    pal["anodized_K"] = cm._make_armor_mat(
        "Earthy_Cat_K", "#6D5224", "#B88B44", "#EBD296",
        metallic=0.74, rough_min=0.28, rough_max=0.46, bump_strength=0.10, pbr_role=None,
    )
    # V = Warm Timber Brown / Aged Bronze
    pal["anodized_V"] = cm._make_armor_mat(
        "Earthy_Cat_V", "#523B2B", "#856347", "#BA9A76",
        metallic=0.26, rough_min=0.50, rough_max=0.70, bump_strength=0.14, pbr_role=None,
    )
    # M = Weathered Terracotta Brick!
    pal["anodized_M"] = cm._make_armor_mat(
        "Earthy_Cat_M", "#5C3427", "#9E5C42", "#C88A65",
        metallic=0.10, rough_min=0.64, rough_max=0.84, bump_strength=0.22, pbr_role=None,
    )
    # T = Mossy Olive Fortification
    pal["anodized_T"] = cm._make_armor_mat(
        "Earthy_Cat_T", "#34422C", "#546447", "#788565",
        metallic=0.12, rough_min=0.60, rough_max=0.80, bump_strength=0.18, pbr_role=None,
    )
    # W = Muted Oxide Crimson / Iron Oxide
    pal["anodized_W"] = cm._make_armor_mat(
        "Earthy_Cat_W", "#5C221A", "#9E4032", "#C95B4E",
        metallic=0.32, rough_min=0.42, rough_max=0.60, bump_strength=0.12, pbr_role=None,
    )

    # Restrained Warm Emissives (tagged is_emissive=True for Holdout pass!)
    pal["emissive_C"] = cm._make_emissive_mat("Earthy_Em_C", "#EBD296", strength=4.2)  # Warm brass beacon
    pal["emissive_K"] = cm._make_emissive_mat("Earthy_Em_K", "#E68B3A", strength=4.6)  # Lantern amber
    pal["emissive_V"] = cm._make_emissive_mat("Earthy_Em_V", "#91B3BE", strength=3.6)  # Soft slate-teal tick
    pal["emissive_M"] = cm._make_emissive_mat("Earthy_Em_M", "#F0C05A", strength=5.4)  # Forge hearth ember
    pal["emissive_T"] = cm._make_emissive_mat("Earthy_Em_T", "#6B9E68", strength=3.6)  # Sage status tick
    pal["emissive_W"] = cm._make_emissive_mat("Earthy_Em_W", "#C95B4E", strength=4.8)  # Oxide ember

    # ------------------------------------------------------------------
    # Earthy Diorama Terrain (Mossy Olive Plains, Stone Gray Hills, Slate Water)
    # ------------------------------------------------------------------
    pal["basalt_a"] = _make_earthy_ground_mat("Earthy_Plains_A", "#384630", "#4A583E", "#5D6B4E", noise_scale=7.0, bump_strength=0.14)
    pal["basalt_b"] = _make_earthy_ground_mat("Earthy_Plains_B", "#34422C", "#4D5C40", "#647254", noise_scale=6.2, bump_strength=0.16)
    pal["basalt_c"] = _make_earthy_ground_mat("Earthy_Plains_C", "#3D4B34", "#505E43", "#707D5F", noise_scale=7.8, bump_strength=0.15)
    pal["basalt_d"] = _make_earthy_ground_mat("Earthy_Plains_D", "#36442E", "#4A583E", "#5F6A4F", noise_scale=6.8, bump_strength=0.17)

    pal["rocky_a"] = _make_earthy_ground_mat("Earthy_Rocky_A", "#464E56", "#5E666E", "#7B838A", noise_scale=6.5, bump_strength=0.28, pbr_role="basalt_rock", rough=0.88)
    pal["rocky_b"] = _make_earthy_ground_mat("Earthy_Rocky_B", "#424A52", "#5A626A", "#767E85", noise_scale=7.2, bump_strength=0.30, pbr_role="basalt_rock", rough=0.88)
    pal["rocky_c"] = _make_earthy_ground_mat("Earthy_Rocky_C", "#4A525A", "#636B72", "#828A90", noise_scale=6.0, bump_strength=0.26, pbr_role="basalt_rock", rough=0.86)
    pal["rocky_d"] = _make_earthy_ground_mat("Earthy_Rocky_D", "#444C54", "#5D656D", "#788086", noise_scale=7.5, bump_strength=0.29, pbr_role="basalt_rock", rough=0.88)

    pal["basalt_bank"] = cm._make_armor_mat(
        "Earthy_ShoreBank", "#5E5648", "#8F7E64", "#B09F83",
        metallic=0.04, rough_min=0.78, rough_max=0.94,
        bump_strength=0.26, bevel_radius=0.02, wear_strength=0.55, pbr_role="basalt_rock",
    )
    pal["water_deep"] = cm._make_cyber_water_mat("Earthy_WaterDeep", "#1E2E3E", "#2C485B", roughness=0.22)
    pal["water_shallow"] = cm._make_cyber_water_mat("Earthy_WaterShallow", "#223C4D", "#3B6075", roughness=0.24)
    pal["water_foam"] = cm._make_cyber_water_mat("Earthy_WaterFoam", "#6B94A6", "#91B3BE", roughness=0.34)

    # ------------------------------------------------------------------
    # Diorama Trees, Timber & Props
    # ------------------------------------------------------------------
    pal["canopy_dark"] = cm._make_mineral_mat("Earthy_CanopyDark", "#242E20", "#34422C", metallic=0.0, roughness=0.86, bump_strength=0.28)
    pal["canopy_mid"] = cm._make_mineral_mat("Earthy_CanopyMid", "#34422C", "#4A583E", metallic=0.0, roughness=0.82, bump_strength=0.24)
    pal["canopy_bright"] = cm._make_mineral_mat("Earthy_CanopyBright", "#5D6B4E", "#8A9774", metallic=0.0, roughness=0.76, bump_strength=0.20)
    pal["trunk_bark"] = cm._make_mineral_mat("Earthy_TrunkBark", "#423024", "#5E4532", metallic=0.02, roughness=0.88, bump_strength=0.36)
    pal["wood_composite"] = cm._make_mineral_mat("Earthy_TimberLog", "#5E4532", "#8A694A", metallic=0.02, roughness=0.78, bump_strength=0.22)
    pal["wood_core"] = cm._make_mineral_mat("Earthy_TimberCore", "#9C7B5A", "#BA9A76", metallic=0.0, roughness=0.72, bump_strength=0.14)
    pal["prop_rock_mat"] = cm._make_armor_mat(
        "Earthy_PropRock", "#464E56", "#6B737B", "#9BA2A8",
        metallic=0.06, rough_min=0.72, rough_max=0.92,
        bump_strength=0.28, bevel_radius=0.02, wear_strength=0.60, pbr_role="basalt_rock",
    )
    pal["ingot_iron"] = cm._make_armor_mat(
        "Earthy_IngotIron", "#7B838A", "#B2B8BC", "#EAE5DA",
        metallic=0.84, rough_min=0.22, rough_max=0.36,
        bump_strength=0.05, bevel_radius=0.024, wear_strength=0.72, pbr_role=None,
    )

    # ------------------------------------------------------------------
    # ALL 19 Deposit Materials (12 Full-Bleed Beds + 7 Organic Clusters)
    # ------------------------------------------------------------------
    # 1. stone
    pal["vein_stone"] = _make_earthy_ground_mat("Earthy_Bed_Stone", "#464E56", "#5E666E", "#7B838A", noise_scale=9.0, bump_strength=0.26)
    pal["nug_stone_a"] = cm._make_mineral_mat("Earthy_NugStoneA", "#5E666E", "#7B838A", metallic=0.04, roughness=0.82, bump_strength=0.30)
    pal["nug_stone_b"] = cm._make_mineral_mat("Earthy_NugStoneB", "#7B838A", "#9BA2A8", metallic=0.06, roughness=0.76, bump_strength=0.26)

    # 2. iron_ore (slate iron + warm rust oxide)
    pal["vein_iron_ore"] = _make_earthy_ground_mat("Earthy_Bed_Iron", "#2F343A", "#464E56", "#5C3427", noise_scale=9.5, bump_strength=0.28)
    pal["nug_iron_steel"] = cm._make_mineral_mat("Earthy_NugIronSteel", "#5E666E", "#9BA2A8", metallic=0.72, roughness=0.36, bump_strength=0.26)
    pal["nug_iron_rust"] = cm._make_mineral_mat("Earthy_NugIronRust", "#5C3427", "#AD6B4B", metallic=0.35, roughness=0.58, bump_strength=0.30)

    # 3. copper_ore (weathered terracotta-copper + verdigris moss)
    pal["vein_copper_ore"] = _make_earthy_ground_mat("Earthy_Bed_Copper", "#324234", "#464E56", "#5C3427", noise_scale=9.0, bump_strength=0.26)
    pal["nug_copper_a"] = cm._make_mineral_mat("Earthy_NugCopperA", "#8A4E38", "#C88A65", metallic=0.80, roughness=0.30, bump_strength=0.24)
    pal["nug_copper_ox"] = cm._make_mineral_mat("Earthy_NugCopperOx", "#4A583E", "#6B9E68", metallic=0.18, roughness=0.66, bump_strength=0.26)

    # 4. coal (deep charcoal anthracite)
    pal["vein_coal"] = _make_earthy_ground_mat("Earthy_Bed_Coal", "#1B1E23", "#262A30", "#363B42", noise_scale=10.0, bump_strength=0.30)
    pal["nug_coal_a"] = cm._make_mineral_mat("Earthy_NugCoalA", "#121519", "#262A30", metallic=0.28, roughness=0.32, bump_strength=0.28)
    pal["nug_coal_b"] = cm._make_mineral_mat("Earthy_NugCoalB", "#262A30", "#464E56", metallic=0.34, roughness=0.36, bump_strength=0.26)

    # 5. clay (warm wet terracotta loam)
    pal["vein_clay"] = _make_earthy_ground_mat("Earthy_Bed_Clay", "#5C3427", "#8A4E38", "#AD6B4B", noise_scale=7.0, bump_strength=0.22, rough=0.72)
    pal["nug_clay_a"] = cm._make_mineral_mat("Earthy_NugClayA", "#8A4E38", "#AD6B4B", metallic=0.0, roughness=0.76, bump_strength=0.24)
    pal["nug_clay_b"] = cm._make_mineral_mat("Earthy_NugClayB", "#AD6B4B", "#C88A65", metallic=0.0, roughness=0.68, bump_strength=0.20)

    # 6. sand (warm parchment ochre ripples)
    pal["vein_sand"] = _make_earthy_ground_mat("Earthy_Bed_Sand", "#8F7E64", "#B09F83", "#CFC2A8", noise_scale=8.5, bump_strength=0.18, rough=0.92)
    pal["nug_sand_a"] = cm._make_mineral_mat("Earthy_NugSandA", "#B09F83", "#CFC2A8", metallic=0.0, roughness=0.90, bump_strength=0.18)
    pal["nug_sand_b"] = cm._make_mineral_mat("Earthy_NugSandB", "#CFC2A8", "#DEB86E", metallic=0.0, roughness=0.84, bump_strength=0.16)

    # 7. salt (crystalline pale parchment crust)
    pal["vein_salt"] = _make_earthy_ground_mat("Earthy_Bed_Salt", "#8F7E64", "#CFC2A8", "#EAE5DA", noise_scale=10.5, bump_strength=0.24, rough=0.62)
    pal["nug_salt_a"] = cm._make_mineral_mat("Earthy_NugSaltA", "#CFC2A8", "#EAE5DA", metallic=0.06, roughness=0.42, bump_strength=0.20)
    pal["nug_salt_b"] = cm._make_mineral_mat("Earthy_NugSaltB", "#91B3BE", "#EAE5DA", metallic=0.08, roughness=0.36, bump_strength=0.18)

    # 8. sulfur (muted ochre-sulfur crystals)
    pal["vein_sulfur"] = _make_earthy_ground_mat("Earthy_Bed_Sulfur", "#423217", "#6D5224", "#94913B", noise_scale=9.5, bump_strength=0.26)
    pal["nug_sulfur_a"] = cm._make_mineral_mat("Earthy_NugSulfurA", "#94913B", "#C4B84D", metallic=0.08, roughness=0.48, bump_strength=0.24)
    pal["nug_sulfur_b"] = cm._make_mineral_mat("Earthy_NugSulfurB", "#C4B84D", "#F0C05A", metallic=0.12, roughness=0.42, bump_strength=0.20)

    # 9. lead_ore (heavy dark blue-slate galena cubes)
    pal["vein_lead_ore"] = _make_earthy_ground_mat("Earthy_Bed_Lead", "#1E2E3E", "#2F343A", "#464E56", noise_scale=9.5, bump_strength=0.26)
    pal["nug_lead_a"] = cm._make_mineral_mat("Earthy_NugLeadA", "#223C4D", "#464E56", metallic=0.68, roughness=0.38, bump_strength=0.24)
    pal["nug_lead_b"] = cm._make_mineral_mat("Earthy_NugLeadB", "#365569", "#7B838A", metallic=0.76, roughness=0.30, bump_strength=0.22)

    # 10. tin_ore (cool pale stone-tin cassiterite pebbles)
    pal["vein_tin_ore"] = _make_earthy_ground_mat("Earthy_Bed_Tin", "#464E56", "#5E666E", "#7B838A", noise_scale=9.0, bump_strength=0.24)
    pal["nug_tin_a"] = cm._make_mineral_mat("Earthy_NugTinA", "#9BA2A8", "#BABDBB", metallic=0.62, roughness=0.34, bump_strength=0.20)
    pal["nug_tin_b"] = cm._make_mineral_mat("Earthy_NugTinB", "#BABDBB", "#EAE5DA", metallic=0.72, roughness=0.28, bump_strength=0.18)

    # 11. limestone (layered warm parchment-chalk strata)
    pal["vein_limestone"] = _make_earthy_ground_mat("Earthy_Bed_Limestone", "#6F624E", "#8F7E64", "#B09F83", noise_scale=7.5, bump_strength=0.24, rough=0.86)
    pal["nug_limestone_a"] = cm._make_mineral_mat("Earthy_NugLimeA", "#B09F83", "#CFC2A8", metallic=0.0, roughness=0.84, bump_strength=0.24)
    pal["nug_limestone_b"] = cm._make_mineral_mat("Earthy_NugLimeB", "#CFC2A8", "#EAE5DA", metallic=0.0, roughness=0.78, bump_strength=0.22)

    # 12. ice (deep slate-blue & frosty mist prisms)
    pal["vein_ice"] = _make_earthy_ground_mat("Earthy_Bed_Ice", "#223C4D", "#4B758A", "#6B94A6", noise_scale=7.0, bump_strength=0.20, rough=0.24)
    pal["nug_ice_a"] = cm._make_mineral_mat("Earthy_NugIceA", "#6B94A6", "#91B3BE", metallic=0.14, roughness=0.16, bump_strength=0.18)
    pal["nug_ice_b"] = cm._make_mineral_mat("Earthy_NugIceB", "#91B3BE", "#EAE5DA", metallic=0.18, roughness=0.12, bump_strength=0.14)

    # 7 Organic / Liquid / Gas Cluster Materials
    pal["plant_dark"] = cm._make_mineral_mat("Earthy_PlantDark", "#324234", "#4D6644", metallic=0.0, roughness=0.82, bump_strength=0.22)
    pal["plant_bright"] = cm._make_mineral_mat("Earthy_PlantBright", "#4D6644", "#6B9E68", metallic=0.0, roughness=0.76, bump_strength=0.18)
    pal["resin_amber"] = cm._make_mineral_mat("Earthy_ResinAmber", "#9B7534", "#E68B3A", metallic=0.18, roughness=0.24, bump_strength=0.14)
    pal["resin_hi"] = cm._make_mineral_mat("Earthy_ResinHi", "#DEB86E", "#F0C05A", metallic=0.22, roughness=0.18, bump_strength=0.10)
    pal["seeds_pod"] = cm._make_mineral_mat("Earthy_SeedsPod", "#8F7E64", "#C4B84D", metallic=0.02, roughness=0.72, bump_strength=0.20)
    pal["seeds_hi"] = cm._make_mineral_mat("Earthy_SeedsHi", "#C69B53", "#DEB86E", metallic=0.02, roughness=0.66, bump_strength=0.16)
    pal["algae_dark"] = cm._make_mineral_mat("Earthy_AlgaeDark", "#223C4D", "#324234", metallic=0.04, roughness=0.60, bump_strength=0.22)
    pal["algae_bright"] = cm._make_mineral_mat("Earthy_AlgaeBright", "#4D6644", "#6B9E68", metallic=0.06, roughness=0.48, bump_strength=0.18)
    pal["oil_tar"] = cm._make_mineral_mat("Earthy_OilTar", "#121519", "#1E2E3E", metallic=0.22, roughness=0.10, bump_strength=0.16)
    pal["oil_rim"] = cm._make_mineral_mat("Earthy_OilRim", "#262A30", "#423024", metallic=0.10, roughness=0.62, bump_strength=0.28)
    pal["gas_vent"] = cm._make_mineral_mat("Earthy_GasVent", "#363B42", "#5E666E", metallic=0.10, roughness=0.78, bump_strength=0.30)
    pal["gas_mist"] = cm._make_mineral_mat("Earthy_GasMist", "#6B94A6", "#91B3BE", metallic=0.04, roughness=0.60, bump_strength=0.14)

    # Aliases used by hero_buildings.build_deposit(icon_mode=True)
    pal["ore_stone_host"] = pal["nug_stone_a"]
    pal["ore_stone_crystal"] = pal["nug_stone_b"]
    pal["ore_iron_host"] = pal["nug_iron_steel"]
    pal["ore_iron_vein"] = pal["nug_iron_rust"]
    pal["ore_copper_host"] = pal["nug_copper_ox"]
    pal["ore_copper_vein"] = pal["nug_copper_a"]
    pal["ore_coal"] = pal["nug_coal_a"]

    pal["holdout"] = cm._make_holdout_mat()
    return pal
