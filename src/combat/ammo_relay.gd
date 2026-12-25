class_name AmmoRelay
extends RefCounted

# Handles W2 (1x1 Ammo Chain Relay) distribution into turrets (W1, W3, W4, W6, W9)
# and chained adjacent W2 relays without infinite back-and-forth loops.
# 100% headless Typed GDScript.

const DEFAULT_RELAY_RATE_PER_S: float = 8.0
const DEFAULT_BUFFER_CAPACITY: int = 20

var relay_rate_per_s: float = DEFAULT_RELAY_RATE_PER_S
var buffer_capacity: int = DEFAULT_BUFFER_CAPACITY

var _relay_acc: Dictionary = {}    # w2_eid -> float accumulated items to transfer
var _rr_index: Dictionary = {}     # w2_eid -> int round-robin cursor
var _last_sender: Dictionary = {}  # w2_eid -> int last W2 eid that pushed an item here


func load_from_combat_data(combat_json: Dictionary) -> void:
	relay_rate_per_s = DEFAULT_RELAY_RATE_PER_S
	buffer_capacity = DEFAULT_BUFFER_CAPACITY
	var turrets: Array = combat_json.get("turrets", []) as Array
	for t_var: Variant in turrets:
		var t: Dictionary = t_var as Dictionary
		if str(t.get("building_id", "")) == "W2" or bool(t.get("is_ammo_relay", false)):
			relay_rate_per_s = float(t.get("relay_rate_per_s", DEFAULT_RELAY_RATE_PER_S))
			buffer_capacity = int(t.get("buffer_capacity", t.get("ammo_capacity", DEFAULT_BUFFER_CAPACITY)))
			break


func reset() -> void:
	_relay_acc.clear()
	_rr_index.clear()
	_last_sender.clear()


func step_tick(world: SimWorld, turret_mgr: RefCounted, dt: float) -> void:
	if world == null or world.grid == null:
		return

	# Collect all W2 entities first
	var relay_eids: Array[int] = []
	for eid_var: Variant in world.entities.keys():
		var eid: int = int(eid_var)
		var ent: Dictionary = world.entities[eid] as Dictionary
		if str(ent.get("building_id", "")) == "W2":
			relay_eids.append(eid)

	if relay_eids.is_empty():
		return

	# 1. Pull incoming belt items from SimBelts slots into W2 input_buffer
	if world.belts != null:
		for eid: int in relay_eids:
			if not world.belts.slots.has(eid):
				continue
			var ent: Dictionary = world.entities[eid] as Dictionary
			var cur_total: int = _get_solid_buffer_total(world, ent)
			if cur_total >= buffer_capacity:
				continue
			var slot_item: Dictionary = world.belts.slots[eid] as Dictionary
			var res_id: String = str(slot_item.get("resource_id", ""))
			if res_id.is_empty() or SimPorts.is_resource_fluid(world, res_id):
				continue
			if not _is_any_turret_ammo(turret_mgr, res_id):
				continue
			var in_buf: Dictionary = ent.get("input_buffer", {}) as Dictionary
			in_buf[res_id] = int(in_buf.get(res_id, 0)) + 1
			ent["input_buffer"] = in_buf
			world.belts.slots.erase(eid)

	# 2. Distribute buffered ammo from each W2 to adjacent turrets & chained W2s
	for eid: int in relay_eids:
		if not world.entities.has(eid):
			continue
		var ent: Dictionary = world.entities[eid] as Dictionary
		var my_total: int = _get_solid_buffer_total(world, ent)
		if my_total <= 0:
			_relay_acc[eid] = 0.0
			continue

		var acc: float = float(_relay_acc.get(eid, 0.0)) + relay_rate_per_s * dt
		# Cap burst accumulation to prevent huge spikes
		acc = minf(acc, float(buffer_capacity))

		while acc >= 1.0 and my_total > 0:
			var transferred: bool = _try_relay_one_item(world, eid, ent, my_total, turret_mgr)
			if not transferred:
				break
			acc -= 1.0
			my_total = _get_solid_buffer_total(world, ent)

		_relay_acc[eid] = acc


func _try_relay_one_item(
	world: SimWorld,
	w2_eid: int,
	w2_ent: Dictionary,
	my_total: int,
	turret_mgr: RefCounted
) -> bool:
	var in_buf: Dictionary = w2_ent.get("input_buffer", {}) as Dictionary
	var origin: Vector2i = w2_ent.get("origin", Vector2i.ZERO) as Vector2i

	# Gather orthogonal adjacent turrets and adjacent W2 relays
	var adj_turrets: Array[int] = []
	var adj_relays: Array[int] = []
	var seen: Dictionary = {}

	for off: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
		var t: Vector2i = origin + off
		if not world.grid.in_bounds(t):
			continue
		var nb_eid: int = world.grid.get_entity_at(t, SimWorld.Layer.LAYER_GROUND)
		if nb_eid == -1 or nb_eid == w2_eid or seen.has(nb_eid) or not world.entities.has(nb_eid):
			continue
		seen[nb_eid] = true
		var nb_ent: Dictionary = world.entities[nb_eid] as Dictionary
		var nb_bid: String = str(nb_ent.get("building_id", ""))
		if nb_bid == "W2":
			adj_relays.append(nb_eid)
		elif nb_bid.begins_with("W"):
			adj_turrets.append(nb_eid)

	# Collect available solid ammo keys in W2 buffer
	var ammo_keys: Array[String] = []
	for k_var: Variant in in_buf.keys():
		var k: String = str(k_var)
		if int(in_buf[k_var]) > 0 and not SimPorts.is_resource_fluid(world, k):
			ammo_keys.append(k)
	if ammo_keys.is_empty():
		return false

	# Build unified round-robin candidate list (eligible turrets + eligible downstream W2s)
	var last_from: int = int(_last_sender.get(w2_eid, -1))
	for ammo_id: String in ammo_keys:
		var candidates: Array[Dictionary] = []

		for t_eid: int in adj_turrets:
			if turret_mgr != null and turret_mgr.has_method("can_accept_ammo"):
				if not bool(turret_mgr.call("can_accept_ammo", world, t_eid, ammo_id)):
					continue
			candidates.append({ "eid": t_eid, "is_relay": false })

		for r_eid: int in adj_relays:
			var r_ent: Dictionary = world.entities[r_eid] as Dictionary
			var r_total: int = _get_solid_buffer_total(world, r_ent)
			if r_total >= buffer_capacity:
				continue
			# Anti-ping-pong gradient rule: only push to a W2 with fewer items,
			# and avoid immediate bounce-back unless difference >= 2
			if r_total >= my_total:
				continue
			if r_eid == last_from and (my_total - r_total) < 2:
				continue
			candidates.append({ "eid": r_eid, "is_relay": true })

		if candidates.is_empty():
			continue

		var start_idx: int = int(_rr_index.get(w2_eid, 0)) % candidates.size()
		var chosen: Dictionary = candidates[start_idx]
		_rr_index[w2_eid] = start_idx + 1

		var target_eid: int = int(chosen["eid"])
		var target_ent: Dictionary = world.entities[target_eid] as Dictionary
		var t_buf: Dictionary = target_ent.get("input_buffer", {}) as Dictionary
		t_buf[ammo_id] = int(t_buf.get(ammo_id, 0)) + 1
		target_ent["input_buffer"] = t_buf

		if bool(chosen["is_relay"]):
			_last_sender[target_eid] = w2_eid

		var rem: int = int(in_buf[ammo_id]) - 1
		if rem <= 0:
			in_buf.erase(ammo_id)
		else:
			in_buf[ammo_id] = rem
		w2_ent["input_buffer"] = in_buf
		return true

	return false


func _get_solid_buffer_total(world: SimWorld, ent: Dictionary) -> int:
	var in_buf: Dictionary = ent.get("input_buffer", {}) as Dictionary
	var total: int = 0
	for k_var: Variant in in_buf.keys():
		var k: String = str(k_var)
		if not SimPorts.is_resource_fluid(world, k):
			total += int(in_buf[k_var])
	return total


func _is_any_turret_ammo(turret_mgr: RefCounted, res_id: String) -> bool:
	if turret_mgr != null and turret_mgr.has_method("is_known_solid_ammo"):
		return bool(turret_mgr.call("is_known_solid_ammo", res_id))
	return res_id in ["stone", "iron_ingot", "steel", "glass", "lead_ingot", "gunpowder", "explosive", "heavy_ammo"]
