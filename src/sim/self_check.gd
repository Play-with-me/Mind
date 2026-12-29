extends SceneTree

# Self-check verification harness for V7 Wave 2 (headless Godot 4.8)
# Run: godot --headless --path c:\MInd --script res://src/sim/self_check.gd

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	print("=== SimWorld V7 Wave 2 Self-Check ===")
	_run_all()
	print("=== Result: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] " + msg)
	else:
		_failed += 1
		printerr("[FAIL] " + msg)


func _run_all() -> void:
	var w: SimWorld = SimWorld.new()
	var err: Error = w.load_data("res://data")
	_assert(err == OK, "load_data('res://data') succeeds")
	_assert(w.resources_by_id.size() == 70, "loaded 70 resources (got %d)" % w.resources_by_id.size())
	_assert(w.biomes_by_id.size() == 12, "loaded 12 biomes (got %d)" % w.biomes_by_id.size())
	_assert(w.buildings_by_id.size() == 90, "loaded 90 buildings (got %d)" % w.buildings_by_id.size())
	_assert(w.tech_nodes_by_id.size() == 34, "loaded 34 tech nodes (got %d)" % w.tech_nodes_by_id.size())

	# Register minimal test defs
	w.register_building_def({
		"building_id": "TEST_PIPE",
		"layer": SimWorld.Layer.LAYER_FLUID,
		"size": [1, 1],
		"cost": { "stone": 10 },
	})
	w.register_building_def({
		"building_id": "TEST_BELT",
		"layer": SimWorld.Layer.LAYER_GROUND,
		"size": [1, 1],
		"cost": { "wood": 10 },
	})
	w.register_building_def({
		"building_id": "TEST_POLE",
		"layer": SimWorld.Layer.LAYER_AIR,
		"size": [1, 1],
		"cost": { "wood": 5 },
	})
	w.register_building_def({
		"building_id": "TEST_2X2",
		"layer": SimWorld.Layer.LAYER_GROUND,
		"size": [2, 2],
		"cost": { "stone": 15, "wood": 11 },
	})
	w.register_tech_node({
		"id": "tech_test_iron",
		"reveal_resources": ["iron_ingot"],
		"requires": [],
		"cost": { "iron_ingot": 2 },
	})

	# Default map size is 192x128
	w.init_world(42)
	_assert(w.grid.width == 192 and w.grid.height == 128, "default map size is 192x128 (got %dx%d)" % [w.grid.width, w.grid.height])

	# 1. All 12 biomes present on 192x128
	var seen_biomes: Dictionary = {}
	for y: int in range(w.grid.height):
		for x: int in range(w.grid.width):
			seen_biomes[w.grid.get_biome_id(Vector2i(x, y))] = true
	_assert(seen_biomes.size() == 12, "192x128 map contains all 12 biomes (got %d)" % seen_biomes.size())

	var core_center_biome: String = w.grid.get_biome_id(w.core_origin + Vector2i(2, 2))
	_assert(core_center_biome == "plains_forest", "C1 Core starts in plains_forest (got %s)" % core_center_biome)
	_assert(w.core_origin.y < w.grid.height / 2, "C1 Core spawns in Temperate North (y=%d)" % w.core_origin.y)

	# 2. Portal spawns (3-5 land + 1-2 naval)
	var land_portals: int = 0
	var naval_portals: int = 0
	for p: Dictionary in w.grid.portal_spawns:
		if str(p.get("domain", "")) == "naval":
			naval_portals += 1
		else:
			land_portals += 1
	_assert(land_portals >= 3 and land_portals <= 5, "portal_spawns has 3-5 land portals (got %d)" % land_portals)
	_assert(naval_portals >= 1 and naval_portals <= 2, "portal_spawns has 1-2 naval portals (got %d)" % naval_portals)

	# 3. 3-Layer stacking on same tile
	var stack_tile: Vector2i = w.core_origin + Vector2i(6, 0)
	w.grid.set_rock_wall(stack_tile, false)
	w.grid.set_water_depth(stack_tile, false, false)
	w.grid.set_deposit(stack_tile, "")
	var eid_l0: int = w.execute_build_plan("TEST_PIPE", stack_tile, SimWorld.Direction.EAST)
	var eid_l1: int = w.execute_build_plan("TEST_BELT", stack_tile, SimWorld.Direction.NORTH)
	var eid_l2: int = w.execute_build_plan("TEST_POLE", stack_tile, SimWorld.Direction.EAST)
	_assert(eid_l0 > 0 and eid_l1 > 0 and eid_l2 > 0, "L0 + L1 + L2 stack on exact same tile")

	# 4. 2x2 footprint & 70% refund
	var inv_before: Dictionary = w.get_core_inventory()
	var stone_before: int = int(inv_before.get("stone", 0))
	var wood_before: int = int(inv_before.get("wood", 0))
	var t2x2: Vector2i = w.core_origin + Vector2i(-4, 0)
	var eid_2x2: int = w.execute_build_plan("TEST_2X2", t2x2, SimWorld.Direction.SOUTH)
	_assert(eid_2x2 > 0, "placed 2x2 building")
	_assert(w.execute_deconstruct_plan(t2x2, SimWorld.Layer.LAYER_GROUND), "deconstructed 2x2 building")
	_assert(int(w.get_core_inventory().get("stone", 0)) == stone_before - 15 + 10, "deconstruct refunds 70%% stone")
	_assert(int(w.get_core_inventory().get("wood", 0)) == wood_before - 11 + 7, "deconstruct refunds 70%% wood")

	# 5. Core backpressure
	var cap: int = w.get_core_capacity()
	w.core_try_insert("clay", cap)
	_assert(w.core_try_insert("clay", 10) == 0, "core_try_insert returns 0 when full")

	# 6. PlayerDrone & FoW
	_assert(PlayerDrone.CAN_ATTACK, "PlayerDrone CAN_ATTACK == true")
	var far_tile: Vector2i = Vector2i(2, 2)
	_assert(w.fog.get_state(far_tile) == FogOfWar.UNEXPLORED, "far tile starts UNEXPLORED")
	w.drone.position = Vector2(2.5 * SimWorld.TILE_SIZE, 2.5 * SimWorld.TILE_SIZE)
	w.step_tick()
	_assert(w.fog.get_state(far_tile) == FogOfWar.VISIBLE, "drone reveals tile to VISIBLE")

	# 7. Determinism (192x128)
	var w2: SimWorld = SimWorld.new()
	w2.load_data("res://data")
	w2.init_world(77)
	var w3: SimWorld = SimWorld.new()
	w3.load_data("res://data")
	w3.init_world(77)
	var det_ok: bool = true
	for i: int in range(w2.grid.biome_indices.size()):
		if (
			w2.grid.biome_indices[i] != w3.grid.biome_indices[i]
			or w2.grid.deposits[i] != w3.grid.deposits[i]
			or w2.grid.is_rock_wall[i] != w3.grid.is_rock_wall[i]
			or w2.grid.is_shallow_water[i] != w3.grid.is_shallow_water[i]
			or w2.grid.is_deep_ocean[i] != w3.grid.is_deep_ocean[i]
		):
			det_ok = false
			break
	_assert(det_ok, "same seed produces bit-identical 192x128 planet")

	# 8. 128x128 check + 27 base deposits + rock coverage
	_run_map_invariants_check(Vector2i(128, 128), 42)
	_run_map_invariants_check(Vector2i(192, 128), 42)

	# 9. V7 Mechanics: biome modifiers, V15 pontoon, K10 offshore rig, M17..M21, D8 nuclear_fuel
	_run_v7_mechanics_check()

	# 10. Save/Load v3 roundtrip & v1/v2 backward compat
	_run_save_v3_checks()


func _run_map_invariants_check(map_size: Vector2i, seed_v: int) -> void:
	var w: SimWorld = SimWorld.new()
	w.load_data("res://data")
	w.init_world(seed_v, map_size)

	var total: int = w.grid.width * w.grid.height
	var seen_biomes: Dictionary = {}
	var dep_counts: Dictionary = {}
	var dep_on_rock: int = 0
	var rock_cnt: int = 0
	var deep_cnt: int = 0
	var shallow_cnt: int = 0

	for y: int in range(w.grid.height):
		for x: int in range(w.grid.width):
			var t: Vector2i = Vector2i(x, y)
			seen_biomes[w.grid.get_biome_id(t)] = true
			if w.grid.is_rock_wall_tile(t):
				rock_cnt += 1
			if w.grid.is_deep_ocean_tile(t):
				deep_cnt += 1
			if w.grid.is_shallow_water_tile(t):
				shallow_cnt += 1
			var dep: String = w.grid.get_deposit(t)
			if not dep.is_empty():
				dep_counts[dep] = int(dep_counts.get(dep, 0)) + 1
				if w.grid.is_rock_wall_tile(t):
					dep_on_rock += 1

	var tag: String = "%dx%d" % [map_size.x, map_size.y]
	_assert(seen_biomes.size() == 12, "%s has all 12 biomes (got %d)" % [tag, seen_biomes.size()])
	var rock_ratio: float = float(rock_cnt) / float(total)
	_assert(rock_ratio >= 0.08 and rock_ratio <= 0.18, "%s rock ratio in [8%%, 18%%] (got %.2f%%)" % [tag, rock_ratio * 100.0])
	_assert(deep_cnt > 0 and shallow_cnt > 0, "%s has both deep_ocean (%d) and coastal_shallows (%d)" % [tag, deep_cnt, shallow_cnt])

	var missing_27: Array[String] = []
	for rid: String in MapGen.BASE_27_DEPOSITS:
		if int(dep_counts.get(rid, 0)) <= 0:
			missing_27.append(rid)
	_assert(missing_27.is_empty() and dep_on_rock == 0, "%s all 27 base deposits spawned & 0 on rock (missing=%s)" % [tag, str(missing_27)])

	# Single connected walkable land component from Core
	var center_tile: Vector2i = Vector2i(w.core_origin.x + w.core_size.x / 2, w.core_origin.y + w.core_size.y / 2)
	var visited: PackedByteArray = MapGen._bfs_open_component(w.grid, center_tile)
	var unreach: int = 0
	for i: int in range(total):
		if MapGen._is_land_open(w.grid, i) and visited[i] == 0:
			unreach += 1
	_assert(unreach == 0, "%s single connected land component from Core (unreachable=%d)" % [tag, unreach])


func _run_v7_mechanics_check() -> void:
	var w: SimWorld = SimWorld.new()
	w.load_data("res://data")
	w.set_sandbox_mode(true)
	w.init_world(42, Vector2i(128, 128))

	# Biome movement modifiers & gravel road boost
	var test_t: Vector2i = w.core_origin + Vector2i(7, 0)
	w.grid.set_rock_wall(test_t, false)
	w.grid.set_water_depth(test_t, false, false)
	var swamp_idx: int = w.grid.biome_ids.find("swamp_wetlands")
	var plains_idx: int = w.grid.biome_ids.find("plains_forest")
	w.grid.set_biome_index(test_t, swamp_idx)
	_assert(w.get_ground_move_modifier(test_t) < 0.85, "swamp_wetlands slows ground movement (got %.2f)" % w.get_ground_move_modifier(test_t))
	w.grid.set_gravel_road(test_t, true)
	_assert(is_equal_approx(w.get_ground_move_modifier(test_t), 1.25), "gravel road boosts movement to 1.25")
	w.grid.set_gravel_road(test_t, false)
	w.grid.set_biome_index(test_t, plains_idx)

	# V15 Pontoon on shallow_water allows L1 belt and movement modifier 1.0
	var sw_tile: Vector2i = w.core_origin + Vector2i(9, 2)
	w.grid.set_rock_wall(sw_tile, false)
	w.grid.set_water_depth(sw_tile, true, false)
	var v15_id: int = w.execute_build_plan("V15", sw_tile, SimWorld.Direction.EAST)
	_assert(v15_id > 0 and w.grid.is_pontoon_tile(sw_tile), "V15 pontoon placed on shallow_water sets is_pontoon")
	_assert(is_equal_approx(w.get_ground_move_modifier(sw_tile), 1.0), "pontoon tile restores movement modifier to 1.0")
	var belt_on_p: int = w.execute_build_plan("V1", sw_tile, SimWorld.Direction.EAST)
	_assert(belt_on_p > 0, "L1 V1 belt can be built on top of V15 pontoon")

	# K10 Offshore Oil Rig on deep_ocean with crude_oil
	var rig_origin: Vector2i = Vector2i(6, 6)
	for dy: int in range(3):
		for dx: int in range(3):
			var rt: Vector2i = rig_origin + Vector2i(dx, dy)
			w.grid.set_rock_wall(rt, false)
			w.grid.set_water_depth(rt, false, true)
			w.grid.set_deposit(rt, "crude_oil")
	var k10_eid: int = w.execute_build_plan("K10", rig_origin, SimWorld.Direction.EAST)
	_assert(k10_eid > 0, "K10 Offshore Oil Rig placed on deep_ocean crude_oil")
	if k10_eid > 0:
		var k10_ent: Dictionary = w.get_entity(k10_eid)
		k10_ent["power_efficiency"] = 1.0
		w.extractors.step_tick(w, 0.5)
		var out_oil: float = float((k10_ent.get("output_buffer", {}) as Dictionary).get("crude_oil", 0.0))
		_assert(out_oil > 0.0, "K10 extracts crude_oil offshore (got %.2f)" % out_oil)

	# M17..M21 placement & recipes exist
	for mid: String in ["M17", "M18", "M19", "M20", "M21"]:
		var recs: Array[Dictionary] = w.get_recipes_for_building(mid)
		_assert(not recs.is_empty(), "%s has recipes loaded (%d)" % [mid, recs.size()])

	# M19 Arc Furnace +40% speed boost with lava
	var m19_origin: Vector2i = w.core_origin + Vector2i(10, -4)
	for dy: int in range(3):
		for dx: int in range(3):
			var mt: Vector2i = m19_origin + Vector2i(dx, dy)
			w.grid.set_rock_wall(mt, false)
			w.grid.set_water_depth(mt, false, false)
			w.grid.set_deposit(mt, "")
	var m19_eid: int = w.execute_build_plan("M19", m19_origin, SimWorld.Direction.EAST)
	_assert(m19_eid > 0 and w.set_building_recipe(m19_eid, "m19_titanium_ingot"), "M19 placed & set to m19_titanium_ingot")
	if m19_eid > 0:
		var m19_ent: Dictionary = w.get_entity(m19_eid)
		m19_ent["power_efficiency"] = 1.0
		m19_ent["input_buffer"] = { "titanium_ore": 4, "coal": 2, "lava": 5.0 }
		w.crafters.step_tick(w, 0.5)
		var lava_left: float = float((m19_ent.get("input_buffer", {}) as Dictionary).get("lava", 0.0))
		var prog_m19: float = float(m19_ent.get("craft_progress", 0.0))
		var expected_prog: float = (0.5 * 1.4) / 3.0
		_assert(lava_left < 5.0 and absf(prog_m19 - expected_prog) < 0.02, "M19 consumes lava for +40%% speed boost (prog=%.3f vs %.3f)" % [prog_m19, expected_prog])

	# D8 accepts nuclear_fuel
	var d8_origin: Vector2i = w.core_origin + Vector2i(-10, -4)
	for dy: int in range(4):
		for dx: int in range(4):
			var dt: Vector2i = d8_origin + Vector2i(dx, dy)
			w.grid.set_rock_wall(dt, false)
			w.grid.set_water_depth(dt, false, false)
			w.grid.set_deposit(dt, "")
	var d8_eid: int = w.execute_build_plan("D8", d8_origin, SimWorld.Direction.EAST)
	_assert(d8_eid > 0, "D8 Core Reactor placed")
	if d8_eid > 0:
		var accepted: Dictionary = SimPorts.get_accepted_inputs(w, d8_eid)
		_assert((accepted.get("solids", {}) as Dictionary).has("nuclear_fuel"), "D8 accepts nuclear_fuel in ports")
		var d8_ent: Dictionary = w.get_entity(d8_eid)
		d8_ent["has_bootstrap_supply"] = true
		d8_ent["input_buffer"] = { "nuclear_fuel": 1, "coolant": 20.0 }
		w.generators.step_tick(w, 0.5)
		_assert(bool(d8_ent.get("is_generating", false)) and float(d8_ent.get("active_power_kw", 0.0)) >= 2600.0, "D8 generates power from nuclear_fuel")


func _run_save_v3_checks() -> void:
	_assert(SimSaveLoad.SAVE_VERSION == 3, "SimSaveLoad.SAVE_VERSION == 3")
	var w: SimWorld = SimWorld.new()
	w.load_data("res://data")
	w.set_sandbox_mode(true)
	w.init_world(42, Vector2i(128, 128))

	var p_tile: Vector2i = w.core_origin + Vector2i(8, 3)
	w.grid.set_rock_wall(p_tile, false)
	w.grid.set_water_depth(p_tile, true, false)
	w.grid.set_pontoon(p_tile, true)

	var saved_v3: Dictionary = w.export_state()
	_assert(int(saved_v3.get("save_version", 0)) == 3, "export_state writes save_version=3")
	_assert(saved_v3.has("is_shallow_water_b64") and saved_v3.has("is_deep_ocean_b64") and saved_v3.has("is_pontoon_b64") and saved_v3.has("portal_spawns"), "export_state writes v3 water/pontoon/portal fields")

	var w_rt: SimWorld = SimWorld.new()
	w_rt.load_data("res://data")
	var err_rt: Error = w_rt.import_state(saved_v3)
	_assert(err_rt == OK and w_rt.grid.is_pontoon_tile(p_tile) and w_rt.grid.is_shallow_water_tile(p_tile) and w_rt.grid.portal_spawns.size() == w.grid.portal_spawns.size(), "v3 import_state restores shallow/deep water, pontoon, and portal_spawns")

	# Backward compatibility with v2 and v1
	var v2_state: Dictionary = saved_v3.duplicate(true)
	v2_state["save_version"] = 2
	v2_state.erase("is_shallow_water_b64")
	v2_state.erase("is_deep_ocean_b64")
	v2_state.erase("is_pontoon_b64")
	v2_state.erase("portal_spawns")
	var w_v2: SimWorld = SimWorld.new()
	w_v2.load_data("res://data")
	_assert(w_v2.import_state(v2_state) == OK and not w_v2.grid.is_pontoon_tile(p_tile), "v2 import_state succeeds cleanly (backward compat)")

	var v1_state: Dictionary = v2_state.duplicate(true)
	v1_state["save_version"] = 1
	v1_state.erase("is_rock_wall_b64")
	var w_v1: SimWorld = SimWorld.new()
	w_v1.load_data("res://data")
	_assert(w_v1.import_state(v1_state) == OK and not w_v1.grid.is_rock_wall_tile(p_tile), "v1 import_state succeeds cleanly (backward compat)")
