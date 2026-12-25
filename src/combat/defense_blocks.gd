class_name DefenseBlocks
extends RefCounted

# Handles T1-T5 (M1) passive defenses & M2-M3 stubs/hooks (T6-T11).
# 100% headless Typed GDScript.

const FIRE_DAMAGE_PER_S: float = 8.0
const FIRE_SPREAD_INTERVAL_S: float = 1.5
const FIRE_DEFAULT_DURATION_S: float = 6.0

var defs_by_id: Dictionary = {}
var burning_entities: Dictionary = {} # entity_id -> { "timer": float, "spread_cd": float }
var shields: Dictionary = {}          # entity_id -> { "hp": float, "max_hp": float, "radius_px": float }


func load_from_combat_data(combat_json: Dictionary) -> void:
	defs_by_id.clear()
	var list: Array = combat_json.get("defense_blocks", []) as Array
	for item_var: Variant in list:
		var item: Dictionary = item_var as Dictionary
		var bid: String = str(item.get("building_id", ""))
		if not bid.is_empty():
			defs_by_id[bid] = item


func reset() -> void:
	burning_entities.clear()
	shields.clear()


func get_def(building_id: String) -> Dictionary:
	return defs_by_id.get(building_id, {}) as Dictionary


func is_passable_by_enemy(building_id: String) -> bool:
	# T4a (resin trap) and T4b (landmine) do not block movement; enemies step onto them.
	return building_id == "T4a" or building_id == "T4b"


func is_passable_by_friendly_ground(building_id: String) -> bool:
	# T3 mechanical gate opens for friendly Layer 1 robots; traps are also passable.
	return building_id == "T3" or building_id == "T4a" or building_id == "T4b"


func is_wall_or_gate(building_id: String) -> bool:
	return building_id in ["T1a", "T1b", "T2", "T3", "T6a", "T6b", "T7a", "T7b", "T8", "T10a", "T10b"]


func is_flammable(world: SimWorld, ent: Dictionary) -> bool:
	var bid: String = str(ent.get("building_id", ""))
	if defs_by_id.has(bid):
		return bool((defs_by_id[bid] as Dictionary).get("flammable", false))
	var bdef: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary
	return bool(bdef.get("flammable", false))


func get_entity_armor(world: SimWorld, ent: Dictionary) -> float:
	var bid: String = str(ent.get("building_id", ""))
	if defs_by_id.has(bid):
		return float((defs_by_id[bid] as Dictionary).get("armor", 0.0))
	var bdef: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary
	return float(bdef.get("armor", 0.0))


func get_blast_resistance(world: SimWorld, ent: Dictionary) -> float:
	var bid: String = str(ent.get("building_id", ""))
	if defs_by_id.has(bid):
		return clampf(float((defs_by_id[bid] as Dictionary).get("blast_resistance", 0.0)), 0.0, 0.95)
	var bdef: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary
	return clampf(float(bdef.get("blast_resistance", 0.0)), 0.0, 0.95)


func sync_entity_combat_stats(world: SimWorld, ent: Dictionary) -> void:
	if bool(ent.get("_combat_stats_synced", false)):
		return
	var bid: String = str(ent.get("building_id", ""))
	var cdef: Dictionary = defs_by_id.get(bid, {}) as Dictionary
	var bdef: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary

	var target_max_hp: float = float(cdef.get("hp", bdef.get("hp", ent.get("max_hp", 100.0))))
	if target_max_hp > 0.0:
		var old_max: float = maxf(1.0, float(ent.get("max_hp", 100.0)))
		var old_hp: float = float(ent.get("hp", old_max))
		if absf(old_max - target_max_hp) > 0.01:
			var ratio: float = clampf(old_hp / old_max, 0.0, 1.0)
			ent["max_hp"] = target_max_hp
			ent["hp"] = target_max_hp * ratio

	ent["armor"] = get_entity_armor(world, ent)
	ent["flammable"] = is_flammable(world, ent)
	ent["_combat_stats_synced"] = true

	# Register T11 shield stub if built
	if bid == "T11":
		var eid: int = int(ent.get("entity_id", -1))
		var max_shield: float = float(cdef.get("shield_max_hp", bdef.get("shield_hp", 3500.0)))
		var rad_tiles: float = float(cdef.get("shield_radius_tiles", bdef.get("shield_radius_tiles", 10.0)))
		shields[eid] = {
			"hp": max_shield,
			"max_hp": max_shield,
			"radius_px": rad_tiles * SimWorld.TILE_SIZE,
		}


func has_active_radar(world: SimWorld) -> bool:
	if world == null:
		return false
	for eid_var: Variant in world.entities.keys():
		var eid: int = int(eid_var)
		var ent: Dictionary = world.entities[eid] as Dictionary
		if str(ent.get("building_id", "")) == "T5":
			var warnings: Array[String] = world.get_building_warnings(eid)
			if not warnings.has("NO_POWER"):
				return true
	return false


func ignite_entity(world: SimWorld, entity_id: int, duration_s: float = FIRE_DEFAULT_DURATION_S) -> void:
	if not world.entities.has(entity_id):
		return
	var ent: Dictionary = world.entities[entity_id] as Dictionary
	if not is_flammable(world, ent):
		return
	if burning_entities.has(entity_id):
		var b: Dictionary = burning_entities[entity_id] as Dictionary
		b["timer"] = maxf(float(b["timer"]), duration_s)
	else:
		burning_entities[entity_id] = { "timer": duration_s, "spread_cd": FIRE_SPREAD_INTERVAL_S }


func extinguish_entity(entity_id: int) -> void:
	burning_entities.erase(entity_id)


func step_traps_and_mines(world: SimWorld, enemies: Array[Dictionary], combat_sys: RefCounted) -> void:
	if world == null or world.grid == null or enemies.is_empty():
		return

	var triggered_mines: Array[int] = []
	var mine_seen: Dictionary = {}

	for e: Dictionary in enemies:
		if float(e.get("hp", 0.0)) <= 0.0:
			continue
		if int(e.get("layer", 1)) != 1:
			continue
		var pos: Vector2 = e.get("position", Vector2.ZERO) as Vector2
		var tile: Vector2i = Vector2i(
			clampi(int(floor(pos.x / SimWorld.TILE_SIZE)), 0, world.grid.width - 1),
			clampi(int(floor(pos.y / SimWorld.TILE_SIZE)), 0, world.grid.height - 1)
		)
		var eid: int = world.grid.get_entity_at(tile, SimWorld.Layer.LAYER_GROUND)
		if eid == -1 or not world.entities.has(eid):
			continue
		var ent: Dictionary = world.entities[eid] as Dictionary
		var bid: String = str(ent.get("building_id", ""))

		if bid == "T4a":
			var def: Dictionary = get_def("T4a")
			var slow_f: float = float(def.get("slow_factor", 0.45))
			var slow_d: float = float(def.get("slow_duration_s", 3.0))
			e["slow_factor"] = maxf(float(e.get("slow_factor", 0.0)), slow_f)
			e["slow_timer"] = maxf(float(e.get("slow_timer", 0.0)), slow_d)
		elif bid == "T4b" and not mine_seen.has(eid):
			mine_seen[eid] = true
			triggered_mines.append(eid)

	# Detonate triggered T4b mines after scan
	for mine_eid: int in triggered_mines:
		if not world.entities.has(mine_eid):
			continue
		var mine_ent: Dictionary = world.entities[mine_eid] as Dictionary
		var origin: Vector2i = mine_ent.get("origin", Vector2i.ZERO) as Vector2i
		var size: Vector2i = mine_ent.get("size", Vector2i.ONE) as Vector2i
		var center_px: Vector2 = Vector2(
			(float(origin.x) + float(size.x) * 0.5) * SimWorld.TILE_SIZE,
			(float(origin.y) + float(size.y) * 0.5) * SimWorld.TILE_SIZE
		)
		var mdef: Dictionary = get_def("T4b")
		var dmg: float = float(mdef.get("explosion_damage", 140.0))
		var rad_px: float = float(mdef.get("explosion_radius_tiles", 2.2)) * SimWorld.TILE_SIZE
		var rad_sq: float = rad_px * rad_px

		for e: Dictionary in enemies:
			if float(e.get("hp", 0.0)) <= 0.0 or int(e.get("layer", 1)) != 1:
				continue
			var ep: Vector2 = e.get("position", Vector2.ZERO) as Vector2
			if ep.distance_squared_to(center_px) <= rad_sq:
				var armor: float = float(e.get("armor", 0.0))
				var actual_dmg: float = maxf(1.0, dmg - armor)
				e["hp"] = float(e.get("hp", 0.0)) - actual_dmg

		# Destroy the mine itself (no 70% refund)
		if combat_sys != null and combat_sys.has_method("destroy_entity"):
			combat_sys.call("destroy_entity", world, mine_eid)


func step_burning_entities(world: SimWorld, dt: float, combat_sys: RefCounted) -> void:
	if burning_entities.is_empty():
		return
	var to_remove: Array[int] = []
	var spread_targets: Array[int] = []

	for eid_var: Variant in burning_entities.keys():
		var eid: int = int(eid_var)
		if not world.entities.has(eid):
			to_remove.append(eid)
			continue
		var b: Dictionary = burning_entities[eid] as Dictionary
		var timer: float = float(b["timer"]) - dt
		b["timer"] = timer
		if timer <= 0.0:
			to_remove.append(eid)
			continue

		if combat_sys != null and combat_sys.has_method("damage_entity"):
			combat_sys.call("damage_entity", world, eid, FIRE_DAMAGE_PER_S * dt, 999.0, false, false)

		var scd: float = float(b["spread_cd"]) - dt
		if scd <= 0.0:
			scd = FIRE_SPREAD_INTERVAL_S
			var ent: Dictionary = world.entities.get(eid, {}) as Dictionary
			if not ent.is_empty():
				var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
				for off: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nid: int = world.grid.get_entity_at(origin + off, SimWorld.Layer.LAYER_GROUND)
					if nid != -1 and nid != eid and not burning_entities.has(nid) and world.entities.has(nid):
						if is_flammable(world, world.entities[nid] as Dictionary):
							spread_targets.append(nid)
		b["spread_cd"] = scd

	for eid: int in to_remove:
		burning_entities.erase(eid)
	for tid: int in spread_targets:
		ignite_entity(world, tid, FIRE_DEFAULT_DURATION_S * 0.75)


func step_m2_m3_defenses(world: SimWorld, dt: float) -> void:
	# Clean hooks for M2 T9 (Repair & Fire Suppression) and M3 T11 (Energy Shield)
	if world == null:
		return
	for eid_var: Variant in shields.keys():
		var eid: int = int(eid_var)
		if not world.entities.has(eid):
			shields.erase(eid)
			continue
		var s: Dictionary = shields[eid] as Dictionary
		var regen: float = float(get_def("T11").get("shield_regen_per_s", 45.0))
		s["hp"] = minf(float(s["max_hp"]), float(s["hp"]) + regen * dt)


func try_absorb_shield_damage(world: SimWorld, hit_pos: Vector2, damage: float) -> float:
	# Returns remaining unabsorbed damage (ready for M3 T11 integration)
	if shields.is_empty():
		return damage
	for eid_var: Variant in shields.keys():
		var eid: int = int(eid_var)
		if not world.entities.has(eid):
			continue
		var s: Dictionary = shields[eid] as Dictionary
		var shp: float = float(s.get("hp", 0.0))
		if shp <= 0.0:
			continue
		var ent: Dictionary = world.entities[eid] as Dictionary
		var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
		var size: Vector2i = ent.get("size", Vector2i(3, 3)) as Vector2i
		var center_px := Vector2(
			(float(origin.x) + float(size.x) * 0.5) * SimWorld.TILE_SIZE,
			(float(origin.y) + float(size.y) * 0.5) * SimWorld.TILE_SIZE
		)
		var rad_px: float = float(s.get("radius_px", 320.0))
		if hit_pos.distance_squared_to(center_px) <= rad_px * rad_px:
			var absorbed: float = minf(shp, damage)
			s["hp"] = shp - absorbed
			return damage - absorbed
	return damage
