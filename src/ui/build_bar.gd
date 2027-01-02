class_name BuildBar
extends PanelContainer

# Slim Centered Nordic Slate & Copper Build Dock (UI v6.0)
# <= 100px locked height, top_level=true clamped BuildTooltip, flat 2px copper underline tabs,
# 1px divider before R/F/Gravel/Deconstruct flat tools, S0 #121820 cards with >= 11px labels.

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

const FLIPPABLE_BUILDINGS: Array[String] = ["M8", "D6", "K2", "V8a", "V8b", "V13", "V1", "V3", "V12", "V5"]
const NON_DIRECTIONAL_BUILDINGS: Array[String] = ["C1", "gravel_road", "T1a", "T1b", "T2", "T3", "T4a", "T4b", "T5", "T6a", "T6b", "T7a", "T7b", "T9", "T10a", "T10b", "T11", "D2a", "D2b", "D3", "D5", "V2", "V10", "V11", "V14", "V15", "K5"]

const SHORT_NAMES_VI: Dictionary = {
	"C1": "Nhà chính",
	"K1": "Khoan thô", "K2": "Thu hoạch", "K3": "Bơm cơ", "K4": "Khoan điện",
	"K5": "Nhà kính", "K6": "Giếng ngầm", "K7": "Bơm nham", "K8": "Giàn dầu",
	"K9": "Khoan CN", "K10": "Giàn biển",
	"V1": "Băng gỗ", "V2": "Kho thô", "V3": "Băng sắt", "V4": "Giao cắt",
	"V5": "Chia/Lọc", "V6": "Cầu vượt", "V7": "Rút hàng", "V8a": "Ống gốm",
	"V8b": "Ống kính", "V9": "Van bơm", "V10": "Bồn lỏng", "V11": "Lò hủy",
	"V12": "Băng tốc", "V13": "Ống áp", "V14": "Kho CN", "V15": "Cầu phao",
	"gravel_road": "Rải sỏi",
	"M1": "Lò nung", "M2": "X.Nghiền", "M3": "Lò cao", "M4": "Trộn BT",
	"M5": "Hóa chất", "M6": "Làm lạnh", "M7": "Silicon", "M8": "Chưng dầu",
	"M9": "Sinh khối", "M10": "Bảng mạch", "M11": "Thuốc nổ", "M12": "Giải nhiệt",
	"M13": "Vi mạch", "M14": "Khung bền", "M15": "Lõi NL", "M16": "X.Đạn",
	"M17": "Khử mặn", "M18": "Quang học", "M19": "Lò Titan", "M20": "Ly tâm",
	"M21": "Bán dẫn",
	"D1": "Hơi nước", "D2a": "Cột điện", "D2b": "Tháp điện", "D3": "Trạm Pin",
	"D4": "Công tắc", "D5": "Gió/M.Trời", "D6": "Địa nhiệt", "D7": "Phát Dầu",
	"D8": "Lò Lõi",
	"T1a": "Tường gỗ", "T1b": "Tường đá", "T2": "Tường sắt", "T3": "Cổng cơ",
	"T4a": "Bẫy nhựa", "T4b": "Mìn đất", "T5": "Radar", "T6a": "T.Bê tông",
	"T6b": "T.BT lớn", "T7a": "T.Thép", "T7b": "T.Thép 2x", "T8": "T.Luồn",
	"T9": "Sửa chữa", "T10a": "T.Khung", "T10b": "T.Khung2", "T11": "Khiên NL",
	"W1": "Tháp cơ", "W2": "Nạp đạn", "W3": "Liên thanh", "W4": "Phòng KG",
	"W5": "Phun lửa", "W6": "Pháo nổ", "W7": "Laser", "W8": "Đánh chặn",
	"W9": "Tên lửa", "W10": "Ngư lôi",
	"R1": "X.Hỗ trợ", "R2": "Tập kết", "R3": "X.Bộ binh", "R4": "X.Bay",
	"R5": "Trạm sạc", "R6": "Nâng cấp", "R7": "Đóng tàu",
}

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
var _tab_hb: HBoxContainer = null
var _tabs_scroll: ScrollContainer = null
var _tabs_inner: HBoxContainer = null
var _tabs_div: ColorRect = null
var _items_row: HBoxContainer = null
var _btn_scroll_left: Button = null
var _btn_scroll_right: Button = null
var _items_scroll: ScrollContainer = null
var _items_box: HBoxContainer = null
var _slot_entries: Array[Dictionary] = []
var _max_tab_slot_count: int = 0

var _orient_lbl: Label = null # Hidden state alias preserved for tests (P2:1435)
var _btn_rotate: Button = null
var _btn_flip: Button = null
var _btn_gravel: Button = null
var _btn_deconstruct: Button = null

var _tooltip_panel: PanelContainer = null
var _tooltip_title: Label = null
var _tooltip_meta: Label = null
var _tooltip_cost: RichTextLabel = null
var _tooltip_notes: Label = null
var _hovered_bid: String = ""
var _hovered_global_x: float = 0.0
var _clamping_tooltip: bool = false
var _ui_scale: float = 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	UITheme.apply_theme(self)
	_ensure_built()
	var vp: Viewport = get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_vp_resized):
		vp.size_changed.connect(_on_vp_resized)
	update_layout_for_viewport(_get_vp_size())


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		if not is_visible_in_tree() and _tooltip_panel != null:
			_tooltip_panel.visible = false
			_hovered_bid = ""


func set_world(p_world: SimWorld) -> void:
	if world != null and world != p_world:
		if world.tech_node_revealed.is_connected(_on_world_updated):
			world.tech_node_revealed.disconnect(_on_world_updated)
		if world.tech_node_unlocked.is_connected(_on_world_updated):
			world.tech_node_unlocked.disconnect(_on_world_updated)
		if world.core_inventory_changed.is_connected(_on_core_updated):
			world.core_inventory_changed.disconnect(_on_core_updated)
	world = p_world
	_ensure_built()
	if world != null:
		if not world.tech_node_revealed.is_connected(_on_world_updated):
			world.tech_node_revealed.connect(_on_world_updated)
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


func set_ui_scale(s: float) -> void:
	_ui_scale = maxf(0.5, s)
	if _tooltip_panel != null:
		_tooltip_panel.scale = Vector2(_ui_scale, _ui_scale)
		if _tooltip_panel.visible:
			_clamp_tooltip_to_viewport()


func update_layout_for_viewport(vp_size: Vector2) -> void:
	_ensure_built()
	var vp: Vector2 = vp_size if (vp_size.x > 0.0 and vp_size.y > 0.0) else Vector2(1920.0, 1080.0)
	_last_vp_size = vp
	_compact_mode = vp.x <= 1360.0

	var bottom_margin: float = 6.0
	var bar_h: float = 116.0
	var max_bar_w: float = maxf(320.0, vp.x - 16.0)

	for g: Dictionary in GROUPS:
		var gid: String = str(g["id"])
		if _tab_buttons.has(gid):
			var btn: Button = _tab_buttons[gid] as Button
			btn.text = str(g["short"])

	_refresh_orientation_label()
	if _btn_gravel != null:
		_btn_gravel.text = "Rải Sỏi"
		_btn_gravel.visible = false
	if _btn_deconstruct != null:
		_btn_deconstruct.text = "Phá [X]"

	var stable_count: int = maxi(_slot_entries.size(), _max_tab_slot_count)
	var slots_w: float = float(stable_count) * 102.0 + 62.0 + 18.0
	var tabs_w: float = 480.0
	if _tabs_inner != null:
		var inner_w: float = _tabs_inner.get_combined_minimum_size().x
		var tools_w: float = 0.0
		if _tabs_div != null and _tabs_div.visible:
			tools_w += _tabs_div.custom_minimum_size.x + 4.0
		for tbtn: Button in [_btn_rotate, _btn_flip, _btn_gravel, _btn_deconstruct]:
			if tbtn != null and tbtn.visible:
				tools_w += maxf(tbtn.custom_minimum_size.x, tbtn.get_combined_minimum_size().x) + 4.0
		tabs_w = maxf(tabs_w, inner_w + tools_w + 20.0)
	var desired_w: float = clampf(maxf(tabs_w, slots_w), 680.0, minf(1140.0, max_bar_w))
	var bar_w: float = minf(max_bar_w, desired_w)

	var min_sz: Vector2 = get_combined_minimum_size()
	var actual_h: float = minf(128.0, maxf(bar_h, min_sz.y))
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	custom_minimum_size = Vector2(0.0, actual_h)
	position = Vector2(maxf(8.0, (vp.x - bar_w) * 0.5), vp.y - bottom_margin - actual_h)
	size = Vector2(bar_w, actual_h)

	call_deferred("_update_scroll_buttons")

	if _tooltip_panel != null and _tooltip_panel.visible:
		_clamp_tooltip_to_viewport()


func _ensure_built() -> void:
	if _ui_built:
		return
	_ui_built = true

	set_anchors_preset(Control.PRESET_TOP_LEFT)
	custom_minimum_size = Vector2(0.0, 116.0)
	add_theme_stylebox_override("panel", UITheme.Fx.make_glass_style(UITheme.COL_BG_PANEL, UITheme.COL_BORDER_TECH, 1, 7, 5, 5, 16, 4.0, 0.56))
	UITheme.Fx.attach_panel_sheen(self, 0.085, true, false)

	var outer_vb := VBoxContainer.new()
	outer_vb.add_theme_constant_override("separation", 4)
	outer_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer_vb.custom_minimum_size = Vector2.ZERO
	add_child(outer_vb)

	# Row 1: Flat Underline Group Tabs + 1px Divider + Flat Tool Buttons
	_tab_hb = HBoxContainer.new()
	_tab_hb.add_theme_constant_override("separation", 4)
	_tab_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_hb.custom_minimum_size = Vector2.ZERO
	outer_vb.add_child(_tab_hb)

	_tabs_scroll = ScrollContainer.new()
	_tabs_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tabs_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_tabs_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs_scroll.custom_minimum_size = Vector2(0.0, 28.0)
	_tab_hb.add_child(_tabs_scroll)

	_tabs_inner = HBoxContainer.new()
	_tabs_inner.add_theme_constant_override("separation", 3)
	_tabs_scroll.add_child(_tabs_inner)

	for g: Dictionary in GROUPS:
		var gid: String = str(g["id"])
		var btn := Button.new()
		btn.text = str(g["short"])
		btn.custom_minimum_size = Vector2(0, 28)
		UITheme.style_button(btn, UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER, 13)
		btn.add_theme_stylebox_override("normal", UITheme.make_tab_style(gid == active_group, 8, 2))
		btn.add_theme_stylebox_override("hover", UITheme.make_flat_style(UITheme.COL_BG_HOVER, Color(0, 0, 0, 0), 0, 8, 2))
		btn.add_theme_stylebox_override("pressed", UITheme.make_tab_style(true, 8, 2))
		btn.pressed.connect(func() -> void: _select_group(gid))
		_tabs_inner.add_child(btn)
		_tab_buttons[gid] = btn

	# Hidden orientation text alias preserved for automated tests (P2:1435)
	_orient_lbl = Label.new()
	_orient_lbl.text = "Hướng: Đông [R] · Lật: Tắt [F]"
	_orient_lbl.visible = false
	_tab_hb.add_child(_orient_lbl)

	# 1px vertical separator between tabs and tools
	_tabs_div = ColorRect.new()
	_tabs_div.color = UITheme.COL_BORDER_TECH
	_tabs_div.custom_minimum_size = Vector2(1, 18)
	_tabs_div.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tabs_div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tab_hb.add_child(_tabs_div)

	# Contextual flat 26px tool buttons
	_btn_rotate = _make_tool_btn("Đông [R]", "Xoay hướng đầu ra công trình [R]", UITheme.COL_BORDER)
	_btn_rotate.custom_minimum_size = Vector2(72, 26)
	_btn_rotate.visible = false
	_btn_rotate.pressed.connect(func() -> void: rotate_requested.emit())
	_tab_hb.add_child(_btn_rotate)

	_btn_flip = _make_tool_btn("Lật: Tắt [F]", "Lật gương máy đa đầu ra / bẻ góc ống [F]", UITheme.COL_BORDER)
	_btn_flip.custom_minimum_size = Vector2(84, 26)
	_btn_flip.visible = false
	_btn_flip.pressed.connect(func() -> void: flip_requested.emit())
	_tab_hb.add_child(_btn_flip)

	_btn_gravel = _make_tool_btn("Rải Sỏi", "Rải đường Sỏi tăng +25% tốc độ Robot trên Lớp 1", UITheme.COL_BORDER)
	_btn_gravel.custom_minimum_size = Vector2(54, 26)
	_btn_gravel.visible = false
	_btn_gravel.pressed.connect(func() -> void:
		deconstruct_active = false
		selected_building_id = "" if selected_building_id == "gravel_road" else "gravel_road"
		_refresh_selection_visuals()
		building_selected.emit(selected_building_id)
	)
	_tab_hb.add_child(_btn_gravel)

	_btn_deconstruct = _make_tool_btn("Phá [X]", "Chế độ phá hủy công trình (hoàn 70% chi phí) [X]", UITheme.COL_ERR)
	_btn_deconstruct.custom_minimum_size = Vector2(64, 26)
	_btn_deconstruct.pressed.connect(func() -> void:
		deconstruct_active = not deconstruct_active
		if deconstruct_active:
			selected_building_id = ""
		_refresh_selection_visuals()
		deconstruct_toggled.emit(deconstruct_active)
	)
	_tab_hb.add_child(_btn_deconstruct)

	# Row 2: Sibling scroll arrows + Building slots (88x76 crisp cards with short Vietnamese name)
	_items_row = HBoxContainer.new()
	_items_row.add_theme_constant_override("separation", 4)
	_items_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_items_row.custom_minimum_size = Vector2(0.0, 78.0)
	outer_vb.add_child(_items_row)

	_btn_scroll_left = _make_tool_btn("◀", "Cuộn trái danh sách công trình", UITheme.COL_BORDER)
	_btn_scroll_left.custom_minimum_size = Vector2(26, 68)
	_btn_scroll_left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_btn_scroll_left.focus_mode = Control.FOCUS_NONE
	_btn_scroll_left.pressed.connect(func() -> void: _scroll_items_by(-264))
	_items_row.add_child(_btn_scroll_left)

	_items_scroll = ScrollContainer.new()
	_items_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_items_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_items_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_items_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_items_scroll.custom_minimum_size = Vector2(0.0, 78.0)
	_items_scroll.gui_input.connect(_on_items_scroll_gui_input)
	var hsb: HScrollBar = _items_scroll.get_h_scroll_bar()
	if hsb != null:
		hsb.custom_minimum_size = Vector2(0.0, 4.0)
		hsb.value_changed.connect(func(_v: float) -> void: _update_scroll_buttons())
	_items_row.add_child(_items_scroll)

	_items_box = HBoxContainer.new()
	_items_box.add_theme_constant_override("separation", 4)
	_items_scroll.add_child(_items_box)

	_btn_scroll_right = _make_tool_btn("▶", "Cuộn phải danh sách công trình", UITheme.COL_BORDER)
	_btn_scroll_right.custom_minimum_size = Vector2(26, 68)
	_btn_scroll_right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_btn_scroll_right.focus_mode = Control.FOCUS_NONE
	_btn_scroll_right.pressed.connect(func() -> void: _scroll_items_by(264))
	_items_row.add_child(_btn_scroll_right)

	# Top-Level Anti-Overflow Floating Tooltip (never inflates BuildBar height!)
	_tooltip_panel = PanelContainer.new()
	_tooltip_panel.name = "BuildTooltip"
	_tooltip_panel.top_level = true
	_tooltip_panel.z_index = 25
	_tooltip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_tooltip_panel.custom_minimum_size = Vector2(340.0, 0.0)
	_tooltip_panel.size = Vector2(360.0, 120.0)
	_tooltip_panel.add_theme_stylebox_override("panel", UITheme.make_elevated_panel_style(UITheme.COL_BG_ELEVATED, UITheme.COL_FOCUS, 1, 10, 8, 16))
	UITheme.Fx.attach_panel_sheen(_tooltip_panel, 0.08, true, true)
	_tooltip_panel.visible = false
	_tooltip_panel.resized.connect(_clamp_tooltip_to_viewport)
	add_child(_tooltip_panel)

	var tt_vb := VBoxContainer.new()
	tt_vb.add_theme_constant_override("separation", 3)
	tt_vb.custom_minimum_size = Vector2(320.0, 0.0)
	_tooltip_panel.add_child(tt_vb)

	_tooltip_title = Label.new()
	_tooltip_title.custom_minimum_size = Vector2(320.0, 0.0)
	_tooltip_title.add_theme_font_size_override("font_size", 14)
	_tooltip_title.add_theme_color_override("font_color", UITheme.COL_TEXT_PRIMARY)
	tt_vb.add_child(_tooltip_title)

	_tooltip_meta = Label.new()
	_tooltip_meta.custom_minimum_size = Vector2(320.0, 0.0)
	_tooltip_meta.add_theme_font_size_override("font_size", 11)
	_tooltip_meta.add_theme_color_override("font_color", UITheme.COL_FOCUS_LIGHT)
	tt_vb.add_child(_tooltip_meta)

	_tooltip_cost = RichTextLabel.new()
	_tooltip_cost.bbcode_enabled = true
	_tooltip_cost.fit_content = true
	_tooltip_cost.scroll_active = false
	_tooltip_cost.custom_minimum_size = Vector2(320.0, 0.0)
	_tooltip_cost.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tooltip_cost.add_theme_font_size_override("normal_font_size", 12)
	tt_vb.add_child(_tooltip_cost)

	_tooltip_notes = Label.new()
	_tooltip_notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tooltip_notes.custom_minimum_size = Vector2(320.0, 0.0)
	_tooltip_notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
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
		_refresh_tool_visibility()
		return

	var is_campaign: bool = not world.sandbox_mode
	var unlocked_counts: Dictionary = {}
	for g: Dictionary in GROUPS:
		unlocked_counts[str(g["id"])] = 0
	for bid_var: Variant in world.buildings_by_id.keys():
		var def_cnt: Dictionary = world.buildings_by_id[bid_var] as Dictionary
		var gid_cnt: String = str(def_cnt.get("group", ""))
		if not is_campaign or _is_building_unlocked(def_cnt):
			unlocked_counts[gid_cnt] = int(unlocked_counts.get(gid_cnt, 0)) + 1

	var show_gravel_card: bool = (world.sandbox_mode or world.discovered_resources.has("gravel"))
	if show_gravel_card:
		unlocked_counts["V"] = int(unlocked_counts.get("V", 0)) + 1

	_max_tab_slot_count = 0
	var first_visible_gid: String = ""
	for g: Dictionary in GROUPS:
		var gid: String = str(g["id"])
		var show_tab: bool = true
		if is_campaign:
			if gid == "C":
				show_tab = false
			else:
				show_tab = int(unlocked_counts.get(gid, 0)) > 0
		if show_tab:
			_max_tab_slot_count = maxi(_max_tab_slot_count, int(unlocked_counts.get(gid, 0)))
		if _tab_buttons.has(gid):
			(_tab_buttons[gid] as Button).visible = show_tab
		if show_tab and first_visible_gid.is_empty():
			first_visible_gid = gid

	if is_campaign:
		var cur_tab_vis: bool = _tab_buttons.has(active_group) and (_tab_buttons[active_group] as Button).visible
		if not cur_tab_vis and not first_visible_gid.is_empty():
			active_group = first_visible_gid

	var list: Array[Dictionary] = []
	for bid_var: Variant in world.buildings_by_id.keys():
		var def: Dictionary = world.buildings_by_id[bid_var] as Dictionary
		if str(def.get("group", "")) == active_group:
			if is_campaign and not _is_building_unlocked(def):
				continue
			list.append(def)

	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ta: int = int(a.get("tier", 0))
		var tb: int = int(b.get("tier", 0))
		if ta != tb:
			return ta < tb
		var ga: String = str(a.get("group", ""))
		var gb: String = str(b.get("group", ""))
		if ga != gb:
			return ga < gb
		return _compare_natural_id(str(a.get("building_id", "")), str(b.get("building_id", "")))
	)

	if active_group == "V" and show_gravel_card:
		list.append({
			"building_id": "gravel_road",
			"name_vi": "Đường Sỏi",
			"group": "V",
			"tier": 0,
			"size": 1,
			"layer": 1,
			"buildable": true,
			"cost": { "gravel": 1 },
			"notes": "Rải đường Sỏi tăng +25% tốc độ Robot trên Lớp 1 Mặt đất.",
		})

	var slot_idx: int = 0
	for def: Dictionary in list:
		var bid: String = str(def.get("building_id", ""))
		var tier: int = int(def.get("tier", 0))
		var tier_col: Color = UITheme.get_tier_color(tier)
		var unlocked: bool = true if bid == "gravel_road" else _is_building_unlocked(def)
		var buildable: bool = bool(def.get("buildable", true))
		var can_afford: bool = _can_afford(def)

		var slot_btn := Button.new()
		slot_btn.focus_mode = Control.FOCUS_NONE
		slot_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		slot_btn.custom_minimum_size = Vector2(98, 76)
		slot_btn.set_meta("bid", bid)
		slot_btn.set_meta("unlocked", unlocked)
		slot_btn.set_meta("affordable", can_afford or not buildable)

		var slot_style: StyleBox = _make_card_style(bid == selected_building_id, unlocked, can_afford or not buildable)
		slot_btn.add_theme_stylebox_override("normal", slot_style)
		slot_btn.add_theme_stylebox_override("hover", UITheme.Fx.make_button_style(Color("#203040"), UITheme.COL_FOCUS_LIGHT, 1, 4, 3, "hover", 3, 5))
		slot_btn.add_theme_stylebox_override("pressed", UITheme.Fx.make_button_style(Color("#1A2734"), UITheme.COL_FOCUS_LIGHT, 2, 4, 3, "pressed", 3, 1))
		UITheme.Fx.attach_panel_sheen(slot_btn, 0.11 if (bid == selected_building_id) else 0.055, bid == selected_building_id, bid == selected_building_id)
		UITheme.Fx.attach_hover_polish(slot_btn, Color(1.06, 1.06, 1.09, 1.0))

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
		tier_strip.custom_minimum_size = Vector2(0, 2)
		tier_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_vb.add_child(tier_strip)

		# Dedicated non-overlapping row: [hk_lbl | 38x38 icon_wrap | st_lbl] (0px sprite overlap)
		var mid_hb := HBoxContainer.new()
		mid_hb.add_theme_constant_override("separation", 1)
		mid_hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mid_hb.custom_minimum_size = Vector2(0, 44)
		mid_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_vb.add_child(mid_hb)

		var hk_lbl := Label.new()
		var short_code: String = "Sỏi" if bid == "gravel_road" else bid
		hk_lbl.text = ("%d·%s" % [slot_idx + 1, short_code]) if slot_idx < 9 else short_code
		hk_lbl.custom_minimum_size = Vector2(36, 44)
		hk_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		hk_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		hk_lbl.clip_text = true
		hk_lbl.add_theme_font_size_override("font_size", 10)
		hk_lbl.add_theme_color_override("font_color", UITheme.COL_FOCUS_LIGHT if unlocked else UITheme.COL_TEXT_MUTED)
		hk_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.88))
		hk_lbl.add_theme_constant_override("shadow_offset_x", 1)
		hk_lbl.add_theme_constant_override("shadow_offset_y", 1)
		hk_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UITheme.apply_mono_font(hk_lbl)
		mid_hb.add_child(hk_lbl)

		# 38x38 Crisp Pixel Building Icon (icons/ first, fallback to sprites/)
		var icon_wrap := Control.new()
		icon_wrap.custom_minimum_size = Vector2(38, 38)
		icon_wrap.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		icon_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		icon_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mid_hb.add_child(icon_wrap)

		var tex_rect := TextureRect.new()
		tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tex_rect.set_anchors_preset(Control.PRESET_CENTER)
		tex_rect.offset_left = -19.0
		tex_rect.offset_right = 19.0
		tex_rect.offset_top = -19.0
		tex_rect.offset_bottom = 19.0
		var b_icon: Texture2D = null
		if bid == "gravel_road":
			b_icon = UITheme.load_icon("res://assets/icons/resources/gravel.png")
		else:
			b_icon = UITheme.load_icon("res://assets/icons/buildings/%s.png" % bid)
			if b_icon == null:
				b_icon = UITheme.load_icon("res://assets/sprites/buildings/%s_idle.png" % bid)
		tex_rect.texture = b_icon
		if not unlocked:
			tex_rect.modulate = Color(0.44, 0.50, 0.56, 0.45)
		elif not can_afford and buildable:
			tex_rect.modulate = Color(0.84, 0.89, 0.94, 0.88)
		else:
			tex_rect.modulate = Color(1, 1, 1, 1)
		icon_wrap.add_child(tex_rect)

		var st_lbl := Label.new()
		st_lbl.custom_minimum_size = Vector2(12, 44)
		st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		st_lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		st_lbl.add_theme_font_size_override("font_size", 11)
		st_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.88))
		st_lbl.add_theme_constant_override("shadow_offset_x", 1)
		st_lbl.add_theme_constant_override("shadow_offset_y", 1)
		st_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		UITheme.apply_mono_font(st_lbl)
		if not unlocked:
			st_lbl.text = "⊘"
			st_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)
		elif not buildable:
			st_lbl.text = "★"
			st_lbl.add_theme_color_override("font_color", UITheme.COL_FOCUS_LIGHT)
		elif can_afford:
			st_lbl.text = "✓"
			st_lbl.add_theme_color_override("font_color", UITheme.COL_OK_TEXT)
		else:
			st_lbl.text = "!"
			st_lbl.add_theme_color_override("font_color", UITheme.COL_ERR_TEXT)
		mid_hb.add_child(st_lbl)

		# Crisp 12px short Vietnamese name footer
		var name_lbl := Label.new()
		name_lbl.text = _get_short_name_vi(bid, str(def.get("name_vi", bid)))
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.clip_text = true
		name_lbl.add_theme_font_size_override("font_size", 12)
		var name_col: Color = UITheme.COL_TEXT_PRIMARY
		if not unlocked:
			name_col = UITheme.COL_TEXT_MUTED
		elif not can_afford and buildable:
			name_col = UITheme.COL_ERR_TEXT
		name_lbl.add_theme_color_override("font_color", name_col)
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_vb.add_child(name_lbl)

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
	update_layout_for_viewport(_last_vp_size)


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
		btn.add_theme_stylebox_override("normal", UITheme.make_tab_style(is_act, 6, 2))
		btn.add_theme_color_override("font_color", UITheme.COL_FOCUS_LIGHT if is_act else UITheme.COL_TEXT_SECONDARY)

	if _btn_gravel != null:
		var g_act: bool = (selected_building_id == "gravel_road")
		_btn_gravel.add_theme_stylebox_override(
			"normal",
			UITheme.make_flat_style(UITheme.COL_BG_ELEVATED if g_act else UITheme.COL_BG_SLOT, UITheme.COL_FOCUS if g_act else UITheme.COL_BORDER, 2 if g_act else 1, 5, 1)
		)

	if _btn_deconstruct != null:
		_btn_deconstruct.add_theme_stylebox_override(
			"normal",
			UITheme.make_danger_btn_style("pressed" if deconstruct_active else "normal", 5, 1) if deconstruct_active else UITheme.make_flat_style(UITheme.COL_BG_SLOT, Color(UITheme.COL_ERR, 0.72), 1, 5, 1)
		)
		_btn_deconstruct.add_theme_color_override("font_color", UITheme.COL_TEXT_PRIMARY if deconstruct_active else UITheme.COL_ERR_TEXT)

	if _items_box != null:
		for c: Node in _items_box.get_children():
			if c is Button:
				var b: Button = c as Button
				var bid: String = str(b.get_meta("bid")) if b.has_meta("bid") else ""
				var unl: bool = bool(b.get_meta("unlocked")) if b.has_meta("unlocked") else true
				var aff: bool = bool(b.get_meta("affordable")) if b.has_meta("affordable") else true
				var is_sel: bool = (bid == selected_building_id)
				b.add_theme_stylebox_override("normal", _make_card_style(is_sel, unl, aff))
				UITheme.Fx.attach_panel_sheen(b, 0.11 if is_sel else 0.055, is_sel, is_sel)
	_refresh_tool_visibility()


func _is_selected_flippable() -> bool:
	if selected_building_id.is_empty():
		return false
	if selected_building_id in FLIPPABLE_BUILDINGS:
		return true
	if world != null and world.buildings_by_id.has(selected_building_id):
		var def: Dictionary = world.buildings_by_id[selected_building_id] as Dictionary
		return bool(def.get("supports_flip", false))
	return false


func _is_selected_rotatable() -> bool:
	if selected_building_id.is_empty():
		return false
	if selected_building_id in NON_DIRECTIONAL_BUILDINGS:
		return false
	if world != null and world.buildings_by_id.has(selected_building_id):
		var def: Dictionary = world.buildings_by_id[selected_building_id] as Dictionary
		var ports: Dictionary = def.get("ports", {}) as Dictionary
		var out_mode: String = str(ports.get("output_mode", ""))
		if out_mode in ["directional_out", "multi_directional_out"]:
			return true
		if not (ports.get("outputs", []) as Array).is_empty():
			return true
	return true


func _get_short_name_vi(bid: String, fallback: String) -> String:
	if SHORT_NAMES_VI.has(bid):
		return str(SHORT_NAMES_VI[bid])
	if fallback.length() > 11:
		return fallback.substr(0, 10) + "…"
	return fallback


func _refresh_tool_visibility() -> void:
	if not _ui_built:
		return
	if _btn_gravel != null:
		_btn_gravel.visible = false
	if _btn_rotate != null:
		_btn_rotate.visible = _is_selected_rotatable()
	if _btn_flip != null:
		_btn_flip.visible = _is_selected_flippable()


func _make_card_style(selected: bool, unlocked: bool, affordable: bool) -> StyleBox:
	if selected:
		var sel_border: Color = UITheme.COL_FOCUS_LIGHT if affordable else UITheme.COL_ERR
		return UITheme.Fx.make_glass_style(Color("#203042"), sel_border, 2, 4, 3, 4, 8, 2.0, 0.48)
	if not unlocked:
		return UITheme.Fx.make_glass_style(UITheme.COL_BG_SLOT, Color(UITheme.COL_BORDER, 0.65), 1, 4, 3, 3, 1, 1.0, 0.22)
	return UITheme.Fx.make_glass_style(UITheme.COL_BG_SLOT, Color(UITheme.COL_BORDER_TECH, 0.88), 1, 4, 3, 3, 3, 1.0, 0.30)


func _refresh_orientation_label() -> void:
	var dir_names: Array[String] = ["Đông", "Nam", "Tây", "Bắc"]
	var d_txt: String = dir_names[posmod(_placement_dir, 4)]
	var f_txt: String = "Bật" if _placement_flipped else "Tắt"
	if _orient_lbl != null:
		_orient_lbl.text = "Hướng: %s [R] · Lật: %s [F]" % [d_txt, f_txt]
	if _btn_rotate != null:
		_btn_rotate.text = "%s [R]" % d_txt
		_btn_rotate.add_theme_stylebox_override("normal", UITheme.make_flat_style(UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER_TECH, 1, 5, 1))
	if _btn_flip != null:
		_btn_flip.text = "Lật: %s [F]" % f_txt
		var f_border: Color = UITheme.COL_FOCUS if _placement_flipped else UITheme.COL_BORDER
		_btn_flip.add_theme_stylebox_override("normal", UITheme.make_flat_style(UITheme.COL_BG_ELEVATED if _placement_flipped else UITheme.COL_BG_SLOT, f_border, 2 if _placement_flipped else 1, 5, 1))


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

	var err_hex: String = UITheme.COL_ERR_TEXT.to_html(false)
	var ok_hex: String = UITheme.COL_OK_TEXT.to_html(false)
	var focus_hex: String = UITheme.COL_FOCUS_LIGHT.to_html(false)
	if not unlocked:
		var t_id: String = str(def.get("tech_node_id", def.get("tech_node", "")))
		var t_node: Dictionary = world.tech_nodes_by_id.get(t_id, {}) as Dictionary
		var t_name: String = str(t_node.get("name_vi", t_id))
		_tooltip_cost.text = "[color=#%s]Chưa mở khóa — Cần nhánh: %s[/color]" % [err_hex, t_name]
	elif not bool(def.get("buildable", true)):
		_tooltip_cost.text = "[color=#%s]Có sẵn đầu màn (Click để về Tâm)[/color]" % focus_hex
	else:
		var cost: Dictionary = def.get("cost", {}) as Dictionary
		var parts: PackedStringArray = []
		var inv: Dictionary = world.get_core_inventory()
		for rid_var: Variant in cost.keys():
			var rid: String = str(rid_var)
			var need: int = int(cost[rid_var])
			var have: int = int(inv.get(rid, 0))
			var r_name: String = str((world.resources_by_id.get(rid, {}) as Dictionary).get("name_vi", rid))
			var hex: String = ok_hex if have >= need else err_hex
			parts.append("[color=#%s]%s: %d/%d[/color]" % [hex, r_name, have, need])
		_tooltip_cost.text = "Chi phí: " + (", ".join(parts) if not parts.is_empty() else "Miễn phí")

	_tooltip_notes.text = str(def.get("notes", ""))
	var vp_now: Vector2 = _get_vp_size()
	var init_w: float = minf(360.0, maxf(240.0, vp_now.x - 16.0))
	_tooltip_panel.custom_minimum_size = Vector2(init_w, 0.0)
	_tooltip_panel.size = Vector2(init_w, 120.0)
	_tooltip_panel.visible = true
	_clamp_tooltip_to_viewport()
	call_deferred("_clamp_tooltip_to_viewport")


func _clamp_tooltip_to_viewport() -> void:
	if _clamping_tooltip or _tooltip_panel == null or not _tooltip_panel.visible:
		return
	_clamping_tooltip = true
	var vp: Vector2 = _get_vp_size()
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = _last_vp_size

	var max_w: float = maxf(240.0, vp.x - 16.0)
	var tip_w: float = minf(360.0, max_w)
	_tooltip_panel.custom_minimum_size = Vector2(tip_w, 0.0)
	_tooltip_panel.size = Vector2(tip_w, maxf(96.0, _tooltip_panel.size.y))
	var min_sz: Vector2 = _tooltip_panel.get_combined_minimum_size()
	tip_w = clampf(maxf(tip_w, min_sz.x), 240.0, max_w)
	var tip_h: float = clampf(maxf(112.0, min_sz.y), 96.0, maxf(96.0, vp.y - 16.0))
	var target_sz := Vector2(tip_w, tip_h)
	if not _tooltip_panel.size.is_equal_approx(target_sz):
		_tooltip_panel.size = target_sz

	var desired_gx: float = _hovered_global_x
	var desired_gy: float = global_position.y - tip_h * _ui_scale - 8.0
	var clamped_gx: float = clampf(desired_gx, 8.0, maxf(8.0, vp.x - tip_w * _ui_scale - 8.0))
	var clamped_gy: float = clampf(desired_gy, 8.0, maxf(8.0, vp.y - tip_h * _ui_scale - 8.0))
	# top_level=true uses global viewport coordinates directly
	_tooltip_panel.position = Vector2(clamped_gx, clamped_gy)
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
	b.add_theme_stylebox_override("normal", UITheme.make_flat_style(UITheme.COL_BG_ELEVATED, border, 1, 5, 1))
	b.add_theme_stylebox_override("hover", UITheme.make_flat_style(UITheme.COL_BG_HOVER, UITheme.COL_FOCUS, 1, 5, 1))
	b.add_theme_stylebox_override("pressed", UITheme.make_flat_style(UITheme.COL_BG_SLOT, UITheme.COL_FOCUS, 2, 5, 1))
	return b


func _scroll_items_by(dx: int) -> void:
	if _items_scroll == null:
		return
	var hsb: HScrollBar = _items_scroll.get_h_scroll_bar()
	var max_scroll: int = maxi(0, int(hsb.max_value - hsb.page)) if hsb != null else 9999
	_items_scroll.scroll_horizontal = clampi(_items_scroll.scroll_horizontal + dx, 0, max_scroll)
	_update_scroll_buttons()


func _on_items_scroll_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_scroll_items_by(-105)
			accept_event()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_scroll_items_by(105)
			accept_event()


func _update_scroll_buttons() -> void:
	if _items_scroll == null or _btn_scroll_left == null or _btn_scroll_right == null:
		return
	var hsb: HScrollBar = _items_scroll.get_h_scroll_bar()
	var can_scroll: bool = (hsb != null and hsb.max_value > hsb.page + 1.0)
	var cur: float = float(_items_scroll.scroll_horizontal)
	var at_start: bool = (not can_scroll) or (cur <= 1.0)
	var at_end: bool = (not can_scroll) or (hsb != null and cur >= hsb.max_value - hsb.page - 1.0)
	_btn_scroll_left.disabled = at_start
	_btn_scroll_left.modulate.a = 0.40 if at_start else 1.0
	_btn_scroll_right.disabled = at_end
	_btn_scroll_right.modulate.a = 0.40 if at_end else 1.0


func _parse_natural_id(id_str: String) -> Array:
	var prefix: String = ""
	var num_str: String = ""
	var suffix: String = ""
	var phase: int = 0
	for i: int in range(id_str.length()):
		var ch: String = id_str.substr(i, 1)
		var code: int = ch.unicode_at(0)
		var is_digit: bool = (code >= 48 and code <= 57)
		if phase == 0:
			if is_digit:
				phase = 1
				num_str += ch
			else:
				prefix += ch
		elif phase == 1:
			if is_digit:
				num_str += ch
			else:
				phase = 2
				suffix += ch
		else:
			suffix += ch
	return [prefix, int(num_str) if not num_str.is_empty() else 0, suffix]


func _compare_natural_id(a: String, b: String) -> bool:
	var pa: Array = _parse_natural_id(a)
	var pb: Array = _parse_natural_id(b)
	var pref_a: String = str(pa[0])
	var pref_b: String = str(pb[0])
	if pref_a != pref_b:
		return pref_a < pref_b
	var na: int = int(pa[1])
	var nb: int = int(pb[1])
	if na != nb:
		return na < nb
	var sa: String = str(pa[2])
	var sb: String = str(pb[2])
	if sa != sb:
		return sa < sb
	return a < b
