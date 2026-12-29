class_name SimBelts
extends RefCounted

const DEFAULT_BELT_SPEEDS: Dictionary = {
	"V1": 1.8,
	"V3": 3.6,
	"V12": 9.0,
	"V4": 4.5,
	"T8": 4.5,
	"V5": 4.5,
	"V6": 4.5,
	"V7": 4.0,
	"W2": 4.5,
}

const MAX_MACHINE_INPUT_BUFFER: int = 20
const MAX_BRIDGE_SPAN: int = 4

# Single-slot items: eid -> { resource_id: String, progress: float, from_dir: int, moved_tick: int }
var slots: Dictionary = {}
# Dual-lane junction items (V4 / T8): eid -> { horiz: Dict, vert: Dict }
var junction_slots: Dictionary = {}
# Splitter / Overflow round-robin counters: eid -> int
var splitter_rr: Dictionary = {}
# Active V6 bridge transits: Array[{ src_eid, dst_eid, resource_id, dir, from_dir, bridge_from_x, bridge_from_y, bridge_to_x, bridge_to_y, bridge_progress, span, moved_tick }]
var bridge_transits: Array[Dictionary] = []


func reset() -> void:
	slots.clear()
	junction_slots.clear()
	splitter_rr.clear()
	bridge_transits.clear()


func on_entity_removed(eid: int) -> void:
	slots.erase(eid)
	junction_slots.erase(eid)
	splitter_rr.erase(eid)
	var idx: int = bridge_transits.size() - 1
	while idx >= 0:
		var tr: Dictionary = bridge_transits[idx]
		if int(tr.get("src_eid", -1)) == eid or int(tr.get("dst_eid", -1)) == eid:
			bridge_transits.remove_at(idx)
		idx -= 1


func get_belt_speed(world: SimWorld, eid: int) -> float:
	if not world.entities.has(eid):
		return 1.8
	var ent: Dictionary = world.entities[eid] as Dictionary
	var bid: String = str(ent.get("building_id", ""))
	var def: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary
	var base_speed: float = float(def.get("belt_speed_items_per_s", DEFAULT_BELT_SPEEDS.get(bid, 1.8)))
	if bid == "V12":
		var power_eff: float = world.get_entity_power_efficiency(eid)
		if power_eff <= 0.0001:
			world.set_building_warning(eid, "NO_POWER", true)
			return 0.0
		world.set_building_warning(eid, "NO_POWER", false)
		base_speed *= power_eff
		var in_buf: Dictionary = ent.get("input_buffer", {}) as Dictionary
		if float(in_buf.get("lubricant", 0.0)) > 0.0001:
			base_speed *= 1.35
	return base_speed


func _get_v12_lubricant_rate(world: SimWorld) -> float:
	var def: Dictionary = world.buildings_by_id.get("V12", {}) as Dictionary
	var boosts: Array = def.get("optional_boost_fluids", []) as Array
	for bf_var: Variant in boosts:
		var bf: Dictionary = bf_var as Dictionary
		if str(bf.get("resource_id", "")) == "lubricant":
			return float(bf.get("rate_per_s", 0.2))
	return 0.2


func try_insert_solid(world: SimWorld, target_eid: int, resource_id: String, move_dir: int) -> bool:
	if target_eid == -1 or not world.entities.has(target_eid) or resource_id.is_empty():
		return false
	if not SimPorts.can_accept_item(world, target_eid, resource_id, move_dir, false):
		return false

	var ent: Dictionary = world.entities[target_eid] as Dictionary
	var bid: String = str(ent.get("building_id", ""))

	# C1 Core: returns 0 when full -> caller keeps item (backpressure)
	if bid == "C1":
		return world.core_try_insert(resource_id, 1) > 0

	# V11 Incinerator: destroys solid items immediately when active
	if bid == "V11":
		return true

	# V2 / V14 Storage
	if bid == "V2" or bid == "V14":
		if bid == "V14" and _is_v14_adjacent_to_core(world, target_eid):
			return world.core_try_insert(resource_id, 1) > 0
		var def: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary
		var cap: int = int(def.get("storage_capacity", 200 if bid == "V2" else 1200))
		var total: int = int(ent.get("storage_total", 0))
		if total >= cap:
			return false
		var storage: Dictionary = ent.get("storage", {}) as Dictionary
		storage[resource_id] = int(storage.get(resource_id, 0)) + 1
		ent["storage"] = storage
		ent["storage_total"] = total + 1
		return true

	# V4 / T8 Junction: separate horizontal & vertical lanes
	if bid == "V4" or bid == "T8":
		var j_state: Dictionary = junction_slots.get(target_eid, {}) as Dictionary
		var is_horiz: bool = (move_dir == SimPorts.DIR_EAST or move_dir == SimPorts.DIR_WEST)
		var lane_key: String = "horiz" if is_horiz else "vert"
		var lane: Dictionary = j_state.get(lane_key, {}) as Dictionary
		if not lane.is_empty():
			return false
		j_state["origin"] = ent.get("origin", Vector2i.ZERO) as Vector2i
		j_state[lane_key] = {
			"resource_id": resource_id,
			"progress": 0.0,
			"dir": move_dir,
			"moved_tick": world.tick_count,
		}
		junction_slots[target_eid] = j_state
		return true

	# Single-slot belt / splitter / bridge / relay
	if bid in ["V1", "V3", "V12", "V5", "V6", "W2"]:
		if slots.has(target_eid):
			return false
		slots[target_eid] = {
			"origin": ent.get("origin", Vector2i.ZERO) as Vector2i,
			"dir": posmod(int(ent.get("dir", 0)), 4),
			"resource_id": resource_id,
			"progress": 0.0,
			"from_dir": move_dir,
			"moved_tick": world.tick_count,
		}
		return true

	# Standard machine / turret / generator Strict Omni-In buffer
	var in_buf: Dictionary = ent.get("input_buffer", {}) as Dictionary
	var cur_amt: int = int(in_buf.get(resource_id, 0))
	if cur_amt >= MAX_MACHINE_INPUT_BUFFER:
		return false
	in_buf[resource_id] = cur_amt + 1
	ent["input_buffer"] = in_buf
	return true


func step_tick(world: SimWorld, dt: float) -> void:
	var tick: int = world.tick_count

	# 1. V7 Unloaders pull from adjacent Core / V2 / V14 when slot is free
	for eid: int in world.unloader_eids:
		if not world.entities.has(eid):
			continue
		var ent: Dictionary = world.entities[eid] as Dictionary
		_step_unloader(world, eid, ent, tick)

	# 2. Push any solid output_buffer items from machines along Directional-Out ports
	for eid: int in world.machine_output_eids:
		if not world.entities.has(eid):
			continue
		var ent: Dictionary = world.entities[eid] as Dictionary
		var out_buf: Dictionary = ent.get("output_buffer", {}) as Dictionary
		if not out_buf.is_empty():
			_push_machine_solid_outputs(world, eid, ent)

	# 3. Advance progress on all occupied belt, junction & bridge transit slots
	for eid_var: Variant in slots.keys():
		var eid: int = int(eid_var)
		if not world.entities.has(eid):
			continue
		var item: Dictionary = slots[eid] as Dictionary
		var p: float = float(item.get("progress", 0.0))
		if p < 1.0:
			var speed: float = get_belt_speed(world, eid)
			if speed > 0.0:
				item["progress"] = minf(1.0, p + speed * dt)
				var ent_b: Dictionary = world.entities[eid] as Dictionary
				if str(ent_b.get("building_id", "")) == "V12":
					var in_buf: Dictionary = ent_b.get("input_buffer", {}) as Dictionary
					var lub: float = float(in_buf.get("lubricant", 0.0))
					if lub > 0.0001:
						var rem: float = maxf(0.0, lub - _get_v12_lubricant_rate(world) * dt)
						if rem <= 0.0001:
							in_buf.erase("lubricant")
						else:
							in_buf["lubricant"] = rem
						ent_b["input_buffer"] = in_buf

	for eid_var: Variant in junction_slots.keys():
		var eid: int = int(eid_var)
		if not world.entities.has(eid):
			continue
		var j_state: Dictionary = junction_slots[eid] as Dictionary
		var speed: float = get_belt_speed(world, eid)
		for lane_key: String in ["horiz", "vert"]:
			var lane: Dictionary = j_state.get(lane_key, {}) as Dictionary
			if not lane.is_empty():
				var p: float = float(lane.get("progress", 0.0))
				if p < 1.0:
					lane["progress"] = minf(1.0, p + speed * dt)

	for tr: Dictionary in bridge_transits:
		var bp: float = float(tr.get("bridge_progress", 0.0))
		if bp < 1.0:
			var src_eid: int = int(tr.get("src_eid", -1))
			var speed: float = get_belt_speed(world, src_eid) if world.entities.has(src_eid) else float(DEFAULT_BELT_SPEEDS.get("V6", 4.5))
			var span: float = float(maxi(1, int(tr.get("span", 1))))
			tr["bridge_progress"] = minf(1.0, bp + (speed / span) * dt)

	# 4. Transfer ready items downstream with chain-push & cycle guard
	var visited: Dictionary = {}
	for eid: int in world.belt_eids:
		if slots.has(eid):
			visited.clear()
			_try_push_single_slot(world, eid, tick, visited)
		if junction_slots.has(eid):
			visited.clear()
			_try_push_junction(world, eid, "horiz", tick, visited)
			visited.clear()
			_try_push_junction(world, eid, "vert", tick, visited)

	# Complete V6 bridge transits that have reached their receiver
	var tr_idx: int = 0
	while tr_idx < bridge_transits.size():
		var tr: Dictionary = bridge_transits[tr_idx]
		if float(tr.get("bridge_progress", 0.0)) >= 1.0 and int(tr.get("moved_tick", -1)) != tick:
			var dst_eid: int = int(tr.get("dst_eid", -1))
			if not world.entities.has(dst_eid):
				bridge_transits.remove_at(tr_idx)
				continue
			var dst_dir: int = posmod(int(tr.get("dir", 0)), 4)
			var res_id: String = str(tr.get("resource_id", ""))
			if slots.has(dst_eid):
				visited.clear()
				_try_push_single_slot(world, dst_eid, tick, visited)
			if try_insert_solid(world, dst_eid, res_id, dst_dir):
				bridge_transits.remove_at(tr_idx)
				continue
		tr_idx += 1


func _try_push_single_slot(world: SimWorld, eid: int, tick: int, visited: Dictionary) -> bool:
	if not slots.has(eid) or not world.entities.has(eid):
		return false
	var item: Dictionary = slots[eid] as Dictionary
	if float(item.get("progress", 0.0)) < 1.0:
		return false
	if int(item.get("moved_tick", -1)) == tick:
		return false

	var visit_key: String = str(eid)
	if visited.has(visit_key):
		return false
	visited[visit_key] = true

	var ent: Dictionary = world.entities[eid] as Dictionary
	var bid: String = str(ent.get("building_id", ""))
	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var ent_dir: int = posmod(int(ent.get("dir", 0)), 4)
	var res_id: String = str(item.get("resource_id", ""))
	var from_dir: int = int(item.get("from_dir", ent_dir))

	if bid == "V5":
		return _push_splitter(world, eid, ent, origin, ent_dir, res_id, from_dir, tick, visited)

	if bid == "V6":
		return _push_bridge(world, eid, ent, origin, ent_dir, res_id, tick, visited)

	if bid == "W2":
		return _push_ammo_relay(world, eid, origin, ent_dir, res_id, from_dir, tick, visited)

	# Standard directional output (V1, V3, V12, V7)
	var target_tile: Vector2i = origin + SimPorts.dir_to_vec(ent_dir)
	return _attempt_deliver_to_tile(world, eid, "", target_tile, res_id, ent_dir, tick, visited)


func _try_push_junction(world: SimWorld, eid: int, lane_key: String, tick: int, visited: Dictionary) -> bool:
	if not junction_slots.has(eid) or not world.entities.has(eid):
		return false
	var j_state: Dictionary = junction_slots[eid] as Dictionary
	var lane: Dictionary = j_state.get(lane_key, {}) as Dictionary
	if lane.is_empty():
		return false
	if float(lane.get("progress", 0.0)) < 1.0:
		return false
	if int(lane.get("moved_tick", -1)) == tick:
		return false

	var visit_key: String = "%d:%s" % [eid, lane_key]
	if visited.has(visit_key):
		return false
	visited[visit_key] = true

	var ent: Dictionary = world.entities[eid] as Dictionary
	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var out_dir: int = posmod(int(lane.get("dir", 0)), 4)
	var res_id: String = str(lane.get("resource_id", ""))
	var target_tile: Vector2i = origin + SimPorts.dir_to_vec(out_dir)

	return _attempt_deliver_to_tile(world, eid, lane_key, target_tile, res_id, out_dir, tick, visited)


func _push_splitter(
	world: SimWorld,
	eid: int,
	ent: Dictionary,
	origin: Vector2i,
	ent_dir: int,
	res_id: String,
	from_dir: int,
	tick: int,
	visited: Dictionary
) -> bool:
	var mode: String = str(ent.get("mode", "split"))
	if mode.is_empty():
		mode = "split"

	var front: int = ent_dir
	var left: int = SimPorts.left_dir(ent_dir)
	var right: int = SimPorts.right_dir(ent_dir)
	var avoid_dir: int = SimPorts.opposite_dir(from_dir)

	if mode == "filter":
		var filter_id: String = str(ent.get("filter_resource_id", ""))
		if res_id == filter_id and not filter_id.is_empty():
			var dst_front: Vector2i = origin + SimPorts.dir_to_vec(front)
			return _attempt_deliver_to_tile(world, eid, "", dst_front, res_id, front, tick, visited)
		else:
			var side_dirs: Array[int] = [left, right]
			var rr: int = int(splitter_rr.get(eid, 0)) % 2
			for k: int in range(2):
				var out_d: int = side_dirs[(rr + k) % 2]
				if out_d == avoid_dir and from_dir != ent_dir:
					continue
				var dst: Vector2i = origin + SimPorts.dir_to_vec(out_d)
				if _attempt_deliver_to_tile(world, eid, "", dst, res_id, out_d, tick, visited):
					splitter_rr[eid] = (rr + k + 1) % 2
					return true
			return false

	if mode == "overflow":
		var dst_f: Vector2i = origin + SimPorts.dir_to_vec(front)
		if _attempt_deliver_to_tile(world, eid, "", dst_f, res_id, front, tick, visited):
			return true
		var side_dirs_ov: Array[int] = [left, right]
		var rr_ov: int = int(splitter_rr.get(eid, 0)) % 2
		for k: int in range(2):
			var out_d: int = side_dirs_ov[(rr_ov + k) % 2]
			if out_d == avoid_dir and from_dir != ent_dir:
				continue
			var dst: Vector2i = origin + SimPorts.dir_to_vec(out_d)
			if _attempt_deliver_to_tile(world, eid, "", dst, res_id, out_d, tick, visited):
				splitter_rr[eid] = (rr_ov + k + 1) % 2
				return true
		return false

	# Default: "split" round-robin across non-back directions [front, left, right]
	var dirs: Array[int] = [front, left, right]
	var rr_idx: int = int(splitter_rr.get(eid, 0)) % 3
	for k: int in range(3):
		var out_d: int = dirs[(rr_idx + k) % 3]
		if out_d == avoid_dir and from_dir != ent_dir:
			continue
		var dst: Vector2i = origin + SimPorts.dir_to_vec(out_d)
		if _attempt_deliver_to_tile(world, eid, "", dst, res_id, out_d, tick, visited):
			splitter_rr[eid] = (rr_idx + k + 1) % 3
			return true
	return false


func _push_bridge(
	world: SimWorld,
	eid: int,
	ent: Dictionary,
	origin: Vector2i,
	ent_dir: int,
	res_id: String,
	tick: int,
	visited: Dictionary
) -> bool:
	var dir_vec: Vector2i = SimPorts.dir_to_vec(ent_dir)
	var def: Dictionary = world.buildings_by_id.get("V6", {}) as Dictionary
	var max_span: int = int(def.get("max_bridge_span", MAX_BRIDGE_SPAN))

	var is_receiver: bool = _has_incoming_bridge(world, origin, ent_dir, max_span)
	var adj_tile: Vector2i = origin + dir_vec

	if is_receiver:
		# Receiver outputs directly to adjacent forward tile if accepting
		if _attempt_deliver_to_tile(world, eid, "", adj_tile, res_id, ent_dir, tick, visited):
			return true
		# Allow chaining only if adjacent tile has no accepting solid building
		var adj_eid: int = world.grid.get_entity_at(adj_tile, SimWorld.Layer.LAYER_GROUND)
		if adj_eid != -1 and SimPorts.can_accept_item(world, adj_eid, res_id, ent_dir, false):
			return false

	# Look ahead 1..max_span tiles in ent_dir for a matching V6 receiver facing same dir
	for step_d: int in range(1, max_span + 1):
		var check_tile: Vector2i = origin + dir_vec * step_d
		if not world.grid.in_bounds(check_tile):
			break
		if world.grid.is_rock_wall_tile(check_tile):
			break
		var target_eid: int = world.grid.get_entity_at(check_tile, SimWorld.Layer.LAYER_GROUND)
		if target_eid == -1 or not world.entities.has(target_eid):
			continue
		var t_ent: Dictionary = world.entities[target_eid] as Dictionary
		if str(t_ent.get("building_id", "")) == "V6" and posmod(int(t_ent.get("dir", 0)), 4) == ent_dir:
			if not SimPorts.can_accept_item(world, target_eid, res_id, ent_dir, false):
				return false
			var in_flight: int = 0
			var stalled: bool = false
			for tr: Dictionary in bridge_transits:
				if int(tr.get("dst_eid", -1)) == target_eid:
					in_flight += 1
					if float(tr.get("bridge_progress", 0.0)) >= 0.99:
						stalled = true
			if stalled or in_flight >= step_d:
				return false
			var dst_origin: Vector2i = t_ent.get("origin", check_tile) as Vector2i
			bridge_transits.append({
				"src_eid": eid,
				"dst_eid": target_eid,
				"resource_id": res_id,
				"dir": ent_dir,
				"from_dir": ent_dir,
				"bridge_from_x": origin.x,
				"bridge_from_y": origin.y,
				"bridge_to_x": dst_origin.x,
				"bridge_to_y": dst_origin.y,
				"bridge_progress": 0.0,
				"span": step_d,
				"moved_tick": tick,
			})
			slots.erase(eid)
			return true

	# Fallback when no matching receiver V6 exists ahead: act as 1-tile directional output
	return _attempt_deliver_to_tile(world, eid, "", adj_tile, res_id, ent_dir, tick, visited)


func _has_incoming_bridge(world: SimWorld, origin: Vector2i, ent_dir: int, max_span: int) -> bool:
	var back_vec: Vector2i = SimPorts.dir_to_vec(SimPorts.opposite_dir(ent_dir))
	for step_d: int in range(1, max_span + 1):
		var check_tile: Vector2i = origin + back_vec * step_d
		if not world.grid.in_bounds(check_tile):
			break
		if world.grid.is_rock_wall_tile(check_tile):
			break
		var src_eid: int = world.grid.get_entity_at(check_tile, SimWorld.Layer.LAYER_GROUND)
		if src_eid == -1 or not world.entities.has(src_eid):
			continue
		var s_ent: Dictionary = world.entities[src_eid] as Dictionary
		if str(s_ent.get("building_id", "")) == "V6" and posmod(int(s_ent.get("dir", 0)), 4) == ent_dir:
			return true
	return false


func _push_ammo_relay(
	world: SimWorld,
	eid: int,
	origin: Vector2i,
	ent_dir: int,
	res_id: String,
	from_dir: int,
	tick: int,
	visited: Dictionary
) -> bool:
	var dirs: Array[int] = [ent_dir, SimPorts.left_dir(ent_dir), SimPorts.right_dir(ent_dir)]
	var avoid_dir: int = SimPorts.opposite_dir(from_dir)
	for out_d: int in dirs:
		if out_d == avoid_dir and from_dir != ent_dir:
			continue
		var dst: Vector2i = origin + SimPorts.dir_to_vec(out_d)
		if _attempt_deliver_to_tile(world, eid, "", dst, res_id, out_d, tick, visited):
			return true
	return false


func _attempt_deliver_to_tile(
	world: SimWorld,
	src_eid: int,
	src_lane_key: String,
	target_tile: Vector2i,
	res_id: String,
	move_dir: int,
	tick: int,
	visited: Dictionary
) -> bool:
	if not world.grid.in_bounds(target_tile):
		return false
	var target_eid: int = world.grid.get_entity_at(target_tile, SimWorld.Layer.LAYER_GROUND)
	if target_eid == -1:
		return false
	return _attempt_deliver_to_entity(world, src_eid, src_lane_key, target_eid, res_id, move_dir, tick, visited)


func _attempt_deliver_to_entity(
	world: SimWorld,
	src_eid: int,
	src_lane_key: String,
	target_eid: int,
	res_id: String,
	move_dir: int,
	tick: int,
	visited: Dictionary
) -> bool:
	if not world.entities.has(target_eid):
		return false
	if not SimPorts.can_accept_item(world, target_eid, res_id, move_dir, false):
		return false

	# If target is a belt/junction ready to push, try pushing it forward first to avoid 1-tick gaps
	if slots.has(target_eid):
		_try_push_single_slot(world, target_eid, tick, visited)
	elif junction_slots.has(target_eid):
		var is_horiz: bool = (move_dir == SimPorts.DIR_EAST or move_dir == SimPorts.DIR_WEST)
		_try_push_junction(world, target_eid, "horiz" if is_horiz else "vert", tick, visited)

	if not try_insert_solid(world, target_eid, res_id, move_dir):
		return false

	# Remove from source slot
	if src_lane_key.is_empty():
		slots.erase(src_eid)
	else:
		var j_state: Dictionary = junction_slots.get(src_eid, {}) as Dictionary
		j_state.erase(src_lane_key)
		var has_horiz: bool = j_state.has("horiz")
		var has_vert: bool = j_state.has("vert")
		if not has_horiz and not has_vert:
			junction_slots.erase(src_eid)
		else:
			junction_slots[src_eid] = j_state
	return true


func _step_unloader(world: SimWorld, eid: int, ent: Dictionary, tick: int) -> void:
	if slots.has(eid):
		return
	var target_res: String = str(ent.get("filter_resource_id", ""))
	if target_res.is_empty():
		var m: String = str(ent.get("mode", ""))
		if not m.is_empty() and world.resources_by_id.has(m):
			target_res = m
	if target_res.is_empty() or SimPorts.is_resource_fluid(world, target_res):
		return

	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var ent_dir: int = posmod(int(ent.get("dir", 0)), 4)
	var check_dirs: Array[int] = [
		SimPorts.opposite_dir(ent_dir),
		SimPorts.left_dir(ent_dir),
		SimPorts.right_dir(ent_dir),
		ent_dir,
	]

	for d: int in check_dirs:
		var adj_tile: Vector2i = origin + SimPorts.dir_to_vec(d)
		if not world.grid.in_bounds(adj_tile):
			continue
		var adj_eid: int = world.grid.get_entity_at(adj_tile, SimWorld.Layer.LAYER_GROUND)
		if adj_eid == -1 or not world.entities.has(adj_eid):
			continue
		var adj_ent: Dictionary = world.entities[adj_eid] as Dictionary
		var adj_bid: String = str(adj_ent.get("building_id", ""))
		if adj_bid == "C1" or (adj_bid == "V14" and _is_v14_adjacent_to_core(world, adj_eid)):
			if int(world.core_inventory.get(target_res, 0)) > 0:
				world.core_consume_item(target_res, 1)
				slots[eid] = {
					"origin": origin,
					"dir": ent_dir,
					"resource_id": target_res,
					"progress": 0.0,
					"from_dir": ent_dir,
					"moved_tick": tick,
				}
				return
		elif adj_bid == "V2" or adj_bid == "V14":
			var storage: Dictionary = adj_ent.get("storage", {}) as Dictionary
			var cur: int = int(storage.get(target_res, 0))
			if cur > 0:
				if cur == 1:
					storage.erase(target_res)
				else:
					storage[target_res] = cur - 1
				adj_ent["storage"] = storage
				adj_ent["storage_total"] = maxi(0, int(adj_ent.get("storage_total", 1)) - 1)
				slots[eid] = {
					"origin": origin,
					"dir": ent_dir,
					"resource_id": target_res,
					"progress": 0.0,
					"from_dir": ent_dir,
					"moved_tick": tick,
				}
				return


func _push_machine_solid_outputs(world: SimWorld, eid: int, ent: Dictionary) -> void:
	var out_buf: Dictionary = ent.get("output_buffer", {}) as Dictionary
	var port_filters: Dictionary = ent.get("port_filters", {}) as Dictionary
	var ports: Array[Dictionary] = SimPorts.get_output_ports(world, eid)
	for p: Dictionary in ports:
		if int(p.get("layer", SimWorld.Layer.LAYER_GROUND)) != SimWorld.Layer.LAYER_GROUND:
			continue
		var port_id: String = str(p.get("port_id", ""))
		var filter: String = str(port_filters.get(port_id, p.get("resource_filter", "")))
		if filter == "__none__":
			continue
		var out_dir: int = int(p.get("dir", 0))
		var dst_tiles: Array = p.get("target_tiles", []) as Array
		var res_to_push: String = ""
		if not filter.is_empty() and filter != "mined_solid":
			if int(out_buf.get(filter, 0)) > 0:
				res_to_push = filter
		else:
			for k_var: Variant in out_buf.keys():
				var k: String = str(k_var)
				if not SimPorts.is_resource_fluid(world, k) and int(out_buf[k_var]) > 0:
					res_to_push = k
					break
		if res_to_push.is_empty():
			continue
		for t_var: Variant in dst_tiles:
			var t: Vector2i = t_var as Vector2i
			if not world.grid.in_bounds(t):
				continue
			var dst_eid: int = world.grid.get_entity_at(t, SimWorld.Layer.LAYER_GROUND)
			if dst_eid != -1 and try_insert_solid(world, dst_eid, res_to_push, out_dir):
				var rem: int = int(out_buf[res_to_push]) - 1
				if rem <= 0:
					out_buf.erase(res_to_push)
				else:
					out_buf[res_to_push] = rem
				ent["output_buffer"] = out_buf
				break


func _is_v14_adjacent_to_core(world: SimWorld, v14_eid: int) -> bool:
	if not world.entities.has(v14_eid):
		return false
	var ent: Dictionary = world.entities[v14_eid] as Dictionary
	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var size: Vector2i = ent.get("size", Vector2i(3, 3)) as Vector2i
	var perim: Array[Dictionary] = SimPorts.get_perimeter_tiles(origin, size)
	for entry: Dictionary in perim:
		var out_tile: Vector2i = entry["outside"] as Vector2i
		if world.grid.get_entity_at(out_tile, SimWorld.Layer.LAYER_GROUND) == world.core_entity_id:
			return true
	return false


func get_belt_items_snapshot(world: SimWorld = null) -> Dictionary:
	var snap: Dictionary = {}
	for eid_var: Variant in slots.keys():
		var eid: int = int(eid_var)
		var item: Dictionary = slots[eid] as Dictionary
		var origin: Vector2i = item.get("origin", Vector2i.ZERO) as Vector2i
		var ent_dir: int = int(item.get("dir", 0))
		if world != null and world.entities.has(eid):
			var ent: Dictionary = world.entities[eid] as Dictionary
			origin = ent.get("origin", Vector2i.ZERO) as Vector2i
			ent_dir = posmod(int(ent.get("dir", 0)), 4)
		snap[origin] = {
			"entity_id": eid,
			"resource_id": str(item.get("resource_id", "")),
			"progress": float(item.get("progress", 0.0)),
			"dir": ent_dir,
			"from_dir": int(item.get("from_dir", ent_dir)),
		}

	for eid_var: Variant in junction_slots.keys():
		var eid: int = int(eid_var)
		var j_state: Dictionary = junction_slots[eid] as Dictionary
		var origin: Vector2i = j_state.get("origin", Vector2i.ZERO) as Vector2i
		if world != null and world.entities.has(eid):
			var ent: Dictionary = world.entities[eid] as Dictionary
			origin = ent.get("origin", Vector2i.ZERO) as Vector2i
		var lanes: Array[Dictionary] = []
		for lane_key: String in ["horiz", "vert"]:
			var lane: Dictionary = j_state.get(lane_key, {}) as Dictionary
			if not lane.is_empty():
				var lane_dir: int = int(lane.get("dir", 0))
				lanes.append({
					"lane": lane_key,
					"resource_id": str(lane.get("resource_id", "")),
					"progress": float(lane.get("progress", 0.0)),
					"dir": lane_dir,
					"from_dir": lane_dir,
				})
		if not lanes.is_empty():
			var first: Dictionary = lanes[0]
			snap[origin] = {
				"entity_id": eid,
				"resource_id": str(first["resource_id"]),
				"progress": float(first["progress"]),
				"dir": int(first["dir"]),
				"from_dir": int(first["from_dir"]),
				"lanes": lanes,
			}

	if not bridge_transits.is_empty():
		var transits_out: Array[Dictionary] = []
		for tr: Dictionary in bridge_transits:
			var from_x: int = int(tr.get("bridge_from_x", 0))
			var from_y: int = int(tr.get("bridge_from_y", 0))
			var to_x: int = int(tr.get("bridge_to_x", 0))
			var to_y: int = int(tr.get("bridge_to_y", 0))
			var b_prog: float = clampf(float(tr.get("bridge_progress", 0.0)), 0.0, 1.0)
			var b_dir: int = posmod(int(tr.get("dir", 0)), 4)
			var b_from_dir: int = posmod(int(tr.get("from_dir", b_dir)), 4)
			transits_out.append({
				"entity_id": int(tr.get("src_eid", -1)),
				"dst_entity_id": int(tr.get("dst_eid", -1)),
				"resource_id": str(tr.get("resource_id", "")),
				"dir": b_dir,
				"from_dir": b_from_dir,
				"bridge_from_x": from_x,
				"bridge_from_y": from_y,
				"bridge_to_x": to_x,
				"bridge_to_y": to_y,
				"bridge_from_tile": Vector2i(from_x, from_y),
				"bridge_to_tile": Vector2i(to_x, to_y),
				"bridge_progress": b_prog,
				"progress": b_prog,
				"span": int(tr.get("span", 1)),
			})
		snap["bridge_transits"] = transits_out

	return snap
