class_name DepositPopupCard
extends PanelContainer

# Compact floating Ore/Deposit & Water Info Card (v7.1 — Nordic Slate & Copper)
# Shows Vietnamese resource name, state/tier/hardness, Drone hand-mine capability,
# matching extractor buildings (scanned dynamically from world.buildings_by_id),
# biome richness multiplier, and Core stockpile.

const CARD_WIDTH: float = 276.0
const OFFSET_DEFAULT := Vector2(18.0, 14.0)

var world: SimWorld = null
var _showing_tile: Vector2i = Vector2i(-1, -1)
var _ui_built: bool = false

var _icon_rect: TextureRect = null
var _title_lbl: Label = null
var _subtitle_lbl: Label = null
var _mine_badge: PanelContainer = null
var _mine_lbl: Label = null
var _mine_hint_lbl: Label = null
var _extractors_lbl: Label = null
var _stats_lbl: Label = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 45
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	UITheme.apply_theme(self)
	_ensure_built()


func set_world(p_world: SimWorld) -> void:
	world = p_world
	hide_popup()


func show_for_tile(tile: Vector2i, ui_pos: Vector2, logical_vp: Vector2, avoid_rects: Array = []) -> bool:
	_ensure_built()
	if world == null or world.grid == null or not world.grid.in_bounds(tile):
		hide_popup()
		return false
	if world.fog != null and world.fog.get_state(tile) == FogOfWar.UNEXPLORED:
		hide_popup()
		return false

	var res_id: String = _resolve_tile_resource(tile)
	if res_id.is_empty():
		hide_popup()
		return false

	_showing_tile = tile
	_populate_content(tile, res_id)
	visible = true
	_position_card(ui_pos, logical_vp, avoid_rects)
	return true


func hide_popup() -> void:
	_showing_tile = Vector2i(-1, -1)
	visible = false


func is_showing_tile(tile: Vector2i) -> bool:
	return visible and _showing_tile == tile


func get_showing_tile() -> Vector2i:
	return _showing_tile if visible else Vector2i(-1, -1)


func _ensure_built() -> void:
	if _ui_built:
		return
	_ui_built = true

	z_index = 45
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	custom_minimum_size = Vector2(CARD_WIDTH, 0.0)
	add_theme_stylebox_override("panel", UITheme.make_elevated_panel_style(UITheme.COL_BG_PANEL, UITheme.COL_FOCUS, 1, 10, 9, 16))
	UITheme.Fx.attach_panel_sheen(self, 0.085, true, true)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(vb)

	# Header: 32x32 Icon + Name/Subtitle + Close X
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	vb.add_child(hdr)

	var icon_bg := PanelContainer.new()
	icon_bg.custom_minimum_size = Vector2(36, 36)
	icon_bg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_bg.add_theme_stylebox_override("panel", UITheme.Fx.make_glass_style(UITheme.COL_BG_SLOT, UITheme.COL_BORDER_TECH, 1, 2, 2, 3, 2, 1.0, 0.28))
	UITheme.Fx.attach_panel_sheen(icon_bg, 0.09, false, false)
	hdr.add_child(icon_bg)

	_icon_rect = TextureRect.new()
	_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon_rect.custom_minimum_size = Vector2(32, 32)
	_icon_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon_bg.add_child(_icon_rect)

	var title_vb := VBoxContainer.new()
	title_vb.add_theme_constant_override("separation", 1)
	title_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title_vb)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 15)
	_title_lbl.add_theme_font_override("font", UITheme.get_font_bold())
	_title_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_PRIMARY)
	_title_lbl.custom_minimum_size = Vector2(maxf(120.0, CARD_WIDTH - 96.0), 0.0)
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_vb.add_child(_title_lbl)

	_subtitle_lbl = Label.new()
	_subtitle_lbl.add_theme_font_size_override("font_size", 12)
	_subtitle_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_SECONDARY)
	_subtitle_lbl.custom_minimum_size = Vector2(maxf(120.0, CARD_WIDTH - 96.0), 0.0)
	title_vb.add_child(_subtitle_lbl)

	var btn_x := Button.new()
	btn_x.text = "✕"
	btn_x.focus_mode = Control.FOCUS_NONE
	btn_x.custom_minimum_size = Vector2(24, 24)
	btn_x.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	UITheme.style_button(btn_x, UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER, 11)
	btn_x.add_theme_stylebox_override("normal", UITheme.make_flat_style(UITheme.COL_BG_ELEVATED, UITheme.COL_BORDER, 1, 0, 0))
	btn_x.pressed.connect(hide_popup)
	hdr.add_child(btn_x)

	# Drone mining capability badge
	_mine_badge = PanelContainer.new()
	_mine_badge.add_theme_stylebox_override("panel", UITheme.make_flat_style(Color("#192D2B"), UITheme.COL_OK, 1, 7, 4))
	vb.add_child(_mine_badge)

	var badge_vb := VBoxContainer.new()
	badge_vb.add_theme_constant_override("separation", 1)
	_mine_badge.add_child(badge_vb)

	_mine_lbl = Label.new()
	_mine_lbl.add_theme_font_size_override("font_size", 13)
	_mine_lbl.add_theme_font_override("font", UITheme.get_font_semibold())
	_mine_lbl.add_theme_color_override("font_color", UITheme.COL_OK_TEXT)
	badge_vb.add_child(_mine_lbl)

	_mine_hint_lbl = Label.new()
	_mine_hint_lbl.text = "Giữ chuột trái (≤ 6 ô)"
	_mine_hint_lbl.add_theme_font_size_override("font_size", 11)
	_mine_hint_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_SECONDARY)
	badge_vb.add_child(_mine_hint_lbl)

	# Required extractors list
	_extractors_lbl = Label.new()
	_extractors_lbl.add_theme_font_size_override("font_size", 13)
	_extractors_lbl.add_theme_color_override("font_color", UITheme.COL_TEXT_PRIMARY)
	_extractors_lbl.custom_minimum_size = Vector2(CARD_WIDTH - 24.0, 0.0)
	_extractors_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vb.add_child(_extractors_lbl)

	# Richness & Core inventory footer
	_stats_lbl = Label.new()
	_stats_lbl.add_theme_font_size_override("font_size", 12)
	_stats_lbl.add_theme_color_override("font_color", UITheme.COL_FOCUS_LIGHT)
	_stats_lbl.custom_minimum_size = Vector2(CARD_WIDTH - 24.0, 0.0)
	_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UITheme.apply_mono_font(_stats_lbl)
	vb.add_child(_stats_lbl)


func _resolve_tile_resource(tile: Vector2i) -> String:
	var dep: String = world.grid.get_deposit(tile)
	if not dep.is_empty():
		return dep
	if world.grid.is_deep_ocean_tile(tile) or world.grid.is_shallow_water_tile(tile):
		return "seawater"
	if world.grid.is_water_tile(tile):
		return "water"
	return ""


func _populate_content(tile: Vector2i, res_id: String) -> void:
	var r_def: Dictionary = world.resources_by_id.get(res_id, {}) as Dictionary
	var name_vi: String = str(r_def.get("name_vi", res_id))
	var tier: int = int(r_def.get("tier", 0))
	var state_str: String = str(r_def.get("state", "solid"))
	var hardness: int = int(r_def.get("hardness", r_def.get("mining_hardness", 1)))

	var state_vi: String = "Rắn"
	if state_str == "liquid":
		state_vi = "Lỏng"
	elif state_str == "gas":
		state_vi = "Khí"

	_icon_rect.texture = UITheme.load_icon("res://assets/icons/resources/%s.png" % res_id)
	_title_lbl.text = name_vi
	var sub_parts: PackedStringArray = ["T%d" % tier, state_vi]
	if state_str == "solid":
		sub_parts.append("Độ cứng %d" % hardness)
	_subtitle_lbl.text = " · ".join(sub_parts)

	var can_hand_mine: bool = (state_str == "solid") and world.can_drone_mine_resource(res_id)
	if can_hand_mine:
		_mine_badge.add_theme_stylebox_override("panel", UITheme.Fx.make_glass_style(Color("#17312E"), UITheme.COL_OK.lightened(0.1), 1, 7, 4, 3, 2, 1.0, 0.25))
		UITheme.Fx.attach_panel_sheen(_mine_badge, 0.08, false, false)
		_mine_lbl.text = "✓ Drone đào tay được"
		_mine_lbl.add_theme_color_override("font_color", UITheme.COL_OK_TEXT)
		_mine_hint_lbl.text = "Giữ chuột trái (≤ 6 ô)"
		_mine_hint_lbl.visible = true
	else:
		_mine_badge.add_theme_stylebox_override("panel", UITheme.Fx.make_glass_style(Color("#2F2316"), UITheme.COL_WARN, 1, 7, 4, 3, 2, 1.0, 0.25))
		UITheme.Fx.attach_panel_sheen(_mine_badge, 0.08, false, false)
		_mine_lbl.text = "✕ Drone không đào tay được"
		_mine_lbl.add_theme_color_override("font_color", UITheme.COL_WARN)
		_mine_hint_lbl.text = "Cần công trình khai thác chuyên dụng"
		_mine_hint_lbl.visible = true

	var extractors: Array[String] = _find_matching_extractors(tile, res_id, r_def)
	if extractors.is_empty():
		_extractors_lbl.text = "Công trình: Chưa có máy phù hợp"
	else:
		_extractors_lbl.text = "Cần: " + " · ".join(PackedStringArray(extractors))

	var biome_id: String = world.grid.get_biome_id(tile)
	var biome_name: String = _get_biome_name_vi(biome_id)
	var mult: float = world.get_biome_deposit_richness(tile, res_id)
	var core_cnt: int = int(world.core_inventory.get(res_id, 0))
	_stats_lbl.text = "Độ giàu tại %s: ×%.2f · Core: %d" % [biome_name, mult, core_cnt]


func _is_building_unlocked_for_popup(def: Dictionary) -> bool:
	if world == null or world.sandbox_mode:
		return true
	var req: String = str(def.get("tech_node_id", def.get("tech_node", "")))
	if req.is_empty():
		return true
	return world.unlocked_techs.has(req)


func _find_matching_extractors(tile: Vector2i, res_id: String, r_def: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var has_locked_more: bool = false
	var is_deep: bool = world.grid.is_deep_ocean_tile(tile)
	var is_shallow: bool = world.grid.is_shallow_water_tile(tile)
	var is_water: bool = world.grid.is_water_tile(tile) or is_shallow or is_deep

	if res_id == "seawater":
		for code: String in ["M17", "V15", "R7"]:
			if world.buildings_by_id.has(code):
				var sdef: Dictionary = world.buildings_by_id[code] as Dictionary
				if _is_building_unlocked_for_popup(sdef):
					var nm: String = str(sdef.get("name_vi", code))
					out.append("[%s] %s" % [code, nm])
				else:
					has_locked_more = true
		if has_locked_more:
			out.append("Thêm máy khai thác trên Cây Công nghệ [T]")
		return out

	if res_id in ["crude_oil", "natural_gas"] and is_deep:
		if world.buildings_by_id.has("K10"):
			var k10def: Dictionary = world.buildings_by_id["K10"] as Dictionary
			if _is_building_unlocked_for_popup(k10def):
				var nm10: String = str(k10def.get("name_vi", "Giàn khoan Dầu ngoài khơi"))
				out.append("★ [%s] %s" % ["K10", nm10])
			else:
				has_locked_more = true
		if has_locked_more:
			out.append("Thêm máy khai thác trên Cây Công nghệ [T]")
		return out

	var state_str: String = str(r_def.get("state", "solid"))
	var hardness: int = int(r_def.get("hardness", r_def.get("mining_hardness", 1)))
	var tags: Array = []
	var raw_tags: Variant = r_def.get("deposit_tags", r_def.get("tags", []))
	if raw_tags is Array:
		tags = raw_tags as Array
	var single_tag: String = str(r_def.get("deposit_tag", r_def.get("category", "")))

	var keys: Array = world.buildings_by_id.keys()
	keys.sort()
	for bid_var: Variant in keys:
		var bid: String = str(bid_var)
		if not bid.begins_with("K"):
			continue
		var def: Dictionary = world.buildings_by_id[bid] as Dictionary
		if str(def.get("group", "")) != "K":
			continue
		var placement: Dictionary = def.get("placement", {}) as Dictionary
		var dep_tags: Array = placement.get("deposit_tags", []) as Array
		var terrains: Array = placement.get("terrain", []) as Array
		var b_name: String = str(def.get("name_vi", bid))

		if res_id == "water":
			if "water" in terrains or "water_edge" in terrains or bid in ["K3", "K6"]:
				if _is_building_unlocked_for_popup(def):
					out.append("[%s] %s" % [bid, b_name])
				else:
					has_locked_more = true
			continue

		if res_id == "lava":
			if "lava_edge" in terrains or "lava" in terrains or bid == "K7":
				if _is_building_unlocked_for_popup(def):
					out.append("[%s] %s" % [bid, b_name])
				else:
					has_locked_more = true
			continue

		# Terrain match for water/deep ocean vs land
		if is_water:
			if not ("deep_ocean" in terrains or "shallow_water" in terrains or "water" in terrains):
				continue
		elif not ("ground" in terrains) and not terrains.is_empty():
			continue

		# Deposit tag match (D-03: require requires_deposit for generic solid fallback)
		var tag_match: bool = false
		if dep_tags.is_empty():
			var req_dep: bool = bool(placement.get("requires_deposit", def.get("requires_deposit", false)))
			tag_match = req_dep and (state_str == "solid")
		else:
			if res_id in ["crude_oil", "natural_gas"] and "hydrocarbon" in dep_tags:
				tag_match = true
			elif res_id in ["wood", "plant_fiber", "algae", "resin"] and "organic" in dep_tags:
				tag_match = true
			elif not single_tag.is_empty() and single_tag in dep_tags:
				tag_match = true
			else:
				for t_var: Variant in tags:
					if str(t_var) in dep_tags:
						tag_match = true
						break
			if not tag_match and state_str == "solid" and res_id not in ["wood", "plant_fiber", "algae", "resin"]:
				if hardness >= 2 and "hard_deposit" in dep_tags:
					tag_match = true
				elif "ore" in dep_tags or "mineral" in dep_tags:
					tag_match = true

		if not tag_match:
			continue

		var max_h: int = int(def.get("mining_hardness_max", 99))
		if state_str == "solid" and max_h < hardness:
			continue

		if _is_building_unlocked_for_popup(def):
			out.append("[%s] %s" % [bid, b_name])
		else:
			has_locked_more = true

	if has_locked_more:
		out.append("Thêm máy khai thác trên Cây Công nghệ [T]")
	return out


func _get_biome_name_vi(biome_id: String) -> String:
	if world != null and world.get("biomes_by_id") is Dictionary:
		var bmap: Dictionary = world.get("biomes_by_id") as Dictionary
		if bmap.has(biome_id):
			var bdef: Dictionary = bmap[biome_id] as Dictionary
			var n: String = str(bdef.get("name_vi", ""))
			if not n.is_empty():
				return n
	match biome_id:
		"plains_forest": return "Đồng bằng & Rừng"
		"rocky_hills": return "Đồi đá & Mỏ sâu"
		"desert_salt_flats": return "Sa mạc & Hồ muối"
		"swamp_wetlands": return "Đầm lầy & Bờ ẩm"
		"volcanic_belt": return "Vành đai Núi lửa"
		"polar_tundra": return "Vùng Cực lạnh"
		"polar_ice_cap": return "Chỏm Băng Cực"
		"boreal_taiga": return "Rừng Taiga"
		"savanna_steppe": return "Thảo nguyên"
		"tropical_jungle": return "Rừng Nhiệt đới"
		"coastal_shallows": return "Bờ biển & San hô"
		"deep_ocean": return "Đại dương Sâu"
		_: return biome_id


func _position_card(ui_pos: Vector2, logical_vp: Vector2, avoid_rects: Array = []) -> void:
	var vp: Vector2 = logical_vp if (logical_vp.x > 0.0 and logical_vp.y > 0.0) else Vector2(1280.0, 720.0)
	var content_w: float = CARD_WIDTH - 24.0
	if _title_lbl != null:
		_title_lbl.custom_minimum_size = Vector2(maxf(120.0, CARD_WIDTH - 96.0), 0.0)
	if _subtitle_lbl != null:
		_subtitle_lbl.custom_minimum_size = Vector2(maxf(120.0, CARD_WIDTH - 96.0), 0.0)
	if _extractors_lbl != null:
		_extractors_lbl.custom_minimum_size = Vector2(content_w, 0.0)
	if _stats_lbl != null:
		_stats_lbl.custom_minimum_size = Vector2(content_w, 0.0)
	custom_minimum_size = Vector2(CARD_WIDTH, 0.0)
	size = Vector2(CARD_WIDTH, 120.0)
	var min_sz: Vector2 = get_combined_minimum_size()
	var cw: float = clampf(min_sz.x, CARD_WIDTH, 320.0)
	var max_ch: float = minf(280.0, maxf(110.0, vp.y - 190.0))
	var ch: float = clampf(min_sz.y, 96.0, max_ch)
	set_deferred("size", Vector2(cw, ch))
	size = Vector2(cw, ch)

	var max_x: float = maxf(8.0, vp.x - cw - 8.0)
	var max_y: float = maxf(8.0, vp.y - ch - 8.0)
	var candidates: Array[Vector2] = [
		Vector2(clampf(ui_pos.x + OFFSET_DEFAULT.x, 8.0, max_x), clampf(ui_pos.y + OFFSET_DEFAULT.y, 8.0, max_y)),
		Vector2(clampf(ui_pos.x - cw - OFFSET_DEFAULT.x, 8.0, max_x), clampf(ui_pos.y + OFFSET_DEFAULT.y, 8.0, max_y)),
		Vector2(clampf(ui_pos.x + OFFSET_DEFAULT.x, 8.0, max_x), clampf(ui_pos.y - ch - OFFSET_DEFAULT.y, 8.0, max_y)),
		Vector2(clampf(ui_pos.x - cw - OFFSET_DEFAULT.x, 8.0, max_x), clampf(ui_pos.y - ch - OFFSET_DEFAULT.y, 8.0, max_y)),
	]
	if avoid_rects.is_empty():
		position = candidates[0]
		return

	var best_pos: Vector2 = candidates[0]
	var best_overlap: float = INF
	for cand: Vector2 in candidates:
		var crect := Rect2(cand, Vector2(cw, ch))
		var overlap_area: float = 0.0
		for rv: Variant in avoid_rects:
			if rv is Rect2:
				var inter: Rect2 = crect.intersection(rv as Rect2)
				if inter.size.x > 0.0 and inter.size.y > 0.0:
					overlap_area += inter.size.x * inter.size.y
		if overlap_area < best_overlap:
			best_overlap = overlap_area
			best_pos = cand
			if overlap_area <= 0.01:
				break
	position = best_pos
