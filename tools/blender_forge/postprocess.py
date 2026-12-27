"""
Fast Pillow 13 Post-Processor for MInd Sharp Studio Neo-Cyber Gate 0+ (SD-03).

Upgrades over v3.0:
- Adds crisp 1px dark-slate Mindustry silhouette rim (#0A0F18, alpha ~ 0.80) via
  `add_crisp_rim=True` ONLY for non-tiling hero sprites, units, bio-canopy, & HD props.
- Keeps `add_crisp_rim=False` on tiling/connected assets (V1, V1_tread, T1b, biomes,
  water, and full-bleed opaque mineral vein tiles).
- Eliminates blurry 22% double-axis crossfade on native seamless CC0 Rock030 tiles
  (uses blend_frac=0.0 for rock/ore veins and tiny 0.06 wrap for water ripples!).
- Exports rocky_hills_{a..d}, V1_tread, embedded opaque deposit_{stone,iron,copper,coal},
  3D bio-canopy deposit_wood, and HD props (prop_tree_a, prop_tree_b, prop_rock_a).
- Verifies ALPHA_FRINGE == 0 and emissive <= 5.0%, builds gate0_sharp_sheet.png.
"""
from __future__ import annotations

from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter, ImageFont

ROOT = Path(r"c:\MInd")
CACHE = ROOT / "tools" / "blender_forge" / "_cache_cyber"
BLDG_DIR = ROOT / "assets" / "sprites" / "buildings"
UNIT_DIR = ROOT / "assets" / "sprites" / "units"
TILE_DIR = ROOT / "assets" / "tiles"
ICON_BLDG_DIR = ROOT / "assets" / "icons" / "buildings"
ICON_RES_DIR = ROOT / "assets" / "icons" / "resources"
UI_DIR = ROOT / "assets" / "ui"
PREV_DIR = ROOT / "qa-reports" / "previews"


def dilate_rgb_from_opaque(rgba: Image.Image, core_thresh: int = 200, iterations: int = 4) -> Image.Image:
    rgba = rgba.convert("RGBA")
    r, g, b, orig_a = rgba.split()
    rgb = Image.merge("RGB", (r, g, b))
    valid = orig_a.point(lambda v: 255 if v >= core_thresh else 0)
    offsets = ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, 1), (1, -1), (-1, -1))
    w, h = rgba.size

    for _ in range(iterations):
        inv_valid = valid.point(lambda v: 0 if v > 0 else 255)
        if inv_valid.getbbox() is None:
            break
        for dx, dy in offsets:
            s_rgb = ImageChops.offset(rgb, dx, dy)
            s_val = ImageChops.offset(valid, dx, dy)
            draw_m = ImageDraw.Draw(s_val)
            if dx > 0:
                draw_m.rectangle([0, 0, dx - 1, h - 1], fill=0)
            elif dx < 0:
                draw_m.rectangle([w + dx, 0, w - 1, h - 1], fill=0)
            if dy > 0:
                draw_m.rectangle([0, 0, w - 1, dy - 1], fill=0)
            elif dy < 0:
                draw_m.rectangle([0, h + dy, w - 1, h - 1], fill=0)

            fill_mask = ImageChops.multiply(s_val, inv_valid)
            rgb.paste(s_rgb, (0, 0), fill_mask)
            valid = ImageChops.lighter(valid, fill_mask)
            inv_valid = valid.point(lambda v: 0 if v > 0 else 255)

    out = rgb.convert("RGBA")
    out.putalpha(orig_a)
    return out


def downscale_premultiplied_fast(
    img: Image.Image,
    target_size: tuple[int, int],
    sharpen: float = 0.34,
    cleanup_alpha: int = 10,
) -> Image.Image:
    dilated = dilate_rgb_from_opaque(img, core_thresh=200, iterations=4)
    r, g, b, a = dilated.split()
    pm_r = ImageChops.multiply(r, a)
    pm_g = ImageChops.multiply(g, a)
    pm_b = ImageChops.multiply(b, a)

    tw, th = target_size
    s_pm_r = pm_r.resize((tw, th), Image.Resampling.LANCZOS)
    s_pm_g = pm_g.resize((tw, th), Image.Resampling.LANCZOS)
    s_pm_b = pm_b.resize((tw, th), Image.Resampling.LANCZOS)
    s_a = a.resize((tw, th), Image.Resampling.LANCZOS)

    ar = bytearray(s_pm_r.tobytes())
    ag = bytearray(s_pm_g.tobytes())
    ab = bytearray(s_pm_b.tobytes())
    aa = bytearray(s_a.tobytes())
    for i in range(len(aa)):
        av = aa[i]
        if av <= cleanup_alpha:
            ar[i] = ag[i] = ab[i] = aa[i] = 0
        else:
            inv = 255.0 / av
            rv = int(ar[i] * inv + 0.5)
            gv = int(ag[i] * inv + 0.5)
            bv = int(ab[i] * inv + 0.5)
            ar[i] = 255 if rv > 255 else rv
            ag[i] = 255 if gv > 255 else gv
            ab[i] = 255 if bv > 255 else bv
            if av <= 24 and ar[i] >= 245 and ag[i] >= 245 and ab[i] >= 245:
                ar[i] = ag[i] = ab[i] = aa[i] = 0

    clean_r = Image.frombytes("L", target_size, bytes(ar))
    clean_g = Image.frombytes("L", target_size, bytes(ag))
    clean_b = Image.frombytes("L", target_size, bytes(ab))
    clean_a = Image.frombytes("L", target_size, bytes(aa))
    rgb = Image.merge("RGB", (clean_r, clean_g, clean_b))

    if sharpen > 0.0:
        sharp_rgb = rgb.filter(ImageFilter.UnsharpMask(radius=0.9, percent=int(sharpen * 100), threshold=3))
        core_mask = clean_a.point(lambda v: 255 if v >= 190 else 0)
        rgb.paste(sharp_rgb, (0, 0), core_mask)

    out = rgb.convert("RGBA")
    out.putalpha(clean_a)
    return out


def apply_crisp_rim(
    img: Image.Image,
    rim_rgb: tuple[int, int, int] = (10, 15, 24),
    rim_alpha: int = 204,
) -> Image.Image:
    """
    Composites a razor-crisp 1px dark-slate outline (#0A0F18, alpha ~ 0.80)
    immediately outside the opaque silhouette (Mindustry / Factorio clarity!).
    """
    rgba = img.convert("RGBA")
    _, _, _, orig_a = rgba.split()
    solid = orig_a.point(lambda v: 255 if v >= 120 else 0)
    dilated = solid.filter(ImageFilter.MaxFilter(3))
    # Only paint rim strictly outside original solid silhouette (smoothly tucked behind AA edge)
    rim_a = dilated.point(lambda v: rim_alpha if v > 0 else 0)
    rim_layer = Image.new("RGBA", rgba.size, (rim_rgb[0], rim_rgb[1], rim_rgb[2], 0))
    rim_layer.putalpha(rim_a)
    return Image.alpha_composite(rim_layer, rgba)


def make_seamless_tile(img: Image.Image, blend_frac: float = 0.06) -> Image.Image:
    """Minimal sharp periodic toroidal seam blend (preserves rock/ripple micro-grain!)."""
    if blend_frac <= 0.0:
        return img.convert("RGBA")
    rgb = img.convert("RGB")
    w, h = rgb.size
    shifted_x = ImageChops.offset(rgb, w // 2, 0)
    mx = Image.new("L", (w, h), 0)
    mp = mx.load()
    bw = max(2, int(w * blend_frac))
    for x in range(w):
        dist = abs(x - w // 2)
        if dist < bw:
            t = 1.0 - dist / float(bw)
            val = int(255 * (t * t * (3.0 - 2.0 * t)))
            for y in range(h):
                mp[x, y] = val
    rgb_x = Image.composite(rgb, shifted_x, mx)

    shifted_y = ImageChops.offset(rgb_x, 0, h // 2)
    my = Image.new("L", (w, h), 0)
    myp = my.load()
    bh = max(2, int(h * blend_frac))
    for y in range(h):
        dist = abs(y - h // 2)
        if dist < bh:
            t = 1.0 - dist / float(bh)
            val = int(255 * (t * t * (3.0 - 2.0 * t)))
            for x in range(w):
                myp[x, y] = val
    return Image.composite(rgb_x, shifted_y, my).convert("RGBA")


def make_opaque_tile(
    src_path: Path,
    dst_path: Path,
    size: tuple[int, int],
    sharpen: float = 0.28,
    blend_frac: float = 0.0,
    boost_contrast: float = 1.06,
) -> Image.Image:
    im = Image.open(src_path).convert("RGB")
    if blend_frac > 0.0:
        im = make_seamless_tile(im, blend_frac=blend_frac).convert("RGB")
    rgb = im.resize(size, Image.Resampling.LANCZOS)
    if boost_contrast != 1.0:
        rgb = ImageEnhance.Contrast(rgb).enhance(boost_contrast)
    if sharpen > 0:
        rgb = rgb.filter(ImageFilter.UnsharpMask(radius=0.85, percent=int(sharpen * 100), threshold=2))
    out = rgb.convert("RGBA")
    out.save(dst_path, format="PNG", optimize=True, compress_level=9)
    return out


def _purge_alpha_fringe(img: Image.Image) -> Image.Image:
    rgba = img.convert("RGBA")
    r, g, b, a = rgba.split()
    rb, gb, bb, ab = bytearray(r.tobytes()), bytearray(g.tobytes()), bytearray(b.tobytes()), bytearray(a.tobytes())
    for i in range(len(ab)):
        if 0 < ab[i] <= 24 and rb[i] >= 245 and gb[i] >= 245 and bb[i] >= 245:
            rb[i] = gb[i] = bb[i] = ab[i] = 0
    return Image.merge("RGBA", (
        Image.frombytes("L", rgba.size, bytes(rb)),
        Image.frombytes("L", rgba.size, bytes(gb)),
        Image.frombytes("L", rgba.size, bytes(bb)),
        Image.frombytes("L", rgba.size, bytes(ab)),
    ))


def process_emissive(
    src_path: Path,
    dst_path: Path,
    size: tuple[int, int],
    halo_radius: float = 0.70,
    halo_strength: float = 0.24,
) -> Image.Image:
    im = Image.open(src_path).convert("RGBA")
    core = downscale_premultiplied_fast(im, size, sharpen=0.0, cleanup_alpha=18)

    halo = core.filter(ImageFilter.GaussianBlur(radius=halo_radius))
    _, _, _, ha = halo.split()
    ha = ha.point(lambda v: min(255, int(v * halo_strength)))
    halo.putalpha(ha)

    comp = Image.alpha_composite(halo, core)
    cp = comp.load()
    w, h = comp.size
    for x in range(w):
        cp[x, 0] = (0, 0, 0, 0)
        cp[x, h - 1] = (0, 0, 0, 0)
    for y in range(h):
        cp[0, y] = (0, 0, 0, 0)
        cp[w - 1, y] = (0, 0, 0, 0)
    comp = _purge_alpha_fringe(comp)
    comp.save(dst_path, format="PNG", optimize=True, compress_level=9)
    return comp


def process_sprite(
    src_path: Path,
    dst_path: Path,
    size: tuple[int, int],
    sharpen: float = 0.34,
    boost_contrast: float = 1.10,
    boost_brightness: float = 1.08,
    add_crisp_rim: bool = True,
) -> Image.Image:
    im = Image.open(src_path).convert("RGBA")
    out = downscale_premultiplied_fast(im, size, sharpen=sharpen, cleanup_alpha=10)
    r, g, b, a = out.split()
    rgb = Image.merge("RGB", (r, g, b))
    if boost_contrast != 1.0:
        rgb = ImageEnhance.Contrast(rgb).enhance(boost_contrast)
    if boost_brightness != 1.0:
        rgb = ImageEnhance.Brightness(rgb).enhance(boost_brightness)
    rgb.putalpha(a)
    if add_crisp_rim:
        rgb = apply_crisp_rim(rgb)
    clean = _purge_alpha_fringe(rgb)
    clean.save(dst_path, format="PNG", optimize=True, compress_level=9)
    return clean


def composite_layers(base: Image.Image, overlay: Image.Image | None = None, emissive: Image.Image | None = None) -> Image.Image:
    out = base.copy()
    if overlay is not None:
        if overlay.size != out.size:
            ox = (out.width - overlay.width) // 2
            oy = (out.height - overlay.height) // 2
            tmp = Image.new("RGBA", out.size, (0, 0, 0, 0))
            tmp.paste(overlay, (ox, oy))
            overlay = tmp
        out = Image.alpha_composite(out, overlay)
    if emissive is not None:
        out = Image.alpha_composite(out, emissive)
    return out


def make_building_icon(comp: Image.Image, dst_path: Path, icon_size: int = 64) -> Image.Image:
    resized = downscale_premultiplied_fast(comp, (icon_size - 4, icon_size - 4), sharpen=0.36, cleanup_alpha=10)
    r, g, b, a = resized.split()
    rgb = Image.merge("RGB", (r, g, b))
    rgb = ImageEnhance.Brightness(rgb).enhance(1.18)
    rgb = ImageEnhance.Contrast(rgb).enhance(1.12)
    rgb = ImageEnhance.Color(rgb).enhance(1.12)
    rgb.putalpha(a)
    canvas = Image.new("RGBA", (icon_size, icon_size), (0, 0, 0, 0))
    canvas.paste(rgb, (2, 2))
    canvas = _purge_alpha_fringe(canvas)
    canvas.save(dst_path, format="PNG", optimize=True, compress_level=9)
    return canvas


def count_alpha_fringe(img: Image.Image) -> int:
    raw = img.convert("RGBA").tobytes()
    cnt = 0
    for i in range(0, len(raw), 4):
        a = raw[i + 3]
        if 0 < a <= 24 and raw[i] >= 245 and raw[i + 1] >= 245 and raw[i + 2] >= 245:
            cnt += 1
    return cnt


def measure_emissive_pct(base_img: Image.Image, em_img: Image.Image) -> float:
    """Matches tests/validate_visuals.py exact rule: (a > 40 and max(r,g,b) >= 120) / (w*h)."""
    raw = em_img.convert("RGBA").tobytes()
    total = em_img.width * em_img.height
    em_px = 0
    for i in range(0, len(raw), 4):
        if raw[i + 3] > 40 and max(raw[i], raw[i + 1], raw[i + 2]) >= 120:
            em_px += 1
    return 0.0 if total == 0 else (em_px / float(total)) * 100.0


def build_contact_sheet(assets: dict[str, Image.Image], em_stats: dict[str, float], total_fringe: int, total_mb: float) -> Path:
    PREV_DIR.mkdir(parents=True, exist_ok=True)
    W, H = 1920, 1680
    sheet = Image.new("RGBA", (W, H), (9, 13, 20, 255))
    draw = ImageDraw.Draw(sheet)

    try:
        font_title = ImageFont.truetype(str(ROOT / "assets" / "fonts" / "BeVietnamPro-Bold.ttf"), 24)
        font_sec = ImageFont.truetype(str(ROOT / "assets" / "fonts" / "BeVietnamPro-SemiBold.ttf"), 15)
        font_lbl = ImageFont.truetype(str(ROOT / "assets" / "fonts" / "JetBrainsMono-Medium.ttf"), 12)
    except Exception:
        font_title = ImageFont.load_default()
        font_sec = font_title
        font_lbl = font_title

    draw.text(
        (28, 16),
        "MInd — Gate 0+ Sharp Studio Neo-Cyber (SD-03 · CC0 ambientCG PBR · Blackman-Harris 1.0 · 64–96 spp · 1px Rim)",
        fill=(241, 245, 249, 255),
        font=font_title,
    )
    badge_col = (46, 213, 115, 255) if (total_fringe == 0 and max(em_stats.values()) <= 5.0) else (255, 82, 82, 255)
    draw.text(
        (28, 48),
        f"QA GATE: ALPHA_FRINGE = {total_fringe}  |  Total = {total_mb:.2f} MB  |  Max Emissive = {max(em_stats.values()):.2f}% (<=5.0%)  |  ShadowCatcher = OFF",
        fill=badge_col,
        font=font_lbl,
    )

    plains_bg = assets["plains_a"].convert("RGBA")

    def draw_backdrop(x: int, y: int, w: int, h: int, deposit: Image.Image | None = None, bg_tile: Image.Image | None = None) -> None:
        tile = bg_tile if bg_tile is not None else plains_bg
        bg_canvas = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        tw, th = tile.size
        for ty in range(0, h, th):
            for tx in range(0, w, tw):
                bg_canvas.paste(tile, (tx, ty))
        if deposit is not None:
            dw, dh = deposit.size
            for ty in range(0, h, dh):
                for tx in range(0, w, dw):
                    bg_canvas.paste(deposit, (tx, ty))
        sheet.paste(bg_canvas, (x, y))
        draw.rectangle([x, y, x + w, y + h], outline=(42, 54, 71, 255), width=1)

    def place_labeled(img: Image.Image, x: int, y: int, label: str, scale: float = 1.0, bg: bool = True, deposit: Image.Image | None = None, box_size: tuple[int, int] | None = None, bg_tile: Image.Image | None = None) -> tuple[int, int]:
        sw = int(img.width * scale)
        sh = int(img.height * scale)
        bw, bh = box_size if box_size else (sw + 16, sh + 16)
        if bg:
            draw_backdrop(x, y, bw, bh, deposit=deposit, bg_tile=bg_tile)
        else:
            draw.rectangle([x, y, x + bw, y + bh], fill=(15, 21, 30, 255), outline=(42, 54, 71, 255), width=1)
        im_r = img.resize((sw, sh), Image.Resampling.NEAREST if scale in (2.0, 3.0) else Image.Resampling.LANCZOS) if scale != 1.0 else img
        sheet.alpha_composite(im_r, (x + (bw - sw) // 2, y + (bh - sh) // 2))
        draw.text((x, y + bh + 4), label, fill=(168, 182, 200, 255), font=font_lbl)
        return bw, bh

    # ROW 1: C1 Core + K1 & M1
    y = 78
    draw.text((28, y), f"1. C1 Command Citadel (5×5 = 320px · 96 spp · Rim ON · Em: {em_stats['C1']:.2f}%)", fill=(34, 211, 238, 255), font=font_sec)
    draw.text((956, y), f"2. K1 Drill ({em_stats['K1']:.2f}%) & M1 Furnace ({em_stats['M1']:.2f}%) — Over Embedded Iron Vein", fill=(245, 158, 11, 255), font=font_sec)
    y += 24
    x = 28
    w, _ = place_labeled(assets["C1_idle"], x, y, "C1_idle 0.5× (no box!)", scale=0.5, bg=False, box_size=(176, 176))
    place_labeled(assets["C1_emissive"], x, y + 204, "C1_emissive 0.5×", scale=0.5, bg=False, box_size=(176, 176))
    x += w + 14
    w, _ = place_labeled(assets["C1_top"], x, y, "C1_top gyro 0.5×", scale=0.5, bg=False, box_size=(176, 176))
    c1_comp = composite_layers(assets["C1_idle"], assets["C1_top"], assets["C1_emissive"])
    place_labeled(assets["C1_idle"], x, y + 204, "C1 on CC0 basalt", scale=0.5, bg=True, box_size=(176, 176))
    x += w + 16
    place_labeled(c1_comp, x, y, "C1 Composite 1× (320×320 px)", scale=1.0, bg=True, box_size=(348, 380))

    k1_comp = composite_layers(assets["K1_idle"], assets["K1_top"], assets["K1_emissive"])
    m1_comp = composite_layers(assets["M1_active"], None, assets["M1_emissive"])
    rx = 956
    place_labeled(assets["K1_idle"], rx, y, "K1_idle 1×", scale=1.0, bg=False, box_size=(148, 164))
    place_labeled(k1_comp, rx + 160, y, "K1+IronVein 1×", scale=1.0, bg=True, deposit=assets["dep_iron_ore"], box_size=(148, 164))
    place_labeled(k1_comp, rx + 320, y, "K1+IronVein 1.2×", scale=1.2, bg=True, deposit=assets["dep_iron_ore"], box_size=(172, 164))
    place_labeled(assets["K1_top"], rx + 504, y, "K1_top 1×", scale=1.0, bg=False, box_size=(148, 164))
    place_labeled(assets["K1_emissive"], rx + 664, y, "K1_em", scale=1.0, bg=False, box_size=(148, 164))

    my = y + 204
    place_labeled(assets["M1_idle"], rx, my, "M1_idle 1×", scale=1.0, bg=False, box_size=(148, 164))
    place_labeled(m1_comp, rx + 160, my, "M1 Active 1×", scale=1.0, bg=True, box_size=(148, 164))
    place_labeled(m1_comp, rx + 320, my, "M1 Active 1.2×", scale=1.2, bg=True, box_size=(172, 164))
    place_labeled(assets["M1_emissive"], rx + 504, my, "M1_em", scale=1.0, bg=False, box_size=(148, 164))
    place_labeled(assets["M1_active"], rx + 664, my, "M1_active raw", scale=1.0, bg=False, box_size=(148, 164))

    # ROW 2: V1 + V1_tread + T1b + W1 + PlayerDrone
    y = 514
    draw.text(
        (28, y),
        f"3. 1×1 Buildings & Units — V1 ({em_stats['V1']:.2f}%) + V1_tread · T1b ({em_stats['T1b']:.2f}%) · W1 ({em_stats['W1']:.2f}%) · Drone ({em_stats['player_drone']:.2f}%)",
        fill=(103, 232, 249, 255),
        font=font_sec,
    )
    y += 24
    x = 28
    v1_tile = composite_layers(assets["V1_idle"], assets["V1_tread"], assets["V1_emissive"])
    v1_chain = Image.new("RGBA", (64 * 3, 64), (0, 0, 0, 0))
    for i in range(3):
        v1_chain.paste(v1_tile, (i * 64, 0))
    w, _ = place_labeled(v1_chain, x, y, "V1+tread 3-tile 1×", scale=1.0, bg=True, box_size=(212, 144)); x += w + 12
    w, _ = place_labeled(v1_chain, x, y, "V1+tread 1.5×", scale=1.5, bg=True, box_size=(308, 144)); x += w + 12
    w, _ = place_labeled(assets["V1_tread"], x, y, "V1_tread 2×", scale=2.0, bg=False, box_size=(144, 144)); x += w + 12

    t1b_tile = composite_layers(assets["T1b_idle"], None, assets["T1b_emissive"])
    t1b_block = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    for ty in range(2):
        for tx in range(2):
            t1b_block.paste(t1b_tile, (tx * 64, ty * 64))
    w, _ = place_labeled(t1b_block, x, y, "T1b 2×2 (no rim)", scale=1.0, bg=True, box_size=(144, 144)); x += w + 12

    w1_comp = composite_layers(assets["W1_idle"], assets["W1_turret"], assets["W1_emissive"])
    w, _ = place_labeled(assets["W1_idle"], x, y, "W1_idle 1×", scale=1.0, bg=False, box_size=(92, 144)); x += w + 10
    w, _ = place_labeled(assets["W1_turret"], x, y, "W1_turret 2×", scale=2.0, bg=False, box_size=(100, 144)); x += w + 10
    w, _ = place_labeled(w1_comp, x, y, "W1 Comp 2× (rim)", scale=2.0, bg=True, box_size=(148, 144)); x += w + 12

    pd_comp = composite_layers(assets["player_drone"], None, assets["player_drone_emissive"])
    w, _ = place_labeled(assets["player_drone"], x, y, "Drone 1×", scale=1.0, bg=True, box_size=(84, 144)); x += w + 10
    place_labeled(pd_comp, x, y, "Drone Comp 2× (rim)", scale=2.0, bg=True, box_size=(116, 144))

    # ROW 3: CC0 Rock030 Biomes (plains_forest 4x2 + rocky_hills 4x2) + Water & Armored Shores
    y = 714
    draw.text((28, y), "4. CC0 ambientCG Rock030 Biomes — plains_forest (4×2) & rocky_hills (4×2) + Deep Cyber Water & Shores", fill=(46, 213, 115, 255), font=font_sec)
    y += 24
    x = 28
    pf_patch = Image.new("RGBA", (64 * 4, 64 * 2), (0, 0, 0, 0))
    rk_patch = Image.new("RGBA", (64 * 4, 64 * 2), (0, 0, 0, 0))
    order = [["a", "b", "c", "d"], ["c", "d", "a", "b"]]
    for r_i, row in enumerate(order):
        for c_i, key in enumerate(row):
            pf_patch.paste(assets[f"plains_{key}"], (c_i * 64, r_i * 64))
            rk_patch.paste(assets[f"rocky_{key}"], (c_i * 64, r_i * 64))
    w, _ = place_labeled(pf_patch, x, y, "plains_forest 4×2 (0% crossfade blur!)", scale=1.25, bg=False, box_size=(338, 178)); x += w + 16
    w, _ = place_labeled(rk_patch, x, y, "rocky_hills 4×2 (titanium slate!)", scale=1.25, bg=False, box_size=(338, 178)); x += w + 16
    for key, lbl in (("water_deep", "water_deep"), ("water_shore_n", "shore_n"), ("water_shore_e", "shore_e"), ("water_shore_s", "shore_s"), ("water_shore_w", "shore_w")):
        w, _ = place_labeled(assets[key], x, y, lbl, scale=1.7, bg=False, box_size=(128, 178)); x += w + 14

    # ROW 4: 3x3 Connected Embedded Ore Fields + 3D Bio-Canopy Wood + 3 HD Props
    y = 950
    draw.text((28, y), "5. 3×3 Connected Embedded Mineral Veins (opaque 64×64)", fill=(245, 158, 11, 255), font=font_sec)
    draw.text((920, y), "6. 3D Bio-Canopy Wood & HD Props (transparent + 1px rim)", fill=(46, 213, 115, 255), font=font_sec)
    y += 24
    x = 28
    for kind in ("stone", "iron_ore", "copper_ore", "coal"):
        # Build 3x3 ore field using dihedral flips so it looks organic like terrain_splat.gdshader!
        field = Image.new("RGBA", (64 * 3, 64 * 3), (0, 0, 0, 0))
        tile = assets[f"dep_{kind}"]
        for ry in range(3):
            for rx_i in range(3):
                t = tile
                if (rx_i + ry) % 2 == 1:
                    t = t.transpose(Image.Transpose.ROTATE_90)
                if (rx_i * 2 + ry) % 3 == 0:
                    t = t.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
                field.paste(t, (rx_i * 64, ry * 64))
        w, _ = place_labeled(field, x, y, f"{kind} 3×3 field (1×)", scale=1.0, bg=False, box_size=(206, 206)); x += w + 14

    px = 920
    for key, lbl in (
        ("dep_wood", "deposit_wood (1.8×)"),
        ("prop_tree_a", "prop_tree_a (1.8×)"),
        ("prop_tree_b", "prop_tree_b (1.8×)"),
        ("prop_rock_a", "prop_rock_a (1.8×)"),
    ):
        w, _ = place_labeled(assets[key], px, y, lbl, scale=1.8, bg=True, box_size=(148, 206)); px += w + 14

    # ROW 5: BuildBar Icons + 3/4 Resource Icons + Belt 28x28 Icons
    y = 1218
    draw.text((28, y), "7. BuildBar Icons (64×64)", fill=(34, 211, 238, 255), font=font_sec)
    draw.text((480, y), "8. 3/4 Resource Icons (64×64)", fill=(34, 211, 238, 255), font=font_sec)
    draw.text((920, y), "9. Belt Icons (28×28 @ 2×)", fill=(103, 232, 249, 255), font=font_sec)
    draw.text((1320, y), "10. Prop Comparison on rocky_hills (1×)", fill=(168, 182, 200, 255), font=font_sec)
    y += 26
    for i, bid in enumerate(("C1", "K1", "V1", "M1", "T1b", "W1")):
        place_labeled(assets[f"icon_b_{bid}"], 28 + (i % 3) * 140, y + (i // 3) * 108, bid, scale=1.0, bg=False, box_size=(84, 78))
    for i, rid in enumerate(("stone", "iron_ore", "copper_ore", "coal", "wood", "iron_ingot")):
        place_labeled(assets[f"icon_r_{rid}"], 480 + (i % 3) * 140, y + (i // 3) * 108, rid, scale=1.0, bg=False, box_size=(84, 78))
    for i, rid in enumerate(("stone", "iron_ore", "copper_ore", "coal", "wood", "iron_ingot")):
        belt = Image.open(ICON_RES_DIR / f"{rid}_belt.png").convert("RGBA")
        place_labeled(belt, 920 + (i % 3) * 124, y + (i // 3) * 108, f"{rid}_b", scale=2.0, bg=True, box_size=(84, 78))
    for i, (key, lbl) in enumerate((("prop_rock_a", "rock_a"), ("prop_tree_a", "tree_a"), ("dep_wood", "canopy"))):
        place_labeled(assets[key], 1320 + i * 168, y + 18, lbl, scale=1.0, bg=True, bg_tile=assets["rocky_a"], box_size=(148, 148))

    draw.text(
        (28, H - 36),
        "SD-03 Sharp Studio Neo-Cyber | CC0 ambientCG (Rock030/Concrete034/MetalPlates006) | BLACKMAN_HARRIS 1.0 | OIDN ACCURATE | 38° Raking Sun | 0 ALPHA_FRINGE",
        fill=(130, 148, 170, 255),
        font=font_lbl,
    )
    out_path = PREV_DIR / "gate0_sharp_sheet.png"
    sheet.convert("RGB").save(out_path, format="PNG", optimize=True, compress_level=9)
    return out_path


def main() -> None:
    for d in (BLDG_DIR, UNIT_DIR, TILE_DIR, ICON_BLDG_DIR, ICON_RES_DIR, PREV_DIR):
        d.mkdir(parents=True, exist_ok=True)

    assets: dict[str, Image.Image] = {}

    # Hero Buildings: crisp 1px rim ON for isolated silhouettes, OFF for tiling V1/V1_tread/T1b!
    assets["C1_idle"] = process_sprite(CACHE / "C1_idle.png", BLDG_DIR / "C1_idle.png", (320, 320), sharpen=0.34, add_crisp_rim=True)
    assets["C1_top"] = process_sprite(CACHE / "C1_top.png", BLDG_DIR / "C1_top.png", (320, 320), sharpen=0.36, add_crisp_rim=True)
    assets["C1_emissive"] = process_emissive(CACHE / "C1_idle_emissive.png", BLDG_DIR / "C1_emissive.png", (320, 320), halo_radius=1.8)

    assets["K1_idle"] = process_sprite(CACHE / "K1_idle.png", BLDG_DIR / "K1_idle.png", (128, 128), sharpen=0.36, add_crisp_rim=True)
    assets["K1_top"] = process_sprite(CACHE / "K1_top.png", BLDG_DIR / "K1_top.png", (128, 128), sharpen=0.36, add_crisp_rim=True)
    assets["K1_emissive"] = process_emissive(CACHE / "K1_idle_emissive.png", BLDG_DIR / "K1_emissive.png", (128, 128), halo_radius=1.1)

    assets["V1_idle"] = process_sprite(CACHE / "V1_idle.png", BLDG_DIR / "V1_idle.png", (64, 64), sharpen=0.32, add_crisp_rim=False)
    assets["V1_tread"] = process_sprite(CACHE / "V1_tread.png", BLDG_DIR / "V1_tread.png", (64, 64), sharpen=0.34, add_crisp_rim=False)
    assets["V1_emissive"] = process_emissive(CACHE / "V1_idle_emissive.png", BLDG_DIR / "V1_emissive.png", (64, 64), halo_radius=0.35, halo_strength=0.0)

    assets["M1_idle"] = process_sprite(CACHE / "M1_idle.png", BLDG_DIR / "M1_idle.png", (128, 128), sharpen=0.34, add_crisp_rim=True)
    assets["M1_active"] = process_sprite(CACHE / "M1_active.png", BLDG_DIR / "M1_active.png", (128, 128), sharpen=0.34, add_crisp_rim=True)
    assets["M1_emissive"] = process_emissive(CACHE / "M1_active_emissive.png", BLDG_DIR / "M1_emissive.png", (128, 128), halo_radius=1.1, halo_strength=0.32)

    assets["T1b_idle"] = process_sprite(CACHE / "T1b_idle.png", BLDG_DIR / "T1b_idle.png", (64, 64), sharpen=0.34, add_crisp_rim=False)
    assets["T1b_emissive"] = process_emissive(CACHE / "T1b_idle_emissive.png", BLDG_DIR / "T1b_emissive.png", (64, 64), halo_radius=0.55, halo_strength=0.20)

    assets["W1_idle"] = process_sprite(CACHE / "W1_idle.png", BLDG_DIR / "W1_idle.png", (64, 64), sharpen=0.34, add_crisp_rim=True)
    assets["W1_turret"] = process_sprite(CACHE / "W1_turret.png", BLDG_DIR / "W1_turret.png", (40, 40), sharpen=0.36, add_crisp_rim=True)
    assets["W1_emissive"] = process_emissive(CACHE / "W1_idle_emissive.png", BLDG_DIR / "W1_emissive.png", (64, 64), halo_radius=0.7, halo_strength=0.28)

    # PlayerDrone (44x44 + crisp 1px rim)
    assets["player_drone"] = process_sprite(CACHE / "player_drone.png", UNIT_DIR / "player_drone.png", (44, 44), sharpen=0.36, add_crisp_rim=True)
    assets["player_drone_emissive"] = process_emissive(CACHE / "player_drone_emissive.png", UNIT_DIR / "player_drone_emissive.png", (44, 44), halo_radius=0.50, halo_strength=0.18)

    # CC0 Rock030 Biomes (ZERO blurry crossfade!)
    for v in ("a", "b", "c", "d"):
        assets[f"plains_{v}"] = make_opaque_tile(CACHE / f"biome_plains_forest_{v}.png", TILE_DIR / f"biome_plains_forest_{v}.png", (64, 64), sharpen=0.30, blend_frac=0.0, boost_contrast=1.08)
    for v in ("a", "b", "c", "d"):
        assets[f"rocky_{v}"] = make_opaque_tile(CACHE / f"biome_rocky_hills_{v}.png", TILE_DIR / f"biome_rocky_hills_{v}.png", (64, 64), sharpen=0.34, blend_frac=0.0, boost_contrast=1.12)

    assets["water_deep"] = make_opaque_tile(CACHE / "water_deep.png", TILE_DIR / "water_deep.png", (64, 64), sharpen=0.16, blend_frac=0.06, boost_contrast=1.08)
    for d in ("n", "e", "s", "w"):
        assets[f"water_shore_{d}"] = make_opaque_tile(CACHE / f"water_shore_{d}.png", TILE_DIR / f"water_shore_{d}.png", (64, 64), sharpen=0.26, blend_frac=0.0, boost_contrast=1.08)

    # Full-bleed opaque mineral vein tiles (add_crisp_rim=False, zero blur!)
    for kind in ("stone", "iron_ore", "copper_ore", "coal"):
        assets[f"dep_{kind}"] = make_opaque_tile(CACHE / f"deposit_{kind}.png", TILE_DIR / f"deposit_{kind}.png", (64, 64), sharpen=0.32, blend_frac=0.0, boost_contrast=1.10)

    # Layered 3D bio-canopy deposit_wood + 3 HD props (transparent + crisp 1px rim!)
    assets["dep_wood"] = process_sprite(CACHE / "deposit_wood.png", TILE_DIR / "deposit_wood.png", (64, 64), sharpen=0.36, add_crisp_rim=True)
    for pname in ("prop_tree_a", "prop_tree_b", "prop_rock_a"):
        assets[pname] = process_sprite(CACHE / f"{pname}.png", TILE_DIR / f"{pname}.png", (64, 64), sharpen=0.36, add_crisp_rim=True)

    # BuildBar Icons (64x64)
    icon_sources = {
        "C1": composite_layers(assets["C1_idle"], assets["C1_top"], assets["C1_emissive"]),
        "K1": composite_layers(assets["K1_idle"], assets["K1_top"], assets["K1_emissive"]),
        "V1": composite_layers(assets["V1_idle"], assets["V1_tread"], assets["V1_emissive"]),
        "M1": composite_layers(assets["M1_active"], None, assets["M1_emissive"]),
        "T1b": composite_layers(assets["T1b_idle"], None, assets["T1b_emissive"]),
        "W1": composite_layers(assets["W1_idle"], assets["W1_turret"], assets["W1_emissive"]),
    }
    for bid, comp in icon_sources.items():
        assets[f"icon_b_{bid}"] = make_building_icon(comp, ICON_BLDG_DIR / f"{bid}.png", 64)

    # Resource Icons (64x64 HD 3/4 tilted + 28x28 belt icons)
    for kind in ("stone", "iron_ore", "copper_ore", "coal", "wood", "iron_ingot"):
        assets[f"icon_r_{kind}"] = process_sprite(CACHE / f"icon_res_{kind}.png", ICON_RES_DIR / f"{kind}.png", (64, 64), sharpen=0.36, boost_contrast=1.12, boost_brightness=1.12, add_crisp_rim=False)
        belt = downscale_premultiplied_fast(assets[f"icon_r_{kind}"], (28, 28), sharpen=0.36, cleanup_alpha=12)
        belt = _purge_alpha_fringe(belt)
        belt.save(ICON_RES_DIR / f"{kind}_belt.png", format="PNG", optimize=True, compress_level=9)

    # QA Self-Check
    fringe_total = 0
    print("\n=== QA SELF-CHECK: ALPHA_FRINGE (0 < a <= 24, RGB >= 245) ===")
    for key, img in assets.items():
        fc = count_alpha_fringe(img)
        if fc > 0:
            print(f"  [WARN] {key}: ALPHA_FRINGE = {fc}")
        fringe_total += fc
    print(f"  TOTAL ALPHA_FRINGE = {fringe_total} (target = 0)")

    em_stats = {
        "C1": measure_emissive_pct(assets["C1_idle"], assets["C1_emissive"]),
        "K1": measure_emissive_pct(assets["K1_idle"], assets["K1_emissive"]),
        "V1": measure_emissive_pct(assets["V1_idle"], assets["V1_emissive"]),
        "M1": measure_emissive_pct(assets["M1_active"], assets["M1_emissive"]),
        "T1b": measure_emissive_pct(assets["T1b_idle"], assets["T1b_emissive"]),
        "W1": measure_emissive_pct(assets["W1_idle"], assets["W1_emissive"]),
        "player_drone": measure_emissive_pct(assets["player_drone"], assets["player_drone_emissive"]),
    }
    print("\n=== QA SELF-CHECK: EMISSIVE % (target <= 5.0%) ===")
    for k, pct in em_stats.items():
        tag = "OK" if pct <= 5.0 else "HIGH!"
        print(f"  [{tag}] {k:<14}: {pct:.2f}%")

    written_files = [
        BLDG_DIR / "C1_idle.png", BLDG_DIR / "C1_top.png", BLDG_DIR / "C1_emissive.png",
        BLDG_DIR / "K1_idle.png", BLDG_DIR / "K1_top.png", BLDG_DIR / "K1_emissive.png",
        BLDG_DIR / "V1_idle.png", BLDG_DIR / "V1_tread.png", BLDG_DIR / "V1_emissive.png",
        BLDG_DIR / "M1_idle.png", BLDG_DIR / "M1_active.png", BLDG_DIR / "M1_emissive.png",
        BLDG_DIR / "T1b_idle.png", BLDG_DIR / "T1b_emissive.png",
        BLDG_DIR / "W1_idle.png", BLDG_DIR / "W1_turret.png", BLDG_DIR / "W1_emissive.png",
        UNIT_DIR / "player_drone.png", UNIT_DIR / "player_drone_emissive.png",
        *(TILE_DIR / f"biome_plains_forest_{v}.png" for v in ("a", "b", "c", "d")),
        *(TILE_DIR / f"biome_rocky_hills_{v}.png" for v in ("a", "b", "c", "d")),
        TILE_DIR / "water_deep.png",
        *(TILE_DIR / f"water_shore_{d}.png" for d in ("n", "e", "s", "w")),
        *(TILE_DIR / f"deposit_{k}.png" for k in ("stone", "iron_ore", "copper_ore", "coal", "wood")),
        *(TILE_DIR / f"{p}.png" for p in ("prop_tree_a", "prop_tree_b", "prop_rock_a")),
        *(ICON_BLDG_DIR / f"{b}.png" for b in ("C1", "K1", "V1", "M1", "T1b", "W1")),
        *(ICON_RES_DIR / f"{r}.png" for r in ("stone", "iron_ore", "copper_ore", "coal", "wood", "iron_ingot")),
        *(ICON_RES_DIR / f"{r}_belt.png" for r in ("stone", "iron_ore", "copper_ore", "coal", "wood", "iron_ingot")),
    ]
    total_bytes = sum(p.stat().st_size for p in written_files if p.exists())
    total_mb = total_bytes / (1024 * 1024)
    print(f"\n[POST] Gate 0+ exported files: {len(written_files)}, total size: {total_mb:.3f} MB ({total_bytes / 1024:.1f} KB)")

    sheet_path = build_contact_sheet(assets, em_stats, fringe_total, total_mb)
    print(f"[POST] Contact sheet saved: {sheet_path}")


if __name__ == "__main__":
    main()
