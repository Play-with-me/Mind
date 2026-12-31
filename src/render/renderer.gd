class_name WorldRenderer
extends Node2D

# Godot 4.8 3-Layer + Fog of War Crisp Earthy Pixel-Diorama Renderer (TILE_SIZE=32, TEX_DENSITY_SCALE=2.0)
# Implements DESIGN.md v5.0, ENGINE_SPEC.md v5.0, and contracts/SIM_API.md.

const TopologyResolver := preload("res://src/render/topology_resolver.gd")
const SurfaceGlossHelper := preload("res://src/render/surface_gloss_helper.gd")

const TILE_SIZE: float = 32.0
const TILE_PX: int = 32
const TEX_DENSITY_SCALE: float = 2.0
const WALL_ATLAS_BUILDINGS: Array[String] = ["T1a", "T1b", "T2", "T3", "T6a", "T7a", "T10a"]
const POWER_POLE_IDS: Array[String] = ["D2a", "D2b", "D4"]
const COL_PIPE_CONFLICT := Color("#C85E54")
const CHUNK_TILES: int = 64
const PROP_CHUNK_TILES: int = 16
const MAX_DYNAMIC_LIGHTS: int = 12
const MAX_HIT_FLASH_SPRITES: int = 16

const TERRAIN_ATLAS_PAD_PX: int = 4
const TERRAIN_BIOME_IDS: Array[String] = [
	"plains_forest",
	"rocky_hills",
	"desert_salt_flats",
	"swamp_wetlands",
	"volcanic_belt",
	"polar_tundra",
	"polar_ice_cap",
	"boreal_taiga",
	"savanna_steppe",
	"tropical_jungle",
	"coastal_shallows",
	"deep_ocean",
]
const TERRAIN_DEPOSIT_IDS: Array[String] = [
	"stone", "clay", "sand", "limestone", "coal",
	"iron_ore", "copper_ore", "tin_ore", "lead_ore", "salt",
	"sulfur", "wood", "plant_fiber", "resin", "seeds",
	"algae", "water", "ice", "crude_oil", "natural_gas", "lava",
	"quartz", "bauxite", "titanium_ore", "uranium_ore",
	"seawater", "rare_earth",
]
const WATER_DEP_IDX: int = 17
const LAVA_DEP_IDX: int = 21
const SEAWATER_DEP_IDX: int = 26
const TERRAIN_DEPOSIT_ATLAS_COLS: int = 6
const TERRAIN_DEPOSIT_ATLAS_ROWS: int = 5
const NAVAL_UNIT_IDS: Array[String] = [
	"ship_patrol",
	"ship_destroyer",
	"raider_boat",
	"dreadnought_ship",
]

const LOGICAL_TURRET_PX: Dictionary = {
	"W1": 20.0,
	"W2": 20.0,
	"W3": 36.0,
	"W4": 36.0,
	"W5": 36.0,
	"W6": 36.0,
	"W7": 36.0,
	"W8": 36.0,
	"W9": 56.0,
}
const LOGICAL_PLAYER_DRONE_PX: float = 22.0
const ACTIVE_POWER_LIGHT_IDS: Array[String] = ["D1", "D5", "D6", "D7"]

enum ViewMode { DEFAULT = 0, PIPE_XRAY = 1, POWER_GRID = 2 }

# --- Palette Constants (DESIGN.md v6.0 Nordic Slate & Copper Clockwork) ---
const COL_OUTLINE := Color("#1A2129")
const COL_LAVA_SHORE := Color("#262122")
const COL_LAVA_THERMAL := Color("#7D3B26")
const HIT_FLASH_DURATION_S: float = 0.10
const HIT_FLASH_MAX_ALPHA: float = 0.68
const HIT_FLASH_TINT := Color(1.0, 0.96, 0.92, 1.0)
const COL_L1_SHADOW := Color(0.082, 0.114, 0.141, 0.36)
const COL_L1_SHADOW_PENUMBRA := Color(0.082, 0.114, 0.141, 0.16)
const COL_PROP_SHADOW := Color(0.082, 0.114, 0.141, 0.28)
const BELT_SLATS_PER_TILE: float = 4.0
const BELT_SPEED_TILES_S: Dictionary = {
	"V1": 2.0,
	"V3": 4.5,
	"V12": 9.0,
}
const BELT_TREAD_SPEED_PX_S: Dictionary = {
	"V1": 64.0,
	"V3": 144.0,
	"V12": 288.0,
}
const COL_L2_SHADOW := Color(0.047, 0.063, 0.082, 0.22)
const COL_POWER := Color("#E8B878")
const COL_COPPER_WIRE := Color("#C87654")
const COL_COPPER_WIRE_HI := Color("#E8A080")
const COL_FLUID := Color("#4A8CAD")
const COL_WATER_PIPE := Color("#4A8CAD")
const COL_WATER_PIPE_PULSE := Color("#86C3DE")
const COL_WATER_FOAM := Color("#86C3DE")
const COL_OK := Color("#4E8E87")
const COL_WARN := Color("#EB9C49")
const COL_ERR := Color("#C85E54")
const COL_DRONE_CORE := Color("#86C3DE")
const COL_BELT_PULSE := Color("#83C2BA")
const COL_XRAY_VEIL := Color(0.0471, 0.0627, 0.0824, 0.30)
const DIRECTIONAL_SPRITE_BUILDINGS: Array[String] = ["V1", "V3", "V12", "V5", "V6", "V7", "V8a", "V8b", "V9", "V13"]

const BIOME_PALETTE: Dictionary = {
	"plains_forest": { "a": Color("#60766D"), "b": Color("#7A9188"), "accent": Color("#4E8E87") },
	"rocky_hills": { "a": Color("#6D7882"), "b": Color("#828E99"), "accent": Color("#5D6E7C") },
	"desert_salt_flats": { "a": Color("#B9B8AC"), "b": Color("#CDCBC0"), "accent": Color("#82919E") },
	"swamp_wetlands": { "a": Color("#4B6769"), "b": Color("#5E7D7F"), "accent": Color("#4E8E87") },
	"volcanic_belt": { "a": Color("#524B4D"), "b": Color("#665E60"), "accent": Color("#EB9C49") },
	"polar_tundra": { "a": Color("#A4B4BE"), "b": Color("#BAC9D2"), "accent": Color("#86C3DE") },
	"polar_ice_cap": { "a": Color("#C9D9E4"), "b": Color("#DCE8F0"), "accent": Color("#86C3DE") },
	"boreal_taiga": { "a": Color("#4A615B"), "b": Color("#5B746D"), "accent": Color("#4E8E87") },
	"savanna_steppe": { "a": Color("#9A9573"), "b": Color("#AEA884"), "accent": Color("#C8A254") },
	"tropical_jungle": { "a": Color("#385E50"), "b": Color("#487362"), "accent": Color("#4E8E87") },
	"coastal_shallows": { "a": Color("#2E5F78"), "b": Color("#3A738F"), "accent": Color("#86C3DE") },
	"deep_ocean": { "a": Color("#182C3C"), "b": Color("#1E3648"), "accent": Color("#4A8CAD") },
}

const GROUP_ACCENTS: Dictionary = {
	"C": Color("#C87654"),
	"K": Color("#EB9C49"),
	"V": Color("#82919E"),
	"M": Color("#C87654"),
	"D": Color("#E8B878"),
	"T": Color("#82919E"),
	"W": Color("#C85E54"),
	"R": Color("#4E8E87"),
}

const TIER_MATERIALS: Dictionary = {
	0: { "base": Color("#4E5B69"), "trim": Color("#82919E") },
	1: { "base": Color("#4E5B69"), "trim": Color("#C87654") },
	2: { "base": Color("#27303A"), "trim": Color("#4E8E87") },
	3: { "base": Color("#27303A"), "trim": Color("#C8D4DC") },
}

const FOG_SHADER_CODE: String = """
shader_type canvas_item;
uniform vec2 map_size_tiles = vec2(128.0, 128.0);
uniform vec4 col_unexplored : source_color = vec4(0.0471, 0.0627, 0.0824, 1.0); // #0C1015 100%
uniform vec4 col_explored : source_color = vec4(0.0706, 0.0941, 0.1255, 0.34);   // #121820 34% linear (~50% sRGB)

void fragment() {
	ivec2 max_tc = ivec2(map_size_tiles) - ivec2(1);
	vec2 tile_pos = UV * map_size_tiles;
	ivec2 tc = ivec2(floor(tile_pos));
	int state = int(round(texelFetch(TEXTURE, clamp(tc, ivec2(0), max_tc), 0).r * 255.0));
	if (state == 0) {
		COLOR = col_unexplored;
	} else {
		int s_l = int(round(texelFetch(TEXTURE, clamp(tc + ivec2(-1, 0), ivec2(0), max_tc), 0).r * 255.0));
		int s_r = int(round(texelFetch(TEXTURE, clamp(tc + ivec2(1, 0), ivec2(0), max_tc), 0).r * 255.0));
		int s_u = int(round(texelFetch(TEXTURE, clamp(tc + ivec2(0, -1), ivec2(0), max_tc), 0).r * 255.0));
		int s_d = int(round(texelFetch(TEXTURE, clamp(tc + ivec2(0, 1), ivec2(0), max_tc), 0).r * 255.0));
		vec2 sub = fract(tile_pos);
		if (state == 1) {
			float edge = 0.0;
			if (s_l == 0) edge = max(edge, 1.0 - smoothstep(0.0, 0.28, sub.x));
			if (s_r == 0) edge = max(edge, 1.0 - smoothstep(0.0, 0.28, 1.0 - sub.x));
			if (s_u == 0) edge = max(edge, 1.0 - smoothstep(0.0, 0.28, sub.y));
			if (s_d == 0) edge = max(edge, 1.0 - smoothstep(0.0, 0.28, 1.0 - sub.y));
			vec3 rgb = mix(col_explored.rgb, col_unexplored.rgb, edge * 0.65);
			float a = mix(col_explored.a, 0.92, edge);
			COLOR = vec4(rgb, a);
		} else {
			float edge = 0.0;
			if (s_l == 1) edge = max(edge, 1.0 - smoothstep(0.0, 0.22, sub.x));
			if (s_r == 1) edge = max(edge, 1.0 - smoothstep(0.0, 0.22, 1.0 - sub.x));
			if (s_u == 1) edge = max(edge, 1.0 - smoothstep(0.0, 0.22, sub.y));
			if (s_d == 1) edge = max(edge, 1.0 - smoothstep(0.0, 0.22, 1.0 - sub.y));
			COLOR = vec4(col_explored.rgb, edge * 0.28);
		}
	}
}
"""

var world: SimWorld = null
var camera: GameCamera = null
var view_mode: int = ViewMode.DEFAULT
var tab_xray_active: bool = false
var selected_building_id: String = ""
var selected_entity_id: int = -1
var capture_hide_entities: bool = false
var capture_hide_wires: bool = false

var _layers_ready: bool = false
var _terrain_root: Node2D = null
var _terrain_veil: ColorRect = null
var _terrain_fx_node: _DrawRelayNode = null
var _layer0_node: _DrawRelayNode = null
var _l1_shadow_node: _DrawRelayNode = null
var _layer1_decals_node: _DrawRelayNode = null
var _layer1_node: _DrawRelayNode = null
var _layer1_overlay_node: _DrawRelayNode = null
var _layer0_ghost_node: _DrawRelayNode = null
var _layer1_actor_shadows_node: _DrawRelayNode = null
var _layer1_actors_node: _DrawRelayNode = null
var _top_gauges_node: _DrawRelayNode = null
var _emissive_node: _DrawRelayNode = null
var _l2_shadow_node: _DrawRelayNode = null
var _layer2_node: _DrawRelayNode = null
var _fog_sprite: Sprite2D = null
var _gloss_helper: SurfaceGlossHelper = null

var _terrain_chunks: Array[Sprite2D] = []
var _terrain_shader_rect: ColorRect = null
var _terrain_shader_mat: ShaderMaterial = null
var _terrain_data_tex: ImageTexture = null
var _biome_atlas_tex: ImageTexture = null
var _deposit_atlas_tex: ImageTexture = null
var _terrain_props: Array[Dictionary] = []
var _terrain_props_by_chunk: Dictionary = {}
var _terrain_lava_clusters: Array[Vector2] = []
var _terrain_dirty: bool = true
var _lights_root: Node2D = null
var _light_pool: Array[PointLight2D] = []
var _light_grad_tex: GradientTexture2D = null
var _dynamic_lights_enabled: bool = true
var _light_flashes: Array[Dictionary] = []
var _fog_image: Image = null
var _fog_tex: ImageTexture = null
var _fog_size: Vector2i = Vector2i.ZERO
var _fog_shader_mat: ShaderMaterial = null
var _fog_dirty: bool = true
var _last_fog_bytes: PackedByteArray = PackedByteArray()

var _texture_cache: Dictionary = {}
var _missing_texture_cache: Dictionary = {}
var _flash_pool_root: Node2D = null
var _flash_pool: Array[Sprite2D] = []
var _flash_shader: Shader = null
var _flash_any_visible: bool = false
var _anim_time: float = 0.0

# Precomputed power link cache (rebuilt when entity count changes)
var _cached_power_links: Array[Dictionary] = []
var _cached_power_entity_count: int = -1
var _frame_belt_items: Array = []
var _frame_fluid_snap: Dictionary = {}
var _frame_turret_angles: Dictionary = {}
var _turret_recoil: Dictionary = {}
var _prev_turret_fired_tick: Dictionary = {}
var _prev_turret_cd: Dictionary = {}
var _shell_casings: Array[Dictionary] = []
var _unit_angles: Dictionary = {}
var _prev_unit_pos: Dictionary = {}
var _enemy_angles: Dictionary = {}
var _prev_enemy_pos: Dictionary = {}
var _drone_visual_angle: float = -PI * 0.5
var _hit_flash_entities: Dictionary = {}
var _hit_flash_enemies: Dictionary = {}
var _hit_flash_units: Dictionary = {}
var _prev_entity_hp: Dictionary = {}
var _prev_enemy_hp: Dictionary = {}
var _prev_unit_hp: Dictionary = {}


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ensure_layers_created()


func _exit_tree() -> void:
	if _gloss_helper != null:
		_gloss_helper.dispose()
		_gloss_helper = null


func set_world(p_world: SimWorld) -> void:
	world = p_world
	_ensure_layers_created()
	_terrain_dirty = true
	_fog_dirty = true
	_last_fog_bytes.clear()
	_cached_power_entity_count = -1
	_hit_flash_entities.clear()
	_hit_flash_enemies.clear()
	_hit_flash_units.clear()
	_light_flashes.clear()
	_prev_entity_hp.clear()
	_prev_enemy_hp.clear()
	_prev_unit_hp.clear()
	_turret_recoil.clear()
	_prev_turret_fired_tick.clear()
	_prev_turret_cd.clear()
	_shell_casings.clear()
	_unit_angles.clear()
	_prev_unit_pos.clear()
	_enemy_angles.clear()
	_prev_enemy_pos.clear()
	if world != null and world.grid != null:
		rebuild_terrain_cache()
		_update_fog_texture()
	_prewarm_belt_textures()


func trigger_hit_flash(id: int) -> void:
	_hit_flash_entities[id] = HIT_FLASH_DURATION_S


func set_camera(p_camera: GameCamera) -> void:
	camera = p_camera


func set_view_mode(mode: int) -> void:
	view_mode = mode


func set_tab_xray(active: bool) -> void:
	tab_xray_active = active


func set_selected_building_id(bid: String) -> void:
	selected_building_id = bid


func set_selected_entity_id(eid: int) -> void:
	selected_entity_id = eid


func set_dynamic_lights_enabled(enabled: bool) -> void:
	_dynamic_lights_enabled = enabled
	if not _dynamic_lights_enabled:
		for l: PointLight2D in _light_pool:
			if is_instance_valid(l):
				l.visible = false


func set_gloss_enabled(enabled: bool) -> void:
	if _gloss_helper == null:
		_gloss_helper = SurfaceGlossHelper.new()
	_gloss_helper.set_gloss_enabled(enabled)


func is_gloss_enabled() -> bool:
	if _gloss_helper == null:
		return true
	return _gloss_helper.is_gloss_enabled()


func trigger_light_flash(
	world_pos: Vector2,
	col: Color,
	radius_px: float = 120.0,
	energy: float = 0.36,
	duration_s: float = 0.14
) -> void:
	if not _dynamic_lights_enabled or duration_s <= 0.0:
		return
	if _light_flashes.size() >= MAX_DYNAMIC_LIGHTS:
		_light_flashes.remove_at(0)
	_light_flashes.append({
		"pos": world_pos,
		"color": col,
		"radius_px": maxf(24.0, radius_px),
		"energy": clampf(energy, 0.0, 0.65),
		"ttl": duration_s,
		"max_ttl": duration_s,
	})


func get_effective_view_mode() -> int:
	if tab_xray_active or view_mode == ViewMode.PIPE_XRAY:
		return ViewMode.PIPE_XRAY
	if selected_building_id in ["V8a", "V8b", "V9", "V13"]:
		return ViewMode.PIPE_XRAY
	if view_mode == ViewMode.POWER_GRID or selected_building_id in ["D2a", "D2b", "D4"]:
		return ViewMode.POWER_GRID
	return ViewMode.DEFAULT


func _process(delta: float) -> void:
	_anim_time += delta
	_step_hit_flashes(delta)
	_step_turret_recoil_and_casings(delta)
	_step_light_flashes(delta)
	if _terrain_shader_mat != null:
		_terrain_shader_mat.set_shader_parameter("anim_time", _anim_time)
	var cam_world_pos: Vector2 = Vector2.ZERO
	if camera != null and is_instance_valid(camera):
		cam_world_pos = camera.get_screen_center_position() if camera.has_method("get_screen_center_position") else camera.global_position
	if _gloss_helper != null:
		_gloss_helper.update_uniforms(cam_world_pos, get_effective_view_mode() == ViewMode.PIPE_XRAY, _terrain_shader_mat)
	if world == null:
		return
	if _terrain_dirty:
		rebuild_terrain_cache()
	_detect_hp_drop_flashes()
	_apply_view_mode_modulation()
	_update_fog_texture()
	_update_dynamic_lights()
	_frame_belt_items = _query_belt_items()
	if world.has_method("get_fluid_snapshot"):
		_frame_fluid_snap = world.call("get_fluid_snapshot") as Dictionary
	else:
		_frame_fluid_snap.clear()
	_frame_turret_angles.clear()
	if world.combat_system != null:
		if world.combat_system.has_method("get_turrets_snapshot"):
			for t_var: Variant in (world.combat_system.call("get_turrets_snapshot") as Array):
				var t: Dictionary = t_var as Dictionary
				var eid: int = int(t.get("entity_id", -1))
				if eid == -1:
					continue
				var ang: float = float(t.get("aim_angle", 0.0))
				var cd: float = float(t.get("cooldown_s", 0.0))
				var last_ft: int = int(t.get("last_fired_tick", -1))
				_frame_turret_angles[eid] = ang

				var fired: bool = false
				if last_ft >= 0 and _prev_turret_fired_tick.has(eid) and last_ft != int(_prev_turret_fired_tick[eid]):
					fired = true
				elif _prev_turret_cd.has(eid) and cd > float(_prev_turret_cd[eid]) + 0.02:
					fired = true
				_prev_turret_fired_tick[eid] = last_ft
				_prev_turret_cd[eid] = cd

				if fired:
					_turret_recoil[eid] = 3.2
					_spawn_shell_casing_for_turret(eid, ang)
		_update_actor_orientations()
	_sync_hit_flash_overlays()
	_queue_redraw_layers()


func _step_turret_recoil_and_casings(delta: float) -> void:
	if not _turret_recoil.is_empty():
		var done_recoil: Array[int] = []
		var decay_rate: float = 3.2 / 0.14
		for eid_var: Variant in _turret_recoil.keys():
			var eid: int = int(eid_var)
			var val: float = float(_turret_recoil[eid_var]) - decay_rate * delta
			if val <= 0.0:
				done_recoil.append(eid)
			else:
				_turret_recoil[eid] = val
		for eid: int in done_recoil:
			_turret_recoil.erase(eid)

	var i: int = _shell_casings.size() - 1
	while i >= 0:
		var c: Dictionary = _shell_casings[i]
		var ttl: float = float(c["ttl"]) - delta
		if ttl <= 0.0:
			_shell_casings.remove_at(i)
		else:
			var vel: Vector2 = c["vel"] as Vector2
			c["pos"] = (c["pos"] as Vector2) + vel * delta
			c["vel"] = vel * 0.90
			c["ttl"] = ttl
		i -= 1


func _spawn_shell_casing_for_turret(eid: int, angle: float) -> void:
	if _shell_casings.size() >= 48 or world == null or not world.entities.has(eid):
		return
	var ent: Dictionary = world.entities[eid] as Dictionary
	if not _is_entity_revealed(ent):
		return
	var center: Vector2 = _entity_world_rect(ent).get_center()
	var side_dir: Vector2 = Vector2.from_angle(angle + PI * 0.5)
	var eject_vel: Vector2 = side_dir * 44.0 - Vector2.from_angle(angle) * 16.0
	_shell_casings.append({
		"pos": center + side_dir * 4.0,
		"vel": eject_vel,
		"ttl": 0.32,
	})
	var muzzle_pos: Vector2 = center + Vector2.from_angle(angle) * 14.0
	trigger_light_flash(muzzle_pos, COL_POWER, 110.0, 0.28, 0.11)


func _update_actor_orientations() -> void:
	var cs: Variant = world.combat_system
	if cs == null:
		return
	var next_u_pos: Dictionary = {}
	for u_var: Variant in _get_combat_array(cs, "get_units_snapshot", "units"):
		var u: Dictionary = u_var as Dictionary
		var uid: int = int(u.get("unit_id", u.get("id", -1)))
		if uid == -1:
			continue
		var pos: Vector2 = u.get("position", Vector2.ZERO) as Vector2
		next_u_pos[uid] = pos
		if _prev_unit_pos.has(uid):
			var delta_v: Vector2 = pos - (_prev_unit_pos[uid] as Vector2)
			if delta_v.length_squared() > 0.04:
				_unit_angles[uid] = delta_v.angle()
		elif not _unit_angles.has(uid):
			var tpos: Vector2 = u.get("target_pos", pos) as Vector2
			var td: Vector2 = tpos - pos
			_unit_angles[uid] = td.angle() if td.length_squared() > 1.0 else 0.0
	_prev_unit_pos = next_u_pos

	var next_e_pos: Dictionary = {}
	for e_var: Variant in _get_combat_array(cs, "get_enemies_snapshot", "enemies"):
		var e: Dictionary = e_var as Dictionary
		var uid: int = int(e.get("uid", -1))
		if uid == -1:
			continue
		var pos: Vector2 = e.get("position", Vector2.ZERO) as Vector2
		next_e_pos[uid] = pos
		if _prev_enemy_pos.has(uid):
			var delta_v: Vector2 = pos - (_prev_enemy_pos[uid] as Vector2)
			if delta_v.length_squared() > 0.04:
				_enemy_angles[uid] = delta_v.angle()
		elif not _enemy_angles.has(uid):
			var core_c: Vector2 = (Vector2(world.core_origin) + Vector2(world.core_size) * 0.5) * TILE_SIZE
			var cd_v: Vector2 = core_c - pos
			_enemy_angles[uid] = cd_v.angle() if cd_v.length_squared() > 1.0 else 0.0
	_prev_enemy_pos = next_e_pos


func _step_hit_flashes(delta: float) -> void:
	if not _hit_flash_entities.is_empty():
		var expired_ents: Array[int] = []
		for k_var: Variant in _hit_flash_entities.keys():
			var k: int = int(k_var)
			var rem: float = float(_hit_flash_entities[k_var]) - delta
			if rem <= 0.0:
				expired_ents.append(k)
			else:
				_hit_flash_entities[k] = rem
		for k: int in expired_ents:
			_hit_flash_entities.erase(k)

	if not _hit_flash_enemies.is_empty():
		var expired_en: Array[int] = []
		for k_var: Variant in _hit_flash_enemies.keys():
			var k: int = int(k_var)
			var rem: float = float(_hit_flash_enemies[k_var]) - delta
			if rem <= 0.0:
				expired_en.append(k)
			else:
				_hit_flash_enemies[k] = rem
		for k: int in expired_en:
			_hit_flash_enemies.erase(k)

	if not _hit_flash_units.is_empty():
		var expired_un: Array[int] = []
		for k_var: Variant in _hit_flash_units.keys():
			var k: int = int(k_var)
			var rem: float = float(_hit_flash_units[k_var]) - delta
			if rem <= 0.0:
				expired_un.append(k)
			else:
				_hit_flash_units[k] = rem
		for k: int in expired_un:
			_hit_flash_units.erase(k)


func _detect_hp_drop_flashes() -> void:
	if world == null:
		return
	var next_ent_hp: Dictionary = {}
	for ent_var: Variant in world.entities.values():
		var ent: Dictionary = ent_var as Dictionary
		var eid: int = int(ent.get("entity_id", -1))
		if eid == -1:
			continue
		var hp: float = float(ent.get("hp", 0.0))
		next_ent_hp[eid] = hp
		if _prev_entity_hp.has(eid) and hp < float(_prev_entity_hp[eid]) - 0.01:
			_hit_flash_entities[eid] = HIT_FLASH_DURATION_S
	_prev_entity_hp = next_ent_hp

	var next_enemy_hp: Dictionary = {}
	var next_unit_hp: Dictionary = {}
	if world.combat_system != null:
		var enemies_list: Array = _get_combat_array(world.combat_system, "get_enemies_snapshot", "enemies")
		for e_var: Variant in enemies_list:
			var e: Dictionary = e_var as Dictionary
			var uid: int = int(e.get("uid", -1))
			if uid == -1:
				continue
			var hp: float = float(e.get("hp", 0.0))
			next_enemy_hp[uid] = hp
			if _prev_enemy_hp.has(uid) and hp < float(_prev_enemy_hp[uid]) - 0.01:
				_hit_flash_enemies[uid] = HIT_FLASH_DURATION_S
		var units_list: Array = _get_combat_array(world.combat_system, "get_units_snapshot", "units")
		for u_var: Variant in units_list:
			var u: Dictionary = u_var as Dictionary
			var uid: int = int(u.get("unit_id", u.get("id", -1)))
			if uid == -1:
				continue
			var hp: float = float(u.get("hp", 0.0))
			next_unit_hp[uid] = hp
			if _prev_unit_hp.has(uid) and hp < float(_prev_unit_hp[uid]) - 0.01:
				_hit_flash_units[uid] = HIT_FLASH_DURATION_S
	_prev_enemy_hp = next_enemy_hp
	_prev_unit_hp = next_unit_hp


func _ensure_layers_created() -> void:
	if _layers_ready:
		return
	_layers_ready = true

	_terrain_root = Node2D.new()
	_terrain_root.name = "TerrainZ00"
	_terrain_root.z_index = 0
	_terrain_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_terrain_root)

	var splat_shader: Shader = _load_terrain_splat_shader()
	if splat_shader != null:
		_terrain_shader_rect = ColorRect.new()
		_terrain_shader_rect.name = "TerrainSplatQuad"
		_terrain_shader_rect.position = Vector2.ZERO
		_terrain_shader_rect.color = Color.WHITE
		_terrain_shader_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Crisp Nearest-Neighbor: data texture and biome/deposit atlases all use filter_nearest.
		_terrain_shader_rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_terrain_shader_mat = ShaderMaterial.new()
		_terrain_shader_mat.shader = splat_shader
		_terrain_shader_rect.material = _terrain_shader_mat
		_terrain_root.add_child(_terrain_shader_rect)

	_terrain_veil = ColorRect.new()
	_terrain_veil.name = "TerrainXRayVeil"
	_terrain_veil.z_index = 1
	_terrain_veil.color = COL_XRAY_VEIL
	_terrain_veil.visible = false
	_terrain_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_terrain_veil)

	_terrain_fx_node = _make_relay("TerrainFxZ02", 2, _draw_terrain_waves_and_lava_fx)
	_layer0_node = _make_relay("Layer0PipesZ10", 10, _draw_layer0_exposed)
	_l1_shadow_node = _make_relay("Layer1ShadowsZ20", 20, _draw_l1_shadows)
	_gloss_helper = SurfaceGlossHelper.new()
	var gloss_mat: ShaderMaterial = _gloss_helper.setup_material()
	_layer1_decals_node = _make_relay("Layer1GroundDecalsZ29", 29, _draw_layer1_decals)
	_layer1_node = _make_relay("Layer1GroundZ30", 30, _draw_layer1_ground)
	if gloss_mat != null:
		_layer1_node.material = gloss_mat
	_layer1_overlay_node = _make_relay("Layer1GroundOverlayZ31", 31, _draw_layer1_ground_overlay)
	_layer0_ghost_node = _make_relay("Layer0OverlayZ32", 32, _draw_layer0_under_or_xray)
	_layer1_actor_shadows_node = _make_relay("Layer1ActorShadowsZ34", 34, _draw_layer1_actor_shadows)
	_layer1_actors_node = _make_relay("Layer1ActorsZ35", 35, _draw_layer1_actors)
	if gloss_mat != null:
		_layer1_actors_node.material = gloss_mat
	_top_gauges_node = _make_relay("TopGaugesZ40", 40, _draw_top_gauges_and_warnings)
	_emissive_node = _make_relay("EmissiveZ45", 45, _draw_emissive_layer)
	var emissive_mat := CanvasItemMaterial.new()
	emissive_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_emissive_node.material = emissive_mat
	_ensure_dynamic_light_pool()
	_ensure_hit_flash_pool()
	_l2_shadow_node = _make_relay("Layer2ShadowsZ50", 50, _draw_l2_shadows)
	_layer2_node = _make_relay("Layer2AirZ60", 60, _draw_layer2_air)

	_fog_sprite = Sprite2D.new()
	_fog_sprite.name = "FogOfWarZ65"
	_fog_sprite.z_index = 65
	_fog_sprite.centered = false
	_fog_sprite.scale = Vector2(TILE_SIZE, TILE_SIZE)
	_fog_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var shader := Shader.new()
	shader.code = FOG_SHADER_CODE
	_fog_shader_mat = ShaderMaterial.new()
	_fog_shader_mat.shader = shader
	_fog_sprite.material = _fog_shader_mat
	add_child(_fog_sprite)


func _make_relay(node_name: String, z_ord: int, cb: Callable) -> _DrawRelayNode:
	var n := _DrawRelayNode.new()
	n.name = node_name
	n.z_index = z_ord
	n.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	n.draw_callback = cb
	add_child(n)
	return n


func _load_terrain_splat_shader() -> Shader:
	var path: String = "res://src/render/terrain_splat.gdshader"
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
	push_warning("WorldRenderer: terrain_splat.gdshader could not be loaded.")
	return null


func _ensure_dynamic_light_pool() -> void:
	if _lights_root != null and is_instance_valid(_lights_root):
		return
	_lights_root = Node2D.new()
	_lights_root.name = "DynamicLightsZ46"
	_lights_root.z_index = 46
	add_child(_lights_root)

	var grad := Gradient.new()
	grad.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	grad.offsets = PackedFloat32Array([0.0, 0.35, 0.72, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.55),
		Color(1.0, 1.0, 1.0, 0.14),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	_light_grad_tex = GradientTexture2D.new()
	_light_grad_tex.gradient = grad
	_light_grad_tex.width = 128
	_light_grad_tex.height = 128
	_light_grad_tex.fill = GradientTexture2D.FILL_RADIAL
	_light_grad_tex.fill_from = Vector2(0.5, 0.5)
	_light_grad_tex.fill_to = Vector2(1.0, 0.5)

	_light_pool.clear()
	for i: int in range(MAX_DYNAMIC_LIGHTS):
		var pl := PointLight2D.new()
		pl.name = "LightPool_%02d" % i
		pl.texture = _light_grad_tex
		pl.blend_mode = Light2D.BLEND_MODE_ADD
		pl.range_layer_min = -10
		pl.range_layer_max = 0
		pl.visible = false
		_lights_root.add_child(pl)
		_light_pool.append(pl)


func _queue_redraw_layers() -> void:
	_terrain_fx_node.queue_redraw()
	_layer0_node.queue_redraw()
	_l1_shadow_node.queue_redraw()
	_layer1_decals_node.queue_redraw()
	_layer1_node.queue_redraw()
	_layer1_overlay_node.queue_redraw()
	_layer0_ghost_node.queue_redraw()
	_layer1_actor_shadows_node.queue_redraw()
	_layer1_actors_node.queue_redraw()
	_top_gauges_node.queue_redraw()
	_emissive_node.queue_redraw()
	_l2_shadow_node.queue_redraw()
	_layer2_node.queue_redraw()


func _apply_view_mode_modulation() -> void:
	var eff: int = get_effective_view_mode()
	match eff:
		ViewMode.PIPE_XRAY:
			_terrain_root.modulate = Color(0.60, 0.60, 0.60, 1.0)
			_terrain_fx_node.modulate = Color(0.60, 0.60, 0.60, 0.50)
			_terrain_veil.visible = true
			_layer0_node.modulate = Color(1.0, 1.0, 1.0, 1.0)
			_l1_shadow_node.modulate = Color(1.0, 1.0, 1.0, 0.35)
			# Layer 1 dimmed to 40% & desaturated in PIPE_XRAY
			_layer1_decals_node.modulate = Color(0.65, 0.72, 0.80, 0.40)
			_layer1_node.modulate = Color(0.65, 0.72, 0.80, 0.40)
			_layer1_overlay_node.modulate = Color(0.65, 0.72, 0.80, 0.40)
			_layer1_actor_shadows_node.modulate = Color(0.75, 0.80, 0.86, 0.45)
			_layer1_actors_node.modulate = Color(0.75, 0.80, 0.86, 0.55)
			_layer0_ghost_node.modulate = Color(1.0, 1.0, 1.0, 1.0)
			_emissive_node.modulate = Color(1.0, 1.0, 1.0, 0.15)
			_layer2_node.modulate = Color(1.0, 1.0, 1.0, 0.60)
		ViewMode.POWER_GRID:
			_terrain_root.modulate = Color(0.85, 0.85, 0.85, 1.0)
			_terrain_fx_node.modulate = Color(0.85, 0.85, 0.85, 0.85)
			_terrain_veil.visible = false
			_layer0_node.modulate = Color(1.0, 1.0, 1.0, 0.35)
			_l1_shadow_node.modulate = Color(1.0, 1.0, 1.0, 0.75)
			_layer1_decals_node.modulate = Color(0.90, 0.90, 0.92, 0.75)
			_layer1_node.modulate = Color(0.90, 0.90, 0.92, 0.75)
			_layer1_overlay_node.modulate = Color(0.90, 0.90, 0.92, 0.75)
			_layer1_actor_shadows_node.modulate = Color(1.0, 1.0, 1.0, 0.85)
			_layer1_actors_node.modulate = Color(1.0, 1.0, 1.0, 0.85)
			_layer0_ghost_node.modulate = Color(1.0, 1.0, 1.0, 0.20)
			_emissive_node.modulate = Color(1.0, 1.0, 1.0, 1.0)
			_layer2_node.modulate = Color(1.0, 1.0, 1.0, 1.0)
		_:
			_terrain_root.modulate = Color(1.0, 1.0, 1.0, 1.0)
			_terrain_fx_node.modulate = Color(1.0, 1.0, 1.0, 1.0)
			_terrain_veil.visible = false
			_layer0_node.modulate = Color(1.0, 1.0, 1.0, 0.90)
			_l1_shadow_node.modulate = Color(1.0, 1.0, 1.0, 1.0)
			_layer1_decals_node.modulate = Color(1.0, 1.0, 1.0, 1.0)
			_layer1_node.modulate = Color(1.0, 1.0, 1.0, 1.0)
			_layer1_overlay_node.modulate = Color(1.0, 1.0, 1.0, 1.0)
			_layer1_actor_shadows_node.modulate = Color(1.0, 1.0, 1.0, 1.0)
			_layer1_actors_node.modulate = Color(1.0, 1.0, 1.0, 1.0)
			_layer0_ghost_node.modulate = Color(1.0, 1.0, 1.0, 1.0)
			_emissive_node.modulate = Color(1.0, 1.0, 1.0, 1.0)
			_layer2_node.modulate = Color(1.0, 1.0, 1.0, 1.0)


# ==============================================================================
# TERRAIN & DEPOSITS GPU SPLATTING (Z=00, Single Quad < 4 MB VRAM)
# ==============================================================================
func rebuild_terrain_cache() -> void:
	_terrain_dirty = false
	for sp: Sprite2D in _terrain_chunks:
		if is_instance_valid(sp):
			sp.queue_free()
	_terrain_chunks.clear()
	_terrain_props.clear()
	_terrain_props_by_chunk.clear()
	_terrain_lava_clusters.clear()

	if world == null or world.grid == null or world.grid.width <= 0 or world.grid.height <= 0:
		return

	var gw: int = world.grid.width
	var gh: int = world.grid.height
	var world_px := Vector2(float(gw) * TILE_SIZE, float(gh) * TILE_SIZE)
	_terrain_veil.position = Vector2.ZERO
	_terrain_veil.size = world_px

	# Build padded biome & deposit atlases at native resolution (64px default, or 128px/32px) with filter_nearest
	var atlas_tile_px: int = _detect_terrain_tile_px()
	var pad_px: int = maxi(4, atlas_tile_px / 16)
	var biome_atlas_img: Image = _build_biome_atlas_image(atlas_tile_px, pad_px)
	var deposit_atlas_img: Image = _build_deposit_atlas_image(atlas_tile_px, pad_px)
	_biome_atlas_tex = ImageTexture.create_from_image(biome_atlas_img)
	_deposit_atlas_tex = ImageTexture.create_from_image(deposit_atlas_img)

	var biome_idx_lookup: Dictionary = {}
	for i: int in range(TERRAIN_BIOME_IDS.size()):
		biome_idx_lookup[TERRAIN_BIOME_IDS[i]] = i
	var dep_idx_lookup: Dictionary = {}
	for i: int in range(TERRAIN_DEPOSIT_IDS.size()):
		dep_idx_lookup[TERRAIN_DEPOSIT_IDS[i]] = i + 1

	var prop_candidates: Dictionary = {
		"plains_forest": [
			"res://assets/tiles/prop_plains_forest_a.png",
			"res://assets/tiles/prop_plains_forest_b.png",
			"res://assets/tiles/prop_plains_forest_c.png",
			"res://assets/tiles/prop_tree_a.png",
			"res://assets/tiles/prop_tree_b.png",
			"res://assets/tiles/prop_rock_a.png",
		],
		"rocky_hills": [
			"res://assets/tiles/prop_rocky_hills_a.png",
			"res://assets/tiles/prop_rocky_hills_b.png",
			"res://assets/tiles/prop_rocky_hills_c.png",
			"res://assets/tiles/prop_rock_a.png",
		],
		"desert_salt_flats": [
			"res://assets/tiles/prop_desert_salt_flats_a.png",
			"res://assets/tiles/prop_desert_salt_flats_b.png",
			"res://assets/tiles/prop_desert_salt_flats_c.png",
			"res://assets/tiles/prop_cactus_a.png",
			"res://assets/tiles/prop_rock_a.png",
		],
		"swamp_wetlands": [
			"res://assets/tiles/prop_swamp_wetlands_a.png",
			"res://assets/tiles/prop_swamp_wetlands_b.png",
			"res://assets/tiles/prop_swamp_wetlands_c.png",
			"res://assets/tiles/prop_swamp_moss_a.png",
		],
		"volcanic_belt": [
			"res://assets/tiles/prop_volcanic_belt_a.png",
			"res://assets/tiles/prop_volcanic_belt_b.png",
			"res://assets/tiles/prop_volcanic_belt_c.png",
			"res://assets/tiles/prop_volcanic_vent_a.png",
		],
		"polar_tundra": [
			"res://assets/tiles/prop_polar_tundra_a.png",
			"res://assets/tiles/prop_polar_tundra_b.png",
			"res://assets/tiles/prop_polar_tundra_c.png",
			"res://assets/tiles/prop_ice_crystal_a.png",
		],
		"polar_ice_cap": [
			"res://assets/tiles/prop_polar_ice_cap_a.png",
			"res://assets/tiles/prop_polar_ice_cap_b.png",
			"res://assets/tiles/prop_ice_crystal_a.png",
		],
		"boreal_taiga": [
			"res://assets/tiles/prop_boreal_taiga_a.png",
			"res://assets/tiles/prop_boreal_taiga_b.png",
			"res://assets/tiles/prop_tree_a.png",
			"res://assets/tiles/prop_tree_b.png",
		],
		"savanna_steppe": [
			"res://assets/tiles/prop_savanna_steppe_a.png",
			"res://assets/tiles/prop_savanna_steppe_b.png",
			"res://assets/tiles/prop_rock_a.png",
		],
		"tropical_jungle": [
			"res://assets/tiles/prop_tropical_jungle_a.png",
			"res://assets/tiles/prop_tropical_jungle_b.png",
			"res://assets/tiles/prop_tree_a.png",
			"res://assets/tiles/prop_swamp_moss_a.png",
		],
		"coastal_shallows": [
			"res://assets/tiles/prop_coastal_shallows_a.png",
		],
		"deep_ocean": [
			"res://assets/tiles/prop_deep_ocean_a.png",
		],
	}
	var props_by_biome: Dictionary = {}
	for b_key: Variant in prop_candidates.keys():
		var valid_paths: Array[String] = []
		var v6_paths: Array[String] = []
		for p_var: Variant in (prop_candidates[b_key] as Array):
			var p_str: String = str(p_var)
			if _asset_exists(p_str):
				if p_str.contains("prop_%s_" % str(b_key)):
					v6_paths.append(p_str)
				else:
					valid_paths.append(p_str)
		if not v6_paths.is_empty():
			props_by_biome[b_key] = v6_paths
		elif not valid_paths.is_empty():
			props_by_biome[b_key] = valid_paths

	var core_min_x: int = world.core_origin.x - 3
	var core_min_y: int = world.core_origin.y - 3
	var core_max_x: int = world.core_origin.x + world.core_size.x + 3
	var core_max_y: int = world.core_origin.y + world.core_size.y + 3

	var data_bytes := PackedByteArray()
	data_bytes.resize(gw * gh * 4)
	var lava_cells_seen: Dictionary = {}

	var p_idx: int = 0
	for ty: int in range(gh):
		for tx: int in range(gw):
			var tile := Vector2i(tx, ty)
			var bid: String = world.grid.get_biome_id(tile)
			var b_idx: int = int(biome_idx_lookup.get(bid, 0))
			var v_hash: int = ((tx * 73856093) ^ (ty * 19349663) ^ (world.seed_val * 83492791)) & 0x7FFFFFFF
			var variant: int = v_hash & 3
			var r_val: int = (b_idx * 16) + variant

			var is_rock: bool = world.grid.is_rock_wall_tile(tile)
			var w_dark: int = world.grid.get_wall_darkness(tile) if is_rock else 0
			var dep: String = world.grid.get_deposit(tile)
			var g_val: int = int(dep_idx_lookup.get(dep, 0)) if (not is_rock and not dep.is_empty()) else 0

			var shore_mask: int = 0
			if not is_rock and (dep == "water" or dep == "seawater"):
				if not world.grid.is_water_tile(tile + Vector2i(0, -1)): shore_mask |= 1
				if not world.grid.is_water_tile(tile + Vector2i(1, 0)): shore_mask |= 2
				if not world.grid.is_water_tile(tile + Vector2i(0, 1)): shore_mask |= 4
				if not world.grid.is_water_tile(tile + Vector2i(-1, 0)): shore_mask |= 8
			elif not is_rock and dep == "lava":
				if not world.grid.is_lava_tile(tile + Vector2i(0, -1)): shore_mask |= 1
				if not world.grid.is_lava_tile(tile + Vector2i(1, 0)): shore_mask |= 2
				if not world.grid.is_lava_tile(tile + Vector2i(0, 1)): shore_mask |= 4
				if not world.grid.is_lava_tile(tile + Vector2i(-1, 0)): shore_mask |= 8
				var cluster_key := Vector2i(tx >> 3, ty >> 3)
				if not lava_cells_seen.has(cluster_key):
					lava_cells_seen[cluster_key] = true
					_terrain_lava_clusters.append((Vector2(tile) + Vector2(0.5, 0.5)) * TILE_SIZE)
			elif not is_rock and dep.is_empty() and props_by_biome.has(bid):
				var outside_core_margin: bool = (
					tx < core_min_x or tx >= core_max_x or ty < core_min_y or ty >= core_max_y
				)
				if outside_core_margin:
					var h: int = ((tx * 73856093) ^ (ty * 19349663) ^ (world.seed_val * 83492791)) & 0x7FFFFFFF
					if (h % 100) < 7:
						var biome_prop_paths: Array = props_by_biome[bid] as Array
						var chosen_path: String = str(biome_prop_paths[(h / 100) % biome_prop_paths.size()])
						var flip_x: bool = ((h / 997) & 1) == 1
						var prop_entry: Dictionary = { "tile": tile, "path": chosen_path, "flip_x": flip_x }
						_terrain_props.append(prop_entry)
						var prop_chunk_key := Vector2i(tx >> 4, ty >> 4)
						if not _terrain_props_by_chunk.has(prop_chunk_key):
							_terrain_props_by_chunk[prop_chunk_key] = []
						(_terrain_props_by_chunk[prop_chunk_key] as Array).append(prop_entry)

			var noise_4bit: int = ((tx * 37 + ty * 17 + world.seed_val * 13) >> 2) & 0x0F
			var b_val: int = shore_mask | (noise_4bit << 4)
			var a_val: int = (1 if world.grid.is_gravel_road(tile) else 0) | (2 if is_rock else 0) | ((w_dark & 3) << 2)

			data_bytes[p_idx] = r_val
			data_bytes[p_idx + 1] = g_val
			data_bytes[p_idx + 2] = b_val
			data_bytes[p_idx + 3] = a_val
			p_idx += 4

	var data_img: Image = Image.create_from_data(gw, gh, false, Image.FORMAT_RGBA8, data_bytes)
	_terrain_data_tex = ImageTexture.create_from_image(data_img)

	if _terrain_shader_rect != null and _terrain_shader_mat != null:
		var slot_px: float = float(atlas_tile_px + pad_px * 2)
		var pad_frac: float = float(pad_px) / slot_px
		_terrain_shader_rect.position = Vector2.ZERO
		_terrain_shader_rect.size = world_px
		_terrain_shader_rect.visible = true
		_terrain_shader_mat.set_shader_parameter("terrain_data_tex", _terrain_data_tex)
		_terrain_shader_mat.set_shader_parameter("biome_atlas", _biome_atlas_tex)
		_terrain_shader_mat.set_shader_parameter("deposit_atlas", _deposit_atlas_tex)
		_terrain_shader_mat.set_shader_parameter("map_size_tiles", Vector2(float(gw), float(gh)))
		var wood_idx_val: int = TERRAIN_DEPOSIT_IDS.find("wood")
		var wood_dep_idx: int = (wood_idx_val + 1) if wood_idx_val >= 0 else -1
		_terrain_shader_mat.set_shader_parameter("water_dep_idx", WATER_DEP_IDX)
		_terrain_shader_mat.set_shader_parameter("seawater_dep_idx", SEAWATER_DEP_IDX)
		_terrain_shader_mat.set_shader_parameter("lava_dep_idx", LAVA_DEP_IDX)
		_terrain_shader_mat.set_shader_parameter("wood_dep_idx", wood_dep_idx)
		_terrain_shader_mat.set_shader_parameter("biome_atlas_cells", Vector2(4.0, float(TERRAIN_BIOME_IDS.size())))
		_terrain_shader_mat.set_shader_parameter("deposit_atlas_cells", Vector2(float(TERRAIN_DEPOSIT_ATLAS_COLS), float(TERRAIN_DEPOSIT_ATLAS_ROWS)))
		_terrain_shader_mat.set_shader_parameter("biome_pad_frac", pad_frac)
		_terrain_shader_mat.set_shader_parameter("deposit_pad_frac", pad_frac)
		_terrain_shader_mat.set_shader_parameter("anim_time", _anim_time)
		_terrain_shader_mat.set_shader_parameter("gloss_strength", 1.0 if (is_gloss_enabled() and get_effective_view_mode() != ViewMode.PIPE_XRAY) else 0.0)


func _detect_terrain_tile_px() -> int:
	var max_px: int = TILE_PX
	var suffixes: Array[String] = ["a", "b", "c", "d"]
	for bid: String in TERRAIN_BIOME_IDS:
		for sfx: String in suffixes:
			var tex: Texture2D = _load_optional_texture("res://assets/tiles/biome_%s_%s.png" % [bid, sfx])
			if tex != null:
				max_px = maxi(max_px, int(tex.get_width()))
	if max_px >= 128:
		return 128
	return 64 if max_px >= 64 else TILE_PX


func _blit_padded_atlas_cell(
	atlas: Image,
	col: int,
	row: int,
	tile_img: Image,
	tile_px: int,
	pad_px: int
) -> void:
	var slot_px: int = tile_px + pad_px * 2
	var ox: int = col * slot_px + pad_px
	var oy: int = row * slot_px + pad_px
	atlas.blit_rect(tile_img, Rect2i(0, 0, tile_px, tile_px), Vector2i(ox, oy))
	# Clamp-replicate 1px edges into pad to prevent mipmap/bilinear cell bleeding
	for p: int in range(1, pad_px + 1):
		atlas.blit_rect(tile_img, Rect2i(0, 0, tile_px, 1), Vector2i(ox, oy - p))
		atlas.blit_rect(tile_img, Rect2i(0, tile_px - 1, tile_px, 1), Vector2i(ox, oy + tile_px - 1 + p))
		atlas.blit_rect(tile_img, Rect2i(0, 0, 1, tile_px), Vector2i(ox - p, oy))
		atlas.blit_rect(tile_img, Rect2i(tile_px - 1, 0, 1, tile_px), Vector2i(ox + tile_px - 1 + p, oy))
	var c_tl: Color = tile_img.get_pixel(0, 0)
	var c_tr: Color = tile_img.get_pixel(tile_px - 1, 0)
	var c_bl: Color = tile_img.get_pixel(0, tile_px - 1)
	var c_br: Color = tile_img.get_pixel(tile_px - 1, tile_px - 1)
	atlas.fill_rect(Rect2i(col * slot_px, row * slot_px, pad_px, pad_px), c_tl)
	atlas.fill_rect(Rect2i(ox + tile_px, row * slot_px, pad_px, pad_px), c_tr)
	atlas.fill_rect(Rect2i(col * slot_px, oy + tile_px, pad_px, pad_px), c_bl)
	atlas.fill_rect(Rect2i(ox + tile_px, oy + tile_px, pad_px, pad_px), c_br)


func _build_biome_atlas_image(tile_px: int, pad_px: int) -> Image:
	var slot_px: int = tile_px + pad_px * 2
	var cols: int = 4
	var rows: int = TERRAIN_BIOME_IDS.size()
	var atlas: Image = Image.create(cols * slot_px, rows * slot_px, false, Image.FORMAT_RGBA8)
	atlas.fill(Color(0, 0, 0, 1))
	var suffixes: Array[String] = ["a", "b", "c", "d"]

	for row: int in range(rows):
		var bid: String = TERRAIN_BIOME_IDS[row]
		var pal: Dictionary = BIOME_PALETTE.get(bid, BIOME_PALETTE["plains_forest"]) as Dictionary
		var col_a: Color = pal["a"] as Color
		var col_b: Color = pal["b"] as Color
		var acc: Color = pal["accent"] as Color
		var loaded_imgs: Array[Image] = [null, null, null, null]
		for v: int in range(cols):
			var asset_path: String = "res://assets/tiles/biome_%s_%s.png" % [bid, suffixes[v]]
			var tile_img: Image = _load_tile_image(asset_path, 1.0, tile_px)
			if tile_img != null:
				loaded_imgs[v] = tile_img
		for v: int in range(cols):
			var tile_img: Image = loaded_imgs[v]
			if tile_img == null:
				# Legacy biome fallback: c -> a, d -> b, or opposite primary variant
				var fallback_idx: int = v % 2
				tile_img = loaded_imgs[fallback_idx]
				if tile_img == null:
					tile_img = loaded_imgs[1 - fallback_idx]
			if tile_img == null:
				var base_col: Color = col_a if ((v & 1) == 0) else col_b
				tile_img = Image.create(tile_px, tile_px, false, Image.FORMAT_RGBA8)
				tile_img.fill(base_col)
				var grain: Color = base_col.lerp(acc, 0.25)
				for py: int in range(0, tile_px, 8):
					for px: int in range(0, tile_px, 8):
						if ((px + py + v * 8) % 16) == 0:
							tile_img.fill_rect(Rect2i(px + 2, py + 3, 2, 2), grain)
			_blit_padded_atlas_cell(atlas, v, row, tile_img, tile_px, pad_px)

	return atlas


func _build_deposit_atlas_image(tile_px: int, pad_px: int) -> Image:
	var slot_px: int = tile_px + pad_px * 2
	var atlas: Image = Image.create(
		TERRAIN_DEPOSIT_ATLAS_COLS * slot_px,
		TERRAIN_DEPOSIT_ATLAS_ROWS * slot_px,
		false,
		Image.FORMAT_RGBA8
	)
	atlas.fill(Color(0, 0, 0, 0))

	var stamps: Dictionary = _build_deposit_stamps(tile_px)
	for i: int in range(TERRAIN_DEPOSIT_IDS.size()):
		var res_id: String = TERRAIN_DEPOSIT_IDS[i]
		if not stamps.has(res_id):
			continue
		var col: int = i % TERRAIN_DEPOSIT_ATLAS_COLS
		var row: int = i / TERRAIN_DEPOSIT_ATLAS_COLS
		_blit_padded_atlas_cell(atlas, col, row, stamps[res_id] as Image, tile_px, pad_px)

	return atlas


func _load_tile_image(path: String, alpha_scale: float = 1.0, target_px: int = TILE_PX) -> Image:
	var tex: Texture2D = _load_optional_texture(path)
	if tex == null:
		return null
	var src: Image = tex.get_image()
	if src == null or src.is_empty():
		return null
	var out: Image = src.duplicate() as Image
	if out == null or out.is_empty():
		return null
	if out.is_compressed():
		if out.decompress() != OK:
			return null
	if out.has_mipmaps():
		out.clear_mipmaps()
	if out.get_format() != Image.FORMAT_RGBA8:
		out.convert(Image.FORMAT_RGBA8)
	if out.get_size() != Vector2i(target_px, target_px):
		out.resize(target_px, target_px, Image.INTERPOLATE_NEAREST)
	if alpha_scale < 0.999:
		for py: int in range(target_px):
			for px: int in range(target_px):
				var c: Color = out.get_pixel(px, py)
				if c.a > 0.0:
					c.a *= alpha_scale
					out.set_pixel(px, py, c)
	return out


func _draw_terrain_waves_and_lava_fx(canvas: CanvasItem) -> void:
	# Water ripples, shoreline foam & flowing lava veins now run on GPU in terrain_splat.gdshader.
	# This Z=02 pass draws only culled crisp terrain props (0 chunk VRAM, full HD resolution).
	if world == null or _terrain_props_by_chunk.is_empty():
		return
	var cull: Rect2 = _get_cull_rect()
	var prop_tint := Color(1.0, 1.0, 1.0, 0.85)
	var prop_shadow_off := Vector2(2.5, 4.0)
	var visible_props: Array[Dictionary] = []
	var min_tx: int = maxi(0, int(floor(cull.position.x / TILE_SIZE)))
	var min_ty: int = maxi(0, int(floor(cull.position.y / TILE_SIZE)))
	var max_tx: int = int(floor(cull.end.x / TILE_SIZE))
	var max_ty: int = int(floor(cull.end.y / TILE_SIZE))
	if world.grid != null:
		max_tx = mini(world.grid.width - 1, max_tx)
		max_ty = mini(world.grid.height - 1, max_ty)
	var min_cx: int = min_tx / PROP_CHUNK_TILES
	var min_cy: int = min_ty / PROP_CHUNK_TILES
	var max_cx: int = max_tx / PROP_CHUNK_TILES
	var max_cy: int = max_ty / PROP_CHUNK_TILES
	for cy: int in range(min_cy, max_cy + 1):
		for cx: int in range(min_cx, max_cx + 1):
			var chunk_key := Vector2i(cx, cy)
			if not _terrain_props_by_chunk.has(chunk_key):
				continue
			var bucket: Array = _terrain_props_by_chunk[chunk_key] as Array
			for p_var: Variant in bucket:
				var p_item: Dictionary = p_var as Dictionary
				var tile: Vector2i = p_item["tile"] as Vector2i
				if world.grid != null and world.grid.is_rock_wall_tile(tile):
					continue
				var rect := Rect2(Vector2(tile) * TILE_SIZE, Vector2(TILE_SIZE, TILE_SIZE))
				if not rect.intersects(cull):
					continue
				if not _is_tile_explored_or_visible(tile):
					continue
				var p_tex: Texture2D = _load_optional_texture(str(p_item["path"]))
				if p_tex != null:
					visible_props.append({ "rect": rect, "tex": p_tex, "flip_x": bool(p_item.get("flip_x", false)) })
	for vp: Dictionary in visible_props:
		var s_rect: Rect2 = vp["rect"] as Rect2
		var p_tex: Texture2D = vp["tex"] as Texture2D
		if bool(vp["flip_x"]):
			canvas.draw_set_transform(s_rect.get_center() + prop_shadow_off, 0.0, Vector2(-1.0, 1.0))
			canvas.draw_texture_rect(p_tex, Rect2(-s_rect.size * 0.5, s_rect.size), false, COL_PROP_SHADOW)
			canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			canvas.draw_texture_rect(p_tex, Rect2(s_rect.position + prop_shadow_off, s_rect.size), false, COL_PROP_SHADOW)
	for vp: Dictionary in visible_props:
		var p_rect: Rect2 = vp["rect"] as Rect2
		var p_tex: Texture2D = vp["tex"] as Texture2D
		if bool(vp["flip_x"]):
			canvas.draw_set_transform(p_rect.get_center(), 0.0, Vector2(-1.0, 1.0))
			canvas.draw_texture_rect(p_tex, Rect2(-p_rect.size * 0.5, p_rect.size), false, prop_tint)
			canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			canvas.draw_texture_rect(p_tex, p_rect, false, prop_tint)


func _build_deposit_stamps(target_px: int = TILE_PX) -> Dictionary:
	var stamps: Dictionary = {}
	var s: float = float(target_px) / float(TILE_PX)

	# Water tile (prefer water_deep.png if available)
	var water_img: Image = _load_tile_image("res://assets/tiles/water_deep.png", 1.0, target_px)
	if water_img == null:
		water_img = Image.create(target_px, target_px, false, Image.FORMAT_RGBA8)
		water_img.fill(Color("#223C4D"))
		water_img.fill_rect(Rect2i(int(4 * s), int(8 * s), int(10 * s), maxi(1, int(2 * s))), Color("#3B647A"))
		water_img.fill_rect(Rect2i(int(16 * s), int(20 * s), int(10 * s), maxi(1, int(2 * s))), Color("#3B647A"))
	stamps["water"] = water_img

	# Lava tile (prefer lava_deep.png if available)
	var lava_img: Image = _load_tile_image("res://assets/tiles/lava_deep.png", 1.0, target_px)
	if lava_img == null:
		lava_img = Image.create(target_px, target_px, false, Image.FORMAT_RGBA8)
		lava_img.fill(Color("#7D3B26"))
		lava_img.fill_rect(Rect2i(int(6 * s), int(6 * s), int(12 * s), int(8 * s)), Color("#C85E54"))
		lava_img.fill_rect(Rect2i(int(14 * s), int(18 * s), int(10 * s), int(7 * s)), Color("#C85E54"))
		lava_img.fill_rect(Rect2i(int(8 * s), int(8 * s), int(5 * s), int(3 * s)), Color("#EB9C49"))
	stamps["lava"] = lava_img

	# Solid/hydrocarbon deposits (prefer deposit_<id>.png, fallback to procedural)
	for res_id: String in TERRAIN_DEPOSIT_IDS:
		if res_id == "water" or res_id == "lava":
			continue
		var dep_png: Image = _load_tile_image("res://assets/tiles/deposit_%s.png" % res_id, 1.0, target_px)
		if dep_png != null:
			stamps[res_id] = dep_png
			continue
		var col: Color = _get_resource_color(res_id)
		var dark: Color = col.darkened(0.32)
		var light: Color = col.lightened(0.25)
		var img: Image = Image.create(target_px, target_px, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))

		if res_id in ["crude_oil", "natural_gas"]:
			img.fill_rect(Rect2i(int(4 * s), int(6 * s), int(24 * s), int(20 * s)), COL_OUTLINE)
			img.fill_rect(Rect2i(int(6 * s), int(8 * s), int(20 * s), int(16 * s)), dark)
			img.fill_rect(Rect2i(int(9 * s), int(11 * s), int(14 * s), int(10 * s)), col)
			img.fill_rect(Rect2i(int(12 * s), int(13 * s), int(6 * s), int(4 * s)), light)
		elif res_id in ["wood", "plant_fiber", "resin", "seeds", "algae"]:
			img.fill_rect(Rect2i(int(6 * s), int(6 * s), int(20 * s), int(20 * s)), COL_OUTLINE)
			img.fill_rect(Rect2i(int(8 * s), int(8 * s), int(16 * s), int(16 * s)), dark)
			img.fill_rect(Rect2i(int(10 * s), int(9 * s), int(12 * s), int(12 * s)), col)
			img.fill_rect(Rect2i(int(12 * s), int(11 * s), int(5 * s), int(5 * s)), light)
		else:
			var rects: Array[Rect2i] = [
				Rect2i(int(5 * s), int(8 * s), int(10 * s), int(10 * s)),
				Rect2i(int(16 * s), int(6 * s), int(11 * s), int(11 * s)),
				Rect2i(int(10 * s), int(17 * s), int(12 * s), int(10 * s)),
			]
			for r: Rect2i in rects:
				img.fill_rect(Rect2i(r.position.x - 1, r.position.y - 1, r.size.x + 2, r.size.y + 2), COL_OUTLINE)
				img.fill_rect(r, col)
				img.fill_rect(Rect2i(r.position.x, r.position.y, maxi(2, r.size.x / 2), maxi(2, r.size.y / 2)), light)
				img.fill_rect(Rect2i(r.position.x + r.size.x / 2, r.position.y + r.size.y / 2, r.size.x / 2, r.size.y / 2), dark)
		stamps[res_id] = img

	return stamps


# ==============================================================================
# SELECTIVE DYNAMIC PointLight2D POOL (<= 12 lights)
# ==============================================================================
func _step_light_flashes(delta: float) -> void:
	var i: int = _light_flashes.size() - 1
	while i >= 0:
		var fl: Dictionary = _light_flashes[i]
		var ttl: float = float(fl["ttl"]) - delta
		if ttl <= 0.0:
			_light_flashes.remove_at(i)
		else:
			fl["ttl"] = ttl
		i -= 1


func _update_dynamic_lights() -> void:
	if _light_pool.is_empty():
		return
	if not _dynamic_lights_enabled or world == null or capture_hide_entities:
		for l: PointLight2D in _light_pool:
			l.visible = false
		return

	var cull: Rect2 = _get_cull_rect().grow(160.0)
	var cam_center: Vector2 = cull.get_center()
	var xray_scale: float = 0.25 if get_effective_view_mode() == ViewMode.PIPE_XRAY else 1.0
	var used: int = 0

	# 1. C1 Core (muted Nordic copper/slate pulse)
	var core_center: Vector2 = (Vector2(world.core_origin) + Vector2(world.core_size) * 0.5) * TILE_SIZE
	if cull.has_point(core_center) and used < MAX_DYNAMIC_LIGHTS:
		var core_e: float = (0.22 + 0.04 * sin(_anim_time * 2.0)) * xray_scale
		_assign_pool_light(used, core_center, COL_COPPER_WIRE, 168.0, core_e)
		used += 1

	# 2. D8 Reactors (warm copper-amber, coral pulsing on OVERHEAT)
	for ent_var: Variant in world.entities.values():
		if used >= MAX_DYNAMIC_LIGHTS:
			break
		var ent: Dictionary = ent_var as Dictionary
		if str(ent.get("building_id", "")) != "D8":
			continue
		var c: Vector2 = _entity_world_rect(ent).get_center()
		if not cull.has_point(c) or not _is_entity_revealed(ent):
			continue
		var eid: int = int(ent.get("entity_id", -1))
		var is_hot: bool = float(ent.get("overheat_timer", 0.0)) > 0.0 or world.get_building_warnings(eid).has("OVERHEAT")
		var col: Color = COL_ERR if is_hot else COL_POWER
		var eng: float = ((0.36 + 0.12 * absf(sin(_anim_time * 8.0))) if is_hot else 0.26) * xray_scale
		_assign_pool_light(used, c, col, 148.0, eng)
		used += 1

	# 3. Active turret / blast flashes
	var fi: int = _light_flashes.size() - 1
	while fi >= 0 and used < MAX_DYNAMIC_LIGHTS:
		var fl: Dictionary = _light_flashes[fi]
		var fpos: Vector2 = fl["pos"] as Vector2
		if cull.has_point(fpos):
			var ratio: float = clampf(float(fl["ttl"]) / maxf(0.001, float(fl["max_ttl"])), 0.0, 1.0)
			_assign_pool_light(used, fpos, fl["color"] as Color, float(fl["radius_px"]), float(fl["energy"]) * ratio * xray_scale)
			used += 1
		fi -= 1

	# 4. Nearest visible lava clusters (up to 3 lights)
	var lava_budget: int = mini(3, MAX_DYNAMIC_LIGHTS - used)
	if lava_budget > 0 and not _terrain_lava_clusters.is_empty():
		var candidates: Array[Dictionary] = []
		for lp: Vector2 in _terrain_lava_clusters:
			if not cull.has_point(lp):
				continue
			var ltile := Vector2i(int(floor(lp.x / TILE_SIZE)), int(floor(lp.y / TILE_SIZE)))
			if not _is_tile_explored_or_visible(ltile):
				continue
			candidates.append({ "pos": lp, "dist2": lp.distance_squared_to(cam_center) })
		candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["dist2"]) < float(b["dist2"]))
		for li: int in range(mini(lava_budget, candidates.size())):
			var lp: Vector2 = candidates[li]["pos"] as Vector2
			var le: float = (0.18 + 0.04 * sin(_anim_time * 2.4 + float(li) * 1.7)) * xray_scale
			_assign_pool_light(used, lp, COL_WARN, 144.0, le)
			used += 1

	# 5. Remaining slots: active power generators (D1, D5, D6, D7)
	if used < MAX_DYNAMIC_LIGHTS:
		for ent_var: Variant in world.entities.values():
			if used >= MAX_DYNAMIC_LIGHTS:
				break
			var ent: Dictionary = ent_var as Dictionary
			var bid: String = str(ent.get("building_id", ""))
			if not (bid in ACTIVE_POWER_LIGHT_IDS):
				continue
			if not bool(ent.get("is_crafting", ent.get("active", false))):
				continue
			var c: Vector2 = _entity_world_rect(ent).get_center()
			if not cull.has_point(c) or not _is_entity_revealed(ent):
				continue
			_assign_pool_light(used, c, COL_WARN, 96.0, 0.14 * xray_scale)
			used += 1

	for i: int in range(used, MAX_DYNAMIC_LIGHTS):
		_light_pool[i].visible = false


func _assign_pool_light(slot: int, world_pos: Vector2, col: Color, radius_px: float, energy: float) -> void:
	var pl: PointLight2D = _light_pool[slot]
	pl.position = world_pos
	pl.color = col
	pl.texture_scale = maxf(0.1, (radius_px * 2.0) / 128.0)
	pl.energy = energy
	pl.visible = energy > 0.005


# ==============================================================================
# FOG OF WAR UPDATE (Z=65)
# ==============================================================================
func _update_fog_texture() -> void:
	if world == null or world.grid == null:
		return
	var gw: int = world.grid.width
	var gh: int = world.grid.height
	var fog_bytes: PackedByteArray = world.get_fog_grid()
	if fog_bytes.size() != gw * gh or gw <= 0 or gh <= 0:
		return

	if _fog_size != Vector2i(gw, gh) or _fog_image == null:
		_fog_size = Vector2i(gw, gh)
		_fog_image = Image.create_from_data(gw, gh, false, Image.FORMAT_L8, fog_bytes)
		_fog_tex = ImageTexture.create_from_image(_fog_image)
		_fog_sprite.texture = _fog_tex
		_fog_shader_mat.set_shader_parameter("map_size_tiles", Vector2(float(gw), float(gh)))
		_last_fog_bytes = fog_bytes.duplicate()
		_fog_dirty = false
	elif _fog_dirty or fog_bytes != _last_fog_bytes:
		_fog_image.set_data(gw, gh, false, Image.FORMAT_L8, fog_bytes)
		_fog_tex.update(_fog_image)
		_last_fog_bytes = fog_bytes.duplicate()
		_fog_dirty = false


# ==============================================================================
# VISIBILITY CULLING HELPERS
# ==============================================================================
func _get_cull_rect() -> Rect2:
	if camera != null:
		return camera.get_visible_world_rect(96.0)
	var vp: Vector2 = get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(1920.0, 1080.0)
	return Rect2(Vector2(-128.0, -128.0), vp + Vector2(256.0, 256.0))


func _entity_world_rect(ent: Dictionary) -> Rect2:
	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var size: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
	return Rect2(Vector2(origin) * TILE_SIZE, Vector2(size) * TILE_SIZE)


func _is_entity_revealed(ent: Dictionary) -> bool:
	if world == null or world.fog == null:
		return true
	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var size: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
	for dy: int in range(size.y):
		for dx: int in range(size.x):
			if world.fog.get_state(Vector2i(origin.x + dx, origin.y + dy)) != FogOfWar.UNEXPLORED:
				return true
	return false


func _is_entity_visible(ent: Dictionary) -> bool:
	if world == null or world.fog == null:
		return true
	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var size: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
	for dy: int in range(size.y):
		for dx: int in range(size.x):
			if world.fog.get_state(Vector2i(origin.x + dx, origin.y + dy)) == FogOfWar.VISIBLE:
				return true
	return false


func _is_tile_visible(tile: Vector2i) -> bool:
	if world == null or world.fog == null:
		return true
	return world.fog.get_state(tile) == FogOfWar.VISIBLE


func _is_tile_explored_or_visible(tile: Vector2i) -> bool:
	if world == null or world.fog == null:
		return true
	return world.fog.get_state(tile) != FogOfWar.UNEXPLORED


# ==============================================================================
# LAYER 0 RENDERING (Z=10 Exposed & Z=32 Ghosted/X-Ray)
# ==============================================================================
func _draw_layer0_exposed(canvas: CanvasItem) -> void:
	if world == null or capture_hide_entities:
		return
	var cull: Rect2 = _get_cull_rect()
	var eff: int = get_effective_view_mode()
	for ent_var: Variant in world.entities.values():
		var ent: Dictionary = ent_var as Dictionary
		if int(ent.get("layer", 1)) != SimWorld.Layer.LAYER_FLUID:
			continue
		var rect: Rect2 = _entity_world_rect(ent)
		if not rect.intersects(cull) or not _is_entity_revealed(ent):
			continue
		_draw_pipe_entity(canvas, ent, rect, 1.0, eff == ViewMode.PIPE_XRAY)


func _draw_layer0_under_or_xray(canvas: CanvasItem) -> void:
	if world == null or capture_hide_entities:
		return
	var eff: int = get_effective_view_mode()
	var cull: Rect2 = _get_cull_rect()
	for ent_var: Variant in world.entities.values():
		var ent: Dictionary = ent_var as Dictionary
		if int(ent.get("layer", 1)) != SimWorld.Layer.LAYER_FLUID:
			continue
		var rect: Rect2 = _entity_world_rect(ent)
		if not rect.intersects(cull) or not _is_entity_revealed(ent):
			continue
		var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
		var has_ground_above: bool = world.grid.get_entity_at(origin, SimWorld.Layer.LAYER_GROUND) != -1
		if eff == ViewMode.PIPE_XRAY:
			# Full 100% X-Ray over dimmed Layer 1 with flow arrows + fluid color
			_draw_pipe_entity(canvas, ent, rect, 1.0, true)
		elif has_ground_above:
			# Under Layer 1 in DEFAULT: ~34% pipe body + 100% copper-rimmed sight-glass
			var alpha: float = 0.20 if eff == ViewMode.POWER_GRID else 0.34
			_draw_pipe_entity(canvas, ent, rect, alpha, false, false, eff == ViewMode.DEFAULT)


func _draw_pipe_entity(
	canvas: CanvasItem,
	ent: Dictionary,
	rect: Rect2,
	alpha: float,
	show_arrows: bool,
	ghost_desaturated: bool = false,
	draw_sight_glass: bool = false
) -> void:
	var bid: String = str(ent.get("building_id", "V8a"))
	var dir: int = posmod(int(ent.get("dir", 0)), 4)
	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var fluid_id: String = str(ent.get("fluid_id", ent.get("filter_resource_id", "")))
	var fluid_amount: float = float(ent.get("fluid_amount", 0.0))
	var snap_entry: Dictionary = {}
	if _frame_fluid_snap.has(origin):
		snap_entry = _frame_fluid_snap[origin] as Dictionary
		if fluid_id.is_empty():
			fluid_id = str(snap_entry.get("fluid_id", ""))
		fluid_amount = maxf(fluid_amount, float(snap_entry.get("amount", 0.0)))
		if int(snap_entry.get("flow_dir", -1)) >= 0:
			dir = posmod(int(snap_entry.get("flow_dir", dir)), 4)
	var has_fluid: bool = (not fluid_id.is_empty()) and (fluid_amount > 0.001 or not snap_entry.is_empty())
	var fluid_col: Color = _get_resource_color(fluid_id) if not fluid_id.is_empty() else COL_FLUID
	if ghost_desaturated:
		fluid_col = fluid_col.lerp(Color("#94A3B8"), 0.55)

	var is_shaped_pipe: bool = bid in ["V8a", "V8b", "V13", "V9"]
	var pipe_topo: Dictionary = {}
	var pipe_shape: String = "straight"
	var conflict_mask: int = 0
	if is_shaped_pipe:
		pipe_topo = TopologyResolver.resolve_pipe_shape(world, origin, bid, dir, fluid_id)
		pipe_shape = str(pipe_topo.get("shape", "straight"))
		conflict_mask = int(pipe_topo.get("conflict_mask", 0))

	var center: Vector2 = rect.get_center()
	var dir_vec: Vector2 = _dir_to_vec(dir)
	var pipe_half: float = 7.0
	var is_horiz: bool = (dir == 0 or dir == 2)
	var body_rect: Rect2 = Rect2(rect.position.x, center.y - pipe_half - 1, TILE_SIZE, pipe_half * 2.0 + 2) if is_horiz else Rect2(center.x - pipe_half - 1, rect.position.y, pipe_half * 2.0 + 2, TILE_SIZE)

	var tex: Texture2D = null
	if is_shaped_pipe and pipe_shape != "straight":
		tex = _load_optional_texture("res://assets/sprites/buildings/%s_%s.png" % [bid, pipe_shape])
	if tex == null:
		tex = _get_building_texture(bid, has_fluid)

	if tex != null:
		var tint: Color = Color(0.70, 0.76, 0.82, alpha) if ghost_desaturated else Color(1.0, 1.0, 1.0, alpha)
		if bid in DIRECTIONAL_SPRITE_BUILDINGS:
			var rot: float = float(dir) * PI * 0.5
			var rot_rect := Rect2(-rect.size * 0.5, rect.size)
			canvas.draw_set_transform(center, rot, Vector2.ONE)
			canvas.draw_texture_rect(tex, rot_rect, false, tint)
			canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			canvas.draw_texture_rect(tex, rect, false, tint)

		# Overlay liquid stream color / pulses cleanly along connected sides
		if bid == "V4" or bid == "T8":
			if snap_entry.has("lanes"):
				for lane_var: Variant in (snap_entry["lanes"] as Array):
					var lane: Dictionary = lane_var as Dictionary
					var l_fid: String = str(lane.get("fluid_id", ""))
					if l_fid.is_empty():
						continue
					var l_col: Color = _get_resource_color(l_fid)
					if ghost_desaturated:
						l_col = l_col.lerp(Color("#94A3B8"), 0.55)
					var l_dir: int = posmod(int(lane.get("flow_dir", 0)), 4)
					var l_horiz: bool = (l_dir == 0 or l_dir == 2)
					var l_rect: Rect2 = Rect2(rect.position.x + 1.0, center.y - 3.0, TILE_SIZE - 2.0, 6.0) if l_horiz else Rect2(center.x - 3.0, rect.position.y + 1.0, 6.0, TILE_SIZE - 2.0)
					canvas.draw_rect(l_rect, Color(l_col, alpha * 0.75))
					if show_arrows:
						var l_vec: Vector2 = _dir_to_vec(l_dir)
						var l_pulse: float = fposmod(_anim_time * 1.8, 1.0)
						_draw_chevron_arrow(canvas, center + l_vec * ((l_pulse - 0.5) * 10.0), l_vec, 4.0, Color(Color("#FFFFFF"), alpha))
			elif not fluid_id.is_empty():
				canvas.draw_rect(Rect2(center - Vector2(5.0, 5.0), Vector2(10.0, 10.0)), Color(fluid_col, alpha * 0.75))
		else:
			if not fluid_id.is_empty():
				var stream_alpha: float = 0.45 if bid == "V8a" else (0.68 if bid == "V9" else 0.78)
				var pulse_col: Color = (COL_WATER_PIPE_PULSE if fluid_id == "water" else fluid_col.lightened(0.22))
				if ghost_desaturated:
					pulse_col = pulse_col.lerp(Color("#94A3B8"), 0.45)
				_draw_pipe_fluid_core(canvas, center, rect, dir, pipe_topo, Color(fluid_col, alpha * stream_alpha), Color(pulse_col, alpha * 0.88), 2.6 if bid in ["V9", "V13"] else 1.8)

		if bid == "V6":
			_draw_v6_bridge_beam(canvas, int(ent.get("entity_id", -1)), ent, rect, true)
		if conflict_mask != 0:
			_draw_pipe_conflict_caps(canvas, rect, conflict_mask, alpha)

		if show_arrows:
			var pulse: float = fposmod(_anim_time * 1.8, 1.0)
			var arrow_pos: Vector2 = center + dir_vec * ((pulse - 0.5) * 10.0)
			_draw_chevron_arrow(canvas, arrow_pos, dir_vec, 4.5, Color(Color("#E8EEF2"), alpha * 0.92))
			canvas.draw_rect(body_rect, Color(COL_FLUID, 0.65), false, 1.0)
		if draw_sight_glass:
			_draw_pipe_sight_glass(canvas, center, fluid_id, fluid_col)
		return

	# Procedural fallback when sprite is unavailable
	if not ghost_desaturated:
		canvas.draw_rect(body_rect, Color(COL_OUTLINE, alpha))

	var inner_rect: Rect2 = body_rect.grow(-1.0)
	if bid == "V8a":
		var col_c: Color = Color("#C87654") if not ghost_desaturated else Color("#82919E")
		canvas.draw_rect(inner_rect, Color(col_c, alpha))
		canvas.draw_rect(Rect2(center - Vector2(3, 3), Vector2(6, 6)), Color(Color("#4E5B69"), alpha))
	elif bid == "V8b":
		var glass_col := Color("#4A8CAD")
		canvas.draw_rect(inner_rect, Color(glass_col, alpha * (0.45 if ghost_desaturated else 0.64)))
		var core_rect: Rect2 = inner_rect.grow(-3.0)
		if not fluid_id.is_empty() or show_arrows:
			canvas.draw_rect(core_rect, Color(fluid_col, alpha * 0.84))
		canvas.draw_line(inner_rect.position + Vector2(2, 2), inner_rect.position + Vector2(inner_rect.size.x - 2, 2), Color(0.91, 0.93, 0.95, alpha * 0.52), 1.0)
	elif bid == "V13":
		canvas.draw_rect(inner_rect, Color(Color("#27303A"), alpha))
		canvas.draw_rect(inner_rect.grow(-4.0), Color(fluid_col, alpha * 0.95))
		canvas.draw_rect(Rect2(center - Vector2(5, 5), Vector2(10, 10)), Color(Color("#C8D4DC"), alpha * 0.85))
	elif bid == "V9":
		canvas.draw_rect(inner_rect, Color(Color("#4E5B69"), alpha))
		canvas.draw_rect(Rect2(center - Vector2(6, 6), Vector2(12, 12)), Color(Color("#C87654"), alpha))
		_draw_chevron_arrow(canvas, center, dir_vec, 5.0, Color(fluid_col, alpha))
	else:
		canvas.draw_rect(inner_rect, Color(fluid_col.darkened(0.25), alpha))

	if bid == "V6":
		_draw_v6_bridge_beam(canvas, int(ent.get("entity_id", -1)), ent, rect, true)
	if conflict_mask != 0:
		_draw_pipe_conflict_caps(canvas, rect, conflict_mask, alpha)

	if show_arrows:
		var pulse: float = fposmod(_anim_time * 1.8, 1.0)
		var arrow_pos: Vector2 = center + dir_vec * ((pulse - 0.5) * 10.0)
		_draw_chevron_arrow(canvas, arrow_pos, dir_vec, 4.5, Color(Color("#E8EEF2"), alpha))
		canvas.draw_rect(body_rect, Color(COL_FLUID, 0.75), false, 1.0)
	if draw_sight_glass:
		_draw_pipe_sight_glass(canvas, center, fluid_id, fluid_col)


func _draw_pipe_sight_glass(canvas: CanvasItem, center: Vector2, fluid_id: String, fluid_col: Color) -> void:
	# 100% alpha copper-rimmed circular sight-glass displaying active fluid color
	canvas.draw_circle(center, 5.4, COL_OUTLINE)
	canvas.draw_circle(center, 4.6, COL_COPPER_WIRE)
	canvas.draw_arc(center, 4.2, PI * 0.85, PI * 1.85, 8, COL_COPPER_WIRE_HI, 1.0)
	canvas.draw_circle(center, 3.2, Color("#121820"))
	var active_col: Color = fluid_col if not fluid_id.is_empty() else Color("#27303A")
	canvas.draw_circle(center, 2.5, Color(active_col.r, active_col.g, active_col.b, 1.0))
	canvas.draw_circle(center + Vector2(-0.9, -0.9), 0.9, Color(0.91, 0.93, 0.95, 0.70))


func _draw_pipe_fluid_core(
	canvas: CanvasItem,
	center: Vector2,
	rect: Rect2,
	dir: int,
	pipe_topo: Dictionary,
	core_col: Color,
	pulse_col: Color,
	flow_speed: float
) -> void:
	var has_back: bool = bool(pipe_topo.get("has_back", true))
	var has_left: bool = bool(pipe_topo.get("has_left", false))
	var has_right: bool = bool(pipe_topo.get("has_right", false))
	var half_span: float = rect.size.x * 0.5
	var arm_dirs: Array[int] = [dir]
	if has_back or (not has_left and not has_right):
		arm_dirs.append(SimPorts.opposite_dir(dir))
	if has_left:
		arm_dirs.append(SimPorts.left_dir(dir))
	if has_right:
		arm_dirs.append(SimPorts.right_dir(dir))

	for ad: int in arm_dirs:
		var av: Vector2 = _dir_to_vec(ad)
		canvas.draw_line(center, center + av * half_span, core_col, 6.0)
	canvas.draw_rect(Rect2(center - Vector2(3.0, 3.0), Vector2(6.0, 6.0)), core_col)

	var pulse_t: float = fposmod(_anim_time * flow_speed, 1.0)
	var fwd_v: Vector2 = _dir_to_vec(dir)
	for k: int in range(2):
		var offset_t: float = fposmod(pulse_t + float(k) * 0.5, 1.0) - 0.5
		var p_pos: Vector2 = center + fwd_v * (offset_t * 20.0)
		canvas.draw_circle(p_pos, 2.0, pulse_col)


func _draw_pipe_conflict_caps(canvas: CanvasItem, rect: Rect2, conflict_mask: int, alpha: float) -> void:
	var cap_col := Color(COL_PIPE_CONFLICT.r, COL_PIPE_CONFLICT.g, COL_PIPE_CONFLICT.b, maxf(0.75, alpha))
	var trim_col := Color(COL_OUTLINE.r, COL_OUTLINE.g, COL_OUTLINE.b, maxf(0.75, alpha))
	if (conflict_mask & TopologyResolver.MASK_NORTH) != 0:
		var r := Rect2(rect.position.x + 5.0, rect.position.y, rect.size.x - 10.0, 4.0)
		canvas.draw_rect(r.grow(1.0), trim_col)
		canvas.draw_rect(r, cap_col)
	if (conflict_mask & TopologyResolver.MASK_SOUTH) != 0:
		var r := Rect2(rect.position.x + 5.0, rect.end.y - 4.0, rect.size.x - 10.0, 4.0)
		canvas.draw_rect(r.grow(1.0), trim_col)
		canvas.draw_rect(r, cap_col)
	if (conflict_mask & TopologyResolver.MASK_WEST) != 0:
		var r := Rect2(rect.position.x, rect.position.y + 5.0, 4.0, rect.size.y - 10.0)
		canvas.draw_rect(r.grow(1.0), trim_col)
		canvas.draw_rect(r, cap_col)
	if (conflict_mask & TopologyResolver.MASK_EAST) != 0:
		var r := Rect2(rect.end.x - 4.0, rect.position.y + 5.0, 4.0, rect.size.y - 10.0)
		canvas.draw_rect(r.grow(1.0), trim_col)
		canvas.draw_rect(r, cap_col)


# ==============================================================================
# LAYER 1 SHADOWS & GROUND BUILDINGS (Z=20, Z=30)
# ==============================================================================
func _draw_l1_shadows(canvas: CanvasItem) -> void:
	if world == null or capture_hide_entities:
		return
	var cull: Rect2 = _get_cull_rect()
	var ground_ents: Array[Dictionary] = []
	for ent_var: Variant in world.entities.values():
		var ent: Dictionary = ent_var as Dictionary
		if int(ent.get("layer", 1)) != SimWorld.Layer.LAYER_GROUND:
			continue
		var rect: Rect2 = _entity_world_rect(ent)
		if not rect.intersects(cull) or not _is_entity_revealed(ent):
			continue
		ground_ents.append({ "ent": ent, "rect": rect })

	# Pass 1 & 2: Dual-pass exact sprite-silhouette drop shadows (umbra + penumbra)
	for item: Dictionary in ground_ents:
		var ent: Dictionary = item["ent"] as Dictionary
		var rect: Rect2 = item["rect"] as Rect2
		var bid: String = str(ent.get("building_id", ""))
		if bid in ["V1", "V3", "V12", "T4a", "T4b", "V15"]:
			continue
		var is_active: bool = bool(ent.get("is_crafting", ent.get("active", false)))
		var tex: Texture2D = _get_building_texture(bid, is_active)
		if tex == null:
			canvas.draw_rect(Rect2(rect.position + Vector2(1.0, 2.0), rect.size), COL_L1_SHADOW)
			continue
		var sz: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
		var tile_span: float = maxf(float(sz.x), float(sz.y))
		var off_scale: float = clampf(tile_span * 0.45 + 0.55, 1.0, 2.0)
		var umbra_off := Vector2(3.0, 5.0) * off_scale
		var penumbra_off: Vector2 = umbra_off * 1.7
		var dir: int = posmod(int(ent.get("dir", 0)), 4)
		var body_rot: float = (float(dir) * PI * 0.5) if (bid in DIRECTIONAL_SPRITE_BUILDINGS) else 0.0
		var top_tex: Texture2D = _load_optional_texture("res://assets/sprites/buildings/%s_top.png" % bid)
		var top_rot: float = _get_building_top_rotation(bid, is_active) if top_tex != null else 0.0
		var center_px: Vector2 = rect.get_center()
		var local_rect := Rect2(-rect.size * 0.5, rect.size)

		# Pass B (penumbra, outer soft silhouette)
		_draw_silhouette_shadow(canvas, tex, top_tex, center_px + penumbra_off, local_rect, body_rot, top_rot, COL_L1_SHADOW_PENUMBRA)
		# Pass AO (tight grounded contact occlusion)
		_draw_silhouette_shadow(canvas, tex, top_tex, center_px + Vector2(0.0, 1.5), local_rect, body_rot, top_rot, Color(0.055, 0.075, 0.095, 0.44))
		# Pass A (umbra, crisp grounded silhouette)
		_draw_silhouette_shadow(canvas, tex, top_tex, center_px + umbra_off, local_rect, body_rot, top_rot, COL_L1_SHADOW)

	# Ground unit & visible ground enemy shadows
	if world.combat_system != null:
		var shadow_off := Vector2(1.5, 2.5)
		for u_var: Variant in _get_combat_array(world.combat_system, "get_units_snapshot", "units"):
			var u: Dictionary = u_var as Dictionary
			if bool(u.get("is_air", false)):
				continue
			var pos: Vector2 = u.get("position", Vector2.ZERO) as Vector2
			if not cull.has_point(pos):
				continue
			var tile := Vector2i(int(floor(pos.x / TILE_SIZE)), int(floor(pos.y / TILE_SIZE)))
			if not _is_tile_explored_or_visible(tile):
				continue
			canvas.draw_circle(pos + shadow_off, float(u.get("size_px", 20.0)) * 0.44, COL_L1_SHADOW)
		for e_var: Variant in _get_combat_array(world.combat_system, "get_enemies_snapshot", "enemies"):
			var e: Dictionary = e_var as Dictionary
			if bool(e.get("is_air", false)):
				continue
			var pos: Vector2 = e.get("position", Vector2.ZERO) as Vector2
			if not cull.has_point(pos):
				continue
			var tile := Vector2i(int(floor(pos.x / TILE_SIZE)), int(floor(pos.y / TILE_SIZE)))
			if not _is_tile_visible(tile):
				continue
			canvas.draw_circle(pos + shadow_off, float(e.get("size_px", 18.0)) * 0.44, COL_L1_SHADOW)


func _draw_silhouette_shadow(
	canvas: CanvasItem,
	tex: Texture2D,
	top_tex: Texture2D,
	shadow_center: Vector2,
	local_rect: Rect2,
	body_rot: float,
	top_rot: float,
	col: Color
) -> void:
	if body_rot != 0.0:
		canvas.draw_set_transform(shadow_center, body_rot, Vector2.ONE)
		canvas.draw_texture_rect(tex, local_rect, false, col)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		canvas.draw_texture_rect(tex, Rect2(shadow_center + local_rect.position, local_rect.size), false, col)
	if top_tex != null:
		canvas.draw_set_transform(shadow_center, top_rot, Vector2.ONE)
		canvas.draw_texture_rect(top_tex, local_rect, false, col)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _get_building_top_rotation(bid: String, is_active: bool) -> float:
	if bid.begins_with("K"):
		return _anim_time * (4.2 if is_active else 0.7)
	elif bid == "C1":
		return _anim_time * 0.45
	elif bid == "T5":
		return _anim_time * 1.8
	elif bid in ["D1", "D6", "D8"]:
		return _anim_time * (3.2 if is_active else 0.0)
	return _anim_time * (2.5 if is_active else 0.35)


func _draw_layer1_decals(canvas: CanvasItem) -> void:
	if world == null:
		return
	var cull: Rect2 = _get_cull_rect()

	# Gravel roads & V15 pontoon deck tiles on terrain (unshaded Z=29, under belts/buildings)
	if world.grid != null and world.grid.width > 0 and world.grid.height > 0:
		var min_tx: int = clampi(int(floor(cull.position.x / TILE_SIZE)), 0, world.grid.width - 1)
		var max_tx: int = clampi(int(floor(cull.end.x / TILE_SIZE)), 0, world.grid.width - 1)
		var min_ty: int = clampi(int(floor(cull.position.y / TILE_SIZE)), 0, world.grid.height - 1)
		var max_ty: int = clampi(int(floor(cull.end.y / TILE_SIZE)), 0, world.grid.height - 1)
		var has_gravel: bool = world.grid.gravel_roads.size() == world.grid.width * world.grid.height
		var g_atlas: Texture2D = _load_optional_texture("res://assets/tiles/gravel_road_atlas.png") if has_gravel else null
		var g_tex: Texture2D = _load_optional_texture("res://assets/tiles/gravel_road.png") if (has_gravel and g_atlas == null) else null
		var has_pontoon_fn: bool = world.grid.has_method("is_pontoon_tile")
		for ty: int in range(min_ty, max_ty + 1):
			for tx: int in range(min_tx, max_tx + 1):
				var gt := Vector2i(tx, ty)
				if not _is_tile_explored_or_visible(gt):
					continue
				var gr := Rect2(Vector2(gt) * TILE_SIZE, Vector2(TILE_SIZE, TILE_SIZE))
				if has_gravel and world.grid.is_gravel_road(gt):
					if g_atlas != null:
						var g_mask: int = TopologyResolver.resolve_gravel_mask(world, gt)
						_draw_4x4_atlas_cell(canvas, g_atlas, g_mask, gr, Color.WHITE)
					elif g_tex != null:
						canvas.draw_texture_rect(g_tex, gr, false)
					else:
						canvas.draw_rect(gr.grow(-4.0), Color("#5D6E7C", 0.72))
				if has_pontoon_fn and bool(world.grid.call("is_pontoon_tile", gt)):
					_draw_pontoon_tile(canvas, gr)

	if capture_hide_entities:
		return

	# Underpass belt items (must render beneath V4/V5/T8 on Z=30/Z=31)
	for item_var: Variant in _frame_belt_items:
		var item: Dictionary = item_var as Dictionary
		if not bool(item.get("is_underpass", false)):
			continue
		var wpos: Vector2 = item.get("world_pos", Vector2.ZERO) as Vector2
		if not cull.has_point(wpos):
			continue
		var tile := Vector2i(int(floor(wpos.x / TILE_SIZE)), int(floor(wpos.y / TILE_SIZE)))
		if not _is_tile_explored_or_visible(tile):
			continue
		_draw_belt_item(canvas, wpos, str(item.get("resource_id", "stone")), false)

	# Belts (V1/V3/V12) including 8-frame strip treads stay on unshaded Z=29 (zero strip UV bleed).
	for ent_var: Variant in world.entities.values():
		var ent: Dictionary = ent_var as Dictionary
		if int(ent.get("layer", 1)) != SimWorld.Layer.LAYER_GROUND:
			continue
		var bid: String = str(ent.get("building_id", ""))
		if not (bid in ["V1", "V3", "V12"]):
			continue
		var rect: Rect2 = _entity_world_rect(ent)
		if not rect.intersects(cull) or not _is_entity_revealed(ent):
			continue
		_draw_ground_building_body(canvas, ent, rect, "all")


func _draw_layer1_ground(canvas: CanvasItem) -> void:
	# GLOSSED relay (Z=30): strictly single-sprite ground building bodies & spinning _top.png rotors!
	if world == null or capture_hide_entities:
		return
	var cull: Rect2 = _get_cull_rect()
	for ent_var: Variant in world.entities.values():
		var ent: Dictionary = ent_var as Dictionary
		if int(ent.get("layer", 1)) != SimWorld.Layer.LAYER_GROUND:
			continue
		var bid: String = str(ent.get("building_id", ""))
		if bid in ["V1", "V3", "V12"] or bid in WALL_ATLAS_BUILDINGS:
			continue
		var rect: Rect2 = _entity_world_rect(ent)
		if not rect.intersects(cull) or not _is_entity_revealed(ent):
			continue
		_draw_ground_building_body(canvas, ent, rect, "sprites")


func _draw_layer1_ground_overlay(canvas: CanvasItem) -> void:
	# Unshaded relay (Z=31): 4x4 wall atlases, procedural fallbacks, arrows, badges, bridge beams, diodes.
	if world == null or capture_hide_entities:
		return
	var cull: Rect2 = _get_cull_rect()
	for ent_var: Variant in world.entities.values():
		var ent: Dictionary = ent_var as Dictionary
		if int(ent.get("layer", 1)) != SimWorld.Layer.LAYER_GROUND:
			continue
		var bid: String = str(ent.get("building_id", ""))
		if bid in ["V1", "V3", "V12"]:
			continue
		var rect: Rect2 = _entity_world_rect(ent)
		if not rect.intersects(cull) or not _is_entity_revealed(ent):
			continue
		_draw_ground_building_body(canvas, ent, rect, "overlay")


func _draw_pontoon_tile(canvas: CanvasItem, rect: Rect2) -> void:
	# V15 pontoon deck: dark rim + steel-floats + weathered slatted decking + copper bolts
	canvas.draw_rect(rect, Color(0.08, 0.11, 0.14, 0.55))
	var deck: Rect2 = rect.grow(-1.0)
	canvas.draw_rect(deck, Color("#3B4854"))
	var plank_h: float = 5.0
	for py_i: int in range(5):
		var py: float = deck.position.y + 1.5 + float(py_i) * (plank_h + 1.0)
		if py + plank_h > deck.end.y:
			break
		var plank_col: Color = Color("#5A6570") if (py_i % 2 == 0) else Color("#4E5B66")
		canvas.draw_rect(Rect2(deck.position.x + 1.0, py, deck.size.x - 2.0, plank_h), plank_col)
	# Steel rim rails & corner copper rivets
	canvas.draw_rect(deck, Color("#26313B"), false, 1.0)
	var bolt_col := Color("#C87654")
	canvas.draw_rect(Rect2(deck.position + Vector2(2.0, 2.0), Vector2(2.0, 2.0)), bolt_col)
	canvas.draw_rect(Rect2(Vector2(deck.end.x - 4.0, deck.position.y + 2.0), Vector2(2.0, 2.0)), bolt_col)
	canvas.draw_rect(Rect2(Vector2(deck.position.x + 2.0, deck.end.y - 4.0), Vector2(2.0, 2.0)), bolt_col)
	canvas.draw_rect(Rect2(deck.end - Vector2(4.0, 4.0), Vector2(2.0, 2.0)), bolt_col)


func _draw_naval_wake(canvas: CanvasItem, pos: Vector2, angle: float, size_px: float, uid: int) -> void:
	var back := Vector2.from_angle(angle + PI)
	var side := Vector2.from_angle(angle + PI * 0.5)
	var phase: float = fposmod(_anim_time * 1.8 + float(uid) * 0.37, 1.0)
	var base_off: float = size_px * 0.35
	for i: int in range(3):
		var t: float = fposmod(phase + float(i) * 0.33, 1.0)
		var dist: float = base_off + t * (size_px * 0.95)
		var spread: float = size_px * (0.20 + t * 0.42)
		var alpha: float = (1.0 - t) * 0.52
		var wake_col := Color(COL_WATER_FOAM.r, COL_WATER_FOAM.g, COL_WATER_FOAM.b, alpha)
		var p_l: Vector2 = pos + back * dist + side * spread
		var p_r: Vector2 = pos + back * dist - side * spread
		canvas.draw_rect(Rect2(p_l - Vector2(1.5, 1.5), Vector2(3.0, 3.0)), wake_col)
		canvas.draw_rect(Rect2(p_r - Vector2(1.5, 1.5), Vector2(3.0, 3.0)), wake_col)


func _draw_enemy_portal_ring(canvas: CanvasItem, pos: Vector2, radius: float, uid: int) -> void:
	var pulse: float = 0.5 + 0.5 * sin(_anim_time * 2.8 + float(uid) * 1.1)
	var outer_r: float = radius + 2.5 + pulse * 3.5
	var crimson := Color("#C85E54")
	var amber := Color("#EB9C49")
	canvas.draw_arc(pos, outer_r, 0.0, TAU, 24, Color(crimson.r, crimson.g, crimson.b, 0.42 + 0.28 * pulse), 2.2)
	canvas.draw_arc(pos, radius + 1.0, _anim_time * 1.2, _anim_time * 1.2 + PI * 1.35, 18, Color(amber.r, amber.g, amber.b, 0.55 + 0.30 * pulse), 1.6)
	canvas.draw_arc(pos, maxf(4.0, radius * 0.72), -_anim_time * 1.6, -_anim_time * 1.6 + PI * 1.15, 14, Color(crimson.r, crimson.g, crimson.b, 0.48), 1.2)


func _draw_ground_building(canvas: CanvasItem, ent: Dictionary, rect: Rect2) -> void:
	_draw_ground_building_body(canvas, ent, rect, "all")


func _draw_ground_building_body(canvas: CanvasItem, ent: Dictionary, rect: Rect2, pass_mode: String = "all") -> void:
	var bid: String = str(ent.get("building_id", ""))
	var dir: int = posmod(int(ent.get("dir", 0)), 4)
	var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
	var is_active: bool = bool(ent.get("is_crafting", ent.get("active", false)))
	var eid: int = int(ent.get("entity_id", -1))
	var flash_ratio: float = _get_entity_flash_ratio(eid)
	var draw_sprites: bool = (pass_mode == "all" or pass_mode == "sprites")
	var draw_overlay: bool = (pass_mode == "all" or pass_mode == "overlay")

	# 4x4 Ortho Wall Atlas (T1a, T1b, T2, T3, T6a, T7a, T10a) — unshaded overlay only
	if bid in WALL_ATLAS_BUILDINGS:
		if not draw_overlay:
			return
		var w_atlas: Texture2D = _load_optional_texture("res://assets/sprites/buildings/%s_atlas.png" % bid)
		if w_atlas != null:
			var w_mask: int = TopologyResolver.resolve_wall_mask(world, origin)
			_draw_4x4_atlas_cell(canvas, w_atlas, w_mask, rect, Color.WHITE)
			if flash_ratio > 0.0 and _flash_shader == null:
				canvas.draw_rect(rect.grow(-1.0), Color(HIT_FLASH_TINT.r, HIT_FLASH_TINT.g, HIT_FLASH_TINT.b, 0.25 * flash_ratio))
				canvas.draw_rect(rect.grow(-0.5), Color(HIT_FLASH_TINT.r, HIT_FLASH_TINT.g, HIT_FLASH_TINT.b, 0.65 * flash_ratio), false, 1.5)
			return

	# Use Dept 5 PNG sprite if present on disk (DO NOT return early before _top!)
	var is_belt: bool = bid in ["V1", "V3", "V12"]
	var belt_topo: Dictionary = {}
	var belt_shape: String = "straight"
	if is_belt:
		belt_topo = TopologyResolver.resolve_belt_shape(world, origin, bid, dir)
		belt_shape = str(belt_topo.get("shape", "straight"))

	var tread_tex: Texture2D = null
	var tread_is_8frame: bool = false
	if is_belt:
		var shaped_tread: Texture2D = _load_optional_texture("res://assets/sprites/buildings/%s_tread_%s.png" % [bid, belt_shape])
		if shaped_tread != null:
			tread_tex = shaped_tread
			tread_is_8frame = (shaped_tread.get_width() >= shaped_tread.get_height() * 6)
		if tread_tex == null:
			var fallback_tread: Texture2D = _load_optional_texture("res://assets/sprites/buildings/%s_tread.png" % bid)
			if fallback_tread != null:
				tread_tex = fallback_tread
				tread_is_8frame = (fallback_tread.get_width() >= fallback_tread.get_height() * 6)

	var tex: Texture2D = null
	if is_belt and belt_shape != "straight":
		tex = _load_optional_texture("res://assets/sprites/buildings/%s_%s.png" % [bid, belt_shape])
	if tex == null:
		tex = _get_building_texture(bid, is_active if tread_tex == null else false)

	if tex != null:
		var center_px: Vector2 = rect.get_center()
		if draw_sprites:
			if bid in DIRECTIONAL_SPRITE_BUILDINGS:
				var rot_rad: float = float(dir) * PI * 0.5
				var rot_rect := Rect2(-rect.size * 0.5, rect.size)
				canvas.draw_set_transform(center_px, rot_rad, Vector2.ONE)
				canvas.draw_texture_rect(tex, rot_rect, false)
				if tread_tex != null:
					if tread_is_8frame:
						_draw_belt_tread_8frame_local(canvas, bid, rect.size, tread_tex)
					else:
						_draw_belt_tread_local(canvas, bid, rect.size, tread_tex)
				canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				canvas.draw_texture_rect(tex, rect, false)

			var top_tex: Texture2D = _load_optional_texture("res://assets/sprites/buildings/%s_top.png" % bid)
			if top_tex != null:
				var top_rot: float = _get_building_top_rotation(bid, is_active)
				var top_rect := Rect2(-rect.size * 0.5, rect.size)
				canvas.draw_set_transform(center_px, top_rot, Vector2.ONE)
				canvas.draw_texture_rect(top_tex, top_rect, false)
				canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		if draw_overlay:
			if is_belt:
				_draw_belt_dock_collars(canvas, bid, rect, dir, belt_topo)
				if tread_tex == null:
					_draw_belt_flow_chevrons_shaped(canvas, bid, rect, dir, belt_topo, false)
			elif bid == "V5" or bid == "V7":
				_draw_logistics_diegetic_badge(canvas, bid, ent, rect)
				_draw_building_directional_arrow(canvas, bid, rect, dir)
			elif bid == "V6":
				_draw_v6_bridge_beam(canvas, eid, ent, rect, false)
				_draw_building_directional_arrow(canvas, bid, rect, dir)
			elif bid == "D4":
				_draw_d4_diode_arrow(canvas, rect, dir)
			else:
				_draw_building_directional_arrow(canvas, bid, rect, dir)
		return

	if not draw_overlay:
		return
	_draw_ground_building_procedural(canvas, ent, rect, bid, dir, is_active)
	if is_belt:
		_draw_belt_dock_collars(canvas, bid, rect, dir, belt_topo)
	elif bid == "V5" or bid == "V7":
		_draw_logistics_diegetic_badge(canvas, bid, ent, rect)
	elif bid == "V6":
		_draw_v6_bridge_beam(canvas, eid, ent, rect, false)
	elif bid == "D4":
		_draw_d4_diode_arrow(canvas, rect, dir)
	if flash_ratio > 0.0:
		canvas.draw_rect(rect.grow(-1.0), Color(HIT_FLASH_TINT.r, HIT_FLASH_TINT.g, HIT_FLASH_TINT.b, 0.25 * flash_ratio))
		canvas.draw_rect(rect.grow(-0.5), Color(HIT_FLASH_TINT.r, HIT_FLASH_TINT.g, HIT_FLASH_TINT.b, 0.65 * flash_ratio), false, 1.5)


func _draw_4x4_atlas_cell(canvas: CanvasItem, atlas: Texture2D, mask: int, rect: Rect2, tint: Color = Color.WHITE) -> void:
	var m: int = mask & 15
	var col: int = m & 3
	var row: int = m >> 2
	var cw: float = float(atlas.get_width()) * 0.25
	var ch: float = float(atlas.get_height()) * 0.25
	canvas.draw_texture_rect_region(atlas, rect, Rect2(float(col) * cw, float(row) * ch, cw, ch), tint)


func _draw_belt_tread_8frame_local(canvas: CanvasItem, bid: String, belt_size: Vector2, strip_tex: Texture2D) -> void:
	var tw: float = float(strip_tex.get_width())
	var th: float = float(strip_tex.get_height())
	if tw <= 0.0 or th <= 0.0:
		return
	var belt_speed_tiles_per_s: float = float(BELT_SPEED_TILES_S.get(bid, 2.0))
	if world != null and world.buildings_by_id.has(bid):
		belt_speed_tiles_per_s = float((world.buildings_by_id[bid] as Dictionary).get("belt_speed_items_per_s", belt_speed_tiles_per_s))
	var frame_hz: float = belt_speed_tiles_per_s * BELT_SLATS_PER_TILE * 8.0
	var idx: int = clampi(int(floor(fposmod(_anim_time * frame_hz, 8.0))), 0, 7)
	var frame_w: float = tw / 8.0
	canvas.draw_texture_rect_region(
		strip_tex,
		Rect2(-belt_size * 0.5, belt_size),
		Rect2(float(idx) * frame_w, 0.0, frame_w, th)
	)


func _draw_belt_dock_collars(canvas: CanvasItem, bid: String, rect: Rect2, dir: int, belt_topo: Dictionary) -> void:
	var dock_in: bool = bool(belt_topo.get("dock_in", false))
	var dock_out: bool = bool(belt_topo.get("dock_out", false))
	if not dock_in and not dock_out:
		return
	var dock_tex: Texture2D = _load_optional_texture("res://assets/sprites/buildings/%s_dock.png" % bid)
	var center: Vector2 = rect.get_center()
	var d_out: Vector2 = _dir_to_vec(dir)
	var d_in: Vector2 = -d_out
	if dock_out:
		_draw_single_dock_collar(canvas, dock_tex, center, rect.size, dir, d_out, Color(COL_FLUID, 0.90))
	if dock_in:
		_draw_single_dock_collar(canvas, dock_tex, center, rect.size, SimPorts.opposite_dir(dir), d_in, Color("#94A3B8", 0.85))


func _draw_single_dock_collar(
	canvas: CanvasItem,
	dock_tex: Texture2D,
	center: Vector2,
	size: Vector2,
	edge_dir: int,
	edge_vec: Vector2,
	col: Color
) -> void:
	if dock_tex != null:
		canvas.draw_set_transform(center, float(edge_dir) * PI * 0.5, Vector2.ONE)
		canvas.draw_texture_rect(dock_tex, Rect2(-size * 0.5, size), false)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var perp := Vector2(-edge_vec.y, edge_vec.x)
	var p: Vector2 = center + edge_vec * (size.x * 0.5 - 2.0)
	var c_a: Vector2 = p + perp * 8.0 - edge_vec * 2.0
	var c_b: Vector2 = p - perp * 8.0 + edge_vec * 2.0
	var min_pt := Vector2(minf(c_a.x, c_b.x), minf(c_a.y, c_b.y))
	var max_pt := Vector2(maxf(c_a.x, c_b.x), maxf(c_a.y, c_b.y))
	var r := Rect2(min_pt, max_pt - min_pt)
	canvas.draw_rect(r.grow(1.0), COL_OUTLINE)
	canvas.draw_rect(r, col)


func _draw_belt_flow_chevrons_shaped(
	canvas: CanvasItem,
	bid: String,
	rect: Rect2,
	dir: int,
	belt_topo: Dictionary,
	subtle: bool = false
) -> void:
	var shape: String = str(belt_topo.get("shape", "straight"))
	if shape == "straight":
		_draw_belt_flow_chevrons(canvas, bid, rect, dir, subtle)
		return
	var alpha_scale: float = 0.28 if subtle else 1.0
	var chevron_col := Color(COL_BELT_PULSE.r, COL_BELT_PULSE.g, COL_BELT_PULSE.b, 0.72 * alpha_scale)
	var speed: float = 2.0 if bid == "V1" else (4.5 if bid == "V3" else 9.0)
	var phase: float = fposmod(_anim_time * speed * 0.45, 1.0)
	var center: Vector2 = rect.get_center()
	var fwd_v: Vector2 = _dir_to_vec(dir)
	var has_left: bool = bool(belt_topo.get("has_left", false))
	var has_right: bool = bool(belt_topo.get("has_right", false))

	if shape == "bend_l" or shape == "bend_r":
		var from_d: int = SimPorts.right_dir(dir) if shape == "bend_l" else SimPorts.left_dir(dir)
		var p_pos: Vector2 = _compute_belt_item_world_pos(center, from_d, dir, phase)
		var p_next: Vector2 = _compute_belt_item_world_pos(center, from_d, dir, minf(1.0, phase + 0.08))
		var tang: Vector2 = (p_next - p_pos).normalized() if (p_next - p_pos).length_squared() > 0.001 else fwd_v
		_draw_chevron_arrow(canvas, p_pos, tang, 4.0, chevron_col)
		return

	# Merge / T / Cross: main straight chevron + subtle side arrows
	_draw_belt_flow_chevrons(canvas, bid, rect, dir, subtle)
	var side_col := Color(chevron_col.r, chevron_col.g, chevron_col.b, chevron_col.a * 0.65)
	if has_left:
		var lv: Vector2 = _dir_to_vec(SimPorts.right_dir(dir))
		_draw_chevron_arrow(canvas, center - lv * 7.5, lv, 3.2, side_col)
	if has_right:
		var rv: Vector2 = _dir_to_vec(SimPorts.left_dir(dir))
		_draw_chevron_arrow(canvas, center - rv * 7.5, rv, 3.2, side_col)


func _draw_logistics_diegetic_badge(canvas: CanvasItem, bid: String, ent: Dictionary, rect: Rect2) -> void:
	var center: Vector2 = rect.get_center()
	if bid == "V5":
		var mode: String = str(ent.get("mode", "split"))
		var strip_col: Color = COL_FLUID if mode == "split" else (COL_WARN if mode == "overflow" else COL_OK)
		var strip_r := Rect2(center.x - 8.0, rect.position.y + 3.0, 16.0, 3.0)
		canvas.draw_rect(strip_r.grow(1.0), COL_OUTLINE)
		canvas.draw_rect(strip_r, strip_col)
		if mode == "filter":
			var f_id: String = str(ent.get("filter_resource_id", ""))
			if not f_id.is_empty():
				canvas.draw_rect(Rect2(center - Vector2(6.5, 6.5), Vector2(13.0, 13.0)), Color("#0B111A", 0.90))
				_draw_resource_icon(canvas, center, f_id, 12.0)
	elif bid == "V7":
		var f_id: String = str(ent.get("filter_resource_id", ""))
		if not f_id.is_empty():
			canvas.draw_rect(Rect2(center - Vector2(6.5, 6.5), Vector2(13.0, 13.0)), Color("#0B111A", 0.90))
			_draw_resource_icon(canvas, center, f_id, 12.0)


func _draw_v6_bridge_beam(canvas: CanvasItem, eid: int, ent: Dictionary, rect: Rect2, is_fluid: bool) -> void:
	var target_tile: Vector2i = TopologyResolver.resolve_v6_bridge_target(world, eid, ent)
	if target_tile.x < 0 or target_tile.y < 0:
		return
	var start_pt: Vector2 = rect.get_center()
	var end_pt: Vector2 = (Vector2(target_tile) + Vector2(0.5, 0.5)) * TILE_SIZE
	var highlight: bool = (get_effective_view_mode() == ViewMode.PIPE_XRAY) or (selected_building_id == "V6")
	var beam_alpha: float = 0.90 if highlight else 0.35
	var base_col: Color = COL_FLUID if is_fluid else COL_WARN
	var beam_col := Color(base_col.r, base_col.g, base_col.b, beam_alpha)
	var span_vec: Vector2 = end_pt - start_pt
	var span_len: float = span_vec.length()
	if span_len <= 1.0:
		return
	var dir_n: Vector2 = span_vec / span_len
	var dash_len: float = 6.0
	var gap_len: float = 4.0
	var phase: float = fposmod(_anim_time * 24.0, dash_len + gap_len)
	var dist: float = phase
	while dist < span_len:
		var seg_end: float = minf(dist + dash_len, span_len)
		canvas.draw_line(start_pt + dir_n * dist, start_pt + dir_n * seg_end, beam_col, 2.0)
		dist += dash_len + gap_len
	_draw_filled_triangle(canvas, end_pt - dir_n * 5.0, dir_n, 4.0, beam_col)


func _draw_d4_diode_arrow(canvas: CanvasItem, rect: Rect2, dir: int) -> void:
	var center: Vector2 = rect.get_center()
	var dv: Vector2 = _dir_to_vec(dir)
	_draw_chevron_arrow(canvas, center + dv * 2.0, dv, 6.0, Color(COL_POWER, 0.95))


func _draw_ground_building_procedural(canvas: CanvasItem, ent: Dictionary, rect: Rect2, bid: String, dir: int, is_active: bool) -> void:

	# Procedural Pixel Art fallback (100% faithful to DESIGN.md §5)
	var def: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary
	var group: String = str(def.get("group", bid.substr(0, 1)))
	var tier: int = int(def.get("tier", 0))
	var mat: Dictionary = TIER_MATERIALS.get(tier, TIER_MATERIALS[0]) as Dictionary
	var base_col: Color = mat["base"] as Color
	var trim_col: Color = mat["trim"] as Color
	var accent: Color = GROUP_ACCENTS.get(group, Color("#94A3B8")) as Color

	# Specialized silhouettes for Belts, Split Pairs & Key Buildings
	if bid == "V15":
		_draw_pontoon_tile(canvas, rect)
		return
	if bid in ["V1", "V3", "V12"]:
		_draw_conveyor_belt(canvas, bid, rect, dir)
		return
	if bid in ["T1a", "T1b", "T2", "T3", "T4a", "T4b", "T6a", "T6b", "T7a", "T7b", "T8", "T10a", "T10b"]:
		_draw_wall_or_trap(canvas, bid, rect, base_col, trim_col)
		return

	# Standard machine / facility hull with 1px #0E131A outline & 315° top-left highlight
	canvas.draw_rect(rect, COL_OUTLINE)
	var inner: Rect2 = rect.grow(-1.0)
	canvas.draw_rect(inner, base_col)
	# Top-left 315° key-light bevel (+18% light top/left, -22% bottom/right)
	canvas.draw_line(inner.position, inner.position + Vector2(inner.size.x, 0), base_col.lightened(0.18), 1.0)
	canvas.draw_line(inner.position, inner.position + Vector2(0, inner.size.y), base_col.lightened(0.18), 1.0)
	canvas.draw_line(inner.end, inner.position + Vector2(inner.size.x, 0), base_col.darkened(0.22), 1.0)
	canvas.draw_line(inner.end, inner.position + Vector2(0, inner.size.y), base_col.darkened(0.22), 1.0)

	# 4 corner structural lugs for <=50% edge rule on >=2x2
	if rect.size.x >= 60.0:
		var lug: float = 6.0
		var lug_col: Color = trim_col
		canvas.draw_rect(Rect2(inner.position, Vector2(lug, lug)), lug_col)
		canvas.draw_rect(Rect2(inner.position + Vector2(inner.size.x - lug, 0), Vector2(lug, lug)), lug_col)
		canvas.draw_rect(Rect2(inner.position + Vector2(0, inner.size.y - lug), Vector2(lug, lug)), lug_col)
		canvas.draw_rect(Rect2(inner.end - Vector2(lug, lug), Vector2(lug, lug)), lug_col)

	# Group accent inner frame
	canvas.draw_rect(inner.grow(-3.0), accent, false, 1.0)

	var center: Vector2 = rect.get_center()
	if bid == "C1":
		# 5x5 Command Core octagonal fortress + pulsing cyan core
		var pulse: float = 0.75 + 0.25 * sin(_anim_time * PI)
		canvas.draw_rect(inner.grow(-16.0), Color("#1A2330"))
		canvas.draw_rect(inner.grow(-28.0), Color(COL_FLUID, pulse))
		canvas.draw_rect(inner.grow(-40.0), Color("#EAE5DA", pulse))
	elif group == "K":
		# Drills / Pumps / Harvesters: open frame + rotating drill bit / piston
		canvas.draw_rect(inner.grow(-8.0), Color("#1A2330"))
		var rot: float = _anim_time * (3.0 if is_active else 0.4)
		var r_len: float = inner.size.x * 0.24
		var p1: Vector2 = center + Vector2(cos(rot), sin(rot)) * r_len
		var p2: Vector2 = center - Vector2(cos(rot), sin(rot)) * r_len
		canvas.draw_line(p1, p2, accent, 3.0)
		canvas.draw_circle(center, 6.0, trim_col)
	elif group == "M":
		# Processing machine: exposed functional center
		if bid == "M8":
			# 3-stage distillation tower
			canvas.draw_rect(Rect2(center - Vector2(18, 18), Vector2(36, 36)), Color("#1E2A34"))
			canvas.draw_circle(center + Vector2(-8, 0), 6.0, COL_WARN)
			canvas.draw_circle(center + Vector2(8, 0), 6.0, COL_OK)
			canvas.draw_circle(center + Vector2(0, -10), 6.0, Color("#C8D4DC"))
		else:
			var glow: Color = COL_WARN if is_active else Color("#27303A")
			canvas.draw_rect(inner.grow(-10.0), Color("#121820"))
			canvas.draw_rect(inner.grow(-15.0), glow)
	elif group == "D":
		# Power plants / Battery
		if bid == "D8":
			canvas.draw_circle(center, inner.size.x * 0.28, Color("#121820"))
			var ring_col: Color = COL_ERR if float(ent.get("overheat_timer", 0.0)) > 0.0 else COL_FLUID
			canvas.draw_arc(center, inner.size.x * 0.24, 0.0, TAU, 24, ring_col, 3.0)
			canvas.draw_circle(center, 10.0, COL_POWER)
		elif bid == "D3":
			canvas.draw_rect(Rect2(center - Vector2(12, 10), Vector2(24, 20)), COL_OK)
			canvas.draw_rect(Rect2(center - Vector2(6, 4), Vector2(12, 8)), COL_POWER)
		else:
			canvas.draw_circle(center, inner.size.x * 0.22, COL_POWER)
			canvas.draw_circle(center, inner.size.x * 0.12, Color("#121820"))
	elif bid == "T5":
		# Radar station
		canvas.draw_circle(center, 14.0, Color("#121820"))
		canvas.draw_arc(center, 12.0, 0.0, TAU, 16, COL_OK, 1.5)
	elif bid == "T9":
		# Repair station cross
		canvas.draw_rect(Rect2(center - Vector2(3, 10), Vector2(6, 20)), COL_OK)
		canvas.draw_rect(Rect2(center - Vector2(10, 3), Vector2(20, 6)), COL_OK)
	elif bid == "T11":
		# Shield projector dome emitter
		canvas.draw_circle(center, 16.0, Color("#121820"))
		canvas.draw_circle(center, 10.0, COL_FLUID)
	elif group == "W":
		# Turret octagonal base (barrel drawn at Z=35)
		canvas.draw_rect(inner.grow(-6.0), Color("#27303A"))
		canvas.draw_circle(center, inner.size.x * 0.26, trim_col)
	elif group == "R":
		# Robot bay: copper trim + patina center
		canvas.draw_rect(inner.grow(-8.0), Color("#1E2A34"))
		canvas.draw_rect(inner.grow(-10.0), COL_COPPER_WIRE, false, 1.5)
		canvas.draw_circle(center, 8.0, COL_FLUID)
	elif bid == "V5":
		canvas.draw_rect(Rect2(center - Vector2(6, 6), Vector2(12, 12)), COL_WARN)
	elif bid == "V7":
		canvas.draw_rect(Rect2(center - Vector2(5, 5), Vector2(10, 10)), COL_FLUID)
	elif bid == "V10":
		var f_id: String = str(ent.get("fluid_id", ""))
		var f_col: Color = _get_resource_color(f_id) if not f_id.is_empty() else Color("#1E2A34")
		canvas.draw_rect(inner.grow(-8.0), f_col)
	elif bid == "V11":
		canvas.draw_rect(Rect2(center - Vector2(6, 6), Vector2(12, 12)), COL_WARN)
	elif bid == "V14":
		canvas.draw_rect(inner.grow(-10.0), Color("#27303A"))
		canvas.draw_rect(inner.grow(-20.0), COL_DRONE_CORE, false, 1.5)

	_draw_building_directional_arrow(canvas, bid, rect, dir)


func _draw_conveyor_belt(canvas: CanvasItem, bid: String, rect: Rect2, dir: int) -> void:
	var belt_col: Color = Color("#6B523B")
	var rail_col: Color = Color("#8C6C4F")
	var speed: float = 2.0
	if bid == "V3":
		belt_col = Color("#4E5A68")
		rail_col = Color("#94A3B8")
		speed = 4.5
	elif bid == "V12":
		belt_col = Color("#2E3B4E")
		rail_col = COL_BELT_PULSE
		speed = 9.0

	canvas.draw_rect(rect, COL_OUTLINE)
	var inner: Rect2 = rect.grow(-1.0)
	canvas.draw_rect(inner, belt_col)
	var dv: Vector2 = _dir_to_vec(dir)
	var is_horiz: bool = (dir == 0 or dir == 2)
	if is_horiz:
		canvas.draw_line(inner.position + Vector2(0, 2), inner.position + Vector2(inner.size.x, 2), rail_col, 2.0)
		canvas.draw_line(inner.position + Vector2(0, inner.size.y - 2), inner.position + Vector2(inner.size.x, inner.size.y - 2), rail_col, 2.0)
	else:
		canvas.draw_line(inner.position + Vector2(2, 0), inner.position + Vector2(2, inner.size.y), rail_col, 2.0)
		canvas.draw_line(inner.position + Vector2(inner.size.x - 2, 0), inner.position + Vector2(inner.size.x - 2, inner.size.y), rail_col, 2.0)

	_draw_belt_flow_chevrons(canvas, bid, rect, dir)


func _draw_belt_tread_local(canvas: CanvasItem, bid: String, belt_size: Vector2, tread_tex: Texture2D) -> void:
	var tw: float = float(tread_tex.get_width())
	var th: float = float(tread_tex.get_height())
	if tw <= 0.0 or th <= 0.0:
		return
	var speed_px_s: float = float(BELT_TREAD_SPEED_PX_S.get(bid, 22.0))
	var tiles_per_s: float = speed_px_s / maxf(1.0, belt_size.x)
	var scroll_frac: float = fposmod(_anim_time * tiles_per_s, 1.0)
	var src_off: float = fposmod(tw * (1.0 - scroll_frac), tw)

	var band_x: float = -belt_size.x * 0.5
	var band_y: float = -belt_size.y * 0.5 + belt_size.y * 0.20
	var band_w: float = belt_size.x
	var band_h: float = belt_size.y * 0.60

	var is_full_tile_tread: bool = th >= tw * 0.85
	var src_y: float = th * 0.20 if is_full_tile_tread else 0.0
	var src_h: float = th * 0.60 if is_full_tile_tread else th

	if src_off <= 0.001 or src_off >= tw - 0.001:
		canvas.draw_texture_rect_region(
			tread_tex,
			Rect2(band_x, band_y, band_w, band_h),
			Rect2(0.0, src_y, tw, src_h)
		)
		return

	var first_src_w: float = tw - src_off
	var first_dst_w: float = (first_src_w / tw) * band_w
	canvas.draw_texture_rect_region(
		tread_tex,
		Rect2(band_x, band_y, first_dst_w, band_h),
		Rect2(src_off, src_y, first_src_w, src_h)
	)
	canvas.draw_texture_rect_region(
		tread_tex,
		Rect2(band_x + first_dst_w, band_y, band_w - first_dst_w, band_h),
		Rect2(0.0, src_y, src_off, src_h)
	)


func _draw_belt_flow_chevrons(canvas: CanvasItem, bid: String, rect: Rect2, dir: int, subtle: bool = false) -> void:
	var pulse: float = 0.78 + 0.22 * sin(_anim_time * 6.0)
	var alpha_scale: float = 0.28 if subtle else 1.0
	var chevron_col := Color(COL_BELT_PULSE.r, COL_BELT_PULSE.g, COL_BELT_PULSE.b, 0.68 * alpha_scale)
	var speed: float = 2.0
	if bid == "V3":
		chevron_col = Color(COL_BELT_PULSE.r, COL_BELT_PULSE.g, COL_BELT_PULSE.b, 0.82 * alpha_scale)
		speed = 4.5
	elif bid == "V12":
		chevron_col = Color(COL_BELT_PULSE.r, COL_BELT_PULSE.g, COL_BELT_PULSE.b, 0.96 * pulse * alpha_scale)
		speed = 9.0
	var dv: Vector2 = _dir_to_vec(dir)
	var phase: float = fposmod(_anim_time * speed * 0.5, 1.0)
	var safe_rect: Rect2 = rect.grow(-4.0)
	for k: int in range(-1, 2):
		var offset_px: float = (float(k) + phase - 0.5) * 10.0
		var p: Vector2 = rect.get_center() + dv * offset_px
		if safe_rect.has_point(p):
			_draw_chevron_arrow(canvas, p, dv, 4.0, chevron_col)
			if bid == "V12":
				var trail_p: Vector2 = p - dv * 3.0
				if safe_rect.has_point(trail_p):
					_draw_chevron_arrow(canvas, trail_p, dv, 3.2, Color(COL_BELT_PULSE.r, COL_BELT_PULSE.g, COL_BELT_PULSE.b, 0.42 * pulse * alpha_scale))


func _draw_wall_or_trap(canvas: CanvasItem, bid: String, rect: Rect2, base_col: Color, trim_col: Color) -> void:
	# 96% tile coverage for seamless wall tiling (DESIGN.md §1.2)
	var wall_rect: Rect2 = rect.grow(-0.5)
	canvas.draw_rect(wall_rect, COL_OUTLINE)
	var inner: Rect2 = wall_rect.grow(-1.0)
	var c: Vector2 = inner.get_center()

	match bid:
		"T1a":
			# Wood Wall: brown vertical planks + X brace
			canvas.draw_rect(inner, Color("#8C5832"))
			canvas.draw_line(inner.position, inner.end, Color("#5E3A20"), 1.5)
			canvas.draw_line(inner.position + Vector2(inner.size.x, 0), inner.position + Vector2(0, inner.size.y), Color("#5E3A20"), 1.5)
		"T1b":
			# Stone Wall: Nordic slate blocks
			canvas.draw_rect(inner, Color("#4E5B69"))
			canvas.draw_line(Vector2(inner.position.x, c.y), Vector2(inner.end.x, c.y), Color("#27303A"), 1.0)
			canvas.draw_line(Vector2(c.x, inner.position.y), Vector2(c.x, c.y), Color("#27303A"), 1.0)
		"T2":
			canvas.draw_rect(inner, COL_COPPER_WIRE)
			canvas.draw_rect(inner.grow(-4.0), Color("#4E5B69"), false, 2.0)
		"T3":
			# Mechanical Door
			canvas.draw_rect(inner, Color("#4E5B69"))
			canvas.draw_rect(Rect2(c - Vector2(6, 10), Vector2(12, 20)), COL_COPPER_WIRE)
		"T4a":
			# Resin Slow Trap: iron grate + amber resin pool
			canvas.draw_rect(inner, Color("#27303A"))
			canvas.draw_circle(c, 9.0, COL_WARN)
			canvas.draw_circle(c - Vector2(2, 2), 3.0, Color("#FAD987"))
		"T4b":
			# Gunpowder Landmine: dark slate disc + blinking coral LED
			canvas.draw_rect(inner, Color("#27303A"))
			canvas.draw_circle(c, 10.0, Color("#4E5B69"))
			var blink: float = 0.4 + 0.6 * absf(sin(_anim_time * 3.0))
			canvas.draw_circle(c, 3.5, Color(COL_ERR, blink))
		"T6a":
			# 1x1 Concrete Wall
			canvas.draw_rect(inner, Color("#82919E"))
			canvas.draw_rect(inner.grow(-3.0), Color("#4E5B69"), false, 1.0)
		"T6b":
			# 2x2 Large Concrete Wall: cross ribs + corner chamfers
			canvas.draw_rect(inner, Color("#82919E"))
			canvas.draw_line(Vector2(c.x, inner.position.y), Vector2(c.x, inner.end.y), Color("#4E5B69"), 3.0)
			canvas.draw_line(Vector2(inner.position.x, c.y), Vector2(inner.end.x, c.y), Color("#4E5B69"), 3.0)
			canvas.draw_rect(inner.grow(-5.0), Color("#27303A"), false, 2.0)
		"T7a":
			# 1x1 Steel Lightning Wall: 1 copper lightning pin
			canvas.draw_rect(inner, Color("#4E5B69"))
			canvas.draw_circle(c, 4.0, COL_COPPER_WIRE)
			canvas.draw_circle(c, 1.5, COL_POWER)
		"T7b":
			# 2x2 Large Steel Lightning Wall: V-ribs + 4 copper rods
			canvas.draw_rect(inner, Color("#4E5B69"))
			canvas.draw_rect(inner.grow(-4.0), COL_FLUID, false, 1.0)
			for off: Vector2 in [Vector2(-12, -12), Vector2(12, -12), Vector2(-12, 12), Vector2(12, 12)]:
				canvas.draw_circle(c + off, 3.5, COL_COPPER_WIRE)
		"T8":
			# Pass-through fortified wall
			canvas.draw_rect(inner, Color("#4E5B69"))
			canvas.draw_rect(Rect2(c - Vector2(6, 6), Vector2(12, 12)), Color("#1E2A34"))
		"T10a":
			# 1x1 Super Frame Wall: dark slate + silver rim + patina core
			canvas.draw_rect(inner, Color("#27303A"))
			canvas.draw_rect(inner.grow(-2.0), Color("#C8D4DC"), false, 1.5)
			canvas.draw_rect(Rect2(c - Vector2(4, 4), Vector2(8, 8)), COL_BELT_PULSE)
		"T10b":
			# 2x2 Large Super Frame Wall: 4 diagonal fins + patina energy bar
			canvas.draw_rect(inner, Color("#27303A"))
			canvas.draw_rect(inner.grow(-3.0), Color("#C8D4DC"), false, 2.0)
			canvas.draw_line(inner.position + Vector2(4, 4), inner.end - Vector2(4, 4), COL_BELT_PULSE, 2.0)
			canvas.draw_line(inner.position + Vector2(inner.size.x - 4, 4), inner.position + Vector2(4, inner.size.y - 4), COL_BELT_PULSE, 2.0)
			canvas.draw_rect(Rect2(c - Vector2(7, 7), Vector2(14, 14)), COL_BELT_PULSE)
		_:
			canvas.draw_rect(inner, base_col)
			canvas.draw_rect(inner.grow(-3.0), trim_col, false, 1.0)


func _draw_building_directional_arrow(canvas: CanvasItem, bid: String, rect: Rect2, dir: int) -> void:
	var def: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary
	var ports: Dictionary = def.get("ports", {}) as Dictionary
	var out_mode: String = str(ports.get("output_mode", ""))
	if out_mode.is_empty() or out_mode == "none" or out_mode == "pass_through_orthogonal":
		return
	var outputs: Array = ports.get("outputs", []) as Array
	var is_fluid_out: bool = false
	if not outputs.is_empty():
		var first_out: Dictionary = outputs[0] as Dictionary
		if int(first_out.get("layer", 1)) == SimWorld.Layer.LAYER_FLUID:
			is_fluid_out = true

	var dv: Vector2 = _dir_to_vec(dir)
	var edge_pt: Vector2 = rect.get_center() + dv * (rect.size.x * 0.5 - 5.0)
	var arrow_col: Color = COL_FLUID if is_fluid_out else COL_WARN
	_draw_filled_triangle(canvas, edge_pt, dv, 5.0, arrow_col)


# ==============================================================================
# LAYER 1 ACTORS: BELT ITEMS, ROTATING TURRETS, GROUND UNITS (Z=35)
# ==============================================================================
func _draw_layer1_actor_shadows(canvas: CanvasItem) -> void:
	# Unshaded relay (Z=34): belt-item shadows, wakes, portal rings, shell casings & procedural fallbacks.
	if world == null or capture_hide_entities:
		return
	var cull: Rect2 = _get_cull_rect()

	for item_var: Variant in _frame_belt_items:
		var item: Dictionary = item_var as Dictionary
		if bool(item.get("is_underpass", false)):
			continue
		var wpos: Vector2 = item.get("world_pos", Vector2.ZERO) as Vector2
		if not cull.has_point(wpos):
			continue
		var tile := Vector2i(int(floor(wpos.x / TILE_SIZE)), int(floor(wpos.y / TILE_SIZE)))
		if not _is_tile_explored_or_visible(tile):
			continue
		var rid: String = str(item.get("resource_id", "stone"))
		var is_bridge: bool = bool(item.get("is_bridge_transit", false))
		_draw_belt_item(canvas, wpos, rid, is_bridge, "unshaded")

	for ent_var: Variant in world.entities.values():
		var ent: Dictionary = ent_var as Dictionary
		var bid: String = str(ent.get("building_id", ""))
		if not bid.begins_with("W") or bid == "W2":
			continue
		var rect: Rect2 = _entity_world_rect(ent)
		if not rect.intersects(cull) or not _is_entity_revealed(ent):
			continue
		var eid: int = int(ent.get("entity_id", -1))
		var angle: float = float(_frame_turret_angles.get(eid, ent.get("turret_angle", float(int(ent.get("dir", 0))) * PI * 0.5)))
		var recoil_px: float = float(_turret_recoil.get(eid, 0.0))
		_draw_turret_barrel(canvas, bid, rect.get_center(), angle, recoil_px, _get_entity_flash_ratio(eid), "unshaded")

	for c_dict: Dictionary in _shell_casings:
		var c_pos: Vector2 = c_dict["pos"] as Vector2
		if cull.has_point(c_pos):
			var alpha_c: float = clampf(float(c_dict["ttl"]) / 0.32, 0.0, 1.0)
			canvas.draw_rect(Rect2(c_pos - Vector2(1.0, 0.75), Vector2(2.0, 1.5)), Color(COL_WARN, alpha_c))

	if world.combat_system != null:
		_draw_combat_actors(canvas, cull, false, "unshaded")


func _draw_layer1_actors(canvas: CanvasItem) -> void:
	# GLOSSED relay (Z=35): strictly single-sprite belt item icons, turret barrel PNGs & unit/enemy PNGs!
	if world == null or capture_hide_entities:
		return
	var cull: Rect2 = _get_cull_rect()

	for item_var: Variant in _frame_belt_items:
		var item: Dictionary = item_var as Dictionary
		if bool(item.get("is_underpass", false)):
			continue
		var wpos: Vector2 = item.get("world_pos", Vector2.ZERO) as Vector2
		if not cull.has_point(wpos):
			continue
		var tile := Vector2i(int(floor(wpos.x / TILE_SIZE)), int(floor(wpos.y / TILE_SIZE)))
		if not _is_tile_explored_or_visible(tile):
			continue
		var rid: String = str(item.get("resource_id", "stone"))
		_draw_belt_item(canvas, wpos, rid, bool(item.get("is_bridge_transit", false)), "sprites")

	for ent_var: Variant in world.entities.values():
		var ent: Dictionary = ent_var as Dictionary
		var bid: String = str(ent.get("building_id", ""))
		if not bid.begins_with("W") or bid == "W2":
			continue
		var rect: Rect2 = _entity_world_rect(ent)
		if not rect.intersects(cull) or not _is_entity_revealed(ent):
			continue
		var eid: int = int(ent.get("entity_id", -1))
		var angle: float = float(_frame_turret_angles.get(eid, ent.get("turret_angle", float(int(ent.get("dir", 0))) * PI * 0.5)))
		var recoil_px: float = float(_turret_recoil.get(eid, 0.0))
		_draw_turret_barrel(canvas, bid, rect.get_center(), angle, recoil_px, _get_entity_flash_ratio(eid), "sprites")

	if world.combat_system != null:
		_draw_combat_actors(canvas, cull, false, "sprites")


func _get_resource_icon_texture(resource_id: String, size_px: float) -> Texture2D:
	var tex: Texture2D = null
	if size_px <= 16.0:
		tex = _load_optional_texture("res://assets/icons/resources/%s_belt.png" % resource_id)
	if tex == null:
		tex = _load_optional_texture("res://assets/icons/resources/%s.png" % resource_id)
	return tex


func _draw_belt_item(canvas: CanvasItem, wpos: Vector2, resource_id: String, is_bridge_transit: bool, pass_mode: String = "all") -> void:
	var shadow_off: Vector2 = Vector2(2.0, 3.0) if is_bridge_transit else Vector2(1.0, 1.0)
	var shadow_alpha: float = 0.32 if is_bridge_transit else 0.42
	if pass_mode == "all":
		_draw_resource_icon(canvas, wpos + shadow_off, resource_id, 16.0, Color(0.05, 0.07, 0.09, shadow_alpha))
		_draw_resource_icon(canvas, wpos, resource_id, 16.0, Color.WHITE)
		return
	var tex: Texture2D = _get_resource_icon_texture(resource_id, 16.0)
	if pass_mode == "unshaded":
		_draw_resource_icon(canvas, wpos + shadow_off, resource_id, 16.0, Color(0.05, 0.07, 0.09, shadow_alpha))
		if tex == null:
			_draw_resource_icon(canvas, wpos, resource_id, 16.0, Color.WHITE)
	elif pass_mode == "sprites" and tex != null:
		canvas.draw_texture_rect(tex, Rect2(wpos - Vector2(8.0, 8.0), Vector2(16.0, 16.0)), false, Color.WHITE)


func _query_belt_items() -> Array:
	if world.has_method("get_belt_items_snapshot"):
		var raw: Variant = world.call("get_belt_items_snapshot")
		if raw is Array:
			return raw as Array
		elif raw is Dictionary:
			var list: Array = []
			var dict_snap: Dictionary = raw as Dictionary
			for origin_var: Variant in dict_snap.keys():
				if not (origin_var is Vector2i):
					continue
				var origin: Vector2i = origin_var as Vector2i
				var entry: Dictionary = dict_snap[origin_var] as Dictionary
				var center: Vector2 = (Vector2(origin) + Vector2(0.5, 0.5)) * TILE_SIZE
				var eid: int = int(entry.get("entity_id", -1))
				var bid: String = ""
				if eid != -1 and world.entities.has(eid):
					bid = str((world.entities[eid] as Dictionary).get("building_id", ""))
				var is_underpass: bool = bid in ["V4", "V5", "T8"]
				if entry.has("lanes"):
					for lane_var: Variant in (entry["lanes"] as Array):
						var lane: Dictionary = lane_var as Dictionary
						var d: int = posmod(int(lane.get("dir", 0)), 4)
						var fd: int = posmod(int(lane.get("from_dir", d)), 4)
						var prog: float = float(lane.get("progress", 0.5))
						list.append({
							"world_pos": _compute_belt_item_world_pos(center, fd, d, prog),
							"resource_id": str(lane.get("resource_id", "stone")),
							"is_underpass": is_underpass,
							"is_bridge_transit": false,
						})
				else:
					var d: int = posmod(int(entry.get("dir", 0)), 4)
					var fd: int = posmod(int(entry.get("from_dir", d)), 4)
					var prog: float = float(entry.get("progress", 0.5))
					list.append({
						"world_pos": _compute_belt_item_world_pos(center, fd, d, prog),
						"resource_id": str(entry.get("resource_id", "stone")),
						"is_underpass": is_underpass,
						"is_bridge_transit": false,
					})
			var transits_var: Variant = dict_snap.get("bridge_transits", [])
			if transits_var is Array:
				for tr_var: Variant in (transits_var as Array):
					if not (tr_var is Dictionary):
						continue
					var tr: Dictionary = tr_var as Dictionary
					var from_tile: Vector2i = tr.get("bridge_from_tile", Vector2i(int(tr.get("bridge_from_x", 0)), int(tr.get("bridge_from_y", 0)))) as Vector2i
					var to_tile: Vector2i = tr.get("bridge_to_tile", Vector2i(int(tr.get("bridge_to_x", 0)), int(tr.get("bridge_to_y", 0)))) as Vector2i
					var from_center: Vector2 = (Vector2(from_tile) + Vector2(0.5, 0.5)) * TILE_SIZE
					var to_center: Vector2 = (Vector2(to_tile) + Vector2(0.5, 0.5)) * TILE_SIZE
					var bp: float = clampf(float(tr.get("bridge_progress", tr.get("progress", 0.5))), 0.0, 1.0)
					list.append({
						"world_pos": from_center.lerp(to_center, bp),
						"resource_id": str(tr.get("resource_id", "stone")),
						"is_underpass": false,
						"is_bridge_transit": true,
					})
			return list
	var belts_prop: Variant = world.get("belts")
	if belts_prop != null and belts_prop is Object and (belts_prop as Object).has_method("get_items_snapshot"):
		return (belts_prop as Object).call("get_items_snapshot") as Array
	return []


func _compute_belt_item_world_pos(center: Vector2, from_dir: int, exit_dir: int, progress: float) -> Vector2:
	var t: float = clampf(progress, 0.0, 1.0)
	var half_span: float = TILE_SIZE * 0.5
	var p0: Vector2 = center - _dir_to_vec(from_dir) * half_span
	var p2: Vector2 = center + _dir_to_vec(exit_dir) * half_span
	if posmod(from_dir, 4) == posmod(exit_dir, 4):
		return p0.lerp(p2, t)
	# Smooth quadratic Bezier corner curve: entry edge -> tile center -> exit edge
	var inv: float = 1.0 - t
	return p0 * (inv * inv) + center * (2.0 * inv * t) + p2 * (t * t)


func _draw_turret_barrel(canvas: CanvasItem, bid: String, center: Vector2, angle: float, recoil_px: float = 0.0, flash_ratio: float = 0.0, pass_mode: String = "all") -> void:
	var draw_center: Vector2 = center - Vector2.from_angle(angle) * recoil_px
	var t_tex: Texture2D = _load_optional_texture("res://assets/sprites/buildings/%s_turret.png" % bid)
	if t_tex != null:
		if pass_mode == "unshaded":
			return
		var base_tur: float = float(LOGICAL_TURRET_PX.get(bid, 36.0))
		var t_size: Vector2 = _get_logical_draw_size(t_tex, Vector2(base_tur, base_tur))
		var t_rect := Rect2(-t_size * 0.5, t_size)
		canvas.draw_set_transform(draw_center, angle, Vector2.ONE)
		canvas.draw_texture_rect(t_tex, t_rect, false)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	if pass_mode == "sprites":
		return
	var dir_v := Vector2(cos(angle), sin(angle))
	var perp := Vector2(-dir_v.y, dir_v.x)
	var barrel_len: float = 12.0 if bid == "W1" else (24.0 if bid == "W9" else 16.0)
	var barrel_w: float = 4.0 if bid == "W1" else (8.0 if bid == "W9" else 5.5)

	canvas.draw_line(draw_center, draw_center + dir_v * barrel_len, COL_OUTLINE, barrel_w + 2.0)
	canvas.draw_line(draw_center, draw_center + dir_v * (barrel_len - 1.0), COL_ERR, barrel_w)
	if bid == "W3" or bid == "W4":
		# Twin barrel repeater / flak
		canvas.draw_line(draw_center + perp * 3.0, draw_center + perp * 3.0 + dir_v * (barrel_len - 2.0), Color("#CBD5E1"), 2.0)
		canvas.draw_line(draw_center - perp * 3.0, draw_center - perp * 3.0 + dir_v * (barrel_len - 2.0), Color("#CBD5E1"), 2.0)
	canvas.draw_circle(draw_center, barrel_w + 1.0, COL_OUTLINE)
	canvas.draw_circle(draw_center, barrel_w - 0.5, Color("#94A3B8"))


# ==============================================================================
# TOP GAUGES, RECIPE ICONS & WARNING PILLS (Z=40)
# ==============================================================================
func _draw_top_gauges_and_warnings(canvas: CanvasItem) -> void:
	if world == null or capture_hide_entities:
		return
	var cull: Rect2 = _get_cull_rect()
	for ent_var: Variant in world.entities.values():
		var ent: Dictionary = ent_var as Dictionary
		var rect: Rect2 = _entity_world_rect(ent)
		if not rect.intersects(cull) or not _is_entity_revealed(ent):
			continue
		var eid: int = int(ent.get("entity_id", -1))
		var bid: String = str(ent.get("building_id", ""))
		var def: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary

		# Multi-output fill gauges (M8, D6, K2) per DESIGN.md §7.2
		if bid == "M8":
			_draw_multi_gauge_bars(canvas, rect, ent, [
				{ "key": "liquid_fuel", "col": Color("#C85E54") },
				{ "key": "lubricant", "col": Color("#EB9C49") },
				{ "key": "plastic", "col": Color("#C8D4DC") },
			])
		elif bid == "D6":
			_draw_multi_gauge_bars(canvas, rect, ent, [
				{ "key": "stone", "col": Color("#9AA0A6") },
			])
		elif bid == "K2":
			var pfilters: Dictionary = ent.get("port_filters", {}) as Dictionary
			var p_res: String = str(pfilters.get("out_primary", ""))
			var s_res: String = str(pfilters.get("out_secondary", ""))
			var k2_specs: Array[Dictionary] = [
				{
					"key": p_res if not p_res.is_empty() else "primary",
					"col": _get_resource_color(p_res) if not p_res.is_empty() else Color("#8C5832"),
				},
			]
			if s_res != "__none__":
				k2_specs.append({
					"key": s_res if not s_res.is_empty() else "secondary",
					"col": _get_resource_color(s_res) if not s_res.is_empty() else Color("#E8921F"),
				})
			_draw_multi_gauge_bars(canvas, rect, ent, k2_specs)

		# Recipe lock indicator (M1, M2, M3, M5, M9, K5) per DESIGN.md §7.3
		if bool(def.get("supports_recipe_lock", false)):
			var rec_id: String = str(ent.get("recipe_id", ""))
			var badge_pos: Vector2 = rect.position + Vector2(rect.size.x - 7.0, 7.0)
			var badge_rect := Rect2(badge_pos - Vector2(6.0, 6.0), Vector2(12.0, 12.0))
			canvas.draw_rect(badge_rect, Color("#121820", 0.72))
			if rec_id.is_empty():
				var blink: float = 0.55 + 0.45 * sin(_anim_time * 4.0)
				canvas.draw_rect(badge_rect, Color(COL_WARN, blink * 0.85), false, 1.0)
				canvas.draw_circle(badge_pos + Vector2(0.0, 2.5), 1.2, COL_WARN)
				canvas.draw_arc(badge_pos + Vector2(0.0, -1.0), 2.4, PI, TAU * 0.9, 6, COL_WARN, 1.2)
			else:
				canvas.draw_rect(badge_rect, Color("#384757", 0.75), false, 1.0)
				var out_res: String = _resolve_recipe_primary_output(rec_id)
				_draw_resource_icon(canvas, badge_pos, out_res, 8.0)

		# Building warning pills (DESIGN.md §7.3)
		var warnings: Array[String] = world.get_building_warnings(eid)
		if not warnings.is_empty():
			var pill_y: float = rect.position.y - 4.0
			var start_x: float = rect.get_center().x - float(warnings.size() - 1) * 7.0
			for i: int in range(warnings.size()):
				var w_code: String = warnings[i]
				_draw_warning_pill(canvas, Vector2(start_x + float(i) * 14.0, pill_y), w_code)

	_draw_queued_blueprints(canvas, cull)


func _draw_queued_blueprints(canvas: CanvasItem, cull: Rect2) -> void:
	if world == null or not world.has_method("get_build_queue_snapshot"):
		return
	var queue: Array = world.call("get_build_queue_snapshot") as Array
	if queue.is_empty():
		return
	var queue_lookup: Dictionary = TopologyResolver.build_queue_lookup(world)
	for plan_var: Variant in queue:
		var plan: Dictionary = plan_var as Dictionary
		var action: String = str(plan.get("action", ""))
		var origin: Vector2i = plan.get("origin", plan.get("tile", Vector2i.ZERO)) as Vector2i
		var size: Vector2i = plan.get("size", Vector2i.ONE) as Vector2i
		var rect := Rect2(Vector2(origin) * TILE_SIZE, Vector2(size) * TILE_SIZE)
		if not rect.intersects(cull) or not _is_tile_explored_or_visible(origin):
			continue

		var prog: float = float(plan.get("progress", 0.0))
		var total_t: float = maxf(0.01, float(plan.get("total_time_s", 0.25)))
		var ratio: float = clampf(prog / total_t, 0.0, 1.0)

		if action == "build":
			var bid: String = str(plan.get("building_id", ""))
			var dir: int = posmod(int(plan.get("dir", 0)), 4)
			var ghost_tint := Color(0.22, 0.74, 0.97, 0.45)
			canvas.draw_rect(rect, Color(COL_FLUID, 0.18))
			var drawn_atlas: bool = false
			if bid in WALL_ATLAS_BUILDINGS:
				var w_atlas: Texture2D = _load_optional_texture("res://assets/sprites/buildings/%s_atlas.png" % bid)
				if w_atlas != null:
					var w_mask: int = TopologyResolver.resolve_wall_mask(world, origin, true, queue_lookup)
					_draw_4x4_atlas_cell(canvas, w_atlas, w_mask, rect, ghost_tint)
					drawn_atlas = true
			if not drawn_atlas:
				var tex: Texture2D = null
				if bid in ["V1", "V3", "V12"]:
					var b_topo: Dictionary = TopologyResolver.resolve_belt_shape(world, origin, bid, dir, true, queue_lookup)
					var b_shape: String = str(b_topo.get("shape", "straight"))
					if b_shape != "straight":
						tex = _load_optional_texture("res://assets/sprites/buildings/%s_%s.png" % [bid, b_shape])
				elif bid in ["V8a", "V8b", "V13"]:
					var p_topo: Dictionary = TopologyResolver.resolve_pipe_shape(world, origin, bid, dir, str(plan.get("fluid_id", "")), true, queue_lookup)
					var p_shape: String = str(p_topo.get("shape", "straight"))
					if p_shape != "straight":
						tex = _load_optional_texture("res://assets/sprites/buildings/%s_%s.png" % [bid, p_shape])
				if tex == null:
					tex = _get_building_texture(bid, false)
				if tex != null:
					if bid in DIRECTIONAL_SPRITE_BUILDINGS:
						canvas.draw_set_transform(rect.get_center(), float(dir) * PI * 0.5, Vector2.ONE)
						canvas.draw_texture_rect(tex, Rect2(-rect.size * 0.5, rect.size), false, ghost_tint)
						canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
					else:
						canvas.draw_texture_rect(tex, rect, false, ghost_tint)
			canvas.draw_rect(rect, Color(COL_FLUID, 0.85), false, 1.5)
			var dv: Vector2 = _dir_to_vec(dir)
			var def: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary
			var ports: Dictionary = def.get("ports", {}) as Dictionary
			var out_mode: String = str(ports.get("output_mode", ""))
			if not out_mode.is_empty() and out_mode != "none" and out_mode != "pass_through_orthogonal":
				_draw_filled_triangle(canvas, rect.get_center() + dv * (rect.size.x * 0.5 - 5.0), dv, 5.0, Color(COL_FLUID, 0.95))
			if prog > 0.0:
				var scan_t: float = fposmod(_anim_time * 3.0, 1.0)
				var scan_y: float = rect.position.y + scan_t * rect.size.y
				canvas.draw_line(Vector2(rect.position.x + 2.0, scan_y), Vector2(rect.end.x - 2.0, scan_y), Color(COL_FLUID, 0.90), 2.0)
				canvas.draw_rect(Rect2(rect.position.x + 2.0, maxf(rect.position.y, scan_y - 3.0), rect.size.x - 4.0, 6.0), Color(COL_FLUID, 0.22))
				var brk: float = minf(8.0, rect.size.x * 0.25)
				var brk_col := Color(COL_FLUID, 0.95)
				canvas.draw_line(rect.position, rect.position + Vector2(brk, 0.0), brk_col, 2.0)
				canvas.draw_line(rect.position, rect.position + Vector2(0.0, brk), brk_col, 2.0)
				canvas.draw_line(Vector2(rect.end.x, rect.position.y), Vector2(rect.end.x - brk, rect.position.y), brk_col, 2.0)
				canvas.draw_line(Vector2(rect.end.x, rect.position.y), Vector2(rect.end.x, rect.position.y + brk), brk_col, 2.0)
				canvas.draw_line(Vector2(rect.position.x, rect.end.y), Vector2(rect.position.x + brk, rect.end.y), brk_col, 2.0)
				canvas.draw_line(Vector2(rect.position.x, rect.end.y), Vector2(rect.position.x, rect.end.y - brk), brk_col, 2.0)
				canvas.draw_line(rect.end, rect.end - Vector2(brk, 0.0), brk_col, 2.0)
				canvas.draw_line(rect.end, rect.end - Vector2(0.0, brk), brk_col, 2.0)
				var bar_bg := Rect2(rect.position.x + 2.0, rect.end.y - 5.0, rect.size.x - 4.0, 4.0)
				canvas.draw_rect(bar_bg, COL_OUTLINE)
				canvas.draw_rect(Rect2(bar_bg.position, Vector2(bar_bg.size.x * ratio, bar_bg.size.y)), COL_FLUID)
		elif action == "deconstruct":
			var decon_col := COL_ERR
			canvas.draw_rect(rect, Color(decon_col, 0.22))
			canvas.draw_rect(rect, Color(decon_col, 0.88), false, 1.5)
			# Crosshatch lines across footprint
			var step_px: float = 12.0
			var span: float = rect.size.x + rect.size.y
			var d: float = 6.0
			while d < span:
				var p1 := Vector2(rect.position.x + maxf(0.0, d - rect.size.y), rect.position.y + minf(rect.size.y, d))
				var p2 := Vector2(rect.position.x + minf(rect.size.x, d), rect.position.y + maxf(0.0, d - rect.size.x))
				canvas.draw_line(p1, p2, Color(decon_col, 0.65), 1.5)
				var q1 := Vector2(rect.end.x - maxf(0.0, d - rect.size.y), rect.position.y + minf(rect.size.y, d))
				var q2 := Vector2(rect.end.x - minf(rect.size.x, d), rect.position.y + maxf(0.0, d - rect.size.x))
				canvas.draw_line(q1, q2, Color(decon_col, 0.65), 1.5)
				d += step_px
			if prog > 0.0:
				var bar_bg := Rect2(rect.position.x + 2.0, rect.end.y - 5.0, rect.size.x - 4.0, 4.0)
				canvas.draw_rect(bar_bg, COL_OUTLINE)
				canvas.draw_rect(Rect2(bar_bg.position, Vector2(bar_bg.size.x * ratio, bar_bg.size.y)), decon_col)


func _draw_multi_gauge_bars(canvas: CanvasItem, rect: Rect2, ent: Dictionary, specs: Array[Dictionary]) -> void:
	if specs.is_empty():
		return
	var out_buf: Dictionary = ent.get("output_buffer", {}) as Dictionary
	var fill_ratios: Array = ent.get("output_fill_ratios", []) as Array
	var max_buf: float = maxf(1.0, float(ent.get("output_capacity", 20.0)))
	var has_any: bool = false
	var ratios: Array[float] = []
	for i: int in range(specs.size()):
		var sp: Dictionary = specs[i]
		var key: String = str(sp["key"])
		var ratio: float = clampf(float(fill_ratios[i]), 0.0, 1.0) if i < fill_ratios.size() else clampf(float(out_buf.get(key, 0.0)) / max_buf, 0.0, 1.0)
		ratios.append(ratio)
		if ratio > 0.001:
			has_any = true
	if not has_any:
		return

	var count: int = specs.size()
	var gap: float = 2.0
	var inner_w: float = maxf(6.0, rect.size.x - 6.0)
	var seg_w: float = maxf(4.0, (inner_w - gap * float(count - 1)) / float(count))
	var bar_h: float = 3.0
	var base_y: float = rect.end.y - bar_h - 2.0
	var base_x: float = rect.position.x + 3.0
	for i: int in range(count):
		var sp: Dictionary = specs[i]
		var ratio: float = ratios[i]
		var r := Rect2(base_x + float(i) * (seg_w + gap), base_y, seg_w, bar_h)
		canvas.draw_rect(r.grow(1.0), COL_OUTLINE)
		canvas.draw_rect(r, Color("#121821"))
		if ratio > 0.001:
			var fill_w: float = seg_w * ratio
			var col: Color = sp["col"] as Color
			if ratio >= 1.0:
				col = COL_ERR
			elif ratio >= 0.85:
				col = COL_WARN
			canvas.draw_rect(Rect2(r.position.x, r.position.y, fill_w, bar_h), col)


func _draw_warning_pill(canvas: CanvasItem, center: Vector2, w_code: String) -> void:
	var pulse: float = 0.72 + 0.28 * sin(_anim_time * 5.2)
	var border_col: Color = COL_ERR
	var glyph_col: Color = COL_ERR
	match w_code:
		"NO_POWER":
			border_col = COL_ERR
			glyph_col = COL_POWER
		"NO_WATER":
			border_col = COL_ERR
			glyph_col = COL_FLUID
		"NO_FUEL":
			border_col = COL_WARN
			glyph_col = COL_WARN
		"OUTPUT_FULL":
			border_col = COL_WARN
			glyph_col = COL_WARN
		"OVERHEAT":
			border_col = COL_ERR
			glyph_col = COL_ERR
		"ACID_DAMAGE":
			border_col = COL_ERR
			glyph_col = COL_WARN

	var pill := Rect2(center - Vector2(6.0, 6.0), Vector2(12.0, 12.0))
	canvas.draw_rect(pill, Color("#121820", 0.74))
	canvas.draw_rect(pill, Color(border_col, pulse * 0.88), false, 1.0)
	# Crisp miniature symbol inside 12x12 pill
	if w_code == "NO_POWER":
		canvas.draw_line(center + Vector2(1.0, -3.2), center + Vector2(-1.6, 0.0), glyph_col, 1.3)
		canvas.draw_line(center + Vector2(-1.6, 0.0), center + Vector2(1.6, 0.0), glyph_col, 1.3)
		canvas.draw_line(center + Vector2(1.6, 0.0), center + Vector2(-1.0, 3.2), glyph_col, 1.3)
	elif w_code == "NO_WATER":
		canvas.draw_circle(center + Vector2(0.0, 0.8), 2.4, glyph_col)
		canvas.draw_line(center - Vector2(3.2, 3.2), center + Vector2(3.2, 3.2), COL_ERR, 1.3)
	else:
		canvas.draw_line(center - Vector2(0.0, 3.2), center + Vector2(0.0, 0.8), glyph_col, 1.6)
		canvas.draw_circle(center + Vector2(0.0, 2.8), 1.2, glyph_col)


# ==============================================================================
# HDR EMISSIVE PASS (Z=45, Additive Blend)
# ==============================================================================
func _draw_emissive_layer(canvas: CanvasItem) -> void:
	if world == null or capture_hide_entities:
		return
	var cull: Rect2 = _get_cull_rect()

	for ent_var: Variant in world.entities.values():
		var ent: Dictionary = ent_var as Dictionary
		var rect: Rect2 = _entity_world_rect(ent)
		if not rect.intersects(cull) or not _is_entity_revealed(ent):
			continue
		var bid: String = str(ent.get("building_id", ""))
		var eid: int = int(ent.get("entity_id", -1))
		var em_tex: Texture2D = null
		if bid in ["V1", "V3", "V12"]:
			var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
			var dir: int = posmod(int(ent.get("dir", 0)), 4)
			var belt_topo: Dictionary = TopologyResolver.resolve_belt_shape(world, origin, bid, dir)
			var belt_shape: String = str(belt_topo.get("shape", "straight"))
			em_tex = _load_optional_texture("res://assets/sprites/buildings/%s_%s_emissive.png" % [bid, belt_shape])
			if em_tex == null and belt_shape == "straight":
				em_tex = _load_optional_texture("res://assets/sprites/buildings/%s_idle_emissive.png" % bid)
		if em_tex == null:
			em_tex = _load_optional_texture("res://assets/sprites/buildings/%s_emissive.png" % bid)
		if em_tex == null:
			continue

		var is_active: bool = bool(ent.get("is_crafting", ent.get("active", false)))
		var alpha_em: float = 1.0
		if bid in ["C1", "D8", "T11"]:
			alpha_em = 1.0
		elif bid.begins_with("M"):
			alpha_em = 1.0 if is_active else 0.45
		else:
			alpha_em = 1.0 if is_active else 0.65
		if not _is_entity_visible(ent):
			alpha_em = 0.25

		var em_tint := Color(1.12, 1.12, 1.12, alpha_em)
		if bid == "D8":
			var is_overheat: bool = float(ent.get("overheat_timer", 0.0)) > 0.0 or world.get_building_warnings(eid).has("OVERHEAT")
			if is_overheat:
				var pulse_red: float = 0.65 + 0.35 * absf(sin(_anim_time * 8.0))
				em_tint = Color(1.45, 0.42, 0.32, pulse_red)

		if bid in DIRECTIONAL_SPRITE_BUILDINGS:
			var dir: int = posmod(int(ent.get("dir", 0)), 4)
			var center_px: Vector2 = rect.get_center()
			canvas.draw_set_transform(center_px, float(dir) * PI * 0.5, Vector2.ONE)
			canvas.draw_texture_rect(em_tex, Rect2(-rect.size * 0.5, rect.size), false, em_tint)
			canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			canvas.draw_texture_rect(em_tex, rect, false, em_tint)

	# PlayerDrone emissive glow
	if world.drone != null and world.drone.alive and cull.has_point(world.drone.position):
		var pd_em: Texture2D = _load_optional_texture("res://assets/sprites/units/player_drone_emissive.png")
		if pd_em != null:
			var pd_sz: Vector2 = _get_logical_draw_size(pd_em, Vector2(LOGICAL_PLAYER_DRONE_PX, LOGICAL_PLAYER_DRONE_PX))
			canvas.draw_set_transform(world.drone.position, _drone_visual_angle, Vector2.ONE)
			canvas.draw_texture_rect(pd_em, Rect2(-pd_sz * 0.5, pd_sz), false, Color(1.12, 1.12, 1.12, 1.0))
			canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Friendly units, VISIBLE enemies, T11 Hexagonal Shield Domes & projectiles
	if world.combat_system != null:
		var cs: Variant = world.combat_system
		var hdr_unit_tint := Color(1.12, 1.12, 1.12, 1.0)
		for u_var: Variant in _get_combat_array(cs, "get_units_snapshot", "units"):
			var u: Dictionary = u_var as Dictionary
			var pos: Vector2 = u.get("position", Vector2.ZERO) as Vector2
			if not cull.has_point(pos):
				continue
			var tile := Vector2i(int(floor(pos.x / TILE_SIZE)), int(floor(pos.y / TILE_SIZE)))
			if not _is_tile_visible(tile):
				continue
			var uid_str: String = str(u.get("unit_id_str", u.get("type_id", "")))
			if uid_str.is_empty():
				continue
			var u_em: Texture2D = _load_optional_texture("res://assets/sprites/units/%s_emissive.png" % uid_str)
			if u_em != null:
				var uid: int = int(u.get("unit_id", u.get("id", -1)))
				var ang: float = float(_unit_angles.get(uid, 0.0))
				var u_base: float = float(u.get("size_px", 20.0))
				var usz: Vector2 = _get_logical_draw_size(u_em, Vector2(u_base, u_base))
				canvas.draw_set_transform(pos, ang, Vector2.ONE)
				canvas.draw_texture_rect(u_em, Rect2(-usz * 0.5, usz), false, hdr_unit_tint)
				canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		for e_var: Variant in _get_combat_array(cs, "get_enemies_snapshot", "enemies"):
			var e: Dictionary = e_var as Dictionary
			var pos: Vector2 = e.get("position", Vector2.ZERO) as Vector2
			if not cull.has_point(pos):
				continue
			var tile := Vector2i(int(floor(pos.x / TILE_SIZE)), int(floor(pos.y / TILE_SIZE)))
			if not _is_tile_visible(tile):
				continue
			var eid_str: String = str(e.get("enemy_id", ""))
			if eid_str.is_empty():
				continue
			var e_em: Texture2D = _load_optional_texture("res://assets/sprites/units/%s_emissive.png" % eid_str)
			if e_em != null:
				var e_uid: int = int(e.get("uid", -1))
				var ang: float = float(_enemy_angles.get(e_uid, 0.0))
				var e_base: float = float(e.get("size_px", 18.0))
				var esz: Vector2 = _get_logical_draw_size(e_em, Vector2(e_base, e_base))
				canvas.draw_set_transform(pos, ang, Vector2.ONE)
				canvas.draw_texture_rect(e_em, Rect2(-esz * 0.5, esz), false, hdr_unit_tint)
				canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# T11 Hexagonal HDR Shield corner rays & glowing edges
		if cs is Object:
			var db_var: Variant = (cs as Object).get("defense_blocks")
			if db_var is Object:
				var shields_var: Variant = (db_var as Object).get("shields")
				if shields_var is Dictionary:
					var hex_rot: float = _anim_time * 0.12
					for s_eid_var: Variant in (shields_var as Dictionary).keys():
						var s_eid: int = int(s_eid_var)
						if not world.entities.has(s_eid):
							continue
						var s_ent: Dictionary = world.entities[s_eid] as Dictionary
						if not _is_entity_revealed(s_ent):
							continue
						var sh: Dictionary = (shields_var as Dictionary)[s_eid_var] as Dictionary
						var sh_hp: float = float(sh.get("hp", 0.0))
						var sh_max: float = maxf(1.0, float(sh.get("max_hp", 1.0)))
						var sh_rad: float = float(sh.get("radius_px", 320.0))
						if sh_hp <= 0.0 or sh_rad <= 0.0:
							continue
						var sh_center: Vector2 = _entity_world_rect(s_ent).get_center()
						var sh_rect := Rect2(sh_center - Vector2(sh_rad, sh_rad), Vector2(sh_rad * 2.0, sh_rad * 2.0))
						if not sh_rect.intersects(cull):
							continue
						var hp_ratio: float = clampf(sh_hp / sh_max, 0.2, 1.0)
						var hex_pulse: float = 0.72 + 0.28 * sin(_anim_time * 3.0 + float(s_eid) * 0.7)
						var hex_pts: PackedVector2Array = _build_hexagon_points(sh_center, sh_rad, hex_rot, true)
						canvas.draw_polyline(hex_pts, Color(0.29, 0.78, 0.96, 0.30 * hp_ratio * hex_pulse), 2.0)
						var ray_col := Color(0.45, 0.88, 1.12, 0.60 * hp_ratio * hex_pulse)
						for k: int in range(6):
							var pt: Vector2 = hex_pts[k]
							var inward: Vector2 = (sh_center - pt).normalized()
							canvas.draw_line(pt, pt + inward * 12.0, ray_col, 1.5)
							canvas.draw_circle(pt, 2.2, ray_col)

		var enemies_emissive: Array = _get_combat_array(cs, "get_enemies_snapshot", "enemies")
		for e_var: Variant in enemies_emissive:
			var e: Dictionary = e_var as Dictionary
			if str(e.get("enemy_id", "")) != "enemy_portal":
				continue
			var pos: Vector2 = e.get("position", Vector2.ZERO) as Vector2
			if not cull.has_point(pos):
				continue
			var tile := Vector2i(int(floor(pos.x / TILE_SIZE)), int(floor(pos.y / TILE_SIZE)))
			if not _is_tile_visible(tile):
				continue
			var p_rad: float = maxf(16.0, float(e.get("size_px", 28.0)) * 0.65)
			var p_pulse: float = 0.65 + 0.35 * sin(_anim_time * 2.8 + float(int(e.get("uid", 0))) * 1.1)
			canvas.draw_arc(pos, p_rad + 2.0, 0.0, TAU, 24, Color(0.92, 0.42, 0.28, 0.32 * p_pulse), 3.0)
			canvas.draw_circle(pos, p_rad * 0.36, Color(0.95, 0.62, 0.30, 0.26 * p_pulse))

		var projs: Array = _get_combat_array(cs, "get_projectiles_snapshot", "projectiles")
		for p_var: Variant in projs:
			var p: Dictionary = p_var as Dictionary
			var pos: Vector2 = p.get("position", Vector2.ZERO) as Vector2
			if not cull.has_point(pos):
				continue
			var tile := Vector2i(int(floor(pos.x / TILE_SIZE)), int(floor(pos.y / TILE_SIZE)))
			if not _is_tile_visible(tile):
				continue
			var is_drone_proj: bool = bool(p.get("is_player_drone", false)) and not bool(p.get("is_enemy", false))
			var hdr_core := Color(1.12, 1.10, 1.04, 0.85)
			if is_drone_proj:
				var target_pos: Vector2 = p.get("target_pos", pos) as Vector2
				var delta_v: Vector2 = target_pos - pos
				var tracer_dir: Vector2 = delta_v.normalized() if delta_v.length_squared() > 0.001 else Vector2(1.0, 0.0)
				canvas.draw_line(pos - tracer_dir * 6.0, pos + tracer_dir * 2.0, hdr_core, 2.0)
				canvas.draw_circle(pos + tracer_dir * 1.5, 2.0, hdr_core)
			else:
				canvas.draw_circle(pos, 2.2, hdr_core)


func _build_hexagon_points(center: Vector2, radius: float, rot_rad: float, closed: bool) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var count: int = 7 if closed else 6
	for i: int in range(count):
		var a: float = rot_rad + float(i % 6) * (TAU / 6.0)
		pts.append(center + Vector2(cos(a), sin(a)) * radius)
	return pts


# ==============================================================================
# LAYER 2 SHADOWS & AIR LAYER: WIRES, PLAYER DRONE, AIR UNITS (Z=50, Z=60)
# ==============================================================================
func _draw_l2_shadows(canvas: CanvasItem) -> void:
	if world == null or capture_hide_entities:
		return
	var cull: Rect2 = _get_cull_rect()
	var shadow_off := Vector2(4.0, 7.0)

	# Power pole shadows
	for ent_var: Variant in world.entities.values():
		var ent: Dictionary = ent_var as Dictionary
		if int(ent.get("layer", 1)) != SimWorld.Layer.LAYER_AIR:
			continue
		var rect: Rect2 = _entity_world_rect(ent)
		if not rect.intersects(cull) or not _is_entity_revealed(ent):
			continue
		canvas.draw_rect(Rect2(rect.position + shadow_off, rect.size), COL_L2_SHADOW)

	# PlayerDrone shadow
	if world.drone != null and world.drone.alive and cull.has_point(world.drone.position):
		canvas.draw_circle(world.drone.position + shadow_off, 10.0, COL_L2_SHADOW)

	# Air friendly drones & visible air enemy shadows
	if world.combat_system != null:
		for u_var: Variant in _get_combat_array(world.combat_system, "get_units_snapshot", "units"):
			var u: Dictionary = u_var as Dictionary
			if not bool(u.get("is_air", false)):
				continue
			var pos: Vector2 = u.get("position", Vector2.ZERO) as Vector2
			if not cull.has_point(pos):
				continue
			var tile := Vector2i(int(floor(pos.x / TILE_SIZE)), int(floor(pos.y / TILE_SIZE)))
			if not _is_tile_explored_or_visible(tile):
				continue
			canvas.draw_circle(pos + shadow_off, float(u.get("size_px", 18.0)) * 0.45, COL_L2_SHADOW)
		for e_var: Variant in _get_combat_array(world.combat_system, "get_enemies_snapshot", "enemies"):
			var e: Dictionary = e_var as Dictionary
			if not bool(e.get("is_air", false)):
				continue
			var pos: Vector2 = e.get("position", Vector2.ZERO) as Vector2
			if not cull.has_point(pos):
				continue
			var tile := Vector2i(int(floor(pos.x / TILE_SIZE)), int(floor(pos.y / TILE_SIZE)))
			if not _is_tile_visible(tile):
				continue
			canvas.draw_circle(pos + shadow_off, float(e.get("size_px", 20.0)) * 0.45, COL_L2_SHADOW)


func _draw_layer2_air(canvas: CanvasItem) -> void:
	if world == null or capture_hide_entities:
		return
	var cull: Rect2 = _get_cull_rect()
	var eff: int = get_effective_view_mode()

	# 1. Layer 2 Power Poles & Diodes (D2a, D2b, D4) + Power Wires
	if not capture_hide_wires:
		_draw_power_network_wires(canvas, cull, eff)
	_draw_power_network_nodes(canvas, cull, eff)

	# 2. PlayerDrone (22x22 rounded shuttle, 2 claws, NO weapon barrel)
	if world.drone != null and world.drone.alive and cull.has_point(world.drone.position):
		_draw_player_drone(canvas)

	# 3. Combat air drones, air enemies, projectiles & T11 shield domes
	if world.combat_system != null:
		_draw_combat_actors(canvas, cull, true)


func _draw_power_network(canvas: CanvasItem, cull: Rect2, eff: int) -> void:
	if not capture_hide_wires:
		_draw_power_network_wires(canvas, cull, eff)
	_draw_power_network_nodes(canvas, cull, eff)


func _is_pole_selected_or_hovered() -> bool:
	if selected_building_id in POWER_POLE_IDS:
		return true
	if world == null:
		return false
	if selected_entity_id != -1 and world.entities.has(selected_entity_id):
		var s_bid: String = str((world.entities[selected_entity_id] as Dictionary).get("building_id", ""))
		if s_bid in POWER_POLE_IDS:
			return true
	if camera != null and is_inside_tree():
		var vp: Viewport = get_viewport()
		if vp != null and world.grid != null:
			var h_tile: Vector2i = camera.screen_to_tile(vp.get_mouse_position())
			if world.grid.in_bounds(h_tile):
				var air_eid: int = world.grid.get_entity_at(h_tile, SimWorld.Layer.LAYER_AIR)
				if air_eid != -1 and world.entities.has(air_eid):
					var h_bid: String = str((world.entities[air_eid] as Dictionary).get("building_id", ""))
					if h_bid in POWER_POLE_IDS:
						return true
	return false


func _draw_catenary_copper_wire(canvas: CanvasItem, p1: Vector2, p2: Vector2, alpha: float, width: float) -> void:
	var dist: float = p1.distance_to(p2)
	if dist <= 1.0:
		return
	var sag: float = clampf(dist * 0.075, 2.5, 14.0)
	var ctrl: Vector2 = (p1 + p2) * 0.5 + Vector2(0.0, sag)
	var segs: int = 8
	var pts := PackedVector2Array()
	for s: int in range(segs + 1):
		var t: float = float(s) / float(segs)
		var inv: float = 1.0 - t
		pts.append(p1 * (inv * inv) + ctrl * (2.0 * inv * t) + p2 * (t * t))
	canvas.draw_polyline(pts, Color(COL_COPPER_WIRE, alpha), width)
	# Subtle top copper highlight strand for clockwork definition
	var hi_pts := PackedVector2Array()
	for pt: Vector2 in pts:
		hi_pts.append(pt + Vector2(0.0, -0.6))
	canvas.draw_polyline(hi_pts, Color(COL_COPPER_WIRE_HI, alpha * 0.52), maxf(0.8, width * 0.5))


func _draw_power_network_wires(canvas: CanvasItem, cull: Rect2, eff: int) -> void:
	var pole_focused: bool = (eff == ViewMode.POWER_GRID) or _is_pole_selected_or_hovered()
	var wire_alpha: float = 0.36
	var wire_width: float = 1.2
	if eff == ViewMode.PIPE_XRAY:
		wire_alpha = 0.16
	elif eff == ViewMode.POWER_GRID:
		wire_alpha = 0.90
		wire_width = 1.8
	elif pole_focused:
		wire_alpha = 0.58
		wire_width = 1.4

	var links: Array[Dictionary] = _get_power_links()
	for lnk: Dictionary in links:
		var from_bid: String = str(lnk.get("from_bid", ""))
		var to_bid: String = str(lnk.get("to_bid", ""))
		var is_pole_to_pole: bool = (from_bid in POWER_POLE_IDS) and (to_bid in POWER_POLE_IDS)
		# In DEFAULT mode (when no pole is selected/hovered), draw ONLY Pole <-> Pole catenary copper curves
		if not pole_focused and not is_pole_to_pole:
			continue
		var p1: Vector2 = lnk["a"] as Vector2
		var p2: Vector2 = lnk["b"] as Vector2
		var seg_rect: Rect2 = Rect2(p1, Vector2.ZERO).expand(p2).grow(20.0)
		if not seg_rect.intersects(cull):
			continue
		var lnk_alpha: float = wire_alpha if is_pole_to_pole else (wire_alpha * 0.72)
		_draw_catenary_copper_wire(canvas, p1, p2, lnk_alpha, wire_width)


func _draw_power_network_nodes(canvas: CanvasItem, cull: Rect2, eff: int) -> void:
	var wire_alpha: float = 0.36 if eff == ViewMode.DEFAULT else (0.90 if eff == ViewMode.POWER_GRID else 0.20)
	# Draw D2a, D2b, D4 structures + coverage rings in POWER_GRID mode
	for ent_var: Variant in world.entities.values():
		var ent: Dictionary = ent_var as Dictionary
		if int(ent.get("layer", 1)) != SimWorld.Layer.LAYER_AIR:
			continue
		var rect: Rect2 = _entity_world_rect(ent)
		if not rect.intersects(cull) or not _is_entity_revealed(ent):
			continue
		var bid: String = str(ent.get("building_id", ""))
		var c: Vector2 = rect.get_center()
		var dir: int = posmod(int(ent.get("dir", 0)), 4)
		var mode_s: String = str(ent.get("mode", "diode"))
		var is_active_node: bool = (bid != "D4") or (mode_s != "switch_off")
		var tex: Texture2D = _get_building_texture(bid, is_active_node)
		var eid: int = int(ent.get("entity_id", -1))
		var flash_ratio: float = _get_entity_flash_ratio(eid)

		if tex != null:
			if bid == "D4":
				var tint: Color = Color(1.0, 0.55, 0.55, 1.0) if mode_s == "switch_off" else Color.WHITE
				var rot_rad: float = float(dir) * PI * 0.5 if mode_s == "diode" else 0.0
				var rot_rect := Rect2(-rect.size * 0.5, rect.size)
				canvas.draw_set_transform(c, rot_rad, Vector2.ONE)
				canvas.draw_texture_rect(tex, rot_rect, false, tint)
				canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				if mode_s != "diode":
					canvas.draw_circle(c, 3.5, COL_OK if mode_s == "switch_on" else COL_ERR)
			else:
				canvas.draw_texture_rect(tex, rect, false)
		elif bid == "D2a":
			# 1x1 Power Pole: Nordic slate post + copper insulators
			canvas.draw_rect(Rect2(c - Vector2(5, 5), Vector2(10, 10)), COL_OUTLINE)
			canvas.draw_rect(Rect2(c - Vector2(4, 4), Vector2(8, 8)), Color("#4E5B69"))
			canvas.draw_circle(c + Vector2(-4, -3), 2.5, COL_COPPER_WIRE)
			canvas.draw_circle(c + Vector2(4, 3), 2.5, COL_COPPER_WIRE)
		elif bid == "D2b":
			# 2x2 Transmission Tower: X lattice + copper insulators + ring
			canvas.draw_rect(rect.grow(-6.0), COL_OUTLINE, false, 2.0)
			canvas.draw_line(rect.position + Vector2(8, 8), rect.end - Vector2(8, 8), Color("#82919E"), 2.5)
			canvas.draw_line(rect.position + Vector2(rect.size.x - 8, 8), rect.position + Vector2(8, rect.size.y - 8), Color("#82919E"), 2.5)
			for off: Vector2 in [Vector2(-14, -14), Vector2(14, -14), Vector2(-14, 14), Vector2(14, 14)]:
				canvas.draw_circle(c + off, 3.5, COL_COPPER_WIRE)
			canvas.draw_arc(c, 12.0, 0.0, TAU, 16, Color(COL_COPPER_WIRE, wire_alpha), 1.5)
		elif bid == "D4":
			# 1x1 Switch & One-Way Diode
			canvas.draw_rect(Rect2(c - Vector2(9, 9), Vector2(18, 18)), COL_OUTLINE)
			var body_c: Color = COL_ERR if mode_s == "switch_off" else Color("#27303A")
			canvas.draw_rect(Rect2(c - Vector2(8, 8), Vector2(16, 16)), body_c)
			if mode_s == "diode":
				_draw_filled_triangle(canvas, c, _dir_to_vec(dir), 5.0, COL_COPPER_WIRE)
			else:
				canvas.draw_circle(c, 4.0, COL_OK if mode_s == "switch_on" else COL_ERR)

		if eff == ViewMode.POWER_GRID:
			var def: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary
			var p_rad: float = float(def.get("power_range_tiles", 6.0)) * TILE_SIZE
			canvas.draw_arc(c, p_rad, 0.0, TAU, 40, Color(COL_COPPER_WIRE, 0.42), 1.0)


func _get_power_links() -> Array[Dictionary]:
	if world.has_method("get_power_links_snapshot"):
		var raw_links: Array = world.call("get_power_links_snapshot") as Array
		var resolved: Array[Dictionary] = []
		for lnk_var: Variant in raw_links:
			var lnk: Dictionary = lnk_var as Dictionary
			var from_eid: int = int(lnk.get("from_eid", -1))
			var to_eid: int = int(lnk.get("to_eid", -1))
			var from_bid: String = str(lnk.get("from_bid", ""))
			var to_bid: String = str(lnk.get("to_bid", ""))
			if from_bid.is_empty() and from_eid != -1 and world.entities.has(from_eid):
				from_bid = str((world.entities[from_eid] as Dictionary).get("building_id", ""))
			if to_bid.is_empty() and to_eid != -1 and world.entities.has(to_eid):
				to_bid = str((world.entities[to_eid] as Dictionary).get("building_id", ""))
			if lnk.has("a") and lnk.has("b"):
				var item: Dictionary = lnk.duplicate()
				item["from_bid"] = from_bid
				item["to_bid"] = to_bid
				resolved.append(item)
			elif lnk.has("from") and lnk.has("to"):
				var ta: Vector2i = lnk["from"] as Vector2i
				var tb: Vector2i = lnk["to"] as Vector2i
				resolved.append({
					"a": (Vector2(ta) + Vector2(0.5, 0.5)) * TILE_SIZE,
					"b": (Vector2(tb) + Vector2(0.5, 0.5)) * TILE_SIZE,
					"from_bid": from_bid,
					"to_bid": to_bid,
					"from_eid": from_eid,
					"to_eid": to_eid,
				})
		return resolved

	# Fallback visual graph between D2a/D2b/D4 nodes within wire_connect_range_tiles
	if _cached_power_entity_count == world.entities.size():
		return _cached_power_links
	_cached_power_entity_count = world.entities.size()
	_cached_power_links.clear()

	var nodes: Array[Dictionary] = []
	for ent_var: Variant in world.entities.values():
		var ent: Dictionary = ent_var as Dictionary
		var bid: String = str(ent.get("building_id", ""))
		if bid in ["D2a", "D2b", "D4", "D1", "D3", "D5", "D6", "D7", "D8"]:
			var def: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary
			var range_tiles: float = float(def.get("wire_connect_range_tiles", 8.0))
			nodes.append({
				"bid": bid,
				"pos": _entity_world_rect(ent).get_center(),
				"range_px": range_tiles * TILE_SIZE,
				"is_pole": bid in POWER_POLE_IDS,
			})

	for i: int in range(nodes.size()):
		var na: Dictionary = nodes[i]
		if not bool(na["is_pole"]):
			continue
		for j: int in range(i + 1, nodes.size()):
			var nb: Dictionary = nodes[j]
			var max_r: float = maxf(float(na["range_px"]), float(nb["range_px"]))
			var pa: Vector2 = na["pos"] as Vector2
			var pb: Vector2 = nb["pos"] as Vector2
			if pa.distance_to(pb) <= max_r:
				_cached_power_links.append({
					"a": pa,
					"b": pb,
					"from_bid": str(na["bid"]),
					"to_bid": str(nb["bid"]),
				})

	return _cached_power_links


func _draw_player_drone(canvas: CanvasItem) -> void:
	var pos: Vector2 = world.drone.position
	var recently_fired: bool = world.drone.last_fired_tick >= 0 and (world.tick_count - world.drone.last_fired_tick) <= 20
	if recently_fired:
		_drone_visual_angle = world.drone.last_aim_angle
	elif world.drone.move_dir.length_squared() > 0.01:
		_drone_visual_angle = world.drone.move_dir.angle()

	var rot: float = _drone_visual_angle
	var fwd: Vector2 = Vector2.from_angle(rot)
	var perp := Vector2(-fwd.y, fwd.x)

	# 1. Mining beam is rendered by MiningOrbVfx (Z=63) with 3-layer HDR laser & energy packets.

	# 2. Welding / Deconstruct beam (#38BDF8 / #FF6B6B) to active_build_plan_id when in range
	var active_pid: int = world.drone.active_build_plan_id
	if active_pid > 0:
		for plan: Dictionary in world.drone.build_queue:
			if int(plan.get("plan_id", -1)) != active_pid:
				continue
			var p_origin: Vector2i = plan.get("origin", plan.get("tile", Vector2i(-1, -1))) as Vector2i
			var p_size: Vector2i = plan.get("size", Vector2i.ONE) as Vector2i
			if p_origin.x >= 0 and p_origin.y >= 0:
				var target_px: Vector2 = (Vector2(p_origin) + Vector2(p_size) * 0.5) * TILE_SIZE
				if pos.distance_to(target_px) <= PlayerDrone.BUILD_RANGE_TILES * TILE_SIZE or world.drone.is_in_build_range(p_origin):
					var is_decon: bool = str(plan.get("action", "")) == "deconstruct"
					var beam_col: Color = COL_ERR if is_decon else COL_BELT_PULSE
					var beam_start: Vector2 = pos + fwd * 8.0
					var beam_delta: Vector2 = target_px - beam_start
					var beam_len: float = beam_delta.length()
					if beam_len > 1.0:
						var beam_dir: Vector2 = beam_delta / beam_len
						# Translucent cyber outer sheath + crisp inner laser core
						canvas.draw_line(beam_start, target_px, Color(beam_col.r, beam_col.g, beam_col.b, 0.22), 6.0)
						canvas.draw_line(beam_start, target_px, Color(beam_col.r, beam_col.g, beam_col.b, 0.68), 2.2)
						canvas.draw_line(beam_start, target_px, Color(0.95, 1.0, 1.0, 0.85), 0.9)
						# Animated traveling energy packet ticks along the beam
						var pk_phase: float = fposmod(_anim_time * (2.6 if is_decon else 2.0), 1.0)
						for pk_i: int in range(3):
							var t: float = fposmod(pk_phase + float(pk_i) / 3.0, 1.0)
							if is_decon:
								t = 1.0 - t
							var pk_p: Vector2 = beam_start + beam_dir * (beam_len * t)
							canvas.draw_circle(pk_p, 2.2, Color(beam_col.r, beam_col.g, beam_col.b, 0.82))
					# Hollow cyber diamond lock reticle on target
					var dr: float = 5.5 + sin(_anim_time * 12.0) * 1.4
					var dpts := PackedVector2Array([
						target_px + Vector2(0.0, -dr),
						target_px + Vector2(dr, 0.0),
						target_px + Vector2(0.0, dr),
						target_px + Vector2(-dr, 0.0),
						target_px + Vector2(0.0, -dr),
					])
					canvas.draw_polyline(dpts, Color(beam_col.r, beam_col.g, beam_col.b, 0.88), 1.4)
					canvas.draw_circle(target_px, 2.5, Color(beam_col.r, beam_col.g, beam_col.b, 0.70))
			break

	# 3. Muzzle flash (#56CCF2) within 4 ticks of firing
	var ticks_since_fire: int = world.tick_count - world.drone.last_fired_tick
	if world.drone.last_fired_tick >= 0 and ticks_since_fire >= 0 and ticks_since_fire <= 4:
		var flash_alpha: float = 1.0 - float(ticks_since_fire) * 0.20
		var aim_fwd: Vector2 = Vector2.from_angle(world.drone.last_aim_angle)
		var muzzle_pos: Vector2 = pos + aim_fwd * 12.0
		canvas.draw_circle(muzzle_pos, 5.5, Color(COL_DRONE_CORE, flash_alpha * 0.75))
		canvas.draw_circle(muzzle_pos, 2.5, Color(1.0, 1.0, 1.0, flash_alpha))

	# 4. Rotated player_drone.png sprite (points East at 0 rad)
	var tex: Texture2D = _load_optional_texture("res://assets/sprites/units/player_drone.png")
	if tex != null:
		var tex_size: Vector2 = _get_logical_draw_size(tex, Vector2(LOGICAL_PLAYER_DRONE_PX, LOGICAL_PLAYER_DRONE_PX))
		canvas.draw_set_transform(pos, rot, Vector2.ONE)
		canvas.draw_texture_rect(tex, Rect2(-tex_size * 0.5, tex_size), false)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return

	# Procedural 22x22 rounded scout shuttle + 2 front claws + #56CCF2 core light
	canvas.draw_circle(pos, 11.0, COL_OUTLINE)
	canvas.draw_circle(pos, 9.5, Color("#CBD5E1"))
	canvas.draw_circle(pos - fwd * 2.0, 6.5, Color("#475569"))
	var claw_l: Vector2 = pos + fwd * 7.0 + perp * 5.0
	var claw_r: Vector2 = pos + fwd * 7.0 - perp * 5.0
	canvas.draw_line(claw_l, claw_l + fwd * 5.0 - perp * 1.5, COL_WARN, 2.0)
	canvas.draw_line(claw_r, claw_r + fwd * 5.0 + perp * 1.5, COL_WARN, 2.0)
	canvas.draw_circle(pos, 4.0, COL_DRONE_CORE)
	canvas.draw_circle(pos, 2.0, Color("#F8FAFC"))


func _draw_combat_actors(canvas: CanvasItem, cull: Rect2, air_pass: bool, pass_mode: String = "all") -> void:
	var cs: Variant = world.combat_system
	if cs == null:
		return
	var draw_unshaded: bool = (pass_mode == "all" or pass_mode == "unshaded")
	var draw_sprites: bool = (pass_mode == "all" or pass_mode == "sprites")

	# Friendly RTS units
	var units_list: Array = _get_combat_array(cs, "get_units_snapshot", "units")
	for u_var: Variant in units_list:
		var u: Dictionary = u_var as Dictionary
		var is_air: bool = bool(u.get("is_air", false))
		if is_air != air_pass:
			continue
		var pos: Vector2 = u.get("position", Vector2.ZERO) as Vector2
		if not cull.has_point(pos):
			continue
		var uid: int = int(u.get("unit_id", u.get("id", -1)))
		var u_flash: float = _get_unit_flash_ratio(uid)
		var uid_str: String = str(u.get("unit_id_str", u.get("type_id", "")))
		var u_ang: float = float(_unit_angles.get(uid, 0.0))
		var u_base: float = float(u.get("size_px", 20.0))
		if draw_unshaded and (uid_str in NAVAL_UNIT_IDS):
			_draw_naval_wake(canvas, pos, u_ang, u_base, uid)
		var u_tex: Texture2D = _load_optional_texture("res://assets/sprites/units/%s.png" % uid_str) if not uid_str.is_empty() else null
		if u_tex != null:
			if draw_sprites:
				var sz: Vector2 = _get_logical_draw_size(u_tex, Vector2(u_base, u_base))
				var ur := Rect2(-sz * 0.5, sz)
				canvas.draw_set_transform(pos, u_ang, Vector2.ONE)
				canvas.draw_texture_rect(u_tex, ur, false)
				canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			continue
		if not draw_unshaded:
			continue
		var size_px: float = float(u.get("size_px", 20.0))
		var half: float = size_px * 0.5
		canvas.draw_rect(Rect2(pos - Vector2(half + 1, half + 1), Vector2(size_px + 2, size_px + 2)), COL_OUTLINE)
		canvas.draw_rect(Rect2(pos - Vector2(half, half), Vector2(size_px, size_px)), COL_FLUID)
		canvas.draw_circle(pos, half * 0.45, COL_WARN)
		if u_flash > 0.0:
			canvas.draw_rect(Rect2(pos - Vector2(half, half), Vector2(size_px, size_px)), Color(HIT_FLASH_TINT.r, HIT_FLASH_TINT.g, HIT_FLASH_TINT.b, HIT_FLASH_MAX_ALPHA * u_flash))

	# Enemy units — HIDDEN outside FogState.VISIBLE (DESIGN.md §6.2)
	var enemies_list: Array = _get_combat_array(cs, "get_enemies_snapshot", "enemies")
	for e_var: Variant in enemies_list:
		var e: Dictionary = e_var as Dictionary
		var is_air: bool = bool(e.get("is_air", false))
		if is_air != air_pass:
			continue
		var pos: Vector2 = e.get("position", Vector2.ZERO) as Vector2
		if not cull.has_point(pos):
			continue
		var tile := Vector2i(int(floor(pos.x / TILE_SIZE)), int(floor(pos.y / TILE_SIZE)))
		if not _is_tile_visible(tile):
			continue
		var eid_str: String = str(e.get("enemy_id", ""))
		var e_uid: int = int(e.get("uid", -1))
		var e_flash: float = _get_enemy_flash_ratio(e_uid)
		var e_ang: float = float(_enemy_angles.get(e_uid, 0.0))
		var e_base: float = float(e.get("size_px", 18.0))
		if draw_unshaded:
			if eid_str in NAVAL_UNIT_IDS:
				_draw_naval_wake(canvas, pos, e_ang, e_base, e_uid)
			elif eid_str == "enemy_portal":
				_draw_enemy_portal_ring(canvas, pos, maxf(14.0, e_base * 0.58), e_uid)
		var e_tex: Texture2D = _load_optional_texture("res://assets/sprites/units/%s.png" % eid_str) if not eid_str.is_empty() else null
		if e_tex != null:
			if draw_sprites:
				var esz: Vector2 = _get_logical_draw_size(e_tex, Vector2(e_base, e_base))
				var er := Rect2(-esz * 0.5, esz)
				canvas.draw_set_transform(pos, e_ang, Vector2.ONE)
				canvas.draw_texture_rect(e_tex, er, false)
				canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			continue
		if not draw_unshaded:
			continue
		if eid_str == "enemy_portal":
			var p_half: float = maxf(12.0, e_base * 0.5)
			canvas.draw_circle(pos, p_half + 1.5, COL_OUTLINE)
			canvas.draw_circle(pos, p_half, Color("#3A1A22"))
			canvas.draw_circle(pos, p_half * 0.62, Color("#C85E54"))
			canvas.draw_circle(pos, p_half * 0.30, Color("#EB9C49"))
			if e_flash > 0.0:
				canvas.draw_circle(pos, p_half, Color(HIT_FLASH_TINT.r, HIT_FLASH_TINT.g, HIT_FLASH_TINT.b, HIT_FLASH_MAX_ALPHA * e_flash))
			continue
		var size_px: float = float(e.get("size_px", 18.0))
		var half: float = size_px * 0.5
		canvas.draw_circle(pos, half + 1.0, COL_OUTLINE)
		canvas.draw_circle(pos, half, Color("#C0392B"))
		canvas.draw_circle(pos, half * 0.45, Color("#2B1B24"))
		if e_flash > 0.0:
			canvas.draw_circle(pos, half, Color(HIT_FLASH_TINT.r, HIT_FLASH_TINT.g, HIT_FLASH_TINT.b, HIT_FLASH_MAX_ALPHA * e_flash))

	# Projectiles & T11 Shield Domes (Layer 2 air pass)
	if air_pass:
		if cs is Object:
			var db_var: Variant = (cs as Object).get("defense_blocks")
			if db_var is Object:
				var shields_var: Variant = (db_var as Object).get("shields")
				if shields_var is Dictionary:
					for s_eid_var: Variant in (shields_var as Dictionary).keys():
						var s_eid: int = int(s_eid_var)
						if not world.entities.has(s_eid):
							continue
						var s_ent: Dictionary = world.entities[s_eid] as Dictionary
						if not _is_entity_revealed(s_ent):
							continue
						var sh: Dictionary = (shields_var as Dictionary)[s_eid_var] as Dictionary
						var sh_hp: float = float(sh.get("hp", 0.0))
						var sh_max: float = maxf(1.0, float(sh.get("max_hp", 1.0)))
						var sh_rad: float = float(sh.get("radius_px", 320.0))
						if sh_hp <= 0.0 or sh_rad <= 0.0:
							continue
						var sh_center: Vector2 = _entity_world_rect(s_ent).get_center()
						var sh_rect := Rect2(sh_center - Vector2(sh_rad, sh_rad), Vector2(sh_rad * 2.0, sh_rad * 2.0))
						if not sh_rect.intersects(cull):
							continue
						var hp_ratio: float = clampf(sh_hp / sh_max, 0.2, 1.0)
						var hex_rot: float = _anim_time * 0.12
						var pulse_sh: float = 0.82 + 0.18 * sin(_anim_time * 3.0 + float(s_eid) * 0.7)
						var hex_fill: PackedVector2Array = _build_hexagon_points(sh_center, sh_rad, hex_rot, false)
						var hex_border: PackedVector2Array = _build_hexagon_points(sh_center, sh_rad, hex_rot, true)
						var hex_inner: PackedVector2Array = _build_hexagon_points(sh_center, sh_rad * 0.91, -hex_rot * 1.4, true)
						var hex_mid: PackedVector2Array = _build_hexagon_points(sh_center, sh_rad * (0.48 + 0.16 * fposmod(_anim_time * 0.28, 1.0)), hex_rot * 0.5, true)
						canvas.draw_colored_polygon(hex_fill, Color(COL_FLUID, 0.065 * hp_ratio))
						canvas.draw_polyline(hex_border, Color(COL_BELT_PULSE, 0.58 * hp_ratio * pulse_sh), 1.8)
						canvas.draw_polyline(hex_inner, Color(COL_FLUID, 0.26 * hp_ratio), 1.1)
						canvas.draw_polyline(hex_mid, Color(COL_BELT_PULSE, 0.18 * hp_ratio * (1.0 - fposmod(_anim_time * 0.28, 1.0))), 1.0)
						# Procedural hex-grid lattice spokes & animated facet edge accents
						var spoke_col := Color(COL_BELT_PULSE, 0.14 * hp_ratio * pulse_sh)
						var edge_pulse_col := Color(COL_BELT_PULSE, 0.44 * hp_ratio * pulse_sh)
						var scan_phase: float = fposmod(_anim_time * 0.45, 1.0)
						for k: int in range(6):
							var p_outer: Vector2 = hex_border[k]
							var p_next: Vector2 = hex_border[k + 1]
							var p_inner: Vector2 = hex_inner[k]
							canvas.draw_line(p_outer, p_inner, spoke_col, 1.0)
							# Scrolling luminous pulse segment along each hex shell edge
							var t0: float = scan_phase * 0.65
							var t1: float = minf(1.0, t0 + 0.28)
							canvas.draw_line(p_outer.lerp(p_next, t0), p_outer.lerp(p_next, t1), edge_pulse_col, 2.2)

		var enemies_emissive: Array = _get_combat_array(cs, "get_enemies_snapshot", "enemies")
		for e_var: Variant in enemies_emissive:
			var e: Dictionary = e_var as Dictionary
			if str(e.get("enemy_id", "")) != "enemy_portal":
				continue
			var pos: Vector2 = e.get("position", Vector2.ZERO) as Vector2
			if not cull.has_point(pos):
				continue
			var tile := Vector2i(int(floor(pos.x / TILE_SIZE)), int(floor(pos.y / TILE_SIZE)))
			if not _is_tile_visible(tile):
				continue
			var p_rad: float = maxf(16.0, float(e.get("size_px", 28.0)) * 0.65)
			var p_pulse: float = 0.65 + 0.35 * sin(_anim_time * 2.8 + float(int(e.get("uid", 0))) * 1.1)
			canvas.draw_arc(pos, p_rad + 2.0, 0.0, TAU, 24, Color(0.92, 0.42, 0.28, 0.32 * p_pulse), 3.0)
			canvas.draw_circle(pos, p_rad * 0.36, Color(0.95, 0.62, 0.30, 0.26 * p_pulse))

		var projs: Array = _get_combat_array(cs, "get_projectiles_snapshot", "projectiles")
		for p_var: Variant in projs:
			var p: Dictionary = p_var as Dictionary
			var pos: Vector2 = p.get("position", Vector2.ZERO) as Vector2
			if not cull.has_point(pos):
				continue
			var tile := Vector2i(int(floor(pos.x / TILE_SIZE)), int(floor(pos.y / TILE_SIZE)))
			var is_enemy: bool = bool(p.get("is_enemy", false))
			if is_enemy and not _is_tile_visible(tile):
				continue
			var is_drone_proj: bool = bool(p.get("is_player_drone", false))
			if is_drone_proj and not is_enemy:
				var target_pos: Vector2 = p.get("target_pos", pos) as Vector2
				var delta_v: Vector2 = target_pos - pos
				var tracer_dir: Vector2 = delta_v.normalized() if delta_v.length_squared() > 0.001 else Vector2(1.0, 0.0)
				canvas.draw_line(pos - tracer_dir * 8.0, pos + tracer_dir * 2.0, COL_OUTLINE, 4.0)
				canvas.draw_line(pos - tracer_dir * 7.5, pos + tracer_dir * 2.0, COL_DRONE_CORE, 2.5)
				canvas.draw_circle(pos + tracer_dir * 1.5, 1.5, Color("#F8FAFC"))
			else:
				var col: Color = COL_ERR if is_enemy else COL_POWER
				canvas.draw_circle(pos, 3.0, COL_OUTLINE)
				canvas.draw_circle(pos, 2.0, col)


func _get_combat_array(cs: Variant, method_name: String, prop_name: String) -> Array:
	if cs is Object:
		var obj: Object = cs as Object
		if obj.has_method(method_name):
			var res: Variant = obj.call(method_name)
			if res is Array:
				return res as Array
		var prop_val: Variant = obj.get(prop_name)
		if prop_val is Array:
			return prop_val as Array
		elif prop_val is Dictionary:
			return (prop_val as Dictionary).values()
	return []


# ==============================================================================
# RESOURCE SILHOUETTES & TEXTURE CACHE
# ==============================================================================
func _draw_resource_icon(canvas: CanvasItem, center: Vector2, resource_id: String, size_px: float, tint: Color = Color.WHITE) -> void:
	var tex: Texture2D = null
	if size_px <= 16.0:
		tex = _load_optional_texture("res://assets/icons/resources/%s_belt.png" % resource_id)
	if tex == null:
		tex = _load_optional_texture("res://assets/icons/resources/%s.png" % resource_id)
	var half: float = size_px * 0.5
	if tex != null:
		canvas.draw_texture_rect(tex, Rect2(center - Vector2(half, half), Vector2(size_px, size_px)), false, tint)
		return

	var col: Color = _get_resource_color(resource_id) if tint == Color.WHITE else tint
	if tint == Color.WHITE:
		canvas.draw_rect(Rect2(center - Vector2(half + 1.0, half + 1.0), Vector2(size_px + 2.0, size_px + 2.0)), COL_OUTLINE)
	if resource_id == "steel":
		# H-beam silhouette (distinct from iron ingot)
		canvas.draw_rect(Rect2(center - Vector2(half, half), Vector2(size_px, 3.0)), col)
		canvas.draw_rect(Rect2(center + Vector2(-half, half - 3.0), Vector2(size_px, 3.0)), col)
		canvas.draw_rect(Rect2(center - Vector2(1.5, half), Vector2(3.0, size_px)), col)
	elif resource_id == "tin_ore" or resource_id == "tin_ingot":
		# 3 bright round pebbles
		canvas.draw_circle(center + Vector2(-2.5, 2.0), 2.5, col)
		canvas.draw_circle(center + Vector2(2.5, 2.0), 2.5, col)
		canvas.draw_circle(center + Vector2(0.0, -2.5), 2.5, col)
	elif resource_id == "copper_wire" or resource_id == "lubricant":
		canvas.draw_arc(center, half - 1.0, 0.0, TAU, 12, col, 2.5)
	elif resource_id in ["water", "coolant", "acid", "crude_oil", "liquid_fuel"]:
		canvas.draw_circle(center, half - 0.5, col)
	else:
		canvas.draw_rect(Rect2(center - Vector2(half, half), Vector2(size_px, size_px)), col)
		canvas.draw_rect(Rect2(center - Vector2(half, half), Vector2(half, half)), col.lightened(0.25))


func _get_resource_color(resource_id: String) -> Color:
	if resource_id == "water":
		return COL_WATER_PIPE
	if world != null and world.resources_by_id.has(resource_id):
		var r: Dictionary = world.resources_by_id[resource_id] as Dictionary
		var hex_s: String = str(r.get("color_hex", ""))
		if not hex_s.is_empty():
			return Color(hex_s)
	return Color("#9AA0A6")


func _resolve_recipe_primary_output(recipe_id: String) -> String:
	if world != null and world.recipes_by_id.has(recipe_id):
		var rec: Dictionary = world.recipes_by_id[recipe_id] as Dictionary
		var outs: Array = rec.get("outputs", []) as Array
		if not outs.is_empty():
			var first: Dictionary = outs[0] as Dictionary
			return str(first.get("resource_id", ""))
	return ""


func _get_entity_flash_ratio(eid: int) -> float:
	if eid == -1 or not _hit_flash_entities.has(eid):
		return 0.0
	return clampf(float(_hit_flash_entities[eid]) / HIT_FLASH_DURATION_S, 0.0, 1.0)


func _get_enemy_flash_ratio(uid: int) -> float:
	if uid == -1 or not _hit_flash_enemies.has(uid):
		return 0.0
	return clampf(float(_hit_flash_enemies[uid]) / HIT_FLASH_DURATION_S, 0.0, 1.0)


func _get_unit_flash_ratio(uid: int) -> float:
	if uid == -1 or not _hit_flash_units.has(uid):
		return 0.0
	return clampf(float(_hit_flash_units[uid]) / HIT_FLASH_DURATION_S, 0.0, 1.0)


func _load_hit_flash_shader() -> Shader:
	var path: String = "res://src/render/hit_flash.gdshader"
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
	push_warning("WorldRenderer: hit_flash.gdshader could not be loaded.")
	return null


func _ensure_hit_flash_pool() -> void:
	if _flash_pool_root != null and is_instance_valid(_flash_pool_root):
		return
	_flash_pool_root = Node2D.new()
	_flash_pool_root.name = "GpuHitFlashPool"
	add_child(_flash_pool_root)

	_flash_shader = _load_hit_flash_shader()
	_flash_pool.clear()
	for i: int in range(MAX_HIT_FLASH_SPRITES):
		var sp := Sprite2D.new()
		sp.name = "FlashOverlay_%02d" % i
		sp.centered = true
		sp.visible = false
		sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		if _flash_shader != null:
			var mat := ShaderMaterial.new()
			mat.shader = _flash_shader
			mat.set_shader_parameter("flash_color", HIT_FLASH_TINT)
			mat.set_shader_parameter("flash_strength", 0.0)
			mat.set_shader_parameter("overlay_mode", true)
			sp.material = mat
		_flash_pool_root.add_child(sp)
		_flash_pool.append(sp)
	_flash_any_visible = false


func _sync_hit_flash_overlays() -> void:
	if _flash_pool.is_empty():
		return
	if _hit_flash_entities.is_empty() and _hit_flash_enemies.is_empty() and _hit_flash_units.is_empty():
		if _flash_any_visible:
			for sp: Sprite2D in _flash_pool:
				sp.visible = false
			_flash_any_visible = false
		return

	if world == null:
		return

	var cull: Rect2 = _get_cull_rect()
	var eff: int = get_effective_view_mode()
	var used: int = 0

	# 1. Flashing buildings (base, rotating top, turret barrel)
	for eid_var: Variant in _hit_flash_entities.keys():
		if used >= MAX_HIT_FLASH_SPRITES:
			break
		var eid: int = int(eid_var)
		if not world.entities.has(eid):
			continue
		var ent: Dictionary = world.entities[eid] as Dictionary
		var rect: Rect2 = _entity_world_rect(ent)
		if not rect.intersects(cull) or not _is_entity_revealed(ent):
			continue
		var flash_ratio: float = _get_entity_flash_ratio(eid)
		if flash_ratio <= 0.0:
			continue
		var bid: String = str(ent.get("building_id", ""))
		var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
		var dir: int = posmod(int(ent.get("dir", 0)), 4)
		var is_active: bool = bool(ent.get("is_crafting", ent.get("active", false)))
		var def: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary
		var layer: int = int(def.get("layer", SimWorld.Layer.LAYER_GROUND))
		var center: Vector2 = rect.get_center()

		var tex: Texture2D = null
		var region_rect := Rect2()
		if bid in WALL_ATLAS_BUILDINGS:
			var w_atlas: Texture2D = _load_optional_texture("res://assets/sprites/buildings/%s_atlas.png" % bid)
			if w_atlas != null:
				var w_mask: int = TopologyResolver.resolve_wall_mask(world, origin)
				var m: int = w_mask & 15
				var col_idx: int = m & 3
				var row_idx: int = m >> 2
				var cw: float = float(w_atlas.get_width()) * 0.25
				var ch: float = float(w_atlas.get_height()) * 0.25
				tex = w_atlas
				region_rect = Rect2(float(col_idx) * cw, float(row_idx) * ch, cw, ch)
		elif bid in ["V1", "V3", "V12"]:
			var belt_topo: Dictionary = TopologyResolver.resolve_belt_shape(world, origin, bid, dir)
			var belt_shape: String = str(belt_topo.get("shape", "straight"))
			if belt_shape != "straight":
				tex = _load_optional_texture("res://assets/sprites/buildings/%s_%s.png" % [bid, belt_shape])
		elif bid in ["V8a", "V8b", "V13", "V9"] and layer == SimWorld.Layer.LAYER_FLUID:
			var fluid_id: String = str(ent.get("fluid_id", ent.get("filter_resource_id", "")))
			var fluid_amount: float = float(ent.get("fluid_amount", 0.0))
			var snap_entry: Dictionary = {}
			if _frame_fluid_snap.has(origin):
				snap_entry = _frame_fluid_snap[origin] as Dictionary
				if fluid_id.is_empty():
					fluid_id = str(snap_entry.get("fluid_id", ""))
				fluid_amount = maxf(fluid_amount, float(snap_entry.get("amount", 0.0)))
			var has_fluid: bool = (not fluid_id.is_empty()) and (fluid_amount > 0.001 or not snap_entry.is_empty())
			var pipe_topo: Dictionary = TopologyResolver.resolve_pipe_shape(world, origin, bid, dir, fluid_id)
			var pipe_shape: String = str(pipe_topo.get("shape", "straight"))
			if pipe_shape != "straight":
				tex = _load_optional_texture("res://assets/sprites/buildings/%s_%s.png" % [bid, pipe_shape])
			if tex == null:
				tex = _get_building_texture(bid, has_fluid)

		if tex == null:
			tex = _get_building_texture(bid, is_active)

		if tex != null and used < MAX_HIT_FLASH_SPRITES:
			var rot_rad: float = 0.0
			var target_z: int = 31
			if layer == SimWorld.Layer.LAYER_FLUID:
				target_z = 33 if eff == ViewMode.PIPE_XRAY else 11
			elif bid in ["D2a", "D2b", "D4"]:
				target_z = 61
			if bid == "D4":
				var mode_s: String = str(ent.get("mode", "diode"))
				rot_rad = float(dir) * PI * 0.5 if mode_s == "diode" else 0.0
			elif bid in DIRECTIONAL_SPRITE_BUILDINGS:
				rot_rad = float(dir) * PI * 0.5
			_assign_flash_sprite(used, tex, center, rect.size, rot_rad, target_z, flash_ratio, region_rect)
			used += 1

		var top_tex: Texture2D = _load_optional_texture("res://assets/sprites/buildings/%s_top.png" % bid)
		if top_tex != null and used < MAX_HIT_FLASH_SPRITES:
			var top_rot: float = _get_building_top_rotation(bid, is_active)
			_assign_flash_sprite(used, top_tex, center, rect.size, top_rot, 31, flash_ratio)
			used += 1

		if bid.begins_with("W") and bid != "W2" and used < MAX_HIT_FLASH_SPRITES:
			var t_tex: Texture2D = _load_optional_texture("res://assets/sprites/buildings/%s_turret.png" % bid)
			if t_tex != null:
				var aim_ang: float = float(_frame_turret_angles.get(eid, float(dir) * PI * 0.5))
				var recoil_px: float = float(_turret_recoil.get(eid, 0.0))
				var draw_center: Vector2 = center - Vector2.from_angle(aim_ang) * recoil_px
				var base_tur: float = float(LOGICAL_TURRET_PX.get(bid, 36.0))
				var t_size: Vector2 = _get_logical_draw_size(t_tex, Vector2(base_tur, base_tur))
				_assign_flash_sprite(used, t_tex, draw_center, t_size, aim_ang, 36, flash_ratio)
				used += 1

	# 2. Flashing friendly units & VISIBLE enemies
	var cs: Variant = world.combat_system
	if cs != null and used < MAX_HIT_FLASH_SPRITES:
		if not _hit_flash_units.is_empty():
			for u_var: Variant in _get_combat_array(cs, "get_units_snapshot", "units"):
				if used >= MAX_HIT_FLASH_SPRITES:
					break
				var u: Dictionary = u_var as Dictionary
				var uid: int = int(u.get("unit_id", u.get("id", -1)))
				var u_flash: float = _get_unit_flash_ratio(uid)
				if u_flash <= 0.0:
					continue
				var pos: Vector2 = u.get("position", Vector2.ZERO) as Vector2
				if not cull.has_point(pos):
					continue
				var uid_str: String = str(u.get("unit_id_str", u.get("type_id", "")))
				var u_tex: Texture2D = _load_optional_texture("res://assets/sprites/units/%s.png" % uid_str) if not uid_str.is_empty() else null
				if u_tex == null:
					continue
				var ang: float = float(_unit_angles.get(uid, 0.0))
				var u_base: float = float(u.get("size_px", 20.0))
				var sz: Vector2 = _get_logical_draw_size(u_tex, Vector2(u_base, u_base))
				_assign_flash_sprite(used, u_tex, pos, sz, ang, 61 if bool(u.get("is_air", false)) else 36, u_flash)
				used += 1

		if not _hit_flash_enemies.is_empty() and used < MAX_HIT_FLASH_SPRITES:
			for e_var: Variant in _get_combat_array(cs, "get_enemies_snapshot", "enemies"):
				if used >= MAX_HIT_FLASH_SPRITES:
					break
				var e: Dictionary = e_var as Dictionary
				var e_uid: int = int(e.get("uid", -1))
				var e_flash: float = _get_enemy_flash_ratio(e_uid)
				if e_flash <= 0.0:
					continue
				var pos: Vector2 = e.get("position", Vector2.ZERO) as Vector2
				if not cull.has_point(pos):
					continue
				var tile := Vector2i(int(floor(pos.x / TILE_SIZE)), int(floor(pos.y / TILE_SIZE)))
				if not _is_tile_visible(tile):
					continue
				var eid_str: String = str(e.get("enemy_id", ""))
				var e_tex: Texture2D = _load_optional_texture("res://assets/sprites/units/%s.png" % eid_str) if not eid_str.is_empty() else null
				if e_tex == null:
					continue
				var ang: float = float(_enemy_angles.get(e_uid, 0.0))
				var e_base: float = float(e.get("size_px", 18.0))
				var esz: Vector2 = _get_logical_draw_size(e_tex, Vector2(e_base, e_base))
				_assign_flash_sprite(used, e_tex, pos, esz, ang, 61 if bool(e.get("is_air", false)) else 36, e_flash)
				used += 1

	for i: int in range(used, MAX_HIT_FLASH_SPRITES):
		_flash_pool[i].visible = false
	_flash_any_visible = (used > 0)


func _assign_flash_sprite(
	slot: int,
	tex: Texture2D,
	world_pos: Vector2,
	world_size: Vector2,
	rot_rad: float,
	target_z: int,
	flash_ratio: float,
	region_rect: Rect2 = Rect2()
) -> void:
	var sp: Sprite2D = _flash_pool[slot]
	sp.texture = tex
	var tex_sz: Vector2 = tex.get_size()
	if region_rect.size.x > 0.0 and region_rect.size.y > 0.0:
		sp.region_enabled = true
		sp.region_rect = region_rect
		tex_sz = region_rect.size
	else:
		sp.region_enabled = false
	sp.position = world_pos
	sp.rotation = rot_rad
	sp.scale = Vector2(
		world_size.x / maxf(1.0, tex_sz.x),
		world_size.y / maxf(1.0, tex_sz.y)
	)
	sp.z_index = target_z
	var mat: ShaderMaterial = sp.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("flash_strength", HIT_FLASH_MAX_ALPHA * clampf(flash_ratio, 0.0, 1.0))
	sp.visible = true


func _get_building_texture(building_id: String, is_active: bool) -> Texture2D:
	if is_active:
		var act_tex: Texture2D = _load_optional_texture("res://assets/sprites/buildings/%s_active.png" % building_id)
		if act_tex != null:
			return act_tex
	return _load_optional_texture("res://assets/sprites/buildings/%s_idle.png" % building_id)


func _get_logical_draw_size(tex: Texture2D, base_world_size: Vector2) -> Vector2:
	if tex == null:
		return base_world_size
	var raw_sz: Vector2 = tex.get_size()
	if base_world_size.x > 0.0 and raw_sz.x > 0.0:
		return Vector2(base_world_size.x, base_world_size.x * raw_sz.y / raw_sz.x)
	return raw_sz / TEX_DENSITY_SCALE


func _asset_exists(path: String) -> bool:
	if ResourceLoader.exists(path):
		return true
	var abs_path: String = ProjectSettings.globalize_path(path)
	return FileAccess.file_exists(path) or FileAccess.file_exists(abs_path)


func _prewarm_belt_textures() -> void:
	var belt_ids: Array[String] = ["V1", "V3", "V12"]
	var suffixes: Array[String] = [
		"_idle", "_idle_emissive", "_emissive",
		"_bend_l", "_bend_l_emissive", "_bend_r", "_bend_r_emissive",
		"_t_l", "_t_l_emissive", "_t_r", "_t_r_emissive",
		"_cross", "_cross_emissive", "_dock", "_dock_emissive",
		"_tread", "_tread_straight", "_tread_bend_l", "_tread_bend_r",
		"_tread_t_l", "_tread_t_r", "_tread_cross",
	]
	for bid: String in belt_ids:
		for sfx: String in suffixes:
			_load_optional_texture("res://assets/sprites/buildings/%s%s.png" % [bid, sfx])


func _load_optional_texture(path: String) -> Texture2D:
	if _texture_cache.has(path):
		return _texture_cache[path] as Texture2D
	if _missing_texture_cache.has(path):
		return null
	# Prefer ResourceLoader so Godot .import mipmaps & VRAM compression apply.
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is Texture2D:
			_texture_cache[path] = res
			return res as Texture2D
	# Fallback for unimported runtime files on disk.
	var abs_path: String = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path) or FileAccess.file_exists(abs_path):
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			var itex: ImageTexture = ImageTexture.create_from_image(img)
			_texture_cache[path] = itex
			return itex
	_missing_texture_cache[path] = true
	return null


func _dir_to_vec(dir: int) -> Vector2:
	match dir % 4:
		0: return Vector2(1.0, 0.0)
		1: return Vector2(0.0, 1.0)
		2: return Vector2(-1.0, 0.0)
		_: return Vector2(0.0, -1.0)


func _draw_chevron_arrow(canvas: CanvasItem, center: Vector2, fwd: Vector2, size_px: float, col: Color) -> void:
	var perp := Vector2(-fwd.y, fwd.x)
	var tip: Vector2 = center + fwd * size_px * 0.6
	var left: Vector2 = center - fwd * size_px * 0.4 + perp * size_px * 0.6
	var right: Vector2 = center - fwd * size_px * 0.4 - perp * size_px * 0.6
	canvas.draw_line(left, tip, col, 1.5)
	canvas.draw_line(right, tip, col, 1.5)


func _draw_filled_triangle(canvas: CanvasItem, center: Vector2, fwd: Vector2, size_px: float, col: Color) -> void:
	var perp := Vector2(-fwd.y, fwd.x)
	var pts := PackedVector2Array([
		center + fwd * size_px,
		center - fwd * size_px * 0.6 + perp * size_px * 0.75,
		center - fwd * size_px * 0.6 - perp * size_px * 0.75,
	])
	canvas.draw_colored_polygon(pts, col)


class _DrawRelayNode:
	extends Node2D
	var draw_callback: Callable

	func _draw() -> void:
		if draw_callback.is_valid():
			draw_callback.call(self)
