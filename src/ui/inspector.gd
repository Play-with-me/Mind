class_name BuildingInspector
extends PanelContainer

# Contextual Right-Side Building Inspector (UI v6.0 — Nordic Slate & Copper)
# Flat S0 inner sections (no 4-layer border soup), highlighted active recipe/mode (✓ + patina #192D2B),
# cycle craft ProgressBar, crisp tag warnings, danger deconstruct CTA, WCAG AA text colors.

signal closed
signal set_rally_requested(r2_entity_id: int)
signal mode_or_recipe_changed
signal transfer_feedback(message: String, color: Color)

const WARNING_LABELS: Dictionary = {
	"NO_POWER": "[ĐIỆN] Thiếu điện (Kiểm tra cột điện D2 / công suất)",
	"NO_WATER": "[NƯỚC] Thiếu Nước / Làm mát",
	"NO_COOLANT": "[LÀM MÁT] Thiếu Chất làm mát (Coolant)",
	"NO_FUEL": "[NHIỆT] Thiếu nhiên liệu đốt (Gỗ/Than/Xăng)",
	"NO_BELT_INPUT": "[ĐẦU VÀO] Thiếu băng chuyền / nguồn nguyên liệu đầu vào",
	"NO_INPUT": "[ĐẦU VÀO] Thiếu nguyên liệu đầu vào",
	"OUTPUT_FULL": "[ĐẦY] Đầu ra đầy — tắc băng chuyền / ống",
	"OVERHEAT": "[QUÁ NHIỆT] KHẨN CẤP (Sắp phát nổ!)",
	"ACID_DAMAGE": "[AXIT] Ăn mòn ống V8a — nâng lên V8b/V13",
	"INVALID_TERRAIN_WATER": "[ĐỊA HÌNH] Không thể đặt trên mặt Nước",
	"INVALID_TERRAIN_LAVA": "[ĐỊA HÌNH] Không thể đặt trên Dung nham",
	"INVALID_TERRAIN_ROCK": "[ĐỊA HÌNH] Không thể đặt trên vách núi đá",
}

const FACTORY_UNITS: Dictionary = {
	"R1": ["drone_miner", "drone_builder"],
	"R3": ["bot_gunner", "bot_vanguard"],
	"R4": ["drone_fighter", "drone_cargo"],
	"R7": ["ship_patrol", "ship_destroyer"],
}

const CANDIDATE_AMMO_IDS: Array[String] = [
	"stone", "iron_ingot", "steel", "glass", "lead_ingot", "gunpowder", "explosive", "heavy_ammo", "uranium_ammo"
]

var world: SimWorld = null
var inspected_eid: int = -1

var _ui_built: bool = false
var _title_lbl: Label = null
var _meta_lbl: Label = null
var _deposit_info_lbl: Label = null
var _hp_bar: ProgressBar = null
var _hp_lbl: Label = null
var _scroll: ScrollContainer = null
var _warnings_box: VBoxContainer = null
var _live_stats_lbl: Label = null
var _craft_bar: ProgressBar = null
var _buffers_box: VBoxContainer = null
var _gauges_box: VBoxContainer = null
var _transfer_box: VBoxContainer = null
var _transfer_out_box: VBoxContainer = null
var _transfer_feedback_lbl: Label = null
var _core_count_labels: Dictionary = {} # rid -> Label
var _storage_picker: OptionButton = null
var _controls_box: VBoxContainer = null
var _root_vb: VBoxContainer = null
var _body_vb: VBoxContainer = null
var _scroll_hint_lbl: Label = null
var _btn_deconstruct: Button = null

var _refresh_acc: float = 0.0
var _last_buf_sig: String = ""
var _last_out_sig: String = ""
var _last_warn_sig: String = ""
var _clamped_top_px: float = 200.0
var _max_bottom_px: float = 586.0
var _panel_w_px: float = 352.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	UITheme.apply_theme(self)
	_ensure_built()
	update_layout_for_viewport(_get_vp_size(), 260.0, 134.0)


func set_world(p_world: SimWorld) -> void:
	if world != null and world != p_world:
		if world.core_inventory_changed.is_connected(_on_core_inventory_changed):
			world.core_inventory_changed.disconnect(_on_core_inventory_changed)
	world = p_world
	_ensure_built()
	if world != null and not world.core_inventory_changed.is_connected(_on_core_inventory_changed):
		world.core_inventory_changed.connect(_on_core_inventory_changed)


func inspect_entity(eid: int) -> void:
	_ensure_built()
	if world == null or eid == -1 or not world.entities.has(eid):
		close_inspector()
		return
	inspected_eid = eid
	_last_buf_sig = ""
	_last_out_sig = ""
	_last_warn_sig = ""
	if _transfer_feedback_lbl != null:
		_transfer_feedback_lbl.visible = false
	visible = true
	_rebuild_static_controls()
	_refresh_live_stats()
	_fit_height_to_content()
	call_deferred("_fit_height_to_content")


func close_inspector() -> void:
	inspected_eid = -1
	visible = false
	closed.emit()


func update_layout_for_viewport(vp_size: Vector2, top_offset: float, bottom_offset: float) -> void:
	_ensure_built()
	var vp: Vector2 = vp_size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(1920.0, 1080.0)
	var panel_w: float = clampf(352.0 if vp.x >= 1400.0 else 328.0, 290.0, maxf(290.0, vp.x * 0.30))
	var max_top: float = maxf(52.0, vp.y - bottom_offset - 130.0)
	var clamped_top: float = clampf(top_offset, 52.0, max_top)
	var max_bottom: float = maxf(clamped_top + 120.0, vp.y - bottom_offset)

	_panel_w_px = panel_w
	_clamped_top_px = clamped_top
	_max_bottom_px = max_bottom

	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 0.0
	anchor_bottom = 0.0
	offset_right = -12.0
	offset_left = -12.0 - panel_w
	offset_top = clamped_top
	offset_bottom = max_bottom
	custom_minimum_size = Vector2(panel_w, 0.0)
	var is_compact_h: bool = (vp.y < 680.0)
	if _root_vb != null:
		_root_vb.add_theme_constant_override("separation", 4 if is_compact_h else 6)
	if _body_vb != null:
		_body_vb.add_theme_constant_override("separation", 5 if is_compact_h else 8)
	_fit_height_to_content()
	call_deferred("_fit_height_to_content")
	call_deferred("_update_scroll_hint")


func _fit_height_to_content() -> void:
	if not _ui_built or _root_vb == null or _body_vb == null:
		return
	var max_avail_h: float = maxf(120.0, _max_bottom_px - _clamped_top_px)
	if not visible:
		offset_top = _clamped_top_px
		offset_bottom = _clamped_top_px + minf(220.0, max_avail_h)
		return

	# Lock wrapped label widths to the true panel inner width so min-height matches rendered lines
	var inner_w: float = maxf(200.0, _panel_w_px - 24.0)
	var body_wrap_w: float = maxf(180.0, inner_w - 10.0)
	if _title_lbl != null:
		_title_lbl.custom_minimum_size.x = maxf(120.0, inner_w - 36.0)
	if _meta_lbl != null:
		_meta_lbl.custom_minimum_size.x = inner_w
	if _deposit_info_lbl != null:
		_deposit_info_lbl.custom_minimum_size.x = inner_w
	if _live_stats_lbl != null:
		_live_stats_lbl.custom_minimum_size.x = body_wrap_w
	if _transfer_feedback_lbl != null:
		_transfer_feedback_lbl.custom_minimum_size.x = body_wrap_w

	# Compute natural height strictly from get_combined_minimum_size().y (NEVER latch stale ctrl.size.y!)
	var sep: float = float(_root_vb.get_theme_constant("separation"))
	var base_chrome_h: float = 0.0
	var base_vis_cnt: int = 0
	for child: Node in _root_vb.get_children():
		if child == _scroll or child == _scroll_hint_lbl:
			continue
		if child is Control:
			var ctrl: Control = child as Control
			if ctrl.visible:
				base_chrome_h += ctrl.get_combined_minimum_size().y
				base_vis_cnt += 1

	var body_h: float = maxf(24.0, _body_vb.get_combined_minimum_size().y)
	# Vertical panel padding (top 9 + bottom 9 + bevel borders 3) + minimal safety slack
	var panel_pad_v: float = 22.0
	var base_sep_h: float = sep * float(maxi(0, base_vis_cnt))
	var desired_h: float = base_chrome_h + base_sep_h + body_h + panel_pad_v
	var needs_scroll: bool = desired_h > (max_avail_h + 2.0)

	if _scroll_hint_lbl != null:
		_scroll_hint_lbl.visible = visible and needs_scroll
		if needs_scroll:
			desired_h += _scroll_hint_lbl.get_combined_minimum_size().y + sep

	var target_h: float = clampf(desired_h, minf(130.0, max_avail_h), max_avail_h)
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 0.0
	anchor_bottom = 0.0
	offset_right = -12.0
	offset_left = -12.0 - _panel_w_px
	offset_top = _clamped_top_px
	offset_bottom = _clamped_top_px + target_h
	custom_minimum_size = Vector2(_panel_w_px, 0.0)
	size = Vector2(_panel_w_px, target_h)
	queue_redraw()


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
		_update_scroll_hint()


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

	add_theme_stylebox_override("panel", UITheme.make_elevated_panel_style(UITheme.COL_BG_PANEL, UITheme.COL_FOCUS, 1, 11, 9, 16))
	UITheme.Fx.attach_panel_sheen(self, 0.08, true, true)

	_root_vb = VBoxContainer.new()
	_root_vb.add_theme_constant_override("separation", 6)
	_root_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_root_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_root_vb.custom_minimum_size = Vector2.ZERO
	add_child(_root_vb)
	var root_vb: VBoxContainer = _root_vb

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 6)
	hdr.custom_minimum_size = Vector2.ZERO
	root_vb.add_child(hdr)

	_title_lbl = Label.new()
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.custom_minimum_size = Vector2.ZERO
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_lbl.add_theme_font_size_override("font_size", 16)
	_title_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_PRIMARY)
	hdr.add_child(_title_lbl)

	var btn_x := _make_btn("✕", UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER)
	btn_x.custom_minimum_size = Vector2(26, 24)
	btn_x.add_theme_stylebox_override("normal", UITheme.make_flat_style(UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER, 1, 0, 0))
	btn_x.pressed.connect(close_inspector)
	hdr.add_child(btn_x)

	_meta_lbl = Label.new()
	_meta_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_meta_lbl.add_theme_font_size_override("font_size", 13)
	_meta_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_MUTED)
	root_vb.add_child(_meta_lbl)

	_deposit_info_lbl = Label.new()
	_deposit_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_deposit_info_lbl.add_theme_font_size_override("font_size", 13)
	_deposit_info_lbl.add_theme_color_override("font_color", UITheme.COL_FOCUS_LIGHT)
	_deposit_info_lbl.visible = false
	root_vb.add_child(_deposit_info_lbl)

	# HP bar
	var hp_hb := HBoxContainer.new()
	hp_hb.add_theme_constant_override("separation", 6)
	root_vb.add_child(hp_hb)
	_hp_bar = ProgressBar.new()
	_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_hp_bar.custom_minimum_size = Vector2(0, 14)
	_hp_bar.show_percentage = false
	_hp_bar.add_theme_stylebox_override("background", UITheme.Fx.make_gloss_bar_bg(UITheme.COL_BORDER, 3))
	_hp_bar.add_theme_stylebox_override("fill", UITheme.Fx.make_gloss_bar_fill(UITheme.COL_OK, 3))
	UITheme.Fx.attach_bar_sheen(_hp_bar)
	hp_hb.add_child(_hp_bar)
	_hp_lbl = Label.new()
	_hp_lbl.add_theme_font_size_override("font_size", 13)
	_hp_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_PRIMARY)
	UITheme.apply_mono_font(_hp_lbl)
	hp_hb.add_child(_hp_lbl)

	# Scrollable body (min_h_0 + min_w_0)
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2.ZERO
	_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_vb.add_child(_scroll)

	_body_vb = VBoxContainer.new()
	_body_vb.custom_minimum_size = Vector2.ZERO
	_body_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_vb.add_theme_constant_override("separation", 8)
	_scroll.add_child(_body_vb)
	var body_vb: VBoxContainer = _body_vb

	_warnings_box = VBoxContainer.new()
	_warnings_box.custom_minimum_size = Vector2.ZERO
	_warnings_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_warnings_box.add_theme_constant_override("separation", 4)
	body_vb.add_child(_warnings_box)

	_live_stats_lbl = Label.new()
	_live_stats_lbl.custom_minimum_size = Vector2.ZERO
	_live_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_live_stats_lbl.add_theme_font_size_override("font_size", 13)
	_live_stats_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_SECONDARY)
	UITheme.apply_mono_font(_live_stats_lbl)
	body_vb.add_child(_live_stats_lbl)

	# Cycle progress bar for crafting/mining buildings
	_craft_bar = ProgressBar.new()
	_craft_bar.custom_minimum_size = Vector2(0, 7)
	_craft_bar.max_value = 100.0
	_craft_bar.value = 0.0
	_craft_bar.show_percentage = false
	_craft_bar.visible = false
	_craft_bar.add_theme_stylebox_override("background", UITheme.Fx.make_gloss_bar_bg(UITheme.COL_BORDER, 2))
	_craft_bar.add_theme_stylebox_override("fill", UITheme.Fx.make_gloss_bar_fill(UITheme.COL_FOCUS_LIGHT, 2))
	UITheme.Fx.attach_bar_sheen(_craft_bar)
	body_vb.add_child(_craft_bar)

	_buffers_box = VBoxContainer.new()
	_buffers_box.custom_minimum_size = Vector2.ZERO
	_buffers_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_buffers_box.add_theme_constant_override("separation", 6)
	body_vb.add_child(_buffers_box)

	_gauges_box = VBoxContainer.new()
	_gauges_box.custom_minimum_size = Vector2.ZERO
	_gauges_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gauges_box.add_theme_constant_override("separation", 4)
	body_vb.add_child(_gauges_box)

	_transfer_box = VBoxContainer.new()
	_transfer_box.custom_minimum_size = Vector2.ZERO
	_transfer_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_transfer_box.add_theme_constant_override("separation", 5)
	body_vb.add_child(_transfer_box)

	_transfer_out_box = VBoxContainer.new()
	_transfer_out_box.custom_minimum_size = Vector2.ZERO
	_transfer_out_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_transfer_out_box.add_theme_constant_override("separation", 4)
	body_vb.add_child(_transfer_out_box)

	_transfer_feedback_lbl = Label.new()
	_transfer_feedback_lbl.custom_minimum_size = Vector2.ZERO
	_transfer_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_transfer_feedback_lbl.add_theme_font_size_override("font_size", 11)
	_transfer_feedback_lbl.visible = false
	body_vb.add_child(_transfer_feedback_lbl)

	_controls_box = VBoxContainer.new()
	_controls_box.custom_minimum_size = Vector2.ZERO
	_controls_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_controls_box.add_theme_constant_override("separation", 6)
	body_vb.add_child(_controls_box)

	_scroll_hint_lbl = Label.new()
	_scroll_hint_lbl.text = "↓ Cuộn xuống để nạp tài nguyên"
	_scroll_hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_scroll_hint_lbl.add_theme_font_size_override("font_size", 11)
	_scroll_hint_lbl.add_theme_color_override("font_color", UITheme.COL_FOCUS_LIGHT)
	_scroll_hint_lbl.visible = false
	root_vb.add_child(_scroll_hint_lbl)

	# Pinned Bottom Danger Action Bar
	_btn_deconstruct = Button.new()
	_btn_deconstruct.text = "Phá công trình (Hoàn 70%)"
	_btn_deconstruct.custom_minimum_size = Vector2(0, 30)
	UITheme.style_danger_button(_btn_deconstruct, 11)
	_btn_deconstruct.pressed.connect(func() -> void:
		if world != null and inspected_eid != -1 and world.entities.has(inspected_eid):
			var ent: Dictionary = world.get_entity(inspected_eid)
			var org: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
			var lyr: int = int(ent.get("layer", 1))
			if world.queue_deconstruct(org, lyr):
				close_inspector()
	)
	root_vb.add_child(_btn_deconstruct)


static func _parse_cost_dict(raw: Variant) -> Dictionary:
	if raw is Dictionary:
		return (raw as Dictionary).duplicate()
	var out: Dictionary = {}
	if raw is Array:
		for item_var: Variant in raw as Array:
			if item_var is Dictionary:
				var item: Dictionary = item_var as Dictionary
				var rid: String = str(item.get("resource_id", item.get("id", "")))
				var amt: int = int(item.get("amount", 0))
				if not rid.is_empty() and amt > 0:
					out[rid] = int(out.get(rid, 0)) + amt
	return out


func _apply_compact_transfer_btn_styles(btn: Button, bg: Color, border: Color) -> void:
	var n_sb := UITheme.make_flat_style(bg, border, 1, 3, 1)
	var h_sb := UITheme.make_flat_style(bg.lightened(0.08), UITheme.COL_FOCUS, 1, 3, 1)
	var p_sb := UITheme.make_flat_style(bg.darkened(0.08), UITheme.COL_FOCUS, 1, 3, 1)
	var d_sb := UITheme.make_flat_style(UITheme.COL_BG_SLOT, UITheme.COL_BORDER, 1, 3, 1)
	for st: String in ["normal", "focus"]:
		btn.add_theme_stylebox_override(st, n_sb)
	btn.add_theme_stylebox_override("hover", h_sb)
	btn.add_theme_stylebox_override("pressed", p_sb)
	btn.add_theme_stylebox_override("disabled", d_sb)


func _update_scroll_hint() -> void:
	if _scroll == null or _scroll_hint_lbl == null or _body_vb == null:
		return
	var body_h: float = _body_vb.get_combined_minimum_size().y
	var scroll_h: float = _scroll.size.y
	if scroll_h < 20.0:
		_scroll_hint_lbl.visible = false
		return
	var vsb: VScrollBar = _scroll.get_v_scroll_bar()
	var needs_scroll: bool = body_h > (scroll_h + 4.0)
	_scroll_hint_lbl.visible = visible and needs_scroll and (vsb == null or vsb.value < vsb.max_value - scroll_h - 4.0)


func _style_selectable_btn(btn: Button, selected: bool, pad_h: int = 8, pad_v: int = 5) -> void:
	if selected:
		btn.add_theme_stylebox_override("normal", UITheme.make_flat_style(Color("#192D2B"), UITheme.COL_OK, 2, pad_h, pad_v))
		btn.add_theme_stylebox_override("hover", UITheme.make_flat_style(Color("#223D3A"), UITheme.COL_OK_TEXT, 2, pad_h, pad_v))
		btn.add_theme_stylebox_override("pressed", UITheme.make_flat_style(Color("#142422"), UITheme.COL_OK_TEXT, 2, pad_h, pad_v))
		btn.add_theme_color_override("font_color", UITheme.COL_OK_TEXT)
	else:
		btn.add_theme_stylebox_override("normal", UITheme.make_flat_style(UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER, 1, pad_h, pad_v))
		btn.add_theme_stylebox_override("hover", UITheme.make_flat_style(UITheme.COL_BG_HOVER, UITheme.COL_FOCUS, 1, pad_h, pad_v))
		btn.add_theme_stylebox_override("pressed", UITheme.make_flat_style(UITheme.COL_BG_SLOT, UITheme.COL_FOCUS, 2, pad_h, pad_v))
		btn.add_theme_color_override("font_color", UITheme.COL_TEXT_PRIMARY)


static func _clear_children(container: Node) -> void:
	if container == null:
		return
	for c: Node in container.get_children():
		container.remove_child(c)
		c.queue_free()


func _rebuild_static_controls() -> void:
	_clear_children(_controls_box)
	_rebuild_transfer_controls()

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

	if _deposit_info_lbl != null:
		_deposit_info_lbl.visible = false
		if bid.begins_with("K") and world.grid != null:
			var org: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
			var found_dep: String = ""
			var dep_tile: Vector2i = org
			for dy: int in range(sz.y):
				for dx: int in range(sz.x):
					var t := org + Vector2i(dx, dy)
					var d_id: String = world.grid.get_deposit(t)
					if not d_id.is_empty():
						found_dep = d_id
						dep_tile = t
						break
				if not found_dep.is_empty():
					break
			if not found_dep.is_empty():
				var d_name: String = str((world.resources_by_id.get(found_dep, {}) as Dictionary).get("name_vi", found_dep))
				var mult: float = world.get_biome_deposit_richness(dep_tile, found_dep)
				_deposit_info_lbl.text = "Mỏ bên dưới: %s · Độ giàu ×%.2f" % [d_name, mult]
				_deposit_info_lbl.visible = true

	_btn_deconstruct.visible = (inspected_eid != world.core_entity_id)

	# 1. Multi-recipe lock selector (M1, M2, M3, M5, M9, K5, etc.)
	var all_recipes: Array[Dictionary] = world.get_recipes_for_building(bid)
	var recipes: Array[Dictionary] = []
	var is_campaign: bool = not world.sandbox_mode
	for rec: Dictionary in all_recipes:
		if not is_campaign or int(rec.get("tier", 0)) <= tier or _all_inputs_discovered(rec):
			recipes.append(rec)
	if recipes.size() > 1 or (bool(def.get("supports_recipe_lock", false)) and not recipes.is_empty()):
		var r_hdr := Label.new()
		r_hdr.text = "Chọn & Khóa Công thức:"
		r_hdr.add_theme_font_size_override("font_size", 12)
		r_hdr.add_theme_color_override("font_color", UITheme.COL_FOCUS_LIGHT)
		_controls_box.add_child(r_hdr)

		var cur_rec: String = str(ent.get("recipe_id", ""))
		for rec: Dictionary in recipes:
			var rid: String = str(rec.get("recipe_id", rec.get("id", "")))
			var is_sel: bool = (rid == cur_rec)
			var label_txt: String = ("✓ " + _format_recipe_text(rec)) if is_sel else _format_recipe_text(rec)
			var btn := _make_btn(label_txt, UITheme.COL_BG_ELEVATED, UITheme.COL_OK if is_sel else UITheme.COL_BORDER)
			_style_selectable_btn(btn, is_sel, 8, 5)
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
		v5_hdr.add_theme_color_override("font_color", UITheme.COL_FOCUS_LIGHT)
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
			var is_m: bool = (cur_mode == mid)
			var m_txt: String = ("✓ " + str(m_info["label"])) if is_m else str(m_info["label"])
			var mb := _make_btn(m_txt, UITheme.COL_BG_ELEVATED, UITheme.COL_OK if is_m else UITheme.COL_BORDER)
			mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_style_selectable_btn(mb, is_m, 6, 4)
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
		d_hdr.add_theme_color_override("font_color", UITheme.COL_FOCUS_LIGHT)
		_controls_box.add_child(d_hdr)
		var cur_d: String = str(ent.get("mode", "diode"))
		for d_info: Dictionary in [
			{ "id": "diode", "label": "Diode 1 chiều" },
			{ "id": "switch_on", "label": "Công tắc: BẬT" },
			{ "id": "switch_off", "label": "Công tắc: TẮT" },
		]:
			var did: String = str(d_info["id"])
			var is_d: bool = (cur_d == did)
			var d_txt: String = ("✓ " + str(d_info["label"])) if is_d else str(d_info["label"])
			var db := _make_btn(d_txt, UITheme.COL_BG_ELEVATED, UITheme.COL_OK if is_d else UITheme.COL_BORDER)
			_style_selectable_btn(db, is_d, 8, 5)
			db.pressed.connect(func() -> void:
				world.set_building_mode(inspected_eid, did)
				mode_or_recipe_changed.emit()
				_rebuild_static_controls()
			)
			_controls_box.add_child(db)

	# 5. R1 / R3 / R4 / R6 / R7 Robot Production Selector
	if FACTORY_UNITS.has(bid):
		var f_hdr := Label.new()
		f_hdr.text = "Chọn Loại Robot Sản xuất:"
		f_hdr.add_theme_font_size_override("font_size", 12)
		f_hdr.add_theme_color_override("font_color", UITheme.COL_FOCUS_LIGHT)
		_controls_box.add_child(f_hdr)
		var cur_u: String = str(ent.get("recipe_id", ""))
		var allowed: Array = FACTORY_UNITS[bid] as Array
		for uid_var: Variant in allowed:
			var uid: String = str(uid_var)
			var u_label: String = uid
			var u_cost_txt: String = ""
			if world.combat_system != null:
				var rdefs: Variant = (world.combat_system as Object).get("robot_definitions")
				if rdefs is Dictionary and (rdefs as Dictionary).has(uid):
					var rdef: Dictionary = (rdefs as Dictionary)[uid] as Dictionary
					u_label = str(rdef.get("name_vi", uid))
					var raw_cost: Variant = rdef.get("upgrade_cost") if (bid == "R6" and rdef.has("upgrade_cost")) else rdef.get("cost_resources", rdef.get("upgrade_cost", {}))
					var c_dict: Dictionary = _parse_cost_dict(raw_cost)
					if c_dict.is_empty() and bid == "R6" and rdef.has("cost_resources"):
						c_dict = _parse_cost_dict(rdef.get("cost_resources"))
					if not c_dict.is_empty():
						var c_parts: PackedStringArray = []
						for ck_var: Variant in c_dict.keys():
							var c_rid: String = str(ck_var)
							var c_name: String = str((world.resources_by_id.get(c_rid, {}) as Dictionary).get("name_vi", c_rid))
							c_parts.append("%d %s" % [int(c_dict[ck_var]), c_name])
						u_cost_txt = " · ".join(c_parts)
			var is_u: bool = (cur_u == uid)
			var ub := _make_btn(("✓ " + u_label) if is_u else u_label, UITheme.COL_BG_ELEVATED, UITheme.COL_OK if is_u else UITheme.COL_BORDER)
			_style_selectable_btn(ub, is_u, 8, 5)
			ub.pressed.connect(func() -> void:
				ent["recipe_id"] = uid
				mode_or_recipe_changed.emit()
				_rebuild_static_controls()
			)
			_controls_box.add_child(ub)
			if not u_cost_txt.is_empty():
				var uc_lbl := Label.new()
				uc_lbl.text = "   Nguyên liệu: %s" % u_cost_txt
				uc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				uc_lbl.add_theme_font_size_override("font_size", 11)
				uc_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_SECONDARY)
				_controls_box.add_child(uc_lbl)

	# 6. R2 Set Rally Point
	if bid == "R2":
		var r2_btn := _make_btn("Đặt Điểm Tập kết (Click trên bản đồ)", UITheme.COL_BG_ELEVATED, UITheme.COL_OK)
		UITheme.style_primary_cta(r2_btn, 11)
		r2_btn.pressed.connect(func() -> void: set_rally_requested.emit(inspected_eid))
		_controls_box.add_child(r2_btn)


func _rebuild_transfer_controls() -> void:
	_clear_children(_transfer_box)
	_core_count_labels.clear()
	_storage_picker = null

	if world == null or inspected_eid == -1 or inspected_eid == world.core_entity_id or not world.entities.has(inspected_eid):
		return

	var ent: Dictionary = world.get_entity(inspected_eid)
	var bid: String = str(ent.get("building_id", ""))
	if int(ent.get("layer", SimWorld.Layer.LAYER_GROUND)) == SimWorld.Layer.LAYER_FLUID:
		return

	var candidates: Array[String] = _get_transfer_input_candidates(ent)
	var is_storage: bool = (bid == "V2" or bid == "V14")
	if candidates.is_empty() and not is_storage:
		return

	var sec := PanelContainer.new()
	sec.add_theme_stylebox_override("panel", UITheme.Fx.make_glass_style(UITheme.COL_BG_SLOT, Color(UITheme.COL_BORDER, 0.65), 1, 7, 6, 3, 2, 1.0, 0.25))
	_transfer_box.add_child(sec)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	sec.add_child(vb)

	var hdr := Label.new()
	hdr.text = "Chuyển Tài Nguyên (Drone ≤ 10 ô):"
	hdr.add_theme_font_size_override("font_size", 11)
	hdr.add_theme_color_override("font_color", UITheme.COL_FOCUS_LIGHT)
	vb.add_child(hdr)

	if is_storage:
		_storage_picker = OptionButton.new()
		_storage_picker.focus_mode = Control.FOCUS_NONE
		_storage_picker.add_theme_font_size_override("font_size", 11)
		var inv: Dictionary = world.get_core_inventory()
		var keys: Array = world.resources_by_id.keys()
		keys.sort()
		var idx: int = 0
		for k_var: Variant in keys:
			var rid: String = str(k_var)
			var r_def: Dictionary = world.resources_by_id[rid] as Dictionary
			if str(r_def.get("state", "solid")) != "solid":
				continue
			if not _is_resource_known(rid):
				continue
			var have: int = int(inv.get(rid, 0))
			_storage_picker.add_item("%s (Core: %d)" % [str(r_def.get("name_vi", rid)), have], idx)
			_storage_picker.set_item_metadata(idx, rid)
			idx += 1
		if _storage_picker.item_count > 0:
			_storage_picker.selected = 0
			vb.add_child(_storage_picker)

			var st_hb := HBoxContainer.new()
			st_hb.add_theme_constant_override("separation", 4)
			vb.add_child(st_hb)
			var btn_s1 := _make_btn("Nạp +1", UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER)
			btn_s1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn_s1.add_theme_stylebox_override("normal", UITheme.make_flat_style(UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER, 1, 4, 3))
			btn_s1.add_theme_stylebox_override("hover", UITheme.make_flat_style(UITheme.COL_BG_HOVER, UITheme.COL_FOCUS, 1, 4, 3))
			btn_s1.add_theme_stylebox_override("pressed", UITheme.make_flat_style(UITheme.COL_BG_ELEVATED.darkened(0.08), UITheme.COL_FOCUS, 1, 4, 3))
			btn_s1.add_theme_stylebox_override("focus", UITheme.make_flat_style(UITheme.COL_BG_ELEVATED, UITheme.COL_FOCUS, 1, 4, 3))
			btn_s1.add_theme_stylebox_override("disabled", UITheme.make_flat_style(UITheme.COL_BG_SLOT, Color(UITheme.COL_BORDER, 0.55), 1, 4, 3))
			btn_s1.pressed.connect(func() -> void:
				if _storage_picker != null and _storage_picker.selected >= 0:
					_do_transfer_to_entity(str(_storage_picker.get_item_metadata(_storage_picker.selected)), 1)
			)
			st_hb.add_child(btn_s1)

			var btn_s5 := _make_btn("Nạp +5", UITheme.COL_BG_ELEVATED, UITheme.COL_OK)
			btn_s5.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn_s5.add_theme_stylebox_override("normal", UITheme.make_flat_style(Color("#192D2B"), UITheme.COL_OK, 1, 4, 3))
			btn_s5.add_theme_stylebox_override("hover", UITheme.make_flat_style(Color("#223D3A"), UITheme.COL_OK_TEXT, 1, 4, 3))
			btn_s5.add_theme_stylebox_override("pressed", UITheme.make_flat_style(Color("#122220"), UITheme.COL_OK_TEXT, 1, 4, 3))
			btn_s5.add_theme_stylebox_override("focus", UITheme.make_flat_style(Color("#192D2B"), UITheme.COL_OK_TEXT, 1, 4, 3))
			btn_s5.add_theme_stylebox_override("disabled", UITheme.make_flat_style(UITheme.COL_BG_SLOT, Color(UITheme.COL_BORDER, 0.55), 1, 4, 3))
			btn_s5.add_theme_color_override("font_color", UITheme.COL_OK_TEXT)
			btn_s5.pressed.connect(func() -> void:
				if _storage_picker != null and _storage_picker.selected >= 0:
					_do_transfer_to_entity(str(_storage_picker.get_item_metadata(_storage_picker.selected)), 5)
			)
			st_hb.add_child(btn_s5)
		return

	var core_inv: Dictionary = world.get_core_inventory()
	for rid: String in candidates:
		var r_def: Dictionary = world.resources_by_id.get(rid, {}) as Dictionary
		var r_name: String = str(r_def.get("name_vi", rid))

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 3)
		vb.add_child(row)

		var ic := TextureRect.new()
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(22, 22)
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic.texture = _get_resource_tex(rid)
		row.add_child(ic)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.custom_minimum_size = Vector2.ZERO
		lbl.clip_text = true
		var core_amt: int = int(core_inv.get(rid, 0))
		lbl.text = "%s (%d)" % [r_name, core_amt]
		lbl.tooltip_text = "%s (%d)" % [r_name, core_amt]
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_PRIMARY)
		UITheme.apply_mono_font(lbl)
		row.add_child(lbl)
		_core_count_labels[rid] = lbl

		var b1 := _make_btn("+1", UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER)
		b1.custom_minimum_size = Vector2(38, 24)
		b1.size_flags_horizontal = Control.SIZE_SHRINK_END
		_apply_compact_transfer_btn_styles(b1, UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER)
		b1.tooltip_text = "Nạp 1 %s từ C1 Core vào máy" % r_name
		b1.pressed.connect(func() -> void: _do_transfer_to_entity(rid, 1))
		row.add_child(b1)

		var b5 := _make_btn("+5", UITheme.COL_BG_ELEVATED, UITheme.COL_OK)
		b5.custom_minimum_size = Vector2(38, 24)
		b5.size_flags_horizontal = Control.SIZE_SHRINK_END
		_apply_compact_transfer_btn_styles(b5, Color("#192D2B"), UITheme.COL_OK)
		b5.add_theme_color_override("font_color", UITheme.COL_OK_TEXT)
		b5.tooltip_text = "Nạp 5 %s từ C1 Core vào máy" % r_name
		b5.pressed.connect(func() -> void: _do_transfer_to_entity(rid, 5))
		row.add_child(b5)


func _is_resource_known(rid: String) -> bool:
	if world == null or world.sandbox_mode:
		return true
	return world.discovered_resources.has(rid) or int(world.core_inventory.get(rid, 0)) > 0


func _all_inputs_discovered(rec: Dictionary) -> bool:
	if world == null or world.sandbox_mode:
		return true
	var inputs: Array = rec.get("inputs", []) as Array
	if inputs.is_empty():
		return true
	var inv: Dictionary = world.get_core_inventory()
	for iv: Variant in inputs:
		var rid: String = str((iv as Dictionary).get("resource_id", ""))
		if rid.is_empty():
			continue
		if not world.discovered_resources.has(rid) and int(inv.get(rid, 0)) <= 0:
			return false
	return true


func _get_transfer_input_candidates(ent: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var seen: Dictionary = {}
	var bid: String = str(ent.get("building_id", ""))
	var def: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary
	var ent_dir: int = posmod(int(ent.get("dir", 0)), 4)

	for f_var: Variant in (def.get("fuel_types", []) as Array):
		var fid: String = str(f_var)
		if not fid.is_empty() and not seen.has(fid) and not SimPorts.is_resource_fluid(world, fid) and _is_resource_known(fid):
			seen[fid] = true
			out.append(fid)

	var rec_id: String = str(ent.get("recipe_id", ""))
	if not rec_id.is_empty() and world.recipes_by_id.has(rec_id):
		var rec: Dictionary = world.recipes_by_id[rec_id] as Dictionary
		for iv: Variant in (rec.get("inputs", []) as Array):
			var rid: String = str((iv as Dictionary).get("resource_id", ""))
			if not rid.is_empty() and not seen.has(rid) and not SimPorts.is_resource_fluid(world, rid) and _is_resource_known(rid):
				seen[rid] = true
				out.append(rid)

	if bid in ["R1", "R3", "R4", "R6", "R7"] and world.combat_system != null:
		var rdefs_var: Variant = (world.combat_system as Object).get("robot_definitions")
		if rdefs_var is Dictionary:
			var rdefs: Dictionary = rdefs_var as Dictionary
			var unit_ids: Array = []
			if not rec_id.is_empty() and rdefs.has(rec_id):
				unit_ids.append(rec_id)
			elif FACTORY_UNITS.has(bid):
				unit_ids = FACTORY_UNITS[bid] as Array
			for uid_var: Variant in unit_ids:
				var uid: String = str(uid_var)
				if not rdefs.has(uid):
					continue
				var rdef: Dictionary = rdefs[uid] as Dictionary
				var raw_c: Variant = rdef.get("upgrade_cost") if (bid == "R6" and rdef.has("upgrade_cost")) else rdef.get("cost_resources", rdef.get("upgrade_cost", {}))
				var c_dict: Dictionary = _parse_cost_dict(raw_c)
				if c_dict.is_empty() and bid == "R6" and rdef.has("cost_resources"):
					c_dict = _parse_cost_dict(rdef.get("cost_resources"))
				for ck_var: Variant in c_dict.keys():
					var rid: String = str(ck_var)
					if not rid.is_empty() and not seen.has(rid) and not SimPorts.is_resource_fluid(world, rid) and _is_resource_known(rid):
						seen[rid] = true
						out.append(rid)

	if bid.begins_with("W"):
		for aid: String in CANDIDATE_AMMO_IDS:
			if not seen.has(aid) and _is_resource_known(aid) and SimPorts.can_accept_item(world, inspected_eid, aid, ent_dir, false):
				seen[aid] = true
				out.append(aid)

	return out


func _do_transfer_to_entity(rid: String, amount: int) -> void:
	if world == null or inspected_eid == -1 or not world.entities.has(inspected_eid):
		return
	var r_name: String = str((world.resources_by_id.get(rid, {}) as Dictionary).get("name_vi", rid))
	if not world.drone.alive:
		_show_transfer_msg("Drone đang hồi sinh — không thể nạp hàng!", UITheme.COL_ERR_TEXT)
		return
	var ent: Dictionary = world.get_entity(inspected_eid)
	var center_px: Vector2 = (Vector2(ent.get("origin", Vector2i.ZERO) as Vector2i) + Vector2(ent.get("size", Vector2i.ONE) as Vector2i) * 0.5) * SimWorld.TILE_SIZE
	if world.drone.position.distance_to(center_px) > PlayerDrone.BUILD_RANGE_TILES * SimWorld.TILE_SIZE:
		_show_transfer_msg("Quá tầm Drone (> %d ô) — di chuyển lại gần!" % int(PlayerDrone.BUILD_RANGE_TILES), UITheme.COL_WARN)
		return

	var core_have: int = int(world.core_inventory.get(rid, 0))
	if core_have <= 0:
		_show_transfer_msg("Kho Core hết %s!" % r_name, UITheme.COL_ERR_TEXT)
		return

	var moved: int = world.transfer_core_to_entity(inspected_eid, rid, amount)
	if moved > 0:
		_show_transfer_msg("Đã nạp +%d %s vào máy." % [moved, r_name], UITheme.COL_OK_TEXT)
		mode_or_recipe_changed.emit()
		_refresh_live_stats()
	else:
		_show_transfer_msg("Ngăn chứa đã đầy hoặc không nhận %s." % r_name, UITheme.COL_WARN)


func _do_transfer_to_core(rid: String, amount: int) -> void:
	if world == null or inspected_eid == -1 or not world.entities.has(inspected_eid):
		return
	var r_name: String = str((world.resources_by_id.get(rid, {}) as Dictionary).get("name_vi", rid))
	if not world.drone.alive:
		_show_transfer_msg("Drone đang hồi sinh — không thể thu hàng!", UITheme.COL_ERR_TEXT)
		return
	var ent: Dictionary = world.get_entity(inspected_eid)
	var center_px: Vector2 = (Vector2(ent.get("origin", Vector2i.ZERO) as Vector2i) + Vector2(ent.get("size", Vector2i.ONE) as Vector2i) * 0.5) * SimWorld.TILE_SIZE
	if world.drone.position.distance_to(center_px) > PlayerDrone.BUILD_RANGE_TILES * SimWorld.TILE_SIZE:
		_show_transfer_msg("Quá tầm Drone (> %d ô) — di chuyển lại gần!" % int(PlayerDrone.BUILD_RANGE_TILES), UITheme.COL_WARN)
		return

	var moved: int = world.transfer_entity_to_core(inspected_eid, rid, amount)
	if moved > 0:
		_show_transfer_msg("Đã thu +%d %s về C1 Core." % [moved, r_name], UITheme.COL_OK_TEXT)
		mode_or_recipe_changed.emit()
		_refresh_live_stats()
	else:
		_show_transfer_msg("Kho C1 Core đã đầy (%s)!" % r_name, UITheme.COL_WARN)


func _show_transfer_msg(msg: String, col: Color) -> void:
	if _transfer_feedback_lbl != null:
		_transfer_feedback_lbl.text = msg
		_transfer_feedback_lbl.add_theme_color_override("font_color", col)
		_transfer_feedback_lbl.visible = true
	transfer_feedback.emit(msg, col)


func _add_resource_picker(label_txt: String, current_res: String, on_selected: Callable) -> void:
	var lbl := Label.new()
	lbl.text = label_txt
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_SECONDARY)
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
		if rid != current_res and not _is_resource_known(rid):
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

	var core_inv: Dictionary = world.get_core_inventory()
	for rid_var: Variant in _core_count_labels.keys():
		var rid: String = str(rid_var)
		var lbl: Label = _core_count_labels[rid_var] as Label
		if is_instance_valid(lbl):
			var r_name: String = str((world.resources_by_id.get(rid, {}) as Dictionary).get("name_vi", rid))
			lbl.text = "%s (%d)" % [r_name, int(core_inv.get(rid, 0))]

	# Warnings (rebuild only when changed)
	var content_dirty: bool = false
	var warnings: Array[String] = world.get_building_warnings(inspected_eid)
	var warn_sig: String = "|".join(PackedStringArray(warnings))
	if warn_sig != _last_warn_sig:
		_last_warn_sig = warn_sig
		content_dirty = true
		_clear_children(_warnings_box)
		for w_code: String in warnings:
			var pill := PanelContainer.new()
			var is_warn: bool = (w_code == "OUTPUT_FULL")
			var border_col: Color = UITheme.COL_WARN if is_warn else UITheme.COL_ERR
			var text_col: Color = UITheme.COL_WARN if is_warn else UITheme.COL_ERR_TEXT
			pill.add_theme_stylebox_override("panel", UITheme.make_flat_style(UITheme.COL_BG_SLOT, border_col, 1, 8, 4))
			var w_lbl := Label.new()
			w_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			w_lbl.custom_minimum_size.x = maxf(160.0, _panel_w_px - 52.0)
			w_lbl.text = _format_warning_label(w_code, bid)
			w_lbl.add_theme_font_size_override("font_size", 11)
			w_lbl.add_theme_color_override("font_color", text_col)
			pill.add_child(w_lbl)
			_warnings_box.add_child(pill)

	# Live summary text + Craft progress bar
	var lines: PackedStringArray = []
	var snap: Dictionary = world.get_entity_status_snapshot(inspected_eid) if world.has_method("get_entity_status_snapshot") else {}
	var p_eff: float = float(snap.get("power_efficiency", ent.get("power_efficiency", 0.0)))
	var def: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary
	if bool(def.get("requires_power", false)) or float(def.get("power_kw", 0.0)) != 0.0:
		lines.append("Hiệu suất điện: %d%%" % int(round(p_eff * 100.0)))

	var prog: float = float(snap.get("progress", ent.get("craft_progress", 0.0)))
	if prog > 0.0:
		lines.append("Tiến độ chu kỳ: %d%%" % int(round(prog * 100.0)))
		if _craft_bar != null:
			if not _craft_bar.visible:
				content_dirty = true
			_craft_bar.visible = true
			_craft_bar.value = clampf(prog * 100.0, 0.0, 100.0)
	else:
		if _craft_bar != null:
			if _craft_bar.visible:
				content_dirty = true
			_craft_bar.visible = false

	var fuel_e: float = float(ent.get("fuel_energy", 0.0))
	if fuel_e > 0.01:
		lines.append("Nhiệt dự trữ: %.1fs" % fuel_e)

	if bid == "M19":
		var in_b: Dictionary = ent.get("input_buffer", {}) as Dictionary
		var lava_amt: float = float(in_b.get("lava", 0.0))
		if lava_amt > 0.01:
			lines.append("Tăng tốc Dung nham: +40%% (%.1f)" % lava_amt)
		else:
			lines.append("Tăng tốc tùy chọn: +40% khi cấp Dung nham")

	if not lines.is_empty():
		_live_stats_lbl.text = " · ".join(lines)
	elif not warnings.is_empty():
		_live_stats_lbl.text = "Trạng thái: Đang tạm dừng (xem cảnh báo trên)"
	else:
		_live_stats_lbl.text = "Trạng thái: Bình thường"

	# Live Input / Output / Storage icon slots
	var in_buf: Dictionary = ent.get("input_buffer", {}) as Dictionary
	var out_buf: Dictionary = ent.get("output_buffer", {}) as Dictionary
	var stor: Dictionary = ent.get("storage", {}) as Dictionary
	var buf_sig: String = _buf_signature(in_buf) + "|" + _buf_signature(out_buf) + "|" + _buf_signature(stor)
	if buf_sig != _last_buf_sig:
		_last_buf_sig = buf_sig
		content_dirty = true
		_clear_children(_buffers_box)
		_add_buffer_slot_section("Kho vào (Input):", in_buf, UITheme.COL_FOCUS_LIGHT)
		_add_buffer_slot_section("Kho ra (Output):", out_buf, UITheme.COL_OK_TEXT)
		_add_buffer_slot_section("Lưu trữ (Storage):", stor, UITheme.COL_WARN)

	# Outbound Transfer buttons (Thu về Core)
	var prev_out_sig: String = _last_out_sig
	_refresh_outbound_transfer_buttons(out_buf, stor)
	if _last_out_sig != prev_out_sig:
		content_dirty = true

	# M8 / D6 / K2 Output Gauges
	_clear_children(_gauges_box)
	var ratios: Array = snap.get("output_fill_ratios", []) as Array
	if bid in ["M8", "D6", "K2"] and not ratios.is_empty():
		var g_lbl := Label.new()
		g_lbl.text = "Vạch mức đầu ra:"
		g_lbl.add_theme_font_size_override("font_size", 11)
		g_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_PRIMARY)
		_gauges_box.add_child(g_lbl)
		var gauge_labels: Array[String] = _get_gauge_labels(bid)
		for i: int in range(ratios.size()):
			var r_val: float = clampf(float(ratios[i]), 0.0, 1.0)
			var g_row := HBoxContainer.new()
			g_row.add_theme_constant_override("separation", 6)
			if i < gauge_labels.size():
				var gl := Label.new()
				gl.text = gauge_labels[i]
				gl.custom_minimum_size = Vector2(72, 0)
				gl.add_theme_font_size_override("font_size", 11)
				gl.add_theme_color_override("font_color", UITheme.COL_TEXT_SECONDARY)
				g_row.add_child(gl)
			var pb := ProgressBar.new()
			pb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			pb.max_value = 100.0
			pb.value = r_val * 100.0
			pb.custom_minimum_size = Vector2(0, 12)
			pb.show_percentage = false
			var bar_col: Color = _get_gauge_color(bid, i, r_val)
			pb.add_theme_stylebox_override("background", UITheme.Fx.make_gloss_bar_bg(UITheme.COL_BORDER, 2))
			pb.add_theme_stylebox_override("fill", UITheme.Fx.make_gloss_bar_fill(bar_col, 2))
			UITheme.Fx.attach_bar_sheen(pb)
			g_row.add_child(pb)
			_gauges_box.add_child(g_row)

	if content_dirty:
		call_deferred("_fit_height_to_content")


func _refresh_outbound_transfer_buttons(out_buf: Dictionary, stor: Dictionary) -> void:
	if world == null or inspected_eid == world.core_entity_id:
		return
	var pullable: Dictionary = {}
	for buf: Dictionary in [out_buf, stor]:
		for k_var: Variant in buf.keys():
			var rid: String = str(k_var)
			if SimPorts.is_resource_fluid(world, rid):
				continue
			var amt: int = int(floor(float(buf[k_var])))
			if amt > 0:
				pullable[rid] = int(pullable.get(rid, 0)) + amt

	var out_sig: String = _buf_signature(pullable)
	if out_sig == _last_out_sig:
		return
	_last_out_sig = out_sig

	_clear_children(_transfer_out_box)
	if pullable.is_empty():
		return

	var sec := PanelContainer.new()
	sec.add_theme_stylebox_override("panel", UITheme.Fx.make_glass_style(UITheme.COL_BG_SLOT, Color(UITheme.COL_BORDER, 0.65), 1, 8, 6, 3, 2, 1.0, 0.25))
	_transfer_out_box.add_child(sec)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	sec.add_child(vb)

	var hdr := Label.new()
	hdr.text = "Thu Hàng Về C1 Core:"
	hdr.add_theme_font_size_override("font_size", 11)
	hdr.add_theme_color_override("font_color", UITheme.COL_OK_TEXT)
	vb.add_child(hdr)

	var keys: Array = pullable.keys()
	keys.sort()
	for k_var: Variant in keys:
		var rid: String = str(k_var)
		var amt: int = int(pullable[k_var])
		var r_name: String = str((world.resources_by_id.get(rid, {}) as Dictionary).get("name_vi", rid))

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		vb.add_child(row)

		var ic := TextureRect.new()
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(22, 22)
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic.texture = _get_resource_tex(rid)
		row.add_child(ic)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.custom_minimum_size = Vector2.ZERO
		lbl.clip_text = true
		lbl.text = "%s: %d" % [r_name, amt]
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_PRIMARY)
		UITheme.apply_mono_font(lbl)
		row.add_child(lbl)

		var btn := _make_btn("Thu về Core", UITheme.COL_BG_ELEVATED, UITheme.COL_OK)
		btn.custom_minimum_size = Vector2(82, 22)
		btn.add_theme_stylebox_override("normal", UITheme.make_flat_style(Color("#192D2B"), UITheme.COL_OK, 1, 6, 1))
		btn.add_theme_color_override("font_color", UITheme.COL_OK_TEXT)
		btn.pressed.connect(func() -> void: _do_transfer_to_core(rid, amt))
		row.add_child(btn)


func _add_buffer_slot_section(title_txt: String, buf: Dictionary, accent_col: Color) -> void:
	var keys: Array = []
	for k_var: Variant in buf.keys():
		if float(buf[k_var]) > 0.001:
			keys.append(k_var)
	if keys.is_empty():
		return
	keys.sort()

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 3)
	_buffers_box.add_child(box)

	var lbl := Label.new()
	lbl.text = title_txt
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", accent_col)
	box.add_child(lbl)

	var flow := HFlowContainer.new()
	flow.add_theme_constant_override("h_separation", 4)
	flow.add_theme_constant_override("v_separation", 4)
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(flow)

	for k_var: Variant in keys:
		var rid: String = str(k_var)
		var val: float = float(buf[k_var])
		var r_def: Dictionary = world.resources_by_id.get(rid, {}) as Dictionary
		var r_name: String = str(r_def.get("name_vi", rid))
		var is_fluid: bool = SimPorts.is_resource_fluid(world, rid)

		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", UITheme.make_flat_style(UITheme.COL_BG_SLOT, UITheme.COL_BORDER, 1, 5, 3))
		chip.tooltip_text = "%s: %s" % [r_name, ("%.1f" % val) if is_fluid else str(int(round(val)))]
		flow.add_child(chip)

		var ch_hb := HBoxContainer.new()
		ch_hb.add_theme_constant_override("separation", 4)
		chip.add_child(ch_hb)

		var ic := TextureRect.new()
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(22, 22)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ic.texture = _get_resource_tex(rid)
		ch_hb.add_child(ic)

		var v_lbl := Label.new()
		v_lbl.text = "%s %s" % [r_name, ("%.1f" % val) if is_fluid else str(int(round(val)))]
		v_lbl.add_theme_font_size_override("font_size", 13)
		v_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_PRIMARY)
		UITheme.apply_mono_font(v_lbl)
		ch_hb.add_child(v_lbl)


func _format_warning_label(w_code: String, bid: String) -> String:
	if world == null or world.sandbox_mode:
		return str(WARNING_LABELS.get(w_code, w_code))
	match w_code:
		"NO_POWER":
			if not world.unlocked_techs.has("t1_power_water"):
				return "[ĐIỆN] Thiếu nguồn điện kết nối"
			return "[ĐIỆN] Thiếu điện (Kiểm tra cột điện D2 / công suất)"
		"NO_WATER":
			var def: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary
			if not world.unlocked_techs.has("t2_cryo_coolant") and not bool(def.get("requires_coolant_mandatory", false)):
				return "[NƯỚC] Thiếu nguồn Nước cấp"
			return "[NƯỚC] Thiếu Nước / Làm mát"
		"NO_FUEL":
			if not world.discovered_resources.has("liquid_fuel"):
				if world.discovered_resources.has("coal") or world.discovered_resources.has("charcoal"):
					return "[NHIỆT] Thiếu nhiên liệu đốt (Gỗ / Than)"
				return "[NHIỆT] Thiếu nhiên liệu đốt (Gỗ)"
			return "[NHIỆT] Thiếu nhiên liệu đốt (Gỗ / Than / Nhiên liệu lỏng)"
		"OUTPUT_FULL":
			if not world.unlocked_techs.has("t1_power_water"):
				return "[ĐẦY] Đầu ra đầy — tắc băng chuyền"
			return "[ĐẦY] Đầu ra đầy — tắc băng chuyền / ống"
		"ACID_DAMAGE":
			if not world.unlocked_techs.has("t2_petrochem"):
				if world.unlocked_techs.has("t1_fluids_chem"):
					return "[AXIT] Ăn mòn ống — nâng lên ống thủy tinh V8b"
				return "[AXIT] Chất ăn mòn làm hỏng ống gốm"
			return "[AXIT] Ăn mòn ống V8a — nâng lên V8b / V13"
		_:
			return str(WARNING_LABELS.get(w_code, w_code))


func _buf_signature(buf: Dictionary) -> String:
	if buf.is_empty():
		return ""
	var keys: Array = buf.keys()
	keys.sort()
	var parts: PackedStringArray = []
	for k_var: Variant in keys:
		var val: float = float(buf[k_var])
		if val <= 0.001:
			continue
		parts.append("%s=%.1f" % [str(k_var), val])
	return ",".join(parts)


func _get_gauge_labels(bid: String) -> Array[String]:
	if bid == "M8":
		return ["Nhiên liệu", "Bôi trơn", "Nhựa"]
	if bid == "D6":
		return ["Phụ phẩm Đá"]
	if bid == "K2":
		return ["Chính", "Phụ"]
	return []


func _get_gauge_color(bid: String, idx: int, ratio: float) -> Color:
	if ratio >= 0.99:
		return UITheme.COL_ERR
	if ratio >= 0.85:
		return UITheme.COL_WARN
	if bid == "M8":
		match idx:
			0: return UITheme.COL_WARN
			1: return UITheme.COL_POWER
			2: return UITheme.COL_TEXT_PRIMARY
	return UITheme.COL_OK


func _on_core_inventory_changed(_rid: String, _amt: int, _cap: int) -> void:
	if not visible or world == null or inspected_eid == -1:
		return
	var core_inv: Dictionary = world.get_core_inventory()
	for rid_var: Variant in _core_count_labels.keys():
		var rid: String = str(rid_var)
		var lbl: Label = _core_count_labels[rid_var] as Label
		if is_instance_valid(lbl):
			var r_name: String = str((world.resources_by_id.get(rid, {}) as Dictionary).get("name_vi", rid))
			lbl.text = "%s (%d)" % [r_name, int(core_inv.get(rid, 0))]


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


func _get_resource_tex(rid: String) -> Texture2D:
	return UITheme.load_icon("res://assets/icons/resources/%s.png" % rid)


func _make_btn(txt: String, bg: Color, border: Color) -> Button:
	var b := Button.new()
	b.text = txt
	UITheme.style_button(b, bg, border, 13)
	return b
