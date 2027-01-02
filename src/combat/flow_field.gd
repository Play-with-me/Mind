class_name FlowField
extends RefCounted

# Dijkstra-based Flow-Field pathfinder for Layer 1 ground enemies toward C1 Core.
# Recomputes ONLY when world.grid.grid_obstacle_version (or map/core dimensions) changes.

const INF_DIST: float = 1e15
const DIST_EPS: float = 1e-4
const WALL_BASE_PENALTY: float = 1000.0
const WATER_PENALTY: float = 0.6
const LAVA_PENALTY: float = 2.5
const SQRT2: float = 1.41421356

const CARDINAL_DIRS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(0, 1),
	Vector2i(-1, 0),
	Vector2i(0, -1),
]

const ALL_DIRS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(0, 1),
	Vector2i(-1, 0),
	Vector2i(0, -1),
	Vector2i(1, 1),
	Vector2i(-1, 1),
	Vector2i(1, -1),
	Vector2i(-1, -1),
]

var width: int = 0
var height: int = 0
var _cached_version: int = -1
var _cached_core_origin: Vector2i = Vector2i(-1, -1)
var _cached_core_size: Vector2i = Vector2i.ZERO
var _recompute_count: int = 0

var dist_grid: PackedFloat64Array = PackedFloat64Array()
var flow_vecs: PackedVector2Array = PackedVector2Array()
var tile_costs: PackedFloat64Array = PackedFloat64Array()

# Pre-allocated binary min-heap arrays for zero-GC recompute
var _heap_nodes: PackedInt32Array = PackedInt32Array()
var _heap_dists: PackedFloat64Array = PackedFloat64Array()
var _heap_size: int = 0


func invalidate() -> void:
	_cached_version = -1


func get_recompute_count() -> int:
	return _recompute_count


func get_cached_version() -> int:
	return _cached_version


func ensure_up_to_date(world: SimWorld, defense_blocks: DefenseBlocks = null) -> bool:
	if world == null or world.grid == null:
		return false
	var g: SimGridMap = world.grid
	if (
		g.grid_obstacle_version == _cached_version
		and width == g.width
		and height == g.height
		and _cached_core_origin == world.core_origin
		and _cached_core_size == world.core_size
	):
		return false

	_rebuild(world, defense_blocks)
	return true


func get_flow_vec(tile: Vector2i) -> Vector2:
	if tile.x < 0 or tile.y < 0 or tile.x >= width or tile.y >= height:
		return Vector2.ZERO
	return flow_vecs[tile.y * width + tile.x]


func get_distance(tile: Vector2i) -> float:
	if tile.x < 0 or tile.y < 0 or tile.x >= width or tile.y >= height:
		return INF_DIST
	return dist_grid[tile.y * width + tile.x]


func _rebuild(world: SimWorld, defense_blocks: DefenseBlocks) -> void:
	var g: SimGridMap = world.grid
	width = g.width
	height = g.height
	_cached_version = g.grid_obstacle_version
	_cached_core_origin = world.core_origin
	_cached_core_size = world.core_size
	_recompute_count += 1

	var total: int = width * height
	if dist_grid.size() != total:
		dist_grid.resize(total)
		flow_vecs.resize(total)
		tile_costs.resize(total)
		_heap_nodes.resize(total * 2)
		_heap_dists.resize(total * 2)

	dist_grid.fill(INF_DIST)
	flow_vecs.fill(Vector2.ZERO)

	# Cache entity traversal costs once per entity_id to avoid dictionary work per tile
	var entity_cost_cache: Dictionary = {}
	for eid_var: Variant in world.entities.keys():
		var eid: int = int(eid_var)
		if eid == world.core_entity_id:
			entity_cost_cache[eid] = 1.0
			continue
		var ent: Dictionary = world.entities[eid] as Dictionary
		var bid: String = str(ent.get("building_id", ""))
		if defense_blocks != null and defense_blocks.is_passable_by_enemy(bid):
			entity_cost_cache[eid] = 1.0
			continue
		var hp_val: float = maxf(1.0, float(ent.get("hp", 100.0)))
		var armor_val: float = 0.0
		if defense_blocks != null:
			armor_val = defense_blocks.get_entity_armor(world, ent)
		else:
			var bdef: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary
			armor_val = float(bdef.get("armor", 0.0))
		entity_cost_cache[eid] = WALL_BASE_PENALTY + hp_val * 1.5 + armor_val * 30.0

	var layer_ground: PackedInt32Array = g.layer_ground
	var water_arr: PackedByteArray = g.is_water
	var lava_arr: PackedByteArray = g.is_lava

	var has_ground_mod: bool = world.has_method("get_ground_move_modifier")

	for y: int in range(height):
		var row_off: int = y * width
		for x: int in range(width):
			var i: int = row_off + x
			var t := Vector2i(x, y)
			if g.is_rock_wall_tile(t):
				tile_costs[i] = INF_DIST
				continue
			var eid: int = layer_ground[i]
			if eid != -1:
				tile_costs[i] = float(entity_cost_cache.get(eid, WALL_BASE_PENALTY + 150.0))
			else:
				var c: float = 1.0
				if water_arr[i] == 1:
					c += WATER_PENALTY
				elif lava_arr[i] == 1:
					c += LAVA_PENALTY
				elif has_ground_mod:
					var gm: float = maxf(0.25, float(world.call("get_ground_move_modifier", t)))
					c = c / gm
				tile_costs[i] = c

	# Seed Dijkstra from all C1 Core footprint tiles
	_heap_size = 0
	var cx0: int = clampi(world.core_origin.x, 0, width - 1)
	var cy0: int = clampi(world.core_origin.y, 0, height - 1)
	var cx1: int = clampi(world.core_origin.x + world.core_size.x - 1, 0, width - 1)
	var cy1: int = clampi(world.core_origin.y + world.core_size.y - 1, 0, height - 1)

	for cy: int in range(cy0, cy1 + 1):
		for cx: int in range(cx0, cx1 + 1):
			var c_idx: int = cy * width + cx
			if tile_costs[c_idx] >= INF_DIST * 0.5:
				continue
			dist_grid[c_idx] = 0.0
			_heap_push(c_idx, 0.0)

	# 8-neighbor Dijkstra (never enters rock walls; prevents diagonal corner-cutting across walls/rock)
	while _heap_size > 0:
		var u: int = _heap_nodes[0]
		var u_dist: float = _heap_dists[0]
		_heap_pop()
		if u_dist > dist_grid[u] + DIST_EPS:
			continue

		var ux: int = u % width
		var uy: int = u / width
		var v: int = 0
		var nd: float = 0.0

		# Cardinal neighbors
		if ux + 1 < width:
			v = u + 1
			if tile_costs[v] < INF_DIST * 0.5:
				nd = u_dist + tile_costs[v]
				if nd + DIST_EPS < dist_grid[v]:
					dist_grid[v] = nd
					_heap_push(v, nd)
		if ux - 1 >= 0:
			v = u - 1
			if tile_costs[v] < INF_DIST * 0.5:
				nd = u_dist + tile_costs[v]
				if nd + DIST_EPS < dist_grid[v]:
					dist_grid[v] = nd
					_heap_push(v, nd)
		if uy + 1 < height:
			v = u + width
			if tile_costs[v] < INF_DIST * 0.5:
				nd = u_dist + tile_costs[v]
				if nd + DIST_EPS < dist_grid[v]:
					dist_grid[v] = nd
					_heap_push(v, nd)
		if uy - 1 >= 0:
			v = u - width
			if tile_costs[v] < INF_DIST * 0.5:
				nd = u_dist + tile_costs[v]
				if nd + DIST_EPS < dist_grid[v]:
					dist_grid[v] = nd
					_heap_push(v, nd)

		# Diagonal neighbors (only allow if target is passable and neither adjacent cardinal tile is rock/wall)
		if ux + 1 < width and uy + 1 < height:
			if tile_costs[u + 1] < WALL_BASE_PENALTY and tile_costs[u + width] < WALL_BASE_PENALTY:
				v = u + width + 1
				if tile_costs[v] < INF_DIST * 0.5:
					nd = u_dist + tile_costs[v] * SQRT2
					if nd + DIST_EPS < dist_grid[v]:
						dist_grid[v] = nd
						_heap_push(v, nd)
		if ux - 1 >= 0 and uy + 1 < height:
			if tile_costs[u - 1] < WALL_BASE_PENALTY and tile_costs[u + width] < WALL_BASE_PENALTY:
				v = u + width - 1
				if tile_costs[v] < INF_DIST * 0.5:
					nd = u_dist + tile_costs[v] * SQRT2
					if nd + DIST_EPS < dist_grid[v]:
						dist_grid[v] = nd
						_heap_push(v, nd)
		if ux + 1 < width and uy - 1 >= 0:
			if tile_costs[u + 1] < WALL_BASE_PENALTY and tile_costs[u - width] < WALL_BASE_PENALTY:
				v = u - width + 1
				if tile_costs[v] < INF_DIST * 0.5:
					nd = u_dist + tile_costs[v] * SQRT2
					if nd + DIST_EPS < dist_grid[v]:
						dist_grid[v] = nd
						_heap_push(v, nd)
		if ux - 1 >= 0 and uy - 1 >= 0:
			if tile_costs[u - 1] < WALL_BASE_PENALTY and tile_costs[u - width] < WALL_BASE_PENALTY:
				v = u - width - 1
				if tile_costs[v] < INF_DIST * 0.5:
					nd = u_dist + tile_costs[v] * SQRT2
					if nd + DIST_EPS < dist_grid[v]:
						dist_grid[v] = nd
						_heap_push(v, nd)

	# Compute best normalized direction vector per tile
	for y: int in range(height):
		var row_off: int = y * width
		for x: int in range(width):
			var u: int = row_off + x
			if tile_costs[u] >= INF_DIST * 0.5 or dist_grid[u] >= INF_DIST * 0.5 or dist_grid[u] == 0.0:
				flow_vecs[u] = Vector2.ZERO
				continue
			var best_d: float = dist_grid[u]
			var best_vec: Vector2 = Vector2.ZERO

			for d_vec: Vector2i in ALL_DIRS:
				var nx: int = x + d_vec.x
				var ny: int = y + d_vec.y
				if nx < 0 or ny < 0 or nx >= width or ny >= height:
					continue
				var n_idx: int = ny * width + nx
				if tile_costs[n_idx] >= INF_DIST * 0.5:
					continue
				if d_vec.x != 0 and d_vec.y != 0:
					if tile_costs[row_off + nx] >= WALL_BASE_PENALTY or tile_costs[ny * width + x] >= WALL_BASE_PENALTY:
						continue
				var nd: float = dist_grid[n_idx]
				if nd >= INF_DIST * 0.5:
					continue
				if nd < best_d:
					best_d = nd
					best_vec = Vector2(float(d_vec.x), float(d_vec.y)).normalized()

			flow_vecs[u] = best_vec


func _heap_push(node_idx: int, d: float) -> void:
	if _heap_size >= _heap_nodes.size():
		var new_cap: int = maxi(16, _heap_nodes.size() * 2)
		_heap_nodes.resize(new_cap)
		_heap_dists.resize(new_cap)
	var i: int = _heap_size
	_heap_size += 1
	while i > 0:
		var p: int = (i - 1) >> 1
		if _heap_dists[p] <= d:
			break
		_heap_nodes[i] = _heap_nodes[p]
		_heap_dists[i] = _heap_dists[p]
		i = p
	_heap_nodes[i] = node_idx
	_heap_dists[i] = d


func _heap_pop() -> void:
	_heap_size -= 1
	if _heap_size <= 0:
		return
	var last_node: int = _heap_nodes[_heap_size]
	var last_dist: float = _heap_dists[_heap_size]
	var i: int = 0
	var half: int = _heap_size >> 1
	while i < half:
		var left: int = (i << 1) + 1
		var right: int = left + 1
		var smallest: int = left
		if right < _heap_size and _heap_dists[right] < _heap_dists[left]:
			smallest = right
		if last_dist <= _heap_dists[smallest]:
			break
		_heap_nodes[i] = _heap_nodes[smallest]
		_heap_dists[i] = _heap_dists[smallest]
		i = smallest
	_heap_nodes[i] = last_node
	_heap_dists[i] = last_dist
