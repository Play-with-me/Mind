"""
Generates Crisp Nordic Slate & Copper 9-Slice UI Pack (7x 64x64 RGBA8 PNGs)
AND 5 crisp 20x20 HUD toolbar icons into c:/MInd/assets/ui/.

Invariants:
  - 0% Bayer dithering
  - Flat [6..57]x[6..57] stretch core (NINE_SLICE_MARGIN = 6.0)
  - Binary alpha (0 or 255 -> 0 ALPHA_FRINGE)
  - 100% locked to nordic_palette.py
  - Separate border Copper (#C87654) vs WCAG AA/AAA text/icon tones
"""
from __future__ import annotations

from pathlib import Path
import sys
from PIL import Image

SCRIPT_DIR = str(Path(__file__).resolve().parent)
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import nordic_palette as npal

OUT_DIR = Path(r"c:\MInd\assets\ui")


def _rgba(hx: str) -> tuple[int, int, int, int]:
    return npal.hex_to_rgba(hx, 255)


def make_nordic_nine_slice(
    filename: str,
    fill_core: str,
    outer_outline: str,
    rim_hi: str,
    rim_lo: str,
    inner_line: str,
    *,
    corner_accent: str | None = None,
    corner_inner: str | None = None,
    cut: int = 3,
    size: int = 64,
) -> Path:
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()

    c_core = _rgba(fill_core)
    c_out = _rgba(outer_outline)
    c_hi = _rgba(rim_hi)
    c_lo = _rgba(rim_lo)
    c_in = _rgba(inner_line)
    c_cacc = _rgba(corner_accent) if corner_accent else None
    c_cin = _rgba(corner_inner) if corner_inner else c_cacc

    def inside_dist(x: int, y: int) -> int:
        dx = min(x, size - 1 - x)
        dy = min(y, size - 1 - y)
        corner = dx + dy - cut
        return min(dx, dy, corner)

    for y in range(size):
        for x in range(size):
            d = inside_dist(x, y)
            if d < 0:
                continue
            if d == 0:
                px[x, y] = c_out
            elif d == 1:
                px[x, y] = c_hi if (x + y) < size - 1 else c_lo
            elif d == 2:
                px[x, y] = c_in
            else:
                px[x, y] = c_core

    # Restrained <= 5px copper L-notch strictly inside the 6x6 corners
    if c_cacc is not None:
        outer_notch_offsets = (
            (1, 5), (1, 4), (2, 3), (3, 2), (4, 1), (5, 1),
            (2, 4), (3, 3), (4, 2),
        )
        for ox, oy in outer_notch_offsets:
            for cx, cy in (
                (ox, oy),
                (size - 1 - ox, oy),
                (ox, size - 1 - oy),
                (size - 1 - ox, size - 1 - oy),
            ):
                if 0 <= cx < size and 0 <= cy < size:
                    d = inside_dist(cx, cy)
                    if d >= 1:
                        px[cx, cy] = c_cacc if d == 1 else (c_cin if c_cin is not None else c_cacc)

        if c_cin is not None:
            for cx, cy in (
                (4, 4), (size - 5, 4), (4, size - 5), (size - 5, size - 5),
            ):
                if inside_dist(cx, cy) >= 2:
                    px[cx, cy] = c_cin

    out_path = OUT_DIR / filename
    img.save(out_path, format="PNG", optimize=True)
    return out_path


def _draw_icon_from_ascii(filename: str, rows: list[str], palette_map: dict[str, tuple[int, int, int, int]]) -> Path:
    assert len(rows) == 20 and all(len(r) == 20 for r in rows), f"{filename} must be 20x20"
    img = Image.new("RGBA", (20, 20), (0, 0, 0, 0))
    px = img.load()
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in palette_map:
                px[x, y] = palette_map[ch]
    out_path = OUT_DIR / filename
    img.save(out_path, format="PNG", optimize=True)
    return out_path


def generate_hud_icons() -> list[Path]:
    """Generates 5 crisp 20x20 Nordic pixel HUD icons with binary alpha."""
    pmap = {
        "#": _rgba("#E8EEF2"),  # Bright frost highlight
        "M": _rgba("#B8C5CE"),  # Mid slate frost
        "D": _rgba("#8EA0AD"),  # Shadow frost
        "C": _rgba("#E8A88A"),  # Warm copper accent
        "B": _rgba("#7FB8D6"),  # North sea blue accent
    }
    icons: dict[str, list[str]] = {
        # 1. Tech Tree (branching circuit/tech nodes)
        "icon_hud_tech.png": [
            "....................",
            "....................",
            ".......######.......",
            ".......#CCCC#.......",
            ".......#CCCC#.......",
            ".......######.......",
            ".........MM.........",
            ".........MM.........",
            "....MMMMMMMMMMMM....",
            "....MM........MM....",
            "...####......####...",
            "...#MM#......#MM#...",
            "...#MM#......#MM#...",
            "...####......####...",
            "....MM........MM....",
            "....MM........MM....",
            "...####......####...",
            "...#DD#......#DD#...",
            "...####......####...",
            "....................",
        ],
        # 2. X-Ray Layer 0 (cross-section pipe + scan lens)
        "icon_hud_xray.png": [
            "....................",
            "....................",
            "..#####......#####..",
            "..#.............##..",
            "..#...########...#..",
            "..#...#BBBBBB#...#..",
            "......#BB##BB#......",
            "......#B####B#......",
            "..#####BB##BB#####..",
            "..#BBBBBBBBBBBBBB#..",
            "..#BBBBBBBBBBBBBB#..",
            "..#####BB##BB#####..",
            "......#B####B#......",
            "......#BB##BB#......",
            "..#...#BBBBBB#...#..",
            "..#...########...#..",
            "..#.............##..",
            "..#####......#####..",
            "....................",
            "....................",
        ],
        # 3. Tactical Map (folded 3-panel map with marker)
        "icon_hud_map.png": [
            "....................",
            "....................",
            "......###...###.....",
            "....###MM####MM#....",
            "...##MM##MM##MM#....",
            "...#MMM##MM##MM#....",
            "...#M##CCMM##MM#....",
            "...#M#CCCCM##MM#....",
            "...#M##CCMM##MM#....",
            "...#MMM##MM##MM#....",
            "...#MMM##MM##MM#....",
            "...#MMM##MM##MM#....",
            "...#MMM##MM####M....",
            "...#MMM##MM#..##....",
            "...#MMM##MM#........",
            "...#MM####M#........",
            "...###....##........",
            "....................",
            "....................",
            "....................",
        ],
        # 4. Tactical Pause (twin beveled bars)
        "icon_hud_pause.png": [
            "....................",
            "....................",
            "....................",
            "....#####..#####....",
            "....#####..#####....",
            "....###MM..###MM....",
            "....###MM..###MM....",
            "....###MM..###MM....",
            "....###MM..###MM....",
            "....###MM..###MM....",
            "....###MM..###MM....",
            "....###MM..###MM....",
            "....###MM..###MM....",
            "....###MM..###MM....",
            "....#MMMM..#MMMM....",
            "....#DDDD..#DDDD....",
            "....DDDDD..DDDDD....",
            "....................",
            "....................",
            "....................",
        ],
        # 5. System Menu (3 crisp notched tactical bars)
        "icon_hud_menu.png": [
            "....................",
            "....................",
            "....................",
            "..################..",
            "..#MMMMMMMMMMMMMM#..",
            "..DDDDDDDDDDDDDDDD..",
            "....................",
            "....................",
            "..################..",
            "..#CCCCCMMMMMMMMM#..",
            "..DDDDDDDDDDDDDDDD..",
            "....................",
            "....................",
            "..################..",
            "..#MMMMMMMMMMMMMM#..",
            "..DDDDDDDDDDDDDDDD..",
            "....................",
            "....................",
            "....................",
            "....................",
        ],
    }
    return [_draw_icon_from_ascii(fn, rows, pmap) for fn, rows in icons.items()]


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    specs = [
        # 1. Base Panel: dark Nordic slate, 0% copper
        dict(
            filename="panel_cyber.png",
            fill_core="#171E26",
            outer_outline="#0C1015",
            rim_hi="#384757",
            rim_lo="#222B34",
            inner_line="#121820",
            cut=4,
        ),
        # 2. Elevated Panel (Modal / Tooltip / Popover): slate rim + <= 5px copper L-notch
        dict(
            filename="panel_cyber_elevated.png",
            fill_core="#222B34",
            outer_outline="#0C1015",
            rim_hi="#4C5E70",
            rim_lo="#384757",
            inner_line="#171E26",
            corner_accent="#C87654",
            corner_inner="#E8A88A",
            cut=4,
        ),
        # 3. Slot Card (BuildBar / inventory recessed slot): 0% copper
        dict(
            filename="card_cyber.png",
            fill_core="#121820",
            outer_outline="#222B34",
            rim_hi="#384757",
            rim_lo="#171E26",
            inner_line="#171E26",
            cut=2,
        ),
        # 4. Selected Card: brushed copper bezel + bright highlight
        dict(
            filename="card_cyber_selected.png",
            fill_core="#222B34",
            outer_outline="#8A4C34",
            rim_hi="#E8A080",
            rim_lo="#C87654",
            inner_line="#171E26",
            corner_accent="#F5C270",
            corner_inner="#E8A88A",
            cut=3,
        ),
        # 5. Normal Button: Nordic slate, 0% copper
        dict(
            filename="btn_cyber_normal.png",
            fill_core="#222B34",
            outer_outline="#0C1015",
            rim_hi="#4C5E70",
            rim_lo="#384757",
            inner_line="#171E26",
            cut=3,
        ),
        # 6. Hover Button: brighter slate bezel + <= 5px copper corner notch
        dict(
            filename="btn_cyber_hover.png",
            fill_core="#2D3844",
            outer_outline="#0C1015",
            rim_hi="#5D6E7C",
            rim_lo="#4C5E70",
            inner_line="#222B34",
            corner_accent="#C87654",
            corner_inner="#C87654",
            cut=3,
        ),
        # 7. Active / Pressed Button: dark bronze core (>8:1 AAA w/ #E8EEF2) + copper bezel
        dict(
            filename="btn_cyber_active.png",
            fill_core="#3D2920",
            outer_outline="#0C1015",
            rim_hi="#E8A080",
            rim_lo="#C87654",
            inner_line="#271C17",
            corner_accent="#F5C270",
            corner_inner="#E8A080",
            cut=3,
        ),
    ]

    paths: list[Path] = [make_nordic_nine_slice(**sp) for sp in specs]
    paths.extend(generate_hud_icons())

    # Self-audit: RGBA8, 0 ALPHA_FRINGE, 100% in nordic_palette, flat [6..57] core
    fringe_total = 0
    off_pal = 0
    for p in paths:
        with Image.open(p) as im:
            assert im.mode == "RGBA"
            px = im.load()
            cols = set()
            for y in range(im.height):
                for x in range(im.width):
                    r, g, b, a = px[x, y]
                    if 0 < a < 255:
                        fringe_total += 1
                    if a == 255:
                        cols.add((r, g, b))
                        if (r, g, b) not in npal.PALETTE_RGB_SET:
                            off_pal += 1
            if im.size == (64, 64):
                core_cols = {px[x, y] for y in range(6, 58) for x in range(6, 58)}
                assert len(core_cols) == 1, f"{p.name} stretch core [6..57] not flat: {len(core_cols)}"
                assert len(cols) >= 4, f"{p.name} has <4 colors: {len(cols)}"
            print(f"[NORDIC UI] {p.name:<28} {im.size[0]}x{im.size[1]}  colors={len(cols)}")

    assert fringe_total == 0 and off_pal == 0, f"fringe={fringe_total}, off_pal={off_pal}"
    print(f"[NORDIC UI] All {len(paths)} UI assets verified: 0 ALPHA_FRINGE, 0 off-palette, 0% Bayer.")


if __name__ == "__main__":
    main()
