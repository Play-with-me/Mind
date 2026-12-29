import json, math, os
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
m = json.loads((ROOT / "assets" / "MANIFEST.json").read_text(encoding="utf-8"))

# 1. Collect all string paths ending with asset extensions
missing = []
checked = 0
def walk(obj):
    global checked
    if isinstance(obj, str):
        if obj.startswith("assets/") and any(obj.endswith(ext) for ext in (".png", ".wav", ".ogg", ".ttf", ".otf", ".txt")):
            checked += 1
            if not (ROOT / obj).exists():
                missing.append(obj)
    elif isinstance(obj, list):
        for x in obj:
            walk(x)
    elif isinstance(obj, dict):
        for v in obj.values():
            walk(v)

walk(m)

# 2. Check assets/ size
total_excl = 0
total_all = 0
for r, _, fs in os.walk(ROOT / "assets"):
    for f in fs:
        sz = os.path.getsize(os.path.join(r, f))
        total_all += sz
        if not f.endswith(".import"):
            total_excl += sz

# 3. Check newly created PNGs for alpha fringe, #000000, Serpulo colors, emissive ratio
forbidden = [(255, 211, 127), (191, 146, 249), (0, 255, 255)]
fringe_files = []
black_files = []
serpulo_files = []
emissive_over = []

new_biomes = ["polar_ice_cap","boreal_taiga","savanna_steppe","tropical_jungle","coastal_shallows","deep_ocean"]
new_ores = ["quartz","bauxite","titanium_ore","uranium_ore","seawater","rare_earth"]
new_res = new_ores + ["optical_crystal","aluminum_ingot","aluminum_frame","titanium_ingot","titanium_armor","uranium_powder","nuclear_fuel","uranium_ammo","rare_oxide","quantum_chip"]
new_blds = ["K10","V15","M17","M18","M19","M20","M21","R7","W10"]
new_units = ["ship_patrol","ship_destroyer","raider_boat","dreadnought_ship","enemy_portal"]

paths = []
for b in new_biomes:
    paths += [f"assets/tiles/biome_{b}_{v}.png" for v in "abcd"]
    paths += [f"assets/tiles/prop_{b}_{v}.png" for v in "abc"]
paths += [f"assets/tiles/deposit_{o}.png" for o in new_ores]
for r in new_res:
    paths += [f"assets/icons/resources/{r}.png", f"assets/icons/resources/{r}_belt.png"]
for b in new_blds:
    paths += [f"assets/sprites/buildings/{b}_idle.png", f"assets/sprites/buildings/{b}_emissive.png", f"assets/icons/buildings/{b}.png"]
    if b == "W10":
        paths.append("assets/sprites/buildings/W10_turret.png")
for u in new_units:
    paths += [f"assets/sprites/units/{u}.png", f"assets/sprites/units/{u}_emissive.png"]

for rel in paths:
    im = Image.open(ROOT / rel).convert("RGBA")
    data = list(im.getdata())
    has_fringe = any(0 < a < 255 for _, _, _, a in data)
    has_black = any(a > 0 and r == 0 and g == 0 and b == 0 for r, g, b, a in data)
    has_serp = False
    for r, g, b, a in data:
        if a == 0:
            continue
        for fr, fg, fb in forbidden:
            if math.sqrt((r-fr)**2 + (g-fg)**2 + (b-fb)**2) < 18.0:
                has_serp = True
                break
        if has_serp:
            break
    if has_fringe: fringe_files.append(rel)
    if has_black: black_files.append(rel)
    if has_serp: serpulo_files.append(rel)
    if rel.endswith("_emissive.png"):
        ratio = sum(1 for _, _, _, a in data if a > 0) / len(data)
        if ratio > 0.05:
            emissive_over.append((rel, round(ratio, 4)))

print(f"schema_version: {m['schema_version']}")
print(f"summary: {m['summary']}")
print(f"manifest_paths_checked: {checked}, missing: {len(missing)}")
if missing: print("MISSING:", missing[:20])
print(f"assets_size_excl_import_mb: {total_excl/1024/1024:.2f}")
print(f"assets_size_all_mb: {total_all/1024/1024:.2f}")
print(f"new_pngs_checked: {len(paths)}")
print(f"alpha_fringe: {len(fringe_files)}, pure_black: {len(black_files)}, serpulo_near: {len(serpulo_files)}, emissive_over_5pct: {len(emissive_over)}")
if fringe_files: print("FRINGE:", fringe_files)
if black_files: print("BLACK:", black_files)
if serpulo_files: print("SERPULO:", serpulo_files)
if emissive_over: print("EMISSIVE_OVER:", emissive_over)
