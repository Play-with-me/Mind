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

# Drone explicitly has NO weapon/combat capability per GDD v1.1
const CAN_ATTACK: bool = false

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
	build_queue.clear()
	_next_plan_id = 1


func get_tile() -> Vector2i:
	return Vector2i(int(floor(position.x / TILE_SIZE)), int(floor(position.y / TILE_SIZE)))


func set_input(p_move_dir: Vector2, p_mine_tile: Vector2i) -> void:
	if p_move_dir.length_squared() > 1.0:
		move_dir = p_move_dir.normalized()
	else:
		move_dir = p_move_dir
	mine_tile = p_mine_tile


func enqueue_build(building_id: String, origin: Vector2i, dir: int, layer_override: int = -1) -> int:
	var pid: int = _next_plan_id
	_next_plan_id += 1
	build_queue.append({
		"plan_id": pid,
		"action": "build",
		"building_id": building_id,
		"origin": origin,
		"dir": dir,
		"layer_override": layer_override,
	})
	return pid


func enqueue_deconstruct(tile: Vector2i, layer: int) -> int:
	var pid: int = _next_plan_id
	_next_plan_id += 1
	build_queue.append({
		"plan_id": pid,
		"action": "deconstruct",
		"tile": tile,
		"layer": layer,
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


func is_in_mine_range(tile: Vector2i) -> bool:
	var target_px: Vector2 = Vector2((float(tile.x) + 0.5) * TILE_SIZE, (float(tile.y) + 0.5) * TILE_SIZE)
	return position.distance_to(target_px) <= MINE_RANGE_TILES * TILE_SIZE


func step(dt: float, world_bounds_px: Vector2, world: SimWorld) -> void:
	if not alive:
		respawn_timer -= dt
		if respawn_timer <= 0.0:
			alive = true
			hp = MAX_HP
			position = home_position
			respawn_timer = 0.0
		return

	if move_dir.length_squared() > 0.0001:
		position += move_dir * MOVE_SPEED_PX * dt
		position.x = clampf(position.x, 0.0, maxf(0.0, world_bounds_px.x - 1.0))
		position.y = clampf(position.y, 0.0, maxf(0.0, world_bounds_px.y - 1.0))

	# Manual mining of T0 base resources directly into C1 Core
	if mine_cooldown > 0.0:
		mine_cooldown -= dt
	if mine_tile.x >= 0 and mine_tile.y >= 0 and mine_cooldown <= 0.0:
		if is_in_mine_range(mine_tile):
			var res_id: String = world.grid.get_deposit(mine_tile)
			if world.can_drone_mine_resource(res_id):
				var inserted: int = world.core_try_insert(res_id, 1)
				if inserted > 0:
					mine_cooldown = MINE_INTERVAL_SEC

	# Process build/deconstruct queue items within range
	var idx_q: int = 0
	while idx_q < build_queue.size():
		var plan: Dictionary = build_queue[idx_q]
		var action: String = str(plan.get("action", ""))
		if action == "build":
			var origin: Vector2i = plan.get("origin", Vector2i.ZERO) as Vector2i
			if is_in_build_range(origin):
				var bid: String = str(plan.get("building_id", ""))
				var dir: int = int(plan.get("dir", 0))
				var layer_override: int = int(plan.get("layer_override", -1))
				world.execute_build_plan(bid, origin, dir, layer_override)
				build_queue.remove_at(idx_q)
				break
		elif action == "deconstruct":
			var tile: Vector2i = plan.get("tile", Vector2i.ZERO) as Vector2i
			if is_in_build_range(tile):
				var layer: int = int(plan.get("layer", SimGridMap.LAYER_GROUND))
				world.execute_deconstruct_plan(tile, layer)
				build_queue.remove_at(idx_q)
				break
		idx_q += 1
