extends SceneTree

# Self-check verification harness for Task 2.1 (headless Godot 4.8)
# Run: godot --headless --path c:\MInd --script res://src/sim/self_check.gd

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	print("=== SimWorld Task 2.1 Self-Check ===")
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
	_assert(w.resources_by_id.size() == 54, "loaded 54 resources (21 base + 33 crafted)")
	_assert(w.biomes_by_id.size() == 6, "loaded 6 biomes")

	# Register minimal test defs (until Dept 1 delivers data/buildings.json)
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
	w.register_building_def({
		"building_id": "TEST_3X3",
		"layer": SimWorld.Layer.LAYER_GROUND,
		"size": [3, 3],
		"cost": { "stone": 10 },
	})
	w.register_building_def({
		"building_id": "TEST_4X4",
		"layer": SimWorld.Layer.LAYER_GROUND,
		"size": [4, 4],
		"cost": { "stone": 10 },
	})
	w.register_tech_node({
		"id": "tech_test_iron",
		"reveal_resources": ["iron_ingot"],
		"requires": [],
		"cost": { "iron_ingot": 2 },
	})

	w.init_world(42, Vector2i(96, 96))

	# 1. All 6 biomes exist on the single generated map
	var seen_biomes: Dictionary = {}
	for y: int in range(w.grid.height):
		for x: int in range(w.grid.width):
			seen_biomes[w.grid.get_biome_id(Vector2i(x, y))] = true
	_assert(seen_biomes.size() == 6, "single map contains all 6 biomes")

	# Center around Core must be plains_forest
	var core_center_biome: String = w.grid.get_biome_id(w.core_origin + Vector2i(2, 2))
	_assert(core_center_biome == "plains_forest", "C1 Core starts in plains_forest")

	# 2. 3-Layer stacking on same tile
	var stack_tile: Vector2i = w.core_origin + Vector2i(6, 0)
	var eid_l0: int = w.execute_build_plan("TEST_PIPE", stack_tile, SimWorld.Direction.EAST)
	var eid_l1: int = w.execute_build_plan("TEST_BELT", stack_tile, SimWorld.Direction.NORTH)
	var eid_l2: int = w.execute_build_plan("TEST_POLE", stack_tile, SimWorld.Direction.EAST)
	_assert(eid_l0 > 0 and eid_l1 > 0 and eid_l2 > 0, "L0 + L1 + L2 stack on exact same tile")

	var dup_check: Dictionary = w.can_place_building("TEST_BELT", stack_tile, SimWorld.Direction.EAST)
	_assert(not bool(dup_check["ok"]), "cannot overlap two L1 buildings")

	# 3. Sizes 2x2, 3x3, 4x4 footprints & 70% floor refund
	var inv_before: Dictionary = w.get_core_inventory()
	var stone_before: int = int(inv_before.get("stone", 0))
	var wood_before: int = int(inv_before.get("wood", 0))
	var t2x2: Vector2i = w.core_origin + Vector2i(-4, 0)
	var eid_2x2: int = w.execute_build_plan("TEST_2X2", t2x2, SimWorld.Direction.SOUTH)
	_assert(eid_2x2 > 0, "placed 2x2 building")
	_assert(w.grid.get_entity_at(t2x2 + Vector2i(1, 1), SimWorld.Layer.LAYER_GROUND) == eid_2x2, "2x2 occupies full footprint")
	_assert(w.execute_deconstruct_plan(t2x2, SimWorld.Layer.LAYER_GROUND), "deconstructed 2x2 building")
	# floor(15 * 0.7) = 10; floor(11 * 0.7) = 7
	var stone_after: int = int(w.get_core_inventory().get("stone", 0))
	var wood_after: int = int(w.get_core_inventory().get("wood", 0))
	_assert(stone_after == stone_before - 15 + 10, "deconstruct refunds floor(15 * 0.70) = 10 stone")
	_assert(wood_after == wood_before - 11 + 7, "deconstruct refunds floor(11 * 0.70) = 7 wood")

	var eid_3x3: int = w.execute_build_plan("TEST_3X3", w.core_origin + Vector2i(-5, 6), SimWorld.Direction.EAST)
	var eid_4x4: int = w.execute_build_plan("TEST_4X4", w.core_origin + Vector2i(8, 6), SimWorld.Direction.EAST)
	_assert(eid_3x3 > 0 and eid_4x4 > 0, "placed 3x3 and 4x4 buildings")

	# 4. Core full returns 0 (backpressure)
	var cap: int = w.get_core_capacity()
	w.core_try_insert("clay", cap)
	var overflow_ins: int = w.core_try_insert("clay", 10)
	_assert(overflow_ins == 0, "core_try_insert returns 0 when storage is full")

	# 5. PlayerDrone: can attack, mines T0, builds multi-tick from queue, respawns at C1
	_assert(PlayerDrone.CAN_ATTACK, "PlayerDrone can attack (CAN_ATTACK == true)")
	var plan_tile: Vector2i = w.core_origin + Vector2i(0, -3)
	var pid: int = w.queue_build("TEST_BELT", plan_tile, SimWorld.Direction.WEST)
	_assert(pid > 0, "queued build plan")
	w.step_tick()
	var mid_q: Array[Dictionary] = w.get_build_queue_snapshot()
	_assert(mid_q.size() == 1 and float(mid_q[0].get("progress", 0.0)) > 0.0 and w.grid.get_entity_at(plan_tile, SimWorld.Layer.LAYER_GROUND) == -1, "PlayerDrone advances multi-tick build progress without instant completion")
	for _bt: int in range(30):
		if w.get_build_queue_snapshot().is_empty():
			break
		w.step_tick()
	_assert(w.grid.get_entity_at(plan_tile, SimWorld.Layer.LAYER_GROUND) > 0, "PlayerDrone executes queued build within range over multiple ticks")

	# Manual mining near starter stone patch
	var mine_spot: Vector2i = w.core_origin + Vector2i(2, 2) + Vector2i(-10, -8)
	w.drone.position = Vector2((float(mine_spot.x) + 0.5) * SimWorld.TILE_SIZE, (float(mine_spot.y) + 0.5) * SimWorld.TILE_SIZE)
	var stone_pre_mine: int = int(w.get_core_inventory().get("stone", 0))
	w.set_player_drone_input(Vector2.ZERO, mine_spot)
	w.step_tick()
	_assert(int(w.get_core_inventory().get("stone", 0)) == stone_pre_mine + 1, "PlayerDrone manually mines stone into Core")

	# 6. Fog of War: 0 -> 2 -> 1 transition
	var far_tile: Vector2i = Vector2i(5, 5)
	_assert(w.fog.get_state(far_tile) == FogOfWar.UNEXPLORED, "far tile starts UNEXPLORED (0)")
	w.drone.position = Vector2(5.5 * SimWorld.TILE_SIZE, 5.5 * SimWorld.TILE_SIZE)
	w.step_tick()
	_assert(w.fog.get_state(far_tile) == FogOfWar.VISIBLE, "tile under drone becomes VISIBLE (2)")
	w.drone.position = Vector2(80.5 * SimWorld.TILE_SIZE, 80.5 * SimWorld.TILE_SIZE)
	w.step_tick()
	_assert(w.fog.get_state(far_tile) == FogOfWar.EXPLORED, "left tile becomes EXPLORED (1)")

	# 7. Drone respawn
	w.drone.take_damage(999.0)
	_assert(not w.drone.alive, "drone destroyed at 0 hp")
	for _t: int in range(320):
		w.step_tick()
	_assert(w.drone.alive and w.drone.position.distance_to(w.drone.home_position) < 1.0, "drone respawns at C1 Core")

	# 8. Tech Tree A+B (Reveal -> Unlock)
	_assert(not w.revealed_techs.has("tech_test_iron"), "tech node starts hidden")
	w.core_try_insert("iron_ingot", 3)
	_assert(w.revealed_techs.has("tech_test_iron"), "discovering iron_ingot reveals tech node")
	_assert(w.unlock_tech_node("tech_test_iron"), "spending Core iron_ingot unlocks tech node")
	_assert(w.unlocked_techs.has("tech_test_iron"), "tech node is now unlocked")

	# 9. Determinism
	var w2: SimWorld = SimWorld.new()
	w2.load_data("res://data")
	w2.init_world(42, Vector2i(96, 96))
	var w3: SimWorld = SimWorld.new()
	w3.load_data("res://data")
	w3.init_world(42, Vector2i(96, 96))
	var det_ok: bool = true
	for i: int in range(w2.grid.biome_indices.size()):
		if w2.grid.biome_indices[i] != w3.grid.biome_indices[i] or w2.grid.deposits[i] != w3.grid.deposits[i] or w2.grid.is_rock_wall[i] != w3.grid.is_rock_wall[i]:
			det_ok = false
			break
	_assert(det_ok, "same seed generates bit-identical map (including rock walls)")

	# 10. 3B Canyon Rock Walls & Save Version 2
	_run_3b_canyon_rock_checks()


func _run_3b_canyon_rock_checks() -> void:
	var w: SimWorld = SimWorld.new()
	w.load_data("res://data")
	w.set_sandbox_mode(true)
	w.init_world(42, Vector2i(128, 128))

	var total: int = w.grid.width * w.grid.height
	var rock_cnt: int = 0
	var dark_seen: Dictionary = {}
	for y: int in range(w.grid.height):
		for x: int in range(w.grid.width):
			var t: Vector2i = Vector2i(x, y)
			if w.grid.is_rock_wall_tile(t):
				rock_cnt += 1
			dark_seen[w.grid.get_wall_darkness(t)] = true
	var ratio: float = float(rock_cnt) / float(total)
	_assert(ratio >= 0.12 and ratio <= 0.18, "3B rock coverage in [12%%, 18%%] (got %.2f%%)" % (ratio * 100.0))
	_assert(ratio <= 0.16, "3B rock coverage targets [12%%, 16%%] (got %.2f%%)" % (ratio * 100.0))
	_assert(dark_seen.has(0) and dark_seen.has(1) and dark_seen.has(2) and dark_seen.has(3), "3B wall_darkness produces all 4 depth tiers (0, 1, 2, 3)")

	# rock_clear_r around core_center has 0 rock walls
	var rock_clear_r: int = mini(18, mini(w.grid.width, w.grid.height) / 4)
	var center: Vector2 = Vector2(float(w.core_origin.x) + float(w.core_size.x) * 0.5, float(w.core_origin.y) + float(w.core_size.y) * 0.5)
	var clear_ok: bool = true
	for y: int in range(w.grid.height):
		for x: int in range(w.grid.width):
			var d: float = Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(center)
			if d < float(rock_clear_r) and w.grid.is_rock_wall_tile(Vector2i(x, y)):
				clear_ok = false
				break
		if not clear_ok:
			break
	_assert(clear_ok, "3B rock_clear_r (%d) around C1 Core is 100%% rock-free" % rock_clear_r)

	# Single-component BFS from core_center
	var center_tile: Vector2i = Vector2i(int(floor(center.x)), int(floor(center.y)))
	var visited: PackedByteArray = MapGen._bfs_open_component(w.grid, center_tile)
	var unreach: int = 0
	for i: int in range(total):
		if w.grid.is_rock_wall[i] == 0 and visited[i] == 0:
			unreach += 1
	_assert(unreach == 0, "3B single connected open component from Core (unreachable=%d)" % unreach)

	# All 21 base deposits present and not on rock
	var dep_counts: Dictionary = {}
	var dep_on_rock: int = 0
	for y: int in range(w.grid.height):
		for x: int in range(w.grid.width):
			var t: Vector2i = Vector2i(x, y)
			var dep: String = w.grid.get_deposit(t)
			if not dep.is_empty():
				dep_counts[dep] = int(dep_counts.get(dep, 0)) + 1
				if w.grid.is_rock_wall_tile(t):
					dep_on_rock += 1
	var missing_21: Array[String] = []
	for rid: String in MapGen.BASE_21_DEPOSITS:
		if int(dep_counts.get(rid, 0)) <= 0:
			missing_21.append(rid)
	_assert(missing_21.is_empty() and dep_on_rock == 0, "3B all 21 base deposits spawned (>0) and 0 on rock (missing=%s)" % str(missing_21))

	# Test set_rock_wall obstacle version + placement rejection on L0/L1/L2 + gravel + snapshot
	var test_tile: Vector2i = w.core_origin + Vector2i(8, 2)
	var ver_before: int = w.grid.grid_obstacle_version
	w.grid.set_rock_wall(test_tile, true)
	w.grid.recompute_wall_darkness()
	_assert(w.grid.grid_obstacle_version == ver_before + 1, "3B set_rock_wall increments grid_obstacle_version")
	var snap: Dictionary = w.get_tile_snapshot(test_tile)
	_assert(bool(snap.get("is_rock_wall", false)) and int(snap.get("wall_darkness", 0)) >= 1, "3B get_tile_snapshot exposes is_rock_wall & wall_darkness")

	var chk_l0: Dictionary = w.can_place_building("V8a", test_tile, SimWorld.Direction.EAST)
	var chk_l1: Dictionary = w.can_place_building("V1", test_tile, SimWorld.Direction.EAST)
	var chk_l2: Dictionary = w.can_place_building("D2a", test_tile, SimWorld.Direction.EAST)
	_assert(not bool(chk_l0["ok"]) and str(chk_l0["reason"]) == "INVALID_TERRAIN_ROCK", "3B L0 building rejected on rock with INVALID_TERRAIN_ROCK")
	_assert(not bool(chk_l1["ok"]) and str(chk_l1["reason"]) == "INVALID_TERRAIN_ROCK", "3B L1 building rejected on rock with INVALID_TERRAIN_ROCK")
	_assert(not bool(chk_l2["ok"]) and str(chk_l2["reason"]) == "INVALID_TERRAIN_ROCK", "3B L2 building rejected on rock with INVALID_TERRAIN_ROCK")
	_assert(not w.place_gravel_road(test_tile), "3B place_gravel_road returns false on rock")

	# V6 item bridge & fluid bridge blocked by rock wall
	var br_y: int = w.core_origin.y + 4
	var br_x: int = w.core_origin.x - 10
	for dx: int in range(5):
		var bt: Vector2i = Vector2i(br_x + dx, br_y)
		w.grid.set_rock_wall(bt, false)
		w.grid.set_deposit(bt, "")
	w.grid.set_rock_wall(Vector2i(br_x + 1, br_y), true)
	var b_src: int = w.execute_build_plan("V6", Vector2i(br_x, br_y), SimWorld.Direction.EAST)
	var b_dst: int = w.execute_build_plan("V6", Vector2i(br_x + 2, br_y), SimWorld.Direction.EAST)
	var b_out: int = w.execute_build_plan("V1", Vector2i(br_x + 3, br_y), SimWorld.Direction.EAST)
	_assert(b_src > 0 and b_dst > 0 and b_out > 0, "3B placed V6 item bridge across rock test")
	w.belts.try_insert_solid(w, b_src, "stone", SimWorld.Direction.EAST)
	for _i: int in range(30):
		w.step_tick()
	_assert(not w.belts.slots.has(b_dst) and not w.belts.slots.has(b_out), "3B V6 item bridge blocked across rock wall")

	var fl_y: int = br_y + 2
	for dx: int in range(5):
		var ft: Vector2i = Vector2i(br_x + dx, fl_y)
		w.grid.set_rock_wall(ft, false)
		w.grid.set_deposit(ft, "")
	w.grid.set_rock_wall(Vector2i(br_x + 1, fl_y), true)
	var f_src: int = w.execute_build_plan("V6", Vector2i(br_x, fl_y), SimWorld.Direction.EAST, SimWorld.Layer.LAYER_FLUID)
	var f_dst: int = w.execute_build_plan("V6", Vector2i(br_x + 2, fl_y), SimWorld.Direction.EAST, SimWorld.Layer.LAYER_FLUID)
	_assert(f_src > 0 and f_dst > 0, "3B placed V6 fluid bridge across rock test")
	w.fluids.try_insert_fluid(w, f_src, "water", 15.0, SimWorld.Direction.EAST)
	for _i: int in range(30):
		w.step_tick()
	_assert(float(w.fluids.get_fluid_state(f_dst).get("amount", 0.0)) <= 0.001, "3B V6 fluid bridge blocked across rock wall")

	# Save/Load v2 roundtrip & v1 compat
	_assert(SimSaveLoad.SAVE_VERSION == 2, "3B SimSaveLoad.SAVE_VERSION == 2")
	var mut_tile: Vector2i = w.core_origin + Vector2i(0, 7)
	w.grid.set_rock_wall(mut_tile, true)
	w.grid.recompute_wall_darkness()
	var saved_v2: Dictionary = w.export_state()
	_assert(int(saved_v2.get("save_version", 0)) == 2 and saved_v2.has("is_rock_wall_b64"), "3B export_state writes save_version=2 & is_rock_wall_b64")

	var w_rt: SimWorld = SimWorld.new()
	w_rt.load_data("res://data")
	var err_rt: Error = w_rt.import_state(saved_v2)
	_assert(err_rt == OK and w_rt.grid.is_rock_wall_tile(mut_tile) and w_rt.grid.get_wall_darkness(mut_tile) >= 1, "3B v2 import_state restores runtime rock mutations & wall_darkness")

	var v1_state: Dictionary = saved_v2.duplicate(true)
	v1_state["save_version"] = 1
	v1_state.erase("is_rock_wall_b64")
	var w_v1: SimWorld = SimWorld.new()
	w_v1.load_data("res://data")
	var err_v1: Error = w_v1.import_state(v1_state)
	var v1_rocks: int = 0
	for i: int in range(w_v1.grid.is_rock_wall.size()):
		if w_v1.grid.is_rock_wall[i] != 0:
			v1_rocks += 1
	_assert(err_v1 == OK and v1_rocks == 0 and w_v1.grid.get_wall_darkness(mut_tile) == 0, "3B v1 import_state clears all is_rock_wall & wall_darkness for backward compat")

	# 11. v6.1 Phase 1A (ST-02): Strict AND Tech Gating, FoW Deposit Discovery, 26/26 Reachability, V6 Smooth Bridge
	_run_v61_phase1a_checks()


func _run_v61_phase1a_checks() -> void:
	# 1. T0 non-leak: ice / crude_oil must NOT reveal T2 nodes while requires_nodes are locked
	var wt: SimWorld = SimWorld.new()
	wt.load_data("res://data")
	wt.init_world(101, Vector2i(96, 96))
	_assert(wt.unlocked_techs.size() == 1 and wt.unlocked_techs.has("t0_starter"), "ST-02 T0 starts with only t0_starter unlocked")
	_assert(not wt.revealed_techs.has("t2_cryo_coolant") and not wt.revealed_techs.has("t2_petrochem"), "ST-02 T0 init_world leaks 0 T2 tech nodes")
	wt.notify_resource_discovered("ice")
	wt.notify_resource_discovered("crude_oil")
	_assert(not wt.revealed_techs.has("t2_cryo_coolant") and not wt.revealed_techs.has("t2_petrochem"), "ST-02 discovering ice/crude_oil at T0 does not leak t2_cryo_coolant or t2_petrochem")

	# 2. Early lava discovery + parent unlock cascade reveals t2_geothermal_sulfur automatically
	wt.notify_resource_discovered("lava")
	_assert(not wt.revealed_techs.has("t2_geothermal_sulfur"), "ST-02 discovering lava at T0 does not reveal t2_geothermal_sulfur")
	var prereq_chain: Array[String] = [
		"t1_power_water", "t1_electric_mining", "t1_metallurgy", "t1_concrete", "t1_fluids_chem", "t2_petrochem"
	]
	for res_seed: String in ["brick", "iron_ingot", "copper_wire", "copper_ingot", "tin_ore", "coal", "limestone", "gravel", "cement", "bronze", "glass", "lead_ore", "sulfur", "crude_oil", "steel", "concrete"]:
		wt.core_try_insert(res_seed, 200)
	var chain_ok: bool = true
	for nid: String in prereq_chain:
		if not wt.unlock_tech_node(nid):
			chain_ok = false
			break
	_assert(chain_ok and wt.revealed_techs.has("t2_geothermal_sulfur"), "ST-02 unlocking t2_petrochem cascades reveal to t2_geothermal_sulfur from early lava discovery")

	# 3. FoW VISIBLE transition discovers liquids (water, crude_oil, natural_gas, lava) & hardness-2 ores
	var wf: SimWorld = SimWorld.new()
	wf.load_data("res://data")
	wf.init_world(202, Vector2i(96, 96))
	var probe_origin: Vector2i = Vector2i(10, 10)
	var test_deps: Array[String] = ["water", "crude_oil", "natural_gas", "lava", "tin_ore", "lead_ore", "sulfur", "limestone", "salt"]
	wf.discovered_resources.clear()
	for i: int in range(test_deps.size()):
		var t: Vector2i = probe_origin + Vector2i(i % 3, i / 3)
		wf.grid.set_rock_wall(t, false)
		wf.grid.set_deposit(t, test_deps[i])
		_assert(wf.fog.get_state(t) == FogOfWar.UNEXPLORED, "ST-02 probe deposit %s starts UNEXPLORED" % test_deps[i])
	wf.drone.position = Vector2(float(probe_origin.x + 1) * SimWorld.TILE_SIZE, float(probe_origin.y + 1) * SimWorld.TILE_SIZE)
	wf.step_tick()
	var all_fow_disc: bool = true
	for dep: String in test_deps:
		if not wf.discovered_resources.has(dep):
			all_fow_disc = false
			break
	_assert(all_fow_disc, "ST-02 FoW VISIBLE transition discovers all liquids & hardness-2 deposits")

	# Drone movement/scan discovers deposit beneath/nearby even if tile was already VISIBLE
	var scan_tile: Vector2i = probe_origin + Vector2i(4, 0)
	wf.grid.set_rock_wall(scan_tile, false)
	wf.grid.set_deposit(scan_tile, "ice")
	wf.discovered_resources.erase("ice")
	wf.set_player_drone_input(Vector2(1.0, 0.0), Vector2i(-1, -1))
	for _s: int in range(15):
		wf.step_tick()
	_assert(wf.discovered_resources.has("ice"), "ST-02 PlayerDrone movement/scan discovers ice deposit")

	# 4. Full 26/26 tech tree reachability simulation from t0_starter + base deposits (0 deadlocks)
	var wa: SimWorld = SimWorld.new()
	wa.load_data("res://data")
	wa.init_world(303, Vector2i(128, 128))
	_assert(wa.tech_nodes_by_id.size() == 26, "ST-02 loaded all 26 tech nodes from data/tech_tree.json")
	for base_res: String in MapGen.BASE_21_DEPOSITS:
		wa.notify_resource_discovered(base_res)
		wa.core_try_insert(base_res, 500)

	for _pass: int in range(26):
		var unlocked_buildings: Dictionary = {}
		for tid_var: Variant in wa.unlocked_techs.keys():
			var tnode: Dictionary = wa.tech_nodes_by_id.get(str(tid_var), {}) as Dictionary
			for b_var: Variant in (tnode.get("unlocks_buildings", []) as Array):
				unlocked_buildings[str(b_var)] = true

		# Craft any recipe whose building is unlocked & whose inputs are discovered
		var made_progress: bool = false
		for rid_var: Variant in wa.recipes_by_id.keys():
			var rec: Dictionary = wa.recipes_by_id[rid_var] as Dictionary
			if not unlocked_buildings.has(str(rec.get("building_id", ""))):
				continue
			var can_craft: bool = true
			for inp_var: Variant in (rec.get("inputs", []) as Array):
				var inp_id: String = str((inp_var as Dictionary).get("resource_id", ""))
				if not wa.discovered_resources.has(inp_id):
					can_craft = false
					break
			if can_craft:
				for out_var: Variant in (rec.get("outputs", []) as Array):
					var out_id: String = str((out_var as Dictionary).get("resource_id", ""))
					if not wa.discovered_resources.has(out_id):
						made_progress = true
					wa.notify_resource_discovered(out_id)
					wa.core_try_insert(out_id, 500)

		for tid_var: Variant in wa.revealed_techs.keys():
			var tid: String = str(tid_var)
			if not wa.unlocked_techs.has(tid):
				if wa.unlock_tech_node(tid):
					made_progress = true
		if wa.unlocked_techs.size() == 26 or not made_progress:
			break
	_assert(wa.unlocked_techs.size() == 26, "ST-02 full 26/26 tech tree reachable from t0_starter with 0 deadlocks (unlocked=%d)" % wa.unlocked_techs.size())

	# 5. V6 Bridge smooth transit interpolation + Save/Load v2 JSON round-trip
	var wb: SimWorld = SimWorld.new()
	wb.load_data("res://data")
	wb.set_sandbox_mode(true)
	wb.init_world(404, Vector2i(96, 96))
	var b_origin: Vector2i = wb.core_origin + Vector2i(10, 0)
	for dx: int in range(5):
		var bt: Vector2i = b_origin + Vector2i(dx, 0)
		wb.grid.set_rock_wall(bt, false)
		wb.grid.set_deposit(bt, "")
	var v6_src: int = wb.execute_build_plan("V6", b_origin, SimWorld.Direction.EAST)
	wb.execute_build_plan("T1b", b_origin + Vector2i(1, 0), SimWorld.Direction.EAST)
	wb.execute_build_plan("T1b", b_origin + Vector2i(2, 0), SimWorld.Direction.EAST)
	var v6_dst: int = wb.execute_build_plan("V6", b_origin + Vector2i(3, 0), SimWorld.Direction.EAST)
	var v2_box: int = wb.execute_build_plan("V2", b_origin + Vector2i(4, 0), SimWorld.Direction.EAST)
	_assert(v6_src > 0 and v6_dst > 0 and v2_box > 0, "ST-02 built V6 smooth bridge test chain")

	wb.belts.try_insert_solid(wb, v6_src, "stone", SimWorld.Direction.EAST)
	var mid_snap: Dictionary = {}
	for _t: int in range(40):
		wb.step_tick()
		var s: Dictionary = wb.get_belt_items_snapshot()
		if s.has("bridge_transits"):
			var trs: Array = s["bridge_transits"] as Array
			if not trs.is_empty() and float((trs[0] as Dictionary).get("bridge_progress", 0.0)) > 0.15:
				mid_snap = s
				break
	var transit_ok: bool = false
	var mid_prog: float = -1.0
	if mid_snap.has("bridge_transits"):
		var trs: Array = mid_snap["bridge_transits"] as Array
		if trs.size() == 1:
			var tr0: Dictionary = trs[0] as Dictionary
			mid_prog = float(tr0.get("bridge_progress", -1.0))
			transit_ok = (
				mid_prog > 0.0 and mid_prog < 1.0
				and int(tr0.get("bridge_from_x", -1)) == b_origin.x
				and int(tr0.get("bridge_from_y", -1)) == b_origin.y
				and int(tr0.get("bridge_to_x", -1)) == b_origin.x + 3
				and int(tr0.get("bridge_to_y", -1)) == b_origin.y
				and str(tr0.get("resource_id", "")) == "stone"
			)
	_assert(transit_ok, "ST-02 V6 bridge snapshot exposes smooth transit with progress in (0, 1) (got %.3f)" % mid_prog)

	# Save/Load JSON round-trip mid-transit
	var json_txt: String = JSON.stringify(wb.export_state())
	var parsed_state: Variant = JSON.parse_string(json_txt)
	var wb_rt: SimWorld = SimWorld.new()
	wb_rt.load_data("res://data")
	var rt_err: Error = wb_rt.import_state(parsed_state as Dictionary)
	var rt_snap: Dictionary = wb_rt.get_belt_items_snapshot()
	var rt_ok: bool = rt_err == OK and rt_snap.has("bridge_transits") and (rt_snap["bridge_transits"] as Array).size() == 1
	if rt_ok:
		var tr_rt: Dictionary = (rt_snap["bridge_transits"] as Array)[0] as Dictionary
		rt_ok = is_equal_approx(float(tr_rt.get("bridge_progress", -1.0)), mid_prog)
	_assert(rt_ok, "ST-02 SimSaveLoad JSON round-trip preserves V6 bridge_transits scalar state")

	for _t: int in range(100):
		wb_rt.step_tick()
	var box_ent: Dictionary = wb_rt.get_entity(v2_box)
	var delivered: int = int((box_ent.get("storage", {}) as Dictionary).get("stone", 0))
	_assert(delivered == 1 and not wb_rt.get_belt_items_snapshot().has("bridge_transits"), "ST-02 V6 bridge completes transit after load and delivers stone to V2")
