class_name UITheme
extends RefCounted

# Nordic Slate & Copper Machined-Glass UI Theme & Palette Constants (UI v8.0 / sRGB WCAG 2.1 AA/AAA)
# Resolution-independent StyleBoxFlat glass-metal bevels with real soft drop shadows & crisp corners.

const COL_BG_BACKDROP := Color("#090E15")
const COL_BG_BACKDROP_DIM := Color(0.032, 0.048, 0.072, 0.80)
const COL_BG_SLOT := Color(0.060, 0.086, 0.118, 0.94) # Recessed smoked slate inset
const COL_BG_PANEL := Color(0.086, 0.122, 0.165, 0.90) # Translucent machined slate glass
const COL_BG_ELEVATED := Color("#1E2936")
const COL_BG_HOVER := Color("#293849")
const COL_BORDER := Color("#3D5166") # Cool steel-slate rim
const COL_BORDER_TECH := Color("#546D85") # Machined bevel hairline dividers
const COL_FOCUS := Color("#C87654") # Brushed copper (border/selected/active ONLY!)
const COL_FOCUS_LIGHT := Color("#E8A88A") # Highlight copper text (7.11:1 WCAG AAA on S2)
const COL_TEXT_PRIMARY := Color("#E8EEF2") # 12.26:1 AAA
const COL_TEXT_SECONDARY := Color("#B8C5CE") # 8.14:1 AAA
const COL_TEXT_MUTED := Color("#8EA0AD") # 5.32:1 AA
const COL_OK := Color("#4E8E87") # Aged patina teal
const COL_OK_TEXT := Color("#7CB898") # 6.26:1 WCAG AA+ text
const COL_WARN := Color("#E0A458")
const COL_ERR := Color("#C85E54")
const COL_ERR_ICON := Color("#EE9287")
const COL_ERR_TEXT := Color("#EE9287") # 5.8:1 WCAG AA coral text
const COL_FLUID := Color("#4A8CAD")
const COL_FLUID_TEXT := Color("#7FB8D6") # 6.65:1 WCAG AA+ text
const COL_POWER := Color("#E8B878")

const UI_TEX_PANEL := "res://assets/ui/panel_cyber.png"
const UI_TEX_PANEL_ELEVATED := "res://assets/ui/panel_cyber_elevated.png"
const UI_TEX_CARD := "res://assets/ui/card_cyber.png"
const UI_TEX_CARD_SELECTED := "res://assets/ui/card_cyber_selected.png"
const UI_TEX_BTN_NORMAL := "res://assets/ui/btn_cyber_normal.png"
const UI_TEX_BTN_HOVER := "res://assets/ui/btn_cyber_hover.png"
const UI_TEX_BTN_ACTIVE := "res://assets/ui/btn_cyber_active.png"
const NINE_SLICE_MARGIN: float = 6.0
const Fx = preload("res://src/ui/ui_surface_fx.gd")

const COL_TIER_0 := Color("#B8C5CE")
const COL_TIER_1 := Color("#E8A88A")
const COL_TIER_2 := Color("#7CB898")
const COL_TIER_3 := Color("#E0A458")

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
static var _slider_grabber_icon: Texture2D = null
static var _slider_grabber_hl_icon: Texture2D = null
static var _spin_up_icon: Texture2D = null
static var _spin_down_icon: Texture2D = null
static var _spin_updown_icon: Texture2D = null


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


static func _is_neutral_surface(bg: Color) -> bool:
	# Neutral dark slate/stone surfaces can use 9-slice textures; semantic colors (moss green,
	# danger red, active highlights, amber/fluid fills) must stay crisp StyleBoxFlat.
	if (
		bg.is_equal_approx(COL_BG_PANEL)
		or bg.is_equal_approx(COL_BG_ELEVATED)
		or bg.is_equal_approx(COL_BG_SLOT)
		or bg.is_equal_approx(COL_BG_HOVER)
		or bg.is_equal_approx(COL_BG_BACKDROP)
	):
		return true
	var max_c: float = maxf(bg.r, maxf(bg.g, bg.b))
	var min_c: float = minf(bg.r, minf(bg.g, bg.b))
	var spread: float = max_c - min_c
	return spread <= 0.055 and bg.b >= bg.r - 0.01 and bg.g >= bg.r - 0.01


static func _border_tint(border: Color) -> Color:
	if border.a < 0.15:
		return Color.WHITE
	if border.is_equal_approx(COL_BORDER) or border.is_equal_approx(COL_BORDER_TECH):
		return Color(0.84, 0.88, 0.94, 1.0)
	if border.is_equal_approx(COL_FOCUS) or border.is_equal_approx(COL_FOCUS_LIGHT):
		return Color(1.0, 0.88, 0.80, 1.0)
	if border.is_equal_approx(COL_OK) or border.is_equal_approx(COL_OK_TEXT):
		return Color(0.80, 0.98, 0.94, 1.0)
	if border.is_equal_approx(COL_ERR) or border.is_equal_approx(COL_ERR_TEXT):
		return Color(1.0, 0.82, 0.80, 1.0)
	if border.is_equal_approx(COL_WARN):
		return Color(1.0, 0.90, 0.72, 1.0)
	if border.is_equal_approx(COL_FLUID) or border.is_equal_approx(COL_FLUID_TEXT):
		return Color(0.78, 0.94, 1.0, 1.0)
	var b_rgb := Color(border.r, border.g, border.b, 1.0)
	return Color.WHITE.lerp(b_rgb, 0.35)


static func _make_nine_slice_style(
	tex_path: String,
	mod_col: Color,
	pad_h: int,
	pad_v: int,
	margin_px: float = NINE_SLICE_MARGIN
) -> StyleBoxTexture:
	var tex: Texture2D = load_icon(tex_path)
	if tex == null:
		return null
	var sbt := StyleBoxTexture.new()
	sbt.texture = tex
	sbt.texture_margin_left = margin_px
	sbt.texture_margin_right = margin_px
	sbt.texture_margin_top = margin_px
	sbt.texture_margin_bottom = margin_px
	sbt.content_margin_left = pad_h
	sbt.content_margin_right = pad_h
	sbt.content_margin_top = pad_v
	sbt.content_margin_bottom = pad_v
	sbt.modulate_color = mod_col
	return sbt


static func _pick_panel_texture(bg: Color) -> String:
	if bg.is_equal_approx(COL_BG_SLOT):
		return UI_TEX_CARD
	if bg.is_equal_approx(COL_BG_ELEVATED) or bg.is_equal_approx(COL_BG_HOVER) or bg.get_luminance() > COL_BG_PANEL.get_luminance() + 0.015:
		return UI_TEX_PANEL_ELEVATED
	return UI_TEX_PANEL


static func make_flat_style(
	bg: Color = COL_BG_PANEL,
	border: Color = COL_BORDER,
	bw: int = 1,
	pad_h: int = 8,
	pad_v: int = 6
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_blend = false
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(3 if (bw > 0 and pad_v >= 2) else 2)
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 0.8
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func make_elevated_panel_style(
	bg: Color = COL_BG_ELEVATED,
	border: Color = COL_FOCUS,
	bw: int = 1,
	pad_h: int = 14,
	pad_v: int = 12,
	shadow_sz: int = 16
) -> StyleBoxFlat:
	return Fx.make_glass_style(bg, border, bw, pad_h, pad_v, 5, shadow_sz, 6.0, 0.58)


static func make_panel_style(
	bg: Color = COL_BG_PANEL,
	border: Color = COL_BORDER,
	bw: int = 1,
	pad_h: int = 10,
	pad_v: int = 8
) -> StyleBox:
	if bw > 0 and bg.a > 0.10:
		var is_major: bool = not bg.is_equal_approx(COL_BG_SLOT)
		var sh_sz: int = 12 if is_major else 4
		var sh_y: float = 4.0 if is_major else 2.0
		var sh_a: float = 0.50 if is_major else 0.30
		return Fx.make_glass_style(bg, border, bw, pad_h, pad_v, 4 if is_major else 3, sh_sz, sh_y, sh_a)
	return make_flat_style(bg, border, bw, pad_h, pad_v)


static func make_button_style(
	bg: Color = COL_BG_ELEVATED,
	border: Color = COL_BORDER,
	bw: int = 1,
	pad_h: int = 10,
	pad_v: int = 5,
	_tex_override: String = ""
) -> StyleBox:
	var st: String = "normal"
	if _tex_override == UI_TEX_BTN_HOVER:
		st = "hover"
	elif _tex_override == UI_TEX_BTN_ACTIVE:
		st = "pressed"
	return Fx.make_button_style(bg, border, bw, pad_h, pad_v, st, 3, 4 if pad_v > 3 else 2)


static func make_primary_cta_style(state: String = "normal", pad_h: int = 12, pad_v: int = 6) -> StyleBoxFlat:
	match state:
		"hover":
			return Fx.make_button_style(Color("#2D635B"), COL_OK_TEXT, 1, pad_h, pad_v, "hover", 4, 8)
		"pressed":
			return Fx.make_button_style(Color("#1A3834"), COL_OK_TEXT, 2, pad_h, pad_v, "pressed", 4, 2)
		"disabled":
			return Fx.make_button_style(COL_BG_SLOT, Color(COL_BORDER, 0.55), 1, pad_h, pad_v, "disabled", 4, 0)
		_:
			return Fx.make_button_style(Color("#214B45"), COL_OK.lightened(0.14), 1, pad_h, pad_v, "normal", 4, 7)


static func make_danger_btn_style(state: String = "normal", pad_h: int = 10, pad_v: int = 5) -> StyleBoxFlat:
	match state:
		"hover":
			return Fx.make_button_style(Color("#472322"), COL_ERR_TEXT, 1, pad_h, pad_v, "hover", 3, 6)
		"pressed":
			return Fx.make_button_style(Color("#261212"), COL_ERR_TEXT, 2, pad_h, pad_v, "pressed", 3, 1)
		"disabled":
			return Fx.make_button_style(COL_BG_SLOT, Color(COL_BORDER, 0.55), 1, pad_h, pad_v, "disabled", 3, 0)
		_:
			return Fx.make_button_style(Color("#2E1A1A"), Color(COL_ERR, 0.78), 1, pad_h, pad_v, "normal", 3, 4)


static func make_tab_style(active: bool, pad_h: int = 8, pad_v: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.15, 0.21, 0.28, 0.88) if active else Color(0, 0, 0, 0)
	sb.border_blend = false
	sb.corner_radius_top_left = 3
	sb.corner_radius_top_right = 3
	sb.corner_radius_bottom_left = 0
	sb.corner_radius_bottom_right = 0
	sb.anti_aliasing = true
	sb.set_border_width_all(0)
	if active:
		sb.border_width_top = 1
		sb.border_width_bottom = 2
		sb.border_color = COL_FOCUS_LIGHT
		sb.shadow_color = Color(COL_FOCUS.r, COL_FOCUS.g, COL_FOCUS.b, 0.22)
		sb.shadow_size = 4
		sb.shadow_offset = Vector2(0, 1)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func make_slot_style(selected: bool, affordable: bool = true) -> StyleBox:
	if selected:
		var sel_border: Color = COL_FOCUS_LIGHT if affordable else COL_ERR
		return Fx.make_glass_style(Color("#1F2D3C"), sel_border, 2, 5, 4, 4, 7, 2.0, 0.45)
	var border_col: Color = Color(COL_BORDER_TECH, 0.85) if affordable else Color(COL_ERR, 0.58)
	return Fx.make_glass_style(COL_BG_SLOT, border_col, 1, 5, 4, 3, 2, 1.0, 0.28)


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
	btn.add_theme_color_override("font_hover_color", COL_TEXT_PRIMARY)
	btn.add_theme_color_override("font_pressed_color", COL_TEXT_PRIMARY)
	btn.add_theme_color_override("font_disabled_color", COL_TEXT_MUTED)
	btn.add_theme_stylebox_override("normal", make_button_style(bg, border, 1, 10, 5, UI_TEX_BTN_NORMAL))
	btn.add_theme_stylebox_override("hover", make_button_style(COL_BG_HOVER if _is_neutral_surface(bg) else bg.lightened(0.08), COL_FOCUS, 1, 10, 5, UI_TEX_BTN_HOVER))
	btn.add_theme_stylebox_override("pressed", make_button_style(bg.darkened(0.06), COL_FOCUS, 2, 10, 5, UI_TEX_BTN_ACTIVE))
	var dis_sb: StyleBox = make_flat_style(COL_BG_SLOT, Color(COL_BORDER, 0.55), 1, 10, 5)
	btn.add_theme_stylebox_override("disabled", dis_sb)
	btn.add_theme_stylebox_override("focus", make_button_style(bg, COL_FOCUS, 2, 10, 5, UI_TEX_BTN_HOVER))
	Fx.attach_hover_polish(btn, Color(1.06, 1.07, 1.10, 1.0))


static func style_primary_cta(btn: Button, font_size: int = 14) -> void:
	if btn == null:
		return
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", maxi(11, font_size))
	btn.add_theme_font_override("font", get_font_semibold())
	btn.add_theme_color_override("font_color", COL_TEXT_PRIMARY)
	btn.add_theme_color_override("font_hover_color", COL_TEXT_PRIMARY)
	btn.add_theme_color_override("font_pressed_color", COL_TEXT_PRIMARY)
	btn.add_theme_color_override("font_disabled_color", COL_TEXT_MUTED)
	btn.add_theme_stylebox_override("normal", make_primary_cta_style("normal"))
	btn.add_theme_stylebox_override("hover", make_primary_cta_style("hover"))
	btn.add_theme_stylebox_override("pressed", make_primary_cta_style("pressed"))
	btn.add_theme_stylebox_override("disabled", make_primary_cta_style("disabled"))
	btn.add_theme_stylebox_override("focus", make_primary_cta_style("hover"))
	Fx.attach_hover_polish(btn, Color(1.08, 1.12, 1.10, 1.0))


static func style_danger_button(btn: Button, font_size: int = 12) -> void:
	if btn == null:
		return
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_size_override("font_size", maxi(11, font_size))
	btn.add_theme_color_override("font_color", COL_ERR_TEXT)
	btn.add_theme_color_override("font_hover_color", COL_TEXT_PRIMARY)
	btn.add_theme_color_override("font_pressed_color", COL_TEXT_PRIMARY)
	btn.add_theme_color_override("font_disabled_color", COL_TEXT_MUTED)
	btn.add_theme_stylebox_override("normal", make_danger_btn_style("normal"))
	btn.add_theme_stylebox_override("hover", make_danger_btn_style("hover"))
	btn.add_theme_stylebox_override("pressed", make_danger_btn_style("pressed"))
	btn.add_theme_stylebox_override("disabled", make_danger_btn_style("disabled"))
	btn.add_theme_stylebox_override("focus", make_danger_btn_style("hover"))
	Fx.attach_hover_polish(btn, Color(1.10, 1.04, 1.04, 1.0))


static func attach_cyber_brackets(
	ctrl: Control,
	accent: Color = COL_BORDER_TECH,
	arm_len: float = 0.0,
	_line_w: float = 1.0,
	inset: float = 1.0
) -> void:
	# Disabled by default on HUD/BuildBar/Minimap; only draws ultra-thin 1px brass ticks when enabled for Modals.
	if ctrl == null:
		return
	var is_focus: bool = accent.is_equal_approx(COL_FOCUS) and arm_len > 0.0
	ctrl.set_meta("_cyber_bracket_enabled", is_focus)
	ctrl.set_meta("_cyber_bracket_color", Color(COL_FOCUS, 0.24))
	ctrl.set_meta("_cyber_bracket_len", minf(arm_len, 6.0))
	ctrl.set_meta("_cyber_bracket_inset", inset)
	if not (ctrl.has_meta("_cyber_brackets_bound") and bool(ctrl.get_meta("_cyber_brackets_bound"))):
		ctrl.set_meta("_cyber_brackets_bound", true)
		ctrl.draw.connect(func() -> void:
			if not is_instance_valid(ctrl) or not (ctrl.has_meta("_cyber_bracket_enabled") and bool(ctrl.get_meta("_cyber_bracket_enabled"))):
				return
			var sz: Vector2 = ctrl.size
			if sz.x < 16.0 or sz.y < 16.0:
				return
			var col: Color = (ctrl.get_meta("_cyber_bracket_color") as Color) if ctrl.has_meta("_cyber_bracket_color") else Color(COL_FOCUS, 0.24)
			var l: float = minf(float(ctrl.get_meta("_cyber_bracket_len")) if ctrl.has_meta("_cyber_bracket_len") else 6.0, minf(sz.x, sz.y) * 0.20)
			var pad: float = float(ctrl.get_meta("_cyber_bracket_inset")) if ctrl.has_meta("_cyber_bracket_inset") else 1.0
			ctrl.draw_line(Vector2(pad, pad), Vector2(pad + l, pad), col, 1.0)
			ctrl.draw_line(Vector2(pad, pad), Vector2(pad, pad + l), col, 1.0)
			ctrl.draw_line(Vector2(sz.x - pad, pad), Vector2(sz.x - pad - l, pad), col, 1.0)
			ctrl.draw_line(Vector2(sz.x - pad, pad), Vector2(sz.x - pad, pad + l), col, 1.0)
			ctrl.draw_line(Vector2(pad, sz.y - pad), Vector2(pad + l, sz.y - pad), col, 1.0)
			ctrl.draw_line(Vector2(pad, sz.y - pad), Vector2(pad, sz.y - pad - l), col, 1.0)
			ctrl.draw_line(Vector2(sz.x - pad, sz.y - pad), Vector2(sz.x - pad - l, sz.y - pad), col, 1.0)
			ctrl.draw_line(Vector2(sz.x - pad, sz.y - pad), Vector2(sz.x - pad, sz.y - pad - l), col, 1.0)
		)
	ctrl.queue_redraw()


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
	if ResourceLoader.exists(full_path):
		var res: Resource = ResourceLoader.load(full_path)
		if res is Texture2D:
			var tex: Texture2D = res as Texture2D
			_icon_cache[full_path] = tex
			return tex
	var abs_path: String = ProjectSettings.globalize_path(full_path)
	if FileAccess.file_exists(abs_path):
		var img := Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			var img_tex: Texture2D = ImageTexture.create_from_image(img)
			_icon_cache[full_path] = img_tex
			return img_tex
	_missing_icons[full_path] = true
	return null


static func _build_pixel_theme() -> Theme:
	var t := Theme.new()
	t.default_font = get_font_regular()
	t.default_font_size = 13

	# Panel & PanelContainer
	var panel_sb: StyleBox = make_panel_style(COL_BG_PANEL, COL_BORDER, 1, 10, 8)
	t.set_stylebox("panel", "PanelContainer", panel_sb)
	t.set_stylebox("panel", "Panel", make_flat_style(COL_BG_PANEL, COL_BORDER, 1, 0, 0))

	# Button
	t.set_font_size("font_size", "Button", 12)
	t.set_color("font_color", "Button", COL_TEXT_PRIMARY)
	t.set_color("font_hover_color", "Button", COL_TEXT_PRIMARY)
	t.set_color("font_pressed_color", "Button", COL_TEXT_PRIMARY)
	t.set_color("font_disabled_color", "Button", COL_TEXT_MUTED)
	t.set_stylebox("normal", "Button", make_button_style(COL_BG_ELEVATED, COL_BORDER, 1, 10, 5, UI_TEX_BTN_NORMAL))
	t.set_stylebox("hover", "Button", make_button_style(COL_BG_HOVER, COL_FOCUS, 1, 10, 5, UI_TEX_BTN_HOVER))
	t.set_stylebox("pressed", "Button", make_button_style(COL_BG_ELEVATED.darkened(0.08), COL_FOCUS, 2, 10, 5, UI_TEX_BTN_ACTIVE))
	t.set_stylebox("disabled", "Button", make_flat_style(COL_BG_SLOT, Color(COL_BORDER, 0.55), 1, 10, 5))
	t.set_stylebox("focus", "Button", make_button_style(COL_BG_ELEVATED, COL_FOCUS, 2, 10, 5, UI_TEX_BTN_HOVER))

	# Label & RichTextLabel
	t.set_color("font_color", "Label", COL_TEXT_PRIMARY)
	t.set_font_size("font_size", "Label", 13)
	t.set_color("default_color", "RichTextLabel", COL_TEXT_PRIMARY)
	t.set_font_size("normal_font_size", "RichTextLabel", 13)

	# LineEdit (crisp StyleBoxFlat, no 9-slice margin distortion)
	t.set_color("font_color", "LineEdit", COL_TEXT_PRIMARY)
	t.set_color("font_placeholder_color", "LineEdit", COL_TEXT_MUTED)
	t.set_color("caret_color", "LineEdit", COL_FOCUS_LIGHT)
	t.set_color("selection_color", "LineEdit", Color(COL_FOCUS, 0.30))
	t.set_font_size("font_size", "LineEdit", 13)
	t.set_stylebox("normal", "LineEdit", make_flat_style(COL_BG_SLOT, COL_BORDER, 1, 8, 5))
	t.set_stylebox("focus", "LineEdit", make_flat_style(COL_BG_SLOT, COL_FOCUS, 2, 8, 5))
	t.set_stylebox("read_only", "LineEdit", make_flat_style(COL_BG_SLOT, Color(COL_BORDER, 0.55), 1, 8, 5))

	# SpinBox (crisp dark buttons & pixel arrows — eliminates white default arrows)
	var spin_up: Texture2D = _get_spin_arrow_icon(true, COL_TEXT_PRIMARY)
	var spin_up_hl: Texture2D = _get_spin_arrow_icon(true, COL_FOCUS_LIGHT)
	var spin_dn: Texture2D = _get_spin_arrow_icon(false, COL_TEXT_PRIMARY)
	var spin_dn_hl: Texture2D = _get_spin_arrow_icon(false, COL_FOCUS_LIGHT)
	t.set_icon("updown", "SpinBox", _get_spin_updown_icon())
	t.set_icon("up", "SpinBox", spin_up)
	t.set_icon("up_hover", "SpinBox", spin_up_hl)
	t.set_icon("up_pressed", "SpinBox", spin_up_hl)
	t.set_icon("up_disabled", "SpinBox", _get_spin_arrow_icon(true, COL_TEXT_MUTED))
	t.set_icon("down", "SpinBox", spin_dn)
	t.set_icon("down_hover", "SpinBox", spin_dn_hl)
	t.set_icon("down_pressed", "SpinBox", spin_dn_hl)
	t.set_icon("down_disabled", "SpinBox", _get_spin_arrow_icon(false, COL_TEXT_MUTED))
	t.set_stylebox("up_background", "SpinBox", make_flat_style(COL_BG_ELEVATED, COL_BORDER, 1, 4, 2))
	t.set_stylebox("up_background_hovered", "SpinBox", make_flat_style(COL_BG_HOVER, COL_FOCUS, 1, 4, 2))
	t.set_stylebox("up_background_pressed", "SpinBox", make_flat_style(COL_BG_SLOT, COL_FOCUS, 1, 4, 2))
	t.set_stylebox("up_background_disabled", "SpinBox", make_flat_style(COL_BG_SLOT, COL_BORDER, 1, 4, 2))
	t.set_stylebox("down_background", "SpinBox", make_flat_style(COL_BG_ELEVATED, COL_BORDER, 1, 4, 2))
	t.set_stylebox("down_background_hovered", "SpinBox", make_flat_style(COL_BG_HOVER, COL_FOCUS, 1, 4, 2))
	t.set_stylebox("down_background_pressed", "SpinBox", make_flat_style(COL_BG_SLOT, COL_FOCUS, 1, 4, 2))
	t.set_stylebox("down_background_disabled", "SpinBox", make_flat_style(COL_BG_SLOT, COL_BORDER, 1, 4, 2))
	t.set_stylebox("field_and_buttons_separator", "SpinBox", make_flat_style(COL_BORDER, COL_BORDER, 0, 1, 0))
	t.set_stylebox("up_down_buttons_separator", "SpinBox", make_flat_style(COL_BORDER, COL_BORDER, 0, 0, 1))
	t.set_color("up_icon_modulate", "SpinBox", Color.WHITE)
	t.set_color("up_hover_icon_modulate", "SpinBox", Color.WHITE)
	t.set_color("up_pressed_icon_modulate", "SpinBox", Color.WHITE)
	t.set_color("down_icon_modulate", "SpinBox", Color.WHITE)
	t.set_color("down_hover_icon_modulate", "SpinBox", Color.WHITE)
	t.set_color("down_pressed_icon_modulate", "SpinBox", Color.WHITE)

	# CheckBox / CheckButton (transparent/subtle flat hover — NEVER brass 9-slice frame around row)
	t.set_color("font_color", "CheckBox", COL_TEXT_PRIMARY)
	t.set_color("font_hover_color", "CheckBox", COL_TEXT_PRIMARY)
	t.set_color("font_pressed_color", "CheckBox", COL_TEXT_PRIMARY)
	t.set_color("font_hover_pressed_color", "CheckBox", COL_FOCUS_LIGHT)
	t.set_font_size("font_size", "CheckBox", 13)
	t.set_constant("h_separation", "CheckBox", 8)
	t.set_stylebox("normal", "CheckBox", make_flat_style(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 4, 2))
	t.set_stylebox("hover", "CheckBox", make_flat_style(Color(COL_BG_HOVER, 0.45), Color(0, 0, 0, 0), 0, 4, 2))
	t.set_stylebox("pressed", "CheckBox", make_flat_style(Color(COL_BG_ELEVATED, 0.35), Color(0, 0, 0, 0), 0, 4, 2))
	t.set_stylebox("hover_pressed", "CheckBox", make_flat_style(Color(COL_BG_HOVER, 0.45), Color(0, 0, 0, 0), 0, 4, 2))
	var cb_unchecked: Texture2D = _get_checkbox_icon(false)
	var cb_checked: Texture2D = _get_checkbox_icon(true)
	t.set_icon("unchecked", "CheckBox", cb_unchecked)
	t.set_icon("checked", "CheckBox", cb_checked)
	t.set_icon("unchecked_disabled", "CheckBox", cb_unchecked)
	t.set_icon("checked_disabled", "CheckBox", cb_checked)

	# HSlider (4px crisp glass track + machined copper grabber)
	var slider_bg: StyleBoxFlat = Fx.make_gloss_bar_bg(COL_BORDER, 2)
	slider_bg.content_margin_top = 3
	slider_bg.content_margin_bottom = 3
	var slider_fill: StyleBoxFlat = Fx.make_gloss_bar_fill(COL_FOCUS, 2)
	slider_fill.content_margin_top = 3
	slider_fill.content_margin_bottom = 3
	var slider_fill_hl: StyleBoxFlat = Fx.make_gloss_bar_fill(COL_FOCUS_LIGHT, 2)
	slider_fill_hl.content_margin_top = 3
	slider_fill_hl.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", slider_bg)
	t.set_stylebox("grabber_area", "HSlider", slider_fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", slider_fill_hl)
	t.set_icon("grabber", "HSlider", _get_slider_grabber_icon(false))
	t.set_icon("grabber_highlight", "HSlider", _get_slider_grabber_icon(true))

	# Scrollbars (sleek compact glass tracks)
	var scroll_track: StyleBoxFlat = make_flat_style(COL_BG_SLOT, Color(COL_BORDER, 0.72), 1, 2, 2)
	var grabber_norm: StyleBoxFlat = make_flat_style(Color("#3C5064"), COL_BORDER_TECH, 1, 2, 2)
	var grabber_hov: StyleBoxFlat = make_flat_style(Color("#5C748C"), COL_FOCUS, 1, 2, 2)
	var grabber_prs: StyleBoxFlat = make_flat_style(COL_FOCUS, COL_FOCUS_LIGHT, 1, 2, 2)
	for sb_type: String in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", sb_type, scroll_track)
		t.set_stylebox("scroll_focus", sb_type, scroll_track)
		t.set_stylebox("grabber", sb_type, grabber_norm)
		t.set_stylebox("grabber_highlight", sb_type, grabber_hov)
		t.set_stylebox("grabber_pressed", sb_type, grabber_prs)

	# TooltipPanel & TooltipLabel
	t.set_stylebox("panel", "TooltipPanel", make_elevated_panel_style(COL_BG_ELEVATED, COL_FOCUS, 1, 9, 7, 14))
	t.set_color("font_color", "TooltipLabel", COL_TEXT_PRIMARY)
	t.set_font_size("font_size", "TooltipLabel", 12)

	# TabBar & TabContainer
	t.set_stylebox("panel", "TabContainer", make_flat_style(COL_BG_PANEL, COL_BORDER, 1, 8, 8))
	for tab_type: String in ["TabBar", "TabContainer"]:
		t.set_color("font_selected_color", tab_type, COL_TEXT_PRIMARY)
		t.set_color("font_unselected_color", tab_type, COL_TEXT_SECONDARY)
		t.set_color("font_hovered_color", tab_type, COL_TEXT_PRIMARY)
		t.set_font_size("font_size", tab_type, 13)
		t.set_stylebox("tab_selected", tab_type, make_tab_style(true, 12, 6))
		t.set_stylebox("tab_unselected", tab_type, make_tab_style(false, 12, 6))
		t.set_stylebox("tab_hovered", tab_type, make_flat_style(COL_BG_HOVER, Color(0, 0, 0, 0), 0, 12, 6))

	# ProgressBar (glossy machined glass bar)
	t.set_stylebox("background", "ProgressBar", Fx.make_gloss_bar_bg(COL_BORDER, 2))
	t.set_stylebox("fill", "ProgressBar", Fx.make_gloss_bar_fill(COL_OK, 2))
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

	var border_col: Color = COL_OK if checked else COL_BORDER_TECH
	var inner_col: Color = Color("#182C2A") if checked else COL_BG_SLOT
	var rim_col: Color = Color("#34605B") if checked else COL_BORDER

	for y: int in range(1, 15):
		for x: int in range(1, 15):
			var is_outer: bool = (x == 1 or x == 14 or y == 1 or y == 14)
			var is_rim: bool = (x == 2 or x == 13 or y == 2 or y == 13)
			if is_outer:
				img.set_pixel(x, y, border_col)
			elif is_rim:
				img.set_pixel(x, y, rim_col)
			else:
				img.set_pixel(x, y, inner_col)

	if checked:
		var check_col := COL_OK_TEXT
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


static func _get_slider_grabber_icon(highlight: bool) -> Texture2D:
	if highlight and _slider_grabber_hl_icon != null:
		return _slider_grabber_hl_icon
	if not highlight and _slider_grabber_icon != null:
		return _slider_grabber_icon

	var img := Image.create_empty(10, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var b_col: Color = COL_FOCUS_LIGHT if highlight else COL_FOCUS
	var f_col: Color = COL_BG_HOVER if highlight else COL_BG_ELEVATED
	for y: int in range(1, 15):
		for x: int in range(1, 9):
			if x == 1 or x == 8 or y == 1 or y == 14:
				img.set_pixel(x, y, b_col)
			else:
				img.set_pixel(x, y, f_col)
	# Center brass notch
	for y2: int in range(5, 11):
		img.set_pixel(4, y2, b_col)
		img.set_pixel(5, y2, b_col)

	var tex := ImageTexture.create_from_image(img)
	if highlight:
		_slider_grabber_hl_icon = tex
	else:
		_slider_grabber_icon = tex
	return tex


static func _get_spin_arrow_icon(is_up: bool, col: Color) -> Texture2D:
	var img := Image.create_empty(10, 7, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for row: int in range(4):
		var y: int = (4 - row) if is_up else (2 + row)
		var x_start: int = 4 - row
		var x_end: int = 5 + row
		for x: int in range(x_start, x_end + 1):
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


static func _get_spin_updown_icon() -> Texture2D:
	if _spin_updown_icon != null:
		return _spin_updown_icon
	var img := Image.create_empty(14, 24, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y: int in range(24):
		for x: int in range(14):
			if x == 0:
				img.set_pixel(x, y, COL_BORDER)
			elif y == 12:
				img.set_pixel(x, y, COL_BORDER)
			else:
				img.set_pixel(x, y, COL_BG_ELEVATED)
	# Up triangle
	for row: int in range(3):
		var y: int = 6 - row
		for x: int in range(7 - row, 8 + row):
			img.set_pixel(x, y, COL_TEXT_PRIMARY)
	# Down triangle
	for row: int in range(3):
		var y: int = 16 + row
		for x: int in range(7 - row, 8 + row):
			img.set_pixel(x, y, COL_FOCUS_LIGHT)
	_spin_updown_icon = ImageTexture.create_from_image(img)
	return _spin_updown_icon
