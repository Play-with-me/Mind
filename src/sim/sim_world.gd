class_name SimWorld
extends RefCounted

# --- Constants matching contracts/ENGINE_SPEC.md & contracts/SIM_API.md ---
const TILE_SIZE: float = 32.0
const SIM_TPS: int = 60
const SIM_DT: float = 1.0 / 60.0
const REFUND_RATIO: float = 0.70

const BASE_CORE_CAPACITY: int = 1000
const V14_STORAGE_BONUS: int = 1000
const CORE_VISION_RADIUS: int = 16
const DEFAULT_BUILDING_VISION_RADIUS: int = 6
const RADAR_VISION_RADIUS: int = 28

enum Direction { EAST = 0, SOUTH = 1, WEST = 2, NORTH = 3 }
enum Layer { LAYER_FLUID = 0, LAYER_GROUND = 1, LAYER_AIR = 2 }
enum FogState { UNEXPLORED = 0, EXPLORED = 1, VISIBLE = 2 }

# --- Event-Driven Signals for HUD (contracts/SIM_API.md Section 5) ---
signal core_inventory_changed(resource_id: String, new_amount: int, capacity: int)
signal power_grid_changed(summary: Dictionary)
signal tech_node_revealed(node_id: String)
signal tech_node_unlocked(node_id: String)
signal wave_state_changed(wave_index: int, countdown: float, warning_dir: Vector2i)
signal building_warning_changed(entity_id: int, warnings: Array)
signal game_over(result: String, reason: String)

# --- Loaded Data (100% data-driven from data/*.json) ---
var resources_by_id: Dictionary = {}
var biomes_data: Array = []
var biomes_by_id: Dictionary = {}
var buildings_by_id: Dictionary = {}
var recipes_by_id: Dictionary = {}
var tech_nodes_by_id: Dictionary = {}

# --- Simulation State ---
var seed_val: int = 0
var tick_count: int = 0
var grid: SimGridMap = SimGridMap.new()
var fog: FogOfWar = FogOfWar.new()
var drone: PlayerDrone = PlayerDrone.new()

var core_entity_id: int = -1
var core_origin: Vector2i = Vector2i.ZERO
var core_size: Vector2i = Vector2i(5, 5)
var core_inventory: Dictionary = {}
var core_capacity: int = BASE_CORE_CAPACITY

var _next_entity_id: int = 1
var entities: Dictionary = {}
var building_warnings: Dictionary = {}

# Tech Tree A+B (Reveal on resource discovery + Unlock by spending Core resources)
var discovered_resources: Dictionary = {}
var revealed_techs: Dictionary = {}
var unlocked_techs: Dictionary = {}

var _power_summary: Dictionary = {
	"supply_kw": 0.0,
	"demand_kw": 0.0,
	"efficiency": 1.0,
	"stored_kj": 0.0,
	"max_kj": 0.0,
	"is_brownout": false,
}

# Optional combat hook owned by Dept 3 (CombatSystem)
var combat_system: RefCounted = null


func load_data(data_dir: String = "res://data") -> Error:
	resources_by_id.clear()
	biomes_data.clear()
	biomes_by_id.clear()
	buildings_by_id.clear()
	recipes_by_id.clear()
	tech_nodes_by_id.clear()

	var res_json: Variant = _read_json_file(data_dir.path_join("resources.json"))
	if res_json == null or not (res_json is Dictionary):
		return ERR_FILE_CANT_OPEN
	var res_list: Array = (res_json as Dictionary).get("resources", []) as Array
	for r_var: Variant in res_list:
		var r: Dictionary = r_var as Dictionary
		var rid: String = str(r.get("id", ""))
		if not rid.is_empty():
			resources_by_id[rid] = r

	var biome_json: Variant = _read_json_file(data_dir.path_join("biomes.json"))
	if biome_json == null or not (biome_json is Dictionary):
		return ERR_FILE_CANT_OPEN
	biomes_data = (biome_json as Dictionary).get("biomes", []) as Array
	for b_var: Variant in biomes_data:
		var b: Dictionary = b_var as Dictionary
		var bid: String = str(b.get("id", ""))
		if not bid.is_empty():
			biomes_by_id[bid] = b

	# Optional data files delivered by Dept 1 (Task 1.2+)
	var bldg_json: Variant = _read_json_file(data_dir.path_join("buildings.json"))
	if bldg_json is Dictionary:
		var b_list: Array = (bldg_json as Dictionary).get("buildings", []) as Array
		for b_var: Variant in b_list:
			var b: Dictionary = b_var as Dictionary
			var bid: String = str(b.get("building_id", b.get("id", "")))
			if not bid.is_empty():
				buildings_by_id[bid] = b

	var rec_json: Variant = _read_json_file(data_dir.path_join("recipes.json"))
	if rec_json is Dictionary:
		var rec_list: Array = (rec_json as Dictionary).get("recipes", []) as Array
		for rec_var: Variant in rec_list:
			var rec: Dictionary = rec_var as Dictionary
			var rid: String = str(rec.get("id", ""))
			if not rid.is_empty():
				recipes_by_id[rid] = rec

	var tech_json: Variant = _read_json_file(data_dir.path_join("tech_tree.json"))
	if tech_json is Dictionary:
		var t_list: Array = (tech_json as Dictionary).get("nodes", []) as Array
		for t_var: Variant in t_list:
			var t: Dictionary = t_var as Dictionary
			var tid: String = str(t.get("id", ""))
			if not tid.is_empty():
				tech_nodes_by_id[tid] = t

	# Minimal structural fallback for C1 Core only when buildings.json is not yet present
	if not buildings_by_id.has("C1"):
		buildings_by_id["C1"] = {
			"building_id": "C1",
			"gdd_code": "C1",
			"tier": 0,
			"layer": Layer.LAYER_GROUND,
			"size": [5, 5],
			"cost": {},
			"vision_radius": CORE_VISION_RADIUS,
		}

	return OK


func register_building_def(def: Dictionary) -> void:
	var bid: String = str(def.get("building_id", def.get("id", "")))
	if not bid.is_empty():
		buildings_by_id[bid] = def


func register_tech_node(node: Dictionary) -> void:
	var tid: String = str(node.get("id", ""))
	if not tid.is_empty():
		tech_nodes_by_id[tid] = node


func init_world(p_seed_val: int, map_size: Vector2i = Vector2i(128, 128)) -> void:
	seed_val = p_seed_val
	tick_count = 0
	_next_entity_id = 1
	entities.clear()
	building_warnings.clear()
	core_inventory.clear()
	core_capacity = BASE_CORE_CAPACITY
	discovered_resources.clear()
	revealed_techs.clear()
	unlocked_techs.clear()

	var biome_ids: Array[String] = []
	for b_var: Variant in biomes_data:
		biome_ids.append(str((b_var as Dictionary).get("id", "")))
	if biome_ids.is_empty():
		biome_ids.append("plains_forest")

	grid.setup(map_size, biome_ids)
	fog.setup(map_size)

	var c_def: Dictionary = buildings_by_id.get("C1", {}) as Dictionary
	core_size = _parse_size(c_def.get("size", [5, 5]))
	core_origin = Vector2i(
		maxi(0, (map_size.x - core_size.x) / 2),
		maxi(0, (map_size.y - core_size.y) / 2)
	)

	MapGen.generate(grid, biomes_data, seed_val, core_origin, core_size)

	core_entity_id = _create_entity("C1", core_origin, Direction.EAST)

	# Minimal T0 starter stock so player can immediately build without softlock
	core_try_insert("wood", 60)
	core_try_insert("stone", 60)

	var spawn_px: Vector2 = Vector2(
		(float(core_origin.x) + float(core_size.x) * 0.5) * TILE_SIZE,
		(float(core_origin.y) + float(core_size.y) * 0.5) * TILE_SIZE
	)
	drone.setup(spawn_px)
	_refresh_fog()


func step_tick() -> void:
	tick_count += 1
	var world_bounds_px: Vector2 = Vector2(float(grid.width) * TILE_SIZE, float(grid.height) * TILE_SIZE)
	drone.step(SIM_DT, world_bounds_px, self)
	_refresh_fog()

	if combat_system != null and combat_system.has_method("step_tick"):
		combat_system.call("step_tick", self)


func can_place_building(building_id: String, origin: Vector2i, _dir: int) -> Dictionary:
	if not buildings_by_id.has(building_id):
		return { "ok": false, "reason": "UNKNOWN_BUILDING", "blocked_tiles": [] as Array[Vector2i] }

	var def: Dictionary = buildings_by_id[building_id] as Dictionary
	var tech_req: String = str(def.get("tech_node", ""))
	if not tech_req.is_empty() and not unlocked_techs.has(tech_req):
		return { "ok": false, "reason": "TECH_LOCKED", "blocked_tiles": [] as Array[Vector2i] }

	var layer: int = int(def.get("layer", Layer.LAYER_GROUND))
	var size: Vector2i = _parse_size(def.get("size", [1, 1]))
	var blocked: Array[Vector2i] = grid.check_rect_free(origin, size, layer)
	if not blocked.is_empty():
		return { "ok": false, "reason": "TILE_OCCUPIED", "blocked_tiles": blocked }

	# Check required resources in Core
	var cost: Dictionary = def.get("cost", {}) as Dictionary
	for res_id_var: Variant in cost.keys():
		var res_id: String = str(res_id_var)
		var needed: int = int(cost[res_id_var])
		if int(core_inventory.get(res_id, 0)) < needed:
			return { "ok": false, "reason": "INSUFFICIENT_RESOURCES", "blocked_tiles": [] as Array[Vector2i] }

	# Optional terrain checks driven by building definition flags
	if bool(def.get("requires_water", false)):
		for dy: int in range(size.y):
			for dx: int in range(size.x):
				if not grid.is_water_tile(Vector2i(origin.x + dx, origin.y + dy)):
					return { "ok": false, "reason": "REQUIRES_WATER", "blocked_tiles": [] as Array[Vector2i] }

	if bool(def.get("requires_deposit", false)):
		var found_dep: bool = false
		for dy: int in range(size.y):
			for dx: int in range(size.x):
				var dep: String = grid.get_deposit(Vector2i(origin.x + dx, origin.y + dy))
				if not dep.is_empty() and dep != "water" and dep != "lava":
					found_dep = true
					break
		if not found_dep:
			return { "ok": false, "reason": "REQUIRES_DEPOSIT", "blocked_tiles": [] as Array[Vector2i] }

	return { "ok": true, "reason": "", "blocked_tiles": [] as Array[Vector2i] }


func queue_build(building_id: String, origin: Vector2i, dir: int) -> int:
	var check: Dictionary = can_place_building(building_id, origin, dir)
	if not bool(check.get("ok", false)):
		return -1
	return drone.enqueue_build(building_id, origin, dir % 4)


func queue_deconstruct(tile: Vector2i, layer: int) -> bool:
	var eid: int = grid.get_entity_at(tile, layer)
	if eid == -1 or eid == core_entity_id:
		return false
	drone.enqueue_deconstruct(tile, layer)
	return true


func execute_build_plan(building_id: String, origin: Vector2i, dir: int) -> int:
	var check: Dictionary = can_place_building(building_id, origin, dir)
	if not bool(check.get("ok", false)):
		return -1
	var def: Dictionary = buildings_by_id[building_id] as Dictionary
	var cost: Dictionary = def.get("cost", {}) as Dictionary
	for res_id_var: Variant in cost.keys():
		var res_id: String = str(res_id_var)
		var amount: int = int(cost[res_id_var])
		_core_consume(res_id, amount)
	var eid: int = _create_entity(building_id, origin, dir % 4)
	_recompute_core_capacity()
	return eid


func execute_deconstruct_plan(tile: Vector2i, layer: int) -> bool:
	var eid: int = grid.get_entity_at(tile, layer)
	if eid == -1 or eid == core_entity_id or not entities.has(eid):
		return false
	var ent: Dictionary = entities[eid] as Dictionary
	var bid: String = str(ent.get("building_id", ""))
	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var size: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
	var def: Dictionary = buildings_by_id.get(bid, {}) as Dictionary
	var cost: Dictionary = def.get("cost", {}) as Dictionary

	grid.clear_entity_rect(origin, size, layer, eid)
	entities.erase(eid)
	building_warnings.erase(eid)

	# Refund exact floor(cost * 0.70) per GDD v1.1
	for res_id_var: Variant in cost.keys():
		var res_id: String = str(res_id_var)
		var refund: int = int(floor(float(int(cost[res_id_var])) * REFUND_RATIO))
		if refund > 0:
			core_try_insert(res_id, refund)

	_recompute_core_capacity()
	return true


func set_building_recipe(entity_id: int, recipe_id: String) -> bool:
	if not entities.has(entity_id):
		return false
	var ent: Dictionary = entities[entity_id] as Dictionary
	ent["recipe_id"] = recipe_id
	var buffer: Dictionary = ent.get("input_buffer", {}) as Dictionary
	for res_id_var: Variant in buffer.keys():
		var res_id: String = str(res_id_var)
		var amt: int = int(buffer[res_id_var])
		if amt > 0:
			core_try_insert(res_id, amt)
	buffer.clear()
	ent["input_buffer"] = buffer
	return true


func set_building_mode(entity_id: int, mode: String, filter_resource_id: String = "") -> bool:
	if not entities.has(entity_id):
		return false
	var ent: Dictionary = entities[entity_id] as Dictionary
	ent["mode"] = mode
	ent["filter_resource_id"] = filter_resource_id
	return true


func set_player_drone_input(move_dir: Vector2, mine_tile: Vector2i) -> void:
	drone.set_input(move_dir, mine_tile)


func can_drone_mine_resource(resource_id: String) -> bool:
	if resource_id.is_empty() or not resources_by_id.has(resource_id):
		return false
	var res: Dictionary = resources_by_id[resource_id] as Dictionary
	if str(res.get("state", "solid")) != "solid":
		return false
	var phys: Dictionary = res.get("physics", {}) as Dictionary
	return int(phys.get("mine_hardness", 1)) <= 1


func core_try_insert(resource_id: String, amount: int) -> int:
	if resource_id.is_empty() or amount <= 0:
		return 0
	var current: int = int(core_inventory.get(resource_id, 0))
	var free_space: int = maxi(0, core_capacity - current)
	if free_space <= 0:
		# Full Core returns 0 -> belts MUST stop (backpressure)
		return 0
	var inserted: int = mini(amount, free_space)
	var new_amount: int = current + inserted
	core_inventory[resource_id] = new_amount
	_on_resource_discovered(resource_id)
	core_inventory_changed.emit(resource_id, new_amount, core_capacity)
	return inserted


func _core_consume(resource_id: String, amount: int) -> void:
	if amount <= 0:
		return
	var current: int = int(core_inventory.get(resource_id, 0))
	var new_amount: int = maxi(0, current - amount)
	core_inventory[resource_id] = new_amount
	core_inventory_changed.emit(resource_id, new_amount, core_capacity)


func _on_resource_discovered(resource_id: String) -> void:
	if discovered_resources.has(resource_id):
		return
	discovered_resources[resource_id] = true
	for tid_var: Variant in tech_nodes_by_id.keys():
		var tid: String = str(tid_var)
		if revealed_techs.has(tid):
			continue
		var node: Dictionary = tech_nodes_by_id[tid] as Dictionary
		var triggers: Array = node.get("reveal_resources", []) as Array
		if triggers.has(resource_id):
			revealed_techs[tid] = true
			tech_node_revealed.emit(tid)


func unlock_tech_node(node_id: String) -> bool:
	if not tech_nodes_by_id.has(node_id):
		return false
	if unlocked_techs.has(node_id):
		return true
	if not revealed_techs.has(node_id):
		return false

	var node: Dictionary = tech_nodes_by_id[node_id] as Dictionary
	var req_nodes: Array = node.get("requires", []) as Array
	for r_var: Variant in req_nodes:
		if not unlocked_techs.has(str(r_var)):
			return false

	var cost: Dictionary = node.get("cost", {}) as Dictionary
	for res_id_var: Variant in cost.keys():
		var res_id: String = str(res_id_var)
		if int(core_inventory.get(res_id, 0)) < int(cost[res_id_var]):
			return false

	for res_id_var: Variant in cost.keys():
		_core_consume(str(res_id_var), int(cost[res_id_var]))

	unlocked_techs[node_id] = true
	tech_node_unlocked.emit(node_id)
	return true


func get_core_inventory() -> Dictionary:
	return core_inventory.duplicate()


func get_core_capacity() -> int:
	return core_capacity


func get_tile_snapshot(tile: Vector2i) -> Dictionary:
	if not grid.in_bounds(tile):
		return {}
	return {
		"tile": tile,
		"biome_id": grid.get_biome_id(tile),
		"deposit": grid.get_deposit(tile),
		"fog_state": fog.get_state(tile),
		"layer_fluid": grid.get_entity_at(tile, Layer.LAYER_FLUID),
		"layer_ground": grid.get_entity_at(tile, Layer.LAYER_GROUND),
		"layer_air": grid.get_entity_at(tile, Layer.LAYER_AIR),
	}


func get_fog_grid() -> PackedByteArray:
	return fog.get_grid()


func get_power_summary() -> Dictionary:
	return _power_summary.duplicate()


func get_building_warnings(entity_id: int) -> Array[String]:
	if not building_warnings.has(entity_id):
		return [] as Array[String]
	return (building_warnings[entity_id] as Array[String]).duplicate()


func get_entity(entity_id: int) -> Dictionary:
	if not entities.has(entity_id):
		return {}
	return entities[entity_id] as Dictionary


func _create_entity(building_id: String, origin: Vector2i, dir: int) -> int:
	var def: Dictionary = buildings_by_id[building_id] as Dictionary
	var layer: int = int(def.get("layer", Layer.LAYER_GROUND))
	var size: Vector2i = _parse_size(def.get("size", [1, 1]))
	var eid: int = _next_entity_id
	_next_entity_id += 1

	var vision_r: int = int(def.get("vision_radius", DEFAULT_BUILDING_VISION_RADIUS))
	if building_id == "C1":
		vision_r = CORE_VISION_RADIUS
	elif building_id == "T5":
		vision_r = RADAR_VISION_RADIUS

	entities[eid] = {
		"entity_id": eid,
		"building_id": building_id,
		"origin": origin,
		"size": size,
		"layer": layer,
		"dir": dir,
		"hp": float(def.get("max_hp", 100.0)),
		"max_hp": float(def.get("max_hp", 100.0)),
		"vision_radius": vision_r,
		"recipe_id": "",
		"mode": "",
		"filter_resource_id": "",
		"input_buffer": {},
		"output_buffer": {},
	}
	building_warnings[eid] = [] as Array[String]
	grid.set_entity_rect(origin, size, layer, eid)
	return eid


func _recompute_core_capacity() -> void:
	var cap: int = BASE_CORE_CAPACITY
	var seen_v14: Dictionary = {}
	for y: int in range(core_origin.y - 1, core_origin.y + core_size.y + 1):
		for x: int in range(core_origin.x - 1, core_origin.x + core_size.x + 1):
			var on_x_edge: bool = x == core_origin.x - 1 or x == core_origin.x + core_size.x
			var on_y_edge: bool = y == core_origin.y - 1 or y == core_origin.y + core_size.y
			if on_x_edge and on_y_edge:
				continue
			var eid: int = grid.get_entity_at(Vector2i(x, y), Layer.LAYER_GROUND)
			if eid != -1 and eid != core_entity_id and not seen_v14.has(eid):
				var ent: Dictionary = entities.get(eid, {}) as Dictionary
				if str(ent.get("building_id", "")) == "V14":
					seen_v14[eid] = true
					cap += V14_STORAGE_BONUS
	core_capacity = cap


func _refresh_fog() -> void:
	var sources: Array[Dictionary] = []
	for ent_var: Variant in entities.values():
		var ent: Dictionary = ent_var as Dictionary
		var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
		var size: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
		var center: Vector2i = Vector2i(origin.x + size.x / 2, origin.y + size.y / 2)
		sources.append({
			"tile": center,
			"radius": int(ent.get("vision_radius", DEFAULT_BUILDING_VISION_RADIUS)),
		})
	if drone.alive:
		sources.append({
			"tile": drone.get_tile(),
			"radius": PlayerDrone.VISION_RADIUS_TILES,
		})
	fog.update_vision(sources)


func _parse_size(raw_size: Variant) -> Vector2i:
	if raw_size is Vector2i:
		return raw_size as Vector2i
	if raw_size is Array:
		var arr: Array = raw_size as Array
		if arr.size() >= 2:
			return Vector2i(maxi(1, int(arr[0])), maxi(1, int(arr[1])))
		if arr.size() == 1:
			var s: int = maxi(1, int(arr[0]))
			return Vector2i(s, s)
	return Vector2i.ONE


func _read_json_file(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var text: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	return parsed
