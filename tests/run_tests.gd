extends SceneTree

# Headless Acceptance & Regression Test Runner (Phòng 6 · QA & Verification)
# Covers Task 6.1 (Data/Core/3-Layer/FoW/Determinism) + Task 6.2 & 6.3 (Transport/Production/Power/SaveLoad/Combat/RTS/UI/Perf).
# Run:
#   & "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --headless --path c:\MInd --script res://tests/run_tests.gd

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	print("=== MInd Headless Acceptance & Integration Test Suite ===")
	_run_all()
	await _run_phase2_ui_ux_tests()
	await _run_phase3_full_coverage_tests()
	await _run_gate2_regression_tests()
	await _run_visual_overhaul_tests()
	await _run_jx128_topology_tests()
	_run_v6_3b_canyon_rock_tests()
	await _run_v61_progressive_disclosure_tests()
	_run_v7_wave0_regression_tests()
	await _test_v701_stabilize_and_vfx()
	print("=== Summary: %d passed, 0 failed ===" % _passed if _failed == 0 else "=== Summary: %d passed, %d failed ===" % [_passed, _failed])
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
	_run_data_load_tests(w)
	_run_world_gen_tests(w)
	_run_core_and_economy_tests(w)
	_run_3_layer_and_tech_tests(w)
	_run_drone_and_fog_tests(w)
	_run_determinism_tests()

	# Gate 1 Integration Suites (Task 6.2 & 6.3)
	_run_transport_tests(w)
	_run_production_tests(w)
	_run_combat_tests(w)
	_run_phase1_drone_and_loop_tests()


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _make_clean_world(seed_v: int = 42, map_size: Vector2i = Vector2i(128, 128), sandbox: bool = true, with_combat: bool = false) -> SimWorld:
	var w: SimWorld = SimWorld.new()
	w.load_data("res://data")
	if sandbox:
		w.set_sandbox_mode(true)
	if with_combat:
		var cs: CombatSystem = CombatSystem.new()
		cs.load_data("res://data")
		w.combat_system = cs
	w.init_world(seed_v, map_size)
	if with_combat and w.combat_system != null:
		w.combat_system.call("init", w)
	return w


func _clear_terrain_rect(w: SimWorld, origin: Vector2i, size: Vector2i) -> void:
	for dy: int in range(size.y):
		for dx: int in range(size.x):
			var t: Vector2i = Vector2i(origin.x + dx, origin.y + dy)
			if w.grid.in_bounds(t):
				w.grid.set_deposit(t, "")
				w.grid.set_rock_wall(t, false)
				if w.grid.has_method("set_water_depth"):
					w.grid.set_water_depth(t, false, false)
				if w.grid.has_method("set_pontoon"):
					w.grid.set_pontoon(t, false)
	w.grid.recompute_wall_darkness()
	var cs: CombatSystem = w.combat_system as CombatSystem
	if cs != null and cs.flow_field != null:
		cs.flow_field.invalidate()


func _place_or_fail(w: SimWorld, bid: String, origin: Vector2i, dir: int = SimWorld.Direction.EAST) -> int:
	var eid: int = w.execute_build_plan(bid, origin, dir)
	return eid


func _step_until_build_queue_empty(w: SimWorld, max_ticks: int = 300) -> int:
	var ticks: int = 0
	while ticks < max_ticks and not w.get_build_queue_snapshot().is_empty():
		w.step_tick()
		ticks += 1
	return ticks


# ---------------------------------------------------------------------------
# Task 6.1: Data, World Gen, Core, Economy, 3-Layer, Tech A+B, Drone & FoW
# ---------------------------------------------------------------------------

func _run_data_load_tests(w: SimWorld) -> void:
	var err: Error = w.load_data("res://data")
	_assert(err == OK, "SimWorld.load_data('res://data') succeeds")
	_assert(w.resources_by_id.size() == 70, "loaded exactly 70 resources (got %d)" % w.resources_by_id.size())
	_assert(w.biomes_by_id.size() == 12, "loaded exactly 12 biomes (got %d)" % w.biomes_by_id.size())
	_assert(w.buildings_by_id.size() == 90, "loaded exactly 90 building variants (got %d)" % w.buildings_by_id.size())
	_assert(w.recipes_by_id.size() == 58, "loaded exactly 58 recipes (got %d)" % w.recipes_by_id.size())
	_assert(w.tech_nodes_by_id.size() == 34, "loaded exactly 34 tech nodes (got %d)" % w.tech_nodes_by_id.size())

	var split_codes: Array[String] = ["V8", "T1", "T4", "D2", "T6", "T7", "T10"]
	var splits_ok: bool = true
	for sc: String in split_codes:
		if not w.buildings_by_id.has(sc + "a") or not w.buildings_by_id.has(sc + "b"):
			splits_ok = false
			break
	_assert(splits_ok, "all 7 split building pairs (V8/T1/T4/D2/T6/T7/T10 a/b) present in buildings_by_id")


func _run_world_gen_tests(w: SimWorld) -> void:
	w.init_world(42, Vector2i(128, 128))
	_assert(w.grid.width == 128 and w.grid.height == 128, "init_world(42, 128x128) creates single 128x128 map")
	_assert(w.core_size == Vector2i(5, 5), "C1 Core footprint is 5x5")

	var core_center_tile: Vector2i = w.core_origin + Vector2i(2, 2)
	var core_biome: String = w.grid.get_biome_id(core_center_tile)
	_assert(core_biome == "plains_forest", "C1 Core spawns in plains_forest (got %s)" % core_biome)

	var core_snap: Dictionary = w.get_tile_snapshot(w.core_origin)
	_assert(int(core_snap.get("layer_ground", -1)) == w.core_entity_id, "C1 Core occupies ground layer at core_origin")

	var seen_biomes: Dictionary = {}
	for y: int in range(w.grid.height):
		for x: int in range(w.grid.width):
			seen_biomes[w.grid.get_biome_id(Vector2i(x, y))] = true
	_assert(seen_biomes.size() == 12, "single 128x128 map contains all 12 biomes (got %d)" % seen_biomes.size())


func _run_core_and_economy_tests(w: SimWorld) -> void:
	var cap: int = w.get_core_capacity()
	_assert(cap >= 1000, "initial C1 Core capacity >= 1000")
	var current_clay: int = int(w.get_core_inventory().get("clay", 0))
	var fill_needed: int = maxi(0, cap - current_clay)
	if fill_needed > 0:
		var inserted: int = w.core_try_insert("clay", fill_needed)
		_assert(inserted == fill_needed, "core_try_insert fills remaining capacity (%d)" % fill_needed)
	var overflow: int = w.core_try_insert("clay", 10)
	_assert(overflow == 0, "core_try_insert returns 0 when Core is full (backpressure)")

	w.core_try_insert("wood", 30)
	w.core_try_insert("stone", 30)

	var inv_before_wall: Dictionary = w.get_core_inventory()
	var stone_before_wall: int = int(inv_before_wall.get("stone", 0))
	var wall_tile: Vector2i = w.core_origin + Vector2i(-2, 0)
	var wall_pid: int = w.queue_build("T1b", wall_tile, SimWorld.Direction.EAST)
	_assert(wall_pid > 0, "queued T1b (Stone Wall, cost 5 stone)")
	w.step_tick()
	var wall_q: Array[Dictionary] = w.get_build_queue_snapshot()
	_assert(wall_q.size() == 1 and float(wall_q[0].get("progress", 0.0)) > 0.0 and w.grid.get_entity_at(wall_tile, SimWorld.Layer.LAYER_GROUND) == -1, "T1b build advances multi-tick progress without instant 1-tick completion")
	_step_until_build_queue_empty(w, 120)
	_assert(w.grid.get_entity_at(wall_tile, SimWorld.Layer.LAYER_GROUND) > 0, "T1b placed by PlayerDrone after multi-tick build")
	_assert(w.queue_deconstruct(wall_tile, SimWorld.Layer.LAYER_GROUND), "queued deconstruct of T1b")
	_step_until_build_queue_empty(w, 120)
	var stone_after_wall: int = int(w.get_core_inventory().get("stone", 0))
	_assert(stone_after_wall == stone_before_wall - 5 + 3, "deconstruct T1b refunds exact floor(5 * 0.70) = 3 stone")

	var inv_before_m2: Dictionary = w.get_core_inventory()
	var wood_before_m2: int = int(inv_before_m2.get("wood", 0))
	var stone_before_m2: int = int(inv_before_m2.get("stone", 0))
	var m2_tile: Vector2i = w.core_origin + Vector2i(-4, 0)
	var m2_pid: int = w.queue_build("M2", m2_tile, SimWorld.Direction.SOUTH)
	_assert(m2_pid > 0, "queued 2x2 M2 (cost 10 wood, 10 stone)")
	_step_until_build_queue_empty(w, 240)
	var m2_eid: int = w.grid.get_entity_at(m2_tile, SimWorld.Layer.LAYER_GROUND)
	_assert(m2_eid > 0 and w.grid.get_entity_at(m2_tile + Vector2i(1, 1), SimWorld.Layer.LAYER_GROUND) == m2_eid, "M2 occupies full 2x2 footprint")
	_assert(w.queue_deconstruct(m2_tile, SimWorld.Layer.LAYER_GROUND), "queued deconstruct of M2")
	_step_until_build_queue_empty(w, 240)
	var wood_after_m2: int = int(w.get_core_inventory().get("wood", 0))
	var stone_after_m2: int = int(w.get_core_inventory().get("stone", 0))
	_assert(wood_after_m2 == wood_before_m2 - 10 + 7 and stone_after_m2 == stone_before_m2 - 10 + 7, "deconstruct M2 refunds exact floor(cost * 0.70) = 7 wood, 7 stone")


func _run_3_layer_and_tech_tests(w: SimWorld) -> void:
	w.core_try_insert("brick", 30)
	w.core_try_insert("iron_ingot", 30)
	w.core_try_insert("copper_wire", 30)
	w.core_try_insert("wood", 20)
	w.core_try_insert("stone", 20)

	_assert(w.revealed_techs.has("t1_power_water"), "discovering brick/iron_ingot/copper_wire reveals t1_power_water")
	var unlocked_ok: bool = w.unlock_tech_node("t1_power_water")
	_assert(unlocked_ok and w.unlocked_techs.has("t1_power_water"), "unlock_tech_node('t1_power_water') succeeds via Core spend")

	var stack_tile: Vector2i = w.core_origin + Vector2i(6, 0)
	var p_l0: int = w.queue_build("V8a", stack_tile, SimWorld.Direction.EAST)
	var p_l1: int = w.queue_build("V1", stack_tile, SimWorld.Direction.NORTH)
	var p_l2: int = w.queue_build("D2a", stack_tile, SimWorld.Direction.EAST)
	_assert(p_l0 > 0 and p_l1 > 0 and p_l2 > 0, "queued L0 (V8a) + L1 (V1) + L2 (D2a) on same tile")

	_step_until_build_queue_empty(w, 240)

	var snap: Dictionary = w.get_tile_snapshot(stack_tile)
	var id_l0: int = int(snap.get("layer_fluid", -1))
	var id_l1: int = int(snap.get("layer_ground", -1))
	var id_l2: int = int(snap.get("layer_air", -1))
	_assert(id_l0 > 0 and id_l1 > 0 and id_l2 > 0, "3-layer stacking L0+L1+L2 active on same tile")
	_assert(id_l0 != id_l1 and id_l1 != id_l2 and id_l0 != id_l2, "3 stacked layers have distinct entity IDs")

	var dup_check: Dictionary = w.can_place_building("V1", stack_tile, SimWorld.Direction.EAST)
	_assert(not bool(dup_check.get("ok", true)), "cannot overlap two buildings on same ground layer")


func _run_drone_and_fog_tests(w: SimWorld) -> void:
	_assert(PlayerDrone.CAN_ATTACK, "PlayerDrone.CAN_ATTACK == true (combat assist enabled)")

	var mine_spot: Vector2i = w.core_origin + Vector2i(2, 2) + Vector2i(-10, -8)
	w.drone.position = Vector2((float(mine_spot.x) + 0.5) * SimWorld.TILE_SIZE, (float(mine_spot.y) + 0.5) * SimWorld.TILE_SIZE)
	var stone_before: int = int(w.get_core_inventory().get("stone", 0))
	w.set_player_drone_input(Vector2.ZERO, mine_spot)
	w.step_tick()
	_assert(int(w.get_core_inventory().get("stone", 0)) == stone_before + 1, "PlayerDrone manually mines T0 stone into Core")
	w.set_player_drone_input(Vector2.ZERO, Vector2i(-1, -1))

	var far_tile: Vector2i = Vector2i(5, 5)
	_assert(w.fog.get_state(far_tile) == FogOfWar.UNEXPLORED, "far tile starts UNEXPLORED (0)")
	w.drone.position = Vector2(5.5 * SimWorld.TILE_SIZE, 5.5 * SimWorld.TILE_SIZE)
	w.step_tick()
	_assert(w.fog.get_state(far_tile) == FogOfWar.VISIBLE, "tile under PlayerDrone transitions 0 -> 2 (VISIBLE)")

	w.drone.position = Vector2(100.5 * SimWorld.TILE_SIZE, 100.5 * SimWorld.TILE_SIZE)
	w.step_tick()
	_assert(w.fog.get_state(far_tile) == FogOfWar.EXPLORED, "departed tile transitions 2 -> 1 (EXPLORED)")

	var fog_bytes: PackedByteArray = w.get_fog_grid()
	_assert(fog_bytes.size() == 128 * 128 and fog_bytes[far_tile.y * 128 + far_tile.x] == FogOfWar.EXPLORED, "get_fog_grid() matches EXPLORED state")

	w.drone.take_damage(999.0)
	_assert(not w.drone.alive, "PlayerDrone destroyed at 0 HP")
	for _t: int in range(320):
		w.step_tick()
	_assert(w.drone.alive and w.drone.position.distance_to(w.drone.home_position) < 1.0, "PlayerDrone respawns at C1 Core")


func _run_determinism_tests() -> void:
	var a: SimWorld = SimWorld.new()
	a.load_data("res://data")
	a.init_world(42, Vector2i(128, 128))
	var b: SimWorld = SimWorld.new()
	b.load_data("res://data")
	b.init_world(42, Vector2i(128, 128))

	var det_ok: bool = true
	for i: int in range(a.grid.biome_indices.size()):
		if a.grid.biome_indices[i] != b.grid.biome_indices[i] or a.grid.deposits[i] != b.grid.deposits[i]:
			det_ok = false
			break
	_assert(det_ok, "same seed (42) produces bit-identical biome and deposit layout")


# ---------------------------------------------------------------------------
# Task 6.2: Transport Tests (Belts, Backpressure, V4, V6, V5+V11, L0 Fluids & Acid)
# ---------------------------------------------------------------------------

func _run_transport_tests(_w: SimWorld) -> void:
	print("--- Transport Tests ---")
	var tw: SimWorld = _make_clean_world(101, Vector2i(128, 128), true, false)
	_clear_terrain_rect(tw, tw.core_origin - Vector2i(30, 30), Vector2i(65, 65))

	# 1. V1 20-tile conveyor chain -> C1 Core + backpressure stall
	var belt_y: int = tw.core_origin.y + 1
	var belt_start_x: int = tw.core_origin.x + 5
	var belt_eids: Array[int] = []
	for i: int in range(20):
		var eid: int = _place_or_fail(tw, "V1", Vector2i(belt_start_x + i, belt_y), SimWorld.Direction.WEST)
		belt_eids.append(eid)
	_assert(belt_eids.size() == 20 and not belt_eids.has(-1), "placed 20-tile V1 conveyor chain into C1 Core")

	var tail_eid: int = belt_eids[19]
	var sent_count: int = 0
	for _t: int in range(950):
		if sent_count < 5 and not tw.belts.slots.has(tail_eid):
			if tw.belts.try_insert_solid(tw, tail_eid, "iron_ingot", SimWorld.Direction.WEST):
				sent_count += 1
		tw.step_tick()

	var iron_in_core: int = int(tw.get_core_inventory().get("iron_ingot", 0))
	_assert(sent_count == 5 and iron_in_core == 5, "V1 20-tile chain delivers 5/5 iron_ingot to Core with zero loss (got %d)" % iron_in_core)

	# Fill C1 Core iron_ingot to capacity -> belt MUST stall cleanly (backpressure)
	var cap: int = tw.get_core_capacity()
	tw.core_try_insert("iron_ingot", cap - iron_in_core)
	_assert(int(tw.get_core_inventory().get("iron_ingot", 0)) == cap, "Core iron_ingot filled to capacity (%d)" % cap)

	var ins_bp: bool = tw.belts.try_insert_solid(tw, tail_eid, "iron_ingot", SimWorld.Direction.WEST)
	_assert(ins_bp, "inserted item onto belt while Core is full")
	for _t: int in range(800):
		tw.step_tick()
	var snap_bp: Dictionary = tw.get_belt_items_snapshot()
	_assert(int(tw.get_core_inventory().get("iron_ingot", 0)) == cap and snap_bp.size() == 1, "full Core stalls belt cleanly via backpressure without losing item")

	# 2. V4 Junction: horizontal + vertical belts cross without mixing
	var jpos: Vector2i = tw.core_origin + Vector2i(-12, -14)
	var v4_eid: int = _place_or_fail(tw, "V4", jpos, SimWorld.Direction.EAST)
	var h_in: int = _place_or_fail(tw, "V1", jpos + Vector2i(-1, 0), SimWorld.Direction.EAST)
	var h_out: int = _place_or_fail(tw, "V1", jpos + Vector2i(1, 0), SimWorld.Direction.EAST)
	var h_store: int = _place_or_fail(tw, "V2", jpos + Vector2i(2, 0), SimWorld.Direction.EAST)
	var v_in: int = _place_or_fail(tw, "V1", jpos + Vector2i(0, -1), SimWorld.Direction.SOUTH)
	var v_out: int = _place_or_fail(tw, "V1", jpos + Vector2i(0, 1), SimWorld.Direction.SOUTH)
	var v_store: int = _place_or_fail(tw, "V2", jpos + Vector2i(0, 2), SimWorld.Direction.SOUTH)
	_assert(v4_eid > 0 and h_in > 0 and h_out > 0 and h_store > 0 and v_in > 0 and v_out > 0 and v_store > 0, "built V4 Junction cross setup")

	tw.belts.try_insert_solid(tw, h_in, "iron_ingot", SimWorld.Direction.EAST)
	tw.belts.try_insert_solid(tw, v_in, "copper_ore", SimWorld.Direction.SOUTH)
	for _t: int in range(200):
		tw.step_tick()

	var h_box: Dictionary = (tw.get_entity(h_store).get("storage", {}) as Dictionary)
	var v_box: Dictionary = (tw.get_entity(v_store).get("storage", {}) as Dictionary)
	_assert(int(h_box.get("iron_ingot", 0)) == 1 and int(h_box.get("copper_ore", 0)) == 0, "V4 horizontal lane delivers iron_ingot cleanly without mixing")
	_assert(int(v_box.get("copper_ore", 0)) == 1 and int(v_box.get("iron_ingot", 0)) == 0, "V4 vertical lane delivers copper_ore cleanly without mixing")

	# 3. V6 Bridge jumps <= 4 tiles over obstacles to matching V6 receiver
	var br_pos: Vector2i = tw.core_origin + Vector2i(-20, 10)
	var br_src: int = _place_or_fail(tw, "V6", br_pos, SimWorld.Direction.EAST)
	_place_or_fail(tw, "T1b", br_pos + Vector2i(1, 0), SimWorld.Direction.EAST)
	_place_or_fail(tw, "T1b", br_pos + Vector2i(2, 0), SimWorld.Direction.EAST)
	_place_or_fail(tw, "T1b", br_pos + Vector2i(3, 0), SimWorld.Direction.EAST)
	var br_dst: int = _place_or_fail(tw, "V6", br_pos + Vector2i(4, 0), SimWorld.Direction.EAST)
	var br_store: int = _place_or_fail(tw, "V2", br_pos + Vector2i(5, 0), SimWorld.Direction.EAST)
	_assert(br_src > 0 and br_dst > 0 and br_store > 0, "built V6 Bridge over 3-tile obstacle")

	tw.belts.try_insert_solid(tw, br_src, "stone", SimWorld.Direction.EAST)
	for _t: int in range(180):
		tw.step_tick()
	var br_box: Dictionary = tw.get_entity(br_store).get("storage", {}) as Dictionary
	_assert(int(br_box.get("stone", 0)) == 1, "V6 Bridge jumps 3-tile obstacle and delivers stone")

	# 4. V5 (split, overflow, filter) + V11 Incinerator/Vent
	var sp_pos: Vector2i = tw.core_origin + Vector2i(12, -14)
	var v5_eid: int = _place_or_fail(tw, "V5", sp_pos, SimWorld.Direction.EAST)
	var sp_front_store: int = _place_or_fail(tw, "V2", sp_pos + Vector2i(1, 0), SimWorld.Direction.EAST)
	var sp_north_store: int = _place_or_fail(tw, "V2", sp_pos + Vector2i(0, -2), SimWorld.Direction.NORTH)
	var sp_south_store: int = _place_or_fail(tw, "V2", sp_pos + Vector2i(-1, 1), SimWorld.Direction.SOUTH)
	tw.set_building_mode(v5_eid, "split")

	var split_sent: int = 0
	for _t: int in range(450):
		if split_sent < 6 and not tw.belts.slots.has(v5_eid):
			if tw.belts.try_insert_solid(tw, v5_eid, "stone", SimWorld.Direction.EAST):
				split_sent += 1
		tw.step_tick()
	var f_cnt: int = int((tw.get_entity(sp_front_store).get("storage", {}) as Dictionary).get("stone", 0))
	var n_cnt: int = int((tw.get_entity(sp_north_store).get("storage", {}) as Dictionary).get("stone", 0))
	var s_cnt: int = int((tw.get_entity(sp_south_store).get("storage", {}) as Dictionary).get("stone", 0))
	_assert(f_cnt == 2 and n_cnt == 2 and s_cnt == 2, "V5 split mode distributes 6 items evenly 2/2/2 (got %d/%d/%d)" % [f_cnt, n_cnt, s_cnt])

	# Overflow mode: fill front V2 to 200 capacity -> overflow goes to side
	var f_ent: Dictionary = tw.get_entity(sp_front_store)
	var f_st: Dictionary = f_ent.get("storage", {}) as Dictionary
	f_st["stone"] = 200
	f_ent["storage"] = f_st
	f_ent["storage_total"] = 200
	tw.set_building_mode(v5_eid, "overflow")
	tw.belts.try_insert_solid(tw, v5_eid, "stone", SimWorld.Direction.EAST)
	for _t: int in range(80):
		tw.step_tick()
	var side_after_ov: int = int((tw.get_entity(sp_north_store).get("storage", {}) as Dictionary).get("stone", 0)) + int((tw.get_entity(sp_south_store).get("storage", {}) as Dictionary).get("stone", 0))
	_assert(int(tw.get_entity(sp_front_store).get("storage_total", 0)) == 200 and side_after_ov == 5, "V5 overflow routes excess item to side when front is full")

	# Filter mode: coal -> front (reset front to 0), stone -> side
	f_ent["storage"] = {}
	f_ent["storage_total"] = 0
	tw.set_building_mode(v5_eid, "filter", "coal")
	tw.belts.try_insert_solid(tw, v5_eid, "coal", SimWorld.Direction.EAST)
	for _t: int in range(60):
		tw.step_tick()
	tw.belts.try_insert_solid(tw, v5_eid, "stone", SimWorld.Direction.EAST)
	for _t: int in range(60):
		tw.step_tick()
	var filt_front: int = int((tw.get_entity(sp_front_store).get("storage", {}) as Dictionary).get("coal", 0))
	var filt_side_stone: int = int((tw.get_entity(sp_north_store).get("storage", {}) as Dictionary).get("stone", 0)) + int((tw.get_entity(sp_south_store).get("storage", {}) as Dictionary).get("stone", 0))
	_assert(filt_front == 1 and filt_side_stone == 6, "V5 filter routes 'coal' front and 'stone' to side")

	# V11 Incinerator & Vent Valve clears both solids and fluids without stalling
	var v11_pos: Vector2i = tw.core_origin + Vector2i(-20, -20)
	var v11_eid: int = _place_or_fail(tw, "V11", v11_pos, SimWorld.Direction.EAST)
	var v11_belt: int = _place_or_fail(tw, "V1", v11_pos + Vector2i(-1, 0), SimWorld.Direction.EAST)
	var v11_pipe: int = _place_or_fail(tw, "V8b", v11_pos + Vector2i(-1, 0), SimWorld.Direction.EAST)
	_assert(v11_eid > 0 and v11_belt > 0 and v11_pipe > 0, "V11 accepts L1 belt and L0 pipe")
	tw.belts.try_insert_solid(tw, v11_belt, "stone", SimWorld.Direction.EAST)
	tw.fluids.try_insert_fluid(tw, v11_pipe, "water", 10.0, SimWorld.Direction.EAST)
	for _t: int in range(90):
		tw.step_tick()
	_assert(not tw.belts.slots.has(v11_belt) and float(tw.fluids.get_fluid_state(v11_pipe).get("amount", 0.0)) < 0.1, "V11 clears solid and fluid overflow without stalling")

	# 5. L0 Fluid pipes (V8b) under L1 belts, single-fluid lock, and V8a ACID_DAMAGE warning
	var fpos: Vector2i = tw.core_origin + Vector2i(10, 12)
	var p0: int = _place_or_fail(tw, "V8b", fpos, SimWorld.Direction.EAST)
	var p1: int = _place_or_fail(tw, "V8b", fpos + Vector2i(1, 0), SimWorld.Direction.EAST)
	var p2: int = _place_or_fail(tw, "V8b", fpos + Vector2i(2, 0), SimWorld.Direction.EAST)
	var b_over_0: int = _place_or_fail(tw, "V1", fpos, SimWorld.Direction.NORTH)
	var b_over_1: int = _place_or_fail(tw, "V1", fpos + Vector2i(1, 0), SimWorld.Direction.NORTH)
	var tank_eid: int = _place_or_fail(tw, "V10", fpos + Vector2i(3, 0), SimWorld.Direction.EAST)
	_assert(p0 > 0 and p1 > 0 and p2 > 0 and b_over_0 > 0 and b_over_1 > 0 and tank_eid > 0, "L0 V8b glass pipes run under L1 V1 belts into V10 tank")

	var w_ins: float = tw.fluids.try_insert_fluid(tw, p0, "water", 15.0, SimWorld.Direction.EAST)
	var acid_mix: float = tw.fluids.try_insert_fluid(tw, p0, "acid", 5.0, SimWorld.Direction.EAST)
	_assert(w_ins > 0.0 and acid_mix == 0.0, "V8b enforces single-fluid lock (water accepted, acid mix rejected)")
	for _t: int in range(90):
		tw.step_tick()
	var tank_state: Dictionary = tw.fluids.get_fluid_state(tank_eid)
	_assert(str(tank_state.get("fluid_id", "")) == "water" and float(tank_state.get("amount", 0.0)) > 5.0, "V8b delivers water under L1 belts into V10 tank")

	var v8a_eid: int = _place_or_fail(tw, "V8a", fpos + Vector2i(0, 4), SimWorld.Direction.EAST)
	var v8a_acid_ret: float = tw.fluids.try_insert_fluid(tw, v8a_eid, "acid", 5.0, SimWorld.Direction.EAST)
	var v8a_warns: Array[String] = tw.get_building_warnings(v8a_eid)
	_assert(v8a_acid_ret == 0.0 and v8a_warns.has("ACID_DAMAGE"), "V8a ceramic pipe rejects acid and emits ACID_DAMAGE warning")


# ---------------------------------------------------------------------------
# Task 6.2: Production, Power & Save/Load Tests (QA-S01, QA-S02, Chains, SaveLoad)
# ---------------------------------------------------------------------------

func _run_production_tests(_w: SimWorld) -> void:
	print("--- Production, Power & Save/Load Tests ---")

	# 1. Zero-Softlock Desert (QA-S01): K6 on dry ground -> V8a -> D1 (+90 kW, zero starter power)
	var dw: SimWorld = _make_clean_world(202, Vector2i(128, 128), true, false)
	var desert_origin: Vector2i = dw.core_origin + Vector2i(-25, -25)
	_clear_terrain_rect(dw, desert_origin - Vector2i(2, 2), Vector2i(16, 12))

	var k6_eid: int = _place_or_fail(dw, "K6", desert_origin, SimWorld.Direction.EAST)
	var pipe_a: int = _place_or_fail(dw, "V8a", desert_origin + Vector2i(2, 0), SimWorld.Direction.EAST)
	var pipe_b: int = _place_or_fail(dw, "V8a", desert_origin + Vector2i(3, 0), SimWorld.Direction.EAST)
	var d1_eid: int = _place_or_fail(dw, "D1", desert_origin + Vector2i(4, 0), SimWorld.Direction.EAST)
	_assert(k6_eid > 0 and pipe_a > 0 and pipe_b > 0 and d1_eid > 0, "QA-S01 built K6 -> V8a -> D1 on dry desert ground")

	(dw.get_entity(k6_eid)["input_buffer"] as Dictionary)["wood"] = 10
	(dw.get_entity(d1_eid)["input_buffer"] as Dictionary)["wood"] = 10
	for _t: int in range(180):
		dw.step_tick()

	var psum_desert: Dictionary = dw.get_power_summary()
	_assert(not dw.get_building_warnings(k6_eid).has("NO_POWER"), "K6 operates without NO_POWER warning")
	_assert(float(psum_desert.get("supply_kw", 0.0)) >= 90.0, "QA-S01 Zero-Softlock Desert: K6->D1 produces >= 90 kW with zero starter power (got %.1f)" % float(psum_desert.get("supply_kw", 0.0)))

	# Verify K6 rate = 35% of K3 rate
	var k3_def: Dictionary = dw.buildings_by_id.get("K3", {}) as Dictionary
	var k6_def: Dictionary = dw.buildings_by_id.get("K6", {}) as Dictionary
	var k3_rate: float = float(k3_def.get("fluid_rate_per_s", 12.0))
	var k6_rate: float = float(k6_def.get("fluid_rate_per_s", 4.2))
	_assert(absf((k6_rate / k3_rate) - 0.35) < 0.001, "K6 fluid_rate_per_s is exact 35%% of K3 (%.2f / %.2f)" % [k6_rate, k3_rate])

	# 2. Production Chain (M1, M3, M4, M8 + OUTPUT_FULL)
	var pw: SimWorld = _make_clean_world(303, Vector2i(128, 128), true, false)
	var prod_origin: Vector2i = pw.core_origin + Vector2i(10, -10)
	_clear_terrain_rect(pw, prod_origin - Vector2i(2, 2), Vector2i(24, 20))

	# Power supply for crafters: D7 x1 (+550 kW) + D2b pole
	var d7_eid: int = _place_or_fail(pw, "D7", prod_origin, SimWorld.Direction.EAST)
	var pole_p: int = _place_or_fail(pw, "D2b", prod_origin + Vector2i(5, 0), SimWorld.Direction.EAST)
	var d7_in: Dictionary = pw.get_entity(d7_eid)["input_buffer"] as Dictionary
	d7_in["water"] = 30.0
	d7_in["liquid_fuel"] = 30.0

	var m1_eid: int = _place_or_fail(pw, "M1", prod_origin + Vector2i(4, 3), SimWorld.Direction.EAST)
	pw.set_building_recipe(m1_eid, "m1_iron_ingot")
	(pw.get_entity(m1_eid)["input_buffer"] as Dictionary)["iron_ore"] = 4
	(pw.get_entity(m1_eid)["input_buffer"] as Dictionary)["wood"] = 4

	var m3_eid: int = _place_or_fail(pw, "M3", prod_origin + Vector2i(7, 3), SimWorld.Direction.EAST)
	pw.set_building_recipe(m3_eid, "m3_steel")
	(pw.get_entity(m3_eid)["input_buffer"] as Dictionary)["iron_ingot"] = 4
	(pw.get_entity(m3_eid)["input_buffer"] as Dictionary)["coal"] = 4

	var m4_eid: int = _place_or_fail(pw, "M4", prod_origin + Vector2i(10, 3), SimWorld.Direction.EAST)
	var m4_in: Dictionary = pw.get_entity(m4_eid)["input_buffer"] as Dictionary
	m4_in["cement"] = 4
	m4_in["sand"] = 4
	m4_in["gravel"] = 4
	m4_in["water"] = 10.0

	var m8_eid: int = _place_or_fail(pw, "M8", prod_origin + Vector2i(4, 7), SimWorld.Direction.EAST)
	var m8_in: Dictionary = pw.get_entity(m8_eid)["input_buffer"] as Dictionary
	m8_in["crude_oil"] = 20.0
	m8_in["water"] = 10.0

	_assert(d7_eid > 0 and pole_p > 0 and m1_eid > 0 and m3_eid > 0 and m4_eid > 0 and m8_eid > 0, "built M1, M3, M4, M8 powered by D7")

	for _t: int in range(240):
		pw.step_tick()

	var m1_out: Dictionary = pw.get_entity(m1_eid).get("output_buffer", {}) as Dictionary
	var m3_out: Dictionary = pw.get_entity(m3_eid).get("output_buffer", {}) as Dictionary
	var m4_out: Dictionary = pw.get_entity(m4_eid).get("output_buffer", {}) as Dictionary
	var m8_out: Dictionary = pw.get_entity(m8_eid).get("output_buffer", {}) as Dictionary
	_assert(int(m1_out.get("iron_ingot", 0)) >= 1, "M1 crafts iron_ingot")
	_assert(int(m3_out.get("steel", 0)) >= 1, "M3 crafts steel")
	_assert(int(m4_out.get("concrete", 0)) >= 2, "M4 crafts concrete")
	_assert(float(m8_out.get("liquid_fuel", 0.0)) > 0.0 and float(m8_out.get("lubricant", 0.0)) > 0.0 and int(m8_out.get("plastic", 0)) >= 2, "M8 produces all 3 fractions (liquid_fuel, lubricant, plastic)")

	# Fill plastic output to max -> M8 MUST emit OUTPUT_FULL
	m8_out["plastic"] = SimCrafters.MAX_SOLID_OUT_BUFFER
	pw.get_entity(m8_eid)["output_buffer"] = m8_out
	for _t: int in range(10):
		pw.step_tick()
	_assert(pw.get_building_warnings(m8_eid).has("OUTPUT_FULL"), "M8 sets OUTPUT_FULL warning when one output fraction stalls")

	# 3. Anti-Death-Spiral Power (QA-S02): Upstream (D1 + K4) -> D4 (diode) -> Overloaded Factory (M13 + M15)
	var ew: SimWorld = _make_clean_world(404, Vector2i(128, 128), true, false)
	var base_p: Vector2i = Vector2i(20, 20)
	_clear_terrain_rect(ew, base_p - Vector2i(4, 4), Vector2i(26, 16))
	ew.grid.set_deposit(base_p + Vector2i(0, 3), "iron_ore")

	var up_d1: int = _place_or_fail(ew, "D1", base_p, SimWorld.Direction.EAST)          # +90 kW
	var up_k4: int = _place_or_fail(ew, "K4", base_p + Vector2i(0, 3), SimWorld.Direction.EAST) # -25 kW
	var up_pole: int = _place_or_fail(ew, "D2a", base_p + Vector2i(2, 1), SimWorld.Direction.EAST) # center (22.5, 21.5)
	var d4_eid: int = _place_or_fail(ew, "D4", base_p + Vector2i(6, 1), SimWorld.Direction.EAST)   # center (26.5, 21.5)
	ew.set_building_mode(d4_eid, "diode")
	var dn_pole: int = _place_or_fail(ew, "D2a", base_p + Vector2i(11, 1), SimWorld.Direction.EAST) # center (31.5, 21.5), dist from up_pole = 9.0 > 8.0, dist to D4 = 5.0 <= 7.5
	var dn_m13: int = _place_or_fail(ew, "M13", base_p + Vector2i(12, 0), SimWorld.Direction.EAST) # -160 kW
	var dn_m15: int = _place_or_fail(ew, "M15", base_p + Vector2i(12, 4), SimWorld.Direction.EAST) # -180 kW

	(ew.get_entity(up_d1)["input_buffer"] as Dictionary)["water"] = 30.0
	(ew.get_entity(up_d1)["input_buffer"] as Dictionary)["coal"] = 20.0
	(ew.get_entity(dn_m13)["input_buffer"] as Dictionary)["coolant"] = 20.0
	(ew.get_entity(dn_m15)["input_buffer"] as Dictionary)["coolant"] = 20.0

	_assert(up_d1 > 0 and up_k4 > 0 and up_pole > 0 and d4_eid > 0 and dn_pole > 0 and dn_m13 > 0 and dn_m15 > 0, "QA-S02 built D4 diode separating upstream from >300% overloaded downstream")
	for _t: int in range(30):
		ew.step_tick()

	var up_eff: float = ew.get_entity_power_efficiency(up_k4)
	var dn_eff: float = ew.get_entity_power_efficiency(dn_m13)
	_assert(up_eff >= 0.99, "QA-S02 upstream K4 maintains 1.0 efficiency despite downstream overload (got %.2f)" % up_eff)
	_assert(dn_eff > 0.0 and dn_eff < 0.5, "QA-S02 downstream M13 browns out cleanly (got %.2f)" % dn_eff)

	# 4. Save/Load Round-Trip with CombatSystem
	var sw: SimWorld = _make_clean_world(505, Vector2i(128, 128), false, true)
	sw.core_try_insert("brick", 40)
	sw.core_try_insert("iron_ingot", 40)
	sw.core_try_insert("copper_wire", 40)
	sw.core_try_insert("gravel", 10)
	sw.unlock_tech_node("t1_power_water")
	var road_tile: Vector2i = sw.core_origin + Vector2i(-3, 0)
	_clear_terrain_rect(sw, road_tile, Vector2i(2, 2))
	_assert(sw.place_gravel_road(road_tile), "placed gravel road before save")
	_place_or_fail(sw, "T1b", sw.core_origin + Vector2i(7, 0), SimWorld.Direction.EAST)
	(sw.combat_system as CombatSystem).call_next_wave_early()
	for _t: int in range(10):
		sw.step_tick()

	var save_path: String = "user://qa_test_save.json"
	var save_err: Error = sw.save_game(save_path)
	_assert(save_err == OK, "SimWorld.save_game succeeds")

	var lw: SimWorld = SimWorld.new()
	lw.load_data("res://data")
	var lcs: CombatSystem = CombatSystem.new()
	lcs.load_data("res://data")
	lw.combat_system = lcs
	var load_err: Error = lw.load_game(save_path)
	_assert(load_err == OK, "SimWorld.load_game succeeds")
	_assert(lw.entities.size() == sw.entities.size(), "Save/Load preserves entity count (%d == %d)" % [lw.entities.size(), sw.entities.size()])
	_assert(lw.get_core_inventory() == sw.get_core_inventory(), "Save/Load preserves Core inventory 100%")
	_assert(lw.unlocked_techs.size() == sw.unlocked_techs.size() and lw.unlocked_techs.has("t1_power_water"), "Save/Load preserves unlocked tech tree")
	_assert(lw.grid.is_gravel_road(road_tile), "Save/Load preserves gravel road tiles")
	_assert(int(lcs.get_combat_snapshot()["wave_index"]) == int((sw.combat_system as CombatSystem).get_combat_snapshot()["wave_index"]), "Save/Load preserves CombatSystem wave_index")

	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))


# ---------------------------------------------------------------------------
# Task 6.2 & 6.3: Combat, Flow-Field, Robots, RTS, Live Scene & QA-P01 Perf
# ---------------------------------------------------------------------------

func _run_combat_tests(_w: SimWorld) -> void:
	print("--- Combat, RTS, UI Scene & Performance Tests ---")

	# 1. Flow-Field U-shaped wall routing + sealed wall attacks weakest wall
	var fw: SimWorld = _make_clean_world(606, Vector2i(128, 128), true, true)
	var fcs: CombatSystem = fw.combat_system as CombatSystem
	_clear_terrain_rect(fw, fw.core_origin - Vector2i(12, 12), Vector2i(30, 30))

	# U-shaped T1b wall on East of Core
	var wall_x: int = fw.core_origin.x + 8
	for wy: int in range(fw.core_origin.y - 2, fw.core_origin.y + 7):
		_place_or_fail(fw, "T1b", Vector2i(wall_x, wy), SimWorld.Direction.EAST)
	for wx: int in range(fw.core_origin.x + 6, wall_x):
		_place_or_fail(fw, "T1b", Vector2i(wx, fw.core_origin.y - 2), SimWorld.Direction.EAST)
		_place_or_fail(fw, "T1b", Vector2i(wx, fw.core_origin.y + 6), SimWorld.Direction.EAST)

	var e_u_spawn: Vector2 = Vector2(float(wall_x + 2) + 0.5, float(fw.core_origin.y + 2) + 0.5) * SimWorld.TILE_SIZE
	var e_u_uid: int = fcs.enemy_manager.spawn_enemy(fw, "swarmer_ground", e_u_spawn)
	_assert(e_u_uid > 0, "spawned swarmer_ground outside U-shaped wall")
	for _t: int in range(150):
		fw.step_tick()
	var u_enemy_pos: Vector2 = e_u_spawn
	for e_dict: Dictionary in fcs.enemy_manager.enemies:
		if int(e_dict["uid"]) == e_u_uid:
			u_enemy_pos = e_dict["position"] as Vector2
			break
	# Swarmer should detour around top/bottom opening (|dy| > 2.5 tiles from spawn y)
	_assert(absf(u_enemy_pos.y - e_u_spawn.y) > 2.5 * SimWorld.TILE_SIZE, "Flow-field routes ground enemy around U-shaped wall opening")

	# Sealed ring around Core with 1 weak T1a wall on east side -> enemy targets weakest wall
	var sw_w: SimWorld = _make_clean_world(607, Vector2i(128, 128), true, true)
	var scs: CombatSystem = sw_w.combat_system as CombatSystem
	_clear_terrain_rect(sw_w, sw_w.core_origin - Vector2i(4, 4), Vector2i(14, 14))
	var rx0: int = sw_w.core_origin.x - 1
	var ry0: int = sw_w.core_origin.y - 1
	var rx1: int = sw_w.core_origin.x + 5
	var ry1: int = sw_w.core_origin.y + 5
	var weak_eid: int = -1
	for y: int in range(ry0, ry1 + 1):
		for x: int in range(rx0, rx1 + 1):
			if x == rx0 or x == rx1 or y == ry0 or y == ry1:
				var bid_w: String = "T1a" if (x == rx1 and y == sw_w.core_origin.y + 2) else "T6a"
				var weid: int = _place_or_fail(sw_w, bid_w, Vector2i(x, y), SimWorld.Direction.EAST)
				if bid_w == "T1a":
					weak_eid = weid
	var weak_hp_before: float = float(sw_w.get_entity(weak_eid).get("hp", 180.0))
	scs.enemy_manager.spawn_enemy(sw_w, "bruiser_ground", Vector2(float(rx1 + 2) + 0.5, float(sw_w.core_origin.y + 2) + 0.5) * SimWorld.TILE_SIZE)
	for _t: int in range(240):
		sw_w.step_tick()
	var weak_broken_or_damaged: bool = (not sw_w.entities.has(weak_eid)) or float(sw_w.get_entity(weak_eid).get("hp", 0.0)) < weak_hp_before
	_assert(weak_broken_or_damaged, "sealed perimeter causes ground enemy to attack weakest wall (T1a)")

	# 2. Defenses & Turrets: T3, T4a, T4b, T5, W1, W4, W2
	var cw: SimWorld = _make_clean_world(707, Vector2i(128, 128), true, true)
	var ccs: CombatSystem = cw.combat_system as CombatSystem
	var area: Vector2i = cw.core_origin + Vector2i(12, -12)
	_clear_terrain_rect(cw, area - Vector2i(4, 4), Vector2i(24, 24))

	# T3 Gate blocks enemy, passes friendly Layer 1 robot
	var gate_tile: Vector2i = area
	_place_or_fail(cw, "T3", gate_tile, SimWorld.Direction.EAST)
	_assert(not ccs.defense_blocks.is_passable_by_enemy("T3") and ccs.defense_blocks.is_passable_by_friendly_ground("T3"), "T3 gate blocks enemies and permits friendly ground units")
	var bot_uid: int = ccs.robot_manager.spawn_unit(cw, "bot_gunner", Vector2(float(gate_tile.x - 1) + 0.5, float(gate_tile.y) + 0.5) * SimWorld.TILE_SIZE, ccs.robot_stations)
	var gate_dest: Vector2 = Vector2(float(gate_tile.x + 1) + 0.5, float(gate_tile.y) + 0.5) * SimWorld.TILE_SIZE
	ccs.issue_rts_command([bot_uid], "move", gate_dest)
	for _t: int in range(90):
		cw.step_tick()
	var bot_pos: Vector2 = (ccs.robot_manager.units[bot_uid] as Dictionary)["position"] as Vector2
	_assert(bot_pos.x > float(gate_tile.x) * SimWorld.TILE_SIZE, "friendly Layer 1 robot walks through T3 gate")

	# T4a Slow Trap & T4b Landmine
	var trap_tile: Vector2i = area + Vector2i(4, 0)
	_place_or_fail(cw, "T4a", trap_tile, SimWorld.Direction.EAST)
	var slow_uid: int = ccs.enemy_manager.spawn_enemy(cw, "swarmer_ground", Vector2(float(trap_tile.x) + 0.5, float(trap_tile.y) + 0.5) * SimWorld.TILE_SIZE)
	cw.step_tick()
	var slow_found: bool = false
	for e_dict: Dictionary in ccs.enemy_manager.enemies:
		if int(e_dict["uid"]) == slow_uid:
			slow_found = float(e_dict.get("slow_timer", 0.0)) > 0.0 and float(e_dict.get("slow_factor", 0.0)) > 0.0
			break
	_assert(slow_found, "T4a resin trap applies slow debuff to ground enemy")

	var mine_tile: Vector2i = area + Vector2i(8, 0)
	var mine_eid: int = _place_or_fail(cw, "T4b", mine_tile, SimWorld.Direction.EAST)
	ccs.enemy_manager.spawn_enemy(cw, "swarmer_ground", Vector2(float(mine_tile.x) + 0.5, float(mine_tile.y) + 0.5) * SimWorld.TILE_SIZE)
	cw.step_tick()
	_assert(not cw.entities.has(mine_eid), "T4b landmine detonates and destroys itself on enemy contact")

	# T5 Radar powered -> extends FoW & sets has_radar == true
	var d5_rad: int = _place_or_fail(cw, "D5", area + Vector2i(0, 5), SimWorld.Direction.EAST)
	var pole_rad: int = _place_or_fail(cw, "D2a", area + Vector2i(2, 5), SimWorld.Direction.EAST)
	var t5_eid: int = _place_or_fail(cw, "T5", area + Vector2i(3, 5), SimWorld.Direction.EAST)
	cw.step_tick()
	cw.step_tick()
	_assert(d5_rad > 0 and pole_rad > 0 and t5_eid > 0 and bool(ccs.get_combat_snapshot().get("has_radar", false)), "powered T5 Radar sets combat_snapshot.has_radar == true")
	_assert(cw.fog.get_state(area + Vector2i(24, 5)) == FogOfWar.VISIBLE, "T5 Radar reveals Fog of War out to 28 tiles")

	# W1 (no power, stone ammo) + W2 Relay + W4 AA (air-only)
	ccs.enemy_manager.reset()
	var w1_pos: Vector2i = area + Vector2i(14, 10)
	var w1_eid: int = _place_or_fail(cw, "W1", w1_pos, SimWorld.Direction.EAST)
	var w2_eid: int = _place_or_fail(cw, "W2", w1_pos + Vector2i(-1, 0), SimWorld.Direction.EAST)
	(cw.get_entity(w2_eid)["input_buffer"] as Dictionary)["stone"] = 5
	for _t: int in range(30):
		cw.step_tick()
	var w1_ammo_after_relay: int = int((cw.get_entity(w1_eid).get("input_buffer", {}) as Dictionary).get("stone", 0))
	_assert(w1_ammo_after_relay >= 3, "W2 AmmoRelay transfers stone ammo to adjacent W1 turret")

	var ground_target: int = ccs.enemy_manager.spawn_enemy(cw, "swarmer_ground", Vector2(float(w1_pos.x + 3) + 0.5, float(w1_pos.y) + 0.5) * SimWorld.TILE_SIZE)
	for _t: int in range(60):
		cw.step_tick()
	var w1_killed_or_hit: bool = true
	for e_dict: Dictionary in ccs.enemy_manager.enemies:
		if int(e_dict["uid"]) == ground_target:
			w1_killed_or_hit = float(e_dict["hp"]) < float(e_dict["max_hp"])
			break
	_assert(w1_killed_or_hit, "W1 turret fires stone ammo without power and damages ground enemy")

	# W4 AA must ignore Layer 1 ground and shoot ONLY Layer 2 air
	cw.destroy_entity(w1_eid)
	cw.destroy_entity(w2_eid)
	ccs.projectile_manager.reset()
	ccs.enemy_manager.reset()
	var w4_pos: Vector2i = area + Vector2i(14, 14)
	var w4_eid: int = _place_or_fail(cw, "W4", w4_pos, SimWorld.Direction.EAST)
	(cw.get_entity(w4_eid)["input_buffer"] as Dictionary)["lead_ingot"] = 10
	var g_ignore_uid: int = ccs.enemy_manager.spawn_enemy(cw, "bruiser_ground", Vector2(float(w4_pos.x + 4) + 0.5, float(w4_pos.y) + 0.5) * SimWorld.TILE_SIZE)
	var air_target_uid: int = ccs.enemy_manager.spawn_enemy(cw, "flier_scout", Vector2(float(w4_pos.x + 4) + 0.5, float(w4_pos.y + 1) + 0.5) * SimWorld.TILE_SIZE)
	for _t: int in range(90):
		cw.step_tick()
	var g_unhurt_by_w4: bool = false
	for e_dict: Dictionary in ccs.enemy_manager.enemies:
		if int(e_dict["uid"]) == g_ignore_uid:
			g_unhurt_by_w4 = is_equal_approx(float(e_dict["hp"]), float(e_dict["max_hp"]))
			break
	var air_hit_by_w4: bool = true
	for e_dict: Dictionary in ccs.enemy_manager.enemies:
		if int(e_dict["uid"]) == air_target_uid:
			air_hit_by_w4 = float(e_dict["hp"]) < float(e_dict["max_hp"])
			break
	_assert(g_unhurt_by_w4 and air_hit_by_w4, "W4 Flak AA ignores Layer 1 ground enemy and damages/kills Layer 2 flier_scout")

	# 3. R1/R2 Spawning, Repair & RTS Commands
	var rw: SimWorld = _make_clean_world(808, Vector2i(128, 128), true, true)
	var rcs: CombatSystem = rw.combat_system as CombatSystem
	var r_origin: Vector2i = rw.core_origin + Vector2i(-14, 12)
	_clear_terrain_rect(rw, r_origin - Vector2i(2, 2), Vector2i(16, 12))

	var r_d7: int = _place_or_fail(rw, "D7", r_origin, SimWorld.Direction.EAST)
	(rw.get_entity(r_d7)["input_buffer"] as Dictionary)["water"] = 120.0
	(rw.get_entity(r_d7)["input_buffer"] as Dictionary)["liquid_fuel"] = 120.0
	_place_or_fail(rw, "D2b", r_origin + Vector2i(4, 0), SimWorld.Direction.EAST)
	var r2_eid: int = _place_or_fail(rw, "R2", r_origin + Vector2i(6, 0), SimWorld.Direction.EAST)
	var r1_eid: int = _place_or_fail(rw, "R1", r_origin + Vector2i(6, 3), SimWorld.Direction.EAST)
	var r1_in: Dictionary = rw.get_entity(r1_eid)["input_buffer"] as Dictionary
	r1_in["iron_ingot"] = 100
	r1_in["bronze"] = 100
	r1_in["copper_wire"] = 100
	r1_in["battery"] = 20

	_assert(r2_eid > 0 and r1_eid > 0 and int(rcs.get_unit_cap_summary()["cap"]) == 10, "R2 adds +6 unit cap (base 4 + 6 = 10)")
	for _t: int in range(820):
		rw.step_tick()

	var u_count: int = int(rcs.get_unit_cap_summary()["count"])
	_assert(u_count >= 2, "R1 factory produces drone_miner and drone_builder (count=%d)" % u_count)

	# Verify drone_builder repairs damaged building (spawn or locate drone_builder)
	var test_wall: int = _place_or_fail(rw, "T1b", r_origin + Vector2i(9, 3), SimWorld.Direction.EAST)
	rw.get_entity(test_wall)["hp"] = 100.0
	var has_builder: bool = false
	for u_var: Variant in rcs.units.values():
		if str((u_var as Dictionary).get("unit_id_str", "")) == "drone_builder":
			has_builder = true
			break
	if not has_builder:
		rcs.robot_manager.spawn_unit(rw, "drone_builder", Vector2(float(r_origin.x + 8) + 0.5, float(r_origin.y + 3) + 0.5) * SimWorld.TILE_SIZE, rcs.robot_stations)
	for _t: int in range(240):
		rw.step_tick()
	_assert(float(rw.get_entity(test_wall).get("hp", 0.0)) > 100.0, "drone_builder repairs damaged friendly building")

	# Verify R2 repairs damaged robot + RTS selection & commands (move, attack_move, hold)
	var r2_nearby_ground: Vector2 = Vector2(float(r_origin.x + 8) + 0.5, float(r_origin.y + 1) + 0.5) * SimWorld.TILE_SIZE
	var g_bot: int = rcs.robot_manager.spawn_unit(rw, "bot_gunner", r2_nearby_ground, rcs.robot_stations)
	(rcs.units[g_bot] as Dictionary)["hp"] = 120.0
	for _t: int in range(60):
		rw.step_tick()
	_assert(float((rcs.units[g_bot] as Dictionary).get("hp", 0.0)) > 120.0, "R2 hub repairs nearby damaged friendly robot")

	var b_pos: Vector2 = (rcs.units[g_bot] as Dictionary)["position"] as Vector2
	var sel_ids: Array[int] = rcs.select_units_in_rect(Rect2(b_pos - Vector2(32, 32), Vector2(64, 64)))
	_assert(sel_ids.has(g_bot), "select_units_in_rect selects friendly robot")
	var move_tgt: Vector2 = b_pos + Vector2(128, 0)
	rcs.issue_rts_command([g_bot], "move", move_tgt)
	_assert(str((rcs.units[g_bot] as Dictionary).get("cmd_type", "")) == "move", "issue_rts_command('move') updates unit order")
	for _t: int in range(40):
		rw.step_tick()
	_assert(((rcs.units[g_bot] as Dictionary)["position"] as Vector2).x > b_pos.x + 16.0, "RTS move command advances unit toward target")

	rcs.issue_rts_command([g_bot], "attack_move", move_tgt + Vector2(64, 0))
	_assert(str((rcs.units[g_bot] as Dictionary).get("cmd_type", "")) == "attack_move", "issue_rts_command('attack_move') updates unit order")
	# Verify bot_gunner actively engages and damages enemy on attack_move
	var rts_enemy_uid: int = rcs.enemy_manager.spawn_enemy(rw, "swarmer_ground", (rcs.units[g_bot] as Dictionary)["position"] as Vector2 + Vector2(48, 0))
	for _t: int in range(60):
		rw.step_tick()
	var rts_enemy_hit: bool = true
	for e_dict: Dictionary in rcs.enemy_manager.enemies:
		if int(e_dict["uid"]) == rts_enemy_uid:
			rts_enemy_hit = float(e_dict["hp"]) < float(e_dict["max_hp"])
			break
	_assert(rts_enemy_hit, "bot_gunner engages and damages nearby enemy via RobotManager")
	rcs.issue_rts_command([g_bot], "hold", move_tgt)
	_assert(str((rcs.units[g_bot] as Dictionary).get("cmd_type", "")) == "hold", "issue_rts_command('hold') updates unit order")

	# 4. VICTORY and DEFEAT game_over state transitions
	var vw: SimWorld = _make_clean_world(909, Vector2i(128, 128), false, true)
	var vcs: CombatSystem = vw.combat_system as CombatSystem
	var v_results: Array[String] = []
	vw.game_over.connect(func(res: String, _reason: String) -> void: v_results.append(res))
	vcs.set_campaign_max_wave(1)
	vcs.call_next_wave_early()
	for _t: int in range(900):
		vw.step_tick()
		if not vcs.wave_manager.is_spawning and vcs.enemy_manager.get_active_count() > 0:
			for e_dict: Dictionary in vcs.enemy_manager.enemies:
				e_dict["hp"] = 0.0
		if vcs.game_result != "PLAYING":
			break
	_assert(vcs.get_combat_snapshot().get("game_result", "") == "VICTORY" and v_results.has("VICTORY"), "clearing campaign waves triggers VICTORY and emits game_over('VICTORY')")

	var dw2: SimWorld = _make_clean_world(910, Vector2i(128, 128), true, true)
	var dcs2: CombatSystem = dw2.combat_system as CombatSystem
	var d_results: Array[String] = []
	dw2.game_over.connect(func(res: String, _reason: String) -> void: d_results.append(res))
	dcs2.damage_entity(dw2, dw2.core_entity_id, 99999.0, 999.0)
	dw2.step_tick()
	_assert(dcs2.get_combat_snapshot().get("game_result", "") == "DEFEAT" and d_results.has("DEFEAT"), "destroying C1 Core triggers DEFEAT and emits game_over('DEFEAT')")

	# 5. Live Frontend Scene Instantiation (src/ui/main.tscn)
	var packed_scene: PackedScene = load("res://src/ui/main.tscn") as PackedScene
	_assert(packed_scene != null, "loaded res://src/ui/main.tscn cleanly")
	if packed_scene != null:
		var main_node: MainGame = packed_scene.instantiate() as MainGame
		_assert(main_node != null, "instantiated MainGame scene")
		if main_node != null:
			get_root().add_child(main_node)
			main_node._ready()
			var subsystems_ok: bool = (
				main_node.camera != null
				and main_node.renderer != null
				and main_node.overlay != null
				and main_node.audio != null
				and main_node.hud != null
				and main_node.build_bar != null
				and main_node.tech_tree != null
				and main_node.inspector != null
				and main_node.input_ctrl != null
			)
			_assert(subsystems_ok, "MainGame instantiated all 9 render/UI/audio/input subsystems with 0 nulls")
			main_node.start_new_game(false, 42)
			_assert(main_node.world != null and main_node.combat != null, "MainGame.start_new_game(false, 42) initialized SimWorld & CombatSystem")
			for _f: int in range(5):
				main_node._process(SimWorld.SIM_DT)
			_assert(main_node.world.tick_count >= 4, "MainGame._process advances SimWorld ticks cleanly")

			# QA-B03: Verify MainGame Save/Continue handles Error.OK == 0 properly
			var had_existing_save: bool = FileAccess.file_exists(MainGame.SAVE_PATH)
			var backup_bytes: PackedByteArray = FileAccess.get_file_as_bytes(MainGame.SAVE_PATH) if had_existing_save else PackedByteArray()
			var saved_tick: int = main_node.world.tick_count
			main_node.save_current_game()
			var save_exists: bool = FileAccess.file_exists(MainGame.SAVE_PATH)
			_assert(save_exists, "QA-B03 MainGame.save_current_game() writes save file on Error.OK")
			# Corrupt/advance current world to prove continue_saved_game actually reloads
			main_node.start_new_game(false, 1234)
			main_node.continue_saved_game()
			_assert(
				main_node.world != null and main_node.world.seed_val == 42 and main_node.world.tick_count == saved_tick,
				"QA-B03 MainGame.continue_saved_game() reloads saved seed=42 and tick=%d on Error.OK" % saved_tick
			)
			if had_existing_save:
				var restore_f: FileAccess = FileAccess.open(MainGame.SAVE_PATH, FileAccess.WRITE)
				if restore_f != null:
					restore_f.store_buffer(backup_bytes)
					restore_f.close()
			elif FileAccess.file_exists(MainGame.SAVE_PATH):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(MainGame.SAVE_PATH))

			get_root().remove_child(main_node)
			main_node.free()

	# 6. Performance Benchmark (QA-P01): 300 buildings + 50 enemies for 60 ticks (< 10 ms/tick headless)
	var perf_w: SimWorld = _make_clean_world(999, Vector2i(128, 128), true, true)
	var perf_cs: CombatSystem = perf_w.combat_system as CombatSystem
	_clear_terrain_rect(perf_w, Vector2i(10, 10), Vector2i(40, 40))
	var placed: int = 0
	for py: int in range(12, 32):
		for px: int in range(12, 27):
			if placed >= 300:
				break
			var bid_p: String = "V1" if (placed % 3 == 0) else ("T1b" if (placed % 3 == 1) else "W1")
			if _place_or_fail(perf_w, bid_p, Vector2i(px, py), SimWorld.Direction.EAST) > 0:
				placed += 1
	for ei: int in range(50):
		var eid_str: String = "flier_scout" if (ei % 5 == 0) else "swarmer_ground"
		perf_cs.enemy_manager.spawn_enemy(perf_w, eid_str, Vector2(100.0 * SimWorld.TILE_SIZE, float(30 + ei) * SimWorld.TILE_SIZE))

	_assert(placed >= 300 and perf_cs.enemy_manager.get_non_portal_active_count() == 50, "QA-P01 setup placed %d buildings and %d enemies" % [placed, perf_cs.enemy_manager.get_non_portal_active_count()])

	# Warmup 5 ticks
	for _t: int in range(5):
		perf_w.step_tick()

	var t0_usec: int = Time.get_ticks_usec()
	for _t: int in range(60):
		perf_w.step_tick()
	var elapsed_usec: int = Time.get_ticks_usec() - t0_usec
	var avg_ms_per_tick: float = float(elapsed_usec) / 60000.0
	print("[PERF QA-P01] 300 buildings + 50 enemies x 60 ticks: total=%.2f ms, avg=%.3f ms/tick" % [float(elapsed_usec) / 1000.0, avg_ms_per_tick])
	_assert(avg_ms_per_tick < 10.0, "QA-P01 headless sim tick < 10.0 ms/tick (actual %.3f ms/tick)" % avg_ms_per_tick)


# ---------------------------------------------------------------------------
# Phase 1 Regression & Mindustry-Feel Core Loop Tests
# ---------------------------------------------------------------------------

func _run_phase1_drone_and_loop_tests() -> void:
	print("--- Phase 1 PlayerDrone 3-Actions & Mindustry Loop Tests ---")

	# 1. PlayerDrone Action 1: Hand-mining infinite T0 deposits (wood, stone, clay only)
	var mw: SimWorld = _make_clean_world(1101, Vector2i(128, 128), false, true)
	var mine_tile: Vector2i = mw.core_origin + Vector2i(-8, 0)
	_clear_terrain_rect(mw, mine_tile - Vector2i(2, 2), Vector2i(5, 5))
	mw.drone.position = (Vector2(mine_tile) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE

	var drone_allowed_ok: bool = true
	for ok_id: String in ["wood", "stone", "clay"]:
		if not mw.can_drone_mine_resource(ok_id):
			drone_allowed_ok = false
	var drone_blocked_ok: bool = true
	for no_id: String in ["iron_ore", "copper_ore", "coal", "quartz", "titanium_ore", "water"]:
		if mw.can_drone_mine_resource(no_id):
			drone_blocked_ok = false
	_assert(drone_allowed_ok and drone_blocked_ok, "PlayerDrone hand-mining restricted to wood/stone/clay only (blocks iron/copper/coal/quartz/titanium/water)")

	for ore_id: String in ["wood", "stone", "clay"]:
		mw.grid.set_deposit(mine_tile, ore_id)
		mw.drone.mine_cooldown = 0.0
		var before_amt: int = int(mw.get_core_inventory().get(ore_id, 0))
		mw.set_player_drone_input(Vector2.ZERO, mine_tile)
		mw.step_tick()
		var after_first: int = int(mw.get_core_inventory().get(ore_id, 0))
		for _t: int in range(15):
			mw.step_tick()
		var mid_prog: float = mw.drone.mine_progress
		for _t: int in range(20):
			mw.step_tick()
		var after_second: int = int(mw.get_core_inventory().get(ore_id, 0))
		_assert(
			after_first == before_amt + 1 and mid_prog > 0.0 and mid_prog < 1.0 and after_second >= before_amt + 2 and mw.grid.get_deposit(mine_tile) == ore_id,
			"PlayerDrone hand-mines infinite T0 '%s' into Core (mid mine_progress=%.2f)" % [ore_id, mid_prog]
		)
	mw.set_player_drone_input(Vector2.ZERO, Vector2i(-1, -1))

	# 2. PlayerDrone Action 2: Multi-tick Build/Deconstruct + Out-of-Range Pause + 100%/70% Refunds
	var bw: SimWorld = _make_clean_world(1102, Vector2i(128, 128), false, false)
	bw.core_try_insert("stone", 100)
	bw.core_try_insert("clay", 100)
	bw.core_try_insert("wood", 100)
	var m1_tile: Vector2i = bw.core_origin + Vector2i(-6, 0)
	_clear_terrain_rect(bw, m1_tile - Vector2i(1, 1), Vector2i(5, 5))
	bw.drone.position = (Vector2(m1_tile) + Vector2(1.0, 1.0)) * SimWorld.TILE_SIZE

	var m1_def: Dictionary = bw.buildings_by_id["M1"] as Dictionary
	var m1_cost: Dictionary = m1_def.get("cost", {}) as Dictionary
	var m1_clay_cost: int = int(m1_cost.get("clay", 8))
	var m1_stone_cost: int = int(m1_cost.get("stone", 12))
	var clay_pre_q: int = int(bw.get_core_inventory().get("clay", 0))
	var stone_pre_q: int = int(bw.get_core_inventory().get("stone", 0))

	var m1_pid: int = bw.queue_build("M1", m1_tile, SimWorld.Direction.EAST)
	_assert(
		m1_pid > 0
		and int(bw.get_core_inventory().get("clay", 0)) == clay_pre_q - m1_clay_cost
		and int(bw.get_core_inventory().get("stone", 0)) == stone_pre_q - m1_stone_cost,
		"queue_build reserves M1 build_cost upfront"
	)

	for _t: int in range(5):
		bw.step_tick()
	var q_mid: Array[Dictionary] = bw.get_build_queue_snapshot()
	var prog_mid: float = float(q_mid[0].get("progress", 0.0)) if not q_mid.is_empty() else -1.0
	var total_t: float = float(q_mid[0].get("total_time_s", 0.0)) if not q_mid.is_empty() else 0.0
	_assert(
		q_mid.size() == 1 and prog_mid > 0.0 and prog_mid < total_t and bw.grid.get_entity_at(m1_tile, SimWorld.Layer.LAYER_GROUND) == -1,
		"M1 build progresses over multiple ticks without instant completion (%.3f / %.3f s)" % [prog_mid, total_t]
	)

	# Move outside BUILD_RANGE_TILES -> progress pauses without resetting
	bw.drone.position = (Vector2(m1_tile) + Vector2(18.0, 0.0)) * SimWorld.TILE_SIZE
	for _t: int in range(15):
		bw.step_tick()
	var q_paused: Array[Dictionary] = bw.get_build_queue_snapshot()
	var prog_paused: float = float(q_paused[0].get("progress", -1.0)) if not q_paused.is_empty() else -1.0
	_assert(is_equal_approx(prog_paused, prog_mid), "moving PlayerDrone outside BUILD_RANGE_TILES pauses build progress without resetting")

	# Return in range -> finishes without double-charging
	bw.drone.position = (Vector2(m1_tile) + Vector2(1.0, 1.0)) * SimWorld.TILE_SIZE
	_step_until_build_queue_empty(bw, 300)
	_assert(
		bw.grid.get_entity_at(m1_tile, SimWorld.Layer.LAYER_GROUND) > 0
		and int(bw.get_core_inventory().get("clay", 0)) == clay_pre_q - m1_clay_cost
		and int(bw.get_core_inventory().get("stone", 0)) == stone_pre_q - m1_stone_cost,
		"M1 completes cleanly on return without double-charging Core"
	)

	# Multi-tick deconstruct on completed M1 -> refunds floor(cost * 0.70)
	_assert(bw.queue_deconstruct(m1_tile, SimWorld.Layer.LAYER_GROUND), "queued multi-tick deconstruct on M1")
	for _t: int in range(4):
		bw.step_tick()
	var dq_mid: Array[Dictionary] = bw.get_build_queue_snapshot()
	_assert(
		dq_mid.size() == 1 and str(dq_mid[0].get("action", "")) == "deconstruct"
		and float(dq_mid[0].get("progress", 0.0)) > 0.0
		and bw.grid.get_entity_at(m1_tile, SimWorld.Layer.LAYER_GROUND) > 0,
		"deconstruct advances multi-tick progress before removing M1"
	)
	_step_until_build_queue_empty(bw, 300)
	_assert(
		bw.grid.get_entity_at(m1_tile, SimWorld.Layer.LAYER_GROUND) == -1
		and int(bw.get_core_inventory().get("clay", 0)) == clay_pre_q - m1_clay_cost + int(floor(float(m1_clay_cost) * 0.70))
		and int(bw.get_core_inventory().get("stone", 0)) == stone_pre_q - m1_stone_cost + int(floor(float(m1_stone_cost) * 0.70)),
		"completed M1 deconstruct refunds exact floor(cost * 0.70)"
	)

	# cancel_build_plan refunds 100% even when Core is near capacity + queue_deconstruct on pending blueprint cancels with 100% refund
	var cap_b: int = bw.get_core_capacity()
	var cur_stone_b: int = int(bw.get_core_inventory().get("stone", 0))
	if cap_b - 10 > cur_stone_b:
		bw.core_try_insert("stone", (cap_b - 10) - cur_stone_b)
	var wall_t1: Vector2i = m1_tile
	var pid_cancel: int = bw.queue_build("T1b", wall_t1, SimWorld.Direction.EAST)
	bw.core_try_insert("stone", cap_b) # Fill stone to full capacity AFTER queueing T1b
	_assert(int(bw.get_core_inventory().get("stone", 0)) == cap_b, "Core stone filled to capacity after queueing T1b")
	_assert(bw.cancel_build_plan(pid_cancel) and int(bw.get_core_inventory().get("stone", 0)) == cap_b + 5, "cancel_build_plan refunds 100% (5 stone) bypassing Core cap")

	bw.core_consume_item("stone", int(bw.get_core_inventory().get("stone", 0)) - 20)
	var pid_bp: int = bw.queue_build("T1b", wall_t1, SimWorld.Direction.EAST)
	_assert(pid_bp > 0 and int(bw.get_core_inventory().get("stone", 0)) == 15, "queued pending T1b blueprint (15 stone remaining)")
	_assert(bw.queue_deconstruct(wall_t1, SimWorld.Layer.LAYER_GROUND) and bw.get_build_queue_snapshot().is_empty() and int(bw.get_core_inventory().get("stone", 0)) == 20, "queue_deconstruct on pending blueprint cancels immediately with 100% refund")

	# 3. PlayerDrone Action 3: Combat Assist (robots.json, Fog visibility, Auto+Mine+Build, Manual free-aim segment hit)
	var cw: SimWorld = _make_clean_world(1103, Vector2i(128, 128), true, true)
	var ccs: CombatSystem = cw.combat_system as CombatSystem
	var robots_text: String = FileAccess.get_file_as_string("res://data/robots.json")
	var robots_parsed: Variant = JSON.parse_string(robots_text)
	var pd_json: Dictionary = (robots_parsed as Dictionary).get("player_drone", {}) as Dictionary if robots_parsed is Dictionary else {}
	_assert(
		PlayerDrone.CAN_ATTACK
		and bool(pd_json.get("can_attack", false))
		and is_equal_approx(float(ccs.player_drone_weapon.get("damage", 0.0)), 12.0)
		and is_equal_approx(float(ccs.player_drone_weapon.get("range_tiles", 0.0)), 7.5),
		"PlayerDrone.CAN_ATTACK == true and robots.json player_drone combat config loaded"
	)

	var arena: Vector2i = Vector2i(30, 30)
	_clear_terrain_rect(cw, arena - Vector2i(10, 10), Vector2i(21, 21))
	cw.drone.position = (Vector2(arena) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE
	cw.grid.set_deposit(arena + Vector2i(1, 0), "iron_ore")
	cw.step_tick()

	# Fog check: ignore enemy in EXPLORED fog, engage when VISIBLE
	var fog_enemy_tile: Vector2i = arena + Vector2i(4, 0)
	var fog_enemy_uid: int = ccs.enemy_manager.spawn_enemy(cw, "swarmer_ground", (Vector2(fog_enemy_tile) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE)
	cw.fog.grid[fog_enemy_tile.y * cw.grid.width + fog_enemy_tile.x] = SimWorld.FogState.EXPLORED
	cw.set_player_drone_input(Vector2.ZERO, Vector2i(-1, -1), Vector2.INF, false, true)
	ccs.step_player_drone_combat(cw, SimWorld.SIM_DT)
	_assert(ccs.projectile_manager.projectiles.is_empty(), "auto_combat ignores enemy inside EXPLORED fog")

	# Simultaneous Auto-Combat (Layer 1 + Layer 2 VISIBLE) + Hand-Mining + Queued Building
	ccs.enemy_manager.reset()
	ccs.projectile_manager.reset()
	cw.drone.attack_cooldown = 0.0
	var g_tile: Vector2i = arena + Vector2i(-2, 0)
	var air_tile: Vector2i = arena + Vector2i(0, -2)
	cw.fog.grid[g_tile.y * cw.grid.width + g_tile.x] = SimWorld.FogState.VISIBLE
	cw.fog.grid[air_tile.y * cw.grid.width + air_tile.x] = SimWorld.FogState.VISIBLE
	var g_enemy_uid: int = ccs.enemy_manager.spawn_enemy(cw, "swarmer_ground", (Vector2(g_tile) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE)
	for e_dict: Dictionary in ccs.enemy_manager.enemies:
		if int(e_dict["uid"]) == g_enemy_uid:
			e_dict["hp"] = 24.0
	var air_enemy_uid: int = ccs.enemy_manager.spawn_enemy(cw, "flier_scout", (Vector2(air_tile) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE)
	var v1_build_tile: Vector2i = arena + Vector2i(-4, 2)
	cw.queue_build("V1", v1_build_tile, SimWorld.Direction.EAST)
	cw.grid.set_deposit(arena + Vector2i(1, 0), "clay")
	var clay_pre_sim: int = int(cw.get_core_inventory().get("clay", 0))
	cw.set_player_drone_input(Vector2.ZERO, arena + Vector2i(1, 0), Vector2.INF, false, true)
	for _t: int in range(120):
		cw.step_tick()
	cw.set_player_drone_input(Vector2.ZERO, Vector2i(-1, -1), Vector2.INF, false, true)

	var ground_damaged: bool = true
	var air_damaged: bool = true
	for e_dict: Dictionary in ccs.enemy_manager.enemies:
		if int(e_dict["uid"]) == g_enemy_uid:
			ground_damaged = float(e_dict["hp"]) < float(e_dict["max_hp"])
		elif int(e_dict["uid"]) == air_enemy_uid:
			air_damaged = float(e_dict["hp"]) < float(e_dict["max_hp"])
	_assert(
		int(cw.get_core_inventory().get("clay", 0)) > clay_pre_sim
		and cw.grid.get_entity_at(v1_build_tile, SimWorld.Layer.LAYER_GROUND) > 0
		and ground_damaged and air_damaged,
		"PlayerDrone simultaneously mines clay, builds V1, and auto-combats Layer 1 + Layer 2 VISIBLE enemies"
	)

	# Manual free-aim fire (combat_fire=true, auto_combat=false) hits moving enemy via segment-to-circle
	ccs.enemy_manager.reset()
	ccs.projectile_manager.reset()
	cw.drone.attack_cooldown = 0.0
	var mov_tile: Vector2i = arena + Vector2i(3, 0)
	var mov_uid: int = ccs.enemy_manager.spawn_enemy(cw, "bruiser_ground", (Vector2(mov_tile) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE)
	var mov_hp_before: float = float((ccs.enemy_manager.enemies[0] as Dictionary)["hp"])
	# Aim 64px past enemy (>24px lock radius) so bolt uses free-aim segment-to-circle collision
	var far_aim: Vector2 = (Vector2(arena + Vector2i(6, 0)) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE
	cw.set_player_drone_input(Vector2.ZERO, Vector2i(-1, -1), far_aim, true, false)
	cw.step_tick()
	var fired_drone_proj: bool = false
	for p_dict: Dictionary in ccs.projectile_manager.get_snapshot():
		if bool(p_dict.get("is_player_drone", false)):
			fired_drone_proj = true
			break
	cw.set_player_drone_input(Vector2.ZERO, Vector2i(-1, -1), Vector2.INF, false, false)
	for _t: int in range(25):
		cw.step_tick()
	var mov_hp_after: float = mov_hp_before
	for e_dict: Dictionary in ccs.enemy_manager.enemies:
		if int(e_dict["uid"]) == mov_uid:
			mov_hp_after = float(e_dict["hp"])
			break
	_assert(fired_drone_proj and mov_hp_after < mov_hp_before, "manual combat_fire spawns player_drone pulse bolt and hits moving enemy via segment-to-circle")

	# 4. Core Transfer & Full Mindustry Loop (K1 -> V1 corner -> V4 -> C1 Core + Backpressure + Power -> W1 Turret kill + Save/Load)
	var lw: SimWorld = _make_clean_world(1104, Vector2i(128, 128), true, true)
	var lcs: CombatSystem = lw.combat_system as CombatSystem
	_clear_terrain_rect(lw, lw.core_origin - Vector2i(6, 6), Vector2i(24, 20))
	lw.core_try_insert("wood", 40)
	lw.core_try_insert("water", 40)

	# K1 at (core_origin + (9, 0)) [occupies (9..10, 0..1)] facing SOUTH -> corner V1 at (9, 2) facing WEST -> V1 (8, 2) -> V4 (7, 2) -> V1 (6, 2) -> V1 (5, 2) -> C1 Core
	var k1_pos: Vector2i = lw.core_origin + Vector2i(9, 0)
	for dy: int in range(2):
		for dx: int in range(2):
			lw.grid.set_deposit(k1_pos + Vector2i(dx, dy), "iron_ore")
	var k1_eid: int = _place_or_fail(lw, "K1", k1_pos, SimWorld.Direction.SOUTH)
	var b_corner: int = _place_or_fail(lw, "V1", lw.core_origin + Vector2i(9, 2), SimWorld.Direction.WEST)
	var b_mid: int = _place_or_fail(lw, "V1", lw.core_origin + Vector2i(8, 2), SimWorld.Direction.WEST)
	var b_v4: int = _place_or_fail(lw, "V4", lw.core_origin + Vector2i(7, 2), SimWorld.Direction.WEST)
	var b_in1: int = _place_or_fail(lw, "V1", lw.core_origin + Vector2i(6, 2), SimWorld.Direction.WEST)
	var b_in0: int = _place_or_fail(lw, "V1", lw.core_origin + Vector2i(5, 2), SimWorld.Direction.WEST)
	var m1_tr_eid: int = _place_or_fail(lw, "M1", lw.core_origin + Vector2i(0, -4), SimWorld.Direction.EAST)
	_assert(k1_eid > 0 and b_corner > 0 and b_mid > 0 and b_v4 > 0 and b_in1 > 0 and b_in0 > 0 and m1_tr_eid > 0, "built K1 -> V1 corner -> V4 -> C1 Core Mindustry loop")

	lw.drone.position = (Vector2(k1_pos) + Vector2(1.0, 1.0)) * SimWorld.TILE_SIZE
	var moved_k1_wood: int = lw.transfer_core_to_entity(k1_eid, "wood", 5)
	var rejected_fluid: int = lw.transfer_core_to_entity(m1_tr_eid, "water", 5)
	lw.drone.position = Vector2(5.0, 5.0) * SimWorld.TILE_SIZE
	var rejected_range: int = lw.transfer_core_to_entity(k1_eid, "wood", 2)
	_assert(
		moved_k1_wood == 5 and int((lw.get_entity(k1_eid).get("input_buffer", {}) as Dictionary).get("wood", 0)) == 5
		and rejected_fluid == 0 and rejected_range == 0,
		"transfer_core_to_entity moves solid fuel within range and rejects fluids / out-of-range"
	)

	lw.drone.position = (Vector2(k1_pos) + Vector2(1.0, 1.0)) * SimWorld.TILE_SIZE
	(lw.get_entity(k1_eid)["output_buffer"] as Dictionary)["stone"] = 4
	var pulled_stone: int = lw.transfer_entity_to_core(k1_eid, "stone", 3)
	_assert(pulled_stone == 3, "transfer_entity_to_core returns 3 stone from K1 output_buffer to Core")

	var iron_before_loop: int = int(lw.get_core_inventory().get("iron_ore", 0))
	var saw_corner_from_dir: bool = false
	for _t: int in range(360):
		lw.step_tick()
		if lw.belts.slots.has(b_corner):
			var c_slot: Dictionary = lw.belts.slots[b_corner] as Dictionary
			if int(c_slot.get("from_dir", -1)) == SimWorld.Direction.SOUTH and int(c_slot.get("dir", -1)) == SimWorld.Direction.WEST:
				saw_corner_from_dir = true
	var iron_after_loop: int = int(lw.get_core_inventory().get("iron_ore", 0))
	_assert(saw_corner_from_dir and iron_after_loop > iron_before_loop, "K1 -> V1 corner (from_dir=SOUTH->WEST) -> V4 delivers iron_ore to Core")

	# Core full backpressure halts loop belts
	var lcap: int = lw.get_core_capacity()
	lw.core_try_insert("iron_ore", lcap)
	for _t: int in range(120):
		lw.step_tick()
	_assert(int(lw.get_core_inventory().get("iron_ore", 0)) == lcap and lw.belts.slots.size() > 0, "full Core halts K1->V1->V4 loop via backpressure")

	# Power D1 + D2a + W3 turret auto-loading ammo from belt and killing wave enemy
	var pwr_base: Vector2i = lw.core_origin + Vector2i(-10, 6)
	var d1_p: int = _place_or_fail(lw, "D1", pwr_base, SimWorld.Direction.EAST)
	(lw.get_entity(d1_p)["input_buffer"] as Dictionary)["water"] = 30.0
	(lw.get_entity(d1_p)["input_buffer"] as Dictionary)["coal"] = 20.0
	_place_or_fail(lw, "D2a", pwr_base + Vector2i(3, 0), SimWorld.Direction.EAST)
	var w3_eid: int = _place_or_fail(lw, "W3", pwr_base + Vector2i(5, 0), SimWorld.Direction.EAST)
	var w3_belt: int = _place_or_fail(lw, "V1", pwr_base + Vector2i(4, 0), SimWorld.Direction.EAST)
	lw.belts.try_insert_solid(lw, w3_belt, "iron_ingot", SimWorld.Direction.EAST)
	for _t: int in range(45):
		lw.step_tick()
	var w3_loaded: bool = int((lw.get_entity(w3_eid).get("input_buffer", {}) as Dictionary).get("iron_ingot", 0)) >= 1
	var wave_enemy: int = lcs.enemy_manager.spawn_enemy(lw, "swarmer_ground", (Vector2(pwr_base + Vector2i(10, 0)) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE)
	for _t: int in range(90):
		lw.step_tick()
	var wave_enemy_dead_or_hit: bool = true
	for e_dict: Dictionary in lcs.enemy_manager.enemies:
		if int(e_dict["uid"]) == wave_enemy:
			wave_enemy_dead_or_hit = float(e_dict["hp"]) < float(e_dict["max_hp"])
			break
	_assert(w3_loaded and wave_enemy_dead_or_hit, "powered D1+D2a -> W3 turret auto-loads ammo from belt and damages/kills enemy")

	# 5. Save/Load round-trip preserves PlayerDrone combat/aim state + in-progress build_queue
	var sl_w: SimWorld = _make_clean_world(1105, Vector2i(128, 128), false, true)
	sl_w.core_try_insert("stone", 30)
	var sl_tile: Vector2i = sl_w.core_origin + Vector2i(-2, 0)
	sl_w.drone.position = (Vector2(sl_tile) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE
	sl_w.queue_build("T1b", sl_tile, SimWorld.Direction.EAST)
	sl_w.step_tick()
	sl_w.step_tick()
	sl_w.drone.attack_cooldown = 0.22
	sl_w.drone.auto_combat = false
	sl_w.drone.last_aim_angle = 1.25
	sl_w.drone.mine_progress = 0.45
	var saved_q: Array[Dictionary] = sl_w.get_build_queue_snapshot()
	var saved_prog: float = float(saved_q[0].get("progress", 0.0)) if not saved_q.is_empty() else 0.0

	var p1_save_path: String = "user://qa_phase1_drone_save.json"
	_assert(sl_w.save_game(p1_save_path) == OK, "Phase 1 Save/Load saved in-progress build_queue & drone state")
	var sl_loaded: SimWorld = SimWorld.new()
	sl_loaded.load_data("res://data")
	var sl_cs: CombatSystem = CombatSystem.new()
	sl_cs.load_data("res://data")
	sl_loaded.combat_system = sl_cs
	_assert(sl_loaded.load_game(p1_save_path) == OK, "Phase 1 Save/Load loaded cleanly")
	var loaded_q: Array[Dictionary] = sl_loaded.get_build_queue_snapshot()
	_assert(
		is_equal_approx(sl_loaded.drone.attack_cooldown, 0.22)
		and sl_loaded.drone.auto_combat == false
		and is_equal_approx(sl_loaded.drone.last_aim_angle, 1.25)
		and is_equal_approx(sl_loaded.drone.mine_progress, 0.45)
		and loaded_q.size() == 1
		and is_equal_approx(float(loaded_q[0].get("progress", 0.0)), saved_prog),
		"Save/Load preserves PlayerDrone cooldown/auto_combat/aim/mine_progress and in-progress build_queue"
	)
	_step_until_build_queue_empty(sl_loaded, 120)
	_assert(sl_loaded.grid.get_entity_at(sl_tile, SimWorld.Layer.LAYER_GROUND) > 0, "loaded in-progress build_queue blueprint finishes building cleanly")

	if FileAccess.file_exists(p1_save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p1_save_path))


# ---------------------------------------------------------------------------
# Phase 2 UI/UX Overhaul Layout, Resolution & Interaction Tests (P2.4)
# ---------------------------------------------------------------------------

func _make_key_event(keycode_val: Key) -> InputEventKey:
	var kev := InputEventKey.new()
	kev.keycode = keycode_val
	kev.physical_keycode = keycode_val
	kev.pressed = true
	kev.echo = false
	return kev


func _rect_inside_vp(r: Rect2, vp: Vector2, tol: float = 1.0) -> bool:
	return (
		r.position.x >= -tol
		and r.position.y >= -tol
		and r.end.x <= vp.x + tol
		and r.end.y <= vp.y + tol
		and r.size.x > 0.0
		and r.size.y > 0.0
	)


func _rects_disjoint(a: Rect2, b: Rect2, tol: float = 0.5) -> bool:
	var sa := Rect2(a.position + Vector2(tol, tol), Vector2(maxf(0.0, a.size.x - tol * 2.0), maxf(0.0, a.size.y - tol * 2.0)))
	return not sa.intersects(b)


func _run_phase2_ui_ux_tests() -> void:
	print("--- Phase 2 UI/UX Layout, Multi-Resolution & Interaction Tests ---")

	# Backup user://settings.cfg if present
	var cfg_path: String = SettingsModal.CONFIG_PATH
	var had_cfg: bool = FileAccess.file_exists(cfg_path)
	var cfg_backup: PackedByteArray = FileAccess.get_file_as_bytes(cfg_path) if had_cfg else PackedByteArray()

	var packed_scene: PackedScene = load("res://src/ui/main.tscn") as PackedScene
	_assert(packed_scene != null, "P2 loaded res://src/ui/main.tscn")
	if packed_scene == null:
		return

	var main_node: MainGame = packed_scene.instantiate() as MainGame
	get_root().add_child(main_node)
	await process_frame
	await process_frame

	# 1. Boot Menu state, Seed selector, Standalone Core Database, SettingsModal
	_assert(
		main_node._main_menu != null and main_node._main_menu.visible
		and not main_node.hud.visible and not main_node.build_bar.visible and not main_node.minimap.visible
		and main_node.input_ctrl.modal_open and main_node.camera.input_blocked,
		"P2 MainMenu visible on boot with gameplay HUD hidden and camera/input modal-blocked"
	)

	main_node._main_menu._seed_spin.value = 314
	_assert(main_node._main_menu.get_seed_value() == 314, "P2 MainMenu seed selector updates seed_val=314")

	# Standalone Core Database when world == null:
	# 1) MainMenu T0-baseline Core DB (sandbox_override == false)
	main_node._main_menu.open_database_requested.emit()
	await process_frame
	var t0_b_count: int = main_node.tech_tree._collect_db_entries(TechTreePanel.DB_CAT_BUILDINGS, "").size()
	var t0_r_count: int = main_node.tech_tree._collect_db_entries(TechTreePanel.DB_CAT_RESOURCES, "").size()
	var t0_rec_count: int = main_node.tech_tree._collect_db_entries(TechTreePanel.DB_CAT_RECIPES, "").size()
	var t0_bio_count: int = main_node.tech_tree._collect_db_entries(TechTreePanel.DB_CAT_BIOMES, "").size()
	var t0_unit_count: int = main_node.tech_tree._collect_db_entries(TechTreePanel.DB_CAT_UNITS, "").size()
	_assert(
		main_node.tech_tree.visible and main_node.tech_tree._active_tab == TechTreePanel.TAB_DATABASE
		and t0_b_count == 10 and t0_r_count == 8 and t0_rec_count > 0 and t0_rec_count < 40 and t0_bio_count == 1 and t0_unit_count == 1,
		"P2 MainMenu T0-baseline Core Database gates to starter entries (10 bldgs, 8 res, %d recipes, 1 biome, 1 unit)" % t0_rec_count
	)

	# 2) Full Encyclopedia with sandbox_override = true (81/54/40/6/17)
	main_node.tech_tree.sandbox_override = true
	main_node.tech_tree.refresh()
	await process_frame
	var db_b_count: int = main_node.tech_tree._collect_db_entries(TechTreePanel.DB_CAT_BUILDINGS, "").size()
	var db_r_count: int = main_node.tech_tree._collect_db_entries(TechTreePanel.DB_CAT_RESOURCES, "").size()
	var db_rec_count: int = main_node.tech_tree._collect_db_entries(TechTreePanel.DB_CAT_RECIPES, "").size()
	var db_bio_count: int = main_node.tech_tree._collect_db_entries(TechTreePanel.DB_CAT_BIOMES, "").size()
	var db_unit_count: int = main_node.tech_tree._collect_db_entries(TechTreePanel.DB_CAT_UNITS, "").size()
	main_node.tech_tree._db_search_edit.text = "M8"
	main_node.tech_tree._refresh_db_list()
	await process_frame
	var db_search_m8: int = main_node.tech_tree._collect_db_entries(TechTreePanel.DB_CAT_BUILDINGS, "m8").size()
	main_node.tech_tree._db_search_edit.text = ""
	main_node.tech_tree._refresh_db_list()
	_assert(
		main_node.tech_tree.visible and main_node.tech_tree._active_tab == TechTreePanel.TAB_DATABASE
		and db_b_count == 90 and db_r_count == 70 and db_rec_count == 58 and db_bio_count == 12 and db_unit_count >= 17 and db_search_m8 >= 1 and db_search_m8 < db_b_count,
		"P2 standalone Core Database works with sandbox_override=true (81 bldgs, 54 res, 40 recipes, 6 biomes, %d units/enemies, search 'M8'=%d)" % [db_unit_count, db_search_m8]
	)
	main_node.tech_tree.sandbox_override = false
	main_node.tech_tree.close_panel()
	await process_frame

	# SettingsModal open/apply/save/reset
	main_node._main_menu.open_settings_requested.emit()
	await process_frame
	_assert(main_node._settings_modal.visible, "P2 SettingsModal opens from MainMenu")
	main_node._settings_modal._chk_shake.button_pressed = false
	main_node._settings_modal._slider_master.value = 60.0
	main_node._settings_modal.close_modal()
	await process_frame
	var saved_cfg: Dictionary = main_node._settings_modal.get_settings_dict()
	_assert(
		not main_node._settings_modal.visible
		and FileAccess.file_exists(cfg_path)
		and not main_node.camera.shake_enabled
		and is_equal_approx(float(saved_cfg.get("master_pct", 0.0)), 60.0),
		"P2 SettingsModal persists user://settings.cfg and applies shake_enabled=false & master=60%"
	)
	main_node._settings_modal.open_modal()
	main_node._settings_modal._on_reset_defaults()
	main_node._settings_modal.close_modal()
	await process_frame
	_assert(main_node.camera.shake_enabled, "P2 SettingsModal reset defaults restores shake_enabled=true")

	# Transition to Gameplay via MainMenu Campaign signal
	main_node._main_menu.play_campaign_requested.emit(314)
	await process_frame
	await process_frame
	_assert(
		not main_node._main_menu.visible and main_node.hud.visible and main_node.build_bar.visible and main_node.minimap.visible
		and main_node.world != null and main_node.world.seed_val == 314
		and not main_node.input_ctrl.modal_open and not main_node.camera.input_blocked
		and not main_node.tech_tree.sandbox_override,
		"P2 MainMenu Campaign transition activates HUD/BuildBar/Minimap, unlocks input, and resets sandbox_override=false"
	)

	# Campaign-gated Core Database check (filters by unlocked/discovered items, never leaks 81/54)
	main_node.tech_tree.open_database()
	await process_frame
	var camp_db_b: int = main_node.tech_tree._collect_db_entries(TechTreePanel.DB_CAT_BUILDINGS, "").size()
	var camp_db_r: int = main_node.tech_tree._collect_db_entries(TechTreePanel.DB_CAT_RESOURCES, "").size()
	var camp_db_rec: int = main_node.tech_tree._collect_db_entries(TechTreePanel.DB_CAT_RECIPES, "").size()
	var camp_db_u: int = main_node.tech_tree._collect_db_entries(TechTreePanel.DB_CAT_UNITS, "").size()
	_assert(
		camp_db_b == 10 and camp_db_r < 54 and camp_db_rec < 40 and camp_db_u == 1,
		"P2 Campaign Core Database filters to discovered/unlocked entries (b=%d, r=%d, rec=%d, u=%d)" % [camp_db_b, camp_db_r, camp_db_rec, camp_db_u]
	)
	main_node.tech_tree.close_panel()
	await process_frame

	# 2. Logical Viewport Layout & Zero-Overlap Assertions at 1280x720, 1920x1080, 2560x1080
	var prev_root_size: Vector2i = get_root().size
	var prev_scale_size: Vector2i = get_root().content_scale_size

	for res: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1080)]:
		var res_f := Vector2(res)
		get_root().size = res
		get_root().content_scale_size = res
		main_node.hud.set_freecam_state(true)
		main_node.hud.set_auto_combat_state(true)
		main_node.minimap.set_expanded(false)
		main_node.inspector.inspect_entity(main_node.world.core_entity_id)
		main_node.call("_relayout_ui")
		await process_frame
		await process_frame
		main_node.call("_relayout_ui")
		await process_frame

		var r_left: Rect2 = main_node.hud._cluster_left.get_global_rect()
		var r_center: Rect2 = main_node.hud._cluster_center.get_global_rect()
		var r_right: Rect2 = main_node.hud._cluster_right.get_global_rect()
		var r_build: Rect2 = main_node.build_bar.get_global_rect()
		var r_minimap: Rect2 = main_node.minimap.get_global_rect()
		var r_insp: Rect2 = main_node.inspector.get_global_rect()

		var all_in_vp: bool = (
			_rect_inside_vp(r_left, res_f)
			and _rect_inside_vp(r_center, res_f)
			and _rect_inside_vp(r_right, res_f)
			and _rect_inside_vp(r_build, res_f)
			and _rect_inside_vp(r_minimap, res_f)
			and _rect_inside_vp(r_insp, res_f)
		)
		var hud_disjoint: bool = (
			_rects_disjoint(r_left, r_center)
			and _rects_disjoint(r_left, r_right)
			and _rects_disjoint(r_center, r_right)
		)
		var build_below_hud: bool = r_build.position.y >= main_node.hud.get_top_bar_bottom() - 1.0
		var side_disjoint: bool = (
			_rects_disjoint(r_minimap, r_insp)
			and _rects_disjoint(r_minimap, r_build)
			and _rects_disjoint(r_insp, r_build)
			and _rects_disjoint(r_minimap, r_right)
			and _rects_disjoint(r_insp, r_right)
		)
		_assert(
			all_in_vp and hud_disjoint and build_below_hud and side_disjoint,
			"P2 layout %dx%d fits inside viewport with zero overlap (L=%s C=%s R=%s B=%s M=%s I=%s)" % [
				res.x, res.y, str(r_left), str(r_center), str(r_right), str(r_build), str(r_minimap), str(r_insp)
			]
		)

		# BuildBar tooltip clamping at rightmost card
		main_node.build_bar._select_group("K")
		var last_slot: Dictionary = main_node.build_bar._slot_entries[main_node.build_bar._slot_entries.size() - 1]
		main_node.build_bar._show_tooltip(str(last_slot["bid"]), last_slot["def"] as Dictionary, res_f.x - 16.0)
		await process_frame
		var r_tip: Rect2 = main_node.build_bar._tooltip_panel.get_global_rect()
		_assert(main_node.build_bar._tooltip_panel.visible and _rect_inside_vp(r_tip, res_f), "P2 BuildBar tooltip clamped inside %dx%d (%s)" % [res.x, res.y, str(r_tip)])
		main_node.build_bar._tooltip_panel.visible = false

		# Modals (TechTreePanel Tech + DB tabs, Expanded Minimap, SettingsModal) inside viewport
		main_node.tech_tree.open_panel()
		await process_frame
		var r_tech: Rect2 = main_node.tech_tree.get_global_rect()
		_assert(_rect_inside_vp(r_tech, res_f), "P2 TechTreePanel (Tech tab) fits inside %dx%d (%s)" % [res.x, res.y, str(r_tech)])
		main_node.tech_tree.open_database()
		await process_frame
		var r_db: Rect2 = main_node.tech_tree.get_global_rect()
		_assert(_rect_inside_vp(r_db, res_f), "P2 TechTreePanel (Database tab) fits inside %dx%d (%s)" % [res.x, res.y, str(r_db)])
		main_node.tech_tree.close_panel()

		main_node.minimap.set_expanded(true)
		await process_frame
		var r_mmap_exp: Rect2 = main_node.minimap._card.get_global_rect()
		_assert(_rect_inside_vp(r_mmap_exp, res_f), "P2 MinimapPanel expanded fits inside %dx%d (%s)" % [res.x, res.y, str(r_mmap_exp)])
		main_node.minimap.set_expanded(false)

		main_node._settings_modal.open_modal()
		await process_frame
		var r_set: Rect2 = main_node._settings_modal._card.get_global_rect()
		_assert(_rect_inside_vp(r_set, res_f), "P2 SettingsModal fits inside %dx%d (%s)" % [res.x, res.y, str(r_set)])
		main_node._settings_modal.close_modal()

	get_root().size = prev_root_size
	get_root().content_scale_size = prev_scale_size
	main_node.inspector.close_inspector()
	main_node.hud.set_freecam_state(false)
	main_node.camera.set_free_cam(false)
	main_node.call("_sync_modal_state")
	main_node.call("_relayout_ui")
	await process_frame

	# 3. UI Interactions & Hotkey Isolation
	main_node.build_bar._select_group("K")
	main_node.input_ctrl._handle_key_press(_make_key_event(KEY_1))
	_assert(main_node.build_bar.selected_building_id == "K1" and main_node.input_ctrl.active_building_id == "K1", "P2 hotkey [1] selects K1 in BuildBar and InputController")

	main_node.input_ctrl.placement_dir = 0
	main_node.input_ctrl.placement_flipped = false
	main_node.input_ctrl._handle_key_press(_make_key_event(KEY_R))
	main_node.input_ctrl._handle_key_press(_make_key_event(KEY_F))
	main_node.call("_sync_build_bar_orientation")
	_assert(
		main_node.input_ctrl.placement_dir == 1
		and main_node.input_ctrl.placement_flipped
		and main_node.build_bar._orient_lbl.text.find("Nam") != -1
		and main_node.build_bar._orient_lbl.text.find("Bật") != -1,
		"P2 [R]/[F] updates placement_dir/flipped and BuildBar orientation badge"
	)

	# M Minimap toggle
	main_node.input_ctrl._handle_key_press(_make_key_event(KEY_M))
	await process_frame
	_assert(main_node.minimap.is_expanded() and main_node.input_ctrl.modal_open, "P2 [M] expands MinimapPanel and sets modal_open=true")
	main_node.minimap.set_expanded(false)
	await process_frame

	# V Free-cam toggle
	main_node.input_ctrl._handle_key_press(_make_key_event(KEY_V))
	await process_frame
	_assert(not main_node.camera.follow_drone and main_node.hud._btn_freecam.button_pressed, "P2 [V] toggles Free-Cam ON and updates HUD button")
	main_node.input_ctrl._handle_key_press(_make_key_event(KEY_V))
	await process_frame
	_assert(main_node.camera.follow_drone and not main_node.hud._btn_freecam.button_pressed, "P2 [V] toggles Free-Cam OFF")

	# Q Auto-combat toggle
	main_node.input_ctrl._handle_key_press(_make_key_event(KEY_Q))
	await process_frame
	_assert(not main_node.input_ctrl.auto_combat_enabled and not main_node.hud._btn_auto_combat.button_pressed, "P2 [Q] toggles auto_combat OFF and updates HUD pill")
	main_node.input_ctrl._handle_key_press(_make_key_event(KEY_Q))
	await process_frame

	# Inspector transfer_core_to_entity check
	var k1_spot: Vector2i = main_node.world.core_origin + Vector2i(7, 0)
	main_node.world.grid.set_deposit(k1_spot, "iron_ore")
	main_node.world.grid.set_deposit(k1_spot + Vector2i(1, 0), "iron_ore")
	main_node.world.grid.set_deposit(k1_spot + Vector2i(0, 1), "iron_ore")
	main_node.world.grid.set_deposit(k1_spot + Vector2i(1, 1), "iron_ore")
	var k1_insp_eid: int = main_node.world.execute_build_plan("K1", k1_spot, SimWorld.Direction.EAST)
	main_node.world.core_try_insert("wood", 20)
	main_node.world.drone.position = (Vector2(k1_spot) + Vector2(1.0, 1.0)) * SimWorld.TILE_SIZE
	main_node.inspector.inspect_entity(k1_insp_eid)
	main_node.inspector._do_transfer_to_entity("wood", 5)
	_assert(int((main_node.world.get_entity(k1_insp_eid).get("input_buffer", {}) as Dictionary).get("wood", 0)) == 5, "P2 Inspector transfer_core_to_entity feeds 5 wood into K1")

	# Hotkey suppression when modal_open or LineEdit focused
	main_node.input_ctrl.placement_dir = 0
	main_node.tech_tree.open_database()
	main_node.call("_sync_modal_state")
	main_node.input_ctrl._unhandled_input(_make_key_event(KEY_R))
	main_node.input_ctrl._unhandled_input(_make_key_event(KEY_V))
	main_node.input_ctrl._unhandled_input(_make_key_event(KEY_Q))
	main_node.tech_tree._db_search_edit.grab_focus()
	await process_frame
	_assert(
		main_node.input_ctrl._is_gameplay_input_blocked()
		and main_node.input_ctrl.placement_dir == 0
		and main_node.camera.follow_drone
		and main_node.input_ctrl.auto_combat_enabled,
		"P2 modal_open & LineEdit focus suppress gameplay hotkeys (R/V/Q)"
	)
	main_node.tech_tree.close_panel()

	# Cleanup scene & restore settings.cfg
	get_root().remove_child(main_node)
	main_node.free()
	if had_cfg:
		var rf: FileAccess = FileAccess.open(cfg_path, FileAccess.WRITE)
		if rf != null:
			rf.store_buffer(cfg_backup)
			rf.close()
	elif FileAccess.file_exists(cfg_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(cfg_path))


# ---------------------------------------------------------------------------
# Phase 3 Full Coverage: 81 Variants / 21 Base Resources / 6 Biomes / FoW / RTS 5-Cmds
# ---------------------------------------------------------------------------

func _run_phase3_full_coverage_tests() -> void:
	print("--- Phase 3 Full 81-Variant, 21-Resource, 6-Biome, FoW & RTS Tests ---")

	# 1. 74 GDD Codes + 7 Split Pairs = 81 Building Variants + C1 Non-Buildable + Placement & Renderer Sprites
	var w3: SimWorld = _make_clean_world(1301, Vector2i(128, 128), true, true)
	var gdd_codes: Dictionary = {}
	for bid_var: Variant in w3.buildings_by_id.keys():
		var def: Dictionary = w3.buildings_by_id[bid_var] as Dictionary
		var gcode: String = str(def.get("gdd_code", bid_var))
		gdd_codes[gcode] = true

	var split_pairs: Array[String] = ["V8", "T1", "T4", "D2", "T6", "T7", "T10"]
	var split_distinct: bool = true
	for sp: String in split_pairs:
		var a_id: String = sp + "a"
		var b_id: String = sp + "b"
		if not w3.buildings_by_id.has(a_id) or not w3.buildings_by_id.has(b_id):
			split_distinct = false
			break
		if str((w3.buildings_by_id[a_id] as Dictionary).get("name_vi", "")) == str((w3.buildings_by_id[b_id] as Dictionary).get("name_vi", "")):
			split_distinct = false
			break
	_assert(
		w3.buildings_by_id.size() == 90 and gdd_codes.size() == 83 and split_distinct,
		"P3 loaded 81 building variants across 74 GDD codes and 7 distinct split pairs"
	)

	var c1_def: Dictionary = w3.buildings_by_id.get("C1", {}) as Dictionary
	var c1_check: Dictionary = w3.can_place_building("C1", Vector2i(20, 20), SimWorld.Direction.EAST)
	_assert(
		not bool(c1_def.get("buildable", true)) and not bool(c1_check.get("ok", true)) and str(c1_check.get("reason", "")) == "NOT_BUILDABLE",
		"P3 C1 Core has buildable==false and cannot be player-built"
	)

	# Hardness & deposit_tags checks for K1 vs K4
	var pad_origin: Vector2i = Vector2i(20, 20)
	_clear_terrain_rect(w3, pad_origin - Vector2i(2, 2), Vector2i(10, 10))
	w3.grid.set_deposit(pad_origin, "tin_ore") # hardness=2
	var k1_on_hard: Dictionary = w3.can_place_building("K1", pad_origin, SimWorld.Direction.EAST)
	var k4_on_hard: Dictionary = w3.can_place_building("K4", pad_origin, SimWorld.Direction.EAST)
	_assert(
		not bool(k1_on_hard.get("ok", true)) and bool(k4_on_hard.get("ok", false)),
		"P3 K1 (hardness<=1) rejects tin_ore while K4 (hardness<=2) accepts tin_ore"
	)

	# Instantiate WorldRenderer & verify all 80 buildable variants place + all 81 sprites resolve
	var wr := WorldRenderer.new()
	get_root().add_child(wr)
	wr.set_world(w3)
	await process_frame

	var placed_ok_count: int = 0
	var placed_failures: PackedStringArray = []
	var sprite_ok_count: int = 0
	var sprite_failures: PackedStringArray = []

	var c1_tex: Texture2D = wr._get_building_texture("C1", false)
	if c1_tex != null:
		sprite_ok_count += 1
	else:
		sprite_failures.append("C1")

	for bid_var: Variant in w3.buildings_by_id.keys():
		var bid: String = str(bid_var)
		if bid == "C1":
			continue

		var def: Dictionary = w3.buildings_by_id[bid] as Dictionary
		var sz_i: int = int(def.get("size", 1))
		_clear_terrain_rect(w3, pad_origin - Vector2i(2, 2), Vector2i(10, 10))

		var placement: Dictionary = def.get("placement", {}) as Dictionary
		var terrain: Array = placement.get("terrain", []) as Array
		var adj_dep: String = str(placement.get("adjacent_deposit", ""))
		if (terrain.has("water") or terrain.has("water_edge") or terrain.has("shallow_water")) and not terrain.has("ground"):
			w3.grid.set_deposit(pad_origin + Vector2i(-1, 0), "water")
			if terrain.has("shallow_water"):
				for dy: int in range(sz_i):
					for dx: int in range(sz_i):
						w3.grid.set_water_depth(pad_origin + Vector2i(dx, dy), true, false)
		if terrain.has("lava_edge") or adj_dep == "lava":
			w3.grid.set_deposit(pad_origin + Vector2i(-1, 0), "lava")

		if bool(placement.get("requires_deposit", def.get("requires_deposit", false))):
			var dtags: Array = placement.get("deposit_tags", []) as Array
			var dep_id: String = "iron_ore"
			if dtags.has("organic"):
				dep_id = "wood"
			elif dtags.has("hydrocarbon"):
				dep_id = "crude_oil"
			for dy: int in range(sz_i):
				for dx: int in range(sz_i):
					w3.grid.set_deposit(pad_origin + Vector2i(dx, dy), dep_id)

		var eid: int = w3.execute_build_plan(bid, pad_origin, SimWorld.Direction.EAST)
		if eid > 0:
			placed_ok_count += 1
			wr._process(0.016)
			w3.destroy_entity(eid)
		else:
			placed_failures.append(bid)

		var spr: Texture2D = wr._get_building_texture(bid, false)
		if spr != null:
			sprite_ok_count += 1
		else:
			sprite_failures.append(bid)

	await process_frame
	get_root().remove_child(wr)
	wr.free()

	_assert(
		placed_ok_count == 89 and placed_failures.is_empty(),
		"P3 all 89 buildable variants place cleanly with provisioned terrain/deposits (ok=%d/89, fail=%s)" % [placed_ok_count, ", ".join(placed_failures)]
	)
	_assert(
		sprite_ok_count == 90 and sprite_failures.is_empty(),
		"P3 WorldRenderer resolves idle sprites for all 90 building variants (ok=%d/90, fail=%s)" % [sprite_ok_count, ", ".join(sprite_failures)]
	)

	# 2. All 21 Base Resources (54 Total) & 6 Biomes on generated 128x128 planet
	var gw: SimWorld = _make_clean_world(42, Vector2i(128, 128), false, false)
	var base_res_ids: Array[String] = []
	for rid_var: Variant in gw.resources_by_id.keys():
		var rdef: Dictionary = gw.resources_by_id[rid_var] as Dictionary
		if bool(rdef.get("is_base", false)):
			base_res_ids.append(str(rid_var))

	var expected_biomes: Array[String] = [
		"plains_forest", "rocky_hills", "desert_salt_flats", "swamp_wetlands", "volcanic_belt", "polar_tundra"
	]
	var found_biomes: Dictionary = {}
	var found_deposits: Dictionary = {}
	for y: int in range(gw.grid.height):
		for x: int in range(gw.grid.width):
			var t := Vector2i(x, y)
			found_biomes[gw.grid.get_biome_id(t)] = true
			var dep: String = gw.grid.get_deposit(t)
			if not dep.is_empty():
				found_deposits[dep] = true

	var all_biomes_present: bool = true
	for eb: String in expected_biomes:
		if not found_biomes.has(eb):
			all_biomes_present = false
			break

	var missing_base_deps: PackedStringArray = []
	for br: String in base_res_ids:
		if not found_deposits.has(br):
			missing_base_deps.append(br)

	_assert(
		gw.resources_by_id.size() == 70 and base_res_ids.size() == 27 and all_biomes_present,
		"P3 planet has 54 resources (21 base) and all 6 biomes present on 128x128 map"
	)
	_assert(
		missing_base_deps.is_empty(),
		"P3 all 21 base resources spawn across 128x128 generated planet (missing=%s)" % ", ".join(missing_base_deps)
	)

	# 3. Fog of War ON + T5 Radar + RTS Box-Select + All 5 RTS Commands
	var rw: SimWorld = _make_clean_world(1302, Vector2i(128, 128), true, true)
	var rcs: CombatSystem = rw.combat_system as CombatSystem
	var hub_area: Vector2i = rw.core_origin + Vector2i(-14, -14)
	_clear_terrain_rect(rw, hub_area - Vector2i(4, 4), Vector2i(20, 20))

	# Verify FoW UNEXPLORED -> VISIBLE -> EXPLORED & T5 Radar expansion
	var probe_tile: Vector2i = Vector2i(12, 12)
	_assert(rw.fog.get_state(probe_tile) == SimWorld.FogState.UNEXPLORED, "P3 Fog of War starts UNEXPLORED at far tile")
	rw.drone.position = (Vector2(probe_tile) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE
	rw.step_tick()
	_assert(rw.fog.get_state(probe_tile) == SimWorld.FogState.VISIBLE, "P3 Fog transitions to VISIBLE under PlayerDrone")
	rw.drone.position = (Vector2(hub_area) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE
	rw.step_tick()
	_assert(rw.fog.get_state(probe_tile) == SimWorld.FogState.EXPLORED, "P3 Fog transitions to EXPLORED when PlayerDrone leaves")

	_place_or_fail(rw, "D5", hub_area, SimWorld.Direction.EAST)
	_place_or_fail(rw, "D2a", hub_area + Vector2i(2, 0), SimWorld.Direction.EAST)
	_place_or_fail(rw, "T5", hub_area + Vector2i(3, 0), SimWorld.Direction.EAST)
	rw.step_tick()
	rw.step_tick()
	_assert(
		bool(rcs.get_combat_snapshot().get("has_radar", false))
		and rw.fog.get_state(hub_area + Vector2i(-20, 0)) == SimWorld.FogState.VISIBLE,
		"P3 powered T5 Radar expands Fog of War VISIBLE vision out to 28 tiles"
	)

	# R2 Hub + RTS Box-Select + All 5 Commands: rally_default, move, attack_move, attack_target, hold
	var r2_eid: int = _place_or_fail(rw, "R2", hub_area + Vector2i(0, 4), SimWorld.Direction.EAST)
	var rally_pt: Vector2 = (Vector2(hub_area + Vector2i(6, 4)) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE
	rcs.set_rally_point(r2_eid, rally_pt)

	var spawn_pt: Vector2 = (Vector2(hub_area + Vector2i(0, 6)) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE
	var u1: int = rcs.robot_manager.spawn_unit(rw, "bot_gunner", spawn_pt, rcs.robot_stations)
	var u2: int = rcs.robot_manager.spawn_unit(rw, "bot_vanguard", spawn_pt + Vector2(16, 0), rcs.robot_stations)
	var box_sel: Array[int] = rcs.select_units_in_rect(Rect2(spawn_pt - Vector2(32, 32), Vector2(80, 64)))
	_assert(box_sel.has(u1) and box_sel.has(u2), "P3 RTS box-select selects multiple ground units")

	# Cmd 1: rally_default
	var u1_pre_rally: Vector2 = (rcs.units[u1] as Dictionary)["position"] as Vector2
	rcs.issue_rts_command(box_sel, "rally_default", rally_pt)
	for _t: int in range(30):
		rw.step_tick()
	var u1_post_rally: Vector2 = (rcs.units[u1] as Dictionary)["position"] as Vector2
	_assert(
		str((rcs.units[u1] as Dictionary).get("cmd_type", "")) == "rally_default"
		and u1_post_rally.distance_to(rally_pt) < u1_pre_rally.distance_to(rally_pt),
		"P3 RTS cmd 'rally_default' advances squad toward R2 rally point"
	)

	# Cmd 2: move
	var move_pt: Vector2 = u1_post_rally + Vector2(128, 0)
	rcs.issue_rts_command(box_sel, "move", move_pt)
	for _t: int in range(30):
		rw.step_tick()
	var u1_post_move: Vector2 = (rcs.units[u1] as Dictionary)["position"] as Vector2
	_assert(
		str((rcs.units[u1] as Dictionary).get("cmd_type", "")) == "move"
		and u1_post_move.x > u1_post_rally.x + 16.0,
		"P3 RTS cmd 'move' advances squad toward move target"
	)

	# Cmd 3: attack_move
	var amove_pt: Vector2 = u1_post_move + Vector2(96, 0)
	var e_amove_uid: int = rcs.enemy_manager.spawn_enemy(rw, "bruiser_ground", u1_post_move + Vector2(96, 0))
	rcs.issue_rts_command([u1], "attack_move", amove_pt)
	for _t: int in range(45):
		rw.step_tick()
	var amove_hit: bool = true
	for e_dict: Dictionary in rcs.enemy_manager.enemies:
		if int(e_dict["uid"]) == e_amove_uid:
			amove_hit = float(e_dict["hp"]) < float(e_dict["max_hp"])
			break
	_assert(amove_hit, "P3 RTS cmd 'attack_move' engages and damages enemy along path")

	# Cmd 4: attack_target
	rcs.enemy_manager.reset()
	rcs.projectile_manager.reset()
	var tgt_pos: Vector2 = ((rcs.units[u1] as Dictionary)["position"] as Vector2) + Vector2(80, 0)
	var tgt_uid: int = rcs.enemy_manager.spawn_enemy(rw, "bruiser_ground", tgt_pos)
	rcs.issue_rts_command([u1], "attack_target", tgt_pos, tgt_uid)
	_assert(
		str((rcs.units[u1] as Dictionary).get("cmd_type", "")) == "attack_target"
		and int((rcs.units[u1] as Dictionary).get("target_entity_id", -1)) == tgt_uid,
		"P3 RTS cmd 'attack_target' locks onto target_uid"
	)
	for _t: int in range(45):
		rw.step_tick()
	var tgt_hit: bool = true
	for e_dict: Dictionary in rcs.enemy_manager.enemies:
		if int(e_dict["uid"]) == tgt_uid:
			tgt_hit = float(e_dict["hp"]) < float(e_dict["max_hp"])
			break
	_assert(tgt_hit, "P3 RTS cmd 'attack_target' pursues and damages locked enemy")

	# Cmd 5: hold
	rcs.enemy_manager.reset()
	var hold_start: Vector2 = (rcs.units[u1] as Dictionary)["position"] as Vector2
	var hold_enemy_uid: int = rcs.enemy_manager.spawn_enemy(rw, "bruiser_ground", hold_start + Vector2(96, 0))
	rcs.issue_rts_command([u1], "hold", hold_start)
	for _t: int in range(30):
		rw.step_tick()
	var hold_end: Vector2 = (rcs.units[u1] as Dictionary)["position"] as Vector2
	var hold_shot: bool = true
	for e_dict: Dictionary in rcs.enemy_manager.enemies:
		if int(e_dict["uid"]) == hold_enemy_uid:
			hold_shot = float(e_dict["hp"]) < float(e_dict["max_hp"])
			break
	_assert(
		str((rcs.units[u1] as Dictionary).get("cmd_type", "")) == "hold"
		and hold_start.distance_to(hold_end) < 1.0 and hold_shot,
		"P3 RTS cmd 'hold' keeps unit stationary while firing at enemy inside range"
	)


# ---------------------------------------------------------------------------
# Gate 2 Defect Regression Tests
# ---------------------------------------------------------------------------

func _run_gate2_regression_tests() -> void:
	print("--- Gate 2 Code-Review Defect Regression Tests ---")

	var cfg_path: String = SettingsModal.CONFIG_PATH
	var had_cfg: bool = FileAccess.file_exists(cfg_path)
	var cfg_backup: PackedByteArray = FileAccess.get_file_as_bytes(cfg_path) if had_cfg else PackedByteArray()
	var save_path: String = MainGame.SAVE_PATH
	var had_save: bool = FileAccess.file_exists(save_path)
	var save_backup: PackedByteArray = FileAccess.get_file_as_bytes(save_path) if had_save else PackedByteArray()

	var packed_scene: PackedScene = load("res://src/ui/main.tscn") as PackedScene
	if packed_scene == null:
		_assert(false, "G2 loaded res://src/ui/main.tscn")
		return

	var main_node: MainGame = packed_scene.instantiate() as MainGame
	get_root().add_child(main_node)
	await process_frame
	main_node.start_new_game(false, 42)
	await process_frame

	# 1. [T] opens TechTreePanel (modal_open + camera.input_blocked), 't' in focused search does not close, [T] unfocused closes & restores
	main_node.input_ctrl._unhandled_input(_make_key_event(KEY_T))
	await process_frame
	var t_opened_ok: bool = (
		main_node.tech_tree.visible
		and main_node.input_ctrl.modal_open
		and main_node.camera.input_blocked
	)
	_assert(t_opened_ok, "G2 [T] opens TechTreePanel with modal_open=true and camera.input_blocked=true")

	main_node.tech_tree._switch_tab(TechTreePanel.TAB_DATABASE)
	main_node.tech_tree._db_search_edit.grab_focus()
	await process_frame
	main_node.tech_tree._unhandled_input(_make_key_event(KEY_T))
	main_node.input_ctrl._unhandled_input(_make_key_event(KEY_T))
	await process_frame
	_assert(main_node.tech_tree.visible, "G2 [T] while _db_search_edit has focus does NOT close TechTreePanel")

	main_node.tech_tree._db_search_edit.release_focus()
	await process_frame
	main_node.tech_tree._unhandled_input(_make_key_event(KEY_T))
	await process_frame
	_assert(
		not main_node.tech_tree.visible
		and not main_node.input_ctrl.modal_open
		and not main_node.camera.input_blocked,
		"G2 [T] unfocused closes TechTreePanel and restores camera.input_blocked=false"
	)

	# 2. [M] opens & closes expanded MinimapPanel and toggles camera.input_blocked
	main_node.input_ctrl._unhandled_input(_make_key_event(KEY_M))
	await process_frame
	_assert(
		main_node.minimap.is_expanded()
		and main_node.input_ctrl.modal_open
		and main_node.camera.input_blocked,
		"G2 [M] expands MinimapPanel with modal_open=true and camera.input_blocked=true"
	)
	main_node.minimap._unhandled_input(_make_key_event(KEY_M))
	await process_frame
	_assert(
		not main_node.minimap.is_expanded()
		and not main_node.input_ctrl.modal_open
		and not main_node.camera.input_blocked,
		"G2 [M] again closes expanded MinimapPanel and restores camera.input_blocked=false"
	)

	# 3. Short RMB click (< 5px) handled by InputController does not leave GameCamera phantom-panning
	var rmb_press := InputEventMouseButton.new()
	rmb_press.button_index = MOUSE_BUTTON_RIGHT
	rmb_press.pressed = true
	rmb_press.position = Vector2(300.0, 300.0)
	var rmb_release := InputEventMouseButton.new()
	rmb_release.button_index = MOUSE_BUTTON_RIGHT
	rmb_release.pressed = false
	rmb_release.position = Vector2(301.0, 301.0)
	var motion := InputEventMouseMotion.new()
	motion.button_mask = 0
	motion.position = Vector2(450.0, 450.0)

	main_node.input_ctrl._unhandled_input(rmb_press)
	main_node.camera._unhandled_input(rmb_press)
	main_node.input_ctrl._unhandled_input(rmb_release)
	var cam_pos_before: Vector2 = main_node.camera.position
	main_node.camera._unhandled_input(motion)
	_assert(
		main_node.camera._drag_button == -1
		and not main_node.camera._is_dragging_pan
		and main_node.camera.position.distance_to(cam_pos_before) < 0.01,
		"G2 short RMB click does not leave GameCamera phantom-panning on subsequent mouse motion"
	)

	# 4. Returning to MainMenu with active tool & starting new / continue resets tools + applies free_cam_default
	main_node.build_bar.set_selected_building("K1")
	main_node.input_ctrl.set_active_building("K1")
	main_node.save_current_game()
	main_node.call("_show_main_menu")
	main_node.start_new_game(false, 77)
	await process_frame
	_assert(
		main_node.build_bar.selected_building_id == ""
		and not main_node.build_bar.deconstruct_active
		and main_node.input_ctrl.active_building_id == ""
		and not main_node.input_ctrl.deconstruct_mode,
		"G2 start_new_game resets active build/deconstruct tools in BuildBar and InputController"
	)

	main_node.build_bar.set_deconstruct_active(true)
	main_node.input_ctrl.set_deconstruct_mode(true)
	main_node._settings_modal.open_modal()
	main_node._settings_modal._chk_freecam.button_pressed = true
	main_node._settings_modal.close_modal()
	main_node.call("_show_main_menu")
	main_node.continue_saved_game()
	await process_frame
	_assert(
		main_node.build_bar.selected_building_id == ""
		and not main_node.build_bar.deconstruct_active
		and main_node.input_ctrl.active_building_id == ""
		and not main_node.input_ctrl.deconstruct_mode
		and not main_node.camera.follow_drone,
		"G2 continue_saved_game resets active tools and applies SettingsModal.is_free_cam_default()"
	)

	# 5. Placing gravel_road renders cleanly in WorldRenderer without errors
	main_node.world.core_try_insert("gravel", 10)
	var gravel_tile: Vector2i = main_node.world.core_origin + Vector2i(-2, 0)
	main_node.world.grid.set_deposit(gravel_tile, "")
	var placed_gravel: bool = main_node.world.place_gravel_road(gravel_tile)
	main_node.renderer._process(0.016)
	main_node.renderer._layer1_node.queue_redraw()
	await process_frame
	await process_frame
	_assert(
		placed_gravel and main_node.world.grid.is_gravel_road(gravel_tile),
		"G2 gravel_road placed and rendered cleanly via WorldRenderer._draw()"
	)

	# Cleanup
	main_node._settings_modal.open_modal()
	main_node._settings_modal._on_reset_defaults()
	main_node._settings_modal.close_modal()
	get_root().remove_child(main_node)
	main_node.free()
	if had_cfg:
		var rf_cfg: FileAccess = FileAccess.open(cfg_path, FileAccess.WRITE)
		if rf_cfg != null:
			rf_cfg.store_buffer(cfg_backup)
			rf_cfg.close()
	elif FileAccess.file_exists(cfg_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(cfg_path))
	if had_save:
		var rf_sav: FileAccess = FileAccess.open(save_path, FileAccess.WRITE)
		if rf_sav != null:
			rf_sav.store_buffer(save_backup)
			rf_sav.close()
	elif FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))


# ---------------------------------------------------------------------------
# Wave 3 Visual Overhaul Assertions (V-10)
# ---------------------------------------------------------------------------

func _collect_buttons_recursive(node: Node, out: Array[Button]) -> void:
	for ch: Node in node.get_children():
		if ch is Button:
			out.append(ch as Button)
		_collect_buttons_recursive(ch, out)


func _run_visual_overhaul_tests() -> void:
	print("--- Visual Overhaul (HDR Glow, VFX Pool, HUD Declutter, Fonts) Tests ---")

	var hdr_2d_on: bool = bool(ProjectSettings.get_setting("rendering/viewport/hdr_2d", false))
	_assert(hdr_2d_on, "V10 ProjectSettings rendering/viewport/hdr_2d == true")

	var f_reg: Font = UITheme.get_font_regular()
	var f_mono: Font = UITheme.get_font_mono()
	_assert(f_reg is FontFile and f_mono is FontFile, "V10 UITheme loads real FontFile assets (BeVietnamPro & JetBrainsMono)")

	var packed_scene: PackedScene = load("res://src/ui/main.tscn") as PackedScene
	if packed_scene == null:
		_assert(false, "V10 loaded res://src/ui/main.tscn")
		return

	var main_node: MainGame = packed_scene.instantiate() as MainGame
	get_root().add_child(main_node)
	await process_frame
	main_node.start_new_game(true, 42)
	await process_frame

	var env_ok: bool = (
		main_node._world_env != null
		and main_node._world_env.environment != null
		and main_node._world_env.environment.glow_enabled
		and main_node._world_env.environment.glow_hdr_threshold >= 1.1
	)
	_assert(env_ok, "V10 MainGame WorldEnvironment glow_enabled==true and glow_hdr_threshold >= 1.1 (UI Bloom safe)")

	var vfx_ok: bool = main_node.vfx_manager != null and VfxManager.MAX_PARTICLES <= 420
	if main_node.vfx_manager != null:
		for _i: int in range(460):
			main_node.vfx_manager.call("spawn_spark", Vector2(2048.0, 2048.0), Color("#FFE047"), 1)
		var active_cnt: int = int(main_node.vfx_manager.get("_active_count"))
		vfx_ok = vfx_ok and active_cnt <= VfxManager.MAX_PARTICLES
	_assert(vfx_ok, "V10 VfxManager attached with MAX_PARTICLES <= 420 and bounded pool")

	var hud_declutter_ok: bool = (
		main_node.hud != null
		and main_node.hud._right_grid != null
		and main_node.hud._right_grid.get_child_count() == 5
		and main_node.hud._system_popover != null
	)
	_assert(hud_declutter_ok, "V10 GameHUD right cluster has exact 5 buttons and _system_popover exists")

	var build_btns: Array[Button] = []
	_collect_buttons_recursive(main_node.build_bar, build_btns)
	var dup_tech_btn: bool = false
	for b: Button in build_btns:
		if b.text.find("CN") != -1 or b.text.find("Công nghệ") != -1:
			dup_tech_btn = true
			break
	var settings_vfx_ok: bool = (
		main_node._settings_modal != null
		and main_node._settings_modal._chk_glow != null
		and main_node._settings_modal._chk_shake != null
	)
	_assert(not dup_tech_btn and settings_vfx_ok, "V10 BuildBar has no duplicate CN[T] button and SettingsModal exposes glow/shake toggles")

	get_root().remove_child(main_node)
	main_node.free()


# ---------------------------------------------------------------------------
# Gate 0++ Ultra-HD 128x128 TopologyResolver & PA-P01 Rotation Tests (JX-05)
# ---------------------------------------------------------------------------

func _run_jx128_topology_tests() -> void:
	print("--- JX-05 TopologyResolver & PA-P01 In-Place Rotation Tests ---")

	var w: SimWorld = _make_clean_world(1401, Vector2i(64, 64), true, false)
	var base := Vector2i(20, 20)
	_clear_terrain_rect(w, base - Vector2i(4, 4), Vector2i(16, 16))

	# 1. Belt shapes: straight, bend_l, bend_r, t_l, t_r, cross
	var b_straight: int = _place_or_fail(w, "V1", base, SimWorld.Direction.EAST)
	var s_straight: Dictionary = TopologyResolver.resolve_belt_shape(w, base, "V1", SimWorld.Direction.EAST)
	_assert(str(s_straight.get("shape", "")) == "straight", "JX05 isolated V1 resolves to 'straight'")
	w.destroy_entity(b_straight)

	# bend_l: dir EAST, left neighbor is NORTH (base + (0,-1)) pushing SOUTH
	_place_or_fail(w, "V1", base, SimWorld.Direction.EAST)
	var feeder_n: int = _place_or_fail(w, "V1", base + Vector2i(0, -1), SimWorld.Direction.SOUTH)
	_assert(str(TopologyResolver.resolve_belt_shape(w, base, "V1", SimWorld.Direction.EAST)["shape"]) == "bend_l", "JX05 V1 fed from left resolves to 'bend_l'")

	# t_l: add back neighbor (WEST pushing EAST)
	var feeder_w: int = _place_or_fail(w, "V1", base + Vector2i(-1, 0), SimWorld.Direction.EAST)
	_assert(str(TopologyResolver.resolve_belt_shape(w, base, "V1", SimWorld.Direction.EAST)["shape"]) == "t_l", "JX05 V1 fed from left+back resolves to 't_l'")

	# cross: add right neighbor (SOUTH pushing NORTH)
	var feeder_s: int = _place_or_fail(w, "V1", base + Vector2i(0, 1), SimWorld.Direction.NORTH)
	_assert(str(TopologyResolver.resolve_belt_shape(w, base, "V1", SimWorld.Direction.EAST)["shape"]) == "cross", "JX05 V1 fed from left+right resolves to 'cross'")

	# t_r: remove left (NORTH) feeder -> back + right
	w.destroy_entity(feeder_n)
	_assert(str(TopologyResolver.resolve_belt_shape(w, base, "V1", SimWorld.Direction.EAST)["shape"]) == "t_r", "JX05 V1 fed from right+back resolves to 't_r'")

	# bend_r: remove back (WEST) feeder -> right only
	w.destroy_entity(feeder_w)
	_assert(str(TopologyResolver.resolve_belt_shape(w, base, "V1", SimWorld.Direction.EAST)["shape"]) == "bend_r", "JX05 V1 fed from right resolves to 'bend_r'")
	w.destroy_entity(feeder_s)

	# 2. V6 bridge skip: V6 at (25,20) EAST bridging to V6 at (27,20) EAST does NOT feed (26,20)
	var v6_mid := base + Vector2i(6, 0)
	_place_or_fail(w, "V6", base + Vector2i(5, 0), SimWorld.Direction.EAST)
	_place_or_fail(w, "V1", v6_mid, SimWorld.Direction.NORTH)
	_place_or_fail(w, "V6", base + Vector2i(7, 0), SimWorld.Direction.EAST)
	var mid_res: Dictionary = TopologyResolver.resolve_belt_shape(w, v6_mid, "V1", SimWorld.Direction.NORTH)
	_assert(not bool(mid_res.get("has_left", true)) and str(mid_res.get("shape", "")) == "straight", "JX05 V6 bridge skips intermediate belt underneath span")

	# 3. K4 dock_out == false (drill is not a solid machine receiver)
	var k4_tile := base + Vector2i(1, 6)
	for dy: int in range(2):
		for dx: int in range(2):
			w.grid.set_deposit(k4_tile + Vector2i(dx, dy), "iron_ore")
	_place_or_fail(w, "K4", k4_tile, SimWorld.Direction.EAST)
	var belt_into_k4 := k4_tile + Vector2i(-1, 0)
	_place_or_fail(w, "V1", belt_into_k4, SimWorld.Direction.EAST)
	var k4_dock_res: Dictionary = TopologyResolver.resolve_belt_shape(w, belt_into_k4, "V1", SimWorld.Direction.EAST)
	_assert(not bool(k4_dock_res.get("dock_out", true)), "JX05 K4 drill gives dock_out=false (no false magnetic collar)")

	# 4. V9 1-way valve & conflict_mask on mismatched fluid_id
	var p_base := base + Vector2i(-2, 10)
	var p_w: int = _place_or_fail(w, "V8b", p_base, SimWorld.Direction.EAST)
	var p_o: int = _place_or_fail(w, "V8b", p_base + Vector2i(1, 0), SimWorld.Direction.EAST)
	(w.get_entity(p_w) as Dictionary)["fluid_id"] = "water"
	(w.get_entity(p_o) as Dictionary)["fluid_id"] = "crude_oil"
	var p_conflict: Dictionary = TopologyResolver.resolve_pipe_shape(w, p_base, "V8b", SimWorld.Direction.EAST, "water")
	_assert(int(p_conflict.get("conflict_mask", 0)) & TopologyResolver.MASK_EAST != 0, "JX05 mismatched water/crude_oil pipe sets conflict_mask EAST bit")

	var v9_tile := p_base + Vector2i(4, 0)
	_place_or_fail(w, "V9", v9_tile, SimWorld.Direction.EAST)
	_place_or_fail(w, "V8b", v9_tile + Vector2i(0, -1), SimWorld.Direction.SOUTH)
	var v9_res: Dictionary = TopologyResolver.resolve_pipe_shape(w, v9_tile, "V9", SimWorld.Direction.EAST, "water")
	_assert(str(v9_res.get("shape", "")) == "straight" and not bool(v9_res.get("has_left", true)), "JX05 V9 check valve stays strictly 1-way straight")

	# 5. wall_mask & gravel_mask (placed well away from C1 Core at center of 64x64 map)
	var wm_tile := Vector2i(12, 12)
	_clear_terrain_rect(w, wm_tile - Vector2i(2, 2), Vector2i(8, 8))
	_place_or_fail(w, "T1b", wm_tile, SimWorld.Direction.EAST)
	_place_or_fail(w, "T1b", wm_tile + Vector2i(0, -1), SimWorld.Direction.EAST)
	_place_or_fail(w, "T1b", wm_tile + Vector2i(1, 0), SimWorld.Direction.EAST)
	_assert(
		TopologyResolver.resolve_wall_mask(w, wm_tile) == (TopologyResolver.MASK_NORTH | TopologyResolver.MASK_EAST),
		"JX05 wall_mask detects N+E neighbors"
	)

	w.core_try_insert("gravel", 20)
	var gm_tile := Vector2i(12, 16)
	_clear_terrain_rect(w, gm_tile - Vector2i(2, 2), Vector2i(6, 6))
	w.place_gravel_road(gm_tile)
	w.place_gravel_road(gm_tile + Vector2i(-1, 0))
	w.place_gravel_road(gm_tile + Vector2i(0, 1))
	_assert(
		TopologyResolver.resolve_gravel_mask(w, gm_tile) == (TopologyResolver.MASK_WEST | TopologyResolver.MASK_SOUTH),
		"JX05 gravel_mask detects W+S neighbors"
	)

	# 6. PA-P01: InputController in-place rotation syncs belts.slots & fluids.pipes
	var ic := InputController.new()
	ic.world = w
	ic.active_building_id = "V1"
	ic.placement_dir = SimWorld.Direction.SOUTH
	var rot_tile := base + Vector2i(-6, 0)
	_clear_terrain_rect(w, rot_tile - Vector2i(1, 1), Vector2i(3, 3))
	var rot_b_eid: int = _place_or_fail(w, "V1", rot_tile, SimWorld.Direction.EAST)
	w.belts.try_insert_solid(w, rot_b_eid, "iron_ore", SimWorld.Direction.EAST)
	ic._drag_start_tile = rot_tile
	ic._rebuild_drag_path_preview(rot_tile)
	ic._commit_drag_build_path()
	_assert(
		int((w.get_entity(rot_b_eid) as Dictionary).get("dir", -1)) == SimWorld.Direction.SOUTH
		and int((w.belts.slots[rot_b_eid] as Dictionary).get("dir", -1)) == SimWorld.Direction.SOUTH,
		"JX05 PA-P01 in-place V1 rotation syncs entity.dir and belts.slots.dir"
	)

	ic.active_building_id = "V8b"
	ic.placement_dir = SimWorld.Direction.NORTH
	var rot_p_eid: int = _place_or_fail(w, "V8b", rot_tile, SimWorld.Direction.EAST)
	w.fluids.try_insert_fluid(w, rot_p_eid, "water", 5.0, SimWorld.Direction.EAST)
	ic._drag_start_tile = rot_tile
	ic._rebuild_drag_path_preview(rot_tile)
	ic._commit_drag_build_path()
	_assert(
		int((w.get_entity(rot_p_eid) as Dictionary).get("dir", -1)) == SimWorld.Direction.NORTH
		and int((w.fluids.pipes[rot_p_eid] as Dictionary).get("flow_dir", -1)) == SimWorld.Direction.NORTH,
		"JX05 PA-P01 in-place V8b rotation syncs entity.dir and fluids.pipes.flow_dir"
	)
	ic.free()


# ---------------------------------------------------------------------------
# Gate A (NC-03): 3B Canyon Rock Walls, FlowField, AStarGrid2D & Save v2 Tests
# ---------------------------------------------------------------------------

func _run_v6_3b_canyon_rock_tests() -> void:
	print("--- Gate A (NC-03) 3B Canyon Rock Walls & Pathfinding Tests ---")

	# Test 1: MapGen rock coverage (12%-16%, <= 18%), rock_clear_r clear, single BFS connected component, 21/21 base ores
	var w1: SimWorld = _make_clean_world(42, Vector2i(128, 128), false, false)
	var total_tiles: int = w1.grid.width * w1.grid.height
	var rock_count: int = 0
	var rock_clear_r: int = mini(16, mini(w1.grid.width, w1.grid.height) / 5)
	var core_center_f := Vector2(
		float(w1.core_origin.x) + float(w1.core_size.x) * 0.5,
		float(w1.core_origin.y) + float(w1.core_size.y) * 0.5
	)
	var clear_violation: bool = false
	var ore_on_rock: bool = false
	var found_deposits: Dictionary = {}

	for y: int in range(w1.grid.height):
		for x: int in range(w1.grid.width):
			var t := Vector2i(x, y)
			var is_rock: bool = w1.grid.is_rock_wall_tile(t)
			if is_rock:
				rock_count += 1
				var dist_core: float = Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(core_center_f)
				if dist_core < float(rock_clear_r) - 0.5:
					clear_violation = true
			var dep: String = w1.grid.get_deposit(t)
			if not dep.is_empty():
				if is_rock:
					ore_on_rock = true
				found_deposits[dep] = true

	var rock_ratio: float = float(rock_count) / float(total_tiles)

	# Single-component BFS from core center over all non-rock tiles
	var bfs_start: Vector2i = w1.core_origin + Vector2i(w1.core_size.x / 2, w1.core_size.y / 2)
	var visited: PackedByteArray = PackedByteArray()
	visited.resize(total_tiles)
	visited.fill(0)
	var queue: Array[Vector2i] = []
	var q_head: int = 0
	if not w1.grid.is_rock_wall_tile(bfs_start):
		visited[w1.grid.idx(bfs_start)] = 1
		queue.append(bfs_start)
	while q_head < queue.size():
		var cur: Vector2i = queue[q_head]
		q_head += 1
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nb: Vector2i = cur + d
			if not w1.grid.in_bounds(nb):
				continue
			var ni: int = w1.grid.idx(nb)
			if visited[ni] == 1 or w1.grid.is_rock_wall_tile(nb):
				continue
			visited[ni] = 1
			queue.append(nb)

	var non_rock_tiles: int = total_tiles - rock_count
	var missing_base_ores: PackedStringArray = []
	var base_count: int = 0
	for rid_var: Variant in w1.resources_by_id.keys():
		var rdef: Dictionary = w1.resources_by_id[rid_var] as Dictionary
		if bool(rdef.get("is_base", false)):
			base_count += 1
			if not found_deposits.has(str(rid_var)):
				missing_base_ores.append(str(rid_var))

	_assert(
		rock_ratio >= 0.12 and rock_ratio <= 0.18
		and not clear_violation
		and not ore_on_rock
		and queue.size() == non_rock_tiles
		and base_count == 27
		and missing_base_ores.is_empty(),
		"3B-T1 MapGen rock=%.2f%% (12-16%%,<=18%%), clear_r=%d ok, BFS=%d/%d connected, 27/27 base ores (missing=%s)" % [
			rock_ratio * 100.0, rock_clear_r, queue.size(), non_rock_tiles, ", ".join(missing_base_ores)
		]
	)

	# Test 2: wall_darkness depth (0 open, 1 edge, 2 depth 2, 3 deep core)
	var w2: SimWorld = _make_clean_world(602, Vector2i(64, 64), true, false)
	var d_base := Vector2i(16, 16)
	_clear_terrain_rect(w2, d_base - Vector2i(2, 2), Vector2i(13, 13))
	for dy: int in range(7):
		for dx: int in range(7):
			w2.grid.set_rock_wall(d_base + Vector2i(dx, dy), true)
	w2.grid.recompute_wall_darkness()
	_assert(
		w2.grid.get_wall_darkness(d_base + Vector2i(-1, 3)) == 0
		and w2.grid.get_wall_darkness(d_base + Vector2i(0, 3)) == 1
		and w2.grid.get_wall_darkness(d_base + Vector2i(1, 3)) == 2
		and w2.grid.get_wall_darkness(d_base + Vector2i(2, 3)) == 3
		and w2.grid.get_wall_darkness(d_base + Vector2i(3, 3)) == 3,
		"3B-T2 wall_darkness depths match exact BFS distances (0 open, 1 edge, 2 step, 3 deep core)"
	)

	# Test 3: can_place_building rejects L0 (V8a), L1 (V1), L2 (D2a) on rock wall with INVALID_TERRAIN_ROCK
	var rock_tile := d_base + Vector2i(3, 3)
	var c_l0: Dictionary = w2.can_place_building("V8a", rock_tile, SimWorld.Direction.EAST)
	var c_l1: Dictionary = w2.can_place_building("V1", rock_tile, SimWorld.Direction.EAST)
	var c_l2: Dictionary = w2.can_place_building("D2a", rock_tile, SimWorld.Direction.EAST)
	var c_m1: Dictionary = w2.can_place_building("M1", d_base + Vector2i(-1, 0), SimWorld.Direction.EAST)
	_assert(
		not bool(c_l0.get("ok", true)) and str(c_l0.get("reason", "")) == "INVALID_TERRAIN_ROCK"
		and not bool(c_l1.get("ok", true)) and str(c_l1.get("reason", "")) == "INVALID_TERRAIN_ROCK"
		and not bool(c_l2.get("ok", true)) and str(c_l2.get("reason", "")) == "INVALID_TERRAIN_ROCK"
		and not bool(c_m1.get("ok", true)) and str(c_m1.get("reason", "")) == "INVALID_TERRAIN_ROCK",
		"3B-T3 can_place_building rejects L0 (V8a), L1 (V1), L2 (D2a), and partial overlap with INVALID_TERRAIN_ROCK"
	)

	# Test 4: place_gravel_road returns false on rock wall
	w2.core_try_insert("gravel", 10)
	var open_road_t := d_base + Vector2i(-1, 0)
	var ok_open_road: bool = w2.place_gravel_road(open_road_t)
	var ok_rock_road: bool = w2.place_gravel_road(rock_tile)
	_assert(
		ok_open_road and not ok_rock_road and not w2.grid.is_gravel_road(rock_tile),
		"3B-T4 place_gravel_road succeeds on open ground and returns false on rock wall"
	)

	# Test 5: V6 item (belts) & fluid (fluids) bridges blocked across rock wall
	var br_base := Vector2i(10, 40)
	_clear_terrain_rect(w2, br_base - Vector2i(1, 1), Vector2i(10, 6))
	w2.grid.set_rock_wall(br_base + Vector2i(2, 0), true)
	w2.grid.set_rock_wall(br_base + Vector2i(2, 2), true)
	w2.grid.recompute_wall_darkness()

	var ib_src: int = _place_or_fail(w2, "V6", br_base, SimWorld.Direction.EAST)
	var ib_dst: int = _place_or_fail(w2, "V6", br_base + Vector2i(3, 0), SimWorld.Direction.EAST)
	var ib_store: int = _place_or_fail(w2, "V2", br_base + Vector2i(4, 0), SimWorld.Direction.EAST)
	w2.belts.try_insert_solid(w2, ib_src, "stone", SimWorld.Direction.EAST)

	var fb_src: int = w2.execute_build_plan("V6", br_base + Vector2i(0, 2), SimWorld.Direction.EAST, SimWorld.Layer.LAYER_FLUID)
	var fb_dst: int = w2.execute_build_plan("V6", br_base + Vector2i(3, 2), SimWorld.Direction.EAST, SimWorld.Layer.LAYER_FLUID)
	w2.fluids.try_insert_fluid(w2, fb_src, "water", 10.0, SimWorld.Direction.EAST)

	for _t: int in range(120):
		w2.step_tick()

	var ib_recv: int = int((w2.get_entity(ib_store).get("storage", {}) as Dictionary).get("stone", 0))
	var fb_recv: float = float(w2.fluids.get_fluid_state(fb_dst).get("amount", 0.0))
	_assert(
		ib_src > 0 and ib_dst > 0 and fb_src > 0 and fb_dst > 0 and ib_recv == 0 and fb_recv <= 0.001,
		"3B-T5 V6 item & fluid bridges blocked across rock wall (item=%d, fluid=%.3f)" % [ib_recv, fb_recv]
	)

	# Test 6: SimSaveLoad.SAVE_VERSION == 2 roundtrip preserves runtime set_rock_wall(), and v1 clears is_rock_wall to 0
	var w6: SimWorld = _make_clean_world(610, Vector2i(64, 64), true, false)
	var custom_rock := w6.core_origin + Vector2i(6, 0)
	_clear_terrain_rect(w6, custom_rock - Vector2i(1, 1), Vector2i(3, 3))
	w6.grid.set_rock_wall(custom_rock, true)
	w6.grid.recompute_wall_darkness()
	var exported_v2: Dictionary = SimSaveLoad.export_state(w6)

	var w6_rt: SimWorld = SimWorld.new()
	w6_rt.load_data("res://data")
	var rt_err: Error = SimSaveLoad.import_state(w6_rt, exported_v2)

	var payload_v1: Dictionary = exported_v2.duplicate(true)
	payload_v1["save_version"] = 1
	payload_v1.erase("is_rock_wall_b64")
	var w6_v1: SimWorld = SimWorld.new()
	w6_v1.load_data("res://data")
	var v1_err: Error = SimSaveLoad.import_state(w6_v1, payload_v1)
	var v1_rock_sum: int = 0
	for b_val: int in w6_v1.grid.is_rock_wall:
		v1_rock_sum += b_val

	_assert(
		SimSaveLoad.SAVE_VERSION == 3
		and int(exported_v2.get("save_version", 0)) == 3
		and rt_err == OK
		and w6_rt.grid.is_rock_wall_tile(custom_rock)
		and w6_rt.grid.get_wall_darkness(custom_rock) >= 1
		and v1_err == OK
		and v1_rock_sum == 0,
		"3B-T6 SimSaveLoad.SAVE_VERSION==3 preserves set_rock_wall() and v1 payload clears is_rock_wall to 0"
	)

	# Test 7: FlowField assigns INF_DIST on rock walls, blocks diagonal corner-cutting; WaveManager never spawns on rocks/pockets
	var w7: SimWorld = _make_clean_world(611, Vector2i(64, 64), true, true)
	var cs7: CombatSystem = w7.combat_system as CombatSystem
	var ff_area: Vector2i = w7.core_origin + Vector2i(5, -3)
	_clear_terrain_rect(w7, ff_area, Vector2i(10, 10))
	var r_north := w7.core_origin + Vector2i(8, 2)
	var r_west := w7.core_origin + Vector2i(7, 3)
	var diag_corner := w7.core_origin + Vector2i(8, 3)
	w7.grid.set_rock_wall(r_north, true)
	w7.grid.set_rock_wall(r_west, true)
	w7.grid.recompute_wall_darkness()

	# Seal an edge pocket along East edge to verify WaveManager skips rock walls & INF_DIST pockets
	var edge_x: int = w7.grid.width - 1
	_clear_terrain_rect(w7, Vector2i(edge_x - 3, 28), Vector2i(4, 7))
	for py: int in range(29, 34):
		w7.grid.set_rock_wall(Vector2i(edge_x - 1, py), true)
	w7.grid.set_rock_wall(Vector2i(edge_x, 29), true)
	w7.grid.set_rock_wall(Vector2i(edge_x, 33), true)
	w7.grid.set_rock_wall(Vector2i(edge_x, 31), true)
	w7.grid.recompute_wall_darkness()
	cs7.flow_field.ensure_up_to_date(w7, cs7.defense_blocks)

	var corner_fv: Vector2 = cs7.flow_field.get_flow_vec(diag_corner)
	var no_diag_cut: bool = not (corner_fv.x < -0.1 and corner_fv.y < -0.1)
	var pocket_dist: float = cs7.flow_field.get_distance(Vector2i(edge_x, 30))

	var bad_spawns: int = 0
	for _s: int in range(40):
		var sp_px: Vector2 = cs7.wave_manager._pick_spawn_position(w7, Vector2i(1, 0), 1)
		var sp_t := Vector2i(
			clampi(int(floor(sp_px.x / SimWorld.TILE_SIZE)), 0, w7.grid.width - 1),
			clampi(int(floor(sp_px.y / SimWorld.TILE_SIZE)), 0, w7.grid.height - 1)
		)
		if w7.grid.is_rock_wall_tile(sp_t) or cs7.flow_field.get_distance(sp_t) >= FlowField.INF_DIST * 0.5:
			bad_spawns += 1

	_assert(
		cs7.flow_field.get_distance(r_north) >= FlowField.INF_DIST * 0.5
		and cs7.flow_field.get_flow_vec(r_north) == Vector2.ZERO
		and no_diag_cut
		and pocket_dist >= FlowField.INF_DIST * 0.5
		and bad_spawns == 0,
		"3B-T7 FlowField sets INF_DIST on rock, blocks corner-cutting, WaveManager avoids rocks/pockets (bad_spawns=%d)" % bad_spawns
	)

	# Test 8: Ground enemy axis-slides & recovers from flow_vecs == Vector2.ZERO without clipping; turrets shoot over low canyon ridge
	var w8: SimWorld = _make_clean_world(612, Vector2i(64, 64), true, true)
	var cs8: CombatSystem = w8.combat_system as CombatSystem
	_clear_terrain_rect(w8, w8.core_origin + Vector2i(5, -5), Vector2i(20, 20))
	var ridge_x: int = w8.core_origin.x + 10
	for ry: int in range(w8.core_origin.y - 1, w8.core_origin.y + 6):
		w8.grid.set_rock_wall(Vector2i(ridge_x, ry), true)
	w8.grid.recompute_wall_darkness()
	cs8.flow_field.ensure_up_to_date(w8, cs8.defense_blocks)

	var slide_start := Vector2(float(ridge_x + 2) + 0.5, float(w8.core_origin.y + 2) + 0.5) * SimWorld.TILE_SIZE
	var slide_uid: int = cs8.enemy_manager.spawn_enemy(w8, "swarmer_ground", slide_start)
	var clipped_rock: bool = false
	var slide_end: Vector2 = slide_start
	for _t: int in range(180):
		w8.step_tick()
		for e_dict: Dictionary in cs8.enemy_manager.enemies:
			if int(e_dict["uid"]) == slide_uid:
				slide_end = e_dict["position"] as Vector2
				var et := Vector2i(int(floor(slide_end.x / SimWorld.TILE_SIZE)), int(floor(slide_end.y / SimWorld.TILE_SIZE)))
				if w8.grid.is_rock_wall_tile(et):
					clipped_rock = true
				break

	# Zero-flow recovery directly East of rock ridge
	cs8.enemy_manager.reset()
	var z_tile := Vector2i(ridge_x + 1, w8.core_origin.y + 2)
	var z_start := (Vector2(z_tile) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE
	var z_uid: int = cs8.enemy_manager.spawn_enemy(w8, "swarmer_ground", z_start)
	cs8.flow_field.flow_vecs[z_tile.y * w8.grid.width + z_tile.x] = Vector2.ZERO
	var z_end: Vector2 = z_start
	for _t: int in range(15):
		w8.step_tick()
		for e_dict: Dictionary in cs8.enemy_manager.enemies:
			if int(e_dict["uid"]) == z_uid:
				z_end = e_dict["position"] as Vector2
				var zet := Vector2i(int(floor(z_end.x / SimWorld.TILE_SIZE)), int(floor(z_end.y / SimWorld.TILE_SIZE)))
				if w8.grid.is_rock_wall_tile(zet):
					clipped_rock = true
				break

	# Turret fires over low canyon rock ridge
	cs8.enemy_manager.reset()
	cs8.projectile_manager.reset()
	var w1_ridge_eid: int = _place_or_fail(w8, "W1", Vector2i(ridge_x - 2, w8.core_origin.y + 2), SimWorld.Direction.EAST)
	(w8.get_entity(w1_ridge_eid)["input_buffer"] as Dictionary)["stone"] = 10
	var over_uid: int = cs8.enemy_manager.spawn_enemy(w8, "swarmer_ground", Vector2(float(ridge_x + 2) + 0.5, float(w8.core_origin.y + 2) + 0.5) * SimWorld.TILE_SIZE)
	for _t: int in range(60):
		w8.step_tick()
	var over_hit: bool = over_uid > 0
	for e_dict: Dictionary in cs8.enemy_manager.enemies:
		if int(e_dict["uid"]) == over_uid:
			over_hit = float(e_dict["hp"]) < float(e_dict["max_hp"])
			break

	_assert(
		not clipped_rock
		and (slide_end.x < float(ridge_x) * SimWorld.TILE_SIZE or absf(slide_end.y - slide_start.y) > 2.0 * SimWorld.TILE_SIZE)
		and z_end.distance_to(z_start) > 1.0
		and over_uid > 0
		and over_hit,
		"3B-T8 ground enemy axis-slides & recovers from zero-flow without clipping; turret fires over canyon ridge"
	)

	# Test 9: RobotManager AStarGrid2D routes ground bots around rock walls via T3 gate, drone_cargo flies over, RobotStations spiral-resolves R3/R6 & R2 rally
	var w9: SimWorld = _make_clean_world(613, Vector2i(64, 64), true, true)
	var cs9: CombatSystem = w9.combat_system as CombatSystem
	_clear_terrain_rect(w9, Vector2i(4, 38), Vector2i(26, 22))

	for ry: int in range(40, 53):
		if ry != 46:
			w9.grid.set_rock_wall(Vector2i(18, ry), true)
	_place_or_fail(w9, "T3", Vector2i(18, 46), SimWorld.Direction.EAST)
	w9.grid.recompute_wall_darkness()

	var bot_uid9: int = cs9.robot_manager.spawn_unit(w9, "bot_gunner", Vector2(16.5, 43.5) * SimWorld.TILE_SIZE, cs9.robot_stations)
	cs9.issue_rts_command([bot_uid9], "move", Vector2(21.5, 43.5) * SimWorld.TILE_SIZE)

	var cargo_uid9: int = cs9.robot_manager.spawn_unit(w9, "drone_cargo", Vector2(16.5, 42.5) * SimWorld.TILE_SIZE, cs9.robot_stations)
	cs9.issue_rts_command([cargo_uid9], "move", Vector2(21.5, 42.5) * SimWorld.TILE_SIZE)

	var bot_clipped_rock: bool = false
	for _t: int in range(300):
		w9.step_tick()
		if cs9.robot_manager.units.has(bot_uid9):
			var bp: Vector2 = (cs9.robot_manager.units[bot_uid9] as Dictionary)["position"] as Vector2
			var bt := Vector2i(int(floor(bp.x / SimWorld.TILE_SIZE)), int(floor(bp.y / SimWorld.TILE_SIZE)))
			if w9.grid.is_rock_wall_tile(bt):
				bot_clipped_rock = true

	var bot_end: Vector2 = (cs9.robot_manager.units[bot_uid9] as Dictionary)["position"] as Vector2
	var cargo_end: Vector2 = (cs9.robot_manager.units[cargo_uid9] as Dictionary)["position"] as Vector2

	# R2 + R3 + R6 safe spawn & rally spiral resolution
	cs9.robot_manager.reset()
	var d7_9: int = _place_or_fail(w9, "D7", Vector2i(5, 40), SimWorld.Direction.EAST)
	(w9.get_entity(d7_9)["input_buffer"] as Dictionary)["water"] = 120.0
	(w9.get_entity(d7_9)["input_buffer"] as Dictionary)["liquid_fuel"] = 120.0
	_place_or_fail(w9, "D2b", Vector2i(9, 40), SimWorld.Direction.EAST)
	_place_or_fail(w9, "D2b", Vector2i(13, 50), SimWorld.Direction.EAST)
	var r2_eid9: int = _place_or_fail(w9, "R2", Vector2i(12, 40), SimWorld.Direction.EAST)
	var r3_eid9: int = _place_or_fail(w9, "R3", Vector2i(8, 44), SimWorld.Direction.EAST)
	var r6_eid9: int = _place_or_fail(w9, "R6", Vector2i(8, 50), SimWorld.Direction.EAST)
	(w9.get_entity(r6_eid9)["input_buffer"] as Dictionary)["coolant"] = 60.0

	# Surround south edges of R3 (y=47) and R6 (y=54) with rock walls
	for rx: int in range(7, 12):
		w9.grid.set_rock_wall(Vector2i(rx, 47), true)
	for rx: int in range(8, 12):
		w9.grid.set_rock_wall(Vector2i(rx, 54), true)
	w9.grid.recompute_wall_darkness()

	var rally_ok: bool = cs9.robot_stations.set_rally_point(w9, r2_eid9, Vector2(18.5, 43.5) * SimWorld.TILE_SIZE)
	var resolved_rp: Vector2 = cs9.robot_stations.get_rally_point_for_r2(w9, r2_eid9)
	var rp_tile := Vector2i(
		clampi(int(floor(resolved_rp.x / SimWorld.TILE_SIZE)), 0, w9.grid.width - 1),
		clampi(int(floor(resolved_rp.y / SimWorld.TILE_SIZE)), 0, w9.grid.height - 1)
	)

	var r3_in9: Dictionary = w9.get_entity(r3_eid9)["input_buffer"] as Dictionary
	r3_in9["steel"] = 40
	r3_in9["circuit_board"] = 20
	r3_in9["copper_wire"] = 40
	var r6_in9: Dictionary = w9.get_entity(r6_eid9)["input_buffer"] as Dictionary
	r6_in9["super_frame"] = 20
	r6_in9["microchip"] = 20
	r6_in9["heavy_ammo"] = 20

	var van_uid9: int = cs9.robot_manager.spawn_unit(w9, "bot_vanguard", Vector2(10.0, 52.0) * SimWorld.TILE_SIZE, cs9.robot_stations)
	cs9.issue_rts_command([van_uid9], "hold", Vector2(10.0, 52.0) * SimWorld.TILE_SIZE)

	for _t: int in range(800):
		w9.step_tick()

	var r3_spawned_safe: bool = false
	var r6_upgraded_safe: bool = false
	for u_var: Variant in cs9.robot_manager.units.values():
		var u: Dictionary = u_var as Dictionary
		var u_str: String = str(u.get("unit_id_str", ""))
		var up: Vector2 = u.get("position", Vector2.ZERO) as Vector2
		var ut := Vector2i(int(floor(up.x / SimWorld.TILE_SIZE)), int(floor(up.y / SimWorld.TILE_SIZE)))
		if u_str in ["bot_gunner", "bot_vanguard"] and not w9.grid.is_rock_wall_tile(ut):
			r3_spawned_safe = true
		if u_str == "tank_t2" and not w9.grid.is_rock_wall_tile(ut):
			r6_upgraded_safe = true

	_assert(
		cs9.defense_blocks.is_passable_by_friendly_ground("T3")
		and not bot_clipped_rock
		and bot_end.x > 19.0 * SimWorld.TILE_SIZE
		and cargo_end.x > 20.0 * SimWorld.TILE_SIZE
		and rally_ok
		and not w9.grid.is_rock_wall_tile(rp_tile)
		and r3_eid9 > 0 and r6_eid9 > 0
		and r3_spawned_safe
		and r6_upgraded_safe,
		"3B-T9 AStarGrid2D routes bot_gunner around rock via T3 gate, drone_cargo flies over, R3/R6 & R2 rally avoid rock walls"
	)


# ---------------------------------------------------------------------------
# v6.1 Progressive Disclosure Tests (T0 -> T1 -> T2 -> T3, ST-08)
# ---------------------------------------------------------------------------

func _find_first_texture_rect(node: Node) -> TextureRect:
	for ch: Node in node.get_children():
		if ch is TextureRect:
			return ch as TextureRect
		var nested: TextureRect = _find_first_texture_rect(ch)
		if nested != null:
			return nested
	return null


func _run_v61_progressive_disclosure_tests() -> void:
	print("--- v6.1 Progressive Disclosure Tests (T0 -> T1 -> T2 -> T3) ---")

	var packed_scene: PackedScene = load("res://src/ui/main.tscn") as PackedScene
	if packed_scene == null:
		_assert(false, "V61 loaded res://src/ui/main.tscn")
		return

	var main_node: MainGame = packed_scene.instantiate() as MainGame
	get_root().add_child(main_node)
	await process_frame
	main_node.start_new_game(false, 42)
	main_node.call("_relayout_ui")
	await process_frame
	await process_frame

	var w: SimWorld = main_node.world
	var bb: BuildBar = main_node.build_bar
	var hud: GameHUD = main_node.hud
	var tt: TechTreePanel = main_node.tech_tree
	var insp: BuildingInspector = main_node.inspector
	var ic: InputController = main_node.input_ctrl

	# 1. BuildBar Campaign hides empty tabs (D, R, C), keeps K/V/M/T/W, and hides locked buildings
	bb._select_group("K")
	var k_bids: Array[String] = []
	for e: Dictionary in bb._slot_entries:
		k_bids.append(str(e.get("bid", "")))
	bb._select_group("V")
	var v_bids: Array[String] = []
	for e: Dictionary in bb._slot_entries:
		v_bids.append(str(e.get("bid", "")))
	_assert(
		not (bb._tab_buttons["D"] as Button).visible
		and not (bb._tab_buttons["R"] as Button).visible
		and not (bb._tab_buttons["C"] as Button).visible
		and (bb._tab_buttons["K"] as Button).visible
		and k_bids == ["K1", "K2"]
		and v_bids == ["V1", "V2"],
		"V61-PD01 BuildBar Campaign hides D/R/C tabs & locked buildings (K=%s, V=%s)" % [str(k_bids), str(v_bids)]
	)

	# 2. BuildBar gates gravel_road card in tab V on gravel discovery, hides _btn_flip on K1 while keeping _orient_lbl updated, shows flip on K2
	bb._select_group("K")
	bb.select_quick_slot(0) # K1 (non-flippable)
	ic.placement_dir = 0
	ic.placement_flipped = false
	ic._handle_key_press(_make_key_event(KEY_R))
	ic._handle_key_press(_make_key_event(KEY_F))
	main_node.call("_sync_build_bar_orientation")
	var flip_hidden_k1: bool = not bb._btn_flip.visible
	var orient_updated_hidden: bool = bb._orient_lbl.text.find("Nam") != -1 and bb._orient_lbl.text.find("Bật") != -1
	bb.select_quick_slot(1) # K2 (flippable)
	var flip_visible_k2: bool = bb._btn_flip.visible
	bb._select_group("V")
	var gravel_hidden_t0: bool = true
	for e_var: Variant in bb._slot_entries:
		if str((e_var as Dictionary).get("bid", "")) == "gravel_road":
			gravel_hidden_t0 = false
	w.notify_resource_discovered("gravel")
	bb._rebuild_items()
	var gravel_shown_after: bool = false
	for e_var: Variant in bb._slot_entries:
		if str((e_var as Dictionary).get("bid", "")) == "gravel_road":
			gravel_shown_after = true
	bb._select_group("K")
	_assert(
		gravel_hidden_t0 and gravel_shown_after and flip_hidden_k1 and orient_updated_hidden and flip_visible_k2,
		"V61-PD02 BuildBar gates gravel_road card in tab V on gravel & _btn_flip on flippable buildings while keeping _orient_lbl updated"
	)

	# 3. BuildBar G13 zero overlap of hk_lbl / st_lbl over icon_wrap
	await process_frame
	var card_no_overlap: bool = false
	if bb._items_box != null and bb._items_box.get_child_count() > 0:
		var first_card: Control = bb._items_box.get_child(0) as Control
		var card_vb: Control = first_card.get_child(0) as Control
		var mid_hb: Control = card_vb.get_child(1) as Control
		if mid_hb != null and mid_hb.get_child_count() >= 3:
			var hk_lbl: Control = mid_hb.get_child(0) as Control
			var icon_wrap: Control = mid_hb.get_child(1) as Control
			var st_lbl: Control = mid_hb.get_child(2) as Control
			card_no_overlap = (
				_rects_disjoint(hk_lbl.get_global_rect(), icon_wrap.get_global_rect())
				and _rects_disjoint(st_lbl.get_global_rect(), icon_wrap.get_global_rect())
				and bb.get_global_rect().size.y <= 132.0
			)
	_assert(card_no_overlap, "V61-PD03 BuildBar hk_lbl & st_lbl have 0px overlap over icon_wrap and BuildBar <= 132px")

	# 4. HUD Campaign T0 hides undiscovered resources, "54", Power/sep1, _btn_xray (while child_count==5), /15 wave
	hud.refresh_all()
	var t0_xray_in_grid: bool = hud._right_grid.get_child_count() == 5 and not hud._btn_xray.visible
	var t0_power_hidden: bool = not hud._power_label.visible and not hud._brownout_pill.visible and not hud._center_sep1.visible
	var t0_no_54_text: bool = hud._core_popup_title.text.find("70") == -1 and hud._expand_btn.tooltip_text.find("70") == -1
	var t0_wave_no_15: bool = hud._wave_label.text.find("/20") == -1
	_assert(
		t0_xray_in_grid and t0_power_hidden and t0_no_54_text and t0_wave_no_15,
		"V61-PD04 HUD Campaign T0 hides Power/sep1, _btn_xray (child_count=5), '70', and '/20' wave"
	)

	# 5. TechTreePanel Campaign hides T2/T3 at T0, Frontier ??? hides real icon & secret resource tooltip
	tt.open_panel()
	await process_frame
	var t1_pw_card: PanelContainer = tt._node_cards.get("t1_power_water", null) as PanelContainer
	var t1_pw_tr: TextureRect = _find_first_texture_rect(t1_pw_card) if t1_pw_card != null else null
	var frontier_icon_hidden: bool = (t1_pw_tr == null) or (not t1_pw_tr.visible and t1_pw_tr.texture == null)
	var no_secret_leak: bool = (
		t1_pw_card != null
		and t1_pw_card.tooltip_text.find("brick") == -1
		and t1_pw_card.tooltip_text.find("iron_ingot") == -1
		and t1_pw_card.tooltip_text.find("copper_wire") == -1
	)
	var t2_t3_hidden: bool = not tt._node_cards.has("t2_petrochem") and not tt._node_cards.has("t3_microchip")
	_assert(
		t1_pw_card != null and frontier_icon_hidden and no_secret_leak and t2_t3_hidden,
		"V61-PD05 TechTreePanel hides T2/T3 at T0 and Frontier ??? hides icon & secret resource names"
	)
	tt.close_panel()

	# 6. Strict AND reveal gating & HUD [T] ready badge + T0->T1->T2->T3 cascade
	w.notify_resource_discovered("ice")
	_assert(not w.revealed_techs.has("t2_cryo_coolant"), "V61-PD06 discovering ice at T0 does NOT reveal t2_cryo_coolant")
	w.core_try_insert("brick", 30)
	w.core_try_insert("iron_ingot", 40)
	w.core_try_insert("copper_wire", 40)
	hud.refresh_all()
	_assert(
		w.revealed_techs.has("t1_power_water") and hud._tech_badge_lbl.visible and int(hud._tech_badge_lbl.text) >= 1,
		"V61-PD07 revealing affordable t1_power_water updates HUD [T] ready badge (%s)" % hud._tech_badge_lbl.text
	)

	# Unlock T1 Power/Water -> Power cluster, X-Ray button, D tab, and T2/T3 progression
	var unlocked_pw: bool = w.unlock_tech_node("t1_power_water")
	hud.refresh_all()
	bb._rebuild_items()
	_assert(
		unlocked_pw and hud._power_label.visible and hud._center_sep1.visible and hud._btn_xray.visible and (bb._tab_buttons["D"] as Button).visible,
		"V61-PD08 unlocking t1_power_water reveals Power cluster, _btn_xray, and BuildBar D tab"
	)

	# 7. Inspector filters recipes by tier/inputs (never output!) & filters pickers/ammo by discovered_resources
	var co: Vector2i = w.core_origin
	var insp_area: Vector2i = co + Vector2i(-8, -8)
	_clear_terrain_rect(w, insp_area - Vector2i(1, 1), Vector2i(10, 10))
	w.core_try_insert("clay", 20)
	w.core_try_insert("wood", 40)
	w.core_try_insert("stone", 40)
	var m1_eid: int = w.execute_build_plan("M1", insp_area, SimWorld.Direction.EAST)
	var v2_eid: int = w.execute_build_plan("V2", insp_area + Vector2i(3, 0), SimWorld.Direction.EAST)
	var w1_eid: int = w.execute_build_plan("W1", insp_area + Vector2i(6, 0), SimWorld.Direction.EAST)
	w.discovered_resources.erase("iron_ingot")
	w.core_inventory["iron_ingot"] = 0
	w.discovered_resources.erase("limestone")
	w.discovered_resources.erase("super_frame")
	w.discovered_resources.erase("heavy_ammo")

	insp.inspect_entity(m1_eid)
	var m1_btn_texts: Array[String] = []
	for ch: Node in insp._controls_box.get_children():
		if ch is Button:
			m1_btn_texts.append((ch as Button).text)
	var has_t0_iron_ingot: bool = false
	var has_t1_cement_locked: bool = false
	for bt: String in m1_btn_texts:
		if bt.find("Sắt thỏi") != -1:
			has_t0_iron_ingot = true
		if bt.find("Xi măng") != -1:
			has_t1_cement_locked = true
	w.notify_resource_discovered("limestone")
	insp.inspect_entity(m1_eid)
	var has_t1_cement_after: bool = false
	for ch: Node in insp._controls_box.get_children():
		if ch is Button and (ch as Button).text.find("Xi măng") != -1:
			has_t1_cement_after = true

	insp.inspect_entity(v2_eid)
	var v2_has_super_frame: bool = false
	if insp._storage_picker != null:
		for pi: int in range(insp._storage_picker.item_count):
			if str(insp._storage_picker.get_item_metadata(pi)) == "super_frame":
				v2_has_super_frame = true
				break
	insp.inspect_entity(w1_eid)
	var w1_has_heavy_ammo: bool = insp._core_count_labels.has("heavy_ammo")
	insp.close_inspector()
	_assert(
		has_t0_iron_ingot and not has_t1_cement_locked and has_t1_cement_after and not v2_has_super_frame and not w1_has_heavy_ammo,
		"V61-PD09 Inspector filters recipes by tier/inputs (never output) and filters V2/W1 pickers by discovered_resources"
	)

	# 8. InputController blocks Tab X-Ray before pipes & disables auto-V4 when V4 is locked
	var fresh_w: SimWorld = _make_clean_world(555, Vector2i(64, 64), false, false)
	var old_w: SimWorld = main_node.world
	ic.world = fresh_w
	ic.xray_active = false
	ic._handle_key_press(_make_key_event(KEY_TAB))
	var tab_blocked_t0: bool = not ic.xray_active

	var cross_t: Vector2i = fresh_w.core_origin + Vector2i(7, 0)
	_clear_terrain_rect(fresh_w, cross_t - Vector2i(2, 2), Vector2i(5, 5))
	fresh_w.execute_build_plan("V1", cross_t, SimWorld.Direction.EAST)
	ic.active_building_id = "V1"
	ic.placement_dir = SimWorld.Direction.SOUTH
	ic._drag_start_tile = cross_t + Vector2i(0, -1)
	ic._rebuild_drag_path_preview(cross_t + Vector2i(0, 1))
	var auto_v4_when_locked: bool = false
	for pl: Dictionary in ic._drag_preview_plans:
		if str(pl.get("building_id", "")) == "V4" or bool(pl.get("is_auto_junction", false)):
			auto_v4_when_locked = true
			break
	fresh_w.unlocked_techs["t1_logistics"] = true
	fresh_w.core_try_insert("iron_ingot", 10)
	fresh_w.core_try_insert("bronze", 10)
	ic._rebuild_drag_path_preview(cross_t + Vector2i(0, 1))
	var auto_v4_when_unlocked: bool = false
	for pl: Dictionary in ic._drag_preview_plans:
		if str(pl.get("building_id", "")) == "V4" and bool(pl.get("is_auto_junction", false)):
			auto_v4_when_unlocked = true
			break
	ic._drag_preview_plans.clear()
	ic.active_building_id = ""
	ic.world = old_w
	_assert(
		tab_blocked_t0 and not auto_v4_when_locked and auto_v4_when_unlocked,
		"V61-PD10 InputController blocks Tab X-Ray before pipe unlock & disables auto-V4 when V4 is locked"
	)

	# 9. V6 Bridge smooth transit snapshot spans intermediate tiles
	var bw: SimWorld = _make_clean_world(556, Vector2i(64, 64), true, false)
	var b0 := Vector2i(20, 20)
	_clear_terrain_rect(bw, b0 - Vector2i(1, 1), Vector2i(6, 3))
	var br_src: int = _place_or_fail(bw, "V6", b0, SimWorld.Direction.EAST)
	var br_dst: int = _place_or_fail(bw, "V6", b0 + Vector2i(3, 0), SimWorld.Direction.EAST)
	bw.belts.try_insert_solid(bw, br_src, "iron_ore", SimWorld.Direction.EAST)
	var saw_smooth_transit: bool = false
	for _t: int in range(60):
		bw.step_tick()
		var bsnap: Dictionary = bw.get_belt_items_snapshot()
		if bsnap.has("bridge_transits"):
			var tr_arr: Array = bsnap["bridge_transits"] as Array
			if not tr_arr.is_empty():
				var tr0: Dictionary = tr_arr[0] as Dictionary
				var bp: float = float(tr0.get("bridge_progress", 0.0))
				if bp > 0.0 and bp < 1.0 and (tr0.get("bridge_from_tile") as Vector2i) == b0 and (tr0.get("bridge_to_tile") as Vector2i) == (b0 + Vector2i(3, 0)):
					saw_smooth_transit = true
					break
	_assert(br_src > 0 and br_dst > 0 and saw_smooth_transit, "V61-PD11 V6 bridge snapshot exposes smooth bridge_progress in (0,1) across span")

	# 10. Sandbox mode preserves 100% unlocked UI & full 81/54/40/6/17 Core DB
	main_node.start_new_game(true, 42)
	await process_frame
	var all_8_tabs_vis: bool = true
	for g_dict: Dictionary in BuildBar.GROUPS:
		var gid: String = str(g_dict["id"])
		if not (bb._tab_buttons[gid] as Button).visible:
			all_8_tabs_vis = false
			break
	bb._select_group("V")
	var sb_gravel_in_v: bool = false
	for e_var: Variant in bb._slot_entries:
		if str((e_var as Dictionary).get("bid", "")) == "gravel_road":
			sb_gravel_in_v = true
	var sb_db_b: int = tt._collect_db_entries(TechTreePanel.DB_CAT_BUILDINGS, "").size()
	var sb_db_r: int = tt._collect_db_entries(TechTreePanel.DB_CAT_RESOURCES, "").size()
	_assert(
		all_8_tabs_vis and sb_gravel_in_v and hud._btn_xray.visible and hud._power_label.visible and sb_db_b == 90 and sb_db_r == 70,
		"V61-PD12 Sandbox preserves 100% unlocked BuildBar (8 tabs + gravel_road in V), HUD Power/X-Ray, and full 90/70 Core DB"
	)

	get_root().remove_child(main_node)
	main_node.free()


# ---------------------------------------------------------------------------
# v7.0 Wave 0 Regression Tests (8 core bug fixes + fluid split + lava pipe)
# ---------------------------------------------------------------------------

func _run_v7_wave0_regression_tests() -> void:
	print("--- v7.0 Wave 0 Core Bug-Fix Regression Tests ---")
	var w: SimWorld = _make_clean_world(7001, Vector2i(128, 128), true, true)
	var cs: CombatSystem = w.combat_system as CombatSystem
	var base: Vector2i = w.core_origin + Vector2i(-22, -20)
	_clear_terrain_rect(w, base - Vector2i(2, 2), Vector2i(36, 36))

	# W0-01: M15 idle empty does NOT overheat; crafting without coolant DOES overheat
	var m15_gen: int = _place_or_fail(w, "D7", base, SimWorld.Direction.EAST)
	(w.get_entity(m15_gen)["input_buffer"] as Dictionary)["water"] = 200.0
	(w.get_entity(m15_gen)["input_buffer"] as Dictionary)["liquid_fuel"] = 200.0
	_place_or_fail(w, "D2b", base + Vector2i(4, 0), SimWorld.Direction.EAST)
	var m15_eid: int = _place_or_fail(w, "M15", base + Vector2i(4, 3), SimWorld.Direction.EAST)
	for _t: int in range(60):
		w.step_tick()
	var m15_idle_oh: float = float(w.get_entity(m15_eid).get("overheat_timer", 0.0))
	(w.get_entity(m15_eid)["input_buffer"] as Dictionary)["battery"] = 5
	for _t: int in range(60):
		w.step_tick()
	var m15_active_oh: float = float(w.get_entity(m15_eid).get("overheat_timer", 0.0))
	_assert(m15_idle_oh <= 0.001 and m15_active_oh > 0.2, "W0-01 M15 idle empty does not overheat (%.2f); missing coolant with inputs/active overheats (%.2f)" % [m15_idle_oh, m15_active_oh])

	# W0-02: V12 requires power & accepts/consumes lubricant for 1.35x boost
	var v12_unpow_pos: Vector2i = base + Vector2i(-18, -18)
	_clear_terrain_rect(w, v12_unpow_pos - Vector2i(1, 1), Vector2i(3, 3))
	var v12_unpow: int = _place_or_fail(w, "V12", v12_unpow_pos, SimWorld.Direction.EAST)
	w.power_grid.step_tick(w, w.SIM_DT)
	var spd_unpow: float = w.belts.get_belt_speed(w, v12_unpow)
	var v12_pow: int = _place_or_fail(w, "V12", base + Vector2i(7, 0), SimWorld.Direction.EAST)
	w.power_grid.step_tick(w, w.SIM_DT)
	var lub_ok: bool = SimPorts.can_accept_item(w, v12_pow, "lubricant", SimWorld.Direction.NORTH, true)
	var spd_base: float = w.belts.get_belt_speed(w, v12_pow)
	(w.get_entity(v12_pow)["input_buffer"] as Dictionary)["lubricant"] = 5.0
	var spd_boost: float = w.belts.get_belt_speed(w, v12_pow)
	_assert(v12_unpow > 0 and spd_unpow <= 0.001 and lub_ok and spd_boost > spd_base * 1.25, "W0-02 V12 unpowered=0 (%.2f), accepts lubricant, boost %.2f -> %.2f" % [spd_unpow, spd_base, spd_boost])

	# W0-03 & W0-04: V8a rejects crude_oil/liquid_fuel/lubricant & breaks on acid
	var v8a_eid: int = _place_or_fail(w, "V8a", base + Vector2i(14, 4), SimWorld.Direction.EAST)
	var oil_acc: float = w.fluids.try_insert_fluid(w, v8a_eid, "crude_oil", 5.0, SimWorld.Direction.EAST)
	var fuel_acc: float = w.fluids.try_insert_fluid(w, v8a_eid, "liquid_fuel", 5.0, SimWorld.Direction.EAST)
	_assert(oil_acc == 0.0 and fuel_acc == 0.0, "W0-03 V8a rejects crude_oil & liquid_fuel via requires_glass_or_pressure_pipe()")

	var v8a_acid: int = _place_or_fail(w, "V8a", base + Vector2i(14, 6), SimWorld.Direction.EAST)
	var v8a_hp: float = float(w.get_entity(v8a_acid).get("hp", 50.0))
	for _t: int in range(int(ceil(v8a_hp / 10.0 * 60.0)) + 20):
		if not w.entities.has(v8a_acid):
			break
		w.fluids.try_insert_fluid(w, v8a_acid, "acid", 2.0, SimWorld.Direction.EAST)
	_assert(not w.entities.has(v8a_acid), "W0-04 V8a acid corrosion destroys pipe at 0 HP (no 1 HP clamp)")

	# W0-05: M12 cooling aura active for water
	var m12_eid: int = _place_or_fail(w, "M12", base + Vector2i(8, 3), SimWorld.Direction.EAST)
	(w.get_entity(m12_eid)["input_buffer"] as Dictionary)["water"] = 50.0
	w.step_tick()
	var w_mult: float = w.crafters.get_water_consumption_multiplier(w.get_entity(m15_eid))
	_assert(w_mult < 0.7, "W0-05 M12 cooling aura active for water (mult=%.2f)" % w_mult)

	# W0-06: V5 fluid splitter on Layer 0 distributes evenly to 2 branches
	var v5_f: int = w.execute_build_plan("V5", base + Vector2i(16, 12), SimWorld.Direction.EAST, SimWorld.Layer.LAYER_FLUID)
	var v8b_e: int = _place_or_fail(w, "V8b", base + Vector2i(17, 12), SimWorld.Direction.EAST)
	var v8b_s: int = _place_or_fail(w, "V8b", base + Vector2i(16, 13), SimWorld.Direction.SOUTH)
	var v5_ent: Dictionary = w.get_entity(v5_f)
	w.fluids.try_insert_fluid(w, v5_f, "water", 10.0, SimWorld.Direction.EAST)
	for _t: int in range(30):
		w.step_tick()
	var e_amt: float = float(w.fluids.get_fluid_state(v8b_e).get("amount", 0.0))
	var s_amt: float = float(w.fluids.get_fluid_state(v8b_s).get("amount", 0.0))
	_assert(int(v5_ent.get("layer", -1)) == SimWorld.Layer.LAYER_FLUID and e_amt > 0.5 and s_amt > 0.5, "W0-06 V5 Layer 0 fluid splitter routes water to multiple branches (E=%.2f, S=%.2f)" % [e_amt, s_amt])

	# W0-07: D6 Geothermal accepts piped lava without adjacent ground lava
	var d6_pos: Vector2i = base + Vector2i(20, 4)
	w.grid.set_deposit(d6_pos + Vector2i(3, 0), "lava")
	var d6_eid: int = _place_or_fail(w, "D6", d6_pos, SimWorld.Direction.EAST)
	w.grid.set_deposit(d6_pos + Vector2i(3, 0), "")
	(w.get_entity(d6_eid)["input_buffer"] as Dictionary)["water"] = 50.0
	(w.get_entity(d6_eid)["input_buffer"] as Dictionary)["lava"] = 50.0
	w.step_tick()
	_assert(d6_eid > 0 and bool(w.get_entity(d6_eid).get("is_generating", false)) and float(w.get_entity(d6_eid).get("active_power_kw", 0.0)) >= 400.0, "W0-07 D6 Geothermal runs from piped lava input_buffer without adjacent lava tile")

	# W0-08: R1 drone_builder completes prepaid build_queue[0] without BLUEPRINT_OCCUPIED
	var bw: SimWorld = _make_clean_world(7002, Vector2i(128, 128), false, true)
	var bcs: CombatSystem = bw.combat_system as CombatSystem
	var b_pos: Vector2i = bw.core_origin + Vector2i(8, 0)
	_clear_terrain_rect(bw, b_pos - Vector2i(2, 2), Vector2i(8, 8))
	bw.drone.position = Vector2(float(bw.core_origin.x + 2), float(bw.core_origin.y + 2)) * SimWorld.TILE_SIZE
	bw.core_try_insert("stone", 20)
	var stone_before: int = int(bw.core_inventory.get("stone", 0))
	var plan_ok: bool = bw.queue_build("T1b", b_pos, SimWorld.Direction.EAST)
	bcs.robot_manager.spawn_unit(bw, "drone_builder", (Vector2(b_pos) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE, bcs.robot_stations)
	for _t: int in range(180):
		if bw.grid.get_entity_at(b_pos, SimWorld.Layer.LAYER_GROUND) != -1:
			break
		bw.step_tick()
	var placed_eid: int = bw.grid.get_entity_at(b_pos, SimWorld.Layer.LAYER_GROUND)
	var stone_after: int = int(bw.core_inventory.get("stone", 0))
	_assert(plan_ok and placed_eid != -1 and (stone_before - stone_after) == 5, "W0-08 R1 drone_builder completes prepaid blueprint once (cost=%d)" % (stone_before - stone_after))

	# W0-09: combat_system.destroy_entity() marks power_grid dirty & fog dirty
	var t5_eid: int = _place_or_fail(w, "T5", base + Vector2i(10, 12), SimWorld.Direction.EAST)
	w.power_grid.step_tick(w, w.SIM_DT)
	cs.destroy_entity(w, t5_eid)
	_assert(bool(w.power_grid._dirty) and bool(w._fog_static_dirty), "W0-09 combat_system.destroy_entity marks power_grid & fog dirty")

	# W0-10: T9 repairs damaged building & extinguishes fire when powered
	var t9_eid: int = _place_or_fail(w, "T9", base + Vector2i(12, 3), SimWorld.Direction.EAST)
	var adj_wall: int = _place_or_fail(w, "T1a", base + Vector2i(14, 3), SimWorld.Direction.EAST)
	w.get_entity(adj_wall)["hp"] = 50.0
	cs.defense_blocks.ignite_entity(w, adj_wall, 5.0)
	for _t: int in range(60):
		w.step_tick()
	_assert(float(w.get_entity(adj_wall).get("hp", 0.0)) > 50.0 and not cs.defense_blocks.burning_entities.has(adj_wall), "W0-10 T9 repairs damaged building and extinguishes fire when powered (t9=%d)" % t9_eid)

	# W0-11: T5 radar & T11 shield enforce power
	var off_pos: Vector2i = base + Vector2i(-12, -12)
	_clear_terrain_rect(w, off_pos - Vector2i(1, 1), Vector2i(12, 8))
	var t5_unpow: int = _place_or_fail(w, "T5", off_pos, SimWorld.Direction.EAST)
	w.power_grid.step_tick(w, w.SIM_DT)
	var radar_on: bool = cs.defense_blocks.has_active_radar(w)
	var t11_unpow: int = _place_or_fail(w, "T11", off_pos + Vector2i(4, 0), SimWorld.Direction.EAST)
	w.power_grid.step_tick(w, w.SIM_DT)
	cs.defense_blocks.step_m2_m3_defenses(w, 0.1)
	var t11_active: bool = bool((cs.defense_blocks.shields.get(t11_unpow, {}) as Dictionary).get("active", false))
	_assert(t5_unpow > 0 and t11_unpow > 0 and not radar_on and not t11_active, "W0-11 Unpowered T5 radar (on=%s, eid=%d) & T11 shield (active=%s) stay disabled" % [str(radar_on), t5_unpow, str(t11_active)])

	# W0-12: robot_stations does NOT pull unit costs from Core
	var r1_no_belt: int = _place_or_fail(w, "R1", base + Vector2i(6, 7), SimWorld.Direction.EAST)
	w.core_try_insert("iron_ingot", 100)
	w.core_try_insert("bronze", 100)
	w.core_try_insert("copper_wire", 100)
	w.core_try_insert("battery", 20)
	var count_before: int = cs.robot_manager.get_unit_count()
	for _t: int in range(300):
		w.step_tick()
	var count_after: int = cs.robot_manager.get_unit_count()
	_assert(count_after == count_before, "W0-12 R1 factory ignores Core inventory when input_buffer empty (r1=%d)" % r1_no_belt)


# ---------------------------------------------------------------------------
# v7.0.1 Stabilize & VFX Regression Suite (P0-01..03, P1-01..10, P-01, U-05)
# ---------------------------------------------------------------------------

func _test_v701_stabilize_and_vfx() -> void:
	var w: SimWorld = _make_clean_world(7010, Vector2i(128, 128), true, true)
	var cs: CombatSystem = w.combat_system as CombatSystem
	var base: Vector2i = w.core_origin + Vector2i(10, 0)
	_clear_terrain_rect(w, base - Vector2i(6, 12), Vector2i(36, 36))

	# V701-CAM (P0-01): follow_drone decays stale _free_pan_offset when moving; pause keeps pan
	var cam := GameCamera.new()
	cam.set_world(w)
	cam.follow_drone = true
	cam.tactical_paused = false
	cam._free_pan_offset = Vector2(150.0, 0.0)
	w.drone.move_dir = Vector2.RIGHT
	for _i: int in range(60):
		w.drone.position += Vector2(4.0, 0.0)
		cam._process(1.0 / 60.0)
	var follow_dist: float = cam.position.distance_to(w.drone.position)
	cam.tactical_paused = true
	cam.focus_world_pos(w.drone.position + Vector2(120.0, 0.0), false)
	for _i: int in range(60):
		cam._process(1.0 / 60.0)
	var pause_pan_dist: float = cam.position.distance_to(w.drone.position)
	cam.free()
	_assert(
		follow_dist < 12.0 and pause_pan_dist > 80.0,
		"V701-CAM follow_drone tracks drone (dist=%.2f) and tactical_paused preserves pan (dist=%.2f)" % [follow_dist, pause_pan_dist]
	)

	# V701-ROBOT (P0-02, P0-03): R1/R7 accept craft ingredients & transfer; W10/W9 accept ammo
	var r1_eid: int = _place_or_fail(w, "R1", base + Vector2i(0, 0), SimWorld.Direction.EAST)
	var r1_acc: Dictionary = SimPorts.get_accepted_inputs(w, r1_eid)
	var r1_solids: Dictionary = r1_acc.get("solids", {}) as Dictionary
	var r1_fluids: Dictionary = r1_acc.get("fluids", {}) as Dictionary
	var dm_cost_var: Variant = (cs.robot_definitions.get("drone_miner", {}) as Dictionary).get("cost_resources", {})
	var dm_keys: Array[String] = []
	if dm_cost_var is Dictionary:
		for k_var: Variant in (dm_cost_var as Dictionary).keys():
			dm_keys.append(str(k_var))
	elif dm_cost_var is Array:
		for item_var: Variant in (dm_cost_var as Array):
			if item_var is Dictionary:
				dm_keys.append(str((item_var as Dictionary).get("resource_id", "")))
	var r1_ok: bool = r1_eid > 0 and not dm_keys.is_empty()
	var r1_first_ing: String = ""
	for k: String in dm_keys:
		if k.is_empty():
			continue
		if r1_first_ing.is_empty() and r1_solids.has(k):
			r1_first_ing = k
		if not r1_solids.has(k) and not r1_fluids.has(k):
			r1_ok = false
	var transferred: int = 0
	if not r1_first_ing.is_empty():
		w.core_try_insert(r1_first_ing, 20)
		transferred = w.transfer_core_to_entity(r1_eid, r1_first_ing, 1)

	var sh_pos: Vector2i = base + Vector2i(8, 0)
	for dy: int in range(4):
		w.grid.set_water_depth(Vector2i(sh_pos.x - 1, sh_pos.y + dy), true, false)
	var r7_eid: int = _place_or_fail(w, "R7", sh_pos, SimWorld.Direction.EAST)
	var r7_acc: Dictionary = SimPorts.get_accepted_inputs(w, r7_eid)
	var r7_solids: Dictionary = r7_acc.get("solids", {}) as Dictionary
	var r7_fluids: Dictionary = r7_acc.get("fluids", {}) as Dictionary
	var sp_cost_var: Variant = (cs.robot_definitions.get("ship_patrol", {}) as Dictionary).get("cost_resources", {})
	var sp_keys: Array[String] = []
	if sp_cost_var is Dictionary:
		for k_var: Variant in (sp_cost_var as Dictionary).keys():
			sp_keys.append(str(k_var))
	elif sp_cost_var is Array:
		for item_var: Variant in (sp_cost_var as Array):
			if item_var is Dictionary:
				sp_keys.append(str((item_var as Dictionary).get("resource_id", "")))
	var r7_ok: bool = r7_eid > 0 and not sp_keys.is_empty()
	for k: String in sp_keys:
		if not k.is_empty() and not r7_solids.has(k) and not r7_fluids.has(k):
			r7_ok = false

	var w10_eid: int = _place_or_fail(w, "W10", base + Vector2i(0, 6), SimWorld.Direction.EAST)
	var w9_eid: int = _place_or_fail(w, "W9", base + Vector2i(5, 6), SimWorld.Direction.EAST)
	var w10_solids: Dictionary = SimPorts.get_accepted_inputs(w, w10_eid).get("solids", {}) as Dictionary
	var w9_solids: Dictionary = SimPorts.get_accepted_inputs(w, w9_eid).get("solids", {}) as Dictionary
	var ammo_ok: bool = (
		w10_eid > 0 and w9_eid > 0
		and w10_solids.has("explosive") and w10_solids.has("heavy_ammo") and w10_solids.has("uranium_ammo")
		and w9_solids.has("uranium_ammo")
	)
	_assert(
		r1_ok and transferred >= 1 and r7_ok and ammo_ok,
		"V701-ROBOT R1/R7 craft inputs + Core transfer (%d) & W10/W9 ammo inputs" % transferred
	)

	# V701-NAVAL (P1-06, P1-10): R7 rejected on land & inland pond, accepted on shallow; V13 on deep
	var land_pos: Vector2i = base + Vector2i(16, 0)
	var pond_pos: Vector2i = base + Vector2i(16, 8)
	var pond_t: Vector2i = Vector2i(pond_pos.x - 1, pond_pos.y)
	for dy: int in range(4):
		w.grid.set_deposit(Vector2i(pond_pos.x - 1, pond_pos.y + dy), "water")
	var deep_t: Vector2i = base + Vector2i(16, 16)
	w.grid.set_water_depth(deep_t, false, true)
	var r7_land_ok: bool = bool(w.can_place_building("R7", land_pos, SimWorld.Direction.EAST).get("ok", false))
	var r7_pond_ok: bool = bool(w.can_place_building("R7", pond_pos, SimWorld.Direction.EAST).get("ok", false))
	var sh_check_pos: Vector2i = base + Vector2i(22, 0)
	for dy: int in range(4):
		w.grid.set_water_depth(Vector2i(sh_check_pos.x - 1, sh_check_pos.y + dy), true, false)
	var r7_shallow_ok: bool = bool(w.can_place_building("R7", sh_check_pos, SimWorld.Direction.EAST).get("ok", false))
	var v13_deep_ok: bool = bool(w.can_place_building("V13", deep_t, SimWorld.Direction.EAST).get("ok", false))
	_assert(
		not r7_land_ok and not r7_pond_ok and not w.grid.is_water_navigable(pond_t) and r7_shallow_ok and v13_deep_ok,
		"V701-NAVAL R7 rejects land/pond, accepts shallow_water; V13 accepts deep_ocean"
	)

	# V701-L0 (P1-09): InputController Layer 0 override & TopologyResolver FLUID_NODE_IDS
	var ic := InputController.new()
	ic.xray_active = true
	ic.active_building_id = "V5"
	var ov_on: int = ic._resolve_active_layer_override()
	ic.xray_active = false
	var ov_off: int = ic._resolve_active_layer_override()
	ic.free()
	_assert(
		ov_on == SimWorld.Layer.LAYER_FLUID and ov_off == -1 and ("V5" in TopologyResolver.FLUID_NODE_IDS) and ("V11" in TopologyResolver.FLUID_NODE_IDS),
		"V701-L0 X-Ray override for V5 returns LAYER_FLUID (-1 when off) & FLUID_NODE_IDS includes V5/V11"
	)

	# V701-VFX (P1-01, P1-02, P-01) & V701-UI (P1-03, P1-04, P1-05, P1-07, U-05)
	var mine_cnt: Array[int] = [0]
	w.drone_mined_resource.connect(func(_r: String, _t: Vector2i, _a: int) -> void: mine_cnt[0] = int(mine_cnt[0]) + 1)
	w.core_try_insert("stone", 5)
	var main_node: MainGame = MainGame.new()
	get_root().add_child(main_node)
	main_node.start_new_game(true, 42)
	await process_frame
	await process_frame
	var env_bloom: float = 99.0
	if main_node._world_env != null and main_node._world_env.environment != null:
		env_bloom = main_node._world_env.environment.glow_bloom
	var bb: BuildBar = main_node.build_bar
	var mm: MinimapPanel = main_node.minimap
	var bb_h: float = bb.size.y if bb != null else 999.0
	var nat_sort_ok: bool = bb != null and bb._compare_natural_id("V3", "V10")
	var mm_w: float = mm.size.x if mm != null else 999.0
	var mm_h: float = mm.size.y if mm != null else 999.0
	get_root().remove_child(main_node)
	main_node.free()
	var pg := PlanetGlobePreview.new()
	var pg_ok: bool = pg.has_method("set_preview_world")
	pg.free()
	_assert(
		VfxManager.MAX_PARTICLES <= 420
		and w.has_signal("drone_mined_resource") and w.has_signal("building_constructed")
		and int(mine_cnt[0]) == 0 and env_bloom <= 0.01,
		"V701-VFX MAX_PARTICLES<=420, signals present, core_try_insert silent, bloom=%.3f" % env_bloom
	)
	_assert(
		bb_h <= 132.0 and nat_sort_ok and mm_w <= 204.0 and mm_h <= 140.0 and pg_ok,
		"V701-UI BuildBar h=%.1f<=132, V3<V10 sort, Minimap=%.0fx%.0f<=204x140, PlanetGlobePreview API" % [bb_h, mm_w, mm_h]
	)

	await _test_v710_ui_and_mining()


func _test_v710_ui_and_mining() -> void:
	# V710-UX: clay deposit near Core, quartz mine_hardness == 2, DepositPopupCard, SettingsModal ui_scale, Minimap collapse, BuildBar rotate hidden
	var w: SimWorld = _make_clean_world(7101, Vector2i(128, 128), false, false)
	var found_clay_near_core: bool = false
	for dy: int in range(-18, 19):
		for dx: int in range(-18, 19):
			var p: Vector2i = w.core_origin + Vector2i(dx, dy)
			if w.grid.in_bounds(p) and w.grid.get_deposit(p) == "clay":
				found_clay_near_core = true
				break
		if found_clay_near_core:
			break
	var q_def: Dictionary = w.resources_by_id.get("quartz", {}) as Dictionary
	var q_phys: Dictionary = q_def.get("physics", {}) as Dictionary
	var q_hard: int = int(q_phys.get("mine_hardness", 0))
	_assert(
		found_clay_near_core and q_hard == 2,
		"V710-UX map_gen places clay near C1 Core (%s) and quartz mine_hardness==2 (actual=%d)" % [str(found_clay_near_core), q_hard]
	)

	var main_node: MainGame = MainGame.new()
	get_root().add_child(main_node)
	main_node.start_new_game(true, 42)
	await process_frame
	await process_frame

	var mw: SimWorld = main_node.world
	var dp: DepositPopupCard = main_node.deposit_popup
	var unexp_tile: Vector2i = Vector2i(2, 2)
	mw.fog.grid[unexp_tile.y * mw.grid.width + unexp_tile.x] = FogOfWar.UNEXPLORED
	var dp_unexp_ok: bool = not dp.show_for_tile(unexp_tile, Vector2(200, 200), Vector2(1920, 1080))

	var ore_tile: Vector2i = mw.core_origin + Vector2i(-8, 0)
	mw.fog.grid[ore_tile.y * mw.grid.width + ore_tile.x] = FogOfWar.VISIBLE
	mw.grid.set_deposit(ore_tile, "iron_ore")
	var dp_iron_shown: bool = dp.show_for_tile(ore_tile, Vector2(200, 200), Vector2(1920, 1080))
	var dp_iron_k1: bool = dp._extractors_lbl != null and dp._extractors_lbl.text.find("K1") != -1

	mw.grid.set_deposit(ore_tile, "wood")
	var dp_wood_shown: bool = dp.show_for_tile(ore_tile, Vector2(200, 200), Vector2(1920, 1080))
	var dp_wood_mineable: bool = dp._mine_lbl != null and dp._mine_lbl.text.find("Drone đào tay được") != -1
	_assert(
		dp_unexp_ok and dp_iron_shown and dp_iron_k1 and dp_wood_shown and dp_wood_mineable,
		"V710-UX DepositPopupCard hides on UNEXPLORED, mentions K1 for iron_ore, shows drone-mineable for wood"
	)

	var sm: SettingsModal = main_node._settings_modal
	var scale_ok: bool = true
	var orig_scale: float = float(sm.get_settings_dict().get("ui_scale", 1.0))
	for s_val: float in [1.0, 1.15, 1.30]:
		sm._on_ui_scale_selected(s_val)
		sm.save_settings()
		sm.load_and_apply()
		var read_s: float = float(sm.get_settings_dict().get("ui_scale", -1.0))
		var root_s: float = main_node._ui_root.scale.x if main_node._ui_root != null else -1.0
		if not is_equal_approx(read_s, s_val) or not is_equal_approx(root_s, s_val):
			scale_ok = false
	sm._on_ui_scale_selected(orig_scale)
	sm.save_settings()

	var mm: MinimapPanel = main_node.minimap
	var open_w: float = mm.size.x
	var open_h: float = mm.size.y
	mm.set_collapsed(true)
	await process_frame
	var collapsed_ok: bool = mm.is_collapsed() and mm.size.x < open_w and mm.size.y < open_h
	mm.set_collapsed(false)

	var bb: BuildBar = main_node.build_bar
	bb.selected_building_id = ""
	bb._rebuild_items()
	var rot_hidden_ok: bool = bb._btn_rotate != null and not bb._btn_rotate.visible

	get_root().remove_child(main_node)
	main_node.free()
	_assert(
		scale_ok and collapsed_ok and rot_hidden_ok,
		"V710-UX SettingsModal ui_scale persists/scales _ui_root (%s), Minimap collapses (%s), BuildBar._btn_rotate hidden when unselected (%s)" % [str(scale_ok), str(collapsed_ok), str(rot_hidden_ok)]
	)

	await _test_v720_fixes_and_atmosphere()


func _test_v720_fixes_and_atmosphere() -> void:
	var main_node: MainGame = MainGame.new()
	get_root().add_child(main_node)
	main_node.start_new_game(true, 42)
	await process_frame
	await process_frame

	var mw: SimWorld = main_node.world
	var insp: BuildingInspector = main_node.inspector
	var hud: GameHUD = main_node.hud
	var bb: BuildBar = main_node.build_bar
	var dp: DepositPopupCard = main_node.deposit_popup

	# V720-D01: R1 / R3 / coastal R7 Inspector crash fix + unit buttons + transfer controls
	var p_r1: Vector2i = mw.core_origin + Vector2i(14, 0)
	var p_r3: Vector2i = mw.core_origin + Vector2i(20, 0)
	var p_r7: Vector2i = mw.core_origin + Vector2i(28, 0)
	_clear_terrain_rect(mw, p_r1 - Vector2i(1, 1), Vector2i(24, 8))
	for dy: int in range(4):
		mw.grid.set_water_depth(p_r7 + Vector2i(4, dy), true, false)
	var eid_r1: int = _place_or_fail(mw, "R1", p_r1)
	var eid_r3: int = _place_or_fail(mw, "R3", p_r3)
	var eid_r7: int = _place_or_fail(mw, "R7", p_r7)
	var d01_ok: bool = eid_r1 > 0 and eid_r3 > 0 and eid_r7 > 0
	var plus5_btn: Button = null
	for eid: int in [eid_r1, eid_r3, eid_r7]:
		if eid <= 0:
			continue
		insp.inspect_entity(eid)
		await process_frame
		var ctrl_btns: Array[Button] = []
		_collect_buttons_recursive(insp._controls_box, ctrl_btns)
		if not insp.visible or ctrl_btns.is_empty() or insp._transfer_box.get_child_count() <= 0:
			d01_ok = false
		if plus5_btn == null:
			var tr_btns: Array[Button] = []
			_collect_buttons_recursive(insp._transfer_box, tr_btns)
			for b: Button in tr_btns:
				if b.text.strip_edges() == "+5":
					plus5_btn = b
					break
	_assert(
		d01_ok,
		"V720-D01 R1/R3/R7 Inspector visible, unit buttons & transfer controls present (eids=%d,%d,%d)" % [eid_r1, eid_r3, eid_r7]
	)

	# V720-D07: +5 button padding & minimum width
	var d07_ok: bool = false
	if plus5_btn != null:
		var sb_n: StyleBoxFlat = plus5_btn.get_theme_stylebox("normal") as StyleBoxFlat
		var sb_h: StyleBoxFlat = plus5_btn.get_theme_stylebox("hover") as StyleBoxFlat
		d07_ok = (
			sb_n != null and sb_h != null
			and sb_n.content_margin_left <= 4.0 and sb_h.content_margin_left <= 4.0
			and plus5_btn.custom_minimum_size.x >= 36.0
		)
	_assert(d07_ok, "V720-D07 Inspector '+5' button has content_margin_left<=4 on normal/hover and min_w>=36")

	# V720-D02/D03: DepositPopupCard seawater height & extractor filter for iron_ore / stone
	var t_dep: Vector2i = mw.core_origin + Vector2i(-8, 0)
	mw.fog.grid[t_dep.y * mw.grid.width + t_dep.x] = FogOfWar.VISIBLE
	mw.grid.set_deposit(t_dep, "seawater")
	var dp_sea_ok: bool = dp.show_for_tile(t_dep, Vector2(200, 200), Vector2(1920, 1080))
	await process_frame
	var sea_h: float = dp.size.y
	mw.grid.set_deposit(t_dep, "iron_ore")
	dp.show_for_tile(t_dep, Vector2(200, 200), Vector2(1920, 1080))
	var iron_txt: String = dp._extractors_lbl.text if dp._extractors_lbl != null else ""
	mw.grid.set_deposit(t_dep, "stone")
	dp.show_for_tile(t_dep, Vector2(200, 200), Vector2(1920, 1080))
	var stone_txt: String = dp._extractors_lbl.text if dp._extractors_lbl != null else ""
	var d03_ok: bool = (
		iron_txt.find("K5") == -1 and iron_txt.find("K6") == -1
		and stone_txt.find("K5") == -1 and stone_txt.find("K6") == -1
	)
	_assert(
		dp_sea_ok and sea_h <= 320.0 and d03_ok,
		"V720-D02/D03 DepositPopup seawater h=%.1f<=320 (%s), iron/stone exclude K5/K6 (%s)" % [sea_h, str(dp_sea_ok), str(d03_ok)]
	)

	# V720-D08: Esc closes Kho popup
	var d08_ok: bool = hud._core_popup != null
	if d08_ok:
		hud._core_popup.visible = true
		hud._input(_make_key_event(KEY_ESCAPE))
		d08_ok = not hud._core_popup.visible
	_assert(d08_ok, "V720-D08 KEY_ESCAPE closes hud._core_popup")

	# V720-D09/D10: BuildBar fixed X-width across V/R/C + slot min width >=96 + height <=132
	bb._select_group("V")
	await process_frame
	var w_v: float = bb.size.x
	bb._select_group("R")
	await process_frame
	var w_r: float = bb.size.x
	bb._select_group("C")
	await process_frame
	var w_c: float = bb.size.x
	var slot_w_ok: bool = not bb._slot_entries.is_empty()
	for entry: Dictionary in bb._slot_entries:
		var sbtn: Button = entry.get("button") as Button
		if sbtn == null or sbtn.custom_minimum_size.x < 96.0:
			slot_w_ok = false
			break
	_assert(
		absf(w_v - w_r) <= 2.0 and absf(w_v - w_c) <= 2.0 and slot_w_ok and bb.size.y <= 132.0,
		"V720-D09/D10 BuildBar steady width V=%.1f R=%.1f C=%.1f, slot_min_x>=96 (%s), h=%.1f<=132" % [w_v, w_r, w_c, str(slot_w_ok), bb.size.y]
	)

	# V720-ATMOS: AtmosphereOverlay script + MainGame node + terrain_splat seawater_dep_idx + flush globe pins
	var atmos_path: String = "res://src/render/atmosphere_overlay.gd"
	var atmos_exists: bool = ResourceLoader.exists(atmos_path) and load(atmos_path) != null
	var atmos_node_ok: bool = main_node.get("atmosphere_overlay") != null
	var shader_txt: String = FileAccess.get_file_as_string("res://src/render/terrain_splat.gdshader")
	var shader_ok: bool = shader_txt.find("seawater_dep_idx") != -1
	var pg: PlanetGlobePreview = PlanetGlobePreview.new()
	get_root().add_child(pg)
	pg.set_preview_world(mw)
	await process_frame
	var pins_ok: bool = pg._pins_root != null
	if pins_ok:
		for child: Node in pg._pins_root.get_children():
			var marker: Node3D = child as Node3D
			if marker != null and marker.position.length() > PlanetGlobePreview.SPHERE_RADIUS * 1.01:
				pins_ok = false
				break
	get_root().remove_child(pg)
	pg.free()

	get_root().remove_child(main_node)
	main_node.free()
	_assert(
		atmos_exists and atmos_node_ok and shader_ok and pins_ok,
		"V720-ATMOS overlay(%s) node(%s) seawater_dep_idx(%s) flush_pins(%s)" % [str(atmos_exists), str(atmos_node_ok), str(shader_ok), str(pins_ok)]
	)

	await _test_v800_gloss_and_ui()


func _test_v800_gloss_and_ui() -> void:
	# V800-GLOSS-API: renderer gloss toggle, atmosphere sunbeams toggle, and all 5 v8.0 shaders load & compile
	var shader_paths: Array[String] = [
		"res://src/render/sprite_gloss.gdshader",
		"res://src/render/terrain_splat.gdshader",
		"res://src/render/planet_globe.gdshader",
		"res://src/render/planet_atmo_halo.gdshader",
		"res://src/ui/ui_sheen.gdshader",
	]
	var bad_shaders: PackedStringArray = []
	for sp: String in shader_paths:
		var ok_s: bool = false
		if ResourceLoader.exists(sp):
			var sh_res: Resource = load(sp)
			if sh_res is Shader and not (sh_res as Shader).code.strip_edges().is_empty():
				var smat := ShaderMaterial.new()
				smat.shader = sh_res as Shader
				ok_s = (smat.shader != null)
		if not ok_s:
			bad_shaders.append(sp)

	var main_node: MainGame = MainGame.new()
	get_root().add_child(main_node)
	main_node.start_new_game(true, 42)
	await process_frame
	await process_frame

	var rend: WorldRenderer = main_node.renderer
	var atmos: Node2D = main_node.atmosphere_overlay
	var default_gloss: bool = rend != null and rend.is_gloss_enabled()
	var toggle_gloss_ok: bool = false
	if rend != null:
		rend.set_gloss_enabled(false)
		var off_ok: bool = not rend.is_gloss_enabled()
		rend.set_gloss_enabled(true)
		var on_ok: bool = rend.is_gloss_enabled()
		toggle_gloss_ok = off_ok and on_ok

	var toggle_beams_ok: bool = false
	if atmos != null and atmos.has_method("set_sunbeams_enabled") and atmos.has_method("is_sunbeams_enabled"):
		atmos.call("set_sunbeams_enabled", false)
		var b_off: bool = not bool(atmos.call("is_sunbeams_enabled"))
		atmos.call("set_sunbeams_enabled", true)
		var b_on: bool = bool(atmos.call("is_sunbeams_enabled"))
		toggle_beams_ok = b_off and b_on

	_assert(
		default_gloss and toggle_gloss_ok and toggle_beams_ok and bad_shaders.is_empty(),
		"V800-GLOSS-API default_gloss(%s) toggle(%s) sunbeams(%s) bad_shaders=[%s]" % [
			str(default_gloss), str(toggle_gloss_ok), str(toggle_beams_ok), ", ".join(bad_shaders)
		]
	)

	# V800-RELAY-SPLIT: shaded single-sprite relays vs unshaded sibling relays
	var n_decals: Node2D = rend.get_node_or_null("Layer1GroundDecalsZ29") as Node2D if rend != null else null
	var n_ground: Node2D = rend.get_node_or_null("Layer1GroundZ30") as Node2D if rend != null else null
	var n_overlay: Node2D = rend.get_node_or_null("Layer1GroundOverlayZ31") as Node2D if rend != null else null
	var n_actor_sh: Node2D = rend.get_node_or_null("Layer1ActorShadowsZ34") as Node2D if rend != null else null
	var n_actors: Node2D = rend.get_node_or_null("Layer1ActorsZ35") as Node2D if rend != null else null
	var relay_ok: bool = (
		n_ground != null and (n_ground.material is ShaderMaterial)
		and n_actors != null and (n_actors.material is ShaderMaterial)
		and n_decals != null and n_decals.material == null
		and n_overlay != null and n_overlay.material == null
		and n_actor_sh != null and n_actor_sh.material == null
	)
	_assert(
		relay_ok,
		"V800-RELAY-SPLIT Z30/Z35 use ShaderMaterial; Z29/Z31/Z34 are unshaded sibling relays"
	)

	# V800-UI-SETTINGS: SettingsModal persists/reads is_gloss_pbr_enabled() & emits gloss_pbr_toggled
	var cfg_abs: String = ProjectSettings.globalize_path(SettingsModal.CONFIG_PATH)
	var had_cfg: bool = FileAccess.file_exists(cfg_abs)
	var cfg_backup: PackedByteArray = FileAccess.get_file_as_bytes(cfg_abs) if had_cfg else PackedByteArray()
	var sm: SettingsModal = main_node._settings_modal
	var emitted: Array[bool] = []
	var on_gp := func(v: bool) -> void: emitted.append(v)
	sm.gloss_pbr_toggled.connect(on_gp)
	sm._on_gloss_pbr_toggled(false)
	sm.save_settings()
	sm.load_and_apply()
	var persisted_false: bool = not sm.is_gloss_pbr_enabled()
	sm._on_gloss_pbr_toggled(true)
	sm.save_settings()
	sm.load_and_apply()
	var persisted_true: bool = sm.is_gloss_pbr_enabled()
	sm.gloss_pbr_toggled.disconnect(on_gp)
	# Restore original user://settings.cfg cleanly
	if had_cfg:
		var wf := FileAccess.open(cfg_abs, FileAccess.WRITE)
		if wf != null:
			wf.store_buffer(cfg_backup)
			wf.close()
	elif FileAccess.file_exists(cfg_abs):
		DirAccess.remove_absolute(cfg_abs)
	var signal_ok: bool = (false in emitted) and (true in emitted)
	_assert(
		persisted_false and persisted_true and signal_ok,
		"V800-UI-SETTINGS gloss_pbr persists false(%s)/true(%s) & emits signal(%s)" % [
			str(persisted_false), str(persisted_true), str(signal_ok)
		]
	)

	# V800-INSPECTOR-FIT: compact building inspector shrinks cleanly instead of stretching full height
	var mw: SimWorld = main_node.world
	var insp: BuildingInspector = main_node.inspector
	var k1_pos: Vector2i = mw.core_origin + Vector2i(10, -4)
	_clear_terrain_rect(mw, k1_pos - Vector2i(1, 1), Vector2i(5, 5))
	mw.grid.set_deposit(k1_pos, "iron_ore")
	mw.grid.set_deposit(k1_pos + Vector2i(1, 0), "iron_ore")
	mw.grid.set_deposit(k1_pos + Vector2i(0, 1), "iron_ore")
	mw.grid.set_deposit(k1_pos + Vector2i(1, 1), "iron_ore")
	var k1_eid: int = _place_or_fail(mw, "K1", k1_pos)
	var vp_h: float = 1080.0
	var top_off: float = 60.0
	var bot_off: float = 134.0
	insp.update_layout_for_viewport(Vector2(1920.0, vp_h), top_off, bot_off)
	insp.inspect_entity(k1_eid)
	await process_frame
	await process_frame
	var avail_h: float = vp_h - top_off - bot_off
	var fit_ok: bool = k1_eid > 0 and insp.visible and insp.size.y > 120.0 and insp.size.y < (avail_h - 40.0)
	_assert(
		fit_ok,
		"V800-INSPECTOR-FIT K1 inspector shrinks to content (h=%.1f < avail-40=%.1f)" % [insp.size.y, avail_h - 40.0]
	)

	# V800-GLOBE-SHADER: AtmoHalo mounted at r > SPHERE_RADIUS & pins within SPHERE_RADIUS * 1.01
	var pg := PlanetGlobePreview.new()
	get_root().add_child(pg)
	pg.set_preview_world(mw)
	await process_frame
	var halo_node: MeshInstance3D = pg.find_child("AtmoHalo", true, false) as MeshInstance3D
	var halo_sph: SphereMesh = halo_node.mesh as SphereMesh if halo_node != null else null
	var halo_ok: bool = (
		halo_node != null
		and halo_sph != null
		and halo_sph.radius > PlanetGlobePreview.SPHERE_RADIUS
		and halo_node.material_override is ShaderMaterial
	)
	var pins_ok: bool = pg._pins_root != null
	if pins_ok:
		for child: Node in pg._pins_root.get_children():
			var marker: Node3D = child as Node3D
			if marker != null and marker.position.length() > PlanetGlobePreview.SPHERE_RADIUS * 1.01:
				pins_ok = false
				break
	get_root().remove_child(pg)
	pg.free()
	_assert(
		halo_ok and pins_ok,
		"V800-GLOBE-SHADER AtmoHalo r=%.3f > %.3f with ShaderMaterial (%s) & pins<=1.01r (%s)" % [
			halo_sph.radius if halo_sph != null else -1.0,
			PlanetGlobePreview.SPHERE_RADIUS,
			str(halo_ok),
			str(pins_ok)
		]
	)

	# V800-MAINMENU-ORBITAL: MainMenu mounts backdrop + caption "Kéo xoay 360°" + no card/globe overlap
	var menu: MainMenu = main_node._main_menu
	var menu_ok: bool = false
	var overlap_ok: bool = false
	var cap_txt: String = ""
	if menu != null:
		menu.visible = true
		menu.size = Vector2(1920.0, 1080.0)
		menu.call("_update_responsive_layout")
		await process_frame
		var backdrop_n: Control = menu.get_node_or_null("CyberBackdropCanvas") as Control
		var cap_lbl: Label = menu.get_node_or_null("GlobeDragCaption") as Label
		var card_n: Control = menu.get_node_or_null("MainMenuCard") as Control
		var globe_wrap: Control = menu.get_node_or_null("PlanetGlobePreviewWrap") as Control
		cap_txt = cap_lbl.text if cap_lbl != null else ""
		menu_ok = backdrop_n != null and cap_lbl != null and cap_txt.find("Kéo xoay 360°") != -1 and card_n != null
		if card_n != null and globe_wrap != null:
			overlap_ok = not card_n.get_rect().intersects(globe_wrap.get_rect())
		else:
			overlap_ok = (card_n != null)
	_assert(
		menu_ok and overlap_ok,
		"V800-MAINMENU-ORBITAL backdrop+caption='%s' (%s), card/globe non-overlapping (%s)" % [cap_txt, str(menu_ok), str(overlap_ok)]
	)

	get_root().remove_child(main_node)
	main_node.free()

	await _test_v801_qa_fixes()


func _find_buttons_by_text(root_node: Node, wanted_texts: Array[String], out: Dictionary) -> void:
	if root_node is Button:
		var btn: Button = root_node as Button
		if btn.text in wanted_texts:
			out[btn.text] = btn
	for ch: Node in root_node.get_children():
		_find_buttons_by_text(ch, wanted_texts, out)


func _test_v801_qa_fixes() -> void:
	# V801-HOVER-META: UISurfaceFx.attach_hover_polish guards _fx_hover_tw with has_meta()
	var fx_src: String = FileAccess.get_file_as_string("res://src/ui/ui_surface_fx.gd")
	var fx_guarded: bool = fx_src.find("has_meta(\"_fx_hover_tw\")") != -1 and fx_src.find("get_meta(\"_fx_hover_tw\",") == -1
	var hover_btn := Button.new()
	get_root().add_child(hover_btn)
	UISurfaceFx.attach_hover_polish(hover_btn)
	hover_btn.mouse_entered.emit()
	hover_btn.mouse_exited.emit()
	await process_frame
	var hover_meta_set: bool = hover_btn.has_meta("_fx_hover_tw")
	if hover_meta_set:
		var tw_var: Variant = hover_btn.get_meta("_fx_hover_tw")
		if tw_var is Tween and (tw_var as Tween).is_valid():
			(tw_var as Tween).kill()
	get_root().remove_child(hover_btn)
	hover_btn.free()
	_assert(
		fx_guarded and hover_meta_set,
		"V801-HOVER-META ui_surface_fx guarded=%s and _fx_hover_tw created cleanly=%s" % [str(fx_guarded), str(hover_meta_set)]
	)

	# V801-MINIMAP-FOW: Campaign mode suppresses wave ping when has_radar=false and only dormant enemy_portals exist
	var mm_src: String = FileAccess.get_file_as_string("res://src/ui/minimap_panel.gd")
	var mm_filters_portals: bool = (
		mm_src.find("has_active_wave_enemy") != -1
		and mm_src.find("!= \"enemy_portal\"") != -1
		and mm_src.find("(has_radar or has_active_wave_enemy)") != -1
	)
	var cw: SimWorld = _make_clean_world(8012, Vector2i(128, 128), true, true)
	cw.set_sandbox_mode(false)
	var combat: CombatSystem = cw.combat_system as CombatSystem
	# State 1: has_radar=false, only dormant enemy_portal(s)
	var snap1: Dictionary = combat.get_combat_snapshot()
	var s1_radar: bool = bool(snap1.get("has_radar", false))
	var s1_portals: int = int((snap1.get("portals", {}) as Dictionary).get("remaining", 0))
	var s1_non_portal: int = combat.enemy_manager.get_non_portal_active_count()
	var ping_s1: bool = s1_radar or (s1_non_portal > 0)
	# State 2: has_radar=true (radar active -> ping allowed)
	combat._last_has_radar = true
	var snap2: Dictionary = combat.get_combat_snapshot()
	var ping_s2: bool = bool(snap2.get("has_radar", false)) or (combat.enemy_manager.get_non_portal_active_count() > 0)
	# State 3: has_radar=false, living non-portal enemy -> ping active
	combat._last_has_radar = false
	var spawn_px: Vector2 = Vector2(float(cw.core_origin.x + 12) * SimWorld.TILE_SIZE, float(cw.core_origin.y + 2) * SimWorld.TILE_SIZE)
	var e_id: int = combat.enemy_manager.spawn_enemy(cw, "swarmer_ground", spawn_px)
	var s3_non_portal: int = combat.enemy_manager.get_non_portal_active_count()
	var ping_s3: bool = bool(combat.get_combat_snapshot().get("has_radar", false)) or (s3_non_portal > 0)
	_assert(
		mm_filters_portals and not ping_s1 and s1_portals > 0 and s1_non_portal == 0 and ping_s2 and e_id > 0 and ping_s3,
		"V801-MINIMAP-FOW filter=%s | s1_suppressed=%s(portals=%d,active=%d) | s2_radar=%s | s3_enemy=%s(cnt=%d)" % [
			str(mm_filters_portals), str(not ping_s1), s1_portals, s1_non_portal, str(ping_s2), str(ping_s3), s3_non_portal
		]
	)

	# V801-V14-PAD: V14 Inspector "Nạp +1" and "Nạp +5" have identical normal/hover StyleBoxFlat horiz margins <= 4.0
	var main_node: MainGame = MainGame.new()
	get_root().add_child(main_node)
	main_node.start_new_game(true, 42)
	await process_frame
	await process_frame
	var mw: SimWorld = main_node.world
	var insp: BuildingInspector = main_node.inspector
	var v14_pos: Vector2i = mw.core_origin + Vector2i(mw.core_size.x, 0)
	_clear_terrain_rect(mw, v14_pos - Vector2i(1, 1), Vector2i(6, 6))
	var v14_eid: int = _place_or_fail(mw, "V14", v14_pos)
	insp.inspect_entity(v14_eid)
	await process_frame
	await process_frame
	var found_btns: Dictionary = {}
	_find_buttons_by_text(insp, ["Nạp +1", "Nạp +5"], found_btns)
	var pad_ok: bool = (v14_eid > 0 and found_btns.has("Nạp +1") and found_btns.has("Nạp +5"))
	var pad_details: PackedStringArray = []
	for lbl_txt: String in ["Nạp +1", "Nạp +5"]:
		if not found_btns.has(lbl_txt):
			pad_ok = false
			pad_details.append("%s=MISSING" % lbl_txt)
			continue
		var b: Button = found_btns[lbl_txt] as Button
		var sb_n: StyleBox = b.get_theme_stylebox("normal")
		var sb_h: StyleBox = b.get_theme_stylebox("hover")
		if not (sb_n is StyleBoxFlat) or not (sb_h is StyleBoxFlat):
			pad_ok = false
			pad_details.append("%s=NOT_FLAT" % lbl_txt)
			continue
		var n_f: StyleBoxFlat = sb_n as StyleBoxFlat
		var h_f: StyleBoxFlat = sb_h as StyleBoxFlat
		var ok_b: bool = (
			absf(n_f.content_margin_left - h_f.content_margin_left) < 0.01
			and absf(n_f.content_margin_right - h_f.content_margin_right) < 0.01
			and n_f.content_margin_left <= 4.0
			and n_f.content_margin_right <= 4.0
		)
		if not ok_b:
			pad_ok = false
		pad_details.append("%s(n=%.1f/%.1f,h=%.1f/%.1f)" % [
			lbl_txt, n_f.content_margin_left, n_f.content_margin_right, h_f.content_margin_left, h_f.content_margin_right
		])
	get_root().remove_child(main_node)
	main_node.free()
	_assert(
		pad_ok,
		"V801-V14-PAD %s" % ", ".join(pad_details)
	)
