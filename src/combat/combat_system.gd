class_name CombatSystem
extends RefCounted

# Central Combat & AI coordinator implementing contracts/SIM_API.md Section 4.
# 100% headless Typed GDScript, deterministic 60 TPS via SimWorld.step_tick().

var flow_field: FlowField = FlowField.new()
var wave_manager: WaveManager = WaveManager.new()
var enemy_manager: EnemyManager = EnemyManager.new()
var defense_blocks: DefenseBlocks = DefenseBlocks.new()

var combat_data: Dictionary = {}
var robot_definitions: Dictionary = {}
var robot_stations: Dictionary = {}
var base_unit_cap: int = 4

var units: Dictionary = {} # unit_id (int) -> Dictionary (populated in Task 3.3)
var projectiles: Array[Dictionary] = []
var game_result: String = "PLAYING" # "PLAYING" | "VICTORY" | "DEFEAT"

var _world_ref: SimWorld = null
var _data_loaded: bool = false
var _last_has_radar: bool = false
var _last_synced_entity_count: int = -1
var _last_synced_obstacle_version: int = -1


static func compute_damage(damage: float, target_armor: float, armor_pierce: float = 0.0) -> float:
	return maxf(1.0, damage - maxf(0.0, target_armor - armor_pierce))


func load_data(data_dir: String = "res://data") -> Error:
	var combat_json: Variant = _read_json_file(data_dir.path_join("combat.json"))
	if combat_json == null or not (combat_json is Dictionary):
		return ERR_FILE_CANT_OPEN
	combat_data = combat_json as Dictionary
	enemy_manager.load_from_combat_data(combat_data)
	defense_blocks.load_from_combat_data(combat_data)

	var waves_json: Variant = _read_json_file(data_dir.path_join("waves.json"))
	if waves_json == null or not (waves_json is Dictionary):
		return ERR_FILE_CANT_OPEN
	wave_manager.load_from_json(waves_json as Dictionary)

	var robots_json: Variant = _read_json_file(data_dir.path_join("robots.json"))
	if robots_json == null or not (robots_json is Dictionary):
		return ERR_FILE_CANT_OPEN
	var rdict: Dictionary = robots_json as Dictionary
	base_unit_cap = int(rdict.get("base_unit_cap", 4))
	robot_definitions.clear()
	for u_var: Variant in (rdict.get("units", []) as Array):
		var u: Dictionary = u_var as Dictionary
		var uid: String = str(u.get("unit_id", ""))
		if not uid.is_empty():
			robot_definitions[uid] = u
	robot_stations.clear()
	for s_var: Variant in (rdict.get("stations", []) as Array):
		var s: Dictionary = s_var as Dictionary
		var sid: String = str(s.get("building_id", ""))
		if not sid.is_empty():
			robot_stations[sid] = s

	_data_loaded = true
	return OK


func init(world: SimWorld) -> void:
	if not _data_loaded:
		load_data("res://data")
	_world_ref = world
	game_result = "PLAYING"
	units.clear()
	projectiles.clear()
	enemy_manager.reset()
	defense_blocks.reset()
	flow_field.invalidate()
	_last_synced_entity_count = -1
	_last_synced_obstacle_version = -1

	if world != null:
		_sync_world_entities(world)
		flow_field.ensure_up_to_date(world, defense_blocks)
		_last_has_radar = defense_blocks.has_active_radar(world)
	wave_manager.init(world)


func set_campaign_max_wave(max_wave: int) -> void:
	wave_manager.campaign_max_wave = maxi(1, max_wave)


func step_tick(world: SimWorld) -> void:
	if world == null:
		return
	if _world_ref != world:
		init(world)

	if game_result != "PLAYING":
		return

	_sync_world_entities(world)
	flow_field.ensure_up_to_date(world, defense_blocks)
	_last_has_radar = defense_blocks.has_active_radar(world)

	var dt: float = SimWorld.SIM_DT
	wave_manager.step(world, enemy_manager, dt)
	enemy_manager.step(world, flow_field, defense_blocks, projectiles, self, dt)
	defense_blocks.step_traps_and_mines(world, enemy_manager.enemies, self)
	defense_blocks.step_burning_entities(world, dt, self)
	defense_blocks.step_m2_m3_defenses(world, dt)
	_step_projectiles(world, dt)

	# Check Defeat (C1 Core destroyed)
	if not world.entities.has(world.core_entity_id) or float((world.entities[world.core_entity_id] as Dictionary).get("hp", 0.0)) <= 0.0:
		game_result = "DEFEAT"
		world.game_over.emit("DEFEAT", "C1 Core destroyed")
		return

	# Check Victory (all configured campaign waves spawned and all enemies eliminated)
	if wave_manager.all_waves_spawned() and enemy_manager.get_active_count() == 0:
		game_result = "VICTORY"
		world.game_over.emit("VICTORY", "All waves cleared")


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
		u["cmd_target_pos"] = target_pos
		u["cmd_target_entity_id"] = target_entity_id


func call_next_wave_early() -> bool:
	if game_result != "PLAYING" or _world_ref == null:
		return false
	return wave_manager.call_next_wave_early(_world_ref)


func get_combat_snapshot() -> Dictionary:
	return {
		"wave_index": wave_manager.current_wave_index,
		"wave_countdown": wave_manager.wave_countdown,
		"active_enemies": enemy_manager.get_active_count(),
		"next_wave_direction": wave_manager.get_next_wave_direction(),
		"next_wave_preview": wave_manager.get_next_wave_preview(),
		"has_radar": _last_has_radar,
		"game_result": game_result,
	}


func get_enemies_snapshot() -> Array[Dictionary]:
	return enemy_manager.get_snapshot()


func get_units_snapshot() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for uid_var: Variant in units.keys():
		var u: Dictionary = units[uid_var] as Dictionary
		out.append({
			"unit_id": int(uid_var),
			"type_id": str(u.get("unit_id", "")),
			"is_air": int(u.get("layer", 1)) == 2,
			"position": u.get("position", Vector2.ZERO) as Vector2,
			"size_px": float(u.get("size_px", 20.0)),
			"hp": float(u.get("hp", 100.0)),
			"max_hp": float(u.get("max_hp", 100.0)),
			"cmd_type": str(u.get("cmd_type", "rally_default")),
		})
	return out


func get_projectiles_snapshot() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.resize(projectiles.size())
	for i: int in range(projectiles.size()):
		var p: Dictionary = projectiles[i]
		out[i] = {
			"position": p.get("position", Vector2.ZERO) as Vector2,
			"is_enemy": bool(p.get("is_enemy", false)),
			"interceptable": bool(p.get("interceptable", false)),
		}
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
	world.entities.erase(entity_id)
	world.building_warnings.erase(entity_id)
	defense_blocks.extinguish_entity(entity_id)
	defense_blocks.shields.erase(entity_id)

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


func _step_projectiles(world: SimWorld, dt: float) -> void:
	if projectiles.is_empty():
		return
	var write_idx: int = 0
	for i: int in range(projectiles.size()):
		var p: Dictionary = projectiles[i]
		if float(p.get("hp", 1.0)) <= 0.0:
			continue
		var pos: Vector2 = p.get("position", Vector2.ZERO) as Vector2
		var target_pos: Vector2 = p.get("target_pos", pos) as Vector2
		var target_eid: int = int(p.get("target_eid", -1))

		if bool(p.get("is_enemy", false)) and target_eid != -1 and world.entities.has(target_eid):
			var ent: Dictionary = world.entities[target_eid] as Dictionary
			var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
			var size: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
			target_pos = Vector2(
				(float(origin.x) + float(size.x) * 0.5) * SimWorld.TILE_SIZE,
				(float(origin.y) + float(size.y) * 0.5) * SimWorld.TILE_SIZE
			)
			p["target_pos"] = target_pos

		var delta: Vector2 = target_pos - pos
		var dist: float = delta.length()
		var step_dist: float = float(p.get("speed_px_s", 360.0)) * dt
		if dist <= step_dist + 4.0:
			# Projectile hit
			if bool(p.get("is_enemy", false)):
				if target_eid != -1 and world.entities.has(target_eid):
					damage_entity(
						world,
						target_eid,
						float(p.get("damage", 10.0)),
						float(p.get("armor_pierce", 0.0)),
						false,
						false
					)
			continue

		p["position"] = pos + (delta / dist) * step_dist
		if write_idx != i:
			projectiles[write_idx] = p
		write_idx += 1

	if write_idx < projectiles.size():
		projectiles.resize(write_idx)


func _read_json_file(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var text: String = f.get_as_text()
	f.close()
	return JSON.parse_string(text)
