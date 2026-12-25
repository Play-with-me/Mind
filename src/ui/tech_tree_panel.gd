class_name TechTreePanel
extends PanelContainer

# 26-Node Tech Tree Modal (Combined A+B: Discovery Reveal + Core Spend Unlock)
# Implements DESIGN.md v1.1 §7.5B (HIDDEN / REVEALED / UNLOCKED states).

signal node_unlocked_sfx
signal closed

const COL_BG_PANEL := Color(0.071, 0.094, 0.129, 0.96)
const COL_HIDDEN_BG := Color("#0B0F14")
const COL_REVEALED_BG := Color("#1A2330")
const COL_UNLOCKED_BG := Color("#152420")
const COL_BORDER_MUTED := Color("#2A3647")
const COL_FOCUS := Color("#56CCF2")
const COL_WARN := Color("#F5B73B")
const COL_OK := Color("#2ED573")
const COL_ERR := Color("#FF6B6B")
const COL_TEXT_PRIMARY := Color("#F1F5F9")
const COL_TEXT_SECONDARY := Color("#A8B6C8")
const COL_TEXT_MUTED := Color("#8294AA")

var world: SimWorld = null
var _ui_built: bool = false
var _tiers_box: VBoxContainer = null
var _tex_cache: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_built()


func set_world(p_world: SimWorld) -> void:
	world = p_world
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
	refresh()
	visible = true


func close_panel() -> void:
	visible = false
	closed.emit()


func _ensure_built() -> void:
	if _ui_built:
		return
	_ui_built = true
	visible = false

	set_anchors_preset(Control.PRESET_CENTER)
	custom_minimum_size = Vector2(960, 560)
	offset_left = -480
	offset_right = 480
	offset_top = -280
	offset_bottom = 280
	add_theme_stylebox_override("panel", _make_sb(COL_BG_PANEL, COL_FOCUS, 2))

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	root_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(root_vb)

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	root_vb.add_child(hdr)

	var title := Label.new()
	title.text = "Cây Công Nghệ (Khám phá tài nguyên → Tiêu kho Core để mở khóa)"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", COL_TEXT_PRIMARY)
	hdr.add_child(title)

	var btn_close := Button.new()
	btn_close.text = "Đóng [Esc / T]"
	btn_close.focus_mode = Control.FOCUS_NONE
	btn_close.add_theme_font_size_override("font_size", 12)
	btn_close.add_theme_stylebox_override("normal", _make_sb(COL_REVEALED_BG, COL_BORDER_MUTED, 1))
	btn_close.pressed.connect(close_panel)
	hdr.add_child(btn_close)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vb.add_child(scroll)

	_tiers_box = VBoxContainer.new()
	_tiers_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tiers_box.add_theme_constant_override("separation", 14)
	scroll.add_child(_tiers_box)


func refresh() -> void:
	if not _ui_built or _tiers_box == null:
		return
	for c: Node in _tiers_box.get_children():
		c.queue_free()
	if world == null:
		return

	var by_tier: Dictionary = { 0: [], 1: [], 2: [], 3: [] }
	for tid_var: Variant in world.tech_nodes_by_id.keys():
		var node: Dictionary = world.tech_nodes_by_id[tid_var] as Dictionary
		var tier: int = clampi(int(node.get("tier", 0)), 0, 3)
		(by_tier[tier] as Array).append(node)

	var tier_names: Dictionary = {
		0: "Tầng 0 · Sinh tồn Khởi đầu",
		1: "Tầng 1 · Công nghiệp & Phòng thủ Cơ bản",
		2: "Tầng 2 · Hóa dầu, Điện tử & Robot Chiến đấu",
		3: "Tầng 3 · Công nghệ Cao & Diệt Boss",
	}

	for tier: int in range(4):
		var nodes_list: Array = by_tier[tier] as Array
		if nodes_list.is_empty():
			continue

		var tier_lbl := Label.new()
		tier_lbl.text = str(tier_names[tier])
		tier_lbl.add_theme_font_size_override("font_size", 14)
		tier_lbl.add_theme_color_override("font_color", COL_FOCUS)
		_tiers_box.add_child(tier_lbl)

		var grid := GridContainer.new()
		grid.columns = 3
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 10)
		_tiers_box.add_child(grid)

		for n_var: Variant in nodes_list:
			var node: Dictionary = n_var as Dictionary
			grid.add_child(_build_node_card(node))


func _build_node_card(node: Dictionary) -> PanelContainer:
	var tid: String = str(node.get("node_id", node.get("id", "")))
	var is_unlocked: bool = world.unlocked_techs.has(tid)
	var is_revealed: bool = world.revealed_techs.has(tid) or is_unlocked
	var reqs: Array = node.get("requires", []) as Array
	var reqs_met: bool = true
	for r_var: Variant in reqs:
		if not world.unlocked_techs.has(str(r_var)):
			reqs_met = false
			break

	var cost: Dictionary = node.get("cost", {}) as Dictionary
	var inv: Dictionary = world.get_core_inventory()
	var affordable: bool = true
	for rid_var: Variant in cost.keys():
		if int(inv.get(str(rid_var), 0)) < int(cost[rid_var]):
			affordable = false
			break

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(290, 118)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	if is_unlocked:
		card.add_theme_stylebox_override("panel", _make_sb(COL_UNLOCKED_BG, COL_OK, 2))
	elif is_revealed:
		var b_col: Color = COL_FOCUS if (reqs_met and affordable) else COL_WARN
		card.add_theme_stylebox_override("panel", _make_sb(COL_REVEALED_BG, b_col, 2 if (reqs_met and affordable) else 1))
	else:
		card.add_theme_stylebox_override("panel", _make_sb(COL_HIDDEN_BG, COL_BORDER_MUTED, 1))

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	card.add_child(vb)

	var top_hb := HBoxContainer.new()
	top_hb.add_theme_constant_override("separation", 8)
	vb.add_child(top_hb)

	var unlocks: Array = node.get("unlocks_buildings", []) as Array
	var icon_bid: String = str(unlocks[0]) if not unlocks.is_empty() else "C1"
	var icon_rect := TextureRect.new()
	icon_rect.custom_minimum_size = Vector2(28, 28)
	icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon_rect.texture = _get_building_icon(icon_bid)
	icon_rect.modulate = Color(1, 1, 1, 1) if is_revealed else Color(0.3, 0.35, 0.45, 0.25)
	top_hb.add_child(icon_rect)

	var title_lbl := Label.new()
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.add_theme_font_size_override("font_size", 13)
	if is_unlocked:
		title_lbl.text = "%s  ✓" % str(node.get("name_vi", tid))
		title_lbl.add_theme_color_override("font_color", COL_OK)
	elif is_revealed:
		title_lbl.text = str(node.get("name_vi", tid))
		title_lbl.add_theme_color_override("font_color", COL_TEXT_PRIMARY)
	else:
		title_lbl.text = "??? (Nhánh chưa hé lộ)"
		title_lbl.add_theme_color_override("font_color", COL_TEXT_MUTED)
	top_hb.add_child(title_lbl)

	if not is_revealed:
		var hint_lbl := Label.new()
		hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint_lbl.add_theme_font_size_override("font_size", 11)
		hint_lbl.add_theme_color_override("font_color", COL_TEXT_MUTED)
		var trig: Array = node.get("reveal_resources", []) as Array
		var trig_names: PackedStringArray = []
		for tr_var: Variant in trig:
			var r_def: Dictionary = world.resources_by_id.get(str(tr_var), {}) as Dictionary
			trig_names.append(str(r_def.get("name_vi", str(tr_var))))
		hint_lbl.text = "Chưa khám phá tài nguyên yêu cầu" + (" (%s)" % ", ".join(trig_names) if not trig_names.is_empty() else "")
		vb.add_child(hint_lbl)
		return card

	# Unlocks list
	var unl_lbl := Label.new()
	unl_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	unl_lbl.add_theme_font_size_override("font_size", 11)
	unl_lbl.add_theme_color_override("font_color", COL_TEXT_SECONDARY)
	unl_lbl.text = "Mở: " + ", ".join(PackedStringArray(unlocks))
	vb.add_child(unl_lbl)

	if is_unlocked:
		return card

	# Cost breakdown (green/red) + 1-click Unlock button
	var cost_rtl := RichTextLabel.new()
	cost_rtl.bbcode_enabled = true
	cost_rtl.fit_content = true
	cost_rtl.scroll_active = false
	cost_rtl.add_theme_font_size_override("normal_font_size", 11)
	var parts: PackedStringArray = []
	for rid_var: Variant in cost.keys():
		var rid: String = str(rid_var)
		var need: int = int(cost[rid_var])
		var have: int = int(inv.get(rid, 0))
		var r_name: String = str((world.resources_by_id.get(rid, {}) as Dictionary).get("name_vi", rid))
		var hex: String = "#2ED573" if have >= need else "#FF6B6B"
		parts.append("[color=%s]%s %d/%d[/color]" % [hex, r_name, have, need])
	cost_rtl.text = ", ".join(parts) if not parts.is_empty() else "[color=#2ED573]Miễn phí[/color]"
	vb.add_child(cost_rtl)

	var btn := Button.new()
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 11)
	if not reqs_met:
		btn.text = "Cần mở nhánh trước"
		btn.disabled = true
	elif not affordable:
		btn.text = "Chưa đủ tài nguyên Core"
		btn.disabled = true
	else:
		btn.text = "Mở khóa ngay"
		btn.add_theme_stylebox_override("normal", _make_sb(Color("#1A332A"), COL_OK, 1))
		btn.pressed.connect(func() -> void:
			if world.unlock_tech_node(tid):
				node_unlocked_sfx.emit()
				refresh()
		)
	vb.add_child(btn)
	return card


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


func _on_tech_update(_tid: String) -> void:
	if visible:
		refresh()


func _on_core_update(_rid: String, _amt: int, _cap: int) -> void:
	if visible:
		refresh()


func _make_sb(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb
