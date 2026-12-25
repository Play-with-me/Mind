class_name FogOfWar
extends RefCounted

const UNEXPLORED: int = 0
const EXPLORED: int = 1
const VISIBLE: int = 2

var width: int = 0
var height: int = 0
var grid: PackedByteArray = PackedByteArray()


func setup(map_size: Vector2i) -> void:
	width = maxi(1, map_size.x)
	height = maxi(1, map_size.y)
	grid.resize(width * height)
	grid.fill(UNEXPLORED)


func get_grid() -> PackedByteArray:
	return grid


func get_state(tile: Vector2i) -> int:
	if tile.x < 0 or tile.y < 0 or tile.x >= width or tile.y >= height:
		return UNEXPLORED
	return grid[tile.y * width + tile.x]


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
				grid[row_offset + x] = VISIBLE
