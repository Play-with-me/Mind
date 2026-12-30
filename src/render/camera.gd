class_name GameCamera
extends Camera2D

# Godot 4.8 Pixel-Crisp Tactical Camera (32px tile grid, Nearest-Neighbor)
# Supports:
# - Default smooth follow of PlayerDrone with free-cam pan offset (Middle or Right mouse drag)
# - Toggleable free-cam mode + WASD pan when detached or during Tactical Pause
# - Reset to PlayerDrone via Home or C
# - Crisp zoom steps [0.5 .. 2.5]
# - Map pixel bounds clamping + optional trauma-based screen shake

const TILE_SIZE: float = 32.0
const ZOOM_STEPS: Array[float] = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0, 2.5]
const DEFAULT_ZOOM_INDEX: int = 2 # 1.0x
const DRAG_THRESHOLD_PX: float = 5.0
const PAN_SPEED_PX: float = 680.0
const FOLLOW_LERP_SPEED: float = 16.0
const ZOOM_LERP_SPEED: float = 16.0

@export var follow_drone: bool = true
@export var wasd_pan_in_free_cam: bool = true
@export var shake_enabled: bool = true

var world: SimWorld = null
var map_bounds_px: Vector2 = Vector2(4096.0, 4096.0)
var tactical_paused: bool = false
var input_blocked: bool = false

var _zoom_index: int = DEFAULT_ZOOM_INDEX
var _target_zoom: float = ZOOM_STEPS[DEFAULT_ZOOM_INDEX]
var _free_pan_offset: Vector2 = Vector2.ZERO
var _anchor_pos: Vector2 = Vector2.ZERO

# Middle / Right mouse drag pan state
var _drag_button: int = -1
var _drag_start_screen: Vector2 = Vector2.ZERO
var _drag_last_screen: Vector2 = Vector2.ZERO
var _is_dragging_pan: bool = false

# Trauma screen shake (GDD §6)
var _trauma: float = 0.0
var _shake_rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	enabled = true
	zoom = Vector2(_target_zoom, _target_zoom)
	_shake_rng.randomize()


func set_world(p_world: SimWorld) -> void:
	world = p_world
	if world != null and world.grid != null:
		configure_bounds(Vector2i(world.grid.width, world.grid.height))
		_anchor_pos = world.drone.position
		position = _clamp_world_pos(_anchor_pos)


func configure_bounds(map_size_tiles: Vector2i) -> void:
	map_bounds_px = Vector2(
		maxf(TILE_SIZE, float(map_size_tiles.x) * TILE_SIZE),
		maxf(TILE_SIZE, float(map_size_tiles.y) * TILE_SIZE)
	)
	limit_left = 0
	limit_top = 0
	limit_right = int(map_bounds_px.x)
	limit_bottom = int(map_bounds_px.y)


func set_paused(p_paused: bool) -> void:
	tactical_paused = p_paused


func set_free_cam(enabled_free: bool) -> void:
	if enabled_free and follow_drone:
		_anchor_pos = position
		_free_pan_offset = Vector2.ZERO
		follow_drone = false
	elif not enabled_free:
		reset_to_drone()


func toggle_free_cam() -> bool:
	set_free_cam(follow_drone)
	return not follow_drone


func reset_to_drone() -> void:
	follow_drone = true
	_free_pan_offset = Vector2.ZERO
	if world != null:
		_anchor_pos = world.drone.position


func focus_world_pos(world_pos: Vector2, detach_follow: bool = true) -> void:
	if detach_follow:
		follow_drone = false
		_anchor_pos = _clamp_world_pos(world_pos)
		_free_pan_offset = Vector2.ZERO
		position = _anchor_pos
	else:
		_free_pan_offset = world_pos - _get_drone_pos()


func is_panning() -> bool:
	return _is_dragging_pan


func get_target_zoom() -> float:
	return _target_zoom


func set_zoom_index(idx: int) -> void:
	_zoom_index = clampi(idx, 0, ZOOM_STEPS.size() - 1)
	_target_zoom = ZOOM_STEPS[_zoom_index]


func step_zoom(delta_steps: int, screen_anchor: Vector2 = Vector2(-1.0, -1.0)) -> void:
	if delta_steps == 0:
		return
	var prev_zoom: float = zoom.x
	var new_idx: int = clampi(_zoom_index + delta_steps, 0, ZOOM_STEPS.size() - 1)
	if new_idx == _zoom_index:
		return
	var world_before: Vector2 = Vector2.ZERO
	if screen_anchor.x >= 0.0 and screen_anchor.y >= 0.0:
		world_before = screen_to_world(screen_anchor)

	_zoom_index = new_idx
	_target_zoom = ZOOM_STEPS[_zoom_index]

	# Keep world point under cursor stable while zooming
	if screen_anchor.x >= 0.0 and screen_anchor.y >= 0.0 and prev_zoom > 0.0:
		var vp_size: Vector2 = get_viewport_rect().size
		var offset_from_center: Vector2 = screen_anchor - vp_size * 0.5
		var world_after_if_unshifted: Vector2 = position + offset_from_center / _target_zoom
		var shift: Vector2 = world_before - world_after_if_unshifted
		if follow_drone:
			_free_pan_offset += shift
		else:
			_anchor_pos += shift


func add_trauma(amount: float) -> void:
	if not shake_enabled:
		return
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


func screen_to_world(screen_pos: Vector2) -> Vector2:
	var vp_size: Vector2 = get_viewport_rect().size
	var cam_pos: Vector2 = get_screen_center_position()
	return cam_pos + (screen_pos - vp_size * 0.5) / zoom


func screen_to_tile(screen_pos: Vector2) -> Vector2i:
	var wpos: Vector2 = screen_to_world(screen_pos)
	return Vector2i(int(floor(wpos.x / TILE_SIZE)), int(floor(wpos.y / TILE_SIZE)))


func get_visible_world_rect(margin_px: float = 64.0) -> Rect2:
	var vp_size: Vector2 = get_viewport_rect().size
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		vp_size = Vector2(1920.0, 1080.0)
	var half_world: Vector2 = (vp_size * 0.5) / zoom + Vector2(margin_px, margin_px)
	var center: Vector2 = get_screen_center_position()
	return Rect2(center - half_world, half_world * 2.0)


func _is_input_suppressed() -> bool:
	if input_blocked:
		return true
	var vp: Viewport = get_viewport()
	if vp != null and vp.gui_get_focus_owner() is LineEdit:
		return true
	return false


func _unhandled_input(event: InputEvent) -> void:
	if _is_input_suppressed():
		_drag_button = -1
		_is_dragging_pan = false
		return

	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		if key_ev.pressed and not key_ev.echo:
			if key_ev.keycode == KEY_HOME or key_ev.keycode == KEY_C:
				reset_to_drone()
				get_viewport().set_input_as_handled()
				return

	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			step_zoom(1, mb.position)
			get_viewport().set_input_as_handled()
			return
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			step_zoom(-1, mb.position)
			get_viewport().set_input_as_handled()
			return

		if mb.button_index == MOUSE_BUTTON_MIDDLE or mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_drag_button = mb.button_index
				_drag_start_screen = mb.position
				_drag_last_screen = mb.position
				_is_dragging_pan = false
			elif _drag_button == mb.button_index:
				var was_dragging: bool = _is_dragging_pan
				_drag_button = -1
				_is_dragging_pan = false
				if was_dragging:
					get_viewport().set_input_as_handled()

	elif event is InputEventMouseMotion:
		if _drag_button != -1:
			if not Input.is_mouse_button_pressed(_drag_button as MouseButton):
				_drag_button = -1
				_is_dragging_pan = false
				return
			var mm: InputEventMouseMotion = event as InputEventMouseMotion
			if not _is_dragging_pan:
				if mm.position.distance_to(_drag_start_screen) >= DRAG_THRESHOLD_PX:
					_is_dragging_pan = true
			if _is_dragging_pan:
				var delta_world: Vector2 = (mm.position - _drag_last_screen) / zoom
				if follow_drone:
					_free_pan_offset -= delta_world
				else:
					_anchor_pos -= delta_world
				_drag_last_screen = mm.position
				get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	# Smooth zoom toward crisp step
	if absf(zoom.x - _target_zoom) > 0.001:
		var next_z: float = lerpf(zoom.x, _target_zoom, clampf(ZOOM_LERP_SPEED * delta, 0.0, 1.0))
		if absf(next_z - _target_zoom) <= 0.002:
			next_z = _target_zoom
		zoom = Vector2(next_z, next_z)
	else:
		zoom = Vector2(_target_zoom, _target_zoom)

	# WASD free-cam pan when detached or during Tactical Pause
	var allow_wasd_pan: bool = (not follow_drone and wasd_pan_in_free_cam) or tactical_paused
	if allow_wasd_pan:
		var pan_vec: Vector2 = _read_pan_vector()
		if pan_vec.length_squared() > 0.0:
			var pan_step: Vector2 = pan_vec.normalized() * (PAN_SPEED_PX / zoom.x) * delta
			if follow_drone:
				_free_pan_offset += pan_step
			else:
				_anchor_pos += pan_step

	var drone_pos: Vector2 = _get_drone_pos()
	if follow_drone and not tactical_paused and not _is_dragging_pan and world != null and world.drone.move_dir.length_squared() > 0.001:
		_free_pan_offset = _free_pan_offset.lerp(Vector2.ZERO, clampf(8.0 * delta, 0.0, 1.0))

	var desired_pos: Vector2
	if follow_drone and world != null:
		desired_pos = _clamp_world_pos(drone_pos + _free_pan_offset)
		_free_pan_offset = desired_pos - drone_pos
	else:
		desired_pos = _clamp_world_pos(_anchor_pos + _free_pan_offset)

	if follow_drone:
		var t: float = clampf(FOLLOW_LERP_SPEED * delta, 0.0, 1.0)
		position = position.lerp(desired_pos, t)
	else:
		position = desired_pos
	position = _clamp_world_pos(position)

	# Anchor sync when detached from drone
	if not (follow_drone and world != null):
		_anchor_pos = position
		_free_pan_offset = Vector2.ZERO

	# Trauma decay & pixel-clean offset
	if not shake_enabled:
		_trauma = 0.0
		offset = Vector2.ZERO
	elif _trauma > 0.0:
		_trauma = maxf(0.0, _trauma - delta * 1.8)
		var shake_mag: float = _trauma * _trauma * 10.0
		offset = Vector2(
			roundf(_shake_rng.randf_range(-shake_mag, shake_mag)),
			roundf(_shake_rng.randf_range(-shake_mag, shake_mag))
		)
	else:
		offset = Vector2.ZERO


func _get_drone_pos() -> Vector2:
	if world == null:
		return _anchor_pos
	return world.drone.position


func _clamp_world_pos(p: Vector2) -> Vector2:
	return Vector2(
		clampf(p.x, 0.0, map_bounds_px.x),
		clampf(p.y, 0.0, map_bounds_px.y)
	)


func _read_pan_vector() -> Vector2:
	if _is_input_suppressed():
		return Vector2.ZERO
	var v: Vector2 = Vector2.ZERO
	if InputMap.has_action("move_left") and Input.is_action_pressed("move_left"):
		v.x -= 1.0
	elif Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		v.x -= 1.0

	if InputMap.has_action("move_right") and Input.is_action_pressed("move_right"):
		v.x += 1.0
	elif Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		v.x += 1.0

	if InputMap.has_action("move_up") and Input.is_action_pressed("move_up"):
		v.y -= 1.0
	elif Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		v.y -= 1.0

	if InputMap.has_action("move_down") and Input.is_action_pressed("move_down"):
		v.y += 1.0
	elif Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		v.y += 1.0
	return v
