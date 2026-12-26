#!/usr/bin/env python3
"""Visual Asset & Pixel Art Quality Validator for MInd (Dept 6 · QA & Verification).

Usage:
    python tests/validate_visuals.py --scope wave1
    python tests/validate_visuals.py --scope buildings
    python tests/validate_visuals.py --scope all
"""

from __future__ import annotations

import argparse
from collections import deque
import json
from pathlib import Path
import sys
from typing import Any

from PIL import Image


ROOT_DIR = Path(__file__).resolve().parent.parent
ASSETS_DIR = ROOT_DIR / "assets"
MANIFEST_PATH = ASSETS_DIR / "MANIFEST.json"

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


def _check_belt_no_static_chevron(img_path: Path) -> list[str]:
    errs: list[str] = []
    rel = str(img_path.relative_to(ROOT_DIR))
    if not img_path.is_file():
        return [f"MISSING_BELT: {rel}"]

    with Image.open(img_path) as im:
        if im.mode != "RGBA":
            return [f"MODE: {rel} expected RGBA, got {im.mode}"]
        w, h = im.size
        px = im.load()
        y_start = min(10, h)
        y_end = min(22, h)
        bad_pixels = 0
        max_lum = 0.0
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
                # Flag bright or bright-saturated static chevron marks in the belt trough
                if lum > 115.0 or (lum > 85.0 and sat > 0.35):
                    bad_pixels += 1
        if bad_pixels > 0:
            errs.append(
                f"BELT_CHEVRON: {rel} center trough (y=10..21) contains {bad_pixels} bright/saturated "
                f"static chevron pixels (max_lum={max_lum:.1f})"
            )
    return errs


def _validate_building_entry(
    b: dict[str, Any],
    errors: list[str],
    require_multilayer_if_present: bool = True,
) -> int:
    checked = 0
    bid = str(b.get("building_id", ""))
    size_px_raw = b.get("size_px", [32, 32])
    size_px = (int(size_px_raw[0]), int(size_px_raw[1]))
    layers = b.get("layers", {})

    for layer_key in ("idle", "active", "arrow"):
        rel = layers.get(layer_key)
        if not rel:
            errors.append(f"MANIFEST: Building {bid} missing layers.{layer_key}")
            continue
        p = ROOT_DIR / str(rel)
        is_quality = layer_key in ("idle", "active")
        errors.extend(_analyze_pixel_art(p, size_px, check_quality=is_quality))
        checked += 1

    if "turret" in layers:
        turret_rel = str(layers["turret"])
        t_raw = b.get("turret_size_px", size_px_raw)
        t_size = (int(t_raw[0]), int(t_raw[1]))
        errors.extend(_analyze_pixel_art(ROOT_DIR / turret_rel, t_size, check_quality=True))
        checked += 1

    if require_multilayer_if_present:
        for suffix in ("_top.png", "_emissive.png"):
            extra = ASSETS_DIR / "sprites" / "buildings" / f"{bid}{suffix}"
            if extra.is_file():
                errors.extend(_analyze_pixel_art(extra, size_px, check_quality=False))
                checked += 1

    return checked


def validate_scope(scope: str) -> tuple[int, list[str]]:
    errors: list[str] = []
    checked = 0

    if not MANIFEST_PATH.is_file():
        return 0, [f"MANIFEST: Missing {MANIFEST_PATH.relative_to(ROOT_DIR)}"]

    try:
        manifest: dict[str, Any] = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    except Exception as exc:  # noqa: BLE001
        return 0, [f"MANIFEST: Invalid JSON: {exc}"]

    checked += _check_fonts(errors, manifest)

    buildings_by_id: dict[str, dict[str, Any]] = {
        str(b.get("building_id", "")): b for b in manifest.get("buildings", [])
    }
    units_by_id: dict[str, dict[str, Any]] = {
        str(u.get("unit_id", "")): u for u in manifest.get("units", [])
    }

    if scope == "wave1":
        for bid in WAVE1_BUILDINGS:
            if bid not in buildings_by_id:
                errors.append(f"MANIFEST: Wave 1 building '{bid}' missing from MANIFEST.json")
                continue
            checked += _validate_building_entry(buildings_by_id[bid], errors)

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
        return checked, errors

    # scope == "buildings" or scope == "all"
    if len(buildings_by_id) != 81:
        errors.append(f"MANIFEST: Expected 81 buildings, found {len(buildings_by_id)}")

    for bid in sorted(buildings_by_id.keys()):
        checked += _validate_building_entry(buildings_by_id[bid], errors)

    for belt_id in ("V1", "V3", "V12"):
        errors.extend(_check_belt_no_static_chevron(ASSETS_DIR / "sprites" / "buildings" / f"{belt_id}_idle.png"))
        checked += 1

    if scope == "buildings":
        return checked, errors

    # scope == "all"
    biomes = manifest.get("biomes", [])
    if len(biomes) != 6:
        errors.append(f"MANIFEST: Expected 6 biomes, found {len(biomes)}")
    for bm in biomes:
        bm_sz = (int(bm["size_px"][0]), int(bm["size_px"][1]))
        tiles_map = bm.get("tiles", {})
        for tkey in ("ground_a", "ground_b", "gravel_road"):
            rel = str(tiles_map.get(tkey, ""))
            if not rel:
                errors.append(f"MANIFEST: Biome {bm.get('id')} missing tiles.{tkey}")
                continue
            errors.extend(_analyze_pixel_art(ROOT_DIR / rel, bm_sz, check_quality=False))
            checked += 1

    resources = manifest.get("resources", [])
    if len(resources) != 54:
        errors.append(f"MANIFEST: Expected 54 resources, found {len(resources)}")
    for res in resources:
        rid = str(res.get("id", ""))
        b_sz = (int(res["belt_size_px"][0]), int(res["belt_size_px"][1]))
        i_sz = (int(res["icon_size_px"][0]), int(res["icon_size_px"][1]))
        errors.extend(
            _analyze_pixel_art(
                ROOT_DIR / str(res["belt_sprite_path"]),
                b_sz,
                check_quality=True,
                min_colors=4,
                max_flat_ratio=0.40,
            )
        )
        errors.extend(
            _analyze_pixel_art(
                ROOT_DIR / str(res["ui_icon_path"]),
                i_sz,
                check_quality=True,
                min_colors=6,
                max_flat_ratio=0.35,
            )
        )
        checked += 2
        if int(res.get("tier", 1)) == 0 and rid not in ("water", "lava"):
            dep_path = ASSETS_DIR / "tiles" / f"deposit_{rid}.png"
            if dep_path.is_file():
                errors.extend(_analyze_pixel_art(dep_path, (32, 32), check_quality=True))
                checked += 1

    units = manifest.get("units", [])
    if len(units) != 17:
        errors.append(f"MANIFEST: Expected 17 units, found {len(units)}")
    for u in units:
        uid = str(u.get("unit_id", ""))
        u_sz = (int(u["size_px"][0]), int(u["size_px"][1]))
        errors.extend(_analyze_pixel_art(ROOT_DIR / str(u["sprite_path"]), u_sz, check_quality=True))
        checked += 1
        em_path = ASSETS_DIR / "sprites" / "units" / f"{uid}_emissive.png"
        if em_path.is_file():
            errors.extend(_analyze_pixel_art(em_path, u_sz, check_quality=False))
            checked += 1

    for tile_rel in (
        "assets/tiles/water_deep.png",
        "assets/tiles/water_shore_n.png",
        "assets/tiles/water_shore_e.png",
        "assets/tiles/water_shore_s.png",
        "assets/tiles/water_shore_w.png",
        "assets/tiles/prop_tree_a.png",
        "assets/tiles/prop_tree_b.png",
        "assets/tiles/prop_rock_a.png",
    ):
        errors.extend(_analyze_pixel_art(ROOT_DIR / tile_rel, (32, 32), check_quality=False))
        checked += 1

    return checked, errors


def main() -> int:
    parser = argparse.ArgumentParser(description="Validate MInd visual assets and Pixel Art quality.")
    parser.add_argument(
        "--scope",
        choices=("wave1", "buildings", "all"),
        default="all",
        help="Validation scope (default: all)",
    )
    args = parser.parse_args()

    checked, errors = validate_scope(args.scope)
    if errors:
        print(f"[FAIL] validate_visuals.py --scope {args.scope}: {len(errors)} error(s) across {checked} checks")
        for err in errors:
            print(f"  - {err}")
        return 1

    print(f"[PASS] validate_visuals.py --scope {args.scope}: {checked} checks passed, 0 errors.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
