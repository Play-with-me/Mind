class_name WorldRenderer
extends Node2D

# Godot 4.8 3-Layer + Fog of War Pixel Art Renderer (32x32 px/tile, Nearest-Neighbor)
# Implements DESIGN.md v1.1 §1, §3, §4, §5, §6, §7 and contracts/SIM_API.md.

const TILE_SIZE: float = 32.0
const TILE_PX: int = 32
const CHUNK_TILES: int = 64

enum ViewMode { DEFAULT = 0, PIPE_XRAY = 1, POWER_GRID = 2 }

# --- Palette Constants (DESIGN.md v1.1) ---
const COL_OUTLINE := Color("#0E131A")
const COL_LAVA_SHORE := Color("#1A1416")
const COL_LAVA_THERMAL := Color("#6B2512")
const HIT_FLASH_DURATION_S: float = 0.08
const HIT_FLASH_MAX_ALPHA: float = 0.32
const HIT_FLASH_TINT := Color(1.0, 0.96, 0.92, 1.0)
const COL_L1_SHADOW := Color(0.031, 0.047, 0.071, 0.38)
const COL_L2_SHADOW := Color(0.031, 0.047, 0.071, 0.22)
const COL_POWER := Color("#FFE047")
const COL_FLUID := Color("#38BDF8")
const COL_OK := Color("#2ED573")
const COL_WARN := Color("#F5B73B")
const COL_ERR := Color("#FF5252")
const COL_DRONE_CORE := Color("#56CCF2")
const COL_XRAY_VEIL := Color(0.043, 0.059, 0.078, 0.30)
const DIRECTIONAL_SPRITE_BUILDINGS: Array[String] = ["V1", "V3", "V12", "V5", "V6", "V7", "V8a", "V8b", "V9", "V13"]

const BIOME_PALETTE: Dictionary = {
	"plains_forest": { "a": Color("#4A5943"), "b": Color("#55664C"), "accent": Color("#3B4A37") },
	"rocky_hills": { "a": Color("#4C515A"), "b": Color("#5A606B"), "accent": Color("#393E46") },
	"desert_salt_flats": { "a": Color("#7D6B52"), "b": Color("#8C795E"), "accent": Color("#9E998C") },
	"swamp_wetlands": { "a": Color("#374B45"), "b": Color("#425850"), "accent": Color("#29403C") },
	"volcanic_belt": { "a": Color("#2E2A2D"), "b": Color("#3B3438"), "accent": Color("#4A3F40") },
	"polar_tundra": { "a": Color("#6C7E8C"), "b": Color("#7C8F9E"), "accent": Color("#4B6173") },
}

const GROUP_ACCENTS: Dictionary = {
	"C": Color("#38BDF8"),
	"K": Color("#E5A93C"),
	"V": Color("#7A93AC"),
	"M": Color("#E87A3E"),
	"D": Color("#FFE047"),
	"T": Color("#94A3B8"),
	"W": Color("#E64B4B"),
	"R": Color("#38BDF8"),
}

const TIER_MATERIALS: Dictionary = {
	0: { "base": Color("#7C5338"), "trim": Color("#70757D") },
	1: { "base": Color("#596573"), "trim": Color("#8A4B3C") },
	2: { "base": Color("#3D4856"), "trim": Color("#7A828C") },
	3: { "base": Color("#2E3947"), "trim": Color("#C7D2DF") },
}

const FOG_SHADER_CODE: String = """
shader_type canvas_item;
uniform vec2 map_size_tiles = vec2(128.0, 128.0);

void fragment() {
	ivec2 max_tc = ivec2(map_size_tiles) - ivec2(1);
	vec2 tile_pos = UV * map_size_tiles;
	ivec2 tc = ivec2(floor(tile_pos));
	int state = int(round(texelFetch(TEXTURE, clamp(tc, ivec2(0), max_tc), 0).r * 255.0));
	if (state == 0) {
		COLOR = vec4(0.027, 0.039, 0.059, 1.0); // #070A0F 100%
	} else {
		int s_l = int(round(texelFetch(TEXTURE, clamp(tc + ivec2(-1, 0), ivec2(0), max_tc), 0).r * 255.0));
		int s_r = int(round(texelFetch(TEXTURE, clamp(tc + ivec2(1, 0), ivec2(0), max_tc), 0).r * 255.0));
		int s_u = int(round(texelFetch(TEXTURE, clamp(tc + ivec2(0, -1), ivec2(0), max_tc), 0).r * 255.0));
		int s_d = int(round(texelFetch(TEXTURE, clamp(tc + ivec2(0, 1), ivec2(0), max_tc), 0).r * 255.0));
		vec2 sub = fract(tile_pos);
		ivec2 sub_px = ivec2(floor(sub * 4.0));
		int bayer = (sub_px.x + sub_px.y) & 1;
		if (state == 1) {
			float a = 0.58;
			if (sub.x < 0.25 && s_l == 0 && bayer == 0) a = 0.85;
			else if (sub.x > 0.75 && s_r == 0 && bayer == 0) a = 0.85;
			else if (sub.y < 0.25 && s_u == 0 && bayer == 0) a = 0.85;
			else if (sub.y > 0.75 && s_d == 0 && bayer == 0) a = 0.85;
			COLOR = vec4(0.043, 0.063, 0.094, a); // #0B1018 58%
		} else {
			float a = 0.0;
			if (sub.x < 0.20 && s_l == 1 && bayer == 0) a = 0.26;
			else if (sub.x > 0.80 && s_r == 1 && bayer == 0) a = 0.26;
			else if (sub.y < 0.20 && s_u == 1 && bayer == 0) a = 0.26;
			else if (sub.y > 0.80 && s_d == 1 && bayer == 0) a = 0.26;
			COLOR = vec4(0.043, 0.063, 0.094, a);
		}
	}
}
"""

var world: SimWorld = null
var camera: GameCamera = null
var view_mode: int = ViewMode.DEFAULT
var tab_xray_active: bool = false
var selected_building_id: String = ""

var _layers_ready: bool = false
var _terrain_root: Node2D = null
var _terrain_veil: ColorRect = null
var _terrain_fx_node: _DrawRelayNode = null
var _layer0_node: _DrawRelayNode = null
var _l1_shadow_node: _DrawRelayNode = null
var _layer1_node: _DrawRelayNode = null
var _layer0_ghost_node: _DrawRelayNode = null
var _layer1_actors_node: _DrawRelayNode = null
var _top_gauges_node: _DrawRelayNode = null
var _emissive_node: _DrawRelayNode = null
var _l2_shadow_node: _DrawRelayNode = null
var _layer2_node: _DrawRelayNode = null
var _fog_sprite: Sprite2D = null

var _terrain_chunks: Array[Sprite2D] = []
var _terrain_dirty: bool = true
var _fog_image: Image = null
var _fog_tex: ImageTexture = null
var _fog_size: Vector2i = Vector2i.ZERO
var _fog_shader_mat: ShaderMaterial = null

var _texture_cache: Dictionary = {}
var _silhouette_cache: Dictionary = {}
var _missing_texture_cache: Dictionary = {}
var _anim_time: float = 0.0

# Precomputed power link cache (rebuilt when entity count changes)
var _cached_power_links: Array[Dictionary] = []
var _cached_power_entity_count: int = -1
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


func set_world(p_world: SimWorld) -> void:
	world = p_world
	_ensure_layers_created()
	_terrain_dirty = true
	_cached_power_entity_count = -1
	_hit_flash_entities.clear()
	_hit_flash_enemies.clear()
	_hit_flash_units.clear()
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
	if world == null:
		return
	if _terrain_dirty:
		rebuild_terrain_cache()
	_detect_hp_drop_flashes()
	_apply_view_mode_modulation()
	_update_fog_texture()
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
	_layer1_node = _make_relay("Layer1GroundZ30", 30, _draw_layer1_ground)
	_layer0_ghost_node = _make_relay("Layer0OverlayZ32", 32, _draw_layer0_under_or_xray)
	_layer1_actors_node = _make_relay("Layer1ActorsZ35", 35, _draw_layer1_actors)
	_top_gauges_node = _make_relay("TopGaugesZ40", 40, _draw_top_gauges_and_warnings)
	_emissive_node = _make_relay("EmissiveZ45", 45, _draw_emissive_layer)
	var emissive_mat := CanvasItemMaterial.new()
	emissive_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_emissive_node.material = emissive_mat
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


func _queue_redraw_layers() -> void:
	_terrain_fx_node.queue_redraw()
	_layer0_node.queue_redraw()
	_l1_shadow_node.queue_redraw()
	_layer1_node.queue_redraw()
	_layer0_ghost_node.queue_redraw()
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
			_layer1_node.modulate = Color(0.65, 0.72, 0.80, 0.40)
			_layer1_actors_node.modulate = Color(0.75, 0.80, 0.86, 0.55)
			_layer0_ghost_node.modulate = Color(1.0, 1.0, 1.0, 1.0)
			_emissive_node.modulate = Color(1.0, 1.0, 1.0, 0.40)
			_layer2_node.modulate = Color(1.0, 1.0, 1.0, 0.60)
		ViewMode.POWER_GRID:
			_terrain_root.modulate = Color(0.85, 0.85, 0.85, 1.0)
			_terrain_fx_node.modulate = Color(0.85, 0.85, 0.85, 0.85)
			_terrain_veil.visible = false
			_layer0_node.modulate = Color(1.0, 1.0, 1.0, 0.35)
			_l1_shadow_node.modulate = Color(1.0, 1.0, 1.0, 0.75)
			_layer1_node.modulate = Color(0.90, 0.90, 0.92, 0.75)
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
			_layer1_node.modulate = Color(1.0, 1.0, 1.0, 1.0)
			_layer1_actors_node.modulate = Color(1.0, 1.0, 1.0, 1.0)
			_layer0_ghost_node.modulate = Color(1.0, 1.0, 1.0, 1.0)
			_emissive_node.modulate = Color(1.0, 1.0, 1.0, 1.0)
			_layer2_node.modulate = Color(1.0, 1.0, 1.0, 1.0)


# ==============================================================================
# TERRAIN & DEPOSITS CACHING (Z=00, Chunked 32x32 px/tile)
# ==============================================================================
func rebuild_terrain_cache() -> void:
	_terrain_dirty = false
	for sp: Sprite2D in _terrain_chunks:
		if is_instance_valid(sp):
			sp.queue_free()
	_terrain_chunks.clear()

	if world == null or world.grid == null or world.grid.width <= 0 or world.grid.height <= 0:
		return

	var gw: int = world.grid.width
	var gh: int = world.grid.height
	_terrain_veil.position = Vector2.ZERO
	_terrain_veil.size = Vector2(float(gw) * TILE_SIZE, float(gh) * TILE_SIZE)

	# Pre-build crisp 32x32 tile & deposit stamps once for ultra-fast C++ blit_rect
	var biome_stamps: Dictionary = _build_biome_tile_stamps()
	var deposit_stamps: Dictionary = _build_deposit_stamps()
	var shore_n: Image = _load_tile_image("res://assets/tiles/water_shore_n.png")
	var shore_e: Image = _load_tile_image("res://assets/tiles/water_shore_e.png")
	var shore_s: Image = _load_tile_image("res://assets/tiles/water_shore_s.png")
	var shore_w: Image = _load_tile_image("res://assets/tiles/water_shore_w.png")
	var lava_shore_n: Image = _load_tile_image("res://assets/tiles/lava_shore_n.png")
	var lava_shore_e: Image = _load_tile_image("res://assets/tiles/lava_shore_e.png")
	var lava_shore_s: Image = _load_tile_image("res://assets/tiles/lava_shore_s.png")
	var lava_shore_w: Image = _load_tile_image("res://assets/tiles/lava_shore_w.png")
	var prop_cache: Dictionary = {}
	for prop_path: String in [
		"res://assets/tiles/prop_tree_a.png",
		"res://assets/tiles/prop_tree_b.png",
		"res://assets/tiles/prop_rock_a.png",
		"res://assets/tiles/prop_cactus_a.png",
		"res://assets/tiles/prop_swamp_moss_a.png",
		"res://assets/tiles/prop_volcanic_vent_a.png",
		"res://assets/tiles/prop_ice_crystal_a.png",
	]:
		var p_img: Image = _load_tile_image(prop_path, 0.85)
		if p_img != null:
			prop_cache[prop_path] = p_img

	var props_by_biome: Dictionary = {
		"plains_forest": _collect_prop_images(prop_cache, ["res://assets/tiles/prop_tree_a.png", "res://assets/tiles/prop_tree_b.png", "res://assets/tiles/prop_rock_a.png"]),
		"rocky_hills": _collect_prop_images(prop_cache, ["res://assets/tiles/prop_rock_a.png"]),
		"desert_salt_flats": _collect_prop_images(prop_cache, ["res://assets/tiles/prop_cactus_a.png", "res://assets/tiles/prop_rock_a.png"]),
		"swamp_wetlands": _collect_prop_images(prop_cache, ["res://assets/tiles/prop_swamp_moss_a.png"]),
		"volcanic_belt": _collect_prop_images(prop_cache, ["res://assets/tiles/prop_volcanic_vent_a.png"]),
		"polar_tundra": _collect_prop_images(prop_cache, ["res://assets/tiles/prop_ice_crystal_a.png"]),
	}

	var core_min_x: int = world.core_origin.x - 3
	var core_min_y: int = world.core_origin.y - 3
	var core_max_x: int = world.core_origin.x + world.core_size.x + 3
	var core_max_y: int = world.core_origin.y + world.core_size.y + 3

	var cx_count: int = int(ceil(float(gw) / float(CHUNK_TILES)))
	var cy_count: int = int(ceil(float(gh) / float(CHUNK_TILES)))

	for cy: int in range(cy_count):
		for cx: int in range(cx_count):
			var tx0: int = cx * CHUNK_TILES
			var ty0: int = cy * CHUNK_TILES
			var cw: int = mini(CHUNK_TILES, gw - tx0)
			var ch: int = mini(CHUNK_TILES, gh - ty0)
			var img: Image = Image.create(cw * TILE_PX, ch * TILE_PX, false, Image.FORMAT_RGBA8)

			for ly: int in range(ch):
				var ty: int = ty0 + ly
				for lx: int in range(cw):
					var tx: int = tx0 + lx
					var tile := Vector2i(tx, ty)
					var bid: String = world.grid.get_biome_id(tile)
					var variant: int = (tx * 7 + ty * 13 + ((tx ^ ty) & 1)) & 1
					var stamp_key: String = "%s_%d" % [bid, variant]
					var b_stamp: Image = biome_stamps.get(stamp_key, biome_stamps["plains_forest_0"]) as Image
					var dst := Vector2i(lx * TILE_PX, ly * TILE_PX)
					img.blit_rect(b_stamp, Rect2i(0, 0, TILE_PX, TILE_PX), dst)

					# Soft 2px checkerboard dithering across differing Biome borders
					_blend_biome_dither_borders(img, tile, bid, dst)

					var dep: String = world.grid.get_deposit(tile)
					if not dep.is_empty():
						if dep == "water":
							var w_stamp: Image = deposit_stamps["water"] as Image
							img.blit_rect(w_stamp, Rect2i(0, 0, TILE_PX, TILE_PX), dst)
							if shore_n != null and not world.grid.is_water_tile(tile + Vector2i(0, -1)):
								img.blend_rect(shore_n, Rect2i(0, 0, TILE_PX, TILE_PX), dst)
							if shore_e != null and not world.grid.is_water_tile(tile + Vector2i(1, 0)):
								img.blend_rect(shore_e, Rect2i(0, 0, TILE_PX, TILE_PX), dst)
							if shore_s != null and not world.grid.is_water_tile(tile + Vector2i(0, 1)):
								img.blend_rect(shore_s, Rect2i(0, 0, TILE_PX, TILE_PX), dst)
							if shore_w != null and not world.grid.is_water_tile(tile + Vector2i(-1, 0)):
								img.blend_rect(shore_w, Rect2i(0, 0, TILE_PX, TILE_PX), dst)
						elif dep == "lava":
							var l_stamp: Image = deposit_stamps["lava"] as Image
							img.blit_rect(l_stamp, Rect2i(0, 0, TILE_PX, TILE_PX), dst)
							var edge_l: bool = not world.grid.is_lava_tile(tile + Vector2i(-1, 0))
							var edge_r: bool = not world.grid.is_lava_tile(tile + Vector2i(1, 0))
							var edge_u: bool = not world.grid.is_lava_tile(tile + Vector2i(0, -1))
							var edge_d: bool = not world.grid.is_lava_tile(tile + Vector2i(0, 1))
							if edge_u:
								if lava_shore_n != null:
									img.blend_rect(lava_shore_n, Rect2i(0, 0, TILE_PX, TILE_PX), dst)
								else:
									img.fill_rect(Rect2i(dst.x, dst.y + 3, TILE_PX, 1), COL_LAVA_THERMAL)
									img.fill_rect(Rect2i(dst.x, dst.y, TILE_PX, 3), COL_LAVA_SHORE)
							if edge_r:
								if lava_shore_e != null:
									img.blend_rect(lava_shore_e, Rect2i(0, 0, TILE_PX, TILE_PX), dst)
								else:
									img.fill_rect(Rect2i(dst.x + TILE_PX - 4, dst.y, 1, TILE_PX), COL_LAVA_THERMAL)
									img.fill_rect(Rect2i(dst.x + TILE_PX - 3, dst.y, 3, TILE_PX), COL_LAVA_SHORE)
							if edge_d:
								if lava_shore_s != null:
									img.blend_rect(lava_shore_s, Rect2i(0, 0, TILE_PX, TILE_PX), dst)
								else:
									img.fill_rect(Rect2i(dst.x, dst.y + TILE_PX - 4, TILE_PX, 1), COL_LAVA_THERMAL)
									img.fill_rect(Rect2i(dst.x, dst.y + TILE_PX - 3, TILE_PX, 3), COL_LAVA_SHORE)
							if edge_l:
								if lava_shore_w != null:
									img.blend_rect(lava_shore_w, Rect2i(0, 0, TILE_PX, TILE_PX), dst)
								else:
									img.fill_rect(Rect2i(dst.x + 3, dst.y, 1, TILE_PX), COL_LAVA_THERMAL)
									img.fill_rect(Rect2i(dst.x, dst.y, 3, TILE_PX), COL_LAVA_SHORE)
						elif deposit_stamps.has(dep):
							var d_stamp: Image = deposit_stamps[dep] as Image
							img.blend_rect(d_stamp, Rect2i(0, 0, TILE_PX, TILE_PX), dst)
					elif props_by_biome.has(bid):
						var biome_props: Array = props_by_biome[bid] as Array
						if not biome_props.is_empty():
							var outside_core_margin: bool = (
								tx < core_min_x or tx >= core_max_x or ty < core_min_y or ty >= core_max_y
							)
							if outside_core_margin:
								var h: int = ((tx * 73856093) ^ (ty * 19349663) ^ (world.seed_val * 83492791)) & 0x7FFFFFFF
								if (h % 100) < 7:
									var p_img: Image = biome_props[(h / 100) % biome_props.size()] as Image
									img.blend_rect(p_img, Rect2i(0, 0, TILE_PX, TILE_PX), dst)

			var tex: ImageTexture = ImageTexture.create_from_image(img)
			var sp := Sprite2D.new()
			sp.centered = false
			sp.position = Vector2(float(tx0) * TILE_SIZE, float(ty0) * TILE_SIZE)
			sp.texture = tex
			sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			_terrain_root.add_child(sp)
			_terrain_chunks.append(sp)


func _build_biome_tile_stamps() -> Dictionary:
	var stamps: Dictionary = {}
	for bid_var: Variant in BIOME_PALETTE.keys():
		var bid: String = str(bid_var)
		var pal: Dictionary = BIOME_PALETTE[bid] as Dictionary
		var col_a: Color = pal["a"] as Color
		var col_b: Color = pal["b"] as Color
		var acc: Color = pal["accent"] as Color
		for v: int in range(2):
			var suffix: String = "a" if v == 0 else "b"
			var asset_path: String = "res://assets/tiles/biome_%s_%s.png" % [bid, suffix]
			var tex: Texture2D = _load_optional_texture(asset_path)
			if tex != null:
				var tex_img: Image = tex.get_image()
				if tex_img != null:
					if tex_img.get_format() != Image.FORMAT_RGBA8:
						tex_img.convert(Image.FORMAT_RGBA8)
					if tex_img.get_size() != Vector2i(TILE_PX, TILE_PX):
						tex_img.resize(TILE_PX, TILE_PX, Image.INTERPOLATE_NEAREST)
					stamps["%s_%d" % [bid, v]] = tex_img
					continue
			var base_col: Color = col_a if v == 0 else col_b
			var img: Image = Image.create(TILE_PX, TILE_PX, false, Image.FORMAT_RGBA8)
			img.fill(base_col)
			# Subtle low-contrast pixel grain (<= 8% luminance diff per DESIGN.md §3)
			var grain: Color = base_col.lerp(acc, 0.25)
			for py: int in range(0, TILE_PX, 8):
				for px: int in range(0, TILE_PX, 8):
					if ((px + py + v * 8) % 16) == 0:
						img.fill_rect(Rect2i(px + 2, py + 3, 2, 2), grain)
			stamps["%s_%d" % [bid, v]] = img
	return stamps


func _load_tile_image(path: String, alpha_scale: float = 1.0) -> Image:
	var tex: Texture2D = _load_optional_texture(path)
	if tex == null:
		return null
	var src: Image = tex.get_image()
	if src == null:
		return null
	var out: Image = src.duplicate()
	if out.get_format() != Image.FORMAT_RGBA8:
		out.convert(Image.FORMAT_RGBA8)
	if out.get_size() != Vector2i(TILE_PX, TILE_PX):
		out.resize(TILE_PX, TILE_PX, Image.INTERPOLATE_NEAREST)
	if alpha_scale < 0.999:
		for py: int in range(TILE_PX):
			for px: int in range(TILE_PX):
				var c: Color = out.get_pixel(px, py)
				if c.a > 0.0:
					c.a *= alpha_scale
					out.set_pixel(px, py, c)
	return out


func _blend_biome_dither_borders(img: Image, tile: Vector2i, bid: String, dst: Vector2i) -> void:
	var nb_n: Vector2i = tile + Vector2i(0, -1)
	if world.grid.in_bounds(nb_n):
		var b_n: String = world.grid.get_biome_id(nb_n)
		if b_n != bid and BIOME_PALETTE.has(b_n):
			var c_n: Color = (BIOME_PALETTE[b_n] as Dictionary)["a"] as Color
			for py: int in range(2):
				for px: int in range(TILE_PX):
					if ((px + py) & 1) == 0:
						img.set_pixel(dst.x + px, dst.y + py, c_n)

	var nb_s: Vector2i = tile + Vector2i(0, 1)
	if world.grid.in_bounds(nb_s):
		var b_s: String = world.grid.get_biome_id(nb_s)
		if b_s != bid and BIOME_PALETTE.has(b_s):
			var c_s: Color = (BIOME_PALETTE[b_s] as Dictionary)["a"] as Color
			for py: int in range(TILE_PX - 2, TILE_PX):
				for px: int in range(TILE_PX):
					if ((px + py) & 1) == 0:
						img.set_pixel(dst.x + px, dst.y + py, c_s)

	var nb_w: Vector2i = tile + Vector2i(-1, 0)
	if world.grid.in_bounds(nb_w):
		var b_w: String = world.grid.get_biome_id(nb_w)
		if b_w != bid and BIOME_PALETTE.has(b_w):
			var c_w: Color = (BIOME_PALETTE[b_w] as Dictionary)["a"] as Color
			for py: int in range(TILE_PX):
				for px: int in range(2):
					if ((px + py) & 1) == 0:
						img.set_pixel(dst.x + px, dst.y + py, c_w)

	var nb_e: Vector2i = tile + Vector2i(1, 0)
	if world.grid.in_bounds(nb_e):
		var b_e: String = world.grid.get_biome_id(nb_e)
		if b_e != bid and BIOME_PALETTE.has(b_e):
			var c_e: Color = (BIOME_PALETTE[b_e] as Dictionary)["a"] as Color
			for py: int in range(TILE_PX):
				for px: int in range(TILE_PX - 2, TILE_PX):
					if ((px + py) & 1) == 0:
						img.set_pixel(dst.x + px, dst.y + py, c_e)


func _collect_prop_images(cache: Dictionary, paths: Array[String]) -> Array[Image]:
	var out: Array[Image] = []
	for p: String in paths:
		if cache.has(p):
			out.append(cache[p] as Image)
	return out


func _draw_terrain_waves_and_lava_fx(canvas: CanvasItem) -> void:
	if world == null or world.grid == null or world.grid.width <= 0 or world.grid.height <= 0:
		return
	var cull: Rect2 = _get_cull_rect()
	var min_tx: int = clampi(int(floor(cull.position.x / TILE_SIZE)), 0, world.grid.width - 1)
	var max_tx: int = clampi(int(floor(cull.end.x / TILE_SIZE)), 0, world.grid.width - 1)
	var min_ty: int = clampi(int(floor(cull.position.y / TILE_SIZE)), 0, world.grid.height - 1)
	var max_ty: int = clampi(int(floor(cull.end.y / TILE_SIZE)), 0, world.grid.height - 1)

	# Cap step if extremely zoomed out so terrain shimmer stays < 0.3 ms/frame
	var span_tiles: int = (max_tx - min_tx + 1) * (max_ty - min_ty + 1)
	var step_t: int = 2 if span_tiles > 4000 else 1

	var ty: int = min_ty
	while ty <= max_ty:
		var tx: int = min_tx
		while tx <= max_tx:
			if ((tx * 5 + ty * 11) & 3) == 0:
				var tile := Vector2i(tx, ty)
				var is_w: bool = world.grid.is_water_tile(tile)
				var is_l: bool = world.grid.is_lava_tile(tile)
				if is_w or is_l:
					var fog_st: int = world.fog.get_state(tile) if world.fog != null else FogOfWar.VISIBLE
					if fog_st != FogOfWar.UNEXPLORED:
						var vis_mult: float = 1.0 if fog_st == FogOfWar.VISIBLE else 0.40
						var wx: float = float(tx) * TILE_SIZE
						var wy: float = float(ty) * TILE_SIZE
						if is_w:
							var drift: float = sin(_anim_time * 1.6 + float(tx + ty) * 0.8) * 3.0
							var w_alpha: float = (0.24 + 0.14 * sin(_anim_time * 2.1 + float(tx))) * vis_mult
							var p0 := Vector2(wx + 8.0 + drift, wy + 13.0)
							canvas.draw_line(p0, p0 + Vector2(9.0, 0.0), Color("#7BD5F5", w_alpha), 1.5)
						else:
							var pulse: float = (0.18 + 0.16 * sin(_anim_time * 2.8 + float(tx * 2 + ty))) * vis_mult
							canvas.draw_rect(Rect2(wx + 9.0, wy + 11.0, 8.0, 4.0), Color("#FFD23F", pulse))
			tx += step_t
		ty += step_t


func _build_deposit_stamps() -> Dictionary:
	var stamps: Dictionary = {}

	# Water tile (prefer water_deep.png if available)
	var water_img: Image = _load_tile_image("res://assets/tiles/water_deep.png")
	if water_img == null:
		water_img = Image.create(TILE_PX, TILE_PX, false, Image.FORMAT_RGBA8)
		water_img.fill(Color("#2C5970"))
		water_img.fill_rect(Rect2i(4, 8, 10, 2), Color("#3A7CA0"))
		water_img.fill_rect(Rect2i(16, 20, 10, 2), Color("#3A7CA0"))
	stamps["water"] = water_img

	# Lava tile (prefer lava_deep.png if available)
	var lava_img: Image = _load_tile_image("res://assets/tiles/lava_deep.png")
	if lava_img == null:
		lava_img = Image.create(TILE_PX, TILE_PX, false, Image.FORMAT_RGBA8)
		lava_img.fill(Color("#D94E1F"))
		lava_img.fill_rect(Rect2i(6, 6, 12, 8), Color("#FF9A2E"))
		lava_img.fill_rect(Rect2i(14, 18, 10, 7), Color("#FF9A2E"))
		lava_img.fill_rect(Rect2i(8, 8, 5, 3), Color("#FFD23F"))
	stamps["lava"] = lava_img

	# Solid/hydrocarbon deposits (prefer deposit_<id>.png, fallback to procedural)
	for res_id_var: Variant in world.resources_by_id.keys():
		var res_id: String = str(res_id_var)
		if res_id == "water" or res_id == "lava":
			continue
		var dep_png: Image = _load_tile_image("res://assets/tiles/deposit_%s.png" % res_id)
		if dep_png != null:
			stamps[res_id] = dep_png
			continue
		var col: Color = _get_resource_color(res_id)
		var dark: Color = col.darkened(0.32)
		var light: Color = col.lightened(0.25)
		var img: Image = Image.create(TILE_PX, TILE_PX, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))

		if res_id in ["crude_oil", "natural_gas"]:
			# Pool / vent marker
			img.fill_rect(Rect2i(4, 6, 24, 20), COL_OUTLINE)
			img.fill_rect(Rect2i(6, 8, 20, 16), dark)
			img.fill_rect(Rect2i(9, 11, 14, 10), col)
			img.fill_rect(Rect2i(12, 13, 6, 4), light)
		elif res_id in ["wood", "plant_fiber", "resin", "seeds", "algae"]:
			# Organic cluster / canopy / tuft
			img.fill_rect(Rect2i(6, 6, 20, 20), COL_OUTLINE)
			img.fill_rect(Rect2i(8, 8, 16, 16), dark)
			img.fill_rect(Rect2i(10, 9, 12, 12), col)
			img.fill_rect(Rect2i(12, 11, 5, 5), light)
		else:
			# Mineral / Ore jagged crystal cluster (3 sub-rocks with 1px dark rim)
			var rects: Array[Rect2i] = [Rect2i(5, 8, 10, 10), Rect2i(16, 6, 11, 11), Rect2i(10, 17, 12, 10)]
			for r: Rect2i in rects:
				img.fill_rect(Rect2i(r.position.x - 1, r.position.y - 1, r.size.x + 2, r.size.y + 2), COL_OUTLINE)
				img.fill_rect(r, col)
				img.fill_rect(Rect2i(r.position.x, r.position.y, maxi(2, r.size.x / 2), maxi(2, r.size.y / 2)), light)
				img.fill_rect(Rect2i(r.position.x + r.size.x / 2, r.position.y + r.size.y / 2, r.size.x / 2, r.size.y / 2), dark)
		stamps[res_id] = img

	return stamps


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
	else:
		_fog_image.set_data(gw, gh, false, Image.FORMAT_L8, fog_bytes)
		_fog_tex.update(_fog_image)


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
	if world == null:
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
	if world == null:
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
			# Ghosted ~35% desaturated silhouette over Layer 1 belts (NO arrows in DEFAULT)
			var alpha: float = 0.20 if eff == ViewMode.POWER_GRID else 0.35
			_draw_pipe_entity(canvas, ent, rect, alpha, false, true)


func _draw_pipe_entity(
	canvas: CanvasItem,
	ent: Dictionary,
	rect: Rect2,
	alpha: float,
	show_arrows: bool,
	ghost_desaturated: bool = false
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
	var fluid_col: Color = _get_resource_color(fluid_id) if not fluid_id.is_empty() else Color("#38BDF8")
	if ghost_desaturated:
		fluid_col = fluid_col.lerp(Color("#94A3B8"), 0.55)

	var center: Vector2 = rect.get_center()
	var dir_vec: Vector2 = _dir_to_vec(dir)
	var pipe_half: float = 7.0
	var is_horiz: bool = (dir == 0 or dir == 2)
	var body_rect: Rect2 = Rect2(rect.position.x + 2, center.y - pipe_half - 1, TILE_SIZE - 4, pipe_half * 2.0 + 2) if is_horiz else Rect2(center.x - pipe_half - 1, rect.position.y + 2, pipe_half * 2.0 + 2, TILE_SIZE - 4)

	var tex: Texture2D = _get_building_texture(bid, has_fluid)
	if tex != null:
		var eid: int = int(ent.get("entity_id", -1))
		var flash_ratio: float = 0.0 if ghost_desaturated else _get_entity_flash_ratio(eid)
		var tint: Color = Color(0.70, 0.76, 0.82, alpha) if ghost_desaturated else Color(1.0, 1.0, 1.0, alpha)
		if bid in DIRECTIONAL_SPRITE_BUILDINGS:
			var rot: float = float(dir) * PI * 0.5
			var rot_rect := Rect2(-rect.size * 0.5, rect.size)
			canvas.draw_set_transform(center, rot, Vector2.ONE)
			canvas.draw_texture_rect(tex, rot_rect, false, tint)
			if flash_ratio > 0.0:
				_draw_sprite_hit_flash(canvas, tex, rot_rect, flash_ratio)
			canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			canvas.draw_texture_rect(tex, rect, false, tint)
			if flash_ratio > 0.0:
				_draw_sprite_hit_flash(canvas, tex, rect, flash_ratio)

		# Overlay liquid stream color / pulses cleanly on top of rotated PNG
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
					var l_rect: Rect2 = Rect2(rect.position.x + 3.0, center.y - 3.0, TILE_SIZE - 6.0, 6.0) if l_horiz else Rect2(center.x - 3.0, rect.position.y + 3.0, 6.0, TILE_SIZE - 6.0)
					canvas.draw_rect(l_rect, Color(l_col, alpha * 0.75))
					if show_arrows:
						var l_vec: Vector2 = _dir_to_vec(l_dir)
						var l_pulse: float = fposmod(_anim_time * 1.8, 1.0)
						_draw_chevron_arrow(canvas, center + l_vec * ((l_pulse - 0.5) * 10.0), l_vec, 4.0, Color(Color("#FFFFFF"), alpha))
			elif not fluid_id.is_empty():
				canvas.draw_rect(Rect2(center - Vector2(5.0, 5.0), Vector2(10.0, 10.0)), Color(fluid_col, alpha * 0.75))
		else:
			var stream_rect: Rect2 = Rect2(rect.position.x + 4.0, center.y - 3.0, TILE_SIZE - 8.0, 6.0) if is_horiz else Rect2(center.x - 3.0, rect.position.y + 4.0, 6.0, TILE_SIZE - 8.0)
			if not fluid_id.is_empty():
				var stream_alpha: float = 0.45 if bid == "V8a" else (0.72 if bid == "V9" else 0.85)
				canvas.draw_rect(stream_rect, Color(fluid_col, alpha * stream_alpha))
				var flow_speed: float = 2.6 if bid in ["V9", "V13"] else 1.8
				var pulse_t: float = fposmod(_anim_time * flow_speed, 1.0)
				for k: int in range(2):
					var offset_t: float = fposmod(pulse_t + float(k) * 0.5, 1.0) - 0.5
					var p_pos: Vector2 = center + dir_vec * (offset_t * 18.0)
					canvas.draw_circle(p_pos, 2.0, Color(fluid_col.lightened(0.35), alpha * 0.92))

		if show_arrows:
			var pulse: float = fposmod(_anim_time * 1.8, 1.0)
			var arrow_pos: Vector2 = center + dir_vec * ((pulse - 0.5) * 10.0)
			_draw_chevron_arrow(canvas, arrow_pos, dir_vec, 4.5, Color(Color("#FFFFFF"), alpha))
			canvas.draw_rect(body_rect, Color(COL_FLUID, 0.75), false, 1.0)
		return

	# Procedural fallback when sprite is unavailable
	if not ghost_desaturated:
		canvas.draw_rect(body_rect, Color(COL_OUTLINE, alpha))

	var inner_rect: Rect2 = body_rect.grow(-1.0)
	if bid == "V8a":
		var col_c: Color = Color("#A86446") if not ghost_desaturated else Color("#9E887E")
		canvas.draw_rect(inner_rect, Color(col_c, alpha))
		canvas.draw_rect(Rect2(center - Vector2(3, 3), Vector2(6, 6)), Color(Color("#6E747B"), alpha))
	elif bid == "V8b":
		var glass_col := Color("#B8EEFF")
		canvas.draw_rect(inner_rect, Color(glass_col, alpha * (0.45 if ghost_desaturated else 0.72)))
		var core_rect: Rect2 = inner_rect.grow(-3.0)
		if not fluid_id.is_empty() or show_arrows:
			canvas.draw_rect(core_rect, Color(fluid_col, alpha * 0.90))
		canvas.draw_line(inner_rect.position + Vector2(2, 2), inner_rect.position + Vector2(inner_rect.size.x - 2, 2), Color(1, 1, 1, alpha * 0.65), 1.0)
	elif bid == "V13":
		canvas.draw_rect(inner_rect, Color(Color("#3D4856"), alpha))
		canvas.draw_rect(inner_rect.grow(-4.0), Color(fluid_col, alpha * 0.95))
		canvas.draw_rect(Rect2(center - Vector2(5, 5), Vector2(10, 10)), Color(Color("#C7D2DF"), alpha * 0.85))
	elif bid == "V9":
		canvas.draw_rect(inner_rect, Color(Color("#596573"), alpha))
		canvas.draw_rect(Rect2(center - Vector2(6, 6), Vector2(12, 12)), Color(Color("#B6843E"), alpha))
		_draw_chevron_arrow(canvas, center, dir_vec, 5.0, Color(fluid_col, alpha))
	else:
		canvas.draw_rect(inner_rect, Color(fluid_col.darkened(0.25), alpha))

	if show_arrows:
		var pulse: float = fposmod(_anim_time * 1.8, 1.0)
		var arrow_pos: Vector2 = center + dir_vec * ((pulse - 0.5) * 10.0)
		_draw_chevron_arrow(canvas, arrow_pos, dir_vec, 4.5, Color(Color("#FFFFFF"), alpha))
		canvas.draw_rect(body_rect, Color(COL_FLUID, 0.75), false, 1.0)


# ==============================================================================
# LAYER 1 SHADOWS & GROUND BUILDINGS (Z=20, Z=30)
# ==============================================================================
func _draw_l1_shadows(canvas: CanvasItem) -> void:
	if world == null:
		return
	var cull: Rect2 = _get_cull_rect()
	for ent_var: Variant in world.entities.values():
		var ent: Dictionary = ent_var as Dictionary
		if int(ent.get("layer", 1)) != SimWorld.Layer.LAYER_GROUND:
			continue
		var rect: Rect2 = _entity_world_rect(ent)
		if not rect.intersects(cull) or not _is_entity_revealed(ent):
			continue
		var bid: String = str(ent.get("building_id", ""))
		if bid in ["V1", "V3", "V12", "T4a", "T4b"]:
			continue
		canvas.draw_rect(Rect2(rect.position + Vector2(1.0, 2.0), rect.size), COL_L1_SHADOW)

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


func _draw_layer1_ground(canvas: CanvasItem) -> void:
	if world == null:
		return
	var cull: Rect2 = _get_cull_rect()

	# Gravel roads decal on terrain (PackedByteArray queried via is_gravel_road)
	if world.grid != null and world.grid.width > 0 and world.grid.height > 0 and world.grid.gravel_roads.size() == world.grid.width * world.grid.height:
		var min_tx: int = clampi(int(floor(cull.position.x / TILE_SIZE)), 0, world.grid.width - 1)
		var max_tx: int = clampi(int(floor(cull.end.x / TILE_SIZE)), 0, world.grid.width - 1)
		var min_ty: int = clampi(int(floor(cull.position.y / TILE_SIZE)), 0, world.grid.height - 1)
		var max_ty: int = clampi(int(floor(cull.end.y / TILE_SIZE)), 0, world.grid.height - 1)
		var g_tex: Texture2D = _load_optional_texture("res://assets/tiles/gravel_road.png")
		for ty: int in range(min_ty, max_ty + 1):
			for tx: int in range(min_tx, max_tx + 1):
				var gt := Vector2i(tx, ty)
				if not world.grid.is_gravel_road(gt) or not _is_tile_explored_or_visible(gt):
					continue
				var gr := Rect2(Vector2(gt) * TILE_SIZE, Vector2(TILE_SIZE, TILE_SIZE))
				if g_tex != null:
					canvas.draw_texture_rect(g_tex, gr, false)
				else:
					canvas.draw_rect(gr.grow(-4.0), Color("#888E96", 0.72))

	for ent_var: Variant in world.entities.values():
		var ent: Dictionary = ent_var as Dictionary
		if int(ent.get("layer", 1)) != SimWorld.Layer.LAYER_GROUND:
			continue
		var rect: Rect2 = _entity_world_rect(ent)
		if not rect.intersects(cull) or not _is_entity_revealed(ent):
			continue
		_draw_ground_building(canvas, ent, rect)


func _draw_ground_building(canvas: CanvasItem, ent: Dictionary, rect: Rect2) -> void:
	_draw_ground_building_body(canvas, ent, rect)


func _draw_ground_building_body(canvas: CanvasItem, ent: Dictionary, rect: Rect2) -> void:
	var bid: String = str(ent.get("building_id", ""))
	var dir: int = int(ent.get("dir", 0)) % 4
	var is_active: bool = bool(ent.get("is_crafting", ent.get("active", false)))
	var eid: int = int(ent.get("entity_id", -1))
	var flash_ratio: float = _get_entity_flash_ratio(eid)

	# Use Dept 5 PNG sprite if present on disk (DO NOT return early before _top!)
	var tex: Texture2D = _get_building_texture(bid, is_active)
	if tex != null:
		var center_px: Vector2 = rect.get_center()
		if bid in DIRECTIONAL_SPRITE_BUILDINGS:
			var rot_rad: float = float(dir) * PI * 0.5
			var rot_rect := Rect2(-rect.size * 0.5, rect.size)
			canvas.draw_set_transform(center_px, rot_rad, Vector2.ONE)
			canvas.draw_texture_rect(tex, rot_rect, false)
			if flash_ratio > 0.0:
				_draw_sprite_hit_flash(canvas, tex, rot_rect, flash_ratio)
			canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			canvas.draw_texture_rect(tex, rect, false)
			if flash_ratio > 0.0:
				_draw_sprite_hit_flash(canvas, tex, rect, flash_ratio)

		var top_tex: Texture2D = _load_optional_texture("res://assets/sprites/buildings/%s_top.png" % bid)
		if top_tex != null:
			var top_rot: float = 0.0
			if bid.begins_with("K"):
				top_rot = _anim_time * (4.2 if is_active else 0.7)
			elif bid == "C1":
				top_rot = _anim_time * 0.45
			elif bid == "T5":
				top_rot = _anim_time * 1.8
			elif bid in ["D1", "D6", "D8"]:
				top_rot = _anim_time * (3.2 if is_active else 0.0)
			else:
				top_rot = _anim_time * (2.5 if is_active else 0.35)
			var top_rect := Rect2(-rect.size * 0.5, rect.size)
			canvas.draw_set_transform(center_px, top_rot, Vector2.ONE)
			canvas.draw_texture_rect(top_tex, top_rect, false)
			if flash_ratio > 0.0:
				_draw_sprite_hit_flash(canvas, top_tex, top_rect, flash_ratio)
			canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		if bid in ["V1", "V3", "V12"]:
			_draw_belt_flow_chevrons(canvas, bid, rect, dir)
		else:
			_draw_building_directional_arrow(canvas, bid, rect, dir)
		return

	_draw_ground_building_procedural(canvas, ent, rect, bid, dir, is_active)
	if flash_ratio > 0.0:
		canvas.draw_rect(rect.grow(-1.0), Color(HIT_FLASH_TINT.r, HIT_FLASH_TINT.g, HIT_FLASH_TINT.b, 0.25 * flash_ratio))
		canvas.draw_rect(rect.grow(-0.5), Color(HIT_FLASH_TINT.r, HIT_FLASH_TINT.g, HIT_FLASH_TINT.b, 0.65 * flash_ratio), false, 1.5)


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
		canvas.draw_rect(inner.grow(-28.0), Color("#38BDF8", pulse))
		canvas.draw_rect(inner.grow(-40.0), Color("#F8FAFC", pulse))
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
			canvas.draw_rect(Rect2(center - Vector2(18, 18), Vector2(36, 36)), Color("#1A2330"))
			canvas.draw_circle(center + Vector2(-8, 0), 6.0, Color("#FF6B2B"))
			canvas.draw_circle(center + Vector2(8, 0), 6.0, Color("#B5C43B"))
			canvas.draw_circle(center + Vector2(0, -10), 6.0, Color("#E2E8F0"))
		else:
			var glow: Color = Color("#FF6B2B") if is_active else Color("#2B3440")
			canvas.draw_rect(inner.grow(-10.0), Color("#121821"))
			canvas.draw_rect(inner.grow(-15.0), glow)
	elif group == "D":
		# Power plants / Battery
		if bid == "D8":
			canvas.draw_circle(center, inner.size.x * 0.28, Color("#121821"))
			var ring_col: Color = COL_ERR if float(ent.get("overheat_timer", 0.0)) > 0.0 else COL_FLUID
			canvas.draw_arc(center, inner.size.x * 0.24, 0.0, TAU, 24, ring_col, 3.0)
			canvas.draw_circle(center, 10.0, COL_POWER)
		elif bid == "D3":
			canvas.draw_rect(Rect2(center - Vector2(12, 10), Vector2(24, 20)), Color("#22C55E"))
			canvas.draw_rect(Rect2(center - Vector2(6, 4), Vector2(12, 8)), COL_POWER)
		else:
			canvas.draw_circle(center, inner.size.x * 0.22, COL_POWER)
			canvas.draw_circle(center, inner.size.x * 0.12, Color("#121821"))
	elif bid == "T5":
		# Radar station
		canvas.draw_circle(center, 14.0, Color("#121821"))
		canvas.draw_arc(center, 12.0, 0.0, TAU, 16, COL_OK, 1.5)
	elif bid == "T9":
		# Repair station cross
		canvas.draw_rect(Rect2(center - Vector2(3, 10), Vector2(6, 20)), COL_OK)
		canvas.draw_rect(Rect2(center - Vector2(10, 3), Vector2(20, 6)), COL_OK)
	elif bid == "T11":
		# Shield projector cyan dome emitter
		canvas.draw_circle(center, 16.0, Color("#121821"))
		canvas.draw_circle(center, 10.0, COL_FLUID)
	elif group == "W":
		# Turret octagonal base (barrel drawn at Z=35)
		canvas.draw_rect(inner.grow(-6.0), Color("#262D38"))
		canvas.draw_circle(center, inner.size.x * 0.26, trim_col)
	elif group == "R":
		# Robot bay: hazard stripes + blueprint center
		canvas.draw_rect(inner.grow(-8.0), Color("#1A2330"))
		canvas.draw_rect(inner.grow(-10.0), Color("#F5B73B"), false, 1.5)
		canvas.draw_circle(center, 8.0, Color("#38BDF8"))
	elif bid == "V5":
		canvas.draw_rect(Rect2(center - Vector2(6, 6), Vector2(12, 12)), Color("#F5B73B"))
	elif bid == "V7":
		canvas.draw_rect(Rect2(center - Vector2(5, 5), Vector2(10, 10)), Color("#38BDF8"))
	elif bid == "V10":
		var f_id: String = str(ent.get("fluid_id", ""))
		var f_col: Color = _get_resource_color(f_id) if not f_id.is_empty() else Color("#1A2330")
		canvas.draw_rect(inner.grow(-8.0), f_col)
	elif bid == "V11":
		canvas.draw_rect(Rect2(center - Vector2(6, 6), Vector2(12, 12)), Color("#FF4D1A"))
	elif bid == "V14":
		canvas.draw_rect(inner.grow(-10.0), Color("#2A3647"))
		canvas.draw_rect(inner.grow(-20.0), Color("#56CCF2"), false, 1.5)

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
		rail_col = Color("#38F2D6")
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


func _draw_belt_flow_chevrons(canvas: CanvasItem, bid: String, rect: Rect2, dir: int) -> void:
	var chevron_col: Color = Color("#F5C37C", 0.85)
	var speed: float = 2.0
	if bid == "V3":
		chevron_col = Color("#E2E8F0", 0.88)
		speed = 4.5
	elif bid == "V12":
		chevron_col = Color("#72F9E4", 0.92)
		speed = 9.0
	var dv: Vector2 = _dir_to_vec(dir)
	var phase: float = fposmod(_anim_time * speed * 0.5, 1.0)
	var safe_rect: Rect2 = rect.grow(-4.0)
	for k: int in range(-1, 2):
		var offset_px: float = (float(k) + phase - 0.5) * 10.0
		var p: Vector2 = rect.get_center() + dv * offset_px
		if safe_rect.has_point(p):
			_draw_chevron_arrow(canvas, p, dv, 4.0, chevron_col)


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
			# Stone Wall: staggered stone blocks
			canvas.draw_rect(inner, Color("#70757D"))
			canvas.draw_line(Vector2(inner.position.x, c.y), Vector2(inner.end.x, c.y), Color("#4A4F57"), 1.0)
			canvas.draw_line(Vector2(c.x, inner.position.y), Vector2(c.x, c.y), Color("#4A4F57"), 1.0)
		"T2":
			canvas.draw_rect(inner, Color("#7A4942"))
			canvas.draw_rect(inner.grow(-4.0), Color("#596573"), false, 2.0)
		"T3":
			# Mechanical Door
			canvas.draw_rect(inner, Color("#596573"))
			canvas.draw_rect(Rect2(c - Vector2(6, 10), Vector2(12, 20)), Color("#B6843E"))
		"T4a":
			# Resin Slow Trap: iron grate + glowing amber resin pool
			canvas.draw_rect(inner, Color("#333B45"))
			canvas.draw_circle(c, 9.0, Color("#E8921F"))
			canvas.draw_circle(c - Vector2(2, 2), 3.0, Color("#FFD580"))
		"T4b":
			# Gunpowder Landmine: dark steel disc + blinking red LED
			canvas.draw_rect(inner, Color("#262D38"))
			canvas.draw_circle(c, 10.0, Color("#3D4856"))
			var blink: float = 0.4 + 0.6 * absf(sin(_anim_time * 3.0))
			canvas.draw_circle(c, 3.5, Color(COL_ERR, blink))
		"T6a":
			# 1x1 Concrete Wall
			canvas.draw_rect(inner, Color("#8C949E"))
			canvas.draw_rect(inner.grow(-3.0), Color("#6E7680"), false, 1.0)
		"T6b":
			# 2x2 Large Concrete Wall: cross ribs + corner chamfers
			canvas.draw_rect(inner, Color("#8C949E"))
			canvas.draw_line(Vector2(c.x, inner.position.y), Vector2(c.x, inner.end.y), Color("#59616B"), 3.0)
			canvas.draw_line(Vector2(inner.position.x, c.y), Vector2(inner.end.x, c.y), Color("#59616B"), 3.0)
			canvas.draw_rect(inner.grow(-5.0), Color("#464E58"), false, 2.0)
		"T7a":
			# 1x1 Steel Lightning Wall: 1 copper lightning pin
			canvas.draw_rect(inner, Color("#465566"))
			canvas.draw_circle(c, 4.0, Color("#FF9F5A"))
			canvas.draw_circle(c, 1.5, COL_POWER)
		"T7b":
			# 2x2 Large Steel Lightning Wall: V-ribs + 4 copper rods
			canvas.draw_rect(inner, Color("#465566"))
			canvas.draw_rect(inner.grow(-4.0), Color("#38BDF8"), false, 1.0)
			for off: Vector2 in [Vector2(-12, -12), Vector2(12, -12), Vector2(-12, 12), Vector2(12, 12)]:
				canvas.draw_circle(c + off, 3.5, Color("#FF9F5A"))
		"T8":
			# Pass-through fortified wall
			canvas.draw_rect(inner, Color("#6C7580"))
			canvas.draw_rect(Rect2(c - Vector2(6, 6), Vector2(12, 12)), Color("#1A2330"))
		"T10a":
			# 1x1 Super Frame Wall: dark titanium + silver rim + 1 cyan core
			canvas.draw_rect(inner, Color("#2E3947"))
			canvas.draw_rect(inner.grow(-2.0), Color("#C7D2DF"), false, 1.5)
			canvas.draw_rect(Rect2(c - Vector2(4, 4), Vector2(8, 8)), Color("#38F2D6"))
		"T10b":
			# 2x2 Large Super Frame Wall: 4 diagonal fins + cyan energy bar
			canvas.draw_rect(inner, Color("#2E3947"))
			canvas.draw_rect(inner.grow(-3.0), Color("#C7D2DF"), false, 2.0)
			canvas.draw_line(inner.position + Vector2(4, 4), inner.end - Vector2(4, 4), Color("#38F2D6"), 2.0)
			canvas.draw_line(inner.position + Vector2(inner.size.x - 4, 4), inner.position + Vector2(4, inner.size.y - 4), Color("#38F2D6"), 2.0)
			canvas.draw_rect(Rect2(c - Vector2(7, 7), Vector2(14, 14)), Color("#38F2D6"))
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
func _draw_layer1_actors(canvas: CanvasItem) -> void:
	if world == null:
		return
	var cull: Rect2 = _get_cull_rect()

	# 1. Belt items from optional Dept 2 snapshot (Dictionary or Array)
	var belt_items: Array = _query_belt_items()
	for item_var: Variant in belt_items:
		var item: Dictionary = item_var as Dictionary
		var wpos: Vector2 = item.get("world_pos", Vector2.ZERO) as Vector2
		if not cull.has_point(wpos):
			continue
		var tile := Vector2i(int(floor(wpos.x / TILE_SIZE)), int(floor(wpos.y / TILE_SIZE)))
		if not _is_tile_explored_or_visible(tile):
			continue
		var rid: String = str(item.get("resource_id", "stone"))
		_draw_resource_icon(canvas, wpos, rid, 12.0)

	# 2. Rotating Turret Barrels (W1, W3..W9) with firing recoil + brass shell casings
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
		_draw_turret_barrel(canvas, bid, rect.get_center(), angle, recoil_px, _get_entity_flash_ratio(eid))

	for c_dict: Dictionary in _shell_casings:
		var c_pos: Vector2 = c_dict["pos"] as Vector2
		if cull.has_point(c_pos):
			var alpha_c: float = clampf(float(c_dict["ttl"]) / 0.32, 0.0, 1.0)
			canvas.draw_rect(Rect2(c_pos - Vector2(1.0, 0.75), Vector2(2.0, 1.5)), Color("#F5B73B", alpha_c))

	# 3. Ground Combat Units & Ground Enemies (if CombatSystem is attached)
	if world.combat_system != null:
		_draw_combat_actors(canvas, cull, false)


func _query_belt_items() -> Array:
	if world.has_method("get_belt_items_snapshot"):
		var raw: Variant = world.call("get_belt_items_snapshot")
		if raw is Array:
			return raw as Array
		elif raw is Dictionary:
			var list: Array = []
			var dict_snap: Dictionary = raw as Dictionary
			for origin_var: Variant in dict_snap.keys():
				var origin: Vector2i = origin_var as Vector2i
				var entry: Dictionary = dict_snap[origin_var] as Dictionary
				var center: Vector2 = (Vector2(origin) + Vector2(0.5, 0.5)) * TILE_SIZE
				if entry.has("lanes"):
					for lane_var: Variant in (entry["lanes"] as Array):
						var lane: Dictionary = lane_var as Dictionary
						var d: int = posmod(int(lane.get("dir", 0)), 4)
						var fd: int = posmod(int(lane.get("from_dir", d)), 4)
						var prog: float = float(lane.get("progress", 0.5))
						list.append({
							"world_pos": _compute_belt_item_world_pos(center, fd, d, prog),
							"resource_id": str(lane.get("resource_id", "stone")),
						})
				else:
					var d: int = posmod(int(entry.get("dir", 0)), 4)
					var fd: int = posmod(int(entry.get("from_dir", d)), 4)
					var prog: float = float(entry.get("progress", 0.5))
					list.append({
						"world_pos": _compute_belt_item_world_pos(center, fd, d, prog),
						"resource_id": str(entry.get("resource_id", "stone")),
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


func _draw_turret_barrel(canvas: CanvasItem, bid: String, center: Vector2, angle: float, recoil_px: float = 0.0, flash_ratio: float = 0.0) -> void:
	var draw_center: Vector2 = center - Vector2.from_angle(angle) * recoil_px
	var t_tex: Texture2D = _load_optional_texture("res://assets/sprites/buildings/%s_turret.png" % bid)
	if t_tex != null:
		var t_size: Vector2 = t_tex.get_size()
		var t_rect := Rect2(-t_size * 0.5, t_size)
		canvas.draw_set_transform(draw_center, angle, Vector2.ONE)
		canvas.draw_texture_rect(t_tex, t_rect, false)
		if flash_ratio > 0.0:
			_draw_sprite_hit_flash(canvas, t_tex, t_rect, flash_ratio)
		canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var dir_v := Vector2(cos(angle), sin(angle))
	var perp := Vector2(-dir_v.y, dir_v.x)
	var barrel_len: float = 12.0 if bid == "W1" else (24.0 if bid == "W9" else 16.0)
	var barrel_w: float = 4.0 if bid == "W1" else (8.0 if bid == "W9" else 5.5)

	canvas.draw_line(draw_center, draw_center + dir_v * barrel_len, COL_OUTLINE, barrel_w + 2.0)
	canvas.draw_line(draw_center, draw_center + dir_v * (barrel_len - 1.0), Color("#E64B4B"), barrel_w)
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
	if world == null:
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
				{ "key": "liquid_fuel", "col": Color("#FF6B2B") },
				{ "key": "lubricant", "col": Color("#B5C43B") },
				{ "key": "plastic", "col": Color("#E2E8F0") },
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
			var badge_pos: Vector2 = rect.position + Vector2(rect.size.x - 10.0, 10.0)
			canvas.draw_rect(Rect2(badge_pos - Vector2(7, 7), Vector2(14, 14)), COL_OUTLINE)
			if rec_id.is_empty():
				var blink: float = 0.5 + 0.5 * sin(_anim_time * 4.0)
				canvas.draw_rect(Rect2(badge_pos - Vector2(6, 6), Vector2(12, 12)), Color(COL_WARN, blink), false, 1.5)
				canvas.draw_circle(badge_pos + Vector2(0, 3), 1.5, COL_WARN)
				canvas.draw_arc(badge_pos + Vector2(0, -1), 3.0, PI, TAU * 0.9, 6, COL_WARN, 1.5)
			else:
				var out_res: String = _resolve_recipe_primary_output(rec_id)
				_draw_resource_icon(canvas, badge_pos, out_res, 10.0)

		# Building warning pills (DESIGN.md §7.3)
		var warnings: Array[String] = world.get_building_warnings(eid)
		if not warnings.is_empty():
			var pill_y: float = rect.position.y - 6.0
			var start_x: float = rect.get_center().x - float(warnings.size() - 1) * 9.0
			for i: int in range(warnings.size()):
				var w_code: String = warnings[i]
				_draw_warning_pill(canvas, Vector2(start_x + float(i) * 18.0, pill_y), w_code)

	_draw_queued_blueprints(canvas, cull)


func _draw_queued_blueprints(canvas: CanvasItem, cull: Rect2) -> void:
	if world == null or not world.has_method("get_build_queue_snapshot"):
		return
	var queue: Array = world.call("get_build_queue_snapshot") as Array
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
			var tex: Texture2D = _get_building_texture(bid, false)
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
				var brk_col := Color("#38BDF8", 0.95)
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
			var decon_col := Color("#FF6B6B")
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
	var out_buf: Dictionary = ent.get("output_buffer", {}) as Dictionary
	var fill_ratios: Array = ent.get("output_fill_ratios", []) as Array
	var max_buf: float = maxf(1.0, float(ent.get("output_capacity", 20.0)))
	var bar_w: float = 5.0
	var bar_h: float = 16.0
	var base_pos := Vector2(rect.position.x + 6.0, rect.position.y + 6.0)
	for i: int in range(specs.size()):
		var sp: Dictionary = specs[i]
		var key: String = str(sp["key"])
		var ratio: float = clampf(float(fill_ratios[i]), 0.0, 1.0) if i < fill_ratios.size() else clampf(float(out_buf.get(key, 0.0)) / max_buf, 0.0, 1.0)
		var r := Rect2(base_pos + Vector2(float(i) * 7.0, 0.0), Vector2(bar_w, bar_h))
		canvas.draw_rect(r.grow(1.0), COL_OUTLINE)
		canvas.draw_rect(r, Color("#121821"))
		if ratio > 0.0:
			var fill_h: float = bar_h * ratio
			var col: Color = sp["col"] as Color
			if ratio >= 1.0:
				col = COL_ERR
			elif ratio >= 0.85:
				col = COL_WARN
			canvas.draw_rect(Rect2(r.position.x, r.end.y - fill_h, bar_w, fill_h), col)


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
			border_col = Color("#FF6B2B")
			glyph_col = Color("#FF6B2B")
		"OUTPUT_FULL":
			border_col = COL_WARN
			glyph_col = COL_WARN
		"OVERHEAT":
			border_col = COL_ERR
			glyph_col = COL_ERR
		"ACID_DAMAGE":
			border_col = COL_ERR
			glyph_col = Color("#76FF03")

	var pill := Rect2(center - Vector2(7, 7), Vector2(14, 14))
	canvas.draw_rect(pill, COL_OUTLINE)
	canvas.draw_rect(pill, Color(border_col, pulse), false, 1.5)
	# Crisp miniature symbol
	if w_code == "NO_POWER":
		canvas.draw_line(center + Vector2(1, -4), center + Vector2(-2, 0), glyph_col, 1.5)
		canvas.draw_line(center + Vector2(-2, 0), center + Vector2(2, 0), glyph_col, 1.5)
		canvas.draw_line(center + Vector2(2, 0), center + Vector2(-1, 4), glyph_col, 1.5)
	elif w_code == "NO_WATER":
		canvas.draw_circle(center + Vector2(0, 1), 3.0, glyph_col)
		canvas.draw_line(center - Vector2(4, 4), center + Vector2(4, 4), COL_ERR, 1.5)
	else:
		canvas.draw_line(center - Vector2(0, 4), center + Vector2(0, 1), glyph_col, 2.0)
		canvas.draw_circle(center + Vector2(0, 3.5), 1.5, glyph_col)


# ==============================================================================
# HDR EMISSIVE PASS (Z=45, Additive Blend)
# ==============================================================================
func _draw_emissive_layer(canvas: CanvasItem) -> void:
	if world == null:
		return
	var cull: Rect2 = _get_cull_rect()

	for ent_var: Variant in world.entities.values():
		var ent: Dictionary = ent_var as Dictionary
		var rect: Rect2 = _entity_world_rect(ent)
		if not rect.intersects(cull) or not _is_entity_revealed(ent):
			continue
		var bid: String = str(ent.get("building_id", ""))
		var eid: int = int(ent.get("entity_id", -1))
		var em_tex: Texture2D = _load_optional_texture("res://assets/sprites/buildings/%s_emissive.png" % bid)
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

		var em_tint := Color(1.45, 1.45, 1.45, alpha_em)
		if bid == "D8":
			var is_overheat: bool = float(ent.get("overheat_timer", 0.0)) > 0.0 or world.get_building_warnings(eid).has("OVERHEAT")
			if is_overheat:
				var pulse_red: float = 0.65 + 0.35 * absf(sin(_anim_time * 8.0))
				em_tint = Color(1.75, 0.35, 0.25, pulse_red)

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
			var pd_sz: Vector2 = pd_em.get_size()
			canvas.draw_set_transform(world.drone.position, _drone_visual_angle, Vector2.ONE)
			canvas.draw_texture_rect(pd_em, Rect2(-pd_sz * 0.5, pd_sz), false, Color(1.45, 1.45, 1.45, 1.0))
			canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Friendly units, VISIBLE enemies, T11 Hexagonal Shield Domes & projectiles
	if world.combat_system != null:
		var cs: Variant = world.combat_system
		var hdr_unit_tint := Color(1.45, 1.45, 1.45, 1.0)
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
				var usz: Vector2 = u_em.get_size()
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
				var esz: Vector2 = e_em.get_size()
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
						var hex_pts: PackedVector2Array = _build_hexagon_points(sh_center, sh_rad, hex_rot, true)
						canvas.draw_polyline(hex_pts, Color(0.35, 1.25, 1.55, 0.34 * hp_ratio), 2.0)
						var ray_col := Color(0.55, 1.45, 1.65, 0.72 * hp_ratio)
						for k: int in range(6):
							var pt: Vector2 = hex_pts[k]
							var inward: Vector2 = (sh_center - pt).normalized()
							canvas.draw_line(pt, pt + inward * 9.0, ray_col, 1.5)
							canvas.draw_circle(pt, 2.2, ray_col)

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
			var hdr_core := Color(1.35, 1.35, 1.35, 0.85)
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
	if world == null:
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
	if world == null:
		return
	var cull: Rect2 = _get_cull_rect()
	var eff: int = get_effective_view_mode()

	# 1. Layer 2 Power Poles & Diodes (D2a, D2b, D4) + Power Wires
	_draw_power_network(canvas, cull, eff)

	# 2. PlayerDrone (22x22 rounded shuttle, 2 claws, NO weapon barrel)
	if world.drone != null and world.drone.alive and cull.has_point(world.drone.position):
		_draw_player_drone(canvas)

	# 3. Combat air drones, air enemies, projectiles & T11 shield domes
	if world.combat_system != null:
		_draw_combat_actors(canvas, cull, true)


func _draw_power_network(canvas: CanvasItem, cull: Rect2, eff: int) -> void:
	var wire_alpha: float = 0.65
	var wire_width: float = 1.5
	if eff == ViewMode.PIPE_XRAY:
		wire_alpha = 0.20
	elif eff == ViewMode.POWER_GRID:
		wire_alpha = 1.0
		wire_width = 2.0

	var links: Array[Dictionary] = _get_power_links()
	var wire_col := Color(COL_POWER, wire_alpha)
	for lnk: Dictionary in links:
		var p1: Vector2 = lnk["a"] as Vector2
		var p2: Vector2 = lnk["b"] as Vector2
		var seg_rect: Rect2 = Rect2(p1, Vector2.ZERO).expand(p2).grow(16.0)
		if not seg_rect.intersects(cull):
			continue
		canvas.draw_line(p1, p2, wire_col, wire_width)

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
				if flash_ratio > 0.0:
					_draw_sprite_hit_flash(canvas, tex, rot_rect, flash_ratio)
				canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
				if mode_s != "diode":
					canvas.draw_circle(c, 3.5, COL_OK if mode_s == "switch_on" else COL_ERR)
			else:
				canvas.draw_texture_rect(tex, rect, false)
				if flash_ratio > 0.0:
					_draw_sprite_hit_flash(canvas, tex, rect, flash_ratio)
		elif bid == "D2a":
			# 1x1 Power Pole: single steel post + 2 yellow ceramic insulators
			canvas.draw_rect(Rect2(c - Vector2(5, 5), Vector2(10, 10)), COL_OUTLINE)
			canvas.draw_rect(Rect2(c - Vector2(4, 4), Vector2(8, 8)), Color("#596573"))
			canvas.draw_circle(c + Vector2(-4, -3), 2.5, COL_POWER)
			canvas.draw_circle(c + Vector2(4, 3), 2.5, COL_POWER)
		elif bid == "D2b":
			# 2x2 Transmission Tower: X lattice + 4 insulators + yellow power ring
			canvas.draw_rect(rect.grow(-6.0), COL_OUTLINE, false, 2.0)
			canvas.draw_line(rect.position + Vector2(8, 8), rect.end - Vector2(8, 8), Color("#94A3B8"), 2.5)
			canvas.draw_line(rect.position + Vector2(rect.size.x - 8, 8), rect.position + Vector2(8, rect.size.y - 8), Color("#94A3B8"), 2.5)
			for off: Vector2 in [Vector2(-14, -14), Vector2(14, -14), Vector2(-14, 14), Vector2(14, 14)]:
				canvas.draw_circle(c + off, 3.5, COL_POWER)
			canvas.draw_arc(c, 12.0, 0.0, TAU, 16, Color(COL_POWER, wire_alpha), 1.5)
		elif bid == "D4":
			# 1x1 Switch & One-Way Diode
			canvas.draw_rect(Rect2(c - Vector2(9, 9), Vector2(18, 18)), COL_OUTLINE)
			var body_c: Color = COL_ERR if mode_s == "switch_off" else Color("#2E3947")
			canvas.draw_rect(Rect2(c - Vector2(8, 8), Vector2(16, 16)), body_c)
			if mode_s == "diode":
				_draw_filled_triangle(canvas, c, _dir_to_vec(dir), 5.0, COL_POWER)
			else:
				canvas.draw_circle(c, 4.0, COL_OK if mode_s == "switch_on" else COL_ERR)

		if eff == ViewMode.POWER_GRID:
			var def: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary
			var p_rad: float = float(def.get("power_range_tiles", 6.0)) * TILE_SIZE
			canvas.draw_arc(c, p_rad, 0.0, TAU, 40, Color(COL_POWER, 0.35), 1.0)


func _get_power_links() -> Array[Dictionary]:
	if world.has_method("get_power_links_snapshot"):
		var raw_links: Array = world.call("get_power_links_snapshot") as Array
		var resolved: Array[Dictionary] = []
		for lnk_var: Variant in raw_links:
			var lnk: Dictionary = lnk_var as Dictionary
			if lnk.has("a") and lnk.has("b"):
				resolved.append(lnk)
			elif lnk.has("from") and lnk.has("to"):
				var ta: Vector2i = lnk["from"] as Vector2i
				var tb: Vector2i = lnk["to"] as Vector2i
				resolved.append({
					"a": (Vector2(ta) + Vector2(0.5, 0.5)) * TILE_SIZE,
					"b": (Vector2(tb) + Vector2(0.5, 0.5)) * TILE_SIZE,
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
				"pos": _entity_world_rect(ent).get_center(),
				"range_px": range_tiles * TILE_SIZE,
				"is_pole": bid in ["D2a", "D2b", "D4"],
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
				_cached_power_links.append({ "a": pa, "b": pb })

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

	# 1. Mining beam (#FFE047) + progress ring
	if world.drone.mine_tile.x >= 0 and world.drone.mine_tile.y >= 0 and world.drone.is_in_mine_range(world.drone.mine_tile):
		var dep_id: String = world.grid.get_deposit(world.drone.mine_tile)
		if world.can_drone_mine_resource(dep_id):
			var target_px := Vector2((float(world.drone.mine_tile.x) + 0.5) * TILE_SIZE, (float(world.drone.mine_tile.y) + 0.5) * TILE_SIZE)
			canvas.draw_line(pos + fwd * 8.0, target_px, Color(COL_POWER, 0.80), 2.0)
			canvas.draw_circle(target_px, 4.0 + sin(_anim_time * 12.0) * 1.5, Color(COL_POWER, 0.65))
			var mine_prog: float = clampf(world.drone.mine_progress, 0.0, 1.0)
			canvas.draw_arc(target_px, 10.0, 0.0, TAU, 16, Color(COL_POWER, 0.25), 1.5)
			if mine_prog > 0.01:
				canvas.draw_arc(target_px, 10.0, -PI * 0.5, -PI * 0.5 + TAU * mine_prog, 16, Color(COL_POWER, 0.95), 2.0)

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
					var beam_col: Color = Color("#FF6B6B") if is_decon else COL_FLUID
					canvas.draw_line(pos + fwd * 8.0, target_px, Color(beam_col, 0.85), 2.0)
					canvas.draw_circle(target_px, 4.5 + sin(_anim_time * 14.0) * 1.5, Color(beam_col, 0.75))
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
		var tex_size: Vector2 = tex.get_size()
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
	canvas.draw_line(claw_l, claw_l + fwd * 5.0 - perp * 1.5, Color("#F5B73B"), 2.0)
	canvas.draw_line(claw_r, claw_r + fwd * 5.0 + perp * 1.5, Color("#F5B73B"), 2.0)
	canvas.draw_circle(pos, 4.0, COL_DRONE_CORE)
	canvas.draw_circle(pos, 2.0, Color("#F8FAFC"))


func _draw_combat_actors(canvas: CanvasItem, cull: Rect2, air_pass: bool) -> void:
	var cs: Variant = world.combat_system
	if cs == null:
		return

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
		var u_tex: Texture2D = _load_optional_texture("res://assets/sprites/units/%s.png" % uid_str) if not uid_str.is_empty() else null
		if u_tex != null:
			var ang: float = float(_unit_angles.get(uid, 0.0))
			var sz: Vector2 = u_tex.get_size()
			var ur := Rect2(-sz * 0.5, sz)
			canvas.draw_set_transform(pos, ang, Vector2.ONE)
			canvas.draw_texture_rect(u_tex, ur, false)
			if u_flash > 0.0:
				_draw_sprite_hit_flash(canvas, u_tex, ur, u_flash)
			canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			continue
		var size_px: float = float(u.get("size_px", 20.0))
		var half: float = size_px * 0.5
		canvas.draw_rect(Rect2(pos - Vector2(half + 1, half + 1), Vector2(size_px + 2, size_px + 2)), COL_OUTLINE)
		canvas.draw_rect(Rect2(pos - Vector2(half, half), Vector2(size_px, size_px)), Color("#38BDF8"))
		canvas.draw_circle(pos, half * 0.45, Color("#F5B73B"))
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
		var e_tex: Texture2D = _load_optional_texture("res://assets/sprites/units/%s.png" % eid_str) if not eid_str.is_empty() else null
		if e_tex != null:
			var ang: float = float(_enemy_angles.get(e_uid, 0.0))
			var esz: Vector2 = e_tex.get_size()
			var er := Rect2(-esz * 0.5, esz)
			canvas.draw_set_transform(pos, ang, Vector2.ONE)
			canvas.draw_texture_rect(e_tex, er, false)
			if e_flash > 0.0:
				_draw_sprite_hit_flash(canvas, e_tex, er, e_flash)
			canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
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
						var hex_fill: PackedVector2Array = _build_hexagon_points(sh_center, sh_rad, hex_rot, false)
						var hex_border: PackedVector2Array = _build_hexagon_points(sh_center, sh_rad, hex_rot, true)
						var hex_inner: PackedVector2Array = _build_hexagon_points(sh_center, sh_rad * 0.92, -hex_rot * 1.5, true)
						canvas.draw_colored_polygon(hex_fill, Color(COL_FLUID, 0.07 * hp_ratio))
						canvas.draw_polyline(hex_border, Color(COL_FLUID, 0.52 * hp_ratio), 1.5)
						canvas.draw_polyline(hex_inner, Color(COL_FLUID, 0.22 * hp_ratio), 1.0)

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
func _draw_resource_icon(canvas: CanvasItem, center: Vector2, resource_id: String, size_px: float) -> void:
	var tex: Texture2D = null
	if size_px <= 14.0:
		tex = _load_optional_texture("res://assets/icons/resources/%s_belt.png" % resource_id)
	if tex == null:
		tex = _load_optional_texture("res://assets/icons/resources/%s.png" % resource_id)
	var half: float = size_px * 0.5
	if tex != null:
		canvas.draw_texture_rect(tex, Rect2(center - Vector2(half, half), Vector2(size_px, size_px)), false)
		return

	var col: Color = _get_resource_color(resource_id)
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


func _draw_sprite_hit_flash(canvas: CanvasItem, tex: Texture2D, draw_rect: Rect2, flash_ratio: float) -> void:
	if flash_ratio <= 0.0 or tex == null:
		return
	var mask_tex: Texture2D = _get_silhouette_texture(tex)
	if mask_tex != null:
		canvas.draw_texture_rect(
			mask_tex,
			draw_rect,
			false,
			Color(HIT_FLASH_TINT.r, HIT_FLASH_TINT.g, HIT_FLASH_TINT.b, HIT_FLASH_MAX_ALPHA * flash_ratio)
		)


func _get_silhouette_texture(src_tex: Texture2D) -> Texture2D:
	if src_tex == null:
		return null
	if _silhouette_cache.has(src_tex):
		return _silhouette_cache[src_tex] as Texture2D
	var img: Image = src_tex.get_image()
	if img == null or img.is_empty():
		_silhouette_cache[src_tex] = null
		return null
	var mask: Image = img.duplicate() as Image
	if mask.is_compressed():
		mask.decompress()
	if mask.get_format() != Image.FORMAT_RGBA8:
		mask.convert(Image.FORMAT_RGBA8)
	var w: int = mask.get_width()
	var h: int = mask.get_height()
	var bytes: PackedByteArray = mask.get_data()
	var byte_len: int = bytes.size()
	var idx: int = 0
	while idx + 3 < byte_len:
		if bytes[idx + 3] > 0:
			bytes[idx] = 255
			bytes[idx + 1] = 255
			bytes[idx + 2] = 255
		idx += 4
	var out_img: Image = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, bytes)
	var out_tex: ImageTexture = ImageTexture.create_from_image(out_img)
	_silhouette_cache[src_tex] = out_tex
	return out_tex


func _get_building_texture(building_id: String, is_active: bool) -> Texture2D:
	if is_active:
		var act_tex: Texture2D = _load_optional_texture("res://assets/sprites/buildings/%s_active.png" % building_id)
		if act_tex != null:
			return act_tex
	return _load_optional_texture("res://assets/sprites/buildings/%s_idle.png" % building_id)


func _load_optional_texture(path: String) -> Texture2D:
	if _texture_cache.has(path):
		return _texture_cache[path] as Texture2D
	if _missing_texture_cache.has(path):
		return null
	var abs_path: String = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path) or FileAccess.file_exists(abs_path):
		var img: Image = Image.load_from_file(abs_path)
		if img != null and not img.is_empty():
			var itex: ImageTexture = ImageTexture.create_from_image(img)
			_texture_cache[path] = itex
			return itex
	if ResourceLoader.exists(path):
		var res: Resource = ResourceLoader.load(path)
		if res is Texture2D:
			_texture_cache[path] = res
			return res as Texture2D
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
