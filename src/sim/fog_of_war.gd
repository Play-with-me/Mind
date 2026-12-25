class_name FogOfWar
extends RefCounted

const UNEXPLORED: int = 0
const EXPLORED: int = 1
const VISIBLE: int = 2

var width: int = 0
var height: int = 0
var grid: PackedByteArray = PackedByteArray()
var static_grid: PackedByteArray = PackedByteArray()
var _last_dyn_sources: Array[Dictionary] = []


func setup(map_size: Vector2i) -> void:
	width = maxi(1, map_size.x)
	height = maxi(1, map_size.y)
	var total: int = width * height
	grid.resize(total)
	grid.fill(UNEXPLORED)
	static_grid.resize(total)
	static_grid.fill(UNEXPLORED)
	_last_dyn_sources.clear()


func get_grid() -> PackedByteArray:
	return grid


func get_state(tile: Vector2i) -> int:
	if tile.x < 0 or tile.y < 0 or tile.x >= width or tile.y >= height:
		return UNEXPLORED
	return grid[tile.y * width + tile.x]


func sync_from_loaded_grid() -> void:
	var total: int = grid.size()
	static_grid.resize(total)
	for i: int in range(total):
		var v: int = grid[i]
		static_grid[i] = EXPLORED if v != UNEXPLORED else UNEXPLORED
	_last_dyn_sources.clear()


func rebuild_static_and_apply(static_sources: Array[Dictionary], dynamic_sources: Array[Dictionary]) -> void:
	var total: int = static_grid.size()
	for i: int in range(total):
		if static_grid[i] == VISIBLE:
			static_grid[i] = EXPLORED

	for src: Dictionary in static_sources:
		var center: Vector2i = src.get("tile", Vector2i.ZERO)
		var radius: int = int(src.get("radius", 0))
		if radius <= 0:
			continue
		_stamp_circle(static_grid, center, radius, VISIBLE, false)

	grid = static_grid.duplicate()
	_last_dyn_sources.clear()
	update_dynamic_only(dynamic_sources)


func update_dynamic_only(dynamic_sources: Array[Dictionary]) -> void:
	for prev: Dictionary in _last_dyn_sources:
		var center: Vector2i = prev.get("tile", Vector2i.ZERO)
		var radius: int = int(prev.get("radius", 0))
		if radius <= 0:
			continue
		var min_x: int = maxi(0, center.x - radius)
		var max_x: int = mini(width - 1, center.x + radius)
		var min_y: int = maxi(0, center.y - radius)
		var max_y: int = mini(height - 1, center.y + radius)
		for y: int in range(min_y, max_y + 1):
			var row_offset: int = y * width
			for x: int in range(min_x, max_x + 1):
				var idx: int = row_offset + x
				grid[idx] = static_grid[idx]

	for src: Dictionary in dynamic_sources:
		var center: Vector2i = src.get("tile", Vector2i.ZERO)
		var radius: int = int(src.get("radius", 0))
		if radius <= 0:
			continue
		_stamp_circle(grid, center, radius, VISIBLE, true)

	_last_dyn_sources = dynamic_sources.duplicate(true)


func update_vision(sources: Array[Dictionary]) -> void:
	var total: int = grid.size()
	for i: int in range(total):
		if grid[i] == VISIBLE:
			grid[i] = EXPLORED

	for src: Dictionary in sources:
		var center: Vector2i = src.get("tile", Vector2i.ZERO)
		var radius: int = int(src.get("radius", 0))
		if radius <= 0:
			continue
		reveal_circle(center, radius)


func reveal_circle(center: Vector2i, radius: int) -> void:
	_stamp_circle(grid, center, radius, VISIBLE, false)


func _stamp_circle(target: PackedByteArray, center: Vector2i, radius: int, val: int, mark_static_explored: bool) -> void:
	var r_sq: int = radius * radius
	var min_x: int = maxi(0, center.x - radius)
	var max_x: int = mini(width - 1, center.x + radius)
	var min_y: int = maxi(0, center.y - radius)
	var max_y: int = mini(height - 1, center.y + radius)

	for y: int in range(min_y, max_y + 1):
		var dy: int = y - center.y
		var dy_sq: int = dy * dy
		var row_offset: int = y * width
		for x: int in range(min_x, max_x + 1):
			var dx: int = x - center.x
			if dx * dx + dy_sq <= r_sq:
				var idx: int = row_offset + x
				target[idx] = val
				if mark_static_explored and static_grid[idx] == UNEXPLORED:
					static_grid[idx] = EXPLORED
