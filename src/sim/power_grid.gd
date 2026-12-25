class_name SimPowerGrid
extends RefCounted

const DEFAULT_D2A_POWER_RANGE: float = 7.0
const DEFAULT_D2A_WIRE_RANGE: float = 8.0
const DEFAULT_D2B_POWER_RANGE: float = 16.0
const DEFAULT_D2B_WIRE_RANGE: float = 20.0
const DEFAULT_D4_CONNECT_RANGE: float = 7.5

var _dirty: bool = true
var _poles: Array[Dictionary] = []
var _participants: Array[Dictionary] = []
var _diodes: Array[Dictionary] = []
var _adj: Dictionary = {}
var _diode_gates: Array[Dictionary] = []
var _power_links: Array[Dictionary] = []
var _subgrids: Array[Array] = []
var _diode_edges: Dictionary = {}
var _last_emitted_summary: Dictionary = {}


func reset() -> void:
	_dirty = true
	_poles.clear()
	_participants.clear()
	_diodes.clear()
	_adj.clear()
	_diode_gates.clear()
	_power_links.clear()
	_subgrids.clear()
	_diode_edges.clear()
	_last_emitted_summary.clear()


func mark_dirty() -> void:
	_dirty = true


func on_entity_removed(_eid: int) -> void:
	_dirty = true


func get_power_links_snapshot() -> Array[Dictionary]:
	return _power_links.duplicate(true)


func step_tick(world: SimWorld, dt: float) -> void:
	if _dirty:
		_rebuild_graph(world)
		_dirty = false

	# Default power_efficiency to 0.0 on all power-using entities; connected sub-grids overwrite this.
	for p: Dictionary in _participants:
		var peid: int = int(p["eid"])
		if world.entities.has(peid):
			(world.entities[peid] as Dictionary)["power_efficiency"] = 0.0

	var sg_count: int = _subgrids.size()
	if sg_count == 0:
		_update_world_summary(world, 0.0, 0.0, 1.0, 0.0, 0.0, false)
		return

	var sg_supply: Array[float] = []
	var sg_demand: Array[float] = []
	var sg_stored: Array[float] = []
	var sg_max_kj: Array[float] = []
	var sg_batteries: Array[Array] = []
	var sg_d8s: Array[Array] = []
	var sg_incoming: Array[float] = []
	var sg_eff: Array[float] = []

	sg_supply.resize(sg_count)
	sg_demand.resize(sg_count)
	sg_stored.resize(sg_count)
	sg_max_kj.resize(sg_count)
	sg_incoming.resize(sg_count)
	sg_eff.resize(sg_count)
	for i: int in range(sg_count):
		sg_supply[i] = 0.0
		sg_demand[i] = 0.0
		sg_stored[i] = 0.0
		sg_max_kj[i] = 0.0
		sg_incoming[i] = 0.0
		sg_eff[i] = 0.0
		sg_batteries.append([])
		sg_d8s.append([])

	for sg_idx: int in range(sg_count):
		var members: Array = _subgrids[sg_idx]
		for eid_var: Variant in members:
			var eid: int = int(eid_var)
			if not world.entities.has(eid):
				continue
			var ent: Dictionary = world.entities[eid] as Dictionary
			var bid: String = str(ent.get("building_id", ""))
			var def: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary
			var role: String = str(def.get("power_role", "none"))
			var p_kw: float = float(def.get("power_kw", 0.0))

			if role == "producer" or p_kw > 0.0:
				sg_supply[sg_idx] += float(ent.get("active_power_kw", 0.0))
				if bid == "D8":
					(sg_d8s[sg_idx] as Array).append(eid)
			elif role == "storage":
				var cap: float = float(def.get("battery_capacity_kj", 15000.0))
				var stored: float = clampf(float(ent.get("stored_kj", 0.0)), 0.0, cap)
				ent["stored_kj"] = stored
				sg_stored[sg_idx] += stored
				sg_max_kj[sg_idx] += cap
				(sg_batteries[sg_idx] as Array).append({ "eid": eid, "cap": cap })
			elif bool(def.get("requires_power", false)) or role == "consumer" or (role == "optional_boost" and p_kw < 0.0):
				if p_kw < 0.0:
					sg_demand[sg_idx] += absf(p_kw)

	# Topological order along 1-way diode edges (Kahn's algorithm + cycle fallback)
	var in_deg: Array[int] = []
	in_deg.resize(sg_count)
	in_deg.fill(0)
	for src_var: Variant in _diode_edges.keys():
		var dsts: Array = _diode_edges[src_var] as Array
		for dst_var: Variant in dsts:
			in_deg[int(dst_var)] += 1

	var topo_order: Array[int] = []
	var q: Array[int] = []
	var queued: Dictionary = {}
	for i: int in range(sg_count):
		if in_deg[i] == 0:
			q.append(i)
			queued[i] = true

	while not q.is_empty():
		var cur: int = q.pop_front()
		topo_order.append(cur)
		if _diode_edges.has(cur):
			for dst_var: Variant in _diode_edges[cur] as Array:
				var dst: int = int(dst_var)
				in_deg[dst] -= 1
				if in_deg[dst] <= 0 and not queued.has(dst):
					q.append(dst)
					queued[dst] = true

	for i: int in range(sg_count):
		if not queued.has(i):
			topo_order.append(i)

	var total_supply: float = 0.0
	var total_demand: float = 0.0
	var total_satisfied_demand: float = 0.0
	var total_stored: float = 0.0
	var total_max_kj: float = 0.0
	var any_brownout: bool = false

	for sg_idx: int in topo_order:
		var local_sup: float = sg_supply[sg_idx]
		var local_dem: float = sg_demand[sg_idx]
		var avail_kw: float = local_sup + sg_incoming[sg_idx]
		var cur_stored: float = sg_stored[sg_idx]
		var cur_max: float = sg_max_kj[sg_idx]

		# Update D8 bootstrap flag if grid has active power or battery charge
		var has_boot: bool = avail_kw > 0.001 or cur_stored > 0.001
		for d8_eid_var: Variant in sg_d8s[sg_idx] as Array:
			var d8_eid: int = int(d8_eid_var)
			if world.entities.has(d8_eid):
				(world.entities[d8_eid] as Dictionary)["has_bootstrap_supply"] = has_boot

		var eff: float = 1.0
		if avail_kw >= local_dem:
			eff = 1.0
			var surplus_kw: float = avail_kw - local_dem
			if cur_max > cur_stored and surplus_kw > 0.0001 and dt > 0.0:
				var charge_kj: float = minf(cur_max - cur_stored, surplus_kw * dt)
				cur_stored = _distribute_battery_delta(world, sg_batteries[sg_idx] as Array, charge_kj)
				surplus_kw = maxf(0.0, surplus_kw - (charge_kj / dt))
			if surplus_kw > 0.0001 and _diode_edges.has(sg_idx):
				var dsts: Array = _diode_edges[sg_idx] as Array
				if not dsts.is_empty():
					var share: float = surplus_kw / float(dsts.size())
					for dst_var: Variant in dsts:
						sg_incoming[int(dst_var)] += share
		else:
			var deficit_kw: float = local_dem - avail_kw
			var discharge_kw: float = 0.0
			if cur_stored > 0.0001 and dt > 0.0:
				var discharge_kj: float = minf(cur_stored, deficit_kw * dt)
				cur_stored = _distribute_battery_delta(world, sg_batteries[sg_idx] as Array, -discharge_kj)
				discharge_kw = discharge_kj / dt
			eff = clampf((avail_kw + discharge_kw) / maxf(0.001, local_dem), 0.0, 1.0)
			if local_dem > 0.001 and eff < 0.999:
				any_brownout = true

		sg_eff[sg_idx] = eff
		for eid_var: Variant in _subgrids[sg_idx]:
			var eid: int = int(eid_var)
			if world.entities.has(eid):
				(world.entities[eid] as Dictionary)["power_efficiency"] = eff

		total_supply += local_sup
		total_demand += local_dem
		total_satisfied_demand += local_dem * eff
		total_stored += cur_stored
		total_max_kj += cur_max

	var global_eff: float = 1.0 if total_demand <= 0.001 else clampf(total_satisfied_demand / total_demand, 0.0, 1.0)
	_update_world_summary(world, total_supply, total_demand, global_eff, total_stored, total_max_kj, any_brownout)


func _distribute_battery_delta(world: SimWorld, bats: Array, delta_kj: float) -> float:
	if bats.is_empty():
		return 0.0
	var remaining: float = delta_kj
	var total_after: float = 0.0

	if delta_kj >= 0.0:
		for b_var: Variant in bats:
			var b: Dictionary = b_var as Dictionary
			var eid: int = int(b["eid"])
			var cap: float = float(b["cap"])
			if not world.entities.has(eid):
				continue
			var ent: Dictionary = world.entities[eid] as Dictionary
			var cur: float = float(ent.get("stored_kj", 0.0))
			if remaining > 0.0:
				var add: float = minf(cap - cur, remaining)
				cur += add
				remaining -= add
				ent["stored_kj"] = cur
			total_after += cur
	else:
		var need: float = -delta_kj
		for b_var: Variant in bats:
			var b: Dictionary = b_var as Dictionary
			var eid: int = int(b["eid"])
			if not world.entities.has(eid):
				continue
			var ent: Dictionary = world.entities[eid] as Dictionary
			var cur: float = float(ent.get("stored_kj", 0.0))
			if need > 0.0:
				var take: float = minf(cur, need)
				cur -= take
				need -= take
				ent["stored_kj"] = cur
			total_after += cur

	return total_after


func _rebuild_graph(world: SimWorld) -> void:
	_poles.clear()
	_participants.clear()
	_diodes.clear()
	_adj.clear()
	_diode_gates.clear()
	_power_links.clear()
	_subgrids.clear()
	_diode_edges.clear()

	var node_info: Dictionary = {}

	for eid_var: Variant in world.entities.keys():
		var eid: int = int(eid_var)
		var ent: Dictionary = world.entities[eid] as Dictionary
		var bid: String = str(ent.get("building_id", ""))
		var def: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary
		var role: String = str(def.get("power_role", "none"))
		var p_kw: float = float(def.get("power_kw", 0.0))
		var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
		var size: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
		var center: Vector2 = Vector2(float(origin.x) + float(size.x) * 0.5, float(origin.y) + float(size.y) * 0.5)
		var snap_tile: Vector2i = Vector2i(origin.x + size.x / 2, origin.y + size.y / 2)

		var entry: Dictionary = {
			"eid": eid,
			"bid": bid,
			"origin": origin,
			"size": size,
			"center": center,
			"snap_tile": snap_tile,
			"dir": posmod(int(ent.get("dir", 0)), 4),
		}

		if role == "node":
			var p_range: float = float(def.get("power_range_tiles", DEFAULT_D2B_POWER_RANGE if bid == "D2b" else DEFAULT_D2A_POWER_RANGE))
			var w_range: float = float(def.get("wire_connect_range_tiles", DEFAULT_D2B_WIRE_RANGE if bid == "D2b" else DEFAULT_D2A_WIRE_RANGE))
			if bid == "D2a":
				p_range = maxf(p_range, DEFAULT_D2A_POWER_RANGE)
				w_range = maxf(w_range, DEFAULT_D2A_WIRE_RANGE)
			elif bid == "D2b":
				p_range = maxf(p_range, DEFAULT_D2B_POWER_RANGE)
				w_range = maxf(w_range, DEFAULT_D2B_WIRE_RANGE)
			entry["power_range"] = p_range
			entry["wire_range"] = w_range
			_poles.append(entry)
			_adj[eid] = [] as Array[int]
			node_info[eid] = entry
		elif role == "diode":
			var mode: String = str(ent.get("mode", "diode"))
			if mode.is_empty():
				mode = "diode"
			entry["mode"] = mode
			_diodes.append(entry)
			if mode == "switch_on":
				_adj[eid] = [] as Array[int]
			node_info[eid] = entry
		elif role == "producer" or role == "storage" or role == "consumer" or role == "optional_boost" or bool(def.get("requires_power", false)) or p_kw != 0.0:
			_participants.append(entry)
			_adj[eid] = [] as Array[int]
			node_info[eid] = entry

	# 1. Pole <-> Pole connections
	for i: int in range(_poles.size()):
		var pa: Dictionary = _poles[i]
		for j: int in range(i + 1, _poles.size()):
			var pb: Dictionary = _poles[j]
			var max_w: float = maxf(float(pa["wire_range"]), float(pb["wire_range"]))
			var dist: float = (pa["center"] as Vector2).distance_to(pb["center"] as Vector2)
			if dist <= max_w and not _segment_blocked_by_diode(pa["center"] as Vector2, pb["center"] as Vector2):
				_add_undirected_edge(int(pa["eid"]), int(pb["eid"]))
				_power_links.append({
					"from": pa["snap_tile"],
					"to": pb["snap_tile"],
					"from_eid": int(pa["eid"]),
					"to_eid": int(pb["eid"]),
					"is_diode": false,
				})

	# 2. Pole <-> Participant connections
	for pa: Dictionary in _poles:
		var p_range: float = float(pa["power_range"])
		for part: Dictionary in _participants:
			var dist: float = _point_to_rect_dist(pa["center"] as Vector2, part["origin"] as Vector2i, part["size"] as Vector2i)
			if dist <= p_range and not _segment_blocked_by_diode(pa["center"] as Vector2, part["center"] as Vector2):
				_add_undirected_edge(int(pa["eid"]), int(part["eid"]))
				_power_links.append({
					"from": pa["snap_tile"],
					"to": part["snap_tile"],
					"from_eid": int(pa["eid"]),
					"to_eid": int(part["eid"]),
					"is_diode": false,
				})

	# 3. D4 Switch / 1-Way Diode connections
	var non_diode_nodes: Array[Dictionary] = []
	non_diode_nodes.append_array(_poles)
	non_diode_nodes.append_array(_participants)

	for d: Dictionary in _diodes:
		var d_eid: int = int(d["eid"])
		var d_center: Vector2 = d["center"] as Vector2
		var d_mode: String = str(d["mode"])
		var d_vec: Vector2 = Vector2(SimPorts.dir_to_vec(int(d["dir"])))
		if d_mode == "switch_off":
			continue

		var up_nodes: Array[int] = []
		var down_nodes: Array[int] = []
		for n: Dictionary in non_diode_nodes:
			var n_eid: int = int(n["eid"])
			var dist: float = _point_to_rect_dist(d_center, n["origin"] as Vector2i, n["size"] as Vector2i)
			if dist > DEFAULT_D4_CONNECT_RANGE:
				continue
			var dot_val: float = ((n["center"] as Vector2) - d_center).dot(d_vec)
			if dot_val <= 0.0:
				up_nodes.append(n_eid)
			else:
				down_nodes.append(n_eid)

			if d_mode == "switch_on":
				_add_undirected_edge(d_eid, n_eid)
				_power_links.append({
					"from": d["snap_tile"],
					"to": n["snap_tile"],
					"from_eid": d_eid,
					"to_eid": n_eid,
					"is_diode": false,
				})
			else:
				var is_up: bool = dot_val <= 0.0
				_power_links.append({
					"from": n["snap_tile"] if is_up else d["snap_tile"],
					"to": d["snap_tile"] if is_up else n["snap_tile"],
					"from_eid": n_eid if is_up else d_eid,
					"to_eid": d_eid if is_up else n_eid,
					"is_diode": true,
				})

		if d_mode == "diode":
			_diode_gates.append({
				"eid": d_eid,
				"upstream": up_nodes,
				"downstream": down_nodes,
			})

	# 4. Connected components -> Sub-grids
	var visited: Dictionary = {}
	var node_to_sg: Dictionary = {}
	for eid_var: Variant in _adj.keys():
		var start_eid: int = int(eid_var)
		if visited.has(start_eid):
			continue
		var sg_idx: int = _subgrids.size()
		var comp: Array[int] = []
		var bfs: Array[int] = [start_eid]
		visited[start_eid] = true
		while not bfs.is_empty():
			var cur: int = bfs.pop_front()
			comp.append(cur)
			node_to_sg[cur] = sg_idx
			for nb_var: Variant in _adj.get(cur, []) as Array:
				var nb: int = int(nb_var)
				if not visited.has(nb):
					visited[nb] = true
					bfs.append(nb)
		_subgrids.append(comp)

	# 5. Map 1-way diode gates between sub-grids
	var edge_seen: Dictionary = {}
	for gate: Dictionary in _diode_gates:
		var src_sgs: Dictionary = {}
		var dst_sgs: Dictionary = {}
		for u_var: Variant in gate["upstream"] as Array:
			var ue: int = int(u_var)
			if node_to_sg.has(ue):
				src_sgs[int(node_to_sg[ue])] = true
		for d_var: Variant in gate["downstream"] as Array:
			var de: int = int(d_var)
			if node_to_sg.has(de):
				dst_sgs[int(node_to_sg[de])] = true

		for s_var: Variant in src_sgs.keys():
			var s_sg: int = int(s_var)
			for t_var: Variant in dst_sgs.keys():
				var t_sg: int = int(t_var)
				if s_sg == t_sg:
					continue
				var key: String = "%d->%d" % [s_sg, t_sg]
				if not edge_seen.has(key):
					edge_seen[key] = true
					var arr: Array = _diode_edges.get(s_sg, []) as Array
					arr.append(t_sg)
					_diode_edges[s_sg] = arr


func _add_undirected_edge(a: int, b: int) -> void:
	var adj_a: Array = _adj.get(a, []) as Array
	if not adj_a.has(b):
		adj_a.append(b)
		_adj[a] = adj_a
	var adj_b: Array = _adj.get(b, []) as Array
	if not adj_b.has(a):
		adj_b.append(a)
		_adj[b] = adj_b


func _segment_blocked_by_diode(pos_a: Vector2, pos_b: Vector2) -> bool:
	for d: Dictionary in _diodes:
		var d_pos: Vector2 = d["center"] as Vector2
		var axis: Vector2 = Vector2(SimPorts.dir_to_vec(int(d["dir"])))
		var dot_a: float = (pos_a - d_pos).dot(axis)
		var dot_b: float = (pos_b - d_pos).dot(axis)
		if dot_a * dot_b >= -0.01:
			continue
		if _point_to_segment_dist(d_pos, pos_a, pos_b) <= 1.6:
			return true
	return false


func _point_to_segment_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab: Vector2 = b - a
	var len_sq: float = ab.length_squared()
	if len_sq <= 0.0001:
		return p.distance_to(a)
	var t: float = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
	var proj: Vector2 = a + ab * t
	return p.distance_to(proj)


func _point_to_rect_dist(p: Vector2, origin: Vector2i, size: Vector2i) -> float:
	var min_x: float = float(origin.x)
	var min_y: float = float(origin.y)
	var max_x: float = float(origin.x + size.x)
	var max_y: float = float(origin.y + size.y)
	var cx: float = clampf(p.x, min_x, max_x)
	var cy: float = clampf(p.y, min_y, max_y)
	return p.distance_to(Vector2(cx, cy))


func _update_world_summary(
	world: SimWorld,
	supply_kw: float,
	demand_kw: float,
	efficiency: float,
	stored_kj: float,
	max_kj: float,
	is_brownout: bool
) -> void:
	var summary: Dictionary = {
		"supply_kw": supply_kw,
		"demand_kw": demand_kw,
		"efficiency": efficiency,
		"stored_kj": stored_kj,
		"max_kj": max_kj,
		"is_brownout": is_brownout,
	}
	world.set_power_summary(summary)

	var changed: bool = _last_emitted_summary.is_empty()
	if not changed:
		if absf(float(_last_emitted_summary.get("supply_kw", 0.0)) - supply_kw) > 0.1:
			changed = true
		elif absf(float(_last_emitted_summary.get("demand_kw", 0.0)) - demand_kw) > 0.1:
			changed = true
		elif absf(float(_last_emitted_summary.get("efficiency", 1.0)) - efficiency) > 0.005:
			changed = true
		elif absf(float(_last_emitted_summary.get("stored_kj", 0.0)) - stored_kj) > 1.0:
			changed = true
		elif bool(_last_emitted_summary.get("is_brownout", false)) != is_brownout:
			changed = true

	if changed:
		_last_emitted_summary = summary.duplicate()
		world.power_grid_changed.emit(summary.duplicate())
