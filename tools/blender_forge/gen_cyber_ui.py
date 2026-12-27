"""
Generates 9-slice chamfered Tactical Neo-Cyber UI Pack (64x64 RGBA8 PNGs) into assets/ui/.
Neutral grayscale/slate borders so Godot StyleBoxTexture.modulate_color tints cleanly
to Cyan / Amber / Crimson / Emerald without hue muddying!
"""
from __future__ import annotations

from pathlib import Path
from PIL import Image, ImageDraw

OUT_DIR = Path(r"c:\MInd\assets\ui")


def _chamfer_poly(size: int, inset: int, cut: int) -> list[tuple[int, int]]:
    s = size - 1 - inset
    i = inset
    return [
        (i + cut, i),
        (s - cut, i),
        (s, i + cut),
        (s, s - cut),
        (s - cut, s),
        (i + cut, s),
        (i, s - cut),
        (i, i + cut),
    ]


def make_nine_slice(
    filename: str,
    fill_top: tuple[int, int, int, int],
    fill_bot: tuple[int, int, int, int],
    border_col: tuple[int, int, int, int],
    inner_bevel: tuple[int, int, int, int] | None,
    tick_col: tuple[int, int, int, int],
    cut: int = 6,
    border_w: int = 1,
    tick_w: int = 2,
    size: int = 64,
    supersample: int = 4,
    corner_ticks: bool = True,
    scanlines: bool = True,
) -> Path:
    S = size * supersample
    c = cut * supersample
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))

    # Build vertical gradient canvas masked to outer chamfer polygon
    grad = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    gp = grad.load()
    for y in range(S):
        t = y / max(1, S - 1)
        r = int(fill_top[0] + (fill_bot[0] - fill_top[0]) * t)
        g = int(fill_top[1] + (fill_bot[1] - fill_top[1]) * t)
        b = int(fill_top[2] + (fill_bot[2] - fill_top[2]) * t)
        a = int(fill_top[3] + (fill_bot[3] - fill_top[3]) * t)
        if scanlines and (y // supersample) % 4 == 0:
            r = max(0, r - 2)
            g = max(0, g - 2)
            b = max(0, b - 2)
        for x in range(S):
            gp[x, y] = (r, g, b, a)

    mask = Image.new("L", (S, S), 0)
    md = ImageDraw.Draw(mask)
    md.polygon(_chamfer_poly(S, 0, c), fill=255)
    img.paste(grad, (0, 0), mask)

    draw = ImageDraw.Draw(img)

    # Outer crisp 1px border (neutral slate/light-gray for clean tinting!)
    outer = _chamfer_poly(S, 0, c)
    draw.polygon(outer, outline=border_col, width=border_w * supersample)

    # Subtle inner bevel line
    if inner_bevel is not None:
        inner = _chamfer_poly(S, 2 * supersample, max(2, c - supersample))
        draw.polygon(inner, outline=inner_bevel, width=supersample)

    # Crisp 2px corner bracket ticks on chamfer shoulders
    if corner_ticks:
        tl = 10 * supersample
        tw = tick_w * supersample
        o = 0
        m = S - 1
        # Top-left chamfer + shoulder
        draw.line([(o + c, o + tw // 2), (o + c + tl, o + tw // 2)], fill=tick_col, width=tw)
        draw.line([(o + tw // 2, o + c), (o + tw // 2, o + c + tl)], fill=tick_col, width=tw)
        draw.line([(o, o + c), (o + c, o)], fill=tick_col, width=tw)
        # Top-right
        draw.line([(m - c - tl, o + tw // 2), (m - c, o + tw // 2)], fill=tick_col, width=tw)
        draw.line([(m - tw // 2, o + c), (m - tw // 2, o + c + tl)], fill=tick_col, width=tw)
        draw.line([(m - c, o), (m, o + c)], fill=tick_col, width=tw)
        # Bottom-right
        draw.line([(m - c - tl, m - tw // 2), (m - c, m - tw // 2)], fill=tick_col, width=tw)
        draw.line([(m - tw // 2, m - c - tl), (m - tw // 2, m - c)], fill=tick_col, width=tw)
        draw.line([(m - c, m), (m, m - c)], fill=tick_col, width=tw)
        # Bottom-left
        draw.line([(o + c, m - tw // 2), (o + c + tl, m - tw // 2)], fill=tick_col, width=tw)
        draw.line([(o + tw // 2, m - c - tl), (o + tw // 2, m - c)], fill=tick_col, width=tw)
        draw.line([(o, m - c), (o + c, m)], fill=tick_col, width=tw)

    out = img.resize((size, size), Image.Resampling.LANCZOS)
    # Remove any near-white low-alpha corner fringe pixels while keeping smooth chamfer AA
    op = out.load()
    br_r, br_g, br_b = border_col[0], border_col[1], border_col[2]
    for y in range(size):
        for x in range(size):
            r, g, b, a = op[x, y]
            if 0 < a <= 24 and r >= 245 and g >= 245 and b >= 245:
                op[x, y] = (br_r, br_g, br_b, 0)
            elif 0 < a <= 24:
                # Also clamp subtle high-RGB corner pixels to border slate so tinting stays clean
                op[x, y] = (min(r, 220), min(g, 220), min(b, 220), a)
    dst = OUT_DIR / filename
    out.save(dst, format="PNG", optimize=True, compress_level=9)
    return dst


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    specs = [
        # Panels (dark carbon interior #0B111A -> #121C2B, neutral steel outer border + ticks)
        ("panel_cyber.png", (16, 24, 36, 238), (10, 16, 25, 242), (96, 114, 136, 255), (42, 54, 70, 200), (176, 194, 214, 255), 6, 1, 2, True),
        ("panel_cyber_elevated.png", (24, 34, 48, 246), (14, 21, 32, 248), (128, 148, 170, 255), (58, 72, 92, 215), (218, 228, 240, 255), 6, 1, 2, True),
        # Cards (neutral border so modulate_color tints cleanly!)
        ("card_cyber.png", (20, 28, 40, 232), (13, 19, 28, 238), (88, 102, 120, 255), (36, 46, 60, 180), (156, 170, 188, 255), 6, 1, 2, True),
        ("card_cyber_selected.png", (32, 46, 62, 245), (18, 28, 40, 248), (210, 220, 232, 255), (120, 136, 154, 225), (245, 248, 252, 255), 6, 1, 2, True),
        # Buttons (neutral slate grayscale borders — tint cleanly to Cyan/Amber/Crimson!)
        ("btn_cyber_normal.png", (28, 36, 48, 240), (16, 22, 31, 244), (108, 122, 138, 255), (48, 58, 72, 190), (178, 190, 204, 255), 5, 1, 2, True),
        ("btn_cyber_hover.png", (42, 54, 68, 246), (26, 35, 48, 248), (168, 182, 196, 255), (86, 98, 114, 210), (232, 238, 245, 255), 5, 1, 2, True),
        ("btn_cyber_active.png", (58, 72, 88, 252), (34, 44, 58, 252), (228, 236, 244, 255), (130, 144, 160, 230), (255, 255, 255, 255), 5, 1, 2, True),
    ]
    total = 0
    for fn, ft, fb, brd, ib, tc, cut, bw, tw, ticks in specs:
        p = make_nine_slice(fn, ft, fb, brd, ib, tc, cut=cut, border_w=bw, tick_w=tw, corner_ticks=ticks)
        total += p.stat().st_size
        print(f"[UI] Wrote {p.name} ({p.stat().st_size} B)")
    print(f"[UI] Total 9-slice Cyber UI pack: {total} B ({len(specs)} files)")


if __name__ == "__main__":
    main()
