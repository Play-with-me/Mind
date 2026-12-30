class_name SimPorts
extends RefCounted

# Direction enum matches SimWorld.Direction:
# 0 = EAST (+X), 1 = SOUTH (+Y), 2 = WEST (-X), 3 = NORTH (-Y)
const DIR_EAST: int = 0
const DIR_SOUTH: int = 1
const DIR_WEST: int = 2
const DIR_NORTH: int = 3

const DIR_VECTORS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(0, 1),
	Vector2i(-1, 0),
	Vector2i(0, -1),
]

const SOLID_LOGISTICS_IDS: Array[String] = ["V1", "V3", "V12", "V4", "V5", "V6", "V7", "V11", "T8", "W2"]
const FLUID_PIPE_IDS: Array[String] = ["V8a", "V8b", "V9", "V13"]
const STORAGE_IDS: Array[String] = ["C1", "V2", "V14"]


static func dir_to_vec(dir: int) -> Vector2i:
	return DIR_VECTORS[posmod(dir, 4)]


static func opposite_dir(dir: int) -> int:
	return (dir + 2) & 3


static func left_dir(dir: int) -> int:
	return (dir + 3) & 3


static func right_dir(dir: int) -> int:
	return (dir + 1) & 3


static func vec_to_dir(v: Vector2i) -> int:
	if v.x > 0:
		return DIR_EAST
	if v.y > 0:
		return DIR_SOUTH
	if v.x < 0:
		return DIR_WEST
	if v.y < 0:
		return DIR_NORTH
	return DIR_EAST


static func get_footprint_tiles(origin: Vector2i, size: Vector2i) -> Array[Vector2i]:
	var tiles: Array[Vector2i] = []
	for dy: int in range(size.y):
		for dx: int in range(size.x):
			tiles.append(Vector2i(origin.x + dx, origin.y + dy))
	return tiles


static func get_side_tiles(origin: Vector2i, size: Vector2i, dir: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var d: int = posmod(dir, 4)
	match d:
		DIR_EAST:
			var ix: int = origin.x + size.x - 1
			for dy: int in range(size.y):
				var inside: Vector2i = Vector2i(ix, origin.y + dy)
				result.append({ "inside": inside, "outside": inside + Vector2i(1, 0), "dir": DIR_EAST })
		DIR_SOUTH:
			var iy: int = origin.y + size.y - 1
			for dx: int in range(size.x):
				var inside: Vector2i = Vector2i(origin.x + dx, iy)
				result.append({ "inside": inside, "outside": inside + Vector2i(0, 1), "dir": DIR_SOUTH })
		DIR_WEST:
			var ix: int = origin.x
			for dy: int in range(size.y):
				var inside: Vector2i = Vector2i(ix, origin.y + dy)
				result.append({ "inside": inside, "outside": inside + Vector2i(-1, 0), "dir": DIR_WEST })
		DIR_NORTH:
			var iy: int = origin.y
			for dx: int in range(size.x):
				var inside: Vector2i = Vector2i(origin.x + dx, iy)
				result.append({ "inside": inside, "outside": inside + Vector2i(0, -1), "dir": DIR_NORTH })
	return result


static func get_perimeter_tiles(origin: Vector2i, size: Vector2i) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for d: int in range(4):
		var side: Array[Dictionary] = get_side_tiles(origin, size, d)
		for entry: Dictionary in side:
			result.append(entry)
	return result


static func is_resource_fluid(world: SimWorld, resource_id: String) -> bool:
	if resource_id.is_empty():
		return false
	if world.resources_by_id.has(resource_id):
		var res: Dictionary = world.resources_by_id[resource_id] as Dictionary
		var st: String = str(res.get("state", "solid"))
		return st == "liquid" or st == "gas"
	return resource_id in ["water", "crude_oil", "natural_gas", "lava", "coolant", "acid", "electrolyte", "liquid_fuel", "lubricant"]


static func is_fluid_corrosive(world: SimWorld, fluid_id: String) -> bool:
	if fluid_id.is_empty():
		return false
	if world.resources_by_id.has(fluid_id):
		var res: Dictionary = world.resources_by_id[fluid_id] as Dictionary
		var phys: Dictionary = res.get("physics", {}) as Dictionary
		if bool(phys.get("corrosive", false)):
			return true
	return fluid_id == "acid" or fluid_id == "electrolyte"


static func requires_pressure_pipe(world: SimWorld, fluid_id: String) -> bool:
	if fluid_id.is_empty():
		return false
	if world.resources_by_id.has(fluid_id):
		var res: Dictionary = world.resources_by_id[fluid_id] as Dictionary
		var phys: Dictionary = res.get("physics", {}) as Dictionary
		if bool(phys.get("requires_pressure_pipe", false)):
			return true
	return fluid_id == "lava" or fluid_id == "natural_gas"


static func requires_glass_or_pressure_pipe(world: SimWorld, fluid_id: String) -> bool:
	if fluid_id.is_empty():
		return false
	if world.resources_by_id.has(fluid_id):
		var res: Dictionary = world.resources_by_id[fluid_id] as Dictionary
		var phys: Dictionary = res.get("physics", {}) as Dictionary
		if bool(phys.get("requires_glass_or_pressure_pipe", false)):
			return true
	return fluid_id in ["acid", "electrolyte", "crude_oil", "liquid_fuel", "lubricant", "natural_gas", "lava"]


# Strict Omni-In: determines whether target_eid can accept `resource_id` moving in `move_dir`.
static func can_accept_item(world: SimWorld, target_eid: int, resource_id: String, move_dir: int, is_fluid: bool) -> bool:
	if target_eid == -1 or not world.entities.has(target_eid) or resource_id.is_empty():
		return false

	var ent: Dictionary = world.entities[target_eid] as Dictionary
	var bid: String = str(ent.get("building_id", ""))
	var def: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary
	var ent_layer: int = int(ent.get("layer", SimWorld.Layer.LAYER_GROUND))
	var ent_dir: int = posmod(int(ent.get("dir", 0)), 4)

	# Never mix states: solid logistics reject fluids (except V12 lubricant boost), fluid pipes reject solids
	if is_fluid:
		if bid == "V12":
			return resource_id == "lubricant"
		if bid in ["V1", "V3", "V2", "V14", "V7", "C1", "W2"]:
			return false
		if bid == "V4" or bid == "V5" or bid == "V6" or bid == "T8":
			if ent_layer != SimWorld.Layer.LAYER_FLUID:
				return false
	else:
		if bid in FLUID_PIPE_IDS or bid == "V10":
			return false
		if ent_layer == SimWorld.Layer.LAYER_FLUID:
			return false

	# Layer 1 Solid Belts: accept from back or sides, never from own output front face
	if bid in ["V1", "V3", "V12"]:
		return move_dir != opposite_dir(ent_dir)

	# Layer 0 Pipes: accept from back or sides, never from front output face
	if bid in ["V8a", "V8b", "V13"]:
		if bid == "V8a" and (is_fluid_corrosive(world, resource_id) or requires_pressure_pipe(world, resource_id) or requires_glass_or_pressure_pipe(world, resource_id)):
			return false
		if bid == "V8b" and requires_pressure_pipe(world, resource_id):
			return false
		var locked_fluid: String = str(ent.get("fluid_id", ""))
		if not locked_fluid.is_empty() and locked_fluid != resource_id:
			return false
		return move_dir != opposite_dir(ent_dir)

	# V9 Check Valve: strictly 1-way (only accepts entering along ent_dir from its back)
	if bid == "V9":
		var locked_v9: String = str(ent.get("fluid_id", ""))
		if not locked_v9.is_empty() and locked_v9 != resource_id:
			return false
		return move_dir == ent_dir

	# V10 Liquid Tank: strict single-fluid locking, omni-in
	if bid == "V10":
		var locked_v10: String = str(ent.get("fluid_id", ""))
		if not locked_v10.is_empty() and locked_v10 != resource_id:
			return false
		return true

	# V4 Junction & T8 Pass-through Wall: orthogonal pass-through on matching layer
	if bid == "V4" or bid == "T8":
		return true

	# V5 Splitter / Overflow / Filter: accept from back/sides (never from front output face)
	if bid == "V5":
		if is_fluid:
			if ent_layer != SimWorld.Layer.LAYER_FLUID:
				return false
			var locked_v5: String = str(ent.get("fluid_id", ""))
			if not locked_v5.is_empty() and locked_v5 != resource_id:
				return false
		return move_dir != opposite_dir(ent_dir)

	# V6 Bridge: accept from back/sides (or any side except front unless bridged)
	if bid == "V6":
		return move_dir != opposite_dir(ent_dir)

	# V7 Unloader does not accept incoming belt items
	if bid == "V7":
		return false

	# V11 Incinerator / Vent Valve: accepts solids on L1 or fluids on L0 when active
	if bid == "V11":
		return true

	# C1 Core: accepts solids if not full (core_try_insert handles exact capacity check)
	if bid == "C1":
		return not is_fluid

	# V2 / V14 Storage: accepts solids up to storage_capacity
	if bid == "V2" or bid == "V14":
		return not is_fluid

	# W2 Ammo Relay: accepts any accepted solid ammo
	if bid == "W2":
		return not is_fluid

	# Standard buildings (K*, M*, D*, W*, R*, T9, T11): Strict Omni-In!
	# Never let fluids pass through or enter if building does not explicitly accept that resource.
	var accepted: Dictionary = get_accepted_inputs(world, target_eid)
	if is_fluid:
		var fluids_ok: Dictionary = accepted.get("fluids", {}) as Dictionary
		return fluids_ok.has(resource_id)
	else:
		var solids_ok: Dictionary = accepted.get("solids", {}) as Dictionary
		return solids_ok.has(resource_id)


static func get_accepted_inputs(world: SimWorld, eid: int) -> Dictionary:
	var solids: Dictionary = {}
	var fluids: Dictionary = {}
	if not world.entities.has(eid):
		return { "solids": solids, "fluids": fluids }

	var ent: Dictionary = world.entities[eid] as Dictionary
	var bid: String = str(ent.get("building_id", ""))
	var def: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary

	# 1. Active recipe inputs (selected recipe_id or unique non-alt recipe)
	var recipe_id: String = str(ent.get("recipe_id", ""))
	if recipe_id.is_empty():
		recipe_id = find_default_recipe_id(world, bid)
	if not recipe_id.is_empty() and world.recipes_by_id.has(recipe_id):
		var rec: Dictionary = world.recipes_by_id[recipe_id] as Dictionary
		var inputs: Array = rec.get("inputs", []) as Array
		for inp_var: Variant in inputs:
			var inp: Dictionary = inp_var as Dictionary
			var rid: String = str(inp.get("resource_id", ""))
			if rid.is_empty():
				continue
			if is_resource_fluid(world, rid):
				fluids[rid] = true
			else:
				solids[rid] = true

	# 2. Fuel types (including accepted_fuels like D8 nuclear_fuel)
	var fuel_types: Array = def.get("accepted_fuels", def.get("fuel_types", [])) as Array
	for f_var: Variant in fuel_types:
		var fid: String = str(f_var)
		if is_resource_fluid(world, fid):
			fluids[fid] = true
		else:
			solids[fid] = true

	# 3. Required fluids
	if def.has("required_fluid_input") and def["required_fluid_input"] is Dictionary:
		var rfi: Dictionary = def["required_fluid_input"] as Dictionary
		var rfid: String = str(rfi.get("resource_id", ""))
		if not rfid.is_empty():
			fluids[rfid] = true

	var req_fluids: Array = def.get("required_fluid_inputs", []) as Array
	for rf_var: Variant in req_fluids:
		var rf: Dictionary = rf_var as Dictionary
		var rfid: String = str(rf.get("resource_id", ""))
		if not rfid.is_empty():
			fluids[rfid] = true

	# 4. Optional boost fluids
	if def.has("optional_fluid_boost") and def["optional_fluid_boost"] is Dictionary:
		var ofb: Dictionary = def["optional_fluid_boost"] as Dictionary
		var ofbid: String = str(ofb.get("resource_id", ""))
		if not ofbid.is_empty():
			fluids[ofbid] = true

	var boost_fluids: Array = def.get("optional_boost_fluids", []) as Array
	for bf_var: Variant in boost_fluids:
		var bf: Dictionary = bf_var as Dictionary
		var bfid: String = str(bf.get("resource_id", ""))
		if not bfid.is_empty():
			fluids[bfid] = true

	# 5. Mandatory coolant
	if bool(def.get("requires_coolant_mandatory", false)):
		fluids["coolant"] = true

	# 6. Accepted ammo (turrets)
	var ammo_list: Array = def.get("accepted_ammo", []) as Array
	for a_var: Variant in ammo_list:
		var aid: String = str(a_var)
		if is_resource_fluid(world, aid):
			fluids[aid] = true
		else:
			solids[aid] = true

	# 7. D6 Geothermal Generator accepts piped lava fluid (via V13) in addition to adjacent lava tiles
	if bid == "D6":
		fluids["lava"] = true

	# 8. Robot & Shipyard factories (R1, R3, R4, R6, R7)
	if bid in ["R1", "R3", "R4", "R6", "R7"] and world.combat_system != null:
		var robot_defs_var: Variant = world.combat_system.get("robot_definitions")
		if robot_defs_var is Dictionary:
			var robot_defs: Dictionary = robot_defs_var as Dictionary
			var station_units: Dictionary = {
				"R1": ["drone_miner", "drone_builder"],
				"R3": ["bot_gunner", "bot_vanguard"],
				"R4": ["drone_fighter", "drone_cargo"],
				"R7": ["ship_patrol", "ship_destroyer"],
				"R6": ["tank_t2", "gunship_t3"],
			}
			var allowed_units: Array = station_units.get(bid, []) as Array
			var selected_unit: String = str(ent.get("recipe_id", ""))
			var target_units: Array = []
			if not selected_unit.is_empty() and robot_defs.has(selected_unit):
				target_units.append(selected_unit)
			else:
				target_units = allowed_units
			for u_var: Variant in target_units:
				var uid: String = str(u_var)
				if not robot_defs.has(uid):
					continue
				var udef: Dictionary = robot_defs[uid] as Dictionary
				var cost_var: Variant = udef.get("upgrade_cost", udef.get("cost_resources", {})) if bid == "R6" else udef.get("cost_resources", {})
				if bid == "R6" and not udef.has("upgrade_cost"):
					cost_var = udef.get("cost_resources", {})
				if cost_var is Array:
					for item_var: Variant in (cost_var as Array):
						if item_var is Dictionary:
							var item: Dictionary = item_var as Dictionary
							var rid: String = str(item.get("resource_id", ""))
							if rid.is_empty():
								continue
							if is_resource_fluid(world, rid):
								fluids[rid] = true
							else:
								solids[rid] = true
				elif cost_var is Dictionary:
					var cost_dict: Dictionary = cost_var as Dictionary
					for rid_var: Variant in cost_dict.keys():
						var rid: String = str(rid_var)
						if rid.is_empty():
							continue
						if is_resource_fluid(world, rid):
							fluids[rid] = true
						else:
							solids[rid] = true

	return { "solids": solids, "fluids": fluids }


static func find_default_recipe_id(world: SimWorld, building_id: String) -> String:
	var matching: Array[String] = []
	var primary: String = ""
	for rid_var: Variant in world.recipes_by_id.keys():
		var rid: String = str(rid_var)
		var rec: Dictionary = world.recipes_by_id[rid] as Dictionary
		if str(rec.get("building_id", "")) == building_id:
			matching.append(rid)
			if not bool(rec.get("is_alternative", false)) and primary.is_empty():
				primary = rid
	if matching.size() == 1:
		return matching[0]
	var def: Dictionary = world.buildings_by_id.get(building_id, {}) as Dictionary
	if not bool(def.get("supports_recipe_lock", false)) and not primary.is_empty():
		return primary
	return ""


# Directional-Out helper: returns output ports with their active direction and target tiles.
static func get_output_ports(world: SimWorld, eid: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not world.entities.has(eid):
		return result

	var ent: Dictionary = world.entities[eid] as Dictionary
	var bid: String = str(ent.get("building_id", ""))
	var def: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary
	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var size: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
	var base_dir: int = posmod(int(ent.get("dir", 0)), 4)

	var ports_def: Dictionary = def.get("ports", {}) as Dictionary
	var out_mode: String = str(ports_def.get("output_mode", "none"))
	var outputs: Array = ports_def.get("outputs", []) as Array
	if out_mode == "none" or outputs.is_empty():
		return result

	# Assign directional faces relative to base_dir for multi-output buildings (M8, K2, V5, W2)
	var dir_offsets: Array[int] = [base_dir, right_dir(base_dir), left_dir(base_dir), opposite_dir(base_dir)]
	for i: int in range(outputs.size()):
		var o_def: Dictionary = outputs[i] as Dictionary
		var port_dir: int = dir_offsets[mini(i, dir_offsets.size() - 1)]
		var side: Array[Dictionary] = get_side_tiles(origin, size, port_dir)
		var src_tiles: Array[Vector2i] = []
		var dst_tiles: Array[Vector2i] = []
		for entry: Dictionary in side:
			src_tiles.append(entry["inside"] as Vector2i)
			dst_tiles.append(entry["outside"] as Vector2i)
		result.append({
			"port_id": str(o_def.get("port_id", "out")),
			"layer": int(o_def.get("layer", SimWorld.Layer.LAYER_GROUND)),
			"dir": port_dir,
			"resource_filter": str(o_def.get("resource_filter", "")),
			"source_tiles": src_tiles,
			"target_tiles": dst_tiles,
		})
	return result
