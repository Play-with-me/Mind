class_name SimExtractors
extends RefCounted

const MAX_SOLID_OUT_BUFFER: int = 10
const MAX_FLUID_OUT_BUFFER: float = 30.0
const K3_BASE_RATE: float = 12.0
const K6_RATIO_VS_K3: float = 0.35


func reset() -> void:
	pass


func on_entity_removed(_eid: int) -> void:
	pass


func step_tick(world: SimWorld, dt: float) -> void:
	for eid: int in world.extractor_eids:
		if not world.entities.has(eid):
			continue
		var ent: Dictionary = world.entities[eid] as Dictionary
		ent["active"] = false
		var bid: String = str(ent.get("building_id", ""))

		if bid == "K2":
			_step_harvester(world, eid, ent, dt)
		elif bid == "K3":
			_step_water_pump(world, eid, ent, dt, false)
		elif bid == "K6":
			_step_water_pump(world, eid, ent, dt, true)
		elif bid == "K7":
			_step_lava_pump(world, eid, ent, dt)
		elif bid == "K8":
			_step_oil_gas_rig(world, eid, ent, dt, "K8")
		elif bid == "K10":
			_step_oil_gas_rig(world, eid, ent, dt, "K10")
		elif bid in ["K1", "K4", "K9"]:
			_step_drill(world, eid, ent, dt)


func _step_drill(world: SimWorld, eid: int, ent: Dictionary, dt: float) -> void:
	var bid: String = str(ent.get("building_id", ""))
	var def: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary
	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var size: Vector2i = ent.get("size", Vector2i(2, 2)) as Vector2i

	var placement: Dictionary = def.get("placement", {}) as Dictionary
	var deposit_tags: Array = placement.get("deposit_tags", []) as Array
	var hardness_max: int = int(def.get("mining_hardness_max", 1))

	var counts: Dictionary = {}
	var first_res: String = ""
	for dy: int in range(size.y):
		for dx: int in range(size.x):
			var t: Vector2i = Vector2i(origin.x + dx, origin.y + dy)
			var dep: String = world.grid.get_deposit(t)
			if dep.is_empty() or dep == "water" or dep == "lava":
				continue
			if not _matches_deposit(world, dep, deposit_tags, hardness_max):
				continue
			if first_res.is_empty():
				first_res = dep
			counts[dep] = int(counts.get(dep, 0)) + 1

	if counts.is_empty():
		return

	# Pick dominant deposit on footprint (tie-break: first scanned)
	var target_res: String = first_res
	var best_count: int = 0
	for r_var: Variant in counts.keys():
		var r: String = str(r_var)
		var c: int = int(counts[r_var])
		if c > best_count:
			best_count = c
			target_res = r

	var out_buf: Dictionary = ent.get("output_buffer", {}) as Dictionary
	var cur_out: int = int(out_buf.get(target_res, 0))
	if cur_out >= MAX_SOLID_OUT_BUFFER:
		world.set_building_warning(eid, "OUTPUT_FULL", true)
		_update_single_fill_ratio(ent, float(cur_out) / float(MAX_SOLID_OUT_BUFFER))
		return
	world.set_building_warning(eid, "OUTPUT_FULL", false)

	var speed_mult: float = _check_power_and_fluids(world, eid, ent, def, dt)
	if speed_mult <= 0.0:
		return

	if not _ensure_fuel_if_needed(world, eid, ent, def, dt):
		return

	var base_rate: float = float(def.get("mining_rate_per_s", 0.8))
	var total_tiles: float = float(maxi(1, size.x * size.y))
	var coverage: float = float(best_count) / total_tiles
	var richness_mult: float = world.get_biome_deposit_richness(origin, target_res)
	var eff_rate: float = base_rate * coverage * speed_mult * richness_mult

	var prog: float = float(ent.get("work_progress", 0.0)) + eff_rate * dt
	while prog >= 1.0 and int(out_buf.get(target_res, 0)) < MAX_SOLID_OUT_BUFFER:
		prog -= 1.0
		out_buf[target_res] = int(out_buf.get(target_res, 0)) + 1
		world.notify_resource_discovered(target_res)
	ent["work_progress"] = prog
	ent["output_buffer"] = out_buf
	ent["active"] = true
	ent["mining_resource"] = target_res
	_update_single_fill_ratio(ent, float(out_buf.get(target_res, 0)) / float(MAX_SOLID_OUT_BUFFER))


func _step_harvester(world: SimWorld, eid: int, ent: Dictionary, dt: float) -> void:
	var def: Dictionary = world.buildings_by_id.get("K2", {}) as Dictionary
	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var size: Vector2i = ent.get("size", Vector2i(2, 2)) as Vector2i

	var counts: Dictionary = {}
	var first_res: String = ""
	for dy: int in range(size.y):
		for dx: int in range(size.x):
			var dep: String = world.grid.get_deposit(Vector2i(origin.x + dx, origin.y + dy))
			if dep.is_empty():
				continue
			if _matches_deposit(world, dep, ["organic"], 99):
				if first_res.is_empty():
					first_res = dep
				counts[dep] = int(counts.get(dep, 0)) + 1

	if counts.is_empty():
		return

	var dom_res: String = first_res
	var best_count: int = 0
	for r_var: Variant in counts.keys():
		var r: String = str(r_var)
		var c: int = int(counts[r_var])
		if c > best_count:
			best_count = c
			dom_res = r

	var pair: Array[String] = _get_k2_outputs(dom_res)
	var primary_res: String = pair[0]
	var secondary_res: String = pair[1]
	ent["port_filters"] = {
		"out_primary": primary_res,
		"out_secondary": secondary_res if not secondary_res.is_empty() else "__none__",
	}

	var out_buf: Dictionary = ent.get("output_buffer", {}) as Dictionary
	var p_amt: int = int(out_buf.get(primary_res, 0))
	var s_amt: int = int(out_buf.get(secondary_res, 0)) if not secondary_res.is_empty() else 0
	var p_ratio: float = float(p_amt) / float(MAX_SOLID_OUT_BUFFER)
	var s_ratio: float = float(s_amt) / float(MAX_SOLID_OUT_BUFFER)
	ent["output_fill_ratios"] = [p_ratio, s_ratio]

	if p_amt >= MAX_SOLID_OUT_BUFFER or (not secondary_res.is_empty() and s_amt >= MAX_SOLID_OUT_BUFFER):
		world.set_building_warning(eid, "OUTPUT_FULL", true)
		return
	world.set_building_warning(eid, "OUTPUT_FULL", false)

	if not _ensure_fuel_if_needed(world, eid, ent, def, dt):
		return

	var base_rate: float = float(def.get("mining_rate_per_s", 0.7))
	var coverage: float = float(best_count) / float(maxi(1, size.x * size.y))
	var prog: float = float(ent.get("work_progress", 0.0)) + base_rate * coverage * dt
	var cycle: int = int(ent.get("k2_cycle", 0))
	while prog >= 1.0:
		if int(out_buf.get(primary_res, 0)) >= MAX_SOLID_OUT_BUFFER:
			break
		if not secondary_res.is_empty() and int(out_buf.get(secondary_res, 0)) >= MAX_SOLID_OUT_BUFFER:
			break
		prog -= 1.0
		cycle += 1
		out_buf[primary_res] = int(out_buf.get(primary_res, 0)) + 1
		world.notify_resource_discovered(primary_res)
		if not secondary_res.is_empty() and (cycle % 2 == 0):
			out_buf[secondary_res] = int(out_buf.get(secondary_res, 0)) + 1
			world.notify_resource_discovered(secondary_res)

	ent["k2_cycle"] = cycle
	ent["work_progress"] = prog
	ent["output_buffer"] = out_buf
	ent["active"] = true
	ent["mining_resource"] = primary_res
	ent["output_fill_ratios"] = [
		float(out_buf.get(primary_res, 0)) / float(MAX_SOLID_OUT_BUFFER),
		float(out_buf.get(secondary_res, 0)) / float(MAX_SOLID_OUT_BUFFER) if not secondary_res.is_empty() else 0.0,
	]


func _step_water_pump(world: SimWorld, eid: int, ent: Dictionary, dt: float, is_groundwater: bool) -> void:
	var bid: String = "K6" if is_groundwater else "K3"
	var def: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary
	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var size: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
	var out_res: String = "water"
	if not is_groundwater:
		for dy: int in range(size.y):
			for dx: int in range(size.x):
				var t: Vector2i = Vector2i(origin.x + dx, origin.y + dy)
				if world.grid.get_deposit(t) == "seawater" or world.grid.is_water_navigable(t):
					out_res = "seawater"
					break
			if out_res == "seawater":
				break

	var out_buf: Dictionary = ent.get("output_buffer", {}) as Dictionary
	var cur_water: float = float(out_buf.get(out_res, 0.0))
	if cur_water >= MAX_FLUID_OUT_BUFFER - 0.0001:
		world.set_building_warning(eid, "OUTPUT_FULL", true)
		_update_single_fill_ratio(ent, 1.0)
		return
	world.set_building_warning(eid, "OUTPUT_FULL", false)

	# K3 & K6 do NOT require power (Zero Softlock). K6 requires fuel.
	if is_groundwater:
		if not _ensure_fuel_if_needed(world, eid, ent, def, dt):
			return

	var rate: float = float(def.get("fluid_rate_per_s", K3_BASE_RATE))
	if is_groundwater:
		var k6_mult: float = world.get_biome_env_float(origin, "k6_yield_mult", K6_RATIO_VS_K3)
		rate = K3_BASE_RATE * maxf(0.0, k6_mult)

	# Optional power boost ONLY when real power supply exists (or entity flag)
	if _has_optional_power(world, eid, ent):
		var boost: float = float(def.get("power_boost_mult", 1.4 if is_groundwater else 2.0))
		rate *= boost

	var produced: float = rate * dt
	var new_amt: float = minf(MAX_FLUID_OUT_BUFFER, cur_water + produced)
	out_buf[out_res] = new_amt
	world.notify_resource_discovered(out_res)
	ent["output_buffer"] = out_buf
	ent["active"] = true
	ent["mining_resource"] = out_res
	_update_single_fill_ratio(ent, new_amt / MAX_FLUID_OUT_BUFFER)


func _step_lava_pump(world: SimWorld, eid: int, ent: Dictionary, dt: float) -> void:
	var def: Dictionary = world.buildings_by_id.get("K7", {}) as Dictionary
	var out_buf: Dictionary = ent.get("output_buffer", {}) as Dictionary
	var cur_lava: float = float(out_buf.get("lava", 0.0))
	if cur_lava >= MAX_FLUID_OUT_BUFFER - 0.0001:
		world.set_building_warning(eid, "OUTPUT_FULL", true)
		_update_single_fill_ratio(ent, 1.0)
		return
	world.set_building_warning(eid, "OUTPUT_FULL", false)

	var speed_mult: float = _check_power_and_fluids(world, eid, ent, def, dt)
	if speed_mult <= 0.0:
		return

	var rate: float = float(def.get("fluid_rate_per_s", 6.0)) * speed_mult
	var new_amt: float = minf(MAX_FLUID_OUT_BUFFER, cur_lava + rate * dt)
	out_buf["lava"] = new_amt
	world.notify_resource_discovered("lava")
	ent["output_buffer"] = out_buf
	ent["active"] = true
	ent["mining_resource"] = "lava"
	_update_single_fill_ratio(ent, new_amt / MAX_FLUID_OUT_BUFFER)


func _step_oil_gas_rig(world: SimWorld, eid: int, ent: Dictionary, dt: float, rig_id: String = "K8") -> void:
	var def: Dictionary = world.buildings_by_id.get(rig_id, {}) as Dictionary
	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var size: Vector2i = ent.get("size", Vector2i(3, 3)) as Vector2i

	var target_fluid: String = ""
	for dy: int in range(size.y):
		for dx: int in range(size.x):
			var dep: String = world.grid.get_deposit(Vector2i(origin.x + dx, origin.y + dy))
			if dep == "crude_oil" or dep == "natural_gas":
				target_fluid = dep
				break
		if not target_fluid.is_empty():
			break
	if target_fluid.is_empty():
		return

	var out_buf: Dictionary = ent.get("output_buffer", {}) as Dictionary
	var cur_amt: float = float(out_buf.get(target_fluid, 0.0))
	if cur_amt >= MAX_FLUID_OUT_BUFFER - 0.0001:
		world.set_building_warning(eid, "OUTPUT_FULL", true)
		_update_single_fill_ratio(ent, 1.0)
		return
	world.set_building_warning(eid, "OUTPUT_FULL", false)

	var speed_mult: float = _check_power_and_fluids(world, eid, ent, def, dt)
	if speed_mult <= 0.0:
		return

	var default_rate: float = 11.0 if rig_id == "K10" else 9.0
	var rate: float = float(def.get("fluid_rate_per_s", default_rate)) * speed_mult
	var new_amt: float = minf(MAX_FLUID_OUT_BUFFER, cur_amt + rate * dt)
	out_buf[target_fluid] = new_amt
	world.notify_resource_discovered(target_fluid)
	ent["output_buffer"] = out_buf
	ent["active"] = true
	ent["mining_resource"] = target_fluid
	_update_single_fill_ratio(ent, new_amt / MAX_FLUID_OUT_BUFFER)


func _check_power_and_fluids(world: SimWorld, eid: int, ent: Dictionary, def: Dictionary, dt: float) -> float:
	var speed_mult: float = 1.0
	if bool(def.get("requires_power", false)):
		var eff: float = world.get_entity_power_efficiency(eid)
		if eff <= 0.0001:
			world.set_building_warning(eid, "NO_POWER", true)
			return 0.0
		world.set_building_warning(eid, "NO_POWER", false)
		speed_mult *= eff

	var in_buf: Dictionary = ent.get("input_buffer", {}) as Dictionary
	var water_mult: float = world.get_water_consumption_multiplier(ent)

	# Mandatory single required_fluid_input (e.g. K8 water)
	if def.has("required_fluid_input") and def["required_fluid_input"] is Dictionary:
		var rfi: Dictionary = def["required_fluid_input"] as Dictionary
		var fid: String = str(rfi.get("resource_id", ""))
		var need: float = float(rfi.get("rate_per_s", 0.0)) * dt * (water_mult if fid == "water" else 1.0)
		if not fid.is_empty() and need > 0.0:
			var avail: float = float(in_buf.get(fid, 0.0))
			if avail < need:
				world.set_building_warning(eid, "NO_WATER", true)
				return 0.0
			in_buf[fid] = avail - need
			ent["input_buffer"] = in_buf

	# Mandatory required_fluid_inputs array (e.g. K9 coolant + lubricant)
	var req_list: Array = def.get("required_fluid_inputs", []) as Array
	if not req_list.is_empty():
		for rf_var: Variant in req_list:
			var rf: Dictionary = rf_var as Dictionary
			var fid: String = str(rf.get("resource_id", ""))
			var need: float = float(rf.get("rate_per_s", 0.0)) * dt * (water_mult if fid == "water" else 1.0)
			if float(in_buf.get(fid, 0.0)) < need:
				world.set_building_warning(eid, "NO_WATER", true)
				return 0.0
		for rf_var: Variant in req_list:
			var rf: Dictionary = rf_var as Dictionary
			var fid: String = str(rf.get("resource_id", ""))
			var need: float = float(rf.get("rate_per_s", 0.0)) * dt * (water_mult if fid == "water" else 1.0)
			in_buf[fid] = float(in_buf.get(fid, 0.0)) - need
		ent["input_buffer"] = in_buf

	world.set_building_warning(eid, "NO_WATER", false)

	# Optional boost fluids (pick best active boost)
	var best_boost: float = 1.0
	var boost_list: Array = def.get("optional_boost_fluids", []) as Array
	for bf_var: Variant in boost_list:
		var bf: Dictionary = bf_var as Dictionary
		var fid: String = str(bf.get("resource_id", ""))
		var need: float = float(bf.get("rate_per_s", 0.0)) * dt * (water_mult if fid == "water" else 1.0)
		var avail: float = float(in_buf.get(fid, 0.0))
		if avail >= need and need > 0.0:
			var mult: float = float(bf.get("speed_mult", 1.0))
			if mult > best_boost:
				best_boost = mult
	if best_boost > 1.0:
		for bf_var: Variant in boost_list:
			var bf: Dictionary = bf_var as Dictionary
			if is_equal_approx(float(bf.get("speed_mult", 1.0)), best_boost):
				var fid: String = str(bf.get("resource_id", ""))
				var need: float = float(bf.get("rate_per_s", 0.0)) * dt * (water_mult if fid == "water" else 1.0)
				in_buf[fid] = maxf(0.0, float(in_buf.get(fid, 0.0)) - need)
				ent["input_buffer"] = in_buf
				break
		speed_mult *= best_boost

	return speed_mult


func _ensure_fuel_if_needed(world: SimWorld, eid: int, ent: Dictionary, def: Dictionary, dt: float) -> bool:
	var fuel_types: Array = def.get("fuel_types", []) as Array
	if fuel_types.is_empty():
		return true

	var fuel_energy: float = float(ent.get("fuel_energy", 0.0))
	var consume_rate: float = float(def.get("fuel_consume_per_s", 0.12))
	if fuel_energy <= 0.0001:
		var in_buf: Dictionary = ent.get("input_buffer", {}) as Dictionary
		var consumed_any: bool = false
		for ft_var: Variant in fuel_types:
			var ft: String = str(ft_var)
			if int(in_buf.get(ft, 0)) > 0:
				var rem: int = int(in_buf[ft]) - 1
				if rem <= 0:
					in_buf.erase(ft)
				else:
					in_buf[ft] = rem
				ent["input_buffer"] = in_buf
				fuel_energy += _get_fuel_mj_factor(world, ft)
				consumed_any = true
				break
		if not consumed_any:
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


func _has_optional_power(world: SimWorld, eid: int, ent: Dictionary) -> bool:
	if ent.has("has_optional_power"):
		return bool(ent["has_optional_power"])
	var summary: Dictionary = world.get_power_summary()
	if float(summary.get("supply_kw", 0.0)) <= 0.0:
		return false
	return world.get_entity_power_efficiency(eid) > 0.0001


func _matches_deposit(world: SimWorld, deposit_id: String, deposit_tags: Array, hardness_max: int) -> bool:
	if not world.resources_by_id.has(deposit_id):
		return deposit_tags.is_empty()
	var res_def: Dictionary = world.resources_by_id[deposit_id] as Dictionary
	var phys: Dictionary = res_def.get("physics", {}) as Dictionary
	if int(phys.get("mine_hardness", 1)) > hardness_max:
		return false
	if deposit_tags.is_empty():
		return true
	var r_tags: Array = res_def.get("tags", []) as Array
	for dt_var: Variant in deposit_tags:
		if r_tags.has(dt_var):
			return true
	return false


func _get_k2_outputs(deposit_id: String) -> Array[String]:
	match deposit_id:
		"wood":
			return ["wood", "resin"]
		"plant_fiber":
			return ["plant_fiber", "seeds"]
		"resin":
			return ["resin", "wood"]
		"seeds":
			return ["seeds", "plant_fiber"]
		"algae":
			return ["algae", ""]
		_:
			return [deposit_id, ""]


func _update_single_fill_ratio(ent: Dictionary, ratio: float) -> void:
	ent["output_fill_ratios"] = [clampf(ratio, 0.0, 1.0)]
