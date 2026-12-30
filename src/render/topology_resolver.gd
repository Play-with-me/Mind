class_name TopologyResolver
extends RefCounted

# Simulation-faithful topology & connection resolver for MInd v4.0 (JX-02 / JX-03).
# Strictly mirrors SimPorts / SimBelts / SimFluids without lying to the player.

const MASK_NORTH: int = 1
const MASK_EAST: int = 2
const MASK_SOUTH: int = 4
const MASK_WEST: int = 8

const SOLID_BELT_IDS: Array[String] = ["V1", "V3", "V12"]
const SOLID_TRANSPORT_IDS: Array[String] = ["V1", "V3", "V12", "V4", "V5", "V6", "V7", "T8", "W2"]
const FLUID_PIPE_IDS: Array[String] = ["V8a", "V8b", "V13"]
const FLUID_NODE_IDS: Array[String] = ["V8a", "V8b", "V13", "V9", "V4", "T8", "V6", "V5", "V11"]
const WALL_GROUP_IDS: Array[String] = [
	"T1a", "T1b", "T2", "T3", "T6a", "T6b", "T7a", "T7b", "T8", "T10a", "T10b"
]
const MAX_BRIDGE_SPAN: int = 4


static func dir_to_mask(dir: int) -> int:
	match posmod(dir, 4):
		SimPorts.DIR_NORTH: return MASK_NORTH
		SimPorts.DIR_EAST: return MASK_EAST
		SimPorts.DIR_SOUTH: return MASK_SOUTH
		SimPorts.DIR_WEST: return MASK_WEST
	return 0


static func build_queue_lookup(world: SimWorld, extra_plans: Array = []) -> Dictionary:
	var lookup: Dictionary = {}
	if world != null and world.has_method("get_build_queue_snapshot"):
		var queue: Array = world.call("get_build_queue_snapshot") as Array
		for plan_var: Variant in queue:
			if not (plan_var is Dictionary):
				continue
			var plan: Dictionary = plan_var as Dictionary
			if str(plan.get("action", "build")) != "build":
				continue
			var tile: Vector2i = plan.get("origin", plan.get("tile", Vector2i(-1, -1))) as Vector2i
			if tile.x >= 0 and tile.y >= 0:
				_store_queue_entry(lookup, world, tile, plan)
	for plan_var: Variant in extra_plans:
		if not (plan_var is Dictionary):
			continue
		var plan: Dictionary = plan_var as Dictionary
		if plan.has("valid") and not bool(plan.get("valid", true)):
			continue
		var tile: Vector2i = plan.get("tile", plan.get("origin", Vector2i(-1, -1))) as Vector2i
		if tile.x >= 0 and tile.y >= 0:
			_store_queue_entry(lookup, world, tile, plan)
	return lookup


static func _store_queue_entry(lookup: Dictionary, world: SimWorld, tile: Vector2i, plan: Dictionary) -> void:
	var bid: String = str(plan.get("building_id", ""))
	if bid.is_empty():
		return
	var layer: int = SimWorld.Layer.LAYER_GROUND
	if plan.has("layer"):
		layer = int(plan.get("layer", SimWorld.Layer.LAYER_GROUND))
	elif world != null and world.buildings_by_id.has(bid):
		layer = int((world.buildings_by_id[bid] as Dictionary).get("layer", SimWorld.Layer.LAYER_GROUND))
	# Key by Vector2i for default ground lookup and store per-layer sub-dict when needed
	var entry: Dictionary = {
		"building_id": bid,
		"dir": posmod(int(plan.get("dir", 0)), 4),
		"layer": layer,
		"fluid_id": str(plan.get("fluid_id", "")),
	}
	if layer == SimWorld.Layer.LAYER_FLUID:
		lookup[Vector3i(tile.x, tile.y, SimWorld.Layer.LAYER_FLUID)] = entry
	else:
		lookup[tile] = entry
		lookup[Vector3i(tile.x, tile.y, SimWorld.Layer.LAYER_GROUND)] = entry


static func _get_queue_entry(queue_lookup: Dictionary, tile: Vector2i, layer: int) -> Dictionary:
	var key3 := Vector3i(tile.x, tile.y, layer)
	if queue_lookup.has(key3):
		return queue_lookup[key3] as Dictionary
	if layer == SimWorld.Layer.LAYER_GROUND and queue_lookup.has(tile):
		var raw: Variant = queue_lookup[tile]
		if raw is Dictionary:
			var d: Dictionary = raw as Dictionary
			if int(d.get("layer", SimWorld.Layer.LAYER_GROUND)) == layer:
				return d
	return {}


static func resolve_belt_shape(
	world: SimWorld,
	tile: Vector2i,
	_bid: String,
	dir: int,
	include_queue: bool = false,
	queue_lookup: Dictionary = {}
) -> Dictionary:
	var d: int = posmod(dir, 4)
	if world == null or world.grid == null:
		return {
			"shape": "straight",
			"has_back": false,
			"has_left": false,
			"has_right": false,
			"dock_in": false,
			"dock_out": false,
		}

	var back_d: int = SimPorts.opposite_dir(d)
	var left_d: int = SimPorts.left_dir(d)
	var right_d: int = SimPorts.right_dir(d)

	var back_res: Dictionary = _tile_feeds_solid_into(world, tile + SimPorts.dir_to_vec(back_d), d, tile, include_queue, queue_lookup, 0)
	var left_res: Dictionary = _tile_feeds_solid_into(world, tile + SimPorts.dir_to_vec(left_d), right_d, tile, include_queue, queue_lookup, 0)
	var right_res: Dictionary = _tile_feeds_solid_into(world, tile + SimPorts.dir_to_vec(right_d), left_d, tile, include_queue, queue_lookup, 0)

	var has_back: bool = bool(back_res["feeds"])
	var has_left: bool = bool(left_res["feeds"])
	var has_right: bool = bool(right_res["feeds"])

	var dock_in: bool = bool(back_res["is_machine"]) or bool(left_res["is_machine"]) or bool(right_res["is_machine"])
	var front_tile: Vector2i = tile + SimPorts.dir_to_vec(d)
	var dock_out: bool = _tile_is_solid_machine_receiver(world, front_tile, d)

	var shape: String = "straight"
	if has_left and has_right:
		shape = "cross"
	elif has_left and has_back:
		shape = "t_l"
	elif has_right and has_back:
		shape = "t_r"
	elif has_left:
		shape = "bend_l"
	elif has_right:
		shape = "bend_r"

	return {
		"shape": shape,
		"has_back": has_back,
		"has_left": has_left,
		"has_right": has_right,
		"dock_in": dock_in,
		"dock_out": dock_out,
	}


static func _tile_feeds_solid_into(
	world: SimWorld,
	src_tile: Vector2i,
	push_dir: int,
	dst_tile: Vector2i,
	include_queue: bool,
	queue_lookup: Dictionary,
	depth: int
) -> Dictionary:
	var no_feed := { "feeds": false, "is_machine": false }
	if depth > 2 or not world.grid.in_bounds(src_tile):
		return no_feed

	var s_bid: String = ""
	var s_dir: int = 0
	var s_eid: int = world.grid.get_entity_at(src_tile, SimWorld.Layer.LAYER_GROUND)
	if s_eid != -1 and world.entities.has(s_eid):
		var s_ent: Dictionary = world.entities[s_eid] as Dictionary
		s_bid = str(s_ent.get("building_id", ""))
		s_dir = posmod(int(s_ent.get("dir", 0)), 4)
	elif include_queue and not queue_lookup.is_empty():
		var q: Dictionary = _get_queue_entry(queue_lookup, src_tile, SimWorld.Layer.LAYER_GROUND)
		if q.is_empty():
			return no_feed
		s_bid = str(q.get("building_id", ""))
		s_dir = posmod(int(q.get("dir", 0)), 4)
	else:
		return no_feed

	# Direct directional solid belts & unloader
	if s_bid in ["V1", "V3", "V12", "V7"]:
		return { "feeds": s_dir == push_dir, "is_machine": false }

	# V5 Splitter & W2 Ammo Relay push to all 3 [front, left, right] (belts.gd:365)
	if s_bid == "V5" or s_bid == "W2":
		return { "feeds": push_dir != SimPorts.opposite_dir(s_dir), "is_machine": false }

	# V6 Bridge: skip senders bridging OVER dst_tile to another V6 1..4 tiles ahead
	if s_bid == "V6":
		if s_dir != push_dir:
			return no_feed
		var ahead_target: Vector2i = _find_v6_target_from_tile(world, src_tile, s_dir, SimWorld.Layer.LAYER_GROUND)
		if ahead_target.x >= 0:
			return no_feed
		return { "feeds": true, "is_machine": false }

	# V4 / T8 orthogonal pass-through: only count if opposite collinear tile feeds toward dst_tile
	if s_bid == "V4" or s_bid == "T8":
		var behind_tile: Vector2i = src_tile - SimPorts.dir_to_vec(push_dir)
		var behind_res: Dictionary = _tile_feeds_solid_into(world, behind_tile, push_dir, src_tile, include_queue, queue_lookup, depth + 1)
		return { "feeds": bool(behind_res["feeds"]), "is_machine": false }

	# Non-outputting storage / walls / incinerator
	if s_bid in ["C1", "V2", "V14", "V11"] or s_bid in WALL_GROUP_IDS:
		return no_feed

	# Built machine: verify exact SimPorts.get_output_ports() solid outputs
	if s_eid != -1 and world.entities.has(s_eid):
		var m_ent: Dictionary = world.entities[s_eid] as Dictionary
		var port_filters: Dictionary = m_ent.get("port_filters", {}) as Dictionary
		var out_ports: Array[Dictionary] = SimPorts.get_output_ports(world, s_eid)
		for p: Dictionary in out_ports:
			if int(p.get("layer", SimWorld.Layer.LAYER_GROUND)) != SimWorld.Layer.LAYER_GROUND:
				continue
			if posmod(int(p.get("dir", -1)), 4) != push_dir:
				continue
			var pid: String = str(p.get("port_id", ""))
			if s_bid == "K2" and pid == "out_secondary" and str(port_filters.get("out_secondary", "")) == "__none__":
				continue
			if s_bid == "K2" and pid == "out_primary" and str(port_filters.get("out_primary", "")) == "__none__":
				continue
			var targets: Array = p.get("target_tiles", []) as Array
			if dst_tile in targets:
				return { "feeds": true, "is_machine": true }

	return no_feed


static func _tile_is_solid_machine_receiver(world: SimWorld, tile: Vector2i, _move_dir: int) -> bool:
	if not world.grid.in_bounds(tile):
		return false
	var f_eid: int = world.grid.get_entity_at(tile, SimWorld.Layer.LAYER_GROUND)
	if f_eid == -1 or not world.entities.has(f_eid):
		return false
	var f_ent: Dictionary = world.entities[f_eid] as Dictionary
	var f_bid: String = str(f_ent.get("building_id", ""))
	if f_bid in SOLID_TRANSPORT_IDS or f_bid in FLUID_PIPE_IDS or f_bid == "V9" or f_bid == "V10":
		return false
	if f_bid in WALL_GROUP_IDS:
		return false
	if f_bid in ["C1", "V2", "V14", "V11"]:
		return true
	var accepted: Dictionary = SimPorts.get_accepted_inputs(world, f_eid)
	var solids: Dictionary = accepted.get("solids", {}) as Dictionary
	return not solids.is_empty()


static func resolve_pipe_shape(
	world: SimWorld,
	tile: Vector2i,
	bid: String,
	dir: int,
	fluid_id: String,
	include_queue: bool = false,
	queue_lookup: Dictionary = {}
) -> Dictionary:
	var d: int = posmod(dir, 4)
	if world == null or world.grid == null:
		return {
			"shape": "straight",
			"has_back": false,
			"has_left": false,
			"has_right": false,
			"conflict_mask": 0,
			"dock_out": false,
		}

	var back_d: int = SimPorts.opposite_dir(d)
	var left_d: int = SimPorts.left_dir(d)
	var right_d: int = SimPorts.right_dir(d)

	var conflict_mask: int = 0
	var self_incompatible: bool = _is_fluid_incompatible_with_pipe(world, bid, fluid_id)
	if self_incompatible:
		conflict_mask |= dir_to_mask(d) | dir_to_mask(back_d)

	var front_tile: Vector2i = tile + SimPorts.dir_to_vec(d)
	var dock_out: bool = false
	var front_info: Dictionary = _inspect_fluid_neighbor(world, front_tile, d, true, include_queue, queue_lookup)
	if bool(front_info["connects"]):
		dock_out = bool(front_info["is_endpoint"])
		var f_fid: String = str(front_info["fluid_id"])
		if (not fluid_id.is_empty() and not f_fid.is_empty() and f_fid != fluid_id) \
			or _is_fluid_incompatible_with_pipe(world, str(front_info["building_id"]), fluid_id):
			conflict_mask |= dir_to_mask(d)

	# V9 Check Valve is strictly 1-way (back -> front per ports.gd:182)
	if bid == "V9":
		var v9_back: Dictionary = _inspect_fluid_neighbor(world, tile + SimPorts.dir_to_vec(back_d), d, false, include_queue, queue_lookup)
		var v9_bfid: String = str(v9_back["fluid_id"])
		if bool(v9_back["connects"]) and not fluid_id.is_empty() and not v9_bfid.is_empty() and v9_bfid != fluid_id:
			conflict_mask |= dir_to_mask(back_d)
		return {
			"shape": "straight",
			"has_back": bool(v9_back["connects"]),
			"has_left": false,
			"has_right": false,
			"conflict_mask": conflict_mask,
			"dock_out": dock_out,
		}

	var back_info: Dictionary = _inspect_fluid_neighbor(world, tile + SimPorts.dir_to_vec(back_d), d, false, include_queue, queue_lookup)
	var left_info: Dictionary = _inspect_fluid_neighbor(world, tile + SimPorts.dir_to_vec(left_d), right_d, false, include_queue, queue_lookup)
	var right_info: Dictionary = _inspect_fluid_neighbor(world, tile + SimPorts.dir_to_vec(right_d), left_d, false, include_queue, queue_lookup)

	var has_back: bool = bool(back_info["connects"])
	var has_left: bool = bool(left_info["connects"])
	var has_right: bool = bool(right_info["connects"])

	for pair: Array in [
		[back_d, back_info],
		[left_d, left_info],
		[right_d, right_info],
	]:
		var nd: int = int(pair[0])
		var info: Dictionary = pair[1] as Dictionary
		if not bool(info["connects"]):
			continue
		var n_fid: String = str(info["fluid_id"])
		if (not fluid_id.is_empty() and not n_fid.is_empty() and n_fid != fluid_id) \
			or _is_fluid_incompatible_with_pipe(world, bid, n_fid):
			conflict_mask |= dir_to_mask(nd)

	var shape: String = "straight"
	if has_left and has_right:
		shape = "cross"
	elif has_left and has_back:
		shape = "t_l"
	elif has_right and has_back:
		shape = "t_r"
	elif has_left:
		shape = "bend_l"
	elif has_right:
		shape = "bend_r"

	return {
		"shape": shape,
		"has_back": has_back,
		"has_left": has_left,
		"has_right": has_right,
		"conflict_mask": conflict_mask,
		"dock_out": dock_out,
	}


static func _inspect_fluid_neighbor(
	world: SimWorld,
	nb_tile: Vector2i,
	move_dir: int,
	is_front_target: bool,
	include_queue: bool,
	queue_lookup: Dictionary
) -> Dictionary:
	var empty := { "connects": false, "is_endpoint": false, "fluid_id": "", "building_id": "" }
	if not world.grid.in_bounds(nb_tile):
		return empty

	# 1. Check Layer 0 entity (pipes, V9, L0 V4/T8/V6)
	var l0_eid: int = world.grid.get_entity_at(nb_tile, SimWorld.Layer.LAYER_FLUID)
	if l0_eid != -1 and world.entities.has(l0_eid):
		var ent: Dictionary = world.entities[l0_eid] as Dictionary
		var bid: String = str(ent.get("building_id", ""))
		var d: int = posmod(int(ent.get("dir", 0)), 4)
		var fid: String = _get_entity_fluid_id(world, l0_eid, ent)
		var connects: bool = false
		if is_front_target:
			if bid == "V9":
				connects = (d == move_dir)
			elif bid == "V11" or bid == "V5":
				connects = true
			elif bid in FLUID_NODE_IDS:
				connects = (d != SimPorts.opposite_dir(move_dir))
		else:
			if bid == "V4" or bid == "T8":
				connects = true
			elif bid == "V11":
				connects = false
			elif bid == "V5":
				connects = (move_dir != SimPorts.opposite_dir(d))
			elif bid == "V6":
				connects = (d == move_dir and _find_v6_target_from_tile(world, nb_tile, d, SimWorld.Layer.LAYER_FLUID).x < 0)
			elif bid in FLUID_NODE_IDS:
				connects = (d == move_dir)
		return { "connects": connects, "is_endpoint": false, "fluid_id": fid, "building_id": bid }

	# 2. Check queued Layer 0 pipe if enabled
	if include_queue and not queue_lookup.is_empty():
		var q: Dictionary = _get_queue_entry(queue_lookup, nb_tile, SimWorld.Layer.LAYER_FLUID)
		if not q.is_empty():
			var q_bid: String = str(q.get("building_id", ""))
			var q_dir: int = posmod(int(q.get("dir", 0)), 4)
			var connects_q: bool = false
			if is_front_target:
				if q_bid == "V9":
					connects_q = (q_dir == move_dir)
				elif q_bid == "V11" or q_bid == "V5":
					connects_q = true
				else:
					connects_q = (q_dir != SimPorts.opposite_dir(move_dir))
			else:
				if q_bid == "V4" or q_bid == "T8":
					connects_q = true
				elif q_bid == "V11":
					connects_q = false
				elif q_bid == "V5":
					connects_q = (move_dir != SimPorts.opposite_dir(q_dir))
				else:
					connects_q = (q_dir == move_dir)
			return { "connects": connects_q, "is_endpoint": false, "fluid_id": str(q.get("fluid_id", "")), "building_id": q_bid }

	# 3. Check Layer 1 fluid endpoint (V10, V11, M*, K4/5/7, D1/6/7/8)
	var l1_eid: int = world.grid.get_entity_at(nb_tile, SimWorld.Layer.LAYER_GROUND)
	if l1_eid != -1 and world.entities.has(l1_eid):
		var ent1: Dictionary = world.entities[l1_eid] as Dictionary
		var bid1: String = str(ent1.get("building_id", ""))
		var fid1: String = _get_entity_fluid_id(world, l1_eid, ent1)
		if bid1 == "V10" or bid1 == "V11":
			return { "connects": true, "is_endpoint": true, "fluid_id": fid1, "building_id": bid1 }
		if is_front_target:
			var accepted: Dictionary = SimPorts.get_accepted_inputs(world, l1_eid)
			var fluids_ok: Dictionary = accepted.get("fluids", {}) as Dictionary
			if not fluids_ok.is_empty():
				return { "connects": true, "is_endpoint": true, "fluid_id": fid1, "building_id": bid1 }
		else:
			var out_ports: Array[Dictionary] = SimPorts.get_output_ports(world, l1_eid)
			for p: Dictionary in out_ports:
				if int(p.get("layer", SimWorld.Layer.LAYER_GROUND)) == SimWorld.Layer.LAYER_FLUID \
					and posmod(int(p.get("dir", -1)), 4) == move_dir:
					return { "connects": true, "is_endpoint": true, "fluid_id": fid1, "building_id": bid1 }

	return empty


static func _get_entity_fluid_id(world: SimWorld, eid: int, ent: Dictionary) -> String:
	var fid: String = str(ent.get("fluid_id", ""))
	if not fid.is_empty():
		return fid
	if world.fluids != null and world.fluids.pipes.has(eid):
		var st: Dictionary = world.fluids.pipes[eid] as Dictionary
		return str(st.get("fluid_id", ""))
	return ""


static func _is_fluid_incompatible_with_pipe(world: SimWorld, bid: String, fluid_id: String) -> bool:
	if fluid_id.is_empty() or world == null:
		return false
	if bid == "V8a":
		return SimPorts.is_fluid_corrosive(world, fluid_id) or SimPorts.requires_pressure_pipe(world, fluid_id)
	if bid == "V8b":
		return SimPorts.requires_pressure_pipe(world, fluid_id)
	return false


static func resolve_wall_mask(
	world: SimWorld,
	tile: Vector2i,
	include_queue: bool = false,
	queue_lookup: Dictionary = {}
) -> int:
	if world == null or world.grid == null:
		return 0
	var mask: int = 0
	var checks: Array = [
		[Vector2i(0, -1), MASK_NORTH],
		[Vector2i(1, 0), MASK_EAST],
		[Vector2i(0, 1), MASK_SOUTH],
		[Vector2i(-1, 0), MASK_WEST],
	]
	for item: Array in checks:
		var nb: Vector2i = tile + (item[0] as Vector2i)
		if not world.grid.in_bounds(nb):
			continue
		var eid: int = world.grid.get_entity_at(nb, SimWorld.Layer.LAYER_GROUND)
		if eid != -1 and world.entities.has(eid):
			var bid: String = str((world.entities[eid] as Dictionary).get("building_id", ""))
			if bid in WALL_GROUP_IDS:
				mask |= int(item[1])
				continue
		if include_queue and not queue_lookup.is_empty():
			var q: Dictionary = _get_queue_entry(queue_lookup, nb, SimWorld.Layer.LAYER_GROUND)
			if not q.is_empty() and str(q.get("building_id", "")) in WALL_GROUP_IDS:
				mask |= int(item[1])
	return mask


static func resolve_gravel_mask(world: SimWorld, tile: Vector2i) -> int:
	if world == null or world.grid == null:
		return 0
	var mask: int = 0
	if world.grid.is_gravel_road(tile + Vector2i(0, -1)):
		mask |= MASK_NORTH
	if world.grid.is_gravel_road(tile + Vector2i(1, 0)):
		mask |= MASK_EAST
	if world.grid.is_gravel_road(tile + Vector2i(0, 1)):
		mask |= MASK_SOUTH
	if world.grid.is_gravel_road(tile + Vector2i(-1, 0)):
		mask |= MASK_WEST
	return mask


static func resolve_v6_bridge_target(world: SimWorld, _eid: int, ent: Dictionary) -> Vector2i:
	if world == null or world.grid == null:
		return Vector2i(-1, -1)
	if str(ent.get("building_id", "")) != "V6":
		return Vector2i(-1, -1)
	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var dir: int = posmod(int(ent.get("dir", 0)), 4)
	var layer: int = int(ent.get("layer", SimWorld.Layer.LAYER_GROUND))
	return _find_v6_target_from_tile(world, origin, dir, layer)


static func _find_v6_target_from_tile(world: SimWorld, origin: Vector2i, dir: int, layer: int) -> Vector2i:
	var dir_vec: Vector2i = SimPorts.dir_to_vec(dir)
	var max_span: int = MAX_BRIDGE_SPAN
	if world.buildings_by_id.has("V6"):
		max_span = int((world.buildings_by_id["V6"] as Dictionary).get("max_bridge_span", MAX_BRIDGE_SPAN))
	for step_d: int in range(1, max_span + 1):
		var check_tile: Vector2i = origin + dir_vec * step_d
		if not world.grid.in_bounds(check_tile):
			break
		if world.grid.is_rock_wall_tile(check_tile):
			break
		var cand: int = world.grid.get_entity_at(check_tile, layer)
		if cand == -1 or not world.entities.has(cand):
			continue
		var c_ent: Dictionary = world.entities[cand] as Dictionary
		if str(c_ent.get("building_id", "")) == "V6" and posmod(int(c_ent.get("dir", 0)), 4) == dir:
			return check_tile
	return Vector2i(-1, -1)
