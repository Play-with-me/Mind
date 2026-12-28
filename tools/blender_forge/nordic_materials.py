"""
Nordic Slate & Copper Clockwork Blender Material Library (v6.0).
Crisp 4-tier Nordic Slate (#27303A -> #4E5B69 -> #82919E -> #C8D4DC) + Brushed Copper (#C87654/#E8A080)
+ Aged Patina (#4E8E87/#83C2BA) + Furnace Amber (#EB9C49/#F5C270) + North Sea Blue (#4A8CAD/#86C3DE)
+ Arctic Mineral (#7E87BA/#B0B8E3), zero noisy stipple, zero Mindustry Serpulo overlap.
"""
from __future__ import annotations

import math
import bpy
import cyber_materials as cm


def _make_clean_mat(
    name: str,
    base_hex: str,
    edge_hex: str | None = None,
    *,
    metallic: float = 0.25,
    roughness: float = 0.45,
    bevel_radius: float = 0.022,
    wear_strength: float = 0.55,
) -> bpy.types.Material:
    mat, nt, bsdf, _ = cm._new_mat(name)
    if bsdf is None or len(nt.nodes) > 4:
        return mat

    base_col = cm.hex_rgba(base_hex)
    if edge_hex is not None and wear_strength > 0.0:
        val_node = nt.nodes.new("ShaderNodeRGB")
        val_node.outputs["Color"].default_value = base_col
        edge_sock, _, bevel_norm = cm._add_edge_wear_mix(
            nt,
            val_node.outputs["Color"],
            edge_hex,
            bevel_radius=bevel_radius,
            strength=wear_strength,
        )
        nt.links.new(edge_sock, bsdf.inputs["Base Color"])
        nt.links.new(bevel_norm, bsdf.inputs["Normal"])
    else:
        bsdf.inputs["Base Color"].default_value = base_col

    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def _make_nordic_glass_mat(name: str, col_hex: str = "#2B5B75") -> bpy.types.Material:
    mat, nt, bsdf, _ = cm._new_mat(name)
    if bsdf is None or len(nt.nodes) > 4:
        return mat
    bsdf.inputs["Base Color"].default_value = cm.hex_rgba(col_hex)
    bsdf.inputs["Metallic"].default_value = 0.15
    bsdf.inputs["Roughness"].default_value = 0.12
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.75
        bsdf.inputs["Coat Roughness"].default_value = 0.06
    return mat


def _make_nordic_hazard_mat() -> bpy.types.Material:
    mat, nt, bsdf, _ = cm._new_mat("Nordic_Hazard")
    if bsdf is None or len(nt.nodes) > 4:
        return mat
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.inputs["Rotation"].default_value = (0.0, 0.0, math.radians(45.0))
    nt.links.new(tc.outputs["Object"], mapping.inputs["Vector"])
    wave = nt.nodes.new("ShaderNodeTexWave")
    wave.wave_type = "BANDS"
    wave.bands_direction = "X"
    wave.inputs["Scale"].default_value = 7.0
    wave.inputs["Distortion"].default_value = 0.0
    nt.links.new(mapping.outputs["Vector"], wave.inputs["Vector"])
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    ramp.color_ramp.elements[0].position = 0.0
    ramp.color_ramp.elements[0].color = cm.hex_rgba("#27303A")
    ramp.color_ramp.elements[1].position = 0.50
    ramp.color_ramp.elements[1].color = cm.hex_rgba("#C87654")
    nt.links.new(wave.outputs["Fac"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Metallic"].default_value = 0.30
    bsdf.inputs["Roughness"].default_value = 0.42
    return mat


def get_nordic_palette() -> dict[str, bpy.types.Material]:
    pal: dict[str, bpy.types.Material] = {}

    # 4 Brightness Tiers of Nordic Slate (plus NW edge highlights)
    pal["slate_1"] = _make_clean_mat("Nordic_Slate_1", "#27303A", "#4E5B69", metallic=0.35, roughness=0.55, wear_strength=0.35)
    pal["slate_2"] = _make_clean_mat("Nordic_Slate_2", "#4E5B69", "#82919E", metallic=0.32, roughness=0.48, wear_strength=0.45)
    pal["slate_3"] = _make_clean_mat("Nordic_Slate_3", "#82919E", "#C8D4DC", metallic=0.25, roughness=0.42, wear_strength=0.50)
    pal["slate_4"] = _make_clean_mat("Nordic_Slate_4", "#C8D4DC", "#E2ECF2", metallic=0.18, roughness=0.36, wear_strength=0.55)

    # Brushed Copper & Aged Patina
    pal["copper_dark"] = _make_clean_mat("Nordic_Copper_Dark", "#8A4C34", "#C87654", metallic=0.72, roughness=0.34, wear_strength=0.55)
    pal["copper"] = _make_clean_mat("Nordic_Copper", "#C87654", "#E8A080", metallic=0.78, roughness=0.28, wear_strength=0.60)
    pal["copper_hi"] = _make_clean_mat("Nordic_Copper_Hi", "#E8A080", "#F2BFA6", metallic=0.82, roughness=0.24, wear_strength=0.45)

    pal["patina_dark"] = _make_clean_mat("Nordic_Patina_Dark", "#2D5954", "#4E8E87", metallic=0.22, roughness=0.52, wear_strength=0.45)
    pal["patina"] = _make_clean_mat("Nordic_Patina", "#4E8E87", "#83C2BA", metallic=0.20, roughness=0.44, wear_strength=0.50)
    pal["patina_hi"] = _make_clean_mat("Nordic_Patina_Hi", "#83C2BA", "#C8D4DC", metallic=0.15, roughness=0.38, wear_strength=0.40)

    # Functional Accents (Furnace Amber, North Sea Blue, Arctic Mineral, Timber)
    pal["amber"] = _make_clean_mat("Nordic_Amber", "#EB9C49", "#F5C270", metallic=0.10, roughness=0.35, wear_strength=0.40)
    pal["blue_deep"] = _make_nordic_glass_mat("Nordic_Blue_Deep", "#1E4054")
    pal["blue_glass"] = _make_nordic_glass_mat("Nordic_Blue_Glass", "#4A8CAD")
    pal["blue_hi"] = _make_clean_mat("Nordic_Blue_Hi", "#86C3DE", "#E2ECF2", metallic=0.10, roughness=0.28, wear_strength=0.30)
    pal["arctic_violet"] = _make_clean_mat("Nordic_Arctic", "#7E87BA", "#B0B8E3", metallic=0.25, roughness=0.38, wear_strength=0.45)
    pal["timber"] = _make_clean_mat("Nordic_Timber", "#563F30", "#755742", metallic=0.02, roughness=0.72, wear_strength=0.30)
    pal["timber_dark"] = _make_clean_mat("Nordic_Timber_Dark", "#382920", "#563F30", metallic=0.02, roughness=0.78, wear_strength=0.25)
    pal["hazard_nordic"] = _make_nordic_hazard_mat()

    # Compatibility aliases for existing kitbash / deposit / icon builders
    pal["carbon_hex"] = pal["slate_1"]
    pal["gunmetal_dark"] = pal["slate_2"]
    pal["armor_slate"] = pal["slate_3"]
    pal["titanium_ceramic"] = pal["slate_4"]
    pal["machined_chrome"] = pal["copper"]
    pal["copper_busbar"] = pal["copper"]
    pal["dark_glass"] = pal["blue_deep"]
    pal["hazard_cyber"] = pal["hazard_nordic"]

    pal["t0_timber"] = pal["timber"]
    pal["t0_timber_dark"] = pal["timber_dark"]
    pal["t0_stone"] = pal["slate_3"]
    pal["t1_brick"] = pal["copper_dark"]
    pal["t1_brick_hi"] = pal["copper"]
    pal["t1_steel"] = pal["slate_2"]
    pal["t1_copper"] = pal["copper"]
    pal["t2_concrete"] = pal["slate_3"]
    pal["t2_steel"] = pal["slate_1"]
    pal["t2_brass"] = pal["copper_hi"]
    pal["t3_titan"] = pal["slate_2"]
    pal["t3_silver"] = pal["slate_4"]
    pal["t3_coolant_glass"] = pal["blue_glass"]

    pal["anodized_C"] = pal["patina"]
    pal["anodized_K"] = pal["copper"]
    pal["anodized_M"] = pal["amber"]
    pal["anodized_V"] = pal["patina"]
    pal["anodized_T"] = pal["patina_hi"]
    pal["anodized_W"] = pal["copper_dark"]
    pal["anodized_R"] = pal["blue_glass"]
    pal["anodized_D"] = pal["amber"]

    # Mineral & Organic Icon / Deposit / Unit Compatibility Materials (v6.0)
    pal["obsidian_chitin"] = pal["slate_1"]
    pal["ore_stone"] = pal["slate_3"]
    pal["ore_stone_host"] = pal["slate_2"]
    pal["ore_stone_crystal"] = pal["slate_4"]
    pal["ore_iron"] = pal["copper_dark"]
    pal["ore_iron_host"] = pal["slate_2"]
    pal["ore_iron_vein"] = pal["copper"]
    pal["ore_copper"] = pal["copper"]
    pal["ore_copper_host"] = pal["patina_dark"]
    pal["ore_copper_vein"] = pal["copper_hi"]
    pal["ore_coal"] = pal["slate_1"]
    pal["wood_bark"] = pal["timber"]
    pal["wood_heart"] = pal["timber_dark"]
    pal["wood_plank"] = _make_clean_mat("Nordic_Wood_Plank", "#96745A", "#C87654", metallic=0.02, roughness=0.68, wear_strength=0.3)
    pal["wood_core"] = pal["timber"]
    pal["wood_end"] = _make_clean_mat("Nordic_Wood_End", "#755742", "#96745A", metallic=0.02, roughness=0.70, wear_strength=0.25)
    pal["wood_composite"] = pal["timber"]
    pal["trunk_bark"] = pal["timber_dark"]
    pal["water_shallow"] = pal["blue_glass"]
    pal["water_deep"] = pal["blue_deep"]
    pal["water_foam"] = pal["blue_hi"]
    pal["algae_bright"] = pal["patina_hi"]
    pal["algae_dark"] = pal["patina_dark"]
    pal["resin_amber"] = pal["amber"]
    pal["resin_hi"] = _make_clean_mat("Nordic_Amber_Hi", "#F5C270", None, metallic=0.05, roughness=0.28, wear_strength=0.0)

    # Foliage, Organic, Oil & Gas Materials (Nordic hues)
    pal["canopy_dark"] = _make_clean_mat("Nordic_Canopy_Dark", "#3C5456", "#4B6359", metallic=0.02, roughness=0.72, wear_strength=0.25)
    pal["canopy_mid"] = _make_clean_mat("Nordic_Canopy_Mid", "#4B6359", "#6D837A", metallic=0.02, roughness=0.65, wear_strength=0.30)
    pal["canopy_bright"] = _make_clean_mat("Nordic_Canopy_Bright", "#7A9188", "#899F96", metallic=0.02, roughness=0.58, wear_strength=0.30)
    pal["plant_dark"] = pal["canopy_dark"]
    pal["plant_bright"] = pal["patina_hi"]
    pal["prop_rock_mat"] = _make_clean_mat("Nordic_Prop_Rock", "#5D6E7C", "#99A9B5", metallic=0.12, roughness=0.62, wear_strength=0.45)
    pal["oil_tar"] = _make_clean_mat("Nordic_Oil_Tar", "#1A2129", "#27303A", metallic=0.15, roughness=0.20, wear_strength=0.35)
    pal["oil_rim"] = _make_clean_mat("Nordic_Oil_Rim", "#4E5B69", "#82919E", metallic=0.25, roughness=0.30, wear_strength=0.35)
    pal["gas_vent"] = pal["patina_dark"]
    pal["gas_mist"] = pal["patina_hi"]
    pal["seeds_pod"] = pal["timber"]
    pal["seeds_hi"] = _make_clean_mat("Nordic_Seeds_Hi", "#EB9C49", "#F5C270", metallic=0.05, roughness=0.45, wear_strength=0.30)

    # Mineral Nugget & Vein Beds
    pal["nug_stone_a"] = pal["slate_3"]
    pal["nug_stone_b"] = pal["slate_2"]
    pal["nug_iron_steel"] = pal["slate_2"]
    pal["nug_iron_rust"] = pal["copper_dark"]
    pal["nug_copper_a"] = pal["copper"]
    pal["nug_copper_ox"] = pal["patina"]
    pal["nug_coal_a"] = pal["slate_1"]
    pal["nug_coal_b"] = pal["slate_2"]
    pal["nug_clay_a"] = pal["copper_dark"]
    pal["nug_clay_b"] = pal["timber"]
    pal["nug_sand_a"] = _make_clean_mat("Nordic_Sand_A", "#B9B8AC", "#CDCBC0", metallic=0.02, roughness=0.72, wear_strength=0.25)
    pal["nug_sand_b"] = _make_clean_mat("Nordic_Sand_B", "#CDCBC0", "#D8D6CC", metallic=0.02, roughness=0.70, wear_strength=0.25)
    pal["nug_salt_a"] = pal["slate_4"]
    pal["nug_salt_b"] = _make_clean_mat("Nordic_Salt_B", "#E2ECF2", None, metallic=0.05, roughness=0.35, wear_strength=0.0)
    pal["nug_sulfur_a"] = pal["amber"]
    pal["nug_sulfur_b"] = pal["resin_hi"]
    pal["nug_lead_a"] = pal["slate_2"]
    pal["nug_lead_b"] = pal["arctic_violet"]
    pal["nug_tin_a"] = pal["slate_3"]
    pal["nug_tin_b"] = pal["slate_4"]
    pal["nug_limestone_a"] = _make_clean_mat("Nordic_Lime_A", "#A3A296", "#CDCBC0", metallic=0.05, roughness=0.65, wear_strength=0.35)
    pal["nug_limestone_b"] = pal["slate_3"]
    pal["nug_ice_a"] = pal["blue_glass"]
    pal["nug_ice_b"] = pal["blue_hi"]

    for mk in (
        "stone", "iron_ore", "copper_ore", "coal", "clay", "sand",
        "salt", "sulfur", "lead_ore", "tin_ore", "limestone", "ice",
    ):
        pal[f"vein_{mk}"] = pal["slate_1"]

    # Anodized & Hull Category Aliases
    pal["anodized_D"] = pal["blue_glass"]
    pal["anodized_R"] = pal["patina_hi"]
    pal["anodized_W"] = _make_clean_mat("Nordic_Crimson", "#C85E54", "#EE9287", metallic=0.35, roughness=0.38, wear_strength=0.45)
    pal["hull_C"] = pal["slate_3"]
    pal["hull_K"] = pal["slate_2"]
    pal["hull_M"] = pal["slate_3"]
    pal["hull_V"] = pal["slate_3"]
    pal["hull_W"] = pal["slate_2"]

    # Legacy Metal / Material Aliases (for render_earthy_ed07* / ed08 compatibility)
    pal["brass"] = pal["copper_hi"]
    pal["brick_kiln"] = pal["copper_dark"]
    pal["coal_rock"] = pal["slate_1"]
    pal["concrete"] = pal["slate_3"]
    pal["concrete_dark"] = pal["slate_2"]
    pal["copper_patina"] = pal["patina"]
    pal["copper_vein"] = pal["copper"]
    pal["ingot_iron"] = pal["slate_4"]
    pal["iron_host"] = pal["slate_2"]
    pal["iron_ingot"] = pal["slate_4"]
    pal["iron_vein"] = pal["copper_hi"]
    pal["metal_carbide"] = pal["slate_1"]
    pal["metal_chrome"] = pal["slate_4"]
    pal["metal_gunmetal"] = pal["slate_2"]
    pal["metal_machined"] = pal["slate_3"]
    pal["steel_dark"] = pal["slate_1"]
    pal["steel_slate"] = pal["slate_2"]
    pal["steel_light"] = pal["slate_3"]
    pal["steel_white"] = pal["slate_4"]
    pal["stone_rock"] = pal["slate_3"]
    pal["rubber"] = pal["slate_1"]
    pal["hazard_fine"] = pal["hazard_nordic"]
    pal["basalt_a"] = pal["slate_1"]
    pal["basalt_b"] = pal["slate_2"]
    pal["basalt_c"] = pal["slate_2"]
    pal["basalt_d"] = pal["slate_3"]
    pal["basalt_bank"] = pal["slate_2"]
    pal["rocky_a"] = pal["slate_2"]
    pal["rocky_b"] = pal["slate_3"]
    pal["rocky_c"] = pal["slate_3"]
    pal["rocky_d"] = pal["slate_4"]

    # Restrained Emissives (tagged is_emissive=True for Holdout pass, zero Serpulo overlap)
    pal["emissive_C"] = cm._make_emissive_mat("Nordic_Em_Patina", "#83C2BA", strength=4.2)
    pal["emissive_K"] = cm._make_emissive_mat("Nordic_Em_CopperAmber", "#EB9C49", strength=4.2)
    pal["emissive_M"] = cm._make_emissive_mat("Nordic_Em_Furnace", "#F5C270", strength=4.8)
    pal["emissive_V"] = cm._make_emissive_mat("Nordic_Em_Blue", "#86C3DE", strength=3.8)
    pal["emissive_T"] = cm._make_emissive_mat("Nordic_Em_PatinaHi", "#83C2BA", strength=3.8)
    pal["emissive_W"] = cm._make_emissive_mat("Nordic_Em_Crimson", "#C85E54", strength=4.6)
    pal["emissive_amber"] = cm._make_emissive_mat("Nordic_Em_Amber", "#EB9C49", strength=4.5)
    pal["emissive_coolant"] = cm._make_emissive_mat("Nordic_Em_Coolant", "#86C3DE", strength=4.2)
    pal["emissive_crimson"] = cm._make_emissive_mat("Nordic_Em_Hazard", "#C85E54", strength=4.5)
    pal["emissive_sage"] = cm._make_emissive_mat("Nordic_Em_PatinaSage", "#83C2BA", strength=4.0)
    pal["emissive_brass"] = cm._make_emissive_mat("Nordic_Em_CopperHi", "#E8A080", strength=4.2)
    pal["em_amber"] = pal["emissive_amber"]
    pal["em_cyan"] = pal["emissive_coolant"]
    pal["em_cyan_line"] = pal["emissive_V"]
    pal["em_forge"] = pal["emissive_M"]
    pal["em_red"] = pal["emissive_crimson"]

    pal["holdout"] = cm._make_holdout_mat()
    return pal
