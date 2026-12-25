class_name BuildBar
extends PanelContainer

# Bottom 8-Group Build Dock + Gravel Road + Deconstruct [X] + Rich Hover Tooltip
# Supports all 81 building variants (74 GDD codes + 7 split pairs).

signal building_selected(building_id: String)
signal deconstruct_toggled(active: bool)
signal center_core_requested
signal tech_tree_requested

const COL_BG_PANEL := Color(0.071, 0.094, 0.129, 0.92)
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

const GROUPS: Array[Dictionary] = [
	{ "id": "K", "label": "K · Khai thác" },
	{ "id": "V", "label": "V · Vận chuyển" },
	{ "id": "M", "label": "M · Chế biến" },
	{ "id": "D", "label": "D · Điện lực" },
	{ "id": "T", "label": "T · Tường/Thủ" },
	{ "id": "W", "label": "W · Tháp pháo" },
	{ "id": "R", "label": "R · Robot" },
	{ "id": "C", "label": "C · Trung tâm" },
]

var world: SimWorld = null
var active_group: String = "K"
var selected_building_id: String = ""
var deconstruct_active: bool = false

var _ui_built: bool = false
var _tab_buttons: Dictionary = {} # group_id -> Button
var _items_box: HBoxContainer = null
var _btn_gravel: Button = null
var _btn_deconstruct: Button = null
var _tooltip_panel: PanelContainer = null
var _tooltip_title: Label = null
var _tooltip_meta: Label = null
var _tooltip_cost: RichTextLabel = null
var _tooltip_notes: Label = null
var _hovered_bid: String = ""
var _tex_cache: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_built()


func set_world(p_world: SimWorld) -> void:
	world = p_world
	_ensure_built()
	if world != null:
		if not world.tech_node_unlocked.is_connected(_on_world_updated):
			world.tech_node_unlocked.connect(_on_world_updated)
		if not world.core_inventory_changed.is_connected(_on_core_updated):
			world.core_inventory_changed.connect(_on_core_updated)
	_rebuild_items()


func set_selected_building(bid: String) -> void:
	selected_building_id = bid
	if not bid.is_empty():
		deconstruct_active = false
	_refresh_selection_visuals()


func set_deconstruct_active(active: bool) -> void:
	deconstruct_active = active
	if active:
		selected_building_id = ""
	_refresh_selection_visuals()


func _ensure_built() -> void:
	if _ui_built:
		return
	_ui_built = true

	set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	offset_top = -126
	offset_bottom = -6
	offset_left = 12
	offset_right = -12
	custom_minimum_size = Vector2(0, 120)
	add_theme_stylebox_override("panel", _make_sb(COL_BG_PANEL, COL_BORDER, 1))

	var outer_vb := VBoxContainer.new()
	outer_vb.add_theme_constant_override("separation", 6)
	outer_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(outer_vb)

	# Row 1: 8 Group Tabs + Quick Tools (Gravel Road, Deconstruct [X], Tech Tree)
	var tab_hb := HBoxContainer.new()
	tab_hb.add_theme_constant_override("separation", 4)
	tab_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer_vb.add_child(tab_hb)

	var tabs_scroll := ScrollContainer.new()
	tabs_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs_scroll.custom_minimum_size = Vector2(200, 30)
	tab_hb.add_child(tabs_scroll)

	var tabs_inner := HBoxContainer.new()
	tabs_inner.add_theme_constant_override("separation", 4)
	tabs_scroll.add_child(tabs_inner)

	for g: Dictionary in GROUPS:
		var gid: String = str(g["id"])
		var btn := _make_btn(str(g["label"]), COL_BG_ELEVATED, COL_BORDER)
		btn.pressed.connect(func() -> void: _select_group(gid))
		tabs_inner.add_child(btn)
		_tab_buttons[gid] = btn

	_btn_gravel = _make_btn("Rải Sỏi (+25% Bot)", COL_BG_ELEVATED, COL_BORDER)
	_btn_gravel.pressed.connect(func() -> void:
		deconstruct_active = false
		selected_building_id = "" if selected_building_id == "gravel_road" else "gravel_road"
		_refresh_selection_visuals()
		building_selected.emit(selected_building_id)
	)
	tab_hb.add_child(_btn_gravel)

	_btn_deconstruct = _make_btn("Phá hủy [X]", COL_BG_ELEVATED, COL_ERR)
	_btn_deconstruct.pressed.connect(func() -> void:
		deconstruct_active = not deconstruct_active
		if deconstruct_active:
			selected_building_id = ""
		_refresh_selection_visuals()
		deconstruct_toggled.emit(deconstruct_active)
	)
	tab_hb.add_child(_btn_deconstruct)

	var btn_tech := _make_btn("Cây Công nghệ [T]", COL_BG_ELEVATED, COL_FOCUS)
	btn_tech.pressed.connect(func() -> void: tech_tree_requested.emit())
	tab_hb.add_child(btn_tech)

	# Row 2: Building slots for selected group
	var items_scroll := ScrollContainer.new()
	items_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	items_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	items_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	items_scroll.custom_minimum_size = Vector2(0, 72)
	outer_vb.add_child(items_scroll)

	_items_box = HBoxContainer.new()
	_items_box.add_theme_constant_override("separation", 6)
	items_scroll.add_child(_items_box)

	# Floating Tooltip anchored cleanly above BuildBar
	_tooltip_panel = PanelContainer.new()
	_tooltip_panel.name = "BuildTooltip"
	_tooltip_panel.top_level = false
	_tooltip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_tooltip_panel.position = Vector2(0, -158)
	_tooltip_panel.custom_minimum_size = Vector2(360, 140)
	_tooltip_panel.add_theme_stylebox_override("panel", _make_sb(COL_BG_PANEL, COL_FOCUS, 1))
	_tooltip_panel.visible = false
	add_child(_tooltip_panel)

	var tt_vb := VBoxContainer.new()
	tt_vb.add_theme_constant_override("separation", 3)
	_tooltip_panel.add_child(tt_vb)

	_tooltip_title = Label.new()
	_tooltip_title.add_theme_font_size_override("font_size", 14)
	_tooltip_title.add_theme_color_override("font_color", COL_TEXT_PRIMARY)
	tt_vb.add_child(_tooltip_title)

	_tooltip_meta = Label.new()
	_tooltip_meta.add_theme_font_size_override("font_size", 11)
	_tooltip_meta.add_theme_color_override("font_color", COL_FOCUS)
	tt_vb.add_child(_tooltip_meta)

	_tooltip_cost = RichTextLabel.new()
	_tooltip_cost.bbcode_enabled = true
	_tooltip_cost.fit_content = true
	_tooltip_cost.scroll_active = false
	_tooltip_cost.add_theme_font_size_override("normal_font_size", 12)
	tt_vb.add_child(_tooltip_cost)

	_tooltip_notes = Label.new()
	_tooltip_notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tooltip_notes.custom_minimum_size = Vector2(340, 0)
	_tooltip_notes.add_theme_font_size_override("font_size", 12)
	_tooltip_notes.add_theme_color_override("font_color", COL_TEXT_SECONDARY)
	tt_vb.add_child(_tooltip_notes)


func _select_group(gid: String) -> void:
	active_group = gid
	_rebuild_items()


func _rebuild_items() -> void:
	if not _ui_built or _items_box == null:
		return
	for c: Node in _items_box.get_children():
		c.queue_free()
	if world == null:
		return

	var list: Array[Dictionary] = []
	for bid_var: Variant in world.buildings_by_id.keys():
		var def: Dictionary = world.buildings_by_id[bid_var] as Dictionary
		if str(def.get("group", "")) == active_group:
			list.append(def)

	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ta: int = int(a.get("tier", 0))
		var tb: int = int(b.get("tier", 0))
		if ta != tb:
			return ta < tb
		return str(a.get("building_id", "")) < str(b.get("building_id", ""))
	)

	for def: Dictionary in list:
		var bid: String = str(def.get("building_id", ""))
		var unlocked: bool = _is_building_unlocked(def)
		var buildable: bool = bool(def.get("buildable", true))
		var can_afford: bool = _can_afford(def)

		var slot_btn := Button.new()
		slot_btn.focus_mode = Control.FOCUS_NONE
		slot_btn.custom_minimum_size = Vector2(82, 68)
		slot_btn.set_meta("bid", bid)

		var border_col: Color = COL_BORDER
		if bid == selected_building_id:
			border_col = COL_FOCUS
		elif not unlocked:
			border_col = Color("#1E293B")
		elif not can_afford and buildable:
			border_col = Color(COL_ERR, 0.55)
		slot_btn.add_theme_stylebox_override("normal", _make_sb(COL_BG_SLOT, border_col, 2 if bid == selected_building_id else 1))
		slot_btn.add_theme_stylebox_override("hover", _make_sb(COL_BG_ELEVATED, COL_FOCUS, 1))

		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		slot_btn.add_child(vb)

		var tex_rect := TextureRect.new()
		tex_rect.custom_minimum_size = Vector2(32, 32)
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tex_rect.texture = _get_building_icon(bid)
		tex_rect.modulate = Color(1, 1, 1, 1) if unlocked else Color(0.45, 0.50, 0.58, 0.45)
		vb.add_child(tex_rect)

		var code_lbl := Label.new()
		var sz_v: int = int(def.get("size", 1))
		code_lbl.text = "%s (%dx%d)" % [bid, sz_v, sz_v] if unlocked else "%s [Khóa]" % bid
		code_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		code_lbl.add_theme_font_size_override("font_size", 11)
		code_lbl.add_theme_color_override("font_color", COL_TEXT_PRIMARY if unlocked else COL_TEXT_MUTED)
		code_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(code_lbl)

		slot_btn.pressed.connect(func() -> void: _on_slot_pressed(bid, def))
		slot_btn.mouse_entered.connect(func() -> void: _show_tooltip(bid, def, slot_btn.global_position.x))
		slot_btn.mouse_exited.connect(func() -> void:
			if _hovered_bid == bid:
				_tooltip_panel.visible = false
		)
		_items_box.add_child(slot_btn)

	_refresh_selection_visuals()


func _on_slot_pressed(bid: String, def: Dictionary) -> void:
	if bid == "C1" and not bool(def.get("buildable", true)):
		center_core_requested.emit()
		return
	if not _is_building_unlocked(def):
		tech_tree_requested.emit()
		return
	deconstruct_active = false
	selected_building_id = "" if selected_building_id == bid else bid
	_refresh_selection_visuals()
	building_selected.emit(selected_building_id)


func _refresh_selection_visuals() -> void:
	if not _ui_built:
		return
	for gid_var: Variant in _tab_buttons.keys():
		var gid: String = str(gid_var)
		var btn: Button = _tab_buttons[gid_var] as Button
		var is_act: bool = (gid == active_group)
		btn.add_theme_stylebox_override("normal", _make_sb(COL_BG_ELEVATED if is_act else COL_BG_SLOT, COL_FOCUS if is_act else COL_BORDER, 2 if is_act else 1))

	if _btn_gravel != null:
		var g_act: bool = (selected_building_id == "gravel_road")
		_btn_gravel.add_theme_stylebox_override("normal", _make_sb(COL_BG_ELEVATED, COL_FOCUS if g_act else COL_BORDER, 2 if g_act else 1))

	if _btn_deconstruct != null:
		_btn_deconstruct.add_theme_stylebox_override("normal", _make_sb(COL_BG_ELEVATED, COL_ERR if deconstruct_active else COL_BORDER, 2 if deconstruct_active else 1))

	if _items_box != null:
		for c: Node in _items_box.get_children():
			if c is Button:
				var b: Button = c as Button
				var bid: String = str(b.get_meta("bid", ""))
				if bid == selected_building_id:
					b.add_theme_stylebox_override("normal", _make_sb(COL_BG_ELEVATED, COL_FOCUS, 2))


func _show_tooltip(bid: String, def: Dictionary, slot_global_x: float) -> void:
	_hovered_bid = bid
	var unlocked: bool = _is_building_unlocked(def)
	var name_vi: String = str(def.get("name_vi", bid))
	var tier: int = int(def.get("tier", 0))
	var sz: int = int(def.get("size", 1))
	var layer_i: int = int(def.get("layer", 1))
	var layer_txt: String = "L0 Ngầm" if layer_i == 0 else ("L2 Trên không" if layer_i == 2 else "L1 Mặt đất")
	var pwr: float = float(def.get("power_kw", 0.0))
	var pwr_txt: String = ""
	if pwr > 0.0:
		pwr_txt = " · +%d kW" % int(pwr)
	elif pwr < 0.0:
		pwr_txt = " · %d kW" % int(pwr)

	_tooltip_title.text = "%s [%s]" % [name_vi, bid]
	_tooltip_meta.text = "Tầng T%d · %dx%d · %s%s" % [tier, sz, sz, layer_txt, pwr_txt]

	if not unlocked:
		var t_id: String = str(def.get("tech_node_id", def.get("tech_node", "")))
		var t_node: Dictionary = world.tech_nodes_by_id.get(t_id, {}) as Dictionary
		var t_name: String = str(t_node.get("name_vi", t_id))
		_tooltip_cost.text = "[color=#FF6B6B]Chưa mở khóa — Cần nhánh: %s[/color]" % t_name
	elif not bool(def.get("buildable", true)):
		_tooltip_cost.text = "[color=#56CCF2]Có sẵn đầu màn (Click để về Tâm)[/color]"
	else:
		var cost: Dictionary = def.get("cost", {}) as Dictionary
		var parts: PackedStringArray = []
		var inv: Dictionary = world.get_core_inventory()
		for rid_var: Variant in cost.keys():
			var rid: String = str(rid_var)
			var need: int = int(cost[rid_var])
			var have: int = int(inv.get(rid, 0))
			var r_name: String = str((world.resources_by_id.get(rid, {}) as Dictionary).get("name_vi", rid))
			var hex: String = "#2ED573" if have >= need else "#FF6B6B"
			parts.append("[color=%s]%s: %d/%d[/color]" % [hex, r_name, have, need])
		_tooltip_cost.text = "Chi phí: " + (", ".join(parts) if not parts.is_empty() else "Miễn phí")

	_tooltip_notes.text = str(def.get("notes", ""))
	var local_x: float = clampf(slot_global_x - global_position.x, 0.0, maxf(0.0, size.x - 370.0))
	_tooltip_panel.position = Vector2(local_x, -160.0)
	_tooltip_panel.visible = true


func _is_building_unlocked(def: Dictionary) -> bool:
	if world == null:
		return false
	var req: String = str(def.get("tech_node_id", def.get("tech_node", "")))
	if req.is_empty():
		return true
	return world.unlocked_techs.has(req)


func _can_afford(def: Dictionary) -> bool:
	if world == null:
		return false
	var cost: Dictionary = def.get("cost", {}) as Dictionary
	for rid_var: Variant in cost.keys():
		if int(world.core_inventory.get(str(rid_var), 0)) < int(cost[rid_var]):
			return false
	return true


func _get_building_icon(bid: String) -> Texture2D:
	if _tex_cache.has(bid):
		return _tex_cache[bid] as Texture2D
	var path: String = "res://assets/sprites/buildings/%s_idle.png" % bid
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is Texture2D:
			_tex_cache[bid] = res
			return res as Texture2D
	return null


func _on_world_updated(_arg: String) -> void:
	_rebuild_items()


func _on_core_updated(_rid: String, _amt: int, _cap: int) -> void:
	if _hovered_bid != "" and _tooltip_panel.visible and world.buildings_by_id.has(_hovered_bid):
		_show_tooltip(_hovered_bid, world.buildings_by_id[_hovered_bid] as Dictionary, _tooltip_panel.global_position.x)
	_rebuild_items()


func _make_sb(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb


func _make_btn(txt: String, bg: Color, border: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_color_override("font_color", COL_TEXT_PRIMARY)
	b.add_theme_stylebox_override("normal", _make_sb(bg, border, 1))
	b.add_theme_stylebox_override("hover", _make_sb(bg.lightened(0.1), COL_FOCUS, 1))
	return b
