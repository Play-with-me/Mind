"""
Nordic Slate & Copper Clockwork Pixel Shaper (v6.0).
Implements Zero-AA Multi-Pass -> 0% Bayer nearest-palette quantization,
4 brightness tiers >= 36 L, 1px #1A2129 outline, 1px #E2ECF2 NW rim bevel,
binary alpha (0 ALPHA_FRINGE), and <= 5% emissive capping at 64x64 px/tile.
"""
from __future__ import annotations

import colorsys
import io
import math
from pathlib import Path
import sys
import time
from typing import Iterable

SCRIPT_DIR = str(Path(__file__).resolve().parent)
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import nordic_palette as npal

try:
    from PIL import Image, ImageEnhance, ImageFilter
    HAS_PIL = True
except ImportError:
    Image = None
    ImageEnhance = None
    ImageFilter = None
    HAS_PIL = False


OUTLINE_RGB = npal.hex_to_rgb(npal.OUTLINE_HEX)     # #1A2129
NW_BEVEL_RGB = npal.hex_to_rgb(npal.NW_BEVEL_HEX)   # #E2ECF2
COPPER_HI_RGB = npal.hex_to_rgb("#E8A080")
PATINA_HI_RGB = npal.hex_to_rgb("#83C2BA")

SLATE_RAMP_RGBS = [npal.hex_to_rgb(h) for h in npal.SLATE_TIERS]
CANYON_NEUTRAL_RGBS = [
    npal.hex_to_rgb(h)
    for h in npal.PALETTE_RAMPS["canyon_rock"][2:]  # #1E2A34 .. #99A9B5
] + [OUTLINE_RGB, NW_BEVEL_RGB]
NEUTRAL_MATCH_RGBS = SLATE_RAMP_RGBS + CANYON_NEUTRAL_RGBS
NEUTRAL_MATCH_SET = set(NEUTRAL_MATCH_RGBS)

ARCTIC_MINERAL_SET = {npal.hex_to_rgb(h) for h in npal.PALETTE_RAMPS["arctic_mineral"]}
AGED_PATINA_SET = {npal.hex_to_rgb(h) for h in npal.PALETTE_RAMPS["aged_patina"]}

ACCENT_RAMPS_RGBS = [
    npal.hex_to_rgb(h)
    for key in (
        "brushed_copper",
        "aged_patina",
        "furnace_amber",
        "north_sea_blue",
        "arctic_mineral",
        "nordic_timber",
        "nordic_hazard_lava",
    )
    for h in npal.PALETTE_RAMPS[key]
]
COMBINED_MATCH_RGBS = NEUTRAL_MATCH_RGBS + ACCENT_RAMPS_RGBS
_CANDS_NO_ARCTIC = [c for c in COMBINED_MATCH_RGBS if c not in ARCTIC_MINERAL_SET]
_CANDS_NO_PATINA = [c for c in COMBINED_MATCH_RGBS if c not in AGED_PATINA_SET]
_CANDS_NO_ARCTIC_NO_PATINA = [
    c for c in COMBINED_MATCH_RGBS if c not in ARCTIC_MINERAL_SET and c not in AGED_PATINA_SET
]

_SNAP_CACHE: dict[tuple[int, int, int, bool], tuple[int, int, int]] = {}


def _rgb_sat(r: int, g: int, b: int) -> float:
    mx = max(r, g, b)
    mn = min(r, g, b)
    return 0.0 if mx == 0 else (mx - mn) / float(mx)


def _snap_to_slate_tier(lum: float) -> tuple[int, int, int]:
    """Maps neutral/sky-shaded slate luminance cleanly to the 4 Nordic Slate tiers (>= 36 L)."""
    if lum < 66.0:
        return SLATE_RAMP_RGBS[0]      # #27303A (L=46.8)
    if lum < 112.0:
        return SLATE_RAMP_RGBS[1]      # #4E5B69 (L=89.2)
    if lum < 176.0:
        return SLATE_RAMP_RGBS[2]      # #82919E (L=142.7)
    return SLATE_RAMP_RGBS[3]          # #C8D4DC (L=210.0)


def _snap_nordic_rgb(r: int, g: int, b: int, *, strict_4_tiers: bool = True) -> tuple[int, int, int]:
    """
    0% Bayer deterministic quantization into the Nordic Slate & Copper palette.
    Includes nordic_slate and canyon_rock in Hue-guarded redmean matching so cool
    sky-shaded slate (sat 0.21..0.42) snaps cleanly to the 4 SLATE_RAMP_RGBS tiers
    instead of jumping to arctic_mineral (purple) or aged_patina (teal), while
    preserving deliberate Copper, Patina, Amber, North Sea Blue, Arctic, Timber, and Hazard accents.
    """
    kr, kg, kb = r & 0xFE, g & 0xFE, b & 0xFE
    key = (kr, kg, kb, strict_4_tiers)
    hit = _SNAP_CACHE.get(key)
    if hit is not None:
        return hit

    if not strict_4_tiers:
        res = npal.nearest_rgb(kr, kg, kb, npal.PALETTE_RGB)
        _SNAP_CACHE[key] = res
        return res

    sat = _rgb_sat(kr, kg, kb)
    lum = 0.2126 * kr + 0.7152 * kg + 0.0722 * kb
    if sat < 0.21:
        res = _snap_to_slate_tier(lum)
    else:
        h, _, _ = colorsys.rgb_to_hsv(kr / 255.0, kg / 255.0, kb / 255.0)
        h_deg = h * 360.0
        if 189.0 < h_deg < 218.0:
            cands = _CANDS_NO_ARCTIC_NO_PATINA
        elif h_deg < 218.0:
            cands = _CANDS_NO_ARCTIC
        elif h_deg > 189.0:
            cands = _CANDS_NO_PATINA
        else:
            cands = COMBINED_MATCH_RGBS

        res = npal.nearest_rgb(kr, kg, kb, cands)
        if res in NEUTRAL_MATCH_SET:
            res = _snap_to_slate_tier(lum)

    _SNAP_CACHE[key] = res
    return res


def premultiply_box_resize(img: "Image.Image", size: tuple[int, int]) -> "Image.Image":
    """Alpha-safe BOX downsample preventing dark/white halos before binary alpha threshold."""
    rgba = img.convert("RGBA")
    if rgba.size == size:
        return rgba
    return rgba.convert("RGBa").resize(size, Image.Resampling.BOX).convert("RGBA")


def apply_nw_bevel(img: "Image.Image") -> "Image.Image":
    """
    Adds a crisp 1px #E2ECF2 NW rim bevel along top-left exposed silhouette edges
    AND raised interior step edges (delta L >= 40) BEFORE the 1px outer #1A2129 outline.
    """
    w, h = img.size
    src = img.load()
    out = img.copy()
    dst = out.load()
    copper_set = {npal.hex_to_rgb(c) for c in npal.PALETTE_RAMPS["brushed_copper"]}
    copper_bevel_rgb = npal.hex_to_rgb("#F2BFA6")
    patina_set = {npal.hex_to_rgb(c) for c in npal.PALETTE_RAMPS["aged_patina"]}
    dark_slate = SLATE_RAMP_RGBS[0]

    for y in range(h):
        for x in range(w):
            r, g, b, a = src[x, y]
            if a == 0:
                continue
            cur_l = 0.2126 * r + 0.7152 * g + 0.0722 * b
            n_px = src[x, y - 1] if y > 0 else (0, 0, 0, 0)
            w_px = src[x - 1, y] if x > 0 else (0, 0, 0, 0)
            n_step = (n_px[3] == 0) or (cur_l - (0.2126 * n_px[0] + 0.7152 * n_px[1] + 0.0722 * n_px[2]) >= 42.0)
            w_step = (w_px[3] == 0) or (cur_l - (0.2126 * w_px[0] + 0.7152 * w_px[1] + 0.0722 * w_px[2]) >= 42.0)
            if not (n_step or w_step):
                continue
            rgb = (r, g, b)
            if rgb in copper_set:
                dst[x, y] = (*copper_bevel_rgb, 255)
            elif rgb in patina_set:
                dst[x, y] = (*PATINA_HI_RGB, 255)
            elif rgb != dark_slate:
                dst[x, y] = (*NW_BEVEL_RGB, 255)
    return out


def apply_nordic_outline(img: "Image.Image") -> "Image.Image":
    """Adds a crisp 1px #1A2129 silhouette outline (NEVER #000000) around opaque pixels."""
    w, h = img.size
    src = img.load()
    out = img.copy()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] != 0:
                continue
            has_adj = False
            for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 0:
                    has_adj = True
                    break
            if has_adj:
                dst[x, y] = (*OUTLINE_RGB, 255)
    return out


def quantize_nordic_pixel_art(
    img: "Image.Image",
    target_size: tuple[int, int],
    *,
    outline: bool = True,
    nw_bevel: bool = True,
    strict_4_tiers: bool = True,
    alpha_threshold: int = 128,
    opaque_full: bool = False,
    contrast: float = 1.10,
    sharpen_pct: int = 45,
    brightness: float = 1.02,
    sat_boost: float = 1.02,
    gamma: float = 0.96,
) -> "Image.Image":
    """
    Converts a raw Cycles OptiX Zero-AA render into crisp 64px/tile Nordic pixel art
    with 0% Bayer dithering, 4 brightness tiers >= 36 L, binary alpha, 1px NW bevel,
    and 1px #1A2129 outline.
    """
    ds = premultiply_box_resize(img, target_size)

    if brightness != 1.0 or gamma != 1.0 or sat_boost != 1.0 or contrast != 1.0 or sharpen_pct > 0:
        rgb = ds.convert("RGB")
        a = ds.split()[3]
        if gamma != 1.0:
            lut = [min(255, int(((i / 255.0) ** gamma) * 255.0 + 0.5)) for i in range(256)]
            rgb = rgb.point(lut * 3)
        if brightness != 1.0:
            rgb = ImageEnhance.Brightness(rgb).enhance(brightness)
        if sat_boost != 1.0:
            rgb = ImageEnhance.Color(rgb).enhance(sat_boost)
        if contrast != 1.0:
            rgb = ImageEnhance.Contrast(rgb).enhance(contrast)
        if sharpen_pct > 0:
            rgb = rgb.filter(ImageFilter.UnsharpMask(radius=0.8, percent=sharpen_pct, threshold=4))
        r, g, b = rgb.split()
        ds = Image.merge("RGBA", (r, g, b, a))

    w, h = ds.size
    sp = ds.load()
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    op = out.load()

    # 0% Bayer — direct deterministic palette snap
    for y in range(h):
        for x in range(w):
            r, g, b, a = sp[x, y]
            if not opaque_full and a < alpha_threshold:
                op[x, y] = (0, 0, 0, 0)
                continue
            pr, pg, pb = _snap_nordic_rgb(r, g, b, strict_4_tiers=strict_4_tiers)
            op[x, y] = (pr, pg, pb, 255)

    if nw_bevel and not opaque_full:
        out = apply_nw_bevel(out)
    if outline and not opaque_full:
        out = apply_nordic_outline(out)

    return out


def quantize_nordic_emissive(
    em_img: "Image.Image",
    base_img: "Image.Image",
    target_size: tuple[int, int],
    *,
    max_pct: float = 4.4,
    luma_threshold: int = 38,
    tint_hex: str | None = None,
) -> "Image.Image":
    """Produces a crisp binary-alpha Nordic emissive overlay strictly <= max_pct of base solid pixels."""
    ds = premultiply_box_resize(em_img, target_size)
    bp = base_img.load()
    sp = ds.load()
    w, h = target_size
    forced_rgb = npal.hex_to_rgb(tint_hex) if tint_hex else None

    solid_count = 0
    candidates: list[tuple[int, int, int, tuple[int, int, int]]] = []
    for y in range(h):
        for x in range(w):
            if bp[x, y][3] > 0:
                solid_count += 1
            r, g, b, a = sp[x, y]
            if a < 64:
                continue
            luma = int(0.2126 * r + 0.7152 * g + 0.0722 * b)
            if luma < luma_threshold:
                continue
            pr, pg, pb = forced_rgb if forced_rgb is not None else npal.nearest_rgb(r, g, b, ACCENT_RAMPS_RGBS)
            candidates.append((luma, x, y, (pr, pg, pb)))

    max_allowed = max(1, int(min(solid_count, w * h) * (max_pct / 100.0)))
    if len(candidates) > max_allowed:
        candidates.sort(key=lambda t: t[0], reverse=True)
        candidates = candidates[:max_allowed]

    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    op = out.load()
    for _, x, y, (pr, pg, pb) in candidates:
        op[x, y] = (pr, pg, pb, 255)
    return out


def quantize_belt_item_32(
    img: "Image.Image",
    *,
    contrast: float = 1.12,
    brightness: float = 1.02,
    gamma: float = 0.96,
    core_px: int = 24,
) -> "Image.Image":
    """
    Exports a 32x32 RGBA8 belt item sprite with a crisp ~24x24 solid mineral/product core,
    1px NW bevel, and 1px #1A2129 dark outline for high contrast on dark belt beds.
    """
    rgba = img.convert("RGBA")
    alpha = rgba.split()[3]
    mask = alpha.point(lambda a: 255 if a >= 64 else 0)
    bbox = mask.getbbox()
    if bbox is None:
        return quantize_nordic_pixel_art(rgba, (32, 32), contrast=contrast, brightness=brightness, gamma=gamma)
    cropped = rgba.crop(bbox)
    cw, ch = cropped.size
    scale = core_px / float(max(1, max(cw, ch)))
    tw = max(1, min(28, int(round(cw * scale))))
    th = max(1, min(28, int(round(ch * scale))))
    resized = premultiply_box_resize(cropped, (tw, th))
    canvas = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    canvas.paste(resized, ((32 - tw) // 2, (32 - th) // 2))
    return quantize_nordic_pixel_art(
        canvas,
        (32, 32),
        outline=True,
        nw_bevel=True,
        contrast=contrast,
        brightness=brightness,
        gamma=gamma,
    )


def quantize_topdown_icon_64(
    layers: list["Image.Image"],
    *,
    contrast: float = 1.12,
    brightness: float = 1.02,
    gamma: float = 0.96,
    inner_px: int = 56,
) -> "Image.Image":
    """
    Builds a 64x64 0-deg Top-Down BuildBar icon matching _idle.png 1:1 by compositing
    the ortho top-down raw layers (base + optional top/turret/tread), cropping to silhouette,
    fitting cleanly to inner_px inside 64x64, and applying Nordic quantization + outline.
    """
    base = layers[0].convert("RGBA").copy()
    bw, bh = base.size
    for ov in layers[1:]:
        o = ov.convert("RGBA")
        if o.size != (bw, bh):
            base.alpha_composite(o, ((bw - o.width) // 2, (bh - o.height) // 2))
        else:
            base.alpha_composite(o)
    alpha = base.split()[3]
    mask = alpha.point(lambda a: 255 if a >= 64 else 0)
    bbox = mask.getbbox()
    if bbox is None:
        return quantize_nordic_pixel_art(base, (64, 64), contrast=contrast, brightness=brightness, gamma=gamma)
    cropped = base.crop(bbox)
    cw, ch = cropped.size
    scale = inner_px / float(max(1, max(cw, ch)))
    tw = max(1, min(60, int(round(cw * scale))))
    th = max(1, min(60, int(round(ch * scale))))
    resized = premultiply_box_resize(cropped, (tw, th))
    canvas = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    canvas.paste(resized, ((64 - tw) // 2, (64 - th) // 2))
    return quantize_nordic_pixel_art(
        canvas,
        (64, 64),
        outline=True,
        nw_bevel=True,
        contrast=contrast,
        brightness=brightness,
        gamma=gamma,
    )


def save_pixel_png(img: "Image.Image", path: str | Path) -> Path:
    p = Path(path)
    p.parent.mkdir(parents=True, exist_ok=True)
    buf = io.BytesIO()
    img.save(buf, format="PNG", optimize=True, compress_level=9)
    data = buf.getvalue()
    if p.exists():
        try:
            if p.read_bytes() == data:
                return p
        except OSError:
            pass
    last_err: Exception | None = None
    for attempt in range(16):
        try:
            with open(p, "wb") as fh:
                fh.write(data)
            return p
        except OSError as exc:
            last_err = exc
            if p.exists():
                try:
                    with open(p, "r+b") as fh:
                        fh.seek(0)
                        fh.write(data)
                        fh.truncate()
                    return p
                except OSError as exc2:
                    last_err = exc2
            time.sleep(0.05 * (attempt + 1))
    raise last_err  # type: ignore[misc]


def build_atlas_4x4(tile_imgs: list["Image.Image"], tile_size: int = 64) -> "Image.Image":
    assert len(tile_imgs) == 16
    atlas = Image.new("RGBA", (tile_size * 4, tile_size * 4), (0, 0, 0, 0))
    for mask, im in enumerate(tile_imgs):
        atlas.paste(im, ((mask % 4) * tile_size, (mask // 4) * tile_size))
    return atlas


def build_strip_8f(frames: list["Image.Image"], frame_size: int = 64) -> "Image.Image":
    assert len(frames) == 8
    strip = Image.new("RGBA", (frame_size * 8, frame_size), (0, 0, 0, 0))
    for idx, im in enumerate(frames):
        strip.paste(im, (idx * frame_size, 0))
    return strip


def opaque_fill_ratio(img: "Image.Image") -> float:
    px = img.load()
    w, h = img.size
    cnt = sum(1 for y in range(h) for x in range(w) if px[x, y][3] > 0)
    return cnt / float(max(1, w * h))


def detect_bayer_score(img: "Image.Image") -> float:
    """
    Measures 2x2 checkerboard alternation score (0.0 = flat regions, 1.0 = heavy Bayer stipple).
    Calm Nordic surfaces & 0% Bayer sprites stay well below 0.08.
    """
    rgba = img.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()
    alt = 0
    tot = 0
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            c = px[x, y]
            if c[3] == 0:
                continue
            l = px[x - 1, y]
            r = px[x + 1, y]
            u = px[x, y - 1]
            d = px[x, y + 1]
            if l[3] > 0 and r[3] > 0 and u[3] > 0 and d[3] > 0:
                tot += 1
                if c[:3] != l[:3] and l[:3] == r[:3] == u[:3] == d[:3]:
                    alt += 1
    return alt / float(max(1, tot))


def verify_v6_assets(
    asset_paths: Iterable[str | Path],
    assets_root: str | Path = r"c:/MInd/assets",
    *,
    max_assets_mb: float = 45.0,
    max_emissive_pct: float = 5.0,
) -> dict:
    fringe_files: list[tuple[str, int]] = []
    off_palette: list[tuple[str, int]] = []
    bayer_warnings: list[tuple[str, float]] = []
    emissive_stats: dict[str, float] = {}
    emissive_over: list[tuple[str, float]] = []
    checked = 0
    pal_set = npal.PALETTE_RGB_SET

    for raw in asset_paths:
        p = Path(raw)
        if not p.exists() or p.suffix.lower() != ".png":
            continue
        checked += 1
        im = Image.open(p).convert("RGBA")
        px = im.load()
        w, h = im.size
        fringe = 0
        bad_col = 0
        opaque = 0
        for y in range(h):
            for x in range(w):
                r, g, b, a = px[x, y]
                if 0 < a < 255:
                    fringe += 1
                if a > 0:
                    opaque += 1
                    if (r, g, b) not in pal_set:
                        bad_col += 1
        if fringe > 0:
            fringe_files.append((p.name, fringe))
        if bad_col > 0:
            off_palette.append((p.name, bad_col))

        bscore = detect_bayer_score(im)
        if bscore > 0.12:
            bayer_warnings.append((p.name, round(bscore, 3)))

        if p.stem.endswith("_emissive"):
            base_stem = p.stem[:-len("_emissive")]
            base_cand = p.with_name(f"{base_stem}.png")
            if not base_cand.exists():
                base_cand = p.with_name(f"{base_stem}_idle.png")
            if not base_cand.exists():
                base_cand = p.with_name(f"{base_stem}_active.png")
            denom = w * h
            if base_cand.exists():
                bm = Image.open(base_cand).convert("RGBA")
                bp = bm.load()
                solid = sum(1 for yy in range(bm.height) for xx in range(bm.width) if bp[xx, yy][3] > 0)
                if solid > 0:
                    denom = solid
            pct = (opaque / float(max(1, denom))) * 100.0
            emissive_stats[p.name] = round(pct, 2)
            if pct > max_emissive_pct:
                emissive_over.append((p.name, round(pct, 2)))

    root = Path(assets_root)
    total_bytes = sum(f.stat().st_size for f in root.rglob("*") if f.is_file())
    total_mb = round(total_bytes / (1024.0 * 1024.0), 2)
    return {
        "checked_files": checked,
        "alpha_fringe_files": fringe_files,
        "alpha_fringe_total_px": sum(n for _, n in fringe_files),
        "off_palette_files": off_palette,
        "bayer_warnings": bayer_warnings,
        "emissive_stats": emissive_stats,
        "emissive_over": emissive_over,
        "max_emissive_pct": max(emissive_stats.values(), default=0.0),
        "assets_total_mb": total_mb,
        "ok": (not fringe_files and not off_palette and not emissive_over and not bayer_warnings and total_mb <= max_assets_mb),
    }


if __name__ == "__main__":
    print("pixel_shaper_v6.py ready (Zero-AA / 0% Bayer / 4-tier Nordic Slate).")
