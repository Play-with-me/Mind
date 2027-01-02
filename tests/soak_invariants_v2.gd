extends SceneTree

# Upgrade #2 — Real-Chain Soak, Invariants & Heavy-Mode Save/Load Verification
# Strictly headless; NEVER touches user://savegame.json or src/.
# Run: godot --headless --path c:\MInd --script res://tests/soak_invariants_v2.gd

const TMP_SAVE_PATH: String = "user://_qa_soak_tmp_save.json"
const MAP_SZ: Vector2i = Vector2i(128, 96)

var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []


func _init() -> void:
	print("=== SOAK INVARIANTS V2 ===")
	_cleanup_tmp_save()

	_run_test_a_real_lava_chain()
	_run_test_b_4way_junction_fairness()
	_run_test_c_refund_conservation()
	_run_test_d_coastal_r7_shipyard()
	_run_test_e_10k_soak_and_heavy_saveload()

	_cleanup_tmp_save()
	var orphans: float = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	print("[ORPHANS] Performance.OBJECT_ORPHAN_NODE_COUNT = %.0f" % orphans)
	print("=== SUMMARY: %d passed, %d failed ===" % [_passed, _failed])
	if not _failures.is_empty():
		for f: String in _failures:
			print("  FAIL: %s" % f)
	quit(0 if _failed == 0 else 1)


func _record(test_name: String, ok: bool, detail: String) -> void:
	if ok:
		_passed += 1
		print("[PASS] %s — %s" % [test_name, detail])
	else:
		_failed += 1
		var msg: String = "%s — %s" % [test_name, detail]
		_failures.append(msg)
		print("[FAIL] %s" % msg)


func _cleanup_tmp_save() -> void:
	if FileAccess.file_exists(TMP_SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_SAVE_PATH))


func _new_sandbox_world(seed_val: int, with_combat: bool = false) -> SimWorld:
	var w: SimWorld = SimWorld.new()
	var err: Error = w.load_data("res://data")
	if err != OK:
		push_error("Failed to load res://data (err=%d)" % err)
		return null
	if with_combat:
		var c: CombatSystem = CombatSystem.new()
		c.load_data("res://data")
		w.combat_system = c
		w.init_world(seed_val, MAP_SZ)
		c.init(w)
	else:
		w.init_world(seed_val, MAP_SZ)
	w.set_sandbox_mode(true)
	return w


func _clear_rect(w: SimWorld, origin: Vector2i, sz: Vector2i) -> void:
	var grass_idx: int = 0
	for i: int in range(w.grid.biome_ids.size()):
		if w.grid.biome_ids[i] == "plains_forest":
			grass_idx = i
			break
	for dy: int in range(sz.y):
		for dx: int in range(sz.x):
			var t: Vector2i = origin + Vector2i(dx, dy)
			if not w.grid.in_bounds(t):
				continue
			w.grid.set_rock_wall(t, false)
			w.grid.set_pontoon(t, false)
			w.grid.set_water_depth(t, false, false)
			w.grid.set_deposit(t, "")
			w.grid.set_biome_index(t, grass_idx)
			w.grid.set_gravel_road(t, false)
	w.grid.recompute_wall_darkness()


# ---------------------------------------------------------------------------
# TEST A: Real K7 -> V13 -> D6 Lava Chain + K3 -> V8a -> D6 Water Chain
# ZERO direct input_buffer injection!
# ---------------------------------------------------------------------------
func _run_test_a_real_lava_chain() -> void:
	var w: SimWorld = _new_sandbox_world(101, false)
	if w == null:
		_record("Test A (K7->V13->D6 Real Chain)", false, "Failed to init SimWorld")
		return

	var base: Vector2i = Vector2i(14, 14)
	_clear_rect(w, base - Vector2i(2, 2), Vector2i(20, 14))

	# Place lava deposit for K7 (lava_edge) at (14,16..17), K7 (2x2) at (15,16) facing EAST (dir=0)
	w.grid.set_deposit(Vector2i(base.x, base.y + 2), "lava")
	w.grid.set_deposit(Vector2i(base.x, base.y + 3), "lava")
	var k7_eid: int = w.execute_build_plan("K7", Vector2i(base.x + 1, base.y + 2), SimWorld.Direction.EAST)

	# Power K7 genuinely: 2x D5 (24 kW each = 48 kW >= 40 kW) + D2a pole bridging D5s and K7
	var d5_a: int = w.execute_build_plan("D5", Vector2i(base.x + 1, base.y - 1), SimWorld.Direction.EAST)
	var d5_b: int = w.execute_build_plan("D5", Vector2i(base.x + 4, base.y - 1), SimWorld.Direction.EAST)
	var pole_eid: int = w.execute_build_plan("D2a", Vector2i(base.x + 3, base.y + 1), SimWorld.Direction.EAST)

	# V13 pressure pipe line (Layer 0) from K7 east face (17,16) to D6 west face (21,16)
	var v13_eids: Array[int] = []
	for px: int in range(base.x + 3, base.x + 7):
		v13_eids.append(w.execute_build_plan("V13", Vector2i(px, base.y + 2), SimWorld.Direction.EAST, SimWorld.Layer.LAYER_FLUID))

	# D6 geothermal generator (3x3) at (21,16) — NOT adjacent to any lava tile!
	var d6_eid: int = w.execute_build_plan("D6", Vector2i(base.x + 7, base.y + 2), SimWorld.Direction.EAST)

	# Water deposit + K3 water pump (2x2) + V8a ceramic pipes feeding D6 from the NORTH
	w.grid.set_deposit(Vector2i(base.x + 8, base.y - 2), "water")
	w.grid.set_deposit(Vector2i(base.x + 9, base.y - 2), "water")
	var k3_eid: int = w.execute_build_plan("K3", Vector2i(base.x + 8, base.y - 1), SimWorld.Direction.SOUTH)
	var v8a_eid: int = w.execute_build_plan("V8a", Vector2i(base.x + 8, base.y + 1), SimWorld.Direction.SOUTH, SimWorld.Layer.LAYER_FLUID)

	# Also place K6 fallback water pump? Wait: K3 produces 12 water/s >= 5.0/s needed by D6.
	if k7_eid == -1 or d6_eid == -1 or k3_eid == -1 or v8a_eid == -1 or d5_a == -1 or d5_b == -1 or pole_eid == -1 or v13_eids.has(-1):
		_record(
			"Test A (K7->V13->D6 Real Chain)",
			false,
			"Placement failed: K7=%d D6=%d K3=%d V8a=%d D5=%d/%d D2a=%d V13=%s" % [
				k7_eid, d6_eid, k3_eid, v8a_eid, d5_a, d5_b, pole_eid, str(v13_eids)
			]
		)
		return

	var peak_d6_kw: float = 0.0
	var peak_d6_lava: float = 0.0
	var peak_d6_water: float = 0.0
	var peak_k7_lava_out: float = 0.0
	var peak_v13_lava: float = 0.0

	for _t: int in range(600):
		w.step_tick()
		var k7_ent: Dictionary = w.entities[k7_eid] as Dictionary
		var d6_ent: Dictionary = w.entities[d6_eid] as Dictionary
		peak_k7_lava_out = maxf(peak_k7_lava_out, float((k7_ent.get("output_buffer", {}) as Dictionary).get("lava", 0.0)))
		var d6_in: Dictionary = d6_ent.get("input_buffer", {}) as Dictionary
		peak_d6_lava = maxf(peak_d6_lava, float(d6_in.get("lava", 0.0)))
		peak_d6_water = maxf(peak_d6_water, float(d6_in.get("water", 0.0)))
		peak_d6_kw = maxf(peak_d6_kw, float(d6_ent.get("active_power_kw", 0.0)))
		for veid: int in v13_eids:
			var vst: Dictionary = w.fluids.get_fluid_state(veid)
			if str(vst.get("fluid_id", "")) == "lava":
				peak_v13_lava = maxf(peak_v13_lava, float(vst.get("amount", 0.0)))

	var d6_accepts_lava: bool = SimPorts.can_accept_item(w, d6_eid, "lava", SimWorld.Direction.EAST, true)
	var d6_accepts_water: bool = SimPorts.can_accept_item(w, d6_eid, "water", SimWorld.Direction.SOUTH, true)
	var ok: bool = (peak_d6_lava > 0.0 and peak_d6_water > 0.0 and peak_d6_kw > 0.0)
	_record(
		"Test A (K7->V13->D6 Real Chain)",
		ok,
		"K7_out=%.2f V13_lava=%.2f D6_in(lava=%.2f, water=%.2f) D6_peak_kW=%.1f | can_accept(lava=%s, water=%s)" % [
			peak_k7_lava_out, peak_v13_lava, peak_d6_lava, peak_d6_water, peak_d6_kw,
			str(d6_accepts_lava), str(d6_accepts_water)
		]
	)


# ---------------------------------------------------------------------------
# TEST B: 4-Way Mirrored Junction Fairness (Order-Independence)
# Identical K1 -> V1 -> V5 (split) -> 2x V1 -> V2 rotated N/E/S/W
# ---------------------------------------------------------------------------
func _rot_offset(off: Vector2i, dir: int) -> Vector2i:
	match posmod(dir, 4):
		0: return off                            # EAST (+X, +Y)
		1: return Vector2i(-off.y, off.x)        # SOUTH
		2: return Vector2i(-off.x, -off.y)       # WEST
		3: return Vector2i(off.y, -off.x)        # NORTH
	return off


func _run_test_b_4way_junction_fairness() -> void:
	var w: SimWorld = _new_sandbox_world(202, false)
	if w == null:
		_record("Test B (4-Way Mirrored Fairness)", false, "Failed to init SimWorld")
		return

	var anchors: Array[Vector2i] = [
		Vector2i(18, 18),   # EAST
		Vector2i(42, 18),   # SOUTH
		Vector2i(18, 42),   # WEST
		Vector2i(42, 42),   # NORTH
	]
	var dir_names: Array[String] = ["E", "S", "W", "N"]
	var v2_pairs: Array[Array] = []
	var setup_ok: bool = true

	for d: int in range(4):
		var c: Vector2i = anchors[d]
		_clear_rect(w, c - Vector2i(6, 6), Vector2i(13, 13))
		# Place iron_ore under K1 (2x2 footprint spanning local (-3.. -2, 0..1))
		var k1_tiles: Array[Vector2i] = [
			c + _rot_offset(Vector2i(-3, 0), d),
			c + _rot_offset(Vector2i(-2, 0), d),
			c + _rot_offset(Vector2i(-3, 1), d),
			c + _rot_offset(Vector2i(-2, 1), d),
		]
		var k1_origin: Vector2i = Vector2i(
			mini(mini(k1_tiles[0].x, k1_tiles[1].x), mini(k1_tiles[2].x, k1_tiles[3].x)),
			mini(mini(k1_tiles[0].y, k1_tiles[1].y), mini(k1_tiles[2].y, k1_tiles[3].y))
		)
		for kt: Vector2i in k1_tiles:
			w.grid.set_deposit(kt, "iron_ore")

		# Feeder K1 -> belt V1 at (-1,0) -> V5 splitter at (0,0) -> left branch (0,-1)->(0,-2) V2, right branch (0,1)->(0,2) V2
		# Actually make 2x2 V2 origins explicit from their 4 rotated tiles so footprints never overlap V5/V1.
		var k1_eid: int = w.execute_build_plan("K1", k1_origin, d)
		var v1_in: int = w.execute_build_plan("V1", c + _rot_offset(Vector2i(-1, 0), d), d)
		var v5_eid: int = w.execute_build_plan("V5", c, d)
		var left_dir: int = (d + 3) & 3
		var right_dir: int = (d + 1) & 3
		var v1_l: int = w.execute_build_plan("V1", c + _rot_offset(Vector2i(0, -1), d), left_dir)
		var v1_r: int = w.execute_build_plan("V1", c + _rot_offset(Vector2i(0, 1), d), right_dir)

		var l_tiles: Array[Vector2i] = [
			c + _rot_offset(Vector2i(0, -2), d),
			c + _rot_offset(Vector2i(1, -2), d),
			c + _rot_offset(Vector2i(0, -3), d),
			c + _rot_offset(Vector2i(1, -3), d),
		]
		var l_org: Vector2i = Vector2i(
			mini(mini(l_tiles[0].x, l_tiles[1].x), mini(l_tiles[2].x, l_tiles[3].x)),
			mini(mini(l_tiles[0].y, l_tiles[1].y), mini(l_tiles[2].y, l_tiles[3].y))
		)
		var r_tiles: Array[Vector2i] = [
			c + _rot_offset(Vector2i(0, 2), d),
			c + _rot_offset(Vector2i(1, 2), d),
			c + _rot_offset(Vector2i(0, 3), d),
			c + _rot_offset(Vector2i(1, 3), d),
		]
		var r_org: Vector2i = Vector2i(
			mini(mini(r_tiles[0].x, r_tiles[1].x), mini(r_tiles[2].x, r_tiles[3].x)),
			mini(mini(r_tiles[0].y, r_tiles[1].y), mini(r_tiles[2].y, r_tiles[3].y))
		)
		var v2_l: int = w.execute_build_plan("V2", l_org, left_dir)
		var v2_r: int = w.execute_build_plan("V2", r_org, right_dir)
		# Feed K1 starter wood fuel genuinely so it mines iron_ore across all 4 rotations
		if k1_eid != -1:
			var k1_ent: Dictionary = w.entities[k1_eid] as Dictionary
			var k1_in: Dictionary = k1_ent.get("input_buffer", {}) as Dictionary
			k1_in["wood"] = 20
			k1_ent["input_buffer"] = k1_in
		# Explicitly set V5 mode to split
		if v5_eid != -1:
			w.set_building_mode(v5_eid, "split")

		if k1_eid == -1 or v1_in == -1 or v5_eid == -1 or v1_l == -1 or v1_r == -1 or v2_l == -1 or v2_r == -1:
			setup_ok = false
		v2_pairs.append([v2_l, v2_r])

	if not setup_ok:
		_record("Test B (4-Way Mirrored Fairness)", false, "One or more rotated layouts failed placement")
		return

	# Step 600 ticks (~10s) so ~8 items per fueled K1 flow through V5 into both V2 bins
	for _t: int in range(600):
		w.step_tick()

	var totals: Array[int] = []
	var summary_parts: Array[String] = []
	var min_tot: int = 999999
	var max_tot: int = 0
	for d: int in range(4):
		var pair: Array = v2_pairs[d]
		var l_ent: Dictionary = w.entities[int(pair[0])] as Dictionary
		var r_ent: Dictionary = w.entities[int(pair[1])] as Dictionary
		var lc: int = _sum_dict_int(l_ent.get("storage", l_ent.get("input_buffer", {})) as Dictionary)
		var rc: int = _sum_dict_int(r_ent.get("storage", r_ent.get("input_buffer", {})) as Dictionary)
		var tot: int = lc + rc
		totals.append(tot)
		min_tot = mini(min_tot, tot)
		max_tot = maxi(max_tot, tot)
		summary_parts.append("%s:%d(%d+%d)" % [dir_names[d], tot, lc, rc])

	var spread: int = max_tot - min_tot
	var delta_pct: float = (float(spread) / float(maxi(1, max_tot))) * 100.0
	var ok: bool = (min_tot > 0 and delta_pct <= 25.0)
	_record(
		"Test B (4-Way Mirrored Fairness)",
		ok,
		"600t throughput [%s] | min=%d max=%d delta=%.1f%%" % [", ".join(summary_parts), min_tot, max_tot, delta_pct]
	)


func _sum_dict_int(d: Dictionary) -> int:
	var s: int = 0
	for v: Variant in d.values():
		s += int(v)
	return s


# ---------------------------------------------------------------------------
# TEST C: Build / Deconstruct 70% Refund Conservation & Zero Negative/NaN
# ---------------------------------------------------------------------------
func _run_test_c_refund_conservation() -> void:
	var w: SimWorld = _new_sandbox_world(303, false)
	if w == null:
		_record("Test C (70% Refund Conservation)", false, "Failed to init SimWorld")
		return
	w.set_sandbox_mode(false)
	# Unlock all techs without enabling sandbox_mode so build_cost & refunds run genuinely!
	for tid_var: Variant in w.tech_nodes_by_id.keys():
		var tid: String = str(tid_var)
		w.revealed_techs[tid] = true
		w.unlocked_techs[tid] = true
	# Seed Core well below BASE_CORE_CAPACITY (1000) so _recompute_core_capacity() never clamps refunds!
	for rid_var: Variant in w.resources_by_id.keys():
		var res_def: Dictionary = w.resources_by_id[rid_var] as Dictionary
		if str(res_def.get("state", "solid")) == "solid":
			w.core_inventory[str(rid_var)] = 200

	var spot: Vector2i = Vector2i(20, 20)
	_clear_rect(w, spot - Vector2i(2, 2), Vector2i(14, 14))
	w.drone.position = Vector2((spot.x + 3.0) * 32.0, (spot.y + 2.0) * 32.0)

	# Compact 2x3 cluster so every building sits comfortably inside Drone build range
	var test_bids: Array[String] = ["V1", "T1b", "V2", "M1", "D5", "W1"]
	var cluster_offsets: Array[Vector2i] = [
		Vector2i(0, 0), Vector2i(2, 0), Vector2i(4, 0),
		Vector2i(0, 3), Vector2i(3, 3), Vector2i(6, 3),
	]
	var errors: Array[String] = []
	var checked: int = 0

	for i: int in range(test_bids.size()):
		var bid: String = test_bids[i]
		if not w.buildings_by_id.has(bid):
			continue
		var def: Dictionary = w.buildings_by_id[bid] as Dictionary
		var cost: Dictionary = _parse_cost(def.get("build_cost", []))
		if cost.is_empty():
			continue

		var inv_before: Dictionary = w.core_inventory.duplicate()
		var tile: Vector2i = spot + cluster_offsets[i]
		w.drone.position = Vector2((float(tile.x) + 1.0) * 32.0, (float(tile.y) + 1.0) * 32.0)
		var eid: int = w.execute_build_plan(bid, tile, SimWorld.Direction.EAST)
		if eid == -1:
			errors.append("Failed to build %s at %s" % [bid, str(tile)])
			continue

		# Check deduction exactness
		for r_var: Variant in cost.keys():
			var rid: String = str(r_var)
			var diff_after_build: int = int(inv_before.get(rid, 0)) - int(w.core_inventory.get(rid, 0))
			if diff_after_build != int(cost[r_var]):
				errors.append("%s build deduction mismatch for %s: got %d expected %d" % [bid, rid, diff_after_build, int(cost[r_var])])

		# Queue multi-tick deconstruct and step until completed
		var layer: int = int(def.get("layer", SimWorld.Layer.LAYER_GROUND))
		var ok_q: bool = w.queue_deconstruct(tile, layer)
		if not ok_q:
			errors.append("queue_deconstruct failed for %s" % bid)
			continue
		var guard: int = 0
		while not w.drone.build_queue.is_empty() and guard < 600:
			w.step_tick()
			guard += 1
		if not w.drone.build_queue.is_empty():
			errors.append("deconstruct stalled for %s" % bid)
			continue

		# Verify exact floor(cost * 0.70) refund!
		for r_var: Variant in cost.keys():
			var rid: String = str(r_var)
			var expected_refund: int = int(floor(float(int(cost[r_var])) * SimWorld.REFUND_RATIO))
			var expected_final: int = int(inv_before.get(rid, 0)) - int(cost[r_var]) + expected_refund
			var actual_final: int = int(w.core_inventory.get(rid, 0))
			if actual_final != expected_final:
				errors.append("%s refund mismatch for %s: got %d expected %d (cost=%d refund=%d)" % [
					bid, rid, actual_final, expected_final, int(cost[r_var]), expected_refund
				])
		checked += 1

	# Also verify partial blueprint cancel refunds 100%
	var bp_inv_before: Dictionary = w.core_inventory.duplicate()
	var bp_def: Dictionary = w.buildings_by_id.get("M1", {}) as Dictionary
	var bp_cost: Dictionary = _parse_cost(bp_def.get("build_cost", []))
	var bp_tile: Vector2i = spot + Vector2i(0, 6)
	w.drone.position = Vector2((float(bp_tile.x) + 1.0) * 32.0, (float(bp_tile.y) + 1.0) * 32.0)
	var pid: int = w.queue_build("M1", bp_tile, SimWorld.Direction.EAST)
	if pid > 0:
		for _t: int in range(5):
			w.step_tick()
		var ok_cancel: bool = w.cancel_build_plan(pid)
		if not ok_cancel:
			errors.append("cancel_build_plan failed on partial M1 blueprint")
		for r_var: Variant in bp_cost.keys():
			var rid: String = str(r_var)
			if int(w.core_inventory.get(rid, 0)) != int(bp_inv_before.get(rid, 0)):
				errors.append("Partial blueprint 100%% refund mismatch for %s: got %d expected %d" % [
					rid, int(w.core_inventory.get(rid, 0)), int(bp_inv_before.get(rid, 0))
				])
	else:
		errors.append("queue_build failed for M1 partial blueprint check")

	# Scan Core inventory for negative / NaN / INF
	for k_var: Variant in w.core_inventory.keys():
		var v: float = float(w.core_inventory[k_var])
		if is_nan(v) or is_inf(v) or v < 0.0:
			errors.append("Invalid core stock %s=%s" % [str(k_var), str(v)])

	_record(
		"Test C (70% Refund Conservation)",
		errors.is_empty(),
		"checked %d tiers + partial blueprint cancel | errors=%d %s" % [checked, errors.size(), "; ".join(errors)]
	)

	# Separate informational check: Core-Full Cap Guard
	var prev_stone: int = int(w.core_inventory.get("stone", 0))
	var cap: int = w.get_core_capacity()
	w.core_inventory["stone"] = cap
	var ins_at_cap: int = w.core_try_insert("stone", 10)
	w.core_inventory["stone"] = prev_stone
	print("[INFO] Core-Full Cap Guard — core_try_insert('stone', 10) returned %d at capacity %d" % [ins_at_cap, cap])


func _parse_cost(cost_var: Variant) -> Dictionary:
	var out: Dictionary = {}
	if cost_var is Array:
		for e_var: Variant in cost_var as Array:
			if e_var is Dictionary:
				var e: Dictionary = e_var as Dictionary
				var rid: String = str(e.get("resource_id", ""))
				var amt: int = int(e.get("amount", 0))
				if not rid.is_empty() and amt > 0:
					out[rid] = int(out.get(rid, 0)) + amt
	elif cost_var is Dictionary:
		for k_var: Variant in (cost_var as Dictionary).keys():
			var amt: int = int((cost_var as Dictionary)[k_var])
			if amt > 0:
				out[str(k_var)] = amt
	return out


# ---------------------------------------------------------------------------
# TEST D: Real Coastal R7 Shipyard Placement Contract
# ---------------------------------------------------------------------------
func _run_test_d_coastal_r7_shipyard() -> void:
	var w: SimWorld = _new_sandbox_world(404, false)
	if w == null:
		_record("Test D (Coastal R7 Shipyard)", false, "Failed to init SimWorld")
		return

	var inland: Vector2i = Vector2i(24, 24)
	_clear_rect(w, inland - Vector2i(2, 2), Vector2i(10, 10))
	var res_inland: Dictionary = w.can_place_building("R7", inland, SimWorld.Direction.EAST)
	var inland_rejected: bool = (not bool(res_inland.get("ok", true))) and str(res_inland.get("reason", "")).begins_with("REQUIRES_WATER")

	var deep_spot: Vector2i = Vector2i(40, 24)
	_clear_rect(w, deep_spot - Vector2i(1, 1), Vector2i(8, 8))
	for dy: int in range(4):
		for dx: int in range(4):
			w.grid.set_water_depth(deep_spot + Vector2i(dx, dy), false, true)
	var res_deep: Dictionary = w.can_place_building("R7", deep_spot, SimWorld.Direction.EAST)
	var deep_rejected: bool = (not bool(res_deep.get("ok", true))) and str(res_deep.get("reason", "")) == "INVALID_TERRAIN_DEEP_OCEAN"

	var coast: Vector2i = Vector2i(56, 24)
	_clear_rect(w, coast - Vector2i(2, 2), Vector2i(10, 10))
	# Coastal shoreline: ground under R7 (4x4) with shallow navigable water bordering its east side
	for dy: int in range(4):
		w.grid.set_water_depth(coast + Vector2i(4, dy), true, false)
		w.grid.set_deposit(coast + Vector2i(4, dy), "seawater")
	var res_coast: Dictionary = w.can_place_building("R7", coast, SimWorld.Direction.EAST)
	var coast_accepted: bool = bool(res_coast.get("ok", false))

	var ok: bool = inland_rejected and deep_rejected and coast_accepted
	_record(
		"Test D (Coastal R7 Shipyard)",
		ok,
		"inland=%s(%s) | deep=%s(%s) | coastal=%s(%s)" % [
			str(bool(res_inland.get("ok", false))), str(res_inland.get("reason", "")),
			str(bool(res_deep.get("ok", false))), str(res_deep.get("reason", "")),
			str(coast_accepted), str(res_coast.get("reason", "")),
		]
	)


# ---------------------------------------------------------------------------
# TEST E: 10,000-Tick Economy + Wave-20 + Heavy-Mode Save/Load Every 1,000t
# ---------------------------------------------------------------------------
func _run_test_e_10k_soak_and_heavy_saveload() -> void:
	var w: SimWorld = _new_sandbox_world(505, true)
	if w == null:
		_record("Test E (10k Soak + Wave-20 + Save/Load)", false, "Failed to init SimWorld")
		return
	var combat: CombatSystem = w.combat_system as CombatSystem

	# Build compact live factory + power + fluids + reinforced fortress ring around Core
	var co: Vector2i = w.core_origin
	var clear_org: Vector2i = co - Vector2i(13, 12)
	_clear_rect(w, clear_org, Vector2i(26, 24))
	# Re-preserve Core entity itself (already placed on map; _clear_rect doesn't touch layer_ground)

	# 1. Power (2x D1 fuel gens for 24/7 180kW + 6x D5 solar = 324kW peak + 2x D3 batteries + Layer-2 D2b grid)
	var fuel_gens: Array[int] = []
	for d1_off: Vector2i in [Vector2i(-6, -5), Vector2i(-6, 4)]:
		var d1_eid: int = w.execute_build_plan("D1", co + d1_off, SimWorld.Direction.EAST)
		if d1_eid != -1:
			fuel_gens.append(d1_eid)
			var d1_ent: Dictionary = w.entities[d1_eid] as Dictionary
			d1_ent["input_buffer"] = { "coal": 40 }
	for d5_off: Vector2i in [
		Vector2i(-6, -2), Vector2i(-6, 1),
		Vector2i(-3, 6), Vector2i(0, 6), Vector2i(3, 6), Vector2i(6, 6),
	]:
		w.execute_build_plan("D5", co + d5_off, SimWorld.Direction.EAST)
	for d3_off: Vector2i in [Vector2i(2, -6), Vector2i(4, -6)]:
		w.execute_build_plan("D3", co + d3_off, SimWorld.Direction.EAST)
	for d2b_off: Vector2i in [
		Vector2i(-4, 0), Vector2i(6, 0), Vector2i(2, -4),
		Vector2i(2, 6), Vector2i(-5, 5), Vector2i(8, 2),
	]:
		w.execute_build_plan("D2b", co + d2b_off, SimWorld.Direction.EAST, SimWorld.Layer.LAYER_AIR)

	# Mining -> Belt -> Core
	w.grid.set_deposit(co + Vector2i(-9, 0), "iron_ore")
	w.grid.set_deposit(co + Vector2i(-8, 0), "iron_ore")
	w.grid.set_deposit(co + Vector2i(-9, 1), "iron_ore")
	w.grid.set_deposit(co + Vector2i(-8, 1), "iron_ore")
	var k1_soak: int = w.execute_build_plan("K1", co + Vector2i(-9, 0), SimWorld.Direction.EAST)
	if k1_soak != -1:
		(w.entities[k1_soak] as Dictionary)["input_buffer"] = { "wood": 40 }
	for px: int in range(-7, 0):
		w.execute_build_plan("V1", co + Vector2i(px, 0), SimWorld.Direction.EAST)

	# 2. Fluid line (K3 -> V8a -> V10 tank)
	w.grid.set_deposit(co + Vector2i(0, -8), "water")
	w.grid.set_deposit(co + Vector2i(1, -8), "water")
	w.execute_build_plan("K3", co + Vector2i(0, -7), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V8a", co + Vector2i(0, -5), SimWorld.Direction.SOUTH, SimWorld.Layer.LAYER_FLUID)
	w.execute_build_plan("V10", co + Vector2i(0, -4), SimWorld.Direction.SOUTH, SimWorld.Layer.LAYER_FLUID)

	# 3. Reinforced defense ring: T7a walls, T9 repair projectors, W3/W4/W6/W1 turrets
	for wx: int in range(-11, 11):
		w.execute_build_plan("T7a", co + Vector2i(wx, -10), SimWorld.Direction.EAST)
		w.execute_build_plan("T7a", co + Vector2i(wx, 9), SimWorld.Direction.EAST)
	for wy: int in range(-9, 9):
		w.execute_build_plan("T7a", co + Vector2i(-11, wy), SimWorld.Direction.EAST)
		w.execute_build_plan("T7a", co + Vector2i(10, wy), SimWorld.Direction.EAST)

	var repair_eids: Array[int] = []
	for t9_off: Vector2i in [Vector2i(-2, 1), Vector2i(5, 1)]:
		var r_eid: int = w.execute_build_plan("T9", co + t9_off, SimWorld.Direction.EAST)
		if r_eid != -1:
			repair_eids.append(r_eid)
			(w.entities[r_eid] as Dictionary)["input_buffer"] = { "water": 20 }

	var defense_turrets: Array[Dictionary] = []
	for w3_off: Vector2i in [Vector2i(-3, -3), Vector2i(5, -3), Vector2i(-3, 3), Vector2i(5, 3)]:
		var eid3: int = w.execute_build_plan("W3", co + w3_off, SimWorld.Direction.EAST)
		if eid3 != -1:
			defense_turrets.append({ "eid": eid3, "ammo": "steel", "cap": 30, "coolant": "water" })
			(w.entities[eid3] as Dictionary)["input_buffer"] = { "steel": 30, "water": 10 }
	for w4_off: Vector2i in [Vector2i(-1, -3), Vector2i(2, -3), Vector2i(-3, -5), Vector2i(6, -5)]:
		var eid4: int = w.execute_build_plan("W4", co + w4_off, SimWorld.Direction.EAST)
		if eid4 != -1:
			defense_turrets.append({ "eid": eid4, "ammo": "lead_ingot", "cap": 30, "coolant": "water" })
			(w.entities[eid4] as Dictionary)["input_buffer"] = { "lead_ingot": 30, "water": 10 }
	for w6_off: Vector2i in [Vector2i(-4, 1), Vector2i(7, -2), Vector2i(7, 1), Vector2i(7, 3)]:
		var eid6: int = w.execute_build_plan("W6", co + w6_off, SimWorld.Direction.EAST)
		if eid6 != -1:
			defense_turrets.append({ "eid": eid6, "ammo": "explosive", "cap": 20, "coolant": "water" })
			(w.entities[eid6] as Dictionary)["input_buffer"] = { "explosive": 20, "water": 10 }
	for w1_off: Vector2i in [Vector2i(5, 0), Vector2i(-1, 1), Vector2i(0, 5), Vector2i(4, 5)]:
		var eid1: int = w.execute_build_plan("W1", co + w1_off, SimWorld.Direction.EAST)
		if eid1 != -1:
			defense_turrets.append({ "eid": eid1, "ammo": "iron_ingot", "cap": 20, "coolant": "" })
			(w.entities[eid1] as Dictionary)["input_buffer"] = { "iron_ingot": 20 }

	# Keep Core stocked for ammo/tests, keep drone safe near Core
	w.drone.position = Vector2((co.x + 2) * 32.0, (co.y + 2) * 32.0)

	var tick_us_samples: Array[int] = []
	tick_us_samples.resize(10000)
	var errors: Array[String] = []
	var max_wave_seen: int = 0
	var saveload_checks: int = 0
	var inv_checks: int = 0

	for t: int in range(1, 10001):
		# Keep turrets & fuel generators supplied during prolonged Wave 1-20 soak
		if t % 60 == 0:
			for dt_rec: Dictionary in defense_turrets:
				var teid: int = int(dt_rec["eid"])
				if w.entities.has(teid):
					var tent: Dictionary = w.entities[teid] as Dictionary
					var tib: Dictionary = tent.get("input_buffer", {}) as Dictionary
					tib[str(dt_rec["ammo"])] = int(dt_rec["cap"])
					var cid: String = str(dt_rec["coolant"])
					if not cid.is_empty():
						tib[cid] = 10
					tent["input_buffer"] = tib
			for g_eid: int in fuel_gens:
				if w.entities.has(g_eid):
					var gent: Dictionary = w.entities[g_eid] as Dictionary
					var gib: Dictionary = gent.get("input_buffer", {}) as Dictionary
					gib["coal"] = 40
					gent["input_buffer"] = gib
			for r_eid: int in repair_eids:
				if w.entities.has(r_eid):
					var rent: Dictionary = w.entities[r_eid] as Dictionary
					var rib: Dictionary = rent.get("input_buffer", {}) as Dictionary
					rib["water"] = 20
					rent["input_buffer"] = rib
		# Advance waves steadily so we reach/stress Wave-20 within 10,000 ticks
		if t % 350 == 1 and combat.wave_manager.in_prep:
			combat.wave_manager.call_next_wave_early(w)

		var t0: int = Time.get_ticks_usec()
		w.step_tick()
		var elapsed_us: int = Time.get_ticks_usec() - t0
		tick_us_samples[t - 1] = elapsed_us

		max_wave_seen = maxi(max_wave_seen, combat.wave_manager.current_wave_index)

		# Restore Core HP if overwhelmed during wave-20 stress so soak keeps testing all 10k ticks cleanly
		if combat.game_result == "DEFEAT":
			errors.append("Core defeated early at tick %d (wave %d)" % [t, max_wave_seen])
			break

		if t % 1000 == 0:
			var inv_err: String = _scan_world_invariants(w)
			inv_checks += 1
			if not inv_err.is_empty():
				errors.append("Invariant fail @t=%d: %s" % [t, inv_err])

			var sl_err: String = _verify_heavy_saveload_roundtrip(w)
			saveload_checks += 1
			if not sl_err.is_empty():
				errors.append("Save/Load fail @t=%d: %s" % [t, sl_err])

	# Compute latency percentiles
	var sample_count: int = w.tick_count
	if sample_count <= 0:
		sample_count = 1
	var used: Array[int] = tick_us_samples.slice(0, mini(sample_count, 10000))
	used.sort()
	var sum_us: float = 0.0
	for u: int in used:
		sum_us += float(u)
	var avg_ms: float = (sum_us / float(maxi(1, used.size()))) / 1000.0
	var p95_ms: float = float(used[mini(used.size() - 1, int(float(used.size()) * 0.95))]) / 1000.0
	var p99_ms: float = float(used[mini(used.size() - 1, int(float(used.size()) * 0.99))]) / 1000.0
	var max_ms: float = float(used[used.size() - 1]) / 1000.0

	var detail: String = (
		"ticks=%d max_wave=%d result=%s inv_checks=%d saveload_checks=%d | "
		+ "tick_ms(avg=%.3f, p95=%.3f, p99=%.3f, max=%.3f) | errors=%d %s"
	) % [
		w.tick_count, max_wave_seen, combat.game_result, inv_checks, saveload_checks,
		avg_ms, p95_ms, p99_ms, max_ms, errors.size(), "; ".join(errors)
	]
	_record("Test E (10k Soak + Wave-20 + Save/Load)", errors.is_empty(), detail)


func _scan_world_invariants(w: SimWorld) -> String:
	for k_var: Variant in w.core_inventory.keys():
		var v: float = float(w.core_inventory[k_var])
		if is_nan(v) or is_inf(v) or v < 0.0:
			return "core_inventory[%s]=%s" % [str(k_var), str(v)]

	for eid_var: Variant in w.entities.keys():
		var eid: int = int(eid_var)
		var ent: Dictionary = w.entities[eid] as Dictionary
		var hp: float = float(ent.get("hp", 0.0))
		if is_nan(hp) or is_inf(hp) or hp < 0.0:
			return "entity[%d].hp=%s" % [eid, str(hp)]
		for buf_key: String in ["input_buffer", "output_buffer", "storage"]:
			if not ent.has(buf_key) or not (ent[buf_key] is Dictionary):
				continue
			var buf: Dictionary = ent[buf_key] as Dictionary
			for rk_var: Variant in buf.keys():
				var rv: float = float(buf[rk_var])
				if is_nan(rv) or is_inf(rv) or rv < -0.0001:
					return "entity[%d].%s[%s]=%s" % [eid, buf_key, str(rk_var), str(rv)]
		var fa: float = float(ent.get("fluid_amount", 0.0))
		if is_nan(fa) or is_inf(fa) or fa < -0.0001:
			return "entity[%d].fluid_amount=%s" % [eid, str(fa)]

	for eid_var: Variant in w.fluids.pipes.keys():
		var fp: Dictionary = w.fluids.pipes[eid_var] as Dictionary
		var a: float = float(fp.get("amount", 0.0))
		if is_nan(a) or is_inf(a) or a < -0.0001:
			return "fluids.pipes[%s].amount=%s" % [str(eid_var), str(a)]

	return ""


func _total_fluid_amount(w: SimWorld) -> float:
	var tot: float = 0.0
	for fp_var: Variant in w.fluids.pipes.values():
		tot += float((fp_var as Dictionary).get("amount", 0.0))
	for jp_var: Variant in w.fluids.junction_pipes.values():
		var jp: Dictionary = jp_var as Dictionary
		for lane_key: String in ["horiz", "vert"]:
			if jp.has(lane_key) and jp[lane_key] is Dictionary:
				tot += float((jp[lane_key] as Dictionary).get("amount", 0.0))
	for ent_var: Variant in w.entities.values():
		var ent: Dictionary = ent_var as Dictionary
		for buf_key: String in ["input_buffer", "output_buffer"]:
			if not ent.has(buf_key) or not (ent[buf_key] is Dictionary):
				continue
			var buf: Dictionary = ent[buf_key] as Dictionary
			for rk_var: Variant in buf.keys():
				if SimPorts.is_resource_fluid(w, str(rk_var)):
					tot += float(buf[rk_var])
	return tot


func _verify_heavy_saveload_roundtrip(w: SimWorld) -> String:
	var err_s: Error = w.save_game(TMP_SAVE_PATH)
	if err_s != OK:
		return "save_game err=%d" % err_s

	var w2: SimWorld = SimWorld.new()
	if w2.load_data("res://data") != OK:
		return "w2.load_data failed"
	var c2: CombatSystem = CombatSystem.new()
	c2.load_data("res://data")
	w2.combat_system = c2

	var err_l: Error = w2.load_game(TMP_SAVE_PATH)
	if err_l != OK:
		return "load_game err=%d" % err_l

	if w.tick_count != w2.tick_count:
		return "tick_count mismatch: %d vs %d" % [w.tick_count, w2.tick_count]
	if w.entities.size() != w2.entities.size():
		return "entity count mismatch: %d vs %d" % [w.entities.size(), w2.entities.size()]

	for rk_var: Variant in w.core_inventory.keys():
		var rk: String = str(rk_var)
		var d: float = absf(float(w.core_inventory[rk_var]) - float(w2.core_inventory.get(rk, 0)))
		if d > 1e-4:
			return "core_inventory[%s] mismatch: %s vs %s" % [rk, str(w.core_inventory[rk_var]), str(w2.core_inventory.get(rk, 0))]
	for rk_var: Variant in w2.core_inventory.keys():
		if not w.core_inventory.has(rk_var) and float(w2.core_inventory[rk_var]) > 1e-4:
			return "extra core_inventory[%s]=%s in loaded save" % [str(rk_var), str(w2.core_inventory[rk_var])]

	var f1: float = _total_fluid_amount(w)
	var f2: float = _total_fluid_amount(w2)
	if absf(f1 - f2) > 1e-4:
		return "fluid total mismatch: %.5f vs %.5f" % [f1, f2]

	return ""
