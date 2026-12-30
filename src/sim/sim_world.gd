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
signal drone_mined_resource(resource_id: String, tile: Vector2i, amount: int)
signal building_constructed(entity_id: int, building_id: String, origin: Vector2i, size: Vector2i)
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
var belts: SimBelts = SimBelts.new()
var fluids: SimFluids = SimFluids.new()
var extractors: SimExtractors = SimExtractors.new()
var crafters: SimCrafters = SimCrafters.new()
var generators: SimGenerators = SimGenerators.new()
var power_grid: SimPowerGrid = SimPowerGrid.new()

var core_entity_id: int = -1
var core_origin: Vector2i = Vector2i.ZERO
var core_size: Vector2i = Vector2i(5, 5)
var core_inventory: Dictionary = {}
var core_capacity: int = BASE_CORE_CAPACITY

var _next_entity_id: int = 1
var entities: Dictionary = {}
var building_warnings: Dictionary = {}

# Cached entity-id arrays per category (maintained on place/remove/import for fast step_tick)
var extractor_eids: Array[int] = []
var crafter_eids: Array[int] = []
var cooler_eids: Array[int] = []
var generator_eids: Array[int] = []
var belt_eids: Array[int] = []
var fluid_eids: Array[int] = []
var unloader_eids: Array[int] = []
var machine_output_eids: Array[int] = []
var radar_eids: Array[int] = []

# Tech Tree A+B (Reveal on resource discovery + Unlock by spending Core resources)
var sandbox_mode: bool = false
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

var _fog_static_dirty: bool = true
var _last_radar_power_sig: int = -1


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
			var b: Dictionary = _normalize_building_def(b_var as Dictionary)
			var bid: String = str(b.get("building_id", b.get("id", "")))
			if not bid.is_empty():
				buildings_by_id[bid] = b

	var rec_json: Variant = _read_json_file(data_dir.path_join("recipes.json"))
	if rec_json is Dictionary:
		var rec_list: Array = (rec_json as Dictionary).get("recipes", []) as Array
		for rec_var: Variant in rec_list:
			var rec: Dictionary = rec_var as Dictionary
			var rid: String = str(rec.get("recipe_id", rec.get("id", "")))
			if not rid.is_empty():
				recipes_by_id[rid] = rec

	var tech_json: Variant = _read_json_file(data_dir.path_join("tech_tree.json"))
	if tech_json is Dictionary:
		var t_list: Array = (tech_json as Dictionary).get("nodes", []) as Array
		for t_var: Variant in t_list:
			var t: Dictionary = _normalize_tech_node(t_var as Dictionary)
			var tid: String = str(t.get("node_id", t.get("id", "")))
			if not tid.is_empty():
				tech_nodes_by_id[tid] = t

	var robots_json: Variant = _read_json_file(data_dir.path_join("robots.json"))
	if robots_json is Dictionary:
		var pd_cfg: Variant = (robots_json as Dictionary).get("player_drone", {})
		if pd_cfg is Dictionary:
			drone.load_weapon_config(pd_cfg as Dictionary)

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
	var norm: Dictionary = _normalize_building_def(def)
	var bid: String = str(norm.get("building_id", norm.get("id", "")))
	if not bid.is_empty():
		buildings_by_id[bid] = norm


func register_tech_node(node: Dictionary) -> void:
	var norm: Dictionary = _normalize_tech_node(node)
	var tid: String = str(norm.get("node_id", norm.get("id", "")))
	if not tid.is_empty():
		tech_nodes_by_id[tid] = norm


func init_world(p_seed_val: int, map_size: Vector2i = Vector2i(192, 128)) -> void:
	seed_val = p_seed_val
	tick_count = 0
	_next_entity_id = 1
	entities.clear()
	building_warnings.clear()
	clear_entity_caches()
	core_inventory.clear()
	core_capacity = BASE_CORE_CAPACITY
	discovered_resources.clear()
	revealed_techs.clear()
	unlocked_techs.clear()
	belts.reset()
	fluids.reset()
	extractors.reset()
	crafters.reset()
	generators.reset()
	power_grid.reset()

	# Auto-reveal and auto-unlock all tech nodes enabled by default (or all in sandbox_mode)
	for tid_var: Variant in tech_nodes_by_id.keys():
		var tid: String = str(tid_var)
		var node: Dictionary = tech_nodes_by_id[tid] as Dictionary
		if sandbox_mode or bool(node.get("unlocked_by_default", false)):
			revealed_techs[tid] = true
			unlocked_techs[tid] = true

	var biome_ids: Array[String] = []
	for b_var: Variant in biomes_data:
		biome_ids.append(str((b_var as Dictionary).get("id", "")))
	if biome_ids.is_empty():
		biome_ids.append("plains_forest")

	grid.setup(map_size, biome_ids)
	fog.setup(map_size)
	_fog_static_dirty = true
	_last_radar_power_sig = -1

	var c_def: Dictionary = buildings_by_id.get("C1", {}) as Dictionary
	core_size = _parse_size(c_def.get("size", [5, 5]))
	core_origin = Vector2i(
		maxi(0, (map_size.x - core_size.x) / 2),
		clampi(int(float(map_size.y) * 0.35) - core_size.y / 2, 0, maxi(0, map_size.y - core_size.y))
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
	_refresh_eligible_reveals()


func step_tick() -> void:
	tick_count += 1
	var world_bounds_px: Vector2 = Vector2(float(grid.width) * TILE_SIZE, float(grid.height) * TILE_SIZE)
	drone.step(SIM_DT, world_bounds_px, self)
	generators.step_tick(self, SIM_DT)
	power_grid.step_tick(self, SIM_DT)
	extractors.step_tick(self, SIM_DT)
	belts.step_tick(self, SIM_DT)
	fluids.step_tick(self, SIM_DT)
	crafters.step_tick(self, SIM_DT)
	_refresh_fog()

	if combat_system != null and combat_system.has_method("step_tick"):
		combat_system.call("step_tick", self)


func can_place_building(building_id: String, origin: Vector2i, _dir: int, layer_override: int = -1) -> Dictionary:
	var check: Dictionary = _can_place_geometry_and_rules(building_id, origin, layer_override)
	if not bool(check.get("ok", false)):
		return check

	var def: Dictionary = buildings_by_id[building_id] as Dictionary
	var layer: int = _resolve_building_layer(def, layer_override)
	var size: Vector2i = _parse_size(def.get("size", [1, 1]))
	var overlap: Array[Vector2i] = _get_pending_build_overlap_tiles(origin, size, layer)
	if not overlap.is_empty():
		return { "ok": false, "reason": "BLUEPRINT_OCCUPIED", "blocked_tiles": overlap }

	# Check required resources in Core
	if not sandbox_mode:
		var cost: Dictionary = _get_cost_dict(def.get("build_cost", def.get("cost", {})))
		for res_id_var: Variant in cost.keys():
			var res_id: String = str(res_id_var)
			var needed: int = int(cost[res_id_var])
			if int(core_inventory.get(res_id, 0)) < needed:
				return { "ok": false, "reason": "INSUFFICIENT_RESOURCES", "blocked_tiles": [] as Array[Vector2i] }

	return { "ok": true, "reason": "", "blocked_tiles": [] as Array[Vector2i] }


func _can_place_geometry_and_rules(building_id: String, origin: Vector2i, layer_override: int = -1) -> Dictionary:
	if not buildings_by_id.has(building_id):
		return { "ok": false, "reason": "UNKNOWN_BUILDING", "blocked_tiles": [] as Array[Vector2i] }

	var def: Dictionary = buildings_by_id[building_id] as Dictionary
	if not bool(def.get("buildable", true)):
		return { "ok": false, "reason": "NOT_BUILDABLE", "blocked_tiles": [] as Array[Vector2i] }
	if not sandbox_mode:
		var tech_req: String = str(def.get("tech_node_id", def.get("tech_node", "")))
		if not tech_req.is_empty() and not unlocked_techs.has(tech_req):
			return { "ok": false, "reason": "TECH_LOCKED", "blocked_tiles": [] as Array[Vector2i] }

	var layer: int = _resolve_building_layer(def, layer_override)
	var size: Vector2i = _parse_size(def.get("size", [1, 1]))
	if building_id == "V15":
		var v15_blocked: Array[Vector2i] = []
		for dy: int in range(size.y):
			for dx: int in range(size.x):
				var vt: Vector2i = Vector2i(origin.x + dx, origin.y + dy)
				if not grid.in_bounds(vt) or grid.is_pontoon_tile(vt):
					v15_blocked.append(vt)
		if not v15_blocked.is_empty():
			return { "ok": false, "reason": "TILE_OCCUPIED", "blocked_tiles": v15_blocked }
	else:
		var blocked: Array[Vector2i] = grid.check_rect_free(origin, size, layer)
		if not blocked.is_empty():
			return { "ok": false, "reason": "TILE_OCCUPIED", "blocked_tiles": blocked }

	var blocked_rock: Array[Vector2i] = []
	for dy: int in range(size.y):
		for dx: int in range(size.x):
			var t_rock: Vector2i = Vector2i(origin.x + dx, origin.y + dy)
			if grid.is_rock_wall_tile(t_rock):
				blocked_rock.append(t_rock)
	if not blocked_rock.is_empty():
		return { "ok": false, "reason": "INVALID_TERRAIN_ROCK", "blocked_tiles": blocked_rock }

	# Terrain & placement rules from buildings.json (or legacy flags)
	var placement: Dictionary = def.get("placement", {}) as Dictionary
	var terrain: Array = placement.get("terrain", []) as Array
	if terrain.is_empty() and bool(def.get("requires_water", false)):
		terrain = ["water"]

	var allow_ground: bool = terrain.is_empty() or terrain.has("ground")
	var allow_water: bool = terrain.has("water")
	var allow_shallow_water: bool = terrain.has("shallow_water") or allow_water
	var allow_deep_ocean: bool = terrain.has("deep_ocean")
	var allow_coastal: bool = terrain.has("coastal_shallows")
	var allow_water_edge: bool = terrain.has("water_edge")
	var allow_lava: bool = terrain.has("lava")
	var allow_lava_edge: bool = terrain.has("lava_edge")

	var has_water_in_footprint: bool = false
	var has_water_adj: bool = false
	var has_navigable_water: bool = false
	var has_lava_adj: bool = false

	for dy: int in range(size.y):
		for dx: int in range(size.x):
			var t: Vector2i = Vector2i(origin.x + dx, origin.y + dy)
			if grid.is_water_navigable(t):
				has_navigable_water = true
			var t_pontoon: bool = grid.is_pontoon_tile(t) and building_id != "V15"
			var t_deep: bool = grid.is_deep_ocean_tile(t)
			var t_shallow: bool = grid.is_shallow_water_tile(t) and not t_pontoon
			var t_water: bool = (grid.is_water_tile(t) or t_shallow or t_deep) and not t_pontoon
			var t_lava: bool = grid.is_lava_tile(t)
			var t_biome: String = grid.get_biome_id(t)

			if building_id == "V15":
				if t_deep:
					return { "ok": false, "reason": "INVALID_TERRAIN_DEEP_OCEAN", "blocked_tiles": [t] as Array[Vector2i] }
				if not t_shallow and not grid.is_water_tile(t):
					return { "ok": false, "reason": "REQUIRES_WATER", "blocked_tiles": [t] as Array[Vector2i] }
				continue

			if t_deep:
				has_water_in_footprint = true
				if not allow_deep_ocean:
					return { "ok": false, "reason": "INVALID_TERRAIN_DEEP_OCEAN", "blocked_tiles": [t] as Array[Vector2i] }
			elif t_shallow:
				has_water_in_footprint = true
				if not allow_shallow_water and not allow_coastal and not allow_water_edge:
					return { "ok": false, "reason": "INVALID_TERRAIN_WATER", "blocked_tiles": [t] as Array[Vector2i] }
			elif t_water:
				has_water_in_footprint = true
				if not allow_water and not allow_water_edge and not (allow_coastal and t_biome == "coastal_shallows"):
					return { "ok": false, "reason": "INVALID_TERRAIN_WATER", "blocked_tiles": [t] as Array[Vector2i] }
			elif t_lava:
				if not allow_lava:
					return { "ok": false, "reason": "INVALID_TERRAIN_LAVA", "blocked_tiles": [t] as Array[Vector2i] }
			else:
				if (allow_water or allow_shallow_water or allow_deep_ocean) and not allow_ground and not allow_water_edge and not allow_coastal:
					return { "ok": false, "reason": "REQUIRES_WATER", "blocked_tiles": [t] as Array[Vector2i] }

			for off: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nt: Vector2i = t + off
				if grid.is_water_tile(nt):
					has_water_adj = true
				if grid.is_water_navigable(nt):
					has_navigable_water = true
				if grid.is_lava_tile(nt):
					has_lava_adj = true

	if building_id == "R7" and not has_navigable_water:
		return { "ok": false, "reason": "REQUIRES_WATER_EDGE", "blocked_tiles": [] as Array[Vector2i] }

	if allow_water_edge and not allow_ground and not has_water_in_footprint and not has_water_adj:
		return { "ok": false, "reason": "REQUIRES_WATER_EDGE", "blocked_tiles": [] as Array[Vector2i] }

	var adj_dep: String = str(placement.get("adjacent_deposit", ""))
	if (allow_lava_edge and not allow_ground) or adj_dep == "lava":
		if not has_lava_adj:
			return { "ok": false, "reason": "REQUIRES_LAVA_EDGE", "blocked_tiles": [] as Array[Vector2i] }

	var req_dep: bool = bool(placement.get("requires_deposit", def.get("requires_deposit", false)))
	if req_dep:
		var deposit_tags: Array = placement.get("deposit_tags", def.get("deposit_tags", [])) as Array
		var has_hardness_cap: bool = def.has("mining_hardness_max")
		var hardness_max: int = int(def.get("mining_hardness_max", 99))
		var found_dep: bool = false
		for dy: int in range(size.y):
			for dx: int in range(size.x):
				var dep: String = grid.get_deposit(Vector2i(origin.x + dx, origin.y + dy))
				if dep.is_empty() or dep == "water" or dep == "lava":
					continue
				if resources_by_id.has(dep):
					var res_def: Dictionary = resources_by_id[dep] as Dictionary
					var phys: Dictionary = res_def.get("physics", {}) as Dictionary
					if has_hardness_cap and int(phys.get("mine_hardness", 1)) > hardness_max:
						continue
					if not deposit_tags.is_empty():
						var r_tags: Array = res_def.get("tags", []) as Array
						var tag_match: bool = false
						for dt: Variant in deposit_tags:
							if r_tags.has(dt):
								tag_match = true
								break
						if not tag_match:
							continue
				found_dep = true
				break
			if found_dep:
				break
		if not found_dep:
			return { "ok": false, "reason": "REQUIRES_DEPOSIT", "blocked_tiles": [] as Array[Vector2i] }

	return { "ok": true, "reason": "", "blocked_tiles": [] as Array[Vector2i] }


func _get_pending_build_overlap_tiles(origin: Vector2i, size: Vector2i, target_layer: int) -> Array[Vector2i]:
	var overlap: Array[Vector2i] = []
	var req_rect := Rect2i(origin, size)
	for plan: Dictionary in drone.build_queue:
		if str(plan.get("action", "")) != "build":
			continue
		if int(plan.get("layer", Layer.LAYER_GROUND)) != target_layer:
			continue
		var p_origin: Vector2i = plan.get("origin", Vector2i.ZERO) as Vector2i
		var p_size: Vector2i = plan.get("size", Vector2i.ONE) as Vector2i
		var p_rect := Rect2i(p_origin, p_size)
		if req_rect.intersects(p_rect):
			var inter: Rect2i = req_rect.intersection(p_rect)
			for dy: int in range(inter.size.y):
				for dx: int in range(inter.size.x):
					overlap.append(Vector2i(inter.position.x + dx, inter.position.y + dy))
	return overlap


func queue_build(building_id: String, origin: Vector2i, dir: int, layer_override: int = -1) -> int:
	var check: Dictionary = can_place_building(building_id, origin, dir, layer_override)
	if not bool(check.get("ok", false)):
		return -1

	var def: Dictionary = buildings_by_id[building_id] as Dictionary
	var target_layer: int = _resolve_building_layer(def, layer_override)
	var size: Vector2i = _parse_size(def.get("size", [1, 1]))
	if not _get_pending_build_overlap_tiles(origin, size, target_layer).is_empty():
		return -1

	var prepaid_cost: Dictionary = {}
	if not sandbox_mode:
		var cost: Dictionary = _get_cost_dict(def.get("build_cost", def.get("cost", {})))
		for res_id_var: Variant in cost.keys():
			var res_id: String = str(res_id_var)
			var amount: int = int(cost[res_id_var])
			if amount > 0:
				_core_consume(res_id, amount)
				prepaid_cost[res_id] = amount

	var total_time_s: float = 0.05 if sandbox_mode else maxf(0.15, float(def.get("build_time_s", 0.5)) * 0.5)
	return drone.enqueue_build(building_id, origin, posmod(dir, 4), layer_override, total_time_s, prepaid_cost, size, target_layer)


func _commit_prepaid_build_plan(plan: Dictionary) -> int:
	var building_id: String = str(plan.get("building_id", ""))
	var origin: Vector2i = plan.get("origin", Vector2i.ZERO) as Vector2i
	var dir: int = posmod(int(plan.get("dir", 0)), 4)
	var layer_override: int = int(plan.get("layer_override", -1))

	var check: Dictionary = _can_place_geometry_and_rules(building_id, origin, layer_override)
	if not bool(check.get("ok", false)):
		_refund_prepaid_cost(plan.get("prepaid_cost", {}) as Dictionary)
		return -1

	var eid: int = _create_entity(building_id, origin, dir, layer_override)
	_recompute_core_capacity()
	if eid > 0:
		var ent_size: Vector2i = (entities[eid] as Dictionary).get("size", Vector2i.ONE) as Vector2i
		building_constructed.emit(eid, building_id, origin, ent_size)
	return eid


func _refund_prepaid_cost(prepaid_cost: Dictionary) -> void:
	for res_id_var: Variant in prepaid_cost.keys():
		var res_id: String = str(res_id_var)
		var amt: int = int(prepaid_cost[res_id_var])
		if amt > 0:
			_core_refund_bypass_cap(res_id, amt)


func queue_deconstruct(tile: Vector2i, layer: int) -> bool:
	# Cancel pending build blueprint at (tile, layer) with 100% refund
	for plan: Dictionary in drone.build_queue:
		if str(plan.get("action", "")) == "build" and int(plan.get("layer", Layer.LAYER_GROUND)) == layer:
			var p_origin: Vector2i = plan.get("origin", Vector2i.ZERO) as Vector2i
			var p_size: Vector2i = plan.get("size", Vector2i.ONE) as Vector2i
			if tile.x >= p_origin.x and tile.y >= p_origin.y and tile.x < p_origin.x + p_size.x and tile.y < p_origin.y + p_size.y:
				return cancel_build_plan(int(plan.get("plan_id", -1)))

	var eid: int = grid.get_entity_at(tile, layer)
	if eid == -1 or eid == core_entity_id or not entities.has(eid):
		return false

	# Deduplicate deconstruct plans targeting the same entity/tile/layer
	for plan: Dictionary in drone.build_queue:
		if str(plan.get("action", "")) == "deconstruct" and int(plan.get("layer", Layer.LAYER_GROUND)) == layer:
			var p_tile: Vector2i = plan.get("tile", Vector2i(-1, -1)) as Vector2i
			if p_tile == tile or grid.get_entity_at(p_tile, layer) == eid:
				return false

	var ent: Dictionary = entities[eid] as Dictionary
	var bid: String = str(ent.get("building_id", ""))
	var ent_origin: Vector2i = ent.get("origin", tile) as Vector2i
	var ent_size: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
	var def: Dictionary = buildings_by_id.get(bid, {}) as Dictionary
	var total_time_s: float = 0.05 if sandbox_mode else maxf(0.15, float(def.get("build_time_s", 0.5)) * 0.5)
	drone.enqueue_deconstruct(ent_origin, layer, total_time_s, bid, ent_size)
	return true


func cancel_build_plan(plan_id: int) -> bool:
	if plan_id <= 0:
		return false
	for i: int in range(drone.build_queue.size()):
		var plan: Dictionary = drone.build_queue[i]
		if int(plan.get("plan_id", -1)) == plan_id:
			if str(plan.get("action", "")) == "build":
				_refund_prepaid_cost(plan.get("prepaid_cost", {}) as Dictionary)
			drone.build_queue.remove_at(i)
			if drone.active_build_plan_id == plan_id:
				drone.active_build_plan_id = -1
			return true
	return false


func update_queued_build_dir(plan_id: int, new_dir: int) -> bool:
	if plan_id <= 0:
		return false
	for plan: Dictionary in drone.build_queue:
		if int(plan.get("plan_id", -1)) == plan_id and str(plan.get("action", "")) == "build":
			plan["dir"] = posmod(new_dir, 4)
			return true
	return false


func get_build_queue_snapshot() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for plan: Dictionary in drone.build_queue:
		var origin: Vector2i = plan.get("origin", plan.get("tile", Vector2i.ZERO)) as Vector2i
		var tile: Vector2i = plan.get("tile", origin) as Vector2i
		out.append({
			"plan_id": int(plan.get("plan_id", -1)),
			"action": str(plan.get("action", "")),
			"building_id": str(plan.get("building_id", "")),
			"origin": origin,
			"tile": tile,
			"size": plan.get("size", Vector2i.ONE) as Vector2i,
			"dir": posmod(int(plan.get("dir", 0)), 4),
			"layer": int(plan.get("layer", Layer.LAYER_GROUND)),
			"progress": float(plan.get("progress", 0.0)),
			"total_time_s": float(plan.get("total_time_s", 0.25)),
		})
	return out


func execute_build_plan(building_id: String, origin: Vector2i, dir: int, layer_override: int = -1) -> int:
	var check: Dictionary = can_place_building(building_id, origin, dir, layer_override)
	if not bool(check.get("ok", false)):
		return -1
	if not sandbox_mode:
		var def: Dictionary = buildings_by_id[building_id] as Dictionary
		var cost: Dictionary = _get_cost_dict(def.get("build_cost", def.get("cost", {})))
		for res_id_var: Variant in cost.keys():
			var res_id: String = str(res_id_var)
			var amount: int = int(cost[res_id_var])
			_core_consume(res_id, amount)
	var eid: int = _create_entity(building_id, origin, posmod(dir, 4), layer_override)
	_recompute_core_capacity()
	return eid


func place_gravel_road(tile: Vector2i) -> bool:
	if not grid.in_bounds(tile):
		return false
	if grid.is_rock_wall_tile(tile):
		return false
	if grid.is_water_tile(tile) or grid.is_lava_tile(tile):
		return false
	if grid.is_gravel_road(tile):
		return false
	if not sandbox_mode:
		if int(core_inventory.get("gravel", 0)) < 1:
			return false
		_core_consume("gravel", 1)
	grid.set_gravel_road(tile, true)
	return true


func set_sandbox_mode(enabled: bool) -> void:
	sandbox_mode = enabled
	if sandbox_mode:
		for tid_var: Variant in tech_nodes_by_id.keys():
			var tid: String = str(tid_var)
			if not revealed_techs.has(tid):
				revealed_techs[tid] = true
				tech_node_revealed.emit(tid)
			if not unlocked_techs.has(tid):
				unlocked_techs[tid] = true
				tech_node_unlocked.emit(tid)


func save_game(path: String) -> Error:
	return SimSaveLoad.save_game(self, path)


func load_game(path: String) -> Error:
	return SimSaveLoad.load_game(self, path)


func export_state() -> Dictionary:
	return SimSaveLoad.export_state(self)


func import_state(state: Dictionary) -> Error:
	var err: Error = SimSaveLoad.import_state(self, state)
	if err == OK:
		_fog_static_dirty = true
		_last_radar_power_sig = -1
	return err


func execute_deconstruct_plan(tile: Vector2i, layer: int) -> bool:
	var eid: int = grid.get_entity_at(tile, layer)
	if eid == -1 and layer == Layer.LAYER_GROUND and grid.is_pontoon_tile(tile):
		grid.set_pontoon(tile, false)
		var p_def: Dictionary = buildings_by_id.get("V15", {}) as Dictionary
		var p_cost: Dictionary = p_def.get("cost", {}) as Dictionary
		for res_id_var: Variant in p_cost.keys():
			var res_id: String = str(res_id_var)
			var refund_p: int = int(floor(float(int(p_cost[res_id_var])) * REFUND_RATIO))
			if refund_p > 0:
				core_try_insert(res_id, refund_p)
		return true
	if eid == -1 or eid == core_entity_id or not entities.has(eid):
		return false
	var ent: Dictionary = entities[eid] as Dictionary
	var bid: String = str(ent.get("building_id", ""))
	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var size: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
	var def: Dictionary = buildings_by_id.get(bid, {}) as Dictionary
	var cost: Dictionary = def.get("cost", {}) as Dictionary

	grid.clear_entity_rect(origin, size, layer, eid)
	belts.on_entity_removed(eid)
	fluids.on_entity_removed(eid)
	extractors.on_entity_removed(eid)
	crafters.on_entity_removed(eid)
	generators.on_entity_removed(eid)
	power_grid.on_entity_removed(eid)
	entities.erase(eid)
	building_warnings.erase(eid)
	_unindex_entity(eid)

	# Refund exact floor(cost * 0.70) per GDD v1.1
	for res_id_var: Variant in cost.keys():
		var res_id: String = str(res_id_var)
		var refund: int = int(floor(float(int(cost[res_id_var])) * REFUND_RATIO))
		if refund > 0:
			core_try_insert(res_id, refund)

	_recompute_core_capacity()
	_fog_static_dirty = true
	return true


func destroy_entity(eid: int) -> bool:
	if eid == -1 or eid == core_entity_id or not entities.has(eid):
		return false
	var ent: Dictionary = entities[eid] as Dictionary
	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var size: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
	var layer: int = int(ent.get("layer", Layer.LAYER_GROUND))
	grid.clear_entity_rect(origin, size, layer, eid)
	belts.on_entity_removed(eid)
	fluids.on_entity_removed(eid)
	extractors.on_entity_removed(eid)
	crafters.on_entity_removed(eid)
	generators.on_entity_removed(eid)
	power_grid.on_entity_removed(eid)
	entities.erase(eid)
	building_warnings.erase(eid)
	_unindex_entity(eid)
	_recompute_core_capacity()
	_fog_static_dirty = true
	return true


func set_building_recipe(entity_id: int, recipe_id: String) -> bool:
	if not entities.has(entity_id):
		return false
	var ent: Dictionary = entities[entity_id] as Dictionary
	var bid: String = str(ent.get("building_id", ""))
	if not recipe_id.is_empty():
		if not recipes_by_id.has(recipe_id):
			return false
		var rec: Dictionary = recipes_by_id[recipe_id] as Dictionary
		if str(rec.get("building_id", "")) != bid:
			return false
	ent["recipe_id"] = recipe_id
	ent["is_crafting"] = false
	ent["craft_progress"] = 0.0
	var buffer: Dictionary = ent.get("input_buffer", {}) as Dictionary
	for res_id_var: Variant in buffer.keys():
		var res_id: String = str(res_id_var)
		if SimPorts.is_resource_fluid(self, res_id):
			continue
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
	belts.splitter_rr.erase(entity_id)
	power_grid.mark_dirty()
	return true


func set_player_drone_input(
	move_dir: Vector2,
	mine_tile: Vector2i,
	aim_world_pos: Vector2 = Vector2.INF,
	combat_fire: bool = false,
	auto_combat: bool = true
) -> void:
	drone.set_input(move_dir, mine_tile, aim_world_pos, combat_fire, auto_combat)


func get_drone_snapshot() -> Dictionary:
	return {
		"position": drone.position,
		"alive": drone.alive,
		"hp": drone.hp,
		"max_hp": PlayerDrone.MAX_HP,
		"respawn_timer": drone.respawn_timer,
		"mine_tile": drone.mine_tile,
		"mine_progress": drone.mine_progress,
		"auto_combat": drone.auto_combat,
		"combat_fire": drone.combat_fire,
		"aim_world_pos": drone.aim_world_pos,
		"last_aim_angle": drone.last_aim_angle,
		"last_fired_tick": drone.last_fired_tick,
		"active_build_plan_id": drone.active_build_plan_id,
		"build_queue_size": drone.build_queue.size(),
	}


func transfer_core_to_entity(entity_id: int, resource_id: String, amount: int) -> int:
	if not drone.alive or amount <= 0 or resource_id.is_empty():
		return 0
	if entity_id == -1 or entity_id == core_entity_id or not entities.has(entity_id):
		return 0
	if SimPorts.is_resource_fluid(self, resource_id):
		return 0

	var ent: Dictionary = entities[entity_id] as Dictionary
	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var size: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
	var center_px: Vector2 = (Vector2(origin) + Vector2(size) * 0.5) * TILE_SIZE
	if drone.position.distance_to(center_px) > PlayerDrone.BUILD_RANGE_TILES * TILE_SIZE:
		return 0

	var ent_dir: int = posmod(int(ent.get("dir", 0)), 4)
	if not SimPorts.can_accept_item(self, entity_id, resource_id, ent_dir, false):
		return 0

	var avail_core: int = int(core_inventory.get(resource_id, 0))
	var to_move: int = mini(amount, avail_core)
	if to_move <= 0:
		return 0

	var bid: String = str(ent.get("building_id", ""))
	if bid == "V2" or bid == "V14":
		var def: Dictionary = buildings_by_id.get(bid, {}) as Dictionary
		var cap: int = int(def.get("storage_capacity", 200 if bid == "V2" else 1200))
		var total: int = int(ent.get("storage_total", 0))
		var free_cap: int = maxi(0, cap - total)
		var moved_st: int = mini(to_move, free_cap)
		if moved_st <= 0:
			return 0
		_core_consume(resource_id, moved_st)
		var storage: Dictionary = ent.get("storage", {}) as Dictionary
		storage[resource_id] = int(storage.get(resource_id, 0)) + moved_st
		ent["storage"] = storage
		ent["storage_total"] = total + moved_st
		return moved_st

	if bid in ["V1", "V3", "V12", "V5", "V6", "W2", "V4", "T8"]:
		if belts.try_insert_solid(self, entity_id, resource_id, ent_dir):
			_core_consume(resource_id, 1)
			return 1
		return 0

	var in_buf: Dictionary = ent.get("input_buffer", {}) as Dictionary
	var cur_amt: int = int(in_buf.get(resource_id, 0))
	var free_buf: int = maxi(0, SimBelts.MAX_MACHINE_INPUT_BUFFER - cur_amt)
	var moved: int = mini(to_move, free_buf)
	if moved <= 0:
		return 0
	_core_consume(resource_id, moved)
	in_buf[resource_id] = cur_amt + moved
	ent["input_buffer"] = in_buf
	return moved


func transfer_entity_to_core(entity_id: int, resource_id: String, amount: int) -> int:
	if not drone.alive or amount <= 0 or resource_id.is_empty():
		return 0
	if entity_id == -1 or entity_id == core_entity_id or not entities.has(entity_id):
		return 0
	if SimPorts.is_resource_fluid(self, resource_id):
		return 0

	var ent: Dictionary = entities[entity_id] as Dictionary
	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var size: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
	var center_px: Vector2 = (Vector2(origin) + Vector2(size) * 0.5) * TILE_SIZE
	if drone.position.distance_to(center_px) > PlayerDrone.BUILD_RANGE_TILES * TILE_SIZE:
		return 0

	var moved_total: int = 0
	var out_buf: Dictionary = ent.get("output_buffer", {}) as Dictionary
	var out_avail: int = int(out_buf.get(resource_id, 0))
	if out_avail > 0:
		var take: int = mini(amount, out_avail)
		var ins: int = core_try_insert(resource_id, take)
		if ins > 0:
			var rem: int = out_avail - ins
			if rem <= 0:
				out_buf.erase(resource_id)
			else:
				out_buf[resource_id] = rem
			ent["output_buffer"] = out_buf
			moved_total += ins

	if moved_total < amount:
		var storage: Dictionary = ent.get("storage", {}) as Dictionary
		var st_avail: int = int(storage.get(resource_id, 0))
		if st_avail > 0:
			var take_s: int = mini(amount - moved_total, st_avail)
			var ins_s: int = core_try_insert(resource_id, take_s)
			if ins_s > 0:
				var rem_s: int = st_avail - ins_s
				if rem_s <= 0:
					storage.erase(resource_id)
				else:
					storage[resource_id] = rem_s
				ent["storage"] = storage
				ent["storage_total"] = maxi(0, int(ent.get("storage_total", ins_s)) - ins_s)
				moved_total += ins_s

	return moved_total


func can_drone_mine_resource(resource_id: String) -> bool:
	if resource_id.is_empty() or not resources_by_id.has(resource_id):
		return false
	var res: Dictionary = resources_by_id[resource_id] as Dictionary
	if str(res.get("state", "solid")) != "solid":
		return false
	if res.has("drone_mineable"):
		return bool(res.get("drone_mineable", false))
	return resource_id in ["wood", "stone", "clay"]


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


func core_consume_item(resource_id: String, amount: int) -> bool:
	if resource_id.is_empty() or amount <= 0:
		return false
	if int(core_inventory.get(resource_id, 0)) < amount:
		return false
	_core_consume(resource_id, amount)
	return true


func _core_consume(resource_id: String, amount: int) -> void:
	if amount <= 0:
		return
	var current: int = int(core_inventory.get(resource_id, 0))
	var new_amount: int = maxi(0, current - amount)
	core_inventory[resource_id] = new_amount
	core_inventory_changed.emit(resource_id, new_amount, core_capacity)


func _core_refund_bypass_cap(resource_id: String, amount: int) -> void:
	if resource_id.is_empty() or amount <= 0:
		return
	var current: int = int(core_inventory.get(resource_id, 0))
	var new_amount: int = current + amount
	core_inventory[resource_id] = new_amount
	_on_resource_discovered(resource_id)
	core_inventory_changed.emit(resource_id, new_amount, core_capacity)


func notify_resource_discovered(resource_id: String) -> void:
	_on_resource_discovered(resource_id)


func mark_fog_dirty() -> void:
	_fog_static_dirty = true


func _on_resource_discovered(resource_id: String) -> void:
	if resource_id.is_empty() or discovered_resources.has(resource_id):
		return
	discovered_resources[resource_id] = true
	_refresh_eligible_reveals()


func _refresh_eligible_reveals() -> void:
	for tid_var: Variant in tech_nodes_by_id.keys():
		var tid: String = str(tid_var)
		if revealed_techs.has(tid) or unlocked_techs.has(tid):
			continue
		var node: Dictionary = tech_nodes_by_id[tid] as Dictionary
		var req_nodes: Array = node.get("requires_nodes", node.get("requires", [])) as Array
		var all_reqs_unlocked: bool = true
		for r_var: Variant in req_nodes:
			if not unlocked_techs.has(str(r_var)):
				all_reqs_unlocked = false
				break
		if not all_reqs_unlocked:
			continue

		var triggers: Array = node.get("reveal_on_resources", node.get("reveal_resources", [])) as Array
		var trigger_met: bool = triggers.is_empty()
		if not trigger_met:
			for trig_var: Variant in triggers:
				if discovered_resources.has(str(trig_var)):
					trigger_met = true
					break
		if trigger_met:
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
	var req_nodes: Array = node.get("requires_nodes", node.get("requires", [])) as Array
	for r_var: Variant in req_nodes:
		if not unlocked_techs.has(str(r_var)):
			return false

	var cost: Dictionary = _get_cost_dict(node.get("unlock_cost", node.get("cost", {})))
	for res_id_var: Variant in cost.keys():
		var res_id: String = str(res_id_var)
		if int(core_inventory.get(res_id, 0)) < int(cost[res_id_var]):
			return false

	for res_id_var: Variant in cost.keys():
		_core_consume(str(res_id_var), int(cost[res_id_var]))

	unlocked_techs[node_id] = true
	tech_node_unlocked.emit(node_id)
	_refresh_eligible_reveals()
	return true


func get_core_inventory() -> Dictionary:
	return core_inventory.duplicate()


func get_core_capacity() -> int:
	return core_capacity


func get_ground_move_modifier(tile: Vector2i) -> float:
	if not grid.in_bounds(tile) or grid.is_rock_wall_tile(tile):
		return 0.0
	if grid.is_pontoon_tile(tile):
		return 1.0
	if grid.is_gravel_road(tile):
		return 1.25
	var b_id: String = grid.get_biome_id(tile)
	if biomes_by_id.has(b_id):
		var b_def: Dictionary = biomes_by_id[b_id] as Dictionary
		var env: Dictionary = b_def.get("environment", {}) as Dictionary
		return float(env.get("ground_movement_modifier", 1.0))
	return 1.0


func get_biome_env_float(tile: Vector2i, key: String, fallback: float) -> float:
	if not grid.in_bounds(tile):
		return fallback
	var b_id: String = grid.get_biome_id(tile)
	if biomes_by_id.has(b_id):
		var b_def: Dictionary = biomes_by_id[b_id] as Dictionary
		var env: Dictionary = b_def.get("environment", {}) as Dictionary
		if env.has(key):
			return float(env[key])
	return fallback


func get_biome_deposit_richness(tile: Vector2i, resource_id: String) -> float:
	if not grid.in_bounds(tile) or resource_id.is_empty():
		return 1.0
	var b_id: String = grid.get_biome_id(tile)
	if biomes_by_id.has(b_id):
		var b_def: Dictionary = biomes_by_id[b_id] as Dictionary
		for dep_var: Variant in (b_def.get("deposits", []) as Array):
			var dep: Dictionary = dep_var as Dictionary
			if str(dep.get("resource_id", "")) == resource_id:
				return clampf(float(dep.get("richness_multiplier", 1.0)), 0.7, 1.5)
	return 1.0


func get_tile_snapshot(tile: Vector2i) -> Dictionary:
	if not grid.in_bounds(tile):
		return {}
	return {
		"tile": tile,
		"biome_id": grid.get_biome_id(tile),
		"deposit": grid.get_deposit(tile),
		"fog_state": fog.get_state(tile),
		"gravel_road": grid.is_gravel_road(tile),
		"is_rock_wall": grid.is_rock_wall_tile(tile),
		"wall_darkness": grid.get_wall_darkness(tile),
		"is_shallow_water": grid.is_shallow_water_tile(tile),
		"is_deep_ocean": grid.is_deep_ocean_tile(tile),
		"is_pontoon": grid.is_pontoon_tile(tile),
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


func set_building_warning(entity_id: int, warning_code: String, active: bool) -> void:
	if not entities.has(entity_id) or warning_code.is_empty():
		return
	var current: Array[String] = building_warnings.get(entity_id, [] as Array[String]) as Array[String]
	var changed: bool = false
	if active:
		if not current.has(warning_code):
			current.append(warning_code)
			changed = true
	else:
		var idx: int = current.find(warning_code)
		if idx != -1:
			current.remove_at(idx)
			changed = true
	if changed:
		building_warnings[entity_id] = current
		building_warning_changed.emit(entity_id, current.duplicate())


func get_belt_items_snapshot() -> Dictionary:
	return belts.get_belt_items_snapshot(self)


func get_fluid_snapshot() -> Dictionary:
	return fluids.get_fluid_snapshot()


func get_power_links_snapshot() -> Array[Dictionary]:
	return power_grid.get_power_links_snapshot()


func set_power_summary(summary: Dictionary) -> void:
	_power_summary = summary.duplicate()


func get_entity_power_efficiency(eid: int) -> float:
	if entities.has(eid):
		var ent: Dictionary = entities[eid] as Dictionary
		if ent.has("power_efficiency"):
			return clampf(float(ent["power_efficiency"]), 0.0, 1.0)
	return clampf(float(_power_summary.get("efficiency", 1.0)), 0.0, 1.0)


func get_water_consumption_multiplier(ent: Dictionary) -> float:
	return crafters.get_water_consumption_multiplier(ent)


func get_recipes_for_building(building_id: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for rid_var: Variant in recipes_by_id.keys():
		var rec: Dictionary = recipes_by_id[rid_var] as Dictionary
		if str(rec.get("building_id", "")) == building_id:
			result.append(rec.duplicate())
	return result


func get_entity_status_snapshot(eid: int) -> Dictionary:
	if not entities.has(eid):
		return {}
	var ent: Dictionary = entities[eid] as Dictionary
	var is_crafting: bool = bool(ent.get("is_crafting", false))
	var prog: float = float(ent.get("craft_progress", 0.0)) if is_crafting or str(ent.get("building_id", "")).begins_with("M") or str(ent.get("building_id", "")) == "K5" else float(ent.get("work_progress", 0.0))
	return {
		"entity_id": eid,
		"building_id": str(ent.get("building_id", "")),
		"recipe_id": str(ent.get("recipe_id", "")),
		"progress": clampf(prog, 0.0, 1.0),
		"is_crafting": is_crafting,
		"output_fill_ratios": (ent.get("output_fill_ratios", []) as Array).duplicate(),
		"warnings": get_building_warnings(eid),
		"input_buffer": (ent.get("input_buffer", {}) as Dictionary).duplicate(),
		"output_buffer": (ent.get("output_buffer", {}) as Dictionary).duplicate(),
		"power_efficiency": float(ent.get("power_efficiency", 0.0)),
		"overheat_countdown": float(ent.get("overheat_countdown", 0.0)),
	}


func get_entity(entity_id: int) -> Dictionary:
	if not entities.has(entity_id):
		return {}
	return entities[entity_id] as Dictionary


func _resolve_building_layer(def: Dictionary, layer_override: int) -> int:
	var base_layer: int = int(def.get("layer", Layer.LAYER_GROUND))
	if layer_override < 0:
		return base_layer
	if layer_override == base_layer:
		return layer_override
	var bid: String = str(def.get("building_id", ""))
	if bid in ["V4", "V5", "V6", "V11"] and layer_override in [Layer.LAYER_FLUID, Layer.LAYER_GROUND]:
		return layer_override
	var allowed: Array = def.get("allowed_layers", []) as Array
	if allowed.has(layer_override):
		return layer_override
	return base_layer


func _create_entity(building_id: String, origin: Vector2i, dir: int, layer_override: int = -1) -> int:
	var def: Dictionary = buildings_by_id[building_id] as Dictionary
	var layer: int = _resolve_building_layer(def, layer_override)
	var size: Vector2i = _parse_size(def.get("size", [1, 1]))
	if building_id == "V15":
		for dy: int in range(size.y):
			for dx: int in range(size.x):
				grid.set_pontoon(Vector2i(origin.x + dx, origin.y + dy), true)
		_fog_static_dirty = true
		var p_eid: int = _next_entity_id
		_next_entity_id += 1
		return p_eid
	var eid: int = _next_entity_id
	_next_entity_id += 1

	var vision_r: int = int(def.get("vision_radius", DEFAULT_BUILDING_VISION_RADIUS))
	if building_id == "C1":
		vision_r = CORE_VISION_RADIUS
	elif building_id == "T5":
		vision_r = RADAR_VISION_RADIUS

	var max_hp: float = float(def.get("hp", def.get("max_hp", 100.0)))
	var default_recipe: String = SimPorts.find_default_recipe_id(self, building_id)

	var default_mode: String = "diode" if building_id == "D4" else ""

	entities[eid] = {
		"entity_id": eid,
		"building_id": building_id,
		"origin": origin,
		"size": size,
		"layer": layer,
		"dir": dir,
		"hp": max_hp,
		"max_hp": max_hp,
		"vision_radius": vision_r,
		"recipe_id": default_recipe,
		"mode": default_mode,
		"filter_resource_id": "",
		"is_crafting": false,
		"craft_progress": 0.0,
		"work_progress": 0.0,
		"fuel_energy": 0.0,
		"active_power_kw": 0.0,
		"stored_kj": 0.0,
		"power_efficiency": 0.0,
		"overheat_countdown": float(def.get("overheat_explode_s", 0.0)),
		"output_fill_ratios": [] as Array[float],
		"input_buffer": {},
		"output_buffer": {},
	}
	building_warnings[eid] = [] as Array[String]
	_index_entity(eid, building_id, layer)
	grid.set_entity_rect(origin, size, layer, eid)
	power_grid.mark_dirty()
	_fog_static_dirty = true
	return eid


func clear_entity_caches() -> void:
	extractor_eids.clear()
	crafter_eids.clear()
	cooler_eids.clear()
	generator_eids.clear()
	belt_eids.clear()
	fluid_eids.clear()
	unloader_eids.clear()
	machine_output_eids.clear()
	radar_eids.clear()


func rebuild_entity_caches() -> void:
	clear_entity_caches()
	for eid_var: Variant in entities.keys():
		var eid: int = int(eid_var)
		var ent: Dictionary = entities[eid] as Dictionary
		_index_entity(eid, str(ent.get("building_id", "")), int(ent.get("layer", Layer.LAYER_GROUND)))


func _index_entity(eid: int, bid: String, layer: int) -> void:
	if bid.begins_with("K"):
		if bid == "K5":
			crafter_eids.append(eid)
		else:
			extractor_eids.append(eid)
		machine_output_eids.append(eid)
	elif bid.begins_with("M"):
		if bid == "M12":
			cooler_eids.append(eid)
		else:
			crafter_eids.append(eid)
		machine_output_eids.append(eid)
	elif bid.begins_with("D"):
		generator_eids.append(eid)
		if bid == "D6":
			machine_output_eids.append(eid)
	elif bid == "T5":
		radar_eids.append(eid)

	if bid in ["V1", "V3", "V12", "V4", "V5", "V6", "V7", "W2", "T8"]:
		if layer == Layer.LAYER_GROUND:
			belt_eids.append(eid)
			if bid == "V7":
				unloader_eids.append(eid)
	if bid in ["V8a", "V8b", "V9", "V13", "V10"]:
		fluid_eids.append(eid)
	elif layer == Layer.LAYER_FLUID and bid in ["V4", "V5", "V6", "T8"]:
		fluid_eids.append(eid)


func _unindex_entity(eid: int) -> void:
	extractor_eids.erase(eid)
	crafter_eids.erase(eid)
	cooler_eids.erase(eid)
	generator_eids.erase(eid)
	belt_eids.erase(eid)
	fluid_eids.erase(eid)
	unloader_eids.erase(eid)
	machine_output_eids.erase(eid)
	radar_eids.erase(eid)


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
	var dynamic_sources: Array[Dictionary] = []
	if drone.alive:
		dynamic_sources.append({
			"tile": drone.get_tile(),
			"radius": PlayerDrone.VISION_RADIUS_TILES,
		})
	if combat_system != null and combat_system.has_method("get_friendly_vision_sources"):
		var extra_var: Variant = combat_system.call("get_friendly_vision_sources")
		if extra_var is Array:
			for s_var: Variant in extra_var as Array:
				if s_var is Dictionary:
					dynamic_sources.append(s_var as Dictionary)

	var radar_sig: int = 0
	for eid: int in radar_eids:
		if entities.has(eid):
			var powered: bool = get_entity_power_efficiency(eid) > 0.01
			radar_sig = (radar_sig * 31 + (eid * 2 + (1 if powered else 0))) & 0x7FFFFFFF

	if radar_sig != _last_radar_power_sig:
		_last_radar_power_sig = radar_sig
		_fog_static_dirty = true

	if _fog_static_dirty:
		var static_sources: Array[Dictionary] = []
		for ent_var: Variant in entities.values():
			var ent: Dictionary = ent_var as Dictionary
			var bid: String = str(ent.get("building_id", ""))
			var eid: int = int(ent.get("entity_id", -1))
			var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
			var size: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
			var center: Vector2i = Vector2i(origin.x + size.x / 2, origin.y + size.y / 2)
			var radius: int = int(ent.get("vision_radius", DEFAULT_BUILDING_VISION_RADIUS))
			if bid == "T5":
				radius = RADAR_VISION_RADIUS if get_entity_power_efficiency(eid) > 0.01 else DEFAULT_BUILDING_VISION_RADIUS
			static_sources.append({
				"tile": center,
				"radius": radius,
			})
		fog.rebuild_static_and_apply(static_sources, dynamic_sources)
		_fog_static_dirty = false
	else:
		fog.update_dynamic_only(dynamic_sources)

	for new_tile: Vector2i in fog.newly_visible_tiles:
		var dep: String = grid.get_deposit(new_tile)
		if not dep.is_empty():
			notify_resource_discovered(dep)


func _parse_size(raw_size: Variant) -> Vector2i:
	if raw_size is Vector2i:
		return raw_size as Vector2i
	if raw_size is int or raw_size is float:
		var s: int = maxi(1, int(raw_size))
		return Vector2i(s, s)
	if raw_size is Array:
		var arr: Array = raw_size as Array
		if arr.size() >= 2:
			return Vector2i(maxi(1, int(arr[0])), maxi(1, int(arr[1])))
		if arr.size() == 1:
			var s: int = maxi(1, int(arr[0]))
			return Vector2i(s, s)
	return Vector2i.ONE


func _get_cost_dict(raw_cost: Variant) -> Dictionary:
	if raw_cost is Dictionary:
		return (raw_cost as Dictionary).duplicate()
	var out: Dictionary = {}
	if raw_cost is Array:
		for item_var: Variant in raw_cost as Array:
			if item_var is Dictionary:
				var item: Dictionary = item_var as Dictionary
				var rid: String = str(item.get("resource_id", item.get("id", "")))
				var amt: int = int(item.get("amount", 0))
				if not rid.is_empty() and amt > 0:
					out[rid] = int(out.get(rid, 0)) + amt
	return out


func _normalize_building_def(raw_def: Dictionary) -> Dictionary:
	var def: Dictionary = raw_def.duplicate()
	if not def.has("building_id") and def.has("id"):
		def["building_id"] = def["id"]
	if not def.has("cost"):
		def["cost"] = _get_cost_dict(def.get("build_cost", {}))
	if not def.has("tech_node") and def.has("tech_node_id"):
		def["tech_node"] = def["tech_node_id"]
	if not def.has("max_hp") and def.has("hp"):
		def["max_hp"] = def["hp"]
	return def


func _normalize_tech_node(raw_node: Dictionary) -> Dictionary:
	var node: Dictionary = raw_node.duplicate()
	if not node.has("id") and node.has("node_id"):
		node["id"] = node["node_id"]
	if not node.has("node_id") and node.has("id"):
		node["node_id"] = node["id"]
	if not node.has("requires") and node.has("requires_nodes"):
		node["requires"] = node["requires_nodes"]
	if not node.has("reveal_resources") and node.has("reveal_on_resources"):
		node["reveal_resources"] = node["reveal_on_resources"]
	if not node.has("cost"):
		node["cost"] = _get_cost_dict(node.get("unlock_cost", {}))
	return node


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
