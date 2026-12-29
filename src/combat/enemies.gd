class_name EnemyManager
extends RefCounted

# Manages enemy definitions (data/combat.json), Layer 1/Layer 2 movement,
# path-blocking & outpost targeting, status effects, and enemy attacks.
# 100% headless Typed GDScript.

const ENEMY_PROJECTILE_SPEED_PX: float = 360.0
const MELEE_RANGE_THRESHOLD_TILES: float = 2.0
const BUCKET_SIZE_PX: float = 256.0 # 8 tiles * 32 px

var enemy_defs: Dictionary = {}
var enemies: Array[Dictionary] = []
var _next_enemy_uid: int = 1

var _cached_targets_version: int = -1
var _cached_targets_entity_count: int = -1
var _cached_targets: Array[Dictionary] = []
var _cached_non_wall_targets: Array[Dictionary] = []
var _non_wall_buckets: Dictionary = {} # Vector2i -> Array[Dictionary]


func load_from_combat_data(combat_json: Dictionary) -> void:
	enemy_defs.clear()
	var list: Array = combat_json.get("enemies", []) as Array
	for item_var: Variant in list:
		var item: Dictionary = item_var as Dictionary
		var eid: String = str(item.get("enemy_id", ""))
		if not eid.is_empty():
			enemy_defs[eid] = item


func reset() -> void:
	enemies.clear()
	_next_enemy_uid = 1
	_cached_targets_version = -1
	_cached_targets_entity_count = -1
	_cached_targets.clear()
	_cached_non_wall_targets.clear()
	_non_wall_buckets.clear()


func get_active_count() -> int:
	return enemies.size()


func get_non_portal_active_count() -> int:
	var count: int = 0
	for e: Dictionary in enemies:
		if str(e.get("enemy_id", "")) != "enemy_portal" and float(e.get("hp", 0.0)) > 0.0:
			count += 1
	return count


func get_living_portals(domain_filter: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in enemies:
		if str(e.get("enemy_id", "")) != "enemy_portal" or float(e.get("hp", 0.0)) <= 0.0:
			continue
		if not domain_filter.is_empty():
			var p_dom: String = str(e.get("portal_domain", "ground"))
			if domain_filter == "naval":
				if p_dom != "naval":
					continue
			elif p_dom == "naval":
				continue
		out.append(e)
	return out


func get_portal_status(initial_portal_count: int = 0) -> Dictionary:
	var remaining: int = 0
	var land_rem: int = 0
	var naval_rem: int = 0
	for e: Dictionary in enemies:
		if str(e.get("enemy_id", "")) != "enemy_portal" or float(e.get("hp", 0.0)) <= 0.0:
			continue
		remaining += 1
		if str(e.get("portal_domain", "ground")) == "naval":
			naval_rem += 1
		else:
			land_rem += 1
	var total: int = maxi(initial_portal_count, remaining)
	return {
		"remaining": remaining,
		"total": total,
		"land_remaining": land_rem,
		"naval_remaining": naval_rem,
	}


func get_snapshot() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.resize(enemies.size())
	for i: int in range(enemies.size()):
		var e: Dictionary = enemies[i]
		out[i] = {
			"uid": int(e["uid"]),
			"enemy_id": str(e["enemy_id"]),
			"domain": str(e.get("domain", "ground")),
			"portal_domain": str(e.get("portal_domain", "")),
			"is_stationary": bool(e.get("is_stationary", false)),
			"is_air": int(e["layer"]) == 2,
			"layer": int(e["layer"]),
			"position": e["position"] as Vector2,
			"size_px": float(e["size_px"]),
			"hp": float(e["hp"]),
			"max_hp": float(e["max_hp"]),
			"slow_timer": float(e["slow_timer"]),
		}
	return out


func spawn_enemy(world: SimWorld, enemy_id: String, pos_px: Vector2, portal_domain: String = "") -> int:
	if not enemy_defs.has(enemy_id):
		return -1
	var def: Dictionary = enemy_defs[enemy_id] as Dictionary
	var uid: int = _next_enemy_uid
	_next_enemy_uid += 1

	var layer_val: int = int(def.get("layer", 1))
	var default_domain: String = "ground"
	if enemy_id == "enemy_portal":
		default_domain = "structure"
	elif enemy_id in ["raider_boat", "dreadnought_ship"]:
		default_domain = "naval"
	elif layer_val == 2:
		default_domain = "air"
	var domain_val: String = str(def.get("domain", default_domain))
	var is_stat: bool = bool(def.get("is_stationary", enemy_id == "enemy_portal"))

	var max_hp: float = float(def.get("hp", 75.0))
	enemies.append({
		"uid": uid,
		"enemy_id": enemy_id,
		"layer": layer_val,
		"domain": domain_val,
		"portal_domain": portal_domain,
		"is_stationary": is_stat,
		"destructible": bool(def.get("destructible", true)),
		"position": pos_px,
		"hp": max_hp,
		"max_hp": max_hp,
		"armor": float(def.get("armor", 0.0)),
		"speed_px_s": float(def.get("speed_tiles_per_s", 2.0)) * SimWorld.TILE_SIZE,
		"attack_damage": float(def.get("attack_damage", 10.0)),
		"attack_range_tiles": float(def.get("attack_range_tiles", 1.2)),
		"attack_range_px": float(def.get("attack_range_tiles", 1.2)) * SimWorld.TILE_SIZE,
		"attack_interval_s": 1.0 / maxf(0.05, float(def.get("attack_rate_per_s", 1.0))),
		"attack_cd": 0.0,
		"size_px": float(def.get("size_px", 18.0)),
		"attacks_buildings": bool(def.get("attacks_buildings_in_path", true)),
		"projectile_interceptable": bool(def.get("projectile_interceptable", false)),
		"slow_factor": 0.0,
		"slow_timer": 0.0,
		"burn_dps": float(def.get("burn_dps", 0.0)),
		"burn_timer": 0.0,
		"is_fire": bool(def.get("is_fire", false)) or float(def.get("burn_dps", 0.0)) > 0.0,
		"target_eid": -1,
	})
	return uid


func step(
	world: SimWorld,
	flow_field: FlowField,
	defense_blocks: DefenseBlocks,
	projectile_mgr: ProjectileManager,
	combat_sys: RefCounted,
	dt: float
) -> void:
	if world == null or world.grid == null:
		return

	_ensure_target_cache(world, defense_blocks)

	var gw: int = world.grid.width
	var gh: int = world.grid.height
	var max_x_px: float = float(gw) * SimWorld.TILE_SIZE - 2.0
	var max_y_px: float = float(gh) * SimWorld.TILE_SIZE - 2.0
	var core_rect_px: Rect2 = _get_core_rect_px(world)
	var core_center_px: Vector2 = core_rect_px.get_center()
	var tick_val: int = world.tick_count

	var alive_write: int = 0
	for i: int in range(enemies.size()):
		var e: Dictionary = enemies[i]
		# Tick burn status
		var burn_t: float = float(e["burn_timer"])
		if burn_t > 0.0:
			e["burn_timer"] = maxf(0.0, burn_t - dt)
			e["hp"] = float(e["hp"]) - float(e["burn_dps"]) * dt

		if float(e["hp"]) <= 0.0:
			continue

		# Tick slow status
		var slow_t: float = float(e["slow_timer"])
		if slow_t > 0.0:
			slow_t = maxf(0.0, slow_t - dt)
			e["slow_timer"] = slow_t
			if slow_t <= 0.0:
				e["slow_factor"] = 0.0

		var atk_cd: float = maxf(0.0, float(e["attack_cd"]) - dt)
		e["attack_cd"] = atk_cd

		var pos: Vector2 = e["position"] as Vector2
		var layer: int = int(e["layer"])
		var domain: String = str(e.get("domain", "ground" if layer == 1 else "air"))
		var is_stationary: bool = bool(e.get("is_stationary", false)) or str(e.get("enemy_id", "")) == "enemy_portal"
		if is_stationary:
			if alive_write != i:
				enemies[alive_write] = e
			alive_write += 1
			continue

		var range_px: float = float(e["attack_range_px"])
		var range_tiles: float = float(e["attack_range_tiles"])
		var target_eid: int = int(e["target_eid"])

		# Validate cached building target
		if target_eid != -1:
			if not world.entities.has(target_eid):
				target_eid = -1
			else:
				var trect: Rect2 = _entity_rect_px(world.entities[target_eid] as Dictionary)
				if _dist_point_to_rect(pos, trect) > range_px + 6.0:
					target_eid = -1

		if domain == "naval":
			# --- NAVAL ENEMY (moves ONLY on water tiles toward K10 rigs / coastal buildings / Core coast) ---
			if _dist_point_to_rect(pos, core_rect_px) <= range_px + 4.0:
				target_eid = world.core_entity_id
			elif target_eid == -1 and bool(e["attacks_buildings"]) and ((int(e["uid"]) + tick_val) % 4 == 0):
				target_eid = _find_naval_target_in_range(world, pos, range_px)

			e["target_eid"] = target_eid

			if target_eid != -1 and world.entities.has(target_eid):
				if atk_cd <= 0.0:
					_perform_attack_on_entity(world, e, target_eid, projectile_mgr, combat_sys)
					e["attack_cd"] = float(e["attack_interval_s"])
			elif _try_attack_friendly_unit(e, pos, range_px, layer, atk_cd, combat_sys):
				pass
			else:
				var dest_px: Vector2 = _find_naval_destination(world, pos, core_center_px)
				var delta_n: Vector2 = dest_px - pos
				var dist_n: float = delta_n.length()
				if dist_n > 4.0:
					var slow_mult_n: float = 1.0 - clampf(float(e["slow_factor"]), 0.0, 0.85)
					var step_dist_n: float = minf(dist_n, float(e["speed_px_s"]) * slow_mult_n * dt)
					var dir_n: Vector2 = delta_n / dist_n
					var next_n: Vector2 = Vector2(
						clampf(pos.x + dir_n.x * step_dist_n, 2.0, max_x_px),
						clampf(pos.y + dir_n.y * step_dist_n, 2.0, max_y_px)
					)
					var next_t := Vector2i(
						clampi(int(floor(next_n.x / SimWorld.TILE_SIZE)), 0, gw - 1),
						clampi(int(floor(next_n.y / SimWorld.TILE_SIZE)), 0, gh - 1)
					)
					if _is_navigable_water_tile(world, next_t):
						e["position"] = next_n
					else:
						# Coastal axis slide keeping ship strictly in water
						var try_xn := Vector2(next_n.x, pos.y)
						var try_xt := Vector2i(clampi(int(floor(try_xn.x / SimWorld.TILE_SIZE)), 0, gw - 1), clampi(int(floor(pos.y / SimWorld.TILE_SIZE)), 0, gh - 1))
						var try_yn := Vector2(pos.x, next_n.y)
						var try_yt := Vector2i(clampi(int(floor(pos.x / SimWorld.TILE_SIZE)), 0, gw - 1), clampi(int(floor(try_yn.y / SimWorld.TILE_SIZE)), 0, gh - 1))
						if absf(dir_n.x) > 0.1 and _is_navigable_water_tile(world, try_xt):
							e["position"] = try_xn
						elif absf(dir_n.y) > 0.1 and _is_navigable_water_tile(world, try_yt):
							e["position"] = try_yn
		elif layer == 1:
			# --- LAYER 1 GROUND UNIT ---
			var cur_tile := Vector2i(
				clampi(int(floor(pos.x / SimWorld.TILE_SIZE)), 0, gw - 1),
				clampi(int(floor(pos.y / SimWorld.TILE_SIZE)), 0, gh - 1)
			)
			var flow_dir: Vector2 = flow_field.get_flow_vec(cur_tile)
			if flow_dir.length_squared() < 0.001:
				flow_dir = _recover_zero_flow_dir(world, flow_field, cur_tile, pos, core_center_px, gw, gh)

			# 1. Check Core in attack range
			if _dist_point_to_rect(pos, core_rect_px) <= range_px + 4.0:
				target_eid = world.core_entity_id

			# 2. Check obstacle blocking directly along the flow path within attack range
			if target_eid == -1:
				target_eid = _find_blocking_entity_on_flow(world, flow_field, defense_blocks, cur_tile, pos, range_px, range_tiles)

			# 3. Opportunistic attack on non-wall buildings/mines/turrets in range
			if target_eid == -1 and bool(e["attacks_buildings"]) and ((int(e["uid"]) + tick_val) % 4 == 0):
				target_eid = _find_nearest_non_wall_in_range(pos, range_px)

			e["target_eid"] = target_eid

			if target_eid != -1 and world.entities.has(target_eid):
				# Attack in-range building/wall/core
				if atk_cd <= 0.0:
					_perform_attack_on_entity(world, e, target_eid, projectile_mgr, combat_sys)
					e["attack_cd"] = float(e["attack_interval_s"])
			elif _try_attack_friendly_unit(e, pos, range_px, layer, atk_cd, combat_sys):
				pass
			elif flow_dir.length_squared() >= 0.001:
				# Move along FlowField with rock-wall blocking & axis-sliding
				var slow_mult: float = 1.0 - clampf(float(e["slow_factor"]), 0.0, 0.85)
				var ground_mod: float = 1.0
				if world.has_method("get_ground_move_modifier"):
					ground_mod = float(world.call("get_ground_move_modifier", cur_tile))
				var step_dist: float = float(e["speed_px_s"]) * slow_mult * ground_mod * dt
				var next_pos: Vector2 = pos + flow_dir * step_dist
				next_pos.x = clampf(next_pos.x, 2.0, max_x_px)
				next_pos.y = clampf(next_pos.y, 2.0, max_y_px)

				var next_tile := Vector2i(
					clampi(int(floor(next_pos.x / SimWorld.TILE_SIZE)), 0, gw - 1),
					clampi(int(floor(next_pos.y / SimWorld.TILE_SIZE)), 0, gh - 1)
				)
				var diag_rock_blocked: bool = (
					next_tile.x != cur_tile.x
					and next_tile.y != cur_tile.y
					and (
						world.grid.is_rock_wall_tile(Vector2i(next_tile.x, cur_tile.y))
						or world.grid.is_rock_wall_tile(Vector2i(cur_tile.x, next_tile.y))
					)
				)

				if world.grid.is_rock_wall_tile(next_tile) or diag_rock_blocked:
					var try_x := Vector2(next_pos.x, pos.y)
					var try_y := Vector2(pos.x, next_pos.y)
					var tx_tile := Vector2i(
						clampi(int(floor(try_x.x / SimWorld.TILE_SIZE)), 0, gw - 1),
						cur_tile.y
					)
					var ty_tile := Vector2i(
						cur_tile.x,
						clampi(int(floor(try_y.y / SimWorld.TILE_SIZE)), 0, gh - 1)
					)
					var can_x: bool = absf(try_x.x - pos.x) > 0.001 and not world.grid.is_rock_wall_tile(tx_tile)
					var can_y: bool = absf(try_y.y - pos.y) > 0.001 and not world.grid.is_rock_wall_tile(ty_tile)

					var chosen_pos: Vector2 = pos
					var chosen_tile: Vector2i = cur_tile
					var has_slide: bool = false
					if can_x and can_y:
						if absf(flow_dir.x) >= absf(flow_dir.y):
							chosen_pos = try_x
							chosen_tile = tx_tile
						else:
							chosen_pos = try_y
							chosen_tile = ty_tile
						has_slide = true
					elif can_x:
						chosen_pos = try_x
						chosen_tile = tx_tile
						has_slide = true
					elif can_y:
						chosen_pos = try_y
						chosen_tile = ty_tile
						has_slide = true

					if has_slide:
						_try_step_or_attack_l1(world, e, chosen_pos, chosen_tile, defense_blocks, projectile_mgr, combat_sys, atk_cd)
				else:
					_try_step_or_attack_l1(world, e, next_pos, next_tile, defense_blocks, projectile_mgr, combat_sys, atk_cd)
		else:
			# --- LAYER 2 AIR UNIT (ignores Layer 1 walls) ---
			if _dist_point_to_rect(pos, core_rect_px) <= range_px + 4.0:
				target_eid = world.core_entity_id
			elif target_eid == -1 and bool(e["attacks_buildings"]) and ((int(e["uid"]) + tick_val) % 4 == 0):
				target_eid = _find_nearest_non_wall_in_range(pos, range_px)

			e["target_eid"] = target_eid

			if target_eid != -1 and world.entities.has(target_eid):
				if atk_cd <= 0.0:
					_perform_attack_on_entity(world, e, target_eid, projectile_mgr, combat_sys)
					e["attack_cd"] = float(e["attack_interval_s"])
			elif _try_attack_friendly_unit(e, pos, range_px, layer, atk_cd, combat_sys):
				pass
			else:
				# Fly toward nearest high-value outpost within extended aggro radius or Core
				var dest_px: Vector2 = core_center_px
				var aggro_eid: int = _find_nearest_non_wall_in_range(pos, range_px + 5.0 * SimWorld.TILE_SIZE)
				if aggro_eid != -1 and world.entities.has(aggro_eid):
					dest_px = _entity_rect_px(world.entities[aggro_eid] as Dictionary).get_center()

				var delta: Vector2 = dest_px - pos
				var dist: float = delta.length()
				if dist > 1.0:
					var slow_mult: float = 1.0 - clampf(float(e["slow_factor"]), 0.0, 0.85)
					var step_dist: float = minf(dist, float(e["speed_px_s"]) * slow_mult * dt)
					var next_pos: Vector2 = pos + (delta / dist) * step_dist
					next_pos.x = clampf(next_pos.x, 2.0, max_x_px)
					next_pos.y = clampf(next_pos.y, 2.0, max_y_px)
					e["position"] = next_pos

		if alive_write != i:
			enemies[alive_write] = e
		alive_write += 1

	if alive_write < enemies.size():
		enemies.resize(alive_write)


func _ensure_target_cache(world: SimWorld, defense_blocks: DefenseBlocks) -> void:
	var ver: int = world.grid.grid_obstacle_version
	var ent_count: int = world.entities.size()
	if ver == _cached_targets_version and ent_count == _cached_targets_entity_count:
		return
	_cached_targets_version = ver
	_cached_targets_entity_count = ent_count
	_cached_targets.clear()
	_cached_non_wall_targets.clear()
	_non_wall_buckets.clear()

	for eid_var: Variant in world.entities.keys():
		var eid: int = int(eid_var)
		var ent: Dictionary = world.entities[eid] as Dictionary
		if int(ent.get("layer", 1)) != SimWorld.Layer.LAYER_GROUND:
			continue
		var bid: String = str(ent.get("building_id", ""))
		if defense_blocks.is_passable_by_enemy(bid):
			continue
		var rect_px: Rect2 = _entity_rect_px(ent)
		var rec: Dictionary = {
			"eid": eid,
			"bid": bid,
			"rect_px": rect_px,
			"center_px": rect_px.get_center(),
			"is_wall": defense_blocks.is_wall_or_gate(bid),
		}
		_cached_targets.append(rec)
		if not bool(rec["is_wall"]):
			_cached_non_wall_targets.append(rec)
			var bx0: int = int(floor(rect_px.position.x / BUCKET_SIZE_PX))
			var bx1: int = int(floor(rect_px.end.x / BUCKET_SIZE_PX))
			var by0: int = int(floor(rect_px.position.y / BUCKET_SIZE_PX))
			var by1: int = int(floor(rect_px.end.y / BUCKET_SIZE_PX))
			for by: int in range(by0, by1 + 1):
				for bx: int in range(bx0, bx1 + 1):
					var key := Vector2i(bx, by)
					if not _non_wall_buckets.has(key):
						_non_wall_buckets[key] = [rec]
					else:
						(_non_wall_buckets[key] as Array).append(rec)


func _find_blocking_entity_on_flow(
	world: SimWorld,
	flow_field: FlowField,
	defense_blocks: DefenseBlocks,
	start_tile: Vector2i,
	pos_px: Vector2,
	range_px: float,
	range_tiles: float
) -> int:
	var max_steps: int = maxi(1, int(ceil(range_tiles)) + 1)
	var cur: Vector2i = start_tile
	for _s: int in range(max_steps):
		var fv: Vector2 = flow_field.get_flow_vec(cur)
		if fv.length_squared() < 0.001:
			break
		var step_x: int = 0
		if fv.x > 0.35:
			step_x = 1
		elif fv.x < -0.35:
			step_x = -1
		var step_y: int = 0
		if fv.y > 0.35:
			step_y = 1
		elif fv.y < -0.35:
			step_y = -1
		var nxt := Vector2i(cur.x + step_x, cur.y + step_y)
		if not world.grid.in_bounds(nxt) or world.grid.is_rock_wall_tile(nxt):
			break
		var eid: int = world.grid.get_entity_at(nxt, SimWorld.Layer.LAYER_GROUND)
		if eid != -1 and world.entities.has(eid):
			var ent: Dictionary = world.entities[eid] as Dictionary
			var bid: String = str(ent.get("building_id", ""))
			if not defense_blocks.is_passable_by_enemy(bid):
				var trect: Rect2 = _entity_rect_px(ent)
				if _dist_point_to_rect(pos_px, trect) <= range_px + 6.0:
					return eid
				return -1
		cur = nxt
	return -1


func _recover_zero_flow_dir(
	world: SimWorld,
	flow_field: FlowField,
	cur_tile: Vector2i,
	pos: Vector2,
	core_center_px: Vector2,
	gw: int,
	gh: int
) -> Vector2:
	var best_nb := Vector2i(-1, -1)
	var best_d: float = FlowField.INF_DIST * 0.5
	for d_vec: Vector2i in FlowField.ALL_DIRS:
		var nb := cur_tile + d_vec
		if not world.grid.in_bounds(nb) or world.grid.is_rock_wall_tile(nb):
			continue
		if d_vec.x != 0 and d_vec.y != 0:
			if (
				world.grid.is_rock_wall_tile(Vector2i(nb.x, cur_tile.y))
				or world.grid.is_rock_wall_tile(Vector2i(cur_tile.x, nb.y))
			):
				continue
		var d: float = flow_field.get_distance(nb)
		if d < best_d:
			best_d = d
			best_nb = nb

	if best_nb.x >= 0:
		var nb_center := (Vector2(best_nb) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE
		var to_nb: Vector2 = nb_center - pos
		if to_nb.length_squared() > 0.001:
			return to_nb.normalized()
		return Vector2(float(best_nb.x - cur_tile.x), float(best_nb.y - cur_tile.y)).normalized()

	var to_core: Vector2 = core_center_px - pos
	if to_core.length_squared() <= 1.0:
		return Vector2.ZERO
	var dir: Vector2 = to_core.normalized()
	var probe_pos: Vector2 = pos + dir * minf(SimWorld.TILE_SIZE * 0.6, to_core.length())
	var probe_tile := Vector2i(
		clampi(int(floor(probe_pos.x / SimWorld.TILE_SIZE)), 0, gw - 1),
		clampi(int(floor(probe_pos.y / SimWorld.TILE_SIZE)), 0, gh - 1)
	)
	if world.grid.is_rock_wall_tile(probe_tile):
		return Vector2.ZERO
	var step_tile := Vector2i(
		clampi(cur_tile.x + int(signf(dir.x)) if absf(dir.x) > 0.25 else cur_tile.x, 0, gw - 1),
		clampi(cur_tile.y + int(signf(dir.y)) if absf(dir.y) > 0.25 else cur_tile.y, 0, gh - 1)
	)
	if world.grid.is_rock_wall_tile(step_tile):
		return Vector2.ZERO
	return dir


func _try_step_or_attack_l1(
	world: SimWorld,
	e: Dictionary,
	candidate_pos: Vector2,
	candidate_tile: Vector2i,
	defense_blocks: DefenseBlocks,
	projectile_mgr: ProjectileManager,
	combat_sys: RefCounted,
	atk_cd: float
) -> void:
	if world.grid.is_rock_wall_tile(candidate_tile):
		return
	var block_eid: int = world.grid.get_entity_at(candidate_tile, SimWorld.Layer.LAYER_GROUND)
	if block_eid != -1 and world.entities.has(block_eid):
		var bent: Dictionary = world.entities[block_eid] as Dictionary
		var bbid: String = str(bent.get("building_id", ""))
		if not defense_blocks.is_passable_by_enemy(bbid):
			e["target_eid"] = block_eid
			if atk_cd <= 0.0:
				_perform_attack_on_entity(world, e, block_eid, projectile_mgr, combat_sys)
				e["attack_cd"] = float(e["attack_interval_s"])
			return
	e["position"] = candidate_pos


func _find_nearest_non_wall_in_range(pos_px: Vector2, range_px: float) -> int:
	if _non_wall_buckets.is_empty():
		return -1
	var search_r: float = range_px + 4.0
	var bx0: int = int(floor((pos_px.x - search_r) / BUCKET_SIZE_PX))
	var bx1: int = int(floor((pos_px.x + search_r) / BUCKET_SIZE_PX))
	var by0: int = int(floor((pos_px.y - search_r) / BUCKET_SIZE_PX))
	var by1: int = int(floor((pos_px.y + search_r) / BUCKET_SIZE_PX))
	var best_eid: int = -1
	var best_dist: float = search_r
	for by: int in range(by0, by1 + 1):
		for bx: int in range(bx0, bx1 + 1):
			var key := Vector2i(bx, by)
			if not _non_wall_buckets.has(key):
				continue
			for rec_var: Variant in (_non_wall_buckets[key] as Array):
				var rec: Dictionary = rec_var as Dictionary
				var rect_px: Rect2 = rec["rect_px"] as Rect2
				var d: float = _dist_point_to_rect(pos_px, rect_px)
				if d <= best_dist:
					best_dist = d
					best_eid = int(rec["eid"])
	return best_eid


func _perform_attack_on_entity(
	world: SimWorld,
	enemy: Dictionary,
	target_eid: int,
	projectile_mgr: ProjectileManager,
	combat_sys: RefCounted
) -> void:
	if not world.entities.has(target_eid):
		return
	var dmg: float = float(enemy["attack_damage"])
	var range_tiles: float = float(enemy["attack_range_tiles"])
	var burn_dps: float = float(enemy.get("burn_dps", 0.0))
	var is_fire: bool = bool(enemy.get("is_fire", false)) or burn_dps > 0.0 or str(enemy.get("ammo_id", "")) in ["crude_oil", "liquid_fuel"]
	if range_tiles <= MELEE_RANGE_THRESHOLD_TILES:
		if combat_sys != null and combat_sys.has_method("damage_entity"):
			combat_sys.call("damage_entity", world, target_eid, dmg, 0.0, false, is_fire)
	else:
		var ent: Dictionary = world.entities[target_eid] as Dictionary
		var target_pos: Vector2 = _entity_rect_px(ent).get_center()
		projectile_mgr.spawn_projectile({
			"is_enemy": true,
			"position": enemy["position"] as Vector2,
			"target_pos": target_pos,
			"target_eid": target_eid,
			"speed_px_s": ENEMY_PROJECTILE_SPEED_PX,
			"damage": dmg,
			"armor_pierce": 0.0,
			"splash_radius_px": 0.0,
			"burn_dps": burn_dps,
			"is_fire": is_fire,
			"interceptable": bool(enemy["projectile_interceptable"]),
			"hp": 25.0,
		})


func _get_core_rect_px(world: SimWorld) -> Rect2:
	return Rect2(
		float(world.core_origin.x) * SimWorld.TILE_SIZE,
		float(world.core_origin.y) * SimWorld.TILE_SIZE,
		float(world.core_size.x) * SimWorld.TILE_SIZE,
		float(world.core_size.y) * SimWorld.TILE_SIZE
	)


func _entity_rect_px(ent: Dictionary) -> Rect2:
	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var size: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
	return Rect2(
		float(origin.x) * SimWorld.TILE_SIZE,
		float(origin.y) * SimWorld.TILE_SIZE,
		float(size.x) * SimWorld.TILE_SIZE,
		float(size.y) * SimWorld.TILE_SIZE
	)


func _try_attack_friendly_unit(
	enemy: Dictionary,
	pos_px: Vector2,
	range_px: float,
	enemy_layer: int,
	atk_cd: float,
	combat_sys: RefCounted
) -> bool:
	if combat_sys == null:
		return false
	var units_var: Variant = combat_sys.get("units")
	if not (units_var is Dictionary):
		return false
	var units_dict: Dictionary = units_var as Dictionary
	if units_dict.is_empty():
		return false

	var best_u: Dictionary = {}
	var best_dist_sq: float = (range_px + 8.0) * (range_px + 8.0)
	for u_var: Variant in units_dict.values():
		var u: Dictionary = u_var as Dictionary
		if float(u.get("hp", 0.0)) <= 0.0:
			continue
		# Ground-only melee enemies cannot hit Layer 2 air drones unless ranged (> 2 tiles)
		if enemy_layer == 1 and int(u.get("layer", 1)) == 2 and float(enemy["attack_range_tiles"]) <= MELEE_RANGE_THRESHOLD_TILES:
			continue
		var upos: Vector2 = u.get("position", Vector2.ZERO) as Vector2
		var d_sq: float = pos_px.distance_squared_to(upos)
		if d_sq <= best_dist_sq:
			best_dist_sq = d_sq
			best_u = u

	if best_u.is_empty():
		return false

	if atk_cd <= 0.0:
		var dmg: float = float(enemy["attack_damage"])
		var u_armor: float = float(best_u.get("armor", 0.0))
		var actual: float = maxf(1.0, dmg - u_armor)
		best_u["hp"] = float(best_u.get("hp", 0.0)) - actual
		enemy["attack_cd"] = float(enemy["attack_interval_s"])
	return true


func _dist_point_to_rect(p: Vector2, r: Rect2) -> float:
	var cx: float = clampf(p.x, r.position.x, r.end.x)
	var cy: float = clampf(p.y, r.position.y, r.end.y)
	return p.distance_to(Vector2(cx, cy))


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


func _find_naval_target_in_range(world: SimWorld, pos_px: Vector2, range_px: float) -> int:
	# Prioritize offshore rigs (K10) inside range, then any non-wall building in range
	var best_eid: int = -1
	var best_dist: float = range_px + 4.0
	for rec: Dictionary in _cached_non_wall_targets:
		var bid: String = str(rec.get("bid", ""))
		var rect_px: Rect2 = rec["rect_px"] as Rect2
		var d: float = _dist_point_to_rect(pos_px, rect_px)
		if d <= best_dist:
			if bid == "K10":
				return int(rec["eid"])
			best_dist = d
			best_eid = int(rec["eid"])
	if best_eid != -1:
		return best_eid
	return _find_nearest_non_wall_in_range(pos_px, range_px)


func _find_naval_destination(world: SimWorld, pos_px: Vector2, core_center_px: Vector2) -> Vector2:
	# Seek nearest offshore rig (K10) first, else nearest coastal building, else Core direction
	var best_k10: Vector2 = Vector2.INF
	var best_k10_d: float = INF
	var best_coast: Vector2 = Vector2.INF
	var best_coast_d: float = INF
	for rec: Dictionary in _cached_non_wall_targets:
		var c: Vector2 = rec["center_px"] as Vector2
		var d: float = pos_px.distance_squared_to(c)
		if str(rec.get("bid", "")) == "K10":
			if d < best_k10_d:
				best_k10_d = d
				best_k10 = c
		elif d < best_coast_d:
			best_coast_d = d
			best_coast = c
	if best_k10 != Vector2.INF:
		return best_k10
	if best_coast != Vector2.INF and best_coast_d <= core_center_px.distance_squared_to(pos_px):
		return best_coast
	return core_center_px
