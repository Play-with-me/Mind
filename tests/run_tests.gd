extends SceneTree

# Headless Acceptance & Regression Test Runner (Phòng 6 · QA & Verification)
# Run:
#   & "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --headless --path c:\MInd --script res://tests/run_tests.gd

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	print("=== MInd Headless Test Suite (Task 6.1) ===")
	_run_all()
	print("=== Summary: %d passed, %d failed ===" % [_passed, _failed])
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

	# Modular hooks for Task 6.2 & final integration gate
	_run_transport_tests(w)
	_run_production_tests(w)
	_run_combat_tests(w)


func _run_data_load_tests(w: SimWorld) -> void:
	var err: Error = w.load_data("res://data")
	_assert(err == OK, "SimWorld.load_data('res://data') succeeds")
	_assert(w.resources_by_id.size() == 54, "loaded exactly 54 resources (expected 54, got %d)" % w.resources_by_id.size())
	_assert(w.biomes_by_id.size() == 6, "loaded exactly 6 biomes (expected 6, got %d)" % w.biomes_by_id.size())
	_assert(w.buildings_by_id.size() == 81, "loaded exactly 81 building variants (expected 81, got %d)" % w.buildings_by_id.size())
	_assert(w.recipes_by_id.size() == 40, "loaded exactly 40 recipes (expected 40, got %d)" % w.recipes_by_id.size())
	_assert(w.tech_nodes_by_id.size() == 26, "loaded exactly 26 tech nodes (expected 26, got %d)" % w.tech_nodes_by_id.size())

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
	_assert(seen_biomes.size() == 6, "single 128x128 map contains all 6 biomes (got %d)" % seen_biomes.size())


func _run_core_and_economy_tests(w: SimWorld) -> void:
	# 1. Core backpressure: core_try_insert returns 0 when full
	var cap: int = w.get_core_capacity()
	_assert(cap >= 1000, "initial C1 Core capacity >= 1000")
	var current_clay: int = int(w.get_core_inventory().get("clay", 0))
	var fill_needed: int = maxi(0, cap - current_clay)
	if fill_needed > 0:
		var inserted: int = w.core_try_insert("clay", fill_needed)
		_assert(inserted == fill_needed, "core_try_insert fills remaining capacity (%d)" % fill_needed)
	var overflow: int = w.core_try_insert("clay", 10)
	_assert(overflow == 0, "core_try_insert returns 0 when Core is full (backpressure)")

	# 2. Deconstruct refund exact floor(cost * 0.70) using real buildings (T1b: 5 stone -> 3; M2: 10 wood + 10 stone -> 7 + 7)
	w.core_try_insert("wood", 30)
	w.core_try_insert("stone", 30)

	var inv_before_wall: Dictionary = w.get_core_inventory()
	var stone_before_wall: int = int(inv_before_wall.get("stone", 0))
	var wall_tile: Vector2i = w.core_origin + Vector2i(-2, 0)
	var wall_pid: int = w.queue_build("T1b", wall_tile, SimWorld.Direction.EAST)
	_assert(wall_pid > 0, "queued T1b (Stone Wall, cost 5 stone)")
	w.step_tick()
	_assert(w.grid.get_entity_at(wall_tile, SimWorld.Layer.LAYER_GROUND) > 0, "T1b placed by PlayerDrone")
	_assert(w.queue_deconstruct(wall_tile, SimWorld.Layer.LAYER_GROUND), "queued deconstruct of T1b")
	w.step_tick()
	var stone_after_wall: int = int(w.get_core_inventory().get("stone", 0))
	# floor(5 * 0.70) = 3 -> net delta = -5 + 3 = -2
	_assert(stone_after_wall == stone_before_wall - 5 + 3, "deconstruct T1b refunds exact floor(5 * 0.70) = 3 stone")

	var inv_before_m2: Dictionary = w.get_core_inventory()
	var wood_before_m2: int = int(inv_before_m2.get("wood", 0))
	var stone_before_m2: int = int(inv_before_m2.get("stone", 0))
	var m2_tile: Vector2i = w.core_origin + Vector2i(-4, 0)
	var m2_pid: int = w.queue_build("M2", m2_tile, SimWorld.Direction.SOUTH)
	_assert(m2_pid > 0, "queued 2x2 M2 (cost 10 wood, 10 stone)")
	w.step_tick()
	var m2_eid: int = w.grid.get_entity_at(m2_tile, SimWorld.Layer.LAYER_GROUND)
	_assert(m2_eid > 0 and w.grid.get_entity_at(m2_tile + Vector2i(1, 1), SimWorld.Layer.LAYER_GROUND) == m2_eid, "M2 occupies full 2x2 footprint")
	_assert(w.queue_deconstruct(m2_tile, SimWorld.Layer.LAYER_GROUND), "queued deconstruct of M2")
	w.step_tick()
	var wood_after_m2: int = int(w.get_core_inventory().get("wood", 0))
	var stone_after_m2: int = int(w.get_core_inventory().get("stone", 0))
	# floor(10 * 0.70) = 7
	_assert(wood_after_m2 == wood_before_m2 - 10 + 7 and stone_after_m2 == stone_before_m2 - 10 + 7, "deconstruct M2 refunds exact floor(cost * 0.70) = 7 wood, 7 stone")


func _run_3_layer_and_tech_tests(w: SimWorld) -> void:
	# Tech Tree A+B: reveal & unlock t1_power_water so V8a (L0) and D2a (L2) are unlocked
	w.core_try_insert("brick", 30)
	w.core_try_insert("iron_ingot", 30)
	w.core_try_insert("copper_wire", 30)
	w.core_try_insert("wood", 20)
	w.core_try_insert("stone", 20)

	_assert(w.revealed_techs.has("t1_power_water"), "discovering brick/iron_ingot/copper_wire reveals t1_power_water")
	var unlocked_ok: bool = w.unlock_tech_node("t1_power_water")
	_assert(unlocked_ok and w.unlocked_techs.has("t1_power_water"), "unlock_tech_node('t1_power_water') succeeds via Core spend")

	# Stack L0 (V8a) + L1 (V1) + L2 (D2a) on the exact same tile
	var stack_tile: Vector2i = w.core_origin + Vector2i(6, 0)
	var p_l0: int = w.queue_build("V8a", stack_tile, SimWorld.Direction.EAST)
	var p_l1: int = w.queue_build("V1", stack_tile, SimWorld.Direction.NORTH)
	var p_l2: int = w.queue_build("D2a", stack_tile, SimWorld.Direction.EAST)
	_assert(p_l0 > 0 and p_l1 > 0 and p_l2 > 0, "queued L0 (V8a) + L1 (V1) + L2 (D2a) on same tile")

	w.step_tick()
	w.step_tick()
	w.step_tick()

	var snap: Dictionary = w.get_tile_snapshot(stack_tile)
	var id_l0: int = int(snap.get("layer_fluid", -1))
	var id_l1: int = int(snap.get("layer_ground", -1))
	var id_l2: int = int(snap.get("layer_air", -1))
	_assert(id_l0 > 0 and id_l1 > 0 and id_l2 > 0, "3-layer stacking L0+L1+L2 active on same tile")
	_assert(id_l0 != id_l1 and id_l1 != id_l2 and id_l0 != id_l2, "3 stacked layers have distinct entity IDs")

	var dup_check: Dictionary = w.can_place_building("V1", stack_tile, SimWorld.Direction.EAST)
	_assert(not bool(dup_check.get("ok", true)), "cannot overlap two buildings on same ground layer")


func _run_drone_and_fog_tests(w: SimWorld) -> void:
	_assert(not PlayerDrone.CAN_ATTACK, "PlayerDrone.CAN_ATTACK == false (no weapons)")

	# Manual T0 mining into Core near guaranteed stone patch
	var mine_spot: Vector2i = w.core_origin + Vector2i(2, 2) + Vector2i(-10, -8)
	w.drone.position = Vector2((float(mine_spot.x) + 0.5) * SimWorld.TILE_SIZE, (float(mine_spot.y) + 0.5) * SimWorld.TILE_SIZE)
	var stone_before: int = int(w.get_core_inventory().get("stone", 0))
	w.set_player_drone_input(Vector2.ZERO, mine_spot)
	w.step_tick()
	_assert(int(w.get_core_inventory().get("stone", 0)) == stone_before + 1, "PlayerDrone manually mines T0 stone into Core")
	w.set_player_drone_input(Vector2.ZERO, Vector2i(-1, -1))

	# Fog of War transitions: UNEXPLORED (0) -> VISIBLE (2) -> EXPLORED (1)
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

	# Drone respawn at C1 Core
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
# Modular Hooks for Task 6.2 & Final Integration Gate
# ---------------------------------------------------------------------------

func _run_transport_tests(_w: SimWorld) -> void:
	# TODO(Task 6.2): Add 3-layer fluid/belt isolation, V5 Split/Overflow/Filter, V6 Bridge, V7 Unloader, V9 Check Valve tests.
	print("[HOOK] _run_transport_tests ready for Task 6.2")


func _run_production_tests(_w: SimWorld) -> void:
	# TODO(Task 6.2): Add Zero-Softlock Desert (K6->D1), D4 Diode brownout isolation, M8 3-output backpressure + V11 vent tests.
	print("[HOOK] _run_production_tests ready for Task 6.2")


func _run_combat_tests(_w: SimWorld) -> void:
	# TODO(Task 6.2): Add M1 5-wave CombatSystem simulation, T3 door, W1-W4 turret ammo/water, RTS unit selection/commands, Core defeat tests.
	print("[HOOK] _run_combat_tests ready for Task 6.2")
