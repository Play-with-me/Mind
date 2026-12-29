class_name SimCrafters
extends RefCounted

const MAX_SOLID_OUT_BUFFER: int = 12
const MAX_FLUID_OUT_BUFFER: float = 30.0
const M12_DEFAULT_RADIUS: int = 8
const M12_DEFAULT_REDUCTION: float = 0.45

# Active M12 aura towers cached each tick: Array[{ center: Vector2, radius: float, reduction: float }]
var _active_coolers: Array[Dictionary] = []


func reset() -> void:
	_active_coolers.clear()


func on_entity_removed(_eid: int) -> void:
	pass


func get_water_consumption_multiplier(ent: Dictionary) -> float:
	if _active_coolers.is_empty():
		return 1.0
	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var size: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
	var center: Vector2 = Vector2(float(origin.x) + float(size.x) * 0.5, float(origin.y) + float(size.y) * 0.5)
	var best_reduction: float = 0.0
	for c: Dictionary in _active_coolers:
		var c_pos: Vector2 = c["center"] as Vector2
		var r: float = float(c["radius"])
		if center.distance_to(c_pos) <= r:
			best_reduction = maxf(best_reduction, float(c["reduction"]))
	return clampf(1.0 - best_reduction, 0.1, 1.0)


func step_tick(world: SimWorld, dt: float) -> void:
	_update_active_coolers(world, dt)

	for eid: int in world.crafter_eids:
		if not world.entities.has(eid):
			continue
		var ent: Dictionary = world.entities[eid] as Dictionary
		var bid: String = str(ent.get("building_id", ""))
		_step_crafter(world, eid, ent, bid, dt)


func _update_active_coolers(world: SimWorld, dt: float) -> void:
	_active_coolers.clear()
	var m12_def: Dictionary = world.buildings_by_id.get("M12", {}) as Dictionary
	var effect: Dictionary = m12_def.get("utility_effect", {}) as Dictionary
	var radius: float = float(effect.get("radius_tiles", M12_DEFAULT_RADIUS))
	var reduction: float = float(effect.get("water_consumption_reduction_ratio", M12_DEFAULT_REDUCTION))

	for eid: int in world.cooler_eids:
		if not world.entities.has(eid):
			continue
		var ent: Dictionary = world.entities[eid] as Dictionary
		var eff: float = world.get_entity_power_efficiency(eid)
		if eff <= 0.0001:
			world.set_building_warning(eid, "NO_POWER", true)
			continue
		world.set_building_warning(eid, "NO_POWER", false)
		var in_buf: Dictionary = ent.get("input_buffer", {}) as Dictionary
		var water_avail: float = float(in_buf.get("water", 0.0))
		if water_avail < 0.05:
			world.set_building_warning(eid, "NO_WATER", true)
			continue
		world.set_building_warning(eid, "NO_WATER", false)
		in_buf["water"] = maxf(0.0, water_avail - 0.5 * dt)
		ent["input_buffer"] = in_buf

		var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
		var size: Vector2i = ent.get("size", Vector2i(2, 2)) as Vector2i
		_active_coolers.append({
			"center": Vector2(float(origin.x) + float(size.x) * 0.5, float(origin.y) + float(size.y) * 0.5),
			"radius": radius,
			"reduction": reduction,
		})


func _step_crafter(world: SimWorld, eid: int, ent: Dictionary, bid: String, dt: float) -> void:
	var recipe_id: String = str(ent.get("recipe_id", ""))
	if recipe_id.is_empty() or not world.recipes_by_id.has(recipe_id):
		ent["is_crafting"] = false
		ent["craft_progress"] = 0.0
		ent["output_fill_ratios"] = [] as Array[float]
		return

	var rec: Dictionary = world.recipes_by_id[recipe_id] as Dictionary
	var def: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary
	var out_buf: Dictionary = ent.get("output_buffer", {}) as Dictionary
	var outputs: Array = rec.get("outputs", []) as Array

	# Update fill ratios & check OUTPUT_FULL across all outputs
	var fill_ratios: Array[float] = []
	var output_full: bool = false
	for o_var: Variant in outputs:
		var o: Dictionary = o_var as Dictionary
		var rid: String = str(o.get("resource_id", ""))
		var amt: float = float(o.get("amount", 1))
		if SimPorts.is_resource_fluid(world, rid):
			var cur_f: float = float(out_buf.get(rid, 0.0))
			fill_ratios.append(clampf(cur_f / MAX_FLUID_OUT_BUFFER, 0.0, 1.0))
			if cur_f + amt > MAX_FLUID_OUT_BUFFER + 0.0001:
				output_full = true
		else:
			var cur_s: int = int(out_buf.get(rid, 0))
			fill_ratios.append(clampf(float(cur_s) / float(MAX_SOLID_OUT_BUFFER), 0.0, 1.0))
			if cur_s + int(amt) > MAX_SOLID_OUT_BUFFER:
				output_full = true
	ent["output_fill_ratios"] = fill_ratios

	# Check power
	var power_eff: float = 1.0
	if bool(def.get("requires_power", false)):
		power_eff = world.get_entity_power_efficiency(eid)
		if power_eff <= 0.0001:
			world.set_building_warning(eid, "NO_POWER", true)
			return
	world.set_building_warning(eid, "NO_POWER", false)

	if output_full:
		world.set_building_warning(eid, "OUTPUT_FULL", true)
		return
	world.set_building_warning(eid, "OUTPUT_FULL", false)

	var in_buf: Dictionary = ent.get("input_buffer", {}) as Dictionary
	var water_mult: float = get_water_consumption_multiplier(ent)
	var inputs: Array = rec.get("inputs", []) as Array
	var is_crafting: bool = bool(ent.get("is_crafting", false))

	# Track mandatory coolant overheat (M15 etc.): only overheat when actively running or holding pending inputs without coolant
	var overheat_limit: float = float(def.get("overheat_explode_s", 0.0))
	if bool(def.get("requires_coolant_mandatory", false)):
		var has_coolant_avail: bool = float(in_buf.get("coolant", 0.0)) > 0.05
		var has_pending_work: bool = is_crafting
		if not has_pending_work:
			for inp_var: Variant in inputs:
				var inp_rid: String = str((inp_var as Dictionary).get("resource_id", ""))
				if inp_rid != "coolant" and float(in_buf.get(inp_rid, 0.0)) > 0.0001:
					has_pending_work = true
					break
		if has_pending_work and not has_coolant_avail and overheat_limit > 0.0:
			var oh: float = float(ent.get("overheat_timer", 0.0)) + dt
			ent["overheat_timer"] = oh
			ent["overheat_countdown"] = maxf(0.0, overheat_limit - oh)
			if oh >= overheat_limit * 0.5:
				world.set_building_warning(eid, "OVERHEAT", true)
			if oh >= overheat_limit:
				var new_hp: float = maxf(0.0, float(ent.get("hp", 100.0)) - 100.0 * dt)
				ent["hp"] = new_hp
				if new_hp <= 0.0:
					world.destroy_entity(eid)
					return
		else:
			var oh_dec: float = maxf(0.0, float(ent.get("overheat_timer", 0.0)) - dt)
			ent["overheat_timer"] = oh_dec
			if overheat_limit > 0.0:
				ent["overheat_countdown"] = maxf(0.0, overheat_limit - oh_dec)
			if oh_dec <= 0.01:
				world.set_building_warning(eid, "OVERHEAT", false)

	# Start new craft cycle if idle
	if not is_crafting:
		var missing_water: bool = false
		var has_all_inputs: bool = true
		for inp_var: Variant in inputs:
			var inp: Dictionary = inp_var as Dictionary
			var rid: String = str(inp.get("resource_id", ""))
			var is_fluid: bool = SimPorts.is_resource_fluid(world, rid)
			if is_fluid:
				var need_f: float = float(inp.get("amount", 1.0))
				if rid == "water":
					need_f *= water_mult
				if float(in_buf.get(rid, 0.0)) + 0.0001 < need_f:
					has_all_inputs = false
					if rid == "water" or rid == "coolant":
						missing_water = true
			else:
				var need_s: int = int(inp.get("amount", 1))
				if int(in_buf.get(rid, 0)) < need_s:
					has_all_inputs = false

		world.set_building_warning(eid, "NO_WATER", missing_water)
		if not has_all_inputs:
			return

		if not _ensure_fuel_if_needed(world, eid, ent, def, rec, inputs, dt):
			return

		# Consume inputs atomically to start crafting cycle
		for inp_var: Variant in inputs:
			var inp: Dictionary = inp_var as Dictionary
			var rid: String = str(inp.get("resource_id", ""))
			if SimPorts.is_resource_fluid(world, rid):
				var need_f: float = float(inp.get("amount", 1.0))
				if rid == "water":
					need_f *= water_mult
				var rem_f: float = maxf(0.0, float(in_buf.get(rid, 0.0)) - need_f)
				if rem_f <= 0.0001:
					in_buf.erase(rid)
				else:
					in_buf[rid] = rem_f
			else:
				var need_s: int = int(inp.get("amount", 1))
				var rem_s: int = int(in_buf.get(rid, 0)) - need_s
				if rem_s <= 0:
					in_buf.erase(rid)
				else:
					in_buf[rid] = rem_s
		ent["input_buffer"] = in_buf
		ent["is_crafting"] = true
		ent["craft_progress"] = 0.0
		is_crafting = true
	else:
		world.set_building_warning(eid, "NO_WATER", false)
		if not _ensure_fuel_if_needed(world, eid, ent, def, rec, inputs, dt):
			return

	# Advance crafting progress
	var boost_mult: float = _consume_optional_boost_fluid(ent, def, water_mult, dt)
	if bid == "K5":
		var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
		boost_mult *= maxf(0.1, world.get_biome_env_float(origin, "k5_yield_mult", 1.0))
	var duration_s: float = maxf(0.05, float(rec.get("duration_s", 1.0)))
	var prog: float = float(ent.get("craft_progress", 0.0)) + (dt * power_eff * boost_mult) / duration_s

	if prog >= 1.0:
		for o_var: Variant in outputs:
			var o: Dictionary = o_var as Dictionary
			var rid: String = str(o.get("resource_id", ""))
			if SimPorts.is_resource_fluid(world, rid):
				var add_f: float = float(o.get("amount", 1.0))
				out_buf[rid] = minf(MAX_FLUID_OUT_BUFFER, float(out_buf.get(rid, 0.0)) + add_f)
			else:
				var add_s: int = int(o.get("amount", 1))
				out_buf[rid] = mini(MAX_SOLID_OUT_BUFFER, int(out_buf.get(rid, 0)) + add_s)
			world.notify_resource_discovered(rid)
		ent["output_buffer"] = out_buf
		ent["is_crafting"] = false
		ent["craft_progress"] = 0.0

		# Refresh fill ratios immediately after completing cycle
		var new_ratios: Array[float] = []
		for o_var: Variant in outputs:
			var o: Dictionary = o_var as Dictionary
			var rid: String = str(o.get("resource_id", ""))
			if SimPorts.is_resource_fluid(world, rid):
				new_ratios.append(clampf(float(out_buf.get(rid, 0.0)) / MAX_FLUID_OUT_BUFFER, 0.0, 1.0))
			else:
				new_ratios.append(clampf(float(out_buf.get(rid, 0)) / float(MAX_SOLID_OUT_BUFFER), 0.0, 1.0))
		ent["output_fill_ratios"] = new_ratios
	else:
		ent["craft_progress"] = prog


func _ensure_fuel_if_needed(
	world: SimWorld,
	eid: int,
	ent: Dictionary,
	def: Dictionary,
	rec: Dictionary,
	rec_inputs: Array,
	dt: float
) -> bool:
	var fuel_types: Array = def.get("fuel_types", []) as Array
	var needs_fuel: bool = bool(rec.get("fuel_required", false))
	if not needs_fuel and fuel_types.is_empty():
		return true
	if fuel_types.is_empty():
		return true

	var fuel_energy: float = float(ent.get("fuel_energy", 0.0))
	var consume_rate: float = float(def.get("fuel_consume_per_s", 0.12))

	if fuel_energy <= 0.0001:
		var in_buf: Dictionary = ent.get("input_buffer", {}) as Dictionary
		# Prefer fuels that are NOT also recipe inputs (e.g. burn coal/charcoal before wood when making charcoal)
		var ordered_fuels: Array[String] = []
		for ft_var: Variant in fuel_types:
			var ft: String = str(ft_var)
			var is_rec_input: bool = false
			for inp_var: Variant in rec_inputs:
				if str((inp_var as Dictionary).get("resource_id", "")) == ft:
					is_rec_input = true
					break
			if not is_rec_input:
				ordered_fuels.append(ft)
		for ft_var: Variant in fuel_types:
			var ft: String = str(ft_var)
			if not ordered_fuels.has(ft):
				ordered_fuels.append(ft)

		var consumed: bool = false
		for ft: String in ordered_fuels:
			if SimPorts.is_resource_fluid(world, ft):
				if float(in_buf.get(ft, 0.0)) >= 1.0:
					var rem_f: float = float(in_buf[ft]) - 1.0
					if rem_f <= 0.0001:
						in_buf.erase(ft)
					else:
						in_buf[ft] = rem_f
					ent["input_buffer"] = in_buf
					fuel_energy += _get_fuel_mj_factor(world, ft)
					consumed = true
					break
			else:
				if int(in_buf.get(ft, 0)) > 0:
					var rem_s: int = int(in_buf[ft]) - 1
					if rem_s <= 0:
						in_buf.erase(ft)
					else:
						in_buf[ft] = rem_s
					ent["input_buffer"] = in_buf
					fuel_energy += _get_fuel_mj_factor(world, ft)
					consumed = true
					break

		if not consumed:
			world.set_building_warning(eid, "NO_FUEL", true)
			return false

	world.set_building_warning(eid, "NO_FUEL", false)
	ent["fuel_energy"] = maxf(0.0, fuel_energy - consume_rate * dt)
	return true


func _get_fuel_mj_factor(world: SimWorld, fuel_id: String) -> float:
	if world.resources_by_id.has(fuel_id):
		var res: Dictionary = world.resources_by_id[fuel_id] as Dictionary
		var phys: Dictionary = res.get("physics", {}) as Dictionary
		var mj: float = float(phys.get("fuel_value_mj", 2.0))
		if mj > 0.0:
			return maxf(1.0, mj / 2.0)
	return 1.0


func _consume_optional_boost_fluid(ent: Dictionary, def: Dictionary, water_mult: float, dt: float) -> float:
	var in_buf: Dictionary = ent.get("input_buffer", {}) as Dictionary
	var boost_mult: float = 1.0

	# Single-dict optional_fluid_boost (e.g. M19 lava +40% consuming 2.0/s)
	if def.has("optional_fluid_boost") and def["optional_fluid_boost"] is Dictionary:
		var ofb: Dictionary = def["optional_fluid_boost"] as Dictionary
		var fid_s: String = str(ofb.get("resource_id", ""))
		var bonus_s: float = float(ofb.get("speed_bonus_ratio", 0.0))
		var rate_s: float = float(ofb.get("rate_per_s", 2.0))
		var need_s: float = rate_s * dt * (water_mult if fid_s == "water" else 1.0)
		if not fid_s.is_empty() and need_s > 0.0 and float(in_buf.get(fid_s, 0.0)) >= need_s:
			var rem_s: float = maxf(0.0, float(in_buf.get(fid_s, 0.0)) - need_s)
			if rem_s <= 0.0001:
				in_buf.erase(fid_s)
			else:
				in_buf[fid_s] = rem_s
			ent["input_buffer"] = in_buf
			boost_mult *= (1.0 + bonus_s)

	var boost_list: Array = def.get("optional_boost_fluids", []) as Array
	if boost_list.is_empty():
		return boost_mult
	var best_mult: float = 1.0
	var best_fid: String = ""
	var best_need: float = 0.0

	for bf_var: Variant in boost_list:
		var bf: Dictionary = bf_var as Dictionary
		var fid: String = str(bf.get("resource_id", ""))
		var need: float = float(bf.get("rate_per_s", 0.0)) * dt * (water_mult if fid == "water" else 1.0)
		var avail: float = float(in_buf.get(fid, 0.0))
		if need > 0.0 and avail >= need:
			var mult: float = float(bf.get("speed_mult", 1.0))
			if mult > best_mult:
				best_mult = mult
				best_fid = fid
				best_need = need

	if best_mult > 1.0 and not best_fid.is_empty():
		var rem: float = maxf(0.0, float(in_buf.get(best_fid, 0.0)) - best_need)
		if rem <= 0.0001:
			in_buf.erase(best_fid)
		else:
			in_buf[best_fid] = rem
		ent["input_buffer"] = in_buf

	return boost_mult * best_mult
