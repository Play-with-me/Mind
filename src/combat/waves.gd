class_name WaveManager
extends RefCounted

# Wave spawner & countdown controller driven by data/waves.json.
# 100% headless Typed GDScript.

var waves: Array[Dictionary] = []
var total_campaign_waves: int = 20
var campaign_max_wave: int = 20

var current_wave_index: int = 0
var wave_countdown: float = 0.0
var in_prep: bool = true
var is_spawning: bool = false

var _next_wave_ptr: int = 0
var _active_spawners: Array[Dictionary] = []
var _spawn_serial: int = 0
var _last_emitted_sec: int = -1
var _cached_seed: int = 0


func load_from_json(waves_json: Dictionary) -> void:
	waves.clear()
	total_campaign_waves = int(waves_json.get("total_campaign_waves", 20))
	var list: Array = waves_json.get("waves", []) as Array
	for w_var: Variant in list:
		if w_var is Dictionary:
			waves.append(w_var as Dictionary)
	campaign_max_wave = mini(total_campaign_waves, waves.size()) if not waves.is_empty() else 0


func init(world: SimWorld) -> void:
	current_wave_index = 0
	_next_wave_ptr = 0
	_active_spawners.clear()
	is_spawning = false
	_spawn_serial = 0
	_last_emitted_sec = -1
	_cached_seed = world.seed_val if world != null else 0

	if _get_effective_max_waves() > 0:
		in_prep = true
		wave_countdown = float(waves[0].get("prep_time_s", 150.0))
	else:
		in_prep = false
		wave_countdown = 0.0

	if world != null:
		_last_emitted_sec = int(ceil(wave_countdown))
		world.wave_state_changed.emit(current_wave_index, wave_countdown, get_next_wave_direction())


func _get_effective_max_waves() -> int:
	return mini(campaign_max_wave, waves.size())


func all_waves_spawned() -> bool:
	return _next_wave_ptr >= _get_effective_max_waves() and not is_spawning and _active_spawners.is_empty()


func call_next_wave_early(world: SimWorld) -> bool:
	if not in_prep or _next_wave_ptr >= _get_effective_max_waves():
		return false
	wave_countdown = 0.0
	_start_next_wave(world)
	return true


func get_next_wave_direction() -> Vector2i:
	var idx: int = _next_wave_ptr
	if idx >= _get_effective_max_waves():
		idx = maxi(0, _get_effective_max_waves() - 1)
	if idx < 0 or idx >= waves.size():
		return Vector2i(1, 0)
	var w: Dictionary = waves[idx]
	var edge_str: String = str(w.get("spawn_edge", "east"))
	var w_idx: int = int(w.get("wave_index", idx + 1))
	return _edge_to_vec(edge_str, w_idx, _cached_seed)


func get_next_wave_preview() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if _next_wave_ptr < 0 or _next_wave_ptr >= _get_effective_max_waves():
		return result
	var w: Dictionary = waves[_next_wave_ptr]
	var groups: Array = w.get("groups", []) as Array
	var counts: Dictionary = {}
	var order: Array[String] = []
	for g_var: Variant in groups:
		var g: Dictionary = g_var as Dictionary
		var eid: String = str(g.get("enemy_id", ""))
		var cnt: int = int(g.get("count", 0))
		if eid.is_empty() or cnt <= 0:
			continue
		if not counts.has(eid):
			counts[eid] = 0
			order.append(eid)
		counts[eid] = int(counts[eid]) + cnt
	for eid: String in order:
		result.append({ "enemy_id": eid, "count": int(counts[eid]) })
	return result


func get_detailed_next_wave_preview() -> Dictionary:
	if _next_wave_ptr < 0 or _next_wave_ptr >= _get_effective_max_waves():
		return {}
	var w: Dictionary = waves[_next_wave_ptr]
	return {
		"wave_index": int(w.get("wave_index", _next_wave_ptr + 1)),
		"milestone": str(w.get("milestone", "M1")),
		"spawn_edge": str(w.get("spawn_edge", "east")),
		"direction": get_next_wave_direction(),
		"groups": get_next_wave_preview(),
	}


func step(world: SimWorld, enemy_mgr: RefCounted, dt: float) -> void:
	if world == null:
		return

	if in_prep:
		if _next_wave_ptr >= _get_effective_max_waves():
			in_prep = false
			wave_countdown = 0.0
			return
		wave_countdown = maxf(0.0, wave_countdown - dt)
		var sec: int = int(ceil(wave_countdown))
		if sec != _last_emitted_sec:
			_last_emitted_sec = sec
			world.wave_state_changed.emit(current_wave_index, wave_countdown, get_next_wave_direction())
		if wave_countdown <= 0.0:
			_start_next_wave(world)

	if is_spawning:
		var any_remaining: bool = false
		for sp: Dictionary in _active_spawners:
			var rem: int = int(sp["remaining"])
			if rem <= 0:
				continue
			var timer: float = float(sp["timer"]) - dt
			if timer <= 0.0:
				var eid_str: String = str(sp["enemy_id"])
				var edge_dir: Vector2i = sp["edge_dir"] as Vector2i
				var spawn_px: Vector2 = _pick_spawn_position(world, edge_dir, current_wave_index, eid_str, enemy_mgr)
				if enemy_mgr != null and enemy_mgr.has_method("spawn_enemy"):
					enemy_mgr.call("spawn_enemy", world, eid_str, spawn_px)
				rem -= 1
				sp["remaining"] = rem
				timer = maxf(0.05, float(sp["interval_s"]))
			sp["timer"] = timer
			if rem > 0:
				any_remaining = true

		if not any_remaining:
			is_spawning = false
			_active_spawners.clear()
			if _next_wave_ptr < _get_effective_max_waves():
				in_prep = true
				wave_countdown = float(waves[_next_wave_ptr].get("prep_time_s", 90.0))
				_last_emitted_sec = int(ceil(wave_countdown))
				world.wave_state_changed.emit(current_wave_index, wave_countdown, get_next_wave_direction())


func _start_next_wave(world: SimWorld) -> void:
	if _next_wave_ptr >= _get_effective_max_waves():
		return
	var w: Dictionary = waves[_next_wave_ptr]
	current_wave_index = int(w.get("wave_index", _next_wave_ptr + 1))
	_next_wave_ptr += 1
	in_prep = false
	is_spawning = true
	wave_countdown = 0.0
	_active_spawners.clear()

	var edge_str: String = str(w.get("spawn_edge", "east"))
	var seed_val: int = world.seed_val if world != null else _cached_seed
	var edge_dir: Vector2i = _edge_to_vec(edge_str, current_wave_index, seed_val)

	var groups: Array = w.get("groups", []) as Array
	for g_var: Variant in groups:
		var g: Dictionary = g_var as Dictionary
		var eid: String = str(g.get("enemy_id", ""))
		var cnt: int = int(g.get("count", 0))
		var interval_s: float = maxf(0.05, float(g.get("interval_s", 1.0)))
		if not eid.is_empty() and cnt > 0:
			_active_spawners.append({
				"enemy_id": eid,
				"remaining": cnt,
				"interval_s": interval_s,
				"timer": 0.0,
				"edge_dir": edge_dir,
			})

	if world != null:
		_last_emitted_sec = 0
		world.wave_state_changed.emit(current_wave_index, 0.0, edge_dir)


func _edge_to_vec(edge_str: String, wave_idx: int, seed_val: int) -> Vector2i:
	match edge_str.to_lower():
		"east":
			return Vector2i(1, 0)
		"south":
			return Vector2i(0, 1)
		"west":
			return Vector2i(-1, 0)
		"north":
			return Vector2i(0, -1)
		_:
			var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_val + wave_idx * 7919
			return dirs[rng.randi_range(0, 3)]


func _pick_spawn_position(world: SimWorld, edge_dir: Vector2i, wave_idx: int, enemy_id: String = "", enemy_mgr: RefCounted = null) -> Vector2:
	_spawn_serial += 1
	var w: int = maxi(1, world.grid.width)
	var h: int = maxi(1, world.grid.height)
	var rng := RandomNumberGenerator.new()
	rng.seed = world.seed_val + wave_idx * 1009 + _spawn_serial * 37

	# Prefer living enemy_portal matching enemy domain when portals exist
	var wanted_domain: String = "naval" if enemy_id in ["raider_boat", "dreadnought_ship"] else "ground"
	if enemy_mgr != null and enemy_mgr.has_method("get_living_portals"):
		var portals: Array = enemy_mgr.call("get_living_portals", wanted_domain) as Array
		if not portals.is_empty():
			var chosen_p: Dictionary = portals[rng.randi_range(0, portals.size() - 1)] as Dictionary
			var p_pos: Vector2 = chosen_p.get("position", Vector2.ZERO) as Vector2
			if wanted_domain == "naval":
				var pt := Vector2i(
					clampi(int(floor(p_pos.x / SimWorld.TILE_SIZE)), 0, w - 1),
					clampi(int(floor(p_pos.y / SimWorld.TILE_SIZE)), 0, h - 1)
				)
				var wt: Vector2i = _find_nearest_water_tile(world, pt, 8)
				if wt.x >= 0:
					return Vector2((float(wt.x) + 0.5) * SimWorld.TILE_SIZE, (float(wt.y) + 0.5) * SimWorld.TILE_SIZE)
			return p_pos + Vector2(rng.randf_range(-12.0, 12.0), rng.randf_range(-12.0, 12.0))

	var ff: FlowField = null
	if world.combat_system != null:
		var ff_var: Variant = world.combat_system.get("flow_field")
		if ff_var is FlowField:
			ff = ff_var as FlowField

	var candidates: Array[Vector2i] = []
	var y_lo: int = maxi(0, int(h * 0.25))
	var y_hi: int = mini(h - 1, int(h * 0.75))
	var x_lo: int = maxi(0, int(w * 0.25))
	var x_hi: int = mini(w - 1, int(w * 0.75))

	# 1. Primary [0.25..0.75] edge corridor
	if edge_dir.x > 0:
		for ty: int in range(y_lo, y_hi + 1):
			var t := Vector2i(w - 1, ty)
			if _is_valid_ground_spawn(world, t, ff, false):
				candidates.append(t)
	elif edge_dir.x < 0:
		for ty: int in range(y_lo, y_hi + 1):
			var t := Vector2i(0, ty)
			if _is_valid_ground_spawn(world, t, ff, false):
				candidates.append(t)
	elif edge_dir.y > 0:
		for tx: int in range(x_lo, x_hi + 1):
			var t := Vector2i(tx, h - 1)
			if _is_valid_ground_spawn(world, t, ff, false):
				candidates.append(t)
	else:
		for tx: int in range(x_lo, x_hi + 1):
			var t := Vector2i(tx, 0)
			if _is_valid_ground_spawn(world, t, ff, false):
				candidates.append(t)

	# 2. Full edge fallback
	if candidates.is_empty():
		if edge_dir.x > 0 or edge_dir.x < 0:
			var edge_x: int = (w - 1) if edge_dir.x > 0 else 0
			for ty: int in range(h):
				var t := Vector2i(edge_x, ty)
				if _is_valid_ground_spawn(world, t, ff, false):
					candidates.append(t)
		else:
			var edge_y: int = (h - 1) if edge_dir.y > 0 else 0
			for tx: int in range(w):
				var t := Vector2i(tx, edge_y)
				if _is_valid_ground_spawn(world, t, ff, false):
					candidates.append(t)

	# 3. Inward spiral / ring fallback from edge midpoint
	if candidates.is_empty():
		var max_depth: int = mini(16, maxi(w, h) / 4)
		var mid_x: int = w / 2
		var mid_y: int = h / 2
		for depth: int in range(1, max_depth + 1):
			if edge_dir.x > 0 or edge_dir.x < 0:
				var cx: int = (w - 1 - depth) if edge_dir.x > 0 else depth
				if cx < 0 or cx >= w:
					continue
				for d: int in range(h):
					for sgn: int in ([0] if d == 0 else [1, -1]):
						var cy: int = mid_y + d * sgn
						if cy >= 0 and cy < h:
							var t := Vector2i(cx, cy)
							if _is_valid_ground_spawn(world, t, ff, false):
								candidates.append(t)
			else:
				var cy: int = (h - 1 - depth) if edge_dir.y > 0 else depth
				if cy < 0 or cy >= h:
					continue
				for d: int in range(w):
					for sgn: int in ([0] if d == 0 else [1, -1]):
						var cx: int = mid_x + d * sgn
						if cx >= 0 and cx < w:
							var t := Vector2i(cx, cy)
							if _is_valid_ground_spawn(world, t, ff, false):
								candidates.append(t)
			if not candidates.is_empty():
				break

	# 4. Relax liquid check (still strictly non-rock and finite flow distance)
	if candidates.is_empty():
		if edge_dir.x > 0 or edge_dir.x < 0:
			var edge_x: int = (w - 1) if edge_dir.x > 0 else 0
			for ty: int in range(h):
				var t := Vector2i(edge_x, ty)
				if _is_valid_ground_spawn(world, t, ff, true):
					candidates.append(t)
		else:
			var edge_y: int = (h - 1) if edge_dir.y > 0 else 0
			for tx: int in range(w):
				var t := Vector2i(tx, edge_y)
				if _is_valid_ground_spawn(world, t, ff, true):
					candidates.append(t)

	var chosen := Vector2i.ZERO
	if not candidates.is_empty():
		chosen = candidates[rng.randi_range(0, candidates.size() - 1)]
	else:
		if edge_dir.x > 0:
			chosen = Vector2i(w - 1, rng.randi_range(y_lo, y_hi))
		elif edge_dir.x < 0:
			chosen = Vector2i(0, rng.randi_range(y_lo, y_hi))
		elif edge_dir.y > 0:
			chosen = Vector2i(rng.randi_range(x_lo, x_hi), h - 1)
		else:
			chosen = Vector2i(rng.randi_range(x_lo, x_hi), 0)

	return Vector2((float(chosen.x) + 0.5) * SimWorld.TILE_SIZE, (float(chosen.y) + 0.5) * SimWorld.TILE_SIZE)


func _is_valid_ground_spawn(world: SimWorld, t: Vector2i, ff: FlowField, allow_liquid: bool) -> bool:
	if not world.grid.in_bounds(t):
		return false
	if world.grid.is_rock_wall_tile(t):
		return false
	if not allow_liquid and (world.grid.is_water_tile(t) or world.grid.is_lava_tile(t)):
		return false
	if ff != null and ff.width == world.grid.width and ff.height == world.grid.height:
		if ff.get_distance(t) >= FlowField.INF_DIST * 0.5:
			return false
	return true


func _is_navigable_water_tile(world: SimWorld, t: Vector2i) -> bool:
	if world == null or world.grid == null or not world.grid.in_bounds(t):
		return false
	var g: SimGridMap = world.grid
	if g.is_rock_wall_tile(t):
		return false
	if g.has_method("is_deep_ocean_tile") and bool(g.call("is_deep_ocean_tile", t)):
		return true
	if g.has_method("is_shallow_water_tile") and bool(g.call("is_shallow_water_tile", t)):
		return true
	if g.has_method("is_water_tile") and bool(g.call("is_water_tile", t)):
		return true
	return false


func _find_nearest_water_tile(world: SimWorld, center_tile: Vector2i, max_radius: int = 8) -> Vector2i:
	if _is_navigable_water_tile(world, center_tile):
		return center_tile
	for r: int in range(1, max_radius + 1):
		for dy: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var t := Vector2i(center_tile.x + dx, center_tile.y + dy)
				if _is_navigable_water_tile(world, t):
					return t
	return Vector2i(-1, -1)
