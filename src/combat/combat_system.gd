class_name CombatSystem
extends RefCounted

# Central Combat & AI coordinator implementing contracts/SIM_API.md Section 4.
# 100% headless Typed GDScript, deterministic 60 TPS via SimWorld.step_tick().

const DRONE_FREE_AIM_LOCK_RADIUS_PX: float = 24.0
const DEFAULT_DRONE_DAMAGE: float = 12.0
const DEFAULT_DRONE_ARMOR_PIERCE: float = 1.0
const DEFAULT_DRONE_RANGE_TILES: float = 7.5
const DEFAULT_DRONE_FIRE_RATE_PER_S: float = 3.5
const DEFAULT_DRONE_PROJECTILE_SPEED_PX: float = 640.0

var flow_field: FlowField = FlowField.new()
var wave_manager: WaveManager = WaveManager.new()
var enemy_manager: EnemyManager = EnemyManager.new()
var defense_blocks: DefenseBlocks = DefenseBlocks.new()
var ammo_relay: AmmoRelay = AmmoRelay.new()
var turret_manager: TurretManager = TurretManager.new()
var projectile_manager: ProjectileManager = ProjectileManager.new()
var robot_stations: RobotStations = RobotStations.new()
var robot_manager: RobotManager = RobotManager.new()

var combat_data: Dictionary = {}
var robot_definitions: Dictionary = {}
var robot_stations_data: Dictionary = {}
var base_unit_cap: int = 4
var player_drone_weapon: Dictionary = {
	"damage": DEFAULT_DRONE_DAMAGE,
	"armor_pierce": DEFAULT_DRONE_ARMOR_PIERCE,
	"range_tiles": DEFAULT_DRONE_RANGE_TILES,
	"fire_rate_per_s": DEFAULT_DRONE_FIRE_RATE_PER_S,
	"projectile_speed_px_s": DEFAULT_DRONE_PROJECTILE_SPEED_PX,
	"target_layers": [1, 2] as Array[int],
}

var units: Dictionary = {} # Aliased to robot_manager.units
var game_result: String = "PLAYING" # "PLAYING" | "VICTORY" | "DEFEAT"
var initial_portal_count: int = 0
var _portal_meta: Array[Dictionary] = [] # [{ uid, tile, domain }]

var _world_ref: SimWorld = null
var _data_loaded: bool = false
var _state_imported: bool = false
var _last_has_radar: bool = false
var _last_synced_entity_count: int = -1
var _last_synced_obstacle_version: int = -1


func _init() -> void:
	units = robot_manager.units


static func compute_damage(damage: float, target_armor: float, armor_pierce: float = 0.0) -> float:
	return maxf(1.0, damage - maxf(0.0, target_armor - armor_pierce))


func load_data(data_dir: String = "res://data") -> Error:
	var combat_json: Variant = _read_json_file(data_dir.path_join("combat.json"))
	if combat_json == null or not (combat_json is Dictionary):
		return ERR_FILE_CANT_OPEN
	combat_data = combat_json as Dictionary
	enemy_manager.load_from_combat_data(combat_data)
	defense_blocks.load_from_combat_data(combat_data)
	ammo_relay.load_from_combat_data(combat_data)
	turret_manager.load_from_combat_data(combat_data)

	var waves_json: Variant = _read_json_file(data_dir.path_join("waves.json"))
	if waves_json == null or not (waves_json is Dictionary):
		return ERR_FILE_CANT_OPEN
	wave_manager.load_from_json(waves_json as Dictionary)

	var robots_json: Variant = _read_json_file(data_dir.path_join("robots.json"))
	if robots_json == null or not (robots_json is Dictionary):
		return ERR_FILE_CANT_OPEN
	var rdict: Dictionary = robots_json as Dictionary
	base_unit_cap = int(rdict.get("base_unit_cap", 4))
	robot_stations.load_from_robots_json(rdict)
	robot_manager.load_from_robots_json(rdict)

	robot_definitions.clear()
	for u_var: Variant in (rdict.get("units", []) as Array):
		var u: Dictionary = u_var as Dictionary
		var uid: String = str(u.get("unit_id", ""))
		if not uid.is_empty():
			robot_definitions[uid] = u
	robot_stations_data.clear()
	for s_var: Variant in (rdict.get("stations", []) as Array):
		var s: Dictionary = s_var as Dictionary
		var sid: String = str(s.get("building_id", ""))
		if not sid.is_empty():
			robot_stations_data[sid] = s

	var pd: Dictionary = rdict.get("player_drone", {}) as Dictionary
	var pd_layers: Array[int] = []
	for l_var: Variant in (pd.get("target_layers", [1, 2]) as Array):
		pd_layers.append(int(l_var))
	if pd_layers.is_empty():
		pd_layers = [1, 2]
	player_drone_weapon = {
		"damage": float(pd.get("damage", DEFAULT_DRONE_DAMAGE)),
		"armor_pierce": float(pd.get("armor_pierce", DEFAULT_DRONE_ARMOR_PIERCE)),
		"range_tiles": float(pd.get("range_tiles", DEFAULT_DRONE_RANGE_TILES)),
		"fire_rate_per_s": float(pd.get("fire_rate_per_s", DEFAULT_DRONE_FIRE_RATE_PER_S)),
		"projectile_speed_px_s": float(pd.get("projectile_speed_px_s", DEFAULT_DRONE_PROJECTILE_SPEED_PX)),
		"target_layers": pd_layers,
	}

	_data_loaded = true
	return OK


func init(world: SimWorld) -> void:
	if not _data_loaded:
		load_data("res://data")
	_world_ref = world
	_state_imported = false
	game_result = "PLAYING"
	initial_portal_count = 0
	_portal_meta.clear()
	projectile_manager.reset()
	enemy_manager.reset()
	defense_blocks.reset()
	ammo_relay.reset()
	turret_manager.reset()
	robot_stations.reset()
	robot_manager.reset()
	units = robot_manager.units
	flow_field.invalidate()
	_last_synced_entity_count = -1
	_last_synced_obstacle_version = -1

	if world != null:
		if world.drone != null and _data_loaded:
			world.drone.load_weapon_config(player_drone_weapon)
		_sync_world_entities(world)
		flow_field.ensure_up_to_date(world, defense_blocks)
		_last_has_radar = defense_blocks.has_active_radar(world)
		_spawn_initial_portals(world)
	wave_manager.init(world)


func set_campaign_max_wave(max_wave: int) -> void:
	wave_manager.campaign_max_wave = maxi(1, max_wave)


func step_tick(world: SimWorld) -> void:
	if world == null:
		return
	if _world_ref != world:
		if _state_imported:
			_world_ref = world
			_state_imported = false
			_sync_world_entities(world)
			flow_field.ensure_up_to_date(world, defense_blocks)
			_last_has_radar = defense_blocks.has_active_radar(world)
			wave_manager._cached_seed = world.seed_val
		else:
			init(world)

	if game_result != "PLAYING":
		return

	_sync_world_entities(world)
	flow_field.ensure_up_to_date(world, defense_blocks)
	_last_has_radar = defense_blocks.has_active_radar(world)

	var dt: float = SimWorld.SIM_DT
	wave_manager.step(world, enemy_manager, dt)
	ammo_relay.step_tick(world, turret_manager, dt)
	turret_manager.step_tick(world, enemy_manager, projectile_manager, dt)
	robot_stations.step_tick(world, robot_manager, dt)
	robot_manager.step_tick(world, robot_stations, enemy_manager, projectile_manager, defense_blocks, dt)
	step_player_drone_combat(world, dt)
	enemy_manager.step(world, flow_field, defense_blocks, projectile_manager, self, dt)
	defense_blocks.step_traps_and_mines(world, enemy_manager.enemies, self)
	defense_blocks.step_burning_entities(world, dt, self)
	defense_blocks.step_m2_m3_defenses(world, dt)
	projectile_manager.step_tick(world, enemy_manager, defense_blocks, self, dt)

	# Check Defeat (C1 Core destroyed)
	if not world.entities.has(world.core_entity_id) or float((world.entities[world.core_entity_id] as Dictionary).get("hp", 0.0)) <= 0.0:
		game_result = "DEFEAT"
		world.game_over.emit("DEFEAT", "C1 Core destroyed")
		return

	# Dual Victory condition (Campaign only — never prematurely end Sandbox):
	# (a) All configured campaign waves spawned and 0 non-portal enemies remain
	# (b) All enemy_portal structures destroyed (when initial_portal_count > 0)
	if not world.sandbox_mode:
		if initial_portal_count > 0 and int(get_portal_status().get("remaining", 0)) == 0:
			game_result = "VICTORY"
			world.game_over.emit("VICTORY", "All enemy portals destroyed")
			return
		if wave_manager.all_waves_spawned() and enemy_manager.get_non_portal_active_count() == 0:
			game_result = "VICTORY"
			world.game_over.emit("VICTORY", "All waves cleared")


func step_player_drone_combat(world: SimWorld, _dt: float) -> void:
	if world == null or world.drone == null or not world.drone.alive:
		return
	if not PlayerDrone.CAN_ATTACK:
		return
	var manual_fire: bool = world.drone.combat_fire and world.drone.aim_world_pos != Vector2.INF
	var auto_assist: bool = world.drone.auto_combat
	if not manual_fire and not auto_assist:
		return
	if world.drone.attack_cooldown > 0.0:
		return

	var drone_pos: Vector2 = world.drone.position
	var range_tiles: float = world.drone.weapon_range_tiles
	if range_tiles <= 0.0:
		range_tiles = float(player_drone_weapon.get("range_tiles", DEFAULT_DRONE_RANGE_TILES))
	var range_px: float = range_tiles * SimWorld.TILE_SIZE
	var range_sq: float = range_px * range_px
	var weapon_target_layers: Array[int] = world.drone.weapon_target_layers
	if weapon_target_layers.is_empty():
		weapon_target_layers = player_drone_weapon.get("target_layers", [1, 2]) as Array[int]

	var shot_target_pos: Vector2 = Vector2.ZERO
	var target_enemy_uid: int = -1
	var target_layer: int = 0
	var should_fire: bool = false

	if manual_fire:
		var aim_pos: Vector2 = world.drone.aim_world_pos
		var lock_rad_sq: float = DRONE_FREE_AIM_LOCK_RADIUS_PX * DRONE_FREE_AIM_LOCK_RADIUS_PX
		var best_cursor_sq: float = lock_rad_sq
		var locked_enemy: Dictionary = {}

		for e: Dictionary in enemy_manager.enemies:
			if float(e.get("hp", 0.0)) <= 0.0:
				continue
			if not _matches_drone_target_layers(e, weapon_target_layers):
				continue
			if not _is_enemy_visible_in_fog(world, e):
				continue
			var epos: Vector2 = e.get("position", Vector2.ZERO) as Vector2
			if drone_pos.distance_squared_to(epos) > range_sq:
				continue
			var c_sq: float = aim_pos.distance_squared_to(epos)
			if c_sq <= best_cursor_sq:
				best_cursor_sq = c_sq
				locked_enemy = e

		if not locked_enemy.is_empty():
			target_enemy_uid = int(locked_enemy["uid"])
			shot_target_pos = locked_enemy.get("position", aim_pos) as Vector2
		else:
			var aim_delta: Vector2 = aim_pos - drone_pos
			var dir_vec: Vector2 = aim_delta.normalized() if aim_delta.length_squared() > 0.0001 else Vector2.from_angle(world.drone.last_aim_angle)
			shot_target_pos = drone_pos + dir_vec * range_px
			target_enemy_uid = -1
		target_layer = 0
		should_fire = true
	elif auto_assist:
		var best_dist_sq: float = range_sq
		var nearest_enemy: Dictionary = {}

		for e: Dictionary in enemy_manager.enemies:
			if float(e.get("hp", 0.0)) <= 0.0:
				continue
			if not _matches_drone_target_layers(e, weapon_target_layers):
				continue
			if not _is_enemy_visible_in_fog(world, e):
				continue
			var epos: Vector2 = e.get("position", Vector2.ZERO) as Vector2
			var d_sq: float = drone_pos.distance_squared_to(epos)
			if d_sq <= best_dist_sq:
				best_dist_sq = d_sq
				nearest_enemy = e

		if not nearest_enemy.is_empty():
			target_enemy_uid = int(nearest_enemy["uid"])
			shot_target_pos = nearest_enemy.get("position", drone_pos) as Vector2
			target_layer = 0
			should_fire = true

	if not should_fire:
		return

	var proj_speed: float = world.drone.weapon_projectile_speed_px_s
	if proj_speed <= 0.0:
		proj_speed = float(player_drone_weapon.get("projectile_speed_px_s", DEFAULT_DRONE_PROJECTILE_SPEED_PX))
	var proj_dmg: float = world.drone.weapon_damage
	if proj_dmg <= 0.0:
		proj_dmg = float(player_drone_weapon.get("damage", DEFAULT_DRONE_DAMAGE))
	var proj_pierce: float = world.drone.weapon_armor_pierce

	projectile_manager.spawn_projectile({
		"is_enemy": false,
		"is_player_drone": true,
		"source": "player_drone",
		"target_layer": target_layer,
		"position": drone_pos,
		"target_pos": shot_target_pos,
		"target_enemy_uid": target_enemy_uid,
		"speed_px_s": proj_speed,
		"damage": proj_dmg,
		"armor_pierce": proj_pierce,
	})

	var fire_rate: float = world.drone.weapon_fire_rate_per_s
	if fire_rate <= 0.0:
		fire_rate = float(player_drone_weapon.get("fire_rate_per_s", DEFAULT_DRONE_FIRE_RATE_PER_S))
	world.drone.attack_cooldown = 1.0 / maxf(0.1, fire_rate)
	var shot_delta: Vector2 = shot_target_pos - drone_pos
	if shot_delta.length_squared() > 0.0001:
		world.drone.last_aim_angle = shot_delta.angle()
	world.drone.last_fired_tick = world.tick_count


func _matches_drone_target_layers(enemy: Dictionary, target_layers: Array[int]) -> bool:
	var elayer: int = int(enemy.get("layer", 1))
	return target_layers.has(elayer)


func _is_enemy_visible_in_fog(world: SimWorld, enemy: Dictionary) -> bool:
	if world == null or world.fog == null:
		return false
	var epos: Vector2 = enemy.get("position", Vector2.ZERO) as Vector2
	var tile := Vector2i(
		int(floor(epos.x / SimWorld.TILE_SIZE)),
		int(floor(epos.y / SimWorld.TILE_SIZE))
	)
	return world.fog.get_state(tile) == SimWorld.FogState.VISIBLE


func select_units_in_rect(world_rect: Rect2) -> Array[int]:
	return robot_manager.select_units_in_rect(world_rect)


func issue_rts_command(unit_ids: Array[int], cmd_type: String, target_pos: Vector2, target_entity_id: int = -1) -> void:
	robot_manager.issue_rts_command(unit_ids, cmd_type, target_pos, target_entity_id)


func set_rally_point(r2_entity_id: int, world_pos: Vector2) -> bool:
	return robot_stations.set_rally_point(_world_ref, r2_entity_id, world_pos)


func get_unit_cap_summary() -> Dictionary:
	return {
		"count": robot_manager.get_unit_count(),
		"cap": robot_stations.get_unit_cap(_world_ref),
	}


func call_next_wave_early() -> bool:
	if game_result != "PLAYING" or _world_ref == null:
		return false
	return wave_manager.call_next_wave_early(_world_ref)


func get_portal_status() -> Dictionary:
	return enemy_manager.get_portal_status(initial_portal_count)


func get_combat_snapshot() -> Dictionary:
	return {
		"wave_index": wave_manager.current_wave_index,
		"wave_countdown": wave_manager.wave_countdown,
		"active_enemies": enemy_manager.get_active_count(),
		"next_wave_direction": wave_manager.get_next_wave_direction(),
		"next_wave_preview": wave_manager.get_next_wave_preview(),
		"has_radar": _last_has_radar,
		"game_result": game_result,
		"portals": get_portal_status(),
	}


func get_enemies_snapshot() -> Array[Dictionary]:
	return enemy_manager.get_snapshot()


func get_units_snapshot() -> Array[Dictionary]:
	return robot_manager.get_snapshot()


func get_projectiles_snapshot() -> Array[Dictionary]:
	return projectile_manager.get_snapshot()


func get_turrets_snapshot() -> Array[Dictionary]:
	return turret_manager.get_turrets_snapshot()


func get_friendly_vision_sources() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for u_var: Variant in robot_manager.units.values():
		var u: Dictionary = u_var as Dictionary
		if float(u.get("hp", 0.0)) <= 0.0:
			continue
		var pos: Vector2 = u.get("position", Vector2.ZERO) as Vector2
		var tile := Vector2i(int(floor(pos.x / SimWorld.TILE_SIZE)), int(floor(pos.y / SimWorld.TILE_SIZE)))
		var radius: int = maxi(5, int(ceil(float(u.get("range_tiles", 5.0)))))
		out.append({ "tile": tile, "radius": radius })
	return out


func damage_entity(
	world: SimWorld,
	entity_id: int,
	raw_damage: float,
	armor_pierce: float = 0.0,
	is_blast: bool = false,
	is_fire: bool = false
) -> bool:
	if world == null or not world.entities.has(entity_id):
		return false
	var ent: Dictionary = world.entities[entity_id] as Dictionary
	defense_blocks.sync_entity_combat_stats(world, ent)

	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var size: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
	var center_px := Vector2(
		(float(origin.x) + float(size.x) * 0.5) * SimWorld.TILE_SIZE,
		(float(origin.y) + float(size.y) * 0.5) * SimWorld.TILE_SIZE
	)

	var dmg_in: float = raw_damage
	if is_blast:
		var blast_res: float = defense_blocks.get_blast_resistance(world, ent)
		dmg_in *= (1.0 - blast_res)

	var armor: float = defense_blocks.get_entity_armor(world, ent)
	var final_dmg: float = compute_damage(dmg_in, armor, armor_pierce)

	# Shield absorption (M3 T11 hook)
	final_dmg = defense_blocks.try_absorb_shield_damage(world, center_px, final_dmg)
	if final_dmg <= 0.0:
		return false

	if is_fire:
		defense_blocks.ignite_entity(world, entity_id)

	var hp: float = float(ent.get("hp", 0.0)) - final_dmg
	if hp <= 0.0:
		if entity_id == world.core_entity_id:
			ent["hp"] = 0.0
		else:
			destroy_entity(world, entity_id)
		return true

	ent["hp"] = hp
	return false


func destroy_entity(world: SimWorld, entity_id: int) -> void:
	if world == null or not world.entities.has(entity_id):
		return
	if entity_id == world.core_entity_id:
		(world.entities[entity_id] as Dictionary)["hp"] = 0.0
		return

	var ent: Dictionary = world.entities[entity_id] as Dictionary
	var bid: String = str(ent.get("building_id", ""))
	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var size: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
	var layer: int = int(ent.get("layer", SimWorld.Layer.LAYER_GROUND))

	world.grid.clear_entity_rect(origin, size, layer, entity_id)
	if world.belts != null and world.belts.has_method("on_entity_removed"):
		world.belts.on_entity_removed(entity_id)
	if world.fluids != null and world.fluids.has_method("on_entity_removed"):
		world.fluids.on_entity_removed(entity_id)
	if world.extractors != null and world.extractors.has_method("on_entity_removed"):
		world.extractors.on_entity_removed(entity_id)
	if world.crafters != null and world.crafters.has_method("on_entity_removed"):
		world.crafters.on_entity_removed(entity_id)
	if world.generators != null and world.generators.has_method("on_entity_removed"):
		world.generators.on_entity_removed(entity_id)
	if world.power_grid != null:
		if world.power_grid.has_method("on_entity_removed"):
			world.power_grid.on_entity_removed(entity_id)
		if world.power_grid.has_method("mark_dirty"):
			world.power_grid.mark_dirty()
	world.entities.erase(entity_id)
	world.building_warnings.erase(entity_id)
	defense_blocks.extinguish_entity(entity_id)
	defense_blocks.shields.erase(entity_id)
	defense_blocks.repair_towers.erase(entity_id)
	defense_blocks.radars.erase(entity_id)
	if world.has_method("mark_fog_dirty"):
		world.mark_fog_dirty()

	# No 70% refund when destroyed by enemy combat!
	if bid == "V14" and world.has_method("_recompute_core_capacity"):
		world.call("_recompute_core_capacity")


func _sync_world_entities(world: SimWorld) -> void:
	var cur_count: int = world.entities.size()
	var cur_ver: int = world.grid.grid_obstacle_version
	if cur_count == _last_synced_entity_count and cur_ver == _last_synced_obstacle_version:
		return
	_last_synced_entity_count = cur_count
	_last_synced_obstacle_version = cur_ver
	for ent_var: Variant in world.entities.values():
		defense_blocks.sync_entity_combat_stats(world, ent_var as Dictionary)


func export_state() -> Dictionary:
	var spawners_out: Array[Dictionary] = []
	for sp: Dictionary in wave_manager._active_spawners:
		var sp_c: Dictionary = sp.duplicate(true)
		var ed: Vector2i = sp_c.get("edge_dir", Vector2i(1, 0)) as Vector2i
		sp_c["edge_dir"] = [ed.x, ed.y]
		spawners_out.append(sp_c)

	var wave_state: Dictionary = {
		"current_wave_index": wave_manager.current_wave_index,
		"campaign_max_wave": wave_manager.campaign_max_wave,
		"wave_countdown": wave_manager.wave_countdown,
		"in_prep": wave_manager.in_prep,
		"is_spawning": wave_manager.is_spawning,
		"next_wave_ptr": wave_manager._next_wave_ptr,
		"spawn_serial": wave_manager._spawn_serial,
		"last_emitted_sec": wave_manager._last_emitted_sec,
		"cached_seed": wave_manager._cached_seed,
		"active_spawns": spawners_out,
	}

	var units_out: Dictionary = {}
	for uid_var: Variant in robot_manager.units.keys():
		var u: Dictionary = (robot_manager.units[uid_var] as Dictionary).duplicate(true)
		var p: Vector2 = u.get("position", Vector2.ZERO) as Vector2
		var tp: Vector2 = u.get("target_pos", Vector2.ZERO) as Vector2
		var mt: Vector2i = u.get("mine_tile", Vector2i(-1, -1)) as Vector2i
		u["position"] = [p.x, p.y]
		u["target_pos"] = [tp.x, tp.y]
		u["mine_tile"] = [mt.x, mt.y]
		units_out[str(int(uid_var))] = u

	var rally_out: Dictionary = {}
	for eid_var: Variant in robot_stations.rally_points.keys():
		var rp: Vector2 = robot_stations.rally_points[eid_var] as Vector2
		rally_out[str(int(eid_var))] = [rp.x, rp.y]

	var enemies_out: Array[Dictionary] = []
	for e: Dictionary in enemy_manager.enemies:
		var ec: Dictionary = e.duplicate(true)
		var ep: Vector2 = ec.get("position", Vector2.ZERO) as Vector2
		ec["position"] = [ep.x, ep.y]
		enemies_out.append(ec)

	var projs_out: Array[Dictionary] = []
	for pr: Dictionary in projectile_manager.projectiles:
		var pc: Dictionary = pr.duplicate(true)
		var pp: Vector2 = pc.get("position", Vector2.ZERO) as Vector2
		var ptp: Vector2 = pc.get("target_pos", Vector2.ZERO) as Vector2
		pc["position"] = [pp.x, pp.y]
		pc["target_pos"] = [ptp.x, ptp.y]
		projs_out.append(pc)

	var portals_out: Array[Dictionary] = []
	for pm: Dictionary in _portal_meta:
		var t: Vector2i = pm.get("tile", Vector2i.ZERO) as Vector2i
		portals_out.append({
			"uid": int(pm.get("uid", -1)),
			"tile": [t.x, t.y],
			"domain": str(pm.get("domain", "ground")),
		})

	return {
		"game_result": game_result,
		"last_has_radar": _last_has_radar,
		"initial_portal_count": initial_portal_count,
		"portal_meta": portals_out,
		"wave_manager": wave_state,
		"units": {
			"next_unit_id": robot_manager._next_unit_id,
			"items": units_out,
		},
		"stations": {
			"rally_points": rally_out,
			"factory_progress": _dict_int_keys_to_str(robot_stations._factory_progress),
			"factory_paid": _dict_int_keys_to_str(robot_stations._factory_paid),
			"factory_alt_idx": _dict_int_keys_to_str(robot_stations._factory_alt_idx),
			"factory_target_unit": _dict_int_keys_to_str(robot_stations._factory_target_unit),
			"upgrade_progress": _dict_int_keys_to_str(robot_stations._upgrade_progress),
		},
		"enemies": {
			"next_enemy_uid": enemy_manager._next_enemy_uid,
			"items": enemies_out,
		},
		"projectiles": {
			"next_proj_uid": projectile_manager._next_proj_uid,
			"items": projs_out,
		},
		"defense_blocks": {
			"burning_entities": _dict_int_keys_to_str(defense_blocks.burning_entities),
			"shields": _dict_int_keys_to_str(defense_blocks.shields),
		},
	}


func import_state(state: Dictionary) -> void:
	if not _data_loaded:
		load_data("res://data")

	game_result = str(state.get("game_result", "PLAYING"))
	_last_has_radar = bool(state.get("last_has_radar", false))
	initial_portal_count = int(state.get("initial_portal_count", 0))
	_portal_meta.clear()
	for pm_var: Variant in (state.get("portal_meta", []) as Array):
		if pm_var is Dictionary:
			var pm: Dictionary = pm_var as Dictionary
			_portal_meta.append({
				"uid": int(pm.get("uid", -1)),
				"tile": _parse_vec2i(pm.get("tile", [0, 0]), Vector2i.ZERO),
				"domain": str(pm.get("domain", "ground")),
			})
	flow_field.invalidate()
	_last_synced_entity_count = -1
	_last_synced_obstacle_version = -1

	# Restore WaveManager
	var wm: Dictionary = state.get("wave_manager", {}) as Dictionary
	wave_manager.current_wave_index = int(wm.get("current_wave_index", 0))
	if wm.has("campaign_max_wave"):
		wave_manager.campaign_max_wave = int(wm["campaign_max_wave"])
	wave_manager.wave_countdown = float(wm.get("wave_countdown", 0.0))
	wave_manager.in_prep = bool(wm.get("in_prep", true))
	wave_manager.is_spawning = bool(wm.get("is_spawning", false))
	wave_manager._next_wave_ptr = int(wm.get("next_wave_ptr", 0))
	wave_manager._spawn_serial = int(wm.get("spawn_serial", 0))
	wave_manager._last_emitted_sec = int(wm.get("last_emitted_sec", -1))
	wave_manager._cached_seed = int(wm.get("cached_seed", 0))
	wave_manager._active_spawners.clear()
	for sp_var: Variant in (wm.get("active_spawns", []) as Array):
		var sp: Dictionary = (sp_var as Dictionary).duplicate(true)
		sp["remaining"] = int(sp.get("remaining", 0))
		sp["interval_s"] = float(sp.get("interval_s", 1.0))
		sp["timer"] = float(sp.get("timer", 0.0))
		sp["edge_dir"] = _parse_vec2i(sp.get("edge_dir", [1, 0]), Vector2i(1, 0))
		wave_manager._active_spawners.append(sp)

	# Restore RobotManager units
	robot_manager.reset()
	var u_block: Dictionary = state.get("units", {}) as Dictionary
	robot_manager._next_unit_id = int(u_block.get("next_unit_id", 1))
	var raw_units: Dictionary = u_block.get("items", {}) as Dictionary
	for uid_key: Variant in raw_units.keys():
		var uid: int = int(uid_key)
		var u: Dictionary = (raw_units[uid_key] as Dictionary).duplicate(true)
		u["unit_id"] = uid
		u["layer"] = int(u.get("layer", 1))
		u["carry_amt"] = int(u.get("carry_amt", 0))
		u["carry_capacity"] = int(u.get("carry_capacity", 8))
		u["target_entity_id"] = int(u.get("target_entity_id", -1))
		u["position"] = _parse_vec2(u.get("position", [0.0, 0.0]), Vector2.ZERO)
		u["target_pos"] = _parse_vec2(u.get("target_pos", [0.0, 0.0]), Vector2.ZERO)
		u["mine_tile"] = _parse_vec2i(u.get("mine_tile", [-1, -1]), Vector2i(-1, -1))
		robot_manager.units[uid] = u
	units = robot_manager.units

	# Restore RobotStations
	robot_stations.reset()
	var st_block: Dictionary = state.get("stations", {}) as Dictionary
	var raw_rally: Dictionary = st_block.get("rally_points", {}) as Dictionary
	for eid_key: Variant in raw_rally.keys():
		robot_stations.rally_points[int(eid_key)] = _parse_vec2(raw_rally[eid_key], Vector2.ZERO)
	for eid_key: Variant in (st_block.get("factory_progress", {}) as Dictionary).keys():
		robot_stations._factory_progress[int(eid_key)] = float((st_block["factory_progress"] as Dictionary)[eid_key])
	for eid_key: Variant in (st_block.get("factory_paid", {}) as Dictionary).keys():
		robot_stations._factory_paid[int(eid_key)] = bool((st_block["factory_paid"] as Dictionary)[eid_key])
	for eid_key: Variant in (st_block.get("factory_alt_idx", {}) as Dictionary).keys():
		robot_stations._factory_alt_idx[int(eid_key)] = int((st_block["factory_alt_idx"] as Dictionary)[eid_key])
	for eid_key: Variant in (st_block.get("factory_target_unit", {}) as Dictionary).keys():
		robot_stations._factory_target_unit[int(eid_key)] = str((st_block["factory_target_unit"] as Dictionary)[eid_key])
	for eid_key: Variant in (st_block.get("upgrade_progress", {}) as Dictionary).keys():
		var up: Dictionary = ((st_block["upgrade_progress"] as Dictionary)[eid_key] as Dictionary).duplicate(true)
		up["unit_id"] = int(up.get("unit_id", -1))
		up["timer"] = float(up.get("timer", 0.0))
		robot_stations._upgrade_progress[int(eid_key)] = up

	# Restore EnemyManager
	enemy_manager.reset()
	var e_block: Dictionary = state.get("enemies", {}) as Dictionary
	enemy_manager._next_enemy_uid = int(e_block.get("next_enemy_uid", 1))
	for e_var: Variant in (e_block.get("items", []) as Array):
		var ec: Dictionary = (e_var as Dictionary).duplicate(true)
		ec["uid"] = int(ec.get("uid", 1))
		ec["layer"] = int(ec.get("layer", 1))
		ec["target_eid"] = int(ec.get("target_eid", -1))
		ec["position"] = _parse_vec2(ec.get("position", [0.0, 0.0]), Vector2.ZERO)
		enemy_manager.enemies.append(ec)

	# Restore ProjectileManager
	projectile_manager.reset()
	var p_block: Dictionary = state.get("projectiles", {}) as Dictionary
	projectile_manager._next_proj_uid = int(p_block.get("next_proj_uid", 1))
	for p_var: Variant in (p_block.get("items", []) as Array):
		var pc: Dictionary = (p_var as Dictionary).duplicate(true)
		pc["uid"] = int(pc.get("uid", 1))
		var p_is_enemy: bool = bool(pc.get("is_enemy", false))
		var p_is_drone: bool = bool(pc.get("is_player_drone", false))
		pc["is_enemy"] = p_is_enemy
		pc["is_player_drone"] = p_is_drone
		pc["source"] = str(pc.get("source", "player_drone" if p_is_drone else ("enemy" if p_is_enemy else "turret")))
		pc["target_layer"] = int(pc.get("target_layer", 0))
		pc["target_eid"] = int(pc.get("target_eid", -1))
		pc["target_enemy_uid"] = int(pc.get("target_enemy_uid", -1))
		pc["position"] = _parse_vec2(pc.get("position", [0.0, 0.0]), Vector2.ZERO)
		pc["target_pos"] = _parse_vec2(pc.get("target_pos", [0.0, 0.0]), Vector2.ZERO)
		projectile_manager.projectiles.append(pc)

	# Restore DefenseBlocks
	defense_blocks.reset()
	var db_block: Dictionary = state.get("defense_blocks", {}) as Dictionary
	var raw_burn: Dictionary = db_block.get("burning_entities", {}) as Dictionary
	for eid_key: Variant in raw_burn.keys():
		defense_blocks.burning_entities[int(eid_key)] = (raw_burn[eid_key] as Dictionary).duplicate(true)
	var raw_shields: Dictionary = db_block.get("shields", {}) as Dictionary
	for eid_key: Variant in raw_shields.keys():
		defense_blocks.shields[int(eid_key)] = (raw_shields[eid_key] as Dictionary).duplicate(true)

	_state_imported = true


func _spawn_initial_portals(world: SimWorld) -> void:
	if world == null or world.grid == null:
		return
	if not ("portal_spawns" in world.grid):
		return
	var raw_spawns: Variant = world.grid.get("portal_spawns")
	if not (raw_spawns is Array):
		return
	var spawn_arr: Array = raw_spawns as Array
	if spawn_arr.is_empty():
		return

	for item_var: Variant in spawn_arr:
		var tile := Vector2i(-1, -1)
		var domain_str: String = ""
		if item_var is Vector2i:
			tile = item_var as Vector2i
		elif item_var is Dictionary:
			var d: Dictionary = item_var as Dictionary
			tile = _parse_vec2i(d.get("tile", d.get("pos", [-1, -1])), Vector2i(-1, -1))
			domain_str = str(d.get("domain", d.get("type", "")))
		elif item_var is Array:
			tile = _parse_vec2i(item_var, Vector2i(-1, -1))

		if not world.grid.in_bounds(tile):
			continue
		if domain_str.is_empty():
			var is_w: bool = false
			if world.grid.has_method("is_deep_ocean_tile") and bool(world.grid.call("is_deep_ocean_tile", tile)):
				is_w = true
			elif world.grid.has_method("is_shallow_water_tile") and bool(world.grid.call("is_shallow_water_tile", tile)):
				is_w = true
			elif world.grid.has_method("is_water_tile") and bool(world.grid.call("is_water_tile", tile)):
				is_w = true
			domain_str = "naval" if is_w else "ground"
		elif domain_str == "land":
			domain_str = "ground"

		var pos_px := Vector2((float(tile.x) + 0.5) * SimWorld.TILE_SIZE, (float(tile.y) + 0.5) * SimWorld.TILE_SIZE)
		var p_uid: int = enemy_manager.spawn_enemy(world, "enemy_portal", pos_px, domain_str)
		if p_uid != -1:
			_portal_meta.append({ "uid": p_uid, "tile": tile, "domain": domain_str })
	initial_portal_count = _portal_meta.size()


func _dict_int_keys_to_str(d: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k_var: Variant in d.keys():
		var val: Variant = d[k_var]
		out[str(int(k_var))] = (val as Dictionary).duplicate(true) if val is Dictionary else val
	return out


func _parse_vec2i(raw: Variant, fallback: Vector2i) -> Vector2i:
	if raw is Vector2i:
		return raw as Vector2i
	if raw is Array:
		var a: Array = raw as Array
		if a.size() >= 2:
			return Vector2i(int(a[0]), int(a[1]))
	return fallback


func _parse_vec2(raw: Variant, fallback: Vector2) -> Vector2:
	if raw is Vector2:
		return raw as Vector2
	if raw is Array:
		var a: Array = raw as Array
		if a.size() >= 2:
			return Vector2(float(a[0]), float(a[1]))
	return fallback


func _read_json_file(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var text: String = f.get_as_text()
	f.close()
	return JSON.parse_string(text)
