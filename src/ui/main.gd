class_name MainGame
extends Node

# Full Playable Entry Scene Controller (Godot 4.8)
# Orchestrates SimWorld (60 TPS fixed accumulator), CombatSystem,
# WorldRenderer, GameCamera, LayerOverlay, HUD, BuildBar, MinimapPanel,
# TechTreePanel (+ Core Database), BuildingInspector, SettingsModal,
# MainMenu, InputController, AudioManager, PauseMenu, and Victory/Defeat screens.

const SAVE_PATH: String = "user://savegame.json"
const MAP_SIZE := Vector2i(192, 128)
const MAX_TICKS_PER_FRAME: int = 6
const DepositPopupCardScript = preload("res://src/ui/deposit_popup.gd")

var world: SimWorld = null
var combat: CombatSystem = null

var camera: GameCamera = null
var renderer: WorldRenderer = null
var overlay: LayerOverlay = null
var vfx_manager: Node2D = null
var mining_orb_vfx: Node2D = null
var atmosphere_overlay: Node2D = null
var audio: AudioManager = null
var _world_env: WorldEnvironment = null
var hud: GameHUD = null
var build_bar: BuildBar = null
var minimap: MinimapPanel = null
var tech_tree: TechTreePanel = null
var inspector: BuildingInspector = null
var deposit_popup: Control = null
var input_ctrl: InputController = null

var _ui_layer: CanvasLayer = null
var _ui_root: Control = null
var _ui_scale: float = 1.0
var _main_menu: MainMenu = null
var _settings_modal: SettingsModal = null
var _pause_menu: Control = null
var _btn_pause_mute: Button = null
var _gameover_menu: Control = null
var _gameover_title: Label = null
var _gameover_reason: Label = null

var _game_active: bool = false
var _tactical_paused: bool = false
var _pause_modal_open: bool = false
var _is_sandbox: bool = false
var _tick_accum: float = 0.0
var _bgm_check_acc: float = 0.0
var _last_dir_synced: int = -1
var _last_flip_synced: bool = false
var _last_rts_count: int = -1
var _last_freecam_synced: bool = false
var _scene_built: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _scene_built:
		return
	_scene_built = true
	_build_scene_graph()
	_apply_startup_window_mode()
	_show_main_menu()


func _apply_startup_window_mode() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var args: PackedStringArray = OS.get_cmdline_args()
	if args.has("--headless") or args.has("--script"):
		return
	var cfg := ConfigFile.new()
	if cfg.load(SettingsModal.CONFIG_PATH) == OK and cfg.has_section_key(SettingsModal.SECTION_DISPLAY, "fullscreen"):
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)


func _exit_tree() -> void:
	if audio != null and is_instance_valid(audio):
		audio.cleanup_audio()


func _unhandled_input(event: InputEvent) -> void:
	if not _game_active:
		return
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode == KEY_ESCAPE:
			if _pause_modal_open and (_settings_modal == null or not _settings_modal.visible) and (tech_tree == null or not tech_tree.visible) and (minimap == null or not minimap.is_expanded()):
				_toggle_pause_menu()
				get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not _game_active or world == null:
		return

	if not _tactical_paused and not _pause_modal_open:
		_tick_accum += minf(delta, 0.1)
		var steps: int = 0
		while _tick_accum >= SimWorld.SIM_DT and steps < MAX_TICKS_PER_FRAME:
			world.step_tick()
			_tick_accum -= SimWorld.SIM_DT
			steps += 1

	_sync_hud_and_build_bar_live()

	_bgm_check_acc += delta
	if _bgm_check_acc >= 1.0:
		_bgm_check_acc = 0.0
		_update_dynamic_bgm()


func start_new_game(sandbox: bool, seed_val: int = 42) -> void:
	_is_sandbox = sandbox
	_tactical_paused = false
	_pause_modal_open = false
	_tick_accum = 0.0

	world = SimWorld.new()
	var err: Error = world.load_data("res://data")
	if err != OK:
		push_error("MainGame: Failed to load res://data (err=%d)" % err)
		return

	combat = CombatSystem.new()
	combat.load_data("res://data")
	world.combat_system = combat
	world.init_world(seed_val, MAP_SIZE)
	combat.init(world)

	if sandbox:
		_enable_sandbox_on_world()

	_bind_world_to_subsystems()
	_set_gameplay_ui_visible(true)
	_main_menu.visible = false
	_pause_menu.visible = false
	_gameover_menu.visible = false
	_settings_modal.visible = false
	_game_active = true
	input_ctrl.gameplay_active = true
	input_ctrl.set_paused(false)
	hud.set_paused_state(false)
	if _settings_modal != null and camera != null:
		camera.set_free_cam(_settings_modal.is_free_cam_default())
	_sync_hud_freecam_state(not camera.follow_drone)
	_sync_hud_auto_combat_state(input_ctrl.auto_combat_enabled)
	_sync_build_bar_orientation()
	_sync_modal_state()
	_relayout_ui()
	audio.set_paused_ducking(false)
	audio.prewarm_sfx("build_place")
	audio.play_bgm("bgm_industrial_calm")


func continue_saved_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	world = SimWorld.new()
	if world.load_data("res://data") != OK:
		return
	combat = CombatSystem.new()
	combat.load_data("res://data")
	world.combat_system = combat

	var loaded_ok: bool = false
	if world.has_method("load_game"):
		loaded_ok = (int(world.call("load_game", SAVE_PATH)) == OK)
	if not loaded_ok:
		start_new_game(false)
		hud.show_toast("Không thể đọc file lưu — đã khởi tạo màn mới", UITheme.COL_ERR_TEXT)
		return

	_is_sandbox = bool(world.get("sandbox_mode"))
	_bind_world_to_subsystems()
	_set_gameplay_ui_visible(true)
	_main_menu.visible = false
	_pause_menu.visible = false
	_gameover_menu.visible = false
	_settings_modal.visible = false
	_tactical_paused = false
	_pause_modal_open = false
	_game_active = true
	input_ctrl.gameplay_active = true
	input_ctrl.set_paused(false)
	hud.set_paused_state(false)
	if _settings_modal != null and camera != null:
		camera.set_free_cam(_settings_modal.is_free_cam_default())
	_sync_hud_freecam_state(not camera.follow_drone)
	_sync_hud_auto_combat_state(input_ctrl.auto_combat_enabled)
	_sync_build_bar_orientation()
	_sync_modal_state()
	_relayout_ui()
	audio.set_paused_ducking(false)
	audio.prewarm_sfx("build_place")
	audio.play_bgm("bgm_industrial_calm")
	hud.show_toast("Đã tải bản lưu thành công!", UITheme.COL_OK_TEXT)


func save_current_game() -> void:
	if world == null:
		return
	if world.has_method("save_game"):
		var err: int = int(world.call("save_game", SAVE_PATH))
		if err == OK:
			hud.show_toast("Đã lưu game thành công!", UITheme.COL_OK_TEXT)
			audio.play_sfx("ui_click")
			return
	hud.show_toast("Lưu game chưa sẵn sàng trong SimWorld", UITheme.COL_ERR_TEXT)


func _enable_sandbox_on_world() -> void:
	if world.has_method("set_sandbox_mode"):
		world.call("set_sandbox_mode", true)
	for tid_var: Variant in world.tech_nodes_by_id.keys():
		var tid: String = str(tid_var)
		world.revealed_techs[tid] = true
		world.unlocked_techs[tid] = true
		world.tech_node_unlocked.emit(tid)
	for rid_var: Variant in world.resources_by_id.keys():
		var rid: String = str(rid_var)
		var r_def: Dictionary = world.resources_by_id[rid] as Dictionary
		if str(r_def.get("state", "solid")) == "solid":
			world.core_try_insert(rid, 500)


func _bind_world_to_subsystems() -> void:
	camera.set_world(world)
	renderer.set_world(world)
	renderer.set_camera(camera)
	overlay.set_world(world)
	overlay.set_camera(camera)
	if vfx_manager != null:
		if vfx_manager.has_method("set_world"):
			vfx_manager.call("set_world", world)
		if vfx_manager.has_method("set_camera"):
			vfx_manager.call("set_camera", camera)
		if vfx_manager.has_method("set_renderer"):
			vfx_manager.call("set_renderer", renderer)
	if mining_orb_vfx != null:
		if mining_orb_vfx.has_method("set_world"):
			mining_orb_vfx.call("set_world", world)
		if mining_orb_vfx.has_method("set_camera"):
			mining_orb_vfx.call("set_camera", camera)
		if mining_orb_vfx.has_method("set_vfx_manager"):
			mining_orb_vfx.call("set_vfx_manager", vfx_manager)
		if world.has_signal("drone_mined_resource") and mining_orb_vfx.has_method("on_drone_mined_resource"):
			var mined_cb := Callable(mining_orb_vfx, "on_drone_mined_resource")
			if not world.is_connected("drone_mined_resource", mined_cb):
				world.connect("drone_mined_resource", mined_cb)
		if world.has_signal("building_constructed") and mining_orb_vfx.has_method("on_building_constructed"):
			var built_cb := Callable(mining_orb_vfx, "on_building_constructed")
			if not world.is_connected("building_constructed", built_cb):
				world.connect("building_constructed", built_cb)

	if atmosphere_overlay != null:
		if atmosphere_overlay.has_method("set_world"):
			atmosphere_overlay.call("set_world", world)
		if atmosphere_overlay.has_method("set_camera"):
			atmosphere_overlay.call("set_camera", camera)
		if atmosphere_overlay.has_method("set_renderer"):
			atmosphere_overlay.call("set_renderer", renderer)

	if _settings_modal != null:
		_apply_gloss_pbr_state(_settings_modal.is_gloss_pbr_enabled())

	hud.set_world(world)
	build_bar.set_world(world)
	minimap.set_world(world)
	minimap.set_camera(camera)
	minimap.set_expanded(false)
	tech_tree.set_world(world)
	inspector.set_world(world)
	inspector.close_inspector()
	if deposit_popup != null:
		deposit_popup.set_world(world)
		deposit_popup.hide_popup()
	tech_tree.close_panel()

	input_ctrl.world = world
	input_ctrl.xray_active = false
	input_ctrl.set_active_building("")
	input_ctrl.set_deconstruct_mode(false)
	input_ctrl.pending_rally_r2_eid = -1
	input_ctrl.selected_unit_ids.clear()
	renderer.set_tab_xray(false)
	hud.set_xray_state(false)
	build_bar.set_selected_building("")
	build_bar.set_deconstruct_active(false)
	overlay.set_selected_units([])

	audio.set_camera(camera)
	audio.bind_world_signals(world)
	if not world.game_over.is_connected(_on_game_over):
		world.game_over.connect(_on_game_over)


func _build_scene_graph() -> void:
	# Soft HDR Bloom WorldEnvironment (ENGINE_SPEC.md v5.0)
	_world_env = WorldEnvironment.new()
	_world_env.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.20
	env.glow_intensity = 0.45
	env.glow_bloom = 0.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	_world_env.environment = env
	add_child(_world_env)

	# World & Render Nodes
	camera = GameCamera.new()
	camera.name = "GameCamera"
	add_child(camera)

	renderer = WorldRenderer.new()
	renderer.name = "WorldRenderer"
	add_child(renderer)

	overlay = LayerOverlay.new()
	overlay.name = "LayerOverlay"
	add_child(overlay)

	if ResourceLoader.exists("res://src/render/vfx_manager.gd"):
		var vfx_script: Script = ResourceLoader.load("res://src/render/vfx_manager.gd") as Script
		if vfx_script != null:
			var vfx_inst: Variant = vfx_script.new()
			if vfx_inst is Node2D:
				vfx_manager = vfx_inst as Node2D
				vfx_manager.name = "VfxManager"
				vfx_manager.z_index = 62
				add_child(vfx_manager)

	if ResourceLoader.exists("res://src/render/mining_orb_vfx.gd"):
		var orb_script: Script = ResourceLoader.load("res://src/render/mining_orb_vfx.gd") as Script
		if orb_script != null:
			var orb_inst: Variant = orb_script.new()
			if orb_inst is Node2D:
				mining_orb_vfx = orb_inst as Node2D
				mining_orb_vfx.name = "MiningOrbVfx"
				mining_orb_vfx.z_index = 63
				add_child(mining_orb_vfx)

	if ResourceLoader.exists("res://src/render/atmosphere_overlay.gd"):
		var atmo_script: Script = ResourceLoader.load("res://src/render/atmosphere_overlay.gd") as Script
		if atmo_script != null:
			var atmo_inst: Variant = atmo_script.new()
			if atmo_inst is Node2D:
				atmosphere_overlay = atmo_inst as Node2D
				atmosphere_overlay.name = "AtmosphereOverlay"
				atmosphere_overlay.z_index = 64
				add_child(atmosphere_overlay)

	audio = AudioManager.new()
	audio.name = "AudioManager"
	add_child(audio)

	# UI Layer & Scalable UI Root
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "UILayer"
	_ui_layer.layer = 10
	_ui_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_ui_layer)

	_ui_root = Control.new()
	_ui_root.name = "UIRoot"
	_ui_root.position = Vector2.ZERO
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.scale = Vector2(_ui_scale, _ui_scale)
	_ui_layer.add_child(_ui_root)

	minimap = MinimapPanel.new()
	minimap.name = "MinimapPanel"
	UITheme.apply_theme(minimap)
	_ui_root.add_child(minimap)

	inspector = BuildingInspector.new()
	inspector.name = "BuildingInspector"
	UITheme.apply_theme(inspector)
	_ui_root.add_child(inspector)

	deposit_popup = DepositPopupCardScript.new()
	deposit_popup.name = "DepositPopupCard"
	UITheme.apply_theme(deposit_popup)
	_ui_root.add_child(deposit_popup)

	build_bar = BuildBar.new()
	build_bar.name = "BuildBar"
	UITheme.apply_theme(build_bar)
	_ui_root.add_child(build_bar)

	hud = GameHUD.new()
	hud.name = "GameHUD"
	UITheme.apply_theme(hud)
	_ui_root.add_child(hud)

	tech_tree = TechTreePanel.new()
	tech_tree.name = "TechTreePanel"
	UITheme.apply_theme(tech_tree)
	_ui_root.add_child(tech_tree)

	_main_menu = MainMenu.new()
	_main_menu.name = "MainMenu"
	UITheme.apply_theme(_main_menu)
	_ui_root.add_child(_main_menu)

	_build_pause_menu()
	_build_gameover_menu()

	_settings_modal = SettingsModal.new()
	_settings_modal.name = "SettingsModal"
	UITheme.apply_theme(_settings_modal)
	_ui_root.add_child(_settings_modal)

	# Input Controller
	input_ctrl = InputController.new()
	input_ctrl.name = "InputController"
	input_ctrl.camera = camera
	input_ctrl.renderer = renderer
	input_ctrl.overlay = overlay
	input_ctrl.hud = hud
	input_ctrl.build_bar = build_bar
	input_ctrl.minimap = minimap
	input_ctrl.tech_tree = tech_tree
	input_ctrl.inspector = inspector
	input_ctrl.deposit_popup = deposit_popup
	input_ctrl.audio = audio
	add_child(input_ctrl)

	# Connect MainMenu signals
	_main_menu.play_campaign_requested.connect(func(seed_val: int) -> void:
		audio.play_sfx("ui_click")
		start_new_game(false, seed_val)
	)
	_main_menu.play_sandbox_requested.connect(func(seed_val: int) -> void:
		audio.play_sfx("ui_click")
		start_new_game(true, seed_val)
	)
	_main_menu.continue_requested.connect(func() -> void:
		audio.play_sfx("ui_click")
		continue_saved_game()
	)
	_main_menu.open_database_requested.connect(func() -> void:
		audio.play_sfx("ui_click")
		tech_tree.open_database()
		_sync_modal_state()
		_relayout_ui()
	)
	_main_menu.open_settings_requested.connect(func() -> void:
		audio.play_sfx("ui_click")
		_open_settings_modal()
	)
	_main_menu.quit_requested.connect(func() -> void: get_tree().quit())

	# Connect SettingsModal
	_settings_modal.bind_systems(audio, camera)
	_settings_modal.settings_applied.connect(_on_settings_applied)
	if _settings_modal.has_signal("gloss_pbr_toggled"):
		_settings_modal.connect("gloss_pbr_toggled", _apply_gloss_pbr_state)
	_settings_modal.load_and_apply()
	_on_settings_applied(_settings_modal.get_settings_dict())
	_settings_modal.closed.connect(func() -> void:
		_sync_modal_state()
		_sync_hud_freecam_state(not camera.follow_drone)
	)

	# Connect MinimapPanel
	minimap.pan_requested.connect(func(wpos: Vector2) -> void:
		if camera != null:
			camera.focus_world_pos(wpos, true)
			_sync_hud_freecam_state(not camera.follow_drone)
	)
	minimap.expand_toggled.connect(func(exp: bool) -> void:
		if exp:
			if hud != null:
				hud.close_popups()
			if deposit_popup != null:
				deposit_popup.hide_popup()
		if _ui_root != null and minimap != null and hud != null:
			if exp:
				_ui_root.move_child(minimap, hud.get_index())
			else:
				_ui_root.move_child(minimap, 0)
		_sync_modal_state()
		_relayout_ui()
	)
	minimap.layout_changed.connect(_relayout_ui)

	# Connect HUD signals (existing + P2.2 new signals)
	hud.tech_tree_toggled.connect(_toggle_tech_tree)
	hud.xray_toggled.connect(func() -> void: input_ctrl.toggle_xray())
	hud.pause_toggled.connect(_toggle_tactical_pause)
	hud.save_requested.connect(save_current_game)
	hud.menu_requested.connect(_toggle_pause_menu)
	hud.mute_toggled.connect(_toggle_mute)
	hud.call_wave_requested.connect(_on_call_wave_early)
	if hud.has_signal("settings_requested"):
		hud.connect("settings_requested", func() -> void:
			audio.play_sfx("ui_click")
			_open_settings_modal()
		)
	if hud.has_signal("minimap_toggled"):
		hud.connect("minimap_toggled", func() -> void:
			audio.play_sfx("ui_click")
			minimap.toggle_expanded()
		)
	if hud.has_signal("freecam_toggled"):
		hud.connect("freecam_toggled", func() -> void:
			audio.play_sfx("ui_click")
			var is_free: bool = camera.toggle_free_cam()
			_sync_hud_freecam_state(is_free)
		)
	if hud.has_signal("auto_combat_toggled"):
		hud.connect("auto_combat_toggled", func() -> void:
			audio.play_sfx("ui_click")
			input_ctrl.auto_combat_enabled = not input_ctrl.auto_combat_enabled
			_sync_hud_auto_combat_state(input_ctrl.auto_combat_enabled)
		)

	# Connect BuildBar signals (existing + P2.2 new signals)
	build_bar.building_selected.connect(func(bid: String) -> void:
		audio.play_sfx("ui_click")
		input_ctrl.set_active_building(bid)
	)
	build_bar.deconstruct_toggled.connect(func(act: bool) -> void:
		audio.play_sfx("ui_click")
		input_ctrl.set_deconstruct_mode(act)
	)
	build_bar.center_core_requested.connect(func() -> void:
		if world != null:
			var cpos := (Vector2(world.core_origin) + Vector2(world.core_size) * 0.5) * SimWorld.TILE_SIZE
			camera.focus_world_pos(cpos, true)
	)
	build_bar.tech_tree_requested.connect(_toggle_tech_tree)
	if build_bar.has_signal("rotate_requested"):
		build_bar.connect("rotate_requested", func() -> void:
			input_ctrl.placement_dir = (input_ctrl.placement_dir + 1) % 4
			_sync_build_bar_orientation()
			input_ctrl._sync_overlay_preview()
			audio.play_sfx("ui_rotate_toggle")
		)
	if build_bar.has_signal("flip_requested"):
		build_bar.connect("flip_requested", func() -> void:
			input_ctrl.placement_flipped = not input_ctrl.placement_flipped
			_sync_build_bar_orientation()
			input_ctrl._sync_overlay_preview()
			audio.play_sfx("ui_rotate_toggle")
		)

	# Connect TechTree & Inspector
	tech_tree.node_unlocked_sfx.connect(func() -> void: audio.play_sfx("tech_unlock_chime"))
	tech_tree.closed.connect(_sync_modal_state)
	inspector.set_rally_requested.connect(func(eid: int) -> void: input_ctrl.start_rally_targeting(eid))
	inspector.mode_or_recipe_changed.connect(func() -> void: audio.play_sfx("ui_rotate_toggle"))
	inspector.transfer_feedback.connect(func(msg: String, col: Color) -> void: hud.show_toast(msg, col))

	# Connect InputController signals
	input_ctrl.pause_toggle_requested.connect(_toggle_tactical_pause)
	input_ctrl.pause_menu_requested.connect(_toggle_pause_menu)
	input_ctrl.tech_tree_toggle_requested.connect(_toggle_tech_tree)
	input_ctrl.minimap_toggle_requested.connect(func() -> void: minimap.toggle_expanded())
	input_ctrl.freecam_state_changed.connect(_sync_hud_freecam_state)
	input_ctrl.auto_combat_changed.connect(_sync_hud_auto_combat_state)
	input_ctrl.quick_slot_requested.connect(func(slot_idx: int) -> void:
		if build_bar.has_method("select_quick_slot"):
			build_bar.call("select_quick_slot", slot_idx)
	)

	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_relayout_ui):
		vp.size_changed.connect(_relayout_ui)
	_relayout_ui()


func _build_pause_menu() -> void:
	_pause_menu = ColorRect.new()
	_pause_menu.name = "PauseMenu"
	_pause_menu.color = UITheme.COL_BG_BACKDROP_DIM
	_pause_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_menu.visible = false
	UITheme.apply_theme(_pause_menu)
	_ui_root.add_child(_pause_menu)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_menu.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(360, 0)
	card.add_theme_stylebox_override("panel", UITheme.make_elevated_panel_style(UITheme.COL_BG_PANEL, UITheme.COL_FOCUS, 1, 20, 18, 22))
	UITheme.Fx.attach_panel_sheen(card, 0.08, true, true)
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var title := Label.new()
	title.text = "MENU TẠM DỪNG"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", UITheme.COL_TEXT_PRIMARY)
	vb.add_child(title)

	var btn_res := _make_menu_btn("Tiếp tục", UITheme.COL_OK)
	btn_res.pressed.connect(_toggle_pause_menu)
	vb.add_child(btn_res)

	var btn_save := _make_menu_btn("Lưu Game", UITheme.COL_FOCUS)
	btn_save.pressed.connect(save_current_game)
	vb.add_child(btn_save)

	var btn_settings := _make_menu_btn("Cài Đặt", UITheme.COL_BORDER)
	btn_settings.pressed.connect(func() -> void:
		audio.play_sfx("ui_click")
		_open_settings_modal()
	)
	vb.add_child(btn_settings)

	_btn_pause_mute = _make_menu_btn("Âm thanh: Bật", UITheme.COL_BORDER)
	_btn_pause_mute.pressed.connect(_toggle_mute)
	vb.add_child(_btn_pause_mute)

	var btn_main := _make_menu_btn("Về Menu Chính", UITheme.COL_ERR)
	btn_main.pressed.connect(_show_main_menu)
	vb.add_child(btn_main)


func _build_gameover_menu() -> void:
	_gameover_menu = ColorRect.new()
	_gameover_menu.name = "GameOverMenu"
	_gameover_menu.color = UITheme.COL_BG_BACKDROP_DIM
	_gameover_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gameover_menu.visible = false
	UITheme.apply_theme(_gameover_menu)
	_ui_root.add_child(_gameover_menu)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gameover_menu.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(400, 0)
	card.add_theme_stylebox_override("panel", UITheme.make_elevated_panel_style(UITheme.COL_BG_PANEL, UITheme.COL_FOCUS, 1, 20, 18, 22))
	UITheme.Fx.attach_panel_sheen(card, 0.08, true, true)
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	_gameover_title = Label.new()
	_gameover_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gameover_title.add_theme_font_size_override("font_size", 24)
	vb.add_child(_gameover_title)

	_gameover_reason = Label.new()
	_gameover_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gameover_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_gameover_reason.add_theme_font_size_override("font_size", 14)
	_gameover_reason.add_theme_color_override("font_color", UITheme.COL_TEXT_SECONDARY)
	vb.add_child(_gameover_reason)

	var btn_retry := _make_menu_btn("Chơi lại", UITheme.COL_OK)
	btn_retry.pressed.connect(func() -> void: start_new_game(_is_sandbox, 42))
	vb.add_child(btn_retry)

	var btn_menu := _make_menu_btn("Về Menu Chính", UITheme.COL_BORDER)
	btn_menu.pressed.connect(_show_main_menu)
	vb.add_child(btn_menu)


func _show_main_menu() -> void:
	_game_active = false
	_pause_modal_open = false
	input_ctrl.gameplay_active = false
	_set_gameplay_ui_visible(false)
	_pause_menu.visible = false
	_gameover_menu.visible = false
	_settings_modal.visible = false
	tech_tree.close_panel()
	tech_tree.set_world(null)
	_main_menu.visible = true
	_main_menu.refresh_save_state(FileAccess.file_exists(SAVE_PATH))
	_sync_modal_state()
	audio.play_bgm("bgm_menu_theme")


func _set_gameplay_ui_visible(vis: bool) -> void:
	hud.visible = vis
	build_bar.visible = vis
	minimap.visible = vis
	if not vis:
		hud.close_popups()
		minimap.set_expanded(false)
		tech_tree.visible = false
		inspector.visible = false
		if deposit_popup != null:
			deposit_popup.hide_popup()


func _open_settings_modal() -> void:
	if hud != null:
		hud.close_popups()
	if deposit_popup != null:
		deposit_popup.hide_popup()
	_settings_modal.open_modal()
	_sync_modal_state()


func _on_settings_applied(cfg: Dictionary) -> void:
	if audio != null:
		audio.set_master_volume(float(cfg.get("master_pct", 85.0)) / 100.0)
		audio.set_sfx_volume(float(cfg.get("sfx_pct", 90.0)) / 100.0)
		audio.set_bgm_volume(float(cfg.get("bgm_pct", 80.0)) / 100.0)
		audio.set_muted(bool(cfg.get("muted", false)))
	var m: bool = audio.is_muted() if audio != null else false
	if hud != null:
		hud.set_mute_state(m)
	if _btn_pause_mute != null:
		_btn_pause_mute.text = "Âm thanh: Tắt" if m else "Âm thanh: Bật"
	if camera != null:
		_sync_hud_freecam_state(not camera.follow_drone)
	var glow_on: bool = bool(cfg.get("glow_enabled", true))
	if _world_env != null and _world_env.environment != null:
		_world_env.environment.glow_enabled = glow_on
	if renderer != null and renderer.has_method("set_dynamic_lights_enabled"):
		renderer.call("set_dynamic_lights_enabled", glow_on)
	_apply_gloss_pbr_state(bool(cfg.get("gloss_pbr", true)))
	var next_scale: float = clampf(float(cfg.get("ui_scale", 1.0)), 1.0, 1.30)
	_ui_scale = next_scale
	if _ui_root != null:
		_ui_root.scale = Vector2(_ui_scale, _ui_scale)
	if build_bar != null and build_bar.has_method("set_ui_scale"):
		build_bar.call("set_ui_scale", _ui_scale)
	_relayout_ui()


func _apply_gloss_pbr_state(enabled: bool) -> void:
	if renderer != null and renderer.has_method("set_gloss_enabled"):
		renderer.call("set_gloss_enabled", enabled)
	if atmosphere_overlay != null and atmosphere_overlay.has_method("set_sunbeams_enabled"):
		atmosphere_overlay.call("set_sunbeams_enabled", enabled)


func _sync_modal_state() -> void:
	var any_modal: bool = (
		(_main_menu != null and _main_menu.visible)
		or (_pause_menu != null and _pause_menu.visible)
		or (_gameover_menu != null and _gameover_menu.visible)
		or (_settings_modal != null and _settings_modal.visible)
		or (tech_tree != null and tech_tree.visible)
		or (minimap != null and minimap.is_expanded())
	)
	if input_ctrl != null:
		input_ctrl.modal_open = any_modal
	if camera != null:
		camera.input_blocked = any_modal


func _relayout_ui() -> void:
	var vp: Viewport = get_viewport()
	var actual_vp: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(1920.0, 1080.0)
	if actual_vp.x <= 0.0 or actual_vp.y <= 0.0:
		actual_vp = Vector2(1920.0, 1080.0)
	var s: float = maxf(0.5, _ui_scale)
	var logical_vp: Vector2 = actual_vp / s
	if _ui_root != null:
		_ui_root.scale = Vector2(s, s)
		_ui_root.size = logical_vp

	if hud != null and hud.has_method("update_layout_for_viewport"):
		hud.call("update_layout_for_viewport", logical_vp)
	if build_bar != null and build_bar.has_method("update_layout_for_viewport"):
		build_bar.call("update_layout_for_viewport", logical_vp)

	var top_bar_bottom: float = 48.0
	if hud != null and hud.has_method("get_top_bar_bottom"):
		top_bar_bottom = maxf(40.0, float(hud.call("get_top_bar_bottom")))

	if minimap != null:
		minimap.set_top_inset(top_bar_bottom + 6.0)
		minimap.update_layout_for_viewport(logical_vp)
		if hud != null and hud.has_method("set_minimap_width_hint"):
			hud.call("set_minimap_width_hint", minimap.get_reserved_width())

	var build_bar_bottom_offset: float = 128.0
	if build_bar != null:
		var bar_h: float = maxf(112.0, build_bar.size.y)
		build_bar_bottom_offset = maxf(124.0, bar_h + 12.0)

	var inspector_top: float = top_bar_bottom + 8.0
	if minimap != null and minimap.visible and not minimap.is_expanded():
		inspector_top = maxf(inspector_top, minimap.get_reserved_bottom() + 8.0)

	if inspector != null:
		inspector.update_layout_for_viewport(logical_vp, inspector_top, build_bar_bottom_offset)

	if tech_tree != null:
		tech_tree.update_layout_for_viewport(logical_vp)


func _sync_hud_and_build_bar_live() -> void:
	if input_ctrl != null:
		if input_ctrl.placement_dir != _last_dir_synced or input_ctrl.placement_flipped != _last_flip_synced:
			_sync_build_bar_orientation()
		var rts_n: int = input_ctrl.selected_unit_ids.size()
		if rts_n != _last_rts_count:
			_last_rts_count = rts_n
			if hud != null and hud.has_method("set_rts_selection_count"):
				hud.call("set_rts_selection_count", rts_n)
	if camera != null:
		var is_free: bool = not camera.follow_drone
		if is_free != _last_freecam_synced:
			_sync_hud_freecam_state(is_free)


func _sync_build_bar_orientation() -> void:
	if input_ctrl == null:
		return
	_last_dir_synced = input_ctrl.placement_dir
	_last_flip_synced = input_ctrl.placement_flipped
	if build_bar != null and build_bar.has_method("set_orientation_state"):
		build_bar.call("set_orientation_state", _last_dir_synced, _last_flip_synced)


func _sync_hud_freecam_state(is_free: bool) -> void:
	_last_freecam_synced = is_free
	if hud != null and hud.has_method("set_freecam_state"):
		hud.call("set_freecam_state", is_free)


func _sync_hud_auto_combat_state(enabled: bool) -> void:
	if hud != null and hud.has_method("set_auto_combat_state"):
		hud.call("set_auto_combat_state", enabled)


func _toggle_tech_tree() -> void:
	audio.play_sfx("ui_click")
	if hud != null:
		hud.close_popups()
	if deposit_popup != null:
		deposit_popup.hide_popup()
	if tech_tree.visible:
		tech_tree.close_panel()
	else:
		tech_tree.open_panel()
	_sync_modal_state()
	_relayout_ui()


func _toggle_tactical_pause() -> void:
	if not _game_active:
		return
	_tactical_paused = not _tactical_paused
	input_ctrl.set_paused(_tactical_paused)
	hud.set_paused_state(_tactical_paused)
	audio.set_paused_ducking(_tactical_paused or _pause_modal_open)
	audio.play_sfx("ui_click")


func _toggle_pause_menu() -> void:
	if not _game_active:
		return
	if hud != null:
		hud.close_popups()
	if deposit_popup != null:
		deposit_popup.hide_popup()
	_pause_modal_open = not _pause_modal_open
	_pause_menu.visible = _pause_modal_open
	_sync_modal_state()
	audio.set_paused_ducking(_tactical_paused or _pause_modal_open)
	audio.play_sfx("ui_click")


func _toggle_mute() -> void:
	var m: bool = audio.toggle_mute()
	hud.set_mute_state(m)
	if _btn_pause_mute != null:
		_btn_pause_mute.text = "Âm thanh: Tắt" if m else "Âm thanh: Bật"


func _on_call_wave_early() -> void:
	if world != null and world.combat_system != null and world.combat_system.has_method("call_next_wave_early"):
		if bool(world.combat_system.call("call_next_wave_early")):
			audio.play_sfx("wave_warning_horn")
			hud.show_toast("Đã gọi sóng địch kế tiếp!", UITheme.COL_WARN)


func _on_game_over(result: String, reason: String) -> void:
	if hud != null:
		hud.close_popups()
	if deposit_popup != null:
		deposit_popup.hide_popup()
	_pause_modal_open = true
	input_ctrl.gameplay_active = false
	_gameover_menu.visible = true
	_sync_modal_state()
	if result == "VICTORY":
		_gameover_title.text = "CHIẾN THẮNG!"
		_gameover_title.add_theme_color_override("font_color", UITheme.COL_OK_TEXT)
		_gameover_reason.text = "Đã đẩy lùi toàn bộ sóng địch và bảo vệ C1 Core.\n(%s)" % reason
	else:
		_gameover_title.text = "THẤT BẠI!"
		_gameover_title.add_theme_color_override("font_color", UITheme.COL_ERR_TEXT)
		_gameover_reason.text = "Nhà chính C1 Core đã bị phá hủy.\n(%s)" % reason


func _update_dynamic_bgm() -> void:
	if world == null or world.combat_system == null:
		return
	var snap: Dictionary = world.combat_system.call("get_combat_snapshot") as Dictionary
	var active_e: int = int(snap.get("active_enemies", 0))
	if active_e <= 0:
		audio.play_bgm("bgm_industrial_calm")
		return
	var enemies: Array = world.combat_system.call("get_enemies_snapshot") as Array
	var has_boss: bool = false
	for e_var: Variant in enemies:
		if str((e_var as Dictionary).get("enemy_id", "")) == "boss_juggernaut":
			has_boss = true
			break
	audio.play_bgm("bgm_boss_siege" if has_boss else "bgm_combat_wave")


func _make_menu_btn(txt: String, border: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(0, 38)
	UITheme.style_button(b, UITheme.COL_BG_ELEVATED, border, 14)
	return b
