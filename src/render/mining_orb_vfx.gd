class_name MiningOrbVfx
extends Node2D

# Dedicated VFX layer (Z=63) for:
# - 3-layer HDR mining laser with backward-traveling energy packets & target reticle
# - Flying resource orbs (Phase 1: ore -> Drone, Phase 2: Bezier arc Drone -> C1 Core)
# - Core Receive Pulse ring + sparks on orb arrival
# - Build completion patina HDR shockwave ring
# - Crisp floating "+1" feedback text on a separate LINEAR-filtered child Node2D

const TILE_SIZE: float = 32.0
const MAX_ORBS: int = 48
const MAX_TEXTS: int = 24
const MAX_PULSES: int = 24

const PHASE1_DURATION_S: float = 0.14
const PHASE2_MIN_DURATION_S: float = 0.42
const PHASE2_MAX_DURATION_S: float = 0.75

const COL_HDR_LASER_CORE := Color(1.45, 1.28, 0.72, 0.90)
const COL_HDR_COPPER := Color(1.45, 0.88, 0.56, 0.95)
const COL_HDR_PATINA := Color(0.52, 1.42, 1.32, 0.95)
const COL_TEXT_GOLD := Color(0.95, 0.84, 0.56, 1.0) # RGB <= 1.0 (no bloom bleed)
const COL_TEXT_SHADOW := Color(0.06, 0.08, 0.11, 0.88)

const RESOURCE_FALLBACK_COLORS: Dictionary = {
	"iron_ore": Color("#94A3B8"),
	"copper_ore": Color("#C87654"),
	"coal": Color("#475569"),
	"stone": Color("#A8A29E"),
	"sand": Color("#D6C79C"),
	"silicon": Color("#CBD5E1"),
	"titanium_ore": Color("#7FB8D6"),
	"gold_ore": Color("#E8B878"),
	"uranium_ore": Color("#7CB898"),
	"crystal": Color("#86C3DE"),
	"sulfur": Color("#E0A458"),
}

var world: SimWorld = null
var camera: GameCamera = null
var vfx_manager: Node2D = null

var _anim_time: float = 0.0
var _orbs: Array[Dictionary] = []
var _texts: Array[Dictionary] = []
var _pulses: Array[Dictionary] = []
var _tex_cache: Dictionary = {}
var _missing_tex: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _text_layer: Node2D = null
var _mono_font: Font = null


func _init() -> void:
	_rng.randomize()


func _ready() -> void:
	z_index = 63
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mono_font = UITheme.get_font_mono()
	if _mono_font == null:
		_mono_font = ThemeDB.fallback_font
	_ensure_text_layer()


func set_world(p_world: SimWorld) -> void:
	world = p_world
	_orbs.clear()
	_texts.clear()
	_pulses.clear()
	queue_redraw()
	if _text_layer != null:
		_text_layer.queue_redraw()


func set_camera(p_camera: GameCamera) -> void:
	camera = p_camera


func set_vfx_manager(p_vfx: Node2D) -> void:
	vfx_manager = p_vfx


func _ensure_text_layer() -> void:
	if _text_layer != null and is_instance_valid(_text_layer):
		return
	var drawer := _FloatingTextLayer.new()
	drawer.name = "FloatingTextLayer"
	drawer.z_index = 1
	# LINEAR filter so floating "+1" glyphs stay crisp across camera zoom levels
	drawer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	drawer.draw_callback = _draw_floating_texts
	add_child(drawer)
	_text_layer = drawer


func on_drone_mined_resource(res_id: String, tile: Vector2i, amount: int) -> void:
	if world == null:
		return
	var amt: int = maxi(1, amount)
	var ore_px := Vector2((float(tile.x) + 0.5) * TILE_SIZE, (float(tile.y) + 0.5) * TILE_SIZE)
	var drone_pos: Vector2 = world.drone.position if world.drone != null else ore_px
	var res_col: Color = _get_resource_color(res_id)

	# Immediate ore chip burst at the ore tile
	if vfx_manager != null and is_instance_valid(vfx_manager) and vfx_manager.has_method("spawn_ore_chips"):
		vfx_manager.call("spawn_ore_chips", ore_px, res_col, 6)

	# Compute Core target center
	var core_center: Vector2 = (Vector2(world.core_origin) + Vector2(world.core_size) * 0.5) * TILE_SIZE
	var dist_to_core: float = drone_pos.distance_to(core_center)
	var phase2_dur: float = clampf(dist_to_core / 540.0, PHASE2_MIN_DURATION_S, PHASE2_MAX_DURATION_S)
	var mid_pt: Vector2 = (drone_pos + core_center) * 0.5
	var dir_v: Vector2 = core_center - drone_pos
	var perp: Vector2 = Vector2(-dir_v.y, dir_v.x).normalized() if dir_v.length_squared() > 1.0 else Vector2.UP
	var arc_side: float = 1.0 if _rng.randf() >= 0.5 else -1.0
	var arc_height: float = clampf(dist_to_core * 0.24, 34.0, 128.0)
	var ctrl_pt: Vector2 = mid_pt + perp * arc_height * arc_side

	# Cap orb pool
	if _orbs.size() >= MAX_ORBS:
		_orbs.remove_at(0)

	_orbs.append({
		"res_id": res_id,
		"col": res_col,
		"phase": 1,
		"t": 0.0,
		"p0": ore_px,
		"p1": drone_pos,
		"p2": core_center,
		"ctrl": ctrl_pt,
		"phase2_dur": minf(phase2_dur, 0.85),
		"pos": ore_px,
		"trail": PackedVector2Array([ore_px]),
	})

	# Immediate "+1" floating feedback near Drone so player always sees feedback even far from Core
	_spawn_floating_text(drone_pos + Vector2(_rng.randf_range(-10.0, 10.0), -18.0), "+%d" % amt, res_col.lightened(0.28))


func on_building_constructed(_eid: int, _bid: String, origin: Vector2i, size: Vector2i) -> void:
	var center_px: Vector2 = (Vector2(origin) + Vector2(size) * 0.5) * TILE_SIZE
	var size_px: float = float(maxi(size.x, size.y)) * TILE_SIZE
	_spawn_pulse(center_px, COL_HDR_PATINA, size_px * 0.35, size_px * 1.15, 0.42, 2.4)
	if vfx_manager != null and is_instance_valid(vfx_manager) and vfx_manager.has_method("spawn_build_complete"):
		vfx_manager.call("spawn_build_complete", center_px, size_px)


func _spawn_pulse(pos: Vector2, col: Color, r_start: float, r_end: float, duration: float, width: float) -> void:
	if _pulses.size() >= MAX_PULSES:
		_pulses.remove_at(0)
	_pulses.append({
		"pos": pos,
		"col": col,
		"r_start": r_start,
		"r_end": r_end,
		"t": 0.0,
		"dur": maxf(0.08, duration),
		"width": width,
	})


func _spawn_floating_text(pos: Vector2, txt: String, col: Color) -> void:
	if _texts.size() >= MAX_TEXTS:
		_texts.remove_at(0)
	# Clamp text RGB <= 1.0 to prevent bloom bleed
	var safe_col := Color(minf(col.r, 1.0), minf(col.g, 1.0), minf(col.b, 1.0), 1.0)
	_texts.append({
		"pos": pos,
		"vel": Vector2(_rng.randf_range(-10.0, 10.0), -42.0),
		"text": txt,
		"col": safe_col,
		"t": 0.0,
		"dur": 0.72,
	})


func _process(delta: float) -> void:
	_anim_time += delta
	var need_redraw: bool = false

	# Check if mining laser is active
	if _is_mining_laser_active():
		need_redraw = true

	# Update flying orbs
	var i: int = _orbs.size() - 1
	while i >= 0:
		var orb: Dictionary = _orbs[i]
		var phase: int = int(orb["phase"])
		var t: float = float(orb["t"]) + delta
		var pos: Vector2 = orb["pos"] as Vector2
		var finished: bool = false

		if phase == 1:
			var p0: Vector2 = orb["p0"] as Vector2
			var target_drone: Vector2 = world.drone.position if (world != null and world.drone != null) else (orb["p1"] as Vector2)
			var u: float = clampf(t / PHASE1_DURATION_S, 0.0, 1.0)
			var eased: float = u * u * (3.0 - 2.0 * u)
			pos = p0.lerp(target_drone, eased)
			if u >= 1.0:
				orb["phase"] = 2
				orb["p0"] = target_drone
				orb["t"] = 0.0
				# Recompute control point smoothly from live Drone position
				var core_pos: Vector2 = orb["p2"] as Vector2
				var dv: Vector2 = core_pos - target_drone
				var perp: Vector2 = Vector2(-dv.y, dv.x).normalized() if dv.length_squared() > 1.0 else Vector2.UP
				var dist: float = dv.length()
				var side: float = 1.0 if ((i % 2) == 0) else -1.0
				orb["ctrl"] = (target_drone + core_pos) * 0.5 + perp * clampf(dist * 0.24, 34.0, 128.0) * side
			else:
				orb["t"] = t
		else:
			var dur: float = maxf(0.1, float(orb["phase2_dur"]))
			var u: float = clampf(t / dur, 0.0, 1.0)
			# Ease-in-out cubic for snappy arrival
			var e: float = 4.0 * u * u * u if u < 0.5 else 1.0 - pow(-2.0 * u + 2.0, 3.0) * 0.5
			var p0: Vector2 = orb["p0"] as Vector2
			var ctrl: Vector2 = orb["ctrl"] as Vector2
			var p2: Vector2 = orb["p2"] as Vector2
			var inv: float = 1.0 - e
			pos = inv * inv * p0 + 2.0 * inv * e * ctrl + e * e * p2
			orb["t"] = t
			if u >= 1.0:
				finished = true
				_on_orb_arrived_at_core(p2)

		if finished:
			_orbs.remove_at(i)
		else:
			var trail: PackedVector2Array = orb["trail"] as PackedVector2Array
			trail.append(pos)
			if trail.size() > 7:
				trail.remove_at(0)
			orb["trail"] = trail
			orb["pos"] = pos
			_orbs[i] = orb
		need_redraw = true
		i -= 1

	# Update expanding shockwave pulses
	var pi: int = _pulses.size() - 1
	while pi >= 0:
		var pulse: Dictionary = _pulses[pi]
		var pt: float = float(pulse["t"]) + delta
		if pt >= float(pulse["dur"]):
			_pulses.remove_at(pi)
		else:
			pulse["t"] = pt
			_pulses[pi] = pulse
		need_redraw = true
		pi -= 1

	# Update floating texts
	var need_text_redraw: bool = false
	var ti: int = _texts.size() - 1
	while ti >= 0:
		var ft: Dictionary = _texts[ti]
		var tt: float = float(ft["t"]) + delta
		if tt >= float(ft["dur"]):
			_texts.remove_at(ti)
		else:
			var vel: Vector2 = ft["vel"] as Vector2
			vel *= maxf(0.0, 1.0 - delta * 2.8)
			ft["pos"] = (ft["pos"] as Vector2) + vel * delta
			ft["vel"] = vel
			ft["t"] = tt
			_texts[ti] = ft
		need_text_redraw = true
		ti -= 1

	if need_redraw:
		queue_redraw()
	if (need_text_redraw or _texts.is_empty()) and _text_layer != null:
		_text_layer.queue_redraw()


func _on_orb_arrived_at_core(core_pos: Vector2) -> void:
	var pulse_col: Color = COL_HDR_COPPER if (_rng.randf() >= 0.35) else COL_HDR_PATINA
	_spawn_pulse(core_pos, pulse_col, 14.0, 48.0, 0.32, 2.2)
	if vfx_manager != null and is_instance_valid(vfx_manager) and vfx_manager.has_method("spawn_spark"):
		vfx_manager.call("spawn_spark", core_pos, pulse_col, 3)


func _draw() -> void:
	_draw_mining_laser()
	_draw_pulses()
	_draw_orbs()


func _is_mining_laser_active() -> bool:
	if world == null or world.drone == null or not world.drone.alive:
		return false
	var mt: Vector2i = world.drone.mine_tile
	if mt.x < 0 or mt.y < 0:
		return false
	if not world.drone.is_in_mine_range(mt):
		return false
	var dep_id: String = world.grid.get_deposit(mt)
	return world.can_drone_mine_resource(dep_id)


func _draw_mining_laser() -> void:
	if not _is_mining_laser_active():
		return
	var mt: Vector2i = world.drone.mine_tile
	var dep_id: String = world.grid.get_deposit(mt)
	var res_col: Color = _get_resource_color(dep_id)
	var target_px := Vector2((float(mt.x) + 0.5) * TILE_SIZE, (float(mt.y) + 0.5) * TILE_SIZE)
	var dpos: Vector2 = world.drone.position
	var to_target: Vector2 = target_px - dpos
	var dist: float = to_target.length()
	if dist < 2.0:
		return
	var fwd: Vector2 = to_target / dist
	var start_px: Vector2 = dpos + fwd * 9.0
	var pulse: float = 0.85 + 0.15 * sin(_anim_time * 18.0)

	# Layer 1: Outer sheath colored by resource (alpha 0.26, width 7.0px)
	draw_line(start_px, target_px, Color(res_col.r, res_col.g, res_col.b, 0.26), 7.0)
	# Layer 2: HDR warm core (2.4px)
	draw_line(start_px, target_px, Color(COL_HDR_LASER_CORE.r, COL_HDR_LASER_CORE.g, COL_HDR_LASER_CORE.b, COL_HDR_LASER_CORE.a * pulse), 2.4)
	# Layer 3: Thin white inner ray (1.0px) with subtle pulse
	draw_line(start_px, target_px, Color(1.35, 1.35, 1.28, 0.72 + 0.25 * sin(_anim_time * 24.0)), 1.0)

	# 4 animated energy packets traveling BACKWARD from ore tile -> Drone tip
	for k: int in range(4):
		var u: float = fposmod(_anim_time * 2.15 + float(k) * 0.25, 1.0)
		var pkt_pos: Vector2 = target_px.lerp(start_px, u)
		var pkt_r: float = 2.6 + 0.9 * sin(u * PI)
		draw_circle(pkt_pos, pkt_r + 1.2, Color(res_col.r, res_col.g, res_col.b, 0.42))
		draw_circle(pkt_pos, pkt_r * 0.65, Color(1.42, 1.36, 1.05, 0.95))

	# Impact flare on ore tile
	draw_circle(target_px, 4.5 + sin(_anim_time * 14.0) * 1.4, Color(res_col.r, res_col.g, res_col.b, 0.55))
	draw_circle(target_px, 2.2, Color(1.45, 1.32, 0.85, 0.92))

	# Rotating target reticle on tile
	var ret_r: float = 13.0
	var rot_a: float = _anim_time * 1.8
	for s: int in range(4):
		var base_a: float = rot_a + float(s) * (PI * 0.5)
		draw_arc(target_px, ret_r, base_a, base_a + 0.46, 5, Color(res_col.r, res_col.g, res_col.b, 0.82), 1.4)

	# Mining progress ring
	var mine_prog: float = clampf(world.drone.mine_progress, 0.0, 1.0)
	draw_arc(target_px, 10.0, 0.0, TAU, 18, Color(res_col.r, res_col.g, res_col.b, 0.22), 1.5)
	if mine_prog > 0.01:
		draw_arc(target_px, 10.0, -PI * 0.5, -PI * 0.5 + TAU * mine_prog, 18, COL_HDR_LASER_CORE, 2.1)


func _draw_pulses() -> void:
	for pulse: Dictionary in _pulses:
		var u: float = clampf(float(pulse["t"]) / maxf(0.001, float(pulse["dur"])), 0.0, 1.0)
		var inv: float = 1.0 - u
		var r: float = lerpf(float(pulse["r_start"]), float(pulse["r_end"]), 1.0 - inv * inv)
		var col: Color = pulse["col"] as Color
		var w: float = maxf(0.8, float(pulse["width"]) * inv)
		draw_arc(pulse["pos"] as Vector2, r, 0.0, TAU, 28, Color(col.r, col.g, col.b, col.a * inv), w)
		if inv > 0.35:
			draw_arc(pulse["pos"] as Vector2, maxf(1.0, r - 2.0), 0.0, TAU, 20, Color(1.15, 1.15, 1.10, inv * 0.32), 1.0)


func _draw_orbs() -> void:
	for orb: Dictionary in _orbs:
		var pos: Vector2 = orb["pos"] as Vector2
		var col: Color = orb["col"] as Color
		var trail: PackedVector2Array = orb["trail"] as PackedVector2Array
		var tcount: int = trail.size()
		if tcount >= 2:
			for k: int in range(tcount - 1):
				var frac: float = float(k + 1) / float(tcount)
				draw_line(trail[k], trail[k + 1], Color(col.r, col.g, col.b, frac * 0.45), 1.2 + frac * 1.8)

		# Soft HDR halo
		draw_circle(pos, 7.5, Color(col.r * 1.25, col.g * 1.25, col.b * 1.25, 0.24))
		draw_circle(pos, 4.6, Color(1.32, 1.28, 1.18, 0.42))

		# Cached resource _belt.png texture or diamond fallback
		var tex: Texture2D = _get_resource_texture(str(orb["res_id"]))
		if tex != null:
			draw_texture_rect(tex, Rect2(pos - Vector2(6.0, 6.0), Vector2(12.0, 12.0)), false)
		else:
			var r: float = 4.6
			var pts := PackedVector2Array([
				pos + Vector2(0.0, -r),
				pos + Vector2(r, 0.0),
				pos + Vector2(0.0, r),
				pos + Vector2(-r, 0.0),
			])
			draw_colored_polygon(pts, col.lightened(0.22))
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(1.25, 1.22, 1.12, 0.85), 1.0)


func _draw_floating_texts(canvas: CanvasItem) -> void:
	if _texts.is_empty():
		return
	var font: Font = _mono_font if _mono_font != null else ThemeDB.fallback_font
	if font == null:
		return
	var zoom_x: float = camera.zoom.x if camera != null else 1.0
	var inv_scale: float = 1.0 / clampf(zoom_x, 0.65, 1.6)
	var font_size: int = maxi(10, int(roundf(13.0 * inv_scale)))

	for ft: Dictionary in _texts:
		var u: float = clampf(float(ft["t"]) / maxf(0.001, float(ft["dur"])), 0.0, 1.0)
		var alpha: float = clampf(1.0 - u * u, 0.0, 1.0)
		var pos: Vector2 = ft["pos"] as Vector2
		var txt: String = str(ft["text"])
		var col: Color = ft["col"] as Color
		canvas.draw_string(font, pos + Vector2(1.0, 1.0), txt, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size, Color(COL_TEXT_SHADOW.r, COL_TEXT_SHADOW.g, COL_TEXT_SHADOW.b, COL_TEXT_SHADOW.a * alpha))
		canvas.draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size, Color(col.r, col.g, col.b, alpha))


func _get_resource_color(res_id: String) -> Color:
	if world != null and world.resources_by_id.has(res_id):
		var rdef: Dictionary = world.resources_by_id[res_id] as Dictionary
		var hex: String = str(rdef.get("color", ""))
		if not hex.is_empty():
			return Color.from_string(hex, COL_TEXT_GOLD)
	return RESOURCE_FALLBACK_COLORS.get(res_id, COL_TEXT_GOLD) as Color


func _get_resource_texture(res_id: String) -> Texture2D:
	if res_id.is_empty():
		return null
	if _tex_cache.has(res_id):
		return _tex_cache[res_id] as Texture2D
	if _missing_tex.has(res_id):
		return null
	var tex: Texture2D = null
	var belt_path: String = "res://assets/icons/resources/%s_belt.png" % res_id
	var icon_path: String = "res://assets/icons/resources/%s.png" % res_id
	if ResourceLoader.exists(belt_path):
		tex = ResourceLoader.load(belt_path) as Texture2D
	elif ResourceLoader.exists(icon_path):
		tex = ResourceLoader.load(icon_path) as Texture2D
	if tex != null:
		_tex_cache[res_id] = tex
	else:
		_missing_tex[res_id] = true
	return tex


class _FloatingTextLayer:
	extends Node2D
	var draw_callback: Callable

	func _draw() -> void:
		if draw_callback.is_valid():
			draw_callback.call(self)
