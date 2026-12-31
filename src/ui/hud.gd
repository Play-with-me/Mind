class_name GameHUD
extends Control

# Slim Single-Row Nordic Slate & Copper HUD (UI v6.0)
# 3 non-overlapping 1px slate-bordered clusters across 1280x720, 1920x1080, 2560x1080.
# Zero emoji fallbacks, WCAG AA/AAA text colors, SystemPopover anchored clear of MinimapCard.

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
const COL_OK_TEXT := UITheme.COL_OK_TEXT
const COL_WARN := UITheme.COL_WARN
const COL_ERR := UITheme.COL_ERR
const COL_ERR_TEXT := UITheme.COL_ERR_TEXT
const COL_FOCUS_LIGHT := UITheme.COL_FOCUS_LIGHT
const COL_POWER := UITheme.COL_POWER
const COL_FLUID := UITheme.COL_FLUID
const COL_FLUID_TEXT := UITheme.COL_FLUID_TEXT

const KEY_RESOURCES: Array[String] = [
	"wood", "stone", "clay", "iron_ore", "iron_ingot", "copper_ingot", "coal", "steel", "concrete"
]
const PRIORITY_RESOURCES: Array[String] = ["wood", "stone", "clay"]

var world: SimWorld = null
var _paused: bool = false
var _xray_active: bool = false
var _muted: bool = false
var _freecam_active: bool = false
var _auto_combat_active: bool = true
var _rts_selection_count: int = 0
var _ui_built: bool = false

var _last_vp_size: Vector2 = Vector2(1920.0, 1080.0)
var _top_bar_bottom: float = 48.0
var _minimap_width_hint: float = 186.0
var _recent_gain_times: Dictionary = {} # res_id -> float (Time.get_ticks_msec() / 1000.0)
var _prev_core_inv: Dictionary = {} # res_id -> int
var _kho_search_text: String = ""
var _kho_category: String = "all" # all | basic | metal | fluid | advanced
var _kho_filter_bar: Control = null
var _kho_search_edit: LineEdit = null
var _kho_cat_btns: Dictionary = {} # cat_id -> Button

var _pause_border: Panel = null
var _pause_banner: PanelContainer = null
var _top_stage: Control = null

var _cluster_left: PanelContainer = null
var _res_grid: GridContainer = null
var _res_slots: Array[Control] = []
var _res_slot_icons: Array[TextureRect] = []
var _res_slot_labels: Array[Label] = []
var _active_strip_resources: Array[String] = []
var _last_discovered_count: int = -1
var _res_labels: Dictionary = {} # res_id -> Label
var _cap_label: Label = null
var _expand_btn: Button = null

var _cluster_center: PanelContainer = null
var _center_grid: GridContainer = null
var _power_label: Label = null
var _brownout_pill: PanelContainer = null
var _center_sep1: ColorRect = null
var _wave_label: Label = null
var _wave_dir_label: Label = null
var _portal_label: Label = null
var _center_dot_sep: Label = null
var _call_wave_btn: Button = null
var _unit_cap_label: Label = null
var _rts_sel_label: Label = null
var _btn_auto_combat: Button = null
var _last_power_summary: Dictionary = {}

var _cluster_right: PanelContainer = null
var _right_grid: GridContainer = null
var _btn_tech: Button = null
var _tech_badge_lbl: Label = null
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
var _core_popup_title: Label = null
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
	if _core_popup != null and _core_popup.visible and event is InputEventKey:
		var ckev: InputEventKey = event as InputEventKey
		if ckev.pressed and not ckev.echo and ckev.keycode == KEY_ESCAPE:
			_core_popup.visible = false
			_update_overlay_anchors(_last_vp_size)
			var cvp: Viewport = get_viewport()
			if cvp != null:
				cvp.set_input_as_handled()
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
	if world != null and world != p_world:
		if world.core_inventory_changed.is_connected(_on_core_changed):
			world.core_inventory_changed.disconnect(_on_core_changed)
		if world.power_grid_changed.is_connected(_on_power_changed):
			world.power_grid_changed.disconnect(_on_power_changed)
		if world.wave_state_changed.is_connected(_on_wave_changed):
			world.wave_state_changed.disconnect(_on_wave_changed)
		if world.tech_node_revealed.is_connected(_on_tech_changed):
			world.tech_node_revealed.disconnect(_on_tech_changed)
		if world.tech_node_unlocked.is_connected(_on_tech_changed):
			world.tech_node_unlocked.disconnect(_on_tech_changed)
	world = p_world
	_last_discovered_count = -1
	_active_strip_resources.clear()
	_recent_gain_times.clear()
	_prev_core_inv.clear()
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
	_btn_pause.text = ""
	_btn_pause.tooltip_text = "Tiếp tục chiến thuật [Space]" if _paused else "Tạm dừng chiến thuật [Space]"
	_apply_compact_toolbar_padding(_btn_pause, UITheme.COL_FLUID if _paused else UITheme.COL_BORDER, _paused, 3, 2)
	_set_toolbar_icon_tint(_btn_pause, UITheme.COL_FLUID_TEXT if _paused else UITheme.COL_TEXT_PRIMARY)
	_update_overlay_anchors(_last_vp_size)


func set_xray_state(active: bool) -> void:
	_xray_active = active
	_ensure_built()
	_btn_xray.button_pressed = active
	_btn_xray.tooltip_text = "Đang soi lớp Ống dẫn ngầm [Tab] — Bấm để tắt" if active else "Soi lớp Ống dẫn ngầm [Tab]"
	_style_toggle_button(_btn_xray, active, UITheme.COL_FLUID, 3, 2)
	_set_toolbar_icon_tint(_btn_xray, UITheme.COL_FLUID_TEXT if active else UITheme.COL_TEXT_PRIMARY)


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


func set_minimap_width_hint(w: float) -> void:
	_minimap_width_hint = maxf(0.0, w)
	if _system_popover != null and _system_popover.visible:
		_update_overlay_anchors(_last_vp_size)


func set_auto_combat_state(enabled: bool) -> void:
	_auto_combat_active = enabled
	_ensure_built()
	_btn_auto_combat.text = "[Q] Tự bắn: " + ("Bật" if _auto_combat_active else "Tắt")
	_btn_auto_combat.button_pressed = _auto_combat_active
	_btn_auto_combat.tooltip_text = "Tự bắn bằng Drone [Q]: " + ("Bật" if _auto_combat_active else "Tắt")
	_style_toggle_button(_btn_auto_combat, _auto_combat_active, UITheme.COL_OK, 10, 5)


func set_rts_selection_count(count: int) -> void:
	_rts_selection_count = maxi(0, count)
	_ensure_built()
	if _rts_selection_count > 0:
		_rts_sel_label.text = "Chọn: %d" % _rts_selection_count
		_rts_sel_label.visible = true
	else:
		_rts_sel_label.visible = false
	_sync_center_dot_separator()
	_relayout_clusters(_last_vp_size)


func update_layout_for_viewport(vp_size: Vector2) -> void:
	_ensure_built()
	var vp: Vector2 = vp_size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(1920.0, 1080.0)
	_last_vp_size = vp

	var show_mats: int = 5 if vp.x <= 1360.0 else 7
	var visible_count: int = show_mats
	if world != null and not world.sandbox_mode:
		if _active_strip_resources.is_empty():
			_active_strip_resources = _get_strip_resources(world.get_core_inventory())
		visible_count = mini(show_mats, _active_strip_resources.size())
	else:
		visible_count = mini(show_mats, _res_slots.size())
	for i: int in range(_res_slots.size()):
		_res_slots[i].visible = (i < visible_count)
	_res_grid.columns = maxi(1, visible_count)
	_center_grid.columns = 2
	_right_grid.columns = 5
	if not _last_power_summary.is_empty():
		_format_power_label(_last_power_summary)
	_sync_power_visibility(_last_power_summary)
	_sync_xray_visibility()

	_relayout_clusters(vp)


func get_top_bar_bottom() -> float:
	return _top_bar_bottom


func show_toast(msg: String, col: Color = UITheme.COL_FOCUS_LIGHT) -> void:
	_ensure_built()
	_toast_label.text = msg
	_toast_label.add_theme_color_override("font_color", col)
	_toast_panel.add_theme_stylebox_override("panel", UITheme.Fx.make_glass_style(UITheme.COL_BG_PANEL, col, 1, 12, 5, 4, 12, 3.0, 0.50))
	_toast_panel.visible = true
	_toast_ttl = 2.6
	_update_overlay_anchors(_last_vp_size)


func clear_toast() -> void:
	_toast_ttl = 0.0
	if _toast_panel != null:
		_toast_panel.visible = false


func _process(delta: float) -> void:
	if _toast_ttl > 0.0:
		_toast_ttl -= delta
		if _toast_ttl <= 0.0 and _toast_panel != null:
			_toast_panel.visible = false
	if world != null:
		if world.discovered_resources.size() != _last_discovered_count:
			_refresh_core_display()
		refresh_dynamic_status()


func refresh_all() -> void:
	if world == null:
		return
	_refresh_core_display()
	_on_power_changed(world.get_power_summary())
	_sync_xray_visibility()
	refresh_dynamic_status()
	_refresh_tech_badge()
	update_layout_for_viewport(_last_vp_size)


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
			var em_var: Variant = (world.combat_system as Object).get("enemy_manager")
			if em_var is Object and (em_var as Object).has_method("get_non_portal_active_count"):
				active_e = int((em_var as Object).call("get_non_portal_active_count"))
			var has_radar: bool = bool(snap.get("has_radar", false))
			var max_w: int = int(snap.get("total_campaign_waves", 0))
			if max_w <= 0:
				var wm_var: Variant = (world.combat_system as Object).get("wave_manager")
				if wm_var is Object:
					max_w = int((wm_var as Object).get("total_campaign_waves"))
			if max_w <= 0:
				max_w = 20
			if active_e > 0:
				_wave_label.text = "Sóng %d/%d · Địch: %d" % [maxi(1, w_idx), max_w, active_e]
				_wave_label.add_theme_color_override("font_color", UITheme.COL_ERR_TEXT)
				if _call_wave_btn.visible:
					_call_wave_btn.visible = false
					layout_dirty = true
			else:
				var secs: int = maxi(0, int(ceil(cd)))
				if w_idx == 0 and not world.sandbox_mode:
					_wave_label.text = "Sóng %d · %02d:%02d" % [w_idx + 1, secs / 60, secs % 60]
				else:
					_wave_label.text = "Sóng %d/%d · %02d:%02d" % [w_idx + 1, max_w, secs / 60, secs % 60]
				_wave_label.add_theme_color_override("font_color", UITheme.COL_TEXT_PRIMARY)
				if not _call_wave_btn.visible:
					_call_wave_btn.visible = true
					layout_dirty = true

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

			if _portal_label != null:
				var show_portals: bool = false
				var p_txt: String = ""
				if world.combat_system.has_method("get_portal_status"):
					var ps_var: Variant = world.combat_system.call("get_portal_status")
					if ps_var is Dictionary:
						var ps: Dictionary = ps_var as Dictionary
						var p_rem: int = int(ps.get("remaining", 0))
						var p_tot: int = int(ps.get("total", 0))
						if p_tot > 0 and (active_e > 0 or w_idx > 0 or has_radar):
							show_portals = true
							p_txt = "Ổ địch: %d/%d" % [p_rem, p_tot]
				if _portal_label.visible != show_portals or (show_portals and _portal_label.text != p_txt):
					_portal_label.visible = show_portals
					if show_portals:
						_portal_label.text = p_txt
					layout_dirty = true

		if world.combat_system.has_method("get_unit_cap_summary"):
			var u_sum: Dictionary = world.combat_system.call("get_unit_cap_summary") as Dictionary
			var u_cnt: int = int(u_sum.get("count", 0))
			var u_cap: int = int(u_sum.get("cap", 4))
			var show_u: bool = u_cnt > 0
			var u_txt: String = "Quân: %d/%d" % [u_cnt, u_cap]
			if _unit_cap_label.visible != show_u or (show_u and _unit_cap_label.text != u_txt):
				_unit_cap_label.visible = show_u
				_unit_cap_label.text = u_txt
				layout_dirty = true

	if layout_dirty:
		_sync_center_dot_separator()
		_relayout_clusters(_last_vp_size)


func _sync_center_dot_separator() -> void:
	if _center_dot_sep != null:
		var has_right: bool = (_portal_label != null and _portal_label.visible) or _unit_cap_label.visible or _rts_sel_label.visible
		_center_dot_sep.visible = _wave_dir_label.visible and has_right


func _ensure_built() -> void:
	if _ui_built:
		return
	_ui_built = true

	# 1. Tactical Pause 2px Steel-Blue Screen Border (alpha 60%)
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

	# --- Cluster Left: Core Resources (Smoked Glass + Soft Drop Shadow) ---
	_cluster_left = PanelContainer.new()
	_cluster_left.name = "ClusterLeftCore"
	_cluster_left.custom_minimum_size = Vector2.ZERO
	_cluster_left.add_theme_stylebox_override("panel", UITheme.Fx.make_glass_style(UITheme.COL_BG_PANEL, UITheme.COL_BORDER_TECH, 1, 7, 4, 4, 10, 3.0, 0.48))
	UITheme.Fx.attach_panel_sheen(_cluster_left, 0.075, false, false)
	_top_stage.add_child(_cluster_left)

	var left_hb := HBoxContainer.new()
	left_hb.add_theme_constant_override("separation", 6)
	left_hb.alignment = BoxContainer.ALIGNMENT_CENTER
	left_hb.custom_minimum_size = Vector2.ZERO
	_cluster_left.add_child(left_hb)

	_res_grid = GridContainer.new()
	_res_grid.columns = 4
	_res_grid.add_theme_constant_override("h_separation", 6)
	_res_grid.add_theme_constant_override("v_separation", 0)
	_res_grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_res_grid.custom_minimum_size = Vector2.ZERO
	left_hb.add_child(_res_grid)

	_res_slots.clear()
	_res_slot_icons.clear()
	_res_slot_labels.clear()
	for rid: String in KEY_RESOURCES:
		var slot := HBoxContainer.new()
		slot.add_theme_constant_override("separation", 3)
		slot.alignment = BoxContainer.ALIGNMENT_CENTER
		slot.custom_minimum_size = Vector2.ZERO
		var icon_bg := PanelContainer.new()
		icon_bg.custom_minimum_size = Vector2(24, 24)
		icon_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon_bg.add_theme_stylebox_override("panel", UITheme.Fx.make_glass_style(Color(0.048, 0.072, 0.102, 0.92), Color(UITheme.COL_BORDER, 0.72), 1, 1, 1, 3, 0, 0.0, 0.0))
		UITheme.Fx.attach_panel_sheen(icon_bg, 0.08, false, false)
		slot.add_child(icon_bg)

		var icon_rect := TextureRect.new()
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.custom_minimum_size = Vector2(20, 20)
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon_rect.texture = UITheme.load_icon("res://assets/icons/resources/%s.png" % rid)
		icon_bg.add_child(icon_rect)

		var lbl := Label.new()
		lbl.text = "0"
		lbl.custom_minimum_size = Vector2(28, 0)
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_PRIMARY)
		UITheme.apply_mono_font(lbl)
		slot.add_child(lbl)
		_res_labels[rid] = lbl
		_res_slot_icons.append(icon_rect)
		_res_slot_labels.append(lbl)
		_res_slots.append(slot)
		_res_grid.add_child(slot)

	_cap_label = Label.new()
	_cap_label.text = "/1000"
	_cap_label.visible = false
	_cap_label.add_theme_font_size_override("font_size", 13)
	_cap_label.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)
	UITheme.apply_mono_font(_cap_label)
	left_hb.add_child(_cap_label)

	_expand_btn = Button.new()
	_expand_btn.text = "Kho (0)"
	_expand_btn.custom_minimum_size = Vector2(0, 32)
	_expand_btn.tooltip_text = "Mở kho tổng hợp toàn bộ tài nguyên trong C1 Core"
	UITheme.style_button(_expand_btn, UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER, 13)
	_apply_compact_toolbar_padding(_expand_btn, UITheme.COL_BORDER, false, 7, 3)
	_expand_btn.pressed.connect(_toggle_core_popup)
	left_hb.add_child(_expand_btn)

	# --- Cluster Center: Power, Wave, RTS & Drone (Smoked Glass + Soft Drop Shadow) ---
	_cluster_center = PanelContainer.new()
	_cluster_center.name = "ClusterCenterTactical"
	_cluster_center.custom_minimum_size = Vector2.ZERO
	_cluster_center.add_theme_stylebox_override("panel", UITheme.Fx.make_glass_style(UITheme.COL_BG_PANEL, UITheme.COL_BORDER_TECH, 1, 8, 4, 4, 10, 3.0, 0.48))
	UITheme.Fx.attach_panel_sheen(_cluster_center, 0.075, true, false)
	_top_stage.add_child(_cluster_center)

	_center_grid = GridContainer.new()
	_center_grid.columns = 2
	_center_grid.add_theme_constant_override("h_separation", 6)
	_center_grid.add_theme_constant_override("v_separation", 0)
	_center_grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_center_grid.custom_minimum_size = Vector2.ZERO
	_cluster_center.add_child(_center_grid)

	var center_row1 := HBoxContainer.new()
	center_row1.add_theme_constant_override("separation", 6)
	center_row1.alignment = BoxContainer.ALIGNMENT_CENTER
	_center_grid.add_child(center_row1)

	_power_label = Label.new()
	_power_label.text = "P: 0/0 kW"
	_power_label.add_theme_font_size_override("font_size", 13)
	_power_label.add_theme_color_override("font_color", UITheme.COL_POWER)
	UITheme.apply_mono_font(_power_label)
	center_row1.add_child(_power_label)

	_brownout_pill = PanelContainer.new()
	_brownout_pill.add_theme_stylebox_override("panel", UITheme.Fx.make_glass_style(Color(0.24, 0.16, 0.07, 0.94), UITheme.COL_WARN, 1, 6, 1, 3, 4, 1.0, 0.35))
	UITheme.Fx.attach_panel_sheen(_brownout_pill, 0.12, false, false)
	_brownout_pill.visible = false
	var br_lbl := Label.new()
	br_lbl.text = "SỤT ÁP"
	br_lbl.add_theme_font_size_override("font_size", 12)
	br_lbl.add_theme_color_override("font_color", UITheme.COL_WARN)
	_brownout_pill.add_child(br_lbl)
	center_row1.add_child(_brownout_pill)

	_center_sep1 = ColorRect.new()
	_center_sep1.color = UITheme.COL_BORDER_TECH
	_center_sep1.custom_minimum_size = Vector2(1, 16)
	_center_sep1.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center_row1.add_child(_center_sep1)

	_wave_label = Label.new()
	_wave_label.text = "Sóng 1 · 01:00"
	_wave_label.add_theme_font_size_override("font_size", 13)
	_wave_label.add_theme_color_override("font_color", UITheme.COL_TEXT_PRIMARY)
	UITheme.apply_mono_font(_wave_label)
	center_row1.add_child(_wave_label)

	_call_wave_btn = Button.new()
	_call_wave_btn.text = "Gọi Sóng"
	_call_wave_btn.custom_minimum_size = Vector2(0, 30)
	_call_wave_btn.tooltip_text = "Gọi sóng địch kế tiếp sớm hơn"
	UITheme.style_button(_call_wave_btn, Color("#3A251B"), UITheme.COL_FOCUS_LIGHT, 13)
	_call_wave_btn.add_theme_stylebox_override("normal", UITheme.Fx.make_button_style(Color("#3C251B"), UITheme.COL_FOCUS_LIGHT, 1, 9, 2, "normal", 3, 5))
	_call_wave_btn.add_theme_stylebox_override("hover", UITheme.Fx.make_button_style(Color("#4F3022"), Color("#F5C3A5"), 1, 9, 2, "hover", 3, 6))
	_call_wave_btn.add_theme_stylebox_override("pressed", UITheme.Fx.make_button_style(Color("#2B1A13"), UITheme.COL_FOCUS_LIGHT, 2, 9, 2, "pressed", 3, 1))
	_call_wave_btn.add_theme_color_override("font_color", Color("#F8DCCB"))
	UITheme.Fx.attach_shader_sheen(_call_wave_btn, 0.85, true, Color(1.0, 0.84, 0.72, 0.34), 0.14, 0.28)
	_call_wave_btn.pressed.connect(func() -> void: call_wave_requested.emit())
	center_row1.add_child(_call_wave_btn)

	var center_row2 := HBoxContainer.new()
	center_row2.add_theme_constant_override("separation", 5)
	center_row2.alignment = BoxContainer.ALIGNMENT_CENTER
	_center_grid.add_child(center_row2)

	_wave_dir_label = Label.new()
	_wave_dir_label.text = ""
	_wave_dir_label.add_theme_font_size_override("font_size", 13)
	_wave_dir_label.add_theme_color_override("font_color", UITheme.COL_WARN)
	_wave_dir_label.visible = false
	center_row2.add_child(_wave_dir_label)

	_center_dot_sep = Label.new()
	_center_dot_sep.text = "·"
	_center_dot_sep.add_theme_font_size_override("font_size", 13)
	_center_dot_sep.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)
	_center_dot_sep.visible = false
	center_row2.add_child(_center_dot_sep)

	_portal_label = Label.new()
	_portal_label.text = ""
	_portal_label.add_theme_font_size_override("font_size", 13)
	_portal_label.add_theme_color_override("font_color", UITheme.COL_ERR_TEXT)
	_portal_label.visible = false
	UITheme.apply_mono_font(_portal_label)
	center_row2.add_child(_portal_label)

	_unit_cap_label = Label.new()
	_unit_cap_label.text = "Quân: 0/4"
	_unit_cap_label.visible = false
	_unit_cap_label.add_theme_font_size_override("font_size", 13)
	_unit_cap_label.add_theme_color_override("font_color", UITheme.COL_FLUID_TEXT)
	UITheme.apply_mono_font(_unit_cap_label)
	center_row2.add_child(_unit_cap_label)

	_rts_sel_label = Label.new()
	_rts_sel_label.text = "Chọn: 0"
	_rts_sel_label.add_theme_font_size_override("font_size", 13)
	_rts_sel_label.add_theme_color_override("font_color", UITheme.COL_OK_TEXT)
	_rts_sel_label.visible = false
	UITheme.apply_mono_font(_rts_sel_label)
	center_row2.add_child(_rts_sel_label)

	# --- Cluster Right: Compact 5-Button Tactical Toolbar (EXACTLY 5 children!) ---
	_cluster_right = PanelContainer.new()
	_cluster_right.name = "ClusterRightToolbar"
	_cluster_right.custom_minimum_size = Vector2.ZERO
	_cluster_right.add_theme_stylebox_override("panel", UITheme.Fx.make_glass_style(UITheme.COL_BG_PANEL, UITheme.COL_BORDER_TECH, 1, 5, 4, 4, 10, 3.0, 0.48))
	UITheme.Fx.attach_panel_sheen(_cluster_right, 0.075, false, false)
	_top_stage.add_child(_cluster_right)

	_right_grid = GridContainer.new()
	_right_grid.columns = 5
	_right_grid.add_theme_constant_override("h_separation", 3)
	_right_grid.add_theme_constant_override("v_separation", 0)
	_right_grid.custom_minimum_size = Vector2.ZERO
	_cluster_right.add_child(_right_grid)

	_btn_tech = _make_icon_toolbar_btn("res://assets/ui/icon_hud_tech.png", "Mở Cây Công nghệ & Cơ sở dữ liệu [T]", UITheme.COL_BORDER, Vector2(38, 34))
	_btn_tech.clip_contents = false
	_btn_tech.pressed.connect(func() -> void: tech_tree_toggled.emit())
	_right_grid.add_child(_btn_tech)

	_tech_badge_lbl = Label.new()
	_tech_badge_lbl.text = ""
	_tech_badge_lbl.visible = false
	_tech_badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tech_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tech_badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tech_badge_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_tech_badge_lbl.offset_left = -16.0
	_tech_badge_lbl.offset_right = 2.0
	_tech_badge_lbl.offset_top = -2.0
	_tech_badge_lbl.offset_bottom = 14.0
	_tech_badge_lbl.add_theme_font_size_override("font_size", 11)
	_tech_badge_lbl.add_theme_color_override("font_color", UITheme.COL_FOCUS_LIGHT)
	_tech_badge_lbl.add_theme_stylebox_override("normal", UITheme.make_flat_style(UITheme.COL_BG_SLOT, UITheme.COL_FOCUS, 1, 2, 0))
	UITheme.apply_mono_font(_tech_badge_lbl)
	_btn_tech.add_child(_tech_badge_lbl)

	_btn_xray = _make_icon_toolbar_btn("res://assets/ui/icon_hud_xray.png", "Soi lớp Ống dẫn ngầm [Tab]", UITheme.COL_BORDER, Vector2(38, 34))
	_btn_xray.toggle_mode = true
	_btn_xray.pressed.connect(func() -> void: xray_toggled.emit())
	_right_grid.add_child(_btn_xray)

	_btn_map = _make_icon_toolbar_btn("res://assets/ui/icon_hud_map.png", "Bản đồ chiến thuật [M]", UITheme.COL_BORDER, Vector2(38, 34))
	_btn_map.pressed.connect(func() -> void: minimap_toggled.emit())
	_right_grid.add_child(_btn_map)

	_btn_pause = _make_icon_toolbar_btn("res://assets/ui/icon_hud_pause.png", "Tạm dừng chiến thuật [Space]", UITheme.COL_BORDER, Vector2(38, 34))
	_btn_pause.pressed.connect(func() -> void: pause_toggled.emit())
	_right_grid.add_child(_btn_pause)

	_btn_sys_menu = _make_icon_toolbar_btn("res://assets/ui/icon_hud_menu.png", "Menu Hệ thống: Lưu, Cài đặt, Âm thanh, Cam, Tự bắn, Menu", UITheme.COL_BORDER, Vector2(38, 34))
	_btn_sys_menu.pressed.connect(_toggle_system_popover)
	_right_grid.add_child(_btn_sys_menu)

	# System Menu Popover (anchored cleanly to the LEFT of MinimapCard — 0% overlap!)
	_system_popover = PanelContainer.new()
	_system_popover.name = "SystemMenuPopover"
	_system_popover.z_index = 25
	_system_popover.mouse_filter = Control.MOUSE_FILTER_STOP
	_system_popover.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_system_popover.add_theme_stylebox_override("panel", UITheme.make_elevated_panel_style(UITheme.COL_BG_PANEL, UITheme.COL_FOCUS, 1, 9, 9, 16))
	UITheme.Fx.attach_panel_sheen(_system_popover, 0.08, true, true)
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
	_btn_freecam.custom_minimum_size = Vector2(180, 30)
	_btn_freecam.toggle_mode = true
	_btn_freecam.pressed.connect(func() -> void:
		_close_system_popover()
		freecam_toggled.emit()
	)
	sys_vb.add_child(_btn_freecam)

	_btn_auto_combat = _make_toolbar_btn("[Q] Tự bắn: Bật", "Tự bắn bằng Drone [Q]", UITheme.COL_OK)
	_btn_auto_combat.custom_minimum_size = Vector2(180, 30)
	_btn_auto_combat.toggle_mode = true
	_btn_auto_combat.button_pressed = true
	_btn_auto_combat.pressed.connect(func() -> void:
		auto_combat_toggled.emit()
	)
	sys_vb.add_child(_btn_auto_combat)

	_btn_menu = Button.new()
	_btn_menu.text = "Menu Tạm Dừng [Esc]"
	_btn_menu.tooltip_text = "Mở Menu tạm dừng / hệ thống [Esc]"
	_btn_menu.custom_minimum_size = Vector2(180, 30)
	UITheme.style_danger_button(_btn_menu, 13)
	_btn_menu.pressed.connect(func() -> void:
		_close_system_popover()
		menu_requested.emit()
	)
	sys_vb.add_child(_btn_menu)

	# 3. Tactical Pause Banner (WCAG AAA #8ED0EE on #15191E)
	_pause_banner = PanelContainer.new()
	_pause_banner.name = "TacticalPauseBanner"
	_pause_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_pause_banner.add_theme_stylebox_override("panel", UITheme.Fx.make_glass_style(Color(0.065, 0.110, 0.160, 0.94), UITheme.COL_FLUID, 2, 16, 4, 4, 12, 3.0, 0.50))
	UITheme.Fx.attach_panel_sheen(_pause_banner, 0.10, false, false)
	_pause_banner.visible = false
	var p_lbl := Label.new()
	p_lbl.text = "TẠM DỪNG CHIẾN THUẬT"
	p_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_lbl.add_theme_font_size_override("font_size", 13)
	p_lbl.add_theme_color_override("font_color", UITheme.COL_FLUID_TEXT)
	_pause_banner.add_child(p_lbl)
	add_child(_pause_banner)

	# 4. Expandable All-54 Core Inventory Drawer (2-column tabular-nums, zero truncation)
	_core_popup = PanelContainer.new()
	_core_popup.name = "CoreInventoryPopup"
	_core_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	_core_popup.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_core_popup.add_theme_stylebox_override("panel", UITheme.make_elevated_panel_style(UITheme.COL_BG_PANEL, UITheme.COL_FOCUS, 1, 11, 9, 18))
	UITheme.Fx.attach_panel_sheen(_core_popup, 0.08, true, false)
	_core_popup.visible = false
	add_child(_core_popup)

	var pop_vb := VBoxContainer.new()
	pop_vb.add_theme_constant_override("separation", 6)
	pop_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pop_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pop_vb.custom_minimum_size = Vector2.ZERO
	_core_popup.add_child(pop_vb)

	var pop_hdr := HBoxContainer.new()
	_core_popup_title = Label.new()
	_core_popup_title.text = "Kho Trung Tâm (C1 Core)"
	_core_popup_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_core_popup_title.add_theme_font_size_override("font_size", 14)
	_core_popup_title.add_theme_color_override("font_color", UITheme.COL_TEXT_PRIMARY)
	pop_hdr.add_child(_core_popup_title)
	var pop_close := Button.new()
	pop_close.text = "Đóng"
	UITheme.style_button(pop_close, UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER, 13)
	pop_close.pressed.connect(func() -> void: _core_popup.visible = false)
	pop_hdr.add_child(pop_close)
	pop_vb.add_child(pop_hdr)

	_kho_filter_bar = VBoxContainer.new()
	_kho_filter_bar.add_theme_constant_override("separation", 4)
	_kho_filter_bar.visible = false
	pop_vb.add_child(_kho_filter_bar)

	_kho_search_edit = LineEdit.new()
	_kho_search_edit.placeholder_text = "Tìm tài nguyên..."
	_kho_search_edit.clear_button_enabled = true
	_kho_search_edit.add_theme_font_size_override("font_size", 13)
	_kho_search_edit.text_changed.connect(func(txt: String) -> void:
		_kho_search_text = txt
		_refresh_core_popup()
	)
	_kho_filter_bar.add_child(_kho_search_edit)

	var cat_hb := HBoxContainer.new()
	cat_hb.add_theme_constant_override("separation", 4)
	_kho_filter_bar.add_child(cat_hb)
	_kho_cat_btns.clear()
	for c_info: Dictionary in [
		{ "id": "all", "label": "Tất cả" },
		{ "id": "basic", "label": "Cơ bản" },
		{ "id": "metal", "label": "Luyện kim" },
		{ "id": "fluid", "label": "Lỏng/Khí" },
		{ "id": "advanced", "label": "Cao cấp" },
	]:
		var cid: String = str(c_info["id"])
		var cb := Button.new()
		cb.text = str(c_info["label"])
		cb.custom_minimum_size = Vector2(0, 26)
		UITheme.style_button(cb, UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER, 12)
		cb.pressed.connect(func() -> void:
			_kho_category = cid
			_sync_kho_category_buttons()
			_refresh_core_popup()
		)
		cat_hb.add_child(cb)
		_kho_cat_btns[cid] = cb
	_sync_kho_category_buttons()

	var core_scroll_wrap := PanelContainer.new()
	core_scroll_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	core_scroll_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	core_scroll_wrap.add_theme_stylebox_override("panel", UITheme.Fx.make_glass_style(UITheme.COL_BG_SLOT, Color(UITheme.COL_BORDER, 0.72), 1, 6, 5, 3, 0, 0.0, 0.0))
	pop_vb.add_child(core_scroll_wrap)

	_core_popup_scroll = ScrollContainer.new()
	_core_popup_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_core_popup_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_core_popup_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_core_popup_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_core_popup_scroll.custom_minimum_size = Vector2.ZERO
	core_scroll_wrap.add_child(_core_popup_scroll)

	_core_popup_grid = GridContainer.new()
	_core_popup_grid.columns = 2
	_core_popup_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_core_popup_grid.add_theme_constant_override("h_separation", 14)
	_core_popup_grid.add_theme_constant_override("v_separation", 4)
	_core_popup_scroll.add_child(_core_popup_grid)

	# 5. Toast feedback panel
	_toast_panel = PanelContainer.new()
	_toast_panel.name = "ToastPanel"
	_toast_panel.z_index = 90
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_panel.add_theme_stylebox_override("panel", UITheme.Fx.make_glass_style(UITheme.COL_BG_PANEL, UITheme.COL_FOCUS, 1, 12, 5, 4, 12, 3.0, 0.50))
	UITheme.Fx.attach_panel_sheen(_toast_panel, 0.09, true, false)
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
	var top_y: float = 4.0
	var gap_x: float = 6.0
	var gap_y: float = 4.0

	var l_min: Vector2 = _cluster_left.get_combined_minimum_size()
	var c_min: Vector2 = _cluster_center.get_combined_minimum_size()
	var r_min: Vector2 = _cluster_right.get_combined_minimum_size()

	var avail_w: float = maxf(320.0, vp.x - margin_x * 2.0)
	var two_row: bool = (l_min.x + c_min.x + r_min.x + gap_x * 2.0 > avail_w)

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
		var band_h: float = maxf(l_min.y, maxf(c_min.y, r_min.y))
		_cluster_left.position = Vector2(margin_x, top_y)
		_cluster_left.size = Vector2(l_min.x, band_h)

		_cluster_right.position = Vector2(vp.x - margin_x - r_min.x, top_y)
		_cluster_right.size = Vector2(r_min.x, band_h)

		var mid_left: float = margin_x + l_min.x + gap_x
		var mid_right: float = vp.x - margin_x - r_min.x - gap_x
		var cw: float = minf(c_min.x, maxf(120.0, mid_right - mid_left))
		var ideal_cx: float = clampf((vp.x - cw) * 0.5, mid_left, maxf(mid_left, mid_right - cw))
		_cluster_center.position = Vector2(ideal_cx, top_y)
		_cluster_center.size = Vector2(cw, band_h)

		_top_bar_bottom = top_y + band_h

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
	var pop_top: float = _top_bar_bottom + 6.0
	var max_pop_h: float = clampf(vp_size.y - pop_top - 148.0, 140.0, 470.0)
	var max_pop_w: float = minf(640.0, maxf(300.0, vp_size.x - 24.0))
	_core_popup.offset_left = 8.0
	_core_popup.offset_top = pop_top
	_core_popup.offset_right = 8.0 + max_pop_w
	_core_popup.offset_bottom = pop_top + max_pop_h
	_core_popup.custom_minimum_size = Vector2(max_pop_w, max_pop_h)
	_core_popup.position = Vector2(8.0, pop_top)
	_core_popup.size = Vector2(max_pop_w, max_pop_h)

	if _core_popup != null and _core_popup.visible:
		var right_space: float = vp_size.x - (8.0 + max_pop_w + 16.0)
		if right_space >= 280.0:
			var t_w: float = minf(440.0, right_space - 8.0)
			var cx: float = 8.0 + max_pop_w + 12.0 + (right_space - t_w) * 0.5 - vp_size.x * 0.5
			_toast_panel.offset_left = cx
			_toast_panel.offset_right = cx + t_w
			_toast_panel.offset_top = toast_top
			_toast_panel.offset_bottom = toast_top + 30.0
		else:
			var fallback_top: float = maxf(toast_top, vp_size.y - 168.0)
			_toast_panel.offset_left = -220.0
			_toast_panel.offset_right = 220.0
			_toast_panel.offset_top = fallback_top
			_toast_panel.offset_bottom = fallback_top + 30.0
	else:
		_toast_panel.offset_left = -240.0
		_toast_panel.offset_right = 240.0
		_toast_panel.offset_top = toast_top
		_toast_panel.offset_bottom = toast_top + 30.0

	if _system_popover != null and _cluster_right != null:
		var sys_w: float = 204.0
		var minimap_left_edge: float = vp_size.x - maxf(16.0, _minimap_width_hint)
		var sys_x: float = clampf(minimap_left_edge - sys_w - 6.0, 8.0, maxf(8.0, vp_size.x - sys_w - 8.0))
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
	_style_toggle_button(_btn_sys_menu, _system_popover.visible, UITheme.COL_FOCUS, 3, 2)
	_set_toolbar_icon_tint(_btn_sys_menu, UITheme.COL_FOCUS_LIGHT if _system_popover.visible else UITheme.COL_TEXT_PRIMARY)


func _close_system_popover() -> void:
	if _system_popover != null:
		_system_popover.visible = false
	if _btn_sys_menu != null:
		_style_toggle_button(_btn_sys_menu, false, UITheme.COL_BORDER, 3, 2)
		_set_toolbar_icon_tint(_btn_sys_menu, UITheme.COL_TEXT_PRIMARY)


func _get_strip_resources(inv: Dictionary) -> Array[String]:
	if world == null:
		return KEY_RESOURCES.duplicate()
	var out: Array[String] = []
	var seen: Dictionary = {}
	for rid: String in PRIORITY_RESOURCES:
		if world.sandbox_mode or world.discovered_resources.has(rid) or int(inv.get(rid, 0)) > 0:
			out.append(rid)
			seen[rid] = true

	var extras: Array[String] = []
	for rid_var: Variant in world.resources_by_id.keys():
		var rid: String = str(rid_var)
		if seen.has(rid):
			continue
		if world.sandbox_mode or world.discovered_resources.has(rid) or int(inv.get(rid, 0)) > 0:
			extras.append(rid)
	for inv_k_var: Variant in inv.keys():
		var inv_k: String = str(inv_k_var)
		if seen.has(inv_k) or inv_k in extras:
			continue
		if int(inv.get(inv_k, 0)) > 0:
			extras.append(inv_k)

	extras.sort_custom(func(a: String, b: String) -> bool:
		var ga: float = float(_recent_gain_times.get(a, -1.0))
		var gb: float = float(_recent_gain_times.get(b, -1.0))
		if not is_equal_approx(ga, gb):
			return ga > gb
		var ka: int = KEY_RESOURCES.find(a)
		var kb: int = KEY_RESOURCES.find(b)
		if (ka >= 0) != (kb >= 0):
			return ka >= 0
		if ka >= 0 and kb >= 0 and ka != kb:
			return ka < kb
		var ta: int = int((world.resources_by_id.get(a, {}) as Dictionary).get("tier", 0))
		var tb: int = int((world.resources_by_id.get(b, {}) as Dictionary).get("tier", 0))
		if ta != tb:
			return ta < tb
		return a < b
	)
	for ex: String in extras:
		out.append(ex)
	return out


func _format_compact_amount(amt: int) -> String:
	if amt >= 10000:
		return "%dk" % int(round(float(amt) / 1000.0))
	if amt >= 1000:
		return "%.1fk" % (float(amt) / 1000.0)
	return str(amt)


func _sync_kho_category_buttons() -> void:
	for k_var: Variant in _kho_cat_btns.keys():
		var cid: String = str(k_var)
		var btn: Button = _kho_cat_btns[k_var] as Button
		if btn == null:
			continue
		var act: bool = (cid == _kho_category)
		btn.add_theme_stylebox_override("normal", UITheme.make_flat_style(Color("#192D2B") if act else UITheme.COL_BG_SLOT, UITheme.COL_OK if act else UITheme.COL_BORDER, 2 if act else 1, 7, 2))
		btn.add_theme_color_override("font_color", UITheme.COL_OK_TEXT if act else UITheme.COL_TEXT_SECONDARY)


func _matches_kho_category(rid: String, r_def: Dictionary) -> bool:
	if _kho_category == "all":
		return true
	var state_str: String = str(r_def.get("state", "solid"))
	var tier: int = int(r_def.get("tier", 0))
	match _kho_category:
		"fluid":
			return state_str in ["liquid", "gas"]
		"basic":
			return state_str == "solid" and tier == 0
		"metal":
			return state_str == "solid" and tier == 1
		"advanced":
			return state_str == "solid" and tier >= 2
		_:
			return true


func _get_filtered_core_keys(inv: Dictionary) -> Array[String]:
	var all_keys: Array[String] = []
	var is_campaign: bool = (world != null and not world.sandbox_mode)
	for rid_var: Variant in world.resources_by_id.keys():
		var rid: String = str(rid_var)
		if is_campaign and not world.discovered_resources.has(rid) and int(inv.get(rid, 0)) <= 0:
			continue
		all_keys.append(rid)
	for inv_k_var: Variant in inv.keys():
		var inv_k: String = str(inv_k_var)
		if not inv_k in all_keys:
			if not is_campaign or world.discovered_resources.has(inv_k) or int(inv.get(inv_k, 0)) > 0:
				all_keys.append(inv_k)
	return all_keys


func _refresh_core_display() -> void:
	if world == null:
		return
	_last_discovered_count = world.discovered_resources.size()
	var inv: Dictionary = world.get_core_inventory()
	var cap: int = world.get_core_capacity()
	var now_s: float = float(Time.get_ticks_msec()) * 0.001
	for inv_k_var: Variant in inv.keys():
		var rk: String = str(inv_k_var)
		var cur_v: int = int(inv[inv_k_var])
		var prev_v: int = int(_prev_core_inv.get(rk, cur_v))
		if cur_v > prev_v:
			_recent_gain_times[rk] = now_s
		_prev_core_inv[rk] = cur_v
	var prev_strip: Array[String] = _active_strip_resources.duplicate()
	_active_strip_resources = _get_strip_resources(inv)
	_res_labels.clear()

	for i: int in range(_res_slots.size()):
		if i < _active_strip_resources.size():
			var rid: String = _active_strip_resources[i]
			var amt: int = int(inv.get(rid, 0))
			if i < _res_slot_icons.size():
				_res_slot_icons[i].texture = UITheme.load_icon("res://assets/icons/resources/%s.png" % rid)
			if i < _res_slot_labels.size():
				var lbl: Label = _res_slot_labels[i]
				lbl.text = _format_compact_amount(amt)
				var gain_t: float = float(_recent_gain_times.get(rid, -99.0))
				var flash_ok: bool = (now_s - gain_t) < 1.5
				var col: Color = UITheme.COL_WARN if amt >= cap else (UITheme.COL_OK_TEXT if flash_ok else UITheme.COL_TEXT_PRIMARY)
				lbl.add_theme_color_override("font_color", col)
				_res_labels[rid] = lbl
			var r_name: String = str((world.resources_by_id.get(rid, {}) as Dictionary).get("name_vi", rid))
			_res_slots[i].tooltip_text = "%s: %d/%d" % [r_name, amt, cap]
		else:
			_res_slots[i].tooltip_text = ""

	_cap_label.text = "/%d" % cap

	var total_res: int = world.resources_by_id.size() if (world != null and not world.resources_by_id.is_empty()) else 70
	if world.sandbox_mode:
		if _core_popup_title != null:
			_core_popup_title.text = "Kho Trung Tâm (C1 Core · %d Tài nguyên)" % total_res
		if _expand_btn != null:
			_expand_btn.text = "Kho (%d)" % total_res
			_expand_btn.tooltip_text = "Mở kho tổng hợp toàn bộ %d tài nguyên trong C1 Core" % total_res
	else:
		var disc_cnt: int = _get_filtered_core_keys(inv).size()
		if _core_popup_title != null:
			_core_popup_title.text = "Kho Trung Tâm (C1 Core · %d Đã Khám Phá)" % disc_cnt
		if _expand_btn != null:
			_expand_btn.text = "Kho (%d)" % disc_cnt
			_expand_btn.tooltip_text = "Mở kho tài nguyên đã khám phá (%d) trong C1 Core" % disc_cnt

	if _active_strip_resources != prev_strip:
		update_layout_for_viewport(_last_vp_size)
	if _core_popup.visible:
		_refresh_core_popup()


func _refresh_core_popup() -> void:
	for c: Node in _core_popup_grid.get_children():
		c.queue_free()
	if world == null:
		return
	var inv: Dictionary = world.get_core_inventory()
	var cap: int = world.get_core_capacity()

	var all_keys: Array[String] = _get_filtered_core_keys(inv)
	var show_filters: bool = all_keys.size() > 12
	if _kho_filter_bar != null:
		_kho_filter_bar.visible = show_filters
	if _core_popup_title != null:
		if world.sandbox_mode:
			_core_popup_title.text = "Kho Trung Tâm (C1 Core · %d Tài nguyên)" % (world.resources_by_id.size() if not world.resources_by_id.is_empty() else 70)
		else:
			_core_popup_title.text = "Kho Trung Tâm (C1 Core · %d Đã Khám Phá)" % all_keys.size()

	var q: String = _kho_search_text.strip_edges().to_lower() if show_filters else ""
	var display_keys: Array[String] = []
	for rid: String in all_keys:
		var r_def: Dictionary = world.resources_by_id.get(rid, {}) as Dictionary
		if show_filters and not _matches_kho_category(rid, r_def):
			continue
		if not q.is_empty():
			var name_vi: String = str(r_def.get("name_vi", rid)).to_lower()
			if name_vi.find(q) == -1 and rid.to_lower().find(q) == -1:
				continue
		display_keys.append(rid)

	display_keys.sort_custom(func(a: String, b: String) -> bool:
		var va: int = int(inv.get(a, 0))
		var vb: int = int(inv.get(b, 0))
		if (va > 0) != (vb > 0):
			return va > 0
		return a < b
	)

	for rid: String in display_keys:
		var amt: int = int(inv.get(rid, 0))
		var r_def: Dictionary = world.resources_by_id.get(rid, {}) as Dictionary
		var name_vi: String = str(r_def.get("name_vi", rid))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.custom_minimum_size = Vector2.ZERO

		var ic := TextureRect.new()
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.custom_minimum_size = Vector2(22, 22)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic.texture = UITheme.load_icon("res://assets/icons/resources/%s.png" % rid)
		ic.modulate = Color(1, 1, 1, 1) if amt > 0 else Color(0.84, 0.88, 0.92, 0.85)
		row.add_child(ic)

		var text_col: Color = UITheme.COL_WARN if amt >= cap else (UITheme.COL_TEXT_PRIMARY if amt > 0 else UITheme.COL_TEXT_SECONDARY)

		var name_lbl := Label.new()
		name_lbl.text = name_vi
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.clip_text = true
		name_lbl.custom_minimum_size = Vector2.ZERO
		name_lbl.add_theme_font_size_override("font_size", 13)
		name_lbl.add_theme_color_override("font_color", text_col)
		row.add_child(name_lbl)

		var val_lbl := Label.new()
		val_lbl.text = "%d/%d" % [amt, cap] if amt > 0 else "0"
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val_lbl.add_theme_font_size_override("font_size", 13)
		val_lbl.add_theme_color_override("font_color", text_col)
		UITheme.apply_mono_font(val_lbl)
		row.add_child(val_lbl)

		_core_popup_grid.add_child(row)

	# Auto-fit popup height cleanly to item count in Campaign
	var pop_top: float = _top_bar_bottom + 6.0
	var max_pop_h: float = clampf(_last_vp_size.y - pop_top - 148.0, 160.0, 470.0)
	var max_pop_w: float = minf(640.0, maxf(320.0, _last_vp_size.x - 24.0))
	var rows_cnt: int = int(ceil(float(maxi(1, display_keys.size())) / 2.0))
	var filter_h: float = 68.0 if show_filters else 0.0
	var desired_h: float = clampf(62.0 + filter_h + float(rows_cnt) * 30.0, 140.0, max_pop_h)
	_core_popup.custom_minimum_size = Vector2(max_pop_w, desired_h)
	_core_popup.size = Vector2(max_pop_w, desired_h)
	_core_popup.offset_bottom = pop_top + desired_h


func _on_core_changed(_rid: String, _amt: int, _cap: int) -> void:
	_refresh_core_display()
	_refresh_tech_badge()


func _on_power_changed(summary: Dictionary) -> void:
	if not _ui_built:
		return
	_last_power_summary = summary
	var prev_brownout: bool = _brownout_pill.visible
	var prev_power_vis: bool = _power_label.visible
	var prev_len: int = _power_label.text.length()
	_format_power_label(summary)
	var show_pwr: bool = _sync_power_visibility(summary)
	if prev_power_vis != show_pwr or prev_brownout != _brownout_pill.visible or (show_pwr and absi(_power_label.text.length() - prev_len) >= 3):
		_relayout_clusters(_last_vp_size)


func _should_show_power_cluster(summary: Dictionary = {}) -> bool:
	if world == null or world.sandbox_mode:
		return true
	if world.unlocked_techs.has("t1_power_water"):
		return true
	var s: Dictionary = summary if not summary.is_empty() else _last_power_summary
	if float(s.get("supply_kw", 0.0)) > 0.0 or float(s.get("demand_kw", 0.0)) > 0.0:
		return true
	return false


func _sync_power_visibility(summary: Dictionary = {}) -> bool:
	if not _ui_built:
		return false
	var show_pwr: bool = _should_show_power_cluster(summary)
	var s: Dictionary = summary if not summary.is_empty() else _last_power_summary
	var brownout: bool = bool(s.get("is_brownout", false))
	_power_label.visible = show_pwr
	if _center_sep1 != null:
		_center_sep1.visible = show_pwr
	_brownout_pill.visible = show_pwr and brownout
	return show_pwr


func _has_unlocked_pipes() -> bool:
	if world == null:
		return false
	if world.sandbox_mode:
		return true
	if world.unlocked_techs.has("t1_power_water"):
		return true
	for pipe_bid: String in ["V8a", "V8b", "V9", "V13"]:
		if world.buildings_by_id.has(pipe_bid):
			var def: Dictionary = world.buildings_by_id[pipe_bid] as Dictionary
			var req: String = str(def.get("tech_node_id", def.get("tech_node", "")))
			if req.is_empty() or world.unlocked_techs.has(req):
				return true
	for ent_var: Variant in world.entities.values():
		var bid: String = str((ent_var as Dictionary).get("building_id", ""))
		if bid in ["V8a", "V8b", "V9", "V13"]:
			return true
	return false


func _sync_xray_visibility() -> void:
	if not _ui_built or _btn_xray == null:
		return
	var show_xray: bool = _has_unlocked_pipes()
	if _btn_xray.visible != show_xray:
		_btn_xray.visible = show_xray


func _format_power_label(summary: Dictionary) -> bool:
	var sup: float = float(summary.get("supply_kw", 0.0))
	var dem: float = float(summary.get("demand_kw", 0.0))
	var eff: int = int(round(float(summary.get("efficiency", 1.0)) * 100.0))
	var stored: int = int(round(float(summary.get("stored_kj", 0.0))))
	var max_kj: int = int(round(float(summary.get("max_kj", 0.0))))
	var brownout: bool = bool(summary.get("is_brownout", false))

	var p_txt: String
	if _last_vp_size.x <= 1360.0:
		p_txt = "P: %d/%dkW" % [int(round(sup)), int(round(dem))]
	else:
		p_txt = "Điện: %d/%d kW (%d%%)" % [int(round(sup)), int(round(dem)), eff]
		if max_kj > 0:
			p_txt += " · %d/%dkJ" % [stored, max_kj]
	_power_label.text = p_txt
	_power_label.add_theme_color_override("font_color", UITheme.COL_ERR_TEXT if eff < 50 else (UITheme.COL_WARN if brownout else UITheme.COL_POWER))
	return brownout


func _on_wave_changed(_idx: int, _cd: float, _dir: Vector2i) -> void:
	refresh_dynamic_status()


func _on_tech_changed(_node_id: String) -> void:
	_refresh_tech_badge()
	var prev_pwr: bool = _power_label != null and _power_label.visible
	var prev_xray: bool = _btn_xray != null and _btn_xray.visible
	_sync_power_visibility(_last_power_summary)
	_sync_xray_visibility()
	if (_power_label != null and _power_label.visible != prev_pwr) or (_btn_xray != null and _btn_xray.visible != prev_xray):
		_relayout_clusters(_last_vp_size)


func _refresh_tech_badge() -> void:
	if world == null or not _ui_built:
		return
	var ready_count: int = 0
	for tid_var: Variant in world.revealed_techs.keys():
		var tid: String = str(tid_var)
		if world.unlocked_techs.has(tid):
			continue
		var node: Dictionary = world.tech_nodes_by_id.get(tid, {}) as Dictionary
		var reqs: Array = node.get("requires", node.get("requires_nodes", [])) as Array
		var req_ok: bool = true
		for r_var: Variant in reqs:
			if not world.unlocked_techs.has(str(r_var)):
				req_ok = false
				break
		if not req_ok:
			continue
		var raw_cost: Variant = node.get("cost", node.get("unlock_cost", {}))
		var cost: Dictionary = {}
		if raw_cost is Dictionary:
			cost = raw_cost as Dictionary
		elif raw_cost is Array:
			for c_var: Variant in raw_cost as Array:
				if c_var is Dictionary:
					var cd: Dictionary = c_var as Dictionary
					var crid: String = str(cd.get("resource_id", cd.get("id", "")))
					if not crid.is_empty():
						cost[crid] = int(cost.get(crid, 0)) + int(cd.get("amount", 0))
		var afford: bool = true
		for rid_var: Variant in cost.keys():
			if int(world.core_inventory.get(str(rid_var), 0)) < int(cost[rid_var]):
				afford = false
				break
		if afford:
			ready_count += 1

	_ready_tech_count = ready_count
	_btn_tech.text = ""
	_btn_tech.tooltip_text = ("Mở Cây Công nghệ [T] — Có %d nhánh sẵn sàng mở khóa!" % ready_count) if ready_count > 0 else "Mở Cây Công nghệ & Cơ sở dữ liệu [T]"
	if _tech_badge_lbl != null:
		_tech_badge_lbl.text = str(ready_count)
		_tech_badge_lbl.visible = (ready_count > 0)
	_style_toggle_button(_btn_tech, ready_count > 0, UITheme.COL_FOCUS, 3, 2)
	_set_toolbar_icon_tint(_btn_tech, UITheme.COL_FOCUS_LIGHT if ready_count > 0 else UITheme.COL_TEXT_PRIMARY)


func _dir_name_vi(d: Vector2i) -> String:
	if absf(float(d.x)) >= absf(float(d.y)):
		return "Đông" if d.x > 0 else "Tây"
	return "Nam" if d.y > 0 else "Bắc"


func _make_toolbar_btn(txt: String, tip: String, border: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.tooltip_text = tip
	UITheme.style_button(b, UITheme.COL_BG_ELEVATED, border, 13)
	return b


func _make_compact_toolbar_btn(txt: String, tip: String, border: Color, min_sz: Vector2, font_sz: int) -> Button:
	var b := Button.new()
	b.text = txt
	b.tooltip_text = tip
	b.custom_minimum_size = min_sz
	UITheme.style_button(b, UITheme.COL_BG_ELEVATED, border, font_sz)
	_apply_compact_toolbar_padding(b, border)
	return b


func _make_icon_toolbar_btn(icon_path: String, tip: String, border: Color, min_sz: Vector2) -> Button:
	var b := Button.new()
	b.text = ""
	b.tooltip_text = tip
	b.custom_minimum_size = min_sz
	b.icon = UITheme.load_icon(icon_path)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	b.expand_icon = false
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	b.add_theme_constant_override("icon_max_width", 22)
	UITheme.style_button(b, UITheme.COL_BG_ELEVATED, border, 13)
	_apply_compact_toolbar_padding(b, border, false, 3, 2)
	_set_toolbar_icon_tint(b, UITheme.COL_TEXT_PRIMARY)
	return b


func _set_toolbar_icon_tint(b: Button, tint: Color) -> void:
	if b == null:
		return
	b.add_theme_color_override("icon_normal_color", tint)
	b.add_theme_color_override("icon_hover_color", UITheme.COL_TEXT_PRIMARY)
	b.add_theme_color_override("icon_pressed_color", tint)
	b.add_theme_color_override("icon_hover_pressed_color", UITheme.COL_TEXT_PRIMARY)


func _apply_compact_toolbar_padding(b: Button, border: Color = UITheme.COL_BORDER, active: bool = false, pad_h: int = 5, pad_v: int = 2) -> void:
	if b == null:
		return
	var bg_norm: Color = UITheme.COL_BG_ELEVATED if not active else UITheme.COL_BG_HOVER
	b.add_theme_stylebox_override("normal", UITheme.make_flat_style(bg_norm, border, 2 if active else 1, pad_h, pad_v))
	b.add_theme_stylebox_override("hover", UITheme.make_flat_style(UITheme.COL_BG_HOVER, UITheme.COL_FOCUS, 1, pad_h, pad_v))
	b.add_theme_stylebox_override("pressed", UITheme.make_flat_style(UITheme.COL_BG_SLOT, UITheme.COL_FOCUS, 2, pad_h, pad_v))
	b.add_theme_color_override("font_pressed_color", UITheme.COL_TEXT_PRIMARY)


func _style_toggle_button(b: Button, active: bool, accent: Color, pad_h: int = 10, pad_v: int = 5) -> void:
	if b == null:
		return
	var is_compact: bool = (pad_v <= 3)
	var border_col: Color = accent if active else UITheme.COL_BORDER
	var bw: int = 2 if active else 1
	if is_compact:
		b.add_theme_stylebox_override("normal", UITheme.make_flat_style(UITheme.COL_BG_ELEVATED if active else UITheme.COL_BG_SLOT, border_col, bw, pad_h, pad_v))
		b.add_theme_stylebox_override("hover", UITheme.make_flat_style(UITheme.COL_BG_HOVER, UITheme.COL_FOCUS, 1, pad_h, pad_v))
		b.add_theme_stylebox_override("pressed", UITheme.make_flat_style(UITheme.COL_BG_ELEVATED, accent, 2, pad_h, pad_v))
	else:
		b.add_theme_stylebox_override("normal", UITheme.make_button_style(UITheme.COL_BG_ELEVATED, border_col, bw, pad_h, pad_v))
		b.add_theme_stylebox_override("hover", UITheme.make_button_style(UITheme.COL_BG_HOVER, UITheme.COL_FOCUS, 1, pad_h, pad_v))
		b.add_theme_stylebox_override("pressed", UITheme.make_button_style(UITheme.COL_BG_ELEVATED, accent, 2, pad_h, pad_v))
	b.add_theme_color_override("font_pressed_color", UITheme.COL_TEXT_PRIMARY)
