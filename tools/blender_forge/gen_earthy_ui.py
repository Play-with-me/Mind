"""
Generates Crisp Pixel-Art Earthy Tactical 9-Slice UI Pack (64x64 RGBA8 PNGs) into assets/ui/.
Stage 2 (v5.1):
  - Flat [6..57]x[6..57] core & uniform [6..57] stretch bands (zero Bayer / zero seam dots)
  - 3px crisp border + <= 5px corner chamfers/L-notches compatible with NINE_SLICE_MARGIN = 6.0
  - Strict material hierarchy: stone slate for base panels/cards/normal buttons;
    restrained burnished brass reserved for elevated modals, hover/selected/active states
  - 100% locked to earthy_palette.py, 0 ALPHA_FRINGE (binary alpha 0/255), >= 4 colors each
"""
from __future__ import annotations

from pathlib import Path
from PIL import Image

import sys
SCRIPT_DIR = str(Path(__file__).resolve().parent)
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import earthy_palette as ep
import postprocess_pixel as pp

OUT_DIR = Path(r"c:\MInd\assets\ui")


def _hex(c: str) -> tuple[int, int, int, int]:
    r, g, b = ep._hex_to_rgb(c)
    return (r, g, b, 255)


def make_earthy_nine_slice(
    filename: str,
    fill_core: str,
    outer_outline: str,
    rim_hi: str,
    rim_lo: str,
    inner_line: str,
    *,
    corner_accent: str | None = None,
    corner_inner: str | None = None,
    top_inner_highlight: str | None = None,
    cut: int = 3,
    size: int = 64,
) -> Path:
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()

    c_core = _hex(fill_core)
    c_out = _hex(outer_outline)
    c_hi = _hex(rim_hi)
    c_lo = _hex(rim_lo)
    c_in = _hex(inner_line)
    c_top_hi = _hex(top_inner_highlight) if top_inner_highlight else c_core
    c_cacc = _hex(corner_accent) if corner_accent else None
    c_cin = _hex(corner_inner) if corner_inner else c_cacc

    def inside_dist(x: int, y: int) -> int:
        """Exact Manhattan chamfer distance from outside edge (< 0 outside, 0 on border)."""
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
                if (x + y) < size - 1:
                    px[x, y] = c_hi
                else:
                    px[x, y] = c_lo
            elif d == 2:
                px[x, y] = c_in
            else:
                # Subtle 1px inner top highlight strictly inside top margin (y == 3 < 6)
                if y == 3 and top_inner_highlight is not None:
                    px[x, y] = c_top_hi
                else:
                    px[x, y] = c_core

    # Restrained <= 5px corner L-notches / accents strictly inside the 6x6 unstretched corners
    if c_cacc is not None:
        # Outer L-notch pixels along corner chamfer/shoulders (all within dx<=5, dy<=5)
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

        # Crisp 1px inner corner pin inside [0..5]x[0..5]
        if c_cin is not None:
            for cx, cy in (
                (4, 4), (size - 5, 4), (4, size - 5), (size - 5, size - 5),
            ):
                if inside_dist(cx, cy) >= 2:
                    px[cx, cy] = c_cin

    return pp.save_pixel_png(img, OUT_DIR / filename)


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    specs = [
        # 1. Base Panel: dark stone-charcoal, 0 brass
        dict(
            filename="panel_cyber.png",
            fill_core="#1B1E23",
            outer_outline="#121519",
            rim_hi="#363B42",
            rim_lo="#262A30",
            inner_line="#1D2126",
            cut=4,
        ),
        # 2. Elevated Panel (Modal / Tooltip / Popover): stone rim + restrained brass L-notch <= 5px
        dict(
            filename="panel_cyber_elevated.png",
            fill_core="#262A30",
            outer_outline="#121519",
            rim_hi="#464E56",
            rim_lo="#2F343A",
            inner_line="#1D2126",
            corner_accent="#C69B53",
            corner_inner="#9B7534",
            cut=4,
        ),
        # 3. Slot Card (BuildBar / inventory recessed slot): 0 brass, 0 rivets
        dict(
            filename="card_cyber.png",
            fill_core="#121519",
            outer_outline="#262A30",
            rim_hi="#1D2126",
            rim_lo="#1D2126",
            inner_line="#1B1E23",
            cut=2,
        ),
        # 4. Selected Card: burnished brass bezel + bright corner highlight
        dict(
            filename="card_cyber_selected.png",
            fill_core="#262A30",
            outer_outline="#6D5224",
            rim_hi="#DEB86E",
            rim_lo="#C69B53",
            inner_line="#1D2126",
            corner_accent="#EBD296",
            corner_inner="#DEB86E",
            cut=3,
        ),
        # 5. Normal Button: forged stone slate, 0 brass
        dict(
            filename="btn_cyber_normal.png",
            fill_core="#262A30",
            outer_outline="#121519",
            rim_hi="#464E56",
            rim_lo="#363B42",
            inner_line="#1D2126",
            cut=3,
        ),
        # 6. Hover Button: brighter stone bezel + <= 5px brass corner notch
        dict(
            filename="btn_cyber_hover.png",
            fill_core="#2F343A",
            outer_outline="#121519",
            rim_hi="#5E666E",
            rim_lo="#464E56",
            inner_line="#262A30",
            corner_accent="#C69B53",
            corner_inner="#C69B53",
            cut=3,
        ),
        # 7. Active / Pressed Button: dark bronze core (> 8:1 AAA w/ #EAE5DA) + brass bezel & #EBD296 corner
        dict(
            filename="btn_cyber_active.png",
            fill_core="#423217",
            outer_outline="#121519",
            rim_hi="#DEB86E",
            rim_lo="#C69B53",
            inner_line="#281E17",
            corner_accent="#EBD296",
            corner_inner="#EBD296",
            cut=3,
        ),
    ]
    paths = []
    for sp in specs:
        p = make_earthy_nine_slice(**sp)
        paths.append(p)
        with Image.open(p) as im:
            cols = {(r, g, b) for r, g, b, a in im.get_flattened_data() if a > 0}
        print(f"[UI] Wrote {p.name} ({p.stat().st_size} B, {len(cols)} colors)")
    rep = pp.verify_pixel_art(paths)
    print(f"[UI] Verify: fringe={rep['alpha_fringe_total_px']}px, off_palette={len(rep['off_palette_files'])}, ok={rep['ok']}")


if __name__ == "__main__":
    main()
