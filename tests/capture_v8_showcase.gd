extends SceneTree

# Live Vulkan Showcase Capture for v8.0 Gloss PBR & Full UI Overhaul (Phòng 6 · QA)
# Captures 8 PNGs into res://qa-reports/screenshots/v8_final/ without touching real savegame/settings.
# Run:
#   & "C:\Users\kyuu4\AppData\Local\Programs\Godot\godot.cmd" --path c:\MInd --script res://tests/capture_v8_showcase.gd

const OUT_DIR: String = "res://qa-reports/screenshots/v8_final"
var _settings_backup: PackedByteArray = PackedByteArray()
var _had_settings: bool = false


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	_backup_settings()

	var packed_scene: PackedScene = load("res://src/ui/main.tscn") as PackedScene
	if packed_scene == null:
		printerr("[V8 CAPTURE FAIL] Could not load res://src/ui/main.tscn")
		quit(1)
		return

	var main_node: MainGame = packed_scene.instantiate() as MainGame
	if main_node == null:
		printerr("[V8 CAPTURE FAIL] Could not instantiate MainGame")
		quit(1)
		return

	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_position(Vector2i(0, 0))
	_set_resolution(main_node, Vector2i(1920, 1080))

	get_root().add_child(main_node)
	if main_node.audio != null:
		main_node.audio.set_muted(true)
	await _wait_frames(14)

	# 1. Main Menu (1080p) — orbital backdrop + glossy 3D globe + smoked-glass menu card
	_capture_png(OUT_DIR.path_join("01_main_menu_1080p.png"))

	# Start Sandbox seed 42 & stage compact glossy showcase around Core C1
	main_node.start_new_game(true, 42)
	if main_node.audio != null:
		main_node.audio.set_muted(true)
	if main_node.input_ctrl != null:
		main_node.input_ctrl.set_process(false)
	# Ensure gloss & sunbeams are active for the showcase without saving to user://settings.cfg
	if main_node.renderer != null:
		main_node.renderer.set_gloss_enabled(true)
	if main_node.atmosphere_overlay != null and main_node.atmosphere_overlay.has_method("set_sunbeams_enabled"):
		main_node.atmosphere_overlay.call("set_sunbeams_enabled", true)
	var staged: Dictionary = _stage_v8_showcase(main_node)
	var mw: SimWorld = main_node.world
	var co: Vector2i = mw.core_origin
	var tile_px: float = WorldRenderer.TILE_SIZE

	# Run ticks so belts/machines/fluids populate visibly
	for _t: int in range(180):
		mw.step_tick()

	main_node.camera.set_free_cam(true)
	main_node.camera.focus_world_pos(Vector2(co.x + 2.5, co.y + 0.5) * tile_px, true)
	main_node.camera._target_zoom = 1.0
	main_node.camera.zoom = Vector2(1.0, 1.0)
	main_node._relayout_ui()
	await _wait_frames(10)

	# 2. Gameplay Core (1080p)
	_capture_png(OUT_DIR.path_join("02_gameplay_core_1080p.png"))

	# 3. Gloss closeup on C1 + pond + M1/K1/belts + ore (true 2.2x zoom!)
	main_node.camera.set_free_cam(true)
	main_node.camera.focus_world_pos(Vector2(co.x + 2.2, co.y + 1.6) * tile_px, true)
	main_node.camera._target_zoom = 2.2
	main_node.camera.zoom = Vector2(2.2, 2.2)
	await _wait_frames(8)
	_capture_png(OUT_DIR.path_join("03_gloss_closeup_water_ore_1080p.png"))

	# 4. Inspector fit height on K1 (1.0x zoom) + 04b on M1 (glossy HP/Craft bars!)
	main_node.camera.set_free_cam(true)
	main_node.camera.focus_world_pos(Vector2(co.x + 2.5, co.y + 0.5) * tile_px, true)
	main_node.camera._target_zoom = 1.0
	main_node.camera.zoom = Vector2(1.0, 1.0)
	if main_node.inspector != null:
		for probe_pair: Array in [["K1", int(staged.get("k1_eid", -1))], ["M1", int(staged.get("m1_eid", -1))], ["T1b", int(staged.get("t1b_eid", -1))]]:
			var p_eid: int = int(probe_pair[1])
			if p_eid > 0:
				main_node.inspector.inspect_entity(p_eid)
				await _wait_frames(4)
				var insp_obj: BuildingInspector = main_node.inspector
				var body_min_y: float = insp_obj._body_vb.get_combined_minimum_size().y if insp_obj._body_vb != null else -1.0
				var root_min_y: float = insp_obj._root_vb.get_combined_minimum_size().y if insp_obj._root_vb != null else -1.0
				var avail_y: float = insp_obj._max_bottom_px - insp_obj._clamped_top_px
				var hint_vis: bool = insp_obj._scroll_hint_lbl.visible if insp_obj._scroll_hint_lbl != null else false
				print("[V8 INSP PROBE] %s eid=%d size=%s body_min_y=%.1f root_min_y=%.1f avail_y=%.1f hint_vis=%s controls_cnt=%d" % [
					str(probe_pair[0]), p_eid, str(insp_obj.size), body_min_y, root_min_y, avail_y, str(hint_vis),
					insp_obj._controls_box.get_child_count() if insp_obj._controls_box != null else -1
				])
		# Capture 04 on K1 (compact shrunk height!)
		var k1_eid: int = int(staged.get("k1_eid", -1))
		if k1_eid > 0:
			main_node.inspector.inspect_entity(k1_eid)
		await _wait_frames(8)
		_capture_png(OUT_DIR.path_join("04_inspector_fit_and_bars_1080p.png"))
		# Capture 04b on M1 (glossy HP/Craft bars!)
		var m1_eid: int = int(staged.get("m1_eid", -1))
		if m1_eid > 0:
			main_node.inspector.inspect_entity(m1_eid)
		await _wait_frames(8)
		_capture_png(OUT_DIR.path_join("04b_inspector_m1_1080p.png"))
		main_node.inspector.close_inspector()
	await _wait_frames(4)

	# 5. Settings modal (1080p) — shows Gloss PBR & Sunbeams toggle + smoked glass modal
	if main_node._settings_modal != null:
		main_node._settings_modal.open_modal()
		main_node._sync_modal_state()
	await _wait_frames(8)
	_capture_png(OUT_DIR.path_join("05_settings_and_modal_1080p.png"))
	if main_node._settings_modal != null:
		# Hide directly without calling save_settings() so real user://settings.cfg is never altered
		main_node._settings_modal.visible = false
		main_node._sync_modal_state()
	await _wait_frames(4)

	# 6. TechTreePanel (1080p) — unlocked / ready / locked glass cards
	if main_node.tech_tree != null:
		main_node.tech_tree.open_panel()
		main_node._sync_modal_state()
	await _wait_frames(8)
	_capture_png(OUT_DIR.path_join("06_tech_tree_1080p.png"))
	if main_node.tech_tree != null:
		main_node.tech_tree.close_panel()
		main_node._sync_modal_state()
	await _wait_frames(4)

	# 7. X-Ray Layer 0 (1080p) — gloss=0, veil dimmed, sunbeams hidden, V8a pipes bright
	main_node.camera.set_free_cam(true)
	main_node.camera.focus_world_pos(Vector2(co.x + 2.5, co.y + 1.5) * tile_px, true)
	main_node.camera._target_zoom = 1.25
	main_node.camera.zoom = Vector2(1.25, 1.25)
	if main_node.input_ctrl != null:
		main_node.input_ctrl.xray_active = true
	if main_node.renderer != null:
		main_node.renderer.set_tab_xray(true)
		main_node.renderer.set_view_mode(WorldRenderer.ViewMode.PIPE_XRAY)
	if main_node.hud != null:
		main_node.hud.set_xray_state(true)
	await _wait_frames(16)
	var xray_mode_ok: bool = (
		main_node.renderer != null
		and main_node.renderer.get_effective_view_mode() == WorldRenderer.ViewMode.PIPE_XRAY
	)
	print("[V8 CAPTURE] X-Ray active check: %s" % str(xray_mode_ok))
	_capture_png(OUT_DIR.path_join("07_xray_layer0_1080p.png"))
	if main_node.input_ctrl != null:
		main_node.input_ctrl.xray_active = false
	if main_node.renderer != null:
		main_node.renderer.set_tab_xray(false)
		main_node.renderer.set_view_mode(WorldRenderer.ViewMode.DEFAULT)
	if main_node.hud != null:
		main_node.hud.set_xray_state(false)
	await _wait_frames(12)

	# 8. Gameplay 720p (1280x720) — crisp layout & zero overlap
	_set_resolution(main_node, Vector2i(1280, 720))
	main_node.camera.set_free_cam(true)
	main_node.camera.focus_world_pos(Vector2(co.x + 2.0, co.y + 0.5) * tile_px, true)
	main_node.camera._target_zoom = 1.0
	main_node.camera.zoom = Vector2(1.0, 1.0)
	await _wait_frames(10)
	_capture_png(OUT_DIR.path_join("08_gameplay_720p.png"))

	# Clean shutdown
	if main_node.audio != null:
		main_node.audio.cleanup_audio()
	get_root().remove_child(main_node)
	main_node.free()
	_restore_settings()
	await _wait_frames(2)
	print("[V8 CAPTURE] Completed all 9 screenshots cleanly.")
	quit(0)


func _stage_v8_showcase(main_node: MainGame) -> Dictionary:
	var w: SimWorld = main_node.world
	var co: Vector2i = w.core_origin

	var plains_idx: int = 0
	for i: int in range(w.biomes_data.size()):
		if str((w.biomes_data[i] as Dictionary).get("id", "")) == "plains_forest":
			plains_idx = i
			break

	# Clear tidy arena around Core C1 and reveal Fog of War
	for dy: int in range(-14, 15):
		for dx: int in range(-18, 20):
			var t := co + Vector2i(dx, dy)
			if not w.grid.in_bounds(t):
				continue
			w.grid.set_biome_index(t, plains_idx)
			w.grid.set_rock_wall(t, false)
			w.grid.set_water_depth(t, false, false)
			w.grid.set_gravel_road(t, false)
			w.fog.static_grid[t.y * w.grid.width + t.x] = SimWorld.FogState.VISIBLE
			w.fog.grid[t.y * w.grid.width + t.x] = SimWorld.FogState.VISIBLE
			if dx >= 0 and dx < 5 and dy >= 0 and dy < 5:
				continue
			w.grid.set_deposit(t, "")
			for l_i: int in [SimWorld.Layer.LAYER_FLUID, SimWorld.Layer.LAYER_GROUND, SimWorld.Layer.LAYER_AIR]:
				var eid: int = w.grid.get_entity_at(t, l_i)
				if eid > 0 and eid != w.core_entity_id:
					w.destroy_entity(eid)

	# Give Core starter resources for showcase buildings & tech readiness
	for rid: String in ["wood", "stone", "clay", "iron_ore", "iron_ingot", "copper_ore", "copper_ingot", "coal", "steel", "brick", "concrete", "gravel"]:
		w.core_try_insert(rid, 300)

	# Rock ridge accent on NE corner for height/gloss contrast
	for dy: int in range(-10, -7):
		for dx: int in range(10, 14):
			var rt := co + Vector2i(dx, dy)
			if w.grid.in_bounds(rt):
				w.grid.set_rock_wall(rt, true)
	w.grid.recompute_wall_darkness()

	# Glossy water pond + wet shore right beside Core SW (visible in both wide & closeup!)
	for pt: Vector2i in [
		Vector2i(-5, 3), Vector2i(-4, 3), Vector2i(-3, 3), Vector2i(-2, 3),
		Vector2i(-6, 4), Vector2i(-5, 4), Vector2i(-4, 4), Vector2i(-3, 4), Vector2i(-2, 4),
		Vector2i(-5, 5), Vector2i(-4, 5), Vector2i(-3, 5), Vector2i(-2, 5), Vector2i(-1, 5),
		Vector2i(-4, 6), Vector2i(-3, 6), Vector2i(-2, 6),
	]:
		w.grid.set_deposit(co + pt, "water")

	# Ore veins (iron, copper, coal, stone, crystal/quartz) near Core & water shore
	for off: Vector2i in [Vector2i(6, 1), Vector2i(7, 1), Vector2i(6, 2), Vector2i(7, 2), Vector2i(8, 2)]:
		w.grid.set_deposit(co + off, "iron_ore")
	for off: Vector2i in [Vector2i(6, -3), Vector2i(7, -3), Vector2i(6, -2), Vector2i(7, -2)]:
		w.grid.set_deposit(co + off, "copper_ore")
	for off: Vector2i in [Vector2i(0, 6), Vector2i(1, 6), Vector2i(2, 6), Vector2i(1, 7)]:
		w.grid.set_deposit(co + off, "coal")
	for off: Vector2i in [Vector2i(-3, 0), Vector2i(-4, 0), Vector2i(-3, 1), Vector2i(-4, 1)]:
		w.grid.set_deposit(co + off, "stone")
	for off: Vector2i in [Vector2i(-2, -3), Vector2i(-3, -3), Vector2i(-2, -2)]:
		w.grid.set_deposit(co + off, "wood")
	for off: Vector2i in [Vector2i(3, 6), Vector2i(4, 6)]:
		w.grid.set_deposit(co + off, "quartz")

	# Gravel courtyard strip
	for gx: int in range(0, 10):
		w.place_gravel_road(co + Vector2i(gx, 5))

	main_node.renderer.rebuild_terrain_cache()

	# Production cluster: K1 drills -> V1 belts -> M1 smelters -> C1 Core
	var k1_eid: int = w.execute_build_plan("K1", co + Vector2i(6, 1), SimWorld.Direction.WEST)
	w.execute_build_plan("K1", co + Vector2i(6, -3), SimWorld.Direction.SOUTH)
	var k3_eid: int = w.execute_build_plan("K3", co + Vector2i(-1, 4), SimWorld.Direction.EAST)
	# Clear short run of V8a pipes beside C1 & running under belts (outside C1 5x5 footprint) for X-Ray shot
	for px: int in range(-1, 10):
		var peid: int = w.execute_build_plan("V8a", co + Vector2i(px, 5), SimWorld.Direction.EAST)
		if peid > 0:
			var pent: Dictionary = w.get_entity(peid)
			var pbuf: Dictionary = pent.get("input_buffer", {}) as Dictionary
			pbuf["water"] = 8.0
	for py: int in range(0, 5):
		var peid2: int = w.execute_build_plan("V8a", co + Vector2i(5, py), SimWorld.Direction.NORTH)
		if peid2 > 0:
			var pent2: Dictionary = w.get_entity(peid2)
			var pbuf2: Dictionary = pent2.get("input_buffer", {}) as Dictionary
			pbuf2["water"] = 8.0
	for px2: int in range(5, 11):
		var peid3: int = w.execute_build_plan("V8a", co + Vector2i(px2, 0), SimWorld.Direction.EAST)
		if peid3 > 0:
			var pent3: Dictionary = w.get_entity(peid3)
			var pbuf3: Dictionary = pent3.get("input_buffer", {}) as Dictionary
			pbuf3["water"] = 8.0
	w.execute_build_plan("V11", co + Vector2i(9, 5), SimWorld.Direction.EAST)

	# Smelters (copper/brass & glass highlights!)
	var m1_eid: int = w.execute_build_plan("M1", co + Vector2i(8, -1), SimWorld.Direction.WEST)
	if m1_eid > 0:
		w.set_building_recipe(m1_eid, "m1_iron_ingot")
		var m1_in: Dictionary = w.get_entity(m1_eid).get("input_buffer", {}) as Dictionary
		m1_in["iron_ore"] = 8.0
		m1_in["coal"] = 6.0

	# Belt lines feeding Core & M1
	w.execute_build_plan("V1", co + Vector2i(5, 1), SimWorld.Direction.WEST)
	w.execute_build_plan("V1", co + Vector2i(5, 2), SimWorld.Direction.WEST)
	w.execute_build_plan("V1", co + Vector2i(6, -1), SimWorld.Direction.EAST)
	w.execute_build_plan("V1", co + Vector2i(7, -1), SimWorld.Direction.EAST)
	w.execute_build_plan("V1", co + Vector2i(8, 1), SimWorld.Direction.WEST)
	w.execute_build_plan("V1", co + Vector2i(7, 3), SimWorld.Direction.NORTH)
	w.execute_build_plan("V1", co + Vector2i(7, 2), SimWorld.Direction.NORTH)

	# Power D1 + D2a poles
	var d1_eid: int = w.execute_build_plan("D1", co + Vector2i(2, -4), SimWorld.Direction.SOUTH)
	if d1_eid > 0:
		var d1_in: Dictionary = w.get_entity(d1_eid).get("input_buffer", {}) as Dictionary
		d1_in["water"] = 40.0
		d1_in["coal"] = 20.0
	for po: Vector2i in [Vector2i(5, -3), Vector2i(9, -3), Vector2i(10, 2), Vector2i(0, -4), Vector2i(-2, 2)]:
		w.execute_build_plan("D2a", co + po, SimWorld.Direction.EAST)

	# Defense turret T1b & walls for silhouettes
	var t1b_eid: int = w.execute_build_plan("T1b", co + Vector2i(11, -1), SimWorld.Direction.EAST)
	w.execute_build_plan("W1", co + Vector2i(12, -2), SimWorld.Direction.EAST)
	w.execute_build_plan("W1", co + Vector2i(12, -1), SimWorld.Direction.EAST)
	w.execute_build_plan("W1", co + Vector2i(12, 0), SimWorld.Direction.EAST)
	w.execute_build_plan("W1", co + Vector2i(12, 1), SimWorld.Direction.EAST)

	# Reveal a couple of extra tech nodes for richer TechTree shot
	for tid: String in ["t1_smelting", "t1_power", "t1_fluid"]:
		if w.has_method("reveal_tech_node"):
			w.call("reveal_tech_node", tid)

	return {"k1_eid": k1_eid, "m1_eid": m1_eid, "k3_eid": k3_eid, "d1_eid": d1_eid, "t1b_eid": t1b_eid}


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
		printerr("[V8 CAPTURE FAIL] Viewport texture null for %s" % res_path)
		return
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		printerr("[V8 CAPTURE FAIL] Empty viewport image for %s" % res_path)
		return
	if bool(ProjectSettings.get_setting("rendering/viewport/hdr_2d", false)):
		img.linear_to_srgb()
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	var err: Error = img.save_png(abs_path)
	if err != OK:
		printerr("[V8 CAPTURE FAIL] save_png failed (%d) at %s" % [err, abs_path])
	else:
		print("[V8 CAPTURE] Saved %s (%dx%d)" % [res_path, img.get_width(), img.get_height()])


func _backup_settings() -> void:
	var abs_path: String = ProjectSettings.globalize_path(SettingsModal.CONFIG_PATH)
	_had_settings = FileAccess.file_exists(abs_path)
	if _had_settings:
		_settings_backup = FileAccess.get_file_as_bytes(abs_path)


func _restore_settings() -> void:
	var abs_path: String = ProjectSettings.globalize_path(SettingsModal.CONFIG_PATH)
	if _had_settings:
		var f := FileAccess.open(abs_path, FileAccess.WRITE)
		if f != null:
			f.store_buffer(_settings_backup)
			f.close()
	elif FileAccess.file_exists(abs_path):
		DirAccess.remove_absolute(abs_path)
