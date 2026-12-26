extends SceneTree

# Real-Rasterizer Visual Slice Screenshot Capture (Phòng 6 · QA & Verification)
# IMPORTANT: Must run WITHOUT --headless so Godot renders real pixels + HDR Bloom!
# Usage:
#   & "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --path c:\MInd --script res://tests/capture_visual_slice.gd
#   & "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --path c:\MInd --script res://tests/capture_visual_slice.gd -- --slice final

const OUT_DIR: String = "res://qa-reports/screenshots"


func _initialize() -> void:
	var slice_mode: String = "gate0"
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i: int in range(args.size()):
		if args[i] == "--slice" and i + 1 < args.size():
			slice_mode = args[i + 1].to_lower()

	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))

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
	await _wait_frames(5)

	# 1. Main Menu 1080p
	var menu_name: String = "main_menu_1080p.png" if slice_mode == "final" else "gate0_menu_1080p.png"
	_capture_png(OUT_DIR.path_join(menu_name))

	# 2. Start Sandbox game on seed 42 & stage showcase factory around C1 Core
	main_node.start_new_game(true, 42)
	if main_node.audio != null:
		main_node.audio.set_muted(true)
	main_node.input_ctrl.set_process(false)

	if slice_mode == "final":
		await _run_final_capture_sequence(main_node)
	else:
		await _run_gate0_capture_sequence(main_node)

	# Clean exit
	get_root().remove_child(main_node)
	main_node.free()
	await process_frame
	print("[CAPTURE PASS] Screenshots written to %s" % ProjectSettings.globalize_path(OUT_DIR))
	quit(0)


func _run_gate0_capture_sequence(main_node: MainGame) -> void:
	var stage_info: Dictionary = _stage_hero_factory(main_node)
	var copper_tile: Vector2i = stage_info["copper_tile"] as Vector2i
	var m1_eid: int = int(stage_info["m1_eid"])
	var k1_eid: int = int(stage_info["k1_eid"])

	for t: int in range(90):
		main_node.world.set_player_drone_input(Vector2.ZERO, copper_tile, Vector2.INF, false, true)
		_keep_hero_factory_alive(main_node.world, k1_eid, m1_eid)
		main_node.world.step_tick()
		if t % 12 == 0 and main_node.vfx_manager != null:
			var m1_ent: Dictionary = main_node.world.get_entity(m1_eid)
			if not m1_ent.is_empty():
				var m1_org: Vector2i = m1_ent.get("origin", Vector2i.ZERO) as Vector2i
				var m1_pos: Vector2 = (Vector2(m1_org) + Vector2(1.0, 0.7)) * SimWorld.TILE_SIZE
				main_node.vfx_manager.call("spawn_smoke", m1_pos)

	var focus_center: Vector2 = (Vector2(main_node.world.core_origin) + Vector2(3.8, 1.5)) * SimWorld.TILE_SIZE
	main_node.camera.set_zoom_index(4) # 1.5x crisp pixel scale
	main_node.camera.zoom = Vector2(1.5, 1.5)
	main_node.camera.focus_world_pos(focus_center, true)
	main_node.hud.set_freecam_state(true)

	for _f: int in range(8):
		main_node.world.set_player_drone_input(Vector2.ZERO, copper_tile, Vector2.INF, false, true)
		_keep_hero_factory_alive(main_node.world, k1_eid, m1_eid)
		await process_frame

	_capture_png(OUT_DIR.path_join("gate0_gameplay_1080p.png"))

	_set_resolution(main_node, Vector2i(1280, 720))
	for _f: int in range(5):
		main_node.world.set_player_drone_input(Vector2.ZERO, copper_tile, Vector2.INF, false, true)
		_keep_hero_factory_alive(main_node.world, k1_eid, m1_eid)
		await process_frame
	_capture_png(OUT_DIR.path_join("gate0_gameplay_720p.png"))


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
