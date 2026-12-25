class_name MainGame
extends Node

# Full Playable Entry Scene Controller (Godot 4.8)
# Orchestrates SimWorld (60 TPS fixed accumulator), CombatSystem,
# WorldRenderer, GameCamera, LayerOverlay, HUD, BuildBar, TechTree, Inspector,
# InputController, AudioManager, Main Menu, Pause Menu, and Victory/Defeat screens.

const SAVE_PATH: String = "user://savegame.json"
const MAP_SIZE := Vector2i(128, 128)
const MAX_TICKS_PER_FRAME: int = 6

const COL_BACKDROP := Color(0.043, 0.059, 0.078, 0.88) # #0B0F14 88%
const COL_PANEL := Color(0.071, 0.094, 0.129, 0.96)    # #121821
const COL_ELEVATED := Color("#1A2330")
const COL_BORDER := Color("#2A3647")
const COL_FOCUS := Color("#56CCF2")
const COL_TEXT_PRIMARY := Color("#F1F5F9")
const COL_TEXT_SECONDARY := Color("#A8B6C8")
const COL_OK := Color("#2ED573")
const COL_ERR := Color("#FF6B6B")

var world: SimWorld = null
var combat: CombatSystem = null

var camera: GameCamera = null
var renderer: WorldRenderer = null
var overlay: LayerOverlay = null
var audio: AudioManager = null
var hud: GameHUD = null
var build_bar: BuildBar = null
var tech_tree: TechTreePanel = null
var inspector: BuildingInspector = null
var input_ctrl: InputController = null

var _ui_layer: CanvasLayer = null
var _main_menu: Control = null
var _btn_continue: Button = null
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


var _scene_built: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if _scene_built:
		return
	_scene_built = true
	_build_scene_graph()
	_show_main_menu()


func _exit_tree() -> void:
	if audio != null and is_instance_valid(audio):
		audio.cleanup_audio()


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
	_game_active = true
	input_ctrl.gameplay_active = true
	input_ctrl.set_paused(false)
	hud.set_paused_state(false)
	audio.set_paused_ducking(false)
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
		hud.show_toast("Không thể đọc file lưu — đã khởi tạo màn mới", COL_ERR)
		return

	_is_sandbox = bool(world.get("sandbox_mode"))
	_bind_world_to_subsystems()
	_set_gameplay_ui_visible(true)
	_main_menu.visible = false
	_pause_menu.visible = false
	_gameover_menu.visible = false
	_tactical_paused = false
	_pause_modal_open = false
	_game_active = true
	input_ctrl.gameplay_active = true
	input_ctrl.set_paused(false)
	hud.set_paused_state(false)
	audio.play_bgm("bgm_industrial_calm")
	hud.show_toast("Đã tải bản lưu thành công!", COL_OK)


func save_current_game() -> void:
	if world == null:
		return
	if world.has_method("save_game"):
		var err: int = int(world.call("save_game", SAVE_PATH))
		if err == OK:
			hud.show_toast("Đã lưu game thành công!", COL_OK)
			audio.play_sfx("ui_click")
			return
	hud.show_toast("Lưu game chưa sẵn sàng trong SimWorld", COL_ERR)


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

	hud.set_world(world)
	build_bar.set_world(world)
	tech_tree.set_world(world)
	inspector.set_world(world)
	inspector.close_inspector()
	tech_tree.close_panel()

	input_ctrl.world = world
	input_ctrl.active_building_id = ""
	input_ctrl.deconstruct_mode = false
	input_ctrl.selected_unit_ids.clear()
	overlay.set_selected_units([])

	audio.set_camera(camera)
	audio.bind_world_signals(world)
	if not world.game_over.is_connected(_on_game_over):
		world.game_over.connect(_on_game_over)


func _build_scene_graph() -> void:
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

	audio = AudioManager.new()
	audio.name = "AudioManager"
	add_child(audio)

	# UI Layer
	_ui_layer = CanvasLayer.new()
	_ui_layer.name = "UILayer"
	_ui_layer.layer = 10
	_ui_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_ui_layer)

	hud = GameHUD.new()
	hud.name = "GameHUD"
	_ui_layer.add_child(hud)

	build_bar = BuildBar.new()
	build_bar.name = "BuildBar"
	_ui_layer.add_child(build_bar)

	tech_tree = TechTreePanel.new()
	tech_tree.name = "TechTreePanel"
	_ui_layer.add_child(tech_tree)

	inspector = BuildingInspector.new()
	inspector.name = "BuildingInspector"
	_ui_layer.add_child(inspector)

	# Input Controller
	input_ctrl = InputController.new()
	input_ctrl.name = "InputController"
	input_ctrl.camera = camera
	input_ctrl.renderer = renderer
	input_ctrl.overlay = overlay
	input_ctrl.hud = hud
	input_ctrl.build_bar = build_bar
	input_ctrl.tech_tree = tech_tree
	input_ctrl.inspector = inspector
	input_ctrl.audio = audio
	add_child(input_ctrl)

	# Connect UI signals
	hud.tech_tree_toggled.connect(_toggle_tech_tree)
	hud.xray_toggled.connect(func() -> void: input_ctrl.toggle_xray())
	hud.pause_toggled.connect(_toggle_tactical_pause)
	hud.save_requested.connect(save_current_game)
	hud.menu_requested.connect(_toggle_pause_menu)
	hud.mute_toggled.connect(_toggle_mute)
	hud.call_wave_requested.connect(_on_call_wave_early)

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

	tech_tree.node_unlocked_sfx.connect(func() -> void: audio.play_sfx("tech_unlock_chime"))
	inspector.set_rally_requested.connect(func(eid: int) -> void: input_ctrl.start_rally_targeting(eid))
	inspector.mode_or_recipe_changed.connect(func() -> void: audio.play_sfx("ui_rotate_toggle"))

	input_ctrl.pause_toggle_requested.connect(_toggle_tactical_pause)
	input_ctrl.pause_menu_requested.connect(_toggle_pause_menu)

	_build_main_menu()
	_build_pause_menu()
	_build_gameover_menu()


func _build_main_menu() -> void:
	_main_menu = ColorRect.new()
	_main_menu.name = "MainMenu"
	_main_menu.color = COL_BACKDROP
	_main_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui_layer.add_child(_main_menu)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_main_menu.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(440, 340)
	card.add_theme_stylebox_override("panel", _make_sb(COL_PANEL, COL_FOCUS, 2))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	var title := Label.new()
	title.text = "MInd"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", COL_FOCUS)
	vb.add_child(title)

	var sub := Label.new()
	sub.text = "Xây Dây Chuyền 3 Lớp & Phòng Thủ Chiến Thuật\n1 Hành tinh · 6 Vùng sinh thái · 81 Biến thể Công trình"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", COL_TEXT_SECONDARY)
	vb.add_child(sub)

	var btn_surv := _make_menu_btn("Chơi Sinh tồn (Chiến dịch)", COL_OK)
	btn_surv.pressed.connect(func() -> void:
		audio.play_sfx("ui_click")
		start_new_game(false, 42)
	)
	vb.add_child(btn_surv)

	var btn_sand := _make_menu_btn("Chơi Sandbox (Mở hết công nghệ)", COL_FOCUS)
	btn_sand.pressed.connect(func() -> void:
		audio.play_sfx("ui_click")
		start_new_game(true, 777)
	)
	vb.add_child(btn_sand)

	_btn_continue = _make_menu_btn("Tiếp tục (Load Save)", COL_BORDER)
	_btn_continue.pressed.connect(func() -> void:
		audio.play_sfx("ui_click")
		continue_saved_game()
	)
	vb.add_child(_btn_continue)

	var btn_quit := _make_menu_btn("Thoát", COL_ERR)
	btn_quit.pressed.connect(func() -> void: get_tree().quit())
	vb.add_child(btn_quit)


func _build_pause_menu() -> void:
	_pause_menu = ColorRect.new()
	_pause_menu.name = "PauseMenu"
	_pause_menu.color = COL_BACKDROP
	_pause_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_menu.visible = false
	_ui_layer.add_child(_pause_menu)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_menu.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(360, 270)
	card.add_theme_stylebox_override("panel", _make_sb(COL_PANEL, COL_FOCUS, 2))
	center.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)

	var title := Label.new()
	title.text = "MENU TẠM DỪNG"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", COL_TEXT_PRIMARY)
	vb.add_child(title)

	var btn_res := _make_menu_btn("Tiếp tục", COL_OK)
	btn_res.pressed.connect(_toggle_pause_menu)
	vb.add_child(btn_res)

	var btn_save := _make_menu_btn("Lưu Game", COL_FOCUS)
	btn_save.pressed.connect(save_current_game)
	vb.add_child(btn_save)

	_btn_pause_mute = _make_menu_btn("Âm thanh: Bật", COL_BORDER)
	_btn_pause_mute.pressed.connect(_toggle_mute)
	vb.add_child(_btn_pause_mute)

	var btn_main := _make_menu_btn("Về Menu Chính", COL_ERR)
	btn_main.pressed.connect(_show_main_menu)
	vb.add_child(btn_main)


func _build_gameover_menu() -> void:
	_gameover_menu = ColorRect.new()
	_gameover_menu.name = "GameOverMenu"
	_gameover_menu.color = COL_BACKDROP
	_gameover_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gameover_menu.visible = false
	_ui_layer.add_child(_gameover_menu)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gameover_menu.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(400, 240)
	card.add_theme_stylebox_override("panel", _make_sb(COL_PANEL, COL_FOCUS, 2))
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
	_gameover_reason.add_theme_color_override("font_color", COL_TEXT_SECONDARY)
	vb.add_child(_gameover_reason)

	var btn_retry := _make_menu_btn("Chơi lại", COL_OK)
	btn_retry.pressed.connect(func() -> void: start_new_game(_is_sandbox, 42))
	vb.add_child(btn_retry)

	var btn_menu := _make_menu_btn("Về Menu Chính", COL_BORDER)
	btn_menu.pressed.connect(_show_main_menu)
	vb.add_child(btn_menu)


func _show_main_menu() -> void:
	_game_active = false
	input_ctrl.gameplay_active = false
	_set_gameplay_ui_visible(false)
	_pause_menu.visible = false
	_gameover_menu.visible = false
	_main_menu.visible = true
	if _btn_continue != null:
		_btn_continue.disabled = not FileAccess.file_exists(SAVE_PATH)
	audio.play_bgm("bgm_menu_theme")


func _set_gameplay_ui_visible(vis: bool) -> void:
	hud.visible = vis
	build_bar.visible = vis
	if not vis:
		tech_tree.visible = false
		inspector.visible = false


func _toggle_tech_tree() -> void:
	audio.play_sfx("ui_click")
	if tech_tree.visible:
		tech_tree.close_panel()
	else:
		tech_tree.open_panel()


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
	_pause_modal_open = not _pause_modal_open
	_pause_menu.visible = _pause_modal_open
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
			hud.show_toast("Đã gọi sóng địch kế tiếp!", GameHUD.COL_WARN)


func _on_game_over(result: String, reason: String) -> void:
	_pause_modal_open = true
	input_ctrl.gameplay_active = false
	_gameover_menu.visible = true
	if result == "VICTORY":
		_gameover_title.text = "CHIẾN THẮNG!"
		_gameover_title.add_theme_color_override("font_color", COL_OK)
		_gameover_reason.text = "Đã đẩy lùi toàn bộ sóng địch và bảo vệ C1 Core.\n(%s)" % reason
	else:
		_gameover_title.text = "THẤT BẠI!"
		_gameover_title.add_theme_color_override("font_color", COL_ERR)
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


func _make_sb(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	return sb


func _make_menu_btn(txt: String, border: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 40)
	b.add_theme_font_size_override("font_size", 14)
	b.add_theme_color_override("font_color", COL_TEXT_PRIMARY)
	b.add_theme_stylebox_override("normal", _make_sb(COL_ELEVATED, border, 1))
	b.add_theme_stylebox_override("hover", _make_sb(COL_ELEVATED.lightened(0.12), COL_FOCUS, 2))
	return b
