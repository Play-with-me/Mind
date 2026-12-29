class_name ProjectileManager
extends RefCounted

# Centralized headless projectile manager for both friendly turrets and enemy units.
# Supports direct hits, splash AoE, armor pierce, slow, burn DoT, T11 shield absorb, and W8 interception.

const DEFAULT_FRIENDLY_SPEED_PX: float = 640.0
const DEFAULT_ENEMY_SPEED_PX: float = 360.0
const DEFAULT_SLOW_DURATION_S: float = 2.0
const DEFAULT_BURN_DURATION_S: float = 3.5
const FREE_AIM_HIT_RADIUS_PX: float = 16.0

var projectiles: Array[Dictionary] = []
var _next_proj_uid: int = 1


func reset() -> void:
	projectiles.clear()
	_next_proj_uid = 1


func spawn_projectile(params: Dictionary) -> int:
	var uid: int = _next_proj_uid
	_next_proj_uid += 1
	var is_enemy: bool = bool(params.get("is_enemy", false))
	var is_player_drone: bool = bool(params.get("is_player_drone", false))
	var default_source: String = "player_drone" if is_player_drone else ("enemy" if is_enemy else "turret")
	var default_speed: float = DEFAULT_ENEMY_SPEED_PX if is_enemy else DEFAULT_FRIENDLY_SPEED_PX

	projectiles.append({
		"uid": uid,
		"is_enemy": is_enemy,
		"is_player_drone": is_player_drone,
		"source": str(params.get("source", default_source)),
		"target_layer": int(params.get("target_layer", 0)), # 0 = any, 1 = ground, 2 = air
		"position": params.get("position", Vector2.ZERO) as Vector2,
		"target_pos": params.get("target_pos", Vector2.ZERO) as Vector2,
		"target_eid": int(params.get("target_eid", -1)),
		"target_enemy_uid": int(params.get("target_enemy_uid", -1)),
		"speed_px_s": float(params.get("speed_px_s", default_speed)),
		"damage": float(params.get("damage", 10.0)),
		"armor_pierce": float(params.get("armor_pierce", 0.0)),
		"splash_radius_px": float(params.get("splash_radius_px", 0.0)),
		"slow_factor": float(params.get("slow_factor", 0.0)),
		"slow_duration_s": float(params.get("slow_duration_s", DEFAULT_SLOW_DURATION_S)),
		"burn_dps": float(params.get("burn_dps", 0.0)),
		"burn_duration_s": float(params.get("burn_duration_s", DEFAULT_BURN_DURATION_S)),
		"ammo_id": str(params.get("ammo_id", "")),
		"is_fire": bool(params.get("is_fire", false)) or float(params.get("burn_dps", 0.0)) > 0.0 or str(params.get("ammo_id", "")) in ["crude_oil", "liquid_fuel"],
		"interceptable": bool(params.get("interceptable", false)),
		"hp": float(params.get("hp", 25.0)),
	})
	return uid


func find_interceptable_target(center_px: Vector2, range_px: float) -> int:
	var best_uid: int = -1
	var best_dist_sq: float = range_px * range_px
	for p: Dictionary in projectiles:
		if not bool(p.get("is_enemy", false)):
			continue
		if not bool(p.get("interceptable", false)):
			continue
		if float(p.get("hp", 0.0)) <= 0.0:
			continue
		var pos: Vector2 = p.get("position", Vector2.ZERO) as Vector2
		var d_sq: float = center_px.distance_squared_to(pos)
		if d_sq <= best_dist_sq:
			best_dist_sq = d_sq
			best_uid = int(p["uid"])
	return best_uid


func intercept_projectile(proj_uid: int, dmg: float) -> bool:
	for p: Dictionary in projectiles:
		if int(p["uid"]) == proj_uid:
			var hp: float = float(p.get("hp", 0.0)) - dmg
			p["hp"] = hp
			return hp <= 0.0
	return false


func get_snapshot() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.resize(projectiles.size())
	for i: int in range(projectiles.size()):
		var p: Dictionary = projectiles[i]
		out[i] = {
			"uid": int(p["uid"]),
			"position": p.get("position", Vector2.ZERO) as Vector2,
			"target_pos": p.get("target_pos", Vector2.ZERO) as Vector2,
			"is_enemy": bool(p.get("is_enemy", false)),
			"is_player_drone": bool(p.get("is_player_drone", false)),
			"source": str(p.get("source", "turret")),
			"interceptable": bool(p.get("interceptable", false)),
		}
	return out


func step_tick(
	world: SimWorld,
	enemy_mgr: EnemyManager,
	defense_blocks: DefenseBlocks,
	combat_sys: RefCounted,
	dt: float
) -> void:
	if projectiles.is_empty():
		return

	# Build fast enemy lookup by uid when friendly projectiles exist
	var enemy_by_uid: Dictionary = {}
	if enemy_mgr != null and not enemy_mgr.enemies.is_empty():
		for e: Dictionary in enemy_mgr.enemies:
			if float(e.get("hp", 0.0)) > 0.0:
				enemy_by_uid[int(e["uid"])] = e

	var write_idx: int = 0
	for i: int in range(projectiles.size()):
		var p: Dictionary = projectiles[i]
		if float(p.get("hp", 1.0)) <= 0.0:
			continue

		var is_enemy: bool = bool(p.get("is_enemy", false))
		var pos: Vector2 = p.get("position", Vector2.ZERO) as Vector2
		var target_pos: Vector2 = p.get("target_pos", pos) as Vector2

		if is_enemy:
			var target_eid: int = int(p.get("target_eid", -1))
			if target_eid != -1 and world != null and world.entities.has(target_eid):
				var ent: Dictionary = world.entities[target_eid] as Dictionary
				var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
				var size: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
				target_pos = Vector2(
					(float(origin.x) + float(size.x) * 0.5) * SimWorld.TILE_SIZE,
					(float(origin.y) + float(size.y) * 0.5) * SimWorld.TILE_SIZE
				)
				p["target_pos"] = target_pos
		else:
			var target_euid: int = int(p.get("target_enemy_uid", -1))
			if target_euid != -1 and enemy_by_uid.has(target_euid):
				var enemy_ref: Dictionary = enemy_by_uid[target_euid] as Dictionary
				target_pos = enemy_ref.get("position", target_pos) as Vector2
				p["target_pos"] = target_pos

		var delta: Vector2 = target_pos - pos
		var dist: float = delta.length()
		var step_dist: float = float(p.get("speed_px_s", DEFAULT_FRIENDLY_SPEED_PX)) * dt
		var next_pos: Vector2 = target_pos if (dist <= step_dist or dist <= 0.0001) else pos + (delta / dist) * step_dist

		# Shield interception check for enemy projectiles entering T11 dome
		if is_enemy and defense_blocks != null and world != null:
			var rem_dmg: float = defense_blocks.try_absorb_shield_damage(world, next_pos, float(p.get("damage", 10.0)))
			if rem_dmg <= 0.0:
				continue
			p["damage"] = rem_dmg

		# Segment-to-circle collision along dt step for free-aimed friendly projectiles
		var target_euid: int = int(p.get("target_enemy_uid", -1))
		var has_payload: bool = float(p.get("damage", 10.0)) > 0.0 or float(p.get("slow_factor", 0.0)) > 0.0 or float(p.get("burn_dps", 0.0)) > 0.0
		if not is_enemy and target_euid == -1 and has_payload and enemy_mgr != null:
			var hit_info: Dictionary = _find_segment_hit_enemy(
				enemy_mgr,
				pos,
				next_pos,
				int(p.get("target_layer", 0)),
				FREE_AIM_HIT_RADIUS_PX
			)
			if not hit_info.is_empty():
				var hit_enemy: Dictionary = hit_info["enemy"] as Dictionary
				var impact_pos: Vector2 = hit_info["impact_pos"] as Vector2
				_apply_impact(world, p, impact_pos, enemy_mgr, enemy_by_uid, combat_sys, hit_enemy)
				continue

		if dist <= step_dist + 4.0:
			_apply_impact(world, p, target_pos, enemy_mgr, enemy_by_uid, combat_sys)
			continue

		p["position"] = next_pos
		if write_idx != i:
			projectiles[write_idx] = p
		write_idx += 1

	if write_idx < projectiles.size():
		projectiles.resize(write_idx)


func _find_segment_hit_enemy(
	enemy_mgr: EnemyManager,
	seg_a: Vector2,
	seg_b: Vector2,
	target_layer: int,
	hit_radius_px: float
) -> Dictionary:
	if enemy_mgr == null or enemy_mgr.enemies.is_empty():
		return {}
	var seg_vec: Vector2 = seg_b - seg_a
	var seg_len_sq: float = seg_vec.length_squared()
	var radius_sq: float = hit_radius_px * hit_radius_px
	var best_enemy: Dictionary = {}
	var best_t: float = 2.0
	var best_dist_sq: float = INF
	var best_impact_pos: Vector2 = seg_b

	for e: Dictionary in enemy_mgr.enemies:
		if float(e.get("hp", 0.0)) <= 0.0:
			continue
		if target_layer != 0 and int(e.get("layer", 1)) != target_layer:
			continue
		var epos: Vector2 = e.get("position", Vector2.ZERO) as Vector2
		var t: float = 0.0
		if seg_len_sq > 0.000001:
			t = clampf((epos - seg_a).dot(seg_vec) / seg_len_sq, 0.0, 1.0)
		var closest: Vector2 = seg_a + seg_vec * t
		var d_sq: float = closest.distance_squared_to(epos)
		if d_sq <= radius_sq:
			if t < best_t - 0.0001 or (absf(t - best_t) <= 0.0001 and d_sq < best_dist_sq):
				best_t = t
				best_dist_sq = d_sq
				best_enemy = e
				best_impact_pos = closest

	if best_enemy.is_empty():
		return {}
	return {
		"enemy": best_enemy,
		"impact_pos": best_impact_pos,
	}


func _apply_impact(
	world: SimWorld,
	p: Dictionary,
	impact_pos: Vector2,
	enemy_mgr: EnemyManager,
	enemy_by_uid: Dictionary,
	combat_sys: RefCounted,
	forced_enemy: Dictionary = {}
) -> void:
	var dmg: float = float(p.get("damage", 10.0))
	var pierce: float = float(p.get("armor_pierce", 0.0))
	var splash_px: float = float(p.get("splash_radius_px", 0.0))

	if bool(p.get("is_enemy", false)):
		var target_eid: int = int(p.get("target_eid", -1))
		if target_eid != -1 and world != null and world.entities.has(target_eid):
			if combat_sys != null and combat_sys.has_method("damage_entity"):
				var is_fire: bool = bool(p.get("is_fire", false)) or float(p.get("burn_dps", 0.0)) > 0.0 or str(p.get("ammo_id", "")) in ["crude_oil", "liquid_fuel"]
				combat_sys.call("damage_entity", world, target_eid, dmg, pierce, splash_px > 0.0, is_fire)
		return

	# Friendly projectile impact on enemy / AoE splash
	if enemy_mgr == null:
		return

	var target_layer: int = int(p.get("target_layer", 0))
	var slow_f: float = float(p.get("slow_factor", 0.0))
	var slow_d: float = float(p.get("slow_duration_s", DEFAULT_SLOW_DURATION_S))
	var burn_dps: float = float(p.get("burn_dps", 0.0))
	var burn_d: float = float(p.get("burn_duration_s", DEFAULT_BURN_DURATION_S))

	if dmg <= 0.0 and slow_f <= 0.0 and burn_dps <= 0.0:
		return

	if splash_px > 0.0:
		var splash_sq: float = splash_px * splash_px
		for e: Dictionary in enemy_mgr.enemies:
			if float(e.get("hp", 0.0)) <= 0.0:
				continue
			if target_layer != 0 and int(e.get("layer", 1)) != target_layer:
				continue
			var ep: Vector2 = e.get("position", Vector2.ZERO) as Vector2
			if ep.distance_squared_to(impact_pos) <= splash_sq:
				_damage_enemy(e, dmg, pierce, slow_f, slow_d, burn_dps, burn_d)
	else:
		var target_euid: int = int(p.get("target_enemy_uid", -1))
		var hit_enemy: Dictionary = forced_enemy
		if hit_enemy.is_empty() and target_euid != -1 and enemy_by_uid.has(target_euid):
			hit_enemy = enemy_by_uid[target_euid] as Dictionary
		if hit_enemy.is_empty():
			# Fallback: closest enemy within 16px matching target_layer
			var best_sq: float = FREE_AIM_HIT_RADIUS_PX * FREE_AIM_HIT_RADIUS_PX
			for e: Dictionary in enemy_mgr.enemies:
				if float(e.get("hp", 0.0)) <= 0.0:
					continue
				if target_layer != 0 and int(e.get("layer", 1)) != target_layer:
					continue
				var d_sq: float = (e.get("position", Vector2.ZERO) as Vector2).distance_squared_to(impact_pos)
				if d_sq <= best_sq:
					best_sq = d_sq
					hit_enemy = e
		if not hit_enemy.is_empty():
			_damage_enemy(hit_enemy, dmg, pierce, slow_f, slow_d, burn_dps, burn_d)


static func _damage_enemy(
	e: Dictionary,
	dmg: float,
	pierce: float,
	slow_f: float,
	slow_d: float,
	burn_dps: float,
	burn_d: float
) -> void:
	var armor: float = float(e.get("armor", 0.0))
	var actual: float = maxf(1.0, dmg - maxf(0.0, armor - pierce))
	e["hp"] = float(e.get("hp", 0.0)) - actual
	if slow_f > 0.0:
		e["slow_factor"] = maxf(float(e.get("slow_factor", 0.0)), slow_f)
		e["slow_timer"] = maxf(float(e.get("slow_timer", 0.0)), slow_d)
	if burn_dps > 0.0:
		e["burn_dps"] = maxf(float(e.get("burn_dps", 0.0)), burn_dps)
		e["burn_timer"] = maxf(float(e.get("burn_timer", 0.0)), burn_d)
