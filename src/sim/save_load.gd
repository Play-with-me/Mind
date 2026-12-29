class_name SimSaveLoad
extends RefCounted

const SAVE_VERSION: int = 3


static func save_game(world: SimWorld, path: String) -> Error:
	var state: Dictionary = export_state(world)
	var json_str: String = JSON.stringify(state)
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(json_str)
	f.close()
	return OK


static func load_game(world: SimWorld, path: String) -> Error:
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return FileAccess.get_open_error()
	var text: String = f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		return ERR_PARSE_ERROR
	return import_state(world, parsed as Dictionary)


static func export_state(world: SimWorld) -> Dictionary:
	var serialized_entities: Dictionary = {}
	for eid_var: Variant in world.entities.keys():
		var eid: int = int(eid_var)
		var ent: Dictionary = (world.entities[eid] as Dictionary).duplicate(true)
		var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
		var size: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
		ent["origin"] = [origin.x, origin.y]
		ent["size"] = [size.x, size.y]
		serialized_entities[str(eid)] = ent

	var serialized_warnings: Dictionary = {}
	for eid_var: Variant in world.building_warnings.keys():
		serialized_warnings[str(int(eid_var))] = (world.building_warnings[eid_var] as Array).duplicate()

	var serialized_queue: Array[Dictionary] = []
	for plan: Dictionary in world.drone.build_queue:
		var p: Dictionary = plan.duplicate(true)
		if p.has("origin") and p["origin"] is Vector2i:
			var o: Vector2i = p["origin"] as Vector2i
			p["origin"] = [o.x, o.y]
		if p.has("tile") and p["tile"] is Vector2i:
			var t: Vector2i = p["tile"] as Vector2i
			p["tile"] = [t.x, t.y]
		if p.has("size") and p["size"] is Vector2i:
			var s: Vector2i = p["size"] as Vector2i
			p["size"] = [s.x, s.y]
		serialized_queue.append(p)

	var drone_state: Dictionary = {
		"position": [world.drone.position.x, world.drone.position.y],
		"home_position": [world.drone.home_position.x, world.drone.home_position.y],
		"move_dir": [world.drone.move_dir.x, world.drone.move_dir.y],
		"mine_tile": [world.drone.mine_tile.x, world.drone.mine_tile.y],
		"mine_cooldown": world.drone.mine_cooldown,
		"mine_progress": world.drone.mine_progress,
		"attack_cooldown": world.drone.attack_cooldown,
		"auto_combat": world.drone.auto_combat,
		"last_aim_angle": world.drone.last_aim_angle,
		"last_fired_tick": world.drone.last_fired_tick,
		"active_build_plan_id": world.drone.active_build_plan_id,
		"hp": world.drone.hp,
		"alive": world.drone.alive,
		"respawn_timer": world.drone.respawn_timer,
		"next_plan_id": world.drone._next_plan_id,
		"build_queue": serialized_queue,
	}

	var belt_slots: Dictionary = {}
	for eid_var: Variant in world.belts.slots.keys():
		var s: Dictionary = (world.belts.slots[eid_var] as Dictionary).duplicate(true)
		if s.has("origin") and s["origin"] is Vector2i:
			var o: Vector2i = s["origin"] as Vector2i
			s["origin"] = [o.x, o.y]
		belt_slots[str(int(eid_var))] = s

	var belt_junctions: Dictionary = {}
	for eid_var: Variant in world.belts.junction_slots.keys():
		var js: Dictionary = (world.belts.junction_slots[eid_var] as Dictionary).duplicate(true)
		if js.has("origin") and js["origin"] is Vector2i:
			var o: Vector2i = js["origin"] as Vector2i
			js["origin"] = [o.x, o.y]
		belt_junctions[str(int(eid_var))] = js

	var belt_rr: Dictionary = {}
	for eid_var: Variant in world.belts.splitter_rr.keys():
		belt_rr[str(int(eid_var))] = int(world.belts.splitter_rr[eid_var])

	var belt_bridge_transits: Array[Dictionary] = []
	for tr: Dictionary in world.belts.bridge_transits:
		belt_bridge_transits.append({
			"src_eid": int(tr.get("src_eid", -1)),
			"dst_eid": int(tr.get("dst_eid", -1)),
			"resource_id": str(tr.get("resource_id", "")),
			"dir": int(tr.get("dir", 0)),
			"from_dir": int(tr.get("from_dir", 0)),
			"bridge_from_x": int(tr.get("bridge_from_x", 0)),
			"bridge_from_y": int(tr.get("bridge_from_y", 0)),
			"bridge_to_x": int(tr.get("bridge_to_x", 0)),
			"bridge_to_y": int(tr.get("bridge_to_y", 0)),
			"bridge_progress": float(tr.get("bridge_progress", 0.0)),
			"span": maxi(1, int(tr.get("span", 1))),
			"moved_tick": int(tr.get("moved_tick", -1)),
		})

	var fluid_pipes: Dictionary = {}
	for eid_var: Variant in world.fluids.pipes.keys():
		var fp: Dictionary = (world.fluids.pipes[eid_var] as Dictionary).duplicate(true)
		if fp.has("origin") and fp["origin"] is Vector2i:
			var o: Vector2i = fp["origin"] as Vector2i
			fp["origin"] = [o.x, o.y]
		if fp.has("size") and fp["size"] is Vector2i:
			var sz: Vector2i = fp["size"] as Vector2i
			fp["size"] = [sz.x, sz.y]
		fluid_pipes[str(int(eid_var))] = fp

	var fluid_junctions: Dictionary = {}
	for eid_var: Variant in world.fluids.junction_pipes.keys():
		var fj: Dictionary = (world.fluids.junction_pipes[eid_var] as Dictionary).duplicate(true)
		if fj.has("origin") and fj["origin"] is Vector2i:
			var o: Vector2i = fj["origin"] as Vector2i
			fj["origin"] = [o.x, o.y]
		fluid_junctions[str(int(eid_var))] = fj

	var serialized_portals: Array[Dictionary] = []
	for p: Dictionary in world.grid.portal_spawns:
		var pt: Vector2i = p.get("tile", Vector2i.ZERO) as Vector2i
		serialized_portals.append({
			"tile": [pt.x, pt.y],
			"domain": str(p.get("domain", "ground")),
		})

	var state: Dictionary = {
		"save_version": SAVE_VERSION,
		"seed_val": world.seed_val,
		"tick_count": world.tick_count,
		"map_size": [world.grid.width, world.grid.height],
		"core_entity_id": world.core_entity_id,
		"core_origin": [world.core_origin.x, world.core_origin.y],
		"core_size": [world.core_size.x, world.core_size.y],
		"core_capacity": world.core_capacity,
		"core_inventory": world.core_inventory.duplicate(true),
		"next_entity_id": world._next_entity_id,
		"sandbox_mode": world.sandbox_mode,
		"discovered_resources": world.discovered_resources.duplicate(true),
		"revealed_techs": world.revealed_techs.duplicate(true),
		"unlocked_techs": world.unlocked_techs.duplicate(true),
		"entities": serialized_entities,
		"building_warnings": serialized_warnings,
		"fog_b64": Marshalls.raw_to_base64(world.fog.grid),
		"gravel_roads_b64": Marshalls.raw_to_base64(world.grid.gravel_roads),
		"is_rock_wall_b64": Marshalls.raw_to_base64(world.grid.is_rock_wall),
		"is_shallow_water_b64": Marshalls.raw_to_base64(world.grid.is_shallow_water),
		"is_deep_ocean_b64": Marshalls.raw_to_base64(world.grid.is_deep_ocean),
		"is_pontoon_b64": Marshalls.raw_to_base64(world.grid.is_pontoon),
		"portal_spawns": serialized_portals,
		"drone": drone_state,
		"belts": {
			"slots": belt_slots,
			"junction_slots": belt_junctions,
			"splitter_rr": belt_rr,
			"bridge_transits": belt_bridge_transits,
		},
		"fluids": {
			"segments": fluid_pipes,
			"junction_pipes": fluid_junctions,
		},
	}

	if world.combat_system != null and world.combat_system.has_method("export_state"):
		state["combat"] = world.combat_system.call("export_state")

	return state


static func import_state(world: SimWorld, state: Dictionary) -> Error:
	if not state.has("seed_val") or not state.has("map_size"):
		return ERR_INVALID_DATA

	var loaded_ver: int = int(state.get("save_version", 1))
	var map_size: Vector2i = _parse_vec2i(state["map_size"], Vector2i(128, 128))
	var seed_v: int = int(state["seed_val"])
	var was_sandbox: bool = bool(state.get("sandbox_mode", false))

	world.sandbox_mode = false
	world.init_world(seed_v, map_size)

	if loaded_ver < 2:
		world.grid.is_rock_wall.fill(0)
		world.grid.recompute_wall_darkness()
		world.grid.grid_obstacle_version += 1
	elif state.has("is_rock_wall_b64"):
		var raw_rock: PackedByteArray = Marshalls.base64_to_raw(str(state["is_rock_wall_b64"]))
		if raw_rock.size() == world.grid.is_rock_wall.size():
			world.grid.is_rock_wall = raw_rock
			world.grid.recompute_wall_darkness()
			world.grid.grid_obstacle_version += 1

	if loaded_ver >= 3:
		if state.has("is_shallow_water_b64"):
			var raw_sw: PackedByteArray = Marshalls.base64_to_raw(str(state["is_shallow_water_b64"]))
			if raw_sw.size() == world.grid.is_shallow_water.size():
				world.grid.is_shallow_water = raw_sw
		if state.has("is_deep_ocean_b64"):
			var raw_do: PackedByteArray = Marshalls.base64_to_raw(str(state["is_deep_ocean_b64"]))
			if raw_do.size() == world.grid.is_deep_ocean.size():
				world.grid.is_deep_ocean = raw_do
		if state.has("is_pontoon_b64"):
			var raw_pn: PackedByteArray = Marshalls.base64_to_raw(str(state["is_pontoon_b64"]))
			if raw_pn.size() == world.grid.is_pontoon.size():
				world.grid.is_pontoon = raw_pn
		if state.has("portal_spawns") and state["portal_spawns"] is Array:
			world.grid.portal_spawns.clear()
			for p_var: Variant in (state["portal_spawns"] as Array):
				if p_var is Dictionary:
					var pd: Dictionary = p_var as Dictionary
					world.grid.portal_spawns.append({
						"tile": _parse_vec2i(pd.get("tile", [0, 0]), Vector2i.ZERO),
						"domain": str(pd.get("domain", "ground")),
					})
		for i: int in range(world.grid.is_water.size()):
			if world.grid.is_shallow_water[i] == 1 or world.grid.is_deep_ocean[i] == 1:
				world.grid.is_water[i] = 1
		world.grid.grid_obstacle_version += 1
	else:
		world.grid.is_pontoon.fill(0)

	# Clear starter Core/grid/techs from init_world before restoring exact snapshot
	world.grid.layer_fluid.fill(-1)
	world.grid.layer_ground.fill(-1)
	world.grid.layer_air.fill(-1)
	world.grid.gravel_roads.fill(0)
	world.entities.clear()
	world.building_warnings.clear()
	world.core_inventory.clear()
	world.discovered_resources.clear()
	world.revealed_techs.clear()
	world.unlocked_techs.clear()
	world.belts.reset()
	world.fluids.reset()
	world.extractors.reset()
	world.crafters.reset()
	world.generators.reset()
	world.power_grid.reset()

	world.tick_count = int(state.get("tick_count", 0))
	world.core_entity_id = int(state.get("core_entity_id", 1))
	world.core_origin = _parse_vec2i(state.get("core_origin", [0, 0]), world.core_origin)
	world.core_size = _parse_vec2i(state.get("core_size", [5, 5]), world.core_size)
	world.core_capacity = int(state.get("core_capacity", SimWorld.BASE_CORE_CAPACITY))
	world._next_entity_id = int(state.get("next_entity_id", 1))
	world.sandbox_mode = was_sandbox

	var raw_inv: Dictionary = state.get("core_inventory", {}) as Dictionary
	for k_var: Variant in raw_inv.keys():
		var amt: int = int(raw_inv[k_var])
		if amt > 0:
			world.core_inventory[str(k_var)] = amt

	for k_var: Variant in (state.get("discovered_resources", {}) as Dictionary).keys():
		world.discovered_resources[str(k_var)] = true
	for k_var: Variant in (state.get("revealed_techs", {}) as Dictionary).keys():
		world.revealed_techs[str(k_var)] = true
	for k_var: Variant in (state.get("unlocked_techs", {}) as Dictionary).keys():
		world.unlocked_techs[str(k_var)] = true

	var raw_entities: Dictionary = state.get("entities", {}) as Dictionary
	for eid_key: Variant in raw_entities.keys():
		var eid: int = int(eid_key)
		var raw_ent: Dictionary = (raw_entities[eid_key] as Dictionary).duplicate(true)
		var origin: Vector2i = _parse_vec2i(raw_ent.get("origin", [0, 0]), Vector2i.ZERO)
		var size: Vector2i = _parse_vec2i(raw_ent.get("size", [1, 1]), Vector2i.ONE)
		var layer: int = int(raw_ent.get("layer", SimWorld.Layer.LAYER_GROUND))
		raw_ent["entity_id"] = eid
		raw_ent["origin"] = origin
		raw_ent["size"] = size
		raw_ent["layer"] = layer
		raw_ent["dir"] = int(raw_ent.get("dir", 0))
		raw_ent["vision_radius"] = int(raw_ent.get("vision_radius", SimWorld.DEFAULT_BUILDING_VISION_RADIUS))
		raw_ent["storage_total"] = int(raw_ent.get("storage_total", 0))
		raw_ent["k2_cycle"] = int(raw_ent.get("k2_cycle", 0))

		var fill_typed: Array[float] = []
		for r_var: Variant in (raw_ent.get("output_fill_ratios", []) as Array):
			fill_typed.append(float(r_var))
		raw_ent["output_fill_ratios"] = fill_typed

		raw_ent["input_buffer"] = _restore_resource_map(world, raw_ent.get("input_buffer", {}) as Dictionary)
		raw_ent["output_buffer"] = _restore_resource_map(world, raw_ent.get("output_buffer", {}) as Dictionary)
		if raw_ent.has("storage"):
			raw_ent["storage"] = _restore_solid_map(raw_ent.get("storage", {}) as Dictionary)

		world.entities[eid] = raw_ent
		world.grid.set_entity_rect(origin, size, layer, eid)

	var raw_warnings: Dictionary = state.get("building_warnings", {}) as Dictionary
	for eid_key: Variant in raw_warnings.keys():
		var eid: int = int(eid_key)
		var w_arr: Array[String] = []
		for w_var: Variant in (raw_warnings[eid_key] as Array):
			w_arr.append(str(w_var))
		world.building_warnings[eid] = w_arr

	if state.has("fog_b64"):
		var raw_fog: PackedByteArray = Marshalls.base64_to_raw(str(state["fog_b64"]))
		if raw_fog.size() == world.fog.grid.size():
			world.fog.grid = raw_fog
			world.fog.sync_from_loaded_grid()
	world.mark_fog_dirty()

	if state.has("gravel_roads_b64"):
		var raw_gravel: PackedByteArray = Marshalls.base64_to_raw(str(state["gravel_roads_b64"]))
		if raw_gravel.size() == world.grid.gravel_roads.size():
			world.grid.gravel_roads = raw_gravel

	if state.has("drone"):
		var d: Dictionary = state["drone"] as Dictionary
		world.drone.position = _parse_vec2(d.get("position", [0.0, 0.0]), world.drone.position)
		world.drone.home_position = _parse_vec2(d.get("home_position", [0.0, 0.0]), world.drone.home_position)
		world.drone.move_dir = _parse_vec2(d.get("move_dir", [0.0, 0.0]), Vector2.ZERO)
		world.drone.mine_tile = _parse_vec2i(d.get("mine_tile", [-1, -1]), Vector2i(-1, -1))
		world.drone.mine_cooldown = float(d.get("mine_cooldown", 0.0))
		world.drone.mine_progress = float(d.get("mine_progress", 0.0))
		world.drone.attack_cooldown = float(d.get("attack_cooldown", 0.0))
		world.drone.auto_combat = bool(d.get("auto_combat", true))
		world.drone.last_aim_angle = float(d.get("last_aim_angle", 0.0))
		world.drone.last_fired_tick = int(d.get("last_fired_tick", -100))
		world.drone.active_build_plan_id = int(d.get("active_build_plan_id", -1))
		world.drone.combat_fire = false
		world.drone.aim_world_pos = Vector2.INF
		world.drone.hp = float(d.get("hp", PlayerDrone.MAX_HP))
		world.drone.alive = bool(d.get("alive", true))
		world.drone.respawn_timer = float(d.get("respawn_timer", 0.0))
		world.drone._next_plan_id = int(d.get("next_plan_id", 1))
		world.drone.build_queue.clear()
		for plan_var: Variant in (d.get("build_queue", []) as Array):
			var p: Dictionary = (plan_var as Dictionary).duplicate(true)
			p["plan_id"] = int(p.get("plan_id", 1))
			if p.has("origin"):
				p["origin"] = _parse_vec2i(p["origin"], Vector2i.ZERO)
			if p.has("tile"):
				p["tile"] = _parse_vec2i(p["tile"], Vector2i.ZERO)
			p["size"] = _parse_vec2i(p.get("size", [1, 1]), Vector2i.ONE)
			if p.has("dir"):
				p["dir"] = int(p["dir"])
			if p.has("layer_override"):
				p["layer_override"] = int(p["layer_override"])
			p["layer"] = int(p.get("layer", SimWorld.Layer.LAYER_GROUND))
			p["progress"] = float(p.get("progress", 0.0))
			p["total_time_s"] = maxf(0.01, float(p.get("total_time_s", 0.25)))
			p["prepaid_cost"] = _restore_solid_map(p.get("prepaid_cost", {}) as Dictionary)
			world.drone.build_queue.append(p)

	if state.has("belts"):
		var b: Dictionary = state["belts"] as Dictionary
		var b_slots: Dictionary = b.get("slots", {}) as Dictionary
		for eid_key: Variant in b_slots.keys():
			var eid: int = int(eid_key)
			var s: Dictionary = (b_slots[eid_key] as Dictionary).duplicate(true)
			s["origin"] = _parse_vec2i(s.get("origin", [0, 0]), Vector2i.ZERO)
			s["dir"] = int(s.get("dir", 0))
			s["from_dir"] = int(s.get("from_dir", 0))
			s["moved_tick"] = int(s.get("moved_tick", -1))
			s["progress"] = float(s.get("progress", 0.0))
			world.belts.slots[eid] = s

		var b_junc: Dictionary = b.get("junction_slots", {}) as Dictionary
		for eid_key: Variant in b_junc.keys():
			var eid: int = int(eid_key)
			var js: Dictionary = (b_junc[eid_key] as Dictionary).duplicate(true)
			js["origin"] = _parse_vec2i(js.get("origin", [0, 0]), Vector2i.ZERO)
			for lk: String in ["horiz", "vert"]:
				if js.has(lk):
					var lane: Dictionary = js[lk] as Dictionary
					lane["dir"] = int(lane.get("dir", 0))
					lane["moved_tick"] = int(lane.get("moved_tick", -1))
					lane["progress"] = float(lane.get("progress", 0.0))
					js[lk] = lane
			world.belts.junction_slots[eid] = js

		var b_rr: Dictionary = b.get("splitter_rr", {}) as Dictionary
		for eid_key: Variant in b_rr.keys():
			world.belts.splitter_rr[int(eid_key)] = int(b_rr[eid_key])

		var b_transits: Array = b.get("bridge_transits", []) as Array
		for tr_var: Variant in b_transits:
			if tr_var is Dictionary:
				var tr: Dictionary = tr_var as Dictionary
				world.belts.bridge_transits.append({
					"src_eid": int(tr.get("src_eid", -1)),
					"dst_eid": int(tr.get("dst_eid", -1)),
					"resource_id": str(tr.get("resource_id", "")),
					"dir": int(tr.get("dir", 0)),
					"from_dir": int(tr.get("from_dir", 0)),
					"bridge_from_x": int(tr.get("bridge_from_x", 0)),
					"bridge_from_y": int(tr.get("bridge_from_y", 0)),
					"bridge_to_x": int(tr.get("bridge_to_x", 0)),
					"bridge_to_y": int(tr.get("bridge_to_y", 0)),
					"bridge_progress": float(tr.get("bridge_progress", 0.0)),
					"span": maxi(1, int(tr.get("span", 1))),
					"moved_tick": int(tr.get("moved_tick", -1)),
				})

	if state.has("fluids"):
		var fl: Dictionary = state["fluids"] as Dictionary
		var f_segs: Dictionary = fl.get("segments", {}) as Dictionary
		for eid_key: Variant in f_segs.keys():
			var eid: int = int(eid_key)
			var fp: Dictionary = (f_segs[eid_key] as Dictionary).duplicate(true)
			fp["entity_id"] = eid
			fp["origin"] = _parse_vec2i(fp.get("origin", [0, 0]), Vector2i.ZERO)
			fp["size"] = _parse_vec2i(fp.get("size", [1, 1]), Vector2i.ONE)
			fp["flow_dir"] = int(fp.get("flow_dir", 0))
			fp["amount"] = float(fp.get("amount", 0.0))
			fp["capacity"] = float(fp.get("capacity", 20.0))
			world.fluids.pipes[eid] = fp

		var f_junc: Dictionary = fl.get("junction_pipes", {}) as Dictionary
		for eid_key: Variant in f_junc.keys():
			var eid: int = int(eid_key)
			var fj: Dictionary = (f_junc[eid_key] as Dictionary).duplicate(true)
			fj["entity_id"] = eid
			fj["origin"] = _parse_vec2i(fj.get("origin", [0, 0]), Vector2i.ZERO)
			for lk: String in ["horiz", "vert"]:
				if fj.has(lk):
					var lane: Dictionary = fj[lk] as Dictionary
					lane["dir"] = int(lane.get("dir", 0))
					lane["amount"] = float(lane.get("amount", 0.0))
					lane["capacity"] = float(lane.get("capacity", 22.0))
					fj[lk] = lane
			world.fluids.junction_pipes[eid] = fj

	world.rebuild_entity_caches()
	world._recompute_core_capacity()
	world.power_grid.mark_dirty()
	world.power_grid.step_tick(world, 0.0)

	if state.has("combat") and world.combat_system != null and world.combat_system.has_method("import_state"):
		world.combat_system.call("import_state", state["combat"])

	return OK


static func _restore_resource_map(world: SimWorld, raw: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k_var: Variant in raw.keys():
		var rid: String = str(k_var)
		if SimPorts.is_resource_fluid(world, rid):
			out[rid] = float(raw[k_var])
		else:
			out[rid] = int(raw[k_var])
	return out


static func _restore_solid_map(raw: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k_var: Variant in raw.keys():
		out[str(k_var)] = int(raw[k_var])
	return out


static func _parse_vec2i(raw: Variant, fallback: Vector2i) -> Vector2i:
	if raw is Vector2i:
		return raw as Vector2i
	if raw is Array:
		var a: Array = raw as Array
		if a.size() >= 2:
			return Vector2i(int(a[0]), int(a[1]))
	return fallback


static func _parse_vec2(raw: Variant, fallback: Vector2) -> Vector2:
	if raw is Vector2:
		return raw as Vector2
	if raw is Array:
		var a: Array = raw as Array
		if a.size() >= 2:
			return Vector2(float(a[0]), float(a[1]))
	return fallback
