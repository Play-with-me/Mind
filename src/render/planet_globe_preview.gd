class_name PlanetGlobePreview
extends SubViewportContainer

# Lightweight, self-contained 3D rotating Earth-like planet globe preview.
# Renders an equirectangular biome ImageTexture on a SphereMesh inside a
# SubViewport (UPDATE_WHEN_VISIBLE) with mouse-drag 360° orbit + idle auto-spin,
# Core (★ copper-gold) marker, and enemy_portal (crimson) surface pins.

const DEFAULT_VIEWPORT_SIZE: int = 420
const SPHERE_RADIUS: float = 1.0
const ATMO_HALO_RADIUS: float = 1.07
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
var _sphere_mat: ShaderMaterial = null
var _sphere_shader: Shader = null
var _halo_mesh_inst: MeshInstance3D = null
var _halo_mat: ShaderMaterial = null
var _halo_shader: Shader = null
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
		_sphere_mat.set_shader_parameter("globe_tex", null)
		_sphere_mat.shader = null
		_sphere_mat = null
	_sphere_shader = null
	if _halo_mat != null:
		_halo_mat.shader = null
		_halo_mat = null
	_halo_shader = null
	_globe_tex = null
	if _halo_mesh_inst != null:
		_halo_mesh_inst.mesh = null
		_halo_mesh_inst = null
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
	_sun_light.light_energy = 1.05
	_sun_light.rotation_degrees = Vector3(-28.0, 38.0, 0.0)
	_viewport.add_child(_sun_light)

	_world_pivot = Node3D.new()
	_world_pivot.name = "GlobePivot"
	_viewport.add_child(_world_pivot)

	var sphere := SphereMesh.new()
	sphere.radius = SPHERE_RADIUS
	sphere.height = SPHERE_RADIUS * 2.0
	sphere.radial_segments = 64
	sphere.rings = 32

	var sun_dir: Vector3 = _sun_light.transform.basis.z.normalized() if _sun_light != null else Vector3(0.55, 0.47, 0.69)

	_sphere_shader = _load_shader("res://src/render/planet_globe.gdshader")
	_sphere_mat = ShaderMaterial.new()
	_sphere_mat.shader = _sphere_shader
	_sphere_mat.set_shader_parameter("sun_dir_world", sun_dir)

	_sphere_mesh_inst = MeshInstance3D.new()
	_sphere_mesh_inst.name = "PlanetSphere"
	_sphere_mesh_inst.mesh = sphere
	_sphere_mesh_inst.material_override = _sphere_mat
	_world_pivot.add_child(_sphere_mesh_inst)

	var halo_sphere := SphereMesh.new()
	halo_sphere.radius = ATMO_HALO_RADIUS
	halo_sphere.height = ATMO_HALO_RADIUS * 2.0
	halo_sphere.radial_segments = 48
	halo_sphere.rings = 24

	_halo_shader = _load_shader("res://src/render/planet_atmo_halo.gdshader")
	_halo_mat = ShaderMaterial.new()
	_halo_mat.shader = _halo_shader
	_halo_mat.set_shader_parameter("sun_dir_world", sun_dir)

	_halo_mesh_inst = MeshInstance3D.new()
	_halo_mesh_inst.name = "AtmoHalo"
	_halo_mesh_inst.mesh = halo_sphere
	_halo_mesh_inst.material_override = _halo_mat
	_halo_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_world_pivot.add_child(_halo_mesh_inst)

	_pins_root = Node3D.new()
	_pins_root.name = "SurfacePins"
	_world_pivot.add_child(_pins_root)


static func _load_shader(path: String) -> Shader:
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is Shader:
			return res as Shader
	var abs_path: String = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs_path):
		var code: String = FileAccess.get_file_as_string(abs_path)
		if not code.is_empty():
			var sh := Shader.new()
			sh.code = code
			return sh
	push_warning("PlanetGlobePreview: shader could not be loaded: %s" % path)
	return null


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
			_sphere_mat.set_shader_parameter("globe_tex", _globe_tex)
			_sphere_mat.set_shader_parameter("tex_pixel_size", Vector2(1.0 / maxf(1.0, float(tex_img.get_width())), 1.0 / maxf(1.0, float(tex_img.get_height()))))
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
			var elev_code: float = 0.65
			if use_fow:
				var f_state: int = p_world.fog.get_state(tile)
				if f_state == FogOfWar.UNEXPLORED:
					var is_graticule: bool = (x % 16 == 0) or (y % 16 == 0)
					var fow_col: Color = Color("#2D3F4F") if is_graticule else Color("#1D2A36")
					fow_col.a = 0.0 # Exact FoW sentinel: 0.0% spoiler (no clouds/specular ocean)
					img.set_pixel(x, y, fow_col)
					continue
			if p_world.grid.is_rock_wall_tile(tile):
				col = Color("#3A4550")
				elev_code = 0.92
			elif p_world.grid.is_water_tile(tile):
				col = Color("#2E5F78")
				elev_code = 0.30
			elif p_world.grid.is_lava_tile(tile):
				col = Color("#C85E54")
				elev_code = 0.56
			else:
				var bid: String = p_world.grid.get_biome_id(tile)
				col = BIOME_COLORS.get(bid, Color("#60766D")) as Color
				if bid == "deep_ocean":
					elev_code = 0.14
				elif bid == "coastal_shallows":
					elev_code = 0.32
				elif bid == "polar_ice_cap":
					elev_code = 0.44
				elif bid == "rocky_hills":
					elev_code = 0.84
				else:
					elev_code = 0.64
			if use_fow and p_world.fog.get_state(tile) == FogOfWar.EXPLORED:
				col = col.darkened(0.42)
			col.a = elev_code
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
	# Smooth equirectangular preview using 3D-sphere noise aligned with MapGen.
	# Kept compact (max 128x64) so MainMenu seed switches stay instant.
	var pw: int = clampi(mini(map_size.x, 128), 32, 128)
	var ph: int = clampi(mini(map_size.y, 64), 24, 64)
	var img: Image = Image.create(pw, ph, false, Image.FORMAT_RGBA8)

	var core_uv := Vector2(0.5, 0.35)
	var sea_level: float = 0.40
	var deep_level: float = 0.29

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
			var n_micro: float = _preview_fbm(sx + 0.4, sy - 0.6, sz + 0.8, 9.2, seed_val + 577)
			var elev: float = (n_cont * 0.64 + n_detail * 0.26 + n_micro * 0.10) * (0.18 + 0.82 * border_falloff)

			var edge_dist: float = minf(minf(u_norm, 1.0 - u_norm), minf(v_norm, 1.0 - v_norm))
			if edge_dist < 0.045:
				elev = minf(elev, deep_level - 0.05)
			elif edge_dist < 0.08:
				elev = minf(elev, sea_level - 0.02)

			var d_core: float = Vector2(u_norm - core_uv.x, (v_norm - core_uv.y) * 0.67).length()
			if d_core < 0.11:
				var core_lift: float = smoothstep(0.11, 0.04, d_core)
				elev = maxf(elev, lerpf(elev, sea_level + 0.15, core_lift))

			var n_moist: float = _preview_fbm(sx + 1.7, sy - 0.9, sz + 2.3, 3.1, seed_val + 709)
			var moist: float = clampf(n_moist - maxf(0.0, (elev - 0.62) * 0.55) + (n_detail - 0.5) * 0.16, 0.0, 1.0)
			# Soft organic latitude jitter removes rigid rectangular biome bands
			var lat_w: float = abs_lat + (n_detail - 0.5) * 0.11

			var col_deep: Color = BIOME_COLORS["deep_ocean"] as Color
			var col_shallow: Color = BIOME_COLORS["coastal_shallows"] as Color
			var col_plains: Color = BIOME_COLORS["plains_forest"] as Color
			var col_jungle: Color = BIOME_COLORS["tropical_jungle"] as Color
			var col_savanna: Color = BIOME_COLORS["savanna_steppe"] as Color
			var col_desert: Color = BIOME_COLORS["desert_salt_flats"] as Color
			var col_swamp: Color = BIOME_COLORS["swamp_wetlands"] as Color
			var col_taiga: Color = BIOME_COLORS["boreal_taiga"] as Color
			var col_rock: Color = BIOME_COLORS["rocky_hills"] as Color
			var col_tundra: Color = BIOME_COLORS["polar_tundra"] as Color
			var col_ice: Color = BIOME_COLORS["polar_ice_cap"] as Color
			var col_volc: Color = BIOME_COLORS["volcanic_belt"] as Color

			var col_out: Color = col_plains
			var elev_code: float = 0.64

			if elev < sea_level:
				var ocean_t: float = smoothstep(deep_level - 0.06, sea_level, elev)
				col_out = col_deep.lerp(col_shallow, ocean_t)
				if elev < deep_level:
					elev_code = clampf(0.08 + (elev / maxf(0.01, deep_level)) * 0.16, 0.08, 0.24)
				else:
					elev_code = clampf(0.25 + ((elev - deep_level) / maxf(0.01, sea_level - deep_level)) * 0.13, 0.25, 0.38)
			else:
				# Smooth temperate/tropical/boreal biome blend
				var trop_col: Color = col_desert.lerp(col_savanna, smoothstep(0.24, 0.44, moist))
				trop_col = trop_col.lerp(col_jungle, smoothstep(0.48, 0.68, moist))

				var temp_col: Color = col_desert.lerp(col_savanna, smoothstep(0.20, 0.36, moist))
				temp_col = temp_col.lerp(col_plains, smoothstep(0.38, 0.54, moist))
				temp_col = temp_col.lerp(col_swamp, smoothstep(0.62, 0.78, moist))

				var boreal_col: Color = col_rock.lerp(col_taiga, smoothstep(0.28, 0.46, moist))

				col_out = trop_col.lerp(temp_col, smoothstep(0.16, 0.29, lat_w))
				col_out = col_out.lerp(boreal_col, smoothstep(0.38, 0.52, lat_w))
				col_out = col_out.lerp(col_tundra, smoothstep(0.55, 0.68, lat_w))
				col_out = col_out.lerp(col_ice, smoothstep(0.73, 0.86, lat_w))

				# Soft alpine rock ridges & volcanic accents
				var ridge_t: float = smoothstep(0.66, 0.80, elev) * (1.0 - smoothstep(0.74, 0.86, lat_w))
				col_out = col_out.lerp(col_rock, ridge_t * 0.85)
				var n_volc: float = _preview_fbm(sx - 2.1, sy + 1.3, sz - 0.7, 4.6, seed_val + 997)
				var volc_t: float = smoothstep(0.70, 0.79, n_volc) * smoothstep(sea_level + 0.05, sea_level + 0.14, elev) * (1.0 - smoothstep(0.56, 0.68, lat_w))
				col_out = col_out.lerp(col_volc, volc_t * 0.88)

				# Subtle shoreline sand/olive rim blending cleanly out of coastal shallows
				var shore_t: float = 1.0 - smoothstep(sea_level, sea_level + 0.045, elev)
				col_out = col_out.lerp(col_savanna.darkened(0.08), shore_t * 0.42 * (1.0 - smoothstep(0.65, 0.80, lat_w)))

				# Subtle elevation value variation for tactile continental relief
				col_out = col_out.lerp(col_out.darkened(0.14), clampf((elev - sea_level) * 0.65, 0.0, 0.22))

				if lat_w >= 0.78:
					elev_code = 0.44
				else:
					elev_code = clampf(0.50 + ((elev - sea_level) / 0.60) * 0.50, 0.50, 1.0)

			col_out.a = elev_code
			img.set_pixel(x, y, col_out)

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
		var surface_pos: Vector3 = _uv_to_sphere(uv, SPHERE_RADIUS * 1.005)
		var normal: Vector3 = surface_pos.normalized()

		var marker := MeshInstance3D.new()
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.render_priority = 2
		if p_type == "core":
			var core_dot := SphereMesh.new()
			core_dot.radius = 0.032
			core_dot.height = 0.064
			core_dot.radial_segments = 12
			core_dot.rings = 8
			marker.mesh = core_dot
			mat.albedo_color = Color("#F0C284")
		else:
			var dot := SphereMesh.new()
			dot.radius = 0.022
			dot.height = 0.044
			dot.radial_segments = 12
			dot.rings = 8
			marker.mesh = dot
			mat.albedo_color = Color("#D46256")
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
