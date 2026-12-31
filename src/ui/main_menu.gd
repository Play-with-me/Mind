class_name MainMenu
extends Control

# Nordic Slate & Copper Clockwork Full-Bleed Diorama Title Screen (UI v6.0)
# Left command card (preserved Y=310, 360, 452 on 1280x720) + full-bleed Nordic Slate
# canyon diorama with clockwork machines, copper catenary cables, and FoW perimeter.

signal play_campaign_requested(seed_val: int)
signal play_sandbox_requested(seed_val: int)
signal continue_requested
signal open_database_requested
signal open_settings_requested
signal quit_requested

const SAVE_PATH: String = "user://savegame.json"
const DEFAULT_SEED: int = 42

var _ui_built: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _backdrop_canvas: _CyberBackdropCanvas = null
var _planet_preview: Control = null
var _planet_preview_wrap: PanelContainer = null
var _globe_caption_lbl: Label = null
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
	call_deferred("_update_responsive_layout")


func _process(delta: float) -> void:
	if not visible or _backdrop_canvas == null:
		return
	_backdrop_canvas.step_animation(delta)


func refresh_save_state(save_exists: bool) -> void:
	_ensure_built()
	if _btn_continue == null:
		return
	_btn_continue.disabled = not save_exists
	if save_exists:
		_btn_continue.text = "Tiếp Tục (Tải Bản Lưu)"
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

	_backdrop_canvas = _CyberBackdropCanvas.new()
	_backdrop_canvas.name = "CyberBackdropCanvas"
	_backdrop_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_backdrop_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop_canvas)

	_try_mount_planet_preview()

	_card = PanelContainer.new()
	_card.name = "MainMenuCard"
	_card.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_card.custom_minimum_size = Vector2(400, 0)
	_card.add_theme_stylebox_override("panel", UITheme.Fx.make_glass_style(
		Color(0.068, 0.100, 0.140, 0.86),
		Color(UITheme.COL_BORDER_TECH, 0.92),
		1, 22, 18, 6, 22, 8.0, 0.62
	))
	UITheme.Fx.attach_panel_sheen(_card, 0.075, true, true)
	add_child(_card)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	root_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card.add_child(root_vb)

	# Crisp copper-gold metallic accent strip at top of card
	var top_strip := ColorRect.new()
	top_strip.color = UITheme.COL_FOCUS
	top_strip.custom_minimum_size = Vector2(0, 2)
	top_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vb.add_child(top_strip)

	# Header Row: Metallic Emblem + Title + v8.0 pill
	var hdr_hb := HBoxContainer.new()
	hdr_hb.alignment = BoxContainer.ALIGNMENT_BEGIN
	hdr_hb.add_theme_constant_override("separation", 12)
	root_vb.add_child(hdr_hb)

	var emblem_box := PanelContainer.new()
	emblem_box.custom_minimum_size = Vector2(52, 52)
	emblem_box.add_theme_stylebox_override("panel", UITheme.Fx.make_glass_style(
		Color(0.095, 0.135, 0.185, 0.94),
		UITheme.COL_FOCUS, 1, 6, 6, 5, 8, 2.0, 0.42
	))
	UITheme.Fx.attach_panel_sheen(emblem_box, 0.10, false, false)
	hdr_hb.add_child(emblem_box)

	var emblem_tex := TextureRect.new()
	emblem_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem_tex.custom_minimum_size = Vector2(36, 36)
	emblem_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	emblem_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var drone_tex: Texture2D = UITheme.load_icon("res://assets/sprites/units/player_drone.png")
	if drone_tex == null:
		drone_tex = UITheme.load_icon("res://assets/sprites/buildings/C1_idle.png")
	emblem_tex.texture = drone_tex
	emblem_box.add_child(emblem_tex)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 2)
	hdr_hb.add_child(title_vb)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 8)
	title_vb.add_child(title_row)

	_title_lbl = Label.new()
	_title_lbl.text = "MInd"
	_title_lbl.add_theme_font_override("font", UITheme.get_font_bold())
	_title_lbl.add_theme_font_size_override("font_size", 32)
	_title_lbl.add_theme_color_override("font_color", UITheme.COL_FOCUS_LIGHT)
	_title_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.55))
	_title_lbl.add_theme_constant_override("shadow_offset_y", 2)
	title_row.add_child(_title_lbl)

	var ver_pill := PanelContainer.new()
	ver_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ver_pill.add_theme_stylebox_override("panel", UITheme.make_flat_style(Color(0.14, 0.21, 0.28, 0.92), Color(UITheme.COL_FOCUS, 0.65), 1, 7, 2))
	var ver_lbl := Label.new()
	ver_lbl.text = "v8.0"
	ver_lbl.add_theme_font_size_override("font_size", 11)
	ver_lbl.add_theme_color_override("font_color", UITheme.COL_FOCUS_LIGHT)
	UITheme.apply_mono_font(ver_lbl)
	ver_pill.add_child(ver_lbl)
	title_row.add_child(ver_pill)

	_sub_lbl = Label.new()
	_sub_lbl.text = "CHIẾN TRƯỜNG CÔNG NGHIỆP · PHÒNG THỦ 3 LỚP"
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_lbl.add_theme_font_size_override("font_size", 11)
	_sub_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_SECONDARY)
	title_vb.add_child(_sub_lbl)

	root_vb.add_child(_make_divider())

	# Sleek Seed Pill Row
	var seed_pill := PanelContainer.new()
	seed_pill.add_theme_stylebox_override("panel", UITheme.Fx.make_glass_style(
		Color(0.050, 0.075, 0.106, 0.90),
		Color(UITheme.COL_BORDER, 0.85),
		1, 10, 6, 4, 2, 1.0, 0.30
	))
	root_vb.add_child(seed_pill)

	var seed_hb := HBoxContainer.new()
	seed_hb.add_theme_constant_override("separation", 8)
	seed_pill.add_child(seed_hb)

	var seed_lbl := Label.new()
	seed_lbl.text = "Seed:"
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
	_seed_spin.custom_minimum_size = Vector2(126, 30)
	_seed_spin.tooltip_text = "Mã tạo bản đồ ngẫu nhiên (1..999999)"
	var spin_le: LineEdit = _seed_spin.get_line_edit()
	if spin_le != null:
		UITheme.apply_mono_font(spin_le)
		spin_le.add_theme_font_size_override("font_size", 12)
	_seed_spin.value_changed.connect(func(new_val: float) -> void:
		_sync_planet_preview_seed(int(new_val))
	)
	seed_hb.add_child(_seed_spin)

	var btn_rand := Button.new()
	btn_rand.text = "⟳ Ngẫu nhiên"
	btn_rand.custom_minimum_size = Vector2(102, 30)
	UITheme.style_button(btn_rand, UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER_TECH, 12)
	btn_rand.pressed.connect(func() -> void:
		_seed_spin.value = _rng.randi_range(1, 999999)
	)
	seed_hb.add_child(btn_rand)

	root_vb.add_child(_make_divider())

	# Tier 1: Glossy Primary CTA (Patina Emerald with subtle diagonal shimmer sweep)
	_btn_campaign = Button.new()
	_btn_campaign.text = "Chơi Chiến Dịch"
	_btn_campaign.custom_minimum_size = Vector2(0, 44)
	UITheme.style_primary_cta(_btn_campaign, 14)
	UITheme.Fx.attach_shader_sheen(_btn_campaign, 0.90, true, Color(0.72, 1.0, 0.94, 0.34), 0.14, 0.22)
	_btn_campaign.pressed.connect(func() -> void:
		play_campaign_requested.emit(get_seed_value())
	)
	root_vb.add_child(_btn_campaign)

	# Tier 2: Machined Secondary Mode Buttons
	_btn_sandbox = Button.new()
	_btn_sandbox.text = "Chơi Tự Do"
	_btn_sandbox.custom_minimum_size = Vector2(0, 38)
	UITheme.style_button(_btn_sandbox, UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER_TECH, 13)
	UITheme.Fx.attach_shader_sheen(_btn_sandbox, 0.55, false, Color(0.84, 0.92, 1.0, 0.18))
	_btn_sandbox.pressed.connect(func() -> void:
		play_sandbox_requested.emit(get_seed_value())
	)
	root_vb.add_child(_btn_sandbox)

	_btn_continue = Button.new()
	_btn_continue.text = "Tiếp Tục (Tải Bản Lưu)"
	_btn_continue.custom_minimum_size = Vector2(0, 36)
	UITheme.style_button(_btn_continue, UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER, 13)
	_btn_continue.pressed.connect(func() -> void:
		continue_requested.emit()
	)
	root_vb.add_child(_btn_continue)

	# Tier 3: Utility 2-Column Row (Database + Settings)
	var mid_hb := HBoxContainer.new()
	mid_hb.add_theme_constant_override("separation", 8)
	root_vb.add_child(mid_hb)

	_btn_database = Button.new()
	_btn_database.text = "Cơ Sở Dữ Liệu Lõi"
	_btn_database.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_database.custom_minimum_size = Vector2(0, 34)
	UITheme.style_button(_btn_database, Color(0.088, 0.125, 0.172, 0.92), UITheme.COL_BORDER, 12)
	_btn_database.pressed.connect(func() -> void:
		open_database_requested.emit()
	)
	mid_hb.add_child(_btn_database)

	_btn_settings = Button.new()
	_btn_settings.text = "Cài Đặt"
	_btn_settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_settings.custom_minimum_size = Vector2(0, 34)
	UITheme.style_button(_btn_settings, Color(0.088, 0.125, 0.172, 0.92), UITheme.COL_BORDER, 12)
	_btn_settings.pressed.connect(func() -> void:
		open_settings_requested.emit()
	)
	mid_hb.add_child(_btn_settings)

	# Tier 4: Subtle Danger Quit
	_btn_quit = Button.new()
	_btn_quit.text = "Thoát Game"
	_btn_quit.custom_minimum_size = Vector2(0, 32)
	UITheme.style_danger_button(_btn_quit, 12)
	_btn_quit.pressed.connect(func() -> void:
		quit_requested.emit()
	)
	root_vb.add_child(_btn_quit)

	root_vb.add_child(_make_divider())

	# Plain Hotkey Hints Footer
	_footer_lbl = Label.new()
	_footer_lbl.text = "Phím tắt: WASD Drone · R/F Xoay · M Bản đồ · Space Tạm dừng · Q Tự bắn"
	_footer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_footer_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_footer_lbl.add_theme_font_size_override("font_size", 11)
	_footer_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)
	root_vb.add_child(_footer_lbl)


func _make_divider() -> ColorRect:
	var line := ColorRect.new()
	line.color = UITheme.COL_BORDER_TECH
	line.custom_minimum_size = Vector2(0, 1)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


func _update_responsive_layout() -> void:
	if _card == null:
		return
	var vp: Vector2 = size
	if (vp.x <= 0.0 or vp.y <= 0.0) and is_inside_tree():
		vp = get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(1920.0, 1080.0)

	var left_pad: float = clampf(vp.x * 0.032, 28.0, 56.0)
	var ratio_w: float = vp.x * (0.34 if vp.x >= 1600.0 else 0.36)
	var target_w: float = clampf(ratio_w, 368.0, minf(440.0, maxf(340.0, vp.x - left_pad * 2.0)))
	_card.custom_minimum_size = Vector2(target_w, 0.0)
	if _title_lbl != null:
		_title_lbl.add_theme_font_size_override("font_size", 28 if vp.x <= 1360.0 else 32)

	var min_sz: Vector2 = _card.get_combined_minimum_size()
	var card_h: float = minf(min_sz.y, maxf(280.0, vp.y - 24.0))
	var card_y: float = clampf((vp.y - card_h) * 0.5, 12.0, maxf(12.0, vp.y - card_h - 12.0))
	_card.position = Vector2(left_pad, card_y)
	_card.size = Vector2(target_w, card_h)

	if _backdrop_canvas != null:
		_backdrop_canvas.menu_card_right_px = left_pad + target_w
		_backdrop_canvas.queue_redraw()

	if _planet_preview_wrap != null and is_instance_valid(_planet_preview_wrap):
		var dio_left: float = left_pad + target_w + 20.0
		var dio_w: float = maxf(240.0, vp.x - dio_left - 24.0)
		var g_sz: float = clampf(minf(dio_w, vp.y - 104.0), 220.0, 560.0)
		var gx: float = dio_left + (dio_w - g_sz) * 0.5
		var gy: float = (vp.y - g_sz) * 0.5 - 8.0
		_planet_preview_wrap.position = Vector2(gx, gy)
		_planet_preview_wrap.size = Vector2(g_sz, g_sz)
		if _planet_preview != null and is_instance_valid(_planet_preview):
			_planet_preview.custom_minimum_size = Vector2(g_sz - 12.0, g_sz - 12.0)
		if _globe_caption_lbl != null and is_instance_valid(_globe_caption_lbl):
			_globe_caption_lbl.position = Vector2(gx, gy + g_sz + 8.0)
			_globe_caption_lbl.size = Vector2(g_sz, 22.0)


func _try_mount_planet_preview() -> void:
	const GLOBE_PATH: String = "res://src/render/planet_globe_preview.gd"
	if not ResourceLoader.exists(GLOBE_PATH):
		return
	var g_script: Script = ResourceLoader.load(GLOBE_PATH) as Script
	if g_script == null:
		return
	var g_inst: Variant = g_script.new()
	if not (g_inst is Control):
		return
	_planet_preview = g_inst as Control
	_planet_preview.name = "PlanetGlobePreview"
	_planet_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_planet_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL

	_planet_preview_wrap = PanelContainer.new()
	_planet_preview_wrap.name = "PlanetGlobePreviewWrap"
	_planet_preview_wrap.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_planet_preview_wrap.mouse_filter = Control.MOUSE_FILTER_STOP
	_planet_preview_wrap.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_planet_preview_wrap.add_child(_planet_preview)
	add_child(_planet_preview_wrap)

	_globe_caption_lbl = Label.new()
	_globe_caption_lbl.name = "GlobeDragCaption"
	_globe_caption_lbl.text = "Kéo xoay 360°"
	_globe_caption_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_globe_caption_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_globe_caption_lbl.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_globe_caption_lbl.add_theme_font_size_override("font_size", 12)
	_globe_caption_lbl.add_theme_color_override("font_color", Color(UITheme.COL_TEXT_MUTED, 0.88))
	add_child(_globe_caption_lbl)

	_sync_planet_preview_seed(get_seed_value())


func _sync_planet_preview_seed(seed_val: int) -> void:
	if _planet_preview == null or not is_instance_valid(_planet_preview):
		return
	if _planet_preview.has_method("preview_seed"):
		_planet_preview.call("preview_seed", seed_val)
	elif _planet_preview.has_method("set_seed"):
		_planet_preview.call("set_seed", seed_val)
	elif _planet_preview.has_method("generate_from_seed"):
		_planet_preview.call("generate_from_seed", seed_val)
	elif _planet_preview.has_method("set_preview_seed"):
		_planet_preview.call("set_preview_seed", seed_val)


class _CyberBackdropCanvas extends Control:
	# Deep orbital space & atmospheric backdrop framing the 3D PlanetGlobePreview (UI v8.0)
	const STAR_COUNT: int = 128
	const DUST_COUNT: int = 14
	const COL_SPACE_EDGE := Color("#070C12")
	const COL_SPACE_MID := Color("#0B121B")
	const COL_ATMO_CORE := Color("#162638")
	const COL_ATMO_RIM := Color("#233D58")

	var menu_card_right_px: float = 468.0
	var _time: float = 0.0
	var _stars: Array[Dictionary] = []
	var _dust: Array[Dictionary] = []
	var _tex_atmo_glow: GradientTexture2D = null
	var _tex_globe_halo: GradientTexture2D = null
	var _tex_warm_bloom: GradientTexture2D = null

	func _make_radial_glow(col_inner: Color, col_mid: Color, col_edge: Color, mid_pos: float = 0.45) -> GradientTexture2D:
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, mid_pos, 1.0])
		grad.colors = PackedColorArray([col_inner, col_mid, col_edge])
		var gtex := GradientTexture2D.new()
		gtex.width = 512
		gtex.height = 512
		gtex.fill = GradientTexture2D.FILL_RADIAL
		gtex.fill_from = Vector2(0.5, 0.5)
		gtex.fill_to = Vector2(1.0, 0.5)
		gtex.gradient = grad
		return gtex

	func _init() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 20261231
		for _i: int in range(STAR_COUNT):
			var bright: bool = rng.randf() > 0.84
			var tint_roll: float = rng.randf()
			var col := Color("#E8F2FF")
			if tint_roll < 0.22:
				col = Color("#FFD6B0")
			elif tint_roll < 0.44:
				col = Color("#9FD4FF")
			_stars.append({
				"pos": Vector2(rng.randf(), rng.randf()),
				"size": rng.randf_range(1.6, 2.7) if bright else rng.randf_range(0.9, 1.5),
				"phase": rng.randf_range(0.0, TAU),
				"speed": rng.randf_range(0.7, 2.2),
				"alpha": rng.randf_range(0.45, 0.90) if bright else rng.randf_range(0.18, 0.52),
				"color": col,
				"cross": bright,
			})
		for _j: int in range(DUST_COUNT):
			_dust.append({
				"pos": Vector2(rng.randf_range(0.32, 1.0), rng.randf()),
				"vel": Vector2(rng.randf_range(-0.005, 0.005), rng.randf_range(-0.006, 0.004)),
				"size": rng.randf_range(1.5, 2.6),
				"phase": rng.randf_range(0.0, TAU),
			})

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_tex_atmo_glow = _make_radial_glow(
			Color(0.11, 0.21, 0.32, 0.85),
			Color(0.055, 0.105, 0.165, 0.42),
			Color(0.027, 0.047, 0.071, 0.0),
			0.42
		)
		_tex_globe_halo = _make_radial_glow(
			Color(0.24, 0.50, 0.74, 0.30),
			Color(0.12, 0.28, 0.45, 0.11),
			Color(0.05, 0.12, 0.20, 0.0),
			0.48
		)
		_tex_warm_bloom = _make_radial_glow(
			Color(0.76, 0.45, 0.30, 0.085),
			Color(0.45, 0.24, 0.16, 0.030),
			Color(0.15, 0.08, 0.06, 0.0),
			0.46
		)

	func step_animation(delta: float) -> void:
		_time += delta
		for d: Dictionary in _dust:
			var p: Vector2 = (d["pos"] as Vector2) + (d["vel"] as Vector2) * delta
			if p.x < 0.28:
				p.x = 1.02
			elif p.x > 1.02:
				p.x = 0.28
			if p.y < -0.02:
				p.y = 1.02
			elif p.y > 1.02:
				p.y = -0.02
			d["pos"] = p
		queue_redraw()

	func _draw() -> void:
		var vp: Vector2 = size
		if vp.x <= 0.0 or vp.y <= 0.0:
			return

		# 1. Deep orbital midnight-navy base
		draw_rect(Rect2(Vector2.ZERO, vp), COL_SPACE_EDGE, true)

		var dio_left: float = maxf(menu_card_right_px + 20.0, vp.x * 0.36)
		var dio_w: float = maxf(240.0, vp.x - dio_left - 24.0)
		var center := Vector2(dio_left + dio_w * 0.50, vp.y * 0.50 - 8.0)

		# 2. Smooth radial atmospheric glow (GradientTexture2D — zero concentric banding!)
		var atmo_r: float = maxf(vp.x, vp.y) * 0.62
		if _tex_atmo_glow != null:
			draw_texture_rect(_tex_atmo_glow, Rect2(center - Vector2(atmo_r, atmo_r), Vector2(atmo_r * 2.0, atmo_r * 2.0)), false)

		# Very faint warm distant horizon glow far right-bottom
		var warm_pt := center + Vector2(dio_w * 0.34, vp.y * 0.28)
		var warm_r: float = minf(dio_w, vp.y) * 0.62
		if _tex_warm_bloom != null:
			draw_texture_rect(_tex_warm_bloom, Rect2(warm_pt - Vector2(warm_r, warm_r), Vector2(warm_r * 2.0, warm_r * 2.0)), false)

		# Tight soft cerulean halo directly behind the 3D Planet Globe
		var globe_r: float = clampf(minf(dio_w, vp.y - 104.0), 220.0, 560.0) * 0.46
		var halo_r: float = globe_r * 1.65
		if _tex_globe_halo != null:
			draw_texture_rect(_tex_globe_halo, Rect2(center - Vector2(halo_r, halo_r), Vector2(halo_r * 2.0, halo_r * 2.0)), false)

		# 3. Crisp multi-size twinkle stars
		for s: Dictionary in _stars:
			var sp: Vector2 = s["pos"] as Vector2
			var pt := Vector2(sp.x * vp.x, sp.y * vp.y)
			var sz: float = float(s["size"])
			var ph: float = float(s["phase"])
			var spd: float = float(s["speed"])
			var base_a: float = float(s["alpha"])
			var twinkle: float = 0.68 + 0.32 * sin(_time * spd + ph)
			var scol: Color = s["color"] as Color
			draw_circle(pt, sz, Color(scol.r, scol.g, scol.b, base_a * twinkle))
			if bool(s["cross"]) and twinkle > 0.80:
				var arm: float = sz * 2.6
				var ca: float = base_a * twinkle * 0.38
				draw_line(pt - Vector2(arm, 0.0), pt + Vector2(arm, 0.0), Color(scol.r, scol.g, scol.b, ca), 1.0)
				draw_line(pt - Vector2(0.0, arm), pt + Vector2(0.0, arm), Color(scol.r, scol.g, scol.b, ca), 1.0)

		# 4. Calibrated orbital rings & longitude reticle framing the globe
		var ring_inner: float = globe_r * 1.15
		var ring_outer: float = globe_r * 1.32
		draw_arc(center, ring_inner, 0.0, TAU, 96, Color(UITheme.COL_BORDER_TECH, 0.24), 1.0)
		draw_arc(center, ring_outer, 0.0, TAU, 96, Color(UITheme.COL_FOCUS, 0.14), 1.0)

		# Rotating broken orbital telemetry arcs
		var rot_a: float = _time * 0.06
		for seg: int in range(4):
			var sa: float = rot_a + float(seg) * (TAU / 4.0)
			draw_arc(center, ring_inner + 6.0, sa, sa + 0.42, 18, Color(UITheme.COL_FOCUS_LIGHT, 0.24), 1.3)
		var rot_b: float = -_time * 0.045
		for seg2: int in range(3):
			var sb: float = rot_b + float(seg2) * (TAU / 3.0)
			draw_arc(center, ring_outer + 8.0, sb, sb + 0.55, 22, Color(0.50, 0.72, 0.88, 0.16), 1.0)

		# Faint calibrated degree ticks around outer ring
		for ti: int in range(24):
			var ang: float = float(ti) * (TAU / 24.0)
			var major: bool = (ti % 6 == 0)
			var t0: Vector2 = center + Vector2(cos(ang), sin(ang)) * (ring_outer - (6.0 if major else 3.0))
			var t1: Vector2 = center + Vector2(cos(ang), sin(ang)) * (ring_outer + (6.0 if major else 3.0))
			draw_line(t0, t1, Color(UITheme.COL_FOCUS_LIGHT if major else UITheme.COL_BORDER_TECH, 0.34 if major else 0.18), 1.2 if major else 1.0)

		# Subtle orbital corner telemetry brackets framing the globe sector
		var br_half: float = ring_outer + 26.0
		var br_len: float = 20.0
		var br_col := Color(UITheme.COL_FOCUS, 0.26)
		var bx0: float = maxf(dio_left, center.x - br_half)
		var bx1: float = minf(vp.x - 16.0, center.x + br_half)
		var by0: float = maxf(18.0, center.y - br_half * 0.86)
		var by1: float = minf(vp.y - 38.0, center.y + br_half * 0.86)
		if bx1 - bx0 > 120.0 and by1 - by0 > 120.0:
			draw_line(Vector2(bx0, by0), Vector2(bx0 + br_len, by0), br_col, 1.2)
			draw_line(Vector2(bx0, by0), Vector2(bx0, by0 + br_len), br_col, 1.2)
			draw_line(Vector2(bx1, by0), Vector2(bx1 - br_len, by0), br_col, 1.2)
			draw_line(Vector2(bx1, by0), Vector2(bx1, by0 + br_len), br_col, 1.2)
			draw_line(Vector2(bx0, by1), Vector2(bx0 + br_len, by1), br_col, 1.2)
			draw_line(Vector2(bx0, by1), Vector2(bx0, by1 - br_len), br_col, 1.2)
			draw_line(Vector2(bx1, by1), Vector2(bx1 - br_len, by1), br_col, 1.2)
			draw_line(Vector2(bx1, by1), Vector2(bx1, by1 - br_len), br_col, 1.2)

		# 5. Subtle drifting orbital motes
		for d: Dictionary in _dust:
			var dp: Vector2 = d["pos"] as Vector2
			var dsz: float = float(d["size"])
			var dph: float = float(d["phase"])
			var da: float = 0.14 + 0.08 * sin(_time * 1.1 + dph)
			draw_circle(Vector2(dp.x * vp.x, dp.y * vp.y), dsz, Color(UITheme.COL_FOCUS_LIGHT, da))

		# Subtle left-side scrim separating command card from space background
		var scrim_w: float = minf(vp.x * 0.42, menu_card_right_px + 60.0)
		draw_rect(Rect2(Vector2.ZERO, Vector2(scrim_w, vp.y)), Color(0.025, 0.040, 0.062, 0.36), true)

		# Minimal bottom-right telemetry label
		var ui_font: Font = UITheme.get_font_mono()
		draw_string(
			ui_font,
			Vector2(vp.x - 360.0, vp.y - 16.0),
			"SECTOR 01 · ORBITAL SCAN · v8.0",
			HORIZONTAL_ALIGNMENT_RIGHT,
			340.0,
			11,
			Color(UITheme.COL_TEXT_MUTED, 0.68)
		)
