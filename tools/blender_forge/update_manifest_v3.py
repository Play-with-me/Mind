"""
Upgrades c:/MInd/assets/MANIFEST.json to schema_version "3.1.0" (DESIGN.md v6.0 — Nordic Slate & Copper Clockwork).

- Preserves 100% of existing audio (53 SFX + 5 BGM = 58/58), fonts (4), buildings (81), units (17), and resources (54).
- Updates:
    * schema_version = "3.1.0"
    * source_of_truth = "DESIGN.md v6.0 + data/biomes.json + data/resources.json + data/buildings.json + data/combat.json + data/robots.json"
    * resources[*].belt_size_px = [32, 32] (2:1 integer scale at 16.0 world px)
    * base_tile_px = 64
    * texture_filter = "nearest"
    * palette_spec = "nordic_palette.py"
    * palette_colors = len(nordic_palette.PALETTE_HEX)
    * biomes[*].palette_hex -> Nordic v6.0 BIOME_SPEC hexes
    * world_tiles.props -> 18 biome props (prop_<biome_id>_{a,b,c}.png for all 6 biomes)
    * ui -> 7 9-slice frames (64x64, margin=6) + 5 HUD icons (20x20)
    * summary -> accurate v6.0 counts
"""
from __future__ import annotations

import json
from pathlib import Path
import sys

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

import nordic_palette as npal

MANIFEST_PATH = Path(r"c:/MInd/assets/MANIFEST.json")

UI_NINE_SLICE = [
    "assets/ui/panel_cyber.png",
    "assets/ui/panel_cyber_elevated.png",
    "assets/ui/btn_cyber_normal.png",
    "assets/ui/btn_cyber_hover.png",
    "assets/ui/btn_cyber_active.png",
    "assets/ui/card_cyber.png",
    "assets/ui/card_cyber_selected.png",
]

UI_HUD_ICONS = [
    "assets/ui/icon_hud_tech.png",
    "assets/ui/icon_hud_xray.png",
    "assets/ui/icon_hud_map.png",
    "assets/ui/icon_hud_pause.png",
    "assets/ui/icon_hud_menu.png",
]


def upgrade_manifest() -> dict:
    m = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))

    # Rebuild top-level dict in clean canonical order, preserving audio/fonts/buildings/units/resources
    biomes = m["biomes"]
    for b in biomes:
        spec = npal.BIOME_SPEC.get(b["id"])
        if spec:
            b["palette_hex"] = {
                "ground_a": spec["a"],
                "ground_b": spec["b"],
                "accent": spec["hi"],
            }

    props_18 = [
        f"assets/tiles/prop_{b['id']}_{sfx}.png"
        for b in biomes
        for sfx in ("a", "b", "c")
    ]

    world_tiles = dict(m["world_tiles"])
    world_tiles["props"] = props_18

    ui_block = {
        "nine_slice_size_px": [64, 64],
        "nine_slice_margin_px": 6,
        "nine_slice_frames": UI_NINE_SLICE,
        "hud_icon_size_px": [20, 20],
        "hud_icons": UI_HUD_ICONS,
    }

    summary = dict(m.get("summary", {}))
    summary.update({
        "biome_count": len(biomes),
        "prop_count": len(props_18),
        "deposit_count": len(world_tiles["deposits"]),
        "resource_count": len(m["resources"]),
        "building_count": len(m["buildings"]),
        "unit_count": len(m["units"]),
        "ui_nine_slice_count": len(UI_NINE_SLICE),
        "ui_hud_icon_count": len(UI_HUD_ICONS),
        "sfx_count": len(m["audio"]["sfx"]),
        "bgm_count": len(m["audio"]["bgm"]),
        "font_count": len(m["fonts"]["items"]),
    })

    resources = []
    for r in m["resources"]:
        rc = dict(r)
        rc["belt_size_px"] = [32, 32]
        resources.append(rc)

    out = {
        "schema_version": "3.1.0",
        "source_of_truth": "DESIGN.md v6.0 + data/biomes.json + data/resources.json + data/buildings.json + data/combat.json + data/robots.json",
        "base_tile_px": 64,
        "texture_filter": "nearest",
        "bayer_dithering": False,
        "palette_spec": "nordic_palette.py",
        "palette_colors": len(npal.PALETTE_HEX),
        "summary": summary,
        "biomes": biomes,
        "world_tiles": world_tiles,
        "ui": ui_block,
        "resources": resources,
        "buildings": m["buildings"],
        "units": m["units"],
        "audio": m["audio"],
        "fonts": m["fonts"],
    }

    MANIFEST_PATH.write_text(json.dumps(out, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(
        f"[MANIFEST v3.1.0] Updated {MANIFEST_PATH} | palette={out['palette_colors']} | "
        f"bldgs={summary['building_count']} units={summary['unit_count']} "
        f"res={summary['resource_count']} props={summary['prop_count']} "
        f"audio={summary['sfx_count']}+{summary['bgm_count']}"
    )
    return out


if __name__ == "__main__":
    upgrade_manifest()
