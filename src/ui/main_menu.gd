class_name MainMenu
extends Control

# Mindustry-Inspired Industrial Tactical Title Screen (DESIGN.md v1.1 §2)
# Features procedural blueprint grid + pulsing radar backdrop, Seed selector,
# Campaign / Sandbox / Continue / Core Database / Settings / Quit actions.

signal play_campaign_requested(seed_val: int)
signal play_sandbox_requested(seed_val: int)
signal continue_requested
signal open_database_requested
signal open_settings_requested
signal quit_requested

const SAVE_PATH: String = "user://savegame.json"
const DEFAULT_SEED: int = 42

var _ui_built: bool = false
var _anim_time: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _card: PanelContainer = null
var _seed_spin: SpinBox = null
var _btn_campaign: Button = null
var _btn_sandbox: Button = null
var _btn_continue: Button = null
var _btn_database: Button = null
var _btn_settings: Button = null
var _btn_quit: Button = null
var _title_lbl: Label = null
var _sub_lbl: Label = null
var _footer_lbl: Label = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_rng.randomize()
	UITheme.apply_theme(self)
	_ensure_built()
	refresh_save_state(FileAccess.file_exists(SAVE_PATH))
	resized.connect(_update_responsive_layout)
	_update_responsive_layout()


func _process(delta: float) -> void:
	if not visible:
		return
	_anim_time += delta
	queue_redraw()


func _draw() -> void:
	var vp: Vector2 = size
	if vp.x <= 0.0 or vp.y <= 0.0:
		return

	# Base dark industrial slate backdrop
	draw_rect(Rect2(Vector2.ZERO, vp), UITheme.COL_BG_BACKDROP, true)

	# Subtle blueprint grid (32px tiles + 128px major sector lines)
	var step_minor: float = 32.0
	var step_major: float = 128.0
	var drift_x: float = fmod(_anim_time * 6.0, step_minor)
	var drift_y: float = fmod(_anim_time * 3.0, step_minor)

	var col_minor := Color(UITheme.COL_BORDER, 0.22)
	var col_major := Color(UITheme.COL_FOCUS, 0.09)

	var x: float = -drift_x
	while x < vp.x:
		draw_line(Vector2(x, 0.0), Vector2(x, vp.y), col_minor, 1.0)
		x += step_minor

	var y: float = -drift_y
	while y < vp.y:
		draw_line(Vector2(0.0, y), Vector2(vp.x, y), col_minor, 1.0)
		y += step_minor

	var gx: float = 0.0
	while gx < vp.x:
		draw_line(Vector2(gx, 0.0), Vector2(gx, vp.y), col_major, 1.0)
		gx += step_major

	var gy: float = 0.0
	while gy < vp.y:
		draw_line(Vector2(0.0, gy), Vector2(vp.x, gy), col_major, 1.0)
		gy += step_major

	# Pulsing sector radar rings & sweep centered behind the card
	var center: Vector2 = vp * 0.5
	var max_r: float = minf(vp.x, vp.y) * 0.44
	for ring_idx: int in range(1, 4):
		var r: float = max_r * (float(ring_idx) / 3.0)
		var pulse_a: float = 0.08 + 0.04 * sin(_anim_time * 1.6 - float(ring_idx) * 0.7)
		draw_arc(center, r, 0.0, TAU, 72, Color(UITheme.COL_FOCUS, pulse_a), 1.0)

	# Rotating tactical sweep line + trailing arc
	var sweep_angle: float = fmod(_anim_time * 0.55, TAU)
	var sweep_end: Vector2 = center + Vector2.from_angle(sweep_angle) * max_r
	draw_line(center, sweep_end, Color(UITheme.COL_FLUID, 0.24), 1.5)
	draw_arc(center, max_r * 0.92, sweep_angle - 0.35, sweep_angle, 24, Color(UITheme.COL_OK, 0.16), 2.0)

	# Corner tactical frame ticks
	var m: float = 16.0
	var tick: float = 20.0
	var corner_col := Color(UITheme.COL_FOCUS, 0.35)
	draw_line(Vector2(m, m), Vector2(m + tick, m), corner_col, 2.0)
	draw_line(Vector2(m, m), Vector2(m, m + tick), corner_col, 2.0)
	draw_line(Vector2(vp.x - m, m), Vector2(vp.x - m - tick, m), corner_col, 2.0)
	draw_line(Vector2(vp.x - m, m), Vector2(vp.x - m, m + tick), corner_col, 2.0)
	draw_line(Vector2(m, vp.y - m), Vector2(m + tick, vp.y - m), corner_col, 2.0)
	draw_line(Vector2(m, vp.y - m), Vector2(m, vp.y - m - tick), corner_col, 2.0)
	draw_line(Vector2(vp.x - m, vp.y - m), Vector2(vp.x - m - tick, vp.y - m), corner_col, 2.0)
	draw_line(Vector2(vp.x - m, vp.y - m), Vector2(vp.x - m, vp.y - m - tick), corner_col, 2.0)


func refresh_save_state(save_exists: bool) -> void:
	_ensure_built()
	if _btn_continue == null:
		return
	_btn_continue.disabled = not save_exists
	if save_exists:
		_btn_continue.text = "Tiếp Tục (Load Save)"
		_btn_continue.tooltip_text = "Tải ván chơi đã lưu tại user://savegame.json"
	else:
		_btn_continue.text = "Tiếp Tục (Chưa có Save)"
		_btn_continue.tooltip_text = "Chưa tìm thấy tệp lưu user://savegame.json"


func get_seed_value() -> int:
	if _seed_spin == null:
		return DEFAULT_SEED
	return int(_seed_spin.value)


func _ensure_built() -> void:
	if _ui_built:
		return
	_ui_built = true

	var center_box := CenterContainer.new()
	center_box.name = "MenuCenter"
	center_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center_box)

	_card = PanelContainer.new()
	_card.name = "MainMenuCard"
	_card.custom_minimum_size = Vector2(490, 0)
	_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COL_BG_PANEL, UITheme.COL_FOCUS, 2, 22, 18))
	center_box.add_child(_card)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	root_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card.add_child(root_vb)

	# Thin cyan accent strip at top of card
	var top_strip := ColorRect.new()
	top_strip.color = UITheme.COL_FOCUS
	top_strip.custom_minimum_size = Vector2(0, 3)
	top_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vb.add_child(top_strip)

	# Header Row: Pixel Emblem + Title
	var hdr_hb := HBoxContainer.new()
	hdr_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr_hb.add_theme_constant_override("separation", 12)
	root_vb.add_child(hdr_hb)

	var emblem_box := PanelContainer.new()
	emblem_box.custom_minimum_size = Vector2(48, 48)
	emblem_box.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COL_BG_SLOT, UITheme.COL_FOCUS, 1, 6, 6))
	hdr_hb.add_child(emblem_box)

	var emblem_tex := TextureRect.new()
	emblem_tex.custom_minimum_size = Vector2(34, 34)
	emblem_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var drone_tex: Texture2D = UITheme.load_icon("res://assets/sprites/units/player_drone.png")
	if drone_tex == null:
		drone_tex = UITheme.load_icon("res://assets/sprites/buildings/C1_idle.png")
	emblem_tex.texture = drone_tex
	emblem_box.add_child(emblem_tex)

	var title_vb := VBoxContainer.new()
	title_vb.add_theme_constant_override("separation", 2)
	hdr_hb.add_child(title_vb)

	_title_lbl = Label.new()
	_title_lbl.text = "MInd"
	_title_lbl.add_theme_font_override("font", UITheme.get_font_bold())
	_title_lbl.add_theme_font_size_override("font_size", 34)
	_title_lbl.add_theme_color_override("font_color", UITheme.COL_FOCUS)
	title_vb.add_child(_title_lbl)

	var tag_lbl := Label.new()
	tag_lbl.text = "TACTICAL INDUSTRIAL FACTORY & DEFENSE"
	UITheme.apply_mono_font(tag_lbl)
	tag_lbl.add_theme_font_size_override("font_size", 11)
	tag_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)
	title_vb.add_child(tag_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.text = "Chiến Trường Công Nghiệp 3 Lớp · 1 Hành Tinh · 6 Biomes"
	_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_lbl.add_theme_font_size_override("font_size", 13)
	_sub_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_SECONDARY)
	root_vb.add_child(_sub_lbl)

	# Seed Selector Row
	var seed_panel := PanelContainer.new()
	seed_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COL_BG_SLOT, UITheme.COL_BORDER, 1, 10, 6))
	root_vb.add_child(seed_panel)

	var seed_hb := HBoxContainer.new()
	seed_hb.add_theme_constant_override("separation", 8)
	seed_panel.add_child(seed_hb)

	var seed_lbl := Label.new()
	seed_lbl.text = "Seed Hành Tinh:"
	seed_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_lbl.add_theme_font_size_override("font_size", 12)
	seed_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_SECONDARY)
	seed_hb.add_child(seed_lbl)

	_seed_spin = SpinBox.new()
	_seed_spin.min_value = 1
	_seed_spin.max_value = 999999
	_seed_spin.step = 1
	_seed_spin.rounded = true
	_seed_spin.value = DEFAULT_SEED
	_seed_spin.custom_minimum_size = Vector2(130, 30)
	_seed_spin.tooltip_text = "Mã tạo bản đồ ngẫu nhiên (1..999999)"
	var spin_le: LineEdit = _seed_spin.get_line_edit()
	if spin_le != null:
		UITheme.apply_mono_font(spin_le)
	seed_hb.add_child(_seed_spin)

	var btn_rand := Button.new()
	btn_rand.text = "Ngẫu nhiên"
	btn_rand.custom_minimum_size = Vector2(92, 30)
	UITheme.style_button(btn_rand, UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER, 12)
	btn_rand.pressed.connect(func() -> void:
		_seed_spin.value = _rng.randi_range(1, 999999)
	)
	seed_hb.add_child(btn_rand)

	# Primary Mode Buttons
	_btn_campaign = Button.new()
	_btn_campaign.text = "Chơi Chiến Dịch (Sinh Tồn)"
	_btn_campaign.custom_minimum_size = Vector2(0, 40)
	UITheme.style_button(_btn_campaign, UITheme.COL_BG_ELEVATED, UITheme.COL_OK, 14)
	_btn_campaign.pressed.connect(func() -> void:
		play_campaign_requested.emit(get_seed_value())
	)
	root_vb.add_child(_btn_campaign)

	_btn_sandbox = Button.new()
	_btn_sandbox.text = "Chơi Sandbox (Mở Toàn Bộ)"
	_btn_sandbox.custom_minimum_size = Vector2(0, 40)
	UITheme.style_button(_btn_sandbox, UITheme.COL_BG_ELEVATED, UITheme.COL_FOCUS, 14)
	_btn_sandbox.pressed.connect(func() -> void:
		play_sandbox_requested.emit(get_seed_value())
	)
	root_vb.add_child(_btn_sandbox)

	_btn_continue = Button.new()
	_btn_continue.text = "Tiếp Tục (Load Save)"
	_btn_continue.custom_minimum_size = Vector2(0, 38)
	UITheme.style_button(_btn_continue, UITheme.COL_BG_ELEVATED, UITheme.COL_WARN, 13)
	_btn_continue.pressed.connect(func() -> void:
		continue_requested.emit()
	)
	root_vb.add_child(_btn_continue)

	# Secondary 2-Column Row (Database + Settings)
	var mid_hb := HBoxContainer.new()
	mid_hb.add_theme_constant_override("separation", 8)
	root_vb.add_child(mid_hb)

	_btn_database = Button.new()
	_btn_database.text = "Cơ Sở Dữ Liệu Lõi"
	_btn_database.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_database.custom_minimum_size = Vector2(0, 36)
	UITheme.style_button(_btn_database, UITheme.COL_BG_ELEVATED, UITheme.COL_FLUID, 12)
	_btn_database.pressed.connect(func() -> void:
		open_database_requested.emit()
	)
	mid_hb.add_child(_btn_database)

	_btn_settings = Button.new()
	_btn_settings.text = "Cài Đặt"
	_btn_settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_settings.custom_minimum_size = Vector2(0, 36)
	UITheme.style_button(_btn_settings, UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER, 12)
	_btn_settings.pressed.connect(func() -> void:
		open_settings_requested.emit()
	)
	mid_hb.add_child(_btn_settings)

	_btn_quit = Button.new()
	_btn_quit.text = "Thoát"
	_btn_quit.custom_minimum_size = Vector2(0, 34)
	UITheme.style_button(_btn_quit, UITheme.COL_BG_ELEVATED, UITheme.COL_ERR, 12)
	_btn_quit.pressed.connect(func() -> void:
		quit_requested.emit()
	)
	root_vb.add_child(_btn_quit)

	# Hotkey Hints Footer
	var footer_box := PanelContainer.new()
	footer_box.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COL_BG_SLOT, UITheme.COL_BORDER, 1, 10, 6))
	root_vb.add_child(footer_box)

	_footer_lbl = Label.new()
	_footer_lbl.text = "Phím tắt: WASD Drone · R/F Xoay · Tab Soi Ngầm · M Bản đồ · Space Tạm dừng · Q/E Chiến đấu"
	_footer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_footer_lbl.add_theme_font_size_override("font_size", 11)
	_footer_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)
	footer_box.add_child(_footer_lbl)


func _update_responsive_layout() -> void:
	if _card == null:
		return
	var vp: Vector2 = size
	if (vp.x <= 0.0 or vp.y <= 0.0) and is_inside_tree():
		vp = get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(1920.0, 1080.0)
	var sc: float = UITheme.get_compact_scale(vp)
	var target_w: float = clampf(490.0 * sc, 360.0, maxf(360.0, vp.x - 40.0))
	_card.custom_minimum_size = Vector2(target_w, 0.0)
	if _title_lbl != null:
		_title_lbl.add_theme_font_size_override("font_size", 28 if sc < 1.0 else 34)
