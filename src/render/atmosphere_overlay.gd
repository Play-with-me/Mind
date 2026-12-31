class_name AtmosphereOverlay
extends Node2D

# Lightweight 2D Atmosphere Overlay (v7.2)
# Zero hint_screen_texture / zero back-buffer copy (safe with hdr_2d = true + selective Bloom 1.20).
# Layers:
#   1. World-space drifting soft cloud shadows (NW->SE, BLEND_MODE_MUL, max channel <= 1.0)
#   2. Volumetric diagonal NW->SE sunbeam shafts (BLEND_MODE_ADD, alpha <= 0.055)
#   3. Subtle biome-blended color grade tint (BLEND_MODE_MIX, alpha <= 0.065)
#   4. Subtle edge vignette (#0F161E, alpha <= 0.22 at corners, 0.0 for r < 0.45)

const CLOUD_Z: int = 0
const SUNBEAM_Z: int = 1
const GRADE_Z: int = 2
const VIGNETTE_Z: int = 3
const TILE_SIZE: float = 32.0
const VIEW_MARGIN_PX: float = 128.0
const FADE_SPEED: float = 6.0
const TINT_LERP_SPEED: float = 1.8

const TINT_WARM := Color(0.95, 0.72, 0.45, 0.055)
const TINT_COOL := Color(0.45, 0.68, 0.80, 0.055)
const TINT_MOSSY := Color(0.55, 0.76, 0.60, 0.042)
const TINT_NEUTRAL := Color(0.62, 0.70, 0.76, 0.028)

const CLOUD_SHADER_CODE: String = """
shader_type canvas_item;
render_mode blend_mul;

uniform vec2 world_origin = vec2(0.0);
uniform vec2 quad_size = vec2(1280.0, 720.0);
uniform float anim_time = 0.0;
uniform float fade = 1.0;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm2(vec2 p) {
	float v = 0.0;
	float a = 0.55;
	for (int i = 0; i < 3; i++) {
		v += a * value_noise(p);
		p = p * 2.03 + vec2(17.1, 31.7);
		a *= 0.45;
	}
	return v;
}

void fragment() {
	vec2 world_pos = world_origin + UV * quad_size;
	// Slow NW->SE drift (~18 px/s diagonal)
	vec2 drift = vec2(-13.5, -12.0) * anim_time;
	float n = fbm2((world_pos + drift) * 0.0022);
	float cloud_mask = smoothstep(0.48, 0.78, n) * clamp(fade, 0.0, 1.0);
	vec3 shadow_col = mix(vec3(1.0), vec3(0.86, 0.90, 0.94), cloud_mask);
	COLOR = vec4(clamp(shadow_col, vec3(0.0), vec3(1.0)), 1.0);
}
"""

const SUNBEAM_SHADER_CODE: String = """
shader_type canvas_item;
render_mode blend_add;

uniform vec2 world_origin = vec2(0.0);
uniform vec2 quad_size = vec2(1280.0, 720.0);
uniform float anim_time = 0.0;
uniform float fade = 1.0;
uniform vec3 beam_color : source_color = vec3(1.0, 0.95, 0.86);

void fragment() {
	vec2 world_pos = world_origin + UV * quad_size;
	// Perpendicular axis to NW->SE sunlight (normalize(vec2(0.62, 0.68)))
	vec2 perp = vec2(0.7388, -0.6739);
	float cross_p = dot(world_pos, perp);
	float along_p = dot(world_pos, vec2(0.6739, 0.7388));

	float drift = anim_time * 14.0;
	float s1 = sin((cross_p + drift) * 0.0052) * 0.5 + 0.5;
	float s2 = sin((cross_p - drift * 0.65) * 0.0118 + 1.7) * 0.5 + 0.5;
	float s3 = sin((cross_p + drift * 0.35) * 0.0029 + 3.4) * 0.5 + 0.5;

	float shaft = smoothstep(0.56, 0.95, s1 * 0.52 + s2 * 0.32 + s3 * 0.16);
	float longitudinal = 0.62 + 0.38 * sin(along_p * 0.0014 - anim_time * 0.18);
	// Soft screen-edge taper so shafts feel volumetric, never hard-cut.
	float edge_fade = smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.82, UV.x);
	float intensity = clamp(shaft * longitudinal * edge_fade * 0.055 * clamp(fade, 0.0, 1.0), 0.0, 0.055);
	COLOR = vec4(clamp(beam_color, vec3(0.0), vec3(1.0)), intensity);
}
"""

const VIGNETTE_SHADER_CODE: String = """
shader_type canvas_item;
render_mode blend_mix;

uniform float fade = 1.0;
uniform vec3 vig_color : source_color = vec3(0.059, 0.086, 0.118); // #0F161E

void fragment() {
	// Normalized radius: 0.0 at center, ~0.707 at edge midpoints, 1.0 at outer corners
	float r = length(UV - vec2(0.5)) * 1.41421356;
	float v = smoothstep(0.45, 1.0, r) * 0.22 * clamp(fade, 0.0, 1.0);
	COLOR = vec4(vig_color, v);
}
"""

var world: SimWorld = null
var camera: GameCamera = null
var renderer: WorldRenderer = null

var _cloud_rect: ColorRect = null
var _cloud_mat: ShaderMaterial = null
var _sunbeam_rect: ColorRect = null
var _sunbeam_mat: ShaderMaterial = null
var _grade_rect: ColorRect = null
var _vignette_rect: ColorRect = null
var _vignette_mat: ShaderMaterial = null

var _anim_time: float = 0.0
var _fade: float = 1.0
var _sunbeams_enabled: bool = true
var _current_tint: Color = TINT_NEUTRAL


func _init() -> void:
	z_index = 64
	name = "AtmosphereOverlay"


func _ready() -> void:
	_ensure_layers()


func set_world(p_world: SimWorld) -> void:
	world = p_world


func set_camera(p_camera: GameCamera) -> void:
	camera = p_camera


func set_renderer(p_renderer: WorldRenderer) -> void:
	renderer = p_renderer


func set_sunbeams_enabled(enabled: bool) -> void:
	_sunbeams_enabled = enabled


func is_sunbeams_enabled() -> bool:
	return _sunbeams_enabled


func _ensure_layers() -> void:
	if _cloud_rect != null and is_instance_valid(_cloud_rect):
		return

	var cloud_shader := Shader.new()
	cloud_shader.code = CLOUD_SHADER_CODE
	_cloud_mat = ShaderMaterial.new()
	_cloud_mat.shader = cloud_shader

	_cloud_rect = ColorRect.new()
	_cloud_rect.name = "CloudShadowLayer"
	_cloud_rect.z_index = CLOUD_Z
	_cloud_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cloud_rect.material = _cloud_mat
	_cloud_rect.color = Color.WHITE
	add_child(_cloud_rect)

	var beam_shader := Shader.new()
	beam_shader.code = SUNBEAM_SHADER_CODE
	_sunbeam_mat = ShaderMaterial.new()
	_sunbeam_mat.shader = beam_shader

	_sunbeam_rect = ColorRect.new()
	_sunbeam_rect.name = "SunbeamLayer"
	_sunbeam_rect.z_index = SUNBEAM_Z
	_sunbeam_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sunbeam_rect.material = _sunbeam_mat
	_sunbeam_rect.color = Color.WHITE
	add_child(_sunbeam_rect)

	_grade_rect = ColorRect.new()
	_grade_rect.name = "BiomeColorGradeLayer"
	_grade_rect.z_index = GRADE_Z
	_grade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grade_rect.color = Color(_current_tint.r, _current_tint.g, _current_tint.b, _current_tint.a)
	add_child(_grade_rect)

	var vig_shader := Shader.new()
	vig_shader.code = VIGNETTE_SHADER_CODE
	_vignette_mat = ShaderMaterial.new()
	_vignette_mat.shader = vig_shader

	_vignette_rect = ColorRect.new()
	_vignette_rect.name = "VignetteLayer"
	_vignette_rect.z_index = VIGNETTE_Z
	_vignette_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette_rect.material = _vignette_mat
	_vignette_rect.color = Color.WHITE
	add_child(_vignette_rect)


func _process(delta: float) -> void:
	_ensure_layers()
	_anim_time += delta

	var is_xray: bool = (renderer != null and renderer.get_effective_view_mode() == WorldRenderer.ViewMode.PIPE_XRAY)
	var target_fade: float = 0.0 if is_xray else 1.0
	_fade = move_toward(_fade, target_fade, delta * FADE_SPEED)

	var active: bool = _fade > 0.004
	_cloud_rect.visible = active
	_grade_rect.visible = active
	_vignette_rect.visible = active
	var gloss_on: bool = true
	if renderer != null and renderer.has_method("is_gloss_enabled"):
		gloss_on = bool(renderer.call("is_gloss_enabled"))
	var beams_active: bool = active and _sunbeams_enabled and gloss_on
	if _sunbeam_rect != null:
		_sunbeam_rect.visible = beams_active
	if not active:
		return

	var view_rect: Rect2 = _get_view_rect()
	_cloud_rect.position = view_rect.position
	_cloud_rect.size = view_rect.size
	if _sunbeam_rect != null:
		_sunbeam_rect.position = view_rect.position
		_sunbeam_rect.size = view_rect.size
	_grade_rect.position = view_rect.position
	_grade_rect.size = view_rect.size
	_vignette_rect.position = view_rect.position
	_vignette_rect.size = view_rect.size

	if _cloud_mat != null:
		_cloud_mat.set_shader_parameter("world_origin", view_rect.position)
		_cloud_mat.set_shader_parameter("quad_size", view_rect.size)
		_cloud_mat.set_shader_parameter("anim_time", _anim_time)
		_cloud_mat.set_shader_parameter("fade", _fade)

	if _sunbeam_mat != null and beams_active:
		_sunbeam_mat.set_shader_parameter("world_origin", view_rect.position)
		_sunbeam_mat.set_shader_parameter("quad_size", view_rect.size)
		_sunbeam_mat.set_shader_parameter("anim_time", _anim_time)
		_sunbeam_mat.set_shader_parameter("fade", _fade)

	var target_tint: Color = _sample_biome_tint(view_rect.get_center())
	_current_tint = _current_tint.lerp(target_tint, clampf(delta * TINT_LERP_SPEED, 0.0, 1.0))
	var out_alpha: float = minf(_current_tint.a, 0.065) * _fade
	_grade_rect.color = Color(_current_tint.r, _current_tint.g, _current_tint.b, out_alpha)

	if _vignette_mat != null:
		_vignette_mat.set_shader_parameter("fade", _fade)


func _get_view_rect() -> Rect2:
	if camera != null and is_instance_valid(camera):
		return camera.get_visible_world_rect(VIEW_MARGIN_PX)
	var vp: Viewport = get_viewport()
	if vp != null:
		var s: Vector2 = vp.get_visible_rect().size
		return Rect2(Vector2(-VIEW_MARGIN_PX, -VIEW_MARGIN_PX), s + Vector2(VIEW_MARGIN_PX * 2.0, VIEW_MARGIN_PX * 2.0))
	return Rect2(Vector2.ZERO, Vector2(1280.0, 720.0))


func _sample_biome_tint(center_world_px: Vector2) -> Color:
	if world == null or world.grid == null:
		return TINT_NEUTRAL
	var tile := Vector2i(int(floor(center_world_px.x / TILE_SIZE)), int(floor(center_world_px.y / TILE_SIZE)))
	if not world.grid.in_bounds(tile):
		return TINT_NEUTRAL
	var bid: String = world.grid.get_biome_id(tile)
	if bid in ["volcanic_belt", "desert_salt_flats", "savanna_steppe"]:
		return TINT_WARM
	if bid.begins_with("polar_") or bid in ["deep_ocean", "coastal_shallows"]:
		return TINT_COOL
	if bid in ["plains_forest", "tropical_jungle", "boreal_taiga"]:
		return TINT_MOSSY
	return TINT_NEUTRAL
