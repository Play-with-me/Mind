"""
Canonical Nordic Slate & Copper Clockwork Palette (v6.0).
Matches DESIGN.md v6.0, SPEC.md §5.2, and tasks/plan-v6-nordic-canyon.md §2.1 & §2.2.

Zero Mindustry Serpulo overlap:
  - NEVER #000000 pure black (crisp outline is #1A2129, FoW void is #0C1015)
  - Zero colors within Euclidean RGB < 18 of #FFD37F, #BF92F9, #00FFFF
  - 4 structural slate brightness tiers separated by >= 36 L (sRGB luminance)
"""
from __future__ import annotations

import math


def hex_to_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def hex_to_rgba(h: str, a: int = 255) -> tuple[int, int, int, int]:
    r, g, b = hex_to_rgb(h)
    return (r, g, b, a)


def srgb_luma(rgb: tuple[int, int, int]) -> float:
    return 0.2126 * rgb[0] + 0.7152 * rgb[1] + 0.0722 * rgb[2]


# ---------------------------------------------------------------------------
# Core Structural & Accent Ramps (v6.0)
# ---------------------------------------------------------------------------
SLATE_TIERS: tuple[str, ...] = (
    "#27303A",  # Tier 1: Recess / Base (L=47.0)
    "#4E5B69",  # Tier 2: Dark Hull     (L=89.2, +42.2)
    "#82919E",  # Tier 3: Light Hull    (L=142.7, +53.5)
    "#C8D4DC",  # Tier 4: Top Plate     (L=210.0, +67.3)
)

OUTLINE_HEX = "#1A2129"
NW_BEVEL_HEX = "#E2ECF2"
FOW_VOID_HEX = "#0C1015"
CAST_SHADOW_HEX = "#151D24"

PALETTE_RAMPS: dict[str, list[str]] = {
    "nordic_slate": [
        "#1A2129",  # 1px Outline
        "#27303A",  # Tier 1
        "#4E5B69",  # Tier 2
        "#82919E",  # Tier 3
        "#C8D4DC",  # Tier 4
        "#E2ECF2",  # 1px NW Rim Bevel
    ],
    "brushed_copper": [
        "#5E3323",
        "#8A4C34",
        "#C87654",
        "#E8A080",
        "#F2BFA6",
    ],
    "aged_patina": [
        "#2D5954",
        "#4E8E87",
        "#83C2BA",
    ],
    "furnace_amber": [
        "#7D4216",
        "#B86A24",
        "#EB9C49",
        "#F5C270",
    ],
    "north_sea_blue": [
        "#1E4054",
        "#2C5166",
        "#2B5B75",
        "#3A6982",
        "#4A8CAD",
        "#86C3DE",
    ],
    "arctic_mineral": [
        "#4E5580",
        "#7E87BA",
        "#B0B8E3",
    ],
    "canyon_rock": [
        "#0C1015",  # FoW Unexplored
        "#151D24",  # SE Cast Shadow
        "#1E2A34",  # Deep Rock Core (d=3)
        "#263440",  # Deep Core Strata
        "#2C3A47",  # Rock Step (d=2)
        "#3A4B5C",  # Minimap Rock / Mid Slate
        "#5D6E7C",  # Rock Edge Dark (d=1)
        "#99A9B5",  # Rock Edge Mid (d=1)
    ],
    "nordic_timber": [
        "#382920",
        "#563F30",
        "#755742",
        "#96745A",
    ],
    "nordic_biomes": [
        # plains_forest
        "#4B6359", "#60766D", "#6D837A", "#748A81", "#7A9188", "#899F96",
        # rocky_hills
        "#5A656F", "#6D7882", "#78838D", "#828E99",
        # desert_salt_flats
        "#A3A296", "#B9B8AC", "#C4C3B7", "#CDCBC0", "#D8D6CC",
        # swamp_wetlands
        "#3C5456", "#4B6769", "#557274", "#5E7D7F",
        # volcanic_belt
        "#3C3638", "#524B4D", "#5C5456", "#665E60",
        # polar_tundra
        "#8B9DA8", "#A4B4BE", "#B0C0CA", "#BAC9D2",
    ],
    "nordic_hazard_lava": [
        "#6E2B25",
        "#C85E54",
        "#EE9287",
    ],
    "ui_nordic": [
        "#121820",  # S0 Slot
        "#171E26",  # S1 Panel
        "#222B34",  # S2 Elevated
        "#2D3844",  # S3 Hover
        "#384757",  # Border
        "#4C5E70",  # Border Tech
        "#3D2920",  # Active Bronze Core
        "#271C17",  # Active Inner
        "#E8A88A",  # Focus Light Text
        "#E8EEF2",  # Text Primary
        "#B8C5CE",  # Text Secondary
        "#8EA0AD",  # Text Muted
        "#7CB898",  # OK Text
        "#E0A458",  # Warn
        "#7FB8D6",  # Fluid Text
        "#E8B878",  # Power
    ],
}

# Exact biome config for terrain_v6.py & MANIFEST.json
BIOME_SPEC: dict[str, dict[str, object]] = {
    "plains_forest": {
        "a": "#60766D",
        "b": "#7A9188",
        "mid": "#748A81",
        "dark": "#60766D",
        "hi": "#899F96",
        "luma_target": 132.0,
    },
    "rocky_hills": {
        "a": "#6D7882",
        "b": "#828E99",
        "mid": "#78838D",
        "dark": "#5A656F",
        "hi": "#99A9B5",
        "luma_target": 124.0,
    },
    "desert_salt_flats": {
        "a": "#B9B8AC",
        "b": "#CDCBC0",
        "mid": "#C4C3B7",
        "dark": "#A3A296",
        "hi": "#D8D6CC",
        "luma_target": 188.0,
    },
    "swamp_wetlands": {
        "a": "#4B6769",
        "b": "#5E7D7F",
        "mid": "#557274",
        "dark": "#3C5456",
        "hi": "#6D837A",
        "luma_target": 104.0,
    },
    "volcanic_belt": {
        "a": "#524B4D",
        "b": "#665E60",
        "mid": "#5C5456",
        "dark": "#3C3638",
        "hi": "#78838D",
        "luma_target": 84.0,
    },
    "polar_tundra": {
        "a": "#A4B4BE",
        "b": "#BAC9D2",
        "mid": "#B0C0CA",
        "dark": "#8B9DA8",
        "hi": "#C8D4DC",
        "luma_target": 181.0,
    },
}

# Semantic UI Tokens (matching ui_theme.gd v6.0)
UI_TOKENS: dict[str, str] = {
    "COL_BG_BACKDROP": "#0C1015",
    "COL_BG_SLOT": "#121820",
    "COL_BG_PANEL": "#171E26",
    "COL_BG_ELEVATED": "#222B34",
    "COL_BG_HOVER": "#2D3844",
    "COL_BORDER": "#384757",
    "COL_BORDER_TECH": "#4C5E70",
    "COL_FOCUS": "#C87654",
    "COL_FOCUS_LIGHT": "#E8A88A",
    "COL_TEXT_PRIMARY": "#E8EEF2",
    "COL_TEXT_SECONDARY": "#B8C5CE",
    "COL_TEXT_MUTED": "#8EA0AD",
    "COL_OK": "#4E8E87",
    "COL_OK_TEXT": "#7CB898",
    "COL_WARN": "#E0A458",
    "COL_ERR": "#C85E54",
    "COL_ERR_TEXT": "#EE9287",
    "COL_FLUID": "#4A8CAD",
    "COL_FLUID_TEXT": "#7FB8D6",
    "COL_POWER": "#E8B878",
}

FORBIDDEN_SERPULO_HEX: tuple[str, ...] = ("#FFD37F", "#BF92F9", "#00FFFF")

# Deduplicated canonical palette exports
PALETTE_HEX: list[str] = []
_seen: set[str] = set()
for _ramp in PALETTE_RAMPS.values():
    for _hx in _ramp:
        _u = _hx.upper()
        if _u not in _seen:
            _seen.add(_u)
            PALETTE_HEX.append(_u)

PALETTE_RGB: list[tuple[int, int, int]] = [hex_to_rgb(c) for c in PALETTE_HEX]
PALETTE_RGB_SET: set[tuple[int, int, int]] = set(PALETTE_RGB)

SLATE_TIER_RGBS: list[tuple[int, int, int]] = [hex_to_rgb(c) for c in SLATE_TIERS]


def nearest_rgb(
    r: int,
    g: int,
    b: int,
    candidates: list[tuple[int, int, int]] | None = None,
) -> tuple[int, int, int]:
    """Perceptual redmean squared distance lookup into the Nordic palette."""
    cands = candidates if candidates is not None else PALETTE_RGB
    best = cands[0]
    best_d = 1e18
    for cr, cg, cb in cands:
        rm = (r + cr) * 0.5
        dr = r - cr
        dg = g - cg
        db = b - cb
        d = (2.0 + rm / 256.0) * dr * dr + 4.0 * dg * dg + (2.0 + (255.0 - rm) / 256.0) * db * db
        if d < best_d:
            best_d = d
            best = (cr, cg, cb)
    return best


def verify_palette_rules() -> dict[str, object]:
    """Validates Anti-Clone distance vs Serpulo, non-#000000 rule, and 4 slate tier spacing >= 36 L."""
    # 1. No pure #000000
    assert (0, 0, 0) not in PALETTE_RGB_SET, "Pure #000000 is forbidden in Nordic palette!"

    # 2. Serpulo Euclidean RGB distance >= 18
    min_serp_dist = 1e9
    closest_pair = ("", "", 0.0)
    for hx, rgb in zip(PALETTE_HEX, PALETTE_RGB):
        for shx in FORBIDDEN_SERPULO_HEX:
            sr, sg, sb = hex_to_rgb(shx)
            d = math.sqrt((rgb[0] - sr) ** 2 + (rgb[1] - sg) ** 2 + (rgb[2] - sb) ** 2)
            if d < min_serp_dist:
                min_serp_dist = d
                closest_pair = (hx, shx, round(d, 2))
    assert min_serp_dist >= 18.0, f"Serpulo color collision: {closest_pair}"

    # 3. 4 Slate tiers >= 36 L separation
    lumas = [srgb_luma(rgb) for rgb in SLATE_TIER_RGBS]
    deltas = [round(lumas[i + 1] - lumas[i], 2) for i in range(len(lumas) - 1)]
    assert all(dl >= 36.0 for dl in deltas), f"Slate tier separation < 36 L: {deltas}"

    return {
        "color_count": len(PALETTE_HEX),
        "slate_lumas": [round(x, 2) for x in lumas],
        "slate_deltas": deltas,
        "min_serpulo_rgb_dist": round(min_serp_dist, 2),
        "closest_serpulo_pair": closest_pair,
    }


if __name__ == "__main__":
    info = verify_palette_rules()
    print(f"Nordic Slate & Copper Palette verified: {info}")
