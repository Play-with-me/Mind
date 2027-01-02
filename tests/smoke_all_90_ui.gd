extends SceneTree

# Upgrade #3 — All-90-Building Inspector + BuildBar Smoke Test @ 100% / 115% / 130%
# Strictly headless; NEVER touches user://savegame.json or user://settings.cfg or src/.
# Run: godot --headless --path c:\MInd --script res://tests/smoke_all_90_ui.gd

const UI_SCALES: Array[float] = [1.0, 1.15, 1.30]
const GROUPS: Array[String] = ["K", "V", "M", "D", "T", "W", "R", "C"]
const VIEWPORT_SIZE: Vector2 = Vector2(1280.0, 720.0)

var _main: Node = null
var _passed: int = 0
var _failed: int = 0
var _failures: Array[String] = []


func _init() -> void:
	print("=== SMOKE ALL 90 UI (Inspector + BuildBar) ===")
	call_deferred("_run_all")


func _run_all() -> void:
	root.size = Vector2i(int(VIEWPORT_SIZE.x), int(VIEWPORT_SIZE.y))

	var packed: PackedScene = load("res://src/ui/main.tscn") as PackedScene
	if packed == null:
		_record("Boot main.tscn", false, "Failed to load res://src/ui/main.tscn")
		_finish()
		return

	_main = packed.instantiate()
	root.add_child(_main)
	await process_frame
	await process_frame

	_main.call("start_new_game", true, 42)
	await process_frame
	await process_frame

	var world: SimWorld = _main.get("world") as SimWorld
	var inspector: Control = _main.get("inspector") as Control
	var build_bar: Control = _main.get("build_bar") as Control

	if world == null or inspector == null or build_bar == null:
		_record("Sandbox Init", false, "Missing world/inspector/build_bar references")
		_finish()
		return

	_check_build_bar_all_8_tabs(world, build_bar)
	await _check_inspector_all_90(world, inspector)

	_finish()


func _record(name: String, ok: bool, detail: String) -> void:
	if ok:
		_passed += 1
		print("[PASS] %s — %s" % [name, detail])
	else:
		_failed += 1
		var msg: String = "%s — %s" % [name, detail]
		_failures.append(msg)
		print("[FAIL] %s" % msg)


func _finish() -> void:
	if _main != null and is_instance_valid(_main):
		_main.queue_free()
		_main = null
	await process_frame
	await process_frame
	var orphans: float = Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)
	print("[ORPHANS] Performance.OBJECT_ORPHAN_NODE_COUNT = %.0f" % orphans)
	print("=== SUMMARY: %d passed, %d failed ===" % [_passed, _failed])
	if not _failures.is_empty():
		for f: String in _failures:
			print("  FAIL: %s" % f)
	quit(0 if _failed == 0 else 1)


func _set_main_ui_scale(s: float) -> void:
	_main.set("_ui_scale", s)
	var ui_root: Control = _main.get("_ui_root") as Control
	if ui_root != null:
		ui_root.scale = Vector2(s, s)
	var build_bar: Control = _main.get("build_bar") as Control
	if build_bar != null and build_bar.has_method("set_ui_scale"):
		build_bar.call("set_ui_scale", s)
	_main.call("_relayout_ui")


func _check_build_bar_all_8_tabs(world: SimWorld, build_bar: Control) -> void:
	_set_main_ui_scale(1.0)
	var accessible: Dictionary = {}
	var tab_x_by_group: Dictionary = {} # gid -> Array[float]
	var max_bar_h: float = 0.0
	var errors: Array[String] = []
	var tab_buttons: Dictionary = build_bar.get("_tab_buttons") as Dictionary

	for gid: String in GROUPS:
		build_bar.call("_select_group", gid)
		build_bar.call("update_layout_for_viewport", VIEWPORT_SIZE)
		max_bar_h = maxf(max_bar_h, build_bar.size.y)

		var entries: Array = build_bar.get("_slot_entries") as Array
		for e_var: Variant in entries:
			var e: Dictionary = e_var as Dictionary
			var bid: String = str(e.get("bid", ""))
			if not bid.is_empty() and bid != "gravel_road":
				accessible[bid] = true

		for track_gid: String in ["V", "R", "C"]:
			if tab_buttons.has(track_gid):
				var tb: Button = tab_buttons[track_gid] as Button
				var arr: Array = tab_x_by_group.get(track_gid, []) as Array
				arr.append(tb.global_position.x)
				tab_x_by_group[track_gid] = arr

	var pool_ids: Array = world.buildings_by_id.keys()
	var missing: Array[String] = []
	for bid_var: Variant in pool_ids:
		var bid: String = str(bid_var)
		if not accessible.has(bid):
			missing.append(bid)

	if not missing.is_empty():
		errors.append("Missing buildings in BuildBar: %s" % str(missing))
	if max_bar_h > 132.0:
		errors.append("BuildBar height %.1f > 132.0" % max_bar_h)

	var drift_summary: Array[String] = []
	for track_gid: String in ["V", "R", "C"]:
		var xs: Array = tab_x_by_group.get(track_gid, []) as Array
		if xs.is_empty():
			errors.append("Tab %s missing from _tab_buttons" % track_gid)
			continue
		var min_x: float = float(xs[0])
		var max_x: float = float(xs[0])
		for x_var: Variant in xs:
			min_x = minf(min_x, float(x_var))
			max_x = maxf(max_x, float(x_var))
		var drift: float = max_x - min_x
		drift_summary.append("%s:%.1fpx" % [track_gid, drift])
		if drift > 2.0:
			errors.append("Tab %s X-drift %.2fpx > 2.0px" % [track_gid, drift])

	_record(
		"BuildBar 8 Tabs @1280x720",
		errors.is_empty(),
		"accessible=%d/%d max_h=%.1f tab_drift=[%s] errors=%d %s" % [
			accessible.size(), pool_ids.size(), max_bar_h, ", ".join(drift_summary), errors.size(), "; ".join(errors)
		]
	)


func _clear_rect(w: SimWorld, origin: Vector2i, sz: Vector2i) -> void:
	var grass_idx: int = 0
	for i: int in range(w.grid.biome_ids.size()):
		if w.grid.biome_ids[i] == "plains_forest":
			grass_idx = i
			break
	for dy: int in range(sz.y):
		for dx: int in range(sz.x):
			var t: Vector2i = origin + Vector2i(dx, dy)
			if not w.grid.in_bounds(t):
				continue
			w.grid.set_rock_wall(t, false)
			w.grid.set_pontoon(t, false)
			w.grid.set_water_depth(t, false, false)
			w.grid.set_deposit(t, "")
			w.grid.set_biome_index(t, grass_idx)
			w.grid.set_gravel_road(t, false)
			# Clear any previously placed non-core entities on this test strip
			for layer: int in range(3):
				var oeid: int = w.grid.get_entity_at(t, layer)
				if oeid != -1 and oeid != w.core_entity_id:
					w.destroy_entity(oeid)
	w.grid.recompute_wall_darkness()


func _place_for_inspect(w: SimWorld, bid: String, spot: Vector2i) -> int:
	if bid == "C1":
		return w.core_entity_id

	var def: Dictionary = w.buildings_by_id.get(bid, {}) as Dictionary
	var bsize: int = 1
	var sz_var: Variant = def.get("size", 1)
	if sz_var is Array and (sz_var as Array).size() >= 2:
		bsize = maxi(int((sz_var as Array)[0]), int((sz_var as Array)[1]))
	else:
		bsize = maxi(1, int(sz_var))

	var placement: Dictionary = def.get("placement", {}) as Dictionary
	var terrain: Array = placement.get("terrain", []) as Array
	var req_dep: bool = bool(placement.get("requires_deposit", false))
	var dep_tags: Array = placement.get("deposit_tags", []) as Array

	_clear_rect(w, spot - Vector2i(2, 2), Vector2i(bsize + 6, bsize + 6))

	# Configure terrain to match building contract
	if bid == "K10":
		for dy: int in range(bsize):
			for dx: int in range(bsize):
				w.grid.set_water_depth(spot + Vector2i(dx, dy), true, false)
				w.grid.set_deposit(spot + Vector2i(dx, dy), "crude_oil")
	elif bid == "V15":
		for dy: int in range(bsize):
			for dx: int in range(bsize):
				w.grid.set_water_depth(spot + Vector2i(dx, dy), true, false)
				w.grid.set_deposit(spot + Vector2i(dx, dy), "seawater")
	elif bid == "R7":
		for dy: int in range(bsize):
			w.grid.set_water_depth(spot + Vector2i(bsize, dy), true, false)
			w.grid.set_deposit(spot + Vector2i(bsize, dy), "seawater")
	elif terrain.has("water_edge") and not terrain.has("ground"):
		for dy: int in range(bsize):
			w.grid.set_deposit(spot + Vector2i(-1, dy), "water")
	elif terrain.has("lava_edge") and not terrain.has("ground"):
		for dy: int in range(bsize):
			w.grid.set_deposit(spot + Vector2i(-1, dy), "lava")
	elif terrain.has("shallow_water") and not terrain.has("ground"):
		for dy: int in range(bsize):
			for dx: int in range(bsize):
				w.grid.set_water_depth(spot + Vector2i(dx, dy), true, false)
				w.grid.set_deposit(spot + Vector2i(dx, dy), "seawater")

	if req_dep and bid != "K10":
		var dep_res: String = "iron_ore"
		if dep_tags.has("organic"):
			dep_res = "wood"
		elif dep_tags.has("hydrocarbon"):
			dep_res = "crude_oil"
		for dy: int in range(bsize):
			for dx: int in range(bsize):
				w.grid.set_deposit(spot + Vector2i(dx, dy), dep_res)

	var layer_override: int = int(def.get("layer", SimWorld.Layer.LAYER_GROUND))
	return w.execute_build_plan(bid, spot, SimWorld.Direction.EAST, layer_override)


func _check_transfer_buttons(node: Node, bid: String, s: float, errs: Array[String]) -> void:
	if node is Button:
		var btn: Button = node as Button
		if btn.visible and (btn.text == "+1" or btn.text == "+5" or btn.text == "Nạp +1" or btn.text == "Nạp +5"):
			var min_w: float = maxf(btn.custom_minimum_size.x, btn.size.x)
			if btn.text in ["+1", "+5"] and min_w < 36.0:
				errs.append("%s @%.0f%% btn '%s' min_w=%.1f < 36" % [bid, s * 100.0, btn.text, min_w])
			var sb_norm: StyleBox = btn.get_theme_stylebox("normal")
			var sb_hov: StyleBox = btn.get_theme_stylebox("hover")
			for pair: Array in [["normal", sb_norm], ["hover", sb_hov]]:
				if pair[1] is StyleBoxFlat:
					var sbf: StyleBoxFlat = pair[1] as StyleBoxFlat
					if sbf.content_margin_left > 4.0 or sbf.content_margin_right > 4.0:
						errs.append("%s @%.0f%% btn '%s' %s horiz pad (%.1f/%.1f) > 4.0" % [
							bid, s * 100.0, btn.text, str(pair[0]),
							sbf.content_margin_left, sbf.content_margin_right
						])
	for ch: Node in node.get_children():
		_check_transfer_buttons(ch, bid, s, errs)


func _check_inspector_all_90(world: SimWorld, inspector: Control) -> void:
	var bids: Array = world.buildings_by_id.keys()
	bids.sort()
	var test_spot: Vector2i = Vector2i(14, 14)
	var unplaceable: Array[String] = []
	var errors: Array[String] = []
	var checked_pairs: int = 0

	var title_lbl: Label = inspector.get("_title_lbl") as Label
	var hp_bar: ProgressBar = inspector.get("_hp_bar") as ProgressBar

	for bid_var: Variant in bids:
		var bid: String = str(bid_var)
		var eid: int = _place_for_inspect(world, bid, test_spot)
		if eid == -1:
			unplaceable.append(bid)
			errors.append("Unplaceable building: %s" % bid)
			continue
		if not world.entities.has(eid):
			# Terrain-only structures (e.g. V15 pontoon deck) set grid flags instead of spawning an entity
			if bid == "V15" and world.grid.is_pontoon_tile(test_spot):
				world.grid.set_pontoon(test_spot, false)
				checked_pairs += UI_SCALES.size()
				continue
			errors.append("Placed building %s returned non-entity eid=%d" % [bid, eid])
			continue

		for s: float in UI_SCALES:
			_set_main_ui_scale(s)
			inspector.call("inspect_entity", eid)
			await process_frame
			var logical_vp: Vector2 = VIEWPORT_SIZE / s
			var clamped_top: float = float(inspector.get("_clamped_top_px"))
			var max_bottom: float = float(inspector.get("_max_bottom_px"))
			var avail_h: float = maxf(120.0, max_bottom - clamped_top)

			if not inspector.visible:
				errors.append("%s @%.0f%% inspector not visible" % [bid, s * 100.0])
			if title_lbl == null or title_lbl.text.strip_edges().is_empty():
				errors.append("%s @%.0f%% empty title" % [bid, s * 100.0])
			if hp_bar == null or not hp_bar.visible:
				errors.append("%s @%.0f%% HP bar hidden" % [bid, s * 100.0])
			if inspector.size.y > avail_h + 2.0:
				errors.append("%s @%.0f%% height %.1f > avail %.1f+2 (vp=%.0fx%.0f)" % [
					bid, s * 100.0, inspector.size.y, avail_h, logical_vp.x, logical_vp.y
				])
			_check_transfer_buttons(inspector, bid, s, errors)
			checked_pairs += 1

		inspector.call("close_inspector")
		if eid != world.core_entity_id:
			world.destroy_entity(eid)

	var error_summary: String = ""
	if not errors.is_empty():
		var by_bid: Dictionary = {}
		for err_msg: String in errors:
			var bkey: String = err_msg.get_slice(" ", 0)
			if err_msg.begins_with("Unplaceable building: "):
				bkey = err_msg.trim_prefix("Unplaceable building: ")
			var arr: Array = by_bid.get(bkey, []) as Array
			arr.append(err_msg)
			by_bid[bkey] = arr
		var sorted_bkeys: Array = by_bid.keys()
		sorted_bkeys.sort()
		var grouped_lines: Array[String] = []
		var shown: int = 0
		for bk_var: Variant in sorted_bkeys:
			if shown >= 40:
				break
			var bk: String = str(bk_var)
			var errs_for_b: Array = by_bid[bk] as Array
			var take: Array[String] = []
			for em_var: Variant in errs_for_b:
				if shown >= 40:
					break
				take.append(str(em_var))
				shown += 1
			grouped_lines.append("[%s] %s" % [bk, "; ".join(take)])
		error_summary = " | ".join(grouped_lines)
		if errors.size() > shown:
			error_summary += " ... (+%d more)" % (errors.size() - shown)

	_record(
		"Inspector All %d Buildings x 3 Scales" % bids.size(),
		errors.is_empty(),
		"checked=%d unplaceable=%d(%s) errors=%d %s" % [
			checked_pairs, unplaceable.size(), ",".join(unplaceable), errors.size(),
			error_summary
		]
	)
