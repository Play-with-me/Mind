class_name SimGenerators
extends RefCounted

const MAX_D6_STONE_BUFFER: int = 10
const D8_MELTDOWN_RADIUS_TILES: float = 6.0
const D8_MELTDOWN_AOE_DAMAGE: float = 600.0
const D8_COOLANT_RATE_PER_S: float = 4.0


func reset() -> void:
	pass


func on_entity_removed(_eid: int) -> void:
	pass


func step_tick(world: SimWorld, dt: float) -> void:
	for eid: int in world.generator_eids:
		if not world.entities.has(eid):
			continue
		var ent: Dictionary = world.entities[eid] as Dictionary
		var bid: String = str(ent.get("building_id", ""))

		match bid:
			"D1":
				_step_d1_steam(world, eid, ent, dt)
			"D5":
				_step_d5_passive(world, eid, ent)
			"D6":
				_step_d6_geothermal(world, eid, ent, dt)
			"D7":
				_step_d7_turbine(world, eid, ent, dt)
			"D8":
				_step_d8_reactor(world, eid, ent, dt)


func _step_d1_steam(world: SimWorld, eid: int, ent: Dictionary, dt: float) -> void:
	var def: Dictionary = world.buildings_by_id.get("D1", {}) as Dictionary
	var in_buf: Dictionary = ent.get("input_buffer", {}) as Dictionary
	var water_mult: float = world.get_water_consumption_multiplier(ent)

	var rfi: Dictionary = def.get("required_fluid_input", { "resource_id": "water", "rate_per_s": 3.0 }) as Dictionary
	var water_need: float = float(rfi.get("rate_per_s", 3.0)) * dt * water_mult
	var water_avail: float = float(in_buf.get("water", 0.0))

	if water_avail + 0.0001 < water_need:
		world.set_building_warning(eid, "NO_WATER", true)
		ent["active_power_kw"] = 0.0
		ent["is_generating"] = false
		return
	world.set_building_warning(eid, "NO_WATER", false)

	if not _ensure_fuel(world, eid, ent, def, dt):
		ent["active_power_kw"] = 0.0
		ent["is_generating"] = false
		return

	in_buf = ent.get("input_buffer", {}) as Dictionary
	in_buf["water"] = maxf(0.0, float(in_buf.get("water", 0.0)) - water_need)
	ent["input_buffer"] = in_buf
	ent["active_power_kw"] = float(def.get("power_kw", 90.0))
	ent["is_generating"] = true


func _step_d5_passive(world: SimWorld, _eid: int, ent: Dictionary) -> void:
	var def: Dictionary = world.buildings_by_id.get("D5", {}) as Dictionary
	var base_kw: float = float(def.get("power_kw", 24.0))
	var mod: float = 1.0
	if bool(def.get("uses_biome_solar_wind_modifier", false)):
		var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
		var biome_id: String = world.grid.get_biome_id(origin)
		if world.biomes_by_id.has(biome_id):
			var b_def: Dictionary = world.biomes_by_id[biome_id] as Dictionary
			var env: Dictionary = b_def.get("environment", {}) as Dictionary
			var solar: float = float(env.get("solar_efficiency", 1.0))
			var wind: float = float(env.get("wind_efficiency", 1.0))
			mod = maxf(0.5, (solar + wind) * 0.5)
	ent["active_power_kw"] = base_kw * mod
	ent["is_generating"] = true


func _step_d6_geothermal(world: SimWorld, eid: int, ent: Dictionary, dt: float) -> void:
	var def: Dictionary = world.buildings_by_id.get("D6", {}) as Dictionary
	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var size: Vector2i = ent.get("size", Vector2i(3, 3)) as Vector2i

	# Verify adjacent lava tile OR piped lava fluid (via V13)
	var has_lava_tile: bool = false
	var perim: Array[Dictionary] = SimPorts.get_perimeter_tiles(origin, size)
	for entry: Dictionary in perim:
		if world.grid.is_lava_tile(entry["outside"] as Vector2i):
			has_lava_tile = true
			break

	var in_buf: Dictionary = ent.get("input_buffer", {}) as Dictionary
	var lava_need: float = 4.0 * dt
	var using_piped_lava: bool = false
	if not has_lava_tile:
		var lava_avail: float = float(in_buf.get("lava", 0.0))
		if lava_avail + 0.0001 < lava_need:
			ent["active_power_kw"] = 0.0
			ent["is_generating"] = false
			return
		using_piped_lava = true

	var out_buf: Dictionary = ent.get("output_buffer", {}) as Dictionary
	var stone_amt: int = int(out_buf.get("stone", 0))
	ent["output_fill_ratios"] = [clampf(float(stone_amt) / float(MAX_D6_STONE_BUFFER), 0.0, 1.0)]
	if stone_amt >= MAX_D6_STONE_BUFFER:
		world.set_building_warning(eid, "OUTPUT_FULL", true)
		ent["active_power_kw"] = 0.0
		ent["is_generating"] = false
		return
	world.set_building_warning(eid, "OUTPUT_FULL", false)

	var water_mult: float = world.get_water_consumption_multiplier(ent)
	var rfi: Dictionary = def.get("required_fluid_input", { "resource_id": "water", "rate_per_s": 5.0 }) as Dictionary
	var water_need: float = float(rfi.get("rate_per_s", 5.0)) * dt * water_mult
	var water_avail: float = float(in_buf.get("water", 0.0))

	if water_avail + 0.0001 < water_need:
		world.set_building_warning(eid, "NO_WATER", true)
		ent["active_power_kw"] = 0.0
		ent["is_generating"] = false
		return
	world.set_building_warning(eid, "NO_WATER", false)

	in_buf["water"] = maxf(0.0, water_avail - water_need)
	if using_piped_lava:
		in_buf["lava"] = maxf(0.0, float(in_buf.get("lava", 0.0)) - lava_need)
	ent["input_buffer"] = in_buf

	# Produce stone byproduct
	var byp: Dictionary = def.get("byproduct", { "resource_id": "stone", "rate_per_s": 0.4 }) as Dictionary
	var byp_rate: float = float(byp.get("rate_per_s", 0.4))
	var prog: float = float(ent.get("work_progress", 0.0)) + byp_rate * dt
	while prog >= 1.0 and int(out_buf.get("stone", 0)) < MAX_D6_STONE_BUFFER:
		prog -= 1.0
		out_buf["stone"] = int(out_buf.get("stone", 0)) + 1
	ent["work_progress"] = prog
	ent["output_buffer"] = out_buf
	ent["output_fill_ratios"] = [clampf(float(out_buf.get("stone", 0)) / float(MAX_D6_STONE_BUFFER), 0.0, 1.0)]

	ent["active_power_kw"] = float(def.get("power_kw", 420.0))
	ent["is_generating"] = true


func _step_d7_turbine(world: SimWorld, eid: int, ent: Dictionary, dt: float) -> void:
	var def: Dictionary = world.buildings_by_id.get("D7", {}) as Dictionary
	var in_buf: Dictionary = ent.get("input_buffer", {}) as Dictionary
	var water_mult: float = world.get_water_consumption_multiplier(ent)

	var rfi: Dictionary = def.get("required_fluid_input", { "resource_id": "water", "rate_per_s": 4.0 }) as Dictionary
	var cool_rate: float = float(rfi.get("rate_per_s", 4.0)) * dt * water_mult
	var use_coolant: bool = float(in_buf.get("coolant", 0.0)) >= cool_rate * 0.5
	var water_avail: float = float(in_buf.get("water", 0.0))

	if not use_coolant and water_avail + 0.0001 < cool_rate:
		world.set_building_warning(eid, "NO_WATER", true)
		ent["active_power_kw"] = 0.0
		ent["is_generating"] = false
		return
	world.set_building_warning(eid, "NO_WATER", false)

	if not _ensure_fuel(world, eid, ent, def, dt):
		ent["active_power_kw"] = 0.0
		ent["is_generating"] = false
		return

	in_buf = ent.get("input_buffer", {}) as Dictionary
	var mult: float = 1.0
	if use_coolant:
		in_buf["coolant"] = maxf(0.0, float(in_buf.get("coolant", 0.0)) - cool_rate * 0.5)
		mult = 1.1
	else:
		in_buf["water"] = maxf(0.0, float(in_buf.get("water", 0.0)) - cool_rate)
	ent["input_buffer"] = in_buf
	ent["active_power_kw"] = float(def.get("power_kw", 550.0)) * mult
	ent["is_generating"] = true


func _step_d8_reactor(world: SimWorld, eid: int, ent: Dictionary, dt: float) -> void:
	var def: Dictionary = world.buildings_by_id.get("D8", {}) as Dictionary
	var in_buf: Dictionary = ent.get("input_buffer", {}) as Dictionary
	var explode_s: float = float(def.get("overheat_explode_s", 10.0))
	var water_mult: float = world.get_water_consumption_multiplier(ent)

	# Bootstrap check (requires initial grid power or battery until ignited)
	var bootstrapped: bool = bool(ent.get("is_bootstrapped", false))
	if not bootstrapped:
		var eff: float = world.get_entity_power_efficiency(eid)
		var sub_avail: bool = bool(ent.get("has_bootstrap_supply", false)) or eff > 0.05
		if not sub_avail:
			world.set_building_warning(eid, "NO_POWER", true)
			ent["active_power_kw"] = 0.0
			ent["is_generating"] = false
			ent["overheat_countdown"] = explode_s
			return
		world.set_building_warning(eid, "NO_POWER", false)

	# Fuel check (power_core or nuclear_fuel)
	var has_fuel_ready: bool = float(ent.get("fuel_energy", 0.0)) > 0.0001 or int(in_buf.get("power_core", 0)) > 0 or int(in_buf.get("nuclear_fuel", 0)) > 0
	if not has_fuel_ready:
		world.set_building_warning(eid, "NO_FUEL", true)
		ent["active_power_kw"] = 0.0
		ent["is_generating"] = false
		ent["is_bootstrapped"] = false
		ent["overheat_timer"] = maxf(0.0, float(ent.get("overheat_timer", 0.0)) - dt)
		ent["overheat_countdown"] = maxf(0.0, explode_s - float(ent["overheat_timer"]))
		if float(ent["overheat_timer"]) <= 0.01:
			world.set_building_warning(eid, "OVERHEAT", false)
		return

	# Check coolant
	var coolant_need: float = D8_COOLANT_RATE_PER_S * dt * water_mult
	var coolant_avail: float = float(in_buf.get("coolant", 0.0))
	if coolant_avail + 0.0001 < coolant_need:
		world.set_building_warning(eid, "NO_WATER", true)
		world.set_building_warning(eid, "OVERHEAT", true)
		var oh: float = float(ent.get("overheat_timer", 0.0)) + dt
		ent["overheat_timer"] = oh
		ent["overheat_countdown"] = maxf(0.0, explode_s - oh)
		ent["active_power_kw"] = 0.0
		ent["is_generating"] = false
		if oh >= explode_s:
			_detonate_d8(world, eid, ent)
		return

	world.set_building_warning(eid, "NO_WATER", false)
	var oh_decay: float = maxf(0.0, float(ent.get("overheat_timer", 0.0)) - dt * 2.0)
	ent["overheat_timer"] = oh_decay
	ent["overheat_countdown"] = maxf(0.0, explode_s - oh_decay)
	if oh_decay <= 0.01:
		world.set_building_warning(eid, "OVERHEAT", false)

	if not _ensure_fuel(world, eid, ent, def, dt):
		ent["active_power_kw"] = 0.0
		ent["is_generating"] = false
		return

	in_buf = ent.get("input_buffer", {}) as Dictionary
	in_buf["coolant"] = maxf(0.0, float(in_buf.get("coolant", 0.0)) - coolant_need)
	ent["input_buffer"] = in_buf
	ent["is_bootstrapped"] = true
	ent["active_power_kw"] = float(def.get("power_kw", 2600.0))
	ent["is_generating"] = true


func _detonate_d8(world: SimWorld, d8_eid: int, d8_ent: Dictionary) -> void:
	var origin: Vector2i = d8_ent.get("origin", Vector2i.ZERO) as Vector2i
	var size: Vector2i = d8_ent.get("size", Vector2i(4, 4)) as Vector2i
	var center: Vector2 = Vector2(float(origin.x) + float(size.x) * 0.5, float(origin.y) + float(size.y) * 0.5)

	var to_destroy: Array[int] = [d8_eid]
	for other_var: Variant in world.entities.keys():
		var oeid: int = int(other_var)
		if oeid == d8_eid:
			continue
		var oent: Dictionary = world.entities[oeid] as Dictionary
		var oo: Vector2i = oent.get("origin", Vector2i.ZERO) as Vector2i
		var os: Vector2i = oent.get("size", Vector2i.ONE) as Vector2i
		var oc: Vector2 = Vector2(float(oo.x) + float(os.x) * 0.5, float(oo.y) + float(os.y) * 0.5)
		var dist: float = center.distance_to(oc)
		if dist <= D8_MELTDOWN_RADIUS_TILES + maxf(float(size.x), float(size.y)) * 0.5:
			var falloff: float = clampf(1.0 - (dist / (D8_MELTDOWN_RADIUS_TILES + 2.5)), 0.25, 1.0)
			var dmg: float = D8_MELTDOWN_AOE_DAMAGE * falloff
			var new_hp: float = float(oent.get("hp", 100.0)) - dmg
			oent["hp"] = new_hp
			if new_hp <= 0.0 and oeid != world.core_entity_id:
				to_destroy.append(oeid)

	for kill_eid: int in to_destroy:
		world.destroy_entity(kill_eid)


func _ensure_fuel(world: SimWorld, eid: int, ent: Dictionary, def: Dictionary, dt: float) -> bool:
	var fuel_types: Array = def.get("accepted_fuels", def.get("fuel_types", [])) as Array
	if fuel_types.is_empty():
		return true

	var fuel_energy: float = float(ent.get("fuel_energy", 0.0))
	var consume_rate: float = float(def.get("fuel_consume_per_s", 0.25))

	if fuel_energy <= 0.0001:
		var in_buf: Dictionary = ent.get("input_buffer", {}) as Dictionary
		var consumed: bool = false
		for ft_var: Variant in fuel_types:
			var ft: String = str(ft_var)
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
