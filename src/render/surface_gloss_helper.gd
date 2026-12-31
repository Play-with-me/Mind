class_name SurfaceGlossHelper
extends RefCounted

# Owns the shared world-space 2D PBR gloss ShaderMaterial for WorldRenderer
# and synchronizes gloss_strength + cam_world_pos across sprite & terrain shaders.

const SHADER_PATH: String = "res://src/render/sprite_gloss.gdshader"

var _shader: Shader = null
var _material: ShaderMaterial = null
var _gloss_enabled: bool = true
var _last_strength: float = -1.0


func setup_material() -> ShaderMaterial:
	if _material != null and is_instance_valid(_material):
		return _material
	_shader = _load_shader()
	if _shader == null:
		return null
	_material = ShaderMaterial.new()
	_material.shader = _shader
	_material.set_shader_parameter("gloss_strength", 1.0 if _gloss_enabled else 0.0)
	_material.set_shader_parameter("cam_world_pos", Vector2.ZERO)
	_last_strength = 1.0 if _gloss_enabled else 0.0
	return _material


func get_material() -> ShaderMaterial:
	return _material


func set_gloss_enabled(enabled: bool) -> void:
	_gloss_enabled = enabled


func is_gloss_enabled() -> bool:
	return _gloss_enabled


func update_uniforms(cam_world_pos: Vector2, is_xray: bool, terrain_mat: ShaderMaterial = null) -> void:
	var target_strength: float = (1.0 if (_gloss_enabled and not is_xray) else 0.0)
	if _material != null:
		_material.set_shader_parameter("cam_world_pos", cam_world_pos)
		if absf(target_strength - _last_strength) > 0.0001:
			_material.set_shader_parameter("gloss_strength", target_strength)
	if terrain_mat != null and absf(target_strength - _last_strength) > 0.0001:
		terrain_mat.set_shader_parameter("gloss_strength", target_strength)
	_last_strength = target_strength


func dispose() -> void:
	if _material != null:
		_material.shader = null
		_material = null
	_shader = null
	_last_strength = -1.0


func _load_shader() -> Shader:
	if ResourceLoader.exists(SHADER_PATH):
		var res: Resource = ResourceLoader.load(SHADER_PATH)
		if res is Shader:
			return res as Shader
	var abs_path: String = ProjectSettings.globalize_path(SHADER_PATH)
	if FileAccess.file_exists(abs_path):
		var code: String = FileAccess.get_file_as_string(abs_path)
		if not code.is_empty():
			var sh := Shader.new()
			sh.code = code
			return sh
	push_warning("SurfaceGlossHelper: sprite_gloss.gdshader could not be loaded.")
	return null
