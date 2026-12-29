class_name TurretManager
extends RefCounted

# Handles all fixed weapon turrets W1-W10 (M1 W1-W4 + M2-M3 W5-W10).
# Driven 100% by data/combat.json & data/buildings.json.
# 100% headless Typed GDScript.

const W5_FLUID_COST_PER_SHOT: float = 0.2

var turret_defs: Dictionary = {}
var _known_solid_ammo: Dictionary = {}
var _turret_state: Dictionary = {} # eid -> { aim_angle, cooldown_s, last_fired_tick, active_ammo_id }


func load_from_combat_data(combat_json: Dictionary) -> void:
	turret_defs.clear()
	_known_solid_ammo.clear()
	var list: Array = combat_json.get("turrets", []) as Array
	for t_var: Variant in list:
		var t: Dictionary = t_var as Dictionary
		var bid: String = str(t.get("building_id", ""))
		if bid.is_empty() or bool(t.get("is_ammo_relay", false)):
			continue
		var norm_t: Dictionary = t.duplicate(true)
		var norm_layers: Array[int] = []
		for l_var: Variant in (norm_t.get("target_layers", [1]) as Array):
			norm_layers.append(int(l_var))
		norm_t["target_layers"] = norm_layers
		var norm_domains: Array[String] = []
		if norm_t.has("target_domains") and norm_t["target_domains"] is Array:
			for d_var: Variant in (norm_t["target_domains"] as Array):
				norm_domains.append(str(d_var))
		norm_t["target_domains"] = norm_domains
		turret_defs[bid] = norm_t
		var ammo_opts: Array = norm_t.get("ammo_options", []) as Array
		for a_var: Variant in ammo_opts:
			var a: Dictionary = a_var as Dictionary
			var aid: String = str(a.get("ammo_id", ""))
			if not aid.is_empty() and not (aid in ["crude_oil", "liquid_fuel"]):
				_known_solid_ammo[aid] = true


func reset() -> void:
	_turret_state.clear()


func is_known_solid_ammo(resource_id: String) -> bool:
	return _known_solid_ammo.has(resource_id)


func can_accept_ammo(world: SimWorld, turret_eid: int, ammo_id: String) -> bool:
	if world == null or not world.entities.has(turret_eid) or ammo_id.is_empty():
		return false
	var ent: Dictionary = world.entities[turret_eid] as Dictionary
	var bid: String = str(ent.get("building_id", ""))
	if not turret_defs.has(bid):
		return false
	var tdef: Dictionary = turret_defs[bid] as Dictionary
	var ammo_opts: Array = tdef.get("ammo_options", []) as Array
	var matches: bool = false
	for a_var: Variant in ammo_opts:
		if str((a_var as Dictionary).get("ammo_id", "")) == ammo_id:
			matches = true
			break
	if not matches:
		return false

	var cap: int = int(tdef.get("ammo_capacity", 20))
	var in_buf: Dictionary = ent.get("input_buffer", {}) as Dictionary
	var cur_total: int = 0
	for a_var: Variant in ammo_opts:
		var aid: String = str((a_var as Dictionary).get("ammo_id", ""))
		if not SimPorts.is_resource_fluid(world, aid):
			cur_total += int(in_buf.get(aid, 0))
	return cur_total < cap


func get_turrets_snapshot() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for eid_var: Variant in _turret_state.keys():
		var st: Dictionary = _turret_state[eid_var] as Dictionary
		out.append({
			"entity_id": int(eid_var),
			"aim_angle": float(st.get("aim_angle", 0.0)),
			"cooldown_s": float(st.get("cooldown_s", 0.0)),
			"last_fired_tick": int(st.get("last_fired_tick", -1)),
			"active_ammo_id": str(st.get("active_ammo_id", "")),
		})
	return out


func step_tick(
	world: SimWorld,
	enemy_mgr: EnemyManager,
	projectile_mgr: ProjectileManager,
	dt: float
) -> void:
	if world == null or enemy_mgr == null or projectile_mgr == null:
		return

	# Prune destroyed turret states
	var stale_eids: Array[int] = []
	for eid_var: Variant in _turret_state.keys():
		var eid: int = int(eid_var)
		if not world.entities.has(eid):
			stale_eids.append(eid)
	for eid: int in stale_eids:
		_turret_state.erase(eid)

	for eid_var: Variant in world.entities.keys():
		var eid: int = int(eid_var)
		var ent: Dictionary = world.entities[eid] as Dictionary
		var bid: String = str(ent.get("building_id", ""))
		if not turret_defs.has(bid):
			continue

		var tdef: Dictionary = turret_defs[bid] as Dictionary
		var bdef: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary
		var st: Dictionary = _ensure_state(eid, ent)

		# Always tick down cooldown
		var cd: float = maxf(0.0, float(st["cooldown_s"]) - dt)
		st["cooldown_s"] = cd

		# 1. Check Per-Entity Power Requirement (supports D4 Diode sub-grid isolation)
		var needs_power: bool = int(tdef.get("power_kw", 0)) < 0 or bool(bdef.get("requires_power", false))
		var speed_mult: float = 1.0
		if needs_power:
			var power_eff: float = world.get_entity_power_efficiency(eid)
			if power_eff <= 0.01:
				world.set_building_warning(eid, "NO_POWER", true)
				continue
			world.set_building_warning(eid, "NO_POWER", false)
			speed_mult *= power_eff

		# 2. Check Coolant (optional speed boost or mandatory for W9)
		var in_buf: Dictionary = ent.get("input_buffer", {}) as Dictionary
		var coolant_id: String = str(tdef.get("coolant_resource_id", ""))
		var coolant_rate: float = float(tdef.get("coolant_rate_per_s", 0.0))
		var coolant_mult: float = float(tdef.get("coolant_speed_mult", 1.0))
		var coolant_mandatory: bool = bool(tdef.get("coolant_mandatory", false))
		var has_coolant: bool = false

		if not coolant_id.is_empty():
			var avail_cool: float = float(in_buf.get(coolant_id, 0.0))
			if avail_cool > 0.001 and avail_cool >= coolant_rate * dt:
				has_coolant = true
				speed_mult *= coolant_mult
				world.set_building_warning(eid, "NO_WATER", false)
			elif coolant_mandatory:
				world.set_building_warning(eid, "NO_WATER", true)
				continue

		var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
		var size: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
		var center_px := Vector2(
			(float(origin.x) + float(size.x) * 0.5) * SimWorld.TILE_SIZE,
			(float(origin.y) + float(size.y) * 0.5) * SimWorld.TILE_SIZE
		)
		var range_px: float = float(tdef.get("range_tiles", 10.0)) * SimWorld.TILE_SIZE
		var fire_rate: float = maxf(0.05, float(tdef.get("fire_rate_per_s", 1.0)))

		# 3. Special Case: W8 Missile Interceptor targets enemy interceptable projectiles
		if bool(tdef.get("intercepts_projectiles", false)):
			var target_puid: int = projectile_mgr.find_interceptable_target(center_px, range_px)
			if target_puid == -1:
				continue
			for p: Dictionary in projectile_mgr.projectiles:
				if int(p["uid"]) == target_puid:
					var ppos: Vector2 = p.get("position", center_px) as Vector2
					_set_aim_angle(ent, st, (ppos - center_px).angle())
					break
			if has_coolant and coolant_rate > 0.0:
				_consume_coolant(in_buf, ent, coolant_id, coolant_rate * dt)
			if cd <= 0.0:
				var intercept_dmg: float = float(tdef.get("intercept_damage", 60.0))
				projectile_mgr.intercept_projectile(target_puid, intercept_dmg)
				st["cooldown_s"] = 1.0 / (fire_rate * speed_mult)
				st["last_fired_tick"] = world.tick_count
			continue

		# 4. Select best available ammo (if ammo-using turret)
		var ammo_opts: Array = tdef.get("ammo_options", []) as Array
		var chosen_ammo: Dictionary = {}
		var is_energy_only: bool = ammo_opts.is_empty()
		if not is_energy_only:
			chosen_ammo = _pick_best_ammo(world, in_buf, ammo_opts)
			if chosen_ammo.is_empty():
				continue
			st["active_ammo_id"] = str(chosen_ammo.get("ammo_id", ""))
		else:
			st["active_ammo_id"] = "energy"

		# 5. Find closest valid enemy matching target_layers ([1], [2], or [1, 2]) and optional target_domains
		var target_layers: Array = tdef.get("target_layers", [1]) as Array
		var target_domains: Array = tdef.get("target_domains", []) as Array
		var target_enemy: Dictionary = _find_nearest_enemy(enemy_mgr.enemies, center_px, range_px, target_layers, target_domains)
		if target_enemy.is_empty():
			continue

		var target_pos: Vector2 = target_enemy.get("position", center_px) as Vector2
		_set_aim_angle(ent, st, (target_pos - center_px).angle())

		if has_coolant and coolant_rate > 0.0:
			_consume_coolant(in_buf, ent, coolant_id, coolant_rate * dt)

		if cd > 0.0:
			continue

		# 6. Fire!
		if not is_energy_only:
			var ammo_id: String = str(chosen_ammo.get("ammo_id", ""))
			if SimPorts.is_resource_fluid(world, ammo_id):
				var cur_f: float = float(in_buf.get(ammo_id, 0.0))
				if cur_f < W5_FLUID_COST_PER_SHOT:
					continue
				var rem_f: float = cur_f - W5_FLUID_COST_PER_SHOT
				if rem_f <= 0.0001:
					in_buf.erase(ammo_id)
				else:
					in_buf[ammo_id] = rem_f
			else:
				var cur_s: int = int(in_buf.get(ammo_id, 0))
				if cur_s < 1:
					continue
				var rem_s: int = cur_s - 1
				if rem_s <= 0:
					in_buf.erase(ammo_id)
				else:
					in_buf[ammo_id] = rem_s
			ent["input_buffer"] = in_buf

		var target_layer_filter: int = int(target_layers[0]) if target_layers.size() == 1 else 0

		if is_energy_only:
			# W7 Arc / Laser: instant armor-piercing beam hit
			var dmg: float = float(tdef.get("base_damage", 42.0))
			var pierce: float = float(tdef.get("armor_pierce", 12.0))
			var e_armor: float = float(target_enemy.get("armor", 0.0))
			var actual: float = maxf(1.0, dmg - maxf(0.0, e_armor - pierce))
			target_enemy["hp"] = float(target_enemy.get("hp", 0.0)) - actual
			# Visual beam tracer projectile
			projectile_mgr.spawn_projectile({
				"is_enemy": false,
				"target_layer": target_layer_filter,
				"position": center_px,
				"target_pos": target_pos,
				"target_enemy_uid": -1,
				"speed_px_s": 1800.0,
				"damage": 0.0,
			})
		else:
			var dmg: float = float(chosen_ammo.get("damage", 14.0))
			var pierce: float = float(chosen_ammo.get("armor_pierce", 0.0))
			var slow_f: float = float(chosen_ammo.get("slow_factor", 0.0))
			var burn_dps: float = float(chosen_ammo.get("burn_dps", 0.0))
			var burst: int = maxi(1, int(chosen_ammo.get("burst_count", 1)))
			var splash_px: float = float(tdef.get("splash_radius_tiles", 0.0)) * SimWorld.TILE_SIZE
			var target_euid: int = int(target_enemy["uid"])

			for b_idx: int in range(burst):
				var spread_off := Vector2.ZERO
				if burst > 1:
					var angle_off: float = (float(b_idx) - float(burst - 1) * 0.5) * 8.0
					spread_off = Vector2(cos(float(st["aim_angle"]) + PI * 0.5), sin(float(st["aim_angle"]) + PI * 0.5)) * angle_off
				projectile_mgr.spawn_projectile({
					"is_enemy": false,
					"target_layer": target_layer_filter,
					"position": center_px + spread_off,
					"target_pos": target_pos,
					"target_enemy_uid": target_euid,
					"speed_px_s": 680.0,
					"damage": dmg,
					"armor_pierce": pierce,
					"splash_radius_px": splash_px,
					"slow_factor": slow_f,
					"burn_dps": burn_dps,
				})

		st["cooldown_s"] = 1.0 / (fire_rate * speed_mult)
		st["last_fired_tick"] = world.tick_count


func _ensure_state(eid: int, ent: Dictionary) -> Dictionary:
	if _turret_state.has(eid):
		return _turret_state[eid] as Dictionary
	var default_ang: float = float(int(ent.get("dir", 0))) * PI * 0.5
	var st: Dictionary = {
		"aim_angle": default_ang,
		"cooldown_s": 0.0,
		"last_fired_tick": -1,
		"active_ammo_id": "",
	}
	_turret_state[eid] = st
	ent["turret_angle"] = default_ang
	ent["aim_angle"] = default_ang
	return st


func _set_aim_angle(ent: Dictionary, st: Dictionary, ang: float) -> void:
	st["aim_angle"] = ang
	ent["turret_angle"] = ang
	ent["aim_angle"] = ang


func _consume_coolant(in_buf: Dictionary, ent: Dictionary, coolant_id: String, amt: float) -> void:
	var rem: float = float(in_buf.get(coolant_id, 0.0)) - amt
	if rem <= 0.0001:
		in_buf.erase(coolant_id)
	else:
		in_buf[coolant_id] = rem
	ent["input_buffer"] = in_buf


func _pick_best_ammo(world: SimWorld, in_buf: Dictionary, ammo_opts: Array) -> Dictionary:
	var best: Dictionary = {}
	var best_score: float = -1.0
	for a_var: Variant in ammo_opts:
		var a: Dictionary = a_var as Dictionary
		var aid: String = str(a.get("ammo_id", ""))
		if aid.is_empty():
			continue
		var has_stock: bool = false
		if SimPorts.is_resource_fluid(world, aid):
			has_stock = float(in_buf.get(aid, 0.0)) >= W5_FLUID_COST_PER_SHOT
		else:
			has_stock = int(in_buf.get(aid, 0)) >= 1
		if not has_stock:
			continue
		var score: float = float(a.get("damage", 0.0)) * float(maxi(1, int(a.get("burst_count", 1)))) + float(a.get("burn_dps", 0.0)) * 0.5
		if score > best_score:
			best_score = score
			best = a
	return best


func _find_nearest_enemy(
	enemies: Array[Dictionary],
	center_px: Vector2,
	range_px: float,
	target_layers: Array,
	target_domains: Array = []
) -> Dictionary:
	var best: Dictionary = {}
	var best_dist_sq: float = range_px * range_px
	for e: Dictionary in enemies:
		if float(e.get("hp", 0.0)) <= 0.0:
			continue
		var layer_val: int = int(e.get("layer", 1))
		var layer_ok: bool = false
		for l_var: Variant in target_layers:
			if int(l_var) == layer_val:
				layer_ok = true
				break
		if not layer_ok:
			continue
		if not target_domains.is_empty():
			var e_domain: String = str(e.get("domain", "ground" if layer_val == 1 else "air"))
			if e_domain != "structure":
				var domain_ok: bool = false
				for d_var: Variant in target_domains:
					if str(d_var) == e_domain:
						domain_ok = true
						break
				if not domain_ok:
					continue
		var pos: Vector2 = e.get("position", Vector2.ZERO) as Vector2
		var d_sq: float = center_px.distance_squared_to(pos)
		if d_sq <= best_dist_sq:
			best_dist_sq = d_sq
			best = e
	return best
