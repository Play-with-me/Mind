class_name PlayerDrone
extends RefCounted

const TILE_SIZE: float = 32.0
const MOVE_SPEED_PX: float = 220.0
const BUILD_RANGE_TILES: float = 10.0
const MINE_RANGE_TILES: float = 6.0
const VISION_RADIUS_TILES: int = 12
const MINE_INTERVAL_SEC: float = 0.5
const MAX_HP: float = 120.0
const RESPAWN_TIME_SEC: float = 5.0

var position: Vector2 = Vector2.ZERO
var move_dir: Vector2 = Vector2.ZERO
var mine_tile: Vector2i = Vector2i(-1, -1)
var mine_cooldown: float = 0.0

var hp: float = MAX_HP
var alive: bool = true
var respawn_timer: float = 0.0
var home_position: Vector2 = Vector2.ZERO

const CAN_ATTACK: bool = true

# Combat & visual state fields
var attack_cooldown: float = 0.0
var auto_combat: bool = true
var combat_fire: bool = false
var aim_world_pos: Vector2 = Vector2.INF
var last_aim_angle: float = 0.0
var last_fired_tick: int = -100
var weapon_damage: float = 12.0
var weapon_armor_pierce: float = 1.0
var weapon_range_tiles: float = 7.5
var weapon_fire_rate_per_s: float = 3.5
var weapon_projectile_speed_px_s: float = 640.0
var weapon_target_layers: Array[int] = [1, 2]
var mine_progress: float = 0.0
var active_build_plan_id: int = -1
var _last_scan_tile: Vector2i = Vector2i(-999, -999)

var _next_plan_id: int = 1
var build_queue: Array[Dictionary] = []


func setup(spawn_world_pos: Vector2) -> void:
	position = spawn_world_pos
	home_position = spawn_world_pos
	hp = MAX_HP
	alive = true
	respawn_timer = 0.0
	move_dir = Vector2.ZERO
	mine_tile = Vector2i(-1, -1)
	mine_cooldown = 0.0
	mine_progress = 0.0
	attack_cooldown = 0.0
	auto_combat = true
	combat_fire = false
	aim_world_pos = Vector2.INF
	last_aim_angle = 0.0
	last_fired_tick = -100
	active_build_plan_id = -1
	_last_scan_tile = Vector2i(-999, -999)
	build_queue.clear()
	_next_plan_id = 1


func load_weapon_config(cfg: Dictionary) -> void:
	if cfg.is_empty():
		return
	weapon_damage = float(cfg.get("damage", weapon_damage))
	weapon_armor_pierce = float(cfg.get("armor_pierce", weapon_armor_pierce))
	weapon_range_tiles = float(cfg.get("range_tiles", weapon_range_tiles))
	weapon_fire_rate_per_s = maxf(0.1, float(cfg.get("fire_rate_per_s", weapon_fire_rate_per_s)))
	weapon_projectile_speed_px_s = maxf(64.0, float(cfg.get("projectile_speed_px_s", weapon_projectile_speed_px_s)))
	if cfg.has("target_layers") and cfg["target_layers"] is Array:
		var parsed_layers: Array[int] = []
		for l_var: Variant in cfg["target_layers"] as Array:
			parsed_layers.append(int(l_var))
		if not parsed_layers.is_empty():
			weapon_target_layers = parsed_layers


func get_tile() -> Vector2i:
	return Vector2i(int(floor(position.x / TILE_SIZE)), int(floor(position.y / TILE_SIZE)))


func set_input(
	p_move_dir: Vector2,
	p_mine_tile: Vector2i,
	p_aim_world_pos: Vector2 = Vector2.INF,
	p_combat_fire: bool = false,
	p_auto_combat: bool = true
) -> void:
	if p_move_dir.length_squared() > 1.0:
		move_dir = p_move_dir.normalized()
	else:
		move_dir = p_move_dir
	mine_tile = p_mine_tile
	aim_world_pos = p_aim_world_pos
	combat_fire = p_combat_fire
	auto_combat = p_auto_combat


func enqueue_build(
	building_id: String,
	origin: Vector2i,
	dir: int,
	layer_override: int = -1,
	total_time_s: float = 0.25,
	prepaid_cost: Dictionary = {},
	size: Vector2i = Vector2i.ONE,
	resolved_layer: int = SimGridMap.LAYER_GROUND
) -> int:
	var pid: int = _next_plan_id
	_next_plan_id += 1
	build_queue.append({
		"plan_id": pid,
		"action": "build",
		"building_id": building_id,
		"origin": origin,
		"size": size,
		"dir": posmod(dir, 4),
		"layer_override": layer_override,
		"layer": resolved_layer,
		"progress": 0.0,
		"total_time_s": maxf(0.01, total_time_s),
		"prepaid_cost": prepaid_cost.duplicate(),
	})
	return pid


func enqueue_deconstruct(
	tile: Vector2i,
	layer: int,
	total_time_s: float = 0.25,
	building_id: String = "",
	size: Vector2i = Vector2i.ONE
) -> int:
	var pid: int = _next_plan_id
	_next_plan_id += 1
	build_queue.append({
		"plan_id": pid,
		"action": "deconstruct",
		"building_id": building_id,
		"origin": tile,
		"tile": tile,
		"size": size,
		"layer": layer,
		"progress": 0.0,
		"total_time_s": maxf(0.01, total_time_s),
	})
	return pid


func take_damage(amount: float) -> void:
	if not alive or amount <= 0.0:
		return
	hp -= amount
	if hp <= 0.0:
		hp = 0.0
		alive = false
		respawn_timer = RESPAWN_TIME_SEC


func is_in_build_range(tile: Vector2i) -> bool:
	var target_px: Vector2 = Vector2((float(tile.x) + 0.5) * TILE_SIZE, (float(tile.y) + 0.5) * TILE_SIZE)
	return position.distance_to(target_px) <= BUILD_RANGE_TILES * TILE_SIZE


func _is_plan_in_build_range(origin: Vector2i, size: Vector2i) -> bool:
	if is_in_build_range(origin):
		return true
	if size.x > 1 or size.y > 1:
		var center_px: Vector2 = (Vector2(origin) + Vector2(size) * 0.5) * TILE_SIZE
		if position.distance_to(center_px) <= BUILD_RANGE_TILES * TILE_SIZE:
			return true
	return false


func is_in_mine_range(tile: Vector2i) -> bool:
	var target_px: Vector2 = Vector2((float(tile.x) + 0.5) * TILE_SIZE, (float(tile.y) + 0.5) * TILE_SIZE)
	return position.distance_to(target_px) <= MINE_RANGE_TILES * TILE_SIZE


func step(dt: float, world_bounds_px: Vector2, world: SimWorld) -> void:
	if not alive:
		active_build_plan_id = -1
		mine_progress = 0.0
		attack_cooldown = 0.0
		respawn_timer -= dt
		if respawn_timer <= 0.0:
			alive = true
			hp = MAX_HP
			position = home_position
			respawn_timer = 0.0
		return

	attack_cooldown = maxf(0.0, attack_cooldown - dt)

	if move_dir.length_squared() > 0.0001:
		position += move_dir * MOVE_SPEED_PX * dt
		position.x = clampf(position.x, 0.0, maxf(0.0, world_bounds_px.x - 1.0))
		position.y = clampf(position.y, 0.0, maxf(0.0, world_bounds_px.y - 1.0))

	# Scan deposits beneath/around Drone when entering a new tile or aiming/mining
	_scan_nearby_deposits(world)

	# Manual mining of T0 base resources directly into C1 Core
	if mine_cooldown > 0.0:
		mine_cooldown = maxf(0.0, mine_cooldown - dt)

	var mining_valid: bool = false
	if mine_tile.x >= 0 and mine_tile.y >= 0 and is_in_mine_range(mine_tile):
		var res_id: String = world.grid.get_deposit(mine_tile)
		if not res_id.is_empty():
			world.notify_resource_discovered(res_id)
		if world.can_drone_mine_resource(res_id):
			mining_valid = true
			if mine_cooldown <= 0.0:
				var inserted: int = world.core_try_insert(res_id, 1)
				if inserted > 0:
					world.drone_mined_resource.emit(res_id, mine_tile, inserted)
					mine_cooldown = MINE_INTERVAL_SEC
					mine_progress = 0.0
				else:
					mine_progress = 1.0
			else:
				mine_progress = clampf(1.0 - (mine_cooldown / MINE_INTERVAL_SEC), 0.0, 1.0)
	if not mining_valid:
		mine_progress = 0.0

	# Process multi-tick build/deconstruct queue items within range (pauses if out of range)
	active_build_plan_id = -1
	var idx_q: int = 0
	while idx_q < build_queue.size():
		var plan: Dictionary = build_queue[idx_q]
		var action: String = str(plan.get("action", ""))
		if action == "build":
			var origin: Vector2i = plan.get("origin", Vector2i.ZERO) as Vector2i
			var size: Vector2i = plan.get("size", Vector2i.ONE) as Vector2i
			if _is_plan_in_build_range(origin, size):
				active_build_plan_id = int(plan.get("plan_id", -1))
				var total_t: float = maxf(0.01, float(plan.get("total_time_s", 0.25)))
				var prog: float = float(plan.get("progress", 0.0)) + dt
				plan["progress"] = prog
				if prog >= total_t:
					build_queue.remove_at(idx_q)
					world._commit_prepaid_build_plan(plan)
				break
		elif action == "deconstruct":
			var tile: Vector2i = plan.get("tile", Vector2i.ZERO) as Vector2i
			var size: Vector2i = plan.get("size", Vector2i.ONE) as Vector2i
			if _is_plan_in_build_range(tile, size):
				var layer: int = int(plan.get("layer", SimGridMap.LAYER_GROUND))
				var target_eid: int = world.grid.get_entity_at(tile, layer)
				if target_eid == -1 or target_eid == world.core_entity_id:
					build_queue.remove_at(idx_q)
					continue
				active_build_plan_id = int(plan.get("plan_id", -1))
				var total_t: float = maxf(0.01, float(plan.get("total_time_s", 0.25)))
				var prog: float = float(plan.get("progress", 0.0)) + dt
				plan["progress"] = prog
				if prog >= total_t:
					build_queue.remove_at(idx_q)
					if world.grid.get_entity_at(tile, layer) != -1:
						world.execute_deconstruct_plan(tile, layer)
				break
		idx_q += 1


func _scan_nearby_deposits(world: SimWorld) -> void:
	var cur_tile: Vector2i = get_tile()
	if cur_tile != _last_scan_tile:
		_last_scan_tile = cur_tile
		var scan_r: int = int(MINE_RANGE_TILES)
		var r_sq: int = scan_r * scan_r
		var min_x: int = maxi(0, cur_tile.x - scan_r)
		var max_x: int = mini(world.grid.width - 1, cur_tile.x + scan_r)
		var min_y: int = maxi(0, cur_tile.y - scan_r)
		var max_y: int = mini(world.grid.height - 1, cur_tile.y + scan_r)
		for y: int in range(min_y, max_y + 1):
			var dy: int = y - cur_tile.y
			var dy_sq: int = dy * dy
			for x: int in range(min_x, max_x + 1):
				var dx: int = x - cur_tile.x
				if dx * dx + dy_sq <= r_sq:
					var dep: String = world.grid.get_deposit(Vector2i(x, y))
					if not dep.is_empty():
						world.notify_resource_discovered(dep)

	if aim_world_pos != Vector2.INF and is_finite(aim_world_pos.x) and is_finite(aim_world_pos.y):
		var aim_tile: Vector2i = Vector2i(int(floor(aim_world_pos.x / TILE_SIZE)), int(floor(aim_world_pos.y / TILE_SIZE)))
		if world.grid.in_bounds(aim_tile) and is_in_build_range(aim_tile) and world.fog.get_state(aim_tile) == FogOfWar.VISIBLE:
			var aim_dep: String = world.grid.get_deposit(aim_tile)
			if not aim_dep.is_empty():
				world.notify_resource_discovered(aim_dep)
