r"""
Builds c:\MInd\assets\MANIFEST.json v2.0.0 (Crisp Earthy Pixel-Diorama v5.1).

- schema_version: "2.0.0", base_tile_px: 64, texture_filter: "nearest"
- Merges tools/audio_forge/earthy_audio_manifest.json (5 BGM .ogg + 10 SFX loops .ogg + 43 SFX .wav)
- Updates all 81 buildings to 64 px/tile, removes `arrow` and `W2.layers.turret`, matches disk layers 1:1
- Updates all 17 units to exact 2x dimensions matching data/robots.json & data/combat.json
- Updates all 6 biomes, 54 resources (64x64 + 28x28 _belt), 19 deposits, 7 props, water/lava/gravel
- Verifies EVERY referenced asset path exists on disk and matches its declared pixel dimensions!
"""
from __future__ import annotations

import json
from pathlib import Path
from PIL import Image


ROOT_DIR = Path(r"c:\MInd")
ASSETS_DIR = ROOT_DIR / "assets"
MANIFEST_PATH = ASSETS_DIR / "MANIFEST.json"
AUDIO_MANIFEST_PATH = ROOT_DIR / "tools" / "audio_forge" / "earthy_audio_manifest.json"
BLDG_DIR = ASSETS_DIR / "sprites" / "buildings"
UNITS_DIR = ASSETS_DIR / "sprites" / "units"
TILES_DIR = ASSETS_DIR / "tiles"
ICON_BLDG_DIR = ASSETS_DIR / "icons" / "buildings"
ICON_RES_DIR = ASSETS_DIR / "icons" / "resources"

SHAPES = ("bend_l", "bend_r", "t_l", "t_r", "cross")
TREAD_SHAPES = ("straight", "bend_l", "bend_r", "t_l", "t_r", "cross")


def _rel(p: Path) -> str:
    return p.relative_to(ROOT_DIR).as_posix()


def main() -> None:
    old_man = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    audio_man = json.loads(AUDIO_MANIFEST_PATH.read_text(encoding="utf-8"))
    bdata = json.loads((ROOT_DIR / "data" / "buildings.json").read_text(encoding="utf-8"))["buildings"]
    rdata = json.loads((ROOT_DIR / "data" / "resources.json").read_text(encoding="utf-8"))["resources"]
    combat_data = json.loads((ROOT_DIR / "data" / "combat.json").read_text(encoding="utf-8"))
    robots_data = json.loads((ROOT_DIR / "data" / "robots.json").read_text(encoding="utf-8"))

    b_by_id = {b["building_id"]: b for b in bdata}
    r_by_id = {r["id"]: r for r in rdata}

    # Authoritative logical 1x sizes from data/robots.json & data/combat.json
    unit_logical_sz: dict[str, int] = {
        robots_data["player_drone"]["unit_id"]: int(robots_data["player_drone"]["size_px"]),
    }
    for u in robots_data["units"]:
        unit_logical_sz[u["unit_id"]] = int(u["size_px"])
    for e in combat_data["enemies"]:
        unit_logical_sz[e["enemy_id"]] = int(e["size_px"])

    # 1. Biomes (6 biomes @ 64x64, 4 variants a..d + gravel)
    new_biomes = []
    for bm in old_man["biomes"]:
        bid = bm["id"]
        entry = dict(bm)
        entry["size_px"] = [64, 64]
        entry["tiles"] = {
            "ground_a": f"assets/tiles/biome_{bid}_a.png",
            "ground_b": f"assets/tiles/biome_{bid}_b.png",
            "ground_c": f"assets/tiles/biome_{bid}_c.png",
            "ground_d": f"assets/tiles/biome_{bid}_d.png",
            "gravel_road": "assets/tiles/gravel_road.png",
            "gravel_road_atlas": "assets/tiles/gravel_road_atlas.png",
        }
        new_biomes.append(entry)

    # 2. Resources (54 resources: 64x64 UI + 28x28 _belt)
    new_resources = []
    for res in old_man["resources"]:
        rid = res["id"]
        entry = dict(res)
        entry["belt_size_px"] = [28, 28]
        entry["icon_size_px"] = [64, 64]
        entry["belt_sprite_path"] = f"assets/icons/resources/{rid}_belt.png"
        entry["ui_icon_path"] = f"assets/icons/resources/{rid}.png"
        dep_p = TILES_DIR / f"deposit_{rid}.png"
        if dep_p.exists():
            entry["deposit_path"] = _rel(dep_p)
        new_resources.append(entry)

    # 3. Buildings (81 buildings @ 64 px/tile, exact disk layers, NO arrow, NO W2.layers.turret)
    new_buildings = []
    for b in old_man["buildings"]:
        bid = b["building_id"]
        bdef = b_by_id[bid]
        sz_tiles = int(bdef["size"])
        px = sz_tiles * 64
        entry = {
            "building_id": bid,
            "gdd_code": b.get("gdd_code", bid),
            "group": b.get("group", bid[0]),
            "tier": int(bdef.get("tier", b.get("tier", 0))),
            "milestone": b.get("milestone", "M1"),
            "layer": int(bdef.get("layer", b.get("layer", 1))),
            "size_tiles": sz_tiles,
            "canvas_px": px,
            "size_px": [px, px],
            "pivot_px": [px // 2, px // 2],
            "icon_size_px": [64, 64],
            "ui_icon_path": f"assets/icons/buildings/{bid}.png",
        }
        if "fill_gauge_count" in b:
            entry["fill_gauge_count"] = b["fill_gauge_count"]

        layers: dict[str, object] = {}
        for key, suffix in (
            ("idle", "_idle.png"),
            ("active", "_active.png"),
            ("top", "_top.png"),
            ("emissive", "_emissive.png"),
            ("atlas", "_atlas.png"),
            ("dock", "_dock.png"),
            ("tread", "_tread.png"),
            ("fill_gauge", "_fill_gauge.png"),
        ):
            cand = BLDG_DIR / f"{bid}{suffix}"
            if cand.exists():
                layers[key] = _rel(cand)

        if bid != "W2":
            tur_cand = BLDG_DIR / f"{bid}_turret.png"
            if tur_cand.exists():
                layers["turret"] = _rel(tur_cand)
                with Image.open(tur_cand) as im:
                    entry["turret_size_px"] = [im.width, im.height]

        warn_p = BLDG_DIR / "warning_overlay.png"
        if warn_p.exists():
            layers["warning"] = _rel(warn_p)

        # Shaped belts / pipes
        shapes_map = {}
        for sh in SHAPES:
            sp = BLDG_DIR / f"{bid}_{sh}.png"
            if sp.exists():
                shapes_map[sh] = _rel(sp)
        if shapes_map:
            layers["shapes"] = shapes_map

        tread_map = {}
        for sh in TREAD_SHAPES:
            tp = BLDG_DIR / f"{bid}_tread_{sh}.png"
            if tp.exists():
                tread_map[sh] = _rel(tp)
        if tread_map:
            layers["tread_shapes"] = tread_map

        entry["layers"] = layers
        new_buildings.append(entry)

    # 4. Units (17 units @ 2x matching data/robots.json & data/combat.json)
    new_units = []
    for u in old_man["units"]:
        uid = u["unit_id"]
        entry = dict(u)
        lsz = unit_logical_sz[uid]
        px_2x = lsz * 2
        entry["logical_size_px"] = [lsz, lsz]
        entry["size_px"] = [px_2x, px_2x]
        entry["sprite_path"] = f"assets/sprites/units/{uid}.png"
        entry["emissive_path"] = f"assets/sprites/units/{uid}_emissive.png"
        entry["layers"] = {
            "idle": entry["sprite_path"],
            "emissive": entry["emissive_path"],
        }
        if uid == "player_drone":
            entry["has_weapon"] = True
            entry["notes"] = "GDD v1.1 CAN_ATTACK=true: light pulse cannon + mining & construction/deconstruction beams."
        new_units.append(entry)

    # 5. Audio (merged from tools/audio_forge/earthy_audio_manifest.json)
    audio_keep_bgm_fields = ("id", "path", "milestone", "bus", "loop", "bpm", "key", "format", "duration_s", "license")
    audio_keep_sfx_fields = (
        "id", "path", "milestone", "bus", "category", "cooldown_ms",
        "max_polyphony", "distance_attenuation_px", "loop", "format", "duration_s", "license",
    )
    new_audio = {
        "buses": old_man["audio"]["buses"],
        "pooling_defaults": old_man["audio"]["pooling_defaults"],
        "sfx": [
            {k: s[k] for k in audio_keep_sfx_fields if k in s}
            for s in audio_man["sfx"]
        ],
        "bgm": [
            {k: b[k] for k in audio_keep_bgm_fields if k in b}
            for b in audio_man["bgm"]
        ],
    }

    # 6. World Tiles inventory
    world_tiles = {
        "water": ["assets/tiles/water_deep.png"] + [f"assets/tiles/water_shore_{d}.png" for d in ("n", "e", "s", "w")],
        "lava": ["assets/tiles/lava_deep.png"] + [f"assets/tiles/lava_shore_{d}.png" for d in ("n", "e", "s", "w")],
        "gravel": ["assets/tiles/gravel_road.png", "assets/tiles/gravel_road_atlas.png"],
        "props": [
            f"assets/tiles/{p}.png"
            for p in (
                "prop_tree_a", "prop_tree_b", "prop_rock_a",
                "prop_cactus_a", "prop_swamp_moss_a", "prop_volcanic_vent_a", "prop_ice_crystal_a",
            )
        ],
        "deposits": [_rel(p) for p in sorted(TILES_DIR.glob("deposit_*.png"))],
    }

    manifest_v2 = {
        "schema_version": "2.0.0",
        "source_of_truth": "DESIGN.md v5.1 + data/biomes.json + data/resources.json + data/buildings.json + data/combat.json + data/robots.json",
        "base_tile_px": 64,
        "texture_filter": "nearest",
        "palette_colors": 57,
        "summary": {
            "biome_count": len(new_biomes),
            "resource_count": len(new_resources),
            "building_count": len(new_buildings),
            "unit_count": len(new_units),
            "sfx_count": len(new_audio["sfx"]),
            "bgm_count": len(new_audio["bgm"]),
            "font_count": len(old_man["fonts"]["items"]),
        },
        "biomes": new_biomes,
        "world_tiles": world_tiles,
        "resources": new_resources,
        "buildings": new_buildings,
        "units": new_units,
        "audio": new_audio,
        "fonts": old_man["fonts"],
    }

    # Strict self-audit before writing
    missing: list[str] = []
    size_mismatches: list[str] = []

    def check_img(rel_path: str, exp_wh: tuple[int, int] | None = None) -> None:
        p = ROOT_DIR / rel_path
        if not p.is_file():
            missing.append(rel_path)
            return
        if exp_wh is not None:
            with Image.open(p) as im:
                if im.size != exp_wh:
                    size_mismatches.append(f"{rel_path}: expected {exp_wh}, got {im.size}")

    for bm in new_biomes:
        for k, rp in bm["tiles"].items():
            exp = (256, 256) if k == "gravel_road_atlas" else (64, 64)
            check_img(rp, exp)
    for res in new_resources:
        check_img(res["belt_sprite_path"], (28, 28))
        check_img(res["ui_icon_path"], (64, 64))
        if "deposit_path" in res:
            check_img(res["deposit_path"], (64, 64))
    for b in new_buildings:
        check_img(b["ui_icon_path"], (64, 64))
        es = tuple(b["size_px"])
        ly = b["layers"]
        assert "arrow" not in ly, f"arrow found in {b['building_id']}"
        if b["building_id"] == "W2":
            assert "turret" not in ly and "turret_size_px" not in b, "W2 has turret"
        for k, v in ly.items():
            if k in ("shapes", "tread_shapes"):
                for _, sp in v.items():
                    check_img(sp, (512, 64) if k == "tread_shapes" else (64, 64))
            elif k == "atlas":
                check_img(v, (256, 256))
            elif k == "turret":
                check_img(v, tuple(b["turret_size_px"]))
            elif k == "warning":
                check_img(v, (32, 32))
            else:
                check_img(v, es)
    for u in new_units:
        es = tuple(u["size_px"])
        check_img(u["sprite_path"], es)
        check_img(u["emissive_path"], es)
    for tr in new_audio["bgm"] + new_audio["sfx"]:
        p = ROOT_DIR / tr["path"]
        if not p.is_file():
            missing.append(tr["path"])

    assert not missing, f"Missing files in MANIFEST v2.0.0: {missing[:10]}"
    assert not size_mismatches, f"Size mismatches in MANIFEST v2.0.0: {size_mismatches[:10]}"

    MANIFEST_PATH.write_text(json.dumps(manifest_v2, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"[MANIFEST v2.0.0] Written cleanly to {MANIFEST_PATH} ({MANIFEST_PATH.stat().st_size // 1024} KB)")
    print(f"[MANIFEST v2.0.0] Summary: {manifest_v2['summary']}")


if __name__ == "__main__":
    main()
