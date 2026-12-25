class_name BuildingInspector
extends PanelContainer

# Contextual Right-Side Building Inspector
# Supports 1-click Recipe Lock, V5/V7/D4 Mode Switching, R1/R3/R4 Unit Selection,
# M8/D6/K2 Output Gauges, R2 Set Rally Point, Warnings, and 70% Refund Deconstruct.

signal closed
signal set_rally_requested(r2_entity_id: int)
signal mode_or_recipe_changed

const COL_BG_PANEL := Color(0.071, 0.094, 0.129, 0.94)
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

const WARNING_LABELS: Dictionary = {
	"NO_POWER": "⚡ Thiếu điện (Kiểm tra cột điện D2 / công suất)",
	"NO_WATER": "💧 Thiếu Nước / Làm mát",
	"NO_FUEL": "🔥 Thiếu nhiên liệu đốt (Gỗ/Than/Xăng)",
	"OUTPUT_FULL": "📦 Đầu ra đầy — tắc băng chuyền / ống",
	"OVERHEAT": "🌡 QUÁ NHIỆT KHẨN CẤP (Sắp phát nổ!)",
	"ACID_DAMAGE": "☣ Axit ăn mòn ống V8a — nâng lên V8b/V13",
}

const FACTORY_UNITS: Dictionary = {
	"R1": ["drone_miner", "drone_builder"],
	"R3": ["bot_gunner", "bot_vanguard"],
	"R4": ["drone_fighter", "drone_cargo"],
}

var world: SimWorld = null
var inspected_eid: int = -1

var _ui_built: bool = false
var _title_lbl: Label = null
var _meta_lbl: Label = null
var _hp_bar: ProgressBar = null
var _hp_lbl: Label = null
var _warnings_box: VBoxContainer = null
var _live_stats_lbl: Label = null
var _gauges_box: VBoxContainer = null
var _controls_box: VBoxContainer = null
var _btn_deconstruct: Button = null
var _refresh_acc: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_built()


func set_world(p_world: SimWorld) -> void:
	world = p_world
	_ensure_built()


func inspect_entity(eid: int) -> void:
	_ensure_built()
	if world == null or eid == -1 or not world.entities.has(eid):
		close_inspector()
		return
	inspected_eid = eid
	visible = true
	_rebuild_static_controls()
	_refresh_live_stats()


func close_inspector() -> void:
	inspected_eid = -1
	visible = false
	closed.emit()


func _process(delta: float) -> void:
	if not visible or world == null or inspected_eid == -1:
		return
	if not world.entities.has(inspected_eid):
		close_inspector()
		return
	_refresh_acc += delta
	if _refresh_acc >= 0.2:
		_refresh_acc = 0.0
		_refresh_live_stats()


func _ensure_built() -> void:
	if _ui_built:
		return
	_ui_built = true
	visible = false

	set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	offset_left = -336
	offset_right = -12
	offset_top = 56
	offset_bottom = -134
	custom_minimum_size = Vector2(324, 240)
	add_theme_stylebox_override("panel", _make_sb(COL_BG_PANEL, COL_FOCUS, 1))

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 8)
	root_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(root_vb)

	# Header
	var hdr := HBoxContainer.new()
	root_vb.add_child(hdr)
	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_lbl.add_theme_font_size_override("font_size", 14)
	_title_lbl.add_theme_color_override("font_color", COL_TEXT_PRIMARY)
	hdr.add_child(_title_lbl)

	var btn_x := _make_btn("✕", COL_BG_ELEVATED, COL_BORDER)
	btn_x.pressed.connect(close_inspector)
	hdr.add_child(btn_x)

	_meta_lbl = Label.new()
	_meta_lbl.add_theme_font_size_override("font_size", 11)
	_meta_lbl.add_theme_color_override("font_color", COL_TEXT_MUTED)
	root_vb.add_child(_meta_lbl)

	# HP bar
	var hp_hb := HBoxContainer.new()
	hp_hb.add_theme_constant_override("separation", 6)
	root_vb.add_child(hp_hb)
	_hp_bar = ProgressBar.new()
	_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hp_bar.custom_minimum_size = Vector2(0, 14)
	_hp_bar.show_percentage = false
	hp_hb.add_child(_hp_bar)
	_hp_lbl = Label.new()
	_hp_lbl.add_theme_font_size_override("font_size", 11)
	_hp_lbl.add_theme_color_override("font_color", COL_TEXT_PRIMARY)
	hp_hb.add_child(_hp_lbl)

	# Scrollable body
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vb.add_child(scroll)

	var body_vb := VBoxContainer.new()
	body_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_vb.add_theme_constant_override("separation", 8)
	scroll.add_child(body_vb)

	_warnings_box = VBoxContainer.new()
	_warnings_box.add_theme_constant_override("separation", 3)
	body_vb.add_child(_warnings_box)

	_live_stats_lbl = Label.new()
	_live_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_live_stats_lbl.add_theme_font_size_override("font_size", 12)
	_live_stats_lbl.add_theme_color_override("font_color", COL_TEXT_SECONDARY)
	body_vb.add_child(_live_stats_lbl)

	_gauges_box = VBoxContainer.new()
	_gauges_box.add_theme_constant_override("separation", 4)
	body_vb.add_child(_gauges_box)

	_controls_box = VBoxContainer.new()
	_controls_box.add_theme_constant_override("separation", 6)
	body_vb.add_child(_controls_box)

	# Pinned Bottom Action Bar (Anti-Overflow)
	_btn_deconstruct = _make_btn("Phá công trình (Hoàn 70%)", Color("#2B171B"), COL_ERR)
	_btn_deconstruct.pressed.connect(func() -> void:
		if world != null and inspected_eid != -1 and world.entities.has(inspected_eid):
			var ent: Dictionary = world.get_entity(inspected_eid)
			var org: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
			var lyr: int = int(ent.get("layer", 1))
			if world.queue_deconstruct(org, lyr):
				close_inspector()
	)
	root_vb.add_child(_btn_deconstruct)


func _rebuild_static_controls() -> void:
	for c: Node in _controls_box.get_children():
		c.queue_free()
	if world == null or not world.entities.has(inspected_eid):
		return

	var ent: Dictionary = world.get_entity(inspected_eid)
	var bid: String = str(ent.get("building_id", ""))
	var def: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary

	_title_lbl.text = "%s [%s]" % [str(def.get("name_vi", bid)), bid]
	var tier: int = int(def.get("tier", 0))
	var sz: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
	var lyr: int = int(ent.get("layer", 1))
	var lyr_s: String = "L0 Ngầm" if lyr == 0 else ("L2 Trên không" if lyr == 2 else "L1 Mặt đất")
	_meta_lbl.text = "Tầng T%d · %dx%d · %s · ID #%d" % [tier, sz.x, sz.y, lyr_s, inspected_eid]

	_btn_deconstruct.visible = (inspected_eid != world.core_entity_id)

	# 1. Multi-recipe lock selector (M1, M2, M3, M5, M9, K5, etc.)
	var recipes: Array[Dictionary] = world.get_recipes_for_building(bid)
	if recipes.size() > 1 or bool(def.get("supports_recipe_lock", false)):
		var r_hdr := Label.new()
		r_hdr.text = "Chọn & Khóa Công thức:"
		r_hdr.add_theme_font_size_override("font_size", 12)
		r_hdr.add_theme_color_override("font_color", COL_FOCUS)
		_controls_box.add_child(r_hdr)

		var cur_rec: String = str(ent.get("recipe_id", ""))
		for rec: Dictionary in recipes:
			var rid: String = str(rec.get("recipe_id", rec.get("id", "")))
			var btn := _make_btn(_format_recipe_text(rec), COL_BG_ELEVATED, COL_OK if rid == cur_rec else COL_BORDER)
			btn.add_theme_stylebox_override("normal", _make_sb(COL_BG_ELEVATED, COL_OK if rid == cur_rec else COL_BORDER, 2 if rid == cur_rec else 1))
			btn.pressed.connect(func() -> void:
				if world.set_building_recipe(inspected_eid, rid):
					mode_or_recipe_changed.emit()
					_rebuild_static_controls()
			)
			_controls_box.add_child(btn)

	# 2. V5 Mode Selector (split / overflow / filter)
	if bid == "V5":
		var v5_hdr := Label.new()
		v5_hdr.text = "Chế độ Bộ Chia / Lọc (V5):"
		v5_hdr.add_theme_font_size_override("font_size", 12)
		v5_hdr.add_theme_color_override("font_color", COL_FOCUS)
		_controls_box.add_child(v5_hdr)

		var cur_mode: String = str(ent.get("mode", "split"))
		if cur_mode.is_empty():
			cur_mode = "split"
		var cur_filter: String = str(ent.get("filter_resource_id", ""))
		var mode_hb := HBoxContainer.new()
		mode_hb.add_theme_constant_override("separation", 4)
		_controls_box.add_child(mode_hb)
		for m_info: Dictionary in [
			{ "id": "split", "label": "Chia đều" },
			{ "id": "overflow", "label": "Xả tràn" },
			{ "id": "filter", "label": "Lọc 1 món" },
		]:
			var mid: String = str(m_info["id"])
			var mb := _make_btn(str(m_info["label"]), COL_BG_ELEVATED, COL_OK if cur_mode == mid else COL_BORDER)
			mb.add_theme_stylebox_override("normal", _make_sb(COL_BG_ELEVATED, COL_OK if cur_mode == mid else COL_BORDER, 2 if cur_mode == mid else 1))
			mb.pressed.connect(func() -> void:
				world.set_building_mode(inspected_eid, mid, str(ent.get("filter_resource_id", "")))
				mode_or_recipe_changed.emit()
				_rebuild_static_controls()
			)
			mode_hb.add_child(mb)

		if cur_mode == "filter":
			_add_resource_picker("Lọc món:", cur_filter, func(res_id: String) -> void:
				world.set_building_mode(inspected_eid, "filter", res_id)
				mode_or_recipe_changed.emit()
			)

	# 3. V7 Selective Unloader resource picker
	if bid == "V7":
		var cur_f: String = str(ent.get("filter_resource_id", ""))
		_add_resource_picker("Rút tài nguyên từ Core/Kho:", cur_f, func(res_id: String) -> void:
			world.set_building_mode(inspected_eid, "unloader", res_id)
			mode_or_recipe_changed.emit()
		)

	# 4. D4 Switch & Diode 1-way
	if bid == "D4":
		var d_hdr := Label.new()
		d_hdr.text = "Chế độ Cầu dao / Diode (D4):"
		d_hdr.add_theme_font_size_override("font_size", 12)
		d_hdr.add_theme_color_override("font_color", COL_FOCUS)
		_controls_box.add_child(d_hdr)
		var cur_d: String = str(ent.get("mode", "diode"))
		for d_info: Dictionary in [
			{ "id": "diode", "label": "Diode 1 chiều" },
			{ "id": "switch_on", "label": "Công tắc: BẬT" },
			{ "id": "switch_off", "label": "Công tắc: TẮT" },
		]:
			var did: String = str(d_info["id"])
			var db := _make_btn(str(d_info["label"]), COL_BG_ELEVATED, COL_OK if cur_d == did else COL_BORDER)
			db.add_theme_stylebox_override("normal", _make_sb(COL_BG_ELEVATED, COL_OK if cur_d == did else COL_BORDER, 2 if cur_d == did else 1))
			db.pressed.connect(func() -> void:
				world.set_building_mode(inspected_eid, did)
				mode_or_recipe_changed.emit()
				_rebuild_static_controls()
			)
			_controls_box.add_child(db)

	# 5. R1 / R3 / R4 Robot Production Selector
	if FACTORY_UNITS.has(bid):
		var f_hdr := Label.new()
		f_hdr.text = "Chọn Loại Robot Sản xuất:"
		f_hdr.add_theme_font_size_override("font_size", 12)
		f_hdr.add_theme_color_override("font_color", COL_FOCUS)
		_controls_box.add_child(f_hdr)
		var cur_u: String = str(ent.get("recipe_id", ""))
		var allowed: Array = FACTORY_UNITS[bid] as Array
		for uid_var: Variant in allowed:
			var uid: String = str(uid_var)
			var u_label: String = uid
			if world.combat_system != null:
				var rdefs: Variant = (world.combat_system as Object).get("robot_definitions")
				if rdefs is Dictionary and (rdefs as Dictionary).has(uid):
					u_label = str(((rdefs as Dictionary)[uid] as Dictionary).get("name_vi", uid))
			var ub := _make_btn(u_label, COL_BG_ELEVATED, COL_OK if cur_u == uid else COL_BORDER)
			ub.add_theme_stylebox_override("normal", _make_sb(COL_BG_ELEVATED, COL_OK if cur_u == uid else COL_BORDER, 2 if cur_u == uid else 1))
			ub.pressed.connect(func() -> void:
				ent["recipe_id"] = uid
				mode_or_recipe_changed.emit()
				_rebuild_static_controls()
			)
			_controls_box.add_child(ub)

	# 6. R2 Set Rally Point
	if bid == "R2":
		var r2_btn := _make_btn("Đặt Điểm Tập kết (Click trên bản đồ)", COL_BG_ELEVATED, COL_OK)
		r2_btn.pressed.connect(func() -> void: set_rally_requested.emit(inspected_eid))
		_controls_box.add_child(r2_btn)


func _add_resource_picker(label_txt: String, current_res: String, on_selected: Callable) -> void:
	var lbl := Label.new()
	lbl.text = label_txt
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", COL_TEXT_SECONDARY)
	_controls_box.add_child(lbl)

	var opt := OptionButton.new()
	opt.focus_mode = Control.FOCUS_NONE
	opt.add_theme_font_size_override("font_size", 11)
	opt.add_item("-- Chọn tài nguyên --", 0)
	var keys: Array = world.resources_by_id.keys()
	keys.sort()
	var idx: int = 1
	var sel_idx: int = 0
	for k_var: Variant in keys:
		var rid: String = str(k_var)
		var r_def: Dictionary = world.resources_by_id[rid] as Dictionary
		if str(r_def.get("state", "solid")) != "solid":
			continue
		opt.add_item("%s (%s)" % [str(r_def.get("name_vi", rid)), rid], idx)
		opt.set_item_metadata(idx, rid)
		if rid == current_res:
			sel_idx = idx
		idx += 1
	opt.selected = sel_idx
	opt.item_selected.connect(func(i: int) -> void:
		var chosen: String = str(opt.get_item_metadata(i)) if i > 0 else ""
		on_selected.call(chosen)
	)
	_controls_box.add_child(opt)


func _refresh_live_stats() -> void:
	if world == null or not world.entities.has(inspected_eid):
		return
	var ent: Dictionary = world.get_entity(inspected_eid)
	var bid: String = str(ent.get("building_id", ""))
	var hp: float = float(ent.get("hp", 0.0))
	var max_hp: float = maxf(1.0, float(ent.get("max_hp", 100.0)))
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp
	_hp_lbl.text = "%d / %d HP" % [int(round(hp)), int(round(max_hp))]

	# Warnings
	for c: Node in _warnings_box.get_children():
		c.queue_free()
	var warnings: Array[String] = world.get_building_warnings(inspected_eid)
	for w_code: String in warnings:
		var w_lbl := Label.new()
		w_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		w_lbl.text = str(WARNING_LABELS.get(w_code, w_code))
		w_lbl.add_theme_font_size_override("font_size", 11)
		w_lbl.add_theme_color_override("font_color", COL_ERR if w_code != "OUTPUT_FULL" else COL_WARN)
		_warnings_box.add_child(w_lbl)

	# Live text stats
	var lines: PackedStringArray = []
	var snap: Dictionary = world.get_entity_status_snapshot(inspected_eid) if world.has_method("get_entity_status_snapshot") else {}
	var p_eff: float = float(snap.get("power_efficiency", ent.get("power_efficiency", 0.0)))
	var def: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary
	if bool(def.get("requires_power", false)) or float(def.get("power_kw", 0.0)) != 0.0:
		lines.append("Hiệu suất điện: %d%%" % int(round(p_eff * 100.0)))

	var in_buf: Dictionary = ent.get("input_buffer", {}) as Dictionary
	if not in_buf.is_empty():
		lines.append("Kho vào: " + _format_buf(in_buf))
	var out_buf: Dictionary = ent.get("output_buffer", {}) as Dictionary
	if not out_buf.is_empty():
		lines.append("Kho ra: " + _format_buf(out_buf))
	var stor: Dictionary = ent.get("storage", {}) as Dictionary
	if not stor.is_empty():
		lines.append("Lưu trữ: " + _format_buf(stor))

	var prog: float = float(snap.get("progress", 0.0))
	if prog > 0.0:
		lines.append("Tiến độ chu kỳ: %d%%" % int(round(prog * 100.0)))

	_live_stats_lbl.text = "\n".join(lines) if not lines.is_empty() else "Trạng thái: Bình thường"

	# M8 / D6 / K2 Output Gauges
	for c: Node in _gauges_box.get_children():
		c.queue_free()
	var ratios: Array = snap.get("output_fill_ratios", []) as Array
	if bid in ["M8", "D6", "K2"] and not ratios.is_empty():
		var g_lbl := Label.new()
		g_lbl.text = "Vạch mức đầu ra:"
		g_lbl.add_theme_font_size_override("font_size", 11)
		g_lbl.add_theme_color_override("font_color", COL_TEXT_PRIMARY)
		_gauges_box.add_child(g_lbl)
		for i: int in range(ratios.size()):
			var r_val: float = clampf(float(ratios[i]), 0.0, 1.0)
			var pb := ProgressBar.new()
			pb.max_value = 100.0
			pb.value = r_val * 100.0
			pb.custom_minimum_size = Vector2(0, 12)
			_gauges_box.add_child(pb)


func _format_buf(buf: Dictionary) -> String:
	var parts: PackedStringArray = []
	for k_var: Variant in buf.keys():
		var rid: String = str(k_var)
		var v: float = float(buf[k_var])
		if v <= 0.001:
			continue
		var r_name: String = str((world.resources_by_id.get(rid, {}) as Dictionary).get("name_vi", rid))
		parts.append("%s %.1f" % [r_name, v])
	return ", ".join(parts)


func _format_recipe_text(rec: Dictionary) -> String:
	var ins: PackedStringArray = []
	for iv: Variant in (rec.get("inputs", []) as Array):
		var d: Dictionary = iv as Dictionary
		var rn: String = str((world.resources_by_id.get(str(d.get("resource_id", "")), {}) as Dictionary).get("name_vi", str(d.get("resource_id", ""))))
		ins.append("%d %s" % [int(d.get("amount", 1)), rn])
	var outs: PackedStringArray = []
	for ov: Variant in (rec.get("outputs", []) as Array):
		var d: Dictionary = ov as Dictionary
		var rn: String = str((world.resources_by_id.get(str(d.get("resource_id", "")), {}) as Dictionary).get("name_vi", str(d.get("resource_id", ""))))
		outs.append("%d %s" % [int(d.get("amount", 1)), rn])
	return "%s → %s" % ["+".join(ins), "+".join(outs)]


func _make_sb(bg: Color, border: Color, bw: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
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
