class_name MapGen
extends RefCounted

const CORE_CLEAR_RADIUS: int = 8
const MIN_ISLAND_TILES: int = 24
const TARGET_ROCK_RATIO: float = 0.12
const MIN_ROCK_RATIO: float = 0.10
const MAX_ROCK_RATIO: float = 0.14
const HARD_MAX_ROCK_RATIO: float = 0.18

const BASE_21_DEPOSITS: Array[String] = [
	"stone", "clay", "sand", "limestone", "coal",
	"iron_ore", "copper_ore", "tin_ore", "lead_ore", "salt",
	"sulfur", "wood", "plant_fiber", "resin", "seeds",
	"algae", "water", "ice", "crude_oil", "natural_gas",
	"lava",
]

const BASE_27_DEPOSITS: Array[String] = [
	"stone", "clay", "sand", "limestone", "coal",
	"iron_ore", "copper_ore", "tin_ore", "lead_ore", "salt",
	"sulfur", "wood", "plant_fiber", "resin", "seeds",
	"algae", "water", "ice", "crude_oil", "natural_gas",
	"lava", "quartz", "bauxite", "titanium_ore", "uranium_ore",
	"seawater", "rare_earth",
]

const ALL_12_BIOMES: Array[String] = [
	"polar_ice_cap",
	"polar_tundra",
	"boreal_taiga",
	"plains_forest",
	"rocky_hills",
	"savanna_steppe",
	"desert_salt_flats",
	"swamp_wetlands",
	"tropical_jungle",
	"volcanic_belt",
	"coastal_shallows",
	"deep_ocean",
]


static func generate(
	grid: SimGridMap,
	biomes_data: Array,
	seed_val: int,
	core_origin: Vector2i,
	core_size: Vector2i
) -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val

	var w: int = grid.width
	var h: int = grid.height
	var total: int = w * h

	var biome_index_by_id: Dictionary = {}
	for i: int in range(grid.biome_ids.size()):
		biome_index_by_id[grid.biome_ids[i]] = i

	var center: Vector2 = Vector2(
		float(core_origin.x) + float(core_size.x) * 0.5,
		float(core_origin.y) + float(core_size.y) * 0.5
	)
	var center_tile: Vector2i = Vector2i(int(floor(center.x)), int(floor(center.y)))
	var rock_clear_r: int = mini(16, mini(w, h) / 5)

	var idx_plains: int = int(biome_index_by_id.get("plains_forest", 0))
	var idx_deep: int = int(biome_index_by_id.get("deep_ocean", idx_plains))
	var idx_shallow: int = int(biome_index_by_id.get("coastal_shallows", idx_deep))
	var idx_hills: int = int(biome_index_by_id.get("rocky_hills", idx_plains))
	var idx_ice: int = int(biome_index_by_id.get("polar_ice_cap", idx_plains))
	var idx_tundra: int = int(biome_index_by_id.get("polar_tundra", idx_plains))
	var idx_taiga: int = int(biome_index_by_id.get("boreal_taiga", idx_plains))
	var idx_jungle: int = int(biome_index_by_id.get("tropical_jungle", idx_plains))
	var idx_savanna: int = int(biome_index_by_id.get("savanna_steppe", idx_plains))
	var idx_desert: int = int(biome_index_by_id.get("desert_salt_flats", idx_plains))
	var idx_swamp: int = int(biome_index_by_id.get("swamp_wetlands", idx_plains))
	var idx_volcanic: int = int(biome_index_by_id.get("volcanic_belt", idx_hills))

	var elev_buf: PackedFloat32Array = PackedFloat32Array()
	elev_buf.resize(total)
	var moist_buf: PackedFloat32Array = PackedFloat32Array()
	moist_buf.resize(total)

	# Step 1: 3D-Sphere Climate Projection (equirectangular -> unit sphere -> 3D noise)
	var sea_level: float = 0.40
	var deep_level: float = 0.30
	var core_safe_r: float = float(rock_clear_r) + 2.0

	for y: int in range(h):
		var v_norm: float = (float(y) + 0.5) / float(h)
		var lat: float = (v_norm - 0.5) * PI
		var abs_lat: float = absf(lat) / (PI * 0.5) # 0 at equator, 1 at poles
		var edge_y: float = clampf(minf(v_norm, 1.0 - v_norm) * 7.5, 0.0, 1.0)
		var cos_lat: float = cos(lat)
		var sin_lat: float = sin(lat)

		for x: int in range(w):
			var u_norm: float = (float(x) + 0.5) / float(w)
			var lon: float = u_norm * TAU
			var edge_x: float = clampf(minf(u_norm, 1.0 - u_norm) * 9.0, 0.0, 1.0)
			var border_falloff: float = edge_x * edge_y

			var sx: float = cos_lat * cos(lon)
			var sy: float = sin_lat
			var sz: float = cos_lat * sin(lon)

			var n_cont: float = _sphere_fbm(sx, sy, sz, 2.2, seed_val)
			var n_detail: float = _sphere_fbm(sx, sy, sz, 5.5, seed_val + 313)
			var elev: float = (n_cont * 0.72 + n_detail * 0.28) * (0.18 + 0.82 * border_falloff)

			# Force outer ring to be ocean so planet borders read cleanly as coastal/deep ocean
			var edge_dist: float = minf(minf(u_norm, 1.0 - u_norm), minf(v_norm, 1.0 - v_norm))
			if edge_dist < 0.045:
				elev = minf(elev, deep_level - 0.05)
			elif edge_dist < 0.08:
				elev = minf(elev, sea_level - 0.02)

			# Keep C1 Core region comfortably on temperate plains land
			var dist_core: float = Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(center)
			var is_core_zone: bool = dist_core < core_safe_r
			if is_core_zone:
				elev = maxf(elev, sea_level + 0.14)

			# Moisture with slight rain shadow behind high elevation
			var n_moist: float = _sphere_fbm(sx + 1.7, sy - 0.9, sz + 2.3, 3.1, seed_val + 709)
			var rain_shadow: float = maxf(0.0, (elev - 0.62) * 0.55)
			var moist: float = clampf(n_moist - rain_shadow, 0.0, 1.0)

			var idx: int = y * w + x
			elev_buf[idx] = elev
			moist_buf[idx] = moist

			var b_idx: int = idx_plains
			if elev < deep_level:
				b_idx = idx_deep
				grid.set_water_depth(Vector2i(x, y), false, true)
			elif elev < sea_level:
				b_idx = idx_shallow
				grid.set_water_depth(Vector2i(x, y), true, false)
			else:
				grid.set_water_depth(Vector2i(x, y), false, false)
				if is_core_zone:
					b_idx = idx_plains
				elif abs_lat >= 0.78:
					b_idx = idx_ice
				elif abs_lat >= 0.60:
					b_idx = idx_tundra
				else:
					var n_volc: float = _sphere_fbm(sx - 2.1, sy + 1.3, sz - 0.7, 4.6, seed_val + 997)
					if n_volc > 0.73 and elev > sea_level + 0.08 and abs_lat < 0.62:
						b_idx = idx_volcanic
					elif elev > 0.72:
						b_idx = idx_hills
					elif abs_lat >= 0.44:
						b_idx = idx_taiga if moist >= 0.36 else idx_hills
					elif abs_lat < 0.22:
						if moist >= 0.55:
							b_idx = idx_jungle
						elif moist >= 0.34:
							b_idx = idx_savanna
						else:
							b_idx = idx_desert
					else:
						# Subtropical & Temperate belt
						if moist >= 0.68:
							b_idx = idx_swamp
						elif moist <= 0.28:
							b_idx = idx_desert
						elif moist <= 0.44:
							b_idx = idx_savanna
						else:
							b_idx = idx_plains

			grid.set_biome_index(Vector2i(x, y), b_idx)

	# Guarantee coastal_shallows ring around every deep_ocean tile adjacent to land
	_smooth_coastal_border(grid, idx_shallow, idx_deep)

	# Step 2: Guarantee all 12 biomes have presence on the map (192x128 & 128x128)
	_guarantee_all_12_biomes(grid, biome_index_by_id, center, rock_clear_r, rng)

	# Rebuild biome_tiles lookup after guaranteeing 12 biomes
	var biome_tiles: Dictionary = {}
	for bid: String in grid.biome_ids:
		biome_tiles[bid] = []
	for y: int in range(h):
		for x: int in range(w):
			var bid: String = grid.get_biome_id(Vector2i(x, y))
			if biome_tiles.has(bid):
				(biome_tiles[bid] as Array).append(Vector2i(x, y))

	# Step 3: Generate organic canyon rock ridges (10%-14%, <= 18%, land-only, outside rock_clear_r)
	_generate_canyon_rock_ridges(grid, seed_val, center, rock_clear_r)

	# Step 4: Ensure 1 connected walkable land component from Core + balance rock band
	_enforce_single_connected_component(grid, center_tile)
	_balance_rock_coverage_final(grid, center, rock_clear_r, seed_val)
	_enforce_single_connected_component(grid, center_tile)

	# Step 5: Stamp biome deposits, freshwater, seawater, lava AFTER rock generation
	for b_entry_var: Variant in biomes_data:
		var b_entry: Dictionary = b_entry_var as Dictionary
		var bid: String = str(b_entry.get("id", ""))
		var candidates: Array = biome_tiles.get(bid, []) as Array
		if candidates.is_empty():
			continue

		var is_ocean_biome: bool = (bid == "deep_ocean" or bid == "coastal_shallows")
		var deposits_list: Array = b_entry.get("deposits", []) as Array
		for dep_var: Variant in deposits_list:
			var dep: Dictionary = dep_var as Dictionary
			var res_id: String = str(dep.get("resource_id", ""))
			if res_id.is_empty():
				continue
			var min_p: int = int(dep.get("min_patches", 1))
			var max_p: int = int(dep.get("max_patches", min_p))
			var patch_count: int = rng.randi_range(min_p, maxi(min_p, max_p))
			var richness: float = float(dep.get("richness_multiplier", 1.0))

			for _p: int in range(patch_count):
				var anchor: Vector2i = candidates[rng.randi_range(0, candidates.size() - 1)] as Vector2i
				var patch_radius: int = clampi(int(round(2.0 * richness)) + rng.randi_range(0, 1), 1, 5)
				var allow_water_stamp: bool = is_ocean_biome or res_id == "seawater" or res_id == "water" or res_id == "crude_oil" or res_id == "natural_gas"
				_stamp_patch(grid, anchor, patch_radius, res_id, center, rng, allow_water_stamp)

	# Guarantee T0 starter patches near C1 Core (clear rock & ocean depth if overlapping)
	_guarantee_starter_deposits(grid, core_origin, core_size)

	# Guarantee ALL 27 base ores/deposits have > 0 tiles and remain reachable
	_guarantee_all_27_deposits(grid, biomes_data, biome_tiles, center, center_tile)

	# Final connectivity check (never overwrites deposits)
	_enforce_single_connected_component(grid, center_tile)

	# Step 6: Generate portal spawns (3-5 land + 1-2 naval)
	_generate_portal_spawns(grid, center_tile, rng)

	# Step 7: Recompute wall_darkness (0..3)
	grid.recompute_wall_darkness()


static func _smooth_coastal_border(grid: SimGridMap, idx_shallow: int, idx_deep: int) -> void:
	var w: int = grid.width
	var h: int = grid.height
	var promote: Array[Vector2i] = []
	for y: int in range(h):
		for x: int in range(w):
			var i: int = y * w + x
			if grid.is_deep_ocean[i] == 0:
				continue
			var adj_land: bool = false
			for oy: int in range(-2, 3):
				for ox: int in range(-2, 3):
					var nx: int = x + ox
					var ny: int = y + oy
					if nx >= 0 and nx < w and ny >= 0 and ny < h:
						var ni: int = ny * w + nx
						if grid.is_deep_ocean[ni] == 0 and grid.is_shallow_water[ni] == 0:
							adj_land = true
							break
				if adj_land:
					break
			if adj_land:
				promote.append(Vector2i(x, y))
	for t: Vector2i in promote:
		grid.set_water_depth(t, true, false)
		grid.set_biome_index(t, idx_shallow)
	# Also ensure any remaining deep ocean tile carries idx_deep
	for y: int in range(h):
		for x: int in range(w):
			var i: int = y * w + x
			if grid.is_deep_ocean[i] == 1:
				grid.biome_indices[i] = idx_deep


static func _guarantee_all_12_biomes(
	grid: SimGridMap,
	biome_index_by_id: Dictionary,
	center: Vector2,
	rock_clear_r: int,
	rng: RandomNumberGenerator
) -> void:
	var w: int = grid.width
	var h: int = grid.height
	var counts: Dictionary = {}
	for i: int in range(grid.biome_indices.size()):
		var b_idx: int = int(grid.biome_indices[i])
		if b_idx >= 0 and b_idx < grid.biome_ids.size():
			var bid: String = grid.biome_ids[b_idx]
			counts[bid] = int(counts.get(bid, 0)) + 1

	var r_patch: int = clampi(mini(w, h) / 18, 4, 9)
	var band_y_map: Dictionary = {
		"polar_ice_cap": 0.12,
		"polar_tundra": 0.19,
		"boreal_taiga": 0.27,
		"plains_forest": 0.35,
		"rocky_hills": 0.42,
		"swamp_wetlands": 0.46,
		"tropical_jungle": 0.50,
		"savanna_steppe": 0.56,
		"desert_salt_flats": 0.62,
		"volcanic_belt": 0.68,
		"coastal_shallows": 0.08,
		"deep_ocean": 0.03,
	}

	for bid: String in ALL_12_BIOMES:
		if not biome_index_by_id.has(bid):
			continue
		if int(counts.get(bid, 0)) >= 20:
			continue
		var target_idx: int = int(biome_index_by_id[bid])
		var target_y: int = clampi(int(round(float(h) * float(band_y_map.get(bid, 0.5)))), 2, h - 3)
		var target_x: int = clampi(rng.randi_range(int(float(w) * 0.18), int(float(w) * 0.82)), 2, w - 3)
		if bid == "deep_ocean":
			target_x = 3
			target_y = 3
		elif bid == "coastal_shallows":
			target_x = clampi(int(float(w) * 0.12), 4, w - 5)
			target_y = clampi(int(float(h) * 0.12), 4, h - 5)
		var anchor: Vector2i = Vector2i(target_x, target_y)
		if bid != "plains_forest" and Vector2(anchor).distance_to(center) < float(rock_clear_r + 3):
			anchor.x = clampi(anchor.x + rock_clear_r + 8, r_patch + 2, w - r_patch - 2)
		for dy: int in range(-r_patch, r_patch + 1):
			for dx: int in range(-r_patch, r_patch + 1):
				if dx * dx + dy * dy <= r_patch * r_patch:
					var t: Vector2i = Vector2i(anchor.x + dx, anchor.y + dy)
					if not grid.in_bounds(t):
						continue
					if bid != "plains_forest" and Vector2(float(t.x) + 0.5, float(t.y) + 0.5).distance_to(center) < float(CORE_CLEAR_RADIUS + 1):
						continue
					grid.set_biome_index(t, target_idx)
					if bid == "deep_ocean":
						grid.set_water_depth(t, false, true)
					elif bid == "coastal_shallows":
						grid.set_water_depth(t, true, false)
					else:
						grid.set_water_depth(t, false, false)


static func _generate_canyon_rock_ridges(
	grid: SimGridMap,
	seed_val: int,
	center: Vector2,
	rock_clear_r: int
) -> void:
	var w: int = grid.width
	var h: int = grid.height
	var total: int = w * h
	if total <= 0:
		return

	grid.is_rock_wall.fill(0)

	var scores: PackedFloat32Array = PackedFloat32Array()
	scores.resize(total)
	scores.fill(-1.0)

	var eligible: PackedByteArray = PackedByteArray()
	eligible.resize(total)
	eligible.fill(0)

	var clear_r_sq: float = float(rock_clear_r * rock_clear_r)
	var bins: PackedInt32Array = PackedInt32Array()
	bins.resize(256)
	bins.fill(0)

	var eligible_count: int = 0
	for y: int in range(h):
		for x: int in range(w):
			var idx: int = y * w + x
			if grid.is_deep_ocean[idx] == 1 or grid.is_shallow_water[idx] == 1:
				continue
			var dx: float = float(x) + 0.5 - center.x
			var dy: float = float(y) + 0.5 - center.y
			if dx * dx + dy * dy < clear_r_sq:
				continue
			eligible[idx] = 1
			eligible_count += 1

			var warp_x: float = _value_noise(float(x) * 0.065 + 4.1, float(y) * 0.065 + 9.2, seed_val + 17) * 5.0
			var warp_y: float = _value_noise(float(x) * 0.065 + 19.3, float(y) * 0.065 + 2.7, seed_val + 53) * 5.0
			var wx: float = float(x) + warp_x
			var wy: float = float(y) + warp_y

			var n1: float = _value_noise(wx / 16.0, wy / 16.0, seed_val)
			var n2: float = _value_noise(wx / 8.0 + 13.7, wy / 8.0 + 29.3, seed_val + 101)
			var r1: float = 1.0 - absf(n1 * 2.0 - 1.0)
			var r2: float = 1.0 - absf(n2 * 2.0 - 1.0)
			var sc: float = clampf(r1 * 0.78 + r2 * 0.22, 0.0, 0.9999)
			scores[idx] = sc
			var b: int = clampi(int(sc * 255.0), 0, 255)
			bins[b] += 1

	if eligible_count == 0:
		return

	var target_rocks: int = clampi(int(round(float(total) * TARGET_ROCK_RATIO)), 1, eligible_count)
	var acc: int = 0
	var thresh_bin: int = 255
	for b: int in range(255, -1, -1):
		acc += bins[b]
		if acc >= target_rocks:
			thresh_bin = b
			break
	var threshold: float = float(thresh_bin) / 255.0

	var rock_buf: PackedByteArray = PackedByteArray()
	rock_buf.resize(total)
	rock_buf.fill(0)
	for i: int in range(total):
		if eligible[i] == 1 and scores[i] >= threshold:
			rock_buf[i] = 1

	# Two cellular smoothing passes to eliminate 1-tile specks and form organic ridges
	for _pass: int in range(2):
		var next_buf: PackedByteArray = rock_buf.duplicate()
		for y: int in range(h):
			for x: int in range(w):
				var idx: int = y * w + x
				if eligible[idx] == 0:
					continue
				var n8: int = 0
				for oy: int in range(-1, 2):
					var ny: int = y + oy
					if ny < 0 or ny >= h:
						continue
					for ox: int in range(-1, 2):
						if ox == 0 and oy == 0:
							continue
						var nx: int = x + ox
						if nx < 0 or nx >= w:
							continue
						if rock_buf[ny * w + nx] == 1:
							n8 += 1
				if rock_buf[idx] == 1:
					next_buf[idx] = 1 if n8 >= 3 else 0
				else:
					next_buf[idx] = 1 if n8 >= 5 else 0
		rock_buf = next_buf

	for i: int in range(total):
		if rock_buf[i] == 1:
			grid.is_rock_wall[i] = 1
	grid.grid_obstacle_version += 1

	_adjust_rock_band(
		grid,
		eligible,
		scores,
		int(round(float(total) * MIN_ROCK_RATIO)),
		int(round(float(total) * MAX_ROCK_RATIO))
	)


static func _adjust_rock_band(
	grid: SimGridMap,
	eligible: PackedByteArray,
	scores: PackedFloat32Array,
	min_rocks: int,
	max_rocks: int
) -> void:
	var w: int = grid.width
	var h: int = grid.height
	var total: int = w * h
	var count: int = _count_rock_tiles(grid)

	var safety: int = 0
	while count < min_rocks and safety < 8:
		safety += 1
		var added_any: bool = false
		var cur_snapshot: PackedByteArray = grid.is_rock_wall.duplicate()
		var candidates: Array[Dictionary] = []
		for y: int in range(h):
			for x: int in range(w):
				var idx: int = y * w + x
				if eligible[idx] == 0 or cur_snapshot[idx] == 1:
					continue
				var adj_rock: int = 0
				if x > 0 and cur_snapshot[idx - 1] == 1: adj_rock += 1
				if x + 1 < w and cur_snapshot[idx + 1] == 1: adj_rock += 1
				if y > 0 and cur_snapshot[idx - w] == 1: adj_rock += 1
				if y + 1 < h and cur_snapshot[idx + w] == 1: adj_rock += 1
				if adj_rock >= 1:
					candidates.append({ "idx": idx, "s": scores[idx] + float(adj_rock) * 0.15 })
		if candidates.is_empty():
			for i: int in range(total):
				if eligible[i] == 1 and cur_snapshot[i] == 0:
					candidates.append({ "idx": i, "s": scores[i] })
		candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["s"]) > float(b["s"]))
		for c: Dictionary in candidates:
			if count >= min_rocks:
				break
			var ci: int = int(c["idx"])
			if grid.is_rock_wall[ci] == 0:
				grid.set_rock_wall(Vector2i(ci % w, ci / w), true)
				count += 1
				added_any = true
		if not added_any:
			break

	safety = 0
	while count > max_rocks and safety < 8:
		safety += 1
		var removed_any: bool = false
		var cur_snapshot: PackedByteArray = grid.is_rock_wall.duplicate()
		var candidates: Array[Dictionary] = []
		for y: int in range(h):
			for x: int in range(w):
				var idx: int = y * w + x
				if cur_snapshot[idx] == 0:
					continue
				var adj_rock: int = 0
				if x > 0 and cur_snapshot[idx - 1] == 1: adj_rock += 1
				if x + 1 < w and cur_snapshot[idx + 1] == 1: adj_rock += 1
				if y > 0 and cur_snapshot[idx - w] == 1: adj_rock += 1
				if y + 1 < h and cur_snapshot[idx + w] == 1: adj_rock += 1
				if adj_rock < 4:
					candidates.append({ "idx": idx, "s": scores[idx] + float(adj_rock) * 0.25 })
		candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["s"]) < float(b["s"]))
		for c: Dictionary in candidates:
			if count <= max_rocks:
				break
			var ci: int = int(c["idx"])
			if grid.is_rock_wall[ci] == 1:
				grid.set_rock_wall(Vector2i(ci % w, ci / w), false)
				count -= 1
				removed_any = true
		if not removed_any:
			break


static func _enforce_single_connected_component(grid: SimGridMap, center_tile: Vector2i) -> void:
	var w: int = grid.width
	var h: int = grid.height
	var total: int = w * h
	if total <= 0:
		return

	grid.set_rock_wall(center_tile, false)
	grid.set_water_depth(center_tile, false, false)
	var hard_cap: int = int(floor(float(total) * HARD_MAX_ROCK_RATIO))

	for _iter: int in range(48):
		var visited: PackedByteArray = _bfs_open_component(grid, center_tile)
		var main_tiles: Array[Vector2i] = []
		var disconn_idx: int = -1
		for i: int in range(total):
			if _is_land_open(grid, i):
				if visited[i] == 1:
					main_tiles.append(Vector2i(i % w, i / w))
				elif disconn_idx == -1:
					disconn_idx = i

		if disconn_idx == -1:
			return

		var start_t: Vector2i = Vector2i(disconn_idx % w, disconn_idx / w)
		var comp_vis: PackedByteArray = _bfs_open_component(grid, start_t)
		var comp_tiles: Array[Vector2i] = []
		for i: int in range(total):
			if comp_vis[i] == 1:
				comp_tiles.append(Vector2i(i % w, i / w))

		var has_deposit: bool = false
		for ct: Vector2i in comp_tiles:
			if not grid.deposits[grid.idx(ct)].is_empty():
				has_deposit = true
				break

		var cur_rock: int = _count_rock_tiles(grid)
		if comp_tiles.size() < MIN_ISLAND_TILES and not has_deposit and cur_rock + comp_tiles.size() <= hard_cap:
			for ct: Vector2i in comp_tiles:
				grid.set_rock_wall(ct, true)
		else:
			var best_src: Vector2i = comp_tiles[0]
			var best_dst: Vector2i = center_tile
			var best_c_d2: int = 1 << 30
			for ct: Vector2i in comp_tiles:
				var d2c: int = (ct.x - center_tile.x) * (ct.x - center_tile.x) + (ct.y - center_tile.y) * (ct.y - center_tile.y)
				if d2c < best_c_d2:
					best_c_d2 = d2c
					best_src = ct
			var best_d2: int = 1 << 30
			for mt: Vector2i in main_tiles:
				var d2m: int = (mt.x - best_src.x) * (mt.x - best_src.x) + (mt.y - best_src.y) * (mt.y - best_src.y)
				if d2m < best_d2:
					best_d2 = d2m
					best_dst = mt
			_carve_trench(grid, best_src, best_dst, 3)


static func _is_land_open(grid: SimGridMap, i: int) -> bool:
	return grid.is_rock_wall[i] == 0 and grid.is_shallow_water[i] == 0 and grid.is_deep_ocean[i] == 0


static func _bfs_open_component(grid: SimGridMap, start: Vector2i) -> PackedByteArray:
	var w: int = grid.width
	var h: int = grid.height
	var total: int = w * h
	var visited: PackedByteArray = PackedByteArray()
	visited.resize(total)
	visited.fill(0)
	if not grid.in_bounds(start) or not _is_land_open(grid, start.y * w + start.x):
		return visited

	var queue: PackedInt32Array = PackedInt32Array()
	queue.resize(total)
	var q_head: int = 0
	var q_tail: int = 0
	var s_idx: int = start.y * w + start.x
	visited[s_idx] = 1
	queue[q_tail] = s_idx
	q_tail += 1

	while q_head < q_tail:
		var cur: int = queue[q_head]
		q_head += 1
		var cx: int = cur % w
		var cy: int = cur / w

		if cx > 0:
			var ni: int = cur - 1
			if visited[ni] == 0 and _is_land_open(grid, ni):
				visited[ni] = 1
				queue[q_tail] = ni
				q_tail += 1
		if cx + 1 < w:
			var ni: int = cur + 1
			if visited[ni] == 0 and _is_land_open(grid, ni):
				visited[ni] = 1
				queue[q_tail] = ni
				q_tail += 1
		if cy > 0:
			var ni: int = cur - w
			if visited[ni] == 0 and _is_land_open(grid, ni):
				visited[ni] = 1
				queue[q_tail] = ni
				q_tail += 1
		if cy + 1 < h:
			var ni: int = cur + w
			if visited[ni] == 0 and _is_land_open(grid, ni):
				visited[ni] = 1
				queue[q_tail] = ni
				q_tail += 1

	return visited


static func _carve_trench(grid: SimGridMap, from_tile: Vector2i, to_tile: Vector2i, width_tiles: int) -> void:
	var steps: int = maxi(1, maxi(absi(to_tile.x - from_tile.x), absi(to_tile.y - from_tile.y)))
	var off_min: int = -(width_tiles / 2)
	var off_max: int = off_min + width_tiles - 1
	for s: int in range(steps + 1):
		var t_frac: float = float(s) / float(steps)
		var px: int = int(round(lerpf(float(from_tile.x), float(to_tile.x), t_frac)))
		var py: int = int(round(lerpf(float(from_tile.y), float(to_tile.y), t_frac)))
		for oy: int in range(off_min, off_max + 1):
			for ox: int in range(off_min, off_max + 1):
				var t: Vector2i = Vector2i(px + ox, py + oy)
				if grid.in_bounds(t):
					grid.set_rock_wall(t, false)
					if grid.is_water_navigable(t):
						grid.set_water_depth(t, false, false)


static func _stamp_patch(
	grid: SimGridMap,
	anchor: Vector2i,
	radius: int,
	res_id: String,
	core_center: Vector2,
	rng: RandomNumberGenerator,
	allow_water: bool
) -> void:
	var r_sq: int = radius * radius
	for dy: int in range(-radius, radius + 1):
		for dx: int in range(-radius, radius + 1):
			var dist_sq: int = dx * dx + dy * dy
			if dist_sq > r_sq:
				continue
			if dist_sq > r_sq - 1 and rng.randf() < 0.35:
				continue
			var t: Vector2i = Vector2i(anchor.x + dx, anchor.y + dy)
			if not grid.in_bounds(t):
				continue
			if grid.is_rock_wall_tile(t):
				continue
			if not allow_water and grid.is_water_navigable(t):
				continue
			if res_id == "seawater" and not grid.is_water_navigable(t):
				continue
			if Vector2(float(t.x) + 0.5, float(t.y) + 0.5).distance_to(core_center) < float(CORE_CLEAR_RADIUS):
				continue
			grid.set_deposit(t, res_id)


static func _guarantee_starter_deposits(grid: SimGridMap, core_origin: Vector2i, core_size: Vector2i) -> void:
	var center: Vector2i = Vector2i(core_origin.x + core_size.x / 2, core_origin.y + core_size.y / 2)
	var starters: Array[Dictionary] = [
		{ "res": "stone", "offset": Vector2i(-10, -8), "r": 2 },
		{ "res": "iron_ore", "offset": Vector2i(10, -8), "r": 2 },
		{ "res": "copper_ore", "offset": Vector2i(-10, 8), "r": 2 },
		{ "res": "wood", "offset": Vector2i(10, 8), "r": 2 },
		{ "res": "clay", "offset": Vector2i(0, -10), "r": 2 },
		{ "res": "water", "offset": Vector2i(0, 12), "r": 2 },
	]
	for s: Dictionary in starters:
		var anchor: Vector2i = center + (s["offset"] as Vector2i)
		var r: int = int(s["r"])
		var res_id: String = str(s["res"])
		for dy: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				if dx * dx + dy * dy <= r * r:
					var t: Vector2i = Vector2i(anchor.x + dx, anchor.y + dy)
					if grid.in_bounds(t):
						grid.set_rock_wall(t, false)
						grid.set_water_depth(t, false, false)
						grid.set_deposit(t, res_id)


static func _guarantee_all_27_deposits(
	grid: SimGridMap,
	biomes_data: Array,
	biome_tiles: Dictionary,
	core_center: Vector2,
	center_tile: Vector2i
) -> void:
	var counts: Dictionary = {}
	for i: int in range(grid.deposits.size()):
		var dep: String = grid.deposits[i]
		if not dep.is_empty():
			counts[dep] = int(counts.get(dep, 0)) + 1

	var preferred_biome_by_res: Dictionary = {}
	for b_entry_var: Variant in biomes_data:
		var b_entry: Dictionary = b_entry_var as Dictionary
		var bid: String = str(b_entry.get("id", ""))
		for dep_var: Variant in (b_entry.get("deposits", []) as Array):
			var dep: Dictionary = dep_var as Dictionary
			var res_id: String = str(dep.get("resource_id", ""))
			if res_id.is_empty():
				continue
			if bool(dep.get("is_signature", false)) or not preferred_biome_by_res.has(res_id):
				preferred_biome_by_res[res_id] = bid

	var main_comp: PackedByteArray = _bfs_open_component(grid, center_tile)

	for res_id: String in BASE_27_DEPOSITS:
		if int(counts.get(res_id, 0)) > 0:
			continue

		if res_id == "seawater":
			# Stamp seawater on navigable water tiles
			for y: int in range(grid.height):
				for x: int in range(grid.width):
					var t_sea: Vector2i = Vector2i(x, y)
					if grid.is_water_navigable(t_sea):
						grid.set_deposit(t_sea, "seawater")
						counts["seawater"] = int(counts.get("seawater", 0)) + 1
						if int(counts["seawater"]) >= 12:
							break
				if int(counts.get("seawater", 0)) >= 12:
					break
			continue

		var pref_bid: String = str(preferred_biome_by_res.get(res_id, ""))
		var anchor: Vector2i = _pick_deposit_anchor(grid, biome_tiles, pref_bid, main_comp, core_center)
		if not grid.in_bounds(anchor):
			continue

		for dy: int in range(-2, 3):
			for dx: int in range(-2, 3):
				if dx * dx + dy * dy <= 4:
					var t: Vector2i = Vector2i(anchor.x + dx, anchor.y + dy)
					if grid.in_bounds(t):
						grid.set_rock_wall(t, false)
						if not grid.is_water_navigable(t) and dx * dx + dy * dy <= 1 and Vector2(float(t.x) + 0.5, float(t.y) + 0.5).distance_to(core_center) >= float(CORE_CLEAR_RADIUS):
							grid.set_deposit(t, res_id)
							counts[res_id] = int(counts.get(res_id, 0)) + 1
		if int(counts.get(res_id, 0)) == 0:
			grid.set_water_depth(anchor, false, false)
			grid.set_deposit(anchor, res_id)
			counts[res_id] = 1

		if main_comp[grid.idx(anchor)] == 0 and not grid.is_water_navigable(anchor):
			var nearest_main: Vector2i = center_tile
			var best_d2: int = 1 << 30
			for y: int in range(grid.height):
				for x: int in range(grid.width):
					if main_comp[y * grid.width + x] == 1:
						var d2: int = (x - anchor.x) * (x - anchor.x) + (y - anchor.y) * (y - anchor.y)
						if d2 < best_d2:
							best_d2 = d2
							nearest_main = Vector2i(x, y)
			_carve_trench(grid, anchor, nearest_main, 3)
			main_comp = _bfs_open_component(grid, center_tile)


static func _pick_deposit_anchor(
	grid: SimGridMap,
	biome_tiles: Dictionary,
	pref_bid: String,
	main_comp: PackedByteArray,
	core_center: Vector2
) -> Vector2i:
	var best_open_empty: Vector2i = Vector2i(-1, -1)
	var best_open_any: Vector2i = Vector2i(-1, -1)
	var best_any: Vector2i = Vector2i(-1, -1)
	var min_d_empty: float = 1e9
	var min_d_open: float = 1e9
	var min_d_any: float = 1e9

	var pool: Array = biome_tiles.get(pref_bid, []) as Array
	if not pool.is_empty():
		for t_var: Variant in pool:
			var t: Vector2i = t_var as Vector2i
			var d: float = Vector2(float(t.x) + 0.5, float(t.y) + 0.5).distance_to(core_center)
			if d < float(CORE_CLEAR_RADIUS + 2):
				continue
			var idx: int = grid.idx(t)
			if main_comp[idx] == 1 and grid.deposits[idx].is_empty() and d < min_d_empty:
				min_d_empty = d
				best_open_empty = t
			if main_comp[idx] == 1 and d < min_d_open:
				min_d_open = d
				best_open_any = t
			if not grid.is_water_navigable(t) and d < min_d_any:
				min_d_any = d
				best_any = t
		if best_open_empty.x >= 0:
			return best_open_empty
		if best_open_any.x >= 0:
			return best_open_any
		if best_any.x >= 0:
			return best_any

	for y: int in range(grid.height):
		for x: int in range(grid.width):
			var t: Vector2i = Vector2i(x, y)
			var d: float = Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(core_center)
			if d < float(CORE_CLEAR_RADIUS + 2):
				continue
			var idx: int = grid.idx(t)
			if main_comp[idx] == 1 and grid.deposits[idx].is_empty() and d < min_d_empty:
				min_d_empty = d
				best_open_empty = t
			elif main_comp[idx] == 1 and d < min_d_open:
				min_d_open = d
				best_open_any = t
	if best_open_empty.x >= 0:
		return best_open_empty
	return best_open_any


static func _generate_portal_spawns(grid: SimGridMap, center_tile: Vector2i, rng: RandomNumberGenerator) -> void:
	grid.portal_spawns.clear()
	var w: int = grid.width
	var h: int = grid.height
	var main_comp: PackedByteArray = _bfs_open_component(grid, center_tile)

	var min_land_dist: float = minf(40.0, float(mini(w, h)) * 0.28)
	var max_land_dist: float = minf(95.0, float(maxi(w, h)) * 0.55)
	var target_land: int = rng.randi_range(3, 5)
	var land_candidates: Array[Vector2i] = []
	for y: int in range(4, h - 4, 2):
		for x: int in range(4, w - 4, 2):
			var idx: int = y * w + x
			if main_comp[idx] == 0:
				continue
			var d: float = Vector2(Vector2i(x, y) - center_tile).length()
			if d >= min_land_dist and d <= max_land_dist:
				land_candidates.append(Vector2i(x, y))

	var min_sep_sq: float = 22.0 * 22.0
	var placed_land: int = 0
	var attempts: int = 0
	while placed_land < target_land and not land_candidates.is_empty() and attempts < 200:
		attempts += 1
		var cand: Vector2i = land_candidates[rng.randi_range(0, land_candidates.size() - 1)]
		var too_close: bool = false
		for p: Dictionary in grid.portal_spawns:
			if Vector2(cand - (p["tile"] as Vector2i)).length_squared() < min_sep_sq:
				too_close = true
				break
		if not too_close:
			grid.portal_spawns.append({ "tile": cand, "domain": "ground" })
			placed_land += 1

	# Naval/coastal portals (1-2) on navigable water
	var target_naval: int = rng.randi_range(1, 2)
	var naval_candidates: Array[Vector2i] = []
	for y: int in range(2, h - 2, 2):
		for x: int in range(2, w - 2, 2):
			var t: Vector2i = Vector2i(x, y)
			if grid.is_water_navigable(t):
				var d: float = Vector2(t - center_tile).length()
				if d >= min_land_dist * 0.6:
					naval_candidates.append(t)

	var placed_naval: int = 0
	attempts = 0
	while placed_naval < target_naval and not naval_candidates.is_empty() and attempts < 200:
		attempts += 1
		var cand: Vector2i = naval_candidates[rng.randi_range(0, naval_candidates.size() - 1)]
		var too_close: bool = false
		for p: Dictionary in grid.portal_spawns:
			if Vector2(cand - (p["tile"] as Vector2i)).length_squared() < (18.0 * 18.0):
				too_close = true
				break
		if not too_close:
			grid.portal_spawns.append({ "tile": cand, "domain": "naval" })
			placed_naval += 1


static func _balance_rock_coverage_final(
	grid: SimGridMap,
	center: Vector2,
	rock_clear_r: int,
	seed_val: int
) -> void:
	var w: int = grid.width
	var h: int = grid.height
	var total: int = w * h
	var min_rocks: int = int(ceil(float(total) * MIN_ROCK_RATIO))
	var max_rocks: int = int(floor(float(total) * MAX_ROCK_RATIO))
	var cur: int = _count_rock_tiles(grid)
	if cur >= min_rocks and cur <= max_rocks:
		return

	var clear_r_sq: float = float(rock_clear_r * rock_clear_r)
	var eligible: PackedByteArray = PackedByteArray()
	eligible.resize(total)
	eligible.fill(0)
	var scores: PackedFloat32Array = PackedFloat32Array()
	scores.resize(total)
	scores.fill(0.0)

	for y: int in range(h):
		for x: int in range(w):
			var idx: int = y * w + x
			if grid.is_deep_ocean[idx] == 1 or grid.is_shallow_water[idx] == 1:
				continue
			var dx: float = float(x) + 0.5 - center.x
			var dy: float = float(y) + 0.5 - center.y
			if dx * dx + dy * dy < clear_r_sq:
				continue
			if not grid.deposits[idx].is_empty():
				continue
			eligible[idx] = 1
			scores[idx] = _value_noise(float(x) / 12.0, float(y) / 12.0, seed_val + 7)

	_adjust_rock_band(grid, eligible, scores, min_rocks, max_rocks)


static func _count_rock_tiles(grid: SimGridMap) -> int:
	var count: int = 0
	for i: int in range(grid.is_rock_wall.size()):
		if grid.is_rock_wall[i] != 0:
			count += 1
	return count


static func _sphere_fbm(sx: float, sy: float, sz: float, freq: float, seed_val: int) -> float:
	var v1: float = _value_noise_3d(sx * freq, sy * freq, sz * freq, seed_val)
	var v2: float = _value_noise_3d(sx * freq * 2.0, sy * freq * 2.0, sz * freq * 2.0, seed_val + 57)
	var v3: float = _value_noise_3d(sx * freq * 4.0, sy * freq * 4.0, sz * freq * 4.0, seed_val + 131)
	return v1 * 0.58 + v2 * 0.28 + v3 * 0.14


static func _value_noise_3d(x: float, y: float, z: float, seed_val: int) -> float:
	var ix: int = int(floor(x))
	var iy: int = int(floor(y))
	var iz: int = int(floor(z))
	var fx: float = x - float(ix)
	var fy: float = y - float(iy)
	var fz: float = z - float(iz)
	var ux: float = fx * fx * (3.0 - 2.0 * fx)
	var uy: float = fy * fy * (3.0 - 2.0 * fy)
	var uz: float = fz * fz * (3.0 - 2.0 * fz)

	var c000: float = _hash_3d(ix, iy, iz, seed_val)
	var c100: float = _hash_3d(ix + 1, iy, iz, seed_val)
	var c010: float = _hash_3d(ix, iy + 1, iz, seed_val)
	var c110: float = _hash_3d(ix + 1, iy + 1, iz, seed_val)
	var c001: float = _hash_3d(ix, iy, iz + 1, seed_val)
	var c101: float = _hash_3d(ix + 1, iy, iz + 1, seed_val)
	var c011: float = _hash_3d(ix, iy + 1, iz + 1, seed_val)
	var c111: float = _hash_3d(ix + 1, iy + 1, iz + 1, seed_val)

	var x00: float = lerpf(c000, c100, ux)
	var x10: float = lerpf(c010, c110, ux)
	var x01: float = lerpf(c001, c101, ux)
	var x11: float = lerpf(c011, c111, ux)

	var y0: float = lerpf(x00, x10, uy)
	var y1: float = lerpf(x01, x11, uy)
	return lerpf(y0, y1, uz)


static func _value_noise(x: float, y: float, seed_val: int) -> float:
	var ix: int = int(floor(x))
	var iy: int = int(floor(y))
	var fx: float = x - float(ix)
	var fy: float = y - float(iy)
	var ux: float = fx * fx * (3.0 - 2.0 * fx)
	var uy: float = fy * fy * (3.0 - 2.0 * fy)

	var v00: float = _hash_2d(ix, iy, seed_val)
	var v10: float = _hash_2d(ix + 1, iy, seed_val)
	var v01: float = _hash_2d(ix, iy + 1, seed_val)
	var v11: float = _hash_2d(ix + 1, iy + 1, seed_val)

	var nx0: float = lerpf(v00, v10, ux)
	var nx1: float = lerpf(v01, v11, ux)
	return lerpf(nx0, nx1, uy)


static func _hash_2d(x: int, y: int, seed_val: int) -> float:
	var n: int = (x * 374761393 + y * 668265263 + seed_val * 1442695041) & 0x7FFFFFFF
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7FFFFFFF
	n = (n ^ (n >> 16)) & 0x7FFFFFFF
	return float(n % 10000) / 10000.0


static func _hash_3d(x: int, y: int, z: int, seed_val: int) -> float:
	var n: int = (x * 374761393 + y * 668265263 + z * 2147483647 + seed_val * 1442695041) & 0x7FFFFFFF
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7FFFFFFF
	n = (n ^ (n >> 16)) & 0x7FFFFFFF
	return float(n % 10000) / 10000.0
