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


def _periodic_field(x: int, y: int, size: int, seed: int) -> float:
    """Smooth 100% toroidal periodic value in [0, 1] without obvious diagonal grid repetition."""
    u = (2.0 * math.pi * x) / float(size)
    v = (2.0 * math.pi * y) / float(size)
    p1 = (seed * 0.73) % (2.0 * math.pi)
    p2 = (seed * 1.41) % (2.0 * math.pi)
    p3 = (seed * 2.19) % (2.0 * math.pi)
    p4 = (seed * 3.07) % (2.0 * math.pi)
    val = (
        0.38 * math.sin(u + p1)
        + 0.32 * math.cos(v + p2)
        + 0.18 * math.sin(2.0 * u + v + p3)
        + 0.12 * math.cos(u - 2.0 * v + p4)
    )
    return 0.5 + 0.5 * max(-1.0, min(1.0, val))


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
    """Calm, gentle horizontal Nordic wave bands (#2C5166 / #3A6982 / #4A8CAD, 0% Bayer, 0 ovals)."""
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
            # Periodic 2*pi*k/64 gentle horizontal wave bands (zero polka-dot ovals!)
            u = (2.0 * math.pi * x) / size
            v = (2.0 * math.pi * y) / size
            band = math.sin(2.0 * v + 0.45 * math.sin(u)) + 0.25 * math.sin(4.0 * v - u)
            w = 0.5 + 0.40 * band
            if w < 0.34:
                dp[x, y] = c_deep
            elif w < 0.78:
                dp[x, y] = c_mid
            else:
                dp[x, y] = c_hi

    # Subtle 4px horizontal foam glints on 2 wave crests
    for gx, gy in ((12, 10), (42, 26), (22, 42), (48, 56)):
        for dx in range(4):
            dp[(gx + dx) % size, gy % size] = c_foam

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
                ripple = int(round(1.5 * math.sin(2.0 * math.pi * 2.0 * par / size)))
                eff = dist + ripple
                if eff < 5:
                    sp[x, y] = c_pebble if (par % 8 < 3 and eff < 3) else c_bank
                elif eff < 8:
                    sp[x, y] = c_foam
                elif eff < 14:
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
    """Generates gravel_road.png (64x64) and gravel_road_atlas.png (256x256, 4x4 bitmask)."""
    c_seam = _rgba("#27303A")
    c_base = _rgba("#4E5B69")
    c_slab = _rgba("#5D6E7C")
    c_hi = _rgba("#82919E")
    c_curb = _rgba("#99A9B5")
    c_bevel = _rgba("#C8D4DC")
    c_copper = _rgba("#8A4C34")

    def make_tile(mask: int) -> Image.Image:
        has_n = bool(mask & 1)
        has_e = bool(mask & 2)
        has_s = bool(mask & 4)
        has_w = bool(mask & 8)

        x0 = 0 if has_w else 6
        x1 = size - 1 if has_e else size - 7
        y0 = 0 if has_n else 6
        y1 = size - 1 if has_s else size - 7

        im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        px = im.load()

        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                # Border / curb on disconnected edges
                on_n = (not has_n) and y <= y0 + 2
                on_s = (not has_s) and y >= y1 - 2
                on_w = (not has_w) and x <= x0 + 2
                on_e = (not has_e) and x >= x1 - 2
                if (not has_n and y == y0) or (not has_s and y == y1) or (not has_w and x == x0) or (not has_e and x == x1):
                    px[x, y] = c_seam
                elif on_n or on_w:
                    px[x, y] = c_bevel
                elif on_s or on_e:
                    px[x, y] = c_curb
                else:
                    # Clean cobble paving blocks (8x8 pavers)
                    bx = x // 8
                    by = y // 8
                    lx = x % 8
                    ly = y % 8
                    if lx == 0 or ly == 0:
                        px[x, y] = c_base
                    elif (bx + by) % 2 == 0:
                        px[x, y] = c_hi if (lx == 1 or ly == 1) else c_slab
                    else:
                        px[x, y] = c_slab if (lx < 7 and ly < 7) else c_base

        # Subtle copper survey rivet inside corner pads
        for rx, ry in ((12, 12), (size - 13, 12), (12, size - 13), (size - 13, size - 13)):
            if x0 + 3 <= rx <= x1 - 3 and y0 + 3 <= ry <= y1 - 3:
                px[rx, ry] = c_copper
                px[rx + 1, ry] = c_copper
        return im

    tiles = [make_tile(m) for m in range(16)]
    atlas = ps6.build_atlas_4x4(tiles, size)
    single = make_tile(0)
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
            "clumps": ("#C87654", "#E8A080", "#4E8E87", "#2D5954"),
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


def generate_biome_props_gate_b(size: int = 64) -> list[tuple[str, Image.Image]]:
    """Generates 3 crisp Nordic biome props (prop_tree_a, prop_tree_b, prop_rock_a)."""
    out_col = _rgba(npal.OUTLINE_HEX)
    bevel_col = _rgba(npal.NW_BEVEL_HEX)

    def make_pine(variant: int) -> Image.Image:
        im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        px = im.load()
        c_dark = _rgba("#3C5456" if variant == 0 else "#2D5954")
        c_mid = _rgba("#4B6359" if variant == 0 else "#4E8E87")
        c_hi = _rgba("#7A9188" if variant == 0 else "#83C2BA")
        c_trunk = _rgba("#563F30" if variant == 0 else "#C8D4DC")
        cx, cy = 32, 32
        # Trunk base
        for y in range(42, 52):
            for x in range(29, 35):
                px[x, y] = c_trunk
        # Layered Nordic spruce/birch crown
        tiers = [(20, 14), (15, 22), (10, 30)] if variant == 0 else [(18, 18), (13, 28)]
        for r, ty in tiers:
            for y in range(size):
                for x in range(size):
                    dx = x - cx
                    dy = y - ty
                    if dx * dx + dy * dy <= r * r:
                        if dx + dy < -r * 0.45:
                            px[x, y] = c_hi
                        elif dx + dy > r * 0.55:
                            px[x, y] = c_dark
                        else:
                            px[x, y] = c_mid
        return ps6.apply_nordic_outline(im)

    def make_rock() -> Image.Image:
        im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        px = im.load()
        c1 = _rgba("#27303A")
        c2 = _rgba("#4E5B69")
        c3 = _rgba("#82919E")
        c4 = _rgba("#C8D4DC")
        stones = [(28, 34, 14, 11), (41, 37, 9, 8), (22, 41, 7, 6)]
        for sx, sy, rx, ry in stones:
            for y in range(size):
                for x in range(size):
                    dx = (x - sx) / float(rx)
                    dy = (y - sy) / float(ry)
                    if dx * dx + dy * dy <= 1.0:
                        if dx < -0.25 and dy < -0.25:
                            px[x, y] = c4
                        elif dx + dy < 0.15:
                            px[x, y] = c3
                        elif dx + dy < 0.65:
                            px[x, y] = c2
                        else:
                            px[x, y] = c1
        im = ps6.apply_nw_bevel(im)
        return ps6.apply_nordic_outline(im)

    return [
        ("prop_tree_a.png", make_pine(0)),
        ("prop_tree_b.png", make_pine(1)),
        ("prop_rock_a.png", make_rock()),
    ]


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

    # 4. 4 Core Ores
    for fn, im in generate_core_ores(64):
        written.append(ps6.save_pixel_png(im, TILES_DIR / fn))

    # 5. 3 Biome Props
    for fn, im in generate_biome_props_gate_b(64):
        written.append(ps6.save_pixel_png(im, TILES_DIR / fn))

    rep = ps6.verify_v6_assets(written)
    print(f"[TERRAIN] Wrote {len(written)} tiles. Fringe={rep['alpha_fringe_total_px']}px, OffPal={len(rep['off_palette_files'])}, BayerWarn={len(rep['bayer_warnings'])}, OK={rep['ok']}")
    assert rep["ok"], f"Terrain verification failed: {rep}"


if __name__ == "__main__":
    main()
