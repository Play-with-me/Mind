class_name SimFluids
extends RefCounted

const DEFAULT_FLUID_RATES: Dictionary = {
	"V8a": 20.0,
	"V8b": 22.0,
	"V9": 32.0,
	"V13": 60.0,
	"V10": 30.0,
	"V4": 22.0,
	"V5": 22.0,
	"T8": 22.0,
	"V6": 22.0,
}

const DEFAULT_CAPACITIES: Dictionary = {
	"V8a": 20.0,
	"V8b": 22.0,
	"V9": 32.0,
	"V13": 60.0,
	"V10": 600.0,
	"V4": 22.0,
	"V5": 22.0,
	"T8": 22.0,
	"V6": 22.0,
}

const MAX_MACHINE_FLUID_BUFFER: float = 40.0
const ACID_DAMAGE_PER_SEC: float = 10.0
const MAX_BRIDGE_SPAN: int = 4

# eid -> { origin: Vector2i, size: Vector2i, fluid_id: String, amount: float, capacity: float, flow_dir: int }
var pipes: Dictionary = {}
# eid -> { origin: Vector2i, horiz: { fluid_id, amount, capacity, dir }, vert: { fluid_id, amount, capacity, dir } }
var junction_pipes: Dictionary = {}
# Round-robin counters for V5 fluid splitters / V10 multi-tile tank output faces
var splitter_rr: Dictionary = {}


func reset() -> void:
	pipes.clear()
	junction_pipes.clear()
	splitter_rr.clear()


func on_entity_removed(eid: int) -> void:
	pipes.erase(eid)
	junction_pipes.erase(eid)
	splitter_rr.erase(eid)


func get_fluid_state(eid: int) -> Dictionary:
	if pipes.has(eid):
		return (pipes[eid] as Dictionary).duplicate()
	return {}


func try_insert_fluid(world: SimWorld, target_eid: int, fluid_id: String, amount: float, move_dir: int = -1) -> float:
	if target_eid == -1 or not world.entities.has(target_eid) or fluid_id.is_empty() or amount <= 0.0:
		return 0.0
	if not SimPorts.is_resource_fluid(world, fluid_id):
		return 0.0

	var ent: Dictionary = world.entities[target_eid] as Dictionary
	var bid: String = str(ent.get("building_id", ""))
	var ent_dir: int = posmod(int(ent.get("dir", 0)), 4)
	var eff_dir: int = ent_dir if move_dir == -1 else posmod(move_dir, 4)

	# V8a Acid Damage check & block (must trigger warning even before can_accept_item rejects)
	if bid == "V8a":
		if SimPorts.is_fluid_corrosive(world, fluid_id):
			world.set_building_warning(target_eid, "ACID_DAMAGE", true)
			_apply_acid_damage(world, target_eid, ent, world.SIM_DT)
			return 0.0
		if SimPorts.requires_pressure_pipe(world, fluid_id) or SimPorts.requires_glass_or_pressure_pipe(world, fluid_id):
			return 0.0

	if bid == "V8b" and SimPorts.requires_pressure_pipe(world, fluid_id):
		return 0.0

	if move_dir != -1 and not SimPorts.can_accept_item(world, target_eid, fluid_id, eff_dir, true):
		return 0.0

	# V11 Vent Valve: vents excess fluid immediately
	if bid == "V11":
		return amount

	# V4 / T8 on Layer 0: separate horizontal & vertical channels
	if bid == "V4" or bid == "T8":
		if int(ent.get("layer", SimWorld.Layer.LAYER_GROUND)) != SimWorld.Layer.LAYER_FLUID:
			return 0.0
		var j_state: Dictionary = _ensure_junction_state(target_eid, ent)
		var is_horiz: bool = (eff_dir == SimPorts.DIR_EAST or eff_dir == SimPorts.DIR_WEST)
		var lane_key: String = "horiz" if is_horiz else "vert"
		var lane: Dictionary = j_state[lane_key] as Dictionary
		var locked: String = str(lane.get("fluid_id", ""))
		if not locked.is_empty() and locked != fluid_id:
			return 0.0
		var cur: float = float(lane.get("amount", 0.0))
		var cap: float = float(lane.get("capacity", 22.0))
		var free: float = maxf(0.0, cap - cur)
		if free <= 0.0001:
			return 0.0
		var accepted: float = minf(amount, free)
		lane["fluid_id"] = fluid_id
		lane["amount"] = cur + accepted
		lane["dir"] = eff_dir
		j_state[lane_key] = lane
		junction_pipes[target_eid] = j_state
		return accepted

	# Pipes, V9 Valve, V10 Tank, V5 Splitter (L0), V6 Bridge (L0)
	if bid in ["V8a", "V8b", "V9", "V13", "V10", "V6", "V5"]:
		if (bid == "V6" or bid == "V5") and int(ent.get("layer", SimWorld.Layer.LAYER_GROUND)) != SimWorld.Layer.LAYER_FLUID:
			return 0.0
		var state: Dictionary = _ensure_pipe_state(world, target_eid, ent)
		var locked: String = str(state.get("fluid_id", ""))
		if not locked.is_empty() and locked != fluid_id:
			return 0.0
		var cur: float = float(state.get("amount", 0.0))
		var cap: float = float(state.get("capacity", 20.0))
		var free: float = maxf(0.0, cap - cur)
		if free <= 0.0001:
			return 0.0
		var accepted: float = minf(amount, free)
		state["fluid_id"] = fluid_id
		state["amount"] = cur + accepted
		state["flow_dir"] = ent_dir
		pipes[target_eid] = state
		ent["fluid_id"] = fluid_id
		ent["fluid_amount"] = state["amount"]
		return accepted

	# Machine Strict Omni-In fluid input buffer (never passes through)
	if not SimPorts.can_accept_item(world, target_eid, fluid_id, eff_dir, true):
		return 0.0
	var in_buf: Dictionary = ent.get("input_buffer", {}) as Dictionary
	var cur_m: float = float(in_buf.get(fluid_id, 0.0))
	var free_m: float = maxf(0.0, MAX_MACHINE_FLUID_BUFFER - cur_m)
	if free_m <= 0.0001:
		return 0.0
	var accepted_m: float = minf(amount, free_m)
	in_buf[fluid_id] = cur_m + accepted_m
	ent["input_buffer"] = in_buf
	return accepted_m


func try_extract_fluid(world: SimWorld, source_eid: int, fluid_id: String, max_amount: float) -> float:
	if not pipes.has(source_eid) or max_amount <= 0.0:
		return 0.0
	var state: Dictionary = pipes[source_eid] as Dictionary
	var cur_id: String = str(state.get("fluid_id", ""))
	if cur_id.is_empty() or (not fluid_id.is_empty() and cur_id != fluid_id):
		return 0.0
	var cur_amt: float = float(state.get("amount", 0.0))
	if cur_amt <= 0.0001:
		return 0.0
	var taken: float = minf(cur_amt, max_amount)
	state["amount"] = cur_amt - taken
	pipes[source_eid] = state
	if world.entities.has(source_eid):
		(world.entities[source_eid] as Dictionary)["fluid_amount"] = state["amount"]
	return taken


func step_tick(world: SimWorld, dt: float) -> void:
	# 1. Push any fluid output_buffer entries from machines into L0 output ports
	for eid: int in world.machine_output_eids:
		if not world.entities.has(eid):
			continue
		var ent: Dictionary = world.entities[eid] as Dictionary
		var out_buf: Dictionary = ent.get("output_buffer", {}) as Dictionary
		if not out_buf.is_empty():
			_push_machine_fluid_outputs(world, eid, ent, dt)

	# 2. Ensure all active pipes / tanks / splitters / bridges / junctions are tracked and step directional flow
	for eid: int in world.fluid_eids:
		if not world.entities.has(eid):
			continue
		var ent: Dictionary = world.entities[eid] as Dictionary
		var bid: String = str(ent.get("building_id", ""))
		var ent_layer: int = int(ent.get("layer", SimWorld.Layer.LAYER_GROUND))

		if bid in ["V8a", "V8b", "V9", "V13", "V10"]:
			_step_pipe_or_tank(world, eid, ent, dt)
		elif bid == "V5" and ent_layer == SimWorld.Layer.LAYER_FLUID:
			_step_fluid_splitter(world, eid, ent, dt)
		elif bid == "V6" and ent_layer == SimWorld.Layer.LAYER_FLUID:
			_step_fluid_bridge(world, eid, ent, dt)
		elif (bid == "V4" or bid == "T8") and ent_layer == SimWorld.Layer.LAYER_FLUID:
			_step_fluid_junction(world, eid, ent, dt)


func _step_pipe_or_tank(world: SimWorld, eid: int, ent: Dictionary, dt: float) -> void:
	var state: Dictionary = _ensure_pipe_state(world, eid, ent)
	var fluid_id: String = str(state.get("fluid_id", ""))
	var amount: float = float(state.get("amount", 0.0))
	if fluid_id.is_empty() or amount <= 0.0001:
		return

	var bid: String = str(ent.get("building_id", ""))
	var def: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary
	var rate_per_s: float = float(def.get("fluid_rate_per_s", DEFAULT_FLUID_RATES.get(bid, 20.0)))
	var max_push: float = minf(amount, rate_per_s * dt)
	if max_push <= 0.0001:
		return

	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var size: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
	var ent_dir: int = posmod(int(ent.get("dir", 0)), 4)

	var side_tiles: Array[Dictionary] = SimPorts.get_side_tiles(origin, size, ent_dir)
	var valid_targets: Array[Vector2i] = []
	for entry: Dictionary in side_tiles:
		var dst_tile: Vector2i = entry["outside"] as Vector2i
		if not world.grid.in_bounds(dst_tile):
			continue
		if bid == "V10":
			var l0_eid: int = world.grid.get_entity_at(dst_tile, SimWorld.Layer.LAYER_FLUID)
			var l1_eid: int = world.grid.get_entity_at(dst_tile, SimWorld.Layer.LAYER_GROUND)
			if (l0_eid != -1 and l0_eid != eid) or (l1_eid != -1 and l1_eid != eid):
				valid_targets.append(dst_tile)
		else:
			valid_targets.append(dst_tile)

	if valid_targets.is_empty():
		return

	if bid == "V10" and valid_targets.size() > 1:
		var count: int = valid_targets.size()
		var rr: int = int(splitter_rr.get(eid, 0)) % count
		var per_target: float = max_push / float(count)
		var total_pushed: float = 0.0
		for k: int in range(count):
			var dst_tile: Vector2i = valid_targets[(rr + k) % count]
			var pushed: float = _deliver_fluid_to_tile(world, eid, dst_tile, fluid_id, minf(per_target, max_push - total_pushed), ent_dir)
			total_pushed += pushed
		# Second pass: push any unaccepted remainder to tiles with spare capacity
		var rem_push: float = max_push - total_pushed
		if rem_push > 0.0001:
			for k: int in range(count):
				var dst_tile: Vector2i = valid_targets[(rr + k) % count]
				var pushed: float = _deliver_fluid_to_tile(world, eid, dst_tile, fluid_id, rem_push, ent_dir)
				total_pushed += pushed
				rem_push -= pushed
				if rem_push <= 0.0001:
					break
		if total_pushed > 0.0:
			splitter_rr[eid] = (rr + 1) % count
			state["amount"] = maxf(0.0, amount - total_pushed)
			pipes[eid] = state
			ent["fluid_amount"] = state["amount"]
		return

	for dst_tile: Vector2i in valid_targets:
		var pushed: float = _deliver_fluid_to_tile(world, eid, dst_tile, fluid_id, max_push, ent_dir)
		if pushed > 0.0:
			amount -= pushed
			max_push -= pushed
			state["amount"] = amount
			pipes[eid] = state
			ent["fluid_amount"] = amount
			if max_push <= 0.0001 or amount <= 0.0001:
				break


func _step_fluid_splitter(world: SimWorld, eid: int, ent: Dictionary, dt: float) -> void:
	var state: Dictionary = _ensure_pipe_state(world, eid, ent)
	var fluid_id: String = str(state.get("fluid_id", ""))
	var amount: float = float(state.get("amount", 0.0))
	if fluid_id.is_empty() or amount <= 0.0001:
		return

	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var ent_dir: int = posmod(int(ent.get("dir", 0)), 4)
	var max_push: float = minf(amount, float(DEFAULT_FLUID_RATES.get("V5", 22.0)) * dt)
	if max_push <= 0.0001:
		return

	var dirs: Array[int] = [ent_dir, SimPorts.left_dir(ent_dir), SimPorts.right_dir(ent_dir)]
	var valid_dirs: Array[int] = []
	for d: int in dirs:
		var dst_tile: Vector2i = origin + SimPorts.dir_to_vec(d)
		if not world.grid.in_bounds(dst_tile):
			continue
		var l0_eid: int = world.grid.get_entity_at(dst_tile, SimWorld.Layer.LAYER_FLUID)
		var l1_eid: int = world.grid.get_entity_at(dst_tile, SimWorld.Layer.LAYER_GROUND)
		if (l0_eid != -1 and l0_eid != eid) or (l1_eid != -1 and l1_eid != eid):
			valid_dirs.append(d)

	if valid_dirs.is_empty():
		return

	var mode: String = str(ent.get("mode", ""))
	if mode == "overflow":
		var total_pushed: float = 0.0
		if valid_dirs.has(ent_dir):
			var front_tile: Vector2i = origin + SimPorts.dir_to_vec(ent_dir)
			total_pushed += _deliver_fluid_to_tile(world, eid, front_tile, fluid_id, max_push, ent_dir)

		var rem_push: float = max_push - total_pushed
		if rem_push > 0.0001:
			var side_dirs: Array[int] = []
			for d: int in valid_dirs:
				if d != ent_dir:
					side_dirs.append(d)
			if not side_dirs.is_empty():
				var side_share: float = rem_push / float(side_dirs.size())
				for out_d: int in side_dirs:
					var dst_tile: Vector2i = origin + SimPorts.dir_to_vec(out_d)
					var pushed: float = _deliver_fluid_to_tile(world, eid, dst_tile, fluid_id, minf(side_share, max_push - total_pushed), out_d)
					total_pushed += pushed
				rem_push = max_push - total_pushed
				if rem_push > 0.0001:
					for out_d: int in side_dirs:
						var dst_tile: Vector2i = origin + SimPorts.dir_to_vec(out_d)
						var pushed: float = _deliver_fluid_to_tile(world, eid, dst_tile, fluid_id, rem_push, out_d)
						total_pushed += pushed
						rem_push -= pushed
						if rem_push <= 0.0001:
							break

		if total_pushed > 0.0:
			state["amount"] = maxf(0.0, amount - total_pushed)
			pipes[eid] = state
			ent["fluid_amount"] = state["amount"]
		return

	var count: int = valid_dirs.size()
	var rr: int = int(splitter_rr.get(eid, 0)) % count
	var share: float = max_push / float(count)
	var total_pushed: float = 0.0
	for k: int in range(count):
		var out_d: int = valid_dirs[(rr + k) % count]
		var dst_tile: Vector2i = origin + SimPorts.dir_to_vec(out_d)
		var pushed: float = _deliver_fluid_to_tile(world, eid, dst_tile, fluid_id, minf(share, max_push - total_pushed), out_d)
		total_pushed += pushed

	# Forward any unaccepted remainder across remaining valid outputs
	var rem_push: float = max_push - total_pushed
	if rem_push > 0.0001:
		for k: int in range(count):
			var out_d: int = valid_dirs[(rr + k) % count]
			var dst_tile: Vector2i = origin + SimPorts.dir_to_vec(out_d)
			var pushed: float = _deliver_fluid_to_tile(world, eid, dst_tile, fluid_id, rem_push, out_d)
			total_pushed += pushed
			rem_push -= pushed
			if rem_push <= 0.0001:
				break

	if total_pushed > 0.0:
		splitter_rr[eid] = (rr + 1) % count
		state["amount"] = maxf(0.0, amount - total_pushed)
		pipes[eid] = state
		ent["fluid_amount"] = state["amount"]


func _step_fluid_bridge(world: SimWorld, eid: int, ent: Dictionary, dt: float) -> void:
	var state: Dictionary = _ensure_pipe_state(world, eid, ent)
	var fluid_id: String = str(state.get("fluid_id", ""))
	var amount: float = float(state.get("amount", 0.0))
	if fluid_id.is_empty() or amount <= 0.0001:
		return

	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var ent_dir: int = posmod(int(ent.get("dir", 0)), 4)
	var dir_vec: Vector2i = SimPorts.dir_to_vec(ent_dir)
	var def: Dictionary = world.buildings_by_id.get("V6", {}) as Dictionary
	var max_span: int = int(def.get("max_bridge_span", MAX_BRIDGE_SPAN))
	var max_push: float = minf(amount, float(DEFAULT_FLUID_RATES.get("V6", 22.0)) * dt)

	var target_eid: int = -1
	for step_d: int in range(1, max_span + 1):
		var check_tile: Vector2i = origin + dir_vec * step_d
		if not world.grid.in_bounds(check_tile):
			break
		if world.grid.is_rock_wall_tile(check_tile):
			break
		var cand: int = world.grid.get_entity_at(check_tile, SimWorld.Layer.LAYER_FLUID)
		if cand != -1 and world.entities.has(cand):
			var c_ent: Dictionary = world.entities[cand] as Dictionary
			if str(c_ent.get("building_id", "")) == "V6" and posmod(int(c_ent.get("dir", 0)), 4) == ent_dir:
				target_eid = cand
				break

	var pushed: float = 0.0
	if target_eid != -1:
		pushed = try_insert_fluid(world, target_eid, fluid_id, max_push, ent_dir)
	else:
		pushed = _deliver_fluid_to_tile(world, eid, origin + dir_vec, fluid_id, max_push, ent_dir)

	if pushed > 0.0:
		state["amount"] = maxf(0.0, amount - pushed)
		pipes[eid] = state
		ent["fluid_amount"] = state["amount"]


func _step_fluid_junction(world: SimWorld, eid: int, ent: Dictionary, dt: float) -> void:
	var j_state: Dictionary = _ensure_junction_state(eid, ent)
	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var max_step: float = float(DEFAULT_FLUID_RATES.get("V4", 22.0)) * dt

	for lane_key: String in ["horiz", "vert"]:
		var lane: Dictionary = j_state[lane_key] as Dictionary
		var fluid_id: String = str(lane.get("fluid_id", ""))
		var amount: float = float(lane.get("amount", 0.0))
		if fluid_id.is_empty() or amount <= 0.0001:
			continue
		var out_dir: int = posmod(int(lane.get("dir", 0)), 4)
		var dst_tile: Vector2i = origin + SimPorts.dir_to_vec(out_dir)
		var pushed: float = _deliver_fluid_to_tile(world, eid, dst_tile, fluid_id, minf(amount, max_step), out_dir)
		if pushed > 0.0:
			lane["amount"] = maxf(0.0, amount - pushed)
			j_state[lane_key] = lane
			junction_pipes[eid] = j_state


func _deliver_fluid_to_tile(
	world: SimWorld,
	src_eid: int,
	dst_tile: Vector2i,
	fluid_id: String,
	amount: float,
	move_dir: int
) -> float:
	if not world.grid.in_bounds(dst_tile):
		return 0.0

	# Prioritize Layer 0 entity (pipes, L0 junctions, L0 bridges)
	var l0_eid: int = world.grid.get_entity_at(dst_tile, SimWorld.Layer.LAYER_FLUID)
	if l0_eid != -1 and l0_eid != src_eid:
		var inserted_l0: float = try_insert_fluid(world, l0_eid, fluid_id, amount, move_dir)
		if inserted_l0 > 0.0:
			return inserted_l0
		# If L0 exists at destination and blocked (e.g. V8a acid damage or different fluid), do NOT bypass into L1
		return 0.0

	# Otherwise check Layer 1 entity (V10 tank, V11 vent, or machine Strict Omni-In)
	var l1_eid: int = world.grid.get_entity_at(dst_tile, SimWorld.Layer.LAYER_GROUND)
	if l1_eid != -1 and l1_eid != src_eid:
		return try_insert_fluid(world, l1_eid, fluid_id, amount, move_dir)

	return 0.0


func _push_machine_fluid_outputs(world: SimWorld, eid: int, ent: Dictionary, dt: float) -> void:
	var out_buf: Dictionary = ent.get("output_buffer", {}) as Dictionary
	var ports: Array[Dictionary] = SimPorts.get_output_ports(world, eid)
	for p: Dictionary in ports:
		if int(p.get("layer", SimWorld.Layer.LAYER_GROUND)) != SimWorld.Layer.LAYER_FLUID:
			continue
		var filter: String = str(p.get("resource_filter", ""))
		var out_dir: int = int(p.get("dir", 0))
		var dst_tiles: Array = p.get("target_tiles", []) as Array
		var fluid_to_push: String = ""
		if not filter.is_empty():
			if float(out_buf.get(filter, 0.0)) > 0.0001:
				fluid_to_push = filter
		else:
			for k_var: Variant in out_buf.keys():
				var k: String = str(k_var)
				if SimPorts.is_resource_fluid(world, k) and float(out_buf[k_var]) > 0.0001:
					fluid_to_push = k
					break
		if fluid_to_push.is_empty():
			continue

		var avail: float = float(out_buf[fluid_to_push])
		var step_amt: float = minf(avail, 20.0 * dt)
		for t_var: Variant in dst_tiles:
			var t: Vector2i = t_var as Vector2i
			var pushed: float = _deliver_fluid_to_tile(world, eid, t, fluid_to_push, step_amt, out_dir)
			if pushed > 0.0:
				avail -= pushed
				if avail <= 0.0001:
					out_buf.erase(fluid_to_push)
				else:
					out_buf[fluid_to_push] = avail
				ent["output_buffer"] = out_buf
				break


func _ensure_pipe_state(world: SimWorld, eid: int, ent: Dictionary) -> Dictionary:
	if pipes.has(eid):
		return pipes[eid] as Dictionary
	var bid: String = str(ent.get("building_id", ""))
	var def: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary
	var cap: float = float(def.get("fluid_capacity", DEFAULT_CAPACITIES.get(bid, 20.0)))
	var state: Dictionary = {
		"entity_id": eid,
		"origin": ent.get("origin", Vector2i.ZERO) as Vector2i,
		"size": ent.get("size", Vector2i.ONE) as Vector2i,
		"fluid_id": str(ent.get("fluid_id", "")),
		"amount": float(ent.get("fluid_amount", 0.0)),
		"capacity": cap,
		"flow_dir": posmod(int(ent.get("dir", 0)), 4),
	}
	pipes[eid] = state
	return state


func _ensure_junction_state(eid: int, ent: Dictionary) -> Dictionary:
	if junction_pipes.has(eid):
		return junction_pipes[eid] as Dictionary
	var j_state: Dictionary = {
		"entity_id": eid,
		"origin": ent.get("origin", Vector2i.ZERO) as Vector2i,
		"horiz": { "fluid_id": "", "amount": 0.0, "capacity": 22.0, "dir": SimPorts.DIR_EAST },
		"vert": { "fluid_id": "", "amount": 0.0, "capacity": 22.0, "dir": SimPorts.DIR_SOUTH },
	}
	junction_pipes[eid] = j_state
	return j_state


func _apply_acid_damage(world: SimWorld, eid: int, ent: Dictionary, dt: float) -> void:
	var hp: float = float(ent.get("hp", 50.0))
	hp = maxf(0.0, hp - ACID_DAMAGE_PER_SEC * dt)
	ent["hp"] = hp
	if hp <= 0.0:
		world.destroy_entity(eid)


func get_fluid_snapshot() -> Dictionary:
	var snap: Dictionary = {}
	for eid_var: Variant in pipes.keys():
		var eid: int = int(eid_var)
		var state: Dictionary = pipes[eid] as Dictionary
		var fid: String = str(state.get("fluid_id", ""))
		var amt: float = float(state.get("amount", 0.0))
		if fid.is_empty() and amt <= 0.0:
			continue
		var origin: Vector2i = state.get("origin", Vector2i.ZERO) as Vector2i
		var size: Vector2i = state.get("size", Vector2i.ONE) as Vector2i
		var cap: float = float(state.get("capacity", 20.0))
		var flow_dir: int = int(state.get("flow_dir", 0))
		for dy: int in range(size.y):
			for dx: int in range(size.x):
				var t: Vector2i = Vector2i(origin.x + dx, origin.y + dy)
				snap[t] = {
					"entity_id": eid,
					"fluid_id": fid,
					"amount": amt,
					"capacity": cap,
					"flow_dir": flow_dir,
				}

	for eid_var: Variant in junction_pipes.keys():
		var eid: int = int(eid_var)
		var j_state: Dictionary = junction_pipes[eid] as Dictionary
		var origin: Vector2i = j_state.get("origin", Vector2i.ZERO) as Vector2i
		var lanes: Array[Dictionary] = []
		for lane_key: String in ["horiz", "vert"]:
			var lane: Dictionary = j_state.get(lane_key, {}) as Dictionary
			var l_fid: String = str(lane.get("fluid_id", ""))
			var l_amt: float = float(lane.get("amount", 0.0))
			if not l_fid.is_empty() and l_amt > 0.0:
				lanes.append({
					"lane": lane_key,
					"fluid_id": l_fid,
					"amount": l_amt,
					"capacity": float(lane.get("capacity", 22.0)),
					"flow_dir": int(lane.get("dir", 0)),
				})
		if not lanes.is_empty():
			var first: Dictionary = lanes[0]
			snap[origin] = {
				"entity_id": eid,
				"fluid_id": str(first["fluid_id"]),
				"amount": float(first["amount"]),
				"capacity": float(first["capacity"]),
				"flow_dir": int(first["flow_dir"]),
				"lanes": lanes,
			}

	return snap
