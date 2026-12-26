class_name GameHUD
extends Control

# Responsive Pixel Art Tactical HUD (DESIGN.md v1.1 §2, §6, §7)
# 3 non-overlapping anchored/flex clusters (2-row compact <= 1360px, 3-cluster top band >= 1440px)
# Strict min_w_0 / min_h_0 anti-overflow across 1280x720, 1920x1080, 2560x1080.

signal tech_tree_toggled
signal xray_toggled
signal pause_toggled
signal save_requested
signal menu_requested
signal mute_toggled
signal call_wave_requested
signal settings_requested
signal minimap_toggled
signal freecam_toggled
signal auto_combat_toggled

# Palette aliases preserved for callers (e.g. main.gd, input_controller.gd)
const COL_BG_PANEL := UITheme.COL_BG_PANEL
const COL_BG_ELEVATED := UITheme.COL_BG_ELEVATED
const COL_BG_SLOT := UITheme.COL_BG_SLOT
const COL_BORDER := UITheme.COL_BORDER
const COL_FOCUS := UITheme.COL_FOCUS
const COL_TEXT_PRIMARY := UITheme.COL_TEXT_PRIMARY
const COL_TEXT_SECONDARY := UITheme.COL_TEXT_SECONDARY
const COL_TEXT_MUTED := UITheme.COL_TEXT_MUTED
const COL_OK := UITheme.COL_OK
const COL_WARN := UITheme.COL_WARN
const COL_ERR := UITheme.COL_ERR
const COL_POWER := UITheme.COL_POWER
const COL_FLUID := UITheme.COL_FLUID

const KEY_RESOURCES: Array[String] = [
	"wood", "stone", "iron_ore", "iron_ingot", "copper_ingot", "coal", "steel", "concrete"
]

var world: SimWorld = null
var _paused: bool = false
var _xray_active: bool = false
var _muted: bool = false
var _freecam_active: bool = false
var _auto_combat_active: bool = true
var _rts_selection_count: int = 0
var _ui_built: bool = false

var _last_vp_size: Vector2 = Vector2(1920.0, 1080.0)
var _top_bar_bottom: float = 64.0

var _pause_border: Panel = null
var _pause_banner: PanelContainer = null
var _top_stage: Control = null

var _cluster_left: PanelContainer = null
var _res_grid: GridContainer = null
var _res_labels: Dictionary = {} # res_id -> Label
var _cap_label: Label = null
var _expand_btn: Button = null

var _cluster_center: PanelContainer = null
var _center_grid: GridContainer = null
var _power_label: Label = null
var _brownout_pill: PanelContainer = null
var _wave_label: Label = null
var _wave_dir_label: Label = null
var _call_wave_btn: Button = null
var _unit_cap_label: Label = null
var _rts_sel_label: Label = null
var _btn_auto_combat: Button = null

var _cluster_right: PanelContainer = null
var _right_grid: GridContainer = null
var _btn_tech: Button = null
var _btn_xray: Button = null
var _btn_map: Button = null
var _btn_pause: Button = null
var _btn_sys_menu: Button = null
var _system_popover: PanelContainer = null
var _btn_freecam: Button = null
var _btn_mute: Button = null
var _btn_save: Button = null
var _btn_settings: Button = null
var _btn_menu: Button = null

var _core_popup: PanelContainer = null
var _core_popup_scroll: ScrollContainer = null
var _core_popup_grid: GridContainer = null

var _toast_panel: PanelContainer = null
var _toast_label: Label = null
var _toast_ttl: float = 0.0
var _ready_tech_count: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UITheme.apply_theme(self)
	_ensure_built()
	if not resized.is_connected(_on_self_resized):
		resized.connect(_on_self_resized)
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_self_resized):
		vp.size_changed.connect(_on_self_resized)
	update_layout_for_viewport(_get_vp_size())


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		if not is_visible_in_tree():
			close_popups()


func _input(event: InputEvent) -> void:
	if not _ui_built or not is_visible_in_tree():
		return
	if _system_popover != null and _system_popover.visible:
		if event is InputEventKey:
			var kev: InputEventKey = event as InputEventKey
			if kev.pressed and not kev.echo and kev.keycode == KEY_ESCAPE:
				_close_system_popover()
				var vp: Viewport = get_viewport()
				if vp != null:
					vp.set_input_as_handled()
				return
		elif event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.pressed:
				var in_pop: bool = _system_popover.get_global_rect().has_point(mb.position)
				var in_btn: bool = _btn_sys_menu != null and _btn_sys_menu.get_global_rect().has_point(mb.position)
				if not in_pop and not in_btn:
					_close_system_popover()


func close_popups() -> void:
	_close_system_popover()
	if _core_popup != null:
		_core_popup.visible = false


func set_world(p_world: SimWorld) -> void:
	world = p_world
	_ensure_built()
	if world != null:
		if not world.core_inventory_changed.is_connected(_on_core_changed):
			world.core_inventory_changed.connect(_on_core_changed)
		if not world.power_grid_changed.is_connected(_on_power_changed):
			world.power_grid_changed.connect(_on_power_changed)
		if not world.wave_state_changed.is_connected(_on_wave_changed):
			world.wave_state_changed.connect(_on_wave_changed)
		if not world.tech_node_revealed.is_connected(_on_tech_changed):
			world.tech_node_revealed.connect(_on_tech_changed)
		if not world.tech_node_unlocked.is_connected(_on_tech_changed):
			world.tech_node_unlocked.connect(_on_tech_changed)
		refresh_all()


func set_paused_state(paused: bool) -> void:
	_paused = paused
	_ensure_built()
	_pause_border.visible = _paused
	_pause_banner.visible = _paused
	_btn_pause.text = "▶" if _paused else "⏸"
	_btn_pause.tooltip_text = "Tiếp tục chiến thuật [Space]" if _paused else "Tạm dừng chiến thuật [Space]"
	UITheme.style_button(_btn_pause, UITheme.COL_BG_ELEVATED, UITheme.COL_FLUID if _paused else UITheme.COL_BORDER, 12)
	_apply_compact_toolbar_padding(_btn_pause)
	if _paused:
		_btn_pause.add_theme_stylebox_override("normal", UITheme.make_button_style(UITheme.COL_BG_ELEVATED, UITheme.COL_FLUID, 2, 6, 4))
	_update_overlay_anchors(_last_vp_size)


func set_xray_state(active: bool) -> void:
	_xray_active = active
	_ensure_built()
	_btn_xray.button_pressed = active
	_style_toggle_button(_btn_xray, active, UITheme.COL_FLUID, 6, 4)


func set_mute_state(muted: bool) -> void:
	_muted = muted
	_ensure_built()
	_btn_mute.text = "Âm thanh: Tắt" if _muted else "Âm thanh: Bật"
	_style_toggle_button(_btn_mute, _muted, UITheme.COL_WARN)


func set_freecam_state(is_free: bool) -> void:
	_freecam_active = is_free
	_ensure_built()
	_btn_freecam.text = "Cam: Tự do [V]" if _freecam_active else "Cam: Theo Drone [V]"
	_btn_freecam.button_pressed = _freecam_active
	_style_toggle_button(_btn_freecam, _freecam_active, UITheme.COL_FOCUS)


func set_auto_combat_state(enabled: bool) -> void:
	_auto_combat_active = enabled
	_ensure_built()
	_btn_auto_combat.text = "[Q] Tự bắn: Bật" if _auto_combat_active else "[Q] Tự bắn: Tắt"
	_btn_auto_combat.button_pressed = _auto_combat_active
	_style_toggle_button(_btn_auto_combat, _auto_combat_active, UITheme.COL_OK)
	_relayout_clusters(_last_vp_size)


func set_rts_selection_count(count: int) -> void:
	_rts_selection_count = maxi(0, count)
	_ensure_built()
	if _rts_selection_count > 0:
		_rts_sel_label.text = "Đang chọn: %d" % _rts_selection_count
		_rts_sel_label.visible = true
	else:
		_rts_sel_label.visible = false
	_relayout_clusters(_last_vp_size)


func update_layout_for_viewport(vp_size: Vector2) -> void:
	_ensure_built()
	var vp: Vector2 = vp_size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(1920.0, 1080.0)
	_last_vp_size = vp

	var two_row: bool = vp.x <= 1360.0 or vp.x < 1440.0
	var ultrawide: bool = vp.x >= 2200.0

	_res_grid.columns = 8 if ultrawide else 4
	_center_grid.columns = 2 if (two_row or ultrawide) else 1
	_right_grid.columns = 5

	_relayout_clusters(vp)


func get_top_bar_bottom() -> float:
	return _top_bar_bottom


func show_toast(msg: String, col: Color = UITheme.COL_FOCUS) -> void:
	_ensure_built()
	_toast_label.text = msg
	_toast_label.add_theme_color_override("font_color", col)
	_toast_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COL_BG_PANEL, col, 1, 12, 5))
	_toast_panel.visible = true
	_toast_ttl = 2.6
	_update_overlay_anchors(_last_vp_size)


func _process(delta: float) -> void:
	if _toast_ttl > 0.0:
		_toast_ttl -= delta
		if _toast_ttl <= 0.0 and _toast_panel != null:
			_toast_panel.visible = false
	if world != null:
		refresh_dynamic_status()


func refresh_all() -> void:
	if world == null:
		return
	_refresh_core_display()
	_on_power_changed(world.get_power_summary())
	refresh_dynamic_status()
	_refresh_tech_badge()


func refresh_dynamic_status() -> void:
	if world == null or not _ui_built:
		return
	var layout_dirty: bool = false
	if world.combat_system != null:
		if world.combat_system.has_method("get_combat_snapshot"):
			var snap: Dictionary = world.combat_system.call("get_combat_snapshot") as Dictionary
			var w_idx: int = int(snap.get("wave_index", 0))
			var cd: float = float(snap.get("wave_countdown", 0.0))
			var active_e: int = int(snap.get("active_enemies", 0))
			var has_radar: bool = bool(snap.get("has_radar", false))
			var max_w: int = 15
			if active_e > 0:
				_wave_label.text = "Sóng %d/%d · Địch: %d" % [maxi(1, w_idx), max_w, active_e]
				_wave_label.add_theme_color_override("font_color", UITheme.COL_ERR)
			else:
				var secs: int = maxi(0, int(ceil(cd)))
				_wave_label.text = "Sóng %d/%d · %02d:%02d" % [w_idx + 1, max_w, secs / 60, secs % 60]
				_wave_label.add_theme_color_override("font_color", UITheme.COL_TEXT_PRIMARY)

			var dir_v: Variant = snap.get("next_wave_direction", Vector2i.ZERO)
			var show_dir: bool = (has_radar or active_e > 0) and dir_v is Vector2i and (dir_v as Vector2i) != Vector2i.ZERO
			if show_dir:
				var dir_txt: String = "Hướng: %s" % _dir_name_vi(dir_v as Vector2i)
				if not _wave_dir_label.visible or _wave_dir_label.text != dir_txt:
					_wave_dir_label.text = dir_txt
					_wave_dir_label.visible = true
					layout_dirty = true
			elif _wave_dir_label.visible:
				_wave_dir_label.visible = false
				layout_dirty = true

		if world.combat_system.has_method("get_unit_cap_summary"):
			var u_sum: Dictionary = world.combat_system.call("get_unit_cap_summary") as Dictionary
			_unit_cap_label.text = "Quân: %d/%d" % [int(u_sum.get("count", 0)), int(u_sum.get("cap", 4))]

	if layout_dirty:
		_relayout_clusters(_last_vp_size)


func _ensure_built() -> void:
	if _ui_built:
		return
	_ui_built = true

	# 1. Tactical Pause 2px #38BDF8 Screen Border (alpha 60%)
	_pause_border = Panel.new()
	_pause_border.name = "TacticalPauseBorder"
	_pause_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_border.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var border_sb := StyleBoxFlat.new()
	border_sb.bg_color = Color(0, 0, 0, 0)
	border_sb.border_color = Color(UITheme.COL_FLUID, 0.60)
	border_sb.set_border_width_all(2)
	border_sb.anti_aliasing = false
	_pause_border.add_theme_stylebox_override("panel", border_sb)
	_pause_border.visible = false
	add_child(_pause_border)

	# 2. Top Clusters Stage (strict zero-overlap positioning)
	_top_stage = Control.new()
	_top_stage.name = "TopHUDStage"
	_top_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_stage.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_top_stage.custom_minimum_size = Vector2.ZERO
	add_child(_top_stage)

	# --- Cluster Left: Core Resources ---
	_cluster_left = PanelContainer.new()
	_cluster_left.name = "ClusterLeftCore"
	_cluster_left.custom_minimum_size = Vector2.ZERO
	_cluster_left.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COL_BG_PANEL, UITheme.COL_BORDER, 1, 8, 5))
	_top_stage.add_child(_cluster_left)

	var left_hb := HBoxContainer.new()
	left_hb.add_theme_constant_override("separation", 6)
	left_hb.custom_minimum_size = Vector2.ZERO
	_cluster_left.add_child(left_hb)

	_res_grid = GridContainer.new()
	_res_grid.columns = 4
	_res_grid.add_theme_constant_override("h_separation", 8)
	_res_grid.add_theme_constant_override("v_separation", 2)
	_res_grid.custom_minimum_size = Vector2.ZERO
	left_hb.add_child(_res_grid)

	for rid: String in KEY_RESOURCES:
		var slot := HBoxContainer.new()
		slot.add_theme_constant_override("separation", 3)
		slot.custom_minimum_size = Vector2.ZERO
		var icon_rect := TextureRect.new()
		icon_rect.custom_minimum_size = Vector2(16, 16)
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon_rect.texture = UITheme.load_icon("res://assets/icons/resources/%s.png" % rid)
		slot.add_child(icon_rect)

		var lbl := Label.new()
		lbl.text = "0"
		lbl.custom_minimum_size = Vector2(28, 0)
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_PRIMARY)
		UITheme.apply_mono_font(lbl)
		slot.add_child(lbl)
		_res_labels[rid] = lbl
		_res_grid.add_child(slot)

	var left_meta := VBoxContainer.new()
	left_meta.add_theme_constant_override("separation", 2)
	left_meta.alignment = BoxContainer.ALIGNMENT_CENTER
	left_hb.add_child(left_meta)

	_cap_label = Label.new()
	_cap_label.text = "/1000"
	_cap_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cap_label.add_theme_font_size_override("font_size", 11)
	_cap_label.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)
	UITheme.apply_mono_font(_cap_label)
	left_meta.add_child(_cap_label)

	_expand_btn = Button.new()
	_expand_btn.text = "Kho [+]"
	_expand_btn.tooltip_text = "Mở kho tổng hợp toàn bộ 54 tài nguyên trong C1 Core"
	UITheme.style_button(_expand_btn, UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER, 11)
	_expand_btn.pressed.connect(_toggle_core_popup)
	left_meta.add_child(_expand_btn)

	# --- Cluster Center: Power, Wave, RTS & Drone ---
	_cluster_center = PanelContainer.new()
	_cluster_center.name = "ClusterCenterTactical"
	_cluster_center.custom_minimum_size = Vector2.ZERO
	_cluster_center.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COL_BG_PANEL, UITheme.COL_BORDER, 1, 8, 5))
	_top_stage.add_child(_cluster_center)

	_center_grid = GridContainer.new()
	_center_grid.columns = 1
	_center_grid.add_theme_constant_override("h_separation", 8)
	_center_grid.add_theme_constant_override("v_separation", 3)
	_center_grid.custom_minimum_size = Vector2.ZERO
	_cluster_center.add_child(_center_grid)

	var center_row1 := HBoxContainer.new()
	center_row1.add_theme_constant_override("separation", 6)
	center_row1.alignment = BoxContainer.ALIGNMENT_CENTER
	_center_grid.add_child(center_row1)

	_power_label = Label.new()
	_power_label.text = "⚡ 0/0 kW (100%)"
	_power_label.add_theme_font_size_override("font_size", 12)
	_power_label.add_theme_color_override("font_color", UITheme.COL_POWER)
	UITheme.apply_mono_font(_power_label)
	center_row1.add_child(_power_label)

	_brownout_pill = PanelContainer.new()
	_brownout_pill.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COL_BG_SLOT, UITheme.COL_WARN, 1, 5, 1))
	_brownout_pill.visible = false
	var br_lbl := Label.new()
	br_lbl.text = "SỤT ÁP"
	br_lbl.add_theme_font_size_override("font_size", 11)
	br_lbl.add_theme_color_override("font_color", UITheme.COL_WARN)
	_brownout_pill.add_child(br_lbl)
	center_row1.add_child(_brownout_pill)

	var sep1 := ColorRect.new()
	sep1.color = UITheme.COL_BORDER
	sep1.custom_minimum_size = Vector2(1, 16)
	sep1.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center_row1.add_child(sep1)

	_wave_label = Label.new()
	_wave_label.text = "Sóng 1/15 · 01:00"
	_wave_label.add_theme_font_size_override("font_size", 12)
	_wave_label.add_theme_color_override("font_color", UITheme.COL_TEXT_PRIMARY)
	UITheme.apply_mono_font(_wave_label)
	center_row1.add_child(_wave_label)

	_call_wave_btn = Button.new()
	_call_wave_btn.text = "Gọi Sóng"
	_call_wave_btn.tooltip_text = "Gọi sóng địch kế tiếp sớm hơn"
	UITheme.style_button(_call_wave_btn, UITheme.COL_BG_ELEVATED, UITheme.COL_WARN, 11)
	_call_wave_btn.pressed.connect(func() -> void: call_wave_requested.emit())
	center_row1.add_child(_call_wave_btn)

	var center_row2 := HBoxContainer.new()
	center_row2.add_theme_constant_override("separation", 8)
	center_row2.alignment = BoxContainer.ALIGNMENT_CENTER
	_center_grid.add_child(center_row2)

	_wave_dir_label = Label.new()
	_wave_dir_label.text = ""
	_wave_dir_label.add_theme_font_size_override("font_size", 11)
	_wave_dir_label.add_theme_color_override("font_color", UITheme.COL_WARN)
	_wave_dir_label.visible = false
	center_row2.add_child(_wave_dir_label)

	_unit_cap_label = Label.new()
	_unit_cap_label.text = "Quân: 0/4"
	_unit_cap_label.add_theme_font_size_override("font_size", 12)
	_unit_cap_label.add_theme_color_override("font_color", UITheme.COL_FLUID)
	UITheme.apply_mono_font(_unit_cap_label)
	center_row2.add_child(_unit_cap_label)

	_rts_sel_label = Label.new()
	_rts_sel_label.text = "Đang chọn: 0"
	_rts_sel_label.add_theme_font_size_override("font_size", 11)
	_rts_sel_label.add_theme_color_override("font_color", UITheme.COL_OK)
	_rts_sel_label.visible = false
	UITheme.apply_mono_font(_rts_sel_label)
	center_row2.add_child(_rts_sel_label)

	_btn_auto_combat = Button.new()
	_btn_auto_combat.text = "[Q] Tự bắn: Bật"
	_btn_auto_combat.toggle_mode = true
	_btn_auto_combat.button_pressed = true
	_btn_auto_combat.tooltip_text = "Bật/tắt hỗ trợ chiến đấu tự động cho Drone người chơi [Q]"
	UITheme.style_button(_btn_auto_combat, UITheme.COL_BG_ELEVATED, UITheme.COL_OK, 11)
	_btn_auto_combat.pressed.connect(func() -> void: auto_combat_toggled.emit())
	center_row2.add_child(_btn_auto_combat)

	# --- Cluster Right: Compact 5-Button Tactical Toolbar ---
	_cluster_right = PanelContainer.new()
	_cluster_right.name = "ClusterRightToolbar"
	_cluster_right.custom_minimum_size = Vector2.ZERO
	_cluster_right.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COL_BG_PANEL, UITheme.COL_BORDER, 1, 6, 5))
	_top_stage.add_child(_cluster_right)

	_right_grid = GridContainer.new()
	_right_grid.columns = 5
	_right_grid.add_theme_constant_override("h_separation", 4)
	_right_grid.add_theme_constant_override("v_separation", 3)
	_right_grid.custom_minimum_size = Vector2.ZERO
	_cluster_right.add_child(_right_grid)

	_btn_tech = _make_compact_toolbar_btn("CN[T]", "Mở Cây Công nghệ & Cơ sở dữ liệu [T]", UITheme.COL_BORDER, Vector2(46, 30), 11)
	UITheme.apply_mono_font(_btn_tech)
	_btn_tech.pressed.connect(func() -> void: tech_tree_toggled.emit())
	_right_grid.add_child(_btn_tech)

	_btn_xray = _make_compact_toolbar_btn("Ống", "Soi lớp Ống dẫn ngầm [Tab]", UITheme.COL_BORDER, Vector2(36, 30), 11)
	_btn_xray.toggle_mode = true
	_btn_xray.pressed.connect(func() -> void: xray_toggled.emit())
	_right_grid.add_child(_btn_xray)

	_btn_map = _make_compact_toolbar_btn("Map", "Bản đồ chiến thuật [M]", UITheme.COL_BORDER, Vector2(38, 30), 11)
	_btn_map.pressed.connect(func() -> void: minimap_toggled.emit())
	_right_grid.add_child(_btn_map)

	_btn_pause = _make_compact_toolbar_btn("⏸", "Tạm dừng chiến thuật [Space]", UITheme.COL_BORDER, Vector2(32, 30), 12)
	_btn_pause.pressed.connect(func() -> void: pause_toggled.emit())
	_right_grid.add_child(_btn_pause)

	_btn_sys_menu = _make_compact_toolbar_btn("⚙", "Menu Hệ thống: Lưu, Cài đặt, Âm thanh, Cam, Menu", UITheme.COL_BORDER, Vector2(32, 30), 13)
	_btn_sys_menu.pressed.connect(_toggle_system_popover)
	_right_grid.add_child(_btn_sys_menu)

	# System Menu Popover (anchored under right cluster)
	_system_popover = PanelContainer.new()
	_system_popover.name = "SystemMenuPopover"
	_system_popover.z_index = 25
	_system_popover.mouse_filter = Control.MOUSE_FILTER_STOP
	_system_popover.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_system_popover.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COL_BG_PANEL, UITheme.COL_FOCUS, 1, 8, 8))
	_system_popover.visible = false
	add_child(_system_popover)

	var sys_vb := VBoxContainer.new()
	sys_vb.add_theme_constant_override("separation", 4)
	_system_popover.add_child(sys_vb)

	_btn_save = _make_toolbar_btn("Lưu Game", "Lưu tiến trình ván chơi hiện tại", UITheme.COL_BORDER)
	_btn_save.custom_minimum_size = Vector2(180, 28)
	_btn_save.pressed.connect(func() -> void:
		_close_system_popover()
		save_requested.emit()
	)
	sys_vb.add_child(_btn_save)

	_btn_settings = _make_toolbar_btn("Cài Đặt", "Mở bảng Cài đặt âm thanh & hiển thị", UITheme.COL_BORDER)
	_btn_settings.custom_minimum_size = Vector2(180, 28)
	_btn_settings.pressed.connect(func() -> void:
		_close_system_popover()
		settings_requested.emit()
	)
	sys_vb.add_child(_btn_settings)

	_btn_mute = _make_toolbar_btn("Âm thanh: Bật", "Bật/tắt âm thanh nhanh", UITheme.COL_BORDER)
	_btn_mute.custom_minimum_size = Vector2(180, 28)
	_btn_mute.pressed.connect(func() -> void:
		_close_system_popover()
		mute_toggled.emit()
	)
	sys_vb.add_child(_btn_mute)

	_btn_freecam = _make_toolbar_btn("Cam: Theo Drone [V]", "Chuyển Camera Tự do / Theo Drone [V]", UITheme.COL_BORDER)
	_btn_freecam.custom_minimum_size = Vector2(180, 28)
	_btn_freecam.toggle_mode = true
	_btn_freecam.pressed.connect(func() -> void:
		_close_system_popover()
		freecam_toggled.emit()
	)
	sys_vb.add_child(_btn_freecam)

	_btn_menu = _make_toolbar_btn("Về Menu Chính [Esc]", "Mở Menu tạm dừng / hệ thống [Esc]", UITheme.COL_ERR)
	_btn_menu.custom_minimum_size = Vector2(180, 28)
	_btn_menu.pressed.connect(func() -> void:
		_close_system_popover()
		menu_requested.emit()
	)
	sys_vb.add_child(_btn_menu)

	# 3. Tactical Pause Banner
	_pause_banner = PanelContainer.new()
	_pause_banner.name = "TacticalPauseBanner"
	_pause_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_pause_banner.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COL_BG_PANEL, UITheme.COL_FLUID, 2, 14, 4))
	_pause_banner.visible = false
	var p_lbl := Label.new()
	p_lbl.text = "TẠM DỪNG CHIẾN THUẬT"
	p_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_lbl.add_theme_font_size_override("font_size", 13)
	p_lbl.add_theme_color_override("font_color", UITheme.COL_FLUID)
	_pause_banner.add_child(p_lbl)
	add_child(_pause_banner)

	# 4. Expandable All-54 Core Inventory Drawer
	_core_popup = PanelContainer.new()
	_core_popup.name = "CoreInventoryPopup"
	_core_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	_core_popup.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_core_popup.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COL_BG_PANEL, UITheme.COL_FOCUS, 1, 10, 8))
	_core_popup.visible = false
	add_child(_core_popup)

	var pop_vb := VBoxContainer.new()
	pop_vb.add_theme_constant_override("separation", 6)
	pop_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pop_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pop_vb.custom_minimum_size = Vector2.ZERO
	_core_popup.add_child(pop_vb)

	var pop_hdr := HBoxContainer.new()
	var pop_title := Label.new()
	pop_title.text = "Kho Trung Tâm (C1 Core · 54 Tài nguyên)"
	pop_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pop_title.add_theme_font_size_override("font_size", 14)
	pop_title.add_theme_color_override("font_color", UITheme.COL_TEXT_PRIMARY)
	pop_hdr.add_child(pop_title)
	var pop_close := Button.new()
	pop_close.text = "Đóng"
	UITheme.style_button(pop_close, UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER, 11)
	pop_close.pressed.connect(func() -> void: _core_popup.visible = false)
	pop_hdr.add_child(pop_close)
	pop_vb.add_child(pop_hdr)

	_core_popup_scroll = ScrollContainer.new()
	_core_popup_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_core_popup_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_core_popup_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_core_popup_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_core_popup_scroll.custom_minimum_size = Vector2.ZERO
	pop_vb.add_child(_core_popup_scroll)

	_core_popup_grid = GridContainer.new()
	_core_popup_grid.columns = 3
	_core_popup_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_core_popup_grid.add_theme_constant_override("h_separation", 8)
	_core_popup_grid.add_theme_constant_override("v_separation", 3)
	_core_popup_scroll.add_child(_core_popup_grid)

	# 5. Toast feedback panel
	_toast_panel = PanelContainer.new()
	_toast_panel.name = "ToastPanel"
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COL_BG_PANEL, UITheme.COL_FOCUS, 1, 12, 5))
	_toast_panel.visible = false
	add_child(_toast_panel)

	_toast_label = Label.new()
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 13)
	_toast_panel.add_child(_toast_label)

	set_auto_combat_state(_auto_combat_active)
	set_freecam_state(_freecam_active)


func _relayout_clusters(vp_size: Vector2) -> void:
	if not _ui_built or _cluster_left == null:
		return
	var vp: Vector2 = vp_size if (vp_size.x > 0.0 and vp_size.y > 0.0) else Vector2(1920.0, 1080.0)
	var margin_x: float = 8.0
	var top_y: float = 6.0
	var gap_x: float = 8.0
	var gap_y: float = 4.0

	var l_min: Vector2 = _cluster_left.get_combined_minimum_size()
	var c_min: Vector2 = _cluster_center.get_combined_minimum_size()
	var r_min: Vector2 = _cluster_right.get_combined_minimum_size()

	var two_row: bool = vp.x < 1440.0
	var avail_w: float = maxf(320.0, vp.x - margin_x * 2.0)

	if not two_row and (l_min.x + c_min.x + r_min.x + gap_x * 2.0 > avail_w):
		two_row = true

	if two_row:
		var lw: float = minf(l_min.x, avail_w * 0.50)
		var rw: float = minf(r_min.x, avail_w - lw - gap_x)
		_cluster_left.position = Vector2(margin_x, top_y)
		_cluster_left.size = Vector2(lw, l_min.y)

		_cluster_right.position = Vector2(vp.x - margin_x - rw, top_y)
		_cluster_right.size = Vector2(rw, r_min.y)

		var row1_h: float = maxf(l_min.y, r_min.y)
		var cw: float = minf(c_min.x, avail_w)
		_cluster_center.position = Vector2(maxf(margin_x, (vp.x - cw) * 0.5), top_y + row1_h + gap_y)
		_cluster_center.size = Vector2(cw, c_min.y)

		_top_bar_bottom = top_y + row1_h + gap_y + c_min.y
	else:
		_cluster_left.position = Vector2(margin_x, top_y)
		_cluster_left.size = l_min

		_cluster_right.position = Vector2(vp.x - margin_x - r_min.x, top_y)
		_cluster_right.size = r_min

		var mid_left: float = margin_x + l_min.x + gap_x
		var mid_right: float = vp.x - margin_x - r_min.x - gap_x
		var cw: float = minf(c_min.x, maxf(120.0, mid_right - mid_left))
		var ideal_cx: float = clampf((vp.x - cw) * 0.5, mid_left, maxf(mid_left, mid_right - cw))
		_cluster_center.position = Vector2(ideal_cx, top_y)
		_cluster_center.size = Vector2(cw, c_min.y)

		_top_bar_bottom = top_y + maxf(l_min.y, maxf(c_min.y, r_min.y))

	_top_stage.custom_minimum_size = Vector2(0.0, _top_bar_bottom)
	_top_stage.offset_bottom = _top_bar_bottom
	_update_overlay_anchors(vp)


func _update_overlay_anchors(vp_size: Vector2) -> void:
	if not _ui_built:
		return
	var banner_top: float = _top_bar_bottom + 6.0
	_pause_banner.offset_left = -140.0
	_pause_banner.offset_right = 140.0
	_pause_banner.offset_top = banner_top
	_pause_banner.offset_bottom = banner_top + 30.0

	var toast_top: float = banner_top + 36.0
	_toast_panel.offset_left = -240.0
	_toast_panel.offset_right = 240.0
	_toast_panel.offset_top = toast_top
	_toast_panel.offset_bottom = toast_top + 30.0

	var pop_top: float = _top_bar_bottom + 6.0
	var max_pop_h: float = clampf(vp_size.y - pop_top - 148.0, 140.0, 470.0)
	var max_pop_w: float = minf(560.0, maxf(300.0, vp_size.x - 24.0))
	_core_popup.offset_left = 8.0
	_core_popup.offset_top = pop_top
	_core_popup.offset_right = 8.0 + max_pop_w
	_core_popup.offset_bottom = pop_top + max_pop_h
	_core_popup.custom_minimum_size = Vector2(max_pop_w, max_pop_h)
	_core_popup.position = Vector2(8.0, pop_top)
	_core_popup.size = Vector2(max_pop_w, max_pop_h)

	if _system_popover != null and _cluster_right != null:
		var sys_w: float = 198.0
		var right_edge: float = _cluster_right.position.x + _cluster_right.size.x
		var sys_x: float = clampf(right_edge - sys_w, 8.0, maxf(8.0, vp_size.x - sys_w - 8.0))
		var sys_y: float = _top_bar_bottom + 6.0
		_system_popover.custom_minimum_size = Vector2(sys_w, 0.0)
		var sys_h: float = _system_popover.get_combined_minimum_size().y
		_system_popover.position = Vector2(sys_x, sys_y)
		_system_popover.size = Vector2(sys_w, sys_h)


func _on_self_resized() -> void:
	update_layout_for_viewport(_get_vp_size())


func _get_vp_size() -> Vector2:
	if size.x > 0.0 and size.y > 0.0:
		return size
	var vp: Viewport = get_viewport()
	if vp != null:
		var r: Rect2 = vp.get_visible_rect()
		if r.size.x > 0.0 and r.size.y > 0.0:
			return r.size
	return Vector2(1920.0, 1080.0)


func _toggle_core_popup() -> void:
	_core_popup.visible = not _core_popup.visible
	if _core_popup.visible:
		_update_overlay_anchors(_last_vp_size)
		_refresh_core_popup()


func _toggle_system_popover() -> void:
	if _system_popover == null:
		return
	_system_popover.visible = not _system_popover.visible
	if _system_popover.visible:
		_update_overlay_anchors(_last_vp_size)
	_style_toggle_button(_btn_sys_menu, _system_popover.visible, UITheme.COL_FOCUS, 6, 4)


func _close_system_popover() -> void:
	if _system_popover != null:
		_system_popover.visible = false
	if _btn_sys_menu != null:
		_style_toggle_button(_btn_sys_menu, false, UITheme.COL_BORDER, 6, 4)


func _refresh_core_display() -> void:
	if world == null:
		return
	var inv: Dictionary = world.get_core_inventory()
	var cap: int = world.get_core_capacity()
	for rid: String in KEY_RESOURCES:
		if _res_labels.has(rid):
			var amt: int = int(inv.get(rid, 0))
			var lbl: Label = _res_labels[rid] as Label
			lbl.text = str(amt)
			lbl.add_theme_color_override("font_color", UITheme.COL_WARN if amt >= cap else UITheme.COL_TEXT_PRIMARY)
	_cap_label.text = "/%d" % cap
	if _core_popup.visible:
		_refresh_core_popup()


func _refresh_core_popup() -> void:
	for c: Node in _core_popup_grid.get_children():
		c.queue_free()
	if world == null:
		return
	var inv: Dictionary = world.get_core_inventory()
	var cap: int = world.get_core_capacity()

	# Show all 54 resources, sorting non-zero items first then alphabetically
	var all_keys: Array[String] = []
	for rid_var: Variant in world.resources_by_id.keys():
		all_keys.append(str(rid_var))
	for inv_k_var: Variant in inv.keys():
		var inv_k: String = str(inv_k_var)
		if not inv_k in all_keys:
			all_keys.append(inv_k)

	all_keys.sort_custom(func(a: String, b: String) -> bool:
		var va: int = int(inv.get(a, 0))
		var vb: int = int(inv.get(b, 0))
		if (va > 0) != (vb > 0):
			return va > 0
		return a < b
	)

	for rid: String in all_keys:
		var amt: int = int(inv.get(rid, 0))
		var r_def: Dictionary = world.resources_by_id.get(rid, {}) as Dictionary
		var name_vi: String = str(r_def.get("name_vi", rid))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.custom_minimum_size = Vector2.ZERO
		var ic := TextureRect.new()
		ic.custom_minimum_size = Vector2(16, 16)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic.texture = UITheme.load_icon("res://assets/icons/resources/%s.png" % rid)
		ic.modulate = Color(1, 1, 1, 1) if amt > 0 else Color(0.65, 0.7, 0.78, 0.55)
		row.add_child(ic)
		var lbl := Label.new()
		lbl.text = "%s: %d" % [name_vi, amt] if amt <= 0 else "%s: %d/%d" % [name_vi, amt, cap]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.clip_text = true
		lbl.custom_minimum_size = Vector2.ZERO
		lbl.add_theme_font_size_override("font_size", 11)
		var col: Color = UITheme.COL_WARN if amt >= cap else (UITheme.COL_TEXT_PRIMARY if amt > 0 else UITheme.COL_TEXT_MUTED)
		lbl.add_theme_color_override("font_color", col)
		row.add_child(lbl)
		_core_popup_grid.add_child(row)


func _on_core_changed(_rid: String, _amt: int, _cap: int) -> void:
	_refresh_core_display()
	_refresh_tech_badge()


func _on_power_changed(summary: Dictionary) -> void:
	if not _ui_built:
		return
	var sup: float = float(summary.get("supply_kw", 0.0))
	var dem: float = float(summary.get("demand_kw", 0.0))
	var eff: int = int(round(float(summary.get("efficiency", 1.0)) * 100.0))
	var stored: int = int(round(float(summary.get("stored_kj", 0.0))))
	var max_kj: int = int(round(float(summary.get("max_kj", 0.0))))
	var brownout: bool = bool(summary.get("is_brownout", false))

	var p_txt: String = "⚡ %d/%d kW (%d%%)" % [int(round(sup)), int(round(dem)), eff]
	if max_kj > 0:
		p_txt += " · %d/%dkJ" % [stored, max_kj]
	var prev_brownout: bool = _brownout_pill.visible
	var prev_len: int = _power_label.text.length()
	_power_label.text = p_txt
	_power_label.add_theme_color_override("font_color", UITheme.COL_ERR if eff < 50 else (UITheme.COL_WARN if brownout else UITheme.COL_POWER))
	_brownout_pill.visible = brownout
	if prev_brownout != brownout or absi(p_txt.length() - prev_len) >= 3:
		_relayout_clusters(_last_vp_size)


func _on_wave_changed(_idx: int, _cd: float, _dir: Vector2i) -> void:
	refresh_dynamic_status()


func _on_tech_changed(_node_id: String) -> void:
	_refresh_tech_badge()


func _refresh_tech_badge() -> void:
	if world == null or not _ui_built:
		return
	var ready_count: int = 0
	for tid_var: Variant in world.revealed_techs.keys():
		var tid: String = str(tid_var)
		if world.unlocked_techs.has(tid):
			continue
		var node: Dictionary = world.tech_nodes_by_id.get(tid, {}) as Dictionary
		var reqs: Array = node.get("requires", []) as Array
		var req_ok: bool = true
		for r_var: Variant in reqs:
			if not world.unlocked_techs.has(str(r_var)):
				req_ok = false
				break
		if not req_ok:
			continue
		var cost: Dictionary = node.get("cost", {}) as Dictionary
		var afford: bool = true
		for rid_var: Variant in cost.keys():
			if int(world.core_inventory.get(str(rid_var), 0)) < int(cost[rid_var]):
				afford = false
				break
		if afford:
			ready_count += 1

	var prev_count: int = _ready_tech_count
	_ready_tech_count = ready_count
	_btn_tech.text = "CN[T](%d)" % ready_count if ready_count > 0 else "CN[T]"
	_style_toggle_button(_btn_tech, ready_count > 0, UITheme.COL_FOCUS, 6, 4)
	if prev_count != ready_count:
		_relayout_clusters(_last_vp_size)


func _dir_name_vi(d: Vector2i) -> String:
	if absf(float(d.x)) >= absf(float(d.y)):
		return "Đông" if d.x > 0 else "Tây"
	return "Nam" if d.y > 0 else "Bắc"


func _make_toolbar_btn(txt: String, tip: String, border: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.tooltip_text = tip
	UITheme.style_button(b, UITheme.COL_BG_ELEVATED, border, 11)
	return b


func _make_compact_toolbar_btn(txt: String, tip: String, border: Color, min_sz: Vector2, font_sz: int) -> Button:
	var b := Button.new()
	b.text = txt
	b.tooltip_text = tip
	b.custom_minimum_size = min_sz
	UITheme.style_button(b, UITheme.COL_BG_ELEVATED, border, font_sz)
	_apply_compact_toolbar_padding(b)
	return b


func _apply_compact_toolbar_padding(b: Button, border: Color = UITheme.COL_BORDER) -> void:
	if b == null:
		return
	b.add_theme_stylebox_override("normal", UITheme.make_button_style(UITheme.COL_BG_ELEVATED, border, 1, 6, 4))
	b.add_theme_stylebox_override("hover", UITheme.make_button_style(UITheme.COL_BG_ELEVATED.lightened(0.10), UITheme.COL_FOCUS, 1, 6, 4))
	b.add_theme_stylebox_override("pressed", UITheme.make_button_style(UITheme.COL_BG_ELEVATED.darkened(0.15), UITheme.COL_FOCUS, 2, 6, 4))


func _style_toggle_button(b: Button, active: bool, accent: Color, pad_h: int = 10, pad_v: int = 5) -> void:
	if b == null:
		return
	var sb: StyleBoxFlat = UITheme.make_button_style(UITheme.COL_BG_ELEVATED, accent if active else UITheme.COL_BORDER, 2 if active else 1, pad_h, pad_v)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("pressed", UITheme.make_button_style(UITheme.COL_BG_ELEVATED.darkened(0.1), accent, 2, pad_h, pad_v))
