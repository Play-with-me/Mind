class_name TechTreePanel
extends PanelContainer

# 34-Node Tech Tree Graph (Discovery Reveal + Core Spend Unlock) & Core Database Encyclopedia (UI v7.0)
# Fullscreen dim backdrop, flat S0 #121820 graph canvas, 4 distinct node card states,
# clean lane-separated connectors, WCAG AA/AAA text colors, standalone DB mode when world==null.

signal node_unlocked_sfx
signal closed

const TAB_TECH: String = "tech"
const TAB_DATABASE: String = "database"

const DB_CAT_BUILDINGS: String = "buildings"
const DB_CAT_RESOURCES: String = "resources"
const DB_CAT_RECIPES: String = "recipes"
const DB_CAT_BIOMES: String = "biomes"
const DB_CAT_UNITS: String = "units"

const STARTER_DB_RESOURCES: Array[String] = [
	"wood", "stone", "plant_fiber", "clay", "sand", "coal", "iron_ore", "copper_ore"
]

var world: SimWorld = null
var sandbox_override: bool = false

var _ui_built: bool = false
var _active_tab: String = TAB_TECH
var _db_category: String = DB_CAT_BUILDINGS
var _db_selected_id: String = ""
var _static_loaded: bool = false
var _static_core_loaded: bool = false
var _db_row_buttons: Dictionary = {} # eid -> Button
var _db_entries_by_id: Dictionary = {} # eid -> Dictionary
var _db_style_normal: StyleBox = null
var _db_style_selected: StyleBox = null
var _db_style_hover: StyleBox = null
var _db_style_pressed: StyleBox = null

# Standalone fallback / full encyclopedia datasets
var _db_resources: Dictionary = {}
var _db_buildings: Dictionary = {}
var _db_recipes: Dictionary = {}
var _db_biomes: Dictionary = {}
var _db_tech_nodes: Dictionary = {}
var _db_turrets: Dictionary = {}
var _db_defenses: Dictionary = {}
var _db_units_list: Array[Dictionary] = []
var _db_enemies_list: Array[Dictionary] = []

var _backdrop: ColorRect = null
var _tab_btn_tech: Button = null
var _tab_btn_db: Button = null
var _tech_root: Control = null
var _db_root: Control = null

var _tech_scroll: ScrollContainer = null
var _graph_container: Control = null
var _connectors_layer: _TechConnectorsLayer = null
var _tier_columns_hb: HBoxContainer = null
var _node_cards: Dictionary = {} # node_id -> Control

var _db_search_edit: LineEdit = null
var _db_cat_buttons: Dictionary = {} # cat_id -> Button
var _db_list_vb: VBoxContainer = null
var _db_detail_vb: VBoxContainer = null
var _db_count_lbl: Label = null
var _seen_enemies: Dictionary = {}
var _encountered_biomes: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 30
	UITheme.apply_theme(self)
	_ensure_built()
	update_layout_for_viewport(_get_vp_size())


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		if _backdrop != null:
			_backdrop.visible = visible and is_visible_in_tree()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo:
			var search_focused: bool = (_db_search_edit != null and _db_search_edit.has_focus())
			if kev.keycode == KEY_ESCAPE or (kev.keycode == KEY_T and not search_focused):
				close_panel()
				var vp: Viewport = get_viewport()
				if vp != null:
					vp.set_input_as_handled()


func set_database_sandbox_override(enabled: bool) -> void:
	sandbox_override = enabled
	if visible and _active_tab == TAB_DATABASE:
		refresh()


func set_world(p_world: SimWorld) -> void:
	if world != null and world != p_world:
		if world.tech_node_revealed.is_connected(_on_tech_update):
			world.tech_node_revealed.disconnect(_on_tech_update)
		if world.tech_node_unlocked.is_connected(_on_tech_update):
			world.tech_node_unlocked.disconnect(_on_tech_update)
		if world.core_inventory_changed.is_connected(_on_core_update):
			world.core_inventory_changed.disconnect(_on_core_update)
	world = p_world
	sandbox_override = false
	_seen_enemies.clear()
	_encountered_biomes.clear()
	_ensure_built()
	if world != null:
		if not world.tech_node_revealed.is_connected(_on_tech_update):
			world.tech_node_revealed.connect(_on_tech_update)
		if not world.tech_node_unlocked.is_connected(_on_tech_update):
			world.tech_node_unlocked.connect(_on_tech_update)
		if not world.core_inventory_changed.is_connected(_on_core_update):
			world.core_inventory_changed.connect(_on_core_update)
	refresh()


func open_panel() -> void:
	_ensure_built()
	_ensure_static_data_loaded()
	_switch_tab(TAB_TECH)
	update_layout_for_viewport(_get_vp_size())
	refresh()
	visible = true
	if _backdrop != null:
		_backdrop.visible = true
	call_deferred("_sync_graph_connectors")


func open_database() -> void:
	_ensure_built()
	_ensure_static_data_loaded()
	_switch_tab(TAB_DATABASE)
	update_layout_for_viewport(_get_vp_size())
	refresh()
	visible = true
	if _backdrop != null:
		_backdrop.visible = true


func close_panel() -> void:
	if _db_search_edit != null and _db_search_edit.has_focus():
		_db_search_edit.release_focus()
	sandbox_override = false
	visible = false
	if _backdrop != null:
		_backdrop.visible = false
	closed.emit()


func update_layout_for_viewport(vp_size: Vector2) -> void:
	_ensure_built()
	var vp: Vector2 = vp_size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(1920.0, 1080.0)
	var w: float = minf(1040.0, maxf(320.0, vp.x - 40.0))
	var h: float = minf(640.0, maxf(320.0, vp.y - 44.0))

	if _backdrop != null:
		_backdrop.position = Vector2.ZERO
		_backdrop.size = vp

	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -w * 0.5
	offset_right = w * 0.5
	offset_top = -h * 0.5
	offset_bottom = h * 0.5
	custom_minimum_size = Vector2(w, h)
	size = Vector2(w, h)
	if visible and _active_tab == TAB_TECH:
		call_deferred("_sync_graph_connectors")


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
	visible = false

	_backdrop = ColorRect.new()
	_backdrop.name = "TechTreeBackdrop"
	_backdrop.top_level = true
	_backdrop.z_index = 29
	_backdrop.color = UITheme.COL_BG_BACKDROP_DIM
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_backdrop.visible = false
	_backdrop.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb: InputEventMouseButton = event as InputEventMouseButton
			if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
				close_panel()
	)
	add_child(_backdrop)

	add_theme_stylebox_override("panel", UITheme.make_elevated_panel_style(UITheme.COL_BG_PANEL, UITheme.COL_FOCUS, 1, 14, 12, 22))
	UITheme.Fx.attach_panel_sheen(self, 0.075, true, true)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 8)
	root_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vb.custom_minimum_size = Vector2.ZERO
	add_child(root_vb)

	# Header + Flat Underline Tab Bar
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	hdr.custom_minimum_size = Vector2.ZERO
	root_vb.add_child(hdr)

	_tab_btn_tech = Button.new()
	_tab_btn_tech.text = "Cây Công Nghệ [T]"
	_tab_btn_tech.custom_minimum_size = Vector2(160, 32)
	UITheme.style_button(_tab_btn_tech, UITheme.COL_BG_ELEVATED, UITheme.COL_FOCUS, 13)
	_tab_btn_tech.pressed.connect(func() -> void:
		_switch_tab(TAB_TECH)
		refresh()
		call_deferred("_sync_graph_connectors")
	)
	hdr.add_child(_tab_btn_tech)

	_tab_btn_db = Button.new()
	_tab_btn_db.text = "Cơ Sở Dữ Liệu Lõi"
	_tab_btn_db.custom_minimum_size = Vector2(170, 32)
	UITheme.style_button(_tab_btn_db, UITheme.COL_BG_SLOT, UITheme.COL_BORDER, 13)
	_tab_btn_db.pressed.connect(func() -> void:
		_switch_tab(TAB_DATABASE)
		refresh()
	)
	hdr.add_child(_tab_btn_db)

	var hint_lbl := Label.new()
	hint_lbl.text = "Khám phá tài nguyên mới để hé lộ · Dùng kho Core để mở khóa"
	hint_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_lbl.custom_minimum_size = Vector2.ZERO
	hint_lbl.clip_text = true
	hint_lbl.add_theme_font_size_override("font_size", 11)
	hint_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)
	hdr.add_child(hint_lbl)

	var btn_close := Button.new()
	btn_close.text = "Đóng [Esc]"
	btn_close.custom_minimum_size = Vector2(96, 30)
	UITheme.style_button(btn_close, UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER, 12)
	btn_close.pressed.connect(close_panel)
	hdr.add_child(btn_close)

	# TAB 1: TECH TREE GRAPH
	_tech_root = VBoxContainer.new()
	_tech_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tech_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tech_root.custom_minimum_size = Vector2.ZERO
	_tech_root.add_theme_constant_override("separation", 6)
	root_vb.add_child(_tech_root)

	# Legend row
	var leg_hb := HBoxContainer.new()
	leg_hb.add_theme_constant_override("separation", 14)
	_tech_root.add_child(leg_hb)
	_add_legend_pill(leg_hb, UITheme.COL_BORDER, "Ẩn (Chưa thấy tài nguyên)")
	_add_legend_pill(leg_hb, UITheme.COL_WARN, "Đã hé lộ (Chờ tài nguyên / Nhánh trước)")
	_add_legend_pill(leg_hb, UITheme.COL_FOCUS, "Đủ điều kiện mở khóa")
	_add_legend_pill(leg_hb, UITheme.COL_OK_TEXT, "Đã mở khóa ✓")

	_tech_scroll = ScrollContainer.new()
	_tech_scroll.custom_minimum_size = Vector2.ZERO
	_tech_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tech_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tech_scroll.resized.connect(func() -> void: call_deferred("_sync_graph_connectors"))
	_tech_root.add_child(_tech_scroll)

	# Smoked-glass graph container
	_graph_container = PanelContainer.new()
	_graph_container.add_theme_stylebox_override("panel", UITheme.Fx.make_glass_style(UITheme.COL_BG_SLOT, Color(UITheme.COL_BORDER, 0.78), 1, 10, 10, 4, 0, 0.0, 0.0))
	_graph_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_graph_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tech_scroll.add_child(_graph_container)

	_connectors_layer = _TechConnectorsLayer.new()
	_connectors_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_connectors_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_graph_container.add_child(_connectors_layer)

	_tier_columns_hb = HBoxContainer.new()
	_tier_columns_hb.add_theme_constant_override("separation", 28)
	_tier_columns_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tier_columns_hb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_graph_container.add_child(_tier_columns_hb)

	# TAB 2: CORE DATABASE ENCYCLOPEDIA
	_db_root = VBoxContainer.new()
	_db_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_db_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_db_root.custom_minimum_size = Vector2.ZERO
	_db_root.add_theme_constant_override("separation", 8)
	_db_root.visible = false
	root_vb.add_child(_db_root)

	# Search + Filter row
	var filter_vb := VBoxContainer.new()
	filter_vb.add_theme_constant_override("separation", 6)
	_db_root.add_child(filter_vb)

	var search_hb := HBoxContainer.new()
	search_hb.add_theme_constant_override("separation", 6)
	filter_vb.add_child(search_hb)

	_db_search_edit = LineEdit.new()
	_db_search_edit.placeholder_text = "Tìm kiếm theo tên tiếng Việt, mã (M8, stone, plains_forest...), hoặc mô tả..."
	_db_search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_db_search_edit.custom_minimum_size = Vector2(0, 30)
	_db_search_edit.clear_button_enabled = true
	_db_search_edit.text_changed.connect(func(_new_txt: String) -> void: _refresh_db_list())
	search_hb.add_child(_db_search_edit)

	_db_count_lbl = Label.new()
	_db_count_lbl.text = "0 kết quả"
	_db_count_lbl.add_theme_font_size_override("font_size", 12)
	_db_count_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_SECONDARY)
	UITheme.apply_mono_font(_db_count_lbl)
	search_hb.add_child(_db_count_lbl)

	var cats_hb := HBoxContainer.new()
	cats_hb.add_theme_constant_override("separation", 6)
	filter_vb.add_child(cats_hb)

	for cat_info: Dictionary in [
		{ "id": DB_CAT_BUILDINGS, "label": "Công trình" },
		{ "id": DB_CAT_RESOURCES, "label": "Tài nguyên" },
		{ "id": DB_CAT_RECIPES, "label": "Công thức" },
		{ "id": DB_CAT_BIOMES, "label": "Vùng sinh thái" },
		{ "id": DB_CAT_UNITS, "label": "Robot & Địch" },
	]:
		var cid: String = str(cat_info["id"])
		var cb := Button.new()
		cb.text = str(cat_info["label"])
		cb.custom_minimum_size = Vector2(0, 28)
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UITheme.style_button(cb, UITheme.COL_BG_SLOT, UITheme.COL_BORDER, 12)
		cb.pressed.connect(func() -> void:
			_db_category = cid
			_db_selected_id = ""
			_update_db_cat_styles()
			_refresh_db_list()
		)
		cats_hb.add_child(cb)
		_db_cat_buttons[cid] = cb

	# Split List + Detail Pane (clean flat S0 containers)
	var db_split := HBoxContainer.new()
	db_split.add_theme_constant_override("separation", 10)
	db_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	db_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	db_split.custom_minimum_size = Vector2.ZERO
	_db_root.add_child(db_split)

	var list_panel := PanelContainer.new()
	list_panel.add_theme_stylebox_override("panel", UITheme.make_flat_style(UITheme.COL_BG_SLOT, UITheme.COL_BORDER, 1, 6, 6))
	list_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_panel.size_flags_stretch_ratio = 1.0
	list_panel.custom_minimum_size = Vector2.ZERO
	db_split.add_child(list_panel)

	var list_scroll := ScrollContainer.new()
	list_scroll.custom_minimum_size = Vector2.ZERO
	list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_panel.add_child(list_scroll)

	_db_list_vb = VBoxContainer.new()
	_db_list_vb.custom_minimum_size = Vector2.ZERO
	_db_list_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_db_list_vb.add_theme_constant_override("separation", 4)
	list_scroll.add_child(_db_list_vb)

	var detail_panel := PanelContainer.new()
	detail_panel.add_theme_stylebox_override("panel", UITheme.make_flat_style(UITheme.COL_BG_SLOT, UITheme.COL_BORDER, 1, 10, 8))
	detail_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_panel.size_flags_stretch_ratio = 1.35
	detail_panel.custom_minimum_size = Vector2.ZERO
	db_split.add_child(detail_panel)

	var detail_scroll := ScrollContainer.new()
	detail_scroll.custom_minimum_size = Vector2.ZERO
	detail_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_panel.add_child(detail_scroll)

	_db_detail_vb = VBoxContainer.new()
	_db_detail_vb.custom_minimum_size = Vector2.ZERO
	_db_detail_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_db_detail_vb.add_theme_constant_override("separation", 8)
	detail_scroll.add_child(_db_detail_vb)


func _switch_tab(tab_id: String) -> void:
	_active_tab = tab_id
	if not _ui_built:
		return
	var is_tech: bool = (tab_id == TAB_TECH)
	_tech_root.visible = is_tech
	_db_root.visible = not is_tech
	_tab_btn_tech.add_theme_stylebox_override("normal", UITheme.make_tab_style(is_tech, 12, 6))
	_tab_btn_tech.add_theme_stylebox_override("hover", UITheme.make_flat_style(UITheme.COL_BG_HOVER, Color(0, 0, 0, 0), 0, 12, 6))
	_tab_btn_tech.add_theme_stylebox_override("pressed", UITheme.make_tab_style(true, 12, 6))
	_tab_btn_tech.add_theme_color_override("font_color", UITheme.COL_FOCUS_LIGHT if is_tech else UITheme.COL_TEXT_SECONDARY)

	_tab_btn_db.add_theme_stylebox_override("normal", UITheme.make_tab_style(not is_tech, 12, 6))
	_tab_btn_db.add_theme_stylebox_override("hover", UITheme.make_flat_style(UITheme.COL_BG_HOVER, Color(0, 0, 0, 0), 0, 12, 6))
	_tab_btn_db.add_theme_stylebox_override("pressed", UITheme.make_tab_style(true, 12, 6))
	_tab_btn_db.add_theme_color_override("font_color", UITheme.COL_FOCUS_LIGHT if not is_tech else UITheme.COL_TEXT_SECONDARY)

	if not is_tech and _db_search_edit != null and _db_search_edit.has_focus():
		_db_search_edit.release_focus()
	_update_db_cat_styles()


func refresh() -> void:
	if not _ui_built:
		return
	_ensure_static_data_loaded()
	if _active_tab == TAB_TECH:
		_refresh_tech_tree()
	else:
		_update_db_cat_styles()
		_refresh_db_list()


# ---------------------------------------------------------------------------
# TAB 1: TECH TREE GRAPH (Tier Columns + Dependency Connector Lines)
# ---------------------------------------------------------------------------

func _refresh_tech_tree() -> void:
	for c: Node in _tier_columns_hb.get_children():
		c.queue_free()
	_node_cards.clear()

	var is_campaign: bool = (world != null and not world.sandbox_mode)
	var nodes_dict: Dictionary = world.tech_nodes_by_id if world != null else _db_tech_nodes
	var by_tier: Dictionary = { 0: [], 1: [], 2: [], 3: [] }
	for tid_var: Variant in nodes_dict.keys():
		var tid: String = str(tid_var)
		var node: Dictionary = nodes_dict[tid_var] as Dictionary
		if is_campaign:
			var is_unl: bool = world.unlocked_techs.has(tid)
			var is_rev: bool = world.revealed_techs.has(tid)
			if not is_unl and not is_rev:
				var reqs: Array = node.get("requires", node.get("requires_nodes", [])) as Array
				var any_parent_unlocked: bool = reqs.is_empty()
				for r_var: Variant in reqs:
					if world.unlocked_techs.has(str(r_var)):
						any_parent_unlocked = true
						break
				if not any_parent_unlocked:
					continue
		var tier: int = clampi(int(node.get("tier", 0)), 0, 3)
		(by_tier[tier] as Array).append(node)

	var tier_names: Dictionary = {
		0: "T0 · Sinh Tồn",
		1: "T1 · Công Nghiệp",
		2: "T2 · Nặng & Hóa Dầu",
		3: "T3 · Công Nghệ Cao",
	}

	for tier: int in range(4):
		var nodes_list: Array = by_tier[tier] as Array
		if is_campaign and nodes_list.is_empty():
			continue
		nodes_list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return str(a.get("node_id", a.get("id", ""))) < str(b.get("node_id", b.get("id", "")))
		)

		var col_vb := VBoxContainer.new()
		col_vb.add_theme_constant_override("separation", 10)
		col_vb.custom_minimum_size = Vector2(216, 0)
		col_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tier_columns_hb.add_child(col_vb)

		var tier_badge := PanelContainer.new()
		tier_badge.add_theme_stylebox_override("panel", UITheme.Fx.make_glass_style(UITheme.COL_BG_ELEVATED, UITheme.get_tier_color(tier), 1, 8, 5, 4, 4, 2.0, 0.34))
		UITheme.Fx.attach_panel_sheen(tier_badge, 0.09, false, false)
		col_vb.add_child(tier_badge)

		var tier_lbl := Label.new()
		tier_lbl.text = str(tier_names[tier])
		tier_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tier_lbl.add_theme_font_size_override("font_size", 12)
		tier_lbl.add_theme_color_override("font_color", UITheme.get_tier_color(tier))
		tier_badge.add_child(tier_lbl)

		for n_var: Variant in nodes_list:
			var node: Dictionary = n_var as Dictionary
			var tid: String = str(node.get("node_id", node.get("id", "")))
			var card: PanelContainer = _build_node_card(node)
			col_vb.add_child(card)
			_node_cards[tid] = card

	call_deferred("_sync_graph_connectors")


func _sync_graph_connectors() -> void:
	if _connectors_layer == null or not is_inside_tree():
		return
	var nodes_dict: Dictionary = world.tech_nodes_by_id if world != null else _db_tech_nodes
	var edges: Array[Dictionary] = []

	for tid_var: Variant in nodes_dict.keys():
		var tid: String = str(tid_var)
		if not _node_cards.has(tid):
			continue
		var node: Dictionary = nodes_dict[tid] as Dictionary
		var reqs: Array = node.get("requires", node.get("requires_nodes", [])) as Array
		var child_unlocked: bool = world == null or world.unlocked_techs.has(tid)
		var child_revealed: bool = world == null or world.revealed_techs.has(tid) or child_unlocked

		for r_var: Variant in reqs:
			var pid: String = str(r_var)
			if not _node_cards.has(pid):
				continue
			var parent_unlocked: bool = world == null or world.unlocked_techs.has(pid)
			var col: Color = UITheme.COL_BORDER_TECH
			var width: float = 1.5
			if child_unlocked and parent_unlocked:
				col = UITheme.COL_OK
				width = 2.0
			elif child_revealed:
				col = UITheme.COL_FOCUS
				width = 1.8
			edges.append({
				"from": _node_cards[pid],
				"to": _node_cards[tid],
				"color": col,
				"width": width,
			})

	_connectors_layer.edges = edges
	_connectors_layer.queue_redraw()


func _build_node_card(node: Dictionary) -> PanelContainer:
	var tid: String = str(node.get("node_id", node.get("id", "")))
	var res_dict: Dictionary = world.resources_by_id if world != null else _db_resources

	var is_readonly: bool = (world == null)
	var is_unlocked: bool = true if is_readonly else world.unlocked_techs.has(tid)
	var is_revealed: bool = true if is_readonly else (world.revealed_techs.has(tid) or is_unlocked)

	var reqs: Array = node.get("requires", node.get("requires_nodes", [])) as Array
	var reqs_met: bool = true
	if not is_readonly:
		for r_var: Variant in reqs:
			if not world.unlocked_techs.has(str(r_var)):
				reqs_met = false
				break

	var cost: Dictionary = _parse_cost_dict(node.get("cost", node.get("unlock_cost", {})))
	var inv: Dictionary = world.get_core_inventory() if not is_readonly else {}
	var affordable: bool = true
	if not is_readonly:
		for rid_var: Variant in cost.keys():
			if int(inv.get(str(rid_var), 0)) < int(cost[rid_var]):
				affordable = false
				break

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(216, 102)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var tier: int = clampi(int(node.get("tier", 0)), 0, 3)
	var tier_col: Color = UITheme.get_tier_color(tier)

	# 4 distinct semantic glass node states
	if is_readonly:
		card.add_theme_stylebox_override("panel", UITheme.Fx.make_glass_style(UITheme.COL_BG_ELEVATED, UITheme.COL_FOCUS, 1, 8, 6, 4, 6, 2.0, 0.36))
		UITheme.Fx.attach_panel_sheen(card, 0.075, true, false)
	elif is_unlocked:
		card.add_theme_stylebox_override("panel", UITheme.Fx.make_glass_style(Color("#16312E"), UITheme.COL_OK_TEXT, 1, 8, 6, 4, 7, 2.0, 0.38))
		UITheme.Fx.attach_panel_sheen(card, 0.095, false, true)
	elif is_revealed:
		var ready: bool = (reqs_met and affordable)
		card.add_theme_stylebox_override("panel", UITheme.Fx.make_glass_style(
			Color("#1E2C3B") if ready else UITheme.COL_BG_ELEVATED,
			UITheme.COL_FOCUS_LIGHT if ready else UITheme.COL_BORDER_TECH,
			2 if ready else 1, 8, 6, 4, 9 if ready else 4, 3.0 if ready else 2.0, 0.44 if ready else 0.30
		))
		UITheme.Fx.attach_panel_sheen(card, 0.10 if ready else 0.06, ready, ready)
	else:
		card.add_theme_stylebox_override("panel", UITheme.Fx.make_glass_style(UITheme.COL_BG_SLOT, Color(UITheme.COL_BORDER, 0.72), 1, 8, 6, 4, 2, 1.0, 0.22))
		UITheme.Fx.attach_panel_sheen(card, 0.04, false, false)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	card.add_child(vb)

	var tier_strip := ColorRect.new()
	tier_strip.color = tier_col if (is_revealed or is_readonly) else Color(tier_col, 0.25)
	tier_strip.custom_minimum_size = Vector2(0, 3)
	tier_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(tier_strip)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 6)
	vb.add_child(top_hb)

	var unlocks: Array = node.get("unlocks_buildings", []) as Array
	var icon_bid: String = str(unlocks[0]) if not unlocks.is_empty() else "C1"
	var icon_rect := TextureRect.new()
	icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.custom_minimum_size = Vector2(28, 28)
	icon_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon_rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if is_revealed or is_readonly:
		icon_rect.texture = _get_building_icon(icon_bid)
		icon_rect.modulate = Color(1, 1, 1, 1)
		top_hb.add_child(icon_rect)
	else:
		icon_rect.texture = null
		icon_rect.visible = false
		var mystery_box := PanelContainer.new()
		mystery_box.custom_minimum_size = Vector2(28, 28)
		mystery_box.add_theme_stylebox_override("panel", UITheme.make_flat_style(UITheme.COL_BG_SLOT, UITheme.COL_BORDER_TECH, 1, 0, 0))
		var q_lbl := Label.new()
		q_lbl.text = "?"
		q_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		q_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		q_lbl.add_theme_font_size_override("font_size", 13)
		q_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)
		UITheme.apply_mono_font(q_lbl)
		mystery_box.add_child(q_lbl)
		top_hb.add_child(mystery_box)

	var title_lbl := Label.new()
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.custom_minimum_size = Vector2.ZERO
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.add_theme_font_size_override("font_size", 12)
	if is_readonly:
		title_lbl.text = str(node.get("name_vi", tid))
		title_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_PRIMARY)
	elif is_unlocked:
		title_lbl.text = "%s  ✓" % str(node.get("name_vi", tid))
		title_lbl.add_theme_color_override("font_color", UITheme.COL_OK_TEXT)
	elif is_revealed:
		title_lbl.text = str(node.get("name_vi", tid))
		title_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_PRIMARY)
	else:
		title_lbl.text = "??? · Nhánh chưa hé lộ"
		title_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)
	top_hb.add_child(title_lbl)

	if not is_revealed:
		card.tooltip_text = "Khám phá tài nguyên mới trên bản đồ hoặc chế tạo vật phẩm từ nhánh trước để hé lộ."
		var hint_lbl := Label.new()
		hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint_lbl.add_theme_font_size_override("font_size", 11)
		hint_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)
		hint_lbl.text = "Khám phá tài nguyên mới để hé lộ"
		vb.add_child(hint_lbl)
		return card

	var unl_lbl := Label.new()
	unl_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	unl_lbl.add_theme_font_size_override("font_size", 11)
	unl_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_SECONDARY)
	unl_lbl.text = "Mở: " + ", ".join(PackedStringArray(unlocks))
	UITheme.apply_mono_font(unl_lbl)
	vb.add_child(unl_lbl)

	if is_unlocked and not is_readonly:
		return card

	var cost_rtl := RichTextLabel.new()
	cost_rtl.bbcode_enabled = true
	cost_rtl.fit_content = true
	cost_rtl.scroll_active = false
	cost_rtl.add_theme_font_size_override("normal_font_size", 11)
	UITheme.apply_mono_font(cost_rtl)
	var sec_hex: String = UITheme.COL_TEXT_SECONDARY.to_html(false)
	var ok_hex: String = UITheme.COL_OK_TEXT.to_html(false)
	var err_hex: String = UITheme.COL_ERR_TEXT.to_html(false)
	var parts: PackedStringArray = []
	for rid_var: Variant in cost.keys():
		var rid: String = str(rid_var)
		var need: int = int(cost[rid_var])
		var r_name: String = str((res_dict.get(rid, {}) as Dictionary).get("name_vi", rid))
		if is_readonly:
			parts.append("[color=#%s]%s %d[/color]" % [sec_hex, r_name, need])
		else:
			var have: int = int(inv.get(rid, 0))
			var hex: String = ok_hex if have >= need else err_hex
			parts.append("[color=#%s]%s %d/%d[/color]" % [hex, r_name, have, need])
	cost_rtl.text = ", ".join(parts) if not parts.is_empty() else "[color=#%s]Miễn phí[/color]" % ok_hex
	vb.add_child(cost_rtl)

	if is_readonly:
		return card

	var btn := Button.new()
	if not reqs_met:
		btn.text = "Cần mở nhánh trước"
		UITheme.style_button(btn, UITheme.COL_BG_SLOT, UITheme.COL_BORDER, 11)
		btn.add_theme_stylebox_override("disabled", UITheme.make_flat_style(UITheme.COL_BG_SLOT, UITheme.COL_BORDER, 1, 8, 4))
		btn.disabled = true
	elif not affordable:
		btn.text = "Chưa đủ tài nguyên Core"
		UITheme.style_button(btn, UITheme.COL_BG_SLOT, UITheme.COL_BORDER, 11)
		btn.add_theme_stylebox_override("disabled", UITheme.make_flat_style(UITheme.COL_BG_SLOT, UITheme.COL_BORDER, 1, 8, 4))
		btn.disabled = true
	else:
		btn.text = "Mở khóa ngay"
		UITheme.style_primary_cta(btn, 11)
		btn.pressed.connect(func() -> void:
			if world.unlock_tech_node(tid):
				node_unlocked_sfx.emit()
				refresh()
		)
	vb.add_child(btn)
	return card


# ---------------------------------------------------------------------------
# TAB 2: CORE DATABASE ENCYCLOPEDIA
# ---------------------------------------------------------------------------

func _is_full_db() -> bool:
	return sandbox_override or (world != null and world.sandbox_mode)


func _update_db_cat_styles() -> void:
	var cat_names: Dictionary = {
		DB_CAT_BUILDINGS: "Công trình",
		DB_CAT_RESOURCES: "Tài nguyên",
		DB_CAT_RECIPES: "Công thức",
		DB_CAT_BIOMES: "Vùng sinh thái",
		DB_CAT_UNITS: "Robot & Địch",
	}
	for cid_var: Variant in _db_cat_buttons.keys():
		var cid: String = str(cid_var)
		var b: Button = _db_cat_buttons[cid_var] as Button
		var active: bool = (cid == _db_category)
		b.add_theme_stylebox_override("normal", UITheme.make_flat_style(UITheme.COL_BG_ELEVATED if active else UITheme.COL_BG_SLOT, UITheme.COL_FOCUS if active else UITheme.COL_BORDER, 2 if active else 1, 8, 4))
		b.add_theme_color_override("font_color", UITheme.COL_FOCUS_LIGHT if active else UITheme.COL_TEXT_SECONDARY)
		var cnt: int = _collect_db_entries(cid, "").size()
		b.text = "%s (%d)" % [str(cat_names.get(cid, cid)), cnt]


func _refresh_db_list() -> void:
	if _db_list_vb == null:
		return
	for c: Node in _db_list_vb.get_children():
		c.queue_free()
	_db_row_buttons.clear()
	_db_entries_by_id.clear()

	if _db_style_normal == null:
		_db_style_normal = UITheme.make_flat_style(UITheme.COL_BG_PANEL, UITheme.COL_BORDER, 1, 8, 4)
		_db_style_selected = UITheme.make_flat_style(UITheme.COL_BG_ELEVATED, UITheme.COL_FOCUS, 2, 8, 4)
		_db_style_hover = UITheme.make_flat_style(UITheme.COL_BG_HOVER, UITheme.COL_FOCUS, 1, 8, 4)
		_db_style_pressed = UITheme.make_flat_style(UITheme.COL_BG_ELEVATED, UITheme.COL_FOCUS, 2, 8, 4)

	var q: String = _db_search_edit.text.strip_edges().to_lower() if _db_search_edit != null else ""
	var entries: Array[Dictionary] = _collect_db_entries(_db_category, q)
	if not _is_full_db() and q.is_empty():
		if world == null:
			_db_count_lbl.text = "%d đã khám phá — Chơi Chiến Dịch để mở thêm" % entries.size()
		else:
			_db_count_lbl.text = "%d đã khám phá" % entries.size()
	else:
		_db_count_lbl.text = "%d kết quả" % entries.size()

	if entries.is_empty():
		var empty_lbl := Label.new()
		empty_lbl.text = "Không tìm thấy mục phù hợp."
		empty_lbl.add_theme_font_size_override("font_size", 12)
		empty_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)
		_db_list_vb.add_child(empty_lbl)
		_render_db_detail({})
		return

	var selected_entry: Dictionary = entries[0]
	var found_sel: bool = false
	for e: Dictionary in entries:
		if str(e.get("id", "")) == _db_selected_id:
			selected_entry = e
			found_sel = true
			break
	if not found_sel:
		_db_selected_id = str(selected_entry.get("id", ""))

	var mono_font: Font = UITheme.get_font_mono()
	for e: Dictionary in entries:
		var eid: String = str(e.get("id", ""))
		_db_entries_by_id[eid] = e
		var is_sel: bool = (eid == _db_selected_id)
		var row_btn := Button.new()
		row_btn.custom_minimum_size = Vector2(0, 38)
		row_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row_btn.focus_mode = Control.FOCUS_NONE
		row_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		row_btn.add_theme_stylebox_override("normal", _db_style_selected if is_sel else _db_style_normal)
		row_btn.add_theme_stylebox_override("hover", _db_style_hover)
		row_btn.add_theme_stylebox_override("pressed", _db_style_pressed)

		var hb := HBoxContainer.new()
		hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hb.offset_left = 8.0
		hb.offset_right = -8.0
		hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_theme_constant_override("separation", 8)
		row_btn.add_child(hb)

		var ic := TextureRect.new()
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(24, 24)
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.texture = e.get("icon", null) as Texture2D
		hb.add_child(ic)

		var txt_lbl := Label.new()
		txt_lbl.text = str(e.get("title", eid))
		txt_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		txt_lbl.custom_minimum_size = Vector2.ZERO
		txt_lbl.clip_text = true
		txt_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		txt_lbl.add_theme_font_size_override("font_size", 12)
		txt_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_PRIMARY)
		hb.add_child(txt_lbl)

		var tag_lbl := Label.new()
		tag_lbl.text = str(e.get("tag", ""))
		tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag_lbl.add_theme_font_size_override("font_size", 11)
		tag_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)
		tag_lbl.add_theme_font_override("font", mono_font)
		hb.add_child(tag_lbl)

		row_btn.pressed.connect(func() -> void: _select_db_entry(eid))
		_db_list_vb.add_child(row_btn)
		_db_row_buttons[eid] = row_btn

	_render_db_detail(selected_entry)


func _select_db_entry(eid: String) -> void:
	if eid == _db_selected_id or not _db_entries_by_id.has(eid):
		return
	if _db_row_buttons.has(_db_selected_id):
		var prev_btn: Button = _db_row_buttons[_db_selected_id] as Button
		if is_instance_valid(prev_btn):
			prev_btn.add_theme_stylebox_override("normal", _db_style_normal)
	_db_selected_id = eid
	if _db_row_buttons.has(eid):
		var next_btn: Button = _db_row_buttons[eid] as Button
		if is_instance_valid(next_btn):
			next_btn.add_theme_stylebox_override("normal", _db_style_selected)
	_render_db_detail(_db_entries_by_id[eid] as Dictionary)


func _is_db_building_visible(def: Dictionary) -> bool:
	if _is_full_db():
		return true
	var tech_req: String = str(def.get("tech_node_id", def.get("tech_node", "")))
	if world == null:
		return tech_req == "t0_starter"
	return tech_req.is_empty() or world.unlocked_techs.has(tech_req)


func _is_db_resource_visible(rid: String) -> bool:
	if _is_full_db():
		return true
	if world == null:
		return rid in STARTER_DB_RESOURCES
	return world.discovered_resources.has(rid) or int(world.core_inventory.get(rid, 0)) > 0


func _is_db_recipe_visible(rec: Dictionary, b_dict: Dictionary) -> bool:
	if _is_full_db():
		return true
	var bid: String = str(rec.get("building_id", ""))
	if not b_dict.has(bid):
		return false
	if not _is_db_building_visible(b_dict[bid] as Dictionary):
		return false
	if world == null and int(rec.get("tier", 0)) > 0:
		return false
	for iv: Variant in (rec.get("inputs", []) as Array):
		var in_rid: String = str((iv as Dictionary).get("resource_id", ""))
		if not in_rid.is_empty() and not _is_db_resource_visible(in_rid):
			return false
	return true


func _get_encountered_biomes() -> Dictionary:
	if world == null:
		return { "plains_forest": true }
	_encountered_biomes["plains_forest"] = true
	if world.drone != null:
		var dbio: String = world.grid.get_biome_id(world.drone.get_tile())
		if not dbio.is_empty():
			_encountered_biomes[dbio] = true
	for ent_var: Variant in world.entities.values():
		var org: Vector2i = (ent_var as Dictionary).get("origin", Vector2i.ZERO) as Vector2i
		var ebio: String = world.grid.get_biome_id(org)
		if not ebio.is_empty():
			_encountered_biomes[ebio] = true
	var max_biomes: int = world.grid.biome_ids.size()
	if _encountered_biomes.size() < max_biomes and world.fog != null:
		var fog_grid: PackedByteArray = world.fog.get_grid()
		var bio_idx_arr: PackedByteArray = world.grid.biome_indices
		var total: int = mini(fog_grid.size(), bio_idx_arr.size())
		for i: int in range(total):
			if fog_grid[i] != FogOfWar.UNEXPLORED:
				var b_i: int = int(bio_idx_arr[i])
				if b_i >= 0 and b_i < max_biomes:
					_encountered_biomes[world.grid.biome_ids[b_i]] = true
					if _encountered_biomes.size() >= max_biomes:
						break
	return _encountered_biomes


func _is_db_unit_visible(u: Dictionary, b_dict: Dictionary) -> bool:
	if _is_full_db():
		return true
	var uid: String = str(u.get("unit_id", ""))
	if uid == "player_drone":
		return true
	if world == null:
		return false
	var fid: String = str(u.get("factory_building_id", u.get("upgrade_building_id", "")))
	if fid.is_empty() or not b_dict.has(fid):
		return false
	return _is_db_building_visible(b_dict[fid] as Dictionary)


func _get_seen_enemies() -> Dictionary:
	if world == null or world.combat_system == null:
		return _seen_enemies
	if world.combat_system.has_method("get_enemies_snapshot"):
		var snap_arr: Array = world.combat_system.call("get_enemies_snapshot") as Array
		for e_var: Variant in snap_arr:
			var e: Dictionary = e_var as Dictionary
			var eid: String = str(e.get("enemy_id", ""))
			if eid.is_empty():
				continue
			var epos: Vector2 = e.get("position", Vector2.ZERO) as Vector2
			var etile := Vector2i(int(floor(epos.x / SimWorld.TILE_SIZE)), int(floor(epos.y / SimWorld.TILE_SIZE)))
			if world.fog == null or world.fog.get_state(etile) == FogOfWar.VISIBLE:
				_seen_enemies[eid] = true
	var wm: Variant = (world.combat_system as Object).get("wave_manager")
	if wm is Object:
		var wm_obj: Object = wm as Object
		var cur_w: int = int(wm_obj.get("current_wave_index"))
		var waves_v: Variant = wm_obj.get("waves")
		if cur_w >= 1 and waves_v is Array:
			var waves_arr: Array = waves_v as Array
			for wi: int in range(mini(cur_w, waves_arr.size())):
				var w_def: Dictionary = waves_arr[wi] as Dictionary
				for g_var: Variant in (w_def.get("groups", []) as Array):
					var g_eid: String = str((g_var as Dictionary).get("enemy_id", ""))
					if not g_eid.is_empty():
						_seen_enemies[g_eid] = true
	return _seen_enemies


func _collect_db_entries(cat: String, q: String) -> Array[Dictionary]:
	_ensure_static_data_loaded()
	var out: Array[Dictionary] = []
	var b_dict: Dictionary = world.buildings_by_id if (world != null and not world.buildings_by_id.is_empty()) else _db_buildings
	var r_dict: Dictionary = world.resources_by_id if (world != null and not world.resources_by_id.is_empty()) else _db_resources
	var rec_dict: Dictionary = world.recipes_by_id if (world != null and not world.recipes_by_id.is_empty()) else _db_recipes
	var full_db: bool = _is_full_db()

	match cat:
		DB_CAT_BUILDINGS:
			var keys: Array = b_dict.keys()
			keys.sort()
			for k_var: Variant in keys:
				var bid: String = str(k_var)
				var def: Dictionary = b_dict[bid] as Dictionary
				if not _is_db_building_visible(def):
					continue
				var name_vi: String = str(def.get("name_vi", bid))
				var name_en: String = str(def.get("name_en", ""))
				var notes: String = str(def.get("notes", ""))
				if _matches_query(q, [bid, name_vi, name_en, notes, str(def.get("group", ""))]):
					out.append({
						"id": bid,
						"cat": DB_CAT_BUILDINGS,
						"title": "[%s] %s" % [bid, name_vi],
						"tag": "T%d · %dx%d" % [int(def.get("tier", 0)), int(def.get("size", 1)), int(def.get("size", 1))],
						"icon": _get_building_icon(bid),
						"data": def,
					})
		DB_CAT_RESOURCES:
			var rkeys: Array = r_dict.keys()
			rkeys.sort()
			for k_var: Variant in rkeys:
				var rid: String = str(k_var)
				if not _is_db_resource_visible(rid):
					continue
				var rdef: Dictionary = r_dict[rid] as Dictionary
				var name_vi: String = str(rdef.get("name_vi", rid))
				var name_en: String = str(rdef.get("name_en", ""))
				var notes: String = str(rdef.get("notes", ""))
				if _matches_query(q, [rid, name_vi, name_en, notes, str(rdef.get("code", "")), str(rdef.get("category", ""))]):
					out.append({
						"id": rid,
						"cat": DB_CAT_RESOURCES,
						"title": "%s (%s)" % [name_vi, rid],
						"tag": "T%d · %s" % [int(rdef.get("tier", 0)), _state_label_vi(str(rdef.get("state", "solid")))],
						"icon": _get_resource_icon(rid),
						"data": rdef,
					})
		DB_CAT_RECIPES:
			var ckeys: Array = rec_dict.keys()
			ckeys.sort()
			for k_var: Variant in ckeys:
				var cid: String = str(k_var)
				var rec: Dictionary = rec_dict[cid] as Dictionary
				if not _is_db_recipe_visible(rec, b_dict):
					continue
				var bid: String = str(rec.get("building_id", ""))
				var label_txt: String = _format_recipe_short(rec, r_dict)
				var notes: String = str(rec.get("notes", ""))
				if _matches_query(q, [cid, bid, label_txt, notes]):
					out.append({
						"id": cid,
						"cat": DB_CAT_RECIPES,
						"title": "[%s] %s" % [bid, label_txt],
						"tag": "T%d · %.1fs" % [int(rec.get("tier", 0)), float(rec.get("duration_s", 1.0))],
						"icon": _get_building_icon(bid),
						"data": rec,
					})
		DB_CAT_BIOMES:
			var enc_biomes: Dictionary = _get_encountered_biomes() if not full_db else {}
			var bkeys: Array = _db_biomes.keys()
			bkeys.sort()
			for k_var: Variant in bkeys:
				var bid: String = str(k_var)
				if not full_db and not enc_biomes.has(bid):
					continue
				var bio: Dictionary = _db_biomes[bid] as Dictionary
				var name_vi: String = str(bio.get("name_vi", bid))
				var role_vi: String = str(bio.get("role_vi", ""))
				if _matches_query(q, [bid, name_vi, str(bio.get("name_en", "")), role_vi]):
					out.append({
						"id": bid,
						"cat": DB_CAT_BIOMES,
						"title": name_vi,
						"tag": str(bio.get("progression_tier", "")),
						"icon": UITheme.load_icon("res://assets/tiles/biome_%s_a.png" % bid),
						"data": bio,
					})
		DB_CAT_UNITS:
			var seen_en: Dictionary = _get_seen_enemies() if (not full_db and world != null) else {}
			for u: Dictionary in _db_units_list:
				if not _is_db_unit_visible(u, b_dict):
					continue
				var uid: String = str(u.get("unit_id", ""))
				var name_vi: String = str(u.get("name_vi", uid))
				var role: String = str(u.get("role", ""))
				if _matches_query(q, [uid, name_vi, role, str(u.get("factory_building_id", ""))]):
					out.append({
						"id": "unit:" + uid,
						"cat": "unit",
						"title": "[Phe mình] %s" % name_vi,
						"tag": "T%d · L%d" % [int(u.get("tier", 0)), int(u.get("layer", 2))],
						"icon": UITheme.load_icon("res://assets/sprites/units/%s.png" % uid),
						"data": u,
					})
			for e: Dictionary in _db_enemies_list:
				var eid: String = str(e.get("enemy_id", ""))
				if not full_db:
					if world == null or not seen_en.has(eid):
						continue
				var name_vi: String = str(e.get("name_vi", eid))
				if _matches_query(q, [eid, name_vi]):
					out.append({
						"id": "enemy:" + eid,
						"cat": "enemy",
						"title": "[Địch] %s" % name_vi,
						"tag": "T%d · L%d" % [int(e.get("tier", 0)), int(e.get("layer", 1))],
						"icon": UITheme.load_icon("res://assets/sprites/units/%s.png" % eid),
						"data": e,
					})
	return out


func _render_db_detail(entry: Dictionary) -> void:
	for c: Node in _db_detail_vb.get_children():
		c.queue_free()
	if entry.is_empty():
		return

	var cat: String = str(entry.get("cat", ""))
	var data: Dictionary = entry.get("data", {}) as Dictionary
	var r_dict: Dictionary = world.resources_by_id if (world != null and not world.resources_by_id.is_empty()) else _db_resources
	var rec_dict: Dictionary = world.recipes_by_id if (world != null and not world.recipes_by_id.is_empty()) else _db_recipes

	# Header row with 48x48 icon
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	_db_detail_vb.add_child(hdr)

	var ic_box := PanelContainer.new()
	ic_box.custom_minimum_size = Vector2(56, 56)
	ic_box.add_theme_stylebox_override("panel", UITheme.make_flat_style(UITheme.COL_BG_PANEL, UITheme.COL_BORDER_TECH, 1, 6, 6))
	hdr.add_child(ic_box)

	var ic := TextureRect.new()
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(40, 40)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ic.texture = entry.get("icon", null) as Texture2D
	ic_box.add_child(ic)

	var title_vb := VBoxContainer.new()
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_vb.add_theme_constant_override("separation", 2)
	hdr.add_child(title_vb)

	var t_lbl := Label.new()
	t_lbl.text = str(entry.get("title", ""))
	t_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t_lbl.add_theme_font_size_override("font_size", 15)
	t_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_PRIMARY)
	title_vb.add_child(t_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = str(entry.get("tag", ""))
	sub_lbl.add_theme_font_size_override("font_size", 12)
	sub_lbl.add_theme_color_override("font_color", UITheme.COL_FOCUS_LIGHT)
	UITheme.apply_mono_font(sub_lbl)
	title_vb.add_child(sub_lbl)

	match cat:
		DB_CAT_BUILDINGS:
			_render_building_detail(data, r_dict, rec_dict)
		DB_CAT_RESOURCES:
			_render_resource_detail(data, r_dict, rec_dict)
		DB_CAT_RECIPES:
			_render_recipe_detail(data, r_dict)
		DB_CAT_BIOMES:
			_render_biome_detail(data, r_dict)
		"unit":
			_render_unit_detail(data, r_dict)
		"enemy":
			_render_enemy_detail(data)


func _render_building_detail(def: Dictionary, r_dict: Dictionary, rec_dict: Dictionary) -> void:
	var bid: String = str(def.get("building_id", ""))
	var lyr: int = int(def.get("layer", 1))
	var lyr_s: String = "Lớp 0 (Ngầm)" if lyr == 0 else ("Lớp 2 (Trên không)" if lyr == 2 else "Lớp 1 (Mặt đất)")
	var stats: PackedStringArray = [
		"Mã: %s (%s) · Nhóm: %s · %s" % [bid, str(def.get("name_en", "")), str(def.get("group", "")), lyr_s],
		"HP: %d · Giáp: %d · Tầm nhìn: %d ô · Thời gian xây: %.1fs" % [
			int(def.get("hp", 0)), int(def.get("armor", 0)), int(def.get("vision_radius", 5)), float(def.get("build_time_s", 0.0))
		],
	]
	var pwr: float = float(def.get("power_kw", 0.0))
	if pwr != 0.0:
		stats.append("Điện năng: %+d kW (%s)" % [int(pwr), str(def.get("power_role", ""))])
	if def.has("mining_rate_per_s"):
		stats.append("Tốc độ khai thác: %.1f/s (Độ cứng tối đa: %d)" % [float(def.get("mining_rate_per_s", 0.0)), int(def.get("mining_hardness_max", 1))])
	if def.has("fluid_rate_per_s"):
		stats.append("Lưu lượng lỏng: %.1f/s (%s)" % [float(def.get("fluid_rate_per_s", 0.0)), str(def.get("fluid_output_id", ""))])
	if _db_turrets.has(bid):
		var td: Dictionary = _db_turrets[bid] as Dictionary
		stats.append("Tháp pháo — Tầm: %.1f ô · Tốc bắn: %.2f/s · Tầng mục tiêu: %s" % [
			float(td.get("range_tiles", 0.0)), float(td.get("fire_rate_per_s", 0.0)), str(td.get("target_layers", []))
		])
	if _db_defenses.has(bid):
		var dd: Dictionary = _db_defenses[bid] as Dictionary
		if dd.has("shield_max_hp"):
			stats.append("Khiên năng lượng: %d HP · Bán kính: %d ô" % [int(dd.get("shield_max_hp", 0)), int(dd.get("shield_radius_tiles", 0))])
		if dd.has("repair_hp_per_s"):
			stats.append("Sửa chữa: %.1f HP/s · Bán kính: %d ô" % [float(dd.get("repair_hp_per_s", 0.0)), int(dd.get("repair_radius_tiles", 0))])

	_add_detail_text_block("Thông Số Kỹ Thuật", "\n".join(stats))

	var cost: Dictionary = _parse_cost_dict(def.get("cost", def.get("build_cost", {})))
	if not cost.is_empty():
		_add_resource_chip_row("Chi Phí Xây Dựng", cost, r_dict)

	var b_dict: Dictionary = world.buildings_by_id if (world != null and not world.buildings_by_id.is_empty()) else _db_buildings
	var linked: Array[Dictionary] = []
	for rec_var: Variant in rec_dict.values():
		var rec: Dictionary = rec_var as Dictionary
		if str(rec.get("building_id", "")) == bid and _is_db_recipe_visible(rec, b_dict):
			linked.append(rec)
	if not linked.is_empty():
		var rec_lines: PackedStringArray = []
		for rec: Dictionary in linked:
			rec_lines.append("• " + _format_recipe_short(rec, r_dict) + " (%.1fs)" % float(rec.get("duration_s", 1.0)))
		_add_detail_text_block("Công Thức Sản Xuất (%d)" % linked.size(), "\n".join(rec_lines))

	var notes: String = str(def.get("notes", ""))
	if not notes.is_empty():
		_add_detail_text_block("Mô Tả & Vai Trò", notes)


func _render_resource_detail(rdef: Dictionary, r_dict: Dictionary, rec_dict: Dictionary) -> void:
	var rid: String = str(rdef.get("id", ""))
	var phys: Dictionary = rdef.get("physics", {}) as Dictionary
	var stats: PackedStringArray = [
		"Mã: %s (%s) · Loại: %s · Lớp vận chuyển: L%d" % [
			str(rdef.get("code", rid)), str(rdef.get("name_en", "")),
			"Cơ bản (T0)" if bool(rdef.get("is_base", false)) else "Chế biến",
			int(rdef.get("transport_layer", 1))
		],
		"Độ cứng mỏ: %d · Nhiệt trị: %.1f MJ · Ăn mòn: %s" % [
			int(phys.get("mine_hardness", 1)),
			float(phys.get("fuel_value_mj", 0.0)),
			"Có (Cần ống V8b/V13)" if bool(phys.get("corrosive", false)) else "Không"
		],
	]
	var sources: Array = rdef.get("sources", []) as Array
	if not sources.is_empty():
		stats.append("Nguồn tạo: " + ", ".join(PackedStringArray(sources)))
	_add_detail_text_block("Thuộc Tính Vật Lý", "\n".join(stats))

	var b_dict: Dictionary = world.buildings_by_id if (world != null and not world.buildings_by_id.is_empty()) else _db_buildings
	var used_in: PackedStringArray = []
	var made_by: PackedStringArray = []
	for rec_var: Variant in rec_dict.values():
		var rec: Dictionary = rec_var as Dictionary
		if not _is_db_recipe_visible(rec, b_dict):
			continue
		var s_line: String = "[%s] %s" % [str(rec.get("building_id", "")), _format_recipe_short(rec, r_dict)]
		for iv: Variant in (rec.get("inputs", []) as Array):
			if str((iv as Dictionary).get("resource_id", "")) == rid:
				used_in.append("• " + s_line)
				break
		for ov: Variant in (rec.get("outputs", []) as Array):
			if str((ov as Dictionary).get("resource_id", "")) == rid:
				made_by.append("• " + s_line)
				break
	if not made_by.is_empty():
		_add_detail_text_block("Công Thức Tạo Ra", "\n".join(made_by))
	if not used_in.is_empty():
		_add_detail_text_block("Được Dùng Trong", "\n".join(used_in))

	var notes: String = str(rdef.get("notes", ""))
	if not notes.is_empty():
		_add_detail_text_block("Ghi Chú", notes)


func _render_recipe_detail(rec: Dictionary, r_dict: Dictionary) -> void:
	var bid: String = str(rec.get("building_id", ""))
	var info: PackedStringArray = [
		"Mã công thức: %s · Nhà máy: %s" % [str(rec.get("recipe_id", rec.get("id", ""))), bid],
		"Thời gian chu kỳ: %.1fs · Cần nhiên liệu đốt: %s" % [
			float(rec.get("duration_s", 1.0)),
			"Có" if bool(rec.get("fuel_required", false)) else "Không"
		],
	]
	_add_detail_text_block("Thông Tin Công Thức", "\n".join(info))

	var in_dict: Dictionary = {}
	for iv: Variant in (rec.get("inputs", []) as Array):
		var d: Dictionary = iv as Dictionary
		in_dict[str(d.get("resource_id", ""))] = int(d.get("amount", 1))
	_add_resource_chip_row("Đầu Vào (Inputs)", in_dict, r_dict)

	var out_dict: Dictionary = {}
	for ov: Variant in (rec.get("outputs", []) as Array):
		var d: Dictionary = ov as Dictionary
		out_dict[str(d.get("resource_id", ""))] = int(d.get("amount", 1))
	_add_resource_chip_row("Đầu Ra (Outputs)", out_dict, r_dict)

	var notes: String = str(rec.get("notes", ""))
	if not notes.is_empty():
		_add_detail_text_block("Ghi Chú", notes)


func _render_biome_detail(bio: Dictionary, r_dict: Dictionary) -> void:
	var env: Dictionary = bio.get("environment", {}) as Dictionary
	var lines: PackedStringArray = [
		"Vai trò: %s" % str(bio.get("role_vi", "")),
		"Nhiệt độ: %d°C · Độ ẩm: %d%% · Hiệu suất Solar/Wind: %d%% / %d%%" % [
			int(env.get("temperature_c", 20)),
			int(round(float(env.get("moisture", 0.5)) * 100.0)),
			int(round(float(env.get("solar_efficiency", 1.0)) * 100.0)),
			int(round(float(env.get("wind_efficiency", 1.0)) * 100.0)),
		],
	]
	var haz: Array = env.get("hazards", []) as Array
	if not haz.is_empty():
		lines.append("Hiểm họa môi trường: " + ", ".join(PackedStringArray(haz)))
	_add_detail_text_block("Môi Trường & Khí Hậu", "\n".join(lines))

	var deps_dict: Dictionary = {}
	for d_var: Variant in (bio.get("deposits", []) as Array):
		var dd: Dictionary = d_var as Dictionary
		deps_dict[str(dd.get("resource_id", ""))] = int(dd.get("max_patches", 1))
	if not deps_dict.is_empty():
		_add_resource_chip_row("Mỏ Tài Nguyên Trong Vùng (Số cụm tối đa)", deps_dict, r_dict)


func _render_unit_detail(u: Dictionary, r_dict: Dictionary) -> void:
	var lines: PackedStringArray = [
		"Mã: %s · Vai trò: %s · Nhà máy: %s" % [
			str(u.get("unit_id", "")), str(u.get("role", "")),
			str(u.get("factory_building_id", u.get("upgrade_building_id", "C1")))
		],
		"HP: %.0f · Giáp: %.0f · Tốc độ: %.1f ô/s · Lớp: L%d" % [
			float(u.get("hp", 0.0)), float(u.get("armor", 0.0)),
			float(u.get("speed_tiles_per_s", 0.0)), int(u.get("layer", 2))
		],
	]
	if u.has("damage"):
		lines.append("Sát thương: %.0f (Xuyên giáp: %.0f) · Tầm bắn: %.1f ô · Tốc bắn: %.1f/s" % [
			float(u.get("damage", 0.0)), float(u.get("armor_pierce", 0.0)),
			float(u.get("range_tiles", 0.0)), float(u.get("fire_rate_per_s", 0.0))
		])
	_add_detail_text_block("Chỉ Số Chiến Đấu & Di Chuyển", "\n".join(lines))

	var raw_cost: Variant = u.get("cost_resources", u.get("upgrade_cost", []))
	var cost: Dictionary = _parse_cost_dict(raw_cost)
	if not cost.is_empty():
		_add_resource_chip_row("Chi Phí Chế Tạo / Nâng Cấp", cost, r_dict)


func _render_enemy_detail(e: Dictionary) -> void:
	var lines: PackedStringArray = [
		"Mã: %s · Tầng T%d · Lớp: L%d (%s)" % [
			str(e.get("enemy_id", "")), int(e.get("tier", 0)), int(e.get("layer", 1)),
			"Bay" if int(e.get("layer", 1)) == 2 else "Mặt đất"
		],
		"HP: %.0f · Giáp: %.0f · Tốc độ: %.2f ô/s" % [
			float(e.get("hp", 0.0)), float(e.get("armor", 0.0)), float(e.get("speed_tiles_per_s", 0.0))
		],
		"Sát thương: %.0f · Tầm đánh: %.1f ô · Tốc đánh: %.2f/s" % [
			float(e.get("attack_damage", 0.0)), float(e.get("attack_range_tiles", 0.0)), float(e.get("attack_rate_per_s", 0.0))
		],
		"Đánh chặn đạn bằng W8: %s" % ("Có" if bool(e.get("projectile_interceptable", false)) else "Không"),
	]
	_add_detail_text_block("Hồ Sơ Địch", "\n".join(lines))


func _add_detail_text_block(header_txt: String, body_txt: String) -> void:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UITheme.make_flat_style(UITheme.COL_BG_PANEL, UITheme.COL_BORDER, 1, 8, 6))
	_db_detail_vb.add_child(box)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	box.add_child(vb)

	var h_lbl := Label.new()
	h_lbl.text = header_txt
	h_lbl.add_theme_font_size_override("font_size", 12)
	h_lbl.add_theme_color_override("font_color", UITheme.COL_FOCUS_LIGHT)
	vb.add_child(h_lbl)

	var b_lbl := Label.new()
	b_lbl.text = body_txt
	b_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b_lbl.add_theme_font_size_override("font_size", 12)
	b_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_SECONDARY)
	vb.add_child(b_lbl)


func _add_resource_chip_row(header_txt: String, items: Dictionary, r_dict: Dictionary) -> void:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UITheme.make_flat_style(UITheme.COL_BG_PANEL, UITheme.COL_BORDER, 1, 8, 6))
	_db_detail_vb.add_child(box)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	box.add_child(vb)

	var h_lbl := Label.new()
	h_lbl.text = header_txt
	h_lbl.add_theme_font_size_override("font_size", 12)
	h_lbl.add_theme_color_override("font_color", UITheme.COL_FOCUS_LIGHT)
	vb.add_child(h_lbl)

	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 6)
	flow.add_theme_constant_override("v_separation", 4)
	vb.add_child(flow)

	for rid_var: Variant in items.keys():
		var rid: String = str(rid_var)
		var amt: int = int(items[rid_var])
		var r_name: String = str((r_dict.get(rid, {}) as Dictionary).get("name_vi", rid))

		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", UITheme.make_flat_style(UITheme.COL_BG_SLOT, UITheme.COL_BORDER, 1, 6, 3))
		flow.add_child(chip)

		var ch_hb := HBoxContainer.new()
		ch_hb.add_theme_constant_override("separation", 4)
		chip.add_child(ch_hb)

		var ic := TextureRect.new()
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(18, 18)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic.texture = _get_resource_icon(rid)
		ch_hb.add_child(ic)

		var lbl := Label.new()
		lbl.text = "%s ×%d" % [r_name, amt]
		lbl.add_theme_font_size_override("font_size", 11)
		lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_PRIMARY)
		UITheme.apply_mono_font(lbl)
		ch_hb.add_child(lbl)


# ---------------------------------------------------------------------------
# Data Loading & Helpers
# ---------------------------------------------------------------------------

func _ensure_static_data_loaded() -> void:
	var need_core: bool = (world == null or world.buildings_by_id.is_empty()) and not _static_core_loaded
	if _static_loaded and not need_core:
		return

	if need_core:
		_static_core_loaded = true
		var res_json: Variant = _read_json("res://data/resources.json")
		if res_json is Dictionary:
			for r_var: Variant in ((res_json as Dictionary).get("resources", []) as Array):
				var r: Dictionary = r_var as Dictionary
				var rid: String = str(r.get("id", ""))
				if not rid.is_empty():
					_db_resources[rid] = r

		var bldg_json: Variant = _read_json("res://data/buildings.json")
		if bldg_json is Dictionary:
			for b_var: Variant in ((bldg_json as Dictionary).get("buildings", []) as Array):
				var b: Dictionary = (b_var as Dictionary).duplicate()
				if not b.has("building_id") and b.has("id"):
					b["building_id"] = b["id"]
				if not b.has("cost"):
					b["cost"] = _parse_cost_dict(b.get("build_cost", {}))
				var bid: String = str(b.get("building_id", ""))
				if not bid.is_empty():
					_db_buildings[bid] = b

		var rec_json: Variant = _read_json("res://data/recipes.json")
		if rec_json is Dictionary:
			for c_var: Variant in ((rec_json as Dictionary).get("recipes", []) as Array):
				var rec: Dictionary = c_var as Dictionary
				var cid: String = str(rec.get("recipe_id", rec.get("id", "")))
				if not cid.is_empty():
					_db_recipes[cid] = rec

		var tech_json: Variant = _read_json("res://data/tech_tree.json")
		if tech_json is Dictionary:
			for t_var: Variant in ((tech_json as Dictionary).get("nodes", []) as Array):
				var t: Dictionary = (t_var as Dictionary).duplicate()
				if not t.has("requires") and t.has("requires_nodes"):
					t["requires"] = t["requires_nodes"]
				if not t.has("reveal_resources") and t.has("reveal_on_resources"):
					t["reveal_resources"] = t["reveal_on_resources"]
				if not t.has("cost"):
					t["cost"] = _parse_cost_dict(t.get("unlock_cost", {}))
				var tid: String = str(t.get("node_id", t.get("id", "")))
				if not tid.is_empty():
					_db_tech_nodes[tid] = t

	if _static_loaded:
		return
	_static_loaded = true

	var bio_json: Variant = _read_json("res://data/biomes.json")
	if bio_json is Dictionary:
		for bio_var: Variant in ((bio_json as Dictionary).get("biomes", []) as Array):
			var bio: Dictionary = bio_var as Dictionary
			var bid: String = str(bio.get("id", ""))
			if not bid.is_empty():
				_db_biomes[bid] = bio

	var rob_json: Variant = _read_json("res://data/robots.json")
	if rob_json is Dictionary:
		var rd: Dictionary = rob_json as Dictionary
		if rd.has("player_drone") and rd["player_drone"] is Dictionary:
			var pd: Dictionary = (rd["player_drone"] as Dictionary).duplicate()
			pd["role"] = "player_command_drone"
			pd["speed_tiles_per_s"] = float(pd.get("speed_px_s", 220.0)) / 32.0
			pd["tier"] = 0
			_db_units_list.append(pd)
		for u_var: Variant in (rd.get("units", []) as Array):
			if u_var is Dictionary:
				_db_units_list.append(u_var as Dictionary)

	var cmb_json: Variant = _read_json("res://data/combat.json")
	if cmb_json is Dictionary:
		var cd: Dictionary = cmb_json as Dictionary
		for t_var: Variant in (cd.get("turrets", []) as Array):
			var td: Dictionary = t_var as Dictionary
			var tid: String = str(td.get("building_id", ""))
			if not tid.is_empty():
				_db_turrets[tid] = td
		for d_var: Variant in (cd.get("defense_blocks", []) as Array):
			var dd: Dictionary = d_var as Dictionary
			var did: String = str(dd.get("building_id", ""))
			if not did.is_empty():
				_db_defenses[did] = dd
		for e_var: Variant in (cd.get("enemies", []) as Array):
			if e_var is Dictionary:
				_db_enemies_list.append(e_var as Dictionary)


func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var txt: String = f.get_as_text()
	f.close()
	return JSON.parse_string(txt)


func _parse_cost_dict(raw_cost: Variant) -> Dictionary:
	if raw_cost is Dictionary:
		return (raw_cost as Dictionary).duplicate()
	var out: Dictionary = {}
	if raw_cost is Array:
		for item_var: Variant in raw_cost as Array:
			if item_var is Dictionary:
				var item: Dictionary = item_var as Dictionary
				var rid: String = str(item.get("resource_id", item.get("id", "")))
				var amt: int = int(item.get("amount", 0))
				if not rid.is_empty() and amt > 0:
					out[rid] = int(out.get(rid, 0)) + amt
	return out


func _format_recipe_short(rec: Dictionary, r_dict: Dictionary) -> String:
	var ins: PackedStringArray = []
	for iv: Variant in (rec.get("inputs", []) as Array):
		var d: Dictionary = iv as Dictionary
		var rid: String = str(d.get("resource_id", ""))
		var rn: String = str((r_dict.get(rid, {}) as Dictionary).get("name_vi", rid))
		ins.append("%d %s" % [int(d.get("amount", 1)), rn])
	var outs: PackedStringArray = []
	for ov: Variant in (rec.get("outputs", []) as Array):
		var d: Dictionary = ov as Dictionary
		var rid: String = str(d.get("resource_id", ""))
		var rn: String = str((r_dict.get(rid, {}) as Dictionary).get("name_vi", rid))
		outs.append("%d %s" % [int(d.get("amount", 1)), rn])
	return "%s → %s" % [" + ".join(ins), " + ".join(outs)]


func _matches_query(q: String, fields: Array) -> bool:
	if q.is_empty():
		return true
	for f_var: Variant in fields:
		if str(f_var).to_lower().contains(q):
			return true
	return false


func _state_label_vi(st: String) -> String:
	match st:
		"liquid": return "Lỏng"
		"gas": return "Khí"
		_: return "Rắn"


func _add_legend_pill(parent: HBoxContainer, col: Color, txt: String) -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 5)
	var sw := ColorRect.new()
	sw.color = col
	sw.custom_minimum_size = Vector2(10, 10)
	sw.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(sw)
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_SECONDARY)
	hb.add_child(lbl)
	parent.add_child(hb)


func _get_building_icon(bid: String) -> Texture2D:
	var tex: Texture2D = UITheme.load_icon("res://assets/icons/buildings/%s.png" % bid)
	if tex != null:
		return tex
	return UITheme.load_icon("res://assets/sprites/buildings/%s_idle.png" % bid)


func _get_resource_icon(rid: String) -> Texture2D:
	return UITheme.load_icon("res://assets/icons/resources/%s.png" % rid)


func _on_tech_update(_tid: String) -> void:
	if visible:
		refresh()


func _on_core_update(_rid: String, _amt: int, _cap: int) -> void:
	if visible:
		refresh()


class _TechConnectorsLayer extends Control:
	var edges: Array[Dictionary] = []

	func _local_pos_of(ctrl: Control) -> Vector2:
		var p: Vector2 = Vector2.ZERO
		var cur: Node = ctrl
		var stop_parent: Node = get_parent()
		while cur != null and cur != stop_parent:
			if cur is Control:
				p += (cur as Control).position
			cur = cur.get_parent()
		return p - position

	func _draw() -> void:
		if edges.is_empty():
			return
		var lane_counts: Dictionary = {}
		for idx: int in range(edges.size()):
			var edge: Dictionary = edges[idx]
			var from_c: Variant = edge.get("from", null)
			var to_c: Variant = edge.get("to", null)
			if not (from_c is Control) or not (to_c is Control):
				continue
			var fc: Control = from_c as Control
			var tc: Control = to_c as Control
			if not is_instance_valid(fc) or not is_instance_valid(tc):
				continue
			if not fc.is_visible_in_tree() or not tc.is_visible_in_tree():
				continue

			var f_pos: Vector2 = _local_pos_of(fc)
			var t_pos: Vector2 = _local_pos_of(tc)
			var start_pt := Vector2(f_pos.x + fc.size.x, f_pos.y + fc.size.y * 0.5)
			var end_pt := Vector2(t_pos.x, t_pos.y + tc.size.y * 0.5)

			var gap_key: int = int(round((start_pt.x + end_pt.x) * 0.05))
			var lane_idx: int = int(lane_counts.get(gap_key, 0))
			lane_counts[gap_key] = lane_idx + 1
			var lane_shift: float = clampf(float((lane_idx % 5) - 2) * 5.0, -12.0, 12.0)
			var mid_x: float = lerpf(start_pt.x, end_pt.x, 0.5) + lane_shift

			var col: Color = edge.get("color", UITheme.COL_BORDER_TECH) as Color
			var w: float = float(edge.get("width", 1.5))
			var pts := PackedVector2Array([
				start_pt,
				Vector2(mid_x, start_pt.y),
				Vector2(mid_x, end_pt.y),
				end_pt,
			])
			draw_polyline(pts, col, w, false)
			draw_rect(Rect2(end_pt - Vector2(3.0, 2.0), Vector2(4.0, 4.0)), col, true)
