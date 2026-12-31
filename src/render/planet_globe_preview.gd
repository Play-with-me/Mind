class_name PlanetGlobePreview
extends SubViewportContainer

# Lightweight, self-contained 3D rotating Earth-like planet globe preview.
# Renders an equirectangular biome ImageTexture on a SphereMesh inside a
# SubViewport (UPDATE_WHEN_VISIBLE) with mouse-drag 360° orbit + idle auto-spin,
# Core (★ copper-gold) marker, and enemy_portal (crimson) surface pins.

const DEFAULT_VIEWPORT_SIZE: int = 420
const SPHERE_RADIUS: float = 1.0
const CAMERA_DISTANCE: float = 2.85
const IDLE_SPIN_SPEED: float = 0.22
const IDLE_RESUME_DELAY: float = 1.25
const DRAG_SENSITIVITY: float = 0.008
const MAX_PITCH_RAD: float = 1.25

const BIOME_COLORS: Dictionary = {
	"plains_forest": Color("#60766D"),
	"rocky_hills": Color("#6D7882"),
	"desert_salt_flats": Color("#B9B8AC"),
	"swamp_wetlands": Color("#4B6769"),
	"volcanic_belt": Color("#6D3F36"),
	"polar_tundra": Color("#A4B4BE"),
	"polar_ice_cap": Color("#D4E4EE"),
	"boreal_taiga": Color("#4A615B"),
	"savanna_steppe": Color("#9A9573"),
	"tropical_jungle": Color("#385E50"),
	"coastal_shallows": Color("#2E5F78"),
	"deep_ocean": Color("#182C3C"),
}

const COL_PIN_CORE := Color("#E8B878")
const COL_PIN_PORTAL := Color("#C85E54")

var _viewport: SubViewport = null
var _world_pivot: Node3D = null
var _sphere_mesh_inst: MeshInstance3D = null
var _sphere_mat: StandardMaterial3D = null
var _globe_tex: ImageTexture = null
var _pins_root: Node3D = null
var _camera: Camera3D = null
var _sun_light: DirectionalLight3D = null
var _world_env: WorldEnvironment = null

var _yaw: float = 0.4
var _pitch: float = 0.22
var _dragging: bool = false
var _last_drag_pos: Vector2 = Vector2.ZERO
var _idle_timer: float = 0.0
var _auto_spin_enabled: bool = true
var _pins_visible: bool = true
var _current_pins: Array = []


func _init() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(220, 220)


func _ready() -> void:
	_ensure_scene()
	_apply_rotation()


func _exit_tree() -> void:
	_clear_pins()
	if _sphere_mat != null:
		_sphere_mat.albedo_texture = null
		_sphere_mat = null
	_globe_tex = null
	if _sphere_mesh_inst != null:
		_sphere_mesh_inst.mesh = null
		_sphere_mesh_inst = null
	_pins_root = null
	_world_pivot = null
	_camera = null
	_sun_light = null
	_world_env = null
	_viewport = null


func _ensure_scene() -> void:
	if _viewport != null and is_instance_valid(_viewport):
		return

	_viewport = SubViewport.new()
	_viewport.name = "GlobeSubViewport"
	_viewport.size = Vector2i(DEFAULT_VIEWPORT_SIZE, DEFAULT_VIEWPORT_SIZE)
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_2X
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_viewport)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#607688")
	env.ambient_light_energy = 0.95
	_world_env = WorldEnvironment.new()
	_world_env.environment = env
	_viewport.add_child(_world_env)

	_camera = Camera3D.new()
	_camera.fov = 42.0
	_camera.look_at_from_position(Vector3(0.0, 0.0, CAMERA_DISTANCE), Vector3.ZERO, Vector3.UP)
	_viewport.add_child(_camera)

	_sun_light = DirectionalLight3D.new()
	_sun_light.light_color = Color("#F5EFE6")
	_sun_light.light_energy = 1.25
	_sun_light.rotation_degrees = Vector3(-28.0, 38.0, 0.0)
	_viewport.add_child(_sun_light)

	_world_pivot = Node3D.new()
	_world_pivot.name = "GlobePivot"
	_viewport.add_child(_world_pivot)

	var sphere := SphereMesh.new()
	sphere.radius = SPHERE_RADIUS
	sphere.height = SPHERE_RADIUS * 2.0
	sphere.radial_segments = 48
	sphere.rings = 24

	_sphere_mat = StandardMaterial3D.new()
	_sphere_mat.roughness = 0.82
	_sphere_mat.metallic = 0.05
	_sphere_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sphere_mat.albedo_color = Color.WHITE

	_sphere_mesh_inst = MeshInstance3D.new()
	_sphere_mesh_inst.name = "PlanetSphere"
	_sphere_mesh_inst.mesh = sphere
	_sphere_mesh_inst.material_override = _sphere_mat
	_world_pivot.add_child(_sphere_mesh_inst)

	_pins_root = Node3D.new()
	_pins_root.name = "SurfacePins"
	_world_pivot.add_child(_pins_root)


func _process(delta: float) -> void:
	if not visible:
		return
	if _auto_spin_enabled and not _dragging:
		if _idle_timer > 0.0:
			_idle_timer = maxf(0.0, _idle_timer - delta)
		else:
			_yaw = wrapf(_yaw + IDLE_SPIN_SPEED * delta, -PI, PI)
			_apply_rotation()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_dragging = true
				_last_drag_pos = mb.position
				_idle_timer = IDLE_RESUME_DELAY
				accept_event()
			else:
				_dragging = false
				_idle_timer = IDLE_RESUME_DELAY
	elif event is InputEventMouseMotion and _dragging:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var delta_pos: Vector2 = mm.position - _last_drag_pos
		_last_drag_pos = mm.position
		_yaw = wrapf(_yaw + delta_pos.x * DRAG_SENSITIVITY, -PI, PI)
		_pitch = clampf(_pitch + delta_pos.y * DRAG_SENSITIVITY, -MAX_PITCH_RAD, MAX_PITCH_RAD)
		_idle_timer = IDLE_RESUME_DELAY
		_apply_rotation()
		accept_event()


func _apply_rotation() -> void:
	if _world_pivot == null or not is_instance_valid(_world_pivot):
		return
	_world_pivot.rotation = Vector3(_pitch, _yaw, 0.0)


func set_auto_spin(enabled: bool) -> void:
	_auto_spin_enabled = enabled


func set_pins_visible(p_visible: bool) -> void:
	_pins_visible = p_visible
	if _pins_root != null and is_instance_valid(_pins_root):
		_pins_root.visible = _pins_visible


func set_preview_from_data(image: Image, pins: Array = []) -> void:
	_ensure_scene()
	if image != null and not image.is_empty():
		var tex_img: Image = image
		if tex_img.get_format() != Image.FORMAT_RGBA8:
			tex_img = image.duplicate() as Image
			tex_img.convert(Image.FORMAT_RGBA8)
		_globe_tex = ImageTexture.create_from_image(tex_img)
		if _sphere_mat != null:
			_sphere_mat.albedo_texture = _globe_tex
	_current_pins = pins.duplicate(true)
	_rebuild_pins()


func set_preview_world(p_world: SimWorld) -> void:
	if p_world == null or p_world.grid == null or p_world.grid.width <= 0 or p_world.grid.height <= 0:
		return
	var gw: int = p_world.grid.width
	var gh: int = p_world.grid.height
	var img: Image = Image.create(gw, gh, false, Image.FORMAT_RGBA8)

	var use_fow: bool = (not p_world.sandbox_mode) and (p_world.fog != null)
	for y: int in range(gh):
		for x: int in range(gw):
			var tile := Vector2i(x, y)
			var col: Color
			if use_fow:
				var f_state: int = p_world.fog.get_state(tile)
				if f_state == FogOfWar.UNEXPLORED:
					var is_graticule: bool = (x % 16 == 0) or (y % 16 == 0)
					img.set_pixel(x, y, Color("#2D3F4F") if is_graticule else Color("#1D2A36"))
					continue
			if p_world.grid.is_rock_wall_tile(tile):
				col = Color("#3A4550")
			elif p_world.grid.is_water_tile(tile):
				col = Color("#2E5F78")
			elif p_world.grid.is_lava_tile(tile):
				col = Color("#C85E54")
			else:
				var bid: String = p_world.grid.get_biome_id(tile)
				col = BIOME_COLORS.get(bid, Color("#60766D")) as Color
			if use_fow and p_world.fog.get_state(tile) == FogOfWar.EXPLORED:
				col = col.darkened(0.42)
			img.set_pixel(x, y, col)

	var pins: Array = []
	var core_center := Vector2(
		(float(p_world.core_origin.x) + float(p_world.core_size.x) * 0.5) / float(gw),
		(float(p_world.core_origin.y) + float(p_world.core_size.y) * 0.5) / float(gh)
	)
	pins.append({ "uv": core_center, "type": "core", "label": "Core" })

	var found_living_portal: bool = false
	if p_world.combat_system != null and p_world.combat_system.has_method("get_enemies_snapshot"):
		var enemies: Array = p_world.combat_system.call("get_enemies_snapshot") as Array
		for e_var: Variant in enemies:
			var e: Dictionary = e_var as Dictionary
			if str(e.get("enemy_id", "")) != "enemy_portal":
				continue
			if float(e.get("hp", 1.0)) <= 0.0:
				continue
			found_living_portal = true
			var pos: Vector2 = e.get("position", Vector2.ZERO) as Vector2
			var ptile := Vector2i(int(floor(pos.x / 32.0)), int(floor(pos.y / 32.0)))
			if use_fow and p_world.fog.get_state(ptile) != FogOfWar.VISIBLE:
				continue
			var p_uv := Vector2(
				clampf(pos.x / (float(gw) * 32.0), 0.0, 1.0),
				clampf(pos.y / (float(gh) * 32.0), 0.0, 1.0)
			)
			pins.append({ "uv": p_uv, "type": "portal", "label": "Portal" })

	if not found_living_portal and p_world.grid.portal_spawns.size() > 0:
		for ps_var: Variant in p_world.grid.portal_spawns:
			var ps: Dictionary = ps_var as Dictionary
			var pt: Vector2i = ps.get("tile", Vector2i.ZERO) as Vector2i
			if use_fow and p_world.fog.get_state(pt) != FogOfWar.VISIBLE:
				continue
			pins.append({
				"uv": Vector2((float(pt.x) + 0.5) / float(gw), (float(pt.y) + 0.5) / float(gh)),
				"type": "portal",
				"label": str(ps.get("domain", "ground")),
			})

	set_preview_from_data(img, pins)


func preview_seed(seed_val: int, map_size: Vector2i = Vector2i(192, 128)) -> void:
	var result: Dictionary = generate_seed_preview(seed_val, map_size)
	var img: Image = result.get("image", null) as Image
	var pins: Array = result.get("pins", []) as Array
	set_preview_from_data(img, pins)


static func generate_seed_preview(seed_val: int, map_size: Vector2i = Vector2i(192, 128)) -> Dictionary:
	# Lightweight equirectangular preview using 3D-sphere noise aligned with MapGen.
	# Uses a compact preview resolution (max 96×64) so MainMenu stays instant.
	var pw: int = clampi(mini(map_size.x, 96), 32, 96)
	var ph: int = clampi(mini(map_size.y, 64), 24, 64)
	var img: Image = Image.create(pw, ph, false, Image.FORMAT_RGBA8)

	var core_uv := Vector2(0.5, 0.35)
	var sea_level: float = 0.40
	var deep_level: float = 0.30

	for y: int in range(ph):
		var v_norm: float = (float(y) + 0.5) / float(ph)
		var lat: float = (v_norm - 0.5) * PI
		var abs_lat: float = absf(lat) / (PI * 0.5)
		var edge_y: float = clampf(minf(v_norm, 1.0 - v_norm) * 7.5, 0.0, 1.0)
		var cos_lat: float = cos(lat)
		var sin_lat: float = sin(lat)

		for x: int in range(pw):
			var u_norm: float = (float(x) + 0.5) / float(pw)
			var lon: float = u_norm * TAU
			var edge_x: float = clampf(minf(u_norm, 1.0 - u_norm) * 9.0, 0.0, 1.0)
			var border_falloff: float = edge_x * edge_y

			var sx: float = cos_lat * cos(lon)
			var sy: float = sin_lat
			var sz: float = cos_lat * sin(lon)

			var n_cont: float = _preview_fbm(sx, sy, sz, 2.2, seed_val)
			var n_detail: float = _preview_fbm(sx, sy, sz, 5.5, seed_val + 313)
			var elev: float = (n_cont * 0.72 + n_detail * 0.28) * (0.18 + 0.82 * border_falloff)

			var edge_dist: float = minf(minf(u_norm, 1.0 - u_norm), minf(v_norm, 1.0 - v_norm))
			if edge_dist < 0.045:
				elev = minf(elev, deep_level - 0.05)
			elif edge_dist < 0.08:
				elev = minf(elev, sea_level - 0.02)

			var d_core: float = Vector2(u_norm - core_uv.x, (v_norm - core_uv.y) * 0.67).length()
			if d_core < 0.11:
				elev = maxf(elev, sea_level + 0.14)

			var n_moist: float = _preview_fbm(sx + 1.7, sy - 0.9, sz + 2.3, 3.1, seed_val + 709)
			var moist: float = clampf(n_moist - maxf(0.0, (elev - 0.62) * 0.55), 0.0, 1.0)

			var bid: String = "plains_forest"
			if elev < deep_level:
				bid = "deep_ocean"
			elif elev < sea_level:
				bid = "coastal_shallows"
			elif d_core < 0.11:
				bid = "plains_forest"
			elif abs_lat >= 0.78:
				bid = "polar_ice_cap"
			elif abs_lat >= 0.60:
				bid = "polar_tundra"
			else:
				var n_volc: float = _preview_fbm(sx - 2.1, sy + 1.3, sz - 0.7, 4.6, seed_val + 997)
				if n_volc > 0.73 and elev > sea_level + 0.08 and abs_lat < 0.62:
					bid = "volcanic_belt"
				elif elev > 0.72:
					bid = "rocky_hills"
				elif abs_lat >= 0.44:
					bid = "boreal_taiga" if moist >= 0.36 else "rocky_hills"
				elif abs_lat < 0.22:
					if moist >= 0.55:
						bid = "tropical_jungle"
					elif moist >= 0.34:
						bid = "savanna_steppe"
					else:
						bid = "desert_salt_flats"
				else:
					if moist >= 0.68:
						bid = "swamp_wetlands"
					elif moist <= 0.28:
						bid = "desert_salt_flats"
					elif moist <= 0.44:
						bid = "savanna_steppe"
					else:
						bid = "plains_forest"

			img.set_pixel(x, y, BIOME_COLORS.get(bid, Color("#60766D")) as Color)

	var pins: Array = [
		{ "uv": core_uv, "type": "core", "label": "Core" },
	]
	return { "image": img, "pins": pins }


func _rebuild_pins() -> void:
	_clear_pins()
	if _pins_root == null or not is_instance_valid(_pins_root):
		return
	_pins_root.visible = _pins_visible

	for p_var: Variant in _current_pins:
		if not (p_var is Dictionary):
			continue
		var p: Dictionary = p_var as Dictionary
		var uv: Vector2 = p.get("uv", Vector2(0.5, 0.5)) as Vector2
		var p_type: String = str(p.get("type", "portal"))
		var surface_pos: Vector3 = _uv_to_sphere(uv, SPHERE_RADIUS * 1.002)
		var normal: Vector3 = surface_pos.normalized()

		var marker := MeshInstance3D.new()
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		if p_type == "core":
			var box := BoxMesh.new()
			box.size = Vector3(0.058, 0.058, 0.058)
			marker.mesh = box
			mat.albedo_color = COL_PIN_CORE
			var ref_up: Vector3 = Vector3.UP if absf(normal.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
			var tangent_x: Vector3 = ref_up.cross(normal).normalized()
			var tangent_z: Vector3 = normal.cross(tangent_x).normalized()
			marker.basis = Basis(tangent_x, normal, tangent_z).rotated(normal, PI * 0.25)
		else:
			var dot := SphereMesh.new()
			dot.radius = 0.025
			dot.height = 0.050
			dot.radial_segments = 10
			dot.rings = 6
			marker.mesh = dot
			mat.albedo_color = COL_PIN_PORTAL
		marker.material_override = mat
		marker.position = surface_pos
		_pins_root.add_child(marker)


func _clear_pins() -> void:
	if _pins_root == null or not is_instance_valid(_pins_root):
		return
	for child: Node in _pins_root.get_children():
		_pins_root.remove_child(child)
		child.queue_free()


static func _uv_to_sphere(uv: Vector2, radius: float) -> Vector3:
	# Matches Godot SphereMesh equirectangular UV mapping (u: 0..1 around Y, v: 0 north pole -> 1 south pole).
	var lon: float = (uv.x - 0.5) * TAU
	var lat: float = (0.5 - uv.y) * PI
	var cos_lat: float = cos(lat)
	return Vector3(
		cos_lat * sin(lon) * radius,
		sin(lat) * radius,
		cos_lat * cos(lon) * radius
	)


static func _preview_hash3(ix: int, iy: int, iz: int, seed_val: int) -> float:
	var n: int = (ix * 374761393) ^ (iy * 668265263) ^ (iz * 2147483647) ^ (seed_val * 1274126177)
	n = (n ^ (n >> 13)) * 1274126177
	n = n ^ (n >> 16)
	return float(n & 0x7FFFFFFF) / 2147483647.0


static func _preview_value3(x: float, y: float, z: float, seed_val: int) -> float:
	var ix: int = int(floor(x))
	var iy: int = int(floor(y))
	var iz: int = int(floor(z))
	var fx: float = x - float(ix)
	var fy: float = y - float(iy)
	var fz: float = z - float(iz)
	var ux: float = fx * fx * (3.0 - 2.0 * fx)
	var uy: float = fy * fy * (3.0 - 2.0 * fy)
	var uz: float = fz * fz * (3.0 - 2.0 * fz)

	var c000: float = _preview_hash3(ix, iy, iz, seed_val)
	var c100: float = _preview_hash3(ix + 1, iy, iz, seed_val)
	var c010: float = _preview_hash3(ix, iy + 1, iz, seed_val)
	var c110: float = _preview_hash3(ix + 1, iy + 1, iz, seed_val)
	var c001: float = _preview_hash3(ix, iy, iz + 1, seed_val)
	var c101: float = _preview_hash3(ix + 1, iy, iz + 1, seed_val)
	var c011: float = _preview_hash3(ix, iy + 1, iz + 1, seed_val)
	var c111: float = _preview_hash3(ix + 1, iy + 1, iz + 1, seed_val)

	var x00: float = lerpf(c000, c100, ux)
	var x10: float = lerpf(c010, c110, ux)
	var x01: float = lerpf(c001, c101, ux)
	var x11: float = lerpf(c011, c111, ux)
	return lerpf(lerpf(x00, x10, uy), lerpf(x01, x11, uy), uz)


static func _preview_fbm(sx: float, sy: float, sz: float, freq: float, seed_val: int) -> float:
	var amp: float = 0.5
	var norm: float = 0.0
	var total: float = 0.0
	var f: float = freq
	for o: int in range(3):
		total += _preview_value3(sx * f, sy * f, sz * f, seed_val + o * 101) * amp
		norm += amp
		amp *= 0.5
		f *= 2.0
	return total / maxf(0.0001, norm)
