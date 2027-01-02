class_name UISurfaceFx
extends RefCounted

# Resolution-Independent Machined Slate & Copper Glass Surface Helpers (UI v8.0)
# Uses StyleBoxFlat with real soft drop shadows, physical bevel borders, crisp corner radii,
# non-blocking glass draw hooks (safe for PanelContainer padding & child indices),
# and optional CanvasItem shader shimmer overlays for primary CTAs & glossy ProgressBars.

const SHEEN_SHADER_PATH: String = "res://src/ui/ui_sheen.gdshader"

const COL_SLATE_GLASS := Color(0.086, 0.122, 0.165, 0.90) # Smoked machined slate glass
const COL_SLATE_GLASS_DEEP := Color(0.062, 0.090, 0.125, 0.92)
const COL_SLATE_ELEVATED := Color(0.118, 0.161, 0.212, 0.94)
const COL_SLATE_INSET := Color(0.055, 0.078, 0.106, 0.94)
const COL_SHADOW_SOFT := Color(0.015, 0.030, 0.055, 0.54)
const COL_SPECULAR_TOP := Color(0.84, 0.91, 0.98, 0.18)
const COL_COPPER_RIM := Color(0.90, 0.64, 0.48, 0.26)

static var _sheen_shader: Shader = null
static var _sheen_loaded: bool = false


static func get_sheen_shader() -> Shader:
	if not _sheen_loaded:
		_sheen_loaded = true
		if ResourceLoader.exists(SHEEN_SHADER_PATH):
			var res: Resource = ResourceLoader.load(SHEEN_SHADER_PATH)
			if res is Shader:
				_sheen_shader = res as Shader
	return _sheen_shader


static func make_glass_style(
	bg: Color = COL_SLATE_GLASS,
	border: Color = Color("#3D5166"),
	bw: int = 1,
	pad_h: int = 10,
	pad_v: int = 8,
	radius: int = 4,
	shadow_sz: int = 10,
	shadow_off_y: float = 4.0,
	shadow_alpha: float = 0.52
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_blend = false
	sb.border_width_left = bw
	sb.border_width_right = bw
	sb.border_width_top = bw
	sb.border_width_bottom = maxi(bw, 2) if bw > 0 else 0
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 1.0
	if shadow_sz > 0 and bg.a > 0.15:
		sb.shadow_color = Color(COL_SHADOW_SOFT.r, COL_SHADOW_SOFT.g, COL_SHADOW_SOFT.b, shadow_alpha)
		sb.shadow_size = shadow_sz
		sb.shadow_offset = Vector2(0.0, shadow_off_y)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func make_button_style(
	bg: Color = COL_SLATE_ELEVATED,
	border: Color = Color("#41556A"),
	bw: int = 1,
	pad_h: int = 10,
	pad_v: int = 5,
	state: String = "normal",
	radius: int = 3,
	shadow_sz: int = 4
) -> StyleBoxFlat:
	var fill_col: Color = bg
	var b_col: Color = border
	var top_w: int = bw
	var bot_w: int = maxi(bw, 2) if bw > 0 else 0
	var s_sz: int = shadow_sz
	var s_off: float = 2.0

	match state:
		"hover":
			fill_col = bg.lightened(0.10)
			s_sz = maxi(shadow_sz, 6)
			s_off = 3.0
		"pressed":
			fill_col = bg.darkened(0.10)
			top_w = maxi(bw, 2) if bw > 0 else 0
			bot_w = bw
			s_sz = 1
			s_off = 1.0
		"disabled":
			fill_col = COL_SLATE_INSET
			b_col = Color(border.r, border.g, border.b, 0.42)
			bot_w = bw
			s_sz = 0
			s_off = 0.0

	var sb := StyleBoxFlat.new()
	sb.bg_color = fill_col
	sb.border_color = b_col
	sb.border_blend = false
	sb.border_width_left = bw
	sb.border_width_right = bw
	sb.border_width_top = top_w
	sb.border_width_bottom = bot_w
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	sb.anti_aliasing_size = 0.8
	if s_sz > 0 and fill_col.a > 0.15:
		sb.shadow_color = Color(COL_SHADOW_SOFT.r, COL_SHADOW_SOFT.g, COL_SHADOW_SOFT.b, 0.36)
		sb.shadow_size = s_sz
		sb.shadow_offset = Vector2(0.0, s_off)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


static func make_gloss_bar_bg(border: Color = Color("#344557"), radius: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_SLATE_INSET
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	sb.content_margin_left = 0
	sb.content_margin_right = 0
	sb.content_margin_top = 0
	sb.content_margin_bottom = 0
	return sb


static func make_gloss_bar_fill(fill: Color, radius: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = fill.lightened(0.32)
	sb.border_width_top = 1
	sb.border_width_bottom = 1
	sb.border_width_left = 0
	sb.border_width_right = 0
	sb.set_corner_radius_all(radius)
	sb.anti_aliasing = true
	sb.content_margin_left = 0
	sb.content_margin_right = 0
	sb.content_margin_top = 0
	sb.content_margin_bottom = 0
	return sb


static func make_sheen_material(
	intensity: float = 1.0,
	sweep: bool = false,
	rim_col: Color = Color(0.92, 0.96, 1.0, 0.24),
	top_col: Color = Color(0.84, 0.92, 1.0, 0.11),
	bottom_col: Color = Color(0.03, 0.05, 0.09, 0.14),
	sweep_strength: float = 0.12,
	sweep_speed: float = 0.22
) -> ShaderMaterial:
	var sh: Shader = get_sheen_shader()
	if sh == null:
		return null
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("intensity", intensity)
	mat.set_shader_parameter("sweep_enabled", 1.0 if sweep else 0.0)
	mat.set_shader_parameter("rim_color", rim_col)
	mat.set_shader_parameter("top_tint", top_col)
	mat.set_shader_parameter("bottom_tint", bottom_col)
	mat.set_shader_parameter("sweep_strength", sweep_strength)
	mat.set_shader_parameter("sweep_speed", sweep_speed)
	return mat


# Safe edge-to-edge glass sheen for ANY Control including PanelContainer!
# Uses the control's own draw signal so padding, combined minimum size, and child indices stay 100% untouched.
static func attach_panel_sheen(
	panel: Control,
	intensity: float = 0.08,
	accent_rim: bool = false,
	draw_sweep_line: bool = false
) -> void:
	if panel == null:
		return
	panel.set_meta("_fx_sheen_intensity", clampf(intensity, 0.0, 0.35))
	panel.set_meta("_fx_sheen_accent", accent_rim)
	panel.set_meta("_fx_sheen_glint", draw_sweep_line)
	if not (panel.has_meta("_fx_sheen_bound") and bool(panel.get_meta("_fx_sheen_bound"))):
		panel.set_meta("_fx_sheen_bound", true)
		panel.draw.connect(func() -> void:
			if not is_instance_valid(panel):
				return
			var sz: Vector2 = panel.size
			if sz.x < 12.0 or sz.y < 12.0:
				return
			var alpha: float = float(panel.get_meta("_fx_sheen_intensity")) if panel.has_meta("_fx_sheen_intensity") else 0.08
			var is_acc: bool = bool(panel.get_meta("_fx_sheen_accent")) if panel.has_meta("_fx_sheen_accent") else false
			var has_glint: bool = bool(panel.get_meta("_fx_sheen_glint")) if panel.has_meta("_fx_sheen_glint") else false

			# Soft upper smoked-glass reflection band (faint, silky brushed-glass feel)
			var top_h: float = maxf(4.0, sz.y * 0.44)
			panel.draw_rect(Rect2(1.0, 1.0, maxf(0.0, sz.x - 2.0), top_h), Color(0.84, 0.92, 1.0, alpha * 0.38), true)
			# Uppermost 16% gentle bevel gleam
			panel.draw_rect(Rect2(1.0, 1.0, maxf(0.0, sz.x - 2.0), maxf(2.0, sz.y * 0.16)), Color(0.92, 0.96, 1.0, alpha * 0.32), true)
			# Subtle lower grounded depth shade
			var bot_h: float = maxf(3.0, sz.y * 0.30)
			panel.draw_rect(Rect2(1.0, sz.y - bot_h - 1.0, maxf(0.0, sz.x - 2.0), bot_h), Color(0.015, 0.025, 0.045, alpha * 1.25), true)

			# Crisp 1px top specular catchlight
			var rim_c: Color = Color(0.95, 0.72, 0.56, minf(0.42, alpha * 2.8)) if is_acc else Color(0.88, 0.94, 1.0, minf(0.28, alpha * 2.2))
			panel.draw_line(Vector2(3.0, 1.5), Vector2(sz.x - 3.0, 1.5), rim_c, 1.0)
			# Faint copper corner sheen ticks when accented
			if is_acc and sz.x >= 44.0 and sz.y >= 28.0:
				var tick: float = minf(12.0, sz.x * 0.08)
				var tc := Color(0.95, 0.74, 0.58, minf(0.46, alpha * 3.0))
				panel.draw_line(Vector2(3.0, 1.5), Vector2(3.0 + tick, 1.5), tc, 1.5)
				panel.draw_line(Vector2(sz.x - 3.0 - tick, 1.5), Vector2(sz.x - 3.0, 1.5), tc, 1.5)
			if has_glint and sz.x >= 48.0 and sz.y >= 24.0:
				# Ultra-soft feathered upper-edge glass glow (NO stark diagonal slash over text!)
				var g_h: float = minf(sz.y * 0.28, 36.0)
				for gi: int in range(4):
					var frac: float = float(gi) / 4.0
					var band_y: float = 1.0 + g_h * frac
					var band_h: float = g_h * 0.26
					var band_a: float = minf(0.022, alpha * 0.24) * (1.0 - frac) * (1.0 - frac)
					panel.draw_rect(Rect2(2.0, band_y, maxf(0.0, sz.x - 4.0), band_h), Color(0.92, 0.96, 1.0, band_a), true)
		)
	panel.queue_redraw()


# Attach a non-blocking shader sheen ColorRect on NON-Container controls (Button, ProgressBar, etc.).
# Appends at the end of children so child(0) order is preserved.
static func attach_shader_sheen(
	ctrl: Control,
	intensity: float = 0.85,
	sweep: bool = false,
	rim_col: Color = Color(0.92, 0.96, 1.0, 0.24),
	sweep_strength: float = 0.12,
	sweep_speed: float = 0.22
) -> ColorRect:
	if ctrl == null:
		return null
	var existing: Node = ctrl.get_node_or_null("UISheenOverlay")
	if existing is ColorRect:
		var old_rect: ColorRect = existing as ColorRect
		var old_mat: ShaderMaterial = old_rect.material as ShaderMaterial
		if old_mat != null:
			old_mat.set_shader_parameter("intensity", intensity)
			old_mat.set_shader_parameter("sweep_enabled", 1.0 if sweep else 0.0)
			old_mat.set_shader_parameter("rim_color", rim_col)
			old_mat.set_shader_parameter("sweep_strength", sweep_strength)
			old_mat.set_shader_parameter("sweep_speed", sweep_speed)
		return old_rect

	var mat: ShaderMaterial = make_sheen_material(
		intensity,
		sweep,
		rim_col,
		Color(0.86, 0.94, 1.0, 0.06),
		Color(0.02, 0.04, 0.07, 0.08),
		minf(sweep_strength, 0.08),
		sweep_speed
	)
	if mat == null:
		return null

	var ov := ColorRect.new()
	ov.name = "UISheenOverlay"
	ov.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ov.color = Color.WHITE
	ov.material = mat
	ov.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ov.offset_left = 1.0
	ov.offset_top = 1.0
	ov.offset_right = -1.0
	ov.offset_bottom = -1.0
	ctrl.add_child(ov)
	return ov


static func attach_bar_sheen(bar: ProgressBar) -> void:
	if bar == null:
		return
	var existing: Node = bar.get_node_or_null("BarGlossStrip")
	if existing != null:
		return
	var strip := ColorRect.new()
	strip.name = "BarGlossStrip"
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.color = Color(1.0, 1.0, 1.0, 0.19)
	strip.anchor_left = 0.0
	strip.anchor_right = 1.0
	strip.anchor_top = 0.0
	strip.anchor_bottom = 0.45
	strip.offset_left = 1.0
	strip.offset_right = -1.0
	strip.offset_top = 1.0
	strip.offset_bottom = 0.0
	bar.add_child(strip)

	var rim := ColorRect.new()
	rim.name = "BarTopRim"
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rim.color = Color(1.0, 1.0, 1.0, 0.30)
	rim.anchor_left = 0.0
	rim.anchor_right = 1.0
	rim.anchor_top = 0.0
	rim.anchor_bottom = 0.0
	rim.offset_left = 1.0
	rim.offset_right = -1.0
	rim.offset_top = 1.0
	rim.offset_bottom = 2.0
	bar.add_child(rim)


static func attach_hover_polish(btn: Button, lift_color: Color = Color(1.08, 1.08, 1.10, 1.0)) -> void:
	if btn == null or (btn.has_meta("_fx_hover_bound") and bool(btn.get_meta("_fx_hover_bound"))):
		return
	btn.set_meta("_fx_hover_bound", true)
	btn.mouse_entered.connect(func() -> void:
		if not is_instance_valid(btn) or btn.disabled:
			return
		var prev_tw: Variant = btn.get_meta("_fx_hover_tw") if btn.has_meta("_fx_hover_tw") else null
		if prev_tw is Tween and (prev_tw as Tween).is_valid():
			(prev_tw as Tween).kill()
		var tw: Tween = btn.create_tween()
		tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(btn, "self_modulate", lift_color, 0.10)
		btn.set_meta("_fx_hover_tw", tw)
	)
	btn.mouse_exited.connect(func() -> void:
		if not is_instance_valid(btn):
			return
		var prev_tw: Variant = btn.get_meta("_fx_hover_tw") if btn.has_meta("_fx_hover_tw") else null
		if prev_tw is Tween and (prev_tw as Tween).is_valid():
			(prev_tw as Tween).kill()
		var tw: Tween = btn.create_tween()
		tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(btn, "self_modulate", Color.WHITE, 0.11)
		btn.set_meta("_fx_hover_tw", tw)
	)
