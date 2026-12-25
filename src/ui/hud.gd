class_name GameHUD
extends Control

# Top Tactical HUD + Tactical Pause 2px #38BDF8 Screen Border + Core Inventory Popup
# Adheres strictly to DESIGN.md v1.1 §2 (WCAG AA/AAA, min font 11px, zero-overflow).

signal tech_tree_toggled
signal xray_toggled
signal pause_toggled
signal save_requested
signal menu_requested
signal mute_toggled
signal call_wave_requested

const COL_BG_PANEL := Color(0.071, 0.094, 0.129, 0.92) # #121821 92%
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
const COL_POWER := Color("#FFE047")
const COL_FLUID := Color("#38BDF8")

const KEY_RESOURCES: Array[String] = [
	"wood", "stone", "iron_ore", "iron_ingot", "copper_ingot", "coal", "steel", "concrete"
]

var world: SimWorld = null
var _paused: bool = false
var _xray_active: bool = false
var _muted: bool = false
var _ui_built: bool = false

var _pause_border: Panel = null
var _pause_banner: PanelContainer = null
var _top_bar: PanelContainer = null
var _core_strip: HBoxContainer = null
var _res_labels: Dictionary = {} # res_id -> Label
var _cap_label: Label = null
var _expand_btn: Button = null
var _core_popup: PanelContainer = null
var _core_popup_grid: GridContainer = null

var _power_label: Label = null
var _brownout_pill: Label = null
var _wave_label: Label = null
var _wave_dir_label: Label = null
var _call_wave_btn: Button = null
var _unit_cap_label: Label = null

var _btn_tech: Button = null
var _btn_xray: Button = null
var _btn_pause: Button = null
var _btn_mute: Button = null
var _toast_label: Label = null
var _toast_ttl: float = 0.0
var _icon_cache: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ensure_built()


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
	_btn_pause.text = "Tiếp tục [Space]" if _paused else "Tạm dừng [Space]"


func set_xray_state(active: bool) -> void:
	_xray_active = active
	_ensure_built()
	_btn_xray.button_pressed = active
	_style_toggle_button(_btn_xray, active, COL_FLUID)


func set_mute_state(muted: bool) -> void:
	_muted = muted
	_ensure_built()
	_btn_mute.text = "Âm: Tắt" if _muted else "Âm: Bật"


func show_toast(msg: String, col: Color = COL_FOCUS) -> void:
	_ensure_built()
	_toast_label.text = msg
	_toast_label.add_theme_color_override("font_color", col)
	_toast_label.visible = true
	_toast_ttl = 2.6


func _process(delta: float) -> void:
	if _toast_ttl > 0.0:
		_toast_ttl -= delta
		if _toast_ttl <= 0.0 and _toast_label != null:
			_toast_label.visible = false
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
				_wave_label.add_theme_color_override("font_color", COL_ERR)
			else:
				var secs: int = maxi(0, int(ceil(cd)))
				_wave_label.text = "Sóng %d/%d · %02d:%02d" % [w_idx + 1, max_w, secs / 60, secs % 60]
				_wave_label.add_theme_color_override("font_color", COL_TEXT_PRIMARY)

			var dir_v: Variant = snap.get("next_wave_direction", Vector2i.ZERO)
			if (has_radar or active_e > 0) and dir_v is Vector2i and (dir_v as Vector2i) != Vector2i.ZERO:
				_wave_dir_label.text = "Hướng: %s" % _dir_name_vi(dir_v as Vector2i)
				_wave_dir_label.visible = true
			else:
				_wave_dir_label.visible = false

		if world.combat_system.has_method("get_unit_cap_summary"):
			var u_sum: Dictionary = world.combat_system.call("get_unit_cap_summary") as Dictionary
			_unit_cap_label.text = "Quân: %d/%d" % [int(u_sum.get("count", 0)), int(u_sum.get("cap", 4))]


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
	border_sb.border_color = Color(COL_FLUID, 0.60)
	border_sb.set_border_width_all(2)
	_pause_border.add_theme_stylebox_override("panel", border_sb)
	_pause_border.visible = false
	add_child(_pause_border)

	# 2. Top Bar
	_top_bar = PanelContainer.new()
	_top_bar.name = "TopBar"
	_top_bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_top_bar.custom_minimum_size = Vector2(0, 46)
	_top_bar.add_theme_stylebox_override("panel", _make_panel_style(COL_BG_PANEL, COL_BORDER, 1))
	add_child(_top_bar)

	var root_hb := HBoxContainer.new()
	root_hb.add_theme_constant_override("separation", 10)
	root_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_top_bar.add_child(root_hb)

	# Section A: Core Storage strip
	_core_strip = HBoxContainer.new()
	_core_strip.add_theme_constant_override("separation", 6)
	_core_strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_core_strip.clip_contents = true
	root_hb.add_child(_core_strip)

	for rid: String in KEY_RESOURCES:
		var slot := HBoxContainer.new()
		slot.add_theme_constant_override("separation", 3)
		var icon_rect := TextureRect.new()
		icon_rect.custom_minimum_size = Vector2(16, 16)
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon_rect.texture = _get_resource_tex(rid)
		slot.add_child(icon_rect)

		var lbl := Label.new()
		lbl.text = "0"
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", COL_TEXT_PRIMARY)
		slot.add_child(lbl)
		_res_labels[rid] = lbl
		_core_strip.add_child(slot)

	_cap_label = Label.new()
	_cap_label.text = "/1000"
	_cap_label.add_theme_font_size_override("font_size", 11)
	_cap_label.add_theme_color_override("font_color", COL_TEXT_MUTED)
	_core_strip.add_child(_cap_label)

	_expand_btn = _make_button("Kho [+]", COL_BG_ELEVATED, COL_BORDER)
	_expand_btn.pressed.connect(_toggle_core_popup)
	_core_strip.add_child(_expand_btn)

	# Section B: Power Balance
	var pwr_box := HBoxContainer.new()
	pwr_box.add_theme_constant_override("separation", 6)
	root_hb.add_child(pwr_box)

	_power_label = Label.new()
	_power_label.text = "⚡ 0/0 kW (100%)"
	_power_label.add_theme_font_size_override("font_size", 12)
	_power_label.add_theme_color_override("font_color", COL_POWER)
	pwr_box.add_child(_power_label)

	_brownout_pill = Label.new()
	_brownout_pill.text = "SỤT ÁP"
	_brownout_pill.add_theme_font_size_override("font_size", 11)
	_brownout_pill.add_theme_color_override("font_color", COL_WARN)
	_brownout_pill.visible = false
	pwr_box.add_child(_brownout_pill)

	# Section C: Wave & Unit Cap
	var wave_box := HBoxContainer.new()
	wave_box.add_theme_constant_override("separation", 6)
	root_hb.add_child(wave_box)

	_wave_label = Label.new()
	_wave_label.text = "Sóng 1/15 · 01:00"
	_wave_label.add_theme_font_size_override("font_size", 12)
	_wave_label.add_theme_color_override("font_color", COL_TEXT_PRIMARY)
	wave_box.add_child(_wave_label)

	_wave_dir_label = Label.new()
	_wave_dir_label.text = ""
	_wave_dir_label.add_theme_font_size_override("font_size", 11)
	_wave_dir_label.add_theme_color_override("font_color", COL_WARN)
	_wave_dir_label.visible = false
	wave_box.add_child(_wave_dir_label)

	_call_wave_btn = _make_button("Gọi Sóng", COL_BG_ELEVATED, COL_WARN)
	_call_wave_btn.pressed.connect(func() -> void: call_wave_requested.emit())
	wave_box.add_child(_call_wave_btn)

	_unit_cap_label = Label.new()
	_unit_cap_label.text = "Quân: 0/4"
	_unit_cap_label.add_theme_font_size_override("font_size", 12)
	_unit_cap_label.add_theme_color_override("font_color", COL_FLUID)
	wave_box.add_child(_unit_cap_label)

	# Section D: Utility Actions
	var util_box := HBoxContainer.new()
	util_box.add_theme_constant_override("separation", 4)
	root_hb.add_child(util_box)

	_btn_tech = _make_button("Công nghệ [T]", COL_BG_ELEVATED, COL_BORDER)
	_btn_tech.pressed.connect(func() -> void: tech_tree_toggled.emit())
	util_box.add_child(_btn_tech)

	_btn_xray = _make_button("Soi Ngầm [Tab]", COL_BG_ELEVATED, COL_BORDER)
	_btn_xray.toggle_mode = true
	_btn_xray.pressed.connect(func() -> void: xray_toggled.emit())
	util_box.add_child(_btn_xray)

	_btn_pause = _make_button("Tạm dừng [Space]", COL_BG_ELEVATED, COL_BORDER)
	_btn_pause.pressed.connect(func() -> void: pause_toggled.emit())
	util_box.add_child(_btn_pause)

	_btn_mute = _make_button("Âm: Bật", COL_BG_ELEVATED, COL_BORDER)
	_btn_mute.pressed.connect(func() -> void: mute_toggled.emit())
	util_box.add_child(_btn_mute)

	var btn_save := _make_button("Lưu", COL_BG_ELEVATED, COL_BORDER)
	btn_save.pressed.connect(func() -> void: save_requested.emit())
	util_box.add_child(btn_save)

	var btn_menu := _make_button("Menu [Esc]", COL_BG_ELEVATED, COL_BORDER)
	btn_menu.pressed.connect(func() -> void: menu_requested.emit())
	util_box.add_child(btn_menu)

	# 3. Tactical Pause Banner
	_pause_banner = PanelContainer.new()
	_pause_banner.name = "TacticalPauseBanner"
	_pause_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_pause_banner.offset_left = -140
	_pause_banner.offset_right = 140
	_pause_banner.offset_top = 52
	_pause_banner.offset_bottom = 82
	_pause_banner.add_theme_stylebox_override("panel", _make_panel_style(COL_BG_PANEL, COL_FLUID, 2))
	_pause_banner.visible = false
	var p_lbl := Label.new()
	p_lbl.text = "TẠM DỪNG CHIẾN THUẬT"
	p_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p_lbl.add_theme_font_size_override("font_size", 13)
	p_lbl.add_theme_color_override("font_color", COL_FLUID)
	_pause_banner.add_child(p_lbl)
	add_child(_pause_banner)

	# 4. Expandable Core Inventory Popup
	_core_popup = PanelContainer.new()
	_core_popup.name = "CoreInventoryPopup"
	_core_popup.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_core_popup.offset_left = 12
	_core_popup.offset_top = 52
	_core_popup.custom_minimum_size = Vector2(460, 260)
	_core_popup.add_theme_stylebox_override("panel", _make_panel_style(COL_BG_PANEL, COL_FOCUS, 1))
	_core_popup.visible = false
	add_child(_core_popup)

	var pop_vb := VBoxContainer.new()
	pop_vb.add_theme_constant_override("separation", 6)
	_core_popup.add_child(pop_vb)

	var pop_hdr := HBoxContainer.new()
	var pop_title := Label.new()
	pop_title.text = "Kho Trung Tâm (C1 Core)"
	pop_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pop_title.add_theme_font_size_override("font_size", 14)
	pop_title.add_theme_color_override("font_color", COL_TEXT_PRIMARY)
	pop_hdr.add_child(pop_title)
	var pop_close := _make_button("Đóng", COL_BG_ELEVATED, COL_BORDER)
	pop_close.pressed.connect(func() -> void: _core_popup.visible = false)
	pop_hdr.add_child(pop_close)
	pop_vb.add_child(pop_hdr)

	var pop_scroll := ScrollContainer.new()
	pop_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pop_scroll.custom_minimum_size = Vector2(440, 200)
	pop_vb.add_child(pop_scroll)

	_core_popup_grid = GridContainer.new()
	_core_popup_grid.columns = 3
	_core_popup_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_core_popup_grid.add_theme_constant_override("h_separation", 8)
	_core_popup_grid.add_theme_constant_override("v_separation", 4)
	pop_scroll.add_child(_core_popup_grid)

	# 5. Toast feedback label
	_toast_label = Label.new()
	_toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_label.offset_left = -220
	_toast_label.offset_right = 220
	_toast_label.offset_top = 88
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 13)
	_toast_label.visible = false
	add_child(_toast_label)


func _toggle_core_popup() -> void:
	_core_popup.visible = not _core_popup.visible
	if _core_popup.visible:
		_refresh_core_popup()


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
			lbl.add_theme_color_override("font_color", COL_WARN if amt >= cap else COL_TEXT_PRIMARY)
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
	var keys: Array = inv.keys()
	keys.sort()
	for k_var: Variant in keys:
		var rid: String = str(k_var)
		var amt: int = int(inv[k_var])
		if amt <= 0:
			continue
		var r_def: Dictionary = world.resources_by_id.get(rid, {}) as Dictionary
		var name_vi: String = str(r_def.get("name_vi", rid))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		var ic := TextureRect.new()
		ic.custom_minimum_size = Vector2(16, 16)
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic.texture = _get_resource_tex(rid)
		row.add_child(ic)
		var lbl := Label.new()
		lbl.text = "%s: %d/%d" % [name_vi, amt, cap]
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", COL_WARN if amt >= cap else COL_TEXT_SECONDARY)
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
	_power_label.text = p_txt
	_power_label.add_theme_color_override("font_color", COL_ERR if eff < 50 else (COL_WARN if brownout else COL_POWER))
	_brownout_pill.visible = brownout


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

	_btn_tech.text = "Công nghệ [T] (%d)" % ready_count if ready_count > 0 else "Công nghệ [T]"
	_style_toggle_button(_btn_tech, ready_count > 0, COL_FOCUS)


func _dir_name_vi(d: Vector2i) -> String:
	if absf(float(d.x)) >= absf(float(d.y)):
		return "Đông" if d.x > 0 else "Tây"
	return "Nam" if d.y > 0 else "Bắc"


func _get_resource_tex(rid: String) -> Texture2D:
	if _icon_cache.has(rid):
		return _icon_cache[rid] as Texture2D
	var path: String = "res://assets/icons/resources/%s.png" % rid
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is Texture2D:
			_icon_cache[rid] = res
			return res as Texture2D
	return null


func _make_panel_style(bg: Color, border: Color, border_w: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb


func _make_button(label_txt: String, bg: Color, border: Color) -> Button:
	var b := Button.new()
	b.text = label_txt
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_color_override("font_color", COL_TEXT_PRIMARY)
	b.add_theme_stylebox_override("normal", _make_panel_style(bg, border, 1))
	b.add_theme_stylebox_override("hover", _make_panel_style(bg.lightened(0.1), COL_FOCUS, 1))
	b.add_theme_stylebox_override("pressed", _make_panel_style(bg.darkened(0.1), COL_FOCUS, 2))
	return b


func _style_toggle_button(b: Button, active: bool, accent: Color) -> void:
	b.add_theme_stylebox_override("normal", _make_panel_style(COL_BG_ELEVATED, accent if active else COL_BORDER, 2 if active else 1))
