class_name SettingsModal
extends Control

# Modal Settings Overlay (DESIGN.md v1.1 §2)
# Persists Audio (Master/SFX/Ambience/Mute), Camera (Screen Shake / Free-Cam Default),
# and Display (Fullscreen) via ConfigFile at user://settings.cfg.

signal closed
signal settings_applied(cfg: Dictionary)
signal gloss_pbr_toggled(enabled: bool)

const CONFIG_PATH: String = "user://settings.cfg"
const SECTION_AUDIO: String = "audio"
const SECTION_GAMEPLAY: String = "gameplay"
const SECTION_DISPLAY: String = "display"

var _audio: AudioManager = null
var _camera: GameCamera = null

var _master_pct: float = 85.0
var _sfx_pct: float = 90.0
var _bgm_pct: float = 80.0
var _muted: bool = false
var _screen_shake: bool = true
var _fullscreen: bool = false
var _free_cam_default: bool = false
var _glow_enabled: bool = true
var _gloss_pbr: bool = true
var _ui_scale: float = 1.0

var _ui_built: bool = false
var _updating_ui: bool = false

var _card: PanelContainer = null
var _slider_master: HSlider = null
var _lbl_master: Label = null
var _slider_sfx: HSlider = null
var _lbl_sfx: Label = null
var _slider_bgm: HSlider = null
var _lbl_bgm: Label = null
var _chk_mute: CheckBox = null
var _chk_shake: CheckBox = null
var _chk_fullscreen: CheckBox = null
var _chk_freecam: CheckBox = null
var _chk_glow: CheckBox = null
var _chk_gloss_pbr: CheckBox = null
var _ui_scale_btns: Dictionary = {} # float -> Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	UITheme.apply_theme(self)
	_ensure_built()
	load_and_apply()
	resized.connect(_update_responsive_layout)
	_update_responsive_layout()


func bind_systems(p_audio: AudioManager, p_camera: GameCamera) -> void:
	_audio = p_audio
	_camera = p_camera
	_apply_to_bound_systems()


func load_and_apply() -> void:
	var cfg := ConfigFile.new()
	var err: Error = cfg.load(CONFIG_PATH)
	if err == OK:
		_master_pct = clampf(float(cfg.get_value(SECTION_AUDIO, "master_pct", 85.0)), 0.0, 100.0)
		_sfx_pct = clampf(float(cfg.get_value(SECTION_AUDIO, "sfx_pct", 90.0)), 0.0, 100.0)
		_bgm_pct = clampf(float(cfg.get_value(SECTION_AUDIO, "bgm_pct", 80.0)), 0.0, 100.0)
		_muted = bool(cfg.get_value(SECTION_AUDIO, "muted", false))
		_screen_shake = bool(cfg.get_value(SECTION_GAMEPLAY, "screen_shake", true))
		_free_cam_default = bool(cfg.get_value(SECTION_GAMEPLAY, "free_cam_default", false))
		_fullscreen = bool(cfg.get_value(SECTION_DISPLAY, "fullscreen", false))
		_glow_enabled = bool(cfg.get_value(SECTION_DISPLAY, "glow_enabled", true))
		_gloss_pbr = bool(cfg.get_value(SECTION_DISPLAY, "gloss_pbr", true))
		_ui_scale = _sanitize_ui_scale(float(cfg.get_value(SECTION_DISPLAY, "ui_scale", 1.0)))
	else:
		_master_pct = 85.0
		_sfx_pct = 90.0
		_bgm_pct = 80.0
		_muted = false
		_screen_shake = true
		_free_cam_default = false
		_fullscreen = _is_currently_fullscreen()
		_glow_enabled = true
		_gloss_pbr = true
		_ui_scale = 1.0

	_sync_controls_from_state()
	_apply_all_settings(true)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION_AUDIO, "master_pct", _master_pct)
	cfg.set_value(SECTION_AUDIO, "sfx_pct", _sfx_pct)
	cfg.set_value(SECTION_AUDIO, "bgm_pct", _bgm_pct)
	cfg.set_value(SECTION_AUDIO, "muted", _muted)
	cfg.set_value(SECTION_GAMEPLAY, "screen_shake", _screen_shake)
	cfg.set_value(SECTION_GAMEPLAY, "free_cam_default", _free_cam_default)
	cfg.set_value(SECTION_DISPLAY, "fullscreen", _fullscreen)
	cfg.set_value(SECTION_DISPLAY, "glow_enabled", _glow_enabled)
	cfg.set_value(SECTION_DISPLAY, "gloss_pbr", _gloss_pbr)
	cfg.set_value(SECTION_DISPLAY, "ui_scale", _ui_scale)
	cfg.save(CONFIG_PATH)


func open_modal() -> void:
	_ensure_built()
	_fullscreen = _is_currently_fullscreen() if DisplayServer.get_name() != "headless" else _fullscreen
	_sync_controls_from_state()
	_update_responsive_layout()
	visible = true


func close_modal() -> void:
	save_settings()
	visible = false
	closed.emit()


func get_settings_dict() -> Dictionary:
	return {
		"master_pct": _master_pct,
		"sfx_pct": _sfx_pct,
		"bgm_pct": _bgm_pct,
		"muted": _muted,
		"screen_shake": _screen_shake,
		"fullscreen": _fullscreen,
		"free_cam_default": _free_cam_default,
		"glow_enabled": _glow_enabled,
		"gloss_pbr": _gloss_pbr,
		"ui_scale": _ui_scale,
	}


func is_free_cam_default() -> bool:
	return _free_cam_default


func is_gloss_pbr_enabled() -> bool:
	return _gloss_pbr


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode == KEY_ESCAPE:
			close_modal()
			get_viewport().set_input_as_handled()


func _ensure_built() -> void:
	if _ui_built:
		return
	_ui_built = true

	var backdrop := ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = UITheme.COL_BG_BACKDROP_DIM
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	_card = PanelContainer.new()
	_card.name = "SettingsCard"
	_card.custom_minimum_size = Vector2(500, 0)
	_card.add_theme_stylebox_override("panel", UITheme.make_elevated_panel_style(UITheme.COL_BG_PANEL, UITheme.COL_FOCUS, 1, 20, 16, 20))
	UITheme.Fx.attach_panel_sheen(_card, 0.075, true, true)
	center.add_child(_card)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	root_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card.add_child(root_vb)

	# Header
	var hdr_hb := HBoxContainer.new()
	root_vb.add_child(hdr_hb)

	var title := Label.new()
	title.text = "CÀI ĐẶT HỆ THỐNG"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", UITheme.COL_FOCUS_LIGHT)
	hdr_hb.add_child(title)

	var btn_x := Button.new()
	btn_x.text = "✕"
	btn_x.custom_minimum_size = Vector2(28, 26)
	UITheme.style_button(btn_x, UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER, 12)
	btn_x.add_theme_stylebox_override("normal", UITheme.make_flat_style(UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER, 1, 0, 0))
	btn_x.pressed.connect(close_modal)
	hdr_hb.add_child(btn_x)

	# Audio Section
	var sec_audio := _make_section_box("Âm Thanh")
	root_vb.add_child(sec_audio)
	var audio_vb: VBoxContainer = sec_audio.get_meta("content_vb") as VBoxContainer

	var r_master: Dictionary = _make_slider_row("Âm lượng Tổng (Master):", 0.0, 100.0, _master_pct)
	_slider_master = r_master["slider"] as HSlider
	_lbl_master = r_master["value_label"] as Label
	_slider_master.value_changed.connect(_on_master_changed)
	audio_vb.add_child(r_master["row"] as Control)

	var r_sfx: Dictionary = _make_slider_row("Hiệu ứng (SFX):", 0.0, 100.0, _sfx_pct)
	_slider_sfx = r_sfx["slider"] as HSlider
	_lbl_sfx = r_sfx["value_label"] as Label
	_slider_sfx.value_changed.connect(_on_sfx_changed)
	audio_vb.add_child(r_sfx["row"] as Control)

	var r_bgm: Dictionary = _make_slider_row("Nhạc nền (BGM / Ambience):", 0.0, 100.0, _bgm_pct)
	_slider_bgm = r_bgm["slider"] as HSlider
	_lbl_bgm = r_bgm["value_label"] as Label
	_slider_bgm.value_changed.connect(_on_bgm_changed)
	audio_vb.add_child(r_bgm["row"] as Control)

	_chk_mute = CheckBox.new()
	_chk_mute.text = "Tắt toàn bộ âm thanh (Mute All)"
	_chk_mute.focus_mode = Control.FOCUS_NONE
	_chk_mute.toggled.connect(_on_mute_toggled)
	audio_vb.add_child(_chk_mute)

	# Camera & Display Section
	var sec_ctrl := _make_section_box("Hiển Thị & Điều Khiển")
	root_vb.add_child(sec_ctrl)
	var ctrl_vb: VBoxContainer = sec_ctrl.get_meta("content_vb") as VBoxContainer

	_chk_shake = CheckBox.new()
	_chk_shake.text = "Rung màn hình khi nổ / bắn pháo (Screen Shake)"
	_chk_shake.focus_mode = Control.FOCUS_NONE
	_chk_shake.toggled.connect(_on_shake_toggled)
	ctrl_vb.add_child(_chk_shake)

	_chk_fullscreen = CheckBox.new()
	_chk_fullscreen.text = "Toàn màn hình (Fullscreen)"
	_chk_fullscreen.focus_mode = Control.FOCUS_NONE
	_chk_fullscreen.toggled.connect(_on_fullscreen_toggled)
	ctrl_vb.add_child(_chk_fullscreen)

	_chk_freecam = CheckBox.new()
	_chk_freecam.text = "Camera tự do mặc định (Free-Cam, nhấn V để đổi)"
	_chk_freecam.focus_mode = Control.FOCUS_NONE
	_chk_freecam.toggled.connect(_on_freecam_toggled)
	ctrl_vb.add_child(_chk_freecam)

	_chk_glow = CheckBox.new()
	_chk_glow.text = "Hiệu ứng Phát sáng HDR (Glow / Bloom)"
	_chk_glow.focus_mode = Control.FOCUS_NONE
	_chk_glow.toggled.connect(_on_glow_toggled)
	ctrl_vb.add_child(_chk_glow)

	_chk_gloss_pbr = CheckBox.new()
	_chk_gloss_pbr.text = "Độ bóng 2D PBR & Tia nắng"
	_chk_gloss_pbr.focus_mode = Control.FOCUS_NONE
	_chk_gloss_pbr.toggled.connect(_on_gloss_pbr_toggled)
	ctrl_vb.add_child(_chk_gloss_pbr)

	var scale_hb := HBoxContainer.new()
	scale_hb.add_theme_constant_override("separation", 6)
	ctrl_vb.add_child(scale_hb)

	var scale_lbl := Label.new()
	scale_lbl.text = "Cỡ Giao Diện:"
	scale_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scale_lbl.add_theme_font_size_override("font_size", 12)
	scale_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_PRIMARY)
	scale_hb.add_child(scale_lbl)

	_ui_scale_btns.clear()
	for s_val: float in [1.0, 1.15, 1.30]:
		var s_btn := Button.new()
		s_btn.text = "%d%%" % int(round(s_val * 100.0))
		s_btn.custom_minimum_size = Vector2(64, 28)
		s_btn.toggle_mode = true
		UITheme.style_button(s_btn, UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER, 12)
		s_btn.pressed.connect(func() -> void: _on_ui_scale_selected(s_val))
		scale_hb.add_child(s_btn)
		_ui_scale_btns[s_val] = s_btn

	# Footer Action Bar
	var foot_hb := HBoxContainer.new()
	foot_hb.add_theme_constant_override("separation", 8)
	root_vb.add_child(foot_hb)

	var btn_reset := Button.new()
	btn_reset.text = "Khôi phục Mặc định"
	btn_reset.custom_minimum_size = Vector2(0, 34)
	UITheme.style_button(btn_reset, UITheme.COL_BG_ELEVATED, UITheme.COL_WARN, 12)
	btn_reset.pressed.connect(_on_reset_defaults)
	foot_hb.add_child(btn_reset)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot_hb.add_child(spacer)

	var btn_apply := Button.new()
	btn_apply.text = "Lưu & Đóng"
	btn_apply.custom_minimum_size = Vector2(130, 34)
	UITheme.style_primary_cta(btn_apply, 13)
	btn_apply.pressed.connect(close_modal)
	foot_hb.add_child(btn_apply)


func _make_section_box(title_txt: String) -> PanelContainer:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UITheme.Fx.make_glass_style(UITheme.COL_BG_SLOT, Color(UITheme.COL_BORDER, 0.65), 1, 11, 9, 4, 2, 1.0, 0.25))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	box.add_child(vb)

	var lbl := Label.new()
	lbl.text = title_txt
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", UITheme.COL_FOCUS_LIGHT)
	vb.add_child(lbl)

	box.set_meta("content_vb", vb)
	return box


func _make_slider_row(label_txt: String, min_v: float, max_v: float, init_v: float) -> Dictionary:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)

	var lbl := Label.new()
	lbl.text = label_txt
	lbl.custom_minimum_size = Vector2(175, 0)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_PRIMARY)
	hb.add_child(lbl)

	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = 1.0
	slider.value = init_v
	slider.custom_minimum_size = Vector2(170, 22)
	slider.focus_mode = Control.FOCUS_NONE
	hb.add_child(slider)

	var val_lbl := Label.new()
	val_lbl.text = "%d%%" % int(round(init_v))
	val_lbl.custom_minimum_size = Vector2(44, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val_lbl.add_theme_font_size_override("font_size", 12)
	val_lbl.add_theme_color_override("font_color", UITheme.COL_FOCUS_LIGHT)
	UITheme.apply_mono_font(val_lbl)
	hb.add_child(val_lbl)

	return { "row": hb, "slider": slider, "value_label": val_lbl }


func _sync_controls_from_state() -> void:
	if not _ui_built:
		return
	_updating_ui = true
	_slider_master.value = _master_pct
	_lbl_master.text = "%d%%" % int(round(_master_pct))
	_slider_sfx.value = _sfx_pct
	_lbl_sfx.text = "%d%%" % int(round(_sfx_pct))
	_slider_bgm.value = _bgm_pct
	_lbl_bgm.text = "%d%%" % int(round(_bgm_pct))
	_chk_mute.button_pressed = _muted
	_chk_shake.button_pressed = _screen_shake
	_chk_fullscreen.button_pressed = _fullscreen
	_chk_freecam.button_pressed = _free_cam_default
	if _chk_glow != null:
		_chk_glow.button_pressed = _glow_enabled
	if _chk_gloss_pbr != null:
		_chk_gloss_pbr.button_pressed = _gloss_pbr
	_sync_ui_scale_buttons()
	_updating_ui = false


func _on_master_changed(v: float) -> void:
	if _updating_ui:
		return
	_master_pct = v
	_lbl_master.text = "%d%%" % int(round(v))
	_apply_audio_settings()
	settings_applied.emit(get_settings_dict())


func _on_sfx_changed(v: float) -> void:
	if _updating_ui:
		return
	_sfx_pct = v
	_lbl_sfx.text = "%d%%" % int(round(v))
	_apply_audio_settings()
	settings_applied.emit(get_settings_dict())


func _on_bgm_changed(v: float) -> void:
	if _updating_ui:
		return
	_bgm_pct = v
	_lbl_bgm.text = "%d%%" % int(round(v))
	_apply_audio_settings()
	settings_applied.emit(get_settings_dict())


func _on_mute_toggled(pressed: bool) -> void:
	if _updating_ui:
		return
	_muted = pressed
	_apply_audio_settings()
	settings_applied.emit(get_settings_dict())


func _on_shake_toggled(pressed: bool) -> void:
	if _updating_ui:
		return
	_screen_shake = pressed
	_apply_to_bound_systems()
	settings_applied.emit(get_settings_dict())


func _on_fullscreen_toggled(pressed: bool) -> void:
	if _updating_ui:
		return
	_fullscreen = pressed
	_apply_display_settings()
	settings_applied.emit(get_settings_dict())


func _on_freecam_toggled(pressed: bool) -> void:
	if _updating_ui:
		return
	_free_cam_default = pressed
	_apply_to_bound_systems()
	settings_applied.emit(get_settings_dict())


func _on_glow_toggled(pressed: bool) -> void:
	if _updating_ui:
		return
	_glow_enabled = pressed
	settings_applied.emit(get_settings_dict())


func _on_gloss_pbr_toggled(pressed: bool) -> void:
	if _updating_ui:
		return
	_gloss_pbr = pressed
	gloss_pbr_toggled.emit(pressed)
	settings_applied.emit(get_settings_dict())


func _sanitize_ui_scale(val: float) -> float:
	if val >= 1.22:
		return 1.30
	if val >= 1.07:
		return 1.15
	return 1.0


func _on_ui_scale_selected(s_val: float) -> void:
	if _updating_ui:
		return
	_ui_scale = _sanitize_ui_scale(s_val)
	_sync_ui_scale_buttons()
	settings_applied.emit(get_settings_dict())


func _sync_ui_scale_buttons() -> void:
	for k_var: Variant in _ui_scale_btns.keys():
		var s_val: float = float(k_var)
		var btn: Button = _ui_scale_btns[k_var] as Button
		if btn == null:
			continue
		var is_act: bool = is_equal_approx(s_val, _ui_scale)
		btn.button_pressed = is_act
		btn.add_theme_stylebox_override(
			"normal",
			UITheme.make_flat_style(Color("#192D2B") if is_act else UITheme.COL_BG_ELEVATED, UITheme.COL_OK if is_act else UITheme.COL_BORDER, 2 if is_act else 1, 6, 3)
		)
		btn.add_theme_color_override("font_color", UITheme.COL_OK_TEXT if is_act else UITheme.COL_TEXT_PRIMARY)


func _on_reset_defaults() -> void:
	_master_pct = 85.0
	_sfx_pct = 90.0
	_bgm_pct = 80.0
	_muted = false
	_screen_shake = true
	_fullscreen = false
	_free_cam_default = false
	_glow_enabled = true
	_gloss_pbr = true
	_ui_scale = 1.0
	_sync_controls_from_state()
	_apply_all_settings(true)
	gloss_pbr_toggled.emit(true)
	save_settings()


func _apply_all_settings(apply_display: bool) -> void:
	_apply_audio_settings()
	_apply_to_bound_systems()
	if apply_display:
		_apply_display_settings()
	settings_applied.emit(get_settings_dict())


func _apply_audio_settings() -> void:
	_set_bus_pct("Master", _master_pct)
	_set_bus_pct("SFX", _sfx_pct)
	_set_bus_pct("UI", _sfx_pct)
	_set_bus_pct("Ambience", _bgm_pct)

	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, _muted)
	if _audio != null and is_instance_valid(_audio):
		_audio.set_muted(_muted)


func _set_bus_pct(bus_name: String, pct: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var lin: float = clampf(pct / 100.0, 0.0, 1.0)
	AudioServer.set_bus_volume_db(idx, -80.0 if lin <= 0.001 else linear_to_db(lin))
	AudioServer.set_bus_mute(idx, lin <= 0.001)


func _apply_to_bound_systems() -> void:
	if _audio != null and is_instance_valid(_audio):
		_audio.set_muted(_muted)
	if _camera != null and is_instance_valid(_camera):
		_camera.shake_enabled = _screen_shake
		_camera.set_free_cam(_free_cam_default)


func _apply_display_settings() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var target_mode: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_FULLSCREEN if _fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != target_mode:
		DisplayServer.window_set_mode(target_mode)


func _is_currently_fullscreen() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	var m: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	return m == DisplayServer.WINDOW_MODE_FULLSCREEN or m == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


func _update_responsive_layout() -> void:
	if _card == null:
		return
	var vp: Vector2 = size
	if (vp.x <= 0.0 or vp.y <= 0.0) and is_inside_tree():
		vp = get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(1920.0, 1080.0)
	var max_w: float = minf(520.0, maxf(340.0, vp.x - 40.0))
	_card.custom_minimum_size = Vector2(max_w, 0.0)
