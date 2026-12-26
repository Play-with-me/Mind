class_name BuildBar
extends PanelContainer

# Categorized & Tier-Badged Mindustry-Style Build Dock (DESIGN.md v1.1 §2, §5, §7)
# Supports 8 groups (K..C), 81 variants sorted T0->T3, 1..9 quick slots,
# R/F orientation badge, and height-aware anti-clipping hover tooltip.

signal building_selected(building_id: String)
signal deconstruct_toggled(active: bool)
signal center_core_requested
signal tech_tree_requested
signal rotate_requested
signal flip_requested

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

const GROUPS: Array[Dictionary] = [
	{ "id": "K", "label": "K · Khai thác", "short": "K·Khai" },
	{ "id": "V", "label": "V · Vận chuyển", "short": "V·Vận" },
	{ "id": "M", "label": "M · Chế biến", "short": "M·Chế" },
	{ "id": "D", "label": "D · Điện lực", "short": "D·Điện" },
	{ "id": "T", "label": "T · Tường/Thủ", "short": "T·Thủ" },
	{ "id": "W", "label": "W · Tháp pháo", "short": "W·Pháo" },
	{ "id": "R", "label": "R · Robot", "short": "R·Bot" },
	{ "id": "C", "label": "C · Trung tâm", "short": "C·Core" },
]

var world: SimWorld = null
var active_group: String = "K"
var selected_building_id: String = ""
var deconstruct_active: bool = false

var _placement_dir: int = 0
var _placement_flipped: bool = false
var _last_vp_size: Vector2 = Vector2(1920.0, 1080.0)
var _compact_mode: bool = false
var _ui_built: bool = false

var _tab_buttons: Dictionary = {} # group_id -> Button
var _tabs_scroll: ScrollContainer = null
var _items_scroll: ScrollContainer = null
var _items_box: HBoxContainer = null
var _slot_entries: Array[Dictionary] = []

var _orient_badge: PanelContainer = null
var _orient_lbl: Label = null
var _btn_rotate: Button = null
var _btn_flip: Button = null
var _btn_gravel: Button = null
var _btn_deconstruct: Button = null
var _btn_core: Button = null

var _tooltip_panel: PanelContainer = null
var _tooltip_title: Label = null
var _tooltip_meta: Label = null
var _tooltip_cost: RichTextLabel = null
var _tooltip_notes: Label = null
var _hovered_bid: String = ""
var _hovered_global_x: float = 0.0
var _clamping_tooltip: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	UITheme.apply_theme(self)
	_ensure_built()
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_vp_resized):
		vp.size_changed.connect(_on_vp_resized)
	update_layout_for_viewport(_get_vp_size())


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


func select_quick_slot(slot_index: int) -> void:
	_ensure_built()
	if slot_index < 0 or slot_index >= 9:
		return
	if slot_index >= _slot_entries.size():
		return
	var entry: Dictionary = _slot_entries[slot_index]
	var bid: String = str(entry.get("bid", ""))
	var def: Dictionary = entry.get("def", {}) as Dictionary
	if bid.is_empty() or def.is_empty():
		return
	_on_slot_pressed(bid, def)


func set_orientation_state(dir: int, flipped: bool) -> void:
	_placement_dir = posmod(dir, 4)
	_placement_flipped = flipped
	_ensure_built()
	_refresh_orientation_label()


func update_layout_for_viewport(vp_size: Vector2) -> void:
	_ensure_built()
	var vp: Vector2 = vp_size if (vp_size.x > 0.0 and vp_size.y > 0.0) else Vector2(1920.0, 1080.0)
	_last_vp_size = vp
	_compact_mode = vp.x <= 1360.0

	var margin_x: float = 8.0 if _compact_mode else 12.0
	var bottom_margin: float = 6.0
	var bar_h: float = 136.0
	var bar_w: float = maxf(320.0, vp.x - margin_x * 2.0)

	var use_short_tabs: bool = vp.x < 1680.0
	for g: Dictionary in GROUPS:
		var gid: String = str(g["id"])
		if _tab_buttons.has(gid):
			var btn: Button = _tab_buttons[gid] as Button
			btn.text = str(g["short"]) if use_short_tabs else str(g["label"])

	_refresh_orientation_label()
	if _btn_gravel != null:
		_btn_gravel.text = "Rải Sỏi" if _compact_mode else "Rải Sỏi (+25%)"
	if _btn_deconstruct != null:
		_btn_deconstruct.text = "Phá [X]" if _compact_mode else "Phá hủy [X]"
	if _btn_core != null:
		_btn_core.text = "Core [C]" if _compact_mode else "Về Core [C]"

	var min_sz: Vector2 = get_combined_minimum_size()
	var actual_h: float = maxf(bar_h, min_sz.y)
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	custom_minimum_size = Vector2(0.0, actual_h)
	position = Vector2(margin_x, vp.y - bottom_margin - actual_h)
	size = Vector2(bar_w, actual_h)

	if _tooltip_panel != null and _tooltip_panel.visible:
		_clamp_tooltip_to_viewport()


func _ensure_built() -> void:
	if _ui_built:
		return
	_ui_built = true

	set_anchors_preset(Control.PRESET_TOP_LEFT)
	custom_minimum_size = Vector2(0.0, 136.0)
	add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COL_BG_PANEL, UITheme.COL_BORDER, 1, 8, 6))

	var outer_vb := VBoxContainer.new()
	outer_vb.add_theme_constant_override("separation", 5)
	outer_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer_vb.custom_minimum_size = Vector2.ZERO
	add_child(outer_vb)

	# Row 1: Group Tabs + Orientation Badge + Right-Side Tool Buttons
	var tab_hb := HBoxContainer.new()
	tab_hb.add_theme_constant_override("separation", 4)
	tab_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_hb.custom_minimum_size = Vector2.ZERO
	outer_vb.add_child(tab_hb)

	_tabs_scroll = ScrollContainer.new()
	_tabs_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs_scroll.custom_minimum_size = Vector2(0.0, 28.0)
	tab_hb.add_child(_tabs_scroll)

	var tabs_inner := HBoxContainer.new()
	tabs_inner.add_theme_constant_override("separation", 3)
	_tabs_scroll.add_child(tabs_inner)

	for g: Dictionary in GROUPS:
		var gid: String = str(g["id"])
		var btn := Button.new()
		btn.text = str(g["label"])
		UITheme.style_button(btn, UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER, 11)
		btn.pressed.connect(func() -> void: _select_group(gid))
		tabs_inner.add_child(btn)
		_tab_buttons[gid] = btn

	# Live Orientation Badge
	_orient_badge = PanelContainer.new()
	_orient_badge.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COL_BG_SLOT, UITheme.COL_BORDER, 1, 6, 3))
	tab_hb.add_child(_orient_badge)

	_orient_lbl = Label.new()
	_orient_lbl.text = "Hướng: Đông [R] · Lật: [F]"
	_orient_lbl.add_theme_font_size_override("font_size", 11)
	_orient_lbl.add_theme_color_override("font_color", UITheme.COL_FOCUS)
	_orient_badge.add_child(_orient_lbl)

	# Right-side tool buttons
	_btn_rotate = _make_tool_btn("Xoay [R]", "Xoay hướng đầu ra công trình [R]", UITheme.COL_BORDER)
	_btn_rotate.pressed.connect(func() -> void: rotate_requested.emit())
	tab_hb.add_child(_btn_rotate)

	_btn_flip = _make_tool_btn("Lật [F]", "Lật gương máy đa đầu ra / bẻ góc ống [F]", UITheme.COL_BORDER)
	_btn_flip.pressed.connect(func() -> void: flip_requested.emit())
	tab_hb.add_child(_btn_flip)

	_btn_gravel = _make_tool_btn("Rải Sỏi (+25%)", "Rải đường Sỏi tăng +25% tốc độ Robot trên Lớp 1", UITheme.COL_BORDER)
	_btn_gravel.pressed.connect(func() -> void:
		deconstruct_active = false
		selected_building_id = "" if selected_building_id == "gravel_road" else "gravel_road"
		_refresh_selection_visuals()
		building_selected.emit(selected_building_id)
	)
	tab_hb.add_child(_btn_gravel)

	_btn_deconstruct = _make_tool_btn("Phá hủy [X]", "Chế độ phá hủy công trình (hoàn 70% chi phí) [X]", UITheme.COL_ERR)
	_btn_deconstruct.pressed.connect(func() -> void:
		deconstruct_active = not deconstruct_active
		if deconstruct_active:
			selected_building_id = ""
		_refresh_selection_visuals()
		deconstruct_toggled.emit(deconstruct_active)
	)
	tab_hb.add_child(_btn_deconstruct)

	_btn_core = _make_tool_btn("Về Core [C]", "Đưa camera về Nhà chính C1 Core [C]", UITheme.COL_BORDER)
	_btn_core.pressed.connect(func() -> void: center_core_requested.emit())
	tab_hb.add_child(_btn_core)

	# Row 2: Building slots for selected group
	_items_scroll = ScrollContainer.new()
	_items_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_items_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_items_scroll.custom_minimum_size = Vector2(0.0, 88.0)
	outer_vb.add_child(_items_scroll)

	_items_box = HBoxContainer.new()
	_items_box.add_theme_constant_override("separation", 5)
	_items_scroll.add_child(_items_box)

	# Height-aware Anti-Clipping Floating Tooltip
	_tooltip_panel = PanelContainer.new()
	_tooltip_panel.name = "BuildTooltip"
	_tooltip_panel.top_level = false
	_tooltip_panel.z_index = 20
	_tooltip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_tooltip_panel.custom_minimum_size = Vector2(340.0, 0.0)
	_tooltip_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(UITheme.COL_BG_ELEVATED, UITheme.COL_FOCUS, 1, 10, 8))
	_tooltip_panel.visible = false
	_tooltip_panel.resized.connect(_clamp_tooltip_to_viewport)
	add_child(_tooltip_panel)

	var tt_vb := VBoxContainer.new()
	tt_vb.add_theme_constant_override("separation", 3)
	_tooltip_panel.add_child(tt_vb)

	_tooltip_title = Label.new()
	_tooltip_title.add_theme_font_size_override("font_size", 14)
	_tooltip_title.add_theme_color_override("font_color", UITheme.COL_TEXT_PRIMARY)
	tt_vb.add_child(_tooltip_title)

	_tooltip_meta = Label.new()
	_tooltip_meta.add_theme_font_size_override("font_size", 11)
	_tooltip_meta.add_theme_color_override("font_color", UITheme.COL_FOCUS)
	tt_vb.add_child(_tooltip_meta)

	_tooltip_cost = RichTextLabel.new()
	_tooltip_cost.bbcode_enabled = true
	_tooltip_cost.fit_content = true
	_tooltip_cost.scroll_active = false
	_tooltip_cost.add_theme_font_size_override("normal_font_size", 12)
	tt_vb.add_child(_tooltip_cost)

	_tooltip_notes = Label.new()
	_tooltip_notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tooltip_notes.custom_minimum_size = Vector2(320.0, 0.0)
	_tooltip_notes.add_theme_font_size_override("font_size", 12)
	_tooltip_notes.add_theme_color_override("font_color", UITheme.COL_TEXT_SECONDARY)
	tt_vb.add_child(_tooltip_notes)


func _select_group(gid: String) -> void:
	active_group = gid
	_rebuild_items()


func _rebuild_items() -> void:
	if not _ui_built or _items_box == null:
		return
	for c: Node in _items_box.get_children():
		c.queue_free()
	_slot_entries.clear()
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

	var slot_idx: int = 0
	for def: Dictionary in list:
		var bid: String = str(def.get("building_id", ""))
		var tier: int = int(def.get("tier", 0))
		var tier_col: Color = UITheme.get_tier_color(tier)
		var unlocked: bool = _is_building_unlocked(def)
		var buildable: bool = bool(def.get("buildable", true))
		var can_afford: bool = _can_afford(def)

		var slot_btn := Button.new()
		slot_btn.focus_mode = Control.FOCUS_NONE
		slot_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		slot_btn.custom_minimum_size = Vector2(78, 84)
		slot_btn.set_meta("bid", bid)
		slot_btn.set_meta("unlocked", unlocked)
		slot_btn.set_meta("affordable", can_afford or not buildable)

		var slot_style: StyleBoxFlat = _make_card_style(bid == selected_building_id, unlocked, can_afford or not buildable)
		slot_btn.add_theme_stylebox_override("normal", slot_style)
		slot_btn.add_theme_stylebox_override("hover", UITheme.make_panel_style(UITheme.COL_BG_ELEVATED, UITheme.COL_FOCUS, 1, 4, 4))
		slot_btn.add_theme_stylebox_override("pressed", UITheme.make_panel_style(UITheme.COL_BG_ELEVATED.darkened(0.1), UITheme.COL_FOCUS, 2, 4, 4))

		var card_vb := VBoxContainer.new()
		card_vb.add_theme_constant_override("separation", 1)
		card_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		card_vb.offset_left = 3.0
		card_vb.offset_right = -3.0
		card_vb.offset_top = 2.0
		card_vb.offset_bottom = -2.0
		slot_btn.add_child(card_vb)

		# Tier color strip at top edge of card
		var tier_strip := ColorRect.new()
		tier_strip.color = tier_col if unlocked else Color(tier_col, 0.30)
		tier_strip.custom_minimum_size = Vector2(0, 3)
		tier_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_vb.add_child(tier_strip)

		# Top badge row: Hotkey [1..9] left + Lock/Afford status right
		var badge_hb := HBoxContainer.new()
		badge_hb.add_theme_constant_override("separation", 2)
		badge_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_vb.add_child(badge_hb)

		var hk_lbl := Label.new()
		hk_lbl.text = str(slot_idx + 1) if slot_idx < 9 else ""
		hk_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hk_lbl.add_theme_font_size_override("font_size", 11)
		hk_lbl.add_theme_color_override("font_color", UITheme.COL_FOCUS if unlocked else UITheme.COL_TEXT_MUTED)
		hk_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UITheme.apply_mono_font(hk_lbl)
		badge_hb.add_child(hk_lbl)

		var st_lbl := Label.new()
		st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		st_lbl.add_theme_font_size_override("font_size", 11)
		st_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if not unlocked:
			st_lbl.text = "Khóa"
			st_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)
		elif not buildable:
			st_lbl.text = "Tâm"
			st_lbl.add_theme_color_override("font_color", UITheme.COL_FOCUS)
		elif can_afford:
			st_lbl.text = "✓"
			st_lbl.add_theme_color_override("font_color", UITheme.COL_OK)
		else:
			st_lbl.text = "!"
			st_lbl.add_theme_color_override("font_color", UITheme.COL_ERR)
		badge_hb.add_child(st_lbl)

		# 36x36 Nearest-Neighbor Building Sprite (shrink/ignore native size for 64..160px sprites)
		var tex_rect := TextureRect.new()
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.custom_minimum_size = Vector2(36, 36)
		tex_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tex_rect.texture = UITheme.load_icon("res://assets/sprites/buildings/%s_idle.png" % bid)
		if not unlocked:
			tex_rect.modulate = Color(0.42, 0.48, 0.56, 0.42)
		elif not can_afford and buildable:
			tex_rect.modulate = Color(1.0, 0.72, 0.72, 0.88)
		else:
			tex_rect.modulate = Color(1, 1, 1, 1)
		card_vb.add_child(tex_rect)

		# Code + Size footer
		var code_lbl := Label.new()
		var sz_v: int = int(def.get("size", 1))
		code_lbl.text = "%s·%dx%d" % [bid, sz_v, sz_v]
		code_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		code_lbl.add_theme_font_size_override("font_size", 11)
		var code_col: Color = UITheme.COL_TEXT_PRIMARY
		if not unlocked:
			code_col = UITheme.COL_TEXT_MUTED
		elif not can_afford and buildable:
			code_col = UITheme.COL_ERR
		code_lbl.add_theme_color_override("font_color", code_col)
		code_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UITheme.apply_mono_font(code_lbl)
		card_vb.add_child(code_lbl)

		slot_btn.pressed.connect(func() -> void: _on_slot_pressed(bid, def))
		slot_btn.mouse_entered.connect(func() -> void: _show_tooltip(bid, def, slot_btn.global_position.x))
		slot_btn.mouse_exited.connect(func() -> void:
			if _hovered_bid == bid:
				_hovered_bid = ""
				_tooltip_panel.visible = false
		)
		_items_box.add_child(slot_btn)
		_slot_entries.append({ "bid": bid, "def": def, "unlocked": unlocked, "button": slot_btn })
		slot_idx += 1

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
		btn.add_theme_stylebox_override(
			"normal",
			UITheme.make_button_style(UITheme.COL_BG_ELEVATED if is_act else UITheme.COL_BG_SLOT, UITheme.COL_FOCUS if is_act else UITheme.COL_BORDER, 2 if is_act else 1, 8, 4)
		)

	if _btn_gravel != null:
		var g_act: bool = (selected_building_id == "gravel_road")
		_btn_gravel.add_theme_stylebox_override("normal", UITheme.make_button_style(UITheme.COL_BG_ELEVATED, UITheme.COL_FOCUS if g_act else UITheme.COL_BORDER, 2 if g_act else 1, 8, 4))

	if _btn_deconstruct != null:
		_btn_deconstruct.add_theme_stylebox_override("normal", UITheme.make_button_style(UITheme.COL_BG_ELEVATED, UITheme.COL_ERR if deconstruct_active else UITheme.COL_BORDER, 2 if deconstruct_active else 1, 8, 4))

	if _items_box != null:
		for c: Node in _items_box.get_children():
			if c is Button:
				var b: Button = c as Button
				var bid: String = str(b.get_meta("bid", ""))
				var unl: bool = bool(b.get_meta("unlocked", true))
				var aff: bool = bool(b.get_meta("affordable", true))
				b.add_theme_stylebox_override("normal", _make_card_style(bid == selected_building_id, unl, aff))


func _make_card_style(selected: bool, unlocked: bool, affordable: bool) -> StyleBoxFlat:
	if selected:
		var sb_sel := UITheme.make_panel_style(UITheme.COL_BG_ELEVATED, UITheme.COL_FOCUS if affordable else UITheme.COL_ERR, 2, 4, 3)
		return sb_sel
	if not unlocked:
		return UITheme.make_panel_style(UITheme.COL_BG_SLOT, Color("#1E293B"), 1, 4, 3)
	if not affordable:
		return UITheme.make_panel_style(UITheme.COL_BG_SLOT, Color(UITheme.COL_ERR, 0.60), 1, 4, 3)
	return UITheme.make_panel_style(UITheme.COL_BG_SLOT, UITheme.COL_BORDER, 1, 4, 3)


func _refresh_orientation_label() -> void:
	if _orient_lbl == null:
		return
	var dir_names: Array[String] = ["Đông", "Nam", "Tây", "Bắc"]
	var d_txt: String = dir_names[posmod(_placement_dir, 4)]
	var f_txt: String = "Bật" if _placement_flipped else "Tắt"
	if _compact_mode:
		_orient_lbl.text = "%s [R] · Lật:%s [F]" % [d_txt, f_txt]
	else:
		_orient_lbl.text = "Hướng: %s [R] · Lật: %s [F]" % [d_txt, f_txt]


func _show_tooltip(bid: String, def: Dictionary, slot_global_x: float) -> void:
	_hovered_bid = bid
	_hovered_global_x = slot_global_x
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
	_tooltip_panel.visible = true
	_clamp_tooltip_to_viewport()
	call_deferred("_clamp_tooltip_to_viewport")


func _clamp_tooltip_to_viewport() -> void:
	if _clamping_tooltip or _tooltip_panel == null or not _tooltip_panel.visible:
		return
	_clamping_tooltip = true
	var vp: Vector2 = _last_vp_size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = _get_vp_size()

	var max_w: float = maxf(240.0, vp.x - 16.0)
	_tooltip_panel.custom_minimum_size = Vector2(minf(360.0, max_w), 0.0)
	var min_sz: Vector2 = _tooltip_panel.get_combined_minimum_size()
	var tip_w: float = clampf(maxf(340.0, min_sz.x), 240.0, max_w)
	var tip_h: float = clampf(maxf(112.0, min_sz.y), 96.0, maxf(96.0, vp.y - 16.0))
	var target_sz := Vector2(tip_w, tip_h)
	if not _tooltip_panel.size.is_equal_approx(target_sz):
		_tooltip_panel.size = target_sz

	var desired_gx: float = _hovered_global_x
	var desired_gy: float = global_position.y - tip_h - 8.0
	var clamped_gx: float = clampf(desired_gx, 8.0, maxf(8.0, vp.x - tip_w - 8.0))
	var clamped_gy: float = clampf(desired_gy, 8.0, maxf(8.0, vp.y - tip_h - 8.0))
	_tooltip_panel.position = Vector2(clamped_gx, clamped_gy) - global_position
	_clamping_tooltip = false


func _is_building_unlocked(def: Dictionary) -> bool:
	if world == null:
		return false
	if world.sandbox_mode:
		return true
	var req: String = str(def.get("tech_node_id", def.get("tech_node", "")))
	if req.is_empty():
		return true
	return world.unlocked_techs.has(req)


func _can_afford(def: Dictionary) -> bool:
	if world == null:
		return false
	if world.sandbox_mode:
		return true
	var cost: Dictionary = def.get("cost", {}) as Dictionary
	for rid_var: Variant in cost.keys():
		if int(world.core_inventory.get(str(rid_var), 0)) < int(cost[rid_var]):
			return false
	return true


func _on_world_updated(_arg: String) -> void:
	_rebuild_items()


func _on_core_updated(_rid: String, _amt: int, _cap: int) -> void:
	if _hovered_bid != "" and _tooltip_panel.visible and world != null and world.buildings_by_id.has(_hovered_bid):
		_show_tooltip(_hovered_bid, world.buildings_by_id[_hovered_bid] as Dictionary, _hovered_global_x)
	_rebuild_items()


func _on_vp_resized() -> void:
	update_layout_for_viewport(_get_vp_size())


func _get_vp_size() -> Vector2:
	var vp: Viewport = get_viewport()
	if vp != null:
		var r: Rect2 = vp.get_visible_rect()
		if r.size.x > 0.0 and r.size.y > 0.0:
			return r.size
	return Vector2(1920.0, 1080.0)


func _make_tool_btn(txt: String, tip: String, border: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.tooltip_text = tip
	UITheme.style_button(b, UITheme.COL_BG_ELEVATED, border, 11)
	return b
