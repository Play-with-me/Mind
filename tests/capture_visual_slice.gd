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

	# Ensure borderless exact sizing so OS window chrome does not clamp 1920x1080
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

	var stage_info: Dictionary = _stage_hero_factory(main_node)
	var copper_tile: Vector2i = stage_info["copper_tile"] as Vector2i
	var m1_eid: int = int(stage_info["m1_eid"])
	var k1_eid: int = int(stage_info["k1_eid"])

	# Run 90 simulation ticks while keeping M1 crafting & PlayerDrone mining
	for t: int in range(90):
		main_node.world.set_player_drone_input(Vector2.ZERO, copper_tile, Vector2.INF, false, true)
		_keep_hero_factory_alive(main_node.world, k1_eid, m1_eid)
		main_node.world.step_tick()
		if t % 12 == 0 and main_node.vfx_manager != null:
			# Ensure live smoke + sparks are emitted during capture warmup
			var m1_ent: Dictionary = main_node.world.get_entity(m1_eid)
			if not m1_ent.is_empty():
				var m1_org: Vector2i = m1_ent.get("origin", Vector2i.ZERO) as Vector2i
				var m1_pos: Vector2 = (Vector2(m1_org) + Vector2(1.0, 0.7)) * SimWorld.TILE_SIZE
				main_node.vfx_manager.call("spawn_smoke", m1_pos)

	# Focus camera cleanly on C1 Core + Hero Factory cluster at 1.5x zoom for crisp pixel visibility
	var focus_center: Vector2 = (Vector2(main_node.world.core_origin) + Vector2(3.8, 1.5)) * SimWorld.TILE_SIZE
	main_node.camera.set_zoom_index(4) # 1.5x crisp pixel scale
	main_node.camera.zoom = Vector2(1.5, 1.5)
	main_node.camera.focus_world_pos(focus_center, true)
	main_node.hud.set_freecam_state(true)

	# Wait 8 render frames so WorldRenderer, VfxManager, WorldEnvironment, and GameHUD render completely
	for _f: int in range(8):
		main_node.world.set_player_drone_input(Vector2.ZERO, copper_tile, Vector2.INF, false, true)
		_keep_hero_factory_alive(main_node.world, k1_eid, m1_eid)
		await process_frame

	if slice_mode == "final":
		_capture_png(OUT_DIR.path_join("gameplay_base_1080p.png"))

		# X-Ray Layer 0 mode
		main_node.input_ctrl.toggle_xray()
		await _wait_frames(5)
		_capture_png(OUT_DIR.path_join("gameplay_xray_1080p.png"))
		main_node.input_ctrl.toggle_xray()
		await _wait_frames(4)

		# Combat view (spawn visible enemies near W1 turrets & fire)
		_stage_combat_slice(main_node)
		for _t: int in range(30):
			main_node.world.step_tick()
		await _wait_frames(6)
		_capture_png(OUT_DIR.path_join("gameplay_combat_1080p.png"))

		# 720p check
		_set_resolution(main_node, Vector2i(1280, 720))
		await _wait_frames(5)
		_capture_png(OUT_DIR.path_join("gameplay_720p.png"))
	else:
		_capture_png(OUT_DIR.path_join("gate0_gameplay_1080p.png"))

		# 3. Switch to 1280x720, relayout UI, wait 5 frames, capture 720p
		_set_resolution(main_node, Vector2i(1280, 720))
		for _f: int in range(5):
			main_node.world.set_player_drone_input(Vector2.ZERO, copper_tile, Vector2.INF, false, true)
			_keep_hero_factory_alive(main_node.world, k1_eid, m1_eid)
			await process_frame
		_capture_png(OUT_DIR.path_join("gate0_gameplay_720p.png"))

	# Clean exit
	get_root().remove_child(main_node)
	main_node.free()
	await process_frame
	print("[CAPTURE PASS] Screenshots written to %s" % ProjectSettings.globalize_path(OUT_DIR))
	quit(0)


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

	# Clear staging area around C1 Core (avoid clearing inside C1 5x5)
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

	# 1. Small natural water pond (auto-tiles N/E/S/W shores) on SW side of C1
	var pond_tiles: Array[Vector2i] = [
		Vector2i(-5, 3), Vector2i(-4, 3), Vector2i(-3, 3),
		Vector2i(-6, 4), Vector2i(-5, 4), Vector2i(-4, 4), Vector2i(-3, 4), Vector2i(-2, 4),
		Vector2i(-5, 5), Vector2i(-4, 5), Vector2i(-3, 5), Vector2i(-2, 5),
		Vector2i(-4, 6), Vector2i(-3, 6),
	]
	for pt: Vector2i in pond_tiles:
		w.grid.set_deposit(co + pt, "water")

	# 2. All 5 Wave 1 deposits visible near C1 Core
	# iron_ore 2x2 under K1
	for dy: int in range(2):
		for dx: int in range(2):
			w.grid.set_deposit(co + Vector2i(8 + dx, -1 + dy), "iron_ore")
	# Extra visible iron_ore outcrop beside K1
	w.grid.set_deposit(co + Vector2i(10, -1), "iron_ore")

	# copper_ore patch north of C1 for PlayerDrone hand-mining
	var copper_tile := co + Vector2i(2, -3)
	w.grid.set_deposit(copper_tile, "copper_ore")
	w.grid.set_deposit(copper_tile + Vector2i(1, 0), "copper_ore")
	w.grid.set_deposit(copper_tile + Vector2i(0, -1), "copper_ore")

	# coal, stone, wood clusters on West side
	w.grid.set_deposit(co + Vector2i(-4, -2), "coal")
	w.grid.set_deposit(co + Vector2i(-3, -2), "coal")
	w.grid.set_deposit(co + Vector2i(-4, -1), "coal")
	w.grid.set_deposit(co + Vector2i(-5, 0), "stone")
	w.grid.set_deposit(co + Vector2i(-4, 0), "stone")
	w.grid.set_deposit(co + Vector2i(-3, 0), "stone")
	w.grid.set_deposit(co + Vector2i(-2, -3), "wood")
	w.grid.set_deposit(co + Vector2i(-2, -2), "wood")

	# Rebuild terrain cache so water auto-tile shores & deposits appear cleanly
	main_node.renderer.rebuild_terrain_cache()

	# 3. Hero Buildings: K1 -> V1 -> M1 (active smelting) -> V1 -> C1 Core
	var k1_eid: int = w.execute_build_plan("K1", co + Vector2i(8, -1), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V1", co + Vector2i(8, 1), SimWorld.Direction.SOUTH)
	w.execute_build_plan("V1", co + Vector2i(8, 2), SimWorld.Direction.SOUTH)

	var m1_eid: int = w.execute_build_plan("M1", co + Vector2i(7, 3), SimWorld.Direction.WEST)
	if m1_eid > 0:
		w.set_building_recipe(m1_eid, "m1_iron_ingot")

	w.execute_build_plan("V1", co + Vector2i(6, 3), SimWorld.Direction.WEST)
	w.execute_build_plan("V1", co + Vector2i(5, 3), SimWorld.Direction.WEST)

	# Also place a small L0 pipe segment (V8b) from pond edge for visual richness
	w.execute_build_plan("V8b", co + Vector2i(-1, 4), SimWorld.Direction.EAST)
	w.execute_build_plan("V8b", co + Vector2i(-1, 3), SimWorld.Direction.NORTH)

	# 4. Defense perimeter: T1b walls + 2 W1 turrets facing East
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

	# 5. Position PlayerDrone near copper_ore and start hand-mining
	w.drone.position = (Vector2(co) + Vector2(1.4, -1.6)) * SimWorld.TILE_SIZE
	w.drone.last_aim_angle = (Vector2(copper_tile) + Vector2(0.5, 0.5) - (Vector2(co) + Vector2(1.4, -1.6))).angle()
	_keep_hero_factory_alive(w, k1_eid, m1_eid)

	return {
		"copper_tile": copper_tile,
		"k1_eid": k1_eid,
		"m1_eid": m1_eid,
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


func _stage_combat_slice(main_node: MainGame) -> void:
	var w: SimWorld = main_node.world
	if w.combat_system == null:
		return
	var cs: CombatSystem = w.combat_system as CombatSystem
	var co: Vector2i = w.core_origin
	for dy: int in range(3):
		var e_pos: Vector2 = (Vector2(co + Vector2i(14, 1 + dy)) + Vector2(0.5, 0.5)) * SimWorld.TILE_SIZE
		cs.enemy_manager.spawn_enemy(w, "swarmer_ground", e_pos)
