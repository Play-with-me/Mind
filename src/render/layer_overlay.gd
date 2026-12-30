class_name LayerOverlay
extends Node2D

# Z=70..80 Tactical Overlays for MInd (Godot 4.8 Pixel Art)
# Implements DESIGN.md v1.1 §6.1, §6.2, §7.1, §7.4, §7.5:
# - Building Placement Preview (Zero Blind Actions) + Strict-Omni-In Slot Hints
# - PlayerDrone Build (10t) & Mine (6t) Dashed Range Rings
# - RTS Box-Select, Unit Selection Ellipses & Command Flags/Lines
# - T5 Radar 360° Scan Wedge (Z=70) & Wave Direction Edge Arrows + D8 Countdown (Z=80)

const TopologyResolver := preload("res://src/render/topology_resolver.gd")

const TILE_SIZE: float = 32.0
const RADAR_SWEEP_PERIOD_S: float = 3.0
const CMD_VISUAL_DURATION_S: float = 1.2

const COL_VALID_FILL := Color(0.306, 0.557, 0.529, 0.25)   # #4E8E87 Nordic Patina Teal 25%
const COL_VALID_BORDER := Color(0.306, 0.557, 0.529, 0.92) # #4E8E87 Nordic Patina Teal 92%
const COL_INVALID_FILL := Color(0.784, 0.369, 0.329, 0.30) # #C85E54 Coral 30%
const COL_INVALID_BORDER := Color(0.784, 0.369, 0.329, 0.92) # #C85E54 Coral 92%
const COL_BOX_FILL := Color(0.784, 0.463, 0.329, 0.14)     # #C87654 Nordic Copper 14%
const COL_BOX_BORDER := Color(0.784, 0.463, 0.329, 0.92)   # #C87654 Nordic Copper 92%

const COL_POWER := Color("#E8B878")
const COL_TURRET := Color("#C85E54")
const COL_RADAR := Color("#4E8E87")
const COL_SUPPORT := Color("#7FB8D6")
const COL_SOLID_ARROW := Color("#EB9C49")
const COL_HOLD := Color("#E8EEF2")

var world: SimWorld = null
var camera: GameCamera = null

# Placement Preview state
var preview_building_id: String = ""
var preview_origin: Vector2i = Vector2i(-1, -1)
var preview_dir: int = 0
var preview_flipped: bool = false
var preview_layer_override: int = -1
var deconstruct_mode_active: bool = false
var drag_build_plans: Array[Dictionary] = []
var drag_cost_summary: Dictionary = {}

# Drone range ring visibility overrides
var show_drone_build_range: bool = false
var show_drone_mine_range: bool = false

# RTS selection & command visuals
var selection_box_active: bool = false
var selection_box_rect: Rect2 = Rect2()
var selected_unit_ids: Array[int] = []
var selected_radar_eid: int = -1

var _cmd_visuals: Array[Dictionary] = []
var _anim_time: float = 0.0
var _z80_node: _Z80OverlayNode = null
var _ui_font: Font = null


func _ready() -> void:
	z_index = 70
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists("res://assets/fonts/BeVietnamPro-SemiBold.ttf"):
		_ui_font = ResourceLoader.load("res://assets/fonts/BeVietnamPro-SemiBold.ttf") as Font
	_ensure_z80_node()


func set_world(p_world: SimWorld) -> void:
	world = p_world
	_ensure_z80_node()


func set_camera(p_camera: GameCamera) -> void:
	camera = p_camera


func set_placement_preview(building_id: String, origin: Vector2i, dir: int, flipped: bool = false, layer_override: int = -1) -> void:
	preview_building_id = building_id
	preview_origin = origin
	preview_dir = posmod(dir, 4)
	preview_flipped = flipped
	preview_layer_override = layer_override


func clear_placement_preview() -> void:
	preview_building_id = ""
	preview_origin = Vector2i(-1, -1)
	preview_layer_override = -1


func set_drag_build_path(plans: Array[Dictionary], cost_summary: Dictionary = {}) -> void:
	drag_build_plans.clear()
	for p: Dictionary in plans:
		drag_build_plans.append(p.duplicate())
	drag_cost_summary = cost_summary.duplicate(true)
	queue_redraw()


func clear_drag_build_path() -> void:
	if drag_build_plans.is_empty() and drag_cost_summary.is_empty():
		return
	drag_build_plans.clear()
	drag_cost_summary.clear()
	queue_redraw()


func set_selection_box(active: bool, world_rect: Rect2 = Rect2()) -> void:
	selection_box_active = active
	selection_box_rect = world_rect


func set_selected_units(unit_ids: Array[int]) -> void:
	selected_unit_ids = unit_ids.duplicate()


func add_rts_command_visual(
	cmd_type: String,
	target_pos: Vector2,
	source_positions: Array[Vector2] = [],
	target_entity_id: int = -1
) -> void:
	_cmd_visuals.append({
		"cmd_type": cmd_type,
		"target_pos": target_pos,
		"source_positions": source_positions.duplicate(),
		"target_entity_id": target_entity_id,
		"ttl": CMD_VISUAL_DURATION_S,
	})


func _ensure_z80_node() -> void:
	if _z80_node != null and is_instance_valid(_z80_node):
		return
	_z80_node = _Z80OverlayNode.new()
	_z80_node.name = "SpatialAlertsZ80"
	_z80_node.z_index = 10 # 70 + 10 = Z=80
	_z80_node.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_z80_node.draw_callback = _draw_z80_alerts
	add_child(_z80_node)


func _process(delta: float) -> void:
	_anim_time += delta
	var i: int = _cmd_visuals.size() - 1
	while i >= 0:
		var item: Dictionary = _cmd_visuals[i]
		var ttl: float = float(item["ttl"]) - delta
		if ttl <= 0.0:
			_cmd_visuals.remove_at(i)
		else:
			item["ttl"] = ttl
			_cmd_visuals[i] = item
		i -= 1

	queue_redraw()
	if _z80_node != null:
		_z80_node.queue_redraw()


# ==============================================================================
# Z=70 OVERLAYS
# ==============================================================================
func _draw() -> void:
	if world == null:
		return

	_draw_radar_sweeps()
	_draw_drone_ranges()
	_draw_rts_selection_and_commands()
	if not drag_build_plans.is_empty():
		_draw_drag_build_path()
	else:
		_draw_placement_preview()


func _draw_placement_preview() -> void:
	if preview_building_id.is_empty() or preview_origin.x < 0 or preview_origin.y < 0:
		return
	if preview_building_id == "gravel_road":
		var tile_rect := Rect2(Vector2(preview_origin) * TILE_SIZE, Vector2(TILE_SIZE, TILE_SIZE))
		var valid_g: bool = world.grid.in_bounds(preview_origin) and not world.grid.is_rock_wall_tile(preview_origin) and not world.grid.is_water_tile(preview_origin) and not world.grid.is_lava_tile(preview_origin) and int(world.core_inventory.get("gravel", 0)) >= 1
		draw_rect(tile_rect, COL_VALID_FILL if valid_g else COL_INVALID_FILL)
		draw_rect(tile_rect, COL_VALID_BORDER if valid_g else COL_INVALID_BORDER, false, 1.5)
		return
	if not world.buildings_by_id.has(preview_building_id):
		return

	var def: Dictionary = world.buildings_by_id[preview_building_id] as Dictionary
	var size: Vector2i = _parse_size(def.get("size", 1))
	var resolved_layer: int = preview_layer_override if preview_layer_override >= 0 else int(def.get("layer", SimWorld.Layer.LAYER_GROUND))
	var check: Dictionary = world.can_place_building(preview_building_id, preview_origin, preview_dir, preview_layer_override)
	var ok: bool = bool(check.get("ok", false))
	var blocked_list: Array = check.get("blocked_tiles", []) as Array
	var blocked_set: Dictionary = {}
	for t_var: Variant in blocked_list:
		blocked_set[t_var as Vector2i] = true

	# Draw footprint tiles (1x1..5x5)
	for dy: int in range(size.y):
		for dx: int in range(size.x):
			var tile := Vector2i(preview_origin.x + dx, preview_origin.y + dy)
			var tile_rect := Rect2(Vector2(tile) * TILE_SIZE, Vector2(TILE_SIZE, TILE_SIZE))
			var tile_bad: bool = (not ok) and (blocked_set.is_empty() or blocked_set.has(tile))
			if tile_bad:
				draw_rect(tile_rect, COL_INVALID_FILL)
				draw_rect(tile_rect, COL_INVALID_BORDER, false, 1.5)
				draw_line(tile_rect.position + Vector2(3, 3), tile_rect.end - Vector2(3, 3), COL_INVALID_BORDER, 1.5)
				draw_line(tile_rect.position + Vector2(TILE_SIZE - 3, 3), tile_rect.position + Vector2(3, TILE_SIZE - 3), COL_INVALID_BORDER, 1.5)
			else:
				var fill_c: Color = COL_VALID_FILL if ok else Color(COL_INVALID_FILL, 0.14)
				var bord_c: Color = COL_VALID_BORDER if ok else Color(COL_INVALID_BORDER, 0.65)
				draw_rect(tile_rect, fill_c)
				draw_rect(tile_rect, bord_c, false, 1.5)

	var total_rect := Rect2(Vector2(preview_origin) * TILE_SIZE, Vector2(size) * TILE_SIZE)
	var center: Vector2 = total_rect.get_center()

	# Directional-out arrow (rotated by R)
	var ports: Dictionary = def.get("ports", {}) as Dictionary
	var out_mode: String = str(ports.get("output_mode", ""))
	if not out_mode.is_empty() and out_mode != "none" and out_mode != "pass_through_orthogonal":
		var outputs: Array = ports.get("outputs", []) as Array
		var is_fluid_out: bool = (resolved_layer == SimWorld.Layer.LAYER_FLUID)
		if not is_fluid_out and not outputs.is_empty():
			var o0: Dictionary = outputs[0] as Dictionary
			is_fluid_out = int(o0.get("layer", 1)) == SimWorld.Layer.LAYER_FLUID
		var dv: Vector2 = _dir_to_vec(preview_dir)
		var arrow_col: Color = COL_SUPPORT if is_fluid_out else COL_SOLID_ARROW
		var edge_pt: Vector2 = center + dv * (total_rect.size.x * 0.5 + 8.0)
		_draw_filled_arrow(edge_pt, dv, 8.0, arrow_col)

	if preview_layer_override == SimWorld.Layer.LAYER_FLUID:
		var lbl_font: Font = _ui_font if _ui_font != null else ThemeDB.fallback_font
		if lbl_font != null:
			var l_txt: String = "L0 NGẦM"
			var l_sz: Vector2 = lbl_font.get_string_size(l_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10)
			var l_pos := Vector2(center.x - l_sz.x * 0.5, total_rect.position.y - 6.0)
			draw_rect(Rect2(l_pos - Vector2(3.0, l_sz.y + 1.0), l_sz + Vector2(6.0, 4.0)), Color(0.071, 0.094, 0.125, 0.92))
			draw_rect(Rect2(l_pos - Vector2(3.0, l_sz.y + 1.0), l_sz + Vector2(6.0, 4.0)), COL_SUPPORT, false, 1.0)
			draw_string(lbl_font, l_pos, l_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, COL_SUPPORT)

	# Functional dashed radius circles
	var group: String = str(def.get("group", preview_building_id.substr(0, 1)))
	if preview_building_id in ["D2a", "D2b", "D4"]:
		var p_rad: float = float(def.get("power_range_tiles", 6.0)) * TILE_SIZE
		_draw_dashed_circle(center, p_rad, Color(COL_POWER, 0.85), 1.5, 6.0, 5.0)
		if def.has("wire_connect_range_tiles"):
			var w_rad: float = float(def.get("wire_connect_range_tiles", 8.0)) * TILE_SIZE
			_draw_dashed_circle(center, w_rad, Color(COL_POWER, 0.35), 1.0, 4.0, 6.0)
	elif group == "W" and preview_building_id != "W2":
		var t_rad: float = float(def.get("attack_range_tiles", def.get("vision_radius", 11.0))) * TILE_SIZE
		_draw_dashed_circle(center, t_rad, Color(COL_TURRET, 0.80), 1.5, 8.0, 5.0)
	elif preview_building_id == "T5":
		var r_rad: float = float(def.get("vision_radius", 28.0)) * TILE_SIZE
		_draw_dashed_circle(center, r_rad, Color(COL_RADAR, 0.70), 1.5, 10.0, 6.0)
	elif preview_building_id == "T9":
		var rep_rad: float = float(def.get("repair_radius_tiles", 9.0)) * TILE_SIZE
		_draw_dashed_circle(center, rep_rad, Color(COL_SUPPORT, 0.80), 1.5, 6.0, 5.0)
	elif preview_building_id == "T11":
		var sh_rad: float = float(def.get("shield_radius_tiles", 10.0)) * TILE_SIZE
		_draw_dashed_circle(center, sh_rad, Color(COL_SUPPORT, 0.85), 1.5, 8.0, 4.0)
	elif preview_building_id == "M12":
		var util: Dictionary = def.get("utility_effect", {}) as Dictionary
		var u_rad: float = float(util.get("radius_tiles", 8.0)) * TILE_SIZE
		_draw_dashed_circle(center, u_rad, Color(COL_SUPPORT, 0.75), 1.5, 6.0, 5.0)

	# Strict-Omni-In slot hints on adjacent machines/pipes/belts
	_draw_omni_in_slot_hints(def, preview_origin, size, resolved_layer)


func _draw_drag_build_path() -> void:
	if drag_build_plans.is_empty():
		return

	var valid_count: int = 0
	var computed_costs: Dictionary = {}
	var end_rect := Rect2()
	var queue_lookup: Dictionary = TopologyResolver.build_queue_lookup(world, drag_build_plans)

	for plan: Dictionary in drag_build_plans:
		var tile: Vector2i = plan.get("tile", plan.get("origin", Vector2i(-1, -1))) as Vector2i
		if tile.x < 0 or tile.y < 0:
			continue
		var size: Vector2i = _parse_size(plan.get("size", Vector2i.ONE))
		var tile_rect := Rect2(Vector2(tile) * TILE_SIZE, Vector2(size) * TILE_SIZE)
		end_rect = tile_rect

		var is_valid: bool = bool(plan.get("valid", true))
		var is_junction: bool = bool(plan.get("is_auto_junction", false))
		var bid: String = str(plan.get("building_id", "V4" if is_junction else preview_building_id))
		var dir: int = posmod(int(plan.get("dir", preview_dir)), 4)

		if is_valid:
			valid_count += 1
			draw_rect(tile_rect, COL_VALID_FILL)
			draw_rect(tile_rect, COL_VALID_BORDER, false, 1.5)
			if not bid.is_empty() and bid != "gravel_road" and world.buildings_by_id.has(bid):
				var b_def: Dictionary = world.buildings_by_id[bid] as Dictionary
				var raw_cost: Variant = b_def.get("build_cost", b_def.get("cost", {}))
				if raw_cost is Dictionary:
					for rk_var: Variant in (raw_cost as Dictionary).keys():
						var rk: String = str(rk_var)
						computed_costs[rk] = int(computed_costs.get(rk, 0)) + int((raw_cost as Dictionary)[rk_var])
			elif bid == "gravel_road":
				computed_costs["gravel"] = int(computed_costs.get("gravel", 0)) + 1
		else:
			draw_rect(tile_rect, COL_INVALID_FILL)
			draw_rect(tile_rect, COL_INVALID_BORDER, false, 1.5)
			draw_line(tile_rect.position + Vector2(4, 4), tile_rect.end - Vector2(4, 4), COL_INVALID_BORDER, 1.5)
			draw_line(tile_rect.position + Vector2(tile_rect.size.x - 4, 4), tile_rect.position + Vector2(4, tile_rect.size.y - 4), COL_INVALID_BORDER, 1.5)

		var center: Vector2 = tile_rect.get_center()
		var is_fluid: bool = false
		if plan.has("layer"):
			is_fluid = int(plan.get("layer", SimWorld.Layer.LAYER_GROUND)) == SimWorld.Layer.LAYER_FLUID
		elif not bid.is_empty() and world.buildings_by_id.has(bid):
			is_fluid = int((world.buildings_by_id[bid] as Dictionary).get("layer", SimWorld.Layer.LAYER_GROUND)) == SimWorld.Layer.LAYER_FLUID

		if is_junction:
			var badge_col: Color = (COL_SUPPORT if is_fluid else COL_SOLID_ARROW) if is_valid else COL_INVALID_BORDER
			var badge_rect := Rect2(center - Vector2(8.0, 8.0), Vector2(16.0, 16.0))
			draw_rect(badge_rect, Color(0.071, 0.094, 0.125, 0.92))
			draw_rect(badge_rect, badge_col, false, 1.5)
			draw_line(center - Vector2(5.0, 0.0), center + Vector2(5.0, 0.0), badge_col, 2.5)
			draw_line(center - Vector2(0.0, 5.0), center + Vector2(0.0, 5.0), badge_col, 2.5)
			# Subtle V4 overpass tag
			var tag_font: Font = _ui_font if _ui_font != null else ThemeDB.fallback_font
			if tag_font != null:
				draw_string(tag_font, tile_rect.position + Vector2(2.0, 9.0), "V4", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, badge_col)
		else:
			var arrow_col: Color = (COL_SUPPORT if is_fluid else COL_SOLID_ARROW) if is_valid else COL_INVALID_BORDER
			if is_valid and bid in ["V1", "V3", "V12"]:
				var b_topo: Dictionary = TopologyResolver.resolve_belt_shape(world, tile, bid, dir, true, queue_lookup)
				_draw_preview_topology_rails(center, dir, b_topo, arrow_col)
			elif is_valid and bid in ["V8a", "V8b", "V13"]:
				var p_topo: Dictionary = TopologyResolver.resolve_pipe_shape(world, tile, bid, dir, str(plan.get("fluid_id", "")), true, queue_lookup)
				_draw_preview_topology_rails(center, dir, p_topo, arrow_col)
			if is_valid and bid == "V6":
				_draw_preview_v6_span(tile, dir, SimWorld.Layer.LAYER_FLUID if is_fluid else SimWorld.Layer.LAYER_GROUND, queue_lookup, arrow_col)
			_draw_filled_arrow(center, _dir_to_vec(dir), 6.5, arrow_col)

	if end_rect.size == Vector2.ZERO:
		return

	var costs: Dictionary = {}
	if drag_cost_summary.has("costs") and drag_cost_summary["costs"] is Dictionary:
		costs = drag_cost_summary["costs"] as Dictionary
	elif not drag_cost_summary.is_empty():
		for k_var: Variant in drag_cost_summary.keys():
			var k: String = str(k_var)
			if k in ["affordable", "valid_count", "total_count", "costs", "text"]:
				continue
			costs[k] = int(drag_cost_summary[k_var])
	if costs.is_empty():
		costs = computed_costs

	var affordable: bool = true
	if drag_cost_summary.has("affordable"):
		affordable = bool(drag_cost_summary["affordable"])
	elif not world.sandbox_mode:
		for rk_var: Variant in costs.keys():
			var rk: String = str(rk_var)
			if int(world.core_inventory.get(rk, 0)) < int(costs[rk_var]):
				affordable = false
				break

	var total_count: int = int(drag_cost_summary.get("total_count", drag_build_plans.size()))
	var eff_valid: int = int(drag_cost_summary.get("valid_count", valid_count))
	var count_str: String = "%d ô" % total_count if eff_valid == total_count else "%d/%d ô" % [eff_valid, total_count]
	var cost_parts: Array[String] = []
	for rk_var: Variant in costs.keys():
		var rk: String = str(rk_var)
		var amt: int = int(costs[rk_var])
		if amt <= 0:
			continue
		var label: String = rk
		if world.resources_by_id.has(rk):
			var rdef: Dictionary = world.resources_by_id[rk] as Dictionary
			label = str(rdef.get("name_vi", rdef.get("name", rk)))
		cost_parts.append("%d %s" % [amt, label])

	var pill_text: String = count_str if cost_parts.is_empty() else "%s · %s" % [count_str, ", ".join(cost_parts)]
	var pill_col: Color = COL_RADAR
	if not affordable or eff_valid == 0:
		pill_col = Color("#C85E54")
	elif eff_valid < total_count:
		pill_col = COL_SOLID_ARROW

	var font: Font = _ui_font if _ui_font != null else ThemeDB.fallback_font
	if font != null:
		var font_size: int = 12
		var text_sz: Vector2 = font.get_string_size(pill_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var pad := Vector2(8.0, 4.0)
		var pill_pos: Vector2 = end_rect.position + Vector2(end_rect.size.x + 8.0, -2.0)
		var pill_rect := Rect2(pill_pos, text_sz + pad * 2.0)
		draw_rect(pill_rect, Color(0.071, 0.094, 0.125, 0.94))
		draw_rect(pill_rect, pill_col, false, 1.5)
		draw_string(font, pill_pos + Vector2(pad.x, pad.y + text_sz.y - 2.0), pill_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, pill_col)


func _draw_preview_topology_rails(center: Vector2, dir: int, topo: Dictionary, col: Color) -> void:
	var rail_col := Color(col.r, col.g, col.b, 0.72)
	var half: float = TILE_SIZE * 0.5
	var has_back: bool = bool(topo.get("has_back", false))
	var has_left: bool = bool(topo.get("has_left", false))
	var has_right: bool = bool(topo.get("has_right", false))
	var fwd_pt: Vector2 = center + _dir_to_vec(dir) * half
	draw_line(center, fwd_pt, rail_col, 2.5)
	if has_back:
		draw_line(center, center + _dir_to_vec(SimPorts.opposite_dir(dir)) * half, rail_col, 2.5)
	if has_left:
		draw_line(center, center + _dir_to_vec(SimPorts.left_dir(dir)) * half, rail_col, 2.5)
	if has_right:
		draw_line(center, center + _dir_to_vec(SimPorts.right_dir(dir)) * half, rail_col, 2.5)


func _draw_preview_v6_span(origin: Vector2i, dir: int, layer: int, queue_lookup: Dictionary, col: Color) -> void:
	var d_vec: Vector2i = SimPorts.dir_to_vec(dir)
	var target_tile := Vector2i(-1, -1)
	for step_d: int in range(1, TopologyResolver.MAX_BRIDGE_SPAN + 1):
		var check_tile: Vector2i = origin + d_vec * step_d
		if not world.grid.in_bounds(check_tile):
			break
		if world.grid.is_rock_wall_tile(check_tile):
			break
		var eid: int = world.grid.get_entity_at(check_tile, layer)
		if eid != -1 and world.entities.has(eid):
			var c_ent: Dictionary = world.entities[eid] as Dictionary
			if str(c_ent.get("building_id", "")) == "V6" and posmod(int(c_ent.get("dir", 0)), 4) == dir:
				target_tile = check_tile
				break
		var key3 := Vector3i(check_tile.x, check_tile.y, layer)
		if queue_lookup.has(key3):
			var q: Dictionary = queue_lookup[key3] as Dictionary
			if str(q.get("building_id", "")) == "V6" and posmod(int(q.get("dir", 0)), 4) == dir:
				target_tile = check_tile
				break
	if target_tile.x < 0:
		return
	var p0: Vector2 = (Vector2(origin) + Vector2(0.5, 0.5)) * TILE_SIZE
	var p1: Vector2 = (Vector2(target_tile) + Vector2(0.5, 0.5)) * TILE_SIZE
	var span_v: Vector2 = p1 - p0
	var span_len: float = span_v.length()
	if span_len <= 1.0:
		return
	var dir_n: Vector2 = span_v / span_len
	var dist: float = 0.0
	var beam_col := Color(col.r, col.g, col.b, 0.85)
	while dist < span_len:
		var seg_end: float = minf(dist + 6.0, span_len)
		draw_line(p0 + dir_n * dist, p0 + dir_n * seg_end, beam_col, 2.0)
		dist += 10.0


func _draw_omni_in_slot_hints(preview_def: Dictionary, origin: Vector2i, size: Vector2i, resolved_layer: int = -1) -> void:
	var p_layer: int = resolved_layer if resolved_layer >= 0 else int(preview_def.get("layer", SimWorld.Layer.LAYER_GROUND))
	var seen_neighbors: Dictionary = {}

	for side_dir: int in range(4):
		var step: Vector2i = _dir_to_tile_step(side_dir)
		var count: int = size.y if (side_dir == 0 or side_dir == 2) else size.x
		for k: int in range(count):
			var edge_tile: Vector2i
			match side_dir:
				0: edge_tile = Vector2i(origin.x + size.x - 1, origin.y + k)
				1: edge_tile = Vector2i(origin.x + k, origin.y + size.y - 1)
				2: edge_tile = Vector2i(origin.x, origin.y + k)
				_: edge_tile = Vector2i(origin.x + k, origin.y)

			var nb_tile: Vector2i = edge_tile + step
			if not world.grid.in_bounds(nb_tile):
				continue

			# Check matching layer entity on neighbor tile (and ground machines when placing L0 pipe)
			var nb_eid: int = world.grid.get_entity_at(nb_tile, p_layer)
			if nb_eid == -1 and p_layer == SimWorld.Layer.LAYER_FLUID:
				nb_eid = world.grid.get_entity_at(nb_tile, SimWorld.Layer.LAYER_GROUND)
			if nb_eid == -1:
				continue

			var nb_ent: Dictionary = world.get_entity(nb_eid)
			var nb_bid: String = str(nb_ent.get("building_id", ""))
			var nb_def: Dictionary = world.buildings_by_id.get(nb_bid, {}) as Dictionary
			var nb_ports: Dictionary = nb_def.get("ports", {}) as Dictionary
			var in_mode: String = str(nb_ports.get("input_mode", "none"))
			if in_mode == "none" and str(nb_ports.get("output_mode", "none")) == "none":
				continue

			var key := "%d_%s" % [nb_eid, str(nb_tile)]
			if seen_neighbors.has(key):
				continue
			seen_neighbors[key] = true

			var compatible: bool = _check_port_compatibility(preview_def, nb_def, nb_ent, p_layer)
			var boundary_px: Vector2 = (Vector2(edge_tile) + Vector2(0.5, 0.5)) * TILE_SIZE + Vector2(step) * (TILE_SIZE * 0.5)
			if compatible:
				var hint_col: Color = COL_SUPPORT if p_layer == SimWorld.Layer.LAYER_FLUID else COL_RADAR
				_draw_filled_arrow(boundary_px, Vector2(step), 5.0, hint_col)
			else:
				draw_line(boundary_px - Vector2(4, 4), boundary_px + Vector2(4, 4), COL_INVALID_BORDER, 2.0)
				draw_line(boundary_px + Vector2(-4, 4), boundary_px + Vector2(4, -4), COL_INVALID_BORDER, 2.0)


func _check_port_compatibility(preview_def: Dictionary, nb_def: Dictionary, nb_ent: Dictionary, resolved_layer: int = -1) -> bool:
	var p_layer: int = resolved_layer if resolved_layer >= 0 else int(preview_def.get("layer", SimWorld.Layer.LAYER_GROUND))
	var nb_layer: int = int(nb_def.get("layer", SimWorld.Layer.LAYER_GROUND))
	if p_layer == SimWorld.Layer.LAYER_FLUID:
		if nb_layer == SimWorld.Layer.LAYER_FLUID:
			# Prevent incompatible acid fluid into ceramic V8a
			var f_id: String = str(nb_ent.get("fluid_id", ""))
			if str(preview_def.get("building_id", "")) == "V8a" and f_id in ["acid", "electrolyte"]:
				return false
			return true
		# Check if ground building accepts/outputs any fluid
		if nb_def.has("required_fluid_input") or nb_def.has("required_fluid_inputs") or nb_def.has("optional_boost_fluids") or nb_def.has("fluid_output_id"):
			return true
		var ports: Dictionary = nb_def.get("ports", {}) as Dictionary
		for o_var: Variant in (ports.get("outputs", []) as Array):
			if int((o_var as Dictionary).get("layer", 1)) == SimWorld.Layer.LAYER_FLUID:
				return true
		return false
	else:
		return nb_layer == SimWorld.Layer.LAYER_GROUND


func _draw_drone_ranges() -> void:
	if world.drone == null or not world.drone.alive:
		return
	var drone_pos: Vector2 = world.drone.position
	var building_active: bool = show_drone_build_range or not preview_building_id.is_empty() or not drag_build_plans.is_empty() or deconstruct_mode_active
	var mining_active: bool = show_drone_mine_range or (world.drone.mine_tile.x >= 0 and world.drone.mine_tile.y >= 0)

	if building_active:
		var build_r_px: float = PlayerDrone.BUILD_RANGE_TILES * TILE_SIZE
		_draw_dashed_circle(drone_pos, build_r_px, Color(COL_BOX_BORDER, 0.42), 1.5, 8.0, 6.0)
	if mining_active:
		var mine_r_px: float = PlayerDrone.MINE_RANGE_TILES * TILE_SIZE
		_draw_dashed_circle(drone_pos, mine_r_px, Color(COL_POWER, 0.42), 1.5, 6.0, 5.0)


func _draw_rts_selection_and_commands() -> void:
	# 1. Drag Box-Select rectangle (brass #C69B53 1.5px border, 14% fill)
	if selection_box_active:
		draw_rect(selection_box_rect, COL_BOX_FILL)
		draw_rect(selection_box_rect, COL_BOX_BORDER, false, 1.5)

	# 2. Unit selection ellipses (patina #4E8E87) & thin HP bars
	if world.combat_system != null and not selected_unit_ids.is_empty():
		var unit_lookup: Dictionary = _get_friendly_units_by_id()
		for uid: int in selected_unit_ids:
			if not unit_lookup.has(uid):
				continue
			var u: Dictionary = unit_lookup[uid] as Dictionary
			var pos: Vector2 = u.get("position", Vector2.ZERO) as Vector2
			var size_px: float = float(u.get("size_px", 20.0))
			_draw_ellipse_outline(pos + Vector2(0, size_px * 0.35), size_px * 0.65, size_px * 0.35, COL_RADAR, 1.5)

			var hp: float = float(u.get("hp", 100.0))
			var max_hp: float = maxf(1.0, float(u.get("max_hp", 100.0)))
			var ratio: float = clampf(hp / max_hp, 0.0, 1.0)
			var bar_rect := Rect2(pos - Vector2(size_px * 0.5, size_px * 0.65), Vector2(size_px, 2.0))
			draw_rect(bar_rect, Color("#1A2129"))
			draw_rect(Rect2(bar_rect.position, Vector2(size_px * ratio, 2.0)), COL_RADAR)

	# 3. Persistent R2 Rally lines (from combat_system.robot_stations.rally_points or get_rally_points)
	if world.combat_system != null:
		var rs_prop: Variant = (world.combat_system as Object).get("robot_stations")
		if rs_prop is Object:
			var r_dict: Variant = (rs_prop as Object).get("rally_points")
			if r_dict is Dictionary:
				for r2_eid_var: Variant in (r_dict as Dictionary).keys():
					var r2_eid: int = int(r2_eid_var)
					var ent: Dictionary = world.get_entity(r2_eid)
					if ent.is_empty():
						continue
					var org: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
					var sz: Vector2i = ent.get("size", Vector2i(2, 2)) as Vector2i
					var src: Vector2 = (Vector2(org) + Vector2(sz) * 0.5) * TILE_SIZE
					var dst: Vector2 = (r_dict as Dictionary)[r2_eid_var] as Vector2
					draw_dashed_line(src, dst, Color(COL_RADAR, 0.65), 1.5, 6.0)
					_draw_rally_flag(dst, COL_RADAR)

	# 4. Transient RTS command flags/lines (1.2s fade)
	for cmd: Dictionary in _cmd_visuals:
		var alpha: float = clampf(float(cmd["ttl"]) / CMD_VISUAL_DURATION_S, 0.0, 1.0)
		var cmd_type: String = str(cmd["cmd_type"])
		var target_pos: Vector2 = cmd["target_pos"] as Vector2
		var col: Color = _rts_command_color(cmd_type)
		var faded := Color(col, alpha)

		for src_var: Variant in (cmd["source_positions"] as Array):
			var src_p: Vector2 = src_var as Vector2
			draw_dashed_line(src_p, target_pos, Color(col, alpha * 0.55), 1.0, 5.0)

		match cmd_type:
			"attack_target":
				draw_arc(target_pos, 10.0, 0.0, TAU, 16, faded, 1.5)
				draw_line(target_pos - Vector2(13, 0), target_pos + Vector2(13, 0), faded, 1.5)
				draw_line(target_pos - Vector2(0, 13), target_pos + Vector2(0, 13), faded, 1.5)
			"hold":
				draw_rect(Rect2(target_pos - Vector2(7, 7), Vector2(14, 14)), faded, false, 1.5)
			_:
				_draw_rally_flag(target_pos, faded)
				draw_arc(target_pos, (1.0 - alpha) * 18.0 + 4.0, 0.0, TAU, 16, Color(col, alpha * 0.7), 1.5)


func _draw_radar_sweeps() -> void:
	for ent_var: Variant in world.entities.values():
		var ent: Dictionary = ent_var as Dictionary
		if str(ent.get("building_id", "")) != "T5":
			continue
		var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
		if world.fog != null and world.fog.get_state(origin) == FogOfWar.UNEXPLORED:
			continue
		var size: Vector2i = ent.get("size", Vector2i(2, 2)) as Vector2i
		var center: Vector2 = (Vector2(origin) + Vector2(size) * 0.5) * TILE_SIZE
		var rad_px: float = float(ent.get("vision_radius", 28)) * TILE_SIZE

		var angle: float = fposmod((_anim_time / RADAR_SWEEP_PERIOD_S) * TAU, TAU)
		var wedge_arc: float = deg_to_rad(32.0)
		var pts := PackedVector2Array([center])
		var steps: int = 8
		for s: int in range(steps + 1):
			var a: float = angle - wedge_arc * (float(s) / float(steps))
			pts.append(center + Vector2(cos(a), sin(a)) * rad_px)
		draw_colored_polygon(pts, Color(COL_RADAR, 0.18))
		draw_line(center, center + Vector2(cos(angle), sin(angle)) * rad_px, Color(COL_RADAR, 0.45), 1.5)

		if int(ent.get("entity_id", -1)) == selected_radar_eid:
			_draw_dashed_circle(center, rad_px, Color(COL_RADAR, 0.45), 1.5, 10.0, 6.0)


# ==============================================================================
# Z=80 SPATIAL ALERTS: WAVE EDGE ARROWS & D8 OVERHEAT COUNTDOWN
# ==============================================================================
func _draw_z80_alerts(canvas: CanvasItem) -> void:
	if world == null:
		return
	var vis_rect: Rect2 = camera.get_visible_world_rect(0.0) if camera != null else Rect2(0, 0, 1920, 1080)

	# 1. D8 Core Reactor Overheat countdown (9s..1s) + expanding pulse ring
	for ent_var: Variant in world.entities.values():
		var ent: Dictionary = ent_var as Dictionary
		if str(ent.get("building_id", "")) != "D8":
			continue
		var eid: int = int(ent.get("entity_id", -1))
		var warnings: Array[String] = world.get_building_warnings(eid)
		if not warnings.has("OVERHEAT") and float(ent.get("overheat_timer", 0.0)) <= 0.0:
			continue
		var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
		var size: Vector2i = ent.get("size", Vector2i(4, 4)) as Vector2i
		var center: Vector2 = (Vector2(origin) + Vector2(size) * 0.5) * TILE_SIZE
		var wave_r: float = fposmod(_anim_time * 90.0, 96.0) + 28.0
		canvas.draw_arc(center, wave_r, 0.0, TAU, 24, Color(COL_INVALID_BORDER, 0.75), 2.5)
		var sec_left: int = maxi(1, int(ceil(float(ent.get("overheat_countdown", 10.0 - float(ent.get("overheat_timer", 0.0)))))))
		var font: Font = _ui_font if _ui_font != null else ThemeDB.fallback_font
		if font != null:
			canvas.draw_string(font, center + Vector2(-12, -26), "%ds" % sec_left, HORIZONTAL_ALIGNMENT_CENTER, 32, 18, COL_INVALID_BORDER)

	# 2. Wave direction edge arrows from CombatSystem / T5 Radar
	if world.combat_system != null and world.combat_system.has_method("get_combat_snapshot"):
		var snap: Dictionary = world.combat_system.call("get_combat_snapshot") as Dictionary
		var wave_dir_v: Variant = snap.get("next_wave_direction", Vector2i.ZERO)
		var countdown: float = float(snap.get("wave_countdown", 999.0))
		var active_enemies: int = int(snap.get("active_enemies", 0))
		if (countdown <= 30.0 or active_enemies > 0) and wave_dir_v is Vector2i:
			var wdir_i: Vector2i = wave_dir_v as Vector2i
			if wdir_i != Vector2i.ZERO:
				var dir_f: Vector2 = Vector2(wdir_i).normalized()
				var vp_center: Vector2 = vis_rect.get_center()
				var half_ext: Vector2 = vis_rect.size * 0.5 - Vector2(48.0, 48.0)
				if half_ext.x > 0.0 and half_ext.y > 0.0:
					var tx: float = half_ext.x / maxf(0.001, absf(dir_f.x))
					var ty: float = half_ext.y / maxf(0.001, absf(dir_f.y))
					var edge_pos: Vector2 = vp_center + dir_f * minf(tx, ty)
					var pulse: float = 0.65 + 0.35 * sin(_anim_time * 6.0)
					var arrow_col := Color(COL_INVALID_BORDER if active_enemies > 0 else COL_SOLID_ARROW, pulse)
					_draw_filled_arrow_on(canvas, edge_pos, -dir_f, 14.0, arrow_col)


# ==============================================================================
# DRAWING & QUERY HELPERS
# ==============================================================================
func _get_friendly_units_by_id() -> Dictionary:
	var out: Dictionary = {}
	var units: Array = _get_combat_array(world.combat_system, "get_units_snapshot", "units")
	for u_var: Variant in units:
		var u: Dictionary = u_var as Dictionary
		var uid: int = int(u.get("unit_id", u.get("id", -1)))
		if uid != -1:
			out[uid] = u
	return out


func _get_combat_array(cs: Variant, method_name: String, prop_name: String) -> Array:
	if cs is Object:
		var obj: Object = cs as Object
		if obj.has_method(method_name):
			var res: Variant = obj.call(method_name)
			if res is Array:
				return res as Array
		var prop_val: Variant = obj.get(prop_name)
		if prop_val is Array:
			return prop_val as Array
		elif prop_val is Dictionary:
			return (prop_val as Dictionary).values()
	return []


func _rts_command_color(cmd_type: String) -> Color:
	match cmd_type:
		"move": return COL_SUPPORT
		"attack_move": return COL_SOLID_ARROW
		"attack_target": return COL_INVALID_BORDER
		"hold": return COL_HOLD
		"rally_default": return COL_RADAR
		_: return COL_SUPPORT


func _draw_rally_flag(pos: Vector2, col: Color) -> void:
	draw_line(pos, pos + Vector2(0, -16), col, 2.0)
	var pts := PackedVector2Array([
		pos + Vector2(0, -16),
		pos + Vector2(10, -12),
		pos + Vector2(0, -8),
	])
	draw_colored_polygon(pts, col)


func _draw_dashed_circle(
	center: Vector2,
	radius: float,
	col: Color,
	width: float = 1.5,
	dash_len: float = 6.0,
	gap_len: float = 5.0
) -> void:
	if radius <= 1.0:
		return
	var circumference: float = TAU * radius
	var step_len: float = maxf(2.0, dash_len + gap_len)
	var count: int = maxi(8, int(floor(circumference / step_len)))
	var dash_ratio: float = clampf(dash_len / step_len, 0.1, 0.9)
	var step_rad: float = TAU / float(count)
	for i: int in range(count):
		var a0: float = float(i) * step_rad
		var a1: float = a0 + step_rad * dash_ratio
		draw_arc(center, radius, a0, a1, 3, col, width)


func _draw_ellipse_outline(center: Vector2, rx: float, ry: float, col: Color, width: float) -> void:
	var segs: int = 16
	var pts := PackedVector2Array()
	for i: int in range(segs + 1):
		var a: float = (float(i) / float(segs)) * TAU
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(pts, col, width)


func _draw_filled_arrow(center: Vector2, fwd: Vector2, size_px: float, col: Color) -> void:
	_draw_filled_arrow_on(self, center, fwd, size_px, col)


func _draw_filled_arrow_on(canvas: CanvasItem, center: Vector2, fwd: Vector2, size_px: float, col: Color) -> void:
	var perp := Vector2(-fwd.y, fwd.x)
	var pts := PackedVector2Array([
		center + fwd * size_px,
		center - fwd * size_px * 0.65 + perp * size_px * 0.75,
		center - fwd * size_px * 0.65 - perp * size_px * 0.75,
	])
	canvas.draw_colored_polygon(pts, col)


func _dir_to_vec(dir: int) -> Vector2:
	match posmod(dir, 4):
		0: return Vector2(1.0, 0.0)
		1: return Vector2(0.0, 1.0)
		2: return Vector2(-1.0, 0.0)
		_: return Vector2(0.0, -1.0)


func _dir_to_tile_step(dir: int) -> Vector2i:
	match posmod(dir, 4):
		0: return Vector2i(1, 0)
		1: return Vector2i(0, 1)
		2: return Vector2i(-1, 0)
		_: return Vector2i(0, -1)


func _parse_size(raw_size: Variant) -> Vector2i:
	if raw_size is Vector2i:
		return raw_size as Vector2i
	if raw_size is int or raw_size is float:
		var s: int = maxi(1, int(raw_size))
		return Vector2i(s, s)
	if raw_size is Array:
		var arr: Array = raw_size as Array
		if arr.size() >= 2:
			return Vector2i(maxi(1, int(arr[0])), maxi(1, int(arr[1])))
		if arr.size() == 1:
			var s: int = maxi(1, int(arr[0]))
			return Vector2i(s, s)
	return Vector2i.ONE


class _Z80OverlayNode:
	extends Node2D
	var draw_callback: Callable

	func _draw() -> void:
		if draw_callback.is_valid():
			draw_callback.call(self)
