#!/usr/bin/env python3
"""Visual Asset & Pixel Art Quality Validator for MInd (Dept 6 · QA & Verification).

Usage:
    python tests/validate_visuals.py --scope art_lock_earthy
    python tests/validate_visuals.py --scope gate0_jx128
    python tests/validate_visuals.py --scope gate0_sharp
    python tests/validate_visuals.py --scope gate0_cyber
    python tests/validate_visuals.py --scope gate0
    python tests/validate_visuals.py --scope wave1
    python tests/validate_visuals.py --scope buildings
    python tests/validate_visuals.py --scope all
"""

from __future__ import annotations

import argparse
from collections import Counter, deque
import hashlib
import json
import math
from pathlib import Path
import re
import sys
from typing import Any
import wave

from PIL import Image, ImageFilter


ROOT_DIR = Path(__file__).resolve().parent.parent
ASSETS_DIR = ROOT_DIR / "assets"
MANIFEST_PATH = ASSETS_DIR / "MANIFEST.json"
MAX_ASSETS_TOTAL_MB = 45.0

REQUIRED_FONTS = [
    "BeVietnamPro-Regular.ttf",
    "BeVietnamPro-SemiBold.ttf",
    "BeVietnamPro-Bold.ttf",
    "JetBrainsMono-Medium.ttf",
]
TTF_MAGICS = (
    b"\x00\x01\x00\x00",
    b"OTTO",
    b"true",
    b"typ1",
)

GATE0_HD_BUILDINGS: dict[str, tuple[int, int]] = {
    "C1": (320, 320),
    "K1": (128, 128),
    "V1": (64, 64),
    "M1": (128, 128),
    "T1b": (64, 64),
    "W1": (64, 64),
}
GATE0_HD_OVERLAYS: list[tuple[str, tuple[int, int], bool]] = [
    ("assets/sprites/buildings/C1_top.png", (320, 320), True),
    ("assets/sprites/buildings/K1_top.png", (128, 128), True),
    ("assets/sprites/buildings/W1_turret.png", (40, 40), True),
    ("assets/sprites/buildings/M1_active.png", (128, 128), True),
    ("assets/sprites/buildings/C1_emissive.png", (320, 320), False),
    ("assets/sprites/buildings/K1_emissive.png", (128, 128), False),
    ("assets/sprites/buildings/M1_emissive.png", (128, 128), False),
    ("assets/sprites/buildings/W1_emissive.png", (64, 64), False),
]
GATE0_HD_UNITS: list[tuple[str, tuple[int, int], bool]] = [
    ("assets/sprites/units/player_drone.png", (44, 44), True),
    ("assets/sprites/units/player_drone_emissive.png", (44, 44), False),
]
GATE0_HD_TILES: list[tuple[str, tuple[int, int], bool]] = [
    ("assets/tiles/biome_plains_forest_a.png", (64, 64), True),
    ("assets/tiles/biome_plains_forest_b.png", (64, 64), True),
    ("assets/tiles/biome_plains_forest_c.png", (64, 64), True),
    ("assets/tiles/biome_plains_forest_d.png", (64, 64), True),
    ("assets/tiles/water_deep.png", (64, 64), True),
    ("assets/tiles/water_shore_n.png", (64, 64), True),
    ("assets/tiles/water_shore_e.png", (64, 64), True),
    ("assets/tiles/water_shore_s.png", (64, 64), True),
    ("assets/tiles/water_shore_w.png", (64, 64), True),
    ("assets/tiles/deposit_stone.png", (64, 64), True),
    ("assets/tiles/deposit_iron_ore.png", (64, 64), True),
    ("assets/tiles/deposit_copper_ore.png", (64, 64), True),
    ("assets/tiles/deposit_coal.png", (64, 64), True),
    ("assets/tiles/deposit_wood.png", (64, 64), True),
]
GATE0_HD_BUILDING_ICONS = ("C1", "K1", "V1", "M1", "T1b", "W1")
GATE0_HD_RESOURCES = ("stone", "iron_ore", "copper_ore", "coal", "wood", "iron_ingot")
GATE0_HD_BGM_OGG = "assets/audio/bgm/bgm_industrial_calm.ogg"
GATE0_HD_SFX_WAVS = (
    "assets/audio/sfx/ui_click.wav",
    "assets/audio/sfx/build_place.wav",
    "assets/audio/sfx/drill_hum_loop.wav",
    "assets/audio/sfx/turret_w1_fire.wav",
    "assets/audio/sfx/enemy_death_small.wav",
)

GATE0_CYBER_MAX_EMISSIVE_PCT = 5.5
GATE0_SHARP_MAX_EMISSIVE_PCT = 5.0
GATE0_JX128_MAX_EMISSIVE_PCT = 5.0
GATE0_JX128_DIFFUSE_ASSETS: list[tuple[str, tuple[int, int], bool, bool, int]] = [
    # Core, Drill, Smelter, Turret, Drone (4x POT)
    ("assets/sprites/buildings/C1_idle.png", (640, 640), True, False, 24),
    ("assets/sprites/buildings/C1_top.png", (640, 640), True, False, 24),
    ("assets/sprites/buildings/K1_idle.png", (256, 256), True, False, 24),
    ("assets/sprites/buildings/K1_top.png", (256, 256), True, False, 24),
    ("assets/sprites/buildings/M1_idle.png", (256, 256), True, False, 24),
    ("assets/sprites/buildings/M1_active.png", (256, 256), True, False, 24),
    ("assets/sprites/buildings/W1_idle.png", (128, 128), True, False, 24),
    ("assets/sprites/buildings/W1_turret.png", (80, 80), True, False, 24),
    ("assets/sprites/units/player_drone.png", (88, 88), True, False, 24),
    # V1 6 shapes + dock + 6x 8-frame strips (1024x128)
    ("assets/sprites/buildings/V1_idle.png", (128, 128), True, False, 24),
    ("assets/sprites/buildings/V1_bend_l.png", (128, 128), True, False, 24),
    ("assets/sprites/buildings/V1_bend_r.png", (128, 128), True, False, 24),
    ("assets/sprites/buildings/V1_t_l.png", (128, 128), True, False, 24),
    ("assets/sprites/buildings/V1_t_r.png", (128, 128), True, False, 24),
    ("assets/sprites/buildings/V1_cross.png", (128, 128), True, False, 24),
    ("assets/sprites/buildings/V1_dock.png", (128, 128), True, False, 24),
    ("assets/sprites/buildings/V1_tread_straight.png", (1024, 128), True, False, 16),
    ("assets/sprites/buildings/V1_tread_bend_l.png", (1024, 128), True, False, 16),
    ("assets/sprites/buildings/V1_tread_bend_r.png", (1024, 128), True, False, 16),
    ("assets/sprites/buildings/V1_tread_t_l.png", (1024, 128), True, False, 16),
    ("assets/sprites/buildings/V1_tread_t_r.png", (1024, 128), True, False, 16),
    ("assets/sprites/buildings/V1_tread_cross.png", (1024, 128), True, False, 16),
    # V4..V7, V8b 6 shapes, V9
    ("assets/sprites/buildings/V4_idle.png", (128, 128), True, False, 24),
    ("assets/sprites/buildings/V5_idle.png", (128, 128), True, False, 24),
    ("assets/sprites/buildings/V6_idle.png", (128, 128), True, False, 24),
    ("assets/sprites/buildings/V7_idle.png", (128, 128), True, False, 24),
    ("assets/sprites/buildings/V8b_idle.png", (128, 128), True, False, 24),
    ("assets/sprites/buildings/V8b_bend_l.png", (128, 128), True, False, 24),
    ("assets/sprites/buildings/V8b_bend_r.png", (128, 128), True, False, 24),
    ("assets/sprites/buildings/V8b_t_l.png", (128, 128), True, False, 24),
    ("assets/sprites/buildings/V8b_t_r.png", (128, 128), True, False, 24),
    ("assets/sprites/buildings/V8b_cross.png", (128, 128), True, False, 24),
    ("assets/sprites/buildings/V9_idle.png", (128, 128), True, False, 24),
    # 4x4 Connected Atlases (512x512)
    ("assets/sprites/buildings/T1b_atlas.png", (512, 512), True, False, 24),
    ("assets/tiles/gravel_road_atlas.png", (512, 512), True, False, 24),
    # Biomes, Water, Deposits & Props (128x128)
    ("assets/tiles/biome_plains_forest_a.png", (128, 128), True, False, 24),
    ("assets/tiles/biome_plains_forest_b.png", (128, 128), True, False, 24),
    ("assets/tiles/biome_plains_forest_c.png", (128, 128), True, False, 24),
    ("assets/tiles/biome_plains_forest_d.png", (128, 128), True, False, 24),
    ("assets/tiles/biome_rocky_hills_a.png", (128, 128), True, False, 24),
    ("assets/tiles/biome_rocky_hills_b.png", (128, 128), True, False, 24),
    ("assets/tiles/biome_rocky_hills_c.png", (128, 128), True, False, 24),
    ("assets/tiles/biome_rocky_hills_d.png", (128, 128), True, False, 24),
    ("assets/tiles/water_deep.png", (128, 128), True, False, 24),
    ("assets/tiles/water_shore_n.png", (128, 128), True, False, 24),
    ("assets/tiles/water_shore_e.png", (128, 128), True, False, 24),
    ("assets/tiles/water_shore_s.png", (128, 128), True, False, 24),
    ("assets/tiles/water_shore_w.png", (128, 128), True, False, 24),
    ("assets/tiles/deposit_stone.png", (128, 128), True, False, 24),
    ("assets/tiles/deposit_iron_ore.png", (128, 128), True, False, 24),
    ("assets/tiles/deposit_copper_ore.png", (128, 128), True, False, 24),
    ("assets/tiles/deposit_coal.png", (128, 128), True, False, 24),
    ("assets/tiles/deposit_wood.png", (128, 128), True, True, 24),
    ("assets/tiles/prop_tree_a.png", (128, 128), True, False, 24),
    ("assets/tiles/prop_tree_b.png", (128, 128), True, False, 24),
    ("assets/tiles/prop_rock_a.png", (128, 128), True, False, 24),
]
GATE0_JX128_EMISSIVES: list[tuple[str, tuple[int, int]]] = [
    ("assets/sprites/buildings/C1_emissive.png", (640, 640)),
    ("assets/sprites/buildings/K1_emissive.png", (256, 256)),
    ("assets/sprites/buildings/M1_emissive.png", (256, 256)),
    ("assets/sprites/buildings/W1_emissive.png", (128, 128)),
    ("assets/sprites/units/player_drone_emissive.png", (88, 88)),
    ("assets/sprites/buildings/V1_emissive.png", (128, 128)),
    ("assets/sprites/buildings/V1_bend_l_emissive.png", (128, 128)),
    ("assets/sprites/buildings/V1_bend_r_emissive.png", (128, 128)),
    ("assets/sprites/buildings/V1_t_l_emissive.png", (128, 128)),
    ("assets/sprites/buildings/V1_t_r_emissive.png", (128, 128)),
    ("assets/sprites/buildings/V1_cross_emissive.png", (128, 128)),
    ("assets/sprites/buildings/V1_dock_emissive.png", (128, 128)),
    ("assets/sprites/buildings/V4_emissive.png", (128, 128)),
    ("assets/sprites/buildings/V5_emissive.png", (128, 128)),
    ("assets/sprites/buildings/V6_emissive.png", (128, 128)),
    ("assets/sprites/buildings/V7_emissive.png", (128, 128)),
    ("assets/sprites/buildings/V9_emissive.png", (128, 128)),
]
GATE0_SHARP_EXTRA_ASSETS: list[tuple[str, tuple[int, int], bool, bool]] = [
    ("assets/sprites/buildings/V1_tread.png", (64, 64), True, False),
    ("assets/tiles/biome_rocky_hills_a.png", (64, 64), True, False),
    ("assets/tiles/biome_rocky_hills_b.png", (64, 64), True, False),
    ("assets/tiles/biome_rocky_hills_c.png", (64, 64), True, False),
    ("assets/tiles/biome_rocky_hills_d.png", (64, 64), True, False),
    ("assets/tiles/prop_tree_a.png", (64, 64), True, False),
    ("assets/tiles/prop_tree_b.png", (64, 64), True, False),
    ("assets/tiles/prop_rock_a.png", (64, 64), True, False),
]
GATE0_SHARP_OPAQUE_VEINS: tuple[str, ...] = (
    "assets/tiles/deposit_stone.png",
    "assets/tiles/deposit_iron_ore.png",
    "assets/tiles/deposit_copper_ore.png",
    "assets/tiles/deposit_coal.png",
)
GATE0_SHARP_ALPHA_DEPOSITS: tuple[str, ...] = (
    "assets/tiles/deposit_wood.png",
)
GATE0_CYBER_OVERLAYS: list[tuple[str, tuple[int, int], bool]] = [
    ("assets/sprites/buildings/C1_top.png", (320, 320), True),
    ("assets/sprites/buildings/K1_top.png", (128, 128), True),
    ("assets/sprites/buildings/W1_turret.png", (40, 40), True),
    ("assets/sprites/buildings/M1_active.png", (128, 128), True),
    ("assets/sprites/buildings/C1_emissive.png", (320, 320), False),
    ("assets/sprites/buildings/K1_emissive.png", (128, 128), False),
    ("assets/sprites/buildings/V1_emissive.png", (64, 64), False),
    ("assets/sprites/buildings/M1_emissive.png", (128, 128), False),
    ("assets/sprites/buildings/T1b_emissive.png", (64, 64), False),
    ("assets/sprites/buildings/W1_emissive.png", (64, 64), False),
]
GATE0_CYBER_EMISSIVES: tuple[str, ...] = (
    "assets/sprites/buildings/C1_emissive.png",
    "assets/sprites/buildings/K1_emissive.png",
    "assets/sprites/buildings/V1_emissive.png",
    "assets/sprites/buildings/M1_emissive.png",
    "assets/sprites/buildings/T1b_emissive.png",
    "assets/sprites/buildings/W1_emissive.png",
    "assets/sprites/units/player_drone_emissive.png",
)
GATE0_CYBER_UI_TEXTURES: tuple[str, ...] = (
    "assets/ui/btn_cyber_normal.png",
    "assets/ui/btn_cyber_hover.png",
    "assets/ui/btn_cyber_active.png",
    "assets/ui/card_cyber.png",
    "assets/ui/card_cyber_selected.png",
    "assets/ui/panel_cyber.png",
    "assets/ui/panel_cyber_elevated.png",
)
GATE0_CYBER_BGM_OGGS: tuple[str, ...] = (
    "assets/audio/bgm/bgm_menu_theme.ogg",
    "assets/audio/bgm/bgm_industrial_calm.ogg",
)
GATE0_CYBER_SFX_WAVS: tuple[str, ...] = (
    "assets/audio/sfx/ui_hover.wav",
    "assets/audio/sfx/ui_click.wav",
    "assets/audio/sfx/build_place.wav",
    "assets/audio/sfx/drill_hum_loop.wav",
    "assets/audio/sfx/turret_w1_fire.wav",
    "assets/audio/sfx/enemy_death_small.wav",
)
CACHE_DIRS_NO_IMPORT: tuple[str, ...] = (
    "tools/blender_forge/_cache",
    "tools/blender_forge/_cache_cyber",
    "tools/blender_forge/_cache_earthy",
    "tools/blender_forge/_cache_v6",
    "tools/audio_forge/_cache",
)

V6_HUD_ICONS: tuple[str, ...] = (
    "assets/ui/icon_hud_tech.png",
    "assets/ui/icon_hud_xray.png",
    "assets/ui/icon_hud_map.png",
    "assets/ui/icon_hud_pause.png",
    "assets/ui/icon_hud_menu.png",
)
V6_BIOMES: tuple[str, ...] = (
    "plains_forest",
    "rocky_hills",
    "desert_salt_flats",
    "swamp_wetlands",
    "volcanic_belt",
    "polar_tundra",
)
V6_GATE_B_ORES: tuple[str, ...] = ("stone", "iron_ore", "copper_ore", "coal")
V6_GATE_B_BUILDINGS: tuple[str, ...] = (
    "C1", "K1", "K2", "K3", "K6",
    "V1", "V4", "V5", "V6", "V8b", "V9",
    "M1", "M2", "D1", "D2a",
    "T1b", "T2", "W1", "W3", "R2",
)
V6_SILHOUETTE_HERO_PREFIXES: tuple[str, ...] = ("C", "K", "M", "D", "W", "R")
V6_FORBIDDEN_SERPULO_RGB: tuple[tuple[str, tuple[int, int, int]], ...] = (
    ("#FFD37F", (255, 211, 127)),
    ("#BF92F9", (191, 146, 249)),
    ("#00FFFF", (0, 255, 255)),
)
V6_WALL_ATLAS_BUILDINGS: tuple[str, ...] = ("T1a", "T1b", "T2", "T3", "T6a", "T7a", "T10a")
V6_BAYER_PATTERN = re.compile(r"\b(bayer2|bayer4|bayer8|bayer_2x2|bayer_4x4|dither_bayer)\b", re.IGNORECASE)
V61_ARCTIC_PURPLE_RGBS: frozenset[tuple[int, int, int]] = frozenset({
    (78, 85, 128),    # #4E5580
    (126, 135, 186),  # #7E87BA
    (176, 184, 227),  # #B0B8E3
})
V61_PATINA_TEAL_RGBS: frozenset[tuple[int, int, int]] = frozenset({
    (45, 89, 84),     # #2D5954
    (78, 142, 135),   # #4E8E87
    (131, 194, 186),  # #83C2BA
})
V61_WHITE_BLOWOUT_RGB: tuple[int, int, int] = (200, 212, 220)  # #C8D4DC
V61_WHITE_BLOWOUT_MAX_PCT = 22.0
V61_CONTAM_MAX_PCT = 3.0
V61_PURPLE_WHITELIST_BUILDINGS: frozenset[str] = frozenset({"V13"})
V61_PURPLE_WHITELIST_RESOURCES: frozenset[str] = frozenset({
    "lead_ore", "lead_ingot", "natural_gas", "plasma",
    "super_frame", "microchip", "heavy_ordnance",
})
V61_NEUTRAL_SLATE_BUILDINGS: frozenset[str] = frozenset({
    "V1", "V3", "V4", "V5", "V6", "V7", "V8a", "V8b", "V9", "V11", "V12", "V13",
    "K1", "M1", "D1", "D2a", "T1a", "T1b", "T2", "T3", "T10a",
})
V61_NEUTRAL_SLATE_RESOURCES: frozenset[str] = frozenset({
    "stone", "iron_ore", "iron_ingot", "copper_ore", "copper_ingot", "coal",
    "tin_ore", "tin_ingot", "limestone", "sand", "salt", "clay", "sulfur",
    "steel", "concrete", "cement",
})
V61_BELT_SHAPES: tuple[str, ...] = ("idle", "bend_l", "bend_r", "t_l", "t_r", "cross")
V61_BELT_TREAD_KEYS: tuple[str, ...] = (
    "tread_straight", "tread_bend_l", "tread_bend_r",
    "tread_t_l", "tread_t_r", "tread_cross",
)
SERPULO_REF_PATH = Path(
    r"C:\Users\kyuu4\.gemini\antigravity\brain\b58ec71b-bea2-4b41-be14-d53c3f72a306\.user_uploaded\media_1798431335164_12f2d209.jpg"
)

ART_LOCK_EARTHY_MAX_EMISSIVE_PCT = 5.0
ART_LOCK_EARTHY_DEPOSITS: tuple[str, ...] = (
    "algae", "clay", "coal", "copper_ore", "crude_oil",
    "ice", "iron_ore", "lead_ore", "limestone", "natural_gas",
    "plant_fiber", "resin", "salt", "sand", "seeds",
    "stone", "sulfur", "tin_ore", "wood",
)
ART_LOCK_EARTHY_RESOURCES: tuple[str, ...] = ART_LOCK_EARTHY_DEPOSITS + ("iron_ingot",)
ART_LOCK_EARTHY_BUILDING_ICONS: tuple[str, ...] = (
    "C1", "K1", "M1", "T1b", "V1", "V4", "V5", "V6", "V7", "V8b", "V9", "W1",
)
ART_LOCK_EARTHY_DIFFUSE: list[tuple[str, tuple[int, int], int]] = [
    # Core, Drill, Smelter, Turret, Drone (2x Crisp Pixel-Diorama)
    ("assets/sprites/buildings/C1_idle.png", (320, 320), 6),
    ("assets/sprites/buildings/C1_top.png", (320, 320), 6),
    ("assets/sprites/buildings/K1_idle.png", (128, 128), 6),
    ("assets/sprites/buildings/K1_top.png", (128, 128), 6),
    ("assets/sprites/buildings/M1_idle.png", (128, 128), 6),
    ("assets/sprites/buildings/M1_active.png", (128, 128), 6),
    ("assets/sprites/buildings/W1_idle.png", (64, 64), 6),
    ("assets/sprites/buildings/W1_turret.png", (40, 40), 6),
    ("assets/sprites/units/player_drone.png", (44, 44), 6),
    # V1 6 shapes + dock + tread + 6x 8-frame strips (512x64)
    ("assets/sprites/buildings/V1_idle.png", (64, 64), 6),
    ("assets/sprites/buildings/V1_bend_l.png", (64, 64), 6),
    ("assets/sprites/buildings/V1_bend_r.png", (64, 64), 6),
    ("assets/sprites/buildings/V1_t_l.png", (64, 64), 6),
    ("assets/sprites/buildings/V1_t_r.png", (64, 64), 6),
    ("assets/sprites/buildings/V1_cross.png", (64, 64), 6),
    ("assets/sprites/buildings/V1_dock.png", (64, 64), 6),
    ("assets/sprites/buildings/V1_tread.png", (64, 64), 6),
    ("assets/sprites/buildings/V1_tread_straight.png", (512, 64), 4),
    ("assets/sprites/buildings/V1_tread_bend_l.png", (512, 64), 4),
    ("assets/sprites/buildings/V1_tread_bend_r.png", (512, 64), 4),
    ("assets/sprites/buildings/V1_tread_t_l.png", (512, 64), 4),
    ("assets/sprites/buildings/V1_tread_t_r.png", (512, 64), 4),
    ("assets/sprites/buildings/V1_tread_cross.png", (512, 64), 4),
    # V4..V7, V8b 6 shapes, V9, T1b
    ("assets/sprites/buildings/V4_idle.png", (64, 64), 6),
    ("assets/sprites/buildings/V5_idle.png", (64, 64), 6),
    ("assets/sprites/buildings/V6_idle.png", (64, 64), 6),
    ("assets/sprites/buildings/V7_idle.png", (64, 64), 6),
    ("assets/sprites/buildings/V8b_idle.png", (64, 64), 6),
    ("assets/sprites/buildings/V8b_bend_l.png", (64, 64), 6),
    ("assets/sprites/buildings/V8b_bend_r.png", (64, 64), 6),
    ("assets/sprites/buildings/V8b_t_l.png", (64, 64), 6),
    ("assets/sprites/buildings/V8b_t_r.png", (64, 64), 6),
    ("assets/sprites/buildings/V8b_cross.png", (64, 64), 6),
    ("assets/sprites/buildings/V9_idle.png", (64, 64), 6),
    ("assets/sprites/buildings/T1b_idle.png", (64, 64), 6),
    # 4x4 Connected Atlases (256x256)
    ("assets/sprites/buildings/T1b_atlas.png", (256, 256), 6),
    ("assets/tiles/gravel_road_atlas.png", (256, 256), 6),
    # Biomes, Water & Props (64x64)
    ("assets/tiles/biome_plains_forest_a.png", (64, 64), 6),
    ("assets/tiles/biome_plains_forest_b.png", (64, 64), 6),
    ("assets/tiles/biome_plains_forest_c.png", (64, 64), 6),
    ("assets/tiles/biome_plains_forest_d.png", (64, 64), 6),
    ("assets/tiles/biome_rocky_hills_a.png", (64, 64), 6),
    ("assets/tiles/biome_rocky_hills_b.png", (64, 64), 6),
    ("assets/tiles/biome_rocky_hills_c.png", (64, 64), 6),
    ("assets/tiles/biome_rocky_hills_d.png", (64, 64), 6),
    ("assets/tiles/water_deep.png", (64, 64), 4),
    ("assets/tiles/water_shore_n.png", (64, 64), 6),
    ("assets/tiles/water_shore_e.png", (64, 64), 6),
    ("assets/tiles/water_shore_s.png", (64, 64), 6),
    ("assets/tiles/water_shore_w.png", (64, 64), 6),
    ("assets/tiles/prop_tree_a.png", (64, 64), 6),
    ("assets/tiles/prop_tree_b.png", (64, 64), 6),
    ("assets/tiles/prop_rock_a.png", (64, 64), 6),
]
ART_LOCK_EARTHY_EMISSIVES: list[tuple[str, tuple[int, int]]] = [
    ("assets/sprites/buildings/C1_emissive.png", (320, 320)),
    ("assets/sprites/buildings/K1_emissive.png", (128, 128)),
    ("assets/sprites/buildings/M1_emissive.png", (128, 128)),
    ("assets/sprites/buildings/W1_emissive.png", (64, 64)),
    ("assets/sprites/units/player_drone_emissive.png", (44, 44)),
    ("assets/sprites/buildings/V1_idle_emissive.png", (64, 64)),
    ("assets/sprites/buildings/V1_emissive.png", (64, 64)),
    ("assets/sprites/buildings/V1_bend_l_emissive.png", (64, 64)),
    ("assets/sprites/buildings/V1_bend_r_emissive.png", (64, 64)),
    ("assets/sprites/buildings/V1_t_l_emissive.png", (64, 64)),
    ("assets/sprites/buildings/V1_t_r_emissive.png", (64, 64)),
    ("assets/sprites/buildings/V1_cross_emissive.png", (64, 64)),
    ("assets/sprites/buildings/V1_dock_emissive.png", (64, 64)),
    ("assets/sprites/buildings/V4_emissive.png", (64, 64)),
    ("assets/sprites/buildings/V5_emissive.png", (64, 64)),
    ("assets/sprites/buildings/V6_emissive.png", (64, 64)),
    ("assets/sprites/buildings/V7_emissive.png", (64, 64)),
    ("assets/sprites/buildings/V9_emissive.png", (64, 64)),
    ("assets/sprites/buildings/T1b_emissive.png", (64, 64)),
]

WAVE1_BUILDINGS = ("C1", "K1", "V1", "M1", "W1", "T1b")
WAVE1_OVERLAYS: list[tuple[str, tuple[int, int]]] = [
    ("assets/sprites/buildings/C1_top.png", (160, 160)),
    ("assets/sprites/buildings/K1_top.png", (64, 64)),
    ("assets/sprites/buildings/C1_emissive.png", (160, 160)),
    ("assets/sprites/buildings/M1_emissive.png", (64, 64)),
    ("assets/sprites/buildings/W1_emissive.png", (32, 32)),
]
WAVE1_TILES: list[tuple[str, tuple[int, int], bool]] = [
    ("assets/tiles/biome_plains_forest_a.png", (32, 32), False),
    ("assets/tiles/biome_plains_forest_b.png", (32, 32), False),
    ("assets/tiles/water_deep.png", (32, 32), False),
    ("assets/tiles/water_shore_n.png", (32, 32), False),
    ("assets/tiles/water_shore_e.png", (32, 32), False),
    ("assets/tiles/water_shore_s.png", (32, 32), False),
    ("assets/tiles/water_shore_w.png", (32, 32), False),
    ("assets/tiles/deposit_stone.png", (32, 32), True),
    ("assets/tiles/deposit_iron_ore.png", (32, 32), True),
    ("assets/tiles/deposit_copper_ore.png", (32, 32), True),
    ("assets/tiles/deposit_coal.png", (32, 32), True),
    ("assets/tiles/deposit_wood.png", (32, 32), True),
    ("assets/tiles/prop_tree_a.png", (32, 32), False),
    ("assets/tiles/prop_tree_b.png", (32, 32), False),
    ("assets/tiles/prop_rock_a.png", (32, 32), False),
]


def _check_fonts(errors: list[str], manifest: dict[str, Any]) -> int:
    checked = 0
    fonts_dir = ASSETS_DIR / "fonts"
    license_path = fonts_dir / "OFL_LICENSE.txt"
    if not license_path.is_file() or license_path.stat().st_size < 100:
        errors.append(f"FONT: Missing or empty {license_path.relative_to(ROOT_DIR)}")
    else:
        checked += 1

    for fname in REQUIRED_FONTS:
        fpath = fonts_dir / fname
        if not fpath.is_file():
            errors.append(f"FONT: Missing {fpath.relative_to(ROOT_DIR)}")
            continue
        fsize = fpath.stat().st_size
        if fsize <= 20 * 1024:
            errors.append(f"FONT: {fname} too small ({fsize} bytes <= 20480)")
            continue
        with fpath.open("rb") as fh:
            magic = fh.read(4)
        if magic not in TTF_MAGICS:
            errors.append(f"FONT: {fname} has invalid TTF/OTF header {magic!r}")
            continue
        checked += 1

    fonts_block = manifest.get("fonts", {})
    for item in fonts_block.get("items", []):
        rel_path = str(item.get("path", ""))
        if not rel_path:
            errors.append("FONT: MANIFEST fonts.items entry missing path")
            continue
        p = ROOT_DIR / rel_path
        if not p.is_file():
            errors.append(f"FONT: MANIFEST font path missing on disk: {rel_path}")
    return checked


def _analyze_pixel_art(
    img_path: Path,
    expected_size: tuple[int, int] | None,
    check_quality: bool,
    min_colors: int = 6,
    max_flat_ratio: float = 0.35,
    require_non_empty: bool = True,
) -> list[str]:
    errs: list[str] = []
    rel = str(img_path.relative_to(ROOT_DIR))
    if not img_path.is_file():
        return [f"MISSING: {rel}"]

    try:
        with Image.open(img_path) as im:
            if im.mode != "RGBA":
                errs.append(f"MODE: {rel} expected RGBA (RGBA8), got {im.mode}")
                return errs
            if expected_size is not None and im.size != expected_size:
                errs.append(
                    f"SIZE: {rel} expected {expected_size[0]}x{expected_size[1]}, "
                    f"got {im.size[0]}x{im.size[1]}"
                )
            w, h = im.size
            px = im.load()

            if not check_quality and not require_non_empty:
                return errs

            opaque_colors: set[tuple[int, int, int]] = set()
            opaque_count = 0
            visited = [[False] * w for _ in range(h)] if check_quality else None
            largest_flat = 0

            for y in range(h):
                for x in range(w):
                    r, g, b, a = px[x, y]
                    if a <= 10:
                        continue
                    opaque_count += 1
                    opaque_colors.add((r, g, b))
                    if check_quality and visited is not None and not visited[y][x]:
                        col = (r, g, b)
                        q: deque[tuple[int, int]] = deque([(x, y)])
                        visited[y][x] = True
                        comp_size = 0
                        while q:
                            cx, cy = q.popleft()
                            comp_size += 1
                            for nx, ny in ((cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1)):
                                if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx]:
                                    nr, ng, nb, na = px[nx, ny]
                                    if na > 10 and (nr, ng, nb) == col:
                                        visited[ny][nx] = True
                                        q.append((nx, ny))
                        if comp_size > largest_flat:
                            largest_flat = comp_size

            if require_non_empty and opaque_count == 0:
                errs.append(f"EMPTY: {rel} has 0 opaque pixels (alpha > 10)")
                return errs

            if check_quality and opaque_count > 0:
                if len(opaque_colors) < min_colors:
                    errs.append(
                        f"PALETTE: {rel} has {len(opaque_colors)} opaque colors (< {min_colors})"
                    )
                flat_ratio = largest_flat / float(opaque_count)
                if flat_ratio > max_flat_ratio:
                    errs.append(
                        f"FLAT_REGION: {rel} largest connected single-color region is "
                        f"{flat_ratio * 100:.1f}% ({largest_flat}/{opaque_count} px > {max_flat_ratio * 100:.0f}%)"
                    )
    except Exception as exc:  # noqa: BLE001
        errs.append(f"READ_ERROR: {rel}: {exc}")
    return errs


def _check_belt_no_static_chevron(
    img_path: Path,
    allow_parallel_maglev_rails: bool = False,
) -> list[str]:
    errs: list[str] = []
    rel = str(img_path.relative_to(ROOT_DIR))
    if not img_path.is_file():
        return [f"MISSING_BELT: {rel}"]

    with Image.open(img_path) as im:
        if im.mode != "RGBA":
            return [f"MODE: {rel} expected RGBA, got {im.mode}"]
        w, h = im.size
        px = im.load()
        y_start = int(h * 10 / 32)
        y_end = int(h * 22 / 32)
        is_hd_pbr = w >= 64
        bad_pixels = 0
        max_lum = 0.0
        row_hits: dict[int, list[int]] = {}
        for y in range(y_start, y_end):
            for x in range(w):
                r, g, b, a = px[x, y]
                if a <= 10:
                    continue
                lum = 0.299 * r + 0.587 * g + 0.114 * b
                max_c = max(r, g, b)
                min_c = min(r, g, b)
                sat = (max_c - min_c) / float(max_c) if max_c > 0 else 0.0
                if lum > max_lum:
                    max_lum = lum
                if is_hd_pbr:
                    if lum > 90.0 and sat > 0.35:
                        bad_pixels += 1
                        row_hits.setdefault(y, []).append(x)
                else:
                    if lum > 115.0 or (lum > 85.0 and sat > 0.35):
                        bad_pixels += 1

        if allow_parallel_maglev_rails and is_hd_pbr:
            # Exclude straight horizontal mag-lev rail bands (continuous spans >= 50% width)
            # and sparse vertical rib highlights; flag only chevron-like diagonal/cluster shapes
            non_rail_rows = {
                y: xs for y, xs in row_hits.items()
                if not (len(xs) >= int(w * 0.45) and (max(xs) - min(xs)) >= int(w * 0.60))
            }
            # Look for diagonal V-shape/chevron progression in interior trough (y_start+4..y_end-5)
            interior_pts = {
                (x, y)
                for y, xs in non_rail_rows.items()
                if (y_start + 3) <= y <= (y_end - 4)
                for x in xs
            }
            diag_count = 0
            for x, y in interior_pts:
                if (
                    ((x - 1, y - 1) in interior_pts and (x + 1, y + 1) in interior_pts)
                    or ((x - 1, y + 1) in interior_pts and (x + 1, y - 1) in interior_pts)
                ):
                    diag_count += 1
            if diag_count >= 4:
                errs.append(
                    f"BELT_CHEVRON: {rel} center trough contains diagonal static chevron pattern "
                    f"({diag_count} diagonal pixels, max_lum={max_lum:.1f})"
                )
            return errs

        if bad_pixels > 0:
            errs.append(
                f"BELT_CHEVRON: {rel} center trough (y={y_start}..{y_end - 1}) contains {bad_pixels} bright/saturated "
                f"static chevron pixels (max_lum={max_lum:.1f})"
            )
    return errs


def _check_licenses_and_budget(errors: list[str]) -> int:
    checked = 0
    lic = ASSETS_DIR / "LICENSES.md"
    if not lic.is_file() or lic.stat().st_size < 200:
        errors.append(f"LICENSES: Missing or too small {lic.relative_to(ROOT_DIR)}")
    else:
        checked += 1

    total_bytes = sum(p.stat().st_size for p in ASSETS_DIR.rglob("*") if p.is_file())
    total_mb = total_bytes / (1024.0 * 1024.0)
    if total_mb > MAX_ASSETS_TOTAL_MB:
        errors.append(f"SIZE_BUDGET: assets/ total {total_mb:.2f} MB exceeds {MAX_ASSETS_TOTAL_MB:.1f} MB limit")
    else:
        checked += 1
    return checked


def _check_import_mipmaps(img_path: Path) -> list[str]:
    rel = str(img_path.relative_to(ROOT_DIR))
    imp_path = img_path.with_name(img_path.name + ".import")
    if not imp_path.is_file():
        return [f"IMPORT_MISSING: {rel}.import"]
    txt = imp_path.read_text(encoding="utf-8", errors="replace")
    if "mipmaps/generate=true" not in txt:
        return [f"MIPMAP_DISABLED: {rel}.import does not have mipmaps/generate=true"]
    return []


def _analyze_hd_png(
    img_path: Path,
    expected_size: tuple[int, int],
    is_diffuse: bool,
    warnings: list[str],
    check_mipmap: bool = True,
    min_colors: int = 24,
    strict_alpha_fringe: bool = False,
    require_alpha_transparent: bool = False,
    allow_full_bleed_opaque: bool = True,
    require_non_empty: bool = True,
) -> list[str]:
    errs: list[str] = []
    rel = str(img_path.relative_to(ROOT_DIR))
    if not img_path.is_file():
        return [f"MISSING: {rel}"]

    try:
        with Image.open(img_path) as im:
            if im.mode != "RGBA":
                errs.append(f"MODE: {rel} expected RGBA (RGBA8), got {im.mode}")
                return errs
            if im.size != expected_size:
                errs.append(
                    f"SIZE: {rel} expected {expected_size[0]}x{expected_size[1]}, "
                    f"got {im.size[0]}x{im.size[1]}"
                )
            w, h = im.size
            px = im.load()

            opaque_colors: set[tuple[int, int, int]] = set()
            opaque_count = 0
            transparent_count = 0
            white_fringe = 0
            semi_count = 0

            for y in range(h):
                for x in range(w):
                    r, g, b, a = px[x, y]
                    if a > 10:
                        opaque_count += 1
                        opaque_colors.add((r, g, b))
                    else:
                        transparent_count += 1
                    if 0 < a <= 24:
                        semi_count += 1
                        if r >= 245 and g >= 245 and b >= 245:
                            white_fringe += 1

            if require_non_empty and opaque_count == 0:
                errs.append(f"EMPTY: {rel} has 0 opaque pixels (alpha > 10)")
                return errs

            if require_alpha_transparent and transparent_count == 0:
                errs.append(
                    f"NO_ALPHA: {rel} expected alpha-transparent background pixels, got 0 transparent pixels"
                )
            elif not allow_full_bleed_opaque and transparent_count == 0:
                errs.append(f"NO_ALPHA: {rel} full-bleed opaque is not allowed for this asset")

            if is_diffuse and len(opaque_colors) < min_colors:
                errs.append(
                    f"DYNAMIC_RANGE: {rel} has {len(opaque_colors)} unique opaque colors (< {min_colors} for HD PBR)"
                )

            if white_fringe > 0:
                ratio = (white_fringe / float(opaque_count)) * 100.0
                msg = (
                    f"ALPHA_FRINGE: {rel} has {white_fringe} near-white low-alpha pixels "
                    f"(0<a<=24, RGB>=245; {ratio:.2f}% of opaque, {semi_count} semi total)"
                )
                if strict_alpha_fringe:
                    errs.append(msg)
                else:
                    warnings.append(msg)
    except Exception as exc:  # noqa: BLE001
        errs.append(f"READ_ERROR: {rel}: {exc}")

    if check_mipmap:
        errs.extend(_check_import_mipmaps(img_path))
    return errs


def _check_emissive_budget(img_path: Path, max_pct: float = GATE0_CYBER_MAX_EMISSIVE_PCT) -> list[str]:
    rel = str(img_path.relative_to(ROOT_DIR))
    if not img_path.is_file():
        return [f"MISSING_EMISSIVE: {rel}"]
    with Image.open(img_path) as im:
        if im.mode != "RGBA":
            return [f"MODE: {rel} expected RGBA, got {im.mode}"]
        w, h = im.size
        px = im.load()
        total = w * h
        em_px = 0
        for y in range(h):
            for x in range(w):
                r, g, b, a = px[x, y]
                if a > 40 and max(r, g, b) >= 120:
                    em_px += 1
        pct = (em_px / float(total)) * 100.0 if total > 0 else 0.0
        if pct > max_pct:
            return [
                f"EMISSIVE_BUDGET: {rel} has {em_px}/{total} bright pixels ({pct:.2f}% > {max_pct:.1f}% limit)"
            ]
    return []


def _load_earthy_palette() -> set[tuple[int, int, int]] | None:
    forge_dir = str(ROOT_DIR / "tools" / "blender_forge")
    if forge_dir not in sys.path:
        sys.path.insert(0, forge_dir)
    try:
        import earthy_palette  # type: ignore[import-not-found]
        return set(earthy_palette.PALETTE_RGB_SET)
    except Exception:  # noqa: BLE001
        return None


def _load_nordic_palette() -> set[tuple[int, int, int]] | None:
    forge_dir = str(ROOT_DIR / "tools" / "blender_forge")
    if forge_dir not in sys.path:
        sys.path.insert(0, forge_dir)
    try:
        import nordic_palette  # type: ignore[import-not-found]
        for attr in ("PALETTE_RGB_SET", "NORDIC_PALETTE_RGB_SET", "ALL_RGB"):
            val = getattr(nordic_palette, attr, None)
            if val is not None:
                return set(tuple(int(c) for c in rgb[:3]) for rgb in val)
        hex_src = getattr(nordic_palette, "PALETTE_HEX", None) or getattr(nordic_palette, "PALETTE", None)
        if isinstance(hex_src, dict):
            out: set[tuple[int, int, int]] = set()
            for v in hex_src.values():
                if isinstance(v, str) and v.startswith("#") and len(v) >= 7:
                    out.add((int(v[1:3], 16), int(v[3:5], 16), int(v[5:7], 16)))
                elif isinstance(v, (tuple, list)) and len(v) >= 3:
                    out.add((int(v[0]), int(v[1]), int(v[2])))
            if out:
                return out
        return None
    except Exception:  # noqa: BLE001
        return None


def _check_zero_bayer(errors: list[str], extra_images: list[Path] | None = None) -> int:
    checked = 0
    code_dirs = (
        sorted((ROOT_DIR / "src" / "render").glob("*.gd"))
        + sorted((ROOT_DIR / "src" / "render").glob("*.gdshader"))
        + [
            ROOT_DIR / "tools" / "blender_forge" / "pixel_shaper_v6.py",
            ROOT_DIR / "tools" / "blender_forge" / "terrain_v6.py",
            ROOT_DIR / "tools" / "blender_forge" / "gen_nordic_ui.py",
        ]
    )
    for fpath in code_dirs:
        if not fpath.is_file():
            continue
        checked += 1
        rel = fpath.relative_to(ROOT_DIR).as_posix()
        for ln_no, line in enumerate(fpath.read_text(encoding="utf-8", errors="replace").splitlines(), start=1):
            stripped = line.strip()
            if stripped.startswith("#") or stripped.startswith("//"):
                continue
            code_part = stripped.split("//", 1)[0].split("#", 1)[0]
            m = V6_BAYER_PATTERN.search(code_part)
            if m:
                errors.append(f"ZERO_BAYER_CODE: {rel}:{ln_no} contains active Bayer symbol '{m.group(1)}'")

    # Check 2x2 Bayer checkerboard periodicity on ground biome tiles / screenshots
    check_imgs: list[Path] = []
    for bm in V6_BIOMES:
        p = ASSETS_DIR / "tiles" / f"biome_{bm}_a.png"
        if p.is_file():
            check_imgs.append(p)
    if extra_images:
        check_imgs.extend(extra_images)

    for img_p in check_imgs:
        if not img_p.is_file():
            continue
        checked += 1
        with Image.open(img_p) as im:
            rgb = im.convert("RGB")
            w, h = rgb.size
            # Sample center crop up to 256x256 for fast exact 2x2 checkerboard check
            x0 = max(0, (w - 256) // 2)
            y0 = max(0, (h - 256) // 2)
            crop = rgb.crop((x0, y0, min(w, x0 + 256), min(h, y0 + 256)))
            cw, ch = crop.size
            l_bytes = crop.convert("L").tobytes()
            checker_hits = 0
            total_cells = 0
            for y in range(0, ch - 1, 2):
                row0 = y * cw
                row1 = (y + 1) * cw
                for x in range(0, cw - 1, 2):
                    a = l_bytes[row0 + x]
                    b = l_bytes[row0 + x + 1]
                    c = l_bytes[row1 + x]
                    d = l_bytes[row1 + x + 1]
                    total_cells += 1
                    # Strict 2x2 Bayer alternates diagonal highs vs lows with crisp >= 4 delta
                    if (a > b + 3 and d > c + 3 and a > c + 3 and d > b + 3) or (
                        b > a + 3 and c > d + 3 and b > d + 3 and c > a + 3
                    ):
                        checker_hits += 1
            if total_cells > 0:
                ratio = checker_hits / float(total_cells)
                if ratio > 0.35:
                    errors.append(
                        f"ZERO_BAYER_IMAGE: {img_p.relative_to(ROOT_DIR)} shows {ratio * 100:.1f}% 2x2 Bayer checkerboard blocks (> 35%)"
                    )
    return checked


def _check_anti_clone_palette(palette_set: set[tuple[int, int, int]] | None, errors: list[str]) -> int:
    if not palette_set:
        return 0
    checked = 0
    for rgb in palette_set:
        checked += 1
        for hex_lbl, frgb in V6_FORBIDDEN_SERPULO_RGB:
            dist = math.sqrt((rgb[0] - frgb[0]) ** 2 + (rgb[1] - frgb[1]) ** 2 + (rgb[2] - frgb[2]) ** 2)
            if dist < 18.0:
                errors.append(
                    f"ANTI_CLONE_COLOR: Nordic RGB {rgb} within {dist:.1f} (< 18.0) of forbidden Mindustry {hex_lbl}"
                )
    return checked


def _check_silhouette_cutouts(
    building_ids: list[str],
    errors: list[str],
    warnings: list[str],
) -> int:
    checked = 0
    for bid in building_ids:
        if not bid or bid[0] not in V6_SILHOUETTE_HERO_PREFIXES:
            continue
        p = ASSETS_DIR / "sprites" / "buildings" / f"{bid}_idle.png"
        if not p.is_file():
            continue
        checked += 1
        with Image.open(p) as im:
            rgba = im.convert("RGBA")
            w, h = rgba.size
            total = w * h
            alpha_bytes = rgba.getchannel("A").tobytes()
            opaque = sum(1 for a in alpha_bytes if a > 10)
            ratio = opaque / float(total) if total > 0 else 0.0
            if ratio < 0.42 or ratio > 0.92:
                errors.append(
                    f"ANTI_CLONE_SILHOUETTE: {p.relative_to(ROOT_DIR)} opaque_fill_ratio={ratio:.3f} "
                    f"(must be in [0.42, 0.92] architectural cutout range)"
                )
    return checked


def _check_kpi_v6(shot_dir: Path, errors: list[str], warnings: list[str]) -> int:
    p_zoom = shot_dir / "v6_zoom_100.png"
    p_terr = shot_dir / "v6_terrain_only.png"
    p_nowire = shot_dir / "v6_no_wires_100.png"
    for req in (p_zoom, p_terr, p_nowire):
        if not req.is_file():
            errors.append(f"KPI_V6_MISSING: {req.relative_to(ROOT_DIR)} not found (run capture_visual_slice.gd first)")
            return 1

    with Image.open(p_zoom) as im_z, Image.open(p_terr) as im_t, Image.open(p_nowire) as im_w:
        rgb_z = im_z.convert("RGB")
        rgb_t = im_t.convert("RGB")
        rgb_w = im_w.convert("RGB")
        if rgb_z.size != rgb_t.size or rgb_z.size != rgb_w.size:
            errors.append(
                f"KPI_V6_SIZE: mismatched sizes zoom={rgb_z.size}, terrain={rgb_t.size}, no_wires={rgb_w.size}"
            )
            return 1

        w, h = rgb_z.size
        bz = rgb_z.tobytes()
        bt = rgb_t.tobytes()
        bw = rgb_w.tobytes()

        # Generate and save 8px Gaussian blur of v6_zoom_100.png for PM visual review + Anti-Clone Test 3
        blur8_im = rgb_z.filter(ImageFilter.GaussianBlur(radius=8))
        blur8_path = shot_dir / "v6_zoom_100_blur8.png"
        blur8_im.save(blur8_path)
        bb8 = blur8_im.tobytes()

    # Precompute exact sRGB luminance maps L = 0.2126*R + 0.7152*G + 0.0722*B
    n_px = w * h
    lum_z = [0.0] * n_px
    lum_t = [0.0] * n_px
    lum_b8 = [0.0] * n_px
    for i in range(n_px):
        o = i * 3
        lum_z[i] = 0.2126 * bz[o] + 0.7152 * bz[o + 1] + 0.0722 * bz[o + 2]
        lum_t[i] = 0.2126 * bt[o] + 0.7152 * bt[o + 1] + 0.0722 * bt[o + 2]
        lum_b8[i] = 0.2126 * bb8[o] + 0.7152 * bb8[o + 1] + 0.0722 * bb8[o + 2]

    # Playable Viewport ROI (excludes top HUD y<48, bottom BuildBar y>=H-104, top-right Minimap x>=W-200 & y<220)
    y_min = 48
    y_max = max(y_min + 2, h - 104)
    mm_x0 = w - 200
    mm_y1 = 220

    roi_count = 0
    lit_count = 0
    wire_count = 0
    l_sum = 0.0
    bright_175_count = 0
    neutral_sat_count = 0
    high_sat_count = 0

    ground_edge_sum = 0.0
    ground_edge_cnt = 0
    mach_edge_sum = 0.0
    mach_edge_cnt = 0

    blur8_mach_sum = 0.0
    blur8_mach_r_sum = 0.0
    blur8_mach_g_sum = 0.0
    blur8_mach_b_sum = 0.0
    blur8_mach_sq_sum = 0.0
    blur8_mach_cnt = 0
    blur8_gnd_sum = 0.0
    blur8_gnd_r_sum = 0.0
    blur8_gnd_g_sum = 0.0
    blur8_gnd_b_sum = 0.0
    blur8_gnd_cnt = 0
    blur8_frame_hist: Counter[tuple[int, int, int]] = Counter()

    for y in range(max(1, y_min), min(h - 1, y_max)):
        row = y * w
        row_u = (y - 1) * w
        row_d = (y + 1) * w
        in_mm_y = y < mm_y1
        for x in range(1, w - 1):
            if in_mm_y and x >= mm_x0:
                continue
            idx = row + x
            o = idx * 3
            rz, gz, bz_v = bz[o], bz[o + 1], bz[o + 2]
            rt, gt, bt_v = bt[o], bt[o + 1], bt[o + 2]
            rw, gw, bw_v = bw[o], bw[o + 1], bw[o + 2]

            roi_count += 1

            # Wire mask (v6_zoom_100 vs v6_no_wires_100)
            is_wire = max(abs(rz - rw), abs(gz - gw), abs(bz_v - bw_v)) > 8
            if is_wire:
                wire_count += 1

            # Exclude FoW UNEXPLORED (#0C1015, max RGB <= 24)
            if max(rz, gz, bz_v) <= 24 and max(rt, gt, bt_v) <= 24:
                continue

            lit_count += 1
            lz = lum_z[idx]
            lt = lum_t[idx]
            l_sum += lz
            if lz >= 175.0:
                bright_175_count += 1

            mx = max(rz, gz, bz_v)
            mn = min(rz, gz, bz_v)
            sat = (mx - mn) / float(mx) if mx > 0 else 0.0
            if sat < 0.20:
                neutral_sat_count += 1
            elif sat > 0.50:
                high_sat_count += 1

            r8, g8, b8_v = bb8[o], bb8[o + 1], bb8[o + 2]
            blur8_frame_hist[(r8 // 16 * 16 + 8, g8 // 16 * 16 + 8, b8_v // 16 * 16 + 8)] += 1

            is_machine = (not is_wire) and (max(abs(rz - rt), abs(gz - gt), abs(bz_v - bt_v)) > 12)
            if is_machine:
                gx_m = (
                    -lum_z[row_u + x - 1] + lum_z[row_u + x + 1]
                    - 2.0 * lum_z[row + x - 1] + 2.0 * lum_z[row + x + 1]
                    - lum_z[row_d + x - 1] + lum_z[row_d + x + 1]
                )
                gy_m = (
                    -lum_z[row_u + x - 1] - 2.0 * lum_z[row_u + x] - lum_z[row_u + x + 1]
                    + lum_z[row_d + x - 1] + 2.0 * lum_z[row_d + x] + lum_z[row_d + x + 1]
                )
                mach_edge_sum += math.hypot(gx_m, gy_m)
                mach_edge_cnt += 1
                blur8_mach_sum += lum_b8[idx]
                blur8_mach_r_sum += r8
                blur8_mach_g_sum += g8
                blur8_mach_b_sum += b8_v
                blur8_mach_sq_sum += float(r8 * r8 + g8 * g8 + b8_v * b8_v)
                blur8_mach_cnt += 1
            else:
                # Walkable turf ROI on terrain_only (excludes deep rock walls/shadows L < 58)
                if lt >= 58.0:
                    gx_g = (
                        -lum_t[row_u + x - 1] + lum_t[row_u + x + 1]
                        - 2.0 * lum_t[row + x - 1] + 2.0 * lum_t[row + x + 1]
                        - lum_t[row_d + x - 1] + lum_t[row_d + x + 1]
                    )
                    gy_g = (
                        -lum_t[row_u + x - 1] - 2.0 * lum_t[row_u + x] - lum_t[row_u + x + 1]
                        + lum_t[row_d + x - 1] + 2.0 * lum_t[row_d + x] + lum_t[row_d + x + 1]
                    )
                    ground_edge_sum += math.hypot(gx_g, gy_g)
                    ground_edge_cnt += 1
                    blur8_gnd_sum += lum_b8[idx]
                    blur8_gnd_r_sum += r8
                    blur8_gnd_g_sum += g8
                    blur8_gnd_b_sum += b8_v
                    blur8_gnd_cnt += 1

    if roi_count == 0 or lit_count == 0 or ground_edge_cnt == 0 or mach_edge_cnt == 0:
        errors.append("KPI_V6_EMPTY_ROI: insufficient lit/ground/machine pixels in screenshots")
        return 1

    ground_edge = ground_edge_sum / float(ground_edge_cnt)
    mach_edge = mach_edge_sum / float(mach_edge_cnt)
    edge_ratio = mach_edge / max(ground_edge, 0.01)
    l_mean = l_sum / float(lit_count)
    bright_pct = (bright_175_count / float(lit_count)) * 100.0
    neutral_pct = (neutral_sat_count / float(lit_count)) * 100.0
    high_sat_pct = (high_sat_count / float(lit_count)) * 100.0
    wire_pct = (wire_count / float(roi_count)) * 100.0
    l_b8_mach = blur8_mach_sum / float(max(1, blur8_mach_cnt))
    l_b8_gnd = blur8_gnd_sum / float(max(1, blur8_gnd_cnt))
    blur8_luma_diff = l_b8_mach - l_b8_gnd

    # Unfiltered 8px-blur figure-ground RGB RMS separation: RMS_RGB_diff(blur8[machine], mean_blur8_ground) >= 18.0
    mgr = blur8_gnd_r_sum / float(max(1, blur8_gnd_cnt))
    mgg = blur8_gnd_g_sum / float(max(1, blur8_gnd_cnt))
    mgb = blur8_gnd_b_sum / float(max(1, blur8_gnd_cnt))
    mc = float(max(1, blur8_mach_cnt))
    sq_diff_sum = (
        blur8_mach_sq_sum
        - 2.0 * (mgr * blur8_mach_r_sum + mgg * blur8_mach_g_sum + mgb * blur8_mach_b_sum)
        + mc * (mgr * mgr + mgg * mgg + mgb * mgb)
    )
    blur8_rms_rgb = math.sqrt(max(0.0, sq_diff_sum) / (3.0 * mc))

    # Blur 8px dominant tone separation vs Mindustry Serpulo reference (>= 25.0 when ref image exists)
    serpulo_dist_str = "N/A"
    serpulo_dist: float | None = None
    if SERPULO_REF_PATH.is_file() and blur8_frame_hist:
        with Image.open(SERPULO_REF_PATH) as im_s:
            sb8 = im_s.convert("RGB").filter(ImageFilter.GaussianBlur(radius=8))
            sw, sh = sb8.size
            scrop = sb8.crop((0, int(sh * 0.1), sw, int(sh * 0.85)))
            s_hist: Counter[tuple[int, int, int]] = Counter(
                (r // 16 * 16 + 8, g // 16 * 16 + 8, b // 16 * 16 + 8)
                for r, g, b in scrop.get_flattened_data()
                if max(r, g, b) > 24
            )
            if s_hist:
                s_dom = s_hist.most_common(1)[0][0]
                v_dom = blur8_frame_hist.most_common(1)[0][0]
                serpulo_dist = math.sqrt(sum((a - b) ** 2 for a, b in zip(v_dom, s_dom)))
                serpulo_dist_str = f"{serpulo_dist:.2f}"

    print(
        f"[KPI-V6 {shot_dir.name}] GroundEdge={ground_edge:.2f} (<=22.0) | "
        f"MachEdge={mach_edge:.2f} Ratio={edge_ratio:.2f}x (>=2.5x) | "
        f"L_mean={l_mean:.2f} (115-138) Bright>=175={bright_pct:.2f}% (>=5%) | "
        f"Neutral(S<20%)={neutral_pct:.2f}% (>=35%) HighSat(S>50%)={high_sat_pct:.2f}% (<=5%) | "
        f"Wire={wire_pct:.2f}% (<=6%) | Blur8RMS_RGB={blur8_rms_rgb:.2f} (>=18.0) "
        f"Blur8LumaDiff={blur8_luma_diff:.2f} Blur8SerpuloDist={serpulo_dist_str} (>=25.0)"
    )

    if ground_edge > 22.0:
        errors.append(f"KPI1_GROUND_EDGE: {ground_edge:.2f} > 22.0")
    if edge_ratio < 2.5:
        errors.append(f"KPI2_EDGE_RATIO: {edge_ratio:.2f}x < 2.5x (Mach={mach_edge:.2f}, Ground={ground_edge:.2f})")
    if not (115.0 <= l_mean <= 138.0):
        errors.append(f"KPI3_L_MEAN: {l_mean:.2f} outside [115.0, 138.0]")
    if bright_pct < 5.0:
        errors.append(f"KPI3_BRIGHT_PCT: {bright_pct:.2f}% < 5.0%")
    if neutral_pct < 35.0:
        errors.append(f"KPI4_NEUTRAL_PCT: {neutral_pct:.2f}% < 35.0%")
    if high_sat_pct > 5.0:
        errors.append(f"KPI4_HIGH_SAT_PCT: {high_sat_pct:.2f}% > 5.0%")
    if wire_pct > 6.0:
        errors.append(f"KPI5_WIRE_PCT: {wire_pct:.2f}% > 6.0%")
    if blur8_rms_rgb < 18.0:
        errors.append(f"ANTI_CLONE_BLUR8_RMS: RMS_RGB_diff(blur8[machine], mean_blur8_ground) = {blur8_rms_rgb:.2f} < 18.0")
    if serpulo_dist is not None and serpulo_dist < 25.0:
        errors.append(f"ANTI_CLONE_BLUR8_SERPULO: dominant 8px-blur RGB dist vs Serpulo = {serpulo_dist:.2f} < 25.0")
    return 9


def _check_palette_adherence(img_path: Path, palette_set: set[tuple[int, int, int]]) -> list[str]:
    rel = str(img_path.relative_to(ROOT_DIR))
    if not img_path.is_file():
        return []
    with Image.open(img_path) as im:
        if im.mode != "RGBA":
            return []
        non_pal: set[tuple[int, int, int]] = set()
        for r, g, b, a in im.get_flattened_data():
            if a > 10 and (r, g, b) not in palette_set:
                non_pal.add((r, g, b))
        if non_pal:
            sample = ", ".join(f"#{r:02X}{g:02X}{b:02X}" for r, g, b in sorted(non_pal)[:4])
            return [f"PALETTE_DRIFT: {rel} has {len(non_pal)} off-palette color(s) (e.g. {sample})"]
    return []


def _check_no_cache_imports(errors: list[str]) -> int:
    checked = 0
    for rel_dir in CACHE_DIRS_NO_IMPORT:
        cache_dir = ROOT_DIR / rel_dir
        checked += 1
        if not cache_dir.is_dir():
            continue
        stray = sorted(str(p.relative_to(ROOT_DIR)) for p in cache_dir.rglob("*.import"))
        if stray:
            sample = ", ".join(stray[:5])
            errors.append(
                f"CACHE_IMPORT: Found {len(stray)} stray .import file(s) inside {rel_dir} (e.g. {sample})"
            )
    return checked


def _check_audio_files(
    errors: list[str],
    bgm_oggs: tuple[str, ...],
    sfx_wavs: tuple[str, ...],
) -> int:
    checked = 0
    for ogg_rel in bgm_oggs:
        ogg_path = ROOT_DIR / ogg_rel
        if not ogg_path.is_file():
            errors.append(f"AUDIO: Missing {ogg_rel}")
        elif ogg_path.stat().st_size < 10 * 1024:
            errors.append(f"AUDIO: {ogg_rel} unexpectedly small ({ogg_path.stat().st_size} B)")
        else:
            with ogg_path.open("rb") as fh:
                magic = fh.read(4)
            if magic != b"OggS":
                errors.append(f"AUDIO: {ogg_rel} invalid OGG header {magic!r} (expected b'OggS')")
            else:
                checked += 1
            imp = ogg_path.with_name(ogg_path.name + ".import")
            if not imp.is_file():
                errors.append(f"AUDIO_IMPORT: Missing {ogg_rel}.import")
            else:
                checked += 1

    for sfx_rel in sfx_wavs:
        wp = ROOT_DIR / sfx_rel
        if not wp.is_file():
            errors.append(f"AUDIO: Missing {sfx_rel}")
            continue
        if wp.stat().st_size < 1024:
            errors.append(f"AUDIO: {sfx_rel} unexpectedly small ({wp.stat().st_size} B)")
            continue
        try:
            with wave.open(str(wp), "rb") as wf:
                ch = wf.getnchannels()
                sw = wf.getsampwidth()
                sr = wf.getframerate()
                nf = wf.getnframes()
                if ch != 1 or sw != 2 or sr != 44100 or nf <= 0:
                    errors.append(
                        f"AUDIO_WAV: {sfx_rel} expected PCM 16-bit mono 44100 Hz, "
                        f"got ch={ch} sw={sw} sr={sr} frames={nf}"
                    )
                else:
                    checked += 1
        except Exception as exc:  # noqa: BLE001
            errors.append(f"AUDIO_WAV: {sfx_rel} invalid WAV header: {exc}")
    return checked


def _check_audio_manifest(errors: list[str], manifest: dict[str, Any]) -> int:
    """Validate all 58/58 audio tracks in MANIFEST v2.0.0: 5 BGM .ogg + 10 SFX loops .ogg + 43 SFX oneshots .wav."""
    checked = 0
    audio_block = manifest.get("audio", {})
    bgm_list = audio_block.get("bgm", [])
    sfx_list = audio_block.get("sfx", [])

    if len(bgm_list) != 5:
        errors.append(f"AUDIO_COUNT: Expected 5 BGM entries, found {len(bgm_list)}")
    if len(sfx_list) != 53:
        errors.append(f"AUDIO_COUNT: Expected 53 SFX entries, found {len(sfx_list)}")

    loop_ogg_count = 0
    oneshot_wav_count = 0

    for item in bgm_list:
        rel = str(item.get("path", ""))
        if not rel.endswith(".ogg"):
            errors.append(f"AUDIO_BGM: Expected .ogg for BGM '{item.get('id')}', got {rel}")
            continue
        p = ROOT_DIR / rel
        if not p.is_file():
            errors.append(f"AUDIO: Missing {rel}")
            continue
        if p.stat().st_size < 10 * 1024:
            errors.append(f"AUDIO: {rel} unexpectedly small ({p.stat().st_size} B)")
            continue
        with p.open("rb") as fh:
            magic = fh.read(4)
        if magic != b"OggS":
            errors.append(f"AUDIO: {rel} invalid OGG header {magic!r}")
        else:
            checked += 1
        if not p.with_name(p.name + ".import").is_file():
            errors.append(f"AUDIO_IMPORT: Missing {rel}.import")
        else:
            checked += 1

    for item in sfx_list:
        sid = str(item.get("id", ""))
        rel = str(item.get("path", ""))
        is_loop = bool(item.get("loop", False))
        p = ROOT_DIR / rel
        if is_loop:
            loop_ogg_count += 1
            if not rel.endswith(".ogg"):
                errors.append(f"AUDIO_LOOP: Expected .ogg for loop SFX '{sid}', got {rel}")
                continue
            if not p.is_file():
                errors.append(f"AUDIO: Missing {rel}")
                continue
            if p.stat().st_size < 1024:
                errors.append(f"AUDIO: {rel} unexpectedly small ({p.stat().st_size} B)")
                continue
            with p.open("rb") as fh:
                magic = fh.read(4)
            if magic != b"OggS":
                errors.append(f"AUDIO: {rel} invalid OGG header {magic!r}")
            else:
                checked += 1
            if not p.with_name(p.name + ".import").is_file():
                errors.append(f"AUDIO_IMPORT: Missing {rel}.import")
            else:
                checked += 1
        else:
            oneshot_wav_count += 1
            if not rel.endswith(".wav"):
                errors.append(f"AUDIO_ONESHOT: Expected .wav for oneshot SFX '{sid}', got {rel}")
                continue
            if not p.is_file():
                errors.append(f"AUDIO: Missing {rel}")
                continue
            if p.stat().st_size < 1024:
                errors.append(f"AUDIO: {rel} unexpectedly small ({p.stat().st_size} B)")
                continue
            try:
                with wave.open(str(p), "rb") as wf:
                    ch = wf.getnchannels()
                    sw = wf.getsampwidth()
                    sr = wf.getframerate()
                    nf = wf.getnframes()
                    if ch != 1 or sw != 2 or sr != 44100 or nf <= 0:
                        errors.append(
                            f"AUDIO_WAV: {rel} expected PCM 16-bit mono 44100 Hz, "
                            f"got ch={ch} sw={sw} sr={sr} frames={nf}"
                        )
                    else:
                        checked += 1
            except Exception as exc:  # noqa: BLE001
                errors.append(f"AUDIO_WAV: {rel} invalid WAV header: {exc}")
            if not p.with_name(p.name + ".import").is_file():
                errors.append(f"AUDIO_IMPORT: Missing {rel}.import")
            else:
                checked += 1

    if loop_ogg_count != 10:
        errors.append(f"AUDIO_COUNT: Expected 10 SFX loops (.ogg), found {loop_ogg_count}")
    if oneshot_wav_count != 43:
        errors.append(f"AUDIO_COUNT: Expected 43 SFX oneshots (.wav), found {oneshot_wav_count}")
    return checked


def _check_no_stray_legacy_files(errors: list[str]) -> int:
    checked = 0
    b_dir = ASSETS_DIR / "sprites" / "buildings"
    stray_arrows = sorted(str(p.relative_to(ROOT_DIR)) for p in b_dir.glob("*_arrow.png"))
    if stray_arrows:
        errors.append(f"LEGACY_ARROW: Found {len(stray_arrows)} stray *_arrow.png file(s): {stray_arrows[:5]}")
    checked += 1

    w2_turret = b_dir / "W2_turret.png"
    if w2_turret.exists():
        errors.append("LEGACY_W2_TURRET: W2_turret.png must not exist")
    checked += 1

    allowed_32x32 = {
        "assets/sprites/buildings/warning_overlay.png",
        "assets/sprites/units/swarmer_ground.png",
        "assets/sprites/units/swarmer_ground_emissive.png",
    }
    stray_32: list[str] = []
    for png in sorted(ASSETS_DIR.rglob("*.png")):
        rel = png.relative_to(ROOT_DIR).as_posix()
        is_belt_icon = rel.startswith("assets/icons/resources/") and rel.endswith("_belt.png")
        with Image.open(png) as im:
            if im.size == (32, 32) and rel not in allowed_32x32 and not is_belt_icon:
                stray_32.append(rel)
        checked += 1
    if stray_32:
        errors.append(f"LEGACY_32X32: Found {len(stray_32)} stray 32x32 PNG(s): {stray_32[:10]}")
    return checked


def _check_audio_gate0(errors: list[str]) -> int:
    return _check_audio_files(errors, (GATE0_HD_BGM_OGG,), GATE0_HD_SFX_WAVS)


def _check_v51_sprite(
    img_path: Path,
    expected_size: tuple[int, int],
    is_diffuse: bool,
    min_colors: int,
    palette_set: set[tuple[int, int, int]] | None,
    errors: list[str],
    warnings: list[str],
    check_import: bool = True,
) -> None:
    errors.extend(
        _analyze_hd_png(
            img_path,
            expected_size,
            is_diffuse=is_diffuse,
            warnings=warnings,
            check_mipmap=False,
            min_colors=min_colors,
            strict_alpha_fringe=True,
            require_non_empty=is_diffuse,
        )
    )
    if check_import and img_path.is_file():
        imp_path = img_path.with_name(img_path.name + ".import")
        if not imp_path.is_file():
            errors.append(f"IMPORT_MISSING: {img_path.relative_to(ROOT_DIR)}.import")
    if palette_set is not None:
        errors.extend(_check_palette_adherence(img_path, palette_set))


def _validate_building_entry(
    b: dict[str, Any],
    errors: list[str],
    warnings: list[str],
    palette_set: set[tuple[int, int, int]] | None = None,
    base_tile_px: int = 64,
) -> int:
    checked = 0
    bid = str(b.get("building_id", ""))
    size_px_raw = b.get("size_px", [base_tile_px, base_tile_px])
    exp_sz = (int(size_px_raw[0]), int(size_px_raw[1]))
    layers = b.get("layers", {})

    if "arrow" in layers:
        errors.append(f"MANIFEST: Building {bid} has legacy layers.arrow")
    if bid == "W2" and "turret" in layers:
        errors.append("MANIFEST: Building W2 must not have layers.turret")

    # ui_icon_path (64x64)
    icon_rel = str(b.get("ui_icon_path", ""))
    if not icon_rel:
        errors.append(f"MANIFEST: Building {bid} missing ui_icon_path")
    else:
        _check_v51_sprite(ROOT_DIR / icon_rel, (64, 64), True, 4, palette_set, errors, warnings)
        checked += 1

    # idle (required)
    idle_rel = str(layers.get("idle", ""))
    if not idle_rel:
        errors.append(f"MANIFEST: Building {bid} missing layers.idle")
    else:
        _check_v51_sprite(ROOT_DIR / idle_rel, exp_sz, True, 6, palette_set, errors, warnings)
        checked += 1

    # active, top, fill_gauge
    for k, min_c in (("active", 6), ("top", 4), ("fill_gauge", 2)):
        if k in layers:
            rel = str(layers[k])
            _check_v51_sprite(ROOT_DIR / rel, exp_sz, True, min_c, palette_set, errors, warnings)
            checked += 1

    # dock & tread (conveyor belts)
    if "dock" in layers:
        _check_v51_sprite(ROOT_DIR / str(layers["dock"]), exp_sz, True, 4, palette_set, errors, warnings)
        checked += 1
    if "tread" in layers:
        _check_v51_sprite(ROOT_DIR / str(layers["tread"]), exp_sz, True, 4, palette_set, errors, warnings)
        checked += 1

    # atlas (256x256 connected wall atlas)
    if "atlas" in layers:
        _check_v51_sprite(ROOT_DIR / str(layers["atlas"]), (256, 256), True, 6, palette_set, errors, warnings)
        checked += 1

    # shapes (5 junctions for V1/V3/V12/V8a/V8b/V13)
    if "shapes" in layers and isinstance(layers["shapes"], dict):
        for s_key, s_rel in layers["shapes"].items():
            sp = ROOT_DIR / str(s_rel)
            _check_v51_sprite(sp, exp_sz, True, 6, palette_set, errors, warnings)
            checked += 1
            shape_em = sp.with_name(f"{sp.stem}_emissive.png")
            if shape_em.is_file():
                _check_v51_sprite(shape_em, exp_sz, False, 1, palette_set, errors, warnings)
                errors.extend(_check_emissive_budget(shape_em, ART_LOCK_EARTHY_MAX_EMISSIVE_PCT))
                checked += 2

    # tread_shapes (6 x 8-frame strips 512x64)
    if "tread_shapes" in layers and isinstance(layers["tread_shapes"], dict):
        for t_key, t_rel in layers["tread_shapes"].items():
            _check_v51_sprite(ROOT_DIR / str(t_rel), (512, 64), True, 4, palette_set, errors, warnings)
            checked += 1

    # turret (exact turret_size_px)
    if "turret" in layers:
        t_raw = b.get("turret_size_px", size_px_raw)
        t_sz = (int(t_raw[0]), int(t_raw[1]))
        _check_v51_sprite(ROOT_DIR / str(layers["turret"]), t_sz, True, 4, palette_set, errors, warnings)
        checked += 1

    # emissive (<= 5.0% budget)
    if "emissive" in layers:
        em_p = ROOT_DIR / str(layers["emissive"])
        _check_v51_sprite(em_p, exp_sz, False, 1, palette_set, errors, warnings)
        errors.extend(_check_emissive_budget(em_p, ART_LOCK_EARTHY_MAX_EMISSIVE_PCT))
        checked += 2

    # warning overlay (32x32 shared)
    if "warning" in layers:
        _check_v51_sprite(ROOT_DIR / str(layers["warning"]), (32, 32), True, 3, palette_set, errors, warnings)
        checked += 1

    return checked


def validate_scope(
    scope: str,
    check_kpi_v6: bool = False,
    check_v61_strict: bool = False,
    screenshot_dir: Path | None = None,
) -> tuple[int, list[str], list[str]]:
    errors: list[str] = []
    warnings: list[str] = []
    checked = 0

    if not MANIFEST_PATH.is_file():
        return 0, [f"MANIFEST: Missing {MANIFEST_PATH.relative_to(ROOT_DIR)}"], warnings

    try:
        manifest: dict[str, Any] = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    except Exception as exc:  # noqa: BLE001
        return 0, [f"MANIFEST: Invalid JSON: {exc}"], warnings

    checked += _check_fonts(errors, manifest)

    buildings_by_id: dict[str, dict[str, Any]] = {
        str(b.get("building_id", "")): b for b in manifest.get("buildings", [])
    }
    units_by_id: dict[str, dict[str, Any]] = {
        str(u.get("unit_id", "")): u for u in manifest.get("units", [])
    }

    if scope == "v6_gate_b":
        checked += _check_licenses_and_budget(errors)
        checked += _check_no_cache_imports(errors)
        checked += _check_audio_manifest(errors, manifest)

        palette_set = _load_nordic_palette()
        if palette_set is None:
            errors.append("PALETTE_LOAD: Could not import tools/blender_forge/nordic_palette.py")
        else:
            checked += _check_anti_clone_palette(palette_set, errors)

        extra_bayer_imgs: list[Path] = []
        terr_shot = ROOT_DIR / "qa-reports" / "screenshots" / "v6_gate_b" / "v6_terrain_only.png"
        if terr_shot.is_file():
            extra_bayer_imgs.append(terr_shot)
        checked += _check_zero_bayer(errors, extra_bayer_imgs)

        # 1. 7 UI 9-slice (64x64) + 5 HUD icons (20x20)
        for ui_rel in GATE0_CYBER_UI_TEXTURES:
            _check_v51_sprite(ROOT_DIR / ui_rel, (64, 64), True, 4, palette_set, errors, warnings)
            checked += 1
        for hud_rel in V6_HUD_ICONS:
            _check_v51_sprite(ROOT_DIR / hud_rel, (20, 20), True, 2, palette_set, errors, warnings)
            checked += 1

        # 2. 6 Biomes x 4 variants (64x64, luma spread < 2.0%), looping water(5) + lava(5), gravel
        for bm_id in V6_BIOMES:
            variant_lumas: list[float] = []
            for suf in ("a", "b", "c", "d"):
                tp = ASSETS_DIR / "tiles" / f"biome_{bm_id}_{suf}.png"
                _check_v51_sprite(tp, (64, 64), True, 4, palette_set, errors, warnings)
                if tp.is_file():
                    with Image.open(tp) as im:
                        px_data = list(im.get_flattened_data())
                        if px_data:
                            avg_luma = sum(
                                (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255.0
                                for r, g, b, _a in px_data
                            ) / float(len(px_data))
                            variant_lumas.append(avg_luma * 100.0)
                checked += 1
            if len(variant_lumas) == 4 and (max(variant_lumas) - min(variant_lumas)) >= 2.0:
                errors.append(
                    f"BIOME_LUMA: Biome {bm_id} a..d luma diff {max(variant_lumas) - min(variant_lumas):.2f}% >= 2.0%"
                )
            checked += 1

        for liq in ("water", "lava"):
            for sh in ("deep", "shore_n", "shore_e", "shore_s", "shore_w"):
                _check_v51_sprite(ASSETS_DIR / "tiles" / f"{liq}_{sh}.png", (64, 64), True, 4, palette_set, errors, warnings)
                checked += 1
        _check_v51_sprite(ASSETS_DIR / "tiles" / "gravel_road.png", (64, 64), True, 4, palette_set, errors, warnings)
        _check_v51_sprite(ASSETS_DIR / "tiles" / "gravel_road_atlas.png", (256, 256), True, 4, palette_set, errors, warnings)
        checked += 2

        # 3. 4 Core Ores (64x64 deposit + 64x64 icon + 32x32 _belt)
        for rid in V6_GATE_B_ORES:
            _check_v51_sprite(ASSETS_DIR / "tiles" / f"deposit_{rid}.png", (64, 64), True, 4, palette_set, errors, warnings)
            _check_v51_sprite(ASSETS_DIR / "icons" / "resources" / f"{rid}.png", (64, 64), True, 4, palette_set, errors, warnings)
            _check_v51_sprite(ASSETS_DIR / "icons" / "resources" / f"{rid}_belt.png", (32, 32), True, 3, palette_set, errors, warnings)
            checked += 3

        # 4. 20 Primary M1 Buildings + Icons + player_drone
        for bid in V6_GATE_B_BUILDINGS:
            if bid in buildings_by_id:
                checked += _validate_building_entry(
                    buildings_by_id[bid], errors, warnings, palette_set=palette_set, base_tile_px=64
                )
            else:
                errors.append(f"MANIFEST: Gate B building '{bid}' missing from MANIFEST.json")
        checked += _check_silhouette_cutouts(list(V6_GATE_B_BUILDINGS), errors, warnings)

        _check_v51_sprite(ASSETS_DIR / "sprites" / "units" / "player_drone.png", (44, 44), True, 4, palette_set, errors, warnings)
        pd_em = ASSETS_DIR / "sprites" / "units" / "player_drone_emissive.png"
        _check_v51_sprite(pd_em, (44, 44), False, 1, palette_set, errors, warnings)
        errors.extend(_check_emissive_budget(pd_em, ART_LOCK_EARTHY_MAX_EMISSIVE_PCT))
        checked += 3

        if check_kpi_v6:
            checked += _check_kpi_v6(ROOT_DIR / "qa-reports" / "screenshots" / "v6_gate_b", errors, warnings)

        return checked, errors, warnings

    if scope == "art_lock_earthy":
        checked += _check_licenses_and_budget(errors)
        checked += _check_no_cache_imports(errors)
        checked += _check_audio_files(errors, GATE0_CYBER_BGM_OGGS, GATE0_CYBER_SFX_WAVS)

        palette_set = _load_earthy_palette()
        if palette_set is None:
            errors.append("PALETTE_LOAD: Could not import tools/blender_forge/earthy_palette.py")

        # 1. Verify ALL 19/19 deposit_*.png exist on disk and are exact 64x64 (0 legacy 32x32)
        disk_deposits = sorted((ASSETS_DIR / "tiles").glob("deposit_*.png"))
        if len(disk_deposits) != 19:
            errors.append(f"DEPOSITS_COUNT: Expected 19 deposit_*.png files, found {len(disk_deposits)}")
        for dp in disk_deposits:
            errors.extend(
                _analyze_hd_png(
                    dp,
                    (64, 64),
                    is_diffuse=True,
                    warnings=warnings,
                    check_mipmap=False,
                    min_colors=4,
                    strict_alpha_fringe=True,
                )
            )
            if palette_set is not None:
                errors.extend(_check_palette_adherence(dp, palette_set))
            checked += 1
        for dep_id in ART_LOCK_EARTHY_DEPOSITS:
            dp = ASSETS_DIR / "tiles" / f"deposit_{dep_id}.png"
            if not dp.is_file():
                errors.append(f"MISSING: assets/tiles/deposit_{dep_id}.png")
                checked += 1

        # 2. Verify diffuse sprites, connected atlases, biomes, water, props
        for rel, exp_sz, min_c in ART_LOCK_EARTHY_DIFFUSE:
            p = ROOT_DIR / rel
            errors.extend(
                _analyze_hd_png(
                    p,
                    exp_sz,
                    is_diffuse=True,
                    warnings=warnings,
                    check_mipmap=False,
                    min_colors=min_c,
                    strict_alpha_fringe=True,
                )
            )
            if palette_set is not None:
                errors.extend(_check_palette_adherence(p, palette_set))
            checked += 1

        # 3. Verify emissive masks (64x64+ scale, <= 5.0%, 0 fringe, palette adherence)
        for em_rel, exp_sz in ART_LOCK_EARTHY_EMISSIVES:
            em_p = ROOT_DIR / em_rel
            errors.extend(
                _analyze_hd_png(
                    em_p,
                    exp_sz,
                    is_diffuse=False,
                    warnings=warnings,
                    check_mipmap=False,
                    strict_alpha_fringe=True,
                )
            )
            errors.extend(_check_emissive_budget(em_p, ART_LOCK_EARTHY_MAX_EMISSIVE_PCT))
            if palette_set is not None:
                errors.extend(_check_palette_adherence(em_p, palette_set))
            checked += 2

        # 4. Verify 20 resource icons (64x64 + 28x28 _belt)
        for rid in ART_LOCK_EARTHY_RESOURCES:
            icon_p = ASSETS_DIR / "icons" / "resources" / f"{rid}.png"
            belt_p = ASSETS_DIR / "icons" / "resources" / f"{rid}_belt.png"
            errors.extend(
                _analyze_hd_png(
                    icon_p, (64, 64), is_diffuse=True, warnings=warnings,
                    check_mipmap=False, min_colors=4, strict_alpha_fringe=True,
                )
            )
            errors.extend(
                _analyze_hd_png(
                    belt_p, (28, 28), is_diffuse=True, warnings=warnings,
                    check_mipmap=False, min_colors=4, strict_alpha_fringe=True,
                )
            )
            if palette_set is not None:
                errors.extend(_check_palette_adherence(icon_p, palette_set))
                errors.extend(_check_palette_adherence(belt_p, palette_set))
            checked += 2

        # 5. Verify 12 building icons (64x64)
        for bid in ART_LOCK_EARTHY_BUILDING_ICONS:
            p = ASSETS_DIR / "icons" / "buildings" / f"{bid}.png"
            errors.extend(
                _analyze_hd_png(
                    p, (64, 64), is_diffuse=True, warnings=warnings,
                    check_mipmap=False, min_colors=4, strict_alpha_fringe=True,
                )
            )
            if palette_set is not None:
                errors.extend(_check_palette_adherence(p, palette_set))
            checked += 1

        # 6. Verify 7 UI 9-slice textures (64x64)
        for ui_rel in GATE0_CYBER_UI_TEXTURES:
            up = ROOT_DIR / ui_rel
            errors.extend(
                _analyze_hd_png(
                    up, (64, 64), is_diffuse=True, warnings=warnings,
                    check_mipmap=False, min_colors=4, strict_alpha_fringe=True,
                )
            )
            if palette_set is not None:
                errors.extend(_check_palette_adherence(up, palette_set))
            checked += 1

        return checked, errors, warnings

    if scope == "gate0_jx128":
        checked += _check_licenses_and_budget(errors)
        checked += _check_no_cache_imports(errors)
        checked += _check_audio_files(errors, GATE0_CYBER_BGM_OGGS, GATE0_CYBER_SFX_WAVS)

        for rel, exp_sz, is_diff, req_alpha, min_c in GATE0_JX128_DIFFUSE_ASSETS:
            errors.extend(
                _analyze_hd_png(
                    ROOT_DIR / rel,
                    exp_sz,
                    is_diffuse=is_diff,
                    warnings=warnings,
                    check_mipmap=True,
                    min_colors=min_c,
                    strict_alpha_fringe=True,
                    require_alpha_transparent=req_alpha,
                    allow_full_bleed_opaque=not req_alpha,
                )
            )
            checked += 1

        for em_rel, exp_sz in GATE0_JX128_EMISSIVES:
            em_p = ROOT_DIR / em_rel
            errors.extend(
                _analyze_hd_png(
                    em_p,
                    exp_sz,
                    is_diffuse=False,
                    warnings=warnings,
                    check_mipmap=True,
                    strict_alpha_fringe=True,
                )
            )
            errors.extend(_check_emissive_budget(em_p, GATE0_JX128_MAX_EMISSIVE_PCT))
            checked += 2

        for bid in GATE0_HD_BUILDING_ICONS:
            p = ASSETS_DIR / "icons" / "buildings" / f"{bid}.png"
            errors.extend(
                _analyze_hd_png(
                    p,
                    (64, 64),
                    is_diffuse=True,
                    warnings=warnings,
                    check_mipmap=True,
                    strict_alpha_fringe=True,
                )
            )
            checked += 1

        for rid in GATE0_HD_RESOURCES:
            icon_p = ASSETS_DIR / "icons" / "resources" / f"{rid}.png"
            belt_p = ASSETS_DIR / "icons" / "resources" / f"{rid}_belt.png"
            errors.extend(
                _analyze_hd_png(
                    icon_p,
                    (64, 64),
                    is_diffuse=True,
                    warnings=warnings,
                    check_mipmap=True,
                    strict_alpha_fringe=True,
                )
            )
            errors.extend(
                _analyze_hd_png(
                    belt_p,
                    (48, 48),
                    is_diffuse=True,
                    warnings=warnings,
                    check_mipmap=True,
                    strict_alpha_fringe=True,
                )
            )
            checked += 2

        for ui_rel in GATE0_CYBER_UI_TEXTURES:
            errors.extend(
                _analyze_hd_png(
                    ROOT_DIR / ui_rel,
                    (64, 64),
                    is_diffuse=True,
                    warnings=warnings,
                    check_mipmap=True,
                    min_colors=6,
                    strict_alpha_fringe=True,
                )
            )
            checked += 1

        errors.extend(
            _check_belt_no_static_chevron(
                ASSETS_DIR / "sprites" / "buildings" / "V1_idle.png",
                allow_parallel_maglev_rails=True,
            )
        )
        checked += 1
        return checked, errors, warnings

    if scope in ("gate0_cyber", "gate0_sharp"):
        is_sharp = scope == "gate0_sharp"
        emissive_limit = GATE0_SHARP_MAX_EMISSIVE_PCT if is_sharp else GATE0_CYBER_MAX_EMISSIVE_PCT
        checked += _check_licenses_and_budget(errors)
        checked += _check_no_cache_imports(errors)
        checked += _check_audio_files(errors, GATE0_CYBER_BGM_OGGS, GATE0_CYBER_SFX_WAVS)

        for bid, exp_sz in GATE0_HD_BUILDINGS.items():
            p = ASSETS_DIR / "sprites" / "buildings" / f"{bid}_idle.png"
            errors.extend(
                _analyze_hd_png(
                    p,
                    exp_sz,
                    is_diffuse=True,
                    warnings=warnings,
                    check_mipmap=True,
                    strict_alpha_fringe=True,
                )
            )
            checked += 1

        for rel, exp_sz, is_diff in GATE0_CYBER_OVERLAYS:
            errors.extend(
                _analyze_hd_png(
                    ROOT_DIR / rel,
                    exp_sz,
                    is_diffuse=is_diff,
                    warnings=warnings,
                    check_mipmap=True,
                    strict_alpha_fringe=True,
                )
            )
            checked += 1

        for rel, exp_sz, is_diff in GATE0_HD_UNITS:
            errors.extend(
                _analyze_hd_png(
                    ROOT_DIR / rel,
                    exp_sz,
                    is_diffuse=is_diff,
                    warnings=warnings,
                    check_mipmap=True,
                    strict_alpha_fringe=True,
                )
            )
            checked += 1

        for rel, exp_sz, is_diff in GATE0_HD_TILES:
            req_alpha = is_sharp and (rel in GATE0_SHARP_ALPHA_DEPOSITS)
            allow_opaque = (not is_sharp) or (rel in GATE0_SHARP_OPAQUE_VEINS) or (not req_alpha)
            errors.extend(
                _analyze_hd_png(
                    ROOT_DIR / rel,
                    exp_sz,
                    is_diffuse=is_diff,
                    warnings=warnings,
                    check_mipmap=True,
                    strict_alpha_fringe=True,
                    require_alpha_transparent=req_alpha,
                    allow_full_bleed_opaque=allow_opaque,
                )
            )
            checked += 1

        if is_sharp:
            for rel, exp_sz, is_diff, req_alpha in GATE0_SHARP_EXTRA_ASSETS:
                errors.extend(
                    _analyze_hd_png(
                        ROOT_DIR / rel,
                        exp_sz,
                        is_diffuse=is_diff,
                        warnings=warnings,
                        check_mipmap=True,
                        strict_alpha_fringe=True,
                        require_alpha_transparent=req_alpha,
                        allow_full_bleed_opaque=not req_alpha,
                    )
                )
                checked += 1

        for bid in GATE0_HD_BUILDING_ICONS:
            p = ASSETS_DIR / "icons" / "buildings" / f"{bid}.png"
            errors.extend(
                _analyze_hd_png(
                    p,
                    (64, 64),
                    is_diffuse=True,
                    warnings=warnings,
                    check_mipmap=True,
                    strict_alpha_fringe=True,
                )
            )
            checked += 1

        for rid in GATE0_HD_RESOURCES:
            icon_p = ASSETS_DIR / "icons" / "resources" / f"{rid}.png"
            belt_p = ASSETS_DIR / "icons" / "resources" / f"{rid}_belt.png"
            errors.extend(
                _analyze_hd_png(
                    icon_p,
                    (64, 64),
                    is_diffuse=True,
                    warnings=warnings,
                    check_mipmap=True,
                    strict_alpha_fringe=True,
                )
            )
            errors.extend(
                _analyze_hd_png(
                    belt_p,
                    (32, 32),
                    is_diffuse=True,
                    warnings=warnings,
                    check_mipmap=True,
                    strict_alpha_fringe=True,
                )
            )
            checked += 2

        for ui_rel in GATE0_CYBER_UI_TEXTURES:
            errors.extend(
                _analyze_hd_png(
                    ROOT_DIR / ui_rel,
                    (64, 64),
                    is_diffuse=True,
                    warnings=warnings,
                    check_mipmap=True,
                    min_colors=6,
                    strict_alpha_fringe=True,
                )
            )
            checked += 1

        for em_rel in GATE0_CYBER_EMISSIVES:
            errors.extend(_check_emissive_budget(ROOT_DIR / em_rel, emissive_limit))
            checked += 1

        errors.extend(
            _check_belt_no_static_chevron(
                ASSETS_DIR / "sprites" / "buildings" / "V1_idle.png",
                allow_parallel_maglev_rails=True,
            )
        )
        checked += 1
        return checked, errors, warnings

    if scope == "gate0":
        checked += _check_licenses_and_budget(errors)
        checked += _check_audio_gate0(errors)

        for bid, exp_sz in GATE0_HD_BUILDINGS.items():
            p = ASSETS_DIR / "sprites" / "buildings" / f"{bid}_idle.png"
            errors.extend(_analyze_hd_png(p, exp_sz, is_diffuse=True, warnings=warnings, check_mipmap=True))
            checked += 1

        for rel, exp_sz, is_diff in GATE0_HD_OVERLAYS:
            errors.extend(
                _analyze_hd_png(ROOT_DIR / rel, exp_sz, is_diffuse=is_diff, warnings=warnings, check_mipmap=True)
            )
            checked += 1

        for rel, exp_sz, is_diff in GATE0_HD_UNITS:
            errors.extend(
                _analyze_hd_png(ROOT_DIR / rel, exp_sz, is_diffuse=is_diff, warnings=warnings, check_mipmap=True)
            )
            checked += 1

        for rel, exp_sz, is_diff in GATE0_HD_TILES:
            errors.extend(
                _analyze_hd_png(ROOT_DIR / rel, exp_sz, is_diffuse=is_diff, warnings=warnings, check_mipmap=True)
            )
            checked += 1

        for bid in GATE0_HD_BUILDING_ICONS:
            p = ASSETS_DIR / "icons" / "buildings" / f"{bid}.png"
            errors.extend(_analyze_hd_png(p, (64, 64), is_diffuse=True, warnings=warnings, check_mipmap=True))
            checked += 1

        for rid in GATE0_HD_RESOURCES:
            icon_p = ASSETS_DIR / "icons" / "resources" / f"{rid}.png"
            belt_p = ASSETS_DIR / "icons" / "resources" / f"{rid}_belt.png"
            errors.extend(_analyze_hd_png(icon_p, (64, 64), is_diffuse=True, warnings=warnings, check_mipmap=True))
            errors.extend(_analyze_hd_png(belt_p, (32, 32), is_diffuse=True, warnings=warnings, check_mipmap=True))
            checked += 2

        errors.extend(_check_belt_no_static_chevron(ASSETS_DIR / "sprites" / "buildings" / "V1_idle.png"))
        checked += 1
        return checked, errors, warnings

    if scope == "wave1":
        for bid in WAVE1_BUILDINGS:
            if bid not in buildings_by_id:
                errors.append(f"MANIFEST: Wave 1 building '{bid}' missing from MANIFEST.json")
                continue
            checked += _validate_building_entry(buildings_by_id[bid], errors, warnings)

        for rel, exp_sz in WAVE1_OVERLAYS:
            errors.extend(_analyze_pixel_art(ROOT_DIR / rel, exp_sz, check_quality=False))
            checked += 1

        pd = units_by_id.get("player_drone")
        if pd is None:
            errors.append("MANIFEST: Unit 'player_drone' missing from MANIFEST.json")
        else:
            pd_sz = (int(pd["size_px"][0]), int(pd["size_px"][1]))
            errors.extend(_analyze_pixel_art(ROOT_DIR / str(pd["sprite_path"]), pd_sz, check_quality=True))
            errors.extend(
                _analyze_pixel_art(
                    ASSETS_DIR / "sprites" / "units" / "player_drone_emissive.png",
                    pd_sz,
                    check_quality=False,
                )
            )
            checked += 2

        for rel, exp_sz, check_q in WAVE1_TILES:
            errors.extend(_analyze_pixel_art(ROOT_DIR / rel, exp_sz, check_quality=check_q))
            checked += 1

        errors.extend(_check_belt_no_static_chevron(ASSETS_DIR / "sprites" / "buildings" / "V1_idle.png"))
        checked += 1
        return checked, errors, warnings

    # scope == "buildings" or scope == "all" (MANIFEST v3.1.0 & DESIGN.md v6.0/v6.1 Nordic Slate & Copper)
    if str(manifest.get("schema_version", "")) != "3.1.0":
        errors.append(f"MANIFEST: Expected schema_version '3.1.0', got {manifest.get('schema_version')!r}")
    if "DESIGN.md v6." not in str(manifest.get("source_of_truth", "")):
        errors.append(f"MANIFEST: Expected source_of_truth referencing 'DESIGN.md v6.0' or 'DESIGN.md v6.1', got {manifest.get('source_of_truth')!r}")
    base_tile_px = int(manifest.get("base_tile_px", 0))
    if base_tile_px != 64:
        errors.append(f"MANIFEST: Expected base_tile_px == 64, got {base_tile_px}")

    palette_set = _load_nordic_palette()
    if palette_set is None:
        errors.append("PALETTE_LOAD: Could not import tools/blender_forge/nordic_palette.py")
    else:
        checked += _check_anti_clone_palette(palette_set, errors)

    if len(buildings_by_id) != 81:
        errors.append(f"MANIFEST: Expected 81 buildings, found {len(buildings_by_id)}")

    for bid in sorted(buildings_by_id.keys()):
        checked += _validate_building_entry(
            buildings_by_id[bid],
            errors,
            warnings,
            palette_set=palette_set,
            base_tile_px=base_tile_px if base_tile_px > 0 else 64,
        )

    for wall_bid in V6_WALL_ATLAS_BUILDINGS:
        _check_v51_sprite(ASSETS_DIR / "sprites" / "buildings" / f"{wall_bid}_atlas.png", (256, 256), True, 6, palette_set, errors, warnings)
        checked += 1

    checked += _check_silhouette_cutouts(sorted(buildings_by_id.keys()), errors, warnings)

    for belt_id in ("V1", "V3", "V12"):
        errors.extend(
            _check_belt_no_static_chevron(
                ASSETS_DIR / "sprites" / "buildings" / f"{belt_id}_idle.png",
                allow_parallel_maglev_rails=True,
            )
        )
        checked += 1

    if scope == "buildings":
        return checked, errors, warnings

    # scope == "all" (100% Nordic Slate & Copper v6.0 Full Rollout)
    checked += _check_licenses_and_budget(errors)
    checked += _check_no_cache_imports(errors)
    checked += _check_no_stray_legacy_files(errors)
    checked += _check_audio_manifest(errors, manifest)
    extra_bayer_imgs_all: list[Path] = []
    terr_final = ROOT_DIR / "qa-reports" / "screenshots" / "v6_final" / "v6_terrain_only.png"
    if terr_final.is_file():
        extra_bayer_imgs_all.append(terr_final)
    checked += _check_zero_bayer(errors, extra_bayer_imgs_all)

    # 1. Biomes (6 biomes x 4 variants 64x64, luma diff < 2.0%) + gravel_road + gravel_road_atlas
    biomes = manifest.get("biomes", [])
    if len(biomes) != 6:
        errors.append(f"MANIFEST: Expected 6 biomes, found {len(biomes)}")
    for bm in biomes:
        bm_id = str(bm.get("id", ""))
        bm_sz = (int(bm["size_px"][0]), int(bm["size_px"][1]))
        if bm_sz != (64, 64):
            errors.append(f"MANIFEST: Biome {bm_id} expected size_px [64, 64], got {bm_sz}")
        tiles_map = bm.get("tiles", {})
        variant_lumas: list[float] = []
        for tkey in ("ground_a", "ground_b", "ground_c", "ground_d"):
            rel = str(tiles_map.get(tkey, ""))
            if not rel:
                errors.append(f"MANIFEST: Biome {bm_id} missing tiles.{tkey}")
                continue
            tp = ROOT_DIR / rel
            _check_v51_sprite(tp, (64, 64), True, 4, palette_set, errors, warnings)
            if tp.is_file():
                with Image.open(tp) as im:
                    px_data = list(im.get_flattened_data())
                    if px_data:
                        avg_luma = sum(
                            (0.2126 * r + 0.7152 * g + 0.0722 * b) / 255.0
                            for r, g, b, _a in px_data
                        ) / float(len(px_data))
                        variant_lumas.append(avg_luma * 100.0)
            checked += 1
        if len(variant_lumas) == 4:
            spread = max(variant_lumas) - min(variant_lumas)
            if spread >= 2.0:
                errors.append(
                    f"BIOME_LUMA: Biome {bm_id} a..d luma diff {spread:.2f}% >= 2.0% limit"
                )
            checked += 1

    # 2. World tiles: water (5), lava (5), gravel (2), props (7), deposits (19)
    world_tiles = manifest.get("world_tiles", {})
    for wt_rel in world_tiles.get("water", []):
        _check_v51_sprite(ROOT_DIR / str(wt_rel), (64, 64), True, 4, palette_set, errors, warnings)
        checked += 1
    for lv_rel in world_tiles.get("lava", []):
        _check_v51_sprite(ROOT_DIR / str(lv_rel), (64, 64), True, 4, palette_set, errors, warnings)
        checked += 1
    for gr_rel in world_tiles.get("gravel", []):
        exp_gr = (256, 256) if "atlas" in str(gr_rel) else (64, 64)
        _check_v51_sprite(ROOT_DIR / str(gr_rel), exp_gr, True, 4, palette_set, errors, warnings)
        checked += 1
    props_list = world_tiles.get("props", [])
    if len(props_list) != 18:
        errors.append(f"PROPS_COUNT: Expected 18 props (3 per biome x 6 biomes), found {len(props_list)}")
    for pr_rel in props_list:
        _check_v51_sprite(ROOT_DIR / str(pr_rel), (64, 64), True, 4, palette_set, errors, warnings)
        checked += 1

    dep_manifest = world_tiles.get("deposits", [])
    if len(dep_manifest) != 19:
        errors.append(f"DEPOSITS_MANIFEST: Expected 19 deposits in world_tiles.deposits, found {len(dep_manifest)}")
    disk_deposits = sorted((ASSETS_DIR / "tiles").glob("deposit_*.png"))
    if len(disk_deposits) != 19:
        errors.append(f"DEPOSITS_DISK: Expected 19 deposit_*.png files, found {len(disk_deposits)}")
    for dp_rel in dep_manifest:
        _check_v51_sprite(ROOT_DIR / str(dp_rel), (64, 64), True, 4, palette_set, errors, warnings)
        checked += 1

    # 3. Resources (54/54: 64x64 UI icon + 32x32 _belt)
    resources = manifest.get("resources", [])
    if len(resources) != 54:
        errors.append(f"MANIFEST: Expected 54 resources, found {len(resources)}")
    for res in resources:
        rid = str(res.get("id", ""))
        b_sz = (int(res["belt_size_px"][0]), int(res["belt_size_px"][1]))
        i_sz = (int(res["icon_size_px"][0]), int(res["icon_size_px"][1]))
        if b_sz != (32, 32):
            errors.append(f"MANIFEST: Resource {rid} expected belt_size_px [32, 32], got {b_sz}")
        if i_sz != (64, 64):
            errors.append(f"MANIFEST: Resource {rid} expected icon_size_px [64, 64], got {i_sz}")
        _check_v51_sprite(ROOT_DIR / str(res["belt_sprite_path"]), (32, 32), True, 3, palette_set, errors, warnings)
        _check_v51_sprite(ROOT_DIR / str(res["ui_icon_path"]), (64, 64), True, 4, palette_set, errors, warnings)
        checked += 2
        if int(res.get("tier", 1)) == 0 and rid not in ("water", "lava"):
            dep_path = ASSETS_DIR / "tiles" / f"deposit_{rid}.png"
            _check_v51_sprite(dep_path, (64, 64), True, 4, palette_set, errors, warnings)
            checked += 1

    # 4. Units (17/17: exact size_px from MANIFEST + _emissive <= 5.0%)
    units = manifest.get("units", [])
    if len(units) != 17:
        errors.append(f"MANIFEST: Expected 17 units, found {len(units)}")
    for u in units:
        uid = str(u.get("unit_id", ""))
        u_sz = (int(u["size_px"][0]), int(u["size_px"][1]))
        up = ROOT_DIR / str(u["sprite_path"])
        _check_v51_sprite(up, u_sz, True, 4, palette_set, errors, warnings)
        checked += 1
        em_rel = str(u.get("emissive_path", f"assets/sprites/units/{uid}_emissive.png"))
        em_p = ROOT_DIR / em_rel
        _check_v51_sprite(em_p, u_sz, False, 1, palette_set, errors, warnings)
        errors.extend(_check_emissive_budget(em_p, ART_LOCK_EARTHY_MAX_EMISSIVE_PCT))
        checked += 2

    # 5. UI 9-slice textures (7 files, 64x64) + 5 HUD icons (20x20)
    for ui_rel in GATE0_CYBER_UI_TEXTURES:
        _check_v51_sprite(ROOT_DIR / ui_rel, (64, 64), True, 4, palette_set, errors, warnings)
        checked += 1
    for hud_rel in V6_HUD_ICONS:
        _check_v51_sprite(ROOT_DIR / hud_rel, (20, 20), True, 2, palette_set, errors, warnings)
        checked += 1

    kpi_shot_dir = (
        screenshot_dir
        if screenshot_dir is not None
        else (ROOT_DIR / "qa-reports" / "screenshots" / ("v6_1_final" if check_v61_strict else "v6_final"))
    )
    if check_kpi_v6:
        checked += _check_kpi_v6(kpi_shot_dir, errors, warnings)
    if check_v61_strict:
        checked += _check_v61_strict(manifest, kpi_shot_dir, errors)

    return checked, errors, warnings


def _file_md5(path: Path) -> str:
    return hashlib.md5(path.read_bytes()).hexdigest()


def _opaque_edge_span(im: Image.Image, edge: str) -> tuple[int, int] | None:
    w, h = im.size
    px = im.load()
    if edge == "E":
        coords = [y for y in range(h) if px[w - 1, y][3] > 10]
    elif edge == "W":
        coords = [y for y in range(h) if px[0, y][3] > 10]
    elif edge == "N":
        coords = [x for x in range(w) if px[x, 0][3] > 10]
    elif edge == "S":
        coords = [x for x in range(w) if px[x, h - 1][3] > 10]
    else:
        coords = []
    if not coords:
        return None
    return min(coords), max(coords)


def _check_v61_strict(manifest: dict[str, Any], shot_dir: Path, errors: list[str]) -> int:
    """v6.1 6 Hard-Fail Gates: Purple/Teal <=3%, White #C8D4DC <=22%, Unique MD5, Belt Corner <=1px, 8F Tread Continuity, Full-Bleed Menu & 2:1 Scale."""
    checked = 0
    bldg_dir = ASSETS_DIR / "sprites" / "buildings"
    unit_dir = ASSETS_DIR / "sprites" / "units"
    tiles_dir = ASSETS_DIR / "tiles"
    res_icon_dir = ASSETS_DIR / "icons" / "resources"

    # --- Gate 1 & 2: Purple/Teal Contamination (<= 3.0%) & White Blowout (#C8D4DC <= 22.0%) ---
    building_pngs = sorted(bldg_dir.glob("*.png"))
    for p in building_pngs:
        name = p.name
        if "emissive" in name or name in ("warning_overlay.png", "K2_fill_gauge.png", "D6_fill_gauge.png", "M8_fill_gauge.png"):
            continue
        bid = name.split("_", 1)[0]
        with Image.open(p) as im:
            px = [c[:3] for c in im.convert("RGBA").get_flattened_data() if c[3] > 10]
        checked += 1
        if not px:
            continue
        n = float(len(px))
        if bid not in V61_PURPLE_WHITELIST_BUILDINGS:
            purple_pct = (sum(1 for c in px if c in V61_ARCTIC_PURPLE_RGBS) / n) * 100.0
            if purple_pct > V61_CONTAM_MAX_PCT:
                errors.append(f"V61_G1_PURPLE: {p.relative_to(ROOT_DIR)} has {purple_pct:.2f}% arctic_mineral purple (> {V61_CONTAM_MAX_PCT:.1f}%)")
        if bid in V61_NEUTRAL_SLATE_BUILDINGS:
            teal_pct = (sum(1 for c in px if c in V61_PATINA_TEAL_RGBS) / n) * 100.0
            if teal_pct > V61_CONTAM_MAX_PCT:
                errors.append(f"V61_G1_TEAL: {p.relative_to(ROOT_DIR)} has {teal_pct:.2f}% unintended patina teal (> {V61_CONTAM_MAX_PCT:.1f}%)")

        is_white_checked = any(
            name.endswith(sfx)
            for sfx in ("_idle.png", "_active.png", "_top.png", "_turret.png", "_atlas.png", "_dock.png", "_bend_l.png", "_bend_r.png", "_t_l.png", "_t_r.png", "_cross.png")
        ) or "_tread" in name
        if is_white_checked:
            white_pct = (sum(1 for c in px if c == V61_WHITE_BLOWOUT_RGB) / n) * 100.0
            if white_pct > V61_WHITE_BLOWOUT_MAX_PCT:
                errors.append(f"V61_G2_WHITE_BLOWOUT: {p.relative_to(ROOT_DIR)} has {white_pct:.2f}% #C8D4DC (> {V61_WHITE_BLOWOUT_MAX_PCT:.1f}%)")

    # Units (Gate 1 purple <= 3.0%, Gate 2 #C8D4DC <= 22.0%)
    for p in sorted(unit_dir.glob("*.png")):
        if "emissive" in p.name:
            continue
        with Image.open(p) as im:
            px = [c[:3] for c in im.convert("RGBA").get_flattened_data() if c[3] > 10]
        checked += 1
        if not px:
            continue
        n = float(len(px))
        purple_pct = (sum(1 for c in px if c in V61_ARCTIC_PURPLE_RGBS) / n) * 100.0
        if purple_pct > V61_CONTAM_MAX_PCT:
            errors.append(f"V61_G1_PURPLE: {p.relative_to(ROOT_DIR)} has {purple_pct:.2f}% arctic_mineral purple (> {V61_CONTAM_MAX_PCT:.1f}%)")
        white_pct = (sum(1 for c in px if c == V61_WHITE_BLOWOUT_RGB) / n) * 100.0
        if white_pct > V61_WHITE_BLOWOUT_MAX_PCT:
            errors.append(f"V61_G2_WHITE_BLOWOUT: {p.relative_to(ROOT_DIR)} has {white_pct:.2f}% #C8D4DC (> {V61_WHITE_BLOWOUT_MAX_PCT:.1f}%)")

    # Ores / Deposits & Resource Icons (Gate 1 purple & unintended teal)
    for dep_p in sorted(tiles_dir.glob("deposit_*.png")):
        rid = dep_p.stem[len("deposit_"):]
        with Image.open(dep_p) as im:
            px = [c[:3] for c in im.convert("RGBA").get_flattened_data() if c[3] > 10]
        checked += 1
        if not px:
            continue
        n = float(len(px))
        if rid not in V61_PURPLE_WHITELIST_RESOURCES:
            purple_pct = (sum(1 for c in px if c in V61_ARCTIC_PURPLE_RGBS) / n) * 100.0
            if purple_pct > V61_CONTAM_MAX_PCT:
                errors.append(f"V61_G1_PURPLE: {dep_p.relative_to(ROOT_DIR)} has {purple_pct:.2f}% arctic_mineral purple (> {V61_CONTAM_MAX_PCT:.1f}%)")
        if rid in V61_NEUTRAL_SLATE_RESOURCES:
            teal_pct = (sum(1 for c in px if c in V61_PATINA_TEAL_RGBS) / n) * 100.0
            if teal_pct > V61_CONTAM_MAX_PCT:
                errors.append(f"V61_G1_TEAL: {dep_p.relative_to(ROOT_DIR)} has {teal_pct:.2f}% unintended patina teal (> {V61_CONTAM_MAX_PCT:.1f}%)")

    for res in manifest.get("resources", []):
        rid = str(res.get("id", ""))
        for rp in (res_icon_dir / f"{rid}.png", res_icon_dir / f"{rid}_belt.png"):
            if not rp.is_file():
                continue
            with Image.open(rp) as im:
                px = [c[:3] for c in im.convert("RGBA").get_flattened_data() if c[3] > 10]
            checked += 1
            if not px:
                continue
            n = float(len(px))
            if rid not in V61_PURPLE_WHITELIST_RESOURCES:
                purple_pct = (sum(1 for c in px if c in V61_ARCTIC_PURPLE_RGBS) / n) * 100.0
                if purple_pct > V61_CONTAM_MAX_PCT:
                    errors.append(f"V61_G1_PURPLE: {rp.relative_to(ROOT_DIR)} has {purple_pct:.2f}% arctic_mineral purple (> {V61_CONTAM_MAX_PCT:.1f}%)")
            if rid in V61_NEUTRAL_SLATE_RESOURCES:
                teal_pct = (sum(1 for c in px if c in V61_PATINA_TEAL_RGBS) / n) * 100.0
                if teal_pct > V61_CONTAM_MAX_PCT:
                    errors.append(f"V61_G1_TEAL: {rp.relative_to(ROOT_DIR)} has {teal_pct:.2f}% unintended patina teal (> {V61_CONTAM_MAX_PCT:.1f}%)")

    # --- Gate 3: Unique MD5 Gate (V1 != V3 != V12 across 6 shapes, 6 tread strips, 6 emissives; Walls T*) ---
    for suf in V61_BELT_SHAPES:
        shape_hashes: dict[str, str] = {}
        em_hashes: dict[str, str] = {}
        for bid in ("V1", "V3", "V12"):
            sp = bldg_dir / f"{bid}_{suf}.png"
            if not sp.is_file():
                errors.append(f"V61_G3_MISSING: {sp.relative_to(ROOT_DIR)}")
            else:
                shape_hashes[bid] = _file_md5(sp)
            emp = bldg_dir / f"{bid}_{suf}_emissive.png"
            if not emp.is_file():
                errors.append(f"V61_G3_MISSING_EMISSIVE: {emp.relative_to(ROOT_DIR)}")
            else:
                em_hashes[bid] = _file_md5(emp)
            checked += 2
        if len(shape_hashes) == 3 and len(set(shape_hashes.values())) != 3:
            errors.append(f"V61_G3_DUP_MD5: Conveyor shape '{suf}' has duplicate MD5 across V1/V3/V12: {shape_hashes}")
        if len(em_hashes) == 3 and len(set(em_hashes.values())) != 3:
            errors.append(f"V61_G3_DUP_MD5_EMISSIVE: Conveyor emissive '{suf}' has duplicate MD5 across V1/V3/V12: {em_hashes}")

    for tkey in V61_BELT_TREAD_KEYS:
        t_hashes: dict[str, str] = {}
        for bid in ("V1", "V3", "V12"):
            tp = bldg_dir / f"{bid}_{tkey}.png"
            if not tp.is_file():
                errors.append(f"V61_G3_MISSING: {tp.relative_to(ROOT_DIR)}")
            else:
                t_hashes[bid] = _file_md5(tp)
            checked += 1
        if len(t_hashes) == 3 and len(set(t_hashes.values())) != 3:
            errors.append(f"V61_G3_DUP_MD5_TREAD: Tread '{tkey}' has duplicate MD5 across V1/V3/V12: {t_hashes}")

    wall_idle_hashes: dict[str, str] = {}
    wall_atlas_hashes: dict[str, str] = {}
    for wid in V6_WALL_ATLAS_BUILDINGS:
        ip = bldg_dir / f"{wid}_idle.png"
        ap = bldg_dir / f"{wid}_atlas.png"
        if ip.is_file():
            wall_idle_hashes[wid] = _file_md5(ip)
        else:
            errors.append(f"V61_G3_MISSING: {ip.relative_to(ROOT_DIR)}")
        if ap.is_file():
            wall_atlas_hashes[wid] = _file_md5(ap)
        else:
            errors.append(f"V61_G3_MISSING: {ap.relative_to(ROOT_DIR)}")
        checked += 2
    if len(wall_idle_hashes) == len(V6_WALL_ATLAS_BUILDINGS) and len(set(wall_idle_hashes.values())) != len(V6_WALL_ATLAS_BUILDINGS):
        errors.append(f"V61_G3_DUP_MD5_WALL_IDLE: Duplicate _idle.png MD5 across walls: {wall_idle_hashes}")
    if len(wall_atlas_hashes) == len(V6_WALL_ATLAS_BUILDINGS) and len(set(wall_atlas_hashes.values())) != len(V6_WALL_ATLAS_BUILDINGS):
        errors.append(f"V61_G3_DUP_MD5_WALL_ATLAS: Duplicate _atlas.png MD5 across walls: {wall_atlas_hashes}")

    # --- Gate 4: Belt Corner Alignment (<= 1px vs _idle.png) ---
    for bid in ("V1", "V3", "V12"):
        idle_p = bldg_dir / f"{bid}_idle.png"
        bl_p = bldg_dir / f"{bid}_bend_l.png"
        br_p = bldg_dir / f"{bid}_bend_r.png"
        if not (idle_p.is_file() and bl_p.is_file() and br_p.is_file()):
            continue
        with Image.open(idle_p) as im_i, Image.open(bl_p) as im_l, Image.open(br_p) as im_r:
            idle_e = _opaque_edge_span(im_i, "E")
            idle_w = _opaque_edge_span(im_i, "W")
            bl_e = _opaque_edge_span(im_l, "E")
            bl_n = _opaque_edge_span(im_l, "N")
            br_e = _opaque_edge_span(im_r, "E")
            br_s = _opaque_edge_span(im_r, "S")
        checked += 3
        if idle_e is None or idle_w is None:
            errors.append(f"V61_G4_CORNER_ALIGN: {bid}_idle.png missing opaque E/W port edge")
            continue
        for label, span in (
            (f"{bid}_bend_l E", bl_e),
            (f"{bid}_bend_l N", bl_n),
            (f"{bid}_bend_r E", br_e),
            (f"{bid}_bend_r S", br_s),
        ):
            if span is None:
                errors.append(f"V61_G4_CORNER_ALIGN: {label} port edge has 0 opaque pixels")
            elif abs(span[0] - idle_e[0]) > 1 or abs(span[1] - idle_e[1]) > 1:
                errors.append(
                    f"V61_G4_CORNER_ALIGN: {label} span {span} misaligned > 1px vs {bid}_idle E span {idle_e}"
                )

    # --- Gate 5: 8-Frame Tread Continuity (all 8 transitions differ continuously, 0 frozen edge slats) ---
    for bid in ("V1", "V3", "V12"):
        for tkey in V61_BELT_TREAD_KEYS:
            tp = bldg_dir / f"{bid}_{tkey}.png"
            if not tp.is_file():
                continue
            with Image.open(tp) as im:
                if im.size != (512, 64):
                    errors.append(f"V61_G5_TREAD_SIZE: {tp.relative_to(ROOT_DIR)} expected 512x64, got {im.size}")
                    continue
                frames = [im.crop((i * 64, 0, (i + 1) * 64, 64)).convert("RGBA") for i in range(8)]
            checked += 1
            frame_hashes = {hashlib.md5(f.tobytes()).hexdigest() for f in frames}
            if len(frame_hashes) != 8:
                errors.append(f"V61_G5_TREAD_FROZEN_FRAME: {tp.relative_to(ROOT_DIR)} has only {len(frame_hashes)}/8 unique frames")
            f_px = [f.load() for f in frames]
            left_edge_total = 0
            right_edge_total = 0
            for i in range(8):
                pa = f_px[i]
                pb = f_px[(i + 1) % 8]
                total_diff = 0
                left_q_diff = 0
                right_q_diff = 0
                for y in range(64):
                    for x in range(64):
                        if pa[x, y] != pb[x, y]:
                            total_diff += 1
                            if x < 16:
                                left_q_diff += 1
                            if x >= 48:
                                right_q_diff += 1
                            if x < 8:
                                left_edge_total += 1
                            if x >= 56:
                                right_edge_total += 1
                if total_diff < 20:
                    errors.append(
                        f"V61_G5_TREAD_STALL: {tp.relative_to(ROOT_DIR)} transition {i}->{(i + 1) % 8} only changed {total_diff} px (< 20)"
                    )
                if tkey == "tread_straight" and (left_q_diff < 8 or right_q_diff < 8):
                    errors.append(
                        f"V61_G5_TREAD_EDGE_STALL: {tp.relative_to(ROOT_DIR)} transition {i}->{(i + 1) % 8} edge bands "
                        f"left_q={left_q_diff} right_q={right_q_diff} (< 8)"
                    )
            if tkey == "tread_straight" and (left_edge_total < 20 or right_edge_total < 20):
                errors.append(
                    f"V61_G5_TREAD_FROZEN_EDGE: {tp.relative_to(ROOT_DIR)} 8px outer edge slats frozen "
                    f"(left={left_edge_total}, right={right_edge_total})"
                )

    # --- Gate 6: Full-Bleed MainMenu (1080p & 720p) & 2:1 Belt Item Scale + No Square Foundation Pad ---
    for menu_name, exp_menu_sz in (("v6_menu_1080p.png", (1920, 1080)), ("v6_menu_720p.png", (1280, 720))):
        mp = shot_dir / menu_name
        checked += 1
        if not mp.is_file():
            errors.append(f"V61_G6_MENU_MISSING: {mp.relative_to(ROOT_DIR)} not found")
            continue
        with Image.open(mp) as im_m:
            rgb_m = im_m.convert("RGB")
            mw, mh = rgb_m.size
            if (mw, mh) != exp_menu_sz:
                errors.append(f"V61_G6_MENU_SIZE: {menu_name} expected {exp_menu_sz}, got {(mw, mh)}")
            x0 = int(mw * 0.55)
            x1 = mw - 6
            strips = (
                ("top_edge", rgb_m.crop((x0, 4, x1, 24))),
                ("bottom_edge", rgb_m.crop((x0, mh - 24, x1, mh - 4))),
                ("right_edge", rgb_m.crop((mw - 24, int(mh * 0.25), mw - 4, int(mh * 0.75)))),
            )
            for s_name, crop in strips:
                cols_set: set[tuple[int, int, int]] = set()
                l_sum = 0.0
                c_data = list(crop.get_flattened_data())
                for r, g, b in c_data:
                    cols_set.add((r, g, b))
                    l_sum += 0.2126 * r + 0.7152 * g + 0.0722 * b
                mean_l = l_sum / float(max(1, len(c_data)))
                if len(cols_set) < 8 or mean_l <= 18.0:
                    errors.append(
                        f"V61_G6_MENU_ISLAND_BORDER: {menu_name} {s_name} appears cut off / un-filled "
                        f"(unique_colors={len(cols_set)}, mean_luma={mean_l:.2f})"
                    )

    # Belt 2:1 scale (32x32 _belt.png -> 16.0 world px) & absence of rect.grow(2.0) foundation pad in renderer.gd
    renderer_path = ROOT_DIR / "src" / "render" / "renderer.gd"
    checked += 1
    if not renderer_path.is_file():
        errors.append("V61_G6_RENDERER_MISSING: src/render/renderer.gd not found")
    else:
        r_lines = renderer_path.read_text(encoding="utf-8", errors="replace").splitlines()
        has_belt_16px = False
        has_resource_16px_branch = False
        for ln_no, line in enumerate(r_lines, start=1):
            code = line.split("#", 1)[0]
            if "_draw_resource_icon" in code and "16.0" in code:
                has_belt_16px = True
            if "size_px <= 16.0" in code:
                has_resource_16px_branch = True
            if "rect.grow(2.0)" in code or "_draw_chamfered_foundation_pad" in code:
                errors.append(f"V61_G6_SQUARE_PAD: src/render/renderer.gd:{ln_no} still contains square foundation pad logic")
        if not (has_belt_16px and has_resource_16px_branch):
            errors.append(
                f"V61_G6_BELT_2_TO_1: renderer.gd missing 2:1 belt item scale (draw_16px={has_belt_16px}, branch_16px={has_resource_16px_branch})"
            )

    return checked


def main() -> int:
    parser = argparse.ArgumentParser(description="Validate MInd visual assets and Pixel Art quality.")
    parser.add_argument(
        "--scope",
        choices=("v6_gate_b", "art_lock_earthy", "gate0_jx128", "gate0_sharp", "gate0_cyber", "gate0", "wave1", "buildings", "all"),
        default="all",
        help="Validation scope (default: all)",
    )
    parser.add_argument(
        "--check-kpi-v6",
        action="store_true",
        help="Run v6.0 5 quantitative KPIs and Blur 8px anti-clone check on live screenshots",
    )
    parser.add_argument(
        "--check-v61-strict",
        action="store_true",
        help="Run v6.1 6 hard-fail quality gates (purple/teal <=3%%, #C8D4DC <=22%%, MD5 unique, belt corner <=1px, 8F tread continuity, full-bleed menu & 2:1 belt scale)",
    )
    parser.add_argument(
        "--screenshot-dir",
        default="",
        help="Optional screenshot directory override for --check-kpi-v6 / --check-v61-strict",
    )
    args = parser.parse_args()

    shot_override = Path(args.screenshot_dir) if args.screenshot_dir else None
    if shot_override is not None and not shot_override.is_absolute():
        shot_override = ROOT_DIR / shot_override

    checked, errors, warnings = validate_scope(
        args.scope,
        check_kpi_v6=args.check_kpi_v6,
        check_v61_strict=args.check_v61_strict,
        screenshot_dir=shot_override,
    )
    if warnings:
        print(f"[WARN] validate_visuals.py --scope {args.scope}: {len(warnings)} warning(s)")
        for w in warnings:
            print(f"  ! {w}")
    if errors:
        print(f"[FAIL] validate_visuals.py --scope {args.scope}: {len(errors)} error(s) across {checked} checks")
        for err in errors:
            print(f"  - {err}")
        return 1

    print(f"[PASS] validate_visuals.py --scope {args.scope}: {checked} checks passed, 0 errors ({len(warnings)} warnings).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
