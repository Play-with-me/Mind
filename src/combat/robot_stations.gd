class_name RobotStations
extends RefCounted

# Manages R1-R7 robot factories, R2 rally/repair hubs, R5 recharge/refuel stations,
# R6 M3 upgrade bay, R7 shipyard, and total unit cap (base_unit_cap + 6 per R2).
# 100% headless Typed GDScript.

const R1_UNITS: Array[String] = ["drone_miner", "drone_builder"]
const R3_UNITS: Array[String] = ["bot_gunner", "bot_vanguard"]
const R4_UNITS: Array[String] = ["drone_fighter", "drone_cargo"]
const R7_UNITS: Array[String] = ["ship_patrol", "ship_destroyer"]

const UPGRADE_MAP: Dictionary = {
	"bot_vanguard": "tank_t2",
	"drone_fighter": "gunship_t3",
}

var base_unit_cap: int = 4
var station_defs: Dictionary = {} # building_id -> Dictionary
var unit_defs: Dictionary = {}    # unit_id -> Dictionary

var rally_points: Dictionary = {}       # r2_eid -> Vector2
var _factory_progress: Dictionary = {}  # eid -> float
var _factory_paid: Dictionary = {}      # eid -> bool
var _factory_alt_idx: Dictionary = {}   # eid -> int
var _factory_target_unit: Dictionary = {} # eid -> String
var _upgrade_progress: Dictionary = {}  # r6_eid -> { unit_id: int, timer: float, target_type: String }


func load_from_robots_json(robots_json: Dictionary) -> void:
	base_unit_cap = int(robots_json.get("base_unit_cap", 4))
	station_defs.clear()
	for s_var: Variant in (robots_json.get("stations", []) as Array):
		var s: Dictionary = s_var as Dictionary
		var bid: String = str(s.get("building_id", ""))
		if not bid.is_empty():
			station_defs[bid] = s

	unit_defs.clear()
	for u_var: Variant in (robots_json.get("units", []) as Array):
		var u: Dictionary = u_var as Dictionary
		var uid: String = str(u.get("unit_id", ""))
		if not uid.is_empty():
			unit_defs[uid] = u


func reset() -> void:
	rally_points.clear()
	_factory_progress.clear()
	_factory_paid.clear()
	_factory_alt_idx.clear()
	_factory_target_unit.clear()
	_upgrade_progress.clear()


func get_unit_cap(world: SimWorld) -> int:
	var cap: int = base_unit_cap
	if world == null:
		return cap
	var r2_def: Dictionary = station_defs.get("R2", {}) as Dictionary
	var bonus_per_r2: int = int(r2_def.get("unit_cap_bonus", 6))
	for ent_var: Variant in world.entities.values():
		var ent: Dictionary = ent_var as Dictionary
		if str(ent.get("building_id", "")) == "R2":
			cap += bonus_per_r2
	return cap


func set_rally_point(world: SimWorld, r2_eid: int, world_pos: Vector2) -> bool:
	if world == null or world.grid == null or not world.entities.has(r2_eid):
		return false
	var ent: Dictionary = world.entities[r2_eid] as Dictionary
	if str(ent.get("building_id", "")) != "R2":
		return false
	var max_w: float = float(world.grid.width) * SimWorld.TILE_SIZE
	var max_h: float = float(world.grid.height) * SimWorld.TILE_SIZE
	var clamped := Vector2(clampf(world_pos.x, 8.0, max_w - 8.0), clampf(world_pos.y, 8.0, max_h - 8.0))
	var tile := Vector2i(
		clampi(int(floor(clamped.x / SimWorld.TILE_SIZE)), 0, world.grid.width - 1),
		clampi(int(floor(clamped.y / SimWorld.TILE_SIZE)), 0, world.grid.height - 1)
	)
	if not _is_safe_ground_tile(world, tile):
		var safe_tile: Vector2i = _find_safe_ground_tile(world, tile, 5)
		if _is_safe_ground_tile(world, safe_tile):
			clamped = (Vector2(safe_tile) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE
	rally_points[r2_eid] = clamped
	ent["rally_pos"] = clamped
	return true


func get_rally_point_for_r2(world: SimWorld, r2_eid: int) -> Vector2:
	var rp: Vector2 = Vector2.ZERO
	var found: bool = false
	if rally_points.has(r2_eid):
		rp = rally_points[r2_eid] as Vector2
		found = true
	elif world != null and world.entities.has(r2_eid):
		var ent: Dictionary = world.entities[r2_eid] as Dictionary
		if ent.has("rally_pos"):
			rp = ent["rally_pos"] as Vector2
		else:
			rp = _entity_center_px(ent) + Vector2(0.0, 2.0 * SimWorld.TILE_SIZE)
		found = true

	if found and world != null and world.grid != null:
		var rp_tile := Vector2i(
			clampi(int(floor(rp.x / SimWorld.TILE_SIZE)), 0, world.grid.width - 1),
			clampi(int(floor(rp.y / SimWorld.TILE_SIZE)), 0, world.grid.height - 1)
		)
		if not _is_safe_ground_tile(world, rp_tile):
			var safe_tile: Vector2i = _find_safe_ground_tile(world, rp_tile, 5)
			if _is_safe_ground_tile(world, safe_tile):
				rp = (Vector2(safe_tile) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE
	return rp


func get_nearest_rally_point(world: SimWorld, from_pos: Vector2) -> Vector2:
	var best_pos: Vector2 = Vector2.ZERO
	var best_dist_sq: float = INF
	var found: bool = false
	if world != null:
		for eid_var: Variant in world.entities.keys():
			var eid: int = int(eid_var)
			var ent: Dictionary = world.entities[eid] as Dictionary
			if str(ent.get("building_id", "")) == "R2":
				var rp: Vector2 = get_rally_point_for_r2(world, eid)
				var d_sq: float = from_pos.distance_squared_to(rp)
				if d_sq < best_dist_sq:
					best_dist_sq = d_sq
					best_pos = rp
					found = true
	if found:
		return best_pos
	if world != null:
		return Vector2(
			(float(world.core_origin.x) + float(world.core_size.x) * 0.5) * SimWorld.TILE_SIZE,
			(float(world.core_origin.y) + float(world.core_size.y) * 0.5 + 4.0) * SimWorld.TILE_SIZE
		)
	return from_pos


func get_nearest_service_station(world: SimWorld, from_pos: Vector2) -> Dictionary:
	var best_pos: Vector2 = Vector2.ZERO
	var best_score: float = INF
	var best_eid: int = -1
	if world == null:
		return {}
	for eid_var: Variant in world.entities.keys():
		var eid: int = int(eid_var)
		var ent: Dictionary = world.entities[eid] as Dictionary
		var bid: String = str(ent.get("building_id", ""))
		if bid != "R5" and bid != "R2":
			continue
		var c: Vector2 = _entity_center_px(ent)
		var d: float = from_pos.distance_to(c)
		# Prefer R5 fast chargers slightly when nearby
		var score: float = d * (0.75 if bid == "R5" else 1.0)
		if score < best_score:
			best_score = score
			best_pos = c
			best_eid = eid
	if best_eid == -1:
		return {}
	return { "eid": best_eid, "pos": best_pos }


func step_tick(world: SimWorld, robot_mgr: RefCounted, dt: float) -> void:
	if world == null or robot_mgr == null:
		return

	# Clean up stale station state
	var stale_r2: Array[int] = []
	for eid_var: Variant in rally_points.keys():
		if not world.entities.has(int(eid_var)):
			stale_r2.append(int(eid_var))
	for eid: int in stale_r2:
		rally_points.erase(eid)

	var total_cap: int = get_unit_cap(world)
	var units_dict: Dictionary = robot_mgr.get("units") as Dictionary

	for eid_var: Variant in world.entities.keys():
		var eid: int = int(eid_var)
		var ent: Dictionary = world.entities[eid] as Dictionary
		var bid: String = str(ent.get("building_id", ""))
		match bid:
			"R1":
				_step_factory(world, eid, ent, R1_UNITS, total_cap, units_dict, robot_mgr, dt)
			"R3":
				_step_factory(world, eid, ent, R3_UNITS, total_cap, units_dict, robot_mgr, dt)
			"R4":
				_step_factory(world, eid, ent, R4_UNITS, total_cap, units_dict, robot_mgr, dt)
			"R7":
				_step_factory(world, eid, ent, R7_UNITS, total_cap, units_dict, robot_mgr, dt)
			"R2":
				_step_r2_hub(world, eid, ent, units_dict, dt)
			"R5":
				_step_r5_charger(world, eid, ent, units_dict, dt)
			"R6":
				_step_r6_upgrade_bay(world, eid, ent, units_dict, robot_mgr, dt)


func _step_factory(
	world: SimWorld,
	eid: int,
	ent: Dictionary,
	allowed_units: Array[String],
	total_cap: int,
	units_dict: Dictionary,
	robot_mgr: RefCounted,
	dt: float
) -> void:
	if allowed_units.is_empty():
		return

	var eff: float = world.get_entity_power_efficiency(eid)
	if eff <= 0.01:
		world.set_building_warning(eid, "NO_POWER", true)
		return
	world.set_building_warning(eid, "NO_POWER", false)

	var target_unit_id: String = _resolve_factory_unit(eid, ent, allowed_units)
	var udef: Dictionary = unit_defs.get(target_unit_id, {}) as Dictionary
	if udef.is_empty():
		return

	var paid: bool = bool(_factory_paid.get(eid, false))
	var prog: float = float(_factory_progress.get(eid, 0.0))
	var build_time: float = maxf(0.2, float(udef.get("build_time_s", 6.0)))

	# If not paid yet, check cap and pay cost from input_buffer / C1 Core
	if not paid:
		if units_dict.size() >= total_cap:
			ent["is_crafting"] = false
			ent["work_progress"] = 0.0
			return
		var cost_list: Array = udef.get("cost_resources", []) as Array
		if not _can_afford_unit_cost(world, ent, cost_list):
			ent["is_crafting"] = false
			ent["work_progress"] = 0.0
			return
		_consume_unit_cost(world, ent, cost_list)
		paid = true
		_factory_paid[eid] = true
		_factory_target_unit[eid] = target_unit_id
		prog = 0.0

	var locked_unit_id: String = str(_factory_target_unit.get(eid, target_unit_id))
	var locked_def: Dictionary = unit_defs.get(locked_unit_id, udef) as Dictionary
	build_time = maxf(0.2, float(locked_def.get("build_time_s", 6.0)))

	# Optional boost fluids (R3 water 1.35x, R4 coolant 1.4x)
	var boost_mult: float = _apply_optional_factory_boost(world, ent, dt)
	prog += dt * eff * boost_mult
	ent["is_crafting"] = true
	ent["work_progress"] = clampf(prog / build_time, 0.0, 1.0)

	if prog >= build_time:
		if units_dict.size() >= total_cap:
			# Hold at 100% until unit cap slot opens
			_factory_progress[eid] = build_time
			return

		var spawn_pos: Vector2 = _entity_center_px(ent) + Vector2(0.0, SimWorld.TILE_SIZE)
		var unit_domain: String = str(locked_def.get("domain", "naval" if locked_unit_id in R7_UNITS else ""))
		var unit_layer: int = int(locked_def.get("layer", 1))
		if unit_domain == "naval":
			var water_tile: Vector2i = _find_adjacent_water_tile(world, ent, 6)
			if water_tile.x < 0:
				# Hold at 100% until an adjacent navigable water tile is available
				_factory_progress[eid] = build_time
				return
			spawn_pos = (Vector2(water_tile) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE
		elif unit_layer == 1 and world.grid != null:
			var raw_tile := Vector2i(
				clampi(int(floor(spawn_pos.x / SimWorld.TILE_SIZE)), 0, world.grid.width - 1),
				clampi(int(floor(spawn_pos.y / SimWorld.TILE_SIZE)), 0, world.grid.height - 1)
			)
			if not _is_safe_ground_tile(world, raw_tile):
				var safe_tile: Vector2i = _find_safe_ground_tile(world, raw_tile, 5)
				if _is_safe_ground_tile(world, safe_tile):
					spawn_pos = (Vector2(safe_tile) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE

		_factory_progress[eid] = 0.0
		_factory_paid[eid] = false
		_factory_alt_idx[eid] = int(_factory_alt_idx.get(eid, 0)) + 1
		ent["is_crafting"] = false
		ent["work_progress"] = 0.0
		if robot_mgr.has_method("spawn_unit"):
			robot_mgr.call("spawn_unit", world, locked_unit_id, spawn_pos, self)
	else:
		_factory_progress[eid] = prog


func _resolve_factory_unit(eid: int, ent: Dictionary, allowed_units: Array[String]) -> String:
	var rec_id: String = str(ent.get("recipe_id", ""))
	if allowed_units.has(rec_id):
		return rec_id
	var alt_idx: int = int(_factory_alt_idx.get(eid, 0)) % allowed_units.size()
	return allowed_units[alt_idx]


func _apply_optional_factory_boost(world: SimWorld, ent: Dictionary, dt: float) -> float:
	var bid: String = str(ent.get("building_id", ""))
	var bdef: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary
	var boosts: Array = bdef.get("optional_boost_fluids", []) as Array
	if boosts.is_empty():
		return 1.0
	var in_buf: Dictionary = ent.get("input_buffer", {}) as Dictionary
	for bf_var: Variant in boosts:
		var bf: Dictionary = bf_var as Dictionary
		var fid: String = str(bf.get("resource_id", ""))
		var rate: float = float(bf.get("rate_per_s", 0.0))
		var mult: float = float(bf.get("speed_mult", 1.0))
		var avail: float = float(in_buf.get(fid, 0.0))
		if avail >= rate * dt and avail > 0.001:
			var rem: float = avail - rate * dt
			if rem <= 0.0001:
				in_buf.erase(fid)
			else:
				in_buf[fid] = rem
			ent["input_buffer"] = in_buf
			return mult
	return 1.0


func _step_r2_hub(world: SimWorld, eid: int, ent: Dictionary, units_dict: Dictionary, dt: float) -> void:
	if not rally_points.has(eid):
		rally_points[eid] = get_rally_point_for_r2(world, eid)

	var eff: float = world.get_entity_power_efficiency(eid)
	if eff <= 0.01:
		world.set_building_warning(eid, "NO_POWER", true)
		return
	world.set_building_warning(eid, "NO_POWER", false)

	var r2_def: Dictionary = station_defs.get("R2", {}) as Dictionary
	var rad_px: float = float(r2_def.get("service_radius_tiles", 6.0)) * SimWorld.TILE_SIZE
	var rad_sq: float = rad_px * rad_px
	var repair_rate: float = float(r2_def.get("repair_hp_per_s", 12.0)) * eff * dt
	var gentle_charge: float = 8.0 * eff * dt
	var center_px: Vector2 = _entity_center_px(ent)

	for u_var: Variant in units_dict.values():
		var u: Dictionary = u_var as Dictionary
		var upos: Vector2 = u.get("position", Vector2.ZERO) as Vector2
		if center_px.distance_squared_to(upos) <= rad_sq:
			var hp: float = float(u.get("hp", 0.0))
			var max_hp: float = float(u.get("max_hp", 100.0))
			if hp > 0.0 and hp < max_hp:
				u["hp"] = minf(max_hp, hp + repair_rate)
			var bat: float = float(u.get("battery", 0.0))
			var bat_max: float = float(u.get("battery_max", 100.0))
			if bat < bat_max:
				u["battery"] = minf(bat_max, bat + gentle_charge)


func _step_r5_charger(world: SimWorld, eid: int, ent: Dictionary, units_dict: Dictionary, dt: float) -> void:
	var eff: float = world.get_entity_power_efficiency(eid)
	if eff <= 0.01:
		world.set_building_warning(eid, "NO_POWER", true)
		return
	world.set_building_warning(eid, "NO_POWER", false)

	var r5_def: Dictionary = station_defs.get("R5", {}) as Dictionary
	var fuel_id: String = str(r5_def.get("fuel_resource_id", "liquid_fuel"))
	var fuel_rate: float = float(r5_def.get("fuel_rate_per_s", 1.5))
	var charge_rate: float = float(r5_def.get("recharge_rate_per_s", 25.0))
	var rad_px: float = float(r5_def.get("service_radius_tiles", 5.0)) * SimWorld.TILE_SIZE
	var rad_sq: float = rad_px * rad_px
	var center_px: Vector2 = _entity_center_px(ent)

	var in_buf: Dictionary = ent.get("input_buffer", {}) as Dictionary
	var avail_fuel: float = float(in_buf.get(fuel_id, 0.0))
	if avail_fuel < fuel_rate * dt:
		world.set_building_warning(eid, "NO_FUEL", true)
		return
	world.set_building_warning(eid, "NO_FUEL", false)

	var charged_any: bool = false
	for u_var: Variant in units_dict.values():
		var u: Dictionary = u_var as Dictionary
		var upos: Vector2 = u.get("position", Vector2.ZERO) as Vector2
		if center_px.distance_squared_to(upos) <= rad_sq:
			var bat: float = float(u.get("battery", 0.0))
			var bat_max: float = float(u.get("battery_max", 100.0))
			if bat < bat_max:
				u["battery"] = minf(bat_max, bat + charge_rate * eff * dt)
				charged_any = true

	if charged_any:
		var rem_fuel: float = avail_fuel - fuel_rate * dt
		if rem_fuel <= 0.0001:
			in_buf.erase(fuel_id)
		else:
			in_buf[fuel_id] = rem_fuel
		ent["input_buffer"] = in_buf


func _step_r6_upgrade_bay(
	world: SimWorld,
	eid: int,
	ent: Dictionary,
	units_dict: Dictionary,
	robot_mgr: RefCounted,
	dt: float
) -> void:
	var eff: float = world.get_entity_power_efficiency(eid)
	if eff <= 0.01:
		world.set_building_warning(eid, "NO_POWER", true)
		return
	world.set_building_warning(eid, "NO_POWER", false)

	var in_buf: Dictionary = ent.get("input_buffer", {}) as Dictionary
	var coolant_avail: float = float(in_buf.get("coolant", 0.0))
	if coolant_avail <= 0.001:
		world.set_building_warning(eid, "NO_WATER", true)
		return
	world.set_building_warning(eid, "NO_WATER", false)

	var pad_rect: Rect2 = _entity_rect_px(ent).grow(12.0)
	var active: Dictionary = _upgrade_progress.get(eid, {}) as Dictionary

	if active.is_empty():
		for uid_var: Variant in units_dict.keys():
			var uid: int = int(uid_var)
			var u: Dictionary = units_dict[uid] as Dictionary
			var u_str: String = str(u.get("unit_id_str", ""))
			if not UPGRADE_MAP.has(u_str):
				continue
			var upos: Vector2 = u.get("position", Vector2.ZERO) as Vector2
			if not pad_rect.has_point(upos):
				continue
			var target_type: String = str(UPGRADE_MAP[u_str])
			var tdef: Dictionary = unit_defs.get(target_type, {}) as Dictionary
			var ucost: Array = tdef.get("upgrade_cost", []) as Array
			if _can_afford_unit_cost(world, ent, ucost):
				_consume_unit_cost(world, ent, ucost)
				_upgrade_progress[eid] = { "unit_id": uid, "timer": 0.0, "target_type": target_type }
				break
		return

	var target_uid: int = int(active["unit_id"])
	if not units_dict.has(target_uid):
		_upgrade_progress.erase(eid)
		return

	var target_type: String = str(active["target_type"])
	var tdef: Dictionary = unit_defs.get(target_type, {}) as Dictionary
	var build_time: float = maxf(0.5, float(tdef.get("build_time_s", 12.0)))
	var timer: float = float(active["timer"]) + dt * eff
	active["timer"] = timer

	# Consume coolant while upgrading
	var rem_c: float = coolant_avail - 1.5 * dt
	if rem_c <= 0.0001:
		in_buf.erase("coolant")
	else:
		in_buf["coolant"] = rem_c
	ent["input_buffer"] = in_buf

	if timer >= build_time:
		if robot_mgr.has_method("upgrade_unit"):
			robot_mgr.call("upgrade_unit", target_uid, target_type)
		_upgrade_progress.erase(eid)


func _can_afford_unit_cost(_world: SimWorld, ent: Dictionary, cost_list: Array) -> bool:
	var in_buf: Dictionary = ent.get("input_buffer", {}) as Dictionary
	for c_var: Variant in cost_list:
		var c: Dictionary = c_var as Dictionary
		var rid: String = str(c.get("resource_id", ""))
		var needed: int = int(c.get("amount", 0))
		if rid.is_empty() or needed <= 0:
			continue
		var in_factory: int = int(in_buf.get(rid, 0))
		if in_factory < needed:
			return false
	return true


func _consume_unit_cost(_world: SimWorld, ent: Dictionary, cost_list: Array) -> void:
	var in_buf: Dictionary = ent.get("input_buffer", {}) as Dictionary
	for c_var: Variant in cost_list:
		var c: Dictionary = c_var as Dictionary
		var rid: String = str(c.get("resource_id", ""))
		var needed: int = int(c.get("amount", 0))
		if rid.is_empty() or needed <= 0:
			continue
		var in_factory: int = int(in_buf.get(rid, 0))
		var from_factory: int = mini(in_factory, needed)
		if from_factory > 0:
			var rem: int = in_factory - from_factory
			if rem <= 0:
				in_buf.erase(rid)
			else:
				in_buf[rid] = rem
	ent["input_buffer"] = in_buf


func _is_safe_ground_tile(world: SimWorld, t: Vector2i) -> bool:
	if world == null or world.grid == null or not world.grid.in_bounds(t):
		return false
	if world.grid.is_rock_wall_tile(t):
		return false
	var eid: int = world.grid.get_entity_at(t, SimWorld.Layer.LAYER_GROUND)
	if eid != -1 and world.entities.has(eid):
		var bid: String = str((world.entities[eid] as Dictionary).get("building_id", ""))
		if world.combat_system != null:
			var db: Variant = world.combat_system.get("defense_blocks")
			if db is DefenseBlocks and not (db as DefenseBlocks).is_passable_by_friendly_ground(bid):
				return false
		elif not (bid in ["T3", "T4a", "T4b"]):
			return false
	return true


func _find_safe_ground_tile(world: SimWorld, center_tile: Vector2i, max_radius: int = 5) -> Vector2i:
	if world == null or world.grid == null:
		return center_tile
	var start := Vector2i(
		clampi(center_tile.x, 0, world.grid.width - 1),
		clampi(center_tile.y, 0, world.grid.height - 1)
	)
	if _is_safe_ground_tile(world, start):
		return start

	for r: int in range(1, max_radius + 1):
		var best_tile := Vector2i(-1, -1)
		var best_dist_sq: int = 1 << 30
		for dy: int in range(-r, r + 1):
			for dx: int in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var t := Vector2i(start.x + dx, start.y + dy)
				if not _is_safe_ground_tile(world, t):
					continue
				var d_sq: int = dx * dx + dy * dy
				if d_sq < best_dist_sq:
					best_dist_sq = d_sq
					best_tile = t
		if best_tile.x >= 0:
			return best_tile
	return start


func _is_navigable_water_tile(world: SimWorld, t: Vector2i) -> bool:
	if world == null or world.grid == null or not world.grid.in_bounds(t):
		return false
	var g: SimGridMap = world.grid
	if g.is_rock_wall_tile(t):
		return false
	if g.has_method("is_water_navigable"):
		return bool(g.call("is_water_navigable", t))
	if g.has_method("is_shallow_water_tile") and bool(g.call("is_shallow_water_tile", t)):
		return true
	if g.has_method("is_deep_ocean_tile") and bool(g.call("is_deep_ocean_tile", t)):
		return true
	return false


func _find_adjacent_water_tile(world: SimWorld, ent: Dictionary, max_radius: int = 6) -> Vector2i:
	if world == null or world.grid == null:
		return Vector2i(-1, -1)
	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var size: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
	var cx: int = origin.x + size.x / 2
	var cy: int = origin.y + size.y / 2

	for r: int in range(0, max_radius + 1):
		var best_tile := Vector2i(-1, -1)
		var best_dist_sq: int = 1 << 30
		var x0: int = origin.x - r
		var x1: int = origin.x + size.x - 1 + r
		var y0: int = origin.y - r
		var y1: int = origin.y + size.y - 1 + r
		for ty: int in range(y0, y1 + 1):
			for tx: int in range(x0, x1 + 1):
				if r > 0 and tx >= origin.x and tx < origin.x + size.x and ty >= origin.y and ty < origin.y + size.y:
					continue
				var t := Vector2i(tx, ty)
				if not _is_navigable_water_tile(world, t):
					continue
				var dx: int = tx - cx
				var dy: int = ty - cy
				var d_sq: int = dx * dx + dy * dy
				if d_sq < best_dist_sq:
					best_dist_sq = d_sq
					best_tile = t
		if best_tile.x >= 0:
			return best_tile
	return Vector2i(-1, -1)


func _entity_center_px(ent: Dictionary) -> Vector2:
	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var size: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
	return Vector2(
		(float(origin.x) + float(size.x) * 0.5) * SimWorld.TILE_SIZE,
		(float(origin.y) + float(size.y) * 0.5) * SimWorld.TILE_SIZE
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
