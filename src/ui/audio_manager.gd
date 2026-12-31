class_name AudioManager
extends Node

# Data-driven Audio Manager reading assets/MANIFEST.json & assets/AUDIO_SPEC.md
# Implements voice pooling (24 SFX), per-ID cooldown_ms, max_polyphony,
# distance attenuation, pitch jitter, and smooth BGM crossfading.

const MANIFEST_PATH: String = "res://assets/MANIFEST.json"
const DEFAULT_POOL_SIZE: int = 24
const BGM_CROSSFADE_S: float = 1.5

var sfx_defs: Dictionary = {}
var bgm_defs: Dictionary = {}
var _streams_cache: Dictionary = {}

var _global_pool: Array[AudioStreamPlayer] = []
var _spatial_pool: Array[AudioStreamPlayer2D] = []
var _pool_tags: Dictionary = {} # instance_id -> sfx_id
var _last_played_ms: Dictionary = {} # sfx_id -> int

var _bgm_a: AudioStreamPlayer = null
var _bgm_b: AudioStreamPlayer = null
var _bgm_active_is_a: bool = true
var _current_bgm_id: String = ""
var _bgm_tween: Tween = null
var _lpf_tween: Tween = null
var _ambience_lpf: AudioEffectLowPassFilter = null

const LPF_NORMAL_HZ: float = 20500.0
const LPF_PAUSED_HZ: float = 6500.0
const LPF_TWEEN_S: float = 0.18

var _muted: bool = false
var _paused_ducking: bool = false
var _master_volume_linear: float = 0.85
var _sfx_volume_linear: float = 0.90
var _bgm_volume_linear: float = 0.80
var _camera: Camera2D = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


var _initialized: bool = false


func _init() -> void:
	_load_manifest()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_initialized()


func _exit_tree() -> void:
	cleanup_audio()


func cleanup_audio() -> void:
	if _bgm_tween != null and _bgm_tween.is_valid():
		_bgm_tween.kill()
	_bgm_tween = null
	if _lpf_tween != null and _lpf_tween.is_valid():
		_lpf_tween.kill()
	_lpf_tween = null
	for p: AudioStreamPlayer in _global_pool:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	for p2d: AudioStreamPlayer2D in _spatial_pool:
		if is_instance_valid(p2d):
			p2d.stop()
			p2d.stream = null
	if _bgm_a != null and is_instance_valid(_bgm_a):
		_bgm_a.stop()
		_bgm_a.stream = null
	if _bgm_b != null and is_instance_valid(_bgm_b):
		_bgm_b.stop()
		_bgm_b.stream = null
	_pool_tags.clear()
	_streams_cache.clear()
	_ambience_lpf = null

	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		for i: int in range(AudioServer.get_bus_effect_count(master_idx) - 1, -1, -1):
			var fx: AudioEffect = AudioServer.get_bus_effect(master_idx, i)
			if fx is AudioEffectLimiter:
				AudioServer.remove_bus_effect(master_idx, i)

	for bname: String in ["SFX", "Ambience"]:
		var bidx: int = AudioServer.get_bus_index(bname)
		if bidx >= 0:
			for i: int in range(AudioServer.get_bus_effect_count(bidx) - 1, -1, -1):
				AudioServer.remove_bus_effect(bidx, i)

	for custom_bus: String in ["UI", "Ambience", "SFX"]:
		var cidx: int = AudioServer.get_bus_index(custom_bus)
		if cidx > 0:
			AudioServer.remove_bus(cidx)

	_initialized = false


func _ensure_initialized() -> void:
	if _initialized:
		return
	_initialized = true
	_rng.randomize()
	_setup_buses()
	_apply_bus_volumes()
	if sfx_defs.is_empty() and bgm_defs.is_empty():
		_load_manifest()
	_build_pools()


func set_camera(cam: Camera2D) -> void:
	_camera = cam


func set_muted(muted: bool) -> void:
	_muted = muted
	_apply_bus_volumes()


func is_muted() -> bool:
	return _muted


func toggle_mute() -> bool:
	set_muted(not _muted)
	return _muted


func set_master_volume(linear: float) -> void:
	_master_volume_linear = clampf(linear, 0.0, 1.0)
	_apply_bus_volumes()


func set_sfx_volume(linear: float) -> void:
	_sfx_volume_linear = clampf(linear, 0.0, 1.0)
	_apply_bus_volumes()


func set_bgm_volume(linear: float) -> void:
	_bgm_volume_linear = clampf(linear, 0.0, 1.0)
	_apply_bus_volumes()


func set_paused_ducking(paused: bool) -> void:
	_paused_ducking = paused
	_apply_bus_volumes()
	_apply_ambience_lpf(paused)


func _apply_ambience_lpf(paused: bool) -> void:
	var lpf: AudioEffectLowPassFilter = _find_ambience_lpf()
	if lpf == null:
		return
	var target_hz: float = LPF_PAUSED_HZ if paused else LPF_NORMAL_HZ
	if _lpf_tween != null and _lpf_tween.is_valid():
		_lpf_tween.kill()
		_lpf_tween = null
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		lpf.cutoff_hz = target_hz
		return
	_lpf_tween = create_tween()
	_lpf_tween.tween_property(lpf, "cutoff_hz", target_hz, LPF_TWEEN_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _find_ambience_lpf() -> AudioEffectLowPassFilter:
	if _ambience_lpf != null and is_instance_valid(_ambience_lpf):
		return _ambience_lpf
	var amb_idx: int = AudioServer.get_bus_index("Ambience")
	if amb_idx < 0:
		return null
	for i: int in range(AudioServer.get_bus_effect_count(amb_idx)):
		var fx: AudioEffect = AudioServer.get_bus_effect(amb_idx, i)
		if fx is AudioEffectLowPassFilter:
			_ambience_lpf = fx as AudioEffectLowPassFilter
			return _ambience_lpf
	return null


func _apply_bus_volumes() -> void:
	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		var m_mute: bool = _muted or _master_volume_linear <= 0.001
		AudioServer.set_bus_mute(master_idx, m_mute)
		AudioServer.set_bus_volume_db(master_idx, -80.0 if _master_volume_linear <= 0.001 else linear_to_db(_master_volume_linear))

	var duck_db: float = -8.0 if _paused_ducking else 0.0
	var sfx_idx: int = AudioServer.get_bus_index("SFX")
	if sfx_idx >= 0:
		var s_mute: bool = _sfx_volume_linear <= 0.001
		AudioServer.set_bus_mute(sfx_idx, s_mute)
		AudioServer.set_bus_volume_db(sfx_idx, -80.0 if s_mute else (linear_to_db(_sfx_volume_linear) + duck_db))

	var ui_idx: int = AudioServer.get_bus_index("UI")
	if ui_idx >= 0:
		var u_mute: bool = _sfx_volume_linear <= 0.001
		AudioServer.set_bus_mute(ui_idx, u_mute)
		AudioServer.set_bus_volume_db(ui_idx, -80.0 if u_mute else linear_to_db(_sfx_volume_linear))

	var amb_idx: int = AudioServer.get_bus_index("Ambience")
	if amb_idx >= 0:
		var b_mute: bool = _bgm_volume_linear <= 0.001
		AudioServer.set_bus_mute(amb_idx, b_mute)
		AudioServer.set_bus_volume_db(amb_idx, -80.0 if b_mute else (linear_to_db(_bgm_volume_linear) + duck_db))


func bind_world_signals(world: SimWorld) -> void:
	if world == null:
		return
	if not world.tech_node_revealed.is_connected(_on_tech_revealed):
		world.tech_node_revealed.connect(_on_tech_revealed)
	if not world.tech_node_unlocked.is_connected(_on_tech_unlocked):
		world.tech_node_unlocked.connect(_on_tech_unlocked)
	if not world.power_grid_changed.is_connected(_on_power_changed):
		world.power_grid_changed.connect(_on_power_changed)
	if not world.building_warning_changed.is_connected(_on_building_warning):
		world.building_warning_changed.connect(_on_building_warning)
	if not world.wave_state_changed.is_connected(_on_wave_state_changed):
		world.wave_state_changed.connect(_on_wave_state_changed)
	if not world.game_over.is_connected(_on_game_over):
		world.game_over.connect(_on_game_over)


func prewarm_sfx(sfx_id: String) -> void:
	_ensure_initialized()
	if not sfx_defs.has(sfx_id):
		return
	var def: Dictionary = sfx_defs[sfx_id] as Dictionary
	var should_loop: bool = bool(def.get("loop", false))
	_get_stream(str(def.get("path", "")), should_loop)


func play_sfx(sfx_id: String, world_pos: Vector2 = Vector2.INF) -> void:
	_ensure_initialized()
	if _muted or not is_inside_tree() or not sfx_defs.has(sfx_id):
		return
	var def: Dictionary = sfx_defs[sfx_id] as Dictionary
	var now_ms: int = Time.get_ticks_msec()
	var cooldown_ms: int = int(def.get("cooldown_ms", 60))
	var last_ms: int = int(_last_played_ms.get(sfx_id, -100000))
	if now_ms - last_ms < cooldown_ms:
		return

	var max_poly: int = int(def.get("max_polyphony", 4))
	if _count_active_voices(sfx_id) >= max_poly:
		return

	var atten_px: float = float(def.get("distance_attenuation_px", 0.0))
	var vol_db: float = 0.0
	var use_spatial: bool = (world_pos != Vector2.INF and atten_px > 0.0)
	if use_spatial and _camera != null:
		var dist: float = _camera.get_screen_center_position().distance_to(world_pos)
		if dist > atten_px:
			return
		var ratio: float = clampf(1.0 - dist / atten_px, 0.0, 1.0)
		vol_db = linear_to_db(maxf(0.05, ratio))

	var should_loop: bool = bool(def.get("loop", false))
	var stream: AudioStream = _get_stream(str(def.get("path", "")), should_loop)
	if stream == null:
		return

	var bus_name: String = str(def.get("bus", "SFX"))
	if AudioServer.get_bus_index(bus_name) < 0:
		bus_name = "Master"

	var pitch: float = 1.0
	if sfx_id.begins_with("turret_") or sfx_id == "enemy_hit":
		pitch = _rng.randf_range(0.94, 1.06)

	if use_spatial:
		var p2d: AudioStreamPlayer2D = _acquire_spatial_player()
		if p2d == null:
			return
		p2d.stream = stream
		p2d.bus = bus_name
		p2d.position = world_pos
		p2d.max_distance = atten_px
		p2d.volume_db = vol_db
		p2d.pitch_scale = pitch
		_pool_tags[p2d.get_instance_id()] = sfx_id
		p2d.play()
	else:
		var p: AudioStreamPlayer = _acquire_global_player()
		if p == null:
			return
		p.stream = stream
		p.bus = bus_name
		p.volume_db = vol_db
		p.pitch_scale = pitch
		_pool_tags[p.get_instance_id()] = sfx_id
		p.play()

	_last_played_ms[sfx_id] = now_ms


func play_bgm(bgm_id: String, crossfade_s: float = BGM_CROSSFADE_S) -> void:
	_ensure_initialized()
	if not is_inside_tree():
		return
	if bgm_id == _current_bgm_id:
		return
	if not bgm_defs.has(bgm_id):
		return
	var def: Dictionary = bgm_defs[bgm_id] as Dictionary
	var should_loop: bool = bool(def.get("loop", false))
	var stream: AudioStream = _get_stream(str(def.get("path", "")), should_loop)
	if stream == null:
		return

	var incoming: AudioStreamPlayer = _bgm_b if _bgm_active_is_a else _bgm_a
	var outgoing: AudioStreamPlayer = _bgm_a if _bgm_active_is_a else _bgm_b
	if not is_instance_valid(incoming) or not is_instance_valid(outgoing):
		return
	_current_bgm_id = bgm_id
	_bgm_active_is_a = not _bgm_active_is_a

	var bus_name: String = str(def.get("bus", "Ambience"))
	if AudioServer.get_bus_index(bus_name) < 0:
		bus_name = "Master"

	incoming.stream = stream
	incoming.bus = bus_name
	incoming.volume_db = -40.0 if crossfade_s > 0.0 else 0.0
	incoming.play()

	if _bgm_tween != null and _bgm_tween.is_valid():
		_bgm_tween.kill()
	if crossfade_s <= 0.0:
		outgoing.stop()
		return

	_bgm_tween = create_tween()
	_bgm_tween.set_parallel(true)
	_bgm_tween.tween_property(incoming, "volume_db", 0.0, crossfade_s)
	if outgoing.playing:
		_bgm_tween.tween_property(outgoing, "volume_db", -40.0, crossfade_s)
		_bgm_tween.chain().tween_callback(outgoing.stop)


func stop_bgm() -> void:
	_current_bgm_id = ""
	if _bgm_tween != null and _bgm_tween.is_valid():
		_bgm_tween.kill()
	if is_instance_valid(_bgm_a):
		_bgm_a.stop()
	if is_instance_valid(_bgm_b):
		_bgm_b.stop()


func _setup_buses() -> void:
	for bus_info: Dictionary in [
		{ "name": "SFX", "db": -2.0 },
		{ "name": "Ambience", "db": -6.0 },
		{ "name": "UI", "db": -1.5 },
	]:
		var bname: String = str(bus_info["name"])
		if AudioServer.get_bus_index(bname) < 0:
			var idx: int = AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bname)
			AudioServer.set_bus_send(idx, "Master")
			AudioServer.set_bus_volume_db(idx, float(bus_info["db"]))

	# Master: AudioEffectLimiter (AUDIO_SPEC.md:13-17)
	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx >= 0 and not _bus_has_effect(master_idx, "AudioEffectLimiter"):
		var limiter := AudioEffectLimiter.new()
		limiter.ceiling_db = -1.0
		limiter.threshold_db = -3.0
		AudioServer.add_bus_effect(master_idx, limiter)

	# SFX: AudioEffectCompressor (AUDIO_SPEC.md:13-17)
	var sfx_idx: int = AudioServer.get_bus_index("SFX")
	if sfx_idx >= 0 and not _bus_has_effect(sfx_idx, "AudioEffectCompressor"):
		var comp := AudioEffectCompressor.new()
		comp.ratio = 3.0
		comp.threshold = -8.0
		comp.attack_us = 10000.0
		comp.release_ms = 120.0
		AudioServer.add_bus_effect(sfx_idx, comp)

	# Ambience: AudioEffectLowPassFilter (AUDIO_SPEC.md:13-17)
	var amb_idx: int = AudioServer.get_bus_index("Ambience")
	if amb_idx >= 0:
		var existing_lpf: AudioEffectLowPassFilter = _find_ambience_lpf()
		if existing_lpf == null:
			var lpf := AudioEffectLowPassFilter.new()
			lpf.cutoff_hz = LPF_PAUSED_HZ if _paused_ducking else LPF_NORMAL_HZ
			AudioServer.add_bus_effect(amb_idx, lpf)
			_ambience_lpf = lpf
		else:
			_ambience_lpf = existing_lpf
			_ambience_lpf.cutoff_hz = LPF_PAUSED_HZ if _paused_ducking else LPF_NORMAL_HZ


func _bus_has_effect(bus_idx: int, effect_class: String) -> bool:
	for i: int in range(AudioServer.get_bus_effect_count(bus_idx)):
		var fx: AudioEffect = AudioServer.get_bus_effect(bus_idx, i)
		if fx != null and fx.get_class() == effect_class:
			return true
	return false


func _load_manifest() -> void:
	sfx_defs.clear()
	bgm_defs.clear()
	if not FileAccess.file_exists(MANIFEST_PATH):
		return
	var f: FileAccess = FileAccess.open(MANIFEST_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return
	var audio_cfg: Dictionary = (parsed as Dictionary).get("audio", {}) as Dictionary
	for s_var: Variant in (audio_cfg.get("sfx", []) as Array):
		var s: Dictionary = s_var as Dictionary
		var sid: String = str(s.get("id", ""))
		if not sid.is_empty():
			sfx_defs[sid] = s
	for b_var: Variant in (audio_cfg.get("bgm", []) as Array):
		var b: Dictionary = b_var as Dictionary
		var bid: String = str(b.get("id", ""))
		if not bid.is_empty():
			bgm_defs[bid] = b


func _build_pools() -> void:
	for _i: int in range(DEFAULT_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_global_pool.append(p)

		var p2d := AudioStreamPlayer2D.new()
		p2d.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p2d)
		_spatial_pool.append(p2d)

	_bgm_a = AudioStreamPlayer.new()
	_bgm_a.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_bgm_a)

	_bgm_b = AudioStreamPlayer.new()
	_bgm_b.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_bgm_b)


func _acquire_global_player() -> AudioStreamPlayer:
	for p: AudioStreamPlayer in _global_pool:
		if not p.playing:
			return p
	return _global_pool[0] if not _global_pool.is_empty() else null


func _acquire_spatial_player() -> AudioStreamPlayer2D:
	for p: AudioStreamPlayer2D in _spatial_pool:
		if not p.playing:
			return p
	return _spatial_pool[0] if not _spatial_pool.is_empty() else null


func _count_active_voices(sfx_id: String) -> int:
	var count: int = 0
	for p: AudioStreamPlayer in _global_pool:
		if p.playing and str(_pool_tags.get(p.get_instance_id(), "")) == sfx_id:
			count += 1
	for p2d: AudioStreamPlayer2D in _spatial_pool:
		if p2d.playing and str(_pool_tags.get(p2d.get_instance_id(), "")) == sfx_id:
			count += 1
	return count


func _get_stream(rel_path: String, should_loop: bool = false) -> AudioStream:
	if rel_path.is_empty():
		return null
	var full_path: String = rel_path if rel_path.begins_with("res://") else "res://" + rel_path
	var stream: AudioStream = null
	if _streams_cache.has(full_path):
		stream = _streams_cache[full_path] as AudioStream
	else:
		var candidates: Array[String] = [full_path]
		var ext: String = full_path.get_extension().to_lower()
		var base: String = full_path.get_basename()
		if ext == "wav":
			candidates.append(base + ".ogg")
		elif ext == "ogg":
			candidates.append(base + ".wav")
		for cand: String in candidates:
			if ResourceLoader.exists(cand):
				var res: Resource = ResourceLoader.load(cand)
				if res is AudioStream:
					stream = res as AudioStream
					_streams_cache[full_path] = stream
					break
	if stream != null:
		_apply_loop_setting(stream, should_loop)
	return stream


func _apply_loop_setting(stream: AudioStream, should_loop: bool) -> void:
	if stream is AudioStreamOggVorbis:
		var ogg: AudioStreamOggVorbis = stream as AudioStreamOggVorbis
		if ogg.loop != should_loop:
			ogg.loop = should_loop
	elif stream is AudioStreamWAV:
		var wav: AudioStreamWAV = stream as AudioStreamWAV
		if should_loop:
			if wav.loop_mode != AudioStreamWAV.LOOP_FORWARD:
				wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			if wav.loop_begin != 0:
				wav.loop_begin = 0
			if wav.loop_end <= 0:
				var rate: int = maxi(1, wav.mix_rate)
				var frames: int = int(round(wav.get_length() * float(rate)))
				if frames > 0:
					wav.loop_end = frames
		elif wav.loop_mode != AudioStreamWAV.LOOP_DISABLED:
			wav.loop_mode = AudioStreamWAV.LOOP_DISABLED


func _on_tech_revealed(_node_id: String) -> void:
	play_sfx("tech_reveal_ping")


func _on_tech_unlocked(_node_id: String) -> void:
	play_sfx("tech_unlock_chime")


func _on_power_changed(summary: Dictionary) -> void:
	if bool(summary.get("is_brownout", false)):
		play_sfx("alarm_brownout")


func _on_building_warning(_entity_id: int, warnings: Array) -> void:
	for w_var: Variant in warnings:
		match str(w_var):
			"NO_POWER": play_sfx("alarm_no_power")
			"NO_WATER": play_sfx("alarm_no_water")
			"NO_FUEL": play_sfx("alarm_no_fuel")
			"OUTPUT_FULL": play_sfx("alarm_output_full")
			"OVERHEAT": play_sfx("alarm_overheat")
			"ACID_DAMAGE": play_sfx("alarm_acid_damage")


func _on_wave_state_changed(_wave_idx: int, countdown: float, _dir: Vector2i) -> void:
	if countdown <= 0.1:
		play_sfx("wave_warning_horn")


func _on_game_over(result: String, _reason: String) -> void:
	if result == "VICTORY":
		play_sfx("victory_fanfare")
	else:
		play_sfx("defeat_stinger")
