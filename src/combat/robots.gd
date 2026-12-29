class_name RobotManager
extends RefCounted

# Manages all friendly support & combat robots/drones (R1-R7) and RTS commands.
# 100% headless Typed GDScript.

const MINE_HARVEST_ORDER: Array[String] = [
	"iron_ore", "copper_ore", "coal", "stone", "clay", "sand", "tin_ore", "lead_ore", "wood"
]

var unit_defs: Dictionary = {}
var units: Dictionary = {} # unit_id (int) -> Dictionary
var _next_unit_id: int = 1

var _astar: AStarGrid2D = AStarGrid2D.new()
var _astar_obstacle_version: int = -1
var _astar_width: int = 0
var _astar_height: int = 0
var _unit_path_cache: Dictionary = {} # unit_id (int) -> { path, idx, target_tile, ver }


func load_from_robots_json(robots_json: Dictionary) -> void:
	unit_defs.clear()
	for u_var: Variant in (robots_json.get("units", []) as Array):
		var u: Dictionary = u_var as Dictionary
		var uid: String = str(u.get("unit_id", ""))
		if not uid.is_empty():
			var norm_u: Dictionary = u.duplicate(true)
			var norm_layers: Array[int] = []
			for l_var: Variant in (norm_u.get("target_layers", [1]) as Array):
				norm_layers.append(int(l_var))
			norm_u["target_layers"] = norm_layers
			unit_defs[uid] = norm_u


func reset() -> void:
	units.clear()
	_next_unit_id = 1
	_astar_obstacle_version = -1
	_astar_width = 0
	_astar_height = 0
	_unit_path_cache.clear()


func get_unit_count() -> int:
	return units.size()


func spawn_unit(world: SimWorld, unit_id_str: String, pos_px: Vector2, stations: RobotStations = null) -> int:
	if not unit_defs.has(unit_id_str):
		return -1
	var udef: Dictionary = unit_defs[unit_id_str] as Dictionary
	var uid: int = _next_unit_id
	_next_unit_id += 1

	var rally_pos: Vector2 = pos_px
	if stations != null and world != null:
		rally_pos = stations.get_nearest_rally_point(world, pos_px)

	var max_hp: float = float(udef.get("hp", 100.0))
	var bat_max: float = float(udef.get("battery_max", 100.0))
	var range_tiles: float = float(udef.get("range_tiles", 0.0))
	var fire_rate: float = float(udef.get("fire_rate_per_s", 1.0))
	var layer_val: int = int(udef.get("layer", 1))
	var default_domain: String = "naval" if unit_id_str in ["ship_patrol", "ship_destroyer"] else ("air" if layer_val == 2 else "ground")
	var domain_val: String = str(udef.get("domain", default_domain))

	if domain_val == "naval":
		rally_pos = pos_px

	units[uid] = {
		"unit_id": uid,
		"unit_id_str": unit_id_str,
		"role": str(udef.get("role", "combat_ground")),
		"domain": domain_val,
		"layer": layer_val,
		"position": pos_px,
		"hp": max_hp,
		"max_hp": max_hp,
		"armor": float(udef.get("armor", 0.0)),
		"speed_px_s": float(udef.get("speed_tiles_per_s", 2.4)) * SimWorld.TILE_SIZE,
		"affected_by_gravel": bool(udef.get("affected_by_gravel", false)),
		"gravel_speed_mult": float(udef.get("gravel_speed_mult", 1.0)),
		"can_carry_packaged_fluids": bool(udef.get("can_carry_packaged_fluids", false)),
		"damage": float(udef.get("damage", 0.0)),
		"armor_pierce": float(udef.get("armor_pierce", 0.0)),
		"range_tiles": range_tiles,
		"range_px": range_tiles * SimWorld.TILE_SIZE,
		"fire_interval_s": 1.0 / maxf(0.05, fire_rate),
		"splash_radius_px": float(udef.get("splash_radius_tiles", 0.0)) * SimWorld.TILE_SIZE,
		"target_layers": (udef.get("target_layers", [1]) as Array).duplicate(),
		"mine_rate_per_s": float(udef.get("mine_rate_per_s", 0.9)),
		"repair_hp_per_s": float(udef.get("repair_hp_per_s", 14.0)),
		"build_speed_mult": float(udef.get("build_speed_mult", 1.0)),
		"carry_capacity": int(udef.get("carry_capacity", 8)),
		"battery": bat_max,
		"battery_max": bat_max,
		"battery_drain_per_s": float(udef.get("battery_drain_per_s", 0.8)),
		"size_px": float(udef.get("size_px", 20.0)),
		"cmd_type": "rally_default",
		"target_pos": rally_pos,
		"target_entity_id": -1,
		"attack_cd": 0.0,
		"carry_res": "",
		"carry_amt": 0,
		"mine_tile": Vector2i(-1, -1),
		"mine_acc": 0.0,
		"build_timer": 0.0,
		"returning_to_charge": false,
	}
	return uid


func upgrade_unit(unit_id: int, new_unit_id_str: String) -> bool:
	if not units.has(unit_id) or not unit_defs.has(new_unit_id_str):
		return false
	var u: Dictionary = units[unit_id] as Dictionary
	var udef: Dictionary = unit_defs[new_unit_id_str] as Dictionary
	var max_hp: float = float(udef.get("hp", 1000.0))
	var bat_max: float = float(udef.get("battery_max", 280.0))
	var range_tiles: float = float(udef.get("range_tiles", 9.0))
	var fire_rate: float = float(udef.get("fire_rate_per_s", 1.0))

	u["unit_id_str"] = new_unit_id_str
	u["role"] = str(udef.get("role", u["role"]))
	u["layer"] = int(udef.get("layer", u["layer"]))
	u["domain"] = str(udef.get("domain", u.get("domain", "naval" if new_unit_id_str in ["ship_patrol", "ship_destroyer"] else ("air" if int(u["layer"]) == 2 else "ground"))))
	u["can_carry_packaged_fluids"] = bool(udef.get("can_carry_packaged_fluids", u.get("can_carry_packaged_fluids", false)))
	u["hp"] = max_hp
	u["max_hp"] = max_hp
	u["armor"] = float(udef.get("armor", 8.0))
	u["speed_px_s"] = float(udef.get("speed_tiles_per_s", 2.0)) * SimWorld.TILE_SIZE
	u["affected_by_gravel"] = bool(udef.get("affected_by_gravel", false))
	u["gravel_speed_mult"] = float(udef.get("gravel_speed_mult", 1.0))
	u["damage"] = float(udef.get("damage", 100.0))
	u["armor_pierce"] = float(udef.get("armor_pierce", 10.0))
	u["range_tiles"] = range_tiles
	u["range_px"] = range_tiles * SimWorld.TILE_SIZE
	u["fire_interval_s"] = 1.0 / maxf(0.05, fire_rate)
	u["splash_radius_px"] = float(udef.get("splash_radius_tiles", 0.0)) * SimWorld.TILE_SIZE
	u["target_layers"] = (udef.get("target_layers", [1, 2]) as Array).duplicate()
	u["battery_max"] = bat_max
	u["battery"] = bat_max
	u["battery_drain_per_s"] = float(udef.get("battery_drain_per_s", 1.5))
	u["size_px"] = float(udef.get("size_px", 40.0))
	return true


func select_units_in_rect(world_rect: Rect2) -> Array[int]:
	var selected: Array[int] = []
	for uid_var: Variant in units.keys():
		var uid: int = int(uid_var)
		var u: Dictionary = units[uid] as Dictionary
		if float(u.get("hp", 0.0)) <= 0.0:
			continue
		var pos: Vector2 = u.get("position", Vector2.ZERO) as Vector2
		if world_rect.has_point(pos):
			selected.append(uid)
	return selected


func issue_rts_command(unit_ids: Array[int], cmd_type: String, target_pos: Vector2, target_entity_id: int = -1) -> void:
	for uid: int in unit_ids:
		if not units.has(uid):
			continue
		var u: Dictionary = units[uid] as Dictionary
		u["cmd_type"] = cmd_type
		u["target_pos"] = target_pos
		u["target_entity_id"] = target_entity_id
		u["returning_to_charge"] = false
		_unit_path_cache.erase(uid)


func get_snapshot() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for uid_var: Variant in units.keys():
		var u: Dictionary = units[uid_var] as Dictionary
		var pos: Vector2 = u.get("position", Vector2.ZERO) as Vector2
		var layer_val: int = int(u.get("layer", 1))
		out.append({
			"unit_id": int(uid_var),
			"unit_id_str": str(u.get("unit_id_str", "")),
			"type_id": str(u.get("unit_id_str", "")),
			"role": str(u.get("role", "")),
			"domain": str(u.get("domain", "ground")),
			"layer": layer_val,
			"is_air": layer_val == 2,
			"pos": pos,
			"position": pos,
			"hp": float(u.get("hp", 0.0)),
			"max_hp": float(u.get("max_hp", 100.0)),
			"battery": float(u.get("battery", 0.0)),
			"battery_max": float(u.get("battery_max", 100.0)),
			"cmd_type": str(u.get("cmd_type", "rally_default")),
			"target_pos": u.get("target_pos", pos) as Vector2,
			"selected_ring": false,
			"size_px": float(u.get("size_px", 20.0)),
		})
	return out


func step_tick(
	world: SimWorld,
	stations: RobotStations,
	enemy_mgr: EnemyManager,
	projectile_mgr: ProjectileManager,
	defense_blocks: DefenseBlocks,
	dt: float
) -> void:
	if world == null or world.grid == null:
		return

	var dead_uids: Array[int] = []
	for uid_var: Variant in units.keys():
		var uid: int = int(uid_var)
		var u: Dictionary = units[uid] as Dictionary
		if float(u.get("hp", 0.0)) <= 0.0:
			dead_uids.append(uid)
			continue

		u["attack_cd"] = maxf(0.0, float(u.get("attack_cd", 0.0)) - dt)

		# Battery check & auto-return to R2/R5 when low
		var bat: float = float(u.get("battery", 0.0))
		var bat_max: float = maxf(1.0, float(u.get("battery_max", 100.0)))
		var returning: bool = bool(u.get("returning_to_charge", false))
		if bat <= bat_max * 0.15 and stations != null:
			var st_info: Dictionary = stations.get_nearest_service_station(world, u["position"] as Vector2)
			if not st_info.is_empty():
				returning = true
				u["returning_to_charge"] = true
		elif returning and bat >= bat_max * 0.85:
			returning = false
			u["returning_to_charge"] = false

		if returning and stations != null:
			var st_info: Dictionary = stations.get_nearest_service_station(world, u["position"] as Vector2)
			if not st_info.is_empty():
				var st_pos: Vector2 = st_info["pos"] as Vector2
				_move_unit_toward(world, u, st_pos, defense_blocks, dt)
				continue

		var role: String = str(u.get("role", "combat_ground"))
		var cmd: String = str(u.get("cmd_type", "rally_default"))

		if role == "support_miner" and not (cmd in ["move", "hold"]):
			_step_support_miner(world, stations, u, dt)
		elif role == "support_builder" and not (cmd in ["move", "hold"]):
			_step_support_builder(world, stations, u, dt)
		elif role == "logistics_air" and not (cmd in ["move", "hold"]):
			_step_logistics_cargo(world, stations, u, dt)
		else:
			_step_combat_or_rts_unit(world, stations, u, enemy_mgr, projectile_mgr, defense_blocks, dt)

	for uid: int in dead_uids:
		units.erase(uid)
		_unit_path_cache.erase(uid)


func _step_support_miner(world: SimWorld, stations: RobotStations, u: Dictionary, dt: float) -> void:
	var pos: Vector2 = u["position"] as Vector2
	var carry_amt: int = int(u.get("carry_amt", 0))
	var carry_cap: int = int(u.get("carry_capacity", 8))
	var carry_res: String = str(u.get("carry_res", ""))

	# Deliver to C1 Core when full
	if carry_amt >= carry_cap and not carry_res.is_empty():
		var core_center := Vector2(
			(float(world.core_origin.x) + float(world.core_size.x) * 0.5) * SimWorld.TILE_SIZE,
			(float(world.core_origin.y) + float(world.core_size.y) * 0.5) * SimWorld.TILE_SIZE
		)
		if pos.distance_to(core_center) <= 3.5 * SimWorld.TILE_SIZE:
			var inserted: int = world.core_try_insert(carry_res, carry_amt)
			u["carry_amt"] = carry_amt - inserted
			if int(u["carry_amt"]) <= 0:
				u["carry_res"] = ""
		else:
			_move_unit_toward(world, u, core_center, null, dt)
			_drain_battery(u, dt)
		return

	# Find or validate deposit tile
	var mine_tile: Vector2i = u.get("mine_tile", Vector2i(-1, -1)) as Vector2i
	if not world.grid.in_bounds(mine_tile) or world.grid.get_deposit(mine_tile).is_empty():
		mine_tile = _find_nearest_solid_deposit(world, pos)
		u["mine_tile"] = mine_tile

	if not world.grid.in_bounds(mine_tile):
		# Idle: return to R2 rally point
		if stations != null:
			_move_unit_toward(world, u, stations.get_nearest_rally_point(world, pos), null, dt)
		return

	var dep_px := Vector2((float(mine_tile.x) + 0.5) * SimWorld.TILE_SIZE, (float(mine_tile.y) + 0.5) * SimWorld.TILE_SIZE)
	if pos.distance_to(dep_px) > 1.5 * SimWorld.TILE_SIZE:
		_move_unit_toward(world, u, dep_px, null, dt)
		_drain_battery(u, dt)
		return

	# Mine deposit
	var dep_res: String = world.grid.get_deposit(mine_tile)
	if carry_res.is_empty():
		carry_res = dep_res
		u["carry_res"] = carry_res
	elif carry_res != dep_res:
		# Deliver existing cargo first if switching ore
		u["carry_amt"] = carry_cap
		return

	var acc: float = float(u.get("mine_acc", 0.0)) + float(u.get("mine_rate_per_s", 0.9)) * dt
	while acc >= 1.0 and int(u["carry_amt"]) < carry_cap:
		acc -= 1.0
		u["carry_amt"] = int(u["carry_amt"]) + 1
	u["mine_acc"] = acc
	_drain_battery(u, dt)


func _step_support_builder(world: SimWorld, stations: RobotStations, u: Dictionary, dt: float) -> void:
	var pos: Vector2 = u["position"] as Vector2

	# Priority 1: Repair nearest damaged friendly building
	var damaged_eid: int = _find_nearest_damaged_building(world, pos)
	if damaged_eid != -1:
		var ent: Dictionary = world.entities[damaged_eid] as Dictionary
		var target_px: Vector2 = _entity_center_px(ent)
		if pos.distance_to(target_px) > 2.5 * SimWorld.TILE_SIZE:
			_move_unit_toward(world, u, target_px, null, dt)
			_drain_battery(u, dt)
		else:
			var max_hp: float = float(ent.get("max_hp", 100.0))
			var cur_hp: float = float(ent.get("hp", max_hp))
			ent["hp"] = minf(max_hp, cur_hp + float(u.get("repair_hp_per_s", 14.0)) * dt)
			_drain_battery(u, dt)
		return

	# Priority 2: Assist build_queue if PlayerDrone has queued plans
	if world.drone != null and not world.drone.build_queue.is_empty():
		var plan: Dictionary = world.drone.build_queue[0]
		var target_tile: Vector2i = plan.get("origin", plan.get("tile", Vector2i(-1, -1))) as Vector2i
		var plan_size: Vector2i = plan.get("size", Vector2i.ONE) as Vector2i
		if world.grid.in_bounds(target_tile):
			var target_px: Vector2 = (Vector2(target_tile) + Vector2(plan_size) * 0.5) * SimWorld.TILE_SIZE
			if pos.distance_to(target_px) > 3.0 * SimWorld.TILE_SIZE:
				_move_unit_toward(world, u, target_px, null, dt)
				_drain_battery(u, dt)
			else:
				var action: String = str(plan.get("action", ""))
				var total_t: float = maxf(0.01, float(plan.get("total_time_s", 0.25)))
				var prog: float = float(plan.get("progress", 0.0)) + dt * float(u.get("build_speed_mult", 1.25))
				plan["progress"] = prog
				if prog >= total_t:
					world.drone.build_queue.remove_at(0)
					if action == "build":
						world._commit_prepaid_build_plan(plan)
					elif action == "deconstruct":
						var d_tile: Vector2i = plan.get("tile", target_tile) as Vector2i
						var d_layer: int = int(plan.get("layer", SimWorld.Layer.LAYER_GROUND))
						var target_eid: int = world.grid.get_entity_at(d_tile, d_layer)
						if target_eid != -1 and target_eid != world.core_entity_id:
							world.execute_deconstruct_plan(d_tile, d_layer)
					u["build_timer"] = 0.0
				_drain_battery(u, dt)
			return

	# Idle: return to nearest R2 rally point
	if stations != null:
		var rp: Vector2 = stations.get_nearest_rally_point(world, pos)
		if pos.distance_to(rp) > 1.5 * SimWorld.TILE_SIZE:
			_move_unit_toward(world, u, rp, null, dt)


func _step_logistics_cargo(world: SimWorld, stations: RobotStations, u: Dictionary, dt: float) -> void:
	var pos: Vector2 = u["position"] as Vector2
	var carry_amt: int = int(u.get("carry_amt", 0))
	var carry_cap: int = int(u.get("carry_capacity", 40))
	var carry_res: String = str(u.get("carry_res", ""))
	var allow_fluids: bool = bool(u.get("can_carry_packaged_fluids", false))
	var core_center := Vector2(
		(float(world.core_origin.x) + float(world.core_size.x) * 0.5) * SimWorld.TILE_SIZE,
		(float(world.core_origin.y) + float(world.core_size.y) * 0.5) * SimWorld.TILE_SIZE
	)

	# Leg 2 of 2-way loop: fly back to C1 Core and unload cargo
	if carry_amt > 0 and not carry_res.is_empty():
		if pos.distance_to(core_center) <= 3.5 * SimWorld.TILE_SIZE:
			var inserted: int = world.core_try_insert(carry_res, carry_amt)
			u["carry_amt"] = carry_amt - inserted
			if int(u["carry_amt"]) <= 0:
				u["carry_res"] = ""
		else:
			_move_unit_toward(world, u, core_center, null, dt)
			_drain_battery(u, dt)
		return

	# Leg 1 of 2-way loop: find distant mine/storage (K1/K2/K4/K5/K9/K10/V2/V14) with solids or packaged fluids
	var src_eid: int = -1
	var best_score: float = INF
	for eid_var: Variant in world.entities.keys():
		var eid: int = int(eid_var)
		var ent: Dictionary = world.entities[eid] as Dictionary
		var bid: String = str(ent.get("building_id", ""))
		if not (bid in ["K1", "K2", "K4", "K5", "K9", "K10", "V2", "V14"]):
			continue
		var c: Vector2 = _entity_center_px(ent)
		var is_storage_bldg: bool = bid in ["V2", "V14"]
		var min_core_dist: float = (12.0 if is_storage_bldg else 18.0) * SimWorld.TILE_SIZE
		if c.distance_to(core_center) < min_core_dist:
			continue
		var buf: Dictionary = ent.get("storage", ent.get("output_buffer", {})) as Dictionary
		var has_cargo: bool = false
		for k_var: Variant in buf.keys():
			var k: String = str(k_var)
			var is_fl: bool = SimPorts.is_resource_fluid(world, k)
			if (not is_fl or allow_fluids) and float(buf[k_var]) >= 1.0:
				has_cargo = true
				break
		if has_cargo:
			# Slight preference for V2/V14 logistics hubs
			var d: float = pos.distance_to(c) * (0.8 if is_storage_bldg else 1.0)
			if d < best_score:
				best_score = d
				src_eid = eid

	if src_eid != -1:
		var ent: Dictionary = world.entities[src_eid] as Dictionary
		var c: Vector2 = _entity_center_px(ent)
		if pos.distance_to(c) > 2.5 * SimWorld.TILE_SIZE:
			_move_unit_toward(world, u, c, null, dt)
			_drain_battery(u, dt)
		else:
			var is_storage: bool = ent.has("storage")
			var buf: Dictionary = (ent["storage"] if is_storage else ent.get("output_buffer", {})) as Dictionary
			for k_var: Variant in buf.keys():
				var k: String = str(k_var)
				var is_fl: bool = SimPorts.is_resource_fluid(world, k)
				var avail_i: int = int(floor(float(buf[k_var])))
				if (not is_fl or allow_fluids) and avail_i >= 1:
					var take: int = mini(carry_cap, avail_i)
					u["carry_res"] = k
					u["carry_amt"] = take
					var rem: float = float(buf[k_var]) - float(take)
					if rem <= 0.001:
						buf.erase(k)
					else:
						buf[k] = rem if is_fl else int(round(rem))
					if is_storage:
						ent["storage"] = buf
						ent["storage_total"] = maxi(0, int(ent.get("storage_total", take)) - take)
					else:
						ent["output_buffer"] = buf
					break
		return

	# Fallback to solid-deposit mining when no distant storage/mine needs hauling
	_step_support_miner(world, stations, u, dt)


func _step_combat_or_rts_unit(
	world: SimWorld,
	stations: RobotStations,
	u: Dictionary,
	enemy_mgr: EnemyManager,
	projectile_mgr: ProjectileManager,
	defense_blocks: DefenseBlocks,
	dt: float
) -> void:
	var pos: Vector2 = u["position"] as Vector2
	var cmd: String = str(u.get("cmd_type", "rally_default"))
	var target_pos: Vector2 = u.get("target_pos", pos) as Vector2
	var range_px: float = float(u.get("range_px", 0.0))
	var target_layers: Array = u.get("target_layers", [1]) as Array
	var can_fight: bool = float(u.get("damage", 0.0)) > 0.0 and enemy_mgr != null

	var unit_domain: String = str(u.get("domain", "ground"))
	if cmd == "rally_default" and stations != null and unit_domain != "naval":
		target_pos = stations.get_nearest_rally_point(world, pos)
		u["target_pos"] = target_pos

	# 1. Explicit "hold" command: stay put, fire at enemies inside range_px
	if cmd == "hold":
		if can_fight:
			var enemy: Dictionary = _find_nearest_enemy(enemy_mgr.enemies, pos, range_px, target_layers)
			if not enemy.is_empty():
				_fire_unit_weapon(u, enemy, projectile_mgr)
		return

	# 2. Explicit "move" command: move to target_pos without stopping; fire only if arrived
	if cmd == "move":
		if pos.distance_to(target_pos) > 14.0:
			_move_unit_toward(world, u, target_pos, defense_blocks, dt)
			_drain_battery(u, dt)
		elif can_fight:
			var enemy: Dictionary = _find_nearest_enemy(enemy_mgr.enemies, pos, range_px, target_layers)
			if not enemy.is_empty():
				_fire_unit_weapon(u, enemy, projectile_mgr)
		return

	# 3. Explicit "attack_target" command: pursue specific enemy uid
	if cmd == "attack_target":
		var tgt_uid: int = int(u.get("target_entity_id", -1))
		var target_enemy: Dictionary = _find_enemy_by_uid(enemy_mgr.enemies, tgt_uid) if (can_fight and tgt_uid != -1) else {}
		if not target_enemy.is_empty():
			var epos: Vector2 = target_enemy["position"] as Vector2
			u["target_pos"] = epos
			if pos.distance_to(epos) <= range_px:
				_fire_unit_weapon(u, target_enemy, projectile_mgr)
			else:
				_move_unit_toward(world, u, epos, defense_blocks, dt)
				_drain_battery(u, dt)
			return
		else:
			# Target died -> fallback to attack_move toward last target_pos
			cmd = "attack_move"
			u["cmd_type"] = "attack_move"

	# 4. "attack_move" or "rally_default": engage enemies in range/aggro, else move to target_pos
	if can_fight:
		var aggro_px: float = range_px + (3.5 * SimWorld.TILE_SIZE if cmd == "rally_default" else 2.0 * SimWorld.TILE_SIZE)
		var enemy: Dictionary = _find_nearest_enemy(enemy_mgr.enemies, pos, aggro_px, target_layers)
		if not enemy.is_empty():
			var epos: Vector2 = enemy["position"] as Vector2
			if pos.distance_to(epos) <= range_px:
				_fire_unit_weapon(u, enemy, projectile_mgr)
			else:
				_move_unit_toward(world, u, epos, defense_blocks, dt)
				_drain_battery(u, dt)
			return

	if pos.distance_to(target_pos) > 16.0:
		_move_unit_toward(world, u, target_pos, defense_blocks, dt)
		_drain_battery(u, dt)


func _fire_unit_weapon(u: Dictionary, enemy: Dictionary, projectile_mgr: ProjectileManager) -> void:
	if float(u.get("attack_cd", 0.0)) > 0.0:
		return
	u["attack_cd"] = float(u.get("fire_interval_s", 0.5))

	var dmg: float = float(u.get("damage", 16.0))
	var pierce: float = float(u.get("armor_pierce", 0.0))
	var range_tiles: float = float(u.get("range_tiles", 1.0))
	var splash_px: float = float(u.get("splash_radius_px", 0.0))

	if range_tiles <= 2.5 and splash_px <= 0.0 or projectile_mgr == null:
		var e_armor: float = float(enemy.get("armor", 0.0))
		var actual: float = maxf(1.0, dmg - maxf(0.0, e_armor - pierce))
		enemy["hp"] = float(enemy.get("hp", 0.0)) - actual
	else:
		var t_layers: Array = u.get("target_layers", [1]) as Array
		var layer_filter: int = int(t_layers[0]) if t_layers.size() == 1 else 0
		projectile_mgr.spawn_projectile({
			"is_enemy": false,
			"target_layer": layer_filter,
			"position": u["position"] as Vector2,
			"target_pos": enemy["position"] as Vector2,
			"target_enemy_uid": int(enemy["uid"]),
			"speed_px_s": 620.0,
			"damage": dmg,
			"armor_pierce": pierce,
			"splash_radius_px": splash_px,
		})


func _sync_astar(world: SimWorld, defense_blocks: DefenseBlocks) -> void:
	var g: SimGridMap = world.grid
	var w: int = g.width
	var h: int = g.height
	if _astar_obstacle_version == g.grid_obstacle_version and _astar_width == w and _astar_height == h:
		return

	_astar_obstacle_version = g.grid_obstacle_version
	_astar_width = w
	_astar_height = h
	_astar.region = Rect2i(0, 0, w, h)
	_astar.cell_size = Vector2(SimWorld.TILE_SIZE, SimWorld.TILE_SIZE)
	_astar.offset = Vector2(SimWorld.TILE_SIZE * 0.5, SimWorld.TILE_SIZE * 0.5)
	_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	_astar.update()

	var entity_solid_cache: Dictionary = {}
	for y: int in range(h):
		for x: int in range(w):
			var t := Vector2i(x, y)
			if g.is_rock_wall_tile(t):
				_astar.set_point_solid(t, true)
				continue
			var eid: int = g.get_entity_at(t, SimWorld.Layer.LAYER_GROUND)
			if eid != -1:
				var is_solid: bool = false
				if entity_solid_cache.has(eid):
					is_solid = bool(entity_solid_cache[eid])
				else:
					if world.entities.has(eid):
						var ent: Dictionary = world.entities[eid] as Dictionary
						var bid: String = str(ent.get("building_id", ""))
						if defense_blocks != null:
							is_solid = not defense_blocks.is_passable_by_friendly_ground(bid)
						else:
							is_solid = not (bid in ["T3", "T4a", "T4b"])
					entity_solid_cache[eid] = is_solid
				if is_solid:
					_astar.set_point_solid(t, true)


func _move_unit_toward(
	world: SimWorld,
	u: Dictionary,
	target_px: Vector2,
	defense_blocks: DefenseBlocks,
	dt: float
) -> void:
	var pos: Vector2 = u["position"] as Vector2
	var delta: Vector2 = target_px - pos
	var dist: float = delta.length()
	if dist <= 0.5:
		return

	var speed: float = float(u.get("speed_px_s", 76.0))
	if float(u.get("battery", 0.0)) <= 0.0:
		speed *= 0.40

	var gw: int = world.grid.width
	var gh: int = world.grid.height
	var cur_tile := Vector2i(
		clampi(int(floor(pos.x / SimWorld.TILE_SIZE)), 0, gw - 1),
		clampi(int(floor(pos.y / SimWorld.TILE_SIZE)), 0, gh - 1)
	)

	# Layer 2 air units fly freely over all ground obstacles and rock walls
	if int(u.get("layer", 1)) == 2:
		var step_dist_air: float = minf(dist, speed * dt)
		var next_pos_air: Vector2 = pos + (delta / dist) * step_dist_air
		next_pos_air.x = clampf(next_pos_air.x, 4.0, float(gw) * SimWorld.TILE_SIZE - 4.0)
		next_pos_air.y = clampf(next_pos_air.y, 4.0, float(gh) * SimWorld.TILE_SIZE - 4.0)
		u["position"] = next_pos_air
		return

	# Naval units move ONLY on navigable water tiles (coastal slide along land)
	var u_id_str: String = str(u.get("unit_id_str", ""))
	if str(u.get("domain", "ground")) == "naval" or u_id_str in ["ship_patrol", "ship_destroyer"]:
		var step_dist_nav: float = minf(dist, speed * dt)
		var dir_nav: Vector2 = delta / dist
		var next_nav: Vector2 = pos + dir_nav * step_dist_nav
		next_nav.x = clampf(next_nav.x, 4.0, float(gw) * SimWorld.TILE_SIZE - 4.0)
		next_nav.y = clampf(next_nav.y, 4.0, float(gh) * SimWorld.TILE_SIZE - 4.0)
		var nt := Vector2i(
			clampi(int(floor(next_nav.x / SimWorld.TILE_SIZE)), 0, gw - 1),
			clampi(int(floor(next_nav.y / SimWorld.TILE_SIZE)), 0, gh - 1)
		)
		if _is_navigable_water_tile(world, nt):
			u["position"] = next_nav
			return
		var try_xn := Vector2(next_nav.x, pos.y)
		var nxt := Vector2i(clampi(int(floor(try_xn.x / SimWorld.TILE_SIZE)), 0, gw - 1), clampi(int(floor(pos.y / SimWorld.TILE_SIZE)), 0, gh - 1))
		if absf(dir_nav.x) > 0.1 and _is_navigable_water_tile(world, nxt):
			u["position"] = try_xn
			return
		var try_yn := Vector2(pos.x, next_nav.y)
		var nyt := Vector2i(clampi(int(floor(pos.x / SimWorld.TILE_SIZE)), 0, gw - 1), clampi(int(floor(try_yn.y / SimWorld.TILE_SIZE)), 0, gh - 1))
		if absf(dir_nav.y) > 0.1 and _is_navigable_water_tile(world, nyt):
			u["position"] = try_yn
		return

	# Moderate biome ground speed modifier (with gravel road fallback)
	if world.has_method("get_ground_move_modifier"):
		speed *= float(world.call("get_ground_move_modifier", cur_tile))
	elif bool(u.get("affected_by_gravel", false)):
		if _is_tile_gravel(world, cur_tile):
			speed *= float(u.get("gravel_speed_mult", 1.25))

	# Layer 1 ground units route via AStarGrid2D avoiding rock walls & impassable buildings
	var dst_tile := Vector2i(
		clampi(int(floor(target_px.x / SimWorld.TILE_SIZE)), 0, gw - 1),
		clampi(int(floor(target_px.y / SimWorld.TILE_SIZE)), 0, gh - 1)
	)
	var steer_target: Vector2 = target_px

	if cur_tile != dst_tile:
		_sync_astar(world, defense_blocks)
		var uid: int = int(u.get("unit_id", -1))
		var cache_entry: Dictionary = _unit_path_cache.get(uid, {}) as Dictionary
		var cached_ver: int = int(cache_entry.get("ver", -2))
		var cached_dst: Vector2i = cache_entry.get("target_tile", Vector2i(-1, -1)) as Vector2i
		var path: PackedVector2Array = cache_entry.get("path", PackedVector2Array()) as PackedVector2Array
		var path_idx: int = int(cache_entry.get("idx", 0))

		if (
			cached_ver != _astar_obstacle_version
			or cached_dst != dst_tile
			or path.is_empty()
			or path_idx >= path.size()
		):
			var cur_was_solid: bool = _astar.is_point_solid(cur_tile)
			if cur_was_solid:
				_astar.set_point_solid(cur_tile, false)
			path = _astar.get_point_path(cur_tile, dst_tile, true)
			if cur_was_solid:
				_astar.set_point_solid(cur_tile, true)
			path_idx = 1 if path.size() > 1 else 0
			if uid != -1:
				_unit_path_cache[uid] = {
					"path": path,
					"idx": path_idx,
					"target_tile": dst_tile,
					"ver": _astar_obstacle_version,
				}

		if not path.is_empty():
			var reach_thresh: float = maxf(6.0, speed * dt * 1.25)
			while path_idx < path.size() - 1 and pos.distance_to(path[path_idx]) <= reach_thresh:
				path_idx += 1
			if uid != -1 and _unit_path_cache.has(uid):
				(_unit_path_cache[uid] as Dictionary)["idx"] = path_idx
			if path_idx < path.size():
				var wp: Vector2 = path[path_idx]
				if path_idx == path.size() - 1 and not _astar.is_point_solid(dst_tile) and wp.distance_to(target_px) <= SimWorld.TILE_SIZE:
					steer_target = target_px
				else:
					steer_target = wp

	var steer_delta: Vector2 = steer_target - pos
	var steer_dist: float = steer_delta.length()
	if steer_dist <= 0.5:
		return

	var step_dist: float = minf(steer_dist, speed * dt)
	var dir_v: Vector2 = steer_delta / steer_dist
	var next_pos: Vector2 = pos + dir_v * step_dist
	next_pos.x = clampf(next_pos.x, 4.0, float(gw) * SimWorld.TILE_SIZE - 4.0)
	next_pos.y = clampf(next_pos.y, 4.0, float(gh) * SimWorld.TILE_SIZE - 4.0)

	var next_tile := Vector2i(
		clampi(int(floor(next_pos.x / SimWorld.TILE_SIZE)), 0, gw - 1),
		clampi(int(floor(next_pos.y / SimWorld.TILE_SIZE)), 0, gh - 1)
	)
	var diag_blocked: bool = (
		next_tile.x != cur_tile.x
		and next_tile.y != cur_tile.y
		and (
			world.grid.is_rock_wall_tile(Vector2i(next_tile.x, cur_tile.y))
			or world.grid.is_rock_wall_tile(Vector2i(cur_tile.x, next_tile.y))
		)
	)

	# Layer 1 ground units pass through T3 mechanical gates & traps, slide past solid walls/rock
	if not diag_blocked and _can_ground_unit_stand_at(world, next_pos, defense_blocks):
		u["position"] = next_pos
		return

	var try_x := Vector2(next_pos.x, pos.y)
	if absf(dir_v.x) > 0.1 and _can_ground_unit_stand_at(world, try_x, defense_blocks):
		u["position"] = try_x
		return
	var try_y := Vector2(pos.x, next_pos.y)
	if absf(dir_v.y) > 0.1 and _can_ground_unit_stand_at(world, try_y, defense_blocks):
		u["position"] = try_y


func _can_ground_unit_stand_at(world: SimWorld, pos_px: Vector2, defense_blocks: DefenseBlocks) -> bool:
	var t := Vector2i(
		clampi(int(floor(pos_px.x / SimWorld.TILE_SIZE)), 0, world.grid.width - 1),
		clampi(int(floor(pos_px.y / SimWorld.TILE_SIZE)), 0, world.grid.height - 1)
	)
	if world.grid.is_rock_wall_tile(t):
		return false
	var eid: int = world.grid.get_entity_at(t, SimWorld.Layer.LAYER_GROUND)
	if eid == -1 or not world.entities.has(eid):
		return true
	var ent: Dictionary = world.entities[eid] as Dictionary
	var bid: String = str(ent.get("building_id", ""))
	if defense_blocks != null and defense_blocks.is_passable_by_friendly_ground(bid):
		return true
	return bid in ["T3", "T4a", "T4b"]


func _is_tile_gravel(world: SimWorld, tile: Vector2i) -> bool:
	return world.grid.is_gravel_road(tile)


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


func _drain_battery(u: Dictionary, dt: float) -> void:
	var bat: float = float(u.get("battery", 0.0))
	var drain: float = float(u.get("battery_drain_per_s", 0.8))
	u["battery"] = maxf(0.0, bat - drain * dt)


func _find_nearest_solid_deposit(world: SimWorld, from_pos: Vector2) -> Vector2i:
	var start_tile := Vector2i(
		clampi(int(floor(from_pos.x / SimWorld.TILE_SIZE)), 0, world.grid.width - 1),
		clampi(int(floor(from_pos.y / SimWorld.TILE_SIZE)), 0, world.grid.height - 1)
	)
	var best_tile := Vector2i(-1, -1)
	var best_dist_sq: float = INF
	var max_r: int = 40
	var x0: int = maxi(0, start_tile.x - max_r)
	var x1: int = mini(world.grid.width - 1, start_tile.x + max_r)
	var y0: int = maxi(0, start_tile.y - max_r)
	var y1: int = mini(world.grid.height - 1, start_tile.y + max_r)

	for y: int in range(y0, y1 + 1):
		for x: int in range(x0, x1 + 1):
			var t := Vector2i(x, y)
			var dep: String = world.grid.get_deposit(t)
			if dep.is_empty() or dep == "water" or dep == "lava":
				continue
			if not MINE_HARVEST_ORDER.has(dep):
				continue
			var d_sq: float = Vector2(float(x - start_tile.x), float(y - start_tile.y)).length_squared()
			if d_sq < best_dist_sq:
				best_dist_sq = d_sq
				best_tile = t
	return best_tile


func _find_nearest_damaged_building(world: SimWorld, from_pos: Vector2) -> int:
	var best_eid: int = -1
	var best_dist_sq: float = INF
	for eid_var: Variant in world.entities.keys():
		var eid: int = int(eid_var)
		var ent: Dictionary = world.entities[eid] as Dictionary
		var hp: float = float(ent.get("hp", 0.0))
		var max_hp: float = float(ent.get("max_hp", 0.0))
		if hp > 0.0 and hp < max_hp - 0.01:
			var d_sq: float = from_pos.distance_squared_to(_entity_center_px(ent))
			if d_sq < best_dist_sq:
				best_dist_sq = d_sq
				best_eid = eid
	return best_eid


func _find_nearest_enemy(enemies: Array[Dictionary], from_pos: Vector2, range_px: float, target_layers: Array) -> Dictionary:
	var best: Dictionary = {}
	var best_dist_sq: float = range_px * range_px
	for e: Dictionary in enemies:
		if float(e.get("hp", 0.0)) <= 0.0:
			continue
		var layer_val: int = int(e.get("layer", 1))
		var layer_ok: bool = false
		for l_var: Variant in target_layers:
			if int(l_var) == layer_val:
				layer_ok = true
				break
		if not layer_ok:
			continue
		var d_sq: float = from_pos.distance_squared_to(e.get("position", Vector2.ZERO) as Vector2)
		if d_sq <= best_dist_sq:
			best_dist_sq = d_sq
			best = e
	return best


func _find_enemy_by_uid(enemies: Array[Dictionary], uid: int) -> Dictionary:
	for e: Dictionary in enemies:
		if int(e.get("uid", -1)) == uid and float(e.get("hp", 0.0)) > 0.0:
			return e
	return {}


func _entity_center_px(ent: Dictionary) -> Vector2:
	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var size: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
	return Vector2(
		(float(origin.x) + float(size.x) * 0.5) * SimWorld.TILE_SIZE,
		(float(origin.y) + float(size.y) * 0.5) * SimWorld.TILE_SIZE
	)
