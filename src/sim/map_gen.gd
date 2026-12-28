class_name MapGen
extends RefCounted

const CORE_CLEAR_RADIUS: int = 8
const AVENUE_HALF_WIDTH: int = 5
const MIN_ISLAND_TILES: int = 24
const TARGET_ROCK_RATIO: float = 0.145
const MIN_ROCK_RATIO: float = 0.12
const MAX_ROCK_RATIO: float = 0.16
const HARD_MAX_ROCK_RATIO: float = 0.18

const BASE_21_DEPOSITS: Array[String] = [
	"stone", "clay", "sand", "limestone", "coal",
	"iron_ore", "copper_ore", "tin_ore", "lead_ore", "salt",
	"sulfur", "wood", "plant_fiber", "resin", "seeds",
	"algae", "water", "ice", "crude_oil", "natural_gas",
	"lava",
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

	var biome_index_by_id: Dictionary = {}
	for i: int in range(grid.biome_ids.size()):
		biome_index_by_id[grid.biome_ids[i]] = i

	var center: Vector2 = Vector2(
		float(core_origin.x) + float(core_size.x) * 0.5,
		float(core_origin.y) + float(core_size.y) * 0.5
	)
	var center_tile: Vector2i = Vector2i(int(floor(center.x)), int(floor(center.y)))
	var max_radius: float = maxf(1.0, minf(float(grid.width), float(grid.height)) * 0.5)
	var rock_clear_r: int = mini(18, mini(grid.width, grid.height) / 4)

	var idx_plains: int = int(biome_index_by_id.get("plains_forest", 0))
	var idx_rocky: int = int(biome_index_by_id.get("rocky_hills", idx_plains))
	var outer_ids: Array[String] = ["desert_salt_flats", "swamp_wetlands", "volcanic_belt", "polar_tundra"]
	var outer_indices: Array[int] = []
	for oid: String in outer_ids:
		outer_indices.append(int(biome_index_by_id.get(oid, idx_rocky)))

	var angle_offset: float = rng.randf_range(0.0, TAU)
	var biome_tiles: Dictionary = {}
	for bid: String in grid.biome_ids:
		biome_tiles[bid] = []

	# Step 1: Compute biome_indices
	for y: int in range(grid.height):
		for x: int in range(grid.width):
			var pos: Vector2 = Vector2(float(x) + 0.5, float(y) + 0.5)
			var delta: Vector2 = pos - center
			var dist_norm: float = delta.length() / max_radius
			var ang: float = atan2(delta.y, delta.x) + angle_offset
			var wobble: float = sin(ang * 3.0) * 0.045 + cos(ang * 5.0 + float(seed_val % 97)) * 0.025
			var eff_dist: float = dist_norm + wobble

			var b_idx: int = idx_plains
			if eff_dist < 0.28:
				b_idx = idx_plains
			elif eff_dist < 0.54:
				b_idx = idx_rocky
			else:
				var norm_ang: float = fposmod(ang, TAU)
				var sector: int = clampi(int(floor(norm_ang / (TAU / 4.0))), 0, 3)
				b_idx = outer_indices[sector]

			grid.set_biome_index(Vector2i(x, y), b_idx)
			var bid: String = grid.biome_ids[b_idx]
			(biome_tiles[bid] as Array).append(Vector2i(x, y))

	# Step 2: Generate cellular/noise canyon rock ridges (2-6 tiles thick, outside rock_clear_r)
	_generate_canyon_rock_ridges(grid, seed_val, center, center_tile, rock_clear_r)

	# Step 3: Carve 4 wide cardinal avenues (width >= 8 tiles) along N/E/S/W
	_carve_cardinal_avenues(grid, center_tile)

	# Step 4: Single-component Flood-Fill BFS from Core + balance rock band BEFORE deposits
	_enforce_single_connected_component(grid, center_tile)
	_balance_rock_coverage_final(grid, center, center_tile, rock_clear_r, seed_val)
	_enforce_single_connected_component(grid, center_tile)

	# Step 5: Stamp biome deposits, water, lava AFTER rock generation
	for b_entry_var: Variant in biomes_data:
		var b_entry: Dictionary = b_entry_var as Dictionary
		var bid: String = str(b_entry.get("id", ""))
		var candidates: Array = biome_tiles.get(bid, []) as Array
		if candidates.is_empty():
			continue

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
				_stamp_patch(grid, anchor, patch_radius, res_id, center, rng)

	# Guarantee T0 starter patches near C1 Core (clear rock if overlapping)
	_guarantee_starter_deposits(grid, core_origin, core_size)

	# Guarantee ALL 21 base ores/deposits have > 0 tiles and remain reachable
	_guarantee_all_21_deposits(grid, biomes_data, biome_tiles, center, center_tile)

	# Final connectivity check (never overwrites deposits)
	_enforce_single_connected_component(grid, center_tile)

	# Step 6: Recompute wall_darkness (0..3)
	grid.recompute_wall_darkness()


static func _generate_canyon_rock_ridges(
	grid: SimGridMap,
	seed_val: int,
	center: Vector2,
	center_tile: Vector2i,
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
			var dx: float = float(x) + 0.5 - center.x
			var dy: float = float(y) + 0.5 - center.y
			if dx * dx + dy * dy < clear_r_sq:
				continue
			# Leave space for the 4 wide cardinal avenues (width 10 >= 8)
			if absf(float(x - center_tile.x)) <= float(AVENUE_HALF_WIDTH) or absf(float(y - center_tile.y)) <= float(AVENUE_HALF_WIDTH):
				continue
			eligible[idx] = 1
			eligible_count += 1

			# Multi-octave ridged noise producing 2-6 tile thick winding canyon ridges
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

	# Two cellular smoothing passes to eliminate 1-tile specks and form 2-6 tile thick ridges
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

	_adjust_rock_band(grid, eligible, scores, int(round(float(total) * (MIN_ROCK_RATIO + 0.015))), int(round(float(total) * (MAX_ROCK_RATIO - 0.005))))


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


static func _carve_cardinal_avenues(grid: SimGridMap, center_tile: Vector2i) -> void:
	var w: int = grid.width
	var h: int = grid.height
	var hw: int = AVENUE_HALF_WIDTH

	# North & South avenues (full column band [center.x - hw .. center.x + hw])
	var x_min: int = maxi(0, center_tile.x - hw)
	var x_max: int = mini(w - 1, center_tile.x + hw)
	for y: int in range(h):
		for x: int in range(x_min, x_max + 1):
			grid.set_rock_wall(Vector2i(x, y), false)

	# West & East avenues (full row band [center.y - hw .. center.y + hw])
	var y_min: int = maxi(0, center_tile.y - hw)
	var y_max: int = mini(h - 1, center_tile.y + hw)
	for y: int in range(y_min, y_max + 1):
		for x: int in range(w):
			grid.set_rock_wall(Vector2i(x, y), false)


static func _enforce_single_connected_component(grid: SimGridMap, center_tile: Vector2i) -> void:
	var w: int = grid.width
	var h: int = grid.height
	var total: int = w * h
	if total <= 0:
		return

	grid.set_rock_wall(center_tile, false)
	var hard_cap: int = int(floor(float(total) * HARD_MAX_ROCK_RATIO))

	for _iter: int in range(64):
		var visited: PackedByteArray = _bfs_open_component(grid, center_tile)
		var main_tiles: Array[Vector2i] = []
		var disconn_idx: int = -1
		for i: int in range(total):
			if grid.is_rock_wall[i] == 0:
				if visited[i] == 1:
					main_tiles.append(Vector2i(i % w, i / w))
				elif disconn_idx == -1:
					disconn_idx = i

		if disconn_idx == -1:
			return

		# Collect this disconnected open component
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
			# Carve a 4-tile-wide trench connecting this island to nearest main-component tile
			var best_src: Vector2i = comp_tiles[0]
			var best_dst: Vector2i = center_tile
			var best_d2: int = 1 << 30
			# Sample comp tiles closest to center first for fast exact pairing
			var best_c_d2: int = 1 << 30
			for ct: Vector2i in comp_tiles:
				var d2c: int = (ct.x - center_tile.x) * (ct.x - center_tile.x) + (ct.y - center_tile.y) * (ct.y - center_tile.y)
				if d2c < best_c_d2:
					best_c_d2 = d2c
					best_src = ct
			for mt: Vector2i in main_tiles:
				var d2m: int = (mt.x - best_src.x) * (mt.x - best_src.x) + (mt.y - best_src.y) * (mt.y - best_src.y)
				if d2m < best_d2:
					best_d2 = d2m
					best_dst = mt
			_carve_trench(grid, best_src, best_dst, 4)


static func _bfs_open_component(grid: SimGridMap, start: Vector2i) -> PackedByteArray:
	var w: int = grid.width
	var h: int = grid.height
	var total: int = w * h
	var visited: PackedByteArray = PackedByteArray()
	visited.resize(total)
	visited.fill(0)
	if not grid.in_bounds(start) or grid.is_rock_wall_tile(start):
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
			if visited[ni] == 0 and grid.is_rock_wall[ni] == 0:
				visited[ni] = 1
				queue[q_tail] = ni
				q_tail += 1
		if cx + 1 < w:
			var ni: int = cur + 1
			if visited[ni] == 0 and grid.is_rock_wall[ni] == 0:
				visited[ni] = 1
				queue[q_tail] = ni
				q_tail += 1
		if cy > 0:
			var ni: int = cur - w
			if visited[ni] == 0 and grid.is_rock_wall[ni] == 0:
				visited[ni] = 1
				queue[q_tail] = ni
				q_tail += 1
		if cy + 1 < h:
			var ni: int = cur + w
			if visited[ni] == 0 and grid.is_rock_wall[ni] == 0:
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


static func _stamp_patch(
	grid: SimGridMap,
	anchor: Vector2i,
	radius: int,
	res_id: String,
	core_center: Vector2,
	rng: RandomNumberGenerator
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
						grid.set_deposit(t, res_id)


static func _guarantee_all_21_deposits(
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

	for res_id: String in BASE_21_DEPOSITS:
		if int(counts.get(res_id, 0)) > 0:
			continue

		var pref_bid: String = str(preferred_biome_by_res.get(res_id, ""))
		var anchor: Vector2i = _pick_deposit_anchor(grid, biome_tiles, pref_bid, main_comp, core_center)
		if not grid.in_bounds(anchor):
			continue

		# Clear rock within r=2 around anchor and stamp deposit
		for dy: int in range(-2, 3):
			for dx: int in range(-2, 3):
				if dx * dx + dy * dy <= 4:
					var t: Vector2i = Vector2i(anchor.x + dx, anchor.y + dy)
					if grid.in_bounds(t):
						grid.set_rock_wall(t, false)
						if dx * dx + dy * dy <= 1 and Vector2(float(t.x) + 0.5, float(t.y) + 0.5).distance_to(core_center) >= float(CORE_CLEAR_RADIUS):
							grid.set_deposit(t, res_id)
							counts[res_id] = int(counts.get(res_id, 0)) + 1
		if int(counts.get(res_id, 0)) == 0:
			grid.set_deposit(anchor, res_id)
			counts[res_id] = 1

		# Ensure connectivity back to main open component if anchor wasn't already inside it
		if main_comp[grid.idx(anchor)] == 0:
			var nearest_main: Vector2i = center_tile
			var best_d2: int = 1 << 30
			for y: int in range(grid.height):
				for x: int in range(grid.width):
					if main_comp[y * grid.width + x] == 1:
						var d2: int = (x - anchor.x) * (x - anchor.x) + (y - anchor.y) * (y - anchor.y)
						if d2 < best_d2:
							best_d2 = d2
							nearest_main = Vector2i(x, y)
			_carve_trench(grid, anchor, nearest_main, 4)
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
			if d < min_d_any:
				min_d_any = d
				best_any = t
		if best_open_empty.x >= 0:
			return best_open_empty
		if best_open_any.x >= 0:
			return best_open_any
		if best_any.x >= 0:
			return best_any

	# Fallback across whole map outside CORE_CLEAR_RADIUS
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


static func _balance_rock_coverage_final(
	grid: SimGridMap,
	center: Vector2,
	center_tile: Vector2i,
	rock_clear_r: int,
	seed_val: int
) -> void:
	var w: int = grid.width
	var h: int = grid.height
	var total: int = w * h
	var min_rocks: int = int(ceil(float(total) * (MIN_ROCK_RATIO + 0.01)))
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
			var dx: float = float(x) + 0.5 - center.x
			var dy: float = float(y) + 0.5 - center.y
			if dx * dx + dy * dy < clear_r_sq:
				continue
			if absf(float(x - center_tile.x)) <= float(AVENUE_HALF_WIDTH) or absf(float(y - center_tile.y)) <= float(AVENUE_HALF_WIDTH):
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
