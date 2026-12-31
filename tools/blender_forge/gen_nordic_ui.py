"""
Generates Machined Nordic Slate & Copper 9-Slice UI Pack (7x 64x64 RGBA8 PNGs)
AND 5 crisp metallic 20x20 HUD toolbar icons into c:/MInd/assets/ui/.

v8.0 Gloss PBR 2D & Metallic-Glass UI Overhaul:
  - 0% Bayer dithering
  - Flat [6..57]x[6..57] stretch core (NINE_SLICE_MARGIN = 6.0)
  - Strictly uniform straight edge bands per ring d in 0..5 so wide BuildBar
    and tall Inspector never suffer asymmetric 9-slice stretching artifacts
  - Multi-stepped machined outer bevel (d=0 outline, d=1 NW specular rim / SE shadow,
    d=2 sloped bevel face, d=3 recessed dark inner groove, d=4 stepped collar lip,
    d=5 soft micro-AO transition into flat core)
  - Corner copper L-notches & machined rivets strictly inside the 6x6 unstretched corners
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
NINE_SLICE_MARGIN = 6


def _rgba(hx: str) -> tuple[int, int, int, int]:
    return npal.hex_to_rgba(hx, 255)


def _edge_side(x: int, y: int, size: int) -> str:
    """
    Classifies a border pixel into 'N', 'W', 'S', or 'E' with NW (315 deg) priority
    at exact corner diagonals. Guarantees straight edge bands [6..57] are
    100% uniform along their stretch axis.
    """
    dl = x
    dr = size - 1 - x
    dt = y
    db = size - 1 - y
    dmin = min(dt, dl, dr, db)
    if dt == dmin and dl == dmin:
        return "N"  # NW peak corner
    if dt == dmin and dr == dmin:
        return "N" if dt <= dr else "E"
    if db == dmin and dl == dmin:
        return "W" if dl <= db else "S"
    if dt == dmin:
        return "N"
    if dl == dmin:
        return "W"
    if dr == dmin:
        return "E"
    return "S"


def make_nordic_nine_slice(
    filename: str,
    fill_core: str,
    outer_outline: str,
    rim_n: str,
    rim_w: str,
    rim_e: str,
    rim_s: str,
    face_nw: str,
    face_se: str,
    groove_nw: str,
    groove_se: str,
    flange_nw: str,
    flange_se: str,
    ao_ring: str,
    *,
    corner_notch_hi: str | None = None,
    corner_notch_lo: str | None = None,
    rivet_hi: str | None = None,
    rivet_lo: str | None = None,
    corner_gleam: str | None = None,
    cut: int = 3,
    size: int = 64,
) -> Path:
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()

    c_core = _rgba(fill_core)
    c_out = _rgba(outer_outline)
    rim_map = {
        "N": _rgba(rim_n),
        "W": _rgba(rim_w),
        "E": _rgba(rim_e),
        "S": _rgba(rim_s),
    }
    c_face_nw = _rgba(face_nw)
    c_face_se = _rgba(face_se)
    c_grv_nw = _rgba(groove_nw)
    c_grv_se = _rgba(groove_se)
    c_flg_nw = _rgba(flange_nw)
    c_flg_se = _rgba(flange_se)
    c_ao = _rgba(ao_ring)

    def inside_dist(x: int, y: int) -> int:
        dx = min(x, size - 1 - x)
        dy = min(y, size - 1 - y)
        corner = dx + dy - cut
        return min(dx, dy, corner)

    def is_nw(x: int, y: int) -> bool:
        side = _edge_side(x, y, size)
        return side in ("N", "W")

    for y in range(size):
        for x in range(size):
            # Strict flat core invariant: [6..57]x[6..57] is always 1 uniform color
            if NINE_SLICE_MARGIN <= x < size - NINE_SLICE_MARGIN and NINE_SLICE_MARGIN <= y < size - NINE_SLICE_MARGIN:
                px[x, y] = c_core
                continue

            d = inside_dist(x, y)
            if d < 0:
                continue
            if d == 0:
                px[x, y] = c_out
            elif d == 1:
                px[x, y] = rim_map[_edge_side(x, y, size)]
            elif d == 2:
                px[x, y] = c_face_nw if is_nw(x, y) else c_face_se
            elif d == 3:
                px[x, y] = c_grv_nw if is_nw(x, y) else c_grv_se
            elif d == 4:
                px[x, y] = c_flg_nw if is_nw(x, y) else c_flg_se
            elif d == 5:
                px[x, y] = c_ao
            else:
                px[x, y] = c_core

    def _in_corner_zone(cx: int, cy: int) -> bool:
        return (cx < NINE_SLICE_MARGIN or cx >= size - NINE_SLICE_MARGIN) and (
            cy < NINE_SLICE_MARGIN or cy >= size - NINE_SLICE_MARGIN
        )

    def _set_corner_sym(ox: int, oy: int, color: tuple[int, int, int, int], min_d: int = 1) -> None:
        for cx, cy in (
            (ox, oy),
            (size - 1 - ox, oy),
            (ox, size - 1 - oy),
            (size - 1 - ox, size - 1 - oy),
        ):
            if 0 <= cx < size and 0 <= cy < size and _in_corner_zone(cx, cy):
                if inside_dist(cx, cy) >= min_d:
                    px[cx, cy] = color

    # Extra bright crisp chamfer gleam strictly at the NW (top-left) corner edge
    # Applied BEFORE copper L-notches so notches stay razor-clean and unbroken
    if corner_gleam is not None:
        c_gl = _rgba(corner_gleam)
        for ox, oy in ((cut, 1), (1, cut), (2, 2)):
            if 0 <= ox < NINE_SLICE_MARGIN and 0 <= oy < NINE_SLICE_MARGIN and inside_dist(ox, oy) == 1:
                px[ox, oy] = c_gl
        if inside_dist(cut + 1, 1) == 1:
            px[cut + 1, 1] = c_gl
        if inside_dist(1, cut + 1) == 1:
            px[1, cut + 1] = c_gl

    # Refined machined corner L-notches (strictly inside 6x6 unstretched corners)
    if corner_notch_hi is not None:
        c_nhi = _rgba(corner_notch_hi)
        c_nlo = _rgba(corner_notch_lo) if corner_notch_lo else c_nhi
        outer_notch = ((1, 5), (1, 4), (2, 3), (3, 2), (4, 1), (5, 1))
        inner_notch = ((2, 4), (3, 3), (4, 2))
        for ox, oy in outer_notch:
            _set_corner_sym(ox, oy, c_nhi, min_d=1)
        for ox, oy in inner_notch:
            _set_corner_sym(ox, oy, c_nlo, min_d=1)

    # Tiny crisp 2px machined corner rivet (top-left gleam + bottom-right seat)
    if rivet_hi is not None:
        c_rhi = _rgba(rivet_hi)
        c_rlo = _rgba(rivet_lo) if rivet_lo else _rgba("#121820")
        for cx, cy in (
            (4, 4),
            (size - 5, 4),
            (4, size - 5),
            (size - 5, size - 5),
        ):
            if _in_corner_zone(cx, cy) and inside_dist(cx, cy) >= 2:
                px[cx, cy] = c_rhi
        for cx, cy in (
            (5, 5),
            (size - 6, 5),
            (5, size - 6),
            (size - 6, size - 6),
        ):
            if _in_corner_zone(cx, cy) and inside_dist(cx, cy) >= 2:
                px[cx, cy] = c_rlo

    # Final mathematical guard for the [6..57]x[6..57] flat stretch core
    for y in range(NINE_SLICE_MARGIN, size - NINE_SLICE_MARGIN):
        for x in range(NINE_SLICE_MARGIN, size - NINE_SLICE_MARGIN):
            px[x, y] = c_core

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
    """Generates 5 crisp metallic 20x20 Nordic pixel HUD icons with binary alpha."""
    pmap = {
        "W": _rgba("#E8EEF2"),  # Bright frost NW specular top-edge
        "H": _rgba("#C8D4DC"),  # High metallic slate bevel
        "M": _rgba("#B8C5CE"),  # Mid slate frost body
        "S": _rgba("#8EA0AD"),  # Shadow frost
        "D": _rgba("#5D6E7C"),  # Crisp bottom bevel shade
        "K": _rgba("#222B34"),  # Grounded dark drop-shade
        "c": _rgba("#F2BFA6"),  # Copper specular highlight
        "C": _rgba("#E8A88A"),  # Warm copper face
        "R": _rgba("#8A4C34"),  # Deep copper shade
        "b": _rgba("#86C3DE"),  # North sea blue specular
        "B": _rgba("#7FB8D6"),  # North sea blue face
        "N": _rgba("#2B5B75"),  # Deep sea blue shade
    }
    icons: dict[str, list[str]] = {
        # 1. Tech Tree (branching metallic circuit nodes with copper core)
        "icon_hud_tech.png": [
            "....................",
            ".......WWWWWW.......",
            "......WccccccW......",
            "......WCCCCCCW......",
            "......WRRRRRRW......",
            ".......KDDDDK.......",
            "........KMMK........",
            "........KMMK........",
            "....WWWWWWWWWWWW....",
            "....WMMKDDDDKMMW....",
            "...WWWWWW..WWWWWW...",
            "...WHMMDK..KHMMDW...",
            "...WMDDSK..KMDDSW...",
            "...KDDDDK..KDDDDK...",
            "....KMMK....KMMK....",
            "...WWWWWW..WWWWWW...",
            "...WHMMDW..WHMMDW...",
            "...KDDDDK..KDDDDK...",
            "....KKKK....KKKK....",
            "....................",
        ],
        # 2. X-Ray Layer 0 (symmetric scan brackets + luminous pipe cross-section)
        "icon_hud_xray.png": [
            "....................",
            "..WWWWW......WWWWW..",
            "..WKKKD......DKKKW..",
            "..W..............W..",
            "..D...WWWWWWWW...D..",
            "..K..WbbbbbbbbW..K..",
            ".....WbBBWWBBbW.....",
            ".WWWWWBBWWWWBBWWWWW.",
            ".WbbbbBBBBBBBBbbbbW.",
            ".WBBBBBBWWWWBBBBBBW.",
            ".KNNNNBBBBBBBBNNNNK.",
            ".DDDDDBBBWWBBBDDDDD.",
            ".....DBBBWWBBBD.....",
            "..W..KNBBBBBBBK..W..",
            "..W..KNNNNNNNNK..W..",
            "..D...KDDDDDDK...D..",
            "..DKKKD......DKKKD..",
            "..KKKKK......KKKKK..",
            "....................",
            "....................",
        ],
        # 3. Tactical Map (crisp 3-panel folded map with dark valleys + copper pin)
        "icon_hud_map.png": [
            "....................",
            "......WWW....WW.....",
            "....WWWHMWWWWHMW....",
            "...WHMMKDHHMKDMMW...",
            "...WMMMKDMMMKDMMK...",
            "...WMMMKDccMKDMMK...",
            "...WMMMKDCcCKDMMK...",
            "...WMMMKDCRCKDMMK...",
            "...WMMMKDMCRKDMMK...",
            "...WMMMKDMMMKDMMK...",
            "...WMMMKDMMMKDMMK...",
            "...WMMMKDMMMKDMMK...",
            "...WSSSKDMMMKDSSK...",
            "...WDDDKDSSSKDDDK...",
            "...KKKKKDSSSKDKKK...",
            "........DDDDD.......",
            "........KKKKK.......",
            "....................",
            "....................",
            "....................",
        ],
        # 4. Tactical Pause (twin crisp beveled metallic bars + drop-shade)
        "icon_hud_pause.png": [
            "....................",
            "....................",
            "....WWWWW..WWWWW....",
            "....WHHHD..WHHHD....",
            "....WMMMD..WMMMD....",
            "....WMMMD..WMMMD....",
            "....WMMMD..WMMMD....",
            "....WMMMD..WMMMD....",
            "....WMMMD..WMMMD....",
            "....WMMMD..WMMMD....",
            "....WMMMD..WMMMD....",
            "....WMMMD..WMMMD....",
            "....WSSSD..WSSSD....",
            "....HDDDD..HDDDD....",
            "....DDDDD..DDDDD....",
            "....KKKKK..KKKKK....",
            "....................",
            "....................",
            "....................",
            "....................",
        ],
        # 5. System Menu (3 crisp beveled tactical bars, middle bar copper accent)
        "icon_hud_menu.png": [
            "....................",
            "....................",
            "..WWWWWWWWWWWWWWWW..",
            "..WHMMMMMMMMMMMMHD..",
            "..KDDDDDDDDDDDDDDK..",
            "..KKKKKKKKKKKKKKKK..",
            "....................",
            "..WWWWWWWWWWWWWWWW..",
            "..WccccCHMMMMMMMHD..",
            "..KRRRRDDDDDDDDDDK..",
            "..KKKKKKKKKKKKKKKK..",
            "....................",
            "..WWWWWWWWWWWWWWWW..",
            "..WHMMMMMMMMMMMMHD..",
            "..KDDDDDDDDDDDDDDK..",
            "..KKKKKKKKKKKKKKKK..",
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
        # 1. Base Panel: dark machined brushed slate, 0% copper
        dict(
            filename="panel_cyber.png",
            fill_core="#171E26",
            outer_outline="#0C1015",
            rim_n="#82919E",
            rim_w="#5D6E7C",
            rim_e="#222B34",
            rim_s="#151D24",
            face_nw="#2D3844",
            face_se="#1E2A34",
            groove_nw="#0C1015",
            groove_se="#27303A",
            flange_nw="#222B34",
            flange_se="#151D24",
            ao_ring="#151D24",
            rivet_hi="#82919E",
            rivet_lo="#121820",
            corner_gleam="#99A9B5",
            cut=4,
        ),
        # 2. Elevated Panel (Modal / Tooltip / Popover): raised slate + copper L-notch
        dict(
            filename="panel_cyber_elevated.png",
            fill_core="#222B34",
            outer_outline="#0C1015",
            rim_n="#99A9B5",
            rim_w="#82919E",
            rim_e="#2C3A47",
            rim_s="#1A2129",
            face_nw="#384757",
            face_se="#27303A",
            groove_nw="#0C1015",
            groove_se="#384757",
            flange_nw="#2D3844",
            flange_se="#171E26",
            ao_ring="#1A2129",
            corner_notch_hi="#C87654",
            corner_notch_lo="#E8A88A",
            rivet_hi="#F2BFA6",
            rivet_lo="#5E3323",
            corner_gleam="#C8D4DC",
            cut=4,
        ),
        # 3. Slot Card (BuildBar / inventory recessed socket): inverted lighting, 0% copper
        dict(
            filename="card_cyber.png",
            fill_core="#121820",
            outer_outline="#2D3844",
            rim_n="#121820",
            rim_w="#151D24",
            rim_e="#384757",
            rim_s="#4C5E70",
            face_nw="#151D24",
            face_se="#222B34",
            groove_nw="#0C1015",
            groove_se="#27303A",
            flange_nw="#0C1015",
            flange_se="#171E26",
            ao_ring="#121820",
            cut=2,
        ),
        # 4. Selected Card: luminous machined brushed copper bezel + brass rivets
        dict(
            filename="card_cyber_selected.png",
            fill_core="#222B34",
            outer_outline="#5E3323",
            rim_n="#F2BFA6",
            rim_w="#E8A080",
            rim_e="#C87654",
            rim_s="#8A4C34",
            face_nw="#C87654",
            face_se="#8A4C34",
            groove_nw="#271C17",
            groove_se="#5E3323",
            flange_nw="#3D2920",
            flange_se="#1A2129",
            ao_ring="#171E26",
            corner_notch_hi="#F5C270",
            corner_notch_lo="#E8A88A",
            rivet_hi="#F5C270",
            rivet_lo="#5E3323",
            corner_gleam="#F2BFA6",
            cut=3,
        ),
        # 5. Normal Button: crisp tactile raised Nordic slate bevel, 0% copper
        dict(
            filename="btn_cyber_normal.png",
            fill_core="#222B34",
            outer_outline="#0C1015",
            rim_n="#99A9B5",
            rim_w="#82919E",
            rim_e="#222B34",
            rim_s="#151D24",
            face_nw="#4C5E70",
            face_se="#27303A",
            groove_nw="#0C1015",
            groove_se="#384757",
            flange_nw="#384757",
            flange_se="#171E26",
            ao_ring="#1A2129",
            rivet_hi="#B8C5CE",
            rivet_lo="#121820",
            corner_gleam="#C8D4DC",
            cut=3,
        ),
        # 6. Hover Button: luminous specular chamfer + copper corner notches
        dict(
            filename="btn_cyber_hover.png",
            fill_core="#2D3844",
            outer_outline="#0C1015",
            rim_n="#E2ECF2",
            rim_w="#C8D4DC",
            rim_e="#3A4B5C",
            rim_s="#2C3A47",
            face_nw="#5D6E7C",
            face_se="#384757",
            groove_nw="#151D24",
            groove_se="#4C5E70",
            flange_nw="#4C5E70",
            flange_se="#222B34",
            ao_ring="#222B34",
            corner_notch_hi="#C87654",
            corner_notch_lo="#E8A88A",
            rivet_hi="#F2BFA6",
            rivet_lo="#5E3323",
            corner_gleam="#E8EEF2",
            cut=3,
        ),
        # 7. Active / Pressed Button: bronze core (>8:1 AAA w/ #E8EEF2) + luminous copper chamfer
        dict(
            filename="btn_cyber_active.png",
            fill_core="#3D2920",
            outer_outline="#0C1015",
            rim_n="#F2BFA6",
            rim_w="#E8A080",
            rim_e="#8A4C34",
            rim_s="#5E3323",
            face_nw="#C87654",
            face_se="#5E3323",
            groove_nw="#271C17",
            groove_se="#8A4C34",
            flange_nw="#271C17",
            flange_se="#5E3323",
            ao_ring="#271C17",
            corner_notch_hi="#F5C270",
            corner_notch_lo="#E8A080",
            rivet_hi="#F5C270",
            rivet_lo="#271C17",
            corner_gleam="#F5C270",
            cut=3,
        ),
    ]

    paths: list[Path] = [make_nordic_nine_slice(**sp) for sp in specs]
    paths.extend(generate_hud_icons())

    # Self-audit: RGBA8, exact dims, 0 ALPHA_FRINGE, 100% in nordic_palette, flat [6..57] core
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
            if p.name.startswith("icon_hud_"):
                assert im.size == (20, 20), f"{p.name} expected 20x20, got {im.size}"
            else:
                assert im.size == (64, 64), f"{p.name} expected 64x64, got {im.size}"
                core_cols = {px[x, y] for y in range(6, 58) for x in range(6, 58)}
                assert len(core_cols) == 1, f"{p.name} stretch core [6..57] not flat: {len(core_cols)}"
                assert len(cols) >= 4, f"{p.name} has <4 colors: {len(cols)}"
            print(f"[NORDIC UI v8.0] {p.name:<28} {im.size[0]}x{im.size[1]}  colors={len(cols)}")

    assert fringe_total == 0 and off_pal == 0, f"fringe={fringe_total}, off_pal={off_pal}"
    print(f"[NORDIC UI v8.0] All {len(paths)} UI assets verified: 0 ALPHA_FRINGE, 0 off-palette, flat [6..57] core.")


if __name__ == "__main__":
    main()
