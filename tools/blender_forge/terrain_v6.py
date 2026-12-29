"""
Nordic Slate & Copper Terrain, Looping Water/Lava, Gravel Road & Core Ore Generator (v6.0).

Generates (all 64x64 / 256x256 RGBA8, 0% Bayer, 0% tile seams, GroundEdge <= 18, 0 ALPHA_FRINGE):
  - 6 Nordic Biomes x 4 variants (a..d) = 24 tiles
  - Looping Water (water_deep + water_shore_{n,e,s,w}) with periodic 2*pi*k/64 waves
  - Looping Lava (lava_deep + lava_shore_{n,e,s,w}) with periodic 2*pi*k/64 magma veins
  - Gravel Road (gravel_road.png 64x64 + gravel_road_atlas.png 256x256 4x4 bitmask)
  - 4 Gate B Core Ores (stone, iron_ore, copper_ore, coal) in assets/tiles/deposit_<id>.png
  - 3 Gate B Biome Props (prop_tree_a, prop_tree_b, prop_rock_a) in assets/tiles/
"""
from __future__ import annotations

import math
from pathlib import Path
import random
import sys
from PIL import Image

SCRIPT_DIR = str(Path(__file__).resolve().parent)
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

import nordic_palette as npal
import pixel_shaper_v6 as ps6

TILES_DIR = Path(r"c:/MInd/assets/tiles")


def _rgba(hx: str) -> tuple[int, int, int, int]:
    return npal.hex_to_rgba(hx, 255)


def _hash2(ix: int, iy: int, seed: int) -> float:
    """Deterministic integer lattice hash in [0.0, 1.0]."""
    h = (ix * 374761393 + iy * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    h ^= (h >> 16)
    return (h & 0xFFFFFF) / float(0xFFFFFF)


def _toroidal_vnoise(x: float, y: float, period: int, seed: int) -> float:
    """2D periodic value noise wrapping cleanly on [0, period)."""
    fx = (x % period)
    fy = (y % period)
    ix = int(math.floor(fx))
    iy = int(math.floor(fy))
    tx = fx - ix
    ty = fy - iy
    ux = tx * tx * (3.0 - 2.0 * tx)
    uy = ty * ty * (3.0 - 2.0 * ty)
    ix0 = ix % period
    iy0 = iy % period
    ix1 = (ix + 1) % period
    iy1 = (iy + 1) % period
    v00 = _hash2(ix0, iy0, seed)
    v10 = _hash2(ix1, iy0, seed)
    v01 = _hash2(ix0, iy1, seed)
    v11 = _hash2(ix1, iy1, seed)
    a = v00 + (v10 - v00) * ux
    b = v01 + (v11 - v01) * ux
    return a + (b - a) * uy


def _periodic_field(x: int, y: int, size: int, seed: int) -> float:
    """Multi-octave toroidal fBm value noise in [0, 1] with zero sine-grid repetition."""
    n1 = _toroidal_vnoise(x / 16.0, y / 16.0, max(1, size // 16), seed + 11)
    n2 = _toroidal_vnoise(x / 8.0, y / 8.0, max(1, size // 8), seed + 37)
    n3 = _toroidal_vnoise(x / 4.0, y / 4.0, max(1, size // 4), seed + 73)
    return max(0.0, min(1.0, 0.54 * n1 + 0.30 * n2 + 0.16 * n3))


def _toroidal_worley_f2_f1(x: int, y: int, size: int, cells: int, seed: int) -> float:
    """Periodic cellular Worley ridge distance (F2 - F1) in [0, ~1] for organic water caustics."""
    fx = (x / float(size)) * cells
    fy = (y / float(size)) * cells
    cx = int(math.floor(fx))
    cy = int(math.floor(fy))
    d1 = 1e9
    d2 = 1e9
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            nx = (cx + dx) % cells
            ny = (cy + dy) % cells
            px = (cx + dx) + 0.18 + 0.64 * _hash2(nx, ny, seed + 5)
            py = (cy + dy) + 0.18 + 0.64 * _hash2(nx, ny, seed + 91)
            dist = math.hypot(fx - px, fy - py)
            if dist < d1:
                d2 = d1
                d1 = dist
            elif dist < d2:
                d2 = dist
    return max(0.0, min(1.0, d2 - d1))


def _sobel_mean_edge(img: Image.Image) -> float:
    """Computes mean Sobel gradient magnitude on a 2x2 tiled copy (exact seamless check)."""
    tiled = Image.new("RGBA", (img.width * 2, img.height * 2))
    for ty in range(2):
        for tx in range(2):
            tiled.paste(img, (tx * img.width, ty * img.height))
    w, h = tiled.size
    px = tiled.load()
    luma = [[0.0] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            r, g, b, _ = px[x, y]
            luma[y][x] = 0.2126 * r + 0.7152 * g + 0.0722 * b
    tot = 0.0
    cnt = 0
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            gx = (
                -luma[y - 1][x - 1] + luma[y - 1][x + 1]
                - 2.0 * luma[y][x - 1] + 2.0 * luma[y][x + 1]
                - luma[y + 1][x - 1] + luma[y + 1][x + 1]
            )
            gy = (
                -luma[y - 1][x - 1] - 2.0 * luma[y - 1][x] - luma[y - 1][x + 1]
                + luma[y + 1][x - 1] + 2.0 * luma[y + 1][x] + luma[y + 1][x + 1]
            )
            tot += math.sqrt(gx * gx + gy * gy)
            cnt += 1
    return tot / float(max(1, cnt))


def generate_biome_variants(biome_id: str, size: int = 64) -> list[tuple[str, Image.Image]]:
    """Generates 4 calm, flat, 0%-Bayer, toroidally seamless variants (a..d) for one biome."""
    spec = npal.BIOME_SPEC[biome_id]
    c_dark = _rgba(str(spec["dark"]))
    c_a = _rgba(str(spec["a"]))
    c_mid = _rgba(str(spec["mid"]))
    c_b = _rgba(str(spec["b"]))
    c_hi = _rgba(str(spec["hi"]))

    # 6th subtle harmonic detail tone from Nordic palette (keeps >= 6 colors while GroundEdge <= 12)
    extra_hex = {
        "plains_forest": "#899F96",
        "rocky_hills": "#4E5B69",
        "desert_salt_flats": "#D8D6CC",
        "swamp_wetlands": "#4E8E87",
        "volcanic_belt": "#4E5B69",
        "polar_tundra": "#C8D4DC",
    }[biome_id]
    c_extra = _rgba(extra_hex)

    base_seed = sum(ord(ch) * (i + 1) for i, ch in enumerate(biome_id))
    results: list[tuple[str, Image.Image]] = []

    for v_idx, sfx in enumerate(("a", "b", "c", "d")):
        img = Image.new("RGBA", (size, size), c_a)
        px = img.load()
        seed = base_seed + v_idx * 97

        # Broad calm stepped organic turf (75% mid-tone, 0% Bayer, 0% polka-dot blobs!)
        for y in range(size):
            for x in range(size):
                val = _periodic_field(x, y, size, seed)
                if val < 0.24:
                    px[x, y] = c_a
                elif val < 0.78:
                    px[x, y] = c_mid
                elif val < 0.94:
                    px[x, y] = c_b
                else:
                    px[x, y] = c_hi

        # Ultra-subtle 1px toroidal micro-flecks (low contrast, keeps GroundEdge < 8)
        rng = random.Random(seed * 13 + 7)
        def pset(xx: int, yy: int, col: tuple[int, int, int, int]) -> None:
            px[xx % size, yy % size] = col

        for _ in range(4):
            mx, my = rng.randrange(size), rng.randrange(size)
            pset(mx, my, c_dark)
        for _ in range(4):
            hx, hy = rng.randrange(size), rng.randrange(size)
            pset(hx, hy, c_extra)

        results.append((f"biome_{biome_id}_{sfx}.png", img))
    return results


def generate_water_tiles(size: int = 64) -> list[tuple[str, Image.Image]]:
    """Organic toroidal fBm + Worley cellular Nordic water caustics (#2C5166 / #3A6982 / #4A8CAD / #86C3DE, 0% Bayer)."""
    c_deep = _rgba("#2C5166")
    c_mid = _rgba("#3A6982")
    c_hi = _rgba("#4A8CAD")
    c_foam = _rgba("#86C3DE")
    c_bank = _rgba("#5D6E7C")
    c_pebble = _rgba("#99A9B5")

    deep = Image.new("RGBA", (size, size), c_mid)
    dp = deep.load()
    for y in range(size):
        for x in range(size):
            fbm = _periodic_field(x, y, size, 409)
            ridge = _toroidal_worley_f2_f1(x, y, size, 4, 701)
            caustic = _toroidal_worley_f2_f1(x + 6, y - 4, size, 5, 919)
            if fbm < 0.36 and ridge > 0.14:
                dp[x, y] = c_deep
            elif ridge < 0.055 and caustic < 0.18 and fbm > 0.42:
                dp[x, y] = c_foam
            elif ridge < 0.14 or fbm > 0.66:
                dp[x, y] = c_hi
            else:
                dp[x, y] = c_mid

    out: list[tuple[str, Image.Image]] = [("water_deep.png", deep)]

    for d in ("n", "e", "s", "w"):
        sh = deep.copy()
        sp = sh.load()
        for y in range(size):
            for x in range(size):
                if d == "n":
                    dist, par = y, x
                elif d == "s":
                    dist, par = size - 1 - y, x
                elif d == "w":
                    dist, par = x, y
                else:
                    dist, par = size - 1 - x, y
                wobble = (_periodic_field(par, dist, size, 517) - 0.5) * 4.5
                eff = dist + wobble
                if eff < 5.0:
                    sp[x, y] = c_pebble if (_hash2(x, y, 31) > 0.62 and eff < 3.5) else c_bank
                elif eff < 7.8:
                    sp[x, y] = c_foam
                elif eff < 13.5:
                    sp[x, y] = c_hi
        out.append((f"water_shore_{d}.png", sh))
    return out


def generate_lava_tiles(size: int = 64) -> list[tuple[str, Image.Image]]:
    c_crust = _rgba("#3C3638")
    c_basalt = _rgba("#524B4D")
    c_dark_red = _rgba("#6E2B25")
    c_lava = _rgba("#C85E54")
    c_ember = _rgba("#EB9C49")
    c_hot = _rgba("#F5C270")

    deep = Image.new("RGBA", (size, size), c_lava)
    dp = deep.load()
    for y in range(size):
        for x in range(size):
            u = (2.0 * math.pi * x) / size
            v = (2.0 * math.pi * y) / size
            w = 0.5 + 0.30 * math.sin(u + 0.8 * math.cos(v)) + 0.20 * math.cos(2.0 * v - u)
            if w < 0.24:
                dp[x, y] = c_dark_red
            elif w < 0.66:
                dp[x, y] = c_lava
            elif w < 0.90:
                dp[x, y] = c_ember
            else:
                dp[x, y] = c_hot

    out: list[tuple[str, Image.Image]] = [("lava_deep.png", deep)]
    for d in ("n", "e", "s", "w"):
        sh = deep.copy()
        sp = sh.load()
        for y in range(size):
            for x in range(size):
                if d == "n":
                    dist, par = y, x
                elif d == "s":
                    dist, par = size - 1 - y, x
                elif d == "w":
                    dist, par = x, y
                else:
                    dist, par = size - 1 - x, y
                ripple = int(round(2.0 * math.sin(2.0 * math.pi * 2.0 * par / size)))
                eff = dist + ripple
                if eff < 5:
                    sp[x, y] = c_basalt if (par % 5 < 2 and eff < 3) else c_crust
                elif eff < 8:
                    sp[x, y] = c_dark_red
                elif eff < 12:
                    sp[x, y] = c_lava
        out.append((f"lava_shore_{d}.png", sh))
    return out


def generate_gravel_road(size: int = 64) -> tuple[Image.Image, Image.Image]:
    """
    Generates gravel_road.png (64x64) and gravel_road_atlas.png (256x256, 4x4 bitmask).
    Narrowed to x=12..52 worn Nordic gravel footpath with organic soft edges (0 checkerboard).
    """
    c_seam = _rgba("#27303A")
    c_base = _rgba("#4E5B69")
    c_slab = _rgba("#5D6E7C")
    c_hi = _rgba("#82919E")
    c_curb = _rgba("#99A9B5")
    c_copper = _rgba("#8A4C34")

    def make_tile(mask: int) -> Image.Image:
        has_n = bool(mask & 1)
        has_e = bool(mask & 2)
        has_s = bool(mask & 4)
        has_w = bool(mask & 8)

        im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        px = im.load()

        for y in range(size):
            for x in range(size):
                # Distance to footpath centerline cross (width x=12..52, half-width=20 around center 32)
                wobble = (_periodic_field(x, y, size, 881) - 0.5) * 3.4
                in_c = max(abs(x - 31.5), abs(y - 31.5)) <= (20.0 + wobble)
                in_n = has_n and (y < 32) and (abs(x - 31.5) <= 20.0 + wobble)
                in_s = has_s and (y >= 32) and (abs(x - 31.5) <= 20.0 + wobble)
                in_w = has_w and (x < 32) and (abs(y - 31.5) <= 20.0 + wobble)
                in_e = has_e and (x >= 32) and (abs(y - 31.5) <= 20.0 + wobble)
                if not (in_c or in_n or in_s or in_w or in_e):
                    continue

                # Compute distance inside footpath edge for soft worn gravel border
                dists = [20.0 + wobble - max(abs(x - 31.5), abs(y - 31.5))]
                if in_n:
                    dists.append(20.0 + wobble - abs(x - 31.5))
                if in_s:
                    dists.append(20.0 + wobble - abs(x - 31.5))
                if in_w:
                    dists.append(20.0 + wobble - abs(y - 31.5))
                if in_e:
                    dists.append(20.0 + wobble - abs(y - 31.5))
                edge_d = max(dists)

                pebble = _toroidal_worley_f2_f1(x, y, size, 8, 613)
                grain = _periodic_field(x * 2, y * 2, size, 643)

                if edge_d < 1.3:
                    # Soft irregular worn gravel fringe (leave tiny gaps on outermost pixels)
                    if _hash2(x, y, 77) < 0.30:
                        continue
                    px[x, y] = c_seam if pebble < 0.16 else c_base
                elif edge_d < 3.0:
                    px[x, y] = c_curb if (x + y < 63 and grain > 0.55) else c_base
                else:
                    if pebble < 0.11:
                        px[x, y] = c_base
                    elif pebble > 0.36 and grain > 0.54:
                        px[x, y] = c_hi
                    elif grain > 0.72:
                        px[x, y] = c_curb
                    else:
                        px[x, y] = c_slab

        # Subtle copper trail marker pins near inner corners
        for rx, ry in ((17, 17), (46, 17), (17, 46), (46, 46)):
            if px[rx, ry][3] > 0 and px[rx + 1, ry][3] > 0:
                px[rx, ry] = c_copper
                px[rx + 1, ry] = c_copper
        return im

    tiles = [make_tile(m) for m in range(16)]
    atlas = ps6.build_atlas_4x4(tiles, size)
    single = make_tile(10)  # E-W footpath tile preview at x=0..63, y=12..52
    return single, atlas


def generate_core_ores(size: int = 64) -> list[tuple[str, Image.Image]]:
    """Generates crisp 64x64 full-bleed Nordic ore deposits for stone, iron_ore, copper_ore, coal."""
    specs = {
        "stone": {
            "bg": ("#4E5B69", "#5D6E7C"),
            "clumps": ("#82919E", "#99A9B5", "#C8D4DC", "#27303A"),
            "seed": 101,
        },
        "iron_ore": {
            "bg": ("#4E5B69", "#5D6E7C"),
            "clumps": ("#8A4C34", "#C87654", "#82919E", "#27303A"),
            "seed": 202,
        },
        "copper_ore": {
            "bg": ("#4E5B69", "#5D6E7C"),
            "clumps": ("#C87654", "#E8A080", "#8A4C34", "#5E3323"),
            "seed": 303,
        },
        "coal": {
            "bg": ("#3A4B5C", "#4E5B69"),
            "clumps": ("#27303A", "#1A2129", "#5D6E7C", "#82919E"),
            "seed": 404,
        },
    }

    out: list[tuple[str, Image.Image]] = []
    for ore_id, cfg in specs.items():
        c_bg0 = _rgba(cfg["bg"][0])
        c_bg1 = _rgba(cfg["bg"][1])
        c_mid, c_hi, c_spec, c_sh = [_rgba(h) for h in cfg["clumps"]]
        seed = int(cfg["seed"])

        im = Image.new("RGBA", (size, size), c_bg0)
        px = im.load()

        # Soft mineral bed variation
        for y in range(size):
            for x in range(size):
                if _periodic_field(x, y, size, seed) > 0.52:
                    px[x, y] = c_bg1

        # Crisp faceted ore nuggets wrapped toroidally
        rng = random.Random(seed * 31)
        def pset(xx: int, yy: int, col: tuple[int, int, int, int]) -> None:
            px[xx % size, yy % size] = col

        for _ in range(14):
            cx = rng.randrange(size)
            cy = rng.randrange(size)
            rx = rng.randint(3, 6)
            ry = rng.randint(3, 5)
            for dy in range(-ry, ry + 2):
                for dx in range(-rx, rx + 2):
                    d = (dx / float(rx)) ** 2 + (dy / float(ry)) ** 2
                    if d <= 1.0:
                        if dx <= -rx // 2 or dy <= -ry // 2:
                            pset(cx + dx, cy + dy, c_hi)
                        elif dx == 0 and dy == 0:
                            pset(cx + dx, cy + dy, c_spec)
                        else:
                            pset(cx + dx, cy + dy, c_mid)
                    elif d <= 1.38 and (dx > 0 or dy > 0):
                        pset(cx + dx, cy + dy, c_sh)

        out.append((f"deposit_{ore_id}.png", im))
    return out


def _draw_layered_spruce(
    size: int,
    tiers: list[tuple[int, int, int]],
    c_dark: tuple[int, int, int, int],
    c_mid: tuple[int, int, int, int],
    c_hi: tuple[int, int, int, int],
    c_trunk: tuple[int, int, int, int],
    *,
    cx: int = 32,
    trunk_top: int = 38,
    trunk_bot: int = 53,
    seed: int = 17,
) -> Image.Image:
    """Layered Nordic spruce/pine conical silhouette with jagged boughs (zero lollipop ellipses)."""
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = im.load()
    for y in range(trunk_top, trunk_bot):
        for x in range(cx - 2, cx + 3):
            px[x, y] = c_trunk
    # Draw bottom-to-top jagged bough cones: (tip_y, base_y, half_w)
    for idx, (tip_y, base_y, half_w) in enumerate(tiers):
        h = max(1, base_y - tip_y)
        for y in range(tip_y, base_y + 1):
            t = (y - tip_y) / float(h)
            span = half_w * t
            for x in range(cx - half_w - 2, cx + half_w + 3):
                if not (0 <= x < size and 0 <= y < size):
                    continue
                dx = x - cx
                bough_wave = 1.6 * math.sin(dx * 0.75 + idx * 1.3)
                eff_span = span + bough_wave * t
                if abs(dx) <= eff_span:
                    # Drop shadow near bottom edge of upper tier, NW highlight on upper-left boughs
                    if y >= base_y - 1 or dx > eff_span * 0.45:
                        px[x, y] = c_dark
                    elif dx < -eff_span * 0.18 or t < 0.35:
                        px[x, y] = c_hi
                    else:
                        px[x, y] = c_mid
    return ps6.apply_nordic_outline(im)


def _draw_faceted_rock(
    size: int,
    facets: list[tuple[int, int, int, int, str, str, str, str]],
) -> Image.Image:
    """Multi-faceted angular Nordic rock cluster (chamfered octagonal stones, zero round ovals)."""
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = im.load()
    for cx, cy, rx, ry, h_d, h_m, h_h, h_top in facets:
        c_d, c_m, c_h, c_t = _rgba(h_d), _rgba(h_m), _rgba(h_h), _rgba(h_top)
        for y in range(size):
            for x in range(size):
                dx = (x - cx) / float(rx)
                dy = (y - cy) / float(ry)
                # Octagonal bevel metric (sharp faceted edges instead of smooth oval)
                d_oct = max(abs(dx), abs(dy), (abs(dx) + abs(dy)) * 0.72)
                if d_oct <= 1.0:
                    if dx < -0.22 and dy < -0.18 and d_oct < 0.72:
                        px[x, y] = c_t
                    elif dx + dy < 0.05:
                        px[x, y] = c_h
                    elif dx + dy > 0.48 or dy > 0.55:
                        px[x, y] = c_d
                    else:
                        px[x, y] = c_m
    im = ps6.apply_nw_bevel(im)
    return ps6.apply_nordic_outline(im)


def generate_biome_props_gate_b(size: int = 64) -> list[tuple[str, Image.Image]]:
    """Generates 3 crisp Nordic biome props (layered spruce a/b + multi-faceted rock_a)."""
    spruce_a = _draw_layered_spruce(
        size,
        [(24, 44, 18), (16, 34, 14), (8, 23, 9)],
        _rgba("#3C5456"), _rgba("#4B6359"), _rgba("#7A9188"), _rgba("#563F30"),
        cx=32, trunk_top=43, trunk_bot=54, seed=11,
    )
    spruce_b = _draw_layered_spruce(
        size,
        [(26, 45, 16), (17, 35, 12), (9, 24, 8)],
        _rgba("#2D5954"), _rgba("#4E8E87"), _rgba("#83C2BA"), _rgba("#755742"),
        cx=32, trunk_top=44, trunk_bot=54, seed=29,
    )
    rock_a = _draw_faceted_rock(
        size,
        [
            (29, 34, 14, 11, "#27303A", "#4E5B69", "#82919E", "#C8D4DC"),
            (42, 38, 9, 8, "#27303A", "#4E5B69", "#5D6E7C", "#99A9B5"),
            (20, 42, 7, 6, "#1E2A34", "#27303A", "#4E5B69", "#82919E"),
        ],
    )
    return [
        ("prop_tree_a.png", spruce_a),
        ("prop_tree_b.png", spruce_b),
        ("prop_rock_a.png", rock_a),
    ]


def generate_remaining_mineral_beds_v6(size: int = 64) -> list[tuple[str, Image.Image]]:
    """Generates crisp 64x64 full-bleed seamless Nordic mineral beds for the 8 remaining bed ores."""
    specs = {
        "clay": {
            "bg": ("#4E5B69", "#5D6E7C"),
            "clumps": ("#8A4C34", "#C87654", "#96745A", "#5E3323"),
            "seed": 509,
            "mode": "mound",
        },
        "sand": {
            "bg": ("#A3A296", "#B9B8AC"),
            "clumps": ("#CDCBC0", "#D8D6CC", "#B9B8AC", "#755742"),
            "seed": 607,
            "mode": "mound",
        },
        "limestone": {
            "bg": ("#5D6E7C", "#6D7882"),
            "clumps": ("#B9B8AC", "#CDCBC0", "#D8D6CC", "#4E5B69"),
            "seed": 709,
            "mode": "slab",
        },
        "salt": {
            "bg": ("#82919E", "#99A9B5"),
            "clumps": ("#C8D4DC", "#E2ECF2", "#E8EEF2", "#5D6E7C"),
            "seed": 811,
            "mode": "crystal",
        },
        "sulfur": {
            "bg": ("#4E5B69", "#524B4D"),
            "clumps": ("#B86A24", "#EB9C49", "#F5C270", "#7D4216"),
            "seed": 907,
            "mode": "crystal",
        },
        "lead_ore": {
            "bg": ("#3A4B5C", "#4E5B69"),
            "clumps": ("#4E5580", "#7E87BA", "#B0B8E3", "#27303A"),
            "seed": 1009,
            "mode": "block",
        },
        "tin_ore": {
            "bg": ("#4E5B69", "#5D6E7C"),
            "clumps": ("#82919E", "#C8D4DC", "#E2ECF2", "#27303A"),
            "seed": 1109,
            "mode": "nugget",
        },
        "ice": {
            "bg": ("#2C5166", "#3A6982"),
            "clumps": ("#4A8CAD", "#86C3DE", "#E2ECF2", "#1E4054"),
            "seed": 1213,
            "mode": "crystal",
        },
    }

    out: list[tuple[str, Image.Image]] = []
    for ore_id, cfg in specs.items():
        c_bg0 = _rgba(cfg["bg"][0])
        c_bg1 = _rgba(cfg["bg"][1])
        c_mid, c_hi, c_spec, c_sh = [_rgba(h) for h in cfg["clumps"]]
        seed = int(cfg["seed"])
        mode = str(cfg["mode"])

        im = Image.new("RGBA", (size, size), c_bg0)
        px = im.load()
        for y in range(size):
            for x in range(size):
                if _periodic_field(x, y, size, seed) > 0.50:
                    px[x, y] = c_bg1

        rng = random.Random(seed * 37)

        def pset(xx: int, yy: int, col: tuple[int, int, int, int]) -> None:
            px[xx % size, yy % size] = col

        count = 16 if mode in ("nugget", "crystal") else 12
        for _ in range(count):
            cx = rng.randrange(size)
            cy = rng.randrange(size)
            rx = rng.randint(5, 8) if mode == "slab" else rng.randint(3, 6)
            ry = rng.randint(2, 4) if mode == "slab" else rng.randint(3, 5)
            for dy in range(-ry, ry + 2):
                for dx in range(-rx, rx + 2):
                    if mode == "block":
                        d = max(abs(dx) / float(rx), abs(dy) / float(ry))
                    elif mode == "crystal":
                        d = (abs(dx) / float(rx)) + (abs(dy) / float(ry))
                    else:
                        d = (dx / float(rx)) ** 2 + (dy / float(ry)) ** 2
                    if d <= 1.0:
                        if dx <= -rx // 2 or dy <= -ry // 2:
                            pset(cx + dx, cy + dy, c_hi)
                        elif abs(dx) <= 1 and abs(dy) <= 1:
                            pset(cx + dx, cy + dy, c_spec)
                        else:
                            pset(cx + dx, cy + dy, c_mid)
                    elif d <= 1.32 and (dx > 0 or dy > 0):
                        pset(cx + dx, cy + dy, c_sh)

        out.append((f"deposit_{ore_id}.png", im))
    return out


def generate_all_biome_props_v6(size: int = 64) -> list[tuple[str, Image.Image]]:
    """Generates all 18 biome props: prop_<biome_id>_{a,b,c}.png for all 6 biomes."""
    def _ellipses(blobs: list[tuple[int, int, int, int, str, str, str]], trunk: tuple[int, int, int, int, str] | None = None, bevel: bool = False) -> Image.Image:
        im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        px = im.load()
        if trunk is not None:
            tx0, tx1, ty0, ty1, th = trunk
            tc = _rgba(th)
            for y in range(ty0, ty1):
                for x in range(tx0, tx1):
                    px[x, y] = tc
        for cx, cy, rx, ry, h_dark, h_mid, h_hi in blobs:
            c_d, c_m, c_h = _rgba(h_dark), _rgba(h_mid), _rgba(h_hi)
            for y in range(size):
                for x in range(size):
                    dx = (x - cx) / float(rx)
                    dy = (y - cy) / float(ry)
                    if dx * dx + dy * dy <= 1.0:
                        if dx + dy < -0.45:
                            px[x, y] = c_h
                        elif dx + dy > 0.50:
                            px[x, y] = c_d
                        else:
                            px[x, y] = c_m
        if bevel:
            im = ps6.apply_nw_bevel(im)
        return ps6.apply_nordic_outline(im)

    def _crystals(shards: list[tuple[int, int, int, int, str, str, str]]) -> Image.Image:
        im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        px = im.load()
        for cx, cy, rx, ry, h_d, h_m, h_h in shards:
            c_d, c_m, c_h = _rgba(h_d), _rgba(h_m), _rgba(h_h)
            for y in range(size):
                for x in range(size):
                    dx = (x - cx) / float(rx)
                    dy = (y - cy) / float(ry)
                    if abs(dx) + abs(dy) <= 1.0:
                        if dx < 0 and dy < 0.2:
                            px[x, y] = c_h
                        elif dx > 0.15 or dy > 0.35:
                            px[x, y] = c_d
                        else:
                            px[x, y] = c_m
        im = ps6.apply_nw_bevel(im)
        return ps6.apply_nordic_outline(im)

    gate_b = {n: im for n, im in generate_biome_props_gate_b(size)}
    out: list[tuple[str, Image.Image]] = []

    # 1. plains_forest: spruce (a), birch (b), mossy slate rock (c)
    out.append(("prop_plains_forest_a.png", gate_b["prop_tree_a.png"].copy()))
    out.append(("prop_plains_forest_b.png", gate_b["prop_tree_b.png"].copy()))
    out.append(("prop_plains_forest_c.png", gate_b["prop_rock_a.png"].copy()))

    # 2. rocky_hills: slate crag (a), cairn stack (b), copper-vein boulder (c)
    out.append(("prop_rocky_hills_a.png", _crystals([
        (32, 30, 12, 20, "#27303A", "#5D6E7C", "#99A9B5"),
        (21, 38, 8, 12, "#27303A", "#4E5B69", "#82919E"),
        (43, 39, 7, 11, "#1E2A34", "#4E5B69", "#82919E"),
    ])))
    out.append(("prop_rocky_hills_b.png", _draw_faceted_rock(size, [
        (32, 42, 13, 8, "#27303A", "#5D6E7C", "#99A9B5", "#C8D4DC"),
        (32, 33, 10, 6, "#27303A", "#4E5B69", "#82919E", "#C8D4DC"),
        (32, 25, 6, 5, "#4E5B69", "#5D6E7C", "#82919E", "#C8D4DC"),
    ])))
    out.append(("prop_rocky_hills_c.png", _draw_faceted_rock(size, [
        (29, 34, 15, 11, "#27303A", "#4E5B69", "#82919E", "#99A9B5"),
        (41, 38, 8, 7, "#5E3323", "#8A4C34", "#C87654", "#E8A080"),
    ])))

    # 3. desert_salt_flats: salt spire (a), dry scrub bush (b), sandstone arch boulder (c)
    out.append(("prop_desert_salt_flats_a.png", _crystals([
        (32, 30, 11, 20, "#82919E", "#C8D4DC", "#E2ECF2"),
        (22, 38, 7, 12, "#5D6E7C", "#99A9B5", "#C8D4DC"),
        (43, 37, 8, 13, "#5D6E7C", "#99A9B5", "#E2ECF2"),
    ])))
    out.append(("prop_desert_salt_flats_b.png", _draw_layered_spruce(
        size,
        [(28, 42, 14), (21, 34, 10)],
        _rgba("#563F30"), _rgba("#755742"), _rgba("#96745A"), _rgba("#382920"),
        cx=32, trunk_top=41, trunk_bot=51, seed=41,
    )))
    out.append(("prop_desert_salt_flats_c.png", _draw_faceted_rock(size, [
        (28, 36, 15, 10, "#563F30", "#755742", "#A3A296", "#CDCBC0"),
        (41, 40, 9, 7, "#382920", "#563F30", "#96745A", "#B9B8AC"),
    ])))

    # 4. swamp_wetlands: twisted swamp conifer (a), cattail reeds (b), mossy peat boulder (c)
    out.append(("prop_swamp_wetlands_a.png", _draw_layered_spruce(
        size,
        [(25, 44, 17), (17, 34, 13), (9, 24, 8)],
        _rgba("#2D5954"), _rgba("#3C5456"), _rgba("#4E8E87"), _rgba("#382920"),
        cx=32, trunk_top=42, trunk_bot=53, seed=53,
    )))
    out.append(("prop_swamp_wetlands_b.png", _crystals([
        (24, 34, 5, 16, "#2D5954", "#4E8E87", "#83C2BA"),
        (32, 30, 5, 19, "#2D5954", "#4E8E87", "#83C2BA"),
        (40, 35, 5, 15, "#3C5456", "#4B6769", "#7A9188"),
    ])))
    out.append(("prop_swamp_wetlands_c.png", _draw_faceted_rock(size, [
        (29, 36, 14, 10, "#27303A", "#3C5456", "#4E8E87", "#83C2BA"),
        (40, 39, 9, 7, "#2D5954", "#3C5456", "#4E8E87", "#83C2BA"),
    ])))

    # 5. volcanic_belt: obsidian spire (a), basalt fumarole (b), ember slag boulder (c)
    out.append(("prop_volcanic_belt_a.png", _crystals([
        (31, 29, 11, 21, "#1E2A34", "#27303A", "#5D6E7C"),
        (42, 37, 8, 13, "#1E2A34", "#3C3638", "#665E60"),
    ])))
    out.append(("prop_volcanic_belt_b.png", _draw_faceted_rock(size, [
        (32, 39, 15, 10, "#27303A", "#3C3638", "#524B4D", "#665E60"),
        (32, 31, 8, 6, "#6E2B25", "#C85E54", "#EB9C49", "#F5C270"),
    ])))
    out.append(("prop_volcanic_belt_c.png", _draw_faceted_rock(size, [
        (28, 36, 14, 11, "#1E2A34", "#27303A", "#3C3638", "#524B4D"),
        (41, 39, 8, 7, "#6E2B25", "#C85E54", "#EB9C49", "#F5C270"),
    ])))

    # 6. polar_tundra: frost spruce (a), glacier spire (b), snow-capped boulder (c)
    out.append(("prop_polar_tundra_a.png", _draw_layered_spruce(
        size,
        [(25, 44, 17), (16, 34, 13), (8, 22, 8)],
        _rgba("#4B6359"), _rgba("#8B9DA8"), _rgba("#C8D4DC"), _rgba("#382920"),
        cx=32, trunk_top=43, trunk_bot=54, seed=71,
    )))
    out.append(("prop_polar_tundra_b.png", _crystals([
        (31, 29, 11, 20, "#2C5166", "#4A8CAD", "#86C3DE"),
        (42, 37, 8, 13, "#3A6982", "#86C3DE", "#E2ECF2"),
    ])))
    out.append(("prop_polar_tundra_c.png", _draw_faceted_rock(size, [
        (29, 36, 14, 10, "#4E5B69", "#5D6E7C", "#A4B4BE", "#C8D4DC"),
        (41, 40, 8, 6, "#2C5166", "#4A8CAD", "#86C3DE", "#C8D4DC"),
    ])))

    return out


def main() -> None:
    TILES_DIR.mkdir(parents=True, exist_ok=True)
    written: list[Path] = []

    # 1. All 6 Biomes x 4 variants
    for bid in npal.BIOME_SPEC:
        variants = generate_biome_variants(bid, 64)
        edges = []
        lumas = []
        for fn, im in variants:
            p = ps6.save_pixel_png(im, TILES_DIR / fn)
            written.append(p)
            edges.append(_sobel_mean_edge(im))
            px = list(im.get_flattened_data())
            lumas.append(sum(0.2126 * r + 0.7152 * g + 0.0722 * b for r, g, b, _ in px) / len(px))
        luma_spread = ((max(lumas) - min(lumas)) / max(1.0, min(lumas))) * 100.0
        max_edge = max(edges)
        assert max_edge <= 18.0, f"{bid} GroundEdge {max_edge:.2f} > 18.0"
        assert luma_spread < 2.0, f"{bid} luma spread {luma_spread:.2f}% >= 2.0%"
        print(f"[TERRAIN] {bid:<18} GroundEdge={max_edge:5.2f} (<=18)  L_mean={sum(lumas)/4:5.1f}  spread={luma_spread:.2f}%")

    # 2. Water + Lava looping tiles
    for fn, im in generate_water_tiles(64) + generate_lava_tiles(64):
        written.append(ps6.save_pixel_png(im, TILES_DIR / fn))

    # 3. Gravel road + atlas
    gr_single, gr_atlas = generate_gravel_road(64)
    written.append(ps6.save_pixel_png(gr_single, TILES_DIR / "gravel_road.png"))
    written.append(ps6.save_pixel_png(gr_atlas, TILES_DIR / "gravel_road_atlas.png"))

    # 4. 4 Core Ores + 8 Remaining Mineral Beds
    for fn, im in generate_core_ores(64) + generate_remaining_mineral_beds_v6(64):
        written.append(ps6.save_pixel_png(im, TILES_DIR / fn))

    # 5. Gate B Props + All 18 Biome Props (prop_<biome>_{a,b,c}.png)
    for fn, im in generate_biome_props_gate_b(64) + generate_all_biome_props_v6(64):
        written.append(ps6.save_pixel_png(im, TILES_DIR / fn))

    rep = ps6.verify_v6_assets(written)
    print(f"[TERRAIN] Wrote {len(written)} tiles. Fringe={rep['alpha_fringe_total_px']}px, OffPal={len(rep['off_palette_files'])}, BayerWarn={len(rep['bayer_warnings'])}, OK={rep['ok']}")
    assert rep["ok"], f"Terrain verification failed: {rep}"


if __name__ == "__main__":
    main()
