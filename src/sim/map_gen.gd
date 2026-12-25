class_name MapGen
extends RefCounted

const CORE_CLEAR_RADIUS: int = 8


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
	var max_radius: float = maxf(1.0, minf(float(grid.width), float(grid.height)) * 0.5)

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

	# Place infinite resource patches per biome from data/biomes.json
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

	# Guarantee T0 starter patches near C1 Core (Zero Softlock)
	_guarantee_starter_deposits(grid, core_origin, core_size)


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
						grid.set_deposit(t, res_id)
