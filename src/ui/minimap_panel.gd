class_name MinimapPanel
extends Control

# Live Tactical Pixel Minimap & Expanded Map Modal (UI v6.0 — Nordic Slate & Copper)
# Collapsed: single 1px slate border #384757, crisp flat 22x22 expand button, faint FoW grid.
# Expanded: modal copper frame, clear legend including canyon rock walls (#3A4B5C).

signal pan_requested(world_pos: Vector2)
signal expand_toggled(expanded: bool)
signal layout_changed

const REFRESH_INTERVAL_S: float = 0.20

const COL_FOG_UNEXPLORED := Color("#0C1015")
const COL_FOG_EXPLORED_TINT := Color("#171E26")
const COL_ROCK_WALL := Color("#3A4B5C")
const COL_WATER := Color("#2C5570")
const COL_LAVA := Color("#C9653B")
const COL_CORE := Color("#E8B878")
const COL_BUILDING := Color("#4E8E87")
const COL_ENEMY := Color("#C85E54")
const COL_DRONE := Color("#E8A88A")
const COL_ALLY_UNIT := Color("#7FB8D6")

const BIOME_COLORS: Dictionary = {
	"plains_forest": Color("#5B7369"),
	"rocky_hills": Color("#687480"),
	"desert_salt_flats": Color("#A9A99D"),
	"swamp_wetlands": Color("#476264"),
	"volcanic_belt": Color("#4D4648"),
	"polar_tundra": Color("#95A6B0"),
	"polar_ice_cap": Color("#DCE6EE"),
	"boreal_taiga": Color("#3D5E52"),
	"savanna_steppe": Color("#9A9565"),
	"tropical_jungle": Color("#36614A"),
	"coastal_shallows": Color("#3D7A94"),
	"deep_ocean": Color("#1E3C54"),
}

var world: SimWorld = null
var camera: GameCamera = null

var _expanded: bool = false
var _collapsed: bool = false
var _top_inset: float = 56.0
var _right_inset: float = 12.0
var _refresh_acc: float = 0.0
var _ui_built: bool = false

var _backdrop: ColorRect = null
var _center_wrap: CenterContainer = null
var _card: PanelContainer = null
var _accent_strip: ColorRect = null
var _hdr_row: HBoxContainer = null
var _title_lbl: Label = null
var _mode_toggle_btn: Button = null
var _toggle_btn: Button = null
var _floating_expand_btn: Button = null
var _floating_collapse_btn: Button = null
var _collapsed_pill_btn: Button = null
var _canvas: _MinimapCanvas = null
var _globe_preview: Control = null
var _globe_mode: bool = false
var _legend_row: HBoxContainer = null

var _map_image: Image = null
var _map_tex: ImageTexture = null
var _cached_size: Vector2i = Vector2i.ZERO
var _pixel_buf: PackedByteArray = PackedByteArray()
var _base_visible_buf: PackedByteArray = PackedByteArray()
var _base_explored_buf: PackedByteArray = PackedByteArray()
var _terrain_dirty: bool = true
var _map_dirty: bool = true
var _cached_world_id: int = 0
var _last_visible: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	UITheme.apply_theme(self)
	_ensure_built()
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_resized):
		vp.size_changed.connect(_on_viewport_resized)
	_apply_mode_layout(_get_vp_size())


func _process(delta: float) -> void:
	if not visible:
		_last_visible = false
		return
	if not _last_visible:
		_last_visible = true
		_map_dirty = true
	if world == null:
		return
	if _map_dirty:
		_refresh_acc = 0.0
		_rebuild_map_image()
	else:
		_refresh_acc += delta
		if _refresh_acc >= REFRESH_INTERVAL_S:
			_refresh_acc = 0.0
			_rebuild_map_image()
	if _canvas != null:
		_canvas.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if not _expanded or not visible:
		return
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo:
			var is_toggle_map: bool = kev.keycode == KEY_M or (InputMap.has_action("toggle_map") and kev.is_action_pressed("toggle_map"))
			if kev.keycode == KEY_ESCAPE or is_toggle_map:
				set_expanded(false)
				var vp: Viewport = get_viewport()
				if vp != null:
					vp.set_input_as_handled()


func set_world(p_world: SimWorld) -> void:
	world = p_world
	_cached_world_id = p_world.get_instance_id() if p_world != null else 0
	_terrain_dirty = true
	_map_dirty = true
	_ensure_built()
	_refresh_acc = 0.0
	if world != null:
		if _globe_preview != null and is_instance_valid(_globe_preview) and _globe_preview.has_method("set_preview_world"):
			_globe_preview.call("set_preview_world", world)
	if visible and world != null:
		_rebuild_map_image()


func set_camera(p_camera: GameCamera) -> void:
	camera = p_camera
	if _canvas != null:
		_canvas.camera = p_camera
		_canvas.queue_redraw()


func toggle_expanded() -> bool:
	set_expanded(not _expanded)
	return _expanded


func set_expanded(exp: bool) -> void:
	_ensure_built()
	if _expanded == exp:
		return
	_expanded = exp
	_apply_mode_layout(_get_vp_size())
	_map_dirty = true
	if world != null:
		if _globe_preview != null and is_instance_valid(_globe_preview) and _globe_preview.has_method("set_preview_world"):
			_globe_preview.call("set_preview_world", world)
	if visible and world != null:
		_rebuild_map_image()
	expand_toggled.emit(_expanded)


func is_expanded() -> bool:
	return _expanded


func set_collapsed(c: bool) -> void:
	_ensure_built()
	if _collapsed == c:
		return
	_collapsed = c
	if _collapsed and _expanded:
		_expanded = false
	_apply_mode_layout(_get_vp_size())
	layout_changed.emit()


func is_collapsed() -> bool:
	return _collapsed


func get_reserved_bottom() -> float:
	if not visible or _expanded:
		return _top_inset
	return offset_bottom


func get_reserved_width() -> float:
	if not visible or _expanded:
		return 0.0
	if _collapsed:
		return 40.0 + _right_inset + 6.0
	return absf(offset_right - offset_left) + _right_inset + 6.0


func set_right_inset(inset_px: float) -> void:
	_right_inset = maxf(0.0, inset_px)
	if not _expanded:
		_apply_mode_layout(_get_vp_size())


func set_top_inset(inset_px: float) -> void:
	_top_inset = maxf(0.0, inset_px)
	if not _expanded:
		_apply_mode_layout(_get_vp_size())


func update_layout_for_viewport(vp_size: Vector2) -> void:
	_ensure_built()
	_apply_mode_layout(vp_size)


func _on_viewport_resized() -> void:
	_apply_mode_layout(_get_vp_size())


func _get_vp_size() -> Vector2:
	var vp: Viewport = get_viewport()
	if vp != null:
		var r: Rect2 = vp.get_visible_rect()
		if r.size.x > 0.0 and r.size.y > 0.0:
			return r.size
	return Vector2(1920.0, 1080.0)


func _ensure_built() -> void:
	if _ui_built:
		return
	_ui_built = true

	_backdrop = ColorRect.new()
	_backdrop.name = "Backdrop"
	_backdrop.color = UITheme.COL_BG_BACKDROP_DIM
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.visible = false
	_backdrop.gui_input.connect(_on_backdrop_gui_input)
	add_child(_backdrop)

	_center_wrap = CenterContainer.new()
	_center_wrap.name = "LayoutWrap"
	_center_wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_center_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_center_wrap)

	_card = PanelContainer.new()
	_card.name = "MinimapCard"
	_card.add_theme_stylebox_override("panel", UITheme.Fx.make_glass_style(UITheme.COL_BG_PANEL, UITheme.COL_BORDER_TECH, 1, 3, 3, 4, 12, 4.0, 0.54))
	UITheme.Fx.attach_panel_sheen(_card, 0.08, true, false)
	_center_wrap.add_child(_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_card.add_child(vb)

	_accent_strip = ColorRect.new()
	_accent_strip.color = UITheme.COL_FOCUS
	_accent_strip.custom_minimum_size = Vector2(0, 2)
	_accent_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_accent_strip.visible = false
	vb.add_child(_accent_strip)

	# Header (visible only in Expanded modal mode)
	_hdr_row = HBoxContainer.new()
	_hdr_row.add_theme_constant_override("separation", 4)
	_hdr_row.visible = false
	vb.add_child(_hdr_row)

	_title_lbl = Label.new()
	_title_lbl.text = "BẢN ĐỒ CHIẾN THUẬT [M]"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.add_theme_font_size_override("font_size", 14)
	_title_lbl.add_theme_color_override("font_color", UITheme.COL_FOCUS_LIGHT)
	UITheme.apply_mono_font(_title_lbl)
	_hdr_row.add_child(_title_lbl)

	_mode_toggle_btn = Button.new()
	_mode_toggle_btn.text = "2D / 3D"
	_mode_toggle_btn.tooltip_text = "Chuyển đổi bản đồ phẳng 2D và địa cầu 3D"
	_mode_toggle_btn.custom_minimum_size = Vector2(58, 22)
	UITheme.style_button(_mode_toggle_btn, UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER, 11)
	_mode_toggle_btn.add_theme_stylebox_override("normal", UITheme.make_flat_style(UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER, 1, 6, 0))
	_mode_toggle_btn.add_theme_stylebox_override("hover", UITheme.make_flat_style(UITheme.COL_BG_HOVER, UITheme.COL_FOCUS, 1, 6, 0))
	_mode_toggle_btn.pressed.connect(_toggle_globe_mode)
	_hdr_row.add_child(_mode_toggle_btn)

	_toggle_btn = Button.new()
	_toggle_btn.text = "✕"
	_toggle_btn.tooltip_text = "Thu gọn Bản đồ [M]"
	_toggle_btn.custom_minimum_size = Vector2(24, 22)
	UITheme.style_button(_toggle_btn, UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER, 11)
	_toggle_btn.add_theme_stylebox_override("normal", UITheme.make_flat_style(UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER, 1, 0, 0))
	_toggle_btn.add_theme_stylebox_override("hover", UITheme.make_flat_style(UITheme.COL_BG_HOVER, UITheme.COL_FOCUS, 1, 0, 0))
	_toggle_btn.pressed.connect(func() -> void: toggle_expanded())
	_hdr_row.add_child(_toggle_btn)

	# Map Canvas directly inside vb (single border on _card — no nested double border!)
	_canvas = _MinimapCanvas.new()
	_canvas.name = "MapCanvas"
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.pan_callback = Callable(self, "_on_canvas_pan")
	vb.add_child(_canvas)

	_try_build_globe_preview(vb)
	if _mode_toggle_btn != null:
		_mode_toggle_btn.disabled = (_globe_preview == null)
		if _globe_preview == null:
			_mode_toggle_btn.tooltip_text = "Chế độ địa cầu 3D chưa khả dụng"

	_floating_expand_btn = Button.new()
	_floating_expand_btn.name = "FloatingExpandBtn"
	_floating_expand_btn.text = "⤢"
	_floating_expand_btn.tooltip_text = "Mở rộng Bản đồ [M]"
	_floating_expand_btn.custom_minimum_size = Vector2(22, 22)
	_floating_expand_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_floating_expand_btn.offset_left = -24.0
	_floating_expand_btn.offset_right = -2.0
	_floating_expand_btn.offset_top = 2.0
	_floating_expand_btn.offset_bottom = 24.0
	UITheme.style_button(_floating_expand_btn, Color(UITheme.COL_BG_PANEL, 0.88), UITheme.COL_BORDER, 11)
	_floating_expand_btn.add_theme_stylebox_override("normal", UITheme.make_flat_style(Color(UITheme.COL_BG_PANEL, 0.88), UITheme.COL_BORDER, 1, 0, 0))
	_floating_expand_btn.add_theme_stylebox_override("hover", UITheme.make_flat_style(UITheme.COL_BG_HOVER, UITheme.COL_FOCUS, 1, 0, 0))
	_floating_expand_btn.add_theme_stylebox_override("pressed", UITheme.make_flat_style(UITheme.COL_BG_ELEVATED, UITheme.COL_FOCUS, 1, 0, 0))
	_floating_expand_btn.pressed.connect(func() -> void: toggle_expanded())
	_canvas.add_child(_floating_expand_btn)

	_floating_collapse_btn = Button.new()
	_floating_collapse_btn.name = "FloatingCollapseBtn"
	_floating_collapse_btn.text = "−"
	_floating_collapse_btn.tooltip_text = "Thu gọn bản đồ nhỏ"
	_floating_collapse_btn.custom_minimum_size = Vector2(22, 22)
	_floating_collapse_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_floating_collapse_btn.offset_left = -48.0
	_floating_collapse_btn.offset_right = -26.0
	_floating_collapse_btn.offset_top = 2.0
	_floating_collapse_btn.offset_bottom = 24.0
	UITheme.style_button(_floating_collapse_btn, Color(UITheme.COL_BG_PANEL, 0.88), UITheme.COL_BORDER, 12)
	_floating_collapse_btn.add_theme_stylebox_override("normal", UITheme.make_flat_style(Color(UITheme.COL_BG_PANEL, 0.88), UITheme.COL_BORDER, 1, 0, 0))
	_floating_collapse_btn.add_theme_stylebox_override("hover", UITheme.make_flat_style(UITheme.COL_BG_HOVER, UITheme.COL_FOCUS, 1, 0, 0))
	_floating_collapse_btn.add_theme_stylebox_override("pressed", UITheme.make_flat_style(UITheme.COL_BG_ELEVATED, UITheme.COL_FOCUS, 1, 0, 0))
	_floating_collapse_btn.pressed.connect(func() -> void: set_collapsed(true))
	_canvas.add_child(_floating_collapse_btn)

	_collapsed_pill_btn = Button.new()
	_collapsed_pill_btn.name = "CollapsedMinimapPill"
	_collapsed_pill_btn.text = "🗺"
	_collapsed_pill_btn.tooltip_text = "Mở lại bản đồ nhỏ"
	_collapsed_pill_btn.custom_minimum_size = Vector2(40, 32)
	_collapsed_pill_btn.visible = false
	UITheme.style_button(_collapsed_pill_btn, UITheme.COL_BG_PANEL, UITheme.COL_BORDER, 14)
	_collapsed_pill_btn.add_theme_stylebox_override("normal", UITheme.make_flat_style(UITheme.COL_BG_PANEL, UITheme.COL_BORDER, 1, 0, 0))
	_collapsed_pill_btn.add_theme_stylebox_override("hover", UITheme.make_flat_style(UITheme.COL_BG_HOVER, UITheme.COL_FOCUS, 1, 0, 0))
	_collapsed_pill_btn.pressed.connect(func() -> void: set_collapsed(false))
	add_child(_collapsed_pill_btn)

	# Legend footer (shown in Expanded modal — plain hint without gray square)
	_legend_row = HBoxContainer.new()
	_legend_row.add_theme_constant_override("separation", 12)
	_legend_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_legend_row.visible = false
	vb.add_child(_legend_row)

	_add_legend_chip(_legend_row, COL_CORE, "C1 Core")
	_add_legend_chip(_legend_row, COL_BUILDING, "Công trình")
	_add_legend_chip(_legend_row, COL_ROCK_WALL, "Núi đá")
	_add_legend_chip(_legend_row, COL_DRONE, "Drone")
	_add_legend_chip(_legend_row, COL_ENEMY, "Địch")

	var hint_lbl := Label.new()
	hint_lbl.text = "· Click/Kéo để di chuyển Camera"
	hint_lbl.add_theme_font_size_override("font_size", 11)
	hint_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)
	_legend_row.add_child(hint_lbl)


func _add_legend_chip(parent: HBoxContainer, col: Color, text_val: String) -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 4)
	var sw := ColorRect.new()
	sw.color = col
	sw.custom_minimum_size = Vector2(10, 10)
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(sw)
	var lbl := Label.new()
	lbl.text = text_val
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_SECONDARY)
	hb.add_child(lbl)
	parent.add_child(hb)


func _apply_mode_layout(vp_size: Vector2) -> void:
	if not _ui_built:
		return
	var vp: Vector2 = vp_size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(1920.0, 1080.0)

	if _expanded:
		_collapsed = false
		set_anchors_preset(Control.PRESET_FULL_RECT)
		offset_left = 0.0
		offset_top = 0.0
		offset_right = 0.0
		offset_bottom = 0.0
		_backdrop.visible = true
		_center_wrap.visible = true
		_card.visible = true
		_legend_row.visible = true
		_hdr_row.visible = true
		_accent_strip.visible = true
		_floating_expand_btn.visible = false
		if _floating_collapse_btn != null:
			_floating_collapse_btn.visible = false
		if _collapsed_pill_btn != null:
			_collapsed_pill_btn.visible = false
		_title_lbl.text = "BẢN ĐỒ CHIẾN THUẬT [M]"
		_title_lbl.add_theme_font_size_override("font_size", 14)
		_title_lbl.add_theme_color_override("font_color", UITheme.COL_FOCUS_LIGHT)
		_toggle_btn.text = "✕"
		_accent_strip.color = UITheme.COL_FOCUS
		_card.add_theme_stylebox_override("panel", UITheme.make_elevated_panel_style(UITheme.COL_BG_PANEL, UITheme.COL_FOCUS, 1, 11, 9, 20))
		UITheme.Fx.attach_panel_sheen(_card, 0.08, true, true)
		UITheme.attach_cyber_brackets(_card, UITheme.COL_FOCUS, 0.0, 0.0, 0.0)

		var max_w: float = minf(900.0, vp.x - 80.0)
		var max_h: float = minf(560.0, vp.y - 120.0)
		var exp_h: float = maxf(180.0, minf(max_h, max_w / 1.5))
		var exp_w: float = exp_h * 1.5
		_canvas.custom_minimum_size = Vector2(exp_w, exp_h)
		if _globe_preview != null and is_instance_valid(_globe_preview):
			_globe_preview.custom_minimum_size = Vector2(exp_h, exp_h)
			_globe_preview.visible = _globe_mode
			_canvas.visible = not _globe_mode
		else:
			_globe_mode = false
			_canvas.visible = true
		var card_w: float = (exp_h if _globe_mode else exp_w) + 22.0
		_card.custom_minimum_size = Vector2(card_w, exp_h + 68.0)
	elif _collapsed:
		_backdrop.visible = false
		_center_wrap.visible = false
		_card.visible = false
		if _collapsed_pill_btn != null:
			_collapsed_pill_btn.visible = true
			_collapsed_pill_btn.position = Vector2.ZERO
			_collapsed_pill_btn.size = Vector2(40.0, 32.0)
		anchor_left = 1.0
		anchor_right = 1.0
		anchor_top = 0.0
		anchor_bottom = 0.0
		offset_right = -_right_inset
		offset_left = -_right_inset - 40.0
		offset_top = _top_inset
		offset_bottom = _top_inset + 32.0
	else:
		_backdrop.visible = false
		_center_wrap.visible = true
		_card.visible = true
		_legend_row.visible = false
		_hdr_row.visible = false
		_accent_strip.visible = false
		_floating_expand_btn.visible = true
		if _floating_collapse_btn != null:
			_floating_collapse_btn.visible = true
		if _collapsed_pill_btn != null:
			_collapsed_pill_btn.visible = false
		_globe_mode = false
		if _globe_preview != null and is_instance_valid(_globe_preview):
			_globe_preview.visible = false
		_canvas.visible = true
		_card.add_theme_stylebox_override("panel", UITheme.Fx.make_glass_style(UITheme.COL_BG_PANEL, UITheme.COL_BORDER_TECH, 1, 3, 3, 4, 12, 4.0, 0.54))
		UITheme.Fx.attach_panel_sheen(_card, 0.08, true, false)
		UITheme.attach_cyber_brackets(_card, UITheme.COL_BORDER, 0.0, 0.0, 0.0)

		var map_w_c: float = 168.0 if vp.x <= 1360.0 else 192.0
		var map_h_c: float = 112.0 if vp.x <= 1360.0 else 128.0
		var corner_w: float = map_w_c + 6.0
		var corner_h: float = map_h_c + 6.0

		anchor_left = 1.0
		anchor_right = 1.0
		anchor_top = 0.0
		anchor_bottom = 0.0
		offset_right = -_right_inset
		offset_left = -_right_inset - corner_w
		offset_top = _top_inset
		offset_bottom = _top_inset + corner_h

		_card.custom_minimum_size = Vector2(corner_w, corner_h)
		_canvas.custom_minimum_size = Vector2(map_w_c, map_h_c)


func _on_backdrop_gui_input(event: InputEvent) -> void:
	if not _expanded:
		return
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			set_expanded(false)


func _try_build_globe_preview(parent: VBoxContainer) -> void:
	const GLOBE_PATH: String = "res://src/render/planet_globe_preview.gd"
	if not ResourceLoader.exists(GLOBE_PATH):
		return
	var g_script: Script = ResourceLoader.load(GLOBE_PATH) as Script
	if g_script == null:
		return
	var g_inst: Variant = g_script.new()
	if not (g_inst is Control):
		return
	_globe_preview = g_inst as Control
	_globe_preview.name = "PlanetGlobePreview"
	_globe_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_globe_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_globe_preview.visible = false
	parent.add_child(_globe_preview)
	if world != null and _globe_preview.has_method("set_preview_world"):
		_globe_preview.call("set_preview_world", world)


func _toggle_globe_mode() -> void:
	if _globe_preview == null or not is_instance_valid(_globe_preview):
		_globe_mode = false
		return
	_globe_mode = not _globe_mode
	_globe_preview.visible = _globe_mode
	_canvas.visible = not _globe_mode
	if _globe_mode and world != null and _globe_preview.has_method("set_preview_world"):
		_globe_preview.call("set_preview_world", world)
	if _expanded:
		_apply_mode_layout(_get_vp_size())
	if _mode_toggle_btn != null:
		_mode_toggle_btn.text = "3D ✓" if _globe_mode else "2D / 3D"


func _on_canvas_pan(world_pos: Vector2) -> void:
	pan_requested.emit(world_pos)
	if camera != null and is_instance_valid(camera):
		camera.focus_world_pos(world_pos, true)


func _rebuild_terrain_cache(w: int, h: int) -> void:
	var byte_count: int = w * h * 4
	if _base_visible_buf.size() != byte_count:
		_base_visible_buf.resize(byte_count)
	if _base_explored_buf.size() != byte_count:
		_base_explored_buf.resize(byte_count)

	var default_biome_col := Color("#5B7369")
	for y: int in range(h):
		var row_off: int = y * w
		for x: int in range(w):
			var off: int = (row_off + x) * 4
			var t := Vector2i(x, y)
			var is_rock: bool = world.grid.is_rock_wall_tile(t)
			var col: Color
			if is_rock:
				col = COL_ROCK_WALL
			elif world.grid.is_water_tile(t):
				col = COL_WATER
			elif world.grid.is_lava_tile(t):
				col = COL_LAVA
			else:
				var bid: String = world.grid.get_biome_id(t)
				col = BIOME_COLORS.get(bid, default_biome_col) as Color
				var dep: String = world.grid.get_deposit(t)
				if not dep.is_empty():
					col = col.lightened(0.14)

			_base_visible_buf[off] = col.r8
			_base_visible_buf[off + 1] = col.g8
			_base_visible_buf[off + 2] = col.b8
			_base_visible_buf[off + 3] = col.a8

			var exp_col: Color = col.lerp(COL_FOG_EXPLORED_TINT, 0.48 if is_rock else 0.58)
			_base_explored_buf[off] = exp_col.r8
			_base_explored_buf[off + 1] = exp_col.g8
			_base_explored_buf[off + 2] = exp_col.b8
			_base_explored_buf[off + 3] = exp_col.a8

	_terrain_dirty = false


func _rebuild_map_image() -> void:
	if not visible or world == null or world.grid == null or _canvas == null:
		return
	var w: int = world.grid.width
	var h: int = world.grid.height
	if w <= 0 or h <= 0:
		return

	var byte_count: int = w * h * 4
	var size_changed: bool = _map_image == null or _cached_size != Vector2i(w, h)
	if size_changed:
		_cached_size = Vector2i(w, h)
		_pixel_buf.resize(byte_count)
		_terrain_dirty = true

	var cur_world_id: int = world.get_instance_id()
	if cur_world_id != _cached_world_id:
		_cached_world_id = cur_world_id
		_terrain_dirty = true

	if _terrain_dirty:
		_rebuild_terrain_cache(w, h)

	var fog_grid: PackedByteArray = world.get_fog_grid()
	var total_tiles: int = w * h
	var has_fog: bool = (not world.sandbox_mode) and (fog_grid.size() == total_tiles)

	# 1. Base Biome + Terrain + Fog pass (sequential RGBA8 buffer write)
	if has_fog:
		var fog_r: int = COL_FOG_UNEXPLORED.r8
		var fog_g: int = COL_FOG_UNEXPLORED.g8
		var fog_b: int = COL_FOG_UNEXPLORED.b8
		var fog_a: int = COL_FOG_UNEXPLORED.a8
		var off: int = 0
		for idx: int in range(total_tiles):
			var fog_state: int = int(fog_grid[idx])
			if fog_state == SimWorld.FogState.UNEXPLORED:
				_pixel_buf[off] = fog_r
				_pixel_buf[off + 1] = fog_g
				_pixel_buf[off + 2] = fog_b
				_pixel_buf[off + 3] = fog_a
			elif fog_state == SimWorld.FogState.EXPLORED:
				_pixel_buf[off] = _base_explored_buf[off]
				_pixel_buf[off + 1] = _base_explored_buf[off + 1]
				_pixel_buf[off + 2] = _base_explored_buf[off + 2]
				_pixel_buf[off + 3] = _base_explored_buf[off + 3]
			else:
				_pixel_buf[off] = _base_visible_buf[off]
				_pixel_buf[off + 1] = _base_visible_buf[off + 1]
				_pixel_buf[off + 2] = _base_visible_buf[off + 2]
				_pixel_buf[off + 3] = _base_visible_buf[off + 3]
			off += 4
	else:
		_pixel_buf = _base_visible_buf.duplicate()

	# Precompute overlay RGBA8 channels
	var core_r: int = COL_CORE.r8
	var core_g: int = COL_CORE.g8
	var core_b: int = COL_CORE.b8
	var core_a: int = COL_CORE.a8
	var core_exp: Color = COL_CORE.lerp(COL_FOG_EXPLORED_TINT, 0.45)
	var core_er: int = core_exp.r8
	var core_eg: int = core_exp.g8
	var core_eb: int = core_exp.b8
	var core_ea: int = core_exp.a8

	var bld_r: int = COL_BUILDING.r8
	var bld_g: int = COL_BUILDING.g8
	var bld_b: int = COL_BUILDING.b8
	var bld_a: int = COL_BUILDING.a8
	var bld_exp: Color = COL_BUILDING.lerp(COL_FOG_EXPLORED_TINT, 0.45)
	var bld_er: int = bld_exp.r8
	var bld_eg: int = bld_exp.g8
	var bld_eb: int = bld_exp.b8
	var bld_ea: int = bld_exp.a8

	# 2. Player Buildings
	for ent_var: Variant in world.entities.values():
		var ent: Dictionary = ent_var as Dictionary
		var is_core: bool = str(ent.get("building_id", "")) == "C1"
		var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
		var bsize: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
		for dy: int in range(bsize.y):
			var ty: int = origin.y + dy
			if ty < 0 or ty >= h:
				continue
			var row_off: int = ty * w
			for dx: int in range(bsize.x):
				var tx: int = origin.x + dx
				if tx < 0 or tx >= w:
					continue
				var tidx: int = row_off + tx
				var fog_s: int = int(fog_grid[tidx]) if has_fog else SimWorld.FogState.VISIBLE
				if fog_s != SimWorld.FogState.UNEXPLORED:
					var po: int = tidx * 4
					if fog_s == SimWorld.FogState.VISIBLE:
						_pixel_buf[po] = core_r if is_core else bld_r
						_pixel_buf[po + 1] = core_g if is_core else bld_g
						_pixel_buf[po + 2] = core_b if is_core else bld_b
						_pixel_buf[po + 3] = core_a if is_core else bld_a
					else:
						_pixel_buf[po] = core_er if is_core else bld_er
						_pixel_buf[po + 1] = core_eg if is_core else bld_eg
						_pixel_buf[po + 2] = core_eb if is_core else bld_eb
						_pixel_buf[po + 3] = core_ea if is_core else bld_ea

	# 3. Friendly Units + Visible Enemies + PlayerDrone
	if world.combat_system != null:
		if world.combat_system.has_method("get_units_snapshot"):
			var units_var: Variant = world.combat_system.call("get_units_snapshot")
			if units_var is Array:
				var ally_r: int = COL_ALLY_UNIT.r8
				var ally_g: int = COL_ALLY_UNIT.g8
				var ally_b: int = COL_ALLY_UNIT.b8
				var ally_a: int = COL_ALLY_UNIT.a8
				for u_var: Variant in units_var as Array:
					var u: Dictionary = u_var as Dictionary
					var upos: Vector2 = u.get("position", Vector2.ZERO) as Vector2
					var utx: int = clampi(int(floor(upos.x / SimWorld.TILE_SIZE)), 0, w - 1)
					var uty: int = clampi(int(floor(upos.y / SimWorld.TILE_SIZE)), 0, h - 1)
					var uo: int = (uty * w + utx) * 4
					_pixel_buf[uo] = ally_r
					_pixel_buf[uo + 1] = ally_g
					_pixel_buf[uo + 2] = ally_b
					_pixel_buf[uo + 3] = ally_a

		if world.combat_system.has_method("get_enemies_snapshot"):
			var enemies_var: Variant = world.combat_system.call("get_enemies_snapshot")
			if enemies_var is Array:
				var en_r: int = COL_ENEMY.r8
				var en_g: int = COL_ENEMY.g8
				var en_b: int = COL_ENEMY.b8
				var en_a: int = COL_ENEMY.a8
				for e_var: Variant in enemies_var as Array:
					var e: Dictionary = e_var as Dictionary
					var epos: Vector2 = e.get("position", Vector2.ZERO) as Vector2
					var etx: int = int(floor(epos.x / SimWorld.TILE_SIZE))
					var ety: int = int(floor(epos.y / SimWorld.TILE_SIZE))
					if etx < 0 or ety < 0 or etx >= w or ety >= h:
						continue
					var eidx: int = ety * w + etx
					var efog: int = int(fog_grid[eidx]) if has_fog else SimWorld.FogState.VISIBLE
					if efog == SimWorld.FogState.VISIBLE:
						var eo: int = eidx * 4
						_pixel_buf[eo] = en_r
						_pixel_buf[eo + 1] = en_g
						_pixel_buf[eo + 2] = en_b
						_pixel_buf[eo + 3] = en_a

	if world.drone != null and world.drone.alive:
		var dtile: Vector2i = world.drone.get_tile()
		if dtile.x >= 0 and dtile.y >= 0 and dtile.x < w and dtile.y < h:
			var doff: int = (dtile.y * w + dtile.x) * 4
			_pixel_buf[doff] = COL_DRONE.r8
			_pixel_buf[doff + 1] = COL_DRONE.g8
			_pixel_buf[doff + 2] = COL_DRONE.b8
			_pixel_buf[doff + 3] = COL_DRONE.a8

	if size_changed:
		_map_image = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, _pixel_buf)
		_map_tex = ImageTexture.create_from_image(_map_image)
	else:
		_map_image.set_data(w, h, false, Image.FORMAT_RGBA8, _pixel_buf)
		_map_tex.update(_map_image)

	_map_dirty = false
	_canvas.map_tex = _map_tex
	_canvas.world = world
	_canvas.camera = camera
	_canvas.queue_redraw()


class _MinimapCanvas extends Control:
	var map_tex: ImageTexture = null
	var world: SimWorld = null
	var camera: GameCamera = null
	var pan_callback: Callable = Callable()
	var _dragging: bool = false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_CROSS
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		clip_contents = true

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_dragging = true
					_emit_pan_at(mb.position)
					accept_event()
				else:
					_dragging = false
		elif event is InputEventMouseMotion:
			if _dragging:
				var mm: InputEventMouseMotion = event as InputEventMouseMotion
				_emit_pan_at(mm.position)
				accept_event()

	func _emit_pan_at(local_pos: Vector2) -> void:
		if world == null or world.grid == null or size.x <= 1.0 or size.y <= 1.0:
			return
		var nx: float = clampf(local_pos.x / size.x, 0.0, 1.0)
		var ny: float = clampf(local_pos.y / size.y, 0.0, 1.0)
		var wpos := Vector2(
			nx * float(world.grid.width) * SimWorld.TILE_SIZE,
			ny * float(world.grid.height) * SimWorld.TILE_SIZE
		)
		if pan_callback.is_valid():
			pan_callback.call(wpos)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), UITheme.COL_BG_SLOT, true)
		if map_tex != null:
			draw_texture_rect(map_tex, Rect2(Vector2.ZERO, size), false)

		# Subtle cartographic grid over map (helps read UNEXPLORED FoW region)
		var step: float = maxf(24.0, minf(size.x, size.y) * 0.25)
		var g_col := Color(UITheme.COL_BORDER_TECH, 0.20)
		var gx: float = step
		while gx < size.x:
			draw_line(Vector2(gx, 0.0), Vector2(gx, size.y), g_col, 1.0)
			gx += step
		var gy: float = step
		while gy < size.y:
			draw_line(Vector2(0.0, gy), Vector2(size.x, gy), g_col, 1.0)
			gy += step

		if world == null or world.grid == null or size.x <= 1.0 or size.y <= 1.0:
			return

		var map_px := Vector2(
			maxf(1.0, float(world.grid.width) * SimWorld.TILE_SIZE),
			maxf(1.0, float(world.grid.height) * SimWorld.TILE_SIZE)
		)

		# Crisp PlayerDrone marker
		if world.drone != null and world.drone.alive:
			var d_norm: Vector2 = world.drone.position / map_px
			var d_pt := Vector2(clampf(d_norm.x, 0.0, 1.0) * size.x, clampf(d_norm.y, 0.0, 1.0) * size.y)
			draw_rect(Rect2(d_pt - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), UITheme.COL_FOCUS_LIGHT, true)

		# Wave radar ping indicator & living enemy_portal markers
		if world.combat_system != null:
			var has_radar: bool = false
			var has_active_wave_enemy: bool = false
			var enemies_arr: Array = []
			if world.combat_system.has_method("get_enemies_snapshot"):
				var en_var: Variant = world.combat_system.call("get_enemies_snapshot")
				if en_var is Array:
					enemies_arr = en_var as Array
					for e_item: Variant in enemies_arr:
						var e: Dictionary = e_item as Dictionary
						if str(e.get("enemy_id", "")) != "enemy_portal" and float(e.get("hp", 0.0)) > 0.0:
							has_active_wave_enemy = true
							break

			var dir_v: Variant = Vector2i.ZERO
			if world.combat_system.has_method("get_combat_snapshot"):
				var snap_var: Variant = world.combat_system.call("get_combat_snapshot")
				if snap_var is Dictionary:
					var snap: Dictionary = snap_var as Dictionary
					has_radar = bool(snap.get("has_radar", false))
					dir_v = snap.get("next_wave_direction", Vector2i.ZERO)
					if (has_radar or has_active_wave_enemy) and dir_v is Vector2i and (dir_v as Vector2i) != Vector2i.ZERO:
						var dv: Vector2 = Vector2(dir_v as Vector2i).normalized()
						var ping_pt: Vector2 = size * 0.5 + dv * (minf(size.x, size.y) * 0.45)
						draw_circle(ping_pt, 3.5, UITheme.COL_ERR_ICON)

			if not enemies_arr.is_empty():
				var fog_g: PackedByteArray = world.get_fog_grid()
				var gw: int = world.grid.width
				var gh: int = world.grid.height
				var has_fog_g: bool = (not world.sandbox_mode) and (fog_g.size() == gw * gh)
				var crimson := Color("#E03E36")
				var radar_ring := Color("#B85A52", 0.78)
				for e_item: Variant in enemies_arr:
					var e: Dictionary = e_item as Dictionary
					if str(e.get("enemy_id", "")) != "enemy_portal" or float(e.get("hp", 0.0)) <= 0.0:
						continue
					var epos: Vector2 = e.get("position", Vector2.ZERO) as Vector2
					var etx: int = clampi(int(floor(epos.x / SimWorld.TILE_SIZE)), 0, gw - 1)
					var ety: int = clampi(int(floor(epos.y / SimWorld.TILE_SIZE)), 0, gh - 1)
					var efog: int = int(fog_g[ety * gw + etx]) if has_fog_g else SimWorld.FogState.VISIBLE
					if efog == SimWorld.FogState.VISIBLE or has_radar:
						var p_pt := Vector2(
							clampf(epos.x / map_px.x, 0.0, 1.0) * size.x,
							clampf(epos.y / map_px.y, 0.0, 1.0) * size.y
						)
						if efog == SimWorld.FogState.VISIBLE:
							draw_arc(p_pt, 4.5, 0.0, TAU, 16, crimson, 1.5)
							draw_circle(p_pt, 2.0, Color("#FF8A80"))
						else:
							draw_arc(p_pt, 4.5, 0.0, TAU, 16, radar_ring, 1.2)

		# Camera viewport rectangle (burnished brass 1px)
		if camera != null and is_instance_valid(camera):
			var vrect: Rect2 = camera.get_visible_world_rect(0.0)
			var rx: float = clampf(vrect.position.x / map_px.x, 0.0, 1.0) * size.x
			var ry: float = clampf(vrect.position.y / map_px.y, 0.0, 1.0) * size.y
			var rw: float = clampf(vrect.size.x / map_px.x, 0.02, 1.0) * size.x
			var rh: float = clampf(vrect.size.y / map_px.y, 0.02, 1.0) * size.y
			var clamped_rect := Rect2(rx, ry, rw, rh).intersection(Rect2(Vector2.ZERO, size))
			if clamped_rect.size.x > 1.0 and clamped_rect.size.y > 1.0:
				draw_rect(clamped_rect, UITheme.COL_FOCUS, false, 1.0)

		# Subtle diagonal radar glass specular glint (<= 0.04 alpha, 100% map readable)
		if size.x >= 40.0 and size.y >= 30.0:
			var glint_pts := PackedVector2Array([
				Vector2(size.x * 0.08, 0.0),
				Vector2(size.x * 0.24, 0.0),
				Vector2(size.x * 0.06, size.y),
				Vector2(0.0, size.y),
			])
			draw_colored_polygon(glint_pts, Color(0.88, 0.94, 1.0, 0.032))
			draw_line(Vector2(0.0, 0.5), Vector2(size.x, 0.5), Color(0.88, 0.94, 1.0, 0.14), 1.0)
