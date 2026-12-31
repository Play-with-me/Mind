class_name VfxManager
extends Node2D

# Pooled Tactical Neo-Cyber VFX Manager (CY-02, MAX_PARTICLES = 420, MAX_SMOKE_PARTICLES = 110, MAX_AMBIENT_PARTICLES = 36)
# Sits at Z=62 (above Layer 2 Air at Z=60, under Fog of War at Z=65).
# Smoke/ambient quota guards ensure ambient VFX NEVER overwrite combat streaks/rings/sparks.

const TILE_SIZE: float = 32.0
const MAX_PARTICLES: int = 420
const MAX_SMOKE_PARTICLES: int = 110
const MAX_AMBIENT_PARTICLES: int = 36
const SMOKE_POWER_BUILDINGS: Array[String] = ["D1", "D5", "D6", "D8"]

const COL_NORDIC_AMBER := Color(1.55, 0.96, 0.42, 1.0)
const COL_NORDIC_COPPER := Color(1.42, 0.78, 0.52, 1.0)
const COL_NORDIC_PATINA := Color(0.50, 1.44, 1.32, 1.0)
const COL_NORDIC_BLUE := Color(0.52, 1.24, 1.62, 1.0)
const COL_NORDIC_BLUE_LT := Color(0.82, 1.45, 1.82, 1.0)
const COL_NORDIC_CORAL := Color(1.65, 0.62, 0.52, 1.0)
const COL_NORDIC_POWER := Color(1.58, 1.24, 0.72, 1.0)
const SMOKE_TONES: Array[Color] = [
	Color("#82919E", 0.68),
	Color("#4E5B69", 0.64),
	Color("#27303A", 0.60),
]

const SHAPE_SQUARE: int = 0
const SHAPE_STREAK: int = 1
const SHAPE_RING: int = 2
const SHAPE_HOLO: int = 3

var world: SimWorld = null
var camera: GameCamera = null
var renderer: WorldRenderer = null
var vfx_enabled: bool = true

var _pool: Array[Dictionary] = []
var _cursor: int = 0
var _active_count: int = 0
var _smoke_count: int = 0
var _ambient_count: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _smoke_timer: float = 0.0
var _drone_spark_timer: float = 0.0
var _drone_thruster_timer: float = 0.0
var _biome_ambient_timer: float = 0.0

# Previous-frame trackers for automatic combat & destruction VFX
var _has_prev_combat_snapshot: bool = false
var _prev_proj_uids: Dictionary = {} # uid -> { pos, is_enemy, is_drone }
var _prev_enemies: Dictionary = {}   # uid -> { pos, size_px, max_hp }
var _prev_entities: Dictionary = {}  # eid -> { center, size_px }
var _prev_turret_fired_tick: Dictionary = {}
var _prev_turret_cd: Dictionary = {}


func _init() -> void:
	_rng.randomize()
	_pool.resize(MAX_PARTICLES)
	for i: int in range(MAX_PARTICLES):
		_pool[i] = {
			"active": false,
			"pos": Vector2.ZERO,
			"vel": Vector2.ZERO,
			"col": Color.WHITE,
			"size_px": 2.0,
			"life": 0.0,
			"max_life": 1.0,
			"gravity_y": 0.0,
			"shape": SHAPE_SQUARE,
			"is_smoke": false,
			"is_ambient": false,
		}


func _ready() -> void:
	z_index = 62
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func set_world(p_world: SimWorld) -> void:
	world = p_world
	_has_prev_combat_snapshot = false
	_prev_proj_uids.clear()
	_prev_enemies.clear()
	_prev_entities.clear()
	_prev_turret_fired_tick.clear()
	_prev_turret_cd.clear()
	_clear_all_particles()


func set_camera(p_camera: GameCamera) -> void:
	camera = p_camera


func set_renderer(p_renderer: WorldRenderer) -> void:
	renderer = p_renderer


func set_vfx_enabled(enabled: bool) -> void:
	vfx_enabled = enabled
	if not vfx_enabled:
		_clear_all_particles()


func spawn_particle(
	pos: Vector2,
	vel: Vector2,
	col: Color,
	size_px: float,
	life_s: float,
	gravity_y: float = 0.0,
	shape: int = SHAPE_SQUARE,
	is_smoke: bool = false,
	is_ambient: bool = false
) -> void:
	if not vfx_enabled or life_s <= 0.0:
		return
	if is_smoke and _smoke_count >= MAX_SMOKE_PARTICLES:
		return
	if is_ambient and _ambient_count >= MAX_AMBIENT_PARTICLES:
		return

	var slot_idx: int = -1
	for attempt: int in range(MAX_PARTICLES):
		var idx: int = (_cursor + attempt) % MAX_PARTICLES
		var item: Dictionary = _pool[idx]
		if not bool(item["active"]):
			slot_idx = idx
			break

	if slot_idx == -1:
		# Pool full: prefer overwriting an ambient/smoke particle so they never kill combat VFX.
		if not is_smoke and not is_ambient:
			for attempt: int in range(MAX_PARTICLES):
				var idx: int = (_cursor + attempt) % MAX_PARTICLES
				var item: Dictionary = _pool[idx]
				if bool(item["is_ambient"]) or bool(item["is_smoke"]):
					slot_idx = idx
					break
		if slot_idx == -1:
			if is_smoke or is_ambient:
				return
			slot_idx = _cursor
		var old_p: Dictionary = _pool[slot_idx]
		if bool(old_p["is_smoke"]):
			_smoke_count = maxi(0, _smoke_count - 1)
		if bool(old_p["is_ambient"]):
			_ambient_count = maxi(0, _ambient_count - 1)
	else:
		_active_count += 1

	_cursor = (slot_idx + 1) % MAX_PARTICLES
	var p: Dictionary = _pool[slot_idx]
	p["active"] = true
	p["pos"] = pos
	p["vel"] = vel
	p["col"] = col
	p["size_px"] = maxf(1.0, size_px)
	p["life"] = life_s
	p["max_life"] = life_s
	p["gravity_y"] = gravity_y
	p["shape"] = clampi(shape, SHAPE_SQUARE, SHAPE_HOLO)
	p["is_smoke"] = is_smoke
	p["is_ambient"] = is_ambient
	if is_smoke:
		_smoke_count += 1
	if is_ambient:
		_ambient_count += 1


func spawn_smoke(pos: Vector2) -> void:
	if not vfx_enabled or _smoke_count >= MAX_SMOKE_PARTICLES:
		return
	var vx: float = _rng.randf_range(-8.0, 8.0)
	var vy: float = _rng.randf_range(-24.0, -14.0)
	var sz: float = _rng.randf_range(3.0, 5.0)
	var col: Color = SMOKE_TONES[_rng.randi() % SMOKE_TONES.size()]
	spawn_particle(
		pos + Vector2(_rng.randf_range(-3.0, 3.0), _rng.randf_range(-2.0, 2.0)),
		Vector2(vx, vy),
		col,
		sz,
		_rng.randf_range(0.65, 1.05),
		-6.0,
		SHAPE_SQUARE,
		true
	)


func spawn_spark(pos: Vector2, base_col: Color, count: int = 3) -> void:
	if not vfx_enabled:
		return
	var n: int = clampi(count, 1, 14)
	for i: int in range(n):
		var ang: float = _rng.randf_range(0.0, TAU)
		var spd: float = _rng.randf_range(58.0, 145.0)
		var vel := Vector2(cos(ang), sin(ang)) * spd
		var col := Color(
			clampf(base_col.r * _rng.randf_range(1.05, 1.30), 0.0, 1.85),
			clampf(base_col.g * _rng.randf_range(1.05, 1.25), 0.0, 1.85),
			clampf(base_col.b * _rng.randf_range(1.0, 1.20), 0.0, 1.85),
			1.0
		)
		var shp: int = SHAPE_STREAK if (i % 2 == 0) else SHAPE_SQUARE
		spawn_particle(pos, vel, col, _rng.randf_range(2.8, 4.2), _rng.randf_range(0.22, 0.42), 110.0, shp, false)


func spawn_ore_chips(pos: Vector2, base_col: Color, count: int = 6) -> void:
	if not vfx_enabled:
		return
	var n: int = clampi(count, 2, 12)
	for i: int in range(n):
		var ang: float = _rng.randf_range(-PI * 0.95, -PI * 0.05) if (i % 2 == 0) else _rng.randf_range(0.0, TAU)
		var spd: float = _rng.randf_range(38.0, 108.0)
		var vel := Vector2(cos(ang), sin(ang)) * spd
		var hdr_boost: float = _rng.randf_range(1.0, 1.35) if (i % 3 == 0) else 1.0
		var col := Color(
			clampf(base_col.r * hdr_boost, 0.0, 1.65),
			clampf(base_col.g * hdr_boost, 0.0, 1.65),
			clampf(base_col.b * hdr_boost, 0.0, 1.65),
			0.95
		)
		var shp: int = SHAPE_STREAK if (i % 3 == 0) else SHAPE_SQUARE
		spawn_particle(pos, vel, col, _rng.randf_range(2.6, 4.4), _rng.randf_range(0.24, 0.46), 165.0, shp, false)


func spawn_build_complete(center: Vector2, size_px: float) -> void:
	if not vfx_enabled:
		return
	var ring_sz: float = clampf(size_px * 0.48, 10.0, 32.0)
	spawn_particle(center, Vector2.ZERO, COL_NORDIC_PATINA, ring_sz, 0.38, 0.0, SHAPE_RING, false)
	spawn_spark(center, COL_NORDIC_PATINA, 6)
	spawn_smoke(center + Vector2(_rng.randf_range(-6.0, 6.0), size_px * 0.18))


func spawn_muzzle_flash(pos: Vector2, angle: float, col: Color) -> void:
	if not vfx_enabled:
		return
	var fwd := Vector2(cos(angle), sin(angle))
	spawn_particle(pos + fwd * 3.0, fwd * 22.0, Color(col.r, col.g, col.b, 0.90), 5.6, 0.11, 0.0, SHAPE_RING, false)
	spawn_particle(pos + fwd * 4.0, fwd * 165.0, Color(1.65, 1.52, 1.18, 0.95), 3.0, 0.09, 0.0, SHAPE_STREAK, false)
	for i: int in range(2):
		var spread: float = angle + _rng.randf_range(-0.42, 0.42)
		var v := Vector2(cos(spread), sin(spread)) * _rng.randf_range(85.0, 150.0)
		spawn_particle(pos + fwd * 3.0, v, col, 2.8, 0.14, 0.0, SHAPE_STREAK, false)


func spawn_explosion(pos: Vector2, radius: float, col: Color) -> void:
	if not vfx_enabled:
		return
	# Expanding shockwave energy ring
	spawn_particle(pos, Vector2.ZERO, Color(clampf(col.r * 1.15, 0.0, 1.85), clampf(col.g * 1.15, 0.0, 1.85), clampf(col.b * 1.15, 0.0, 1.85), 1.0), clampf(radius * 0.48, 8.0, 20.0), 0.36, 0.0, SHAPE_RING, false)
	var count: int = clampi(int(roundf(radius * 0.55)), 8, 24)
	var base_spd: float = clampf(radius * 3.8, 64.0, 220.0)
	for i: int in range(count):
		var ang: float = _rng.randf_range(0.0, TAU)
		var spd: float = _rng.randf_range(base_spd * 0.35, base_spd)
		var vel := Vector2(cos(ang), sin(ang)) * spd
		var p_col: Color = COL_NORDIC_AMBER if (i % 3 == 0) else (col.lightened(0.18) if (i % 2 == 0) else col)
		var shp: int = SHAPE_STREAK if (i % 2 == 0) else SHAPE_SQUARE
		spawn_particle(pos, vel, p_col, _rng.randf_range(2.8, 5.5), _rng.randf_range(0.24, 0.55), 75.0, shp, false)
	spawn_smoke(pos)
	spawn_smoke(pos + Vector2(_rng.randf_range(-4.0, 4.0), _rng.randf_range(-4.0, 4.0)))


func spawn_holo_pulse(pos: Vector2, col: Color, size_px: float = 10.0) -> void:
	if not vfx_enabled:
		return
	spawn_particle(
		pos + Vector2(_rng.randf_range(-4.0, 4.0), _rng.randf_range(-4.0, 4.0)),
		Vector2(_rng.randf_range(-6.0, 6.0), _rng.randf_range(-10.0, 2.0)),
		col,
		size_px,
		_rng.randf_range(0.20, 0.34),
		0.0,
		SHAPE_HOLO,
		false
	)


func _process(delta: float) -> void:
	var had_active: bool = _active_count > 0
	if _active_count > 0:
		for i: int in range(MAX_PARTICLES):
			var p: Dictionary = _pool[i]
			if not bool(p["active"]):
				continue
			var life: float = float(p["life"]) - delta
			if life <= 0.0:
				p["active"] = false
				_active_count = maxi(0, _active_count - 1)
				if bool(p["is_smoke"]):
					_smoke_count = maxi(0, _smoke_count - 1)
					p["is_smoke"] = false
				if bool(p["is_ambient"]):
					_ambient_count = maxi(0, _ambient_count - 1)
					p["is_ambient"] = false
				continue
			var vel: Vector2 = p["vel"] as Vector2
			vel.y += float(p["gravity_y"]) * delta
			var pos: Vector2 = (p["pos"] as Vector2) + vel * delta
			p["vel"] = vel
			p["pos"] = pos
			p["life"] = life

	if world != null and vfx_enabled:
		var cull: Rect2 = _get_cull_rect()
		_step_ambient_building_smoke(delta, cull)
		_step_drone_thruster(delta, cull)
		_step_drone_action_sparks(delta, cull)
		_step_biome_ambience(delta, cull)
		_step_combat_vfx(cull)

	if had_active or _active_count > 0:
		queue_redraw()


func _draw() -> void:
	if _active_count <= 0:
		return
	for i: int in range(MAX_PARTICLES):
		var p: Dictionary = _pool[i]
		if not bool(p["active"]):
			continue
		var max_life: float = maxf(0.001, float(p["max_life"]))
		var ratio: float = clampf(float(p["life"]) / max_life, 0.0, 1.0)
		var base_col: Color = p["col"] as Color
		var draw_col := Color(base_col.r, base_col.g, base_col.b, base_col.a * ratio)
		var base_sz: float = float(p["size_px"])
		var pos: Vector2 = p["pos"] as Vector2
		var shp: int = int(p["shape"])

		match shp:
			SHAPE_STREAK:
				var vel: Vector2 = p["vel"] as Vector2
				var spd: float = vel.length()
				var fwd: Vector2 = (vel / spd) if spd > 0.001 else Vector2.RIGHT
				var tail_len: float = clampf(spd * 0.065 + base_sz * 1.4, 5.0, 18.0) * (0.45 + 0.55 * ratio)
				var tail_pos: Vector2 = pos - fwd * tail_len
				var outer_w: float = maxf(1.2, base_sz * 0.85 * (0.55 + 0.45 * ratio))
				draw_line(tail_pos, pos, Color(base_col.r, base_col.g, base_col.b, base_col.a * ratio * 0.65), outer_w)
				var core_col := Color(
					minf(1.12, base_col.r * 0.45 + 0.60),
					minf(1.12, base_col.g * 0.45 + 0.58),
					minf(1.12, base_col.b * 0.45 + 0.52),
					base_col.a * ratio * 0.90
				)
				draw_line(pos - fwd * (tail_len * 0.55), pos, core_col, maxf(0.8, outer_w * 0.45))
			SHAPE_RING:
				var progress: float = 1.0 - ratio
				var ring_r: float = base_sz * (0.45 + progress * 2.15)
				var ring_w: float = maxf(1.0, (1.8 * ratio) + 0.4)
				draw_arc(pos, ring_r, 0.0, TAU, 20, Color(base_col.r, base_col.g, base_col.b, base_col.a * ratio * 0.85), ring_w)
				if ratio > 0.35:
					var inner_r: float = maxf(1.0, ring_r - 1.5)
					draw_arc(pos, inner_r, 0.0, TAU, 16, Color(1.0, 1.0, 1.0, ratio * 0.35), 0.9)
			SHAPE_HOLO:
				var progress: float = 1.0 - ratio
				var hr: float = base_sz * (0.60 + progress * 0.55)
				var pts := PackedVector2Array([
					pos + Vector2(0.0, -hr),
					pos + Vector2(hr, 0.0),
					pos + Vector2(0.0, hr),
					pos + Vector2(-hr, 0.0),
					pos + Vector2(0.0, -hr),
				])
				draw_polyline(pts, Color(base_col.r, base_col.g, base_col.b, base_col.a * ratio * 0.85), 1.3)
				var ir: float = hr * 0.42
				var ipts := PackedVector2Array([
					pos + Vector2(-ir, -ir),
					pos + Vector2(ir, -ir),
					pos + Vector2(ir, ir),
					pos + Vector2(-ir, ir),
					pos + Vector2(-ir, -ir),
				])
				draw_polyline(ipts, Color(base_col.r, base_col.g, base_col.b, base_col.a * ratio * 0.42), 0.9)
			_:
				var sz: float = base_sz * (0.55 + 0.45 * ratio)
				var half: float = sz * 0.5
				if bool(p["is_smoke"]):
					var px_pos := Vector2(roundf(pos.x - half), roundf(pos.y - half))
					var px_sz: float = maxf(2.0, roundf(sz))
					draw_rect(Rect2(px_pos, Vector2(px_sz, px_sz)), Color(SMOKE_TONES[2].r, SMOKE_TONES[2].g, SMOKE_TONES[2].b, base_col.a * ratio * 0.80))
					var mid_sz: float = maxf(1.0, px_sz - 1.0)
					draw_rect(Rect2(px_pos, Vector2(mid_sz, mid_sz)), Color(SMOKE_TONES[1].r, SMOKE_TONES[1].g, SMOKE_TONES[1].b, base_col.a * ratio * 0.90))
					var hi_sz: float = maxf(1.0, floorf(px_sz * 0.5))
					draw_rect(Rect2(px_pos, Vector2(hi_sz, hi_sz)), Color(SMOKE_TONES[0].r, SMOKE_TONES[0].g, SMOKE_TONES[0].b, base_col.a * ratio))
				else:
					draw_rect(Rect2(pos.x - half, pos.y - half, sz, sz), draw_col)
					if ratio > 0.55 and sz >= 2.2:
						var core_sz: float = sz * 0.42
						var chalf: float = core_sz * 0.5
						draw_rect(Rect2(pos.x - chalf, pos.y - chalf, core_sz, core_sz), Color(1.10, 1.08, 1.02, base_col.a * ratio * 0.60))


func _step_ambient_building_smoke(delta: float, cull: Rect2) -> void:
	if _smoke_count >= MAX_SMOKE_PARTICLES:
		return
	_smoke_timer += delta
	if _smoke_timer < 0.22:
		return
	_smoke_timer = 0.0

	for ent_var: Variant in world.entities.values():
		if _smoke_count >= MAX_SMOKE_PARTICLES:
			break
		var ent: Dictionary = ent_var as Dictionary
		var bid: String = str(ent.get("building_id", ""))
		var is_extractor: bool = bid.begins_with("K")
		var is_industrial: bool = bid.begins_with("M") or (bid in SMOKE_POWER_BUILDINGS)
		if not (is_industrial or is_extractor):
			continue
		var is_active: bool = bool(ent.get("active", false)) if is_extractor else bool(ent.get("is_crafting", ent.get("active", false)))
		if not is_active:
			continue
		var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
		var size: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
		var rect := Rect2(Vector2(origin) * TILE_SIZE, Vector2(size) * TILE_SIZE)
		if not rect.intersects(cull):
			continue
		if not _is_tile_visible(origin):
			continue
		if is_extractor:
			if _rng.randf() <= 0.42:
				var m_res: String = str(ent.get("mining_resource", ""))
				var chip_col := Color("#A8A29E")
				if not m_res.is_empty() and world.resources_by_id.has(m_res):
					var rdef: Dictionary = world.resources_by_id[m_res] as Dictionary
					var hex: String = str(rdef.get("color", ""))
					if not hex.is_empty():
						chip_col = Color.from_string(hex, chip_col)
				spawn_ore_chips(rect.get_center() + Vector2(_rng.randf_range(-5.0, 5.0), _rng.randf_range(-4.0, 4.0)), chip_col, 2)
		elif _rng.randf() <= 0.50:
			spawn_smoke(rect.get_center() + Vector2(0.0, -rect.size.y * 0.18))
			if bid.begins_with("M") and _rng.randf() <= 0.35:
				spawn_spark(rect.get_center() + Vector2(_rng.randf_range(-6.0, 6.0), -rect.size.y * 0.22), COL_NORDIC_AMBER, 1)


func _step_drone_thruster(delta: float, cull: Rect2) -> void:
	if world.drone == null or not world.drone.alive:
		return
	if world.drone.move_dir.length_squared() <= 0.01:
		return
	_drone_thruster_timer += delta
	if _drone_thruster_timer < 0.035:
		return
	_drone_thruster_timer = 0.0

	var move_n: Vector2 = world.drone.move_dir.normalized()
	var back_pos: Vector2 = world.drone.position - move_n * 11.0
	if not cull.has_point(back_pos):
		return
	var perp := Vector2(-move_n.y, move_n.x)
	var jitter: Vector2 = perp * _rng.randf_range(-3.0, 3.0)
	var vel: Vector2 = -move_n * _rng.randf_range(38.0, 72.0) + perp * _rng.randf_range(-14.0, 14.0)
	spawn_particle(
		back_pos + jitter,
		vel,
		COL_NORDIC_BLUE_LT,
		_rng.randf_range(2.8, 4.2),
		_rng.randf_range(0.14, 0.24),
		0.0,
		SHAPE_SQUARE,
		false
	)
	# Crisp speed-streak slipstream trail when drone moves quickly
	if _active_count < MAX_PARTICLES - 24 and _rng.randf() <= 0.55:
		var is_xray: bool = (renderer != null and renderer.get_effective_view_mode() == WorldRenderer.ViewMode.PIPE_XRAY)
		var streak_alpha: float = 0.28 if is_xray else 0.58
		var s_col := Color(COL_NORDIC_BLUE_LT.r * 0.72, COL_NORDIC_BLUE_LT.g * 0.76, COL_NORDIC_BLUE_LT.b * 0.80, streak_alpha)
		spawn_particle(
			back_pos + perp * _rng.randf_range(-5.5, 5.5),
			-move_n * _rng.randf_range(95.0, 155.0),
			s_col,
			_rng.randf_range(2.0, 3.0),
			_rng.randf_range(0.10, 0.16),
			0.0,
			SHAPE_STREAK,
			false,
			true
		)


func _step_biome_ambience(delta: float, cull: Rect2) -> void:
	if _ambient_count >= MAX_AMBIENT_PARTICLES or world.grid == null:
		return
	_biome_ambient_timer += delta
	if _biome_ambient_timer < 0.16:
		return
	_biome_ambient_timer = 0.0

	var px := _rng.randf_range(cull.position.x, cull.end.x)
	var py := _rng.randf_range(cull.position.y, cull.end.y)
	var tile := Vector2i(int(floor(px / TILE_SIZE)), int(floor(py / TILE_SIZE)))
	if not world.grid.in_bounds(tile):
		return
	if not _is_tile_visible(tile):
		return

	var bid: String = world.grid.get_biome_id(tile)
	var pos := Vector2(px, py)
	if bid.begins_with("polar_") or bid == "boreal_taiga":
		spawn_particle(pos, Vector2(_rng.randf_range(-14.0, -4.0), _rng.randf_range(16.0, 28.0)), Color(0.92, 0.96, 1.0, 0.58), _rng.randf_range(2.0, 3.2), _rng.randf_range(1.6, 2.8), 0.0, SHAPE_SQUARE, false, true)
	elif bid == "volcanic_belt":
		spawn_particle(pos, Vector2(_rng.randf_range(-8.0, 8.0), _rng.randf_range(-24.0, -10.0)), Color(1.45, 0.72, 0.36, 0.62), _rng.randf_range(1.8, 2.8), _rng.randf_range(1.2, 2.2), -4.0, SHAPE_SQUARE, false, true)
	elif bid in ["plains_forest", "tropical_jungle", "swamp_wetlands"]:
		if _rng.randf() <= 0.45:
			spawn_particle(pos, Vector2(_rng.randf_range(-9.0, 9.0), _rng.randf_range(-10.0, 6.0)), Color(1.32, 1.38, 0.78, 0.55), _rng.randf_range(2.0, 2.8), _rng.randf_range(1.8, 3.0), 0.0, SHAPE_SQUARE, false, true)
	elif bid in ["desert_salt_flats", "savanna_steppe"]:
		spawn_particle(pos, Vector2(_rng.randf_range(14.0, 30.0), _rng.randf_range(-4.0, 4.0)), Color(0.84, 0.78, 0.64, 0.38), _rng.randf_range(1.8, 2.6), _rng.randf_range(1.1, 2.0), 0.0, SHAPE_SQUARE, false, true)


func _step_drone_action_sparks(delta: float, cull: Rect2) -> void:
	if world.drone == null or not world.drone.alive:
		return
	_drone_spark_timer += delta
	if _drone_spark_timer < 0.10:
		return
	_drone_spark_timer = 0.0

	var dpos: Vector2 = world.drone.position
	if world.drone.mine_tile.x >= 0 and world.drone.mine_tile.y >= 0 and world.drone.is_in_mine_range(world.drone.mine_tile):
		var dep_id: String = world.grid.get_deposit(world.drone.mine_tile)
		if world.can_drone_mine_resource(dep_id):
			var target_px := Vector2((float(world.drone.mine_tile.x) + 0.5) * TILE_SIZE, (float(world.drone.mine_tile.y) + 0.5) * TILE_SIZE)
			if cull.has_point(target_px):
				spawn_spark(target_px, COL_NORDIC_POWER, 2)

	var active_pid: int = world.drone.active_build_plan_id
	if active_pid > 0:
		for plan: Dictionary in world.drone.build_queue:
			if int(plan.get("plan_id", -1)) != active_pid:
				continue
			var p_origin: Vector2i = plan.get("origin", plan.get("tile", Vector2i(-1, -1))) as Vector2i
			var p_size: Vector2i = plan.get("size", Vector2i.ONE) as Vector2i
			if p_origin.x >= 0 and p_origin.y >= 0:
				var target_px: Vector2 = (Vector2(p_origin) + Vector2(p_size) * 0.5) * TILE_SIZE
				if dpos.distance_to(target_px) <= PlayerDrone.BUILD_RANGE_TILES * TILE_SIZE or world.drone.is_in_build_range(p_origin):
					if cull.has_point(target_px):
						var is_decon: bool = str(plan.get("action", "")) == "deconstruct"
						var p_col: Color = COL_NORDIC_CORAL if is_decon else COL_NORDIC_PATINA
						spawn_holo_pulse(target_px, p_col, clampf(float(maxi(p_size.x, p_size.y)) * 6.0, 6.0, 14.0))
						spawn_spark(target_px, p_col, 1)
			break


func _step_combat_vfx(cull: Rect2) -> void:
	var cur_projs: Dictionary = {}
	var cur_enemies: Dictionary = {}
	var cur_entities: Dictionary = {}

	for ent_var: Variant in world.entities.values():
		var ent: Dictionary = ent_var as Dictionary
		var eid: int = int(ent.get("entity_id", -1))
		if eid == -1:
			continue
		var origin: Vector2i = ent.get("origin", Vector2i.ZERO) as Vector2i
		var size: Vector2i = ent.get("size", Vector2i.ONE) as Vector2i
		cur_entities[eid] = {
			"center": (Vector2(origin) + Vector2(size) * 0.5) * TILE_SIZE,
			"size_px": float(maxi(size.x, size.y)) * TILE_SIZE,
			"hp": float(ent.get("hp", 100.0)),
			"max_hp": float(ent.get("max_hp", 100.0)),
		}

	var cs: Variant = world.combat_system
	if cs != null:
		var projs: Array = _get_combat_array(cs, "get_projectiles_snapshot", "projectiles")
		for p_var: Variant in projs:
			var p: Dictionary = p_var as Dictionary
			var uid: int = int(p.get("uid", -1))
			if uid == -1:
				continue
			var pos: Vector2 = p.get("position", Vector2.ZERO) as Vector2
			var tpos: Vector2 = p.get("target_pos", pos) as Vector2
			var is_enemy: bool = bool(p.get("is_enemy", false))
			var is_drone: bool = bool(p.get("is_player_drone", false))
			var ang: float = (tpos - pos).angle() if tpos.distance_squared_to(pos) > 0.01 else 0.0
			cur_projs[uid] = {
				"pos": pos,
				"angle": ang,
				"is_enemy": is_enemy,
				"is_drone": is_drone,
			}

		var enemies: Array = _get_combat_array(cs, "get_enemies_snapshot", "enemies")
		for e_var: Variant in enemies:
			var e: Dictionary = e_var as Dictionary
			var uid: int = int(e.get("uid", -1))
			if uid == -1:
				continue
			cur_enemies[uid] = {
				"pos": e.get("position", Vector2.ZERO) as Vector2,
				"size_px": float(e.get("size_px", 18.0)),
				"max_hp": float(e.get("max_hp", 50.0)),
			}

	if not _has_prev_combat_snapshot:
		_has_prev_combat_snapshot = true
		_prev_proj_uids = cur_projs
		_prev_enemies = cur_enemies
		_prev_entities = cur_entities
		if cs != null and cs.has_method("get_turrets_snapshot"):
			for t_var: Variant in (cs.call("get_turrets_snapshot") as Array):
				var t: Dictionary = t_var as Dictionary
				var teid: int = int(t.get("entity_id", -1))
				if teid != -1:
					_prev_turret_fired_tick[teid] = int(t.get("last_fired_tick", -1))
					_prev_turret_cd[teid] = float(t.get("cooldown_s", 0.0))
		return

	# Turret firing -> muzzle flash + brass shell casing spark (covers W1, W3-W9 including beams)
	if cs != null and cs.has_method("get_turrets_snapshot"):
		for t_var: Variant in (cs.call("get_turrets_snapshot") as Array):
			var t: Dictionary = t_var as Dictionary
			var teid: int = int(t.get("entity_id", -1))
			if teid == -1:
				continue
			var last_ft: int = int(t.get("last_fired_tick", -1))
			var cd: float = float(t.get("cooldown_s", 0.0))
			var ang: float = float(t.get("aim_angle", 0.0))
			var fired: bool = false
			if last_ft >= 0 and _prev_turret_fired_tick.has(teid) and last_ft != int(_prev_turret_fired_tick[teid]):
				fired = true
			elif _prev_turret_cd.has(teid) and cd > float(_prev_turret_cd[teid]) + 0.02:
				fired = true
			_prev_turret_fired_tick[teid] = last_ft
			_prev_turret_cd[teid] = cd

			if fired and cur_entities.has(teid):
				var tinfo: Dictionary = cur_entities[teid] as Dictionary
				var tcenter: Vector2 = tinfo["center"] as Vector2
				if cull.has_point(tcenter) and _is_world_pos_visible(tcenter):
					var tsz: float = float(tinfo["size_px"])
					var muzzle_pos: Vector2 = tcenter + Vector2.from_angle(ang) * (tsz * 0.42)
					spawn_muzzle_flash(muzzle_pos, ang, COL_NORDIC_AMBER)
					var eject_vel: Vector2 = Vector2.from_angle(ang + PI * 0.5) * _rng.randf_range(35.0, 58.0) - Vector2.from_angle(ang) * 14.0
					spawn_particle(tcenter, eject_vel, COL_NORDIC_COPPER, 2.0, 0.28, 90.0, SHAPE_SQUARE, false)

	# Newly fired projectiles -> muzzle flash
	for uid_var: Variant in cur_projs.keys():
		if not _prev_proj_uids.has(uid_var):
			var info: Dictionary = cur_projs[uid_var] as Dictionary
			var pos: Vector2 = info["pos"] as Vector2
			if cull.has_point(pos) and _is_world_pos_visible(pos):
				var flash_col: Color = COL_NORDIC_CORAL if bool(info["is_enemy"]) else (COL_NORDIC_BLUE_LT if bool(info["is_drone"]) else COL_NORDIC_POWER)
				spawn_muzzle_flash(pos, float(info["angle"]), flash_col)

	# Directional speed-streak motion trails for fast projectiles (capped safely under MAX_PARTICLES)
	if _active_count < MAX_PARTICLES - 32:
		var is_xray_tr: bool = (renderer != null and renderer.get_effective_view_mode() == WorldRenderer.ViewMode.PIPE_XRAY)
		var trail_cap: int = 8
		var trails_spawned: int = 0
		for uid_var: Variant in cur_projs.keys():
			if trails_spawned >= trail_cap:
				break
			if not _prev_proj_uids.has(uid_var):
				continue
			var cur_info: Dictionary = cur_projs[uid_var] as Dictionary
			var prev_info: Dictionary = _prev_proj_uids[uid_var] as Dictionary
			var cur_pos: Vector2 = cur_info["pos"] as Vector2
			var prev_pos: Vector2 = prev_info["pos"] as Vector2
			var step_v: Vector2 = cur_pos - prev_pos
			if step_v.length_squared() < 16.0:
				continue
			if cull.has_point(cur_pos) and _is_world_pos_visible(cur_pos):
				var base_t: Color = COL_NORDIC_CORAL if bool(cur_info["is_enemy"]) else (COL_NORDIC_BLUE_LT if bool(cur_info["is_drone"]) else COL_NORDIC_POWER)
				var t_col := Color(minf(1.10, base_t.r * 0.72), minf(1.10, base_t.g * 0.72), minf(1.10, base_t.b * 0.72), 0.28 if is_xray_tr else 0.56)
				spawn_particle(cur_pos, step_v.normalized() * 140.0, t_col, 2.2, 0.08, 0.0, SHAPE_STREAK, false, true)
				trails_spawned += 1

	# Impacted projectiles -> sparks + micro shockwave ring
	for uid_var: Variant in _prev_proj_uids.keys():
		if not cur_projs.has(uid_var):
			var info: Dictionary = _prev_proj_uids[uid_var] as Dictionary
			var pos: Vector2 = info["pos"] as Vector2
			if cull.has_point(pos) and _is_world_pos_visible(pos):
				var spark_col: Color = COL_NORDIC_CORAL if bool(info["is_enemy"]) else (COL_NORDIC_BLUE_LT if bool(info["is_drone"]) else COL_NORDIC_COPPER)
				spawn_particle(pos, Vector2.ZERO, spark_col, 4.5, 0.14, 0.0, SHAPE_RING, false)
				spawn_spark(pos, spark_col, 3)

	# Destroyed enemies -> explosion (+ camera trauma on large enemies)
	var big_blast: bool = false
	for uid_var: Variant in _prev_enemies.keys():
		if not cur_enemies.has(uid_var):
			var einfo: Dictionary = _prev_enemies[uid_var] as Dictionary
			var pos: Vector2 = einfo["pos"] as Vector2
			if cull.has_point(pos) and _is_world_pos_visible(pos):
				var sz: float = float(einfo["size_px"])
				var mhp: float = float(einfo["max_hp"])
				spawn_explosion(pos, maxf(18.0, sz), COL_NORDIC_CORAL)
				if sz >= 30.0 or mhp >= 180.0:
					big_blast = true

	# Destroyed buildings -> explosion + trauma if damaged/combat; holo puff if clean deconstruct
	var enemies_active: bool = not cur_enemies.is_empty() or not _prev_enemies.is_empty()
	for eid_var: Variant in _prev_entities.keys():
		if not cur_entities.has(eid_var):
			var binfo: Dictionary = _prev_entities[eid_var] as Dictionary
			var pos: Vector2 = binfo["center"] as Vector2
			if cull.has_point(pos) and _is_world_pos_visible(pos):
				var sz: float = float(binfo["size_px"])
				var was_damaged: bool = float(binfo["hp"]) < float(binfo["max_hp"]) * 0.95
				if was_damaged or enemies_active:
					spawn_explosion(pos, clampf(sz * 0.65, 20.0, 48.0), COL_NORDIC_COPPER)
					if sz >= 64.0:
						big_blast = true
				else:
					spawn_holo_pulse(pos, COL_NORDIC_PATINA, clampf(sz * 0.35, 8.0, 16.0))
					spawn_spark(pos, COL_NORDIC_PATINA, 3)

	if big_blast and camera != null:
		camera.add_trauma(0.18)

	_prev_proj_uids = cur_projs
	_prev_enemies = cur_enemies
	_prev_entities = cur_entities


func _clear_all_particles() -> void:
	for i: int in range(MAX_PARTICLES):
		var p: Dictionary = _pool[i] as Dictionary
		p["active"] = false
		p["is_smoke"] = false
		p["is_ambient"] = false
	_active_count = 0
	_smoke_count = 0
	_ambient_count = 0
	queue_redraw()


func _get_cull_rect() -> Rect2:
	if camera != null:
		return camera.get_visible_world_rect(96.0)
	var vp: Vector2 = get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(1920.0, 1080.0)
	return Rect2(Vector2(-128.0, -128.0), vp + Vector2(256.0, 256.0))


func _is_tile_visible(tile: Vector2i) -> bool:
	if world == null or world.fog == null:
		return true
	return world.fog.get_state(tile) == FogOfWar.VISIBLE


func _is_world_pos_visible(world_pos: Vector2) -> bool:
	var tile := Vector2i(int(floor(world_pos.x / TILE_SIZE)), int(floor(world_pos.y / TILE_SIZE)))
	return _is_tile_visible(tile)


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
