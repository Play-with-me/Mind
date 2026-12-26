class_name UITheme
extends RefCounted

# Shared Pixel Art UI Theme & Palette Constants (DESIGN.md v1.1 §2.1, §2.2)
# Crisp 0px corners, Nearest-Neighbor textures, WCAG AA/AAA contrast, zero overflow.

const COL_BG_BACKDROP := Color("#0B0F14")
const COL_BG_BACKDROP_DIM := Color(0.043, 0.059, 0.078, 0.88)
const COL_BG_PANEL := Color(0.071, 0.094, 0.129, 0.94) # #121821
const COL_BG_ELEVATED := Color("#1A2330")
const COL_BG_SLOT := Color("#0E141C")
const COL_BORDER := Color("#2A3647")
const COL_FOCUS := Color("#56CCF2")
const COL_TEXT_PRIMARY := Color("#F1F5F9")
const COL_TEXT_SECONDARY := Color("#A8B6C8")
const COL_TEXT_MUTED := Color("#8294AA")
const COL_OK := Color("#2ED573")
const COL_WARN := Color("#F5B73B")
const COL_ERR := Color("#FF6B6B")
const COL_ERR_ICON := Color("#FF5252")
const COL_POWER := Color("#FFE047")
const COL_FLUID := Color("#38BDF8")

const COL_TIER_0 := Color("#A8B6C8")
const COL_TIER_1 := Color("#E5A93C")
const COL_TIER_2 := Color("#38BDF8")
const COL_TIER_3 := Color("#C084FC")

const FONT_REGULAR_PATH := "res://assets/fonts/BeVietnamPro-Regular.ttf"
const FONT_SEMIBOLD_PATH := "res://assets/fonts/BeVietnamPro-SemiBold.ttf"
const FONT_BOLD_PATH := "res://assets/fonts/BeVietnamPro-Bold.ttf"
const FONT_MONO_PATH := "res://assets/fonts/JetBrainsMono-Medium.ttf"

static var _icon_cache: Dictionary = {}
static var _missing_icons: Dictionary = {}
static var _font_cache: Dictionary = {}
static var _symbol_fallback: Font = null
static var _shared_theme: Theme = null
static var _cb_unchecked_icon: Texture2D = null
static var _cb_checked_icon: Texture2D = null


static func _get_symbol_fallback() -> Font:
	if _symbol_fallback == null:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(["Segoe UI Symbol", "Segoe UI Emoji", "Segoe UI", "Noto Sans Symbols", "Arial"])
		sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_symbol_fallback = sf
	return _symbol_fallback


static func _load_font_cached(cache_key: String, path: String, fallback_names: PackedStringArray, weight: int) -> Font:
	if _font_cache.has(cache_key):
		return _font_cache[cache_key] as Font
	var loaded: Font = null
	if not path.is_empty():
		if ResourceLoader.exists(path):
			var res: Resource = ResourceLoader.load(path)
			if res is Font:
				loaded = res as Font
		if loaded == null and FileAccess.file_exists(path):
			var ff := FontFile.new()
			if ff.load_dynamic_font(path) == OK:
				loaded = ff
		if loaded is FontFile:
			var ffile: FontFile = loaded as FontFile
			if ffile.fallbacks.is_empty():
				ffile.fallbacks = [_get_symbol_fallback()]
	if loaded == null:
		var sf := SystemFont.new()
		sf.font_names = fallback_names
		sf.font_weight = weight
		sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		sf.fallbacks = [_get_symbol_fallback()]
		loaded = sf
	_font_cache[cache_key] = loaded
	return loaded


static func get_font_regular() -> Font:
	return _load_font_cached(
		"regular",
		FONT_REGULAR_PATH,
		PackedStringArray(["Be Vietnam Pro", "Inter", "Segoe UI", "Arial"]),
		400
	)


static func get_font_semibold() -> Font:
	return _load_font_cached(
		"semibold",
		FONT_SEMIBOLD_PATH,
		PackedStringArray(["Be Vietnam Pro", "Inter", "Segoe UI", "Arial"]),
		600
	)


static func get_font_bold() -> Font:
	return _load_font_cached(
		"bold",
		FONT_BOLD_PATH,
		PackedStringArray(["Be Vietnam Pro", "Inter", "Segoe UI", "Arial"]),
		700
	)


static func get_font_mono() -> Font:
	return _load_font_cached(
		"mono",
		FONT_MONO_PATH,
		PackedStringArray(["JetBrains Mono", "Cascadia Mono", "Consolas", "monospace"]),
		500
	)


static func apply_mono_font(ctrl: Control) -> void:
	if ctrl == null:
		return
	var mono: Font = get_font_mono()
	ctrl.add_theme_font_override("font", mono)
	if ctrl is RichTextLabel:
		ctrl.add_theme_font_override("normal_font", mono)
		ctrl.add_theme_font_override("mono_font", mono)


static func make_panel_style(
	bg: Color = COL_BG_PANEL,
	border: Color = COL_BORDER,
	bw: int = 1,
	pad_h: int = 10,
	pad_v: int = 8
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_blend = false
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(0)
	sb.anti_aliasing = false
	if bw > 0 and bg.a > 0.10 and bg != COL_BG_SLOT:
		sb.shadow_color = Color(0.02, 0.03, 0.05, 0.45)
		sb.shadow_size = 2
		sb.shadow_offset = Vector2(0, 2)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func make_button_style(
	bg: Color = COL_BG_ELEVATED,
	border: Color = COL_BORDER,
	bw: int = 1,
	pad_h: int = 10,
	pad_v: int = 5
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_blend = false
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(0)
	sb.anti_aliasing = false
	if bw > 0 and bg.a > 0.10:
		sb.shadow_color = Color(0.02, 0.03, 0.05, 0.55)
		sb.shadow_size = 1
		sb.shadow_offset = Vector2(0, 1)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func make_slot_style(selected: bool, affordable: bool = true) -> StyleBoxFlat:
	if selected:
		var sel_border: Color = COL_FOCUS if affordable else COL_ERR
		return make_panel_style(COL_BG_ELEVATED, sel_border, 2, 6, 6)
	var border_col: Color = COL_BORDER if affordable else Color(COL_ERR, 0.55)
	return make_panel_style(COL_BG_SLOT, border_col, 1, 6, 6)


static func style_button(
	btn: Button,
	bg: Color = COL_BG_ELEVATED,
	border: Color = COL_BORDER,
	font_size: int = 12
) -> void:
	if btn == null:
		return
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", maxi(11, font_size))
	btn.add_theme_color_override("font_color", COL_TEXT_PRIMARY)
	btn.add_theme_color_override("font_hover_color", Color("#FFFFFF"))
	btn.add_theme_color_override("font_pressed_color", COL_FOCUS)
	btn.add_theme_color_override("font_disabled_color", COL_TEXT_MUTED)
	btn.add_theme_stylebox_override("normal", make_button_style(bg, border, 1))
	btn.add_theme_stylebox_override("hover", make_button_style(bg.lightened(0.10), COL_FOCUS, 1))
	btn.add_theme_stylebox_override("pressed", make_button_style(bg.darkened(0.15), COL_FOCUS, 2))
	btn.add_theme_stylebox_override("disabled", make_button_style(COL_BG_SLOT, Color(COL_BORDER, 0.5), 1))
	btn.add_theme_stylebox_override("focus", make_button_style(bg, COL_FOCUS, 2))


static func apply_theme(root: Control) -> void:
	if root == null:
		return
	if _shared_theme == null:
		_shared_theme = _build_pixel_theme()
	root.theme = _shared_theme
	root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


static func get_compact_scale(viewport_size: Vector2) -> float:
	if viewport_size.x <= 1360.0 or viewport_size.y <= 760.0:
		return 0.86
	if viewport_size.x >= 2400.0:
		return 1.05
	return 1.0


static func get_tier_color(tier: int) -> Color:
	match tier:
		0:
			return COL_TIER_0
		1:
			return COL_TIER_1
		2:
			return COL_TIER_2
		_:
			return COL_TIER_3


static func load_icon(path: String) -> Texture2D:
	if path.is_empty():
		return null
	var full_path: String = path if path.begins_with("res://") else "res://" + path
	if _icon_cache.has(full_path):
		return _icon_cache[full_path] as Texture2D
	if _missing_icons.has(full_path):
		return null
	var abs_path: String = ProjectSettings.globalize_path(full_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			var img_tex: Texture2D = ImageTexture.create_from_image(img)
			_icon_cache[full_path] = img_tex
			return img_tex
	if ResourceLoader.exists(full_path):
		var res: Resource = ResourceLoader.load(full_path)
		if res is Texture2D:
			var tex: Texture2D = res as Texture2D
			_icon_cache[full_path] = tex
			return tex
	_missing_icons[full_path] = true
	return null


static func _build_pixel_theme() -> Theme:
	var t := Theme.new()
	t.default_font = get_font_regular()
	t.default_font_size = 13

	# Panel & PanelContainer
	var panel_sb: StyleBoxFlat = make_panel_style(COL_BG_PANEL, COL_BORDER, 1, 10, 8)
	t.set_stylebox("panel", "PanelContainer", panel_sb)
	t.set_stylebox("panel", "Panel", make_panel_style(COL_BG_PANEL, COL_BORDER, 1, 0, 0))

	# Button
	t.set_font_size("font_size", "Button", 12)
	t.set_color("font_color", "Button", COL_TEXT_PRIMARY)
	t.set_color("font_hover_color", "Button", Color("#FFFFFF"))
	t.set_color("font_pressed_color", "Button", COL_FOCUS)
	t.set_color("font_disabled_color", "Button", COL_TEXT_MUTED)
	t.set_stylebox("normal", "Button", make_button_style(COL_BG_ELEVATED, COL_BORDER, 1))
	t.set_stylebox("hover", "Button", make_button_style(COL_BG_ELEVATED.lightened(0.10), COL_FOCUS, 1))
	t.set_stylebox("pressed", "Button", make_button_style(COL_BG_ELEVATED.darkened(0.15), COL_FOCUS, 2))
	t.set_stylebox("disabled", "Button", make_button_style(COL_BG_SLOT, Color(COL_BORDER, 0.5), 1))
	t.set_stylebox("focus", "Button", make_button_style(COL_BG_ELEVATED, COL_FOCUS, 2))

	# Label & RichTextLabel
	t.set_color("font_color", "Label", COL_TEXT_PRIMARY)
	t.set_font_size("font_size", "Label", 13)
	t.set_color("default_color", "RichTextLabel", COL_TEXT_PRIMARY)
	t.set_font_size("normal_font_size", "RichTextLabel", 13)

	# LineEdit
	t.set_color("font_color", "LineEdit", COL_TEXT_PRIMARY)
	t.set_color("font_placeholder_color", "LineEdit", COL_TEXT_MUTED)
	t.set_color("caret_color", "LineEdit", COL_FOCUS)
	t.set_color("selection_color", "LineEdit", Color(COL_FOCUS, 0.30))
	t.set_font_size("font_size", "LineEdit", 13)
	t.set_stylebox("normal", "LineEdit", make_panel_style(COL_BG_SLOT, COL_BORDER, 1, 8, 5))
	t.set_stylebox("focus", "LineEdit", make_panel_style(COL_BG_SLOT, COL_FOCUS, 2, 8, 5))
	t.set_stylebox("read_only", "LineEdit", make_panel_style(COL_BG_SLOT, Color(COL_BORDER, 0.5), 1, 8, 5))

	# CheckBox / CheckButton
	t.set_color("font_color", "CheckBox", COL_TEXT_PRIMARY)
	t.set_color("font_hover_color", "CheckBox", Color("#FFFFFF"))
	t.set_color("font_pressed_color", "CheckBox", COL_FOCUS)
	t.set_color("font_hover_pressed_color", "CheckBox", COL_FOCUS)
	t.set_font_size("font_size", "CheckBox", 13)
	t.set_constant("h_separation", "CheckBox", 8)
	t.set_stylebox("normal", "CheckBox", make_button_style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 4, 2))
	t.set_stylebox("hover", "CheckBox", make_button_style(Color(COL_BG_ELEVATED, 0.5), COL_BORDER, 1, 4, 2))
	t.set_stylebox("pressed", "CheckBox", make_button_style(Color(COL_BG_ELEVATED, 0.7), COL_FOCUS, 1, 4, 2))
	t.set_stylebox("hover_pressed", "CheckBox", make_button_style(Color(COL_BG_ELEVATED, 0.7), COL_FOCUS, 1, 4, 2))
	var cb_unchecked: Texture2D = _get_checkbox_icon(false)
	var cb_checked: Texture2D = _get_checkbox_icon(true)
	t.set_icon("unchecked", "CheckBox", cb_unchecked)
	t.set_icon("checked", "CheckBox", cb_checked)
	t.set_icon("unchecked_disabled", "CheckBox", cb_unchecked)
	t.set_icon("checked_disabled", "CheckBox", cb_checked)

	# HSlider
	var slider_bg := make_panel_style(COL_BG_SLOT, COL_BORDER, 1, 0, 0)
	slider_bg.content_margin_top = 4
	slider_bg.content_margin_bottom = 4
	var slider_fill := make_panel_style(COL_FOCUS, COL_FOCUS, 0, 0, 0)
	slider_fill.content_margin_top = 4
	slider_fill.content_margin_bottom = 4
	t.set_stylebox("slider", "HSlider", slider_bg)
	t.set_stylebox("grabber_area", "HSlider", slider_fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", make_panel_style(COL_FLUID, COL_FLUID, 0, 0, 0))

	# Scrollbars (VScrollBar / HScrollBar)
	var scroll_track := make_panel_style(COL_BG_SLOT, COL_BORDER, 1, 4, 4)
	var grabber_norm := make_panel_style(Color("#38495E"), COL_TEXT_MUTED, 1, 4, 4)
	var grabber_hov := make_panel_style(COL_TEXT_MUTED, COL_FOCUS, 1, 4, 4)
	var grabber_prs := make_panel_style(COL_FOCUS, COL_FOCUS, 1, 4, 4)
	for sb_type: String in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", sb_type, scroll_track)
		t.set_stylebox("scroll_focus", sb_type, scroll_track)
		t.set_stylebox("grabber", sb_type, grabber_norm)
		t.set_stylebox("grabber_highlight", sb_type, grabber_hov)
		t.set_stylebox("grabber_pressed", sb_type, grabber_prs)

	# TooltipPanel & TooltipLabel
	t.set_stylebox("panel", "TooltipPanel", make_panel_style(COL_BG_ELEVATED, COL_FOCUS, 1, 8, 6))
	t.set_color("font_color", "TooltipLabel", COL_TEXT_PRIMARY)
	t.set_font_size("font_size", "TooltipLabel", 12)

	# TabBar & TabContainer
	t.set_stylebox("panel", "TabContainer", make_panel_style(COL_BG_PANEL, COL_BORDER, 1, 8, 8))
	for tab_type: String in ["TabBar", "TabContainer"]:
		t.set_color("font_selected_color", tab_type, COL_TEXT_PRIMARY)
		t.set_color("font_unselected_color", tab_type, COL_TEXT_SECONDARY)
		t.set_color("font_hovered_color", tab_type, Color("#FFFFFF"))
		t.set_font_size("font_size", tab_type, 13)
		t.set_stylebox("tab_selected", tab_type, make_button_style(COL_BG_ELEVATED, COL_FOCUS, 2, 12, 6))
		t.set_stylebox("tab_unselected", tab_type, make_button_style(COL_BG_SLOT, COL_BORDER, 1, 12, 6))
		t.set_stylebox("tab_hovered", tab_type, make_button_style(COL_BG_ELEVATED.lightened(0.06), COL_BORDER, 1, 12, 6))

	# ProgressBar
	t.set_stylebox("background", "ProgressBar", make_panel_style(COL_BG_SLOT, COL_BORDER, 1, 0, 0))
	t.set_stylebox("fill", "ProgressBar", make_panel_style(COL_OK, COL_OK, 0, 0, 0))
	t.set_color("font_color", "ProgressBar", COL_TEXT_PRIMARY)
	t.set_font_size("font_size", "ProgressBar", 11)

	return t


static func _get_checkbox_icon(checked: bool) -> Texture2D:
	if checked and _cb_checked_icon != null:
		return _cb_checked_icon
	if not checked and _cb_unchecked_icon != null:
		return _cb_unchecked_icon

	var img := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var border_col: Color = COL_FOCUS if checked else Color("#6C829E")
	var inner_col: Color = Color("#163244") if checked else Color("#101720")
	var rim_col: Color = Color("#2C5773") if checked else Color("#2A3647")

	for y: int in range(1, 15):
		for x: int in range(1, 15):
			var is_outer: bool = (x == 1 or x == 14 or y == 1 or y == 14)
			var is_rim: bool = (x == 2 or x == 13 or y == 2 or y == 13)
			if is_outer:
				img.set_pixel(x, y, border_col)
			elif is_rim:
				img.set_pixel(x, y, border_col if checked else rim_col)
			else:
				img.set_pixel(x, y, inner_col)

	if checked:
		var check_col := Color("#2ED573")
		var pts: Array[Vector2i] = [
			Vector2i(4, 8), Vector2i(5, 9), Vector2i(6, 10),
			Vector2i(7, 9), Vector2i(8, 8), Vector2i(9, 7),
			Vector2i(10, 6), Vector2i(11, 5),
			Vector2i(4, 9), Vector2i(5, 10), Vector2i(6, 11),
			Vector2i(7, 10), Vector2i(8, 9), Vector2i(9, 8),
			Vector2i(10, 7), Vector2i(11, 6),
		]
		for pt: Vector2i in pts:
			img.set_pixel(pt.x, pt.y, check_col)

	var tex := ImageTexture.create_from_image(img)
	if checked:
		_cb_checked_icon = tex
	else:
		_cb_unchecked_icon = tex
	return tex
