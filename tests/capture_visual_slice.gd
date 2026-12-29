extends SceneTree

# Real-Rasterizer Visual Slice Screenshot Capture (Phòng 6 · QA & Verification)
# IMPORTANT: Must run WITHOUT --headless so Godot renders real pixels + HDR Bloom!
# Usage:
#   & "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --path c:\MInd --script res://tests/capture_visual_slice.gd
#   & "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --path c:\MInd --script res://tests/capture_visual_slice.gd -- --slice gate0_jx128
#   & "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --path c:\MInd --script res://tests/capture_visual_slice.gd -- --slice gate0_sharp
#   & "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --path c:\MInd --script res://tests/capture_visual_slice.gd -- --slice gate0_cyber
#   & "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --path c:\MInd --script res://tests/capture_visual_slice.gd -- --slice gate0_hd
#   & "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --path c:\MInd --script res://tests/capture_visual_slice.gd -- --slice final

const OUT_DIR: String = "res://qa-reports/screenshots"
const GATE0_HD_OUT_DIR: String = "res://qa-reports/screenshots/gate0_hd"
const GATE0_CYBER_OUT_DIR: String = "res://qa-reports/screenshots/gate0_cyber"
const GATE0_SHARP_OUT_DIR: String = "res://qa-reports/screenshots/gate0_sharp"
const GATE0_JX128_OUT_DIR: String = "res://qa-reports/screenshots/gate0_jx128"
const ART_LOCK_EARTHY_OUT_DIR: String = "res://qa-reports/screenshots/art_lock_earthy"
const UI_AUDIT_V5_OUT_DIR: String = "res://qa-reports/screenshots/ui_audit_v5"
const UI_AUDIT_V5_AFTER_OUT_DIR: String = "res://qa-reports/screenshots/ui_audit_v5_after"
const EARTHY_FINAL_OUT_DIR: String = "res://qa-reports/screenshots/earthy_final"
const V6_GATE_B_OUT_DIR: String = "res://qa-reports/screenshots/v6_gate_b"
const V6_FINAL_OUT_DIR: String = "res://qa-reports/screenshots/v6_final"
const V6_1_FINAL_OUT_DIR: String = "res://qa-reports/screenshots/v6_1_final"

var _ui_metrics: Dictionary = {}


func _initialize() -> void:
	var slice_mode: String = "v6_gate_b"
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i: int in range(args.size()):
		if args[i] == "--slice" and i + 1 < args.size():
			slice_mode = args[i + 1].to_lower()

	var target_dir: String = V6_GATE_B_OUT_DIR
	if slice_mode == "gate0_jx128":
		target_dir = GATE0_JX128_OUT_DIR
	elif slice_mode == "gate0_sharp":
		target_dir = GATE0_SHARP_OUT_DIR
	elif slice_mode == "gate0_cyber":
		target_dir = GATE0_CYBER_OUT_DIR
	elif slice_mode in ["gate0_hd", "gate0"]:
		target_dir = GATE0_HD_OUT_DIR
	elif slice_mode == "final":
		target_dir = OUT_DIR
	elif slice_mode == "art_lock_earthy":
		target_dir = ART_LOCK_EARTHY_OUT_DIR
	elif slice_mode == "ui_audit_v5":
		target_dir = UI_AUDIT_V5_OUT_DIR
	elif slice_mode == "ui_audit_v5_after":
		target_dir = UI_AUDIT_V5_AFTER_OUT_DIR
	elif slice_mode == "earthy_final":
		target_dir = EARTHY_FINAL_OUT_DIR
	elif slice_mode == "v6_gate_b":
		target_dir = V6_GATE_B_OUT_DIR
	elif slice_mode == "v6_final":
		target_dir = V6_FINAL_OUT_DIR
	elif slice_mode == "v6_1_final":
		target_dir = V6_1_FINAL_OUT_DIR
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(target_dir))

	var packed_scene: PackedScene = load("res://src/ui/main.tscn") as PackedScene
	if packed_scene == null:
		printerr("[CAPTURE FAIL] Could not load res://src/ui/main.tscn")
		quit(1)
		return

	var main_node: MainGame = packed_scene.instantiate() as MainGame
	if main_node == null:
		printerr("[CAPTURE FAIL] Could not instantiate MainGame")
		quit(1)
		return

	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_position(Vector2i(0, 0))
	_set_resolution(main_node, Vector2i(1920, 1080))

	get_root().add_child(main_node)
	await _wait_frames(12 if slice_mode in ["gate0_cyber", "gate0_sharp", "art_lock_earthy", "ui_audit_v5", "ui_audit_v5_after", "earthy_final", "v6_gate_b", "v6_final", "v6_1_final"] else 6)

	if slice_mode == "final":
		_capture_png(OUT_DIR.path_join("main_menu_1080p.png"))
	elif slice_mode == "v6_gate_b":
		_capture_png(target_dir.path_join("v6_menu_1080p.png"))
	elif slice_mode in ["v6_final", "v6_1_final"]:
		_capture_png(target_dir.path_join("v6_menu_1080p.png"))
		_set_resolution(main_node, Vector2i(1280, 720))
		await _wait_frames(8)
		_capture_png(target_dir.path_join("v6_menu_720p.png"))
		_set_resolution(main_node, Vector2i(1920, 1080))
		await _wait_frames(6)
	elif slice_mode == "art_lock_earthy":
		_capture_png(ART_LOCK_EARTHY_OUT_DIR.path_join("01_main_menu_1080p.png"))
	elif slice_mode in ["ui_audit_v5", "ui_audit_v5_after", "earthy_final"]:
		_capture_png(target_dir.path_join("01_main_menu_1080p.png"))
		if slice_mode != "earthy_final":
			_record_ui_shot_metrics("01_main_menu_1080p", main_node)
		_set_resolution(main_node, Vector2i(1280, 720))
		await _wait_frames(10)
		_capture_png(target_dir.path_join("02_main_menu_720p.png" if slice_mode == "earthy_final" else "01b_main_menu_720p.png"))
		if slice_mode != "earthy_final":
			_record_ui_shot_metrics("01b_main_menu_720p", main_node)
		_set_resolution(main_node, Vector2i(1920, 1080))
		await _wait_frames(6)
	elif slice_mode == "gate0_cyber":
		_capture_png(GATE0_CYBER_OUT_DIR.path_join("cyber_gate0_menu_1080p.png"))
	elif slice_mode == "gate0_sharp":
		_capture_png(GATE0_SHARP_OUT_DIR.path_join("sharp_gate0_menu_1080p.png"))

	# Start Sandbox game on seed 42 & stage showcase factory around C1 Core
	main_node.start_new_game(true, 42)
	if main_node.audio != null:
		main_node.audio.set_muted(true)
	main_node.input_ctrl.set_process(false)

	if slice_mode == "final":
		await _run_final_capture_sequence(main_node)
	elif slice_mode == "v6_gate_b":
		await _run_v6_gate_b_capture_sequence(main_node, target_dir)
	elif slice_mode == "v6_final":
		await _run_v6_final_capture_sequence(main_node, target_dir)
	elif slice_mode == "v6_1_final":
		await _run_v6_1_final_capture_sequence(main_node, target_dir)
	elif slice_mode == "art_lock_earthy":
		await _run_art_lock_earthy_capture_sequence(main_node, ART_LOCK_EARTHY_OUT_DIR)
	elif slice_mode in ["ui_audit_v5", "ui_audit_v5_after"]:
		await _run_ui_audit_v5_sequence(main_node, target_dir)
	elif slice_mode == "earthy_final":
		await _run_earthy_final_capture_sequence(main_node, EARTHY_FINAL_OUT_DIR)
	elif slice_mode == "gate0_jx128":
		await _run_gate0_jx128_capture_sequence(main_node, GATE0_JX128_OUT_DIR)
	elif slice_mode == "gate0_cyber":
		await _run_gate0_cyber_capture_sequence(main_node, GATE0_CYBER_OUT_DIR, "cyber_gate0")
	elif slice_mode == "gate0_sharp":
		await _run_gate0_cyber_capture_sequence(main_node, GATE0_SHARP_OUT_DIR, "sharp_gate0")
	else:
		await _run_gate0_hd_capture_sequence(main_node)

	# Clean exit
	get_root().remove_child(main_node)
	main_node.free()
	await process_frame
	print("[CAPTURE PASS] Screenshots written to %s" % ProjectSettings.globalize_path(target_dir))
	quit(0)


func _run_art_lock_earthy_capture_sequence(main_node: MainGame, out_dir: String) -> void:
	var w: SimWorld = main_node.world
	var co: Vector2i = w.core_origin

	# Resolve biome indices safely so arena shows strictly plains_forest + rocky_hills Diorama cliffs
	var plains_idx: int = 0
	var rocky_idx: int = -1
	for i: int in range(w.biomes_data.size()):
		var b_dict: Dictionary = w.biomes_data[i] as Dictionary
		var bid: String = str(b_dict.get("id", ""))
		if bid == "plains_forest":
			plains_idx = i
		elif bid == "rocky_hills":
			rocky_idx = i

	# Clear generous arena around C1 Core (ZERO legacy 32x32 buildings/props allowed inside view)
	for dy: int in range(-12, 14):
		for dx: int in range(-14, 22):
			var t := co + Vector2i(dx, dy)
			if not w.grid.in_bounds(t):
				continue
			w.grid.set_biome_index(t, plains_idx)
			w.fog.grid[t.y * w.grid.width + t.x] = SimWorld.FogState.VISIBLE
			if dx >= 0 and dx < 5 and dy >= 0 and dy < 5:
				continue
			w.grid.set_deposit(t, "")
			for l_i: int in [SimWorld.Layer.LAYER_FLUID, SimWorld.Layer.LAYER_GROUND, SimWorld.Layer.LAYER_AIR]:
				var eid: int = w.grid.get_entity_at(t, l_i)
				if eid > 0 and eid != w.core_entity_id:
					w.destroy_entity(eid)

	# Raise rocky_hills Diorama plateau along NW & NE edges to show stepped cliffs + SE shadow!
	if rocky_idx >= 0:
		for dy: int in range(-10, -4):
			for dx: int in range(-10, -1):
				var t := co + Vector2i(dx, dy)
				if w.grid.in_bounds(t):
					w.grid.set_biome_index(t, rocky_idx)
		for dy: int in range(-10, -4):
			for dx: int in range(8, 17):
				var t := co + Vector2i(dx, dy)
				if w.grid.in_bounds(t):
					w.grid.set_biome_index(t, rocky_idx)
		for dy: int in range(7, 12):
			for dx: int in range(6, 15):
				var t := co + Vector2i(dx, dy)
				if w.grid.in_bounds(t):
					w.grid.set_biome_index(t, rocky_idx)

	# Water pond (SW) with crisp shore edges
	for pt: Vector2i in [
		Vector2i(-6, 3), Vector2i(-5, 3), Vector2i(-4, 3),
		Vector2i(-7, 4), Vector2i(-6, 4), Vector2i(-5, 4), Vector2i(-4, 4), Vector2i(-3, 4),
		Vector2i(-6, 5), Vector2i(-5, 5), Vector2i(-4, 5), Vector2i(-3, 5),
		Vector2i(-5, 6), Vector2i(-4, 6),
	]:
		w.grid.set_deposit(co + pt, "water")

	# Deposits (ALL 19 deposit_*.png are 64x64; showcase key ores + extra sample row along south)
	for dy: int in range(2):
		for dx: int in range(2):
			w.grid.set_deposit(co + Vector2i(8 + dx, -3 + dy), "iron_ore")
	var copper_tile := co + Vector2i(2, -3)
	w.grid.set_deposit(copper_tile, "copper_ore")
	w.grid.set_deposit(copper_tile + Vector2i(1, 0), "copper_ore")
	w.grid.set_deposit(copper_tile + Vector2i(0, -1), "copper_ore")
	w.grid.set_deposit(co + Vector2i(-4, -2), "coal")
	w.grid.set_deposit(co + Vector2i(-3, -2), "coal")
	w.grid.set_deposit(co + Vector2i(-5, 0), "stone")
	w.grid.set_deposit(co + Vector2i(-4, 0), "stone")
	w.grid.set_deposit(co + Vector2i(-2, -3), "wood")
	w.grid.set_deposit(co + Vector2i(-2, -2), "wood")
	# Extra earthy deposits showcase strip (south-west meadow)
	var extra_deps: Array[String] = ["tin_ore", "lead_ore", "sulfur", "clay", "sand", "salt", "limestone", "resin", "crude_oil"]
	for i: int in range(extra_deps.size()):
		w.grid.set_deposit(co + Vector2i(-2 + i, 8), extra_deps[i])

	# Connected gravel_road courtyard (below C1 & beside pipes)
	w.core_try_insert("gravel", 200)
	for gx: int in range(-1, 6):
		w.place_gravel_road(co + Vector2i(gx, 5))
		w.place_gravel_road(co + Vector2i(gx, 6))
	w.place_gravel_road(co + Vector2i(2, 7))
	w.place_gravel_road(co + Vector2i(3, 7))

	main_node.renderer.rebuild_terrain_cache()

	# ED-04 Slice ONLY (NO D4 or any legacy 32x32 building!)
	# 1. K1 (iron_ore) -> V1 bend_r, straight, t_r, t_l, cross + V1_dock -> M1 -> V1 -> C1 Core
	var k1_eid: int = w.execute_build_plan("K1", co + Vector2i(8, -3), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V1", co + Vector2i(8, -1), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V1", co + Vector2i(8, 0), SimWorld.Direction.WEST)
	w.execute_build_plan("V1", co + Vector2i(7, 0), SimWorld.Direction.WEST)
	w.execute_build_plan("V1", co + Vector2i(6, 0), SimWorld.Direction.WEST)
	var m1_eid: int = w.execute_build_plan("M1", co + Vector2i(6, 2), SimWorld.Direction.WEST)
	if m1_eid > 0:
		w.set_building_recipe(m1_eid, "m1_iron_ingot")
	w.execute_build_plan("V1", co + Vector2i(5, 2), SimWorld.Direction.WEST)

	# V1 junction gallery (bend_l, bend_r, t_l, t_r, cross)
	w.execute_build_plan("V1", co + Vector2i(9, 2), SimWorld.Direction.NORTH)
	w.execute_build_plan("V1", co + Vector2i(9, 1), SimWorld.Direction.EAST)
	w.execute_build_plan("V1", co + Vector2i(10, 1), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V1", co + Vector2i(7, 1), SimWorld.Direction.NORTH)
	w.execute_build_plan("V1", co + Vector2i(7, -1), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V1", co + Vector2i(6, 1), SimWorld.Direction.NORTH)
	w.execute_build_plan("V1", co + Vector2i(9, 0), SimWorld.Direction.WEST)

	# V4 2-level crossing
	w.execute_build_plan("V1", co + Vector2i(5, 4), SimWorld.Direction.EAST)
	w.execute_build_plan("V4", co + Vector2i(6, 4), SimWorld.Direction.EAST)
	w.execute_build_plan("V1", co + Vector2i(7, 4), SimWorld.Direction.EAST)
	w.execute_build_plan("V1", co + Vector2i(6, 5), SimWorld.Direction.SOUTH)

	# V5 Splitter & Filter
	var v5_eid: int = w.execute_build_plan("V5", co + Vector2i(8, 4), SimWorld.Direction.EAST)
	if v5_eid > 0:
		var v5_ent: Dictionary = w.get_entity(v5_eid)
		v5_ent["v5_mode"] = "filter"
		v5_ent["filter_item"] = "iron_ore"
	w.execute_build_plan("V1", co + Vector2i(9, 4), SimWorld.Direction.EAST)
	w.execute_build_plan("V1", co + Vector2i(8, 5), SimWorld.Direction.SOUTH)

	# V6 Bridge over belt
	w.execute_build_plan("V1", co + Vector2i(4, -3), SimWorld.Direction.EAST)
	w.execute_build_plan("V6", co + Vector2i(5, -3), SimWorld.Direction.EAST)
	w.execute_build_plan("V1", co + Vector2i(6, -3), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V6", co + Vector2i(8, -3), SimWorld.Direction.EAST)
	w.execute_build_plan("V1", co + Vector2i(9, -3), SimWorld.Direction.EAST)

	# V7 Unloader south of Core
	var v7_eid: int = w.execute_build_plan("V7", co + Vector2i(1, 5), SimWorld.Direction.SOUTH)
	if v7_eid > 0:
		var v7_ent: Dictionary = w.get_entity(v7_eid)
		v7_ent["filter_item"] = "iron_ore"
	w.execute_build_plan("V1", co + Vector2i(1, 6), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V1", co + Vector2i(1, 7), SimWorld.Direction.EAST)

	# Layer 0 V8b (6 shapes) + V9 valve + conflict cap (water vs crude_oil)
	var pipe_water: Array[Dictionary] = [
		{ "t": co + Vector2i(-2, 4), "d": SimWorld.Direction.EAST },
		{ "t": co + Vector2i(-1, 4), "d": SimWorld.Direction.NORTH },
		{ "t": co + Vector2i(-1, 3), "d": SimWorld.Direction.NORTH },
		{ "t": co + Vector2i(-1, 2), "d": SimWorld.Direction.EAST },
		{ "t": co + Vector2i(0, 2), "d": SimWorld.Direction.EAST },
		{ "t": co + Vector2i(1, 2), "d": SimWorld.Direction.EAST },
		{ "t": co + Vector2i(1, 3), "d": SimWorld.Direction.NORTH },
		{ "t": co + Vector2i(2, 2), "d": SimWorld.Direction.EAST },
		{ "t": co + Vector2i(1, 1), "d": SimWorld.Direction.SOUTH },
	]
	var water_peids: Array[int] = []
	for pd: Dictionary in pipe_water:
		var peid: int = w.execute_build_plan("V8b", pd["t"] as Vector2i, int(pd["d"]))
		if peid > 0:
			water_peids.append(peid)
			var ent: Dictionary = w.get_entity(peid)
			ent["fluid_id"] = "water"
			ent["fluid_amount"] = 14.0
			w.fluids.try_insert_fluid(w, peid, "water", 10.0, int(pd["d"]))
	var v9_eid: int = w.execute_build_plan("V9", co + Vector2i(3, 2), SimWorld.Direction.EAST)
	if v9_eid > 0:
		var v9_ent: Dictionary = w.get_entity(v9_eid)
		v9_ent["fluid_id"] = "water"
		v9_ent["fluid_amount"] = 14.0
		w.fluids.try_insert_fluid(w, v9_eid, "water", 10.0, SimWorld.Direction.EAST)
	var oil_peids: Array[int] = []
	for ox: int in [4, 5, 6]:
		var oeid: int = w.execute_build_plan("V8b", co + Vector2i(ox, 2), SimWorld.Direction.EAST)
		if oeid > 0:
			oil_peids.append(oeid)
			var oent: Dictionary = w.get_entity(oeid)
			oent["fluid_id"] = "crude_oil"
			oent["fluid_amount"] = 14.0
			w.fluids.try_insert_fluid(w, oeid, "crude_oil", 10.0, SimWorld.Direction.EAST)

	# Connected T1b fortress wall (atlas 0..15) + W1 turrets
	for wy: int in range(-2, 6):
		w.execute_build_plan("T1b", co + Vector2i(12, wy), SimWorld.Direction.EAST)
	w.execute_build_plan("T1b", co + Vector2i(11, -2), SimWorld.Direction.EAST)
	w.execute_build_plan("T1b", co + Vector2i(10, -2), SimWorld.Direction.EAST)
	w.execute_build_plan("T1b", co + Vector2i(11, 5), SimWorld.Direction.EAST)
	w.execute_build_plan("T1b", co + Vector2i(11, 2), SimWorld.Direction.EAST)
	w.execute_build_plan("T1b", co + Vector2i(13, 0), SimWorld.Direction.EAST)
	w.execute_build_plan("T1b", co + Vector2i(14, 3), SimWorld.Direction.EAST)
	var w1_a: int = w.execute_build_plan("W1", co + Vector2i(11, 0), SimWorld.Direction.EAST)
	var w1_b: int = w.execute_build_plan("W1", co + Vector2i(11, 4), SimWorld.Direction.EAST)
	if w1_a > 0:
		(w.get_entity(w1_a)["input_buffer"] as Dictionary)["stone"] = 25
	if w1_b > 0:
		(w.get_entity(w1_b)["input_buffer"] as Dictionary)["stone"] = 25

	# PlayerDrone mining copper_ore
	w.drone.position = (Vector2(co) + Vector2(1.4, -1.6)) * SimWorld.TILE_SIZE
	w.drone.last_aim_angle = (Vector2(copper_tile) + Vector2(0.5, 0.5) - (Vector2(co) + Vector2(1.4, -1.6))).angle()
	w.core_try_insert("iron_ore", 100)
	w.core_try_insert("coal", 40)

	# Warm up simulation so ore flows & M1 runs
	for t: int in range(90):
		w.set_player_drone_input(Vector2.ZERO, copper_tile, Vector2.INF, false, true)
		_keep_hero_factory_alive(w, k1_eid, m1_eid)
		for peid: int in water_peids:
			if w.entities.has(peid):
				(w.get_entity(peid) as Dictionary)["fluid_id"] = "water"
				(w.get_entity(peid) as Dictionary)["fluid_amount"] = 14.0
		if v9_eid > 0 and w.entities.has(v9_eid):
			(w.get_entity(v9_eid) as Dictionary)["fluid_id"] = "water"
			(w.get_entity(v9_eid) as Dictionary)["fluid_amount"] = 14.0
		for oeid: int in oil_peids:
			if w.entities.has(oeid):
				(w.get_entity(oeid) as Dictionary)["fluid_id"] = "crude_oil"
				(w.get_entity(oeid) as Dictionary)["fluid_amount"] = 14.0
		w.step_tick()
		if t % 12 == 0 and main_node.vfx_manager != null and m1_eid > 0:
			var m1_ent: Dictionary = w.get_entity(m1_eid)
			if not m1_ent.is_empty():
				var m1_org: Vector2i = m1_ent.get("origin", Vector2i.ZERO) as Vector2i
				main_node.vfx_manager.call("spawn_smoke", (Vector2(m1_org) + Vector2(1.0, 0.7)) * SimWorld.TILE_SIZE)

	var wide_center: Vector2 = (Vector2(co) + Vector2(4.6, 1.8)) * SimWorld.TILE_SIZE
	var close_center: Vector2 = (Vector2(co) + Vector2(6.5, 1.6)) * SimWorld.TILE_SIZE
	var xray_center: Vector2 = (Vector2(co) + Vector2(2.6, 2.2)) * SimWorld.TILE_SIZE
	main_node.hud.set_freecam_state(true)
	await _wait_frames(10)

	# 2. 02_gameplay_1_0x_1080p.png (1920x1080, zoom 1.0x)
	main_node.camera.set_zoom_index(2)
	main_node.camera.zoom = Vector2(1.0, 1.0)
	main_node.camera.focus_world_pos(wide_center, true)
	for _f: int in range(8):
		w.set_player_drone_input(Vector2.ZERO, copper_tile, Vector2.INF, false, true)
		_keep_hero_factory_alive(w, k1_eid, m1_eid)
		await process_frame
	_capture_png(out_dir.path_join("02_gameplay_1_0x_1080p.png"))

	# 3. 03_gameplay_1_5x_1080p.png (1920x1080, zoom 1.5x)
	main_node.camera.set_zoom_index(4)
	main_node.camera.zoom = Vector2(1.5, 1.5)
	main_node.camera.focus_world_pos(close_center, true)
	for _f: int in range(8):
		_keep_hero_factory_alive(w, k1_eid, m1_eid)
		await process_frame
	_capture_png(out_dir.path_join("03_gameplay_1_5x_1080p.png"))

	# 4. 04_gameplay_2_0x_1080p.png (1920x1080, zoom 2.0x)
	main_node.camera.set_zoom_index(5)
	main_node.camera._target_zoom = 2.0
	main_node.camera.zoom = Vector2(2.0, 2.0)
	main_node.camera.focus_world_pos(close_center, true)
	for _f: int in range(8):
		_keep_hero_factory_alive(w, k1_eid, m1_eid)
		await process_frame
	_capture_png(out_dir.path_join("04_gameplay_2_0x_1080p.png"))

	# 5. 05_xray_1080p.png (1920x1080, zoom 1.5x, Tab X-Ray showing V8b + V9)
	main_node.camera.set_zoom_index(4)
	main_node.camera.zoom = Vector2(1.5, 1.5)
	main_node.camera.focus_world_pos(xray_center, true)
	main_node.input_ctrl.toggle_xray()
	for _f: int in range(8):
		_keep_hero_factory_alive(w, k1_eid, m1_eid)
		await process_frame
	_capture_png(out_dir.path_join("05_xray_1080p.png"))
	main_node.input_ctrl.toggle_xray()
	await _wait_frames(3)

	# 6. 06_gameplay_720p.png (1280x720, zoom 1.0x — HUD 1 row, BuildBar, Minimap)
	main_node.camera.set_zoom_index(2)
	main_node.camera.zoom = Vector2(1.0, 1.0)
	main_node.camera.focus_world_pos(wide_center, true)
	_set_resolution(main_node, Vector2i(1280, 720))
	for _f: int in range(8):
		_keep_hero_factory_alive(w, k1_eid, m1_eid)
		await process_frame
	_capture_png(out_dir.path_join("06_gameplay_720p.png"))


func _run_gate0_jx128_capture_sequence(main_node: MainGame, out_dir: String) -> void:
	var w: SimWorld = main_node.world
	var co: Vector2i = w.core_origin

	# Clear generous arena around C1 Core
	for dy: int in range(-8, 11):
		for dx: int in range(-9, 17):
			if dx >= 0 and dx < 5 and dy >= 0 and dy < 5:
				continue
			var t := co + Vector2i(dx, dy)
			if w.grid.in_bounds(t):
				w.grid.set_deposit(t, "")
				for l_i: int in [SimWorld.Layer.LAYER_FLUID, SimWorld.Layer.LAYER_GROUND, SimWorld.Layer.LAYER_AIR]:
					var eid: int = w.grid.get_entity_at(t, l_i)
					if eid > 0 and eid != w.core_entity_id:
						w.destroy_entity(eid)

	# Water pond (SW), deposits around base
	for pt: Vector2i in [
		Vector2i(-6, 3), Vector2i(-5, 3), Vector2i(-4, 3),
		Vector2i(-7, 4), Vector2i(-6, 4), Vector2i(-5, 4), Vector2i(-4, 4), Vector2i(-3, 4),
		Vector2i(-6, 5), Vector2i(-5, 5), Vector2i(-4, 5), Vector2i(-3, 5),
		Vector2i(-5, 6), Vector2i(-4, 6),
	]:
		w.grid.set_deposit(co + pt, "water")

	# Deposits: iron_ore under K1, copper_ore for drone, coal, stone, wood
	for dy: int in range(2):
		for dx: int in range(2):
			w.grid.set_deposit(co + Vector2i(8 + dx, -3 + dy), "iron_ore")
	var copper_tile := co + Vector2i(2, -3)
	w.grid.set_deposit(copper_tile, "copper_ore")
	w.grid.set_deposit(copper_tile + Vector2i(1, 0), "copper_ore")
	w.grid.set_deposit(copper_tile + Vector2i(0, -1), "copper_ore")
	w.grid.set_deposit(co + Vector2i(-4, -2), "coal")
	w.grid.set_deposit(co + Vector2i(-3, -2), "coal")
	w.grid.set_deposit(co + Vector2i(-5, 0), "stone")
	w.grid.set_deposit(co + Vector2i(-4, 0), "stone")
	w.grid.set_deposit(co + Vector2i(-2, -3), "wood")
	w.grid.set_deposit(co + Vector2i(-2, -2), "wood")

	# Connected gravel_road courtyard (below C1 & beside pipes)
	w.core_try_insert("gravel", 200)
	for gx: int in range(-1, 6):
		w.place_gravel_road(co + Vector2i(gx, 5))
		w.place_gravel_road(co + Vector2i(gx, 6))
	w.place_gravel_road(co + Vector2i(2, 7))
	w.place_gravel_road(co + Vector2i(3, 7))

	main_node.renderer.rebuild_terrain_cache()

	# 1. K1 (iron_ore) -> V1 bend_r, straight, t_r -> M1 -> V1 -> C1 Core
	var k1_eid: int = w.execute_build_plan("K1", co + Vector2i(8, -3), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V1", co + Vector2i(8, -1), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V1", co + Vector2i(8, 0), SimWorld.Direction.WEST)   # bend_r (from N/back? wait N->W is bend_r!)
	w.execute_build_plan("V1", co + Vector2i(7, 0), SimWorld.Direction.WEST)   # t_l / t_r when fed from below
	w.execute_build_plan("V1", co + Vector2i(6, 0), SimWorld.Direction.WEST)
	var m1_eid: int = w.execute_build_plan("M1", co + Vector2i(5, -2), SimWorld.Direction.SOUTH) # wait 2x2 at (5,-2) occupies (5..6, -2..-1)
	if m1_eid > 0:
		w.set_building_recipe(m1_eid, "m1_iron_ingot")
	# Place M1 clearly at (6, 2) facing WEST -> V1 (5,2) -> C1 Core
	if m1_eid > 0:
		w.destroy_entity(m1_eid)
	m1_eid = w.execute_build_plan("M1", co + Vector2i(6, 2), SimWorld.Direction.WEST)
	if m1_eid > 0:
		w.set_building_recipe(m1_eid, "m1_iron_ingot")
	w.execute_build_plan("V1", co + Vector2i(5, 2), SimWorld.Direction.WEST) # magnetic dock out -> C1, dock in <- M1!

	# 2. V1 bend_l, bend_r, t_l, t_r, cross showcase directly east of C1 (y = -1..4, x = 5..11)
	# bend_l at (9, 1) dir EAST fed from SOUTH (9,2)
	w.execute_build_plan("V1", co + Vector2i(9, 2), SimWorld.Direction.NORTH)
	w.execute_build_plan("V1", co + Vector2i(9, 1), SimWorld.Direction.EAST)   # bend_l (left side from E is N? wait left of E is N, right of E is S)
	w.execute_build_plan("V1", co + Vector2i(10, 1), SimWorld.Direction.SOUTH)
	# cross at (7, 0): back=(8,0)W, left=(7,1)N, right=(7,-1)S -> both sides feed (7,0)!
	w.execute_build_plan("V1", co + Vector2i(7, 1), SimWorld.Direction.NORTH)
	w.execute_build_plan("V1", co + Vector2i(7, -1), SimWorld.Direction.SOUTH)
	# t_l at (6, 0): back=(7,0)W, left=(6,1)N (facing N into (6,0))
	w.execute_build_plan("V1", co + Vector2i(6, 1), SimWorld.Direction.NORTH)
	# t_r at (8, 0): dir WEST -> right of W is N (8,-1) already K1 feeding SOUTH into (8,0)! And let's also feed (9,0)W -> back
	w.execute_build_plan("V1", co + Vector2i(9, 0), SimWorld.Direction.WEST)

	# 3. V4 2-level crossing at (6, 4) with orthogonal belts crossing
	w.execute_build_plan("V1", co + Vector2i(5, 4), SimWorld.Direction.EAST)
	w.execute_build_plan("V4", co + Vector2i(6, 4), SimWorld.Direction.EAST)
	w.execute_build_plan("V1", co + Vector2i(7, 4), SimWorld.Direction.EAST)
	w.execute_build_plan("V1", co + Vector2i(6, 3), SimWorld.Direction.SOUTH) # Note: under M1 if (6,2), clear lane south
	w.execute_build_plan("V1", co + Vector2i(6, 5), SimWorld.Direction.SOUTH)

	# 4. V5 Splitter & Filter Mode with resource badge
	var v5_eid: int = w.execute_build_plan("V5", co + Vector2i(8, 4), SimWorld.Direction.EAST)
	if v5_eid > 0:
		var v5_ent: Dictionary = w.get_entity(v5_eid)
		v5_ent["v5_mode"] = "filter"
		v5_ent["filter_item"] = "iron_ore"
	w.execute_build_plan("V1", co + Vector2i(9, 4), SimWorld.Direction.EAST)
	w.execute_build_plan("V1", co + Vector2i(8, 5), SimWorld.Direction.SOUTH)

	# 5. V6 Bridge spanning 3 tiles over another belt (x = 5..8, y = -3)
	w.execute_build_plan("V1", co + Vector2i(4, -3), SimWorld.Direction.EAST)
	w.execute_build_plan("V6", co + Vector2i(5, -3), SimWorld.Direction.EAST)
	w.execute_build_plan("V1", co + Vector2i(6, -3), SimWorld.Direction.SOUTH) # belt passing UNDER bridge!
	w.execute_build_plan("V6", co + Vector2i(8, -3), SimWorld.Direction.EAST)
	w.execute_build_plan("V1", co + Vector2i(9, -3), SimWorld.Direction.EAST)

	# 6. V7 Unloader next to C1 Core (south side) pulling iron_ore with live badge
	var v7_eid: int = w.execute_build_plan("V7", co + Vector2i(1, 5), SimWorld.Direction.SOUTH)
	if v7_eid > 0:
		var v7_ent: Dictionary = w.get_entity(v7_eid)
		v7_ent["filter_item"] = "iron_ore"
	w.execute_build_plan("V1", co + Vector2i(1, 6), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V1", co + Vector2i(1, 7), SimWorld.Direction.EAST)

	# 7. Layer 0 V8b glass pipes (bend_l, bend_r, t_l) + V9 1-way valve + RED CONFLICT CAP (water vs crude_oil)
	var pipe_water: Array[Dictionary] = [
		{ "t": co + Vector2i(-2, 4), "d": SimWorld.Direction.EAST },
		{ "t": co + Vector2i(-1, 4), "d": SimWorld.Direction.NORTH }, # bend_l
		{ "t": co + Vector2i(-1, 3), "d": SimWorld.Direction.NORTH },
		{ "t": co + Vector2i(-1, 2), "d": SimWorld.Direction.EAST },  # bend_r
		{ "t": co + Vector2i(0, 2), "d": SimWorld.Direction.EAST },
		{ "t": co + Vector2i(1, 2), "d": SimWorld.Direction.EAST },   # t_l when fed from (1,3)
		{ "t": co + Vector2i(1, 3), "d": SimWorld.Direction.NORTH },
		{ "t": co + Vector2i(2, 2), "d": SimWorld.Direction.EAST },
	]
	var water_peids: Array[int] = []
	for pd: Dictionary in pipe_water:
		var peid: int = w.execute_build_plan("V8b", pd["t"] as Vector2i, int(pd["d"]))
		if peid > 0:
			water_peids.append(peid)
			var ent: Dictionary = w.get_entity(peid)
			ent["fluid_id"] = "water"
			ent["fluid_amount"] = 14.0
			w.fluids.try_insert_fluid(w, peid, "water", 10.0, int(pd["d"]))
	# V9 1-way valve
	var v9_eid: int = w.execute_build_plan("V9", co + Vector2i(3, 2), SimWorld.Direction.EAST)
	if v9_eid > 0:
		var v9_ent: Dictionary = w.get_entity(v9_eid)
		v9_ent["fluid_id"] = "water"
		v9_ent["fluid_amount"] = 14.0
		w.fluids.try_insert_fluid(w, v9_eid, "water", 10.0, SimWorld.Direction.EAST)
	# Mismatched crude_oil pipe directly after V9 (4,2) to trigger red conflict cap #F43F5E!
	var oil_peids: Array[int] = []
	for ox: int in [4, 5, 6]:
		var oeid: int = w.execute_build_plan("V8b", co + Vector2i(ox, 2), SimWorld.Direction.EAST)
		if oeid > 0:
			oil_peids.append(oeid)
			var oent: Dictionary = w.get_entity(oeid)
			oent["fluid_id"] = "crude_oil"
			oent["fluid_amount"] = 14.0
			w.fluids.try_insert_fluid(w, oeid, "crude_oil", 10.0, SimWorld.Direction.EAST)

	# 8. Connected T1b fortress perimeter (corners, T-junction, straight, isolated pillar) + W1 turret + D4 diode
	for wy: int in range(-2, 6):
		w.execute_build_plan("T1b", co + Vector2i(12, wy), SimWorld.Direction.EAST)
	w.execute_build_plan("T1b", co + Vector2i(11, -2), SimWorld.Direction.EAST)
	w.execute_build_plan("T1b", co + Vector2i(10, -2), SimWorld.Direction.EAST)
	w.execute_build_plan("T1b", co + Vector2i(11, 5), SimWorld.Direction.EAST)
	w.execute_build_plan("T1b", co + Vector2i(11, 2), SimWorld.Direction.EAST)  # T-junction off east wall
	w.execute_build_plan("T1b", co + Vector2i(13, 0), SimWorld.Direction.EAST)  # Isolated pillar? No, adjacent to (12,0)
	w.execute_build_plan("T1b", co + Vector2i(14, 3), SimWorld.Direction.EAST)  # Truly isolated pillar (mask 0)
	var w1_a: int = w.execute_build_plan("W1", co + Vector2i(11, 0), SimWorld.Direction.EAST)
	var w1_b: int = w.execute_build_plan("W1", co + Vector2i(11, 4), SimWorld.Direction.EAST)
	if w1_a > 0:
		(w.get_entity(w1_a)["input_buffer"] as Dictionary)["stone"] = 25
	if w1_b > 0:
		(w.get_entity(w1_b)["input_buffer"] as Dictionary)["stone"] = 25
	w.execute_build_plan("D4", co + Vector2i(5, 0), SimWorld.Direction.EAST)

	# PlayerDrone mining copper_ore
	w.drone.position = (Vector2(co) + Vector2(1.4, -1.6)) * SimWorld.TILE_SIZE
	w.drone.last_aim_angle = (Vector2(copper_tile) + Vector2(0.5, 0.5) - (Vector2(co) + Vector2(1.4, -1.6))).angle()
	w.core_try_insert("iron_ore", 100)
	w.core_try_insert("coal", 40)

	# Warm up simulation so belts carry ore, pipes stay filled, and M1 smelts
	for t: int in range(90):
		w.set_player_drone_input(Vector2.ZERO, copper_tile, Vector2.INF, false, true)
		_keep_hero_factory_alive(w, k1_eid, m1_eid)
		for peid: int in water_peids:
			if w.entities.has(peid):
				(w.get_entity(peid) as Dictionary)["fluid_id"] = "water"
				(w.get_entity(peid) as Dictionary)["fluid_amount"] = 14.0
		if v9_eid > 0 and w.entities.has(v9_eid):
			(w.get_entity(v9_eid) as Dictionary)["fluid_id"] = "water"
			(w.get_entity(v9_eid) as Dictionary)["fluid_amount"] = 14.0
		for oeid: int in oil_peids:
			if w.entities.has(oeid):
				(w.get_entity(oeid) as Dictionary)["fluid_id"] = "crude_oil"
				(w.get_entity(oeid) as Dictionary)["fluid_amount"] = 14.0
		w.step_tick()
		if t % 12 == 0 and main_node.vfx_manager != null and m1_eid > 0:
			var m1_ent: Dictionary = w.get_entity(m1_eid)
			if not m1_ent.is_empty():
				var m1_org: Vector2i = m1_ent.get("origin", Vector2i.ZERO) as Vector2i
				main_node.vfx_manager.call("spawn_smoke", (Vector2(m1_org) + Vector2(1.0, 0.7)) * SimWorld.TILE_SIZE)

	var wide_center: Vector2 = (Vector2(co) + Vector2(5.2, 2.0)) * SimWorld.TILE_SIZE
	var close_center: Vector2 = (Vector2(co) + Vector2(6.5, 1.8)) * SimWorld.TILE_SIZE
	var xray_center: Vector2 = (Vector2(co) + Vector2(2.6, 2.4)) * SimWorld.TILE_SIZE
	main_node.hud.set_freecam_state(true)
	await _wait_frames(10)

	# 1. jx128_zoom_100.png (1920x1080, 1.0x)
	main_node.camera.set_zoom_index(2)
	main_node.camera.zoom = Vector2(1.0, 1.0)
	main_node.camera.focus_world_pos(wide_center, true)
	for _f: int in range(8):
		w.set_player_drone_input(Vector2.ZERO, copper_tile, Vector2.INF, false, true)
		_keep_hero_factory_alive(w, k1_eid, m1_eid)
		await process_frame
	_capture_png(out_dir.path_join("jx128_zoom_100.png"))

	# 2. jx128_zoom_150.png (1920x1080, 1.5x)
	main_node.camera.set_zoom_index(4)
	main_node.camera.zoom = Vector2(1.5, 1.5)
	main_node.camera.focus_world_pos(close_center, true)
	for _f: int in range(8):
		_keep_hero_factory_alive(w, k1_eid, m1_eid)
		await process_frame
	_capture_png(out_dir.path_join("jx128_zoom_150.png"))

	# 3. jx128_zoom_225.png (1920x1080, 2.25x ultra close-up)
	main_node.camera.set_zoom_index(6)
	main_node.camera._target_zoom = 2.25
	main_node.camera.zoom = Vector2(2.25, 2.25)
	main_node.camera.focus_world_pos(close_center, true)
	for _f: int in range(8):
		_keep_hero_factory_alive(w, k1_eid, m1_eid)
		await process_frame
	_capture_png(out_dir.path_join("jx128_zoom_225.png"))

	# 4. jx128_xray_150.png (1920x1080, 1.5x Tab X-Ray — V8b curved pipes, V9 valve, V6 beam, RED conflict cap)
	main_node.camera.set_zoom_index(4)
	main_node.camera.zoom = Vector2(1.5, 1.5)
	main_node.camera.focus_world_pos(xray_center, true)
	main_node.input_ctrl.toggle_xray()
	for _f: int in range(8):
		_keep_hero_factory_alive(w, k1_eid, m1_eid)
		await process_frame
	_capture_png(out_dir.path_join("jx128_xray_150.png"))
	main_node.input_ctrl.toggle_xray()
	await _wait_frames(3)

	# 5. jx128_720p.png (1280x720, HUD + BuildBar + icons)
	main_node.camera.set_zoom_index(2)
	main_node.camera.zoom = Vector2(1.0, 1.0)
	main_node.camera.focus_world_pos(wide_center, true)
	_set_resolution(main_node, Vector2i(1280, 720))
	for _f: int in range(8):
		_keep_hero_factory_alive(w, k1_eid, m1_eid)
		await process_frame
	_capture_png(out_dir.path_join("jx128_720p.png"))


func _run_gate0_cyber_capture_sequence(main_node: MainGame, out_dir: String, prefix: String) -> void:
	var stage_info: Dictionary = _stage_hero_factory(main_node)
	var copper_tile: Vector2i = stage_info["copper_tile"] as Vector2i
	var m1_eid: int = int(stage_info["m1_eid"])
	var k1_eid: int = int(stage_info["k1_eid"])
	var co: Vector2i = main_node.world.core_origin

	# Ensure extra Layer 0 pipes sit underneath Layer 1 belts so X-Ray Tab clearly shows underground pipes
	var w: SimWorld = main_node.world
	for px: int in range(5, 9):
		w.execute_build_plan("V8b", co + Vector2i(px, 3), SimWorld.Direction.EAST)
	w.execute_build_plan("V8a", co + Vector2i(8, 1), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V8a", co + Vector2i(8, 2), SimWorld.Direction.SOUTH)

	# Warm up factory so ore rides V1 belts, M1 glows/smokes, K1 rotates, PlayerDrone mines copper
	for t: int in range(95):
		w.set_player_drone_input(Vector2.ZERO, copper_tile, Vector2.INF, false, true)
		_keep_hero_factory_alive(w, k1_eid, m1_eid)
		w.step_tick()
		if t % 12 == 0 and main_node.vfx_manager != null:
			var m1_ent: Dictionary = w.get_entity(m1_eid)
			if not m1_ent.is_empty():
				var m1_org: Vector2i = m1_ent.get("origin", Vector2i.ZERO) as Vector2i
				var m1_pos: Vector2 = (Vector2(m1_org) + Vector2(1.0, 0.7)) * SimWorld.TILE_SIZE
				main_node.vfx_manager.call("spawn_smoke", m1_pos)

	var focus_center: Vector2 = (Vector2(co) + Vector2(3.8, 1.5)) * SimWorld.TILE_SIZE
	main_node.hud.set_freecam_state(true)
	await _wait_frames(10)

	# 1. zoom_075 (1920x1080, zoom 0.75x)
	main_node.camera.set_zoom_index(1)
	main_node.camera.zoom = Vector2(0.75, 0.75)
	main_node.camera.focus_world_pos(focus_center, true)
	for _f: int in range(8):
		w.set_player_drone_input(Vector2.ZERO, copper_tile, Vector2.INF, false, true)
		_keep_hero_factory_alive(w, k1_eid, m1_eid)
		await process_frame
	_capture_png(out_dir.path_join("%s_zoom_075.png" % prefix))

	# 2. zoom_100 (1920x1080, zoom 1.0x — hero base + dihedral deposits + SDF lake)
	main_node.camera.set_zoom_index(2)
	main_node.camera.zoom = Vector2(1.0, 1.0)
	main_node.camera.focus_world_pos(focus_center, true)
	for _f: int in range(8):
		w.set_player_drone_input(Vector2.ZERO, copper_tile, Vector2.INF, false, true)
		_keep_hero_factory_alive(w, k1_eid, m1_eid)
		await process_frame
	_capture_png(out_dir.path_join("%s_zoom_100.png" % prefix))

	# 3. zoom_150 (1920x1080, zoom 1.5x)
	main_node.camera.set_zoom_index(4)
	main_node.camera.zoom = Vector2(1.5, 1.5)
	main_node.camera.focus_world_pos(focus_center, true)
	for _f: int in range(8):
		w.set_player_drone_input(Vector2.ZERO, copper_tile, Vector2.INF, false, true)
		_keep_hero_factory_alive(w, k1_eid, m1_eid)
		await process_frame
	_capture_png(out_dir.path_join("%s_zoom_150.png" % prefix))

	# 4. xray_100 (1920x1080, zoom 1.0x, Tab X-Ray active — verify 0.15 emissive dim)
	main_node.camera.set_zoom_index(2)
	main_node.camera.zoom = Vector2(1.0, 1.0)
	main_node.camera.focus_world_pos(focus_center, true)
	main_node.input_ctrl.toggle_xray()
	for _f: int in range(8):
		_keep_hero_factory_alive(w, k1_eid, m1_eid)
		await process_frame
	_capture_png(out_dir.path_join("%s_xray_100.png" % prefix))
	main_node.input_ctrl.toggle_xray()
	await _wait_frames(3)

	# 5. combat_100 (1920x1080, zoom 1.0x, Wave 1 combat + Cyber VFX streaks/rings + GPU hit-flash)
	if w.combat_system != null:
		var cs: CombatSystem = w.combat_system as CombatSystem
		for dy: int in range(-4, 9):
			for dx: int in range(11, 19):
				var t := co + Vector2i(dx, dy)
				if w.grid.in_bounds(t):
					w.fog.grid[t.y * w.grid.width + t.x] = SimWorld.FogState.VISIBLE
		for dy: int in range(3):
			cs.enemy_manager.spawn_enemy(w, "swarmer_ground", (Vector2(co + Vector2i(14, -1 + dy * 2)) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE)
		cs.enemy_manager.spawn_enemy(w, "flier_scout", (Vector2(co + Vector2i(15, 2)) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE)
	var target_pos: Vector2 = (Vector2(co + Vector2i(14, 1)) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE
	var combat_focus: Vector2 = (Vector2(co) + Vector2(6.0, 1.5)) * SimWorld.TILE_SIZE
	main_node.camera.focus_world_pos(combat_focus, true)
	for t: int in range(24):
		w.set_player_drone_input(Vector2.ZERO, Vector2i(-1, -1), target_pos, true, true)
		_keep_hero_factory_alive(w, k1_eid, m1_eid)
		w.step_tick()
		if t == 16 and main_node.vfx_manager != null:
			main_node.vfx_manager.call("spawn_explosion", target_pos + Vector2(-8.0, 6.0), 30.0, Color("#24E0FF"))
			main_node.vfx_manager.call("spawn_spark", target_pos + Vector2(-4.0, -6.0), Color("#38F8FF"), 10)
			main_node.vfx_manager.call("spawn_holo_pulse", (Vector2(co + Vector2i(11, 1)) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE, Color("#24E0FF"), 18.0)
			main_node.vfx_manager.call("spawn_muzzle_flash", (Vector2(co + Vector2i(11, 4)) + Vector2(0.85, 0.5)) * SimWorld.TILE_SIZE, 0.0, Color("#FFAA33"))
	for _f: int in range(5):
		await process_frame
	_capture_png(out_dir.path_join("%s_combat_100.png" % prefix))

	# 6. 720p (1280x720, zoom 1.0x — BuildBar 9-slice Cyber + HD icons + HUD)
	main_node.camera.set_zoom_index(2)
	main_node.camera.zoom = Vector2(1.0, 1.0)
	main_node.camera.focus_world_pos(focus_center, true)
	_set_resolution(main_node, Vector2i(1280, 720))
	for _f: int in range(8):
		w.set_player_drone_input(Vector2.ZERO, copper_tile, Vector2.INF, false, true)
		_keep_hero_factory_alive(w, k1_eid, m1_eid)
		await process_frame
	_capture_png(out_dir.path_join("%s_720p.png" % prefix))


func _run_gate0_hd_capture_sequence(main_node: MainGame) -> void:
	var stage_info: Dictionary = _stage_hero_factory(main_node)
	var copper_tile: Vector2i = stage_info["copper_tile"] as Vector2i
	var m1_eid: int = int(stage_info["m1_eid"])
	var k1_eid: int = int(stage_info["k1_eid"])
	var co: Vector2i = main_node.world.core_origin

	# Ensure extra Layer 0 pipes sit underneath Layer 1 belts so X-Ray Tab clearly shows underground pipes
	var w: SimWorld = main_node.world
	for px: int in range(5, 9):
		w.execute_build_plan("V8b", co + Vector2i(px, 3), SimWorld.Direction.EAST)
	w.execute_build_plan("V8a", co + Vector2i(8, 1), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V8a", co + Vector2i(8, 2), SimWorld.Direction.SOUTH)

	# Warm up factory so ore rides V1 belts, M1 glows/smokes, K1 rotates, PlayerDrone mines copper
	for t: int in range(95):
		w.set_player_drone_input(Vector2.ZERO, copper_tile, Vector2.INF, false, true)
		_keep_hero_factory_alive(w, k1_eid, m1_eid)
		w.step_tick()
		if t % 12 == 0 and main_node.vfx_manager != null:
			var m1_ent: Dictionary = w.get_entity(m1_eid)
			if not m1_ent.is_empty():
				var m1_org: Vector2i = m1_ent.get("origin", Vector2i.ZERO) as Vector2i
				var m1_pos: Vector2 = (Vector2(m1_org) + Vector2(1.0, 0.7)) * SimWorld.TILE_SIZE
				main_node.vfx_manager.call("spawn_smoke", m1_pos)

	# Wait for terrain shader & textures to fully settle
	var focus_center: Vector2 = (Vector2(co) + Vector2(3.8, 1.5)) * SimWorld.TILE_SIZE
	main_node.hud.set_freecam_state(true)
	await _wait_frames(10)

	# 1. hd_gate0_zoom_075.png (1920x1080, zoom 0.75x — mipmap smoothness & wide terrain)
	main_node.camera.set_zoom_index(1)
	main_node.camera.zoom = Vector2(0.75, 0.75)
	main_node.camera.focus_world_pos(focus_center, true)
	for _f: int in range(8):
		w.set_player_drone_input(Vector2.ZERO, copper_tile, Vector2.INF, false, true)
		_keep_hero_factory_alive(w, k1_eid, m1_eid)
		await process_frame
	_capture_png(GATE0_HD_OUT_DIR.path_join("hd_gate0_zoom_075.png"))

	# 2. hd_gate0_zoom_100.png (1920x1080, zoom 1.0x — hero base)
	main_node.camera.set_zoom_index(2)
	main_node.camera.zoom = Vector2(1.0, 1.0)
	main_node.camera.focus_world_pos(focus_center, true)
	for _f: int in range(8):
		w.set_player_drone_input(Vector2.ZERO, copper_tile, Vector2.INF, false, true)
		_keep_hero_factory_alive(w, k1_eid, m1_eid)
		await process_frame
	_capture_png(GATE0_HD_OUT_DIR.path_join("hd_gate0_zoom_100.png"))

	# 3. hd_gate0_zoom_150.png (1920x1080, zoom 1.5x — close-up sharpness & AO/lighting)
	main_node.camera.set_zoom_index(4)
	main_node.camera.zoom = Vector2(1.5, 1.5)
	main_node.camera.focus_world_pos(focus_center, true)
	for _f: int in range(8):
		w.set_player_drone_input(Vector2.ZERO, copper_tile, Vector2.INF, false, true)
		_keep_hero_factory_alive(w, k1_eid, m1_eid)
		await process_frame
	_capture_png(GATE0_HD_OUT_DIR.path_join("hd_gate0_zoom_150.png"))

	# 4. hd_gate0_xray_100.png (1920x1080, zoom 1.0x, Tab X-Ray active)
	main_node.camera.set_zoom_index(2)
	main_node.camera.zoom = Vector2(1.0, 1.0)
	main_node.camera.focus_world_pos(focus_center, true)
	main_node.input_ctrl.toggle_xray()
	for _f: int in range(8):
		_keep_hero_factory_alive(w, k1_eid, m1_eid)
		await process_frame
	_capture_png(GATE0_HD_OUT_DIR.path_join("hd_gate0_xray_100.png"))
	main_node.input_ctrl.toggle_xray()
	await _wait_frames(3)

	# 5. hd_gate0_combat_100.png (1920x1080, zoom 1.0x, Wave 1 combat active near W1 & C1)
	if w.combat_system != null:
		var cs: CombatSystem = w.combat_system as CombatSystem
		for dy: int in range(-4, 9):
			for dx: int in range(11, 19):
				var t := co + Vector2i(dx, dy)
				if w.grid.in_bounds(t):
					w.fog.grid[t.y * w.grid.width + t.x] = SimWorld.FogState.VISIBLE
		for dy: int in range(3):
			cs.enemy_manager.spawn_enemy(w, "swarmer_ground", (Vector2(co + Vector2i(14, -1 + dy * 2)) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE)
		cs.enemy_manager.spawn_enemy(w, "flier_scout", (Vector2(co + Vector2i(15, 2)) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE)
	var target_pos: Vector2 = (Vector2(co + Vector2i(14, 1)) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE
	var combat_focus: Vector2 = (Vector2(co) + Vector2(6.0, 1.5)) * SimWorld.TILE_SIZE
	main_node.camera.focus_world_pos(combat_focus, true)
	for t: int in range(24):
		w.set_player_drone_input(Vector2.ZERO, Vector2i(-1, -1), target_pos, true, true)
		_keep_hero_factory_alive(w, k1_eid, m1_eid)
		w.step_tick()
		if t == 16 and main_node.vfx_manager != null:
			main_node.vfx_manager.call("spawn_explosion", target_pos + Vector2(-8.0, 6.0), 26.0, Color("#FF6B2B"))
			main_node.vfx_manager.call("spawn_spark", target_pos + Vector2(-4.0, -6.0), Color("#FFE047"), 6)
	for _f: int in range(5):
		await process_frame
	_capture_png(GATE0_HD_OUT_DIR.path_join("hd_gate0_combat_100.png"))

	# 6. hd_gate0_720p.png (1280x720, zoom 1.0x — BuildBar HD icons & HUD legibility)
	main_node.camera.set_zoom_index(2)
	main_node.camera.zoom = Vector2(1.0, 1.0)
	main_node.camera.focus_world_pos(focus_center, true)
	_set_resolution(main_node, Vector2i(1280, 720))
	for _f: int in range(8):
		w.set_player_drone_input(Vector2.ZERO, copper_tile, Vector2.INF, false, true)
		_keep_hero_factory_alive(w, k1_eid, m1_eid)
		await process_frame
	_capture_png(GATE0_HD_OUT_DIR.path_join("hd_gate0_720p.png"))


func _run_final_capture_sequence(main_node: MainGame) -> void:
	var info: Dictionary = _stage_full_wave3_factory(main_node)
	var copper_tile: Vector2i = info["copper_tile"] as Vector2i
	var k1_eid: int = int(info["k1_eid"])
	var k4_eid: int = int(info["k4_eid"])
	var m1_eid: int = int(info["m1_eid"])
	var m8_eid: int = int(info["m8_eid"])
	var d1_eid: int = int(info["d1_eid"])
	var d6_eid: int = int(info["d6_eid"])
	var pipes: Array[Dictionary] = info["pipes"] as Array[Dictionary]

	for t: int in range(95):
		main_node.world.set_player_drone_input(Vector2.ZERO, copper_tile, Vector2.INF, false, true)
		_keep_wave3_factory_alive(main_node.world, k1_eid, k4_eid, m1_eid, m8_eid, d1_eid, d6_eid, pipes)
		main_node.world.step_tick()
		if t % 10 == 0 and main_node.vfx_manager != null:
			var m1_ent: Dictionary = main_node.world.get_entity(m1_eid)
			if not m1_ent.is_empty():
				var m1_org: Vector2i = m1_ent.get("origin", Vector2i.ZERO) as Vector2i
				main_node.vfx_manager.call("spawn_smoke", (Vector2(m1_org) + Vector2(1.0, 0.7)) * SimWorld.TILE_SIZE)

	# Frame full multi-tier factory + ponds + lava + defenses cleanly at 1.25x zoom
	var focus_center: Vector2 = (Vector2(main_node.world.core_origin) + Vector2(4.2, 1.8)) * SimWorld.TILE_SIZE
	main_node.camera.set_zoom_index(3) # 1.25x
	main_node.camera.zoom = Vector2(1.25, 1.25)
	main_node.camera.focus_world_pos(focus_center, true)
	main_node.hud.set_freecam_state(true)

	for _f: int in range(8):
		main_node.world.set_player_drone_input(Vector2.ZERO, copper_tile, Vector2.INF, false, true)
		_keep_wave3_factory_alive(main_node.world, k1_eid, k4_eid, m1_eid, m8_eid, d1_eid, d6_eid, pipes)
		await process_frame

	# 2. gameplay_base_1080p.png
	_capture_png(OUT_DIR.path_join("gameplay_base_1080p.png"))

	# 3. gameplay_xray_1080p.png (Tab X-Ray showing Layer 0 pipes under Layer 1 belts)
	main_node.input_ctrl.toggle_xray()
	for _f: int in range(6):
		_keep_wave3_factory_alive(main_node.world, k1_eid, k4_eid, m1_eid, m8_eid, d1_eid, d6_eid, pipes)
		await process_frame
	_capture_png(OUT_DIR.path_join("gameplay_xray_1080p.png"))
	main_node.input_ctrl.toggle_xray()
	await _wait_frames(3)

	# 4. gameplay_combat_1080p.png (Boss Juggernaut + Wave enemies + T11 Shield Dome + W1/W3/W4 firing + VFX)
	_stage_combat_slice(main_node)
	var co: Vector2i = main_node.world.core_origin
	var combat_focus: Vector2 = (Vector2(co) + Vector2(6.5, 2.0)) * SimWorld.TILE_SIZE
	main_node.camera.focus_world_pos(combat_focus, true)
	var boss_pos: Vector2 = (Vector2(co + Vector2i(14, 2)) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE
	for t: int in range(28):
		main_node.world.set_player_drone_input(Vector2.ZERO, Vector2i(-1, -1), boss_pos, true, true)
		_keep_wave3_factory_alive(main_node.world, k1_eid, k4_eid, m1_eid, m8_eid, d1_eid, d6_eid, pipes)
		main_node.world.step_tick()
		if t == 18 and main_node.vfx_manager != null:
			main_node.vfx_manager.call("spawn_explosion", boss_pos + Vector2(-18.0, 8.0), 34.0, Color("#FF6B2B"))
			main_node.vfx_manager.call("spawn_spark", boss_pos + Vector2(-12.0, -10.0), Color("#FFE047"), 6)
	for _f: int in range(4):
		await process_frame
	_capture_png(OUT_DIR.path_join("gameplay_combat_1080p.png"))

	# 5. gameplay_720p.png (Clean UI & layout check at 1280x720)
	main_node.camera.focus_world_pos(focus_center, true)
	_set_resolution(main_node, Vector2i(1280, 720))
	for _f: int in range(6):
		await process_frame
	_capture_png(OUT_DIR.path_join("gameplay_720p.png"))


func _set_resolution(main_node: MainGame, res: Vector2i) -> void:
	get_root().size = res
	get_root().content_scale_size = res
	DisplayServer.window_set_size(res)
	if is_instance_valid(main_node) and main_node.is_inside_tree():
		main_node.call("_relayout_ui")


func _wait_frames(count: int) -> void:
	for _i: int in range(count):
		await process_frame


func _capture_png(res_path: String) -> void:
	var tex: ViewportTexture = get_root().get_texture()
	if tex == null:
		printerr("[CAPTURE FAIL] Viewport texture null for %s" % res_path)
		return
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		printerr("[CAPTURE FAIL] Empty viewport image for %s" % res_path)
		return
	if bool(ProjectSettings.get_setting("rendering/viewport/hdr_2d", false)):
		img.linear_to_srgb()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	var err: Error = img.save_png(abs_path)
	if err != OK:
		printerr("[CAPTURE FAIL] save_png failed (%d) at %s" % [err, abs_path])
	else:
		print("[CAPTURE] Saved %s (%dx%d)" % [res_path, img.get_width(), img.get_height()])


func _stage_hero_factory(main_node: MainGame) -> Dictionary:
	var w: SimWorld = main_node.world
	var co: Vector2i = w.core_origin

	for dy: int in range(-7, 10):
		for dx: int in range(-8, 15):
			if dx >= 0 and dx < 5 and dy >= 0 and dy < 5:
				continue
			var t := co + Vector2i(dx, dy)
			if w.grid.in_bounds(t):
				w.grid.set_deposit(t, "")
				var g_eid: int = w.grid.get_entity_at(t, SimWorld.Layer.LAYER_GROUND)
				if g_eid > 0 and g_eid != w.core_entity_id:
					w.destroy_entity(g_eid)
				var f_eid: int = w.grid.get_entity_at(t, SimWorld.Layer.LAYER_FLUID)
				if f_eid > 0:
					w.destroy_entity(f_eid)

	var pond_tiles: Array[Vector2i] = [
		Vector2i(-5, 3), Vector2i(-4, 3), Vector2i(-3, 3),
		Vector2i(-6, 4), Vector2i(-5, 4), Vector2i(-4, 4), Vector2i(-3, 4), Vector2i(-2, 4),
		Vector2i(-5, 5), Vector2i(-4, 5), Vector2i(-3, 5), Vector2i(-2, 5),
		Vector2i(-4, 6), Vector2i(-3, 6),
	]
	for pt: Vector2i in pond_tiles:
		w.grid.set_deposit(co + pt, "water")

	for dy: int in range(2):
		for dx: int in range(2):
			w.grid.set_deposit(co + Vector2i(8 + dx, -1 + dy), "iron_ore")
	w.grid.set_deposit(co + Vector2i(10, -1), "iron_ore")

	var copper_tile := co + Vector2i(2, -3)
	w.grid.set_deposit(copper_tile, "copper_ore")
	w.grid.set_deposit(copper_tile + Vector2i(1, 0), "copper_ore")
	w.grid.set_deposit(copper_tile + Vector2i(0, -1), "copper_ore")

	w.grid.set_deposit(co + Vector2i(-4, -2), "coal")
	w.grid.set_deposit(co + Vector2i(-3, -2), "coal")
	w.grid.set_deposit(co + Vector2i(-4, -1), "coal")
	w.grid.set_deposit(co + Vector2i(-5, 0), "stone")
	w.grid.set_deposit(co + Vector2i(-4, 0), "stone")
	w.grid.set_deposit(co + Vector2i(-3, 0), "stone")
	w.grid.set_deposit(co + Vector2i(-2, -3), "wood")
	w.grid.set_deposit(co + Vector2i(-2, -2), "wood")

	main_node.renderer.rebuild_terrain_cache()

	var k1_eid: int = w.execute_build_plan("K1", co + Vector2i(8, -1), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V1", co + Vector2i(8, 1), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V1", co + Vector2i(8, 2), SimWorld.Direction.SOUTH)

	var m1_eid: int = w.execute_build_plan("M1", co + Vector2i(7, 3), SimWorld.Direction.WEST)
	if m1_eid > 0:
		w.set_building_recipe(m1_eid, "m1_iron_ingot")

	w.execute_build_plan("V1", co + Vector2i(6, 3), SimWorld.Direction.WEST)
	w.execute_build_plan("V1", co + Vector2i(5, 3), SimWorld.Direction.WEST)

	w.execute_build_plan("V8b", co + Vector2i(-1, 4), SimWorld.Direction.EAST)
	w.execute_build_plan("V8b", co + Vector2i(-1, 3), SimWorld.Direction.NORTH)

	for wy: int in range(-1, 6):
		w.execute_build_plan("T1b", co + Vector2i(12, wy), SimWorld.Direction.EAST)
	w.execute_build_plan("T1b", co + Vector2i(11, -1), SimWorld.Direction.EAST)
	w.execute_build_plan("T1b", co + Vector2i(11, 5), SimWorld.Direction.EAST)

	var w1_a: int = w.execute_build_plan("W1", co + Vector2i(11, 1), SimWorld.Direction.EAST)
	var w1_b: int = w.execute_build_plan("W1", co + Vector2i(11, 4), SimWorld.Direction.EAST)
	if w1_a > 0:
		(w.get_entity(w1_a)["input_buffer"] as Dictionary)["stone"] = 25
	if w1_b > 0:
		(w.get_entity(w1_b)["input_buffer"] as Dictionary)["stone"] = 25

	w.drone.position = (Vector2(co) + Vector2(1.4, -1.6)) * SimWorld.TILE_SIZE
	w.drone.last_aim_angle = (Vector2(copper_tile) + Vector2(0.5, 0.5) - (Vector2(co) + Vector2(1.4, -1.6))).angle()
	_keep_hero_factory_alive(w, k1_eid, m1_eid)

	return {
		"copper_tile": copper_tile,
		"k1_eid": k1_eid,
		"m1_eid": m1_eid,
	}


func _stage_full_wave3_factory(main_node: MainGame) -> Dictionary:
	var w: SimWorld = main_node.world
	var co: Vector2i = w.core_origin

	# Clear generous showcase arena around C1 Core
	for dy: int in range(-9, 12):
		for dx: int in range(-10, 20):
			if dx >= 0 and dx < 5 and dy >= 0 and dy < 5:
				continue
			var t := co + Vector2i(dx, dy)
			if w.grid.in_bounds(t):
				w.grid.set_deposit(t, "")
				for layer_i: int in [SimWorld.Layer.LAYER_FLUID, SimWorld.Layer.LAYER_GROUND, SimWorld.Layer.LAYER_AIR]:
					var eid: int = w.grid.get_entity_at(t, layer_i)
					if eid > 0 and eid != w.core_entity_id:
						w.destroy_entity(eid)

	# 1. Auto-tiled Water Pond (SW) + Auto-tiled Lava Pool (NW)
	for pt: Vector2i in [
		Vector2i(-6, 3), Vector2i(-5, 3), Vector2i(-4, 3), Vector2i(-3, 3),
		Vector2i(-7, 4), Vector2i(-6, 4), Vector2i(-5, 4), Vector2i(-4, 4), Vector2i(-3, 4), Vector2i(-2, 4),
		Vector2i(-6, 5), Vector2i(-5, 5), Vector2i(-4, 5), Vector2i(-3, 5), Vector2i(-2, 5),
		Vector2i(-5, 6), Vector2i(-4, 6), Vector2i(-3, 6),
	]:
		w.grid.set_deposit(co + pt, "water")

	for lt: Vector2i in [
		Vector2i(-6, -6), Vector2i(-5, -6), Vector2i(-4, -6),
		Vector2i(-7, -5), Vector2i(-6, -5), Vector2i(-5, -5), Vector2i(-4, -5),
		Vector2i(-6, -4), Vector2i(-5, -4),
	]:
		w.grid.set_deposit(co + lt, "lava")

	# 2. Rich deposits (6+ types)
	for dy: int in range(2):
		for dx: int in range(2):
			w.grid.set_deposit(co + Vector2i(7 + dx, -3 + dy), "iron_ore")
			w.grid.set_deposit(co + Vector2i(5 + dx, -5 + dy), "tin_ore")

	var copper_tile := co + Vector2i(2, -3)
	w.grid.set_deposit(copper_tile, "copper_ore")
	w.grid.set_deposit(copper_tile + Vector2i(1, 0), "copper_ore")
	w.grid.set_deposit(copper_tile + Vector2i(0, -1), "copper_ore")

	w.grid.set_deposit(co + Vector2i(-4, -2), "coal")
	w.grid.set_deposit(co + Vector2i(-3, -2), "coal")
	w.grid.set_deposit(co + Vector2i(-5, 0), "stone")
	w.grid.set_deposit(co + Vector2i(-4, 0), "stone")
	w.grid.set_deposit(co + Vector2i(-2, -3), "wood")
	w.grid.set_deposit(co + Vector2i(-2, -2), "wood")
	w.grid.set_deposit(co + Vector2i(0, 7), "crude_oil")
	w.grid.set_deposit(co + Vector2i(1, 7), "sulfur")

	main_node.renderer.rebuild_terrain_cache()

	# 3. Power Grid (D6 Geothermal beside Lava, D1 Steam Gen, D5 Solar, D2b Tower, D2a Poles)
	var d6_eid: int = w.execute_build_plan("D6", co + Vector2i(-3, -5), SimWorld.Direction.EAST)
	var d1_eid: int = w.execute_build_plan("D1", co + Vector2i(-1, -6), SimWorld.Direction.SOUTH)
	w.execute_build_plan("D5", co + Vector2i(2, -6), SimWorld.Direction.EAST)
	w.execute_build_plan("D2b", co + Vector2i(5, -2), SimWorld.Direction.EAST)
	w.execute_build_plan("D2a", co + Vector2i(-1, -2), SimWorld.Direction.EAST)
	w.execute_build_plan("D2a", co + Vector2i(9, 1), SimWorld.Direction.EAST)
	w.execute_build_plan("D2a", co + Vector2i(5, 6), SimWorld.Direction.EAST)

	# 4. Extractors & Multi-Tier Belts (K1->V1, K4->V3, M1->V12->C1, M8 3-fraction tower)
	var k1_eid: int = w.execute_build_plan("K1", co + Vector2i(7, -3), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V1", co + Vector2i(7, -1), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V1", co + Vector2i(7, 0), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V1", co + Vector2i(7, 1), SimWorld.Direction.SOUTH)

	var k4_eid: int = w.execute_build_plan("K4", co + Vector2i(5, -5), SimWorld.Direction.EAST)
	w.execute_build_plan("V3", co + Vector2i(7, -5), SimWorld.Direction.EAST)
	w.execute_build_plan("V3", co + Vector2i(8, -5), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V3", co + Vector2i(8, -4), SimWorld.Direction.SOUTH)

	var m1_eid: int = w.execute_build_plan("M1", co + Vector2i(6, 2), SimWorld.Direction.WEST)
	if m1_eid > 0:
		w.set_building_recipe(m1_eid, "m1_iron_ingot")
	w.execute_build_plan("V12", co + Vector2i(5, 2), SimWorld.Direction.WEST)

	var m8_eid: int = w.execute_build_plan("M8", co + Vector2i(3, 6), SimWorld.Direction.NORTH)
	w.execute_build_plan("V10", co + Vector2i(1, 5), SimWorld.Direction.EAST)

	# 5. Layer 0 Pipe Network running UNDER Layer 1 belts (V8a water, V8b oil, V9 pump, V13 acid)
	var pipes: Array[Dictionary] = []
	for px: int in range(-1, 8):
		var p_bid: String = "V8b" if (px % 2 == 0) else ("V9" if px == 3 else "V8a")
		var peid: int = w.execute_build_plan(p_bid, co + Vector2i(px, 2), SimWorld.Direction.EAST)
		if peid > 0:
			pipes.append({ "eid": peid, "tile": co + Vector2i(px, 2), "fluid": "water", "dir": SimWorld.Direction.EAST })
	for py: int in range(3, 7):
		var p_bid2: String = "V13" if py >= 5 else "V8b"
		var peid2: int = w.execute_build_plan(p_bid2, co + Vector2i(2, py), SimWorld.Direction.NORTH)
		if peid2 > 0:
			pipes.append({ "eid": peid2, "tile": co + Vector2i(2, py), "fluid": "crude_oil" if py >= 5 else "acid", "dir": SimWorld.Direction.NORTH })
	# Put extra L1 V3 belts directly over the L0 pipes at y=2 to prove 3-Layer X-Ray
	w.execute_build_plan("V3", co + Vector2i(5, 1), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V3", co + Vector2i(5, 3), SimWorld.Direction.NORTH)

	# 6. Robot Factory R1 + Defense Line (T1b walls, T11 Shield Dome, T5 Radar, W1, W3, W4)
	w.execute_build_plan("R1", co + Vector2i(6, 5), SimWorld.Direction.EAST)
	w.execute_build_plan("T5", co + Vector2i(-2, 1), SimWorld.Direction.EAST)
	w.execute_build_plan("T11", co + Vector2i(9, 2), SimWorld.Direction.EAST)

	for wy: int in range(-2, 7):
		w.execute_build_plan("T1b", co + Vector2i(12, wy), SimWorld.Direction.EAST)
	w.execute_build_plan("T1b", co + Vector2i(11, -2), SimWorld.Direction.EAST)
	w.execute_build_plan("T1b", co + Vector2i(11, 6), SimWorld.Direction.EAST)

	var w1_eid: int = w.execute_build_plan("W1", co + Vector2i(11, -1), SimWorld.Direction.EAST)
	var w3_eid: int = w.execute_build_plan("W3", co + Vector2i(11, 1), SimWorld.Direction.EAST)
	var w4_eid: int = w.execute_build_plan("W4", co + Vector2i(11, 4), SimWorld.Direction.EAST)
	if w1_eid > 0:
		(w.get_entity(w1_eid)["input_buffer"] as Dictionary)["stone"] = 40
	if w3_eid > 0:
		(w.get_entity(w3_eid)["input_buffer"] as Dictionary)["steel"] = 40
	if w4_eid > 0:
		(w.get_entity(w4_eid)["input_buffer"] as Dictionary)["lead_ingot"] = 40

	# Spawn 2 friendly ally bots near R1 so ally units are visible too
	if w.combat_system != null:
		var cs: CombatSystem = w.combat_system as CombatSystem
		cs.robot_manager.spawn_unit(w, "bot_gunner", (Vector2(co + Vector2i(9, 5)) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE, cs.robot_stations)
		cs.robot_manager.spawn_unit(w, "drone_builder", (Vector2(co + Vector2i(8, 6)) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE, cs.robot_stations)

	# 7. PlayerDrone mining copper_ore
	w.drone.position = (Vector2(co) + Vector2(1.4, -1.6)) * SimWorld.TILE_SIZE
	w.drone.last_aim_angle = (Vector2(copper_tile) + Vector2(0.5, 0.5) - (Vector2(co) + Vector2(1.4, -1.6))).angle()
	_keep_wave3_factory_alive(w, k1_eid, k4_eid, m1_eid, m8_eid, d1_eid, d6_eid, pipes)

	return {
		"copper_tile": copper_tile,
		"k1_eid": k1_eid,
		"k4_eid": k4_eid,
		"m1_eid": m1_eid,
		"m8_eid": m8_eid,
		"d1_eid": d1_eid,
		"d6_eid": d6_eid,
		"pipes": pipes,
	}


func _keep_hero_factory_alive(w: SimWorld, k1_eid: int, m1_eid: int) -> void:
	if k1_eid > 0 and w.entities.has(k1_eid):
		var k1_ent: Dictionary = w.get_entity(k1_eid)
		var k1_in: Dictionary = k1_ent.get("input_buffer", {}) as Dictionary
		if int(k1_in.get("coal", 0)) < 5:
			k1_in["coal"] = 10
		k1_ent["active"] = true
	if m1_eid > 0 and w.entities.has(m1_eid):
		var m1_ent: Dictionary = w.get_entity(m1_eid)
		var m1_in: Dictionary = m1_ent.get("input_buffer", {}) as Dictionary
		if int(m1_in.get("iron_ore", 0)) < 10:
			m1_in["iron_ore"] = 20
		if int(m1_in.get("coal", 0)) < 5:
			m1_in["coal"] = 10


func _keep_wave3_factory_alive(
	w: SimWorld,
	k1_eid: int,
	k4_eid: int,
	m1_eid: int,
	m8_eid: int,
	d1_eid: int,
	d6_eid: int,
	pipes: Array[Dictionary]
) -> void:
	_keep_hero_factory_alive(w, k1_eid, m1_eid)
	if k4_eid > 0 and w.entities.has(k4_eid):
		w.get_entity(k4_eid)["active"] = true
	if d6_eid > 0 and w.entities.has(d6_eid):
		var d6_in: Dictionary = w.get_entity(d6_eid).get("input_buffer", {}) as Dictionary
		if float(d6_in.get("water", 0.0)) < 15.0:
			d6_in["water"] = 30.0
		w.get_entity(d6_eid)["input_buffer"] = d6_in
		w.get_entity(d6_eid)["active"] = true
	if d1_eid > 0 and w.entities.has(d1_eid):
		var d1_in: Dictionary = w.get_entity(d1_eid).get("input_buffer", {}) as Dictionary
		if float(d1_in.get("water", 0.0)) < 15.0:
			d1_in["water"] = 30.0
		if int(d1_in.get("coal", 0)) < 10:
			d1_in["coal"] = 20
		w.get_entity(d1_eid)["input_buffer"] = d1_in
		w.get_entity(d1_eid)["active"] = true
	if m8_eid > 0 and w.entities.has(m8_eid):
		var m8_ent: Dictionary = w.get_entity(m8_eid)
		var m8_in: Dictionary = m8_ent.get("input_buffer", {}) as Dictionary
		m8_in["crude_oil"] = 25.0
		m8_in["water"] = 25.0
		m8_ent["input_buffer"] = m8_in
		m8_ent["output_fill_ratios"] = [0.75, 0.55, 0.38]
		m8_ent["is_crafting"] = true
	for p: Dictionary in pipes:
		var peid: int = int(p["eid"])
		if w.entities.has(peid):
			var fid: String = str(p["fluid"])
			var ent: Dictionary = w.get_entity(peid)
			ent["fluid_id"] = fid
			ent["fluid_amount"] = 12.0
			w.fluids.try_insert_fluid(w, peid, fid, 8.0, int(p["dir"]))


func _stage_combat_slice(main_node: MainGame) -> void:
	var w: SimWorld = main_node.world
	if w.combat_system == null:
		return
	var cs: CombatSystem = w.combat_system as CombatSystem
	var co: Vector2i = w.core_origin
	# Reveal combat zone in Fog of War so enemies, boss & tracers render clearly
	for dy: int in range(-4, 9):
		for dx: int in range(11, 19):
			var t := co + Vector2i(dx, dy)
			if w.grid.in_bounds(t):
				w.fog.grid[t.y * w.grid.width + t.x] = SimWorld.FogState.VISIBLE

	for dy: int in range(3):
		var s_pos: Vector2 = (Vector2(co + Vector2i(14, -1 + dy * 2)) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE
		cs.enemy_manager.spawn_enemy(w, "swarmer_ground", s_pos)
	cs.enemy_manager.spawn_enemy(w, "bruiser_ground", (Vector2(co + Vector2i(14, 0)) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE)
	cs.enemy_manager.spawn_enemy(w, "flier_scout", (Vector2(co + Vector2i(14, 4)) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE)
	cs.enemy_manager.spawn_enemy(w, "flier_scout", (Vector2(co + Vector2i(15, 5)) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE)
	cs.enemy_manager.spawn_enemy(w, "boss_juggernaut", (Vector2(co + Vector2i(15, 2)) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE)


func _run_ui_audit_v5_sequence(main_node: MainGame, out_dir: String) -> void:
	var w: SimWorld = main_node.world
	var co: Vector2i = w.core_origin
	var stage_info: Dictionary = _stage_hero_factory(main_node)
	var copper_tile: Vector2i = stage_info["copper_tile"] as Vector2i
	var k1_eid: int = int(stage_info["k1_eid"])
	var m1_eid: int = int(stage_info["m1_eid"])

	# Add Solar D5 (+30kW) + Pole D2a + M13 (-160kW) so SỤT ÁP brownout warning appears cleanly
	w.execute_build_plan("D5", co + Vector2i(2, -6), SimWorld.Direction.EAST)
	w.execute_build_plan("D2a", co + Vector2i(5, -5), SimWorld.Direction.EAST)
	var m13_eid: int = w.execute_build_plan("M13", co + Vector2i(6, -6), SimWorld.Direction.EAST)
	if m13_eid > 0 and w.entities.has(m13_eid):
		(w.get_entity(m13_eid)["input_buffer"] as Dictionary)["coolant"] = 25.0

	# Warm up simulation so belts flow, M1 smelts, and power summary triggers brownout
	for t: int in range(60):
		w.set_player_drone_input(Vector2.ZERO, copper_tile, Vector2.INF, false, true)
		_keep_hero_factory_alive(w, k1_eid, m1_eid)
		w.step_tick()
		if t % 12 == 0 and main_node.vfx_manager != null and m1_eid > 0:
			var m1_ent: Dictionary = w.get_entity(m1_eid)
			if not m1_ent.is_empty():
				var m1_org: Vector2i = m1_ent.get("origin", Vector2i.ZERO) as Vector2i
				main_node.vfx_manager.call("spawn_smoke", (Vector2(m1_org) + Vector2(1.0, 0.7)) * SimWorld.TILE_SIZE)

	var wide_center: Vector2 = (Vector2(co) + Vector2(4.2, 1.5)) * SimWorld.TILE_SIZE
	main_node.hud.set_freecam_state(true)
	main_node.camera.set_zoom_index(2)
	main_node.camera.zoom = Vector2(1.0, 1.0)
	main_node.camera.focus_world_pos(wide_center, true)

	# 2. 02_gameplay_1080p.png (SỤT ÁP + selected K1 + hovered K4 BuildTooltip)
	main_node.input_ctrl.set_active_building("K1")
	main_node.build_bar.set_selected_building("K1")
	await _wait_frames(4)
	_hover_build_bar_card(main_node, "K4")
	await _wait_frames(6)
	_capture_png(out_dir.path_join("02_gameplay_1080p.png"))
	_record_ui_shot_metrics("02_gameplay_1080p", main_node)

	# 2b. 02b_gameplay_720p.png (1280x720, same SỤT ÁP + selected K1 + hovered K4 BuildTooltip)
	_set_resolution(main_node, Vector2i(1280, 720))
	await _wait_frames(6)
	_hover_build_bar_card(main_node, "K4")
	await _wait_frames(6)
	_capture_png(out_dir.path_join("02b_gameplay_720p.png"))
	_record_ui_shot_metrics("02b_gameplay_720p", main_node)

	# Restore 1080p and clear BuildBar selection/tooltip
	_set_resolution(main_node, Vector2i(1920, 1080))
	main_node.input_ctrl.set_active_building("")
	main_node.build_bar.set_selected_building("")
	_clear_build_bar_hover(main_node)
	await _wait_frames(6)

	# 3. 03_inspector_building_1080p.png (Inspector on M1 with recipe buttons + progress)
	if m1_eid > 0 and w.entities.has(m1_eid):
		var m1_e: Dictionary = w.get_entity(m1_eid)
		var m1_in: Dictionary = m1_e.get("input_buffer", {}) as Dictionary
		var m1_out: Dictionary = m1_e.get("output_buffer", {}) as Dictionary
		m1_in["iron_ore"] = maxi(12, int(m1_in.get("iron_ore", 0)))
		m1_in["coal"] = maxi(8, int(m1_in.get("coal", 0)))
		m1_out["iron_ingot"] = maxi(4, int(m1_out.get("iron_ingot", 0)))
		m1_e["is_crafting"] = true
		m1_e["craft_progress"] = 0.56
		m1_e["fuel_energy"] = maxf(4.5, float(m1_e.get("fuel_energy", 0.0)))
	main_node.inspector.inspect_entity(m1_eid)
	await _wait_frames(6)
	if m1_eid > 0 and w.entities.has(m1_eid):
		var m1_e2: Dictionary = w.get_entity(m1_eid)
		if float(m1_e2.get("craft_progress", 0.0)) < 0.15:
			m1_e2["craft_progress"] = 0.56
			m1_e2["is_crafting"] = true
		main_node.inspector.call("_refresh_live_stats")
	await _wait_frames(3)
	_capture_png(out_dir.path_join("03_inspector_building_1080p.png"))
	_record_ui_shot_metrics("03_inspector_building_1080p", main_node)
	main_node.inspector.close_inspector()
	await _wait_frames(4)

	# 4 & 4b. 04_tech_tree_1080p.png & 04b_tech_tree_720p.png
	# Stage realistic mixed Tech Tree states (Unlocked / Ready / Prereq-Locked / Hidden)
	var saved_sandbox: bool = w.sandbox_mode
	var saved_unlocked: Dictionary = w.unlocked_techs.duplicate()
	var saved_revealed: Dictionary = w.revealed_techs.duplicate()
	w.sandbox_mode = false
	w.unlocked_techs.clear()
	w.revealed_techs.clear()
	for tid_var: Variant in w.tech_nodes_by_id.keys():
		var tid: String = str(tid_var)
		var nd: Dictionary = w.tech_nodes_by_id[tid] as Dictionary
		var tier: int = int(nd.get("tier", 0))
		if tier == 0:
			w.unlocked_techs[tid] = true
			w.revealed_techs[tid] = true
		elif tid in ["t1_power_water", "t1_electric_mining"]:
			w.unlocked_techs[tid] = true
			w.revealed_techs[tid] = true
		elif tid in ["t1_metallurgy", "t1_bio_farming", "t1_fluids_chem"]:
			w.revealed_techs[tid] = true
		elif tier == 1:
			w.revealed_techs[tid] = true
		elif tier == 2 and tid in ["t2_automation", "t2_heavy_defense"]:
			w.revealed_techs[tid] = true

	main_node._toggle_tech_tree()
	await _wait_frames(8)
	_capture_png(out_dir.path_join("04_tech_tree_1080p.png"))
	_record_ui_shot_metrics("04_tech_tree_1080p", main_node)

	_set_resolution(main_node, Vector2i(1280, 720))
	await _wait_frames(8)
	_capture_png(out_dir.path_join("04b_tech_tree_720p.png"))
	_record_ui_shot_metrics("04b_tech_tree_720p", main_node)

	_set_resolution(main_node, Vector2i(1920, 1080))
	main_node.tech_tree.close_panel()
	main_node._sync_modal_state()
	w.sandbox_mode = saved_sandbox
	w.unlocked_techs = saved_unlocked
	w.revealed_techs = saved_revealed
	await _wait_frames(5)

	# 5. 05_settings_modal_1080p.png
	main_node._open_settings_modal()
	await _wait_frames(6)
	_capture_png(out_dir.path_join("05_settings_modal_1080p.png"))
	_record_ui_shot_metrics("05_settings_modal_1080p", main_node)
	main_node._settings_modal.visible = false
	main_node._sync_modal_state()
	await _wait_frames(4)

	# 6. 06_core_storage_kho_1080p.png
	main_node.hud.call("_toggle_core_popup")
	await _wait_frames(6)
	_capture_png(out_dir.path_join("06_core_storage_kho_1080p.png"))
	_record_ui_shot_metrics("06_core_storage_kho_1080p", main_node)
	main_node.hud.close_popups()
	await _wait_frames(4)

	# 7. 07_system_popover_1080p.png
	main_node.hud.call("_toggle_system_popover")
	await _wait_frames(6)
	_capture_png(out_dir.path_join("07_system_popover_1080p.png"))
	_record_ui_shot_metrics("07_system_popover_1080p", main_node)
	main_node.hud.close_popups()
	await _wait_frames(4)

	# 8. 08_minimap_expanded_1080p.png
	main_node.minimap.set_expanded(true)
	await _wait_frames(6)
	_capture_png(out_dir.path_join("08_minimap_expanded_1080p.png"))
	_record_ui_shot_metrics("08_minimap_expanded_1080p", main_node)
	main_node.minimap.set_expanded(false)
	main_node._sync_modal_state()
	await _wait_frames(4)

	# 9. 09_pause_and_combat_hud_1080p.png (Space Pause + active wave + Quân X/Y + Địch + Hướng)
	if w.combat_system != null:
		var cs: CombatSystem = w.combat_system as CombatSystem
		w.execute_build_plan("R2", co + Vector2i(8, 5), SimWorld.Direction.EAST)
		var bot_uid: int = cs.robot_manager.spawn_unit(w, "bot_gunner", (Vector2(co + Vector2i(10, 5)) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE, cs.robot_stations)
		cs.robot_manager.spawn_unit(w, "drone_builder", (Vector2(co + Vector2i(9, 6)) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE, cs.robot_stations)
		if bot_uid > 0:
			main_node.input_ctrl.selected_unit_ids = [bot_uid]
			main_node.overlay.set_selected_units([bot_uid])

		for dy: int in range(-4, 9):
			for dx: int in range(11, 19):
				var t := co + Vector2i(dx, dy)
				if w.grid.in_bounds(t):
					w.fog.grid[t.y * w.grid.width + t.x] = SimWorld.FogState.VISIBLE

		cs.call_next_wave_early()
		for dy: int in range(3):
			cs.enemy_manager.spawn_enemy(w, "swarmer_ground", (Vector2(co + Vector2i(14, -1 + dy * 2)) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE)
		cs.enemy_manager.spawn_enemy(w, "flier_scout", (Vector2(co + Vector2i(15, 2)) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE)

		var combat_focus: Vector2 = (Vector2(co) + Vector2(6.0, 1.8)) * SimWorld.TILE_SIZE
		main_node.camera.focus_world_pos(combat_focus, true)
		var target_pos: Vector2 = (Vector2(co + Vector2i(14, 1)) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE
		for _t: int in range(18):
			w.set_player_drone_input(Vector2.ZERO, Vector2i(-1, -1), target_pos, true, true)
			_keep_hero_factory_alive(w, k1_eid, m1_eid)
			w.step_tick()

	main_node._toggle_tactical_pause()
	main_node.hud.refresh_dynamic_status()
	main_node._sync_hud_and_build_bar_live()
	await _wait_frames(8)
	_capture_png(out_dir.path_join("09_pause_and_combat_hud_1080p.png"))
	_record_ui_shot_metrics("09_pause_and_combat_hud_1080p", main_node)

	_save_ui_metrics(out_dir)


func _hover_build_bar_card(main_node: MainGame, target_bid: String) -> void:
	if main_node == null or main_node.build_bar == null:
		return
	var items_box: Control = main_node.build_bar._items_box
	if items_box == null:
		return
	for c: Node in items_box.get_children():
		if c is Button:
			var b: Button = c as Button
			if str(b.get_meta("bid", "")) == target_bid:
				var center: Vector2 = b.get_global_rect().get_center()
				Input.warp_mouse(center)
				var mm := InputEventMouseMotion.new()
				mm.position = center
				mm.global_position = center
				get_root().push_input(mm)
				if main_node.world != null and main_node.world.buildings_by_id.has(target_bid):
					main_node.build_bar.call("_show_tooltip", target_bid, main_node.world.buildings_by_id[target_bid] as Dictionary, b.global_position.x)
				return


func _clear_build_bar_hover(main_node: MainGame) -> void:
	if main_node == null or main_node.build_bar == null:
		return
	main_node.build_bar._hovered_bid = ""
	if main_node.build_bar._tooltip_panel != null:
		main_node.build_bar._tooltip_panel.visible = false
	Input.warp_mouse(Vector2(20.0, 300.0))


func _rect_arr(r: Rect2) -> Array[float]:
	return [snappedf(r.position.x, 0.1), snappedf(r.position.y, 0.1), snappedf(r.size.x, 0.1), snappedf(r.size.y, 0.1)]


func _add_panel_metric(panels: Dictionary, key: String, ctrl: Control) -> void:
	if ctrl == null or not is_instance_valid(ctrl):
		return
	var vis: bool = ctrl.is_visible_in_tree()
	var r: Rect2 = ctrl.get_global_rect() if vis else Rect2()
	var ms: Vector2 = ctrl.get_combined_minimum_size()
	var pad: Array[float] = [0.0, 0.0, 0.0, 0.0]
	if ctrl.has_theme_stylebox("panel"):
		var sb: StyleBox = ctrl.get_theme_stylebox("panel")
		if sb != null:
			pad = [sb.content_margin_left, sb.content_margin_top, sb.content_margin_right, sb.content_margin_bottom]
	panels[key] = {
		"visible": vis,
		"rect": _rect_arr(r),
		"min_size": [snappedf(ms.x, 0.1), snappedf(ms.y, 0.1)],
		"pad": pad,
	}


func _add_ctrl_sample(samples: Array, key: String, ctrl: Control, role: String) -> void:
	if ctrl == null or not is_instance_valid(ctrl) or not ctrl.is_visible_in_tree():
		return
	var r: Rect2 = ctrl.get_global_rect()
	var ms: Vector2 = ctrl.get_combined_minimum_size()
	var txt: String = ""
	var col_hex: String = ""
	var clipped: bool = false
	if ctrl is Label:
		var l: Label = ctrl as Label
		txt = l.text
		col_hex = l.get_theme_color("font_color").to_html(false)
		if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
			clipped = ms.x > r.size.x + 1.5
	elif ctrl is Button:
		var b: Button = ctrl as Button
		txt = b.text
		var c_key: String = "font_disabled_color" if b.disabled else "font_color"
		col_hex = b.get_theme_color(c_key).to_html(false)
		clipped = ms.x > r.size.x + 1.5
	elif ctrl is RichTextLabel:
		var rtl: RichTextLabel = ctrl as RichTextLabel
		txt = rtl.get_parsed_text()
		col_hex = rtl.get_theme_color("default_color").to_html(false)
	samples.append({
		"id": key,
		"role": role,
		"text": txt,
		"rect": _rect_arr(r),
		"min_size": [snappedf(ms.x, 0.1), snappedf(ms.y, 0.1)],
		"font_color": "#" + col_hex,
		"clipped_x": clipped,
	})


func _record_ui_shot_metrics(shot_name: String, main_node: MainGame) -> void:
	var vp_rect: Rect2 = get_root().get_visible_rect()
	var panels: Dictionary = {}
	var samples: Array = []

	if main_node._main_menu != null:
		_add_panel_metric(panels, "MainMenuCard", main_node._main_menu._card)
		_add_ctrl_sample(samples, "menu_title", main_node._main_menu._title_lbl, "title_MInd")
		_add_ctrl_sample(samples, "menu_subtitle", main_node._main_menu._sub_lbl, "subtitle_MainMenu")
		_add_ctrl_sample(samples, "menu_footer", main_node._main_menu._footer_lbl, "footer_MainMenu")
		_add_ctrl_sample(samples, "menu_btn_campaign", main_node._main_menu._btn_campaign, "normal")
		_add_ctrl_sample(samples, "menu_btn_sandbox", main_node._main_menu._btn_sandbox, "normal")
		_add_ctrl_sample(samples, "menu_btn_continue", main_node._main_menu._btn_continue, "disabled")
		_add_ctrl_sample(samples, "menu_btn_database", main_node._main_menu._btn_database, "normal")
		_add_ctrl_sample(samples, "menu_btn_settings", main_node._main_menu._btn_settings, "normal")
		_add_ctrl_sample(samples, "menu_btn_quit", main_node._main_menu._btn_quit, "normal")

	if main_node.hud != null:
		_add_panel_metric(panels, "HUD_TopStage", main_node.hud._top_stage)
		_add_panel_metric(panels, "HUD_ClusterLeft", main_node.hud._cluster_left)
		_add_panel_metric(panels, "HUD_ClusterCenter", main_node.hud._cluster_center)
		_add_panel_metric(panels, "HUD_ClusterRight", main_node.hud._cluster_right)
		_add_panel_metric(panels, "HUD_BrownoutPill", main_node.hud._brownout_pill)
		_add_panel_metric(panels, "HUD_PauseBanner", main_node.hud._pause_banner)
		_add_panel_metric(panels, "HUD_CorePopup", main_node.hud._core_popup)
		_add_panel_metric(panels, "HUD_SystemPopover", main_node.hud._system_popover)

		_add_ctrl_sample(samples, "hud_power_label", main_node.hud._power_label, "power")
		if main_node.hud._brownout_pill != null and main_node.hud._brownout_pill.get_child_count() > 0:
			_add_ctrl_sample(samples, "hud_brownout_text", main_node.hud._brownout_pill.get_child(0) as Control, "warning")
		_add_ctrl_sample(samples, "hud_wave_label", main_node.hud._wave_label, "error_or_normal")
		_add_ctrl_sample(samples, "hud_wave_dir_label", main_node.hud._wave_dir_label, "warning")
		_add_ctrl_sample(samples, "hud_unit_cap_label", main_node.hud._unit_cap_label, "fluid")
		_add_ctrl_sample(samples, "hud_rts_sel_label", main_node.hud._rts_sel_label, "normal_ok")
		_add_ctrl_sample(samples, "hud_call_wave_btn", main_node.hud._call_wave_btn, "normal")
		_add_ctrl_sample(samples, "hud_btn_tech", main_node.hud._btn_tech, "normal")
		_add_ctrl_sample(samples, "hud_btn_pause", main_node.hud._btn_pause, "fluid" if main_node.hud._paused else "normal")
		if main_node.hud._pause_banner != null and main_node.hud._pause_banner.get_child_count() > 0:
			_add_ctrl_sample(samples, "hud_pause_banner_lbl", main_node.hud._pause_banner.get_child(0) as Control, "fluid")
		_add_ctrl_sample(samples, "hud_sys_btn_save", main_node.hud._btn_save, "normal")
		_add_ctrl_sample(samples, "hud_sys_btn_menu", main_node.hud._btn_menu, "error_border")

	if main_node.build_bar != null:
		_add_panel_metric(panels, "BuildBar", main_node.build_bar)
		_add_panel_metric(panels, "BuildTooltip", main_node.build_bar._tooltip_panel)
		for gid_v: Variant in main_node.build_bar._tab_buttons.keys():
			var gid: String = str(gid_v)
			_add_ctrl_sample(samples, "build_tab_" + gid, main_node.build_bar._tab_buttons[gid_v] as Control, "buildbar_tab")
		_add_ctrl_sample(samples, "build_btn_rotate", main_node.build_bar._btn_rotate, "normal")
		_add_ctrl_sample(samples, "build_btn_flip", main_node.build_bar._btn_flip, "normal")
		_add_ctrl_sample(samples, "build_btn_gravel", main_node.build_bar._btn_gravel, "normal")
		_add_ctrl_sample(samples, "build_btn_deconstruct", main_node.build_bar._btn_deconstruct, "normal")
		_add_ctrl_sample(samples, "tooltip_title", main_node.build_bar._tooltip_title, "tooltip_title")
		_add_ctrl_sample(samples, "tooltip_meta", main_node.build_bar._tooltip_meta, "tooltip_meta")
		_add_ctrl_sample(samples, "tooltip_cost", main_node.build_bar._tooltip_cost, "tooltip_cost")
		_add_ctrl_sample(samples, "tooltip_notes", main_node.build_bar._tooltip_notes, "tooltip_notes")
		if main_node.build_bar._items_box != null:
			for c: Node in main_node.build_bar._items_box.get_children():
				if c is Button and str(c.get_meta("bid", "")) in ["K1", "K4"]:
					var card_bid: String = str(c.get_meta("bid", ""))
					_add_panel_metric(panels, "BuildCard_" + card_bid, c as Control)

	if main_node.minimap != null:
		_add_panel_metric(panels, "Minimap", main_node.minimap)
		_add_panel_metric(panels, "MinimapCard", main_node.minimap._card)
		_add_ctrl_sample(samples, "minimap_expand_btn", main_node.minimap._floating_expand_btn, "normal")

	if main_node.inspector != null:
		_add_panel_metric(panels, "BuildingInspector", main_node.inspector)
		_add_ctrl_sample(samples, "inspector_title", main_node.inspector._title_lbl, "normal")
		_add_ctrl_sample(samples, "inspector_meta", main_node.inspector._meta_lbl, "muted")
		_add_ctrl_sample(samples, "inspector_hp_lbl", main_node.inspector._hp_lbl, "normal")
		_add_ctrl_sample(samples, "inspector_live_stats", main_node.inspector._live_stats_lbl, "secondary")
		_add_ctrl_sample(samples, "inspector_btn_deconstruct", main_node.inspector._btn_deconstruct, "error")

	if main_node.tech_tree != null:
		_add_panel_metric(panels, "TechTreePanel", main_node.tech_tree)
		_add_ctrl_sample(samples, "tech_tab_tech", main_node.tech_tree._tab_btn_tech, "normal")
		_add_ctrl_sample(samples, "tech_tab_db", main_node.tech_tree._tab_btn_db, "normal")
		if main_node.tech_tree.visible:
			for sample_tid: String in ["t0_starter", "t1_metallurgy", "t1_logistics", "t3_quantum"]:
				if main_node.tech_tree._node_cards.has(sample_tid):
					var ncard: Control = main_node.tech_tree._node_cards[sample_tid] as Control
					_add_panel_metric(panels, "TechCard_" + sample_tid, ncard)

	if main_node._settings_modal != null:
		_add_panel_metric(panels, "SettingsCard", main_node._settings_modal._card)
		_add_ctrl_sample(samples, "settings_chk_mute", main_node._settings_modal._chk_mute, "normal")

	_ui_metrics[shot_name] = {
		"viewport": [vp_rect.size.x, vp_rect.size.y],
		"panels": panels,
		"samples": samples,
	}


func _save_ui_metrics(out_dir: String) -> void:
	var abs_json: String = ProjectSettings.globalize_path(out_dir.path_join("ui_metrics.json"))
	var f: FileAccess = FileAccess.open(abs_json, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(_ui_metrics, "\t"))
		f.close()
		print("[METRICS] Saved %s" % abs_json)
	else:
		printerr("[METRICS FAIL] Could not write %s" % abs_json)


func _run_earthy_final_capture_sequence(main_node: MainGame, out_dir: String) -> void:
	var w: SimWorld = main_node.world
	var co: Vector2i = w.core_origin
	main_node.hud.set_freecam_state(true)
	main_node.camera.set_free_cam(true)

	# Map biome ids -> indices
	var biome_idx_by_id: Dictionary = {}
	for i: int in range(w.biomes_data.size()):
		var b_dict: Dictionary = w.biomes_data[i] as Dictionary
		biome_idx_by_id[str(b_dict.get("id", ""))] = i

	# -----------------------------------------------------------------------
	# Part A: Capture All 6 Biomes cleanly on dedicated far-NW showcase zone (22, 22)
	# (plus UNEXPLORED FoW border in 03_biome_plains_forest.png for R2 RGB check!)
	# -----------------------------------------------------------------------
	var b_origin := Vector2i(22, 22)
	var biome_specs: Array[Dictionary] = [
		{
			"id": "plains_forest",
			"file": "03_biome_plains_forest.png",
			"fow_split": true,
			"liquid": "water",
			"deps": ["stone", "iron_ore", "copper_ore", "coal", "wood", "plant_fiber", "seeds"],
			"bldgs": ["K1", "K5", "T1a"],
		},
		{
			"id": "rocky_hills",
			"file": "04_biome_rocky_hills.png",
			"fow_split": false,
			"liquid": "water",
			"deps": ["stone", "iron_ore", "tin_ore", "lead_ore", "coal", "limestone"],
			"bldgs": ["K4", "T1b", "M2"],
		},
		{
			"id": "desert_salt_flats",
			"file": "05_biome_desert_salt_flats.png",
			"fow_split": false,
			"liquid": "water",
			"deps": ["sand", "salt", "clay", "sulfur", "crude_oil", "natural_gas"],
			"bldgs": ["K6", "K7", "T6a"],
		},
		{
			"id": "swamp_wetlands",
			"file": "06_biome_swamp_wetlands.png",
			"fow_split": false,
			"liquid": "water",
			"deps": ["algae", "plant_fiber", "resin", "wood", "clay", "crude_oil"],
			"bldgs": ["K3", "K5", "V8b"],
		},
		{
			"id": "volcanic_belt",
			"file": "07_biome_volcanic_belt.png",
			"fow_split": false,
			"liquid": "lava",
			"deps": ["sulfur", "coal", "lead_ore", "stone", "iron_ore", "natural_gas"],
			"bldgs": ["D6", "M3", "T7a"],
		},
		{
			"id": "polar_tundra",
			"file": "08_biome_polar_tundra.png",
			"fow_split": false,
			"liquid": "water",
			"deps": ["ice", "tin_ore", "salt", "stone", "lead_ore"],
			"bldgs": ["K4", "M12", "T10a"],
		},
	]

	var saved_drone_pos: Vector2 = w.drone.position
	w.drone.position = (Vector2(co) + Vector2(2.5, 2.5)) * SimWorld.TILE_SIZE

	for spec: Dictionary in biome_specs:
		var bid_name: String = str(spec["id"])
		var b_idx: int = int(biome_idx_by_id.get(bid_name, 0))
		var fow_split: bool = bool(spec.get("fow_split", false))
		var spawned_eids: Array[int] = []

		for dy: int in range(-18, 20):
			for dx: int in range(-22, 26):
				var t := b_origin + Vector2i(dx, dy)
				if not w.grid.in_bounds(t):
					continue
				w.grid.set_biome_index(t, b_idx)
				w.grid.set_deposit(t, "")
				w.grid.set_gravel_road(t, false)
				for li: int in [SimWorld.Layer.LAYER_FLUID, SimWorld.Layer.LAYER_GROUND, SimWorld.Layer.LAYER_AIR]:
					var eeid: int = w.grid.get_entity_at(t, li)
					if eeid > 0 and eeid != w.core_entity_id:
						w.destroy_entity(eeid)
				if fow_split and dx < -4:
					w.fog.static_grid[t.y * w.grid.width + t.x] = SimWorld.FogState.UNEXPLORED
					w.fog.grid[t.y * w.grid.width + t.x] = SimWorld.FogState.UNEXPLORED
				else:
					w.fog.static_grid[t.y * w.grid.width + t.x] = SimWorld.FogState.VISIBLE
					w.fog.grid[t.y * w.grid.width + t.x] = SimWorld.FogState.VISIBLE

		# Add contrasting neighbor plateau on NE corner to show Diorama cliffs
		if bid_name != "rocky_hills" and biome_idx_by_id.has("rocky_hills"):
			var r_idx: int = int(biome_idx_by_id["rocky_hills"])
			for dy: int in range(-10, -4):
				for dx: int in range(7, 16):
					var ct := b_origin + Vector2i(dx, dy)
					if w.grid.in_bounds(ct):
						w.grid.set_biome_index(ct, r_idx)

		# Liquid pond (water or lava)
		var liq_id: String = str(spec["liquid"])
		for pt: Vector2i in [
			Vector2i(-2, 2), Vector2i(-1, 2), Vector2i(0, 2),
			Vector2i(-3, 3), Vector2i(-2, 3), Vector2i(-1, 3), Vector2i(0, 3), Vector2i(1, 3),
			Vector2i(-2, 4), Vector2i(-1, 4), Vector2i(0, 4), Vector2i(1, 4),
		]:
			w.grid.set_deposit(b_origin + pt, liq_id)

		# Native deposits strip
		var deps_arr: Array = spec["deps"] as Array
		for di: int in range(deps_arr.size()):
			var dt := b_origin + Vector2i(-1 + di * 2, -2)
			w.grid.set_deposit(dt, str(deps_arr[di]))
			w.grid.set_deposit(dt + Vector2i(0, 1), str(deps_arr[di]))

		# Sample gravel road
		w.core_try_insert("gravel", 40)
		for gx: int in range(3, 10):
			w.place_gravel_road(b_origin + Vector2i(gx, 2))
			w.place_gravel_road(b_origin + Vector2i(gx, 3))

		# Vision beacons for non-fow_split shots (or east side only for fow_split)
		if fow_split:
			for bx: int in [0, 6, 12]:
				for by: int in [-4, 4]:
					var e_b: int = w.execute_build_plan("D2a", b_origin + Vector2i(bx, by), SimWorld.Direction.EAST)
					if e_b > 0:
						spawned_eids.append(e_b)
		else:
			var bldgs_arr: Array = spec["bldgs"] as Array
			for bi: int in range(bldgs_arr.size()):
				var b_code: String = str(bldgs_arr[bi])
				var b_pos := b_origin + Vector2i(3 + bi * 4, 4)
				if b_code == "D6":
					b_pos = b_origin + Vector2i(2, 3)
				var beid: int = w.execute_build_plan(b_code, b_pos, SimWorld.Direction.EAST)
				if beid > 0:
					spawned_eids.append(beid)

		main_node.renderer.rebuild_terrain_cache()
		if fow_split:
			w.step_tick()
			for dy: int in range(-18, 20):
				for dx: int in range(-22, -4):
					var ut := b_origin + Vector2i(dx, dy)
					if w.grid.in_bounds(ut):
						w.fog.static_grid[ut.y * w.grid.width + ut.x] = SimWorld.FogState.UNEXPLORED
						w.fog.grid[ut.y * w.grid.width + ut.x] = SimWorld.FogState.UNEXPLORED
		else:
			w.step_tick()
			for dy: int in range(-18, 20):
				for dx: int in range(-22, 26):
					var vt := b_origin + Vector2i(dx, dy)
					if w.grid.in_bounds(vt):
						w.fog.static_grid[vt.y * w.grid.width + vt.x] = SimWorld.FogState.VISIBLE
						w.fog.grid[vt.y * w.grid.width + vt.x] = SimWorld.FogState.VISIBLE

		var focus_b: Vector2 = (Vector2(b_origin) + Vector2(-1.5 if fow_split else 4.0, 1.5)) * SimWorld.TILE_SIZE
		main_node.camera.set_zoom_index(3) # 1.25x
		main_node.camera.zoom = Vector2(1.25, 1.25)
		main_node.camera.focus_world_pos(focus_b, true)
		var prev_paused: bool = main_node._tactical_paused
		main_node._tactical_paused = true
		await _wait_frames(8)
		_capture_png(out_dir.path_join(str(spec["file"])))
		main_node._tactical_paused = prev_paused

		for eid_rm: int in spawned_eids:
			if w.entities.has(eid_rm):
				w.destroy_entity(eid_rm)

	w.drone.position = saved_drone_pos

	# -----------------------------------------------------------------------
	# Part B: Full Showcase around C1 Core (W1..W9, V1/V3/V12/V8a/V8b/V13, Allies, Enemies + Boss)
	# -----------------------------------------------------------------------
	var plains_idx: int = int(biome_idx_by_id.get("plains_forest", 0))
	var rocky_idx: int = int(biome_idx_by_id.get("rocky_hills", 1))
	for dy: int in range(-16, 18):
		for dx: int in range(-16, 30):
			var t := co + Vector2i(dx, dy)
			if not w.grid.in_bounds(t):
				continue
			w.grid.set_biome_index(t, plains_idx)
			w.fog.static_grid[t.y * w.grid.width + t.x] = SimWorld.FogState.VISIBLE
			w.fog.grid[t.y * w.grid.width + t.x] = SimWorld.FogState.VISIBLE
			if dx >= 0 and dx < 5 and dy >= 0 and dy < 5:
				continue
			w.grid.set_deposit(t, "")
			w.grid.set_gravel_road(t, false)
			for l_i: int in [SimWorld.Layer.LAYER_FLUID, SimWorld.Layer.LAYER_GROUND, SimWorld.Layer.LAYER_AIR]:
				var eid: int = w.grid.get_entity_at(t, l_i)
				if eid > 0 and eid != w.core_entity_id:
					w.destroy_entity(eid)

	# Rocky cliffs on NW & NE
	for dy: int in range(-14, -7):
		for dx: int in range(-12, -2):
			var ct := co + Vector2i(dx, dy)
			if w.grid.in_bounds(ct):
				w.grid.set_biome_index(ct, rocky_idx)
	for dy: int in range(-14, -7):
		for dx: int in range(8, 22):
			var ct := co + Vector2i(dx, dy)
			if w.grid.in_bounds(ct):
				w.grid.set_biome_index(ct, rocky_idx)

	# Water pond (SW) + Lava pool (NW)
	for pt: Vector2i in [
		Vector2i(-7, 4), Vector2i(-6, 4), Vector2i(-5, 4),
		Vector2i(-8, 5), Vector2i(-7, 5), Vector2i(-6, 5), Vector2i(-5, 5), Vector2i(-4, 5),
		Vector2i(-7, 6), Vector2i(-6, 6), Vector2i(-5, 6),
	]:
		w.grid.set_deposit(co + pt, "water")
	for lt: Vector2i in [
		Vector2i(-7, -6), Vector2i(-6, -6), Vector2i(-5, -6),
		Vector2i(-8, -5), Vector2i(-7, -5), Vector2i(-6, -5), Vector2i(-5, -5),
		Vector2i(-7, -4), Vector2i(-6, -4),
	]:
		w.grid.set_deposit(co + lt, "lava")

	# Deposits
	for dy: int in range(2):
		for dx: int in range(2):
			w.grid.set_deposit(co + Vector2i(7 + dx, -4 + dy), "iron_ore")
			w.grid.set_deposit(co + Vector2i(4 + dx, -6 + dy), "tin_ore")
	var copper_tile := co + Vector2i(1, -3)
	w.grid.set_deposit(copper_tile, "copper_ore")
	w.grid.set_deposit(copper_tile + Vector2i(1, 0), "copper_ore")
	w.grid.set_deposit(co + Vector2i(-4, -2), "coal")
	w.grid.set_deposit(co + Vector2i(-3, -2), "coal")
	w.grid.set_deposit(co + Vector2i(-5, 0), "stone")
	w.grid.set_deposit(co + Vector2i(-4, 0), "stone")
	w.grid.set_deposit(co + Vector2i(-2, -3), "wood")

	w.core_try_insert("gravel", 200)
	for gx: int in range(-1, 10):
		w.place_gravel_road(co + Vector2i(gx, 6))
		w.place_gravel_road(co + Vector2i(gx, 7))
	main_node.renderer.rebuild_terrain_cache()

	# Core expansion V14 + Power D6/D7/D8/D5/D2b/D2a
	w.execute_build_plan("V14", co + Vector2i(-3, 2), SimWorld.Direction.EAST)
	var d6_eid: int = w.execute_build_plan("D6", co + Vector2i(-4, -5), SimWorld.Direction.EAST)
	var d7_eid: int = w.execute_build_plan("D7", co + Vector2i(-1, -7), SimWorld.Direction.EAST)
	var d8_eid: int = w.execute_build_plan("D8", co + Vector2i(-10, -2), SimWorld.Direction.EAST)
	w.execute_build_plan("D5", co + Vector2i(2, -7), SimWorld.Direction.EAST)
	w.execute_build_plan("D2b", co + Vector2i(5, -2), SimWorld.Direction.EAST)
	w.execute_build_plan("D2a", co + Vector2i(9, -1), SimWorld.Direction.EAST)
	w.execute_build_plan("D2a", co + Vector2i(9, 5), SimWorld.Direction.EAST)

	# Extractors & Crafters (K1, K4, M1, M3, M8) + Belts (V1, V3, V12, V4, V5, V6, V7, V11)
	var k1_eid: int = w.execute_build_plan("K1", co + Vector2i(7, -4), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V1", co + Vector2i(7, -2), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V1", co + Vector2i(7, -1), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V1", co + Vector2i(7, 0), SimWorld.Direction.SOUTH)

	var k4_eid: int = w.execute_build_plan("K4", co + Vector2i(4, -6), SimWorld.Direction.EAST)
	w.execute_build_plan("V3", co + Vector2i(6, -6), SimWorld.Direction.EAST)
	w.execute_build_plan("V3", co + Vector2i(7, -6), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V3", co + Vector2i(7, -5), SimWorld.Direction.SOUTH)

	var m1_eid: int = w.execute_build_plan("M1", co + Vector2i(6, 2), SimWorld.Direction.WEST)
	if m1_eid > 0:
		w.set_building_recipe(m1_eid, "m1_iron_ingot")
	w.execute_build_plan("V12", co + Vector2i(5, 2), SimWorld.Direction.WEST)
	var m8_eid: int = w.execute_build_plan("M8", co + Vector2i(2, 6), SimWorld.Direction.NORTH)
	w.execute_build_plan("V10", co + Vector2i(0, 6), SimWorld.Direction.EAST)

	# Layer 0 Pipes (V8a, V8b, V9, V13) crossing under V1/V3/V12 belts
	var pipes: Array[Dictionary] = []
	for px: int in range(-1, 9):
		var p_bid: String = "V8b" if (px % 3 == 0) else ("V9" if px == 4 else ("V13" if px % 3 == 1 else "V8a"))
		var peid: int = w.execute_build_plan(p_bid, co + Vector2i(px, 1), SimWorld.Direction.EAST)
		if peid > 0:
			pipes.append({ "eid": peid, "fluid": "water" if px < 5 else "coolant", "dir": SimWorld.Direction.EAST })
	for py: int in range(2, 6):
		var peid2: int = w.execute_build_plan("V13" if py >= 4 else "V8b", co + Vector2i(5, py), SimWorld.Direction.NORTH)
		if peid2 > 0:
			pipes.append({ "eid": peid2, "fluid": "crude_oil", "dir": SimWorld.Direction.NORTH })
	w.execute_build_plan("V3", co + Vector2i(5, 0), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V3", co + Vector2i(5, 1), SimWorld.Direction.SOUTH)

	# Robot Factory R1, R3, R6 + Defenses T1b, T5, T11 + ALL 9 Turrets W1..W9 + W2 Relay
	w.execute_build_plan("R1", co + Vector2i(6, 5), SimWorld.Direction.EAST)
	w.execute_build_plan("R6", co + Vector2i(-6, 7), SimWorld.Direction.EAST)
	w.execute_build_plan("T5", co + Vector2i(-2, 0), SimWorld.Direction.EAST)
	w.execute_build_plan("T11", co + Vector2i(9, 2), SimWorld.Direction.EAST)

	for wy: int in range(-6, 9):
		w.execute_build_plan("T1b" if wy % 2 == 0 else "T10a", co + Vector2i(14, wy), SimWorld.Direction.EAST)
	w.execute_build_plan("T3", co + Vector2i(14, 1), SimWorld.Direction.EAST)

	var turret_specs: Array[Dictionary] = [
		{ "id": "W1", "pos": Vector2i(13, -6), "ammo": "stone" },
		{ "id": "W2", "pos": Vector2i(12, -6), "ammo": "stone" },
		{ "id": "W3", "pos": Vector2i(12, -5), "ammo": "steel" },
		{ "id": "W4", "pos": Vector2i(12, -3), "ammo": "lead_ingot" },
		{ "id": "W5", "pos": Vector2i(12, -1), "ammo": "coal" },
		{ "id": "W6", "pos": Vector2i(12, 1), "ammo": "explosive" },
		{ "id": "W7", "pos": Vector2i(12, 3), "ammo": "copper_ingot" },
		{ "id": "W8", "pos": Vector2i(12, 5), "ammo": "explosive" },
		{ "id": "W9", "pos": Vector2i(11, 7), "ammo": "heavy_ammo" },
	]
	for ts: Dictionary in turret_specs:
		var teid: int = w.execute_build_plan(str(ts["id"]), co + (ts["pos"] as Vector2i), SimWorld.Direction.EAST)
		if teid > 0:
			var ib: Dictionary = w.get_entity(teid).get("input_buffer", {}) as Dictionary
			ib[str(ts["ammo"])] = 40

	# Allied units (all 8 types + PlayerDrone)
	if w.combat_system != null:
		var cs: CombatSystem = w.combat_system as CombatSystem
		var ally_placements: Array[Dictionary] = [
			{ "id": "drone_miner", "pos": Vector2i(9, -3) },
			{ "id": "drone_builder", "pos": Vector2i(9, 4) },
			{ "id": "drone_cargo", "pos": Vector2i(7, 4) },
			{ "id": "drone_fighter", "pos": Vector2i(11, 0) },
			{ "id": "bot_vanguard", "pos": Vector2i(10, 1) },
			{ "id": "bot_gunner", "pos": Vector2i(10, 3) },
			{ "id": "tank_t2", "pos": Vector2i(9, 6) },
			{ "id": "gunship_t3", "pos": Vector2i(10, -2) },
		]
		for ap: Dictionary in ally_placements:
			cs.robot_manager.spawn_unit(w, str(ap["id"]), (Vector2(co + (ap["pos"] as Vector2i)) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE, cs.robot_stations)

	w.drone.position = (Vector2(co) + Vector2(1.4, -1.6)) * SimWorld.TILE_SIZE
	w.drone.last_aim_angle = (Vector2(copper_tile) + Vector2(0.5, 0.5) - (Vector2(co) + Vector2(1.4, -1.6))).angle()

	# Warm up factory
	for t: int in range(60):
		w.set_player_drone_input(Vector2.ZERO, copper_tile, Vector2.INF, false, true)
		_keep_wave3_factory_alive(w, k1_eid, k4_eid, m1_eid, m8_eid, d7_eid, d6_eid, pipes)
		if d8_eid > 0 and w.entities.has(d8_eid):
			var d8_in: Dictionary = w.get_entity(d8_eid).get("input_buffer", {}) as Dictionary
			d8_in["coolant"] = 40.0
			w.get_entity(d8_eid)["active"] = true
		w.step_tick()

	# Re-force showcase region VISIBLE before spawning enemy column + Boss
	for dy: int in range(-14, 16):
		for dx: int in range(-12, 28):
			var vt := co + Vector2i(dx, dy)
			if w.grid.in_bounds(vt):
				w.fog.static_grid[vt.y * w.grid.width + vt.x] = SimWorld.FogState.VISIBLE
				w.fog.grid[vt.y * w.grid.width + vt.x] = SimWorld.FogState.VISIBLE

	# Spawn all 8 enemy types (7 regular + Boss Juggernaut)
	if w.combat_system != null:
		var cs2: CombatSystem = w.combat_system as CombatSystem
		var enemy_placements: Array[Dictionary] = [
			{ "id": "swarmer_ground", "pos": Vector2i(17, -5) },
			{ "id": "ranger_ground", "pos": Vector2i(18, -3) },
			{ "id": "bruiser_ground", "pos": Vector2i(17, -1) },
			{ "id": "artillery_ground", "pos": Vector2i(19, 1) },
			{ "id": "heavy_tank_ground", "pos": Vector2i(18, 4) },
			{ "id": "flier_scout", "pos": Vector2i(16, -2) },
			{ "id": "bomber_air", "pos": Vector2i(17, 6) },
			{ "id": "boss_juggernaut", "pos": Vector2i(20, 2) },
		]
		for ep: Dictionary in enemy_placements:
			cs2.enemy_manager.spawn_enemy(w, str(ep["id"]), (Vector2(co + (ep["pos"] as Vector2i)) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE)

	var boss_pos: Vector2 = (Vector2(co + Vector2i(20, 2)) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE
	for t: int in range(16):
		w.set_player_drone_input(Vector2.ZERO, Vector2i(-1, -1), boss_pos, true, true)
		_keep_wave3_factory_alive(w, k1_eid, k4_eid, m1_eid, m8_eid, d7_eid, d6_eid, pipes)
		w.step_tick()
		if t == 12 and main_node.vfx_manager != null:
			main_node.vfx_manager.call("spawn_explosion", boss_pos + Vector2(-24.0, 8.0), 32.0, Color("#E68B3A"))
			main_node.vfx_manager.call("spawn_spark", boss_pos + Vector2(-16.0, -10.0), Color("#F0C05A"), 8)

	# 09_showcase_turrets_units_boss_1080p.png (1920x1080, zoom 1.0x)
	var showcase_focus: Vector2 = (Vector2(co) + Vector2(7.5, 1.0)) * SimWorld.TILE_SIZE
	main_node.camera.set_zoom_index(2) # 1.0x
	main_node.camera.zoom = Vector2(1.0, 1.0)
	main_node.camera.focus_world_pos(showcase_focus, true)
	await _wait_frames(8)
	_capture_png(out_dir.path_join("09_showcase_turrets_units_boss_1080p.png"))

	# 10_xray_1080p.png (1920x1080, zoom 1.5x, X-Ray Layer 0 pipes + dim Layer 1)
	var xray_focus: Vector2 = (Vector2(co) + Vector2(3.5, 1.8)) * SimWorld.TILE_SIZE
	main_node.camera.set_zoom_index(4) # 1.5x
	main_node.camera.zoom = Vector2(1.5, 1.5)
	main_node.camera.focus_world_pos(xray_focus, true)
	main_node.input_ctrl.toggle_xray()
	await _wait_frames(8)
	_capture_png(out_dir.path_join("10_xray_1080p.png"))
	main_node.input_ctrl.toggle_xray()
	await _wait_frames(3)

	# 11_gameplay_1080p.png (1920x1080, zoom 1.25x)
	var base_focus: Vector2 = (Vector2(co) + Vector2(4.0, 1.5)) * SimWorld.TILE_SIZE
	main_node.camera.set_zoom_index(3) # 1.25x
	main_node.camera.zoom = Vector2(1.25, 1.25)
	main_node.camera.focus_world_pos(base_focus, true)
	await _wait_frames(8)
	_capture_png(out_dir.path_join("11_gameplay_1080p.png"))

	# 12_gameplay_720p.png (1280x720, zoom 1.0x)
	main_node.camera.set_zoom_index(2) # 1.0x
	main_node.camera.zoom = Vector2(1.0, 1.0)
	main_node.camera.focus_world_pos(base_focus, true)
	_set_resolution(main_node, Vector2i(1280, 720))
	await _wait_frames(8)
	_capture_png(out_dir.path_join("12_gameplay_720p.png"))

	# 13_tech_tree_720p.png (1280x720, TechTreePanel open to confirm ED-09b zero horizontal scroll)
	main_node._toggle_tech_tree()
	await _wait_frames(8)
	_capture_png(out_dir.path_join("13_tech_tree_720p.png"))
	main_node.tech_tree.close_panel()
	main_node._sync_modal_state()
	await _wait_frames(3)


# ---------------------------------------------------------------------------
# v6.0 Nordic Slate & Copper Clockwork + Real Canyon Rock Walls (Gate B & C)
# ---------------------------------------------------------------------------

func _stage_v6_nordic_arena(main_node: MainGame, is_final: bool) -> Dictionary:
	var w: SimWorld = main_node.world
	var co: Vector2i = w.core_origin

	var plains_idx: int = 0
	var salt_idx: int = 0
	for i: int in range(w.biomes_data.size()):
		var b_id: String = str((w.biomes_data[i] as Dictionary).get("id", ""))
		if b_id == "plains_forest":
			plains_idx = i
		elif b_id == "desert_salt_flats":
			salt_idx = i

	# Clear wide 1080p arena around C1 Core; keep NW corner UNEXPLORED for v6_canyon_wall_150 contrast,
	# and paint a curved Nordic Salt-Flat (desert_salt_flats) biome border on the East behind the defense line.
	for dy: int in range(-18, 19):
		for dx: int in range(-28, 32):
			var t := co + Vector2i(dx, dy)
			if not w.grid.in_bounds(t):
				continue
			var salt_border_x: int = 29 + int(round(sin(float(dy) * 0.35) * 1.5))
			var b_use: int = salt_idx if (dx >= salt_border_x and salt_idx != plains_idx) else plains_idx
			w.grid.set_biome_index(t, b_use)
			w.grid.set_rock_wall(t, false)
			w.grid.set_gravel_road(t, false)
			if dx <= -13 and dy <= -4:
				w.fog.static_grid[t.y * w.grid.width + t.x] = SimWorld.FogState.UNEXPLORED
				w.fog.grid[t.y * w.grid.width + t.x] = SimWorld.FogState.UNEXPLORED
			else:
				w.fog.static_grid[t.y * w.grid.width + t.x] = SimWorld.FogState.VISIBLE
				w.fog.grid[t.y * w.grid.width + t.x] = SimWorld.FogState.VISIBLE
			if dx >= 0 and dx < 5 and dy >= 0 and dy < 5:
				continue
			w.grid.set_deposit(t, "")
			for l_i: int in [SimWorld.Layer.LAYER_FLUID, SimWorld.Layer.LAYER_GROUND, SimWorld.Layer.LAYER_AIR]:
				var eid: int = w.grid.get_entity_at(t, l_i)
				if eid > 0 and eid != w.core_entity_id:
					w.destroy_entity(eid)

	# Real is_rock_wall Canyon Ridges (wall_darkness 1 -> 2 -> 3 + SE cast shadow)
	# 1. Thick NW canyon massif (-12..-5, -9..-3) adjacent to UNEXPLORED FoW at dx <= -13
	for dy: int in range(-9, -2):
		for dx: int in range(-12, -4):
			if (dx == -12 or dx == -5) and (dy == -9 or dy == -3):
				continue
			var rt := co + Vector2i(dx, dy)
			if w.grid.in_bounds(rt):
				w.grid.set_rock_wall(rt, true)

	# 2. North canyon ridge spanned overhead by D2a Pole-Pole copper wire (dx = 4..6, dy = -8..-6)
	for dy: int in range(-8, -5):
		for dx: int in range(4, 7):
			var rt2 := co + Vector2i(dx, dy)
			if w.grid.in_bounds(rt2):
				w.grid.set_rock_wall(rt2, true)

	# 3. East canyon walls flanking the main defense avenue & salt-flat edge (chamfered organic corners)
	for dy: int in range(-10, -4):
		for dx: int in range(16, 20):
			if (dx == 16 or dx == 19) and (dy == -10 or dy == -5):
				continue
			var rt3 := co + Vector2i(dx, dy)
			if w.grid.in_bounds(rt3):
				w.grid.set_rock_wall(rt3, true)
	for dy: int in range(6, 11):
		for dx: int in range(16, 20):
			if (dx == 16 or dx == 19) and (dy == 6 or dy == 10):
				continue
			var rt4 := co + Vector2i(dx, dy)
			if w.grid.in_bounds(rt4):
				w.grid.set_rock_wall(rt4, true)

	w.grid.recompute_wall_darkness()

	# Water pond (SW) for K3 Water Pump & crisp Nordic shore
	for pt: Vector2i in [
		Vector2i(-7, 4), Vector2i(-6, 4), Vector2i(-5, 4),
		Vector2i(-8, 5), Vector2i(-7, 5), Vector2i(-6, 5), Vector2i(-5, 5), Vector2i(-4, 5),
		Vector2i(-7, 6), Vector2i(-6, 6), Vector2i(-5, 6), Vector2i(-4, 6),
		Vector2i(-6, 7), Vector2i(-5, 7),
	]:
		w.grid.set_deposit(co + pt, "water")

	# 4 Core Ores (stone, iron_ore, copper_ore, coal) + wood
	for dy: int in range(2):
		for dx: int in range(2):
			w.grid.set_deposit(co + Vector2i(7 + dx, -3 + dy), "iron_ore")
			w.grid.set_deposit(co + Vector2i(10 + dx, -5 + dy), "iron_ore")
			w.grid.set_deposit(co + Vector2i(-4 + dx, -4 + dy), "wood")
	var copper_tile := co + Vector2i(1, -3)
	w.grid.set_deposit(copper_tile, "copper_ore")
	w.grid.set_deposit(copper_tile + Vector2i(1, 0), "copper_ore")
	w.grid.set_deposit(co + Vector2i(-4, -1), "coal")
	w.grid.set_deposit(co + Vector2i(-3, -1), "coal")
	w.grid.set_deposit(co + Vector2i(-5, 1), "stone")
	w.grid.set_deposit(co + Vector2i(-4, 1), "stone")

	# Gravel road courtyard south of C1 Core
	w.core_try_insert("gravel", 200)
	for gx: int in range(-2, 11):
		w.place_gravel_road(co + Vector2i(gx, 8))
		w.place_gravel_road(co + Vector2i(gx, 9))

	main_node.renderer.rebuild_terrain_cache()

	# 20 Primary M1 Nordic Buildings (rich showcase with 2x K1, 2x M1, 2x M2, 2x W1/W3, belt loops, bastion & outposts)
	var k1_eid: int = w.execute_build_plan("K1", co + Vector2i(7, -3), SimWorld.Direction.SOUTH)
	var k1_b_eid: int = w.execute_build_plan("K1", co + Vector2i(10, -5), SimWorld.Direction.SOUTH)
	var k2_eid: int = w.execute_build_plan("K2", co + Vector2i(-4, -4), SimWorld.Direction.SOUTH)
	var k3_eid: int = w.execute_build_plan("K3", co + Vector2i(-3, 4), SimWorld.Direction.EAST)
	var k6_eid: int = w.execute_build_plan("K6", co + Vector2i(0, -6), SimWorld.Direction.SOUTH)
	if k6_eid > 0:
		(w.get_entity(k6_eid)["input_buffer"] as Dictionary)["wood"] = 12

	# Power: D1 + D2a Poles (Pole-to-Pole catenary copper span over NW rock ridge + perimeter vision)
	var d1_eid: int = w.execute_build_plan("D1", co + Vector2i(2, -5), SimWorld.Direction.SOUTH)
	if d1_eid > 0:
		var d1_in: Dictionary = w.get_entity(d1_eid).get("input_buffer", {}) as Dictionary
		d1_in["water"] = 40.0
		d1_in["coal"] = 20.0
	for pole_off: Vector2i in [
		Vector2i(2, -7), Vector2i(8, -7), Vector2i(5, -1), Vector2i(11, 5),
		Vector2i(-6, 0), Vector2i(-9, 6), Vector2i(15, -2), Vector2i(17, 4),
		Vector2i(-2, 10), Vector2i(9, 10), Vector2i(21, -2), Vector2i(21, 5),
	]:
		w.execute_build_plan("D2a", co + pole_off, SimWorld.Direction.EAST)

	# Smelter line #1: K1 #1 -> V1 -> M1 #1 -> V1 -> C1 Core
	w.execute_build_plan("V1", co + Vector2i(7, -1), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V1", co + Vector2i(7, 0), SimWorld.Direction.SOUTH)
	var m1_eid: int = w.execute_build_plan("M1", co + Vector2i(6, 1), SimWorld.Direction.WEST)
	if m1_eid > 0:
		w.set_building_recipe(m1_eid, "m1_iron_ingot")
	w.execute_build_plan("V1", co + Vector2i(5, 1), SimWorld.Direction.WEST)

	# Smelter line #2: K1 #2 -> V1 -> M1 #2 -> V1 -> C1 Core
	for cy: int in range(-3, 3):
		w.execute_build_plan("V1", co + Vector2i(10, cy), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V1", co + Vector2i(10, 3), SimWorld.Direction.WEST)
	var m1_b_eid: int = w.execute_build_plan("M1", co + Vector2i(8, 3), SimWorld.Direction.WEST)
	if m1_b_eid > 0:
		w.set_building_recipe(m1_b_eid, "m1_iron_ingot")
	w.execute_build_plan("V1", co + Vector2i(7, 3), SimWorld.Direction.WEST)
	w.execute_build_plan("V1", co + Vector2i(6, 3), SimWorld.Direction.WEST)
	w.execute_build_plan("V1", co + Vector2i(5, 3), SimWorld.Direction.WEST)

	# Two M2 Brickworks/Crushers + R2 Rally Hub
	var m2_eid: int = w.execute_build_plan("M2", co + Vector2i(-3, 1), SimWorld.Direction.EAST)
	if m2_eid > 0:
		w.set_building_recipe(m2_eid, "m2_brick")
	var m2_b_eid: int = w.execute_build_plan("M2", co + Vector2i(0, 6), SimWorld.Direction.EAST)
	if m2_b_eid > 0:
		w.set_building_recipe(m2_b_eid, "m2_brick")
	var m1_c_eid: int = w.execute_build_plan("M1", co + Vector2i(-3, -7), SimWorld.Direction.SOUTH)
	if m1_c_eid > 0:
		w.set_building_recipe(m1_c_eid, "m1_iron_ingot")
	var m2_c_eid: int = w.execute_build_plan("M2", co + Vector2i(-7, 1), SimWorld.Direction.EAST)
	if m2_c_eid > 0:
		w.set_building_recipe(m2_c_eid, "m2_brick")
	var d1_b_eid: int = w.execute_build_plan("D1", co + Vector2i(9, 6), SimWorld.Direction.NORTH)
	if d1_b_eid > 0:
		var d1_b_in: Dictionary = w.get_entity(d1_b_eid).get("input_buffer", {}) as Dictionary
		d1_b_in["water"] = 40.0
		d1_b_in["coal"] = 20.0
	var m1_d_eid: int = w.execute_build_plan("M1", co + Vector2i(17, 1), SimWorld.Direction.WEST)
	if m1_d_eid > 0:
		w.set_building_recipe(m1_d_eid, "m1_iron_ingot")
	var m1_e_eid: int = w.execute_build_plan("M1", co + Vector2i(17, -2), SimWorld.Direction.WEST)
	if m1_e_eid > 0:
		w.set_building_recipe(m1_e_eid, "m1_iron_ingot")
	w.execute_build_plan("K6", co + Vector2i(-9, -1), SimWorld.Direction.EAST)
	w.execute_build_plan("R2", co + Vector2i(3, 6), SimWorld.Direction.EAST)

	# V4 crossing + V5 splitter + V6 bridge over belt
	w.execute_build_plan("V1", co + Vector2i(5, 5), SimWorld.Direction.EAST)
	w.execute_build_plan("V4", co + Vector2i(6, 5), SimWorld.Direction.EAST)
	w.execute_build_plan("V1", co + Vector2i(7, 5), SimWorld.Direction.EAST)
	w.execute_build_plan("V1", co + Vector2i(6, 4), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V1", co + Vector2i(6, 6), SimWorld.Direction.SOUTH)
	var v5_eid: int = w.execute_build_plan("V5", co + Vector2i(8, 5), SimWorld.Direction.EAST)
	if v5_eid > 0:
		w.get_entity(v5_eid)["v5_mode"] = "filter"
		w.get_entity(v5_eid)["filter_item"] = "iron_ore"
	w.execute_build_plan("V1", co + Vector2i(9, 5), SimWorld.Direction.EAST)
	w.execute_build_plan("V1", co + Vector2i(8, 6), SimWorld.Direction.SOUTH)

	w.execute_build_plan("V6", co + Vector2i(4, -2), SimWorld.Direction.EAST)
	w.execute_build_plan("V1", co + Vector2i(5, -2), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V6", co + Vector2i(6, -2), SimWorld.Direction.EAST)

	# Layer 0 Pipes V8b (running under Layer 1 V1 belts with copper sight-glass!) + V9 Check Valve
	var pipes: Array[Dictionary] = []
	for px: int in range(-1, 6):
		var p_bid: String = "V9" if px == 3 else "V8b"
		var peid: int = w.execute_build_plan(p_bid, co + Vector2i(px, 2), SimWorld.Direction.EAST)
		if peid > 0:
			pipes.append({ "eid": peid, "fluid": "water", "dir": SimWorld.Direction.EAST })
	for py: int in range(3, 6):
		var peid2: int = w.execute_build_plan("V8b", co + Vector2i(2, py), SimWorld.Direction.NORTH)
		if peid2 > 0:
			pipes.append({ "eid": peid2, "fluid": "water", "dir": SimWorld.Direction.NORTH })

	# East Bastion Defense Line (T1b/T2 double-layered bastion + 2x W1 + 2x W3 + ammo belt + salt-flat outposts)
	for wy: int in range(-3, 7):
		w.execute_build_plan("T1b" if wy % 2 == 0 else "T2", co + Vector2i(14, wy), SimWorld.Direction.EAST)
	for wy2: int in [-2, -1, 2, 3]:
		w.execute_build_plan("T2", co + Vector2i(15, wy2), SimWorld.Direction.EAST)
	w.execute_build_plan("T1b", co + Vector2i(13, -3), SimWorld.Direction.EAST)
	w.execute_build_plan("T2", co + Vector2i(13, 6), SimWorld.Direction.EAST)
	for ay: int in range(-1, 5):
		w.execute_build_plan("V1", co + Vector2i(11, ay), SimWorld.Direction.SOUTH)

	var w1_eid: int = w.execute_build_plan("W1", co + Vector2i(12, -1), SimWorld.Direction.EAST)
	var w3_eid: int = w.execute_build_plan("W3", co + Vector2i(12, 0), SimWorld.Direction.EAST)
	var w3_b_eid: int = w.execute_build_plan("W3", co + Vector2i(12, 2), SimWorld.Direction.EAST)
	var w1_b_eid: int = w.execute_build_plan("W1", co + Vector2i(12, 4), SimWorld.Direction.EAST)
	for weid: int in [w1_eid, w1_b_eid]:
		if weid > 0:
			(w.get_entity(weid)["input_buffer"] as Dictionary)["stone"] = 30
	for weid3: int in [w3_eid, w3_b_eid]:
		if weid3 > 0:
			(w.get_entity(weid3)["input_buffer"] as Dictionary)["steel"] = 30

	# Forward East Salt-Flats & South vision outposts (real T2/W1 entities keep courtyard naturally VISIBLE)
	var w1_east: int = w.execute_build_plan("W1", co + Vector2i(19, 1), SimWorld.Direction.EAST)
	if w1_east > 0:
		(w.get_entity(w1_east)["input_buffer"] as Dictionary)["stone"] = 20
	for oy: int in range(0, 3):
		w.execute_build_plan("T2", co + Vector2i(20, oy), SimWorld.Direction.EAST)
	var w1_south: int = w.execute_build_plan("W1", co + Vector2i(6, 10), SimWorld.Direction.SOUTH)
	if w1_south > 0:
		(w.get_entity(w1_south)["input_buffer"] as Dictionary)["stone"] = 20
	w.execute_build_plan("T2", co + Vector2i(5, 10), SimWorld.Direction.SOUTH)
	w.execute_build_plan("T2", co + Vector2i(7, 10), SimWorld.Direction.SOUTH)

	if is_final:
		w.execute_build_plan("V14", co + Vector2i(-2, 3), SimWorld.Direction.EAST)
		w.execute_build_plan("R1", co + Vector2i(5, 7), SimWorld.Direction.EAST)

	# PlayerDrone mining copper_ore
	w.drone.position = (Vector2(co) + Vector2(1.4, -1.6)) * SimWorld.TILE_SIZE
	w.drone.last_aim_angle = (Vector2(copper_tile) + Vector2(0.5, 0.5) - (Vector2(co) + Vector2(1.4, -1.6))).angle()
	w.core_try_insert("iron_ore", 160)
	w.core_try_insert("coal", 80)

	# Warm up factory 90 ticks
	for t: int in range(90):
		w.set_player_drone_input(Vector2.ZERO, copper_tile, Vector2.INF, false, true)
		_keep_hero_factory_alive(w, k1_eid, m1_eid)
		_keep_hero_factory_alive(w, k1_b_eid, m1_b_eid)
		if k2_eid > 0 and w.entities.has(k2_eid):
			w.get_entity(k2_eid)["active"] = true
		if k3_eid > 0 and w.entities.has(k3_eid):
			w.get_entity(k3_eid)["active"] = true
		if d1_eid > 0 and w.entities.has(d1_eid):
			var d1_in2: Dictionary = w.get_entity(d1_eid).get("input_buffer", {}) as Dictionary
			d1_in2["water"] = 40.0
			d1_in2["coal"] = 20.0
		for p: Dictionary in pipes:
			var peid: int = int(p["eid"])
			if w.entities.has(peid):
				var ent: Dictionary = w.get_entity(peid)
				ent["fluid_id"] = str(p["fluid"])
				ent["fluid_amount"] = 14.0
				w.fluids.try_insert_fluid(w, peid, str(p["fluid"]), 8.0, int(p["dir"]))
		w.step_tick()
		if t % 12 == 0 and main_node.vfx_manager != null and m1_eid > 0:
			var m1_ent: Dictionary = w.get_entity(m1_eid)
			if not m1_ent.is_empty():
				var m1_org: Vector2i = m1_ent.get("origin", Vector2i.ZERO) as Vector2i
				main_node.vfx_manager.call("spawn_smoke", (Vector2(m1_org) + Vector2(1.0, 0.7)) * SimWorld.TILE_SIZE)

	# Keep active 1.0x courtyard VISIBLE while preserving NW UNEXPLORED pocket next to NW canyon wall
	for dy: int in range(-18, 19):
		for dx: int in range(-28, 32):
			var vt := co + Vector2i(dx, dy)
			if not w.grid.in_bounds(vt):
				continue
			if dx <= -13 and dy <= -4:
				w.fog.static_grid[vt.y * w.grid.width + vt.x] = SimWorld.FogState.UNEXPLORED
				w.fog.grid[vt.y * w.grid.width + vt.x] = SimWorld.FogState.UNEXPLORED
			else:
				w.fog.static_grid[vt.y * w.grid.width + vt.x] = SimWorld.FogState.VISIBLE
				w.fog.grid[vt.y * w.grid.width + vt.x] = SimWorld.FogState.VISIBLE

	return {
		"copper_tile": copper_tile,
		"k1_eid": k1_eid,
		"m1_eid": m1_eid,
		"pipes": pipes,
	}


func _run_v6_gate_b_capture_sequence(main_node: MainGame, out_dir: String) -> void:
	var info: Dictionary = _stage_v6_nordic_arena(main_node, false)
	var co: Vector2i = main_node.world.core_origin
	var wide_center: Vector2 = (Vector2(co) + Vector2(3.5, 0.8)) * SimWorld.TILE_SIZE
	var close_center: Vector2 = (Vector2(co) + Vector2(5.5, 1.2)) * SimWorld.TILE_SIZE
	var canyon_center: Vector2 = (Vector2(co) + Vector2(-8.0, -6.0)) * SimWorld.TILE_SIZE

	main_node.hud.set_freecam_state(true)
	main_node.camera.set_free_cam(true)
	main_node._tactical_paused = true

	# 1-3. Exact matched camera/frame triplet for KPI 1, 2, 5 & Blur 8px:
	# v6_zoom_100.png, v6_terrain_only.png, v6_no_wires_100.png
	main_node.camera.set_zoom_index(2)
	main_node.camera.zoom = Vector2(1.0, 1.0)
	main_node.camera.focus_world_pos(wide_center, true)
	await _wait_frames(8)
	_capture_png(out_dir.path_join("v6_zoom_100.png"))

	main_node.renderer.set("capture_hide_entities", true)
	main_node.renderer.queue_redraw()
	await _wait_frames(4)
	_capture_png(out_dir.path_join("v6_terrain_only.png"))
	main_node.renderer.set("capture_hide_entities", false)

	main_node.renderer.set("capture_hide_wires", true)
	main_node.renderer.queue_redraw()
	await _wait_frames(4)
	_capture_png(out_dir.path_join("v6_no_wires_100.png"))
	main_node.renderer.set("capture_hide_wires", false)
	main_node.renderer.queue_redraw()
	await _wait_frames(3)

	# 4. v6_zoom_075.png (1080p @ 0.75x)
	main_node.camera.set_zoom_index(1)
	main_node.camera.zoom = Vector2(0.75, 0.75)
	main_node.camera.focus_world_pos(wide_center, true)
	await _wait_frames(6)
	_capture_png(out_dir.path_join("v6_zoom_075.png"))

	# 5. v6_zoom_150.png (1080p @ 1.5x)
	main_node.camera.set_zoom_index(4)
	main_node.camera.zoom = Vector2(1.5, 1.5)
	main_node.camera.focus_world_pos(close_center, true)
	await _wait_frames(6)
	_capture_png(out_dir.path_join("v6_zoom_150.png"))

	# 6. v6_canyon_wall_150.png (1080p @ 1.5x focused on NW canyon wall_darkness 1..3 + FoW border)
	main_node.camera.set_zoom_index(4)
	main_node.camera.zoom = Vector2(1.5, 1.5)
	main_node.camera.focus_world_pos(canyon_center, true)
	await _wait_frames(6)
	_capture_png(out_dir.path_join("v6_canyon_wall_150.png"))

	# 7. v6_xray_100.png (1080p @ 1.0x, Tab X-Ray showing Layer-0 V8b/V9 pipes)
	main_node.camera.set_zoom_index(2)
	main_node.camera.zoom = Vector2(1.0, 1.0)
	main_node.camera.focus_world_pos(wide_center, true)
	main_node.input_ctrl.toggle_xray()
	await _wait_frames(6)
	_capture_png(out_dir.path_join("v6_xray_100.png"))
	main_node.input_ctrl.toggle_xray()
	await _wait_frames(3)

	# 8. v6_power_grid.png (1080p @ 1.0x, POWER_GRID view showing Pole-Pole + Pole-Machine wires)
	main_node.renderer.set_view_mode(WorldRenderer.ViewMode.POWER_GRID)
	main_node.renderer.queue_redraw()
	await _wait_frames(6)
	_capture_png(out_dir.path_join("v6_power_grid.png"))
	main_node.renderer.set_view_mode(WorldRenderer.ViewMode.DEFAULT)
	main_node.renderer.queue_redraw()
	await _wait_frames(3)

	# 9. v6_minimap_1080p.png (expanded Minimap [M] showing rock walls #3A4B5C + factory)
	main_node.minimap.set_expanded(true)
	await _wait_frames(6)
	_capture_png(out_dir.path_join("v6_minimap_1080p.png"))
	main_node.minimap.set_expanded(false)
	main_node._sync_modal_state()
	await _wait_frames(3)

	# 10. v6_720p.png (1280x720, 1.0x — HUD 5 right-corner icons + BuildBar + Minimap)
	_set_resolution(main_node, Vector2i(1280, 720))
	await _wait_frames(8)
	_capture_png(out_dir.path_join("v6_720p.png"))
	_set_resolution(main_node, Vector2i(1920, 1080))
	main_node._tactical_paused = false
	var _unused := info


func _run_v6_final_capture_sequence(main_node: MainGame, out_dir: String) -> void:
	# Capture Gate B base shots + KPI triplet into v6_final/, plus all 6 Biomes with real rock walls & combat showcase
	await _run_v6_gate_b_capture_sequence(main_node, out_dir)

	var w: SimWorld = main_node.world
	var co: Vector2i = w.core_origin
	var biome_idx_by_id: Dictionary = {}
	for i: int in range(w.biomes_data.size()):
		var b_dict: Dictionary = w.biomes_data[i] as Dictionary
		biome_idx_by_id[str(b_dict.get("id", ""))] = i

	var b_origin := Vector2i(22, 22)
	var biome_specs: Array[Dictionary] = [
		{ "id": "plains_forest", "file": "03_biome_plains_forest.png", "liquid": "water", "deps": ["stone", "iron_ore", "copper_ore", "coal", "wood"] },
		{ "id": "rocky_hills", "file": "04_biome_rocky_hills.png", "liquid": "water", "deps": ["stone", "iron_ore", "tin_ore", "lead_ore", "limestone"] },
		{ "id": "desert_salt_flats", "file": "05_biome_desert_salt_flats.png", "liquid": "water", "deps": ["sand", "salt", "clay", "sulfur", "crude_oil"] },
		{ "id": "swamp_wetlands", "file": "06_biome_swamp_wetlands.png", "liquid": "water", "deps": ["algae", "plant_fiber", "resin", "wood", "clay"] },
		{ "id": "volcanic_belt", "file": "07_biome_volcanic_belt.png", "liquid": "lava", "deps": ["sulfur", "coal", "lead_ore", "stone", "natural_gas"] },
		{ "id": "polar_tundra", "file": "08_biome_polar_tundra.png", "liquid": "water", "deps": ["ice", "tin_ore", "salt", "stone", "lead_ore"] },
	]

	for spec: Dictionary in biome_specs:
		var bid_name: String = str(spec["id"])
		var b_idx: int = int(biome_idx_by_id.get(bid_name, 0))
		for dy: int in range(-16, 18):
			for dx: int in range(-20, 22):
				var t := b_origin + Vector2i(dx, dy)
				if not w.grid.in_bounds(t):
					continue
				w.grid.set_biome_index(t, b_idx)
				w.grid.set_deposit(t, "")
				w.grid.set_rock_wall(t, dx >= 7 and dx <= 12 and dy >= -8 and dy <= -4)
				w.fog.static_grid[t.y * w.grid.width + t.x] = SimWorld.FogState.VISIBLE
				w.fog.grid[t.y * w.grid.width + t.x] = SimWorld.FogState.VISIBLE
		w.grid.recompute_wall_darkness()

		var liq_id: String = str(spec["liquid"])
		for pt: Vector2i in [Vector2i(-2, 2), Vector2i(-1, 2), Vector2i(0, 2), Vector2i(-2, 3), Vector2i(-1, 3), Vector2i(0, 3)]:
			w.grid.set_deposit(b_origin + pt, liq_id)
		var deps_arr: Array = spec["deps"] as Array
		for di: int in range(deps_arr.size()):
			w.grid.set_deposit(b_origin + Vector2i(-1 + di * 2, -2), str(deps_arr[di]))

		main_node.renderer.rebuild_terrain_cache()
		main_node.camera.set_zoom_index(3)
		main_node.camera.zoom = Vector2(1.25, 1.25)
		main_node.camera.focus_world_pos((Vector2(b_origin) + Vector2(3.0, 0.5)) * SimWorld.TILE_SIZE, true)
		main_node._tactical_paused = true
		await _wait_frames(8)
		_capture_png(out_dir.path_join(str(spec["file"])))

	# Combat showcase on main arena
	main_node._tactical_paused = false
	_stage_combat_slice(main_node)
	var combat_focus: Vector2 = (Vector2(co) + Vector2(7.0, 1.0)) * SimWorld.TILE_SIZE
	main_node.camera.set_zoom_index(2)
	main_node.camera.zoom = Vector2(1.0, 1.0)
	main_node.camera.focus_world_pos(combat_focus, true)
	var boss_pos: Vector2 = (Vector2(co + Vector2i(15, 2)) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE
	for t: int in range(18):
		w.set_player_drone_input(Vector2.ZERO, Vector2i(-1, -1), boss_pos, true, true)
		w.step_tick()
		if t == 14 and main_node.vfx_manager != null:
			main_node.vfx_manager.call("spawn_explosion", boss_pos + Vector2(-18.0, 8.0), 32.0, Color("#EB9C49"))
			main_node.vfx_manager.call("spawn_spark", boss_pos + Vector2(-12.0, -10.0), Color("#FAD987"), 8)
	await _wait_frames(6)
	_capture_png(out_dir.path_join("v6_combat_1080p.png"))


func _run_v6_1_final_capture_sequence(main_node: MainGame, out_dir: String) -> void:
	# 1. Campaign T0 Minute-0 (strict Progressive Disclosure: only T0 tabs/buildings, no Power/X-Ray, no /15)
	main_node.start_new_game(false, 42)
	if main_node.audio != null:
		main_node.audio.set_muted(true)
	main_node.input_ctrl.set_process(false)
	main_node.camera.set_zoom_index(2)
	main_node.camera.zoom = Vector2(1.0, 1.0)
	main_node.hud.refresh_all()
	main_node.build_bar._rebuild_items()
	await _wait_frames(10)
	_capture_png(out_dir.path_join("v6_1_t0_campaign.png"))

	# 2. Campaign Mid-Game (T1 unlocked: Power, Pipes/X-Ray, K3/K4/M3/V3/D1/D2a active)
	var cw: SimWorld = main_node.world
	var cco: Vector2i = cw.core_origin
	cw.core_try_insert("brick", 80)
	cw.core_try_insert("iron_ingot", 120)
	cw.core_try_insert("copper_ingot", 80)
	cw.core_try_insert("copper_wire", 80)
	cw.core_try_insert("tin_ore", 40)
	cw.core_try_insert("coal", 60)
	cw.notify_resource_discovered("water")
	cw.notify_resource_discovered("bronze")
	cw.unlock_tech_node("t1_power_water")
	cw.unlock_tech_node("t1_electric_mining")
	cw.unlock_tech_node("t1_metallurgy")
	cw.unlock_tech_node("t1_logistics")
	for dy: int in range(2):
		for dx: int in range(2):
			cw.grid.set_deposit(cco + Vector2i(7 + dx, -2 + dy), "iron_ore")
	var k1_c: int = cw.execute_build_plan("K1", cco + Vector2i(7, -2), SimWorld.Direction.SOUTH)
	cw.execute_build_plan("V1", cco + Vector2i(7, 0), SimWorld.Direction.SOUTH)
	cw.execute_build_plan("V3", cco + Vector2i(7, 1), SimWorld.Direction.WEST)
	var m1_c: int = cw.execute_build_plan("M1", cco + Vector2i(5, 1), SimWorld.Direction.WEST)
	if m1_c > 0:
		cw.set_building_recipe(m1_c, "m1_iron_ingot")
	var d1_c: int = cw.execute_build_plan("D1", cco + Vector2i(2, -4), SimWorld.Direction.SOUTH)
	if d1_c > 0:
		(cw.get_entity(d1_c)["input_buffer"] as Dictionary)["water"] = 30.0
		(cw.get_entity(d1_c)["input_buffer"] as Dictionary)["coal"] = 20.0
	cw.execute_build_plan("D2a", cco + Vector2i(5, -3), SimWorld.Direction.EAST)
	cw.execute_build_plan("V8a", cco + Vector2i(1, -2), SimWorld.Direction.EAST)
	for _t: int in range(45):
		_keep_hero_factory_alive(cw, k1_c, m1_c)
		cw.step_tick()
	main_node.hud.refresh_all()
	main_node.build_bar._rebuild_items()
	main_node.camera.focus_world_pos((Vector2(cco) + Vector2(3.5, 0.8)) * SimWorld.TILE_SIZE, true)
	await _wait_frames(8)
	_capture_png(out_dir.path_join("v6_1_midgame.png"))

	# 3. Full Sandbox + KPI triplet + 6 Biomes + Combat
	main_node.start_new_game(true, 42)
	if main_node.audio != null:
		main_node.audio.set_muted(true)
	main_node.input_ctrl.set_process(false)
	await _run_v6_final_capture_sequence(main_node, out_dir)

	# 4. v6.1 Targeted Close-Ups on Sandbox Arena (C1 Core, 200% Belt/Bridge/Underpass, X-Ray, Canyon, Walls T*)
	main_node.start_new_game(true, 42)
	if main_node.audio != null:
		main_node.audio.set_muted(true)
	main_node.input_ctrl.set_process(false)
	var s_info: Dictionary = _stage_v6_nordic_arena(main_node, true)
	var w: SimWorld = main_node.world
	var co: Vector2i = w.core_origin
	main_node.hud.set_freecam_state(true)
	main_node.camera.set_free_cam(true)

	# Ensure a live V6 bridge transit & belt items are active on the belt showcase cluster
	var v6_src_eid: int = w.grid.get_entity_at(co + Vector2i(4, -2), SimWorld.Layer.LAYER_GROUND)
	if v6_src_eid > 0:
		w.belts.try_insert_solid(w, v6_src_eid, "iron_ore", SimWorld.Direction.EAST)
	for _t: int in range(18):
		_keep_hero_factory_alive(w, int(s_info.get("k1_eid", -1)), int(s_info.get("m1_eid", -1)))
		w.step_tick()

	# Stage a contiguous showcase strip of all 7 atlas walls (T1a, T1b, T2, T3, T6a, T7a, T10a) at East bastion
	var wall_types: Array[String] = ["T1a", "T1b", "T2", "T3", "T6a", "T7a", "T10a"]
	var wall_base: Vector2i = co + Vector2i(13, -7)
	for wi: int in range(wall_types.size()):
		for wy: int in range(2):
			var wt: Vector2i = wall_base + Vector2i(wi * 2, wy)
			var old_e: int = w.grid.get_entity_at(wt, SimWorld.Layer.LAYER_GROUND)
			if old_e > 0:
				w.destroy_entity(old_e)
			w.execute_build_plan(wall_types[wi], wt, SimWorld.Direction.EAST)
		var wt_r: Vector2i = wall_base + Vector2i(wi * 2 + 1, 0)
		var old_r: int = w.grid.get_entity_at(wt_r, SimWorld.Layer.LAYER_GROUND)
		if old_r > 0:
			w.destroy_entity(old_r)
		w.execute_build_plan(wall_types[wi], wt_r, SimWorld.Direction.EAST)

	main_node._tactical_paused = true

	# v6_1_sandbox.png (1.0x full base)
	var wide_center: Vector2 = (Vector2(co) + Vector2(3.5, 0.8)) * SimWorld.TILE_SIZE
	main_node.camera.set_zoom_index(2)
	main_node.camera.zoom = Vector2(1.0, 1.0)
	main_node.camera.focus_world_pos(wide_center, true)
	await _wait_frames(8)
	_capture_png(out_dir.path_join("v6_1_sandbox.png"))

	# v6_1_xray.png (1.5x Tab X-Ray over L0 pipes under L1 belts)
	main_node.camera.set_zoom_index(4)
	main_node.camera.zoom = Vector2(1.5, 1.5)
	main_node.camera.focus_world_pos((Vector2(co) + Vector2(3.0, 2.0)) * SimWorld.TILE_SIZE, true)
	main_node.input_ctrl.toggle_xray()
	await _wait_frames(6)
	_capture_png(out_dir.path_join("v6_1_xray.png"))
	main_node.input_ctrl.toggle_xray()
	await _wait_frames(3)

	# v6_1_canyon.png (1.5x NW organic canyon walls + FoW border)
	main_node.camera.focus_world_pos((Vector2(co) + Vector2(-8.0, -6.0)) * SimWorld.TILE_SIZE, true)
	await _wait_frames(6)
	_capture_png(out_dir.path_join("v6_1_canyon.png"))

	# v6_1_belt_closeup_200.png (2.0x close-up on V1/V3/V4/V5/V6 bridge & belt items)
	main_node.camera.set_zoom_index(5)
	main_node.camera._target_zoom = 2.0
	main_node.camera.zoom = Vector2(2.0, 2.0)
	main_node.camera.focus_world_pos((Vector2(co) + Vector2(6.5, 2.0)) * SimWorld.TILE_SIZE, true)
	await _wait_frames(8)
	_capture_png(out_dir.path_join("v6_1_belt_closeup_200.png"))

	# v6_1_c1_core.png (2.0x close-up on C1 Core — 0 square pad protruding)
	main_node.camera.focus_world_pos((Vector2(co) + Vector2(2.5, 2.5)) * SimWorld.TILE_SIZE, true)
	await _wait_frames(6)
	_capture_png(out_dir.path_join("v6_1_c1_core.png"))

	# v6_1_walls.png (2.0x close-up on 7 distinct atlas walls T1a, T1b, T2, T3, T6a, T7a, T10a)
	main_node.camera.focus_world_pos((Vector2(wall_base) + Vector2(6.5, 0.5)) * SimWorld.TILE_SIZE, true)
	await _wait_frames(6)
	_capture_png(out_dir.path_join("v6_1_walls.png"))
	main_node._tactical_paused = false
