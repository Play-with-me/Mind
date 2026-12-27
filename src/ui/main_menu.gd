class_name MainMenu
extends Control

# Warm Earthy Tactical Diorama Title Screen (UI v5.1 — Method B-Hybrid)
# Asymmetric 38/62 (1080p) / 42/58 (720p) layout: left command card + right static/lightweight
# pixel-diorama sprite collage (zero SimWorld/WorldRenderer boot overhead).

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

	_card = PanelContainer.new()
	_card.name = "MainMenuCard"
	_card.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_card.custom_minimum_size = Vector2(400, 0)
	_card.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COL_BG_PANEL, UITheme.COL_FOCUS, 2, 20, 16))
	UITheme.attach_cyber_brackets(_card, UITheme.COL_FOCUS, 10.0, 1.0, 2.0)
	add_child(_card)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	root_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card.add_child(root_vb)

	# Thin burnished brass accent strip at top of card
	var top_strip := ColorRect.new()
	top_strip.color = UITheme.COL_FOCUS
	top_strip.custom_minimum_size = Vector2(0, 2)
	top_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vb.add_child(top_strip)

	# Header Row: Pixel Emblem + Title
	var hdr_hb := HBoxContainer.new()
	hdr_hb.alignment = BoxContainer.ALIGNMENT_BEGIN
	hdr_hb.add_theme_constant_override("separation", 12)
	root_vb.add_child(hdr_hb)

	var emblem_box := PanelContainer.new()
	emblem_box.custom_minimum_size = Vector2(48, 48)
	emblem_box.add_theme_stylebox_override("panel", UITheme.make_flat_style(UITheme.COL_BG_SLOT, UITheme.COL_BORDER_TECH, 1, 6, 6))
	hdr_hb.add_child(emblem_box)

	var emblem_tex := TextureRect.new()
	emblem_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emblem_tex.custom_minimum_size = Vector2(34, 34)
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

	_title_lbl = Label.new()
	_title_lbl.text = "MInd"
	_title_lbl.add_theme_font_override("font", UITheme.get_font_bold())
	_title_lbl.add_theme_font_size_override("font_size", 32)
	_title_lbl.add_theme_color_override("font_color", UITheme.COL_FOCUS_LIGHT)
	title_vb.add_child(_title_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.text = "CHIẾN TRƯỜNG CÔNG NGHIỆP · PHÒNG THỦ 3 LỚP"
	_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub_lbl.add_theme_font_size_override("font_size", 11)
	_sub_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_SECONDARY)
	title_vb.add_child(_sub_lbl)

	root_vb.add_child(_make_divider())

	# Seed Selector Row (clean HBoxContainer, no nested PanelContainer)
	var seed_hb := HBoxContainer.new()
	seed_hb.add_theme_constant_override("separation", 8)
	root_vb.add_child(seed_hb)

	var seed_lbl := Label.new()
	seed_lbl.text = "Seed Bản Đồ:"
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
	seed_hb.add_child(_seed_spin)

	var btn_rand := Button.new()
	btn_rand.text = "Ngẫu nhiên"
	btn_rand.custom_minimum_size = Vector2(88, 30)
	UITheme.style_button(btn_rand, UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER, 12)
	btn_rand.pressed.connect(func() -> void:
		_seed_spin.value = _rng.randi_range(1, 999999)
	)
	seed_hb.add_child(btn_rand)

	root_vb.add_child(_make_divider())

	# Tier 1: Primary CTA (Moss Green)
	_btn_campaign = Button.new()
	_btn_campaign.text = "Chơi Chiến Dịch (Sinh Tồn)"
	_btn_campaign.custom_minimum_size = Vector2(0, 42)
	UITheme.style_primary_cta(_btn_campaign, 14)
	_btn_campaign.pressed.connect(func() -> void:
		play_campaign_requested.emit(get_seed_value())
	)
	root_vb.add_child(_btn_campaign)

	# Tier 2: Secondary Mode Buttons
	_btn_sandbox = Button.new()
	_btn_sandbox.text = "Chơi Sandbox (Mở Toàn Bộ)"
	_btn_sandbox.custom_minimum_size = Vector2(0, 38)
	UITheme.style_button(_btn_sandbox, UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER, 13)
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
	UITheme.style_button(_btn_database, UITheme.COL_BG_PANEL, UITheme.COL_BORDER, 12)
	_btn_database.pressed.connect(func() -> void:
		open_database_requested.emit()
	)
	mid_hb.add_child(_btn_database)

	_btn_settings = Button.new()
	_btn_settings.text = "Cài Đặt"
	_btn_settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_btn_settings.custom_minimum_size = Vector2(0, 34)
	UITheme.style_button(_btn_settings, UITheme.COL_BG_PANEL, UITheme.COL_BORDER, 12)
	_btn_settings.pressed.connect(func() -> void:
		open_settings_requested.emit()
	)
	mid_hb.add_child(_btn_settings)

	# Tier 4: Subtle Danger Quit
	_btn_quit = Button.new()
	_btn_quit.text = "Thoát"
	_btn_quit.custom_minimum_size = Vector2(0, 32)
	UITheme.style_danger_button(_btn_quit, 12)
	_btn_quit.pressed.connect(func() -> void:
		quit_requested.emit()
	)
	root_vb.add_child(_btn_quit)

	root_vb.add_child(_make_divider())

	# Plain Hotkey Hints Footer (no nested PanelContainer)
	_footer_lbl = Label.new()
	_footer_lbl.text = "Phím tắt: WASD Drone · R/F Xoay · Tab Soi Ngầm · M Bản đồ · Space Tạm dừng · Q Tự bắn"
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


class _CyberBackdropCanvas extends Control:
	const NODE_COUNT: int = 12
	const LINK_DIST: float = 130.0
	const COL_VIGNETTE_CORE := Color("#212730")
	const COL_VIGNETTE_EDGE := Color("#121519")

	var menu_card_right_px: float = 468.0
	var _time: float = 0.0
	var _nodes: Array[Dictionary] = []
	var _tex_cache: Dictionary = {}
	var _textures_loaded: bool = false

	func _init() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 20261227
		for _i: int in range(NODE_COUNT):
			_nodes.append({
				"pos": Vector2(rng.randf_range(0.40, 0.98), rng.randf_range(0.06, 0.94)),
				"vel": Vector2(rng.randf_range(-0.008, 0.008), rng.randf_range(-0.007, 0.007)),
				"size": rng.randf_range(2.0, 3.0),
				"phase": rng.randf_range(0.0, TAU),
			})

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_ensure_diorama_textures()

	func _ensure_diorama_textures() -> void:
		if _textures_loaded:
			return
		_textures_loaded = true
		var paths: Dictionary = {
			"grass_a": "res://assets/tiles/biome_plains_forest_a.png",
			"grass_b": "res://assets/tiles/biome_plains_forest_b.png",
			"grass_c": "res://assets/tiles/biome_plains_forest_c.png",
			"water_deep": "res://assets/tiles/water_deep.png",
			"shore_w": "res://assets/tiles/water_shore_w.png",
			"shore_n": "res://assets/tiles/water_shore_n.png",
			"shore_s": "res://assets/tiles/water_shore_s.png",
			"dep_iron": "res://assets/tiles/deposit_iron_ore.png",
			"dep_copper": "res://assets/tiles/deposit_copper_ore.png",
			"C1": "res://assets/sprites/buildings/C1_idle.png",
			"K1": "res://assets/sprites/buildings/K1_idle.png",
			"M1": "res://assets/sprites/buildings/M1_idle.png",
			"V1": "res://assets/sprites/buildings/V1_idle.png",
			"T1b": "res://assets/sprites/buildings/T1b_idle.png",
			"W1": "res://assets/sprites/buildings/W1_idle.png",
			"drone": "res://assets/sprites/units/player_drone.png",
		}
		for k_var: Variant in paths.keys():
			_tex_cache[k_var] = UITheme.load_icon(str(paths[k_var]))

	func step_animation(delta: float) -> void:
		_time += delta
		for n: Dictionary in _nodes:
			var p: Vector2 = (n["pos"] as Vector2) + (n["vel"] as Vector2) * delta
			if p.x < 0.36:
				p.x = 1.02
			elif p.x > 1.02:
				p.x = 0.36
			if p.y < -0.04:
				p.y = 1.04
			elif p.y > 1.04:
				p.y = -0.04
			n["pos"] = p
		queue_redraw()

	func _draw_tex(key: String, rect: Rect2, mod: Color = Color.WHITE) -> void:
		var tex: Texture2D = _tex_cache.get(key, null) as Texture2D
		if tex != null:
			draw_texture_rect(tex, rect, false, mod)

	func _draw() -> void:
		_ensure_diorama_textures()
		var vp: Vector2 = size
		if vp.x <= 0.0 or vp.y <= 0.0:
			return

		# 1. Base slate backdrop
		draw_rect(Rect2(Vector2.ZERO, vp), COL_VIGNETTE_EDGE, true)

		# Diorama showcase area occupies the right ~58-62%
		var dio_left: float = maxf(menu_card_right_px + 12.0, vp.x * 0.38)
		var dio_w: float = maxf(240.0, vp.x - dio_left)
		var dio_center := Vector2(dio_left + dio_w * 0.50, vp.y * 0.50)

		# 2. Warm tactical radial vignette centered on diorama
		var max_diag: float = vp.length() * 0.58
		var layers: int = 8
		for i: int in range(layers):
			var t: float = float(layers - i) / float(layers)
			var r: float = max_diag * t
			var col: Color = COL_VIGNETTE_EDGE.lerp(COL_VIGNETTE_CORE, (1.0 - t) * 0.90 + 0.10)
			draw_circle(dio_center, r, col)

		# 3. Lightweight static/gentle sprite-collage diorama (zero SimWorld/WorldRenderer)
		var tile_px: float = 48.0 if vp.x >= 1600.0 else 36.0
		var grid_cols: int = 12
		var grid_rows: int = 9
		var grid_origin := Vector2(
			floor(dio_center.x - float(grid_cols) * tile_px * 0.5),
			floor(dio_center.y - float(grid_rows) * tile_px * 0.5)
		)

		for gy: int in range(grid_rows):
			for gx: int in range(grid_cols):
				var t_rect := Rect2(grid_origin + Vector2(float(gx) * tile_px, float(gy) * tile_px), Vector2(tile_px, tile_px))
				var dx_c: float = (float(gx) + 0.5 - float(grid_cols) * 0.5) / (float(grid_cols) * 0.5)
				var dy_c: float = (float(gy) + 0.5 - float(grid_rows) * 0.5) / (float(grid_rows) * 0.5)
				var dist_n: float = sqrt(dx_c * dx_c + dy_c * dy_c)
				var edge_fade: float = clampf(1.0 - maxf(0.0, dist_n - 0.52) / 0.58, 0.08, 0.92)
				var tint := Color(0.86, 0.85, 0.82, edge_fade)

				if gx >= 9 and gy >= 2 and gy <= 7:
					if gx == 9:
						_draw_tex("shore_w", t_rect, tint)
					else:
						_draw_tex("water_deep", t_rect, tint)
				else:
					var h_idx: int = posmod(gx * 7 + gy * 13, 3)
					var g_key: String = "grass_a" if h_idx == 0 else ("grass_b" if h_idx == 1 else "grass_c")
					_draw_tex(g_key, t_rect, tint)

				# Ore deposits on diorama
				if (gx == 1 or gx == 2) and (gy == 2 or gy == 3):
					_draw_tex("dep_iron", t_rect, tint)
				elif (gx == 1 or gx == 2) and (gy == 6 or gy == 7):
					_draw_tex("dep_copper", t_rect, tint)

		# 3b. Diorama structures (C1 Core 5x5, K1 Drills, V1 Belts, M1 Smelter, T1b Walls, W1 Turret)
		var ent_tint := Color(0.95, 0.94, 0.90, 0.96)
		# C1 Core (5x5 at grid 4..8, 2..6) -> placed cleanly at (4, 2)
		_draw_tex("C1", Rect2(grid_origin + Vector2(4.0 * tile_px, 2.0 * tile_px), Vector2(5.0 * tile_px, 5.0 * tile_px)), ent_tint)
		# K1 on Iron (1, 2) 2x2
		_draw_tex("K1", Rect2(grid_origin + Vector2(1.0 * tile_px, 2.0 * tile_px), Vector2(2.0 * tile_px, 2.0 * tile_px)), ent_tint)
		# V1 belts from K1 (3, 3) -> C1 (4, 3) and from M1
		_draw_tex("V1", Rect2(grid_origin + Vector2(3.0 * tile_px, 2.0 * tile_px), Vector2(tile_px, tile_px)), ent_tint)
		_draw_tex("V1", Rect2(grid_origin + Vector2(3.0 * tile_px, 3.0 * tile_px), Vector2(tile_px, tile_px)), ent_tint)
		# M1 Smelter (1, 5) 2x2 + V1 belt (3, 5) -> C1
		_draw_tex("M1", Rect2(grid_origin + Vector2(1.0 * tile_px, 5.0 * tile_px), Vector2(2.0 * tile_px, 2.0 * tile_px)), ent_tint)
		_draw_tex("V1", Rect2(grid_origin + Vector2(3.0 * tile_px, 5.0 * tile_px), Vector2(tile_px, tile_px)), ent_tint)
		# Defensive T1b stone wall perimeter & W1 turret
		for wx: int in [4, 5, 6, 7, 8]:
			_draw_tex("T1b", Rect2(grid_origin + Vector2(float(wx) * tile_px, 1.0 * tile_px), Vector2(tile_px, tile_px)), ent_tint)
		_draw_tex("W1", Rect2(grid_origin + Vector2(6.0 * tile_px, 0.0), Vector2(tile_px, tile_px)), ent_tint)

		# Gentle hovering PlayerDrone above C1
		var bob_y: float = sin(_time * 1.8) * 4.0
		var drone_sz: float = tile_px * 1.15
		var drone_pos := grid_origin + Vector2(6.0 * tile_px - drone_sz * 0.5, 4.1 * tile_px + bob_y)
		draw_circle(drone_pos + Vector2(drone_sz * 0.5, drone_sz * 0.72), drone_sz * 0.34, Color(0.04, 0.05, 0.07, 0.42))
		_draw_tex("drone", Rect2(drone_pos, Vector2(drone_sz, drone_sz)), Color.WHITE)

		# Warm shadow gradient separating left menu card from right diorama
		var sep_w: float = maxf(64.0, dio_left * 0.16)
		draw_rect(Rect2(Vector2.ZERO, Vector2(dio_left - sep_w * 0.4, vp.y)), Color(0.071, 0.082, 0.098, 0.65), true)

		# 4. Subtle cartographic brass grid & compass rings over diorama
		var step_minor: float = 48.0
		var grid_col := Color(UITheme.COL_FOCUS, 0.07)
		var x: float = 0.0
		while x < vp.x:
			draw_line(Vector2(x, 0.0), Vector2(x, vp.y), grid_col, 1.0)
			x += step_minor
		var y: float = 0.0
		while y < vp.y:
			draw_line(Vector2(0.0, y), Vector2(vp.x, y), grid_col, 1.0)
			y += step_minor

		var max_r: float = minf(dio_w, vp.y) * 0.44
		for ring_idx: int in range(1, 3):
			var rr: float = max_r * (float(ring_idx) / 2.0)
			draw_arc(dio_center, rr, 0.0, TAU, 72, Color(UITheme.COL_FOCUS, 0.10), 1.0)

		var rot_a: float = _time * 0.08
		for seg: int in range(3):
			var sa: float = rot_a + float(seg) * (TAU / 3.0)
			draw_arc(dio_center, max_r * 0.82, sa, sa + 0.50, 20, Color(UITheme.COL_FOCUS, 0.18), 1.4)

		# Subtle drifting map pins
		var pts_px: Array[Vector2] = []
		for n: Dictionary in _nodes:
			var np: Vector2 = n["pos"] as Vector2
			pts_px.append(Vector2(np.x * vp.x, np.y * vp.y))

		for i: int in range(pts_px.size()):
			for j: int in range(i + 1, pts_px.size()):
				var d: float = pts_px[i].distance_to(pts_px[j])
				if d < LINK_DIST:
					var la: float = (1.0 - d / LINK_DIST) * 0.10
					draw_line(pts_px[i], pts_px[j], Color(UITheme.COL_FOCUS, la), 1.0)

		for i: int in range(_nodes.size()):
			var nd: Dictionary = _nodes[i]
			var sz: float = float(nd["size"])
			var ph: float = float(nd["phase"])
			var na: float = 0.16 + 0.06 * (0.5 + 0.5 * sin(_time * 1.4 + ph))
			var p: Vector2 = pts_px[i]
			draw_rect(Rect2(p - Vector2(sz * 0.5, sz * 0.5), Vector2(sz, sz)), Color(UITheme.COL_FOCUS, na), true)

		# Subtle bottom-right caption (zero cyber debug codes)
		var ui_font: Font = UITheme.get_font_regular()
		draw_string(
			ui_font,
			Vector2(vp.x - 320.0, vp.y - 16.0),
			"Sa bàn chiến thuật 3 lớp · Sẵn sàng triển khai",
			HORIZONTAL_ALIGNMENT_RIGHT,
			300.0,
			11,
			Color(UITheme.COL_TEXT_MUTED, 0.85)
		)
