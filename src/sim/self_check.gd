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
		"reveal_resources": ["iron_ore"],
		"requires": [],
		"cost": { "iron_ore": 2 },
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
	w.core_try_insert("iron_ore", 3)
	_assert(w.revealed_techs.has("tech_test_iron"), "discovering iron_ore reveals tech node")
	_assert(w.unlock_tech_node("tech_test_iron"), "spending Core iron_ore unlocks tech node")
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
		if w2.grid.biome_indices[i] != w3.grid.biome_indices[i] or w2.grid.deposits[i] != w3.grid.deposits[i]:
			det_ok = false
			break
	_assert(det_ok, "same seed generates bit-identical map")
