class_name SimGridMap
extends RefCounted

const LAYER_FLUID: int = 0
const LAYER_GROUND: int = 1
const LAYER_AIR: int = 2

var width: int = 0
var height: int = 0
var biome_ids: Array[String] = []
var biome_indices: PackedByteArray = PackedByteArray()
var deposits: PackedStringArray = PackedStringArray()
var is_water: PackedByteArray = PackedByteArray()
var is_lava: PackedByteArray = PackedByteArray()
var gravel_roads: PackedByteArray = PackedByteArray()

var layer_fluid: PackedInt32Array = PackedInt32Array()
var layer_ground: PackedInt32Array = PackedInt32Array()
var layer_air: PackedInt32Array = PackedInt32Array()

var grid_obstacle_version: int = 0


func setup(map_size: Vector2i, p_biome_ids: Array[String]) -> void:
	width = maxi(1, map_size.x)
	height = maxi(1, map_size.y)
	biome_ids = p_biome_ids.duplicate()
	var total: int = width * height

	biome_indices.resize(total)
	biome_indices.fill(0)

	deposits.resize(total)
	deposits.fill("")

	is_water.resize(total)
	is_water.fill(0)

	is_lava.resize(total)
	is_lava.fill(0)

	gravel_roads.resize(total)
	gravel_roads.fill(0)

	layer_fluid.resize(total)
	layer_fluid.fill(-1)

	layer_ground.resize(total)
	layer_ground.fill(-1)

	layer_air.resize(total)
	layer_air.fill(-1)

	grid_obstacle_version = 0


func in_bounds(tile: Vector2i) -> bool:
	return tile.x >= 0 and tile.y >= 0 and tile.x < width and tile.y < height


func idx(tile: Vector2i) -> int:
	return tile.y * width + tile.x


func get_biome_id(tile: Vector2i) -> String:
	if not in_bounds(tile) or biome_ids.is_empty():
		return ""
	var b_idx: int = biome_indices[idx(tile)]
	if b_idx >= 0 and b_idx < biome_ids.size():
		return biome_ids[b_idx]
	return biome_ids[0]


func set_biome_index(tile: Vector2i, b_idx: int) -> void:
	if not in_bounds(tile):
		return
	biome_indices[idx(tile)] = clampi(b_idx, 0, maxi(0, biome_ids.size() - 1))


func get_deposit(tile: Vector2i) -> String:
	if not in_bounds(tile):
		return ""
	return deposits[idx(tile)]


func set_deposit(tile: Vector2i, resource_id: String) -> void:
	if not in_bounds(tile):
		return
	var i: int = idx(tile)
	deposits[i] = resource_id
	is_water[i] = 1 if resource_id == "water" else 0
	is_lava[i] = 1 if resource_id == "lava" else 0


func is_water_tile(tile: Vector2i) -> bool:
	if not in_bounds(tile):
		return false
	return is_water[idx(tile)] == 1


func is_lava_tile(tile: Vector2i) -> bool:
	if not in_bounds(tile):
		return false
	return is_lava[idx(tile)] == 1


func is_gravel_road(tile: Vector2i) -> bool:
	if not in_bounds(tile):
		return false
	return gravel_roads[idx(tile)] == 1


func set_gravel_road(tile: Vector2i, enabled: bool) -> void:
	if not in_bounds(tile):
		return
	gravel_roads[idx(tile)] = 1 if enabled else 0


func _get_layer_array(layer: int) -> PackedInt32Array:
	match layer:
		LAYER_FLUID:
			return layer_fluid
		LAYER_AIR:
			return layer_air
		_:
			return layer_ground


func get_entity_at(tile: Vector2i, layer: int) -> int:
	if not in_bounds(tile):
		return -1
	var i: int = idx(tile)
	match layer:
		LAYER_FLUID:
			return layer_fluid[i]
		LAYER_AIR:
			return layer_air[i]
		_:
			return layer_ground[i]


func check_rect_free(origin: Vector2i, size: Vector2i, layer: int) -> Array[Vector2i]:
	var blocked: Array[Vector2i] = []
	for dy: int in range(size.y):
		for dx: int in range(size.x):
			var t: Vector2i = Vector2i(origin.x + dx, origin.y + dy)
			if not in_bounds(t):
				blocked.append(t)
				continue
			if get_entity_at(t, layer) != -1:
				blocked.append(t)
	return blocked


func set_entity_rect(origin: Vector2i, size: Vector2i, layer: int, entity_id: int) -> void:
	for dy: int in range(size.y):
		for dx: int in range(size.x):
			var t: Vector2i = Vector2i(origin.x + dx, origin.y + dy)
			if not in_bounds(t):
				continue
			var i: int = idx(t)
			match layer:
				LAYER_FLUID:
					layer_fluid[i] = entity_id
				LAYER_AIR:
					layer_air[i] = entity_id
				_:
					layer_ground[i] = entity_id
	if layer == LAYER_GROUND:
		grid_obstacle_version += 1


func clear_entity_rect(origin: Vector2i, size: Vector2i, layer: int, expected_entity_id: int) -> void:
	for dy: int in range(size.y):
		for dx: int in range(size.x):
			var t: Vector2i = Vector2i(origin.x + dx, origin.y + dy)
			if not in_bounds(t):
				continue
			var i: int = idx(t)
			match layer:
				LAYER_FLUID:
					if layer_fluid[i] == expected_entity_id:
						layer_fluid[i] = -1
				LAYER_AIR:
					if layer_air[i] == expected_entity_id:
						layer_air[i] = -1
				_:
					if layer_ground[i] == expected_entity_id:
						layer_ground[i] = -1
	if layer == LAYER_GROUND:
		grid_obstacle_version += 1
