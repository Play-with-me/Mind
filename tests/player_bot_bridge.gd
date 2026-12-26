extends SceneTree

# Strict Black-Box Real-Window Player Bot Bridge (Phòng 6 · QA & Verification)
# Must run WITHOUT --headless on a real Vulkan window at 1:1 1280x720 resolution.
# Modes:
#   --session <dir>
#   --trace <json_path> --out <out_dir>

const TARGET_SIZE := Vector2i(1280, 720)
const STARTUP_WAIT_FRAMES := 8

var _main_node: Node = null
var _mouse_pos: Vector2 = Vector2(640.0, 360.0)
var _mouse_mask: int = 0
var _shift_held: bool = false
var _ctrl_held: bool = false
var _alt_held: bool = false
var _last_img_size: Vector2 = Vector2(1280.0, 720.0)

var _frame_times_ms: Array[float] = []
var _last_frame_usec: int = 0
var _quit_requested: bool = false
var _key_map: Dictionary = {}


func _initialize() -> void:
	_init_key_map()
	var parsed: Dictionary = _parse_args(OS.get_cmdline_user_args())
	var mode: String = str(parsed.get("mode", ""))
	if mode.is_empty():
		printerr("[BRIDGE ERROR] Usage: --session <dir> OR --trace <json_path> --out <out_dir>")
		quit(1)
		return

	var packed_scene: PackedScene = load("res://src/ui/main.tscn") as PackedScene
	if packed_scene == null:
		printerr("[BRIDGE ERROR] Could not load res://src/ui/main.tscn")
		quit(1)
		return

	_main_node = packed_scene.instantiate()
	if _main_node == null:
		printerr("[BRIDGE ERROR] Could not instantiate res://src/ui/main.tscn")
		quit(1)
		return

	_configure_window_1280x720()
	get_root().add_child(_main_node)
	_configure_window_1280x720()

	Engine.time_scale = 1.0
	_last_frame_usec = Time.get_ticks_usec()
	await _wait_frames(STARTUP_WAIT_FRAMES)

	if mode == "session":
		await _run_session_mode(str(parsed["session"]))
	elif mode == "trace":
		await _run_trace_mode(str(parsed["trace"]), str(parsed["out"]))
	else:
		printerr("[BRIDGE ERROR] Unknown mode: %s" % mode)
		_cleanup_and_quit(1)
		return

	_cleanup_and_quit(0)


func _configure_window_1280x720() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_position(Vector2i(0, 0))
	DisplayServer.window_set_size(TARGET_SIZE)
	get_root().size = TARGET_SIZE
	get_root().content_scale_size = TARGET_SIZE


func _parse_args(args: PackedStringArray) -> Dictionary:
	var session_dir: String = ""
	var trace_path: String = ""
	var out_dir: String = ""
	var i: int = 0
	while i < args.size():
		var arg: String = args[i]
		if arg == "--session" and i + 1 < args.size():
			session_dir = args[i + 1]
			i += 2
			continue
		elif arg == "--trace" and i + 1 < args.size():
			trace_path = args[i + 1]
			i += 2
			continue
		elif arg == "--out" and i + 1 < args.size():
			out_dir = args[i + 1]
			i += 2
			continue
		i += 1

	if not session_dir.is_empty():
		return {"mode": "session", "session": _abs_path(session_dir)}
	if not trace_path.is_empty():
		if out_dir.is_empty():
			out_dir = trace_path.get_base_dir()
		return {"mode": "trace", "trace": _abs_path(trace_path), "out": _abs_path(out_dir)}
	return {}


func _abs_path(p: String) -> String:
	if p.begins_with("res://") or p.begins_with("user://"):
		return ProjectSettings.globalize_path(p)
	return p


func _run_session_mode(session_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(session_dir)
	var step0_name: String = "step_00.png"
	var step0_path: String = session_dir.path_join(step0_name)
	_capture_png(step0_path)
	_write_json_atomic(session_dir.path_join("status.json"), {
		"state": "ready",
		"step": 0,
		"png": step0_name,
		"width": int(_last_img_size.x),
		"height": int(_last_img_size.y),
		"pid": OS.get_process_id(),
	})
	print("[BRIDGE] Session ready at %s (step 0: %dx%d)" % [session_dir, int(_last_img_size.x), int(_last_img_size.y)])

	Engine.time_scale = 0.0
	var next_cmd_id: int = 1
	while not _quit_requested:
		var cmd_file: String = session_dir.path_join("cmd_%04d.json" % next_cmd_id)
		if FileAccess.file_exists(cmd_file):
			var cmd_data: Variant = _read_json_file(cmd_file)
			if typeof(cmd_data) == TYPE_DICTIONARY:
				var cmd_dict: Dictionary = cmd_data as Dictionary
				var cmd_id: int = int(cmd_dict.get("cmd_id", next_cmd_id))
				var actions_raw: Variant = cmd_dict.get("actions", [])
				var actions: Array = actions_raw as Array if typeof(actions_raw) == TYPE_ARRAY else []

				Engine.time_scale = 1.0
				_frame_times_ms.clear()
				_last_frame_usec = Time.get_ticks_usec()

				var exec_info: Dictionary = await _execute_actions(actions, session_dir)
				var screenshots: Array = exec_info.get("screenshots", []) as Array

				var final_png_name: String = ""
				if not _quit_requested:
					await _wait_frames(2)
					final_png_name = "step_%02d.png" % cmd_id
					_capture_png(session_dir.path_join(final_png_name))

				var p95_ms: float = _compute_p95(_frame_times_ms)
				var res_path: String = session_dir.path_join("result_%04d.json" % cmd_id)
				_write_json_atomic(res_path, {
					"cmd_id": cmd_id,
					"status": "ok",
					"png": final_png_name,
					"screenshots": screenshots,
					"frame_count": _frame_times_ms.size(),
					"frame_ms_p95": snappedf(p95_ms, 0.001),
					"quitting": _quit_requested,
					"width": int(_last_img_size.x),
					"height": int(_last_img_size.y),
				})
				_write_json_atomic(session_dir.path_join("status.json"), {
					"state": "quitting" if _quit_requested else "ready",
					"step": cmd_id,
					"png": final_png_name,
					"width": int(_last_img_size.x),
					"height": int(_last_img_size.y),
					"pid": OS.get_process_id(),
				})
				Engine.time_scale = 0.0
				next_cmd_id = cmd_id + 1
				if _quit_requested:
					break
		await process_frame


func _run_trace_mode(trace_path: String, out_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	var trace_data: Variant = _read_json_file(trace_path)
	if trace_data == null:
		printerr("[BRIDGE ERROR] Could not parse trace file: %s" % trace_path)
		_cleanup_and_quit(1)
		return

	var step0_name: String = "step_00.png"
	_capture_png(out_dir.path_join(step0_name))

	var step_results: Array[Dictionary] = []
	var all_frame_times: Array[float] = []

	if typeof(trace_data) == TYPE_DICTIONARY and (trace_data as Dictionary).has("steps"):
		var steps: Array = (trace_data as Dictionary)["steps"] as Array
		for idx: int in range(steps.size()):
			var step_obj: Dictionary = steps[idx] as Dictionary
			var cmd_id: int = int(step_obj.get("cmd_id", idx + 1))
			var actions: Array = step_obj.get("actions", []) as Array
			_frame_times_ms.clear()
			_last_frame_usec = Time.get_ticks_usec()
			var exec_info: Dictionary = await _execute_actions(actions, out_dir)
			var png_name: String = ""
			if not _quit_requested:
				await _wait_frames(2)
				png_name = "step_%02d.png" % cmd_id
				_capture_png(out_dir.path_join(png_name))
			var p95_ms: float = _compute_p95(_frame_times_ms)
			for ft: float in _frame_times_ms:
				all_frame_times.append(ft)
			step_results.append({
				"cmd_id": cmd_id,
				"png": png_name,
				"screenshots": exec_info.get("screenshots", []),
				"frame_count": _frame_times_ms.size(),
				"frame_ms_p95": snappedf(p95_ms, 0.001),
				"quitting": _quit_requested,
			})
			if _quit_requested:
				break
	else:
		var flat_actions: Array = []
		if typeof(trace_data) == TYPE_ARRAY:
			flat_actions = trace_data as Array
		elif typeof(trace_data) == TYPE_DICTIONARY:
			flat_actions = (trace_data as Dictionary).get("actions", []) as Array
		_frame_times_ms.clear()
		_last_frame_usec = Time.get_ticks_usec()
		var exec_info: Dictionary = await _execute_actions(flat_actions, out_dir)
		var png_name: String = ""
		if not _quit_requested:
			await _wait_frames(2)
			png_name = "step_01.png"
			_capture_png(out_dir.path_join(png_name))
		var p95_ms: float = _compute_p95(_frame_times_ms)
		for ft: float in _frame_times_ms:
			all_frame_times.append(ft)
		step_results.append({
			"cmd_id": 1,
			"png": png_name,
			"screenshots": exec_info.get("screenshots", []),
			"frame_count": _frame_times_ms.size(),
			"frame_ms_p95": snappedf(p95_ms, 0.001),
			"quitting": _quit_requested,
		})

	_write_json_atomic(out_dir.path_join("replay_results.json"), {
		"trace": trace_path,
		"initial_png": step0_name,
		"steps": step_results,
		"overall_frame_ms_p95": snappedf(_compute_p95(all_frame_times), 0.001),
		"width": int(_last_img_size.x),
		"height": int(_last_img_size.y),
	})
	print("[BRIDGE] Replay finished: %d steps written to %s" % [step_results.size(), out_dir])


func _execute_actions(actions: Array, out_dir: String) -> Dictionary:
	var screenshots: Array[String] = []
	for item: Variant in actions:
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var act: Dictionary = item as Dictionary
		var kind: String = str(act.get("type", act.get("action", ""))).to_lower()
		match kind:
			"move":
				var pos: Vector2 = _png_to_window_pos(float(act.get("x", 0.0)), float(act.get("y", 0.0)))
				_move_mouse_to(pos, bool(act.get("shift", false)))
				await _wait_frames(2)
			"click":
				var pos: Vector2 = _png_to_window_pos(float(act.get("x", 0.0)), float(act.get("y", 0.0)))
				var btn: MouseButton = _parse_mouse_button(str(act.get("button", "left")))
				var shift: bool = bool(act.get("shift", false))
				await _action_click(pos, btn, shift)
			"hold_mouse":
				var pos: Vector2 = _png_to_window_pos(float(act.get("x", 0.0)), float(act.get("y", 0.0)))
				var btn: MouseButton = _parse_mouse_button(str(act.get("button", "left")))
				var dur: float = maxf(float(act.get("duration_s", 1.0)), 0.05)
				var shift: bool = bool(act.get("shift", false))
				await _action_hold_mouse(pos, btn, dur, shift)
			"drag":
				var p1: Vector2 = _png_to_window_pos(float(act.get("x1", 0.0)), float(act.get("y1", 0.0)))
				var p2: Vector2 = _png_to_window_pos(float(act.get("x2", 0.0)), float(act.get("y2", 0.0)))
				var btn: MouseButton = _parse_mouse_button(str(act.get("button", "left")))
				var steps: int = maxi(int(act.get("steps", 12)), 2)
				var dur: float = maxf(float(act.get("duration_s", 0.5)), 0.05)
				var keys_raw: Variant = act.get("keys_during", [])
				var keys_during: Array = keys_raw as Array if typeof(keys_raw) == TYPE_ARRAY else []
				await _action_drag(p1, p2, btn, steps, dur, keys_during)
			"scroll":
				var pos: Vector2 = _png_to_window_pos(float(act.get("x", 640.0)), float(act.get("y", 360.0)))
				var dir_str: String = str(act.get("direction", "up")).to_lower()
				var steps: int = maxi(int(act.get("steps", 2)), 1)
				await _action_scroll(pos, dir_str, steps)
			"key_tap":
				var key_name: String = str(act.get("key", ""))
				await _action_key_tap(key_name)
			"key_hold":
				var key_name: String = str(act.get("key", ""))
				var dur: float = maxf(float(act.get("duration_s", 1.0)), 0.05)
				await _action_key_hold(key_name, dur)
			"wait":
				var secs: float = maxf(float(act.get("seconds", 1.0)), 0.0)
				await _wait_wall_seconds(secs)
			"screenshot":
				var shot_name: String = str(act.get("name", "shot"))
				if not shot_name.to_lower().ends_with(".png"):
					shot_name += ".png"
				await _wait_frames(2)
				_capture_png(out_dir.path_join(shot_name))
				screenshots.append(shot_name)
			"quit":
				_quit_requested = true
				break
			_:
				printerr("[BRIDGE WARN] Unknown action type: %s" % kind)
	return {"screenshots": screenshots}


func _action_click(pos: Vector2, btn: MouseButton, shift: bool) -> void:
	_move_mouse_to(pos, shift)
	await _wait_frames(1)
	_send_mouse_button(pos, btn, true, shift)
	await _wait_frames(2)
	_send_mouse_button(pos, btn, false, shift)
	await _wait_frames(2)


func _action_hold_mouse(pos: Vector2, btn: MouseButton, duration_s: float, shift: bool) -> void:
	_move_mouse_to(pos, shift)
	await _wait_frames(1)
	_send_mouse_button(pos, btn, true, shift)
	await _wait_wall_seconds(duration_s)
	_send_mouse_button(pos, btn, false, shift)
	await _wait_frames(2)


func _action_drag(p1: Vector2, p2: Vector2, btn: MouseButton, steps: int, duration_s: float, keys_during: Array) -> void:
	var shift_in_keys: bool = false
	for k_raw: Variant in keys_during:
		var ks: String = str(k_raw).to_lower()
		if ks == "shift" or ks == "lshift" or ks == "rshift":
			shift_in_keys = true
	for k_raw: Variant in keys_during:
		_send_key(str(k_raw), true)

	_move_mouse_to(p1, shift_in_keys)
	await _wait_frames(1)
	_send_mouse_button(p1, btn, true, shift_in_keys)
	await _wait_frames(1)

	var step_dur: float = duration_s / float(steps)
	for i: int in range(1, steps + 1):
		var t: float = float(i) / float(steps)
		var cur: Vector2 = p1.lerp(p2, t)
		_move_mouse_to(cur, shift_in_keys)
		await _wait_wall_seconds(step_dur)

	_send_mouse_button(p2, btn, false, shift_in_keys)
	for idx: int in range(keys_during.size() - 1, -1, -1):
		_send_key(str(keys_during[idx]), false)
	await _wait_frames(2)


func _action_scroll(pos: Vector2, dir_str: String, steps: int) -> void:
	_move_mouse_to(pos, false)
	await _wait_frames(1)
	var btn: MouseButton = MOUSE_BUTTON_WHEEL_UP if dir_str == "up" else MOUSE_BUTTON_WHEEL_DOWN
	for _i: int in range(steps):
		var ev_down := InputEventMouseButton.new()
		ev_down.window_id = 0
		ev_down.device = 0
		ev_down.button_index = btn
		ev_down.pressed = true
		ev_down.factor = 1.0
		ev_down.position = pos
		ev_down.global_position = pos
		ev_down.button_mask = _mouse_mask
		ev_down.shift_pressed = _shift_held
		ev_down.ctrl_pressed = _ctrl_held
		ev_down.alt_pressed = _alt_held
		Input.parse_input_event(ev_down)
		await _wait_frames(1)

		var ev_up := InputEventMouseButton.new()
		ev_up.window_id = 0
		ev_up.device = 0
		ev_up.button_index = btn
		ev_up.pressed = false
		ev_up.factor = 1.0
		ev_up.position = pos
		ev_up.global_position = pos
		ev_up.button_mask = _mouse_mask
		ev_up.shift_pressed = _shift_held
		ev_up.ctrl_pressed = _ctrl_held
		ev_up.alt_pressed = _alt_held
		Input.parse_input_event(ev_up)
		await _wait_frames(1)


func _action_key_tap(key_name: String) -> void:
	_send_key(key_name, true)
	await _wait_frames(2)
	_send_key(key_name, false)
	await _wait_frames(2)


func _action_key_hold(key_name: String, duration_s: float) -> void:
	_send_key(key_name, true)
	await _wait_wall_seconds(duration_s)
	_send_key(key_name, false)
	await _wait_frames(2)


func _png_to_window_pos(x: float, y: float) -> Vector2:
	var root_win: Window = get_root()
	var img_w: float = maxf(_last_img_size.x, 1.0)
	var img_h: float = maxf(_last_img_size.y, 1.0)
	var vp_size: Vector2 = Vector2(root_win.size)
	var vp_pos: Vector2 = Vector2(x * (vp_size.x / img_w), y * (vp_size.y / img_h))
	var xform: Transform2D = root_win.get_final_transform()
	return xform * vp_pos


func _move_mouse_to(win_pos: Vector2, shift: bool) -> void:
	Input.warp_mouse(win_pos)
	var ev := InputEventMouseMotion.new()
	ev.window_id = 0
	ev.device = 0
	ev.position = win_pos
	ev.global_position = win_pos
	ev.relative = win_pos - _mouse_pos
	ev.button_mask = _mouse_mask
	ev.shift_pressed = shift or _shift_held
	ev.ctrl_pressed = _ctrl_held
	ev.alt_pressed = _alt_held
	_mouse_pos = win_pos
	Input.parse_input_event(ev)


func _send_mouse_button(win_pos: Vector2, btn: MouseButton, is_pressed: bool, shift: bool) -> void:
	var mask_bit: int = _mouse_mask_for_button(btn)
	if is_pressed:
		_mouse_mask |= mask_bit
	else:
		_mouse_mask &= ~mask_bit
	var ev := InputEventMouseButton.new()
	ev.window_id = 0
	ev.device = 0
	ev.button_index = btn
	ev.pressed = is_pressed
	ev.position = win_pos
	ev.global_position = win_pos
	ev.button_mask = _mouse_mask
	ev.shift_pressed = shift or _shift_held
	ev.ctrl_pressed = _ctrl_held
	ev.alt_pressed = _alt_held
	Input.parse_input_event(ev)


func _send_key(key_name: String, is_pressed: bool) -> void:
	var norm: String = key_name.strip_edges().to_lower()
	if not _key_map.has(norm):
		printerr("[BRIDGE WARN] Unsupported key: %s" % key_name)
		return
	var spec: Dictionary = _key_map[norm] as Dictionary
	var kc: Key = spec["keycode"] as Key
	var pkc: Key = spec["physical_keycode"] as Key
	var uni: int = int(spec["unicode"])

	if kc == KEY_SHIFT:
		_shift_held = is_pressed
	elif kc == KEY_CTRL:
		_ctrl_held = is_pressed
	elif kc == KEY_ALT:
		_alt_held = is_pressed

	var ev := InputEventKey.new()
	ev.window_id = 0
	ev.device = 0
	ev.keycode = kc
	ev.physical_keycode = pkc
	ev.key_label = kc
	ev.unicode = uni if is_pressed else 0
	ev.pressed = is_pressed
	ev.echo = false
	ev.shift_pressed = _shift_held
	ev.ctrl_pressed = _ctrl_held
	ev.alt_pressed = _alt_held
	Input.parse_input_event(ev)


func _parse_mouse_button(btn_str: String) -> MouseButton:
	match btn_str.strip_edges().to_lower():
		"right", "rmb":
			return MOUSE_BUTTON_RIGHT
		"middle", "mmb":
			return MOUSE_BUTTON_MIDDLE
		_:
			return MOUSE_BUTTON_LEFT


func _mouse_mask_for_button(btn: MouseButton) -> int:
	match btn:
		MOUSE_BUTTON_LEFT:
			return MOUSE_BUTTON_MASK_LEFT
		MOUSE_BUTTON_RIGHT:
			return MOUSE_BUTTON_MASK_RIGHT
		MOUSE_BUTTON_MIDDLE:
			return MOUSE_BUTTON_MASK_MIDDLE
		_:
			return 0


func _wait_frames(count: int) -> void:
	for _i: int in range(count):
		await _next_frame()


func _wait_wall_seconds(seconds: float) -> void:
	if seconds <= 0.0:
		await _next_frame()
		return
	var start_usec: int = Time.get_ticks_usec()
	var target_usec: int = start_usec + int(round(seconds * 1000000.0))
	await _next_frame()
	while Time.get_ticks_usec() < target_usec:
		await _next_frame()


func _next_frame() -> void:
	await process_frame
	var now_usec: int = Time.get_ticks_usec()
	if _last_frame_usec > 0:
		var dt_ms: float = float(now_usec - _last_frame_usec) / 1000.0
		_frame_times_ms.append(dt_ms)
	_last_frame_usec = now_usec


func _compute_p95(samples: Array[float]) -> float:
	if samples.is_empty():
		return 0.0
	var sorted: Array[float] = samples.duplicate()
	sorted.sort()
	var idx: int = clampi(int(ceil(0.95 * float(sorted.size()))) - 1, 0, sorted.size() - 1)
	return sorted[idx]


func _capture_png(abs_path: String) -> void:
	var tex: ViewportTexture = get_root().get_texture()
	if tex == null:
		printerr("[BRIDGE ERROR] ViewportTexture is null for %s" % abs_path)
		return
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		printerr("[BRIDGE ERROR] Viewport image is empty for %s" % abs_path)
		return
	_last_img_size = Vector2(float(img.get_width()), float(img.get_height()))
	var err: Error = img.save_png(abs_path)
	if err != OK:
		printerr("[BRIDGE ERROR] save_png failed (%d) at %s" % [err, abs_path])


func _read_json_file(abs_path: String) -> Variant:
	var f: FileAccess = FileAccess.open(abs_path, FileAccess.READ)
	if f == null:
		return null
	var txt: String = f.get_as_text()
	f.close()
	if txt.strip_edges().is_empty():
		return null
	var json := JSON.new()
	var err: Error = json.parse(txt)
	if err != OK:
		printerr("[BRIDGE ERROR] JSON parse error in %s: %s" % [abs_path, json.get_error_message()])
		return null
	return json.data


func _write_json_atomic(abs_path: String, data: Variant) -> void:
	var tmp_path: String = abs_path + ".tmp"
	var f: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		printerr("[BRIDGE ERROR] Failed to open for write: %s" % tmp_path)
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.flush()
	f.close()
	var err: Error = DirAccess.rename_absolute(tmp_path, abs_path)
	if err != OK:
		# Fallback overwrite directly if rename failed on existing file
		var f2: FileAccess = FileAccess.open(abs_path, FileAccess.WRITE)
		if f2 != null:
			f2.store_string(JSON.stringify(data, "\t"))
			f2.flush()
			f2.close()
		if FileAccess.file_exists(tmp_path):
			DirAccess.remove_absolute(tmp_path)


func _init_key_map() -> void:
	var letters: String = "abcdefghijklmnopqrstuvwxyz"
	for i: int in range(letters.length()):
		var ch: String = letters.substr(i, 1)
		var kc: Key = (KEY_A + i) as Key
		_key_map[ch] = {"keycode": kc, "physical_keycode": kc, "unicode": 97 + i}
	for d: int in range(10):
		var dch: String = str(d)
		var dkc: Key = (KEY_0 + d) as Key
		_key_map[dch] = {"keycode": dkc, "physical_keycode": dkc, "unicode": 48 + d}
	_key_map["tab"] = {"keycode": KEY_TAB, "physical_keycode": KEY_TAB, "unicode": 0}
	_key_map["space"] = {"keycode": KEY_SPACE, "physical_keycode": KEY_SPACE, "unicode": 32}
	_key_map["escape"] = {"keycode": KEY_ESCAPE, "physical_keycode": KEY_ESCAPE, "unicode": 0}
	_key_map["esc"] = {"keycode": KEY_ESCAPE, "physical_keycode": KEY_ESCAPE, "unicode": 0}
	_key_map["shift"] = {"keycode": KEY_SHIFT, "physical_keycode": KEY_SHIFT, "unicode": 0}
	_key_map["lshift"] = {"keycode": KEY_SHIFT, "physical_keycode": KEY_SHIFT, "unicode": 0}
	_key_map["rshift"] = {"keycode": KEY_SHIFT, "physical_keycode": KEY_SHIFT, "unicode": 0}
	_key_map["ctrl"] = {"keycode": KEY_CTRL, "physical_keycode": KEY_CTRL, "unicode": 0}
	_key_map["control"] = {"keycode": KEY_CTRL, "physical_keycode": KEY_CTRL, "unicode": 0}
	_key_map["alt"] = {"keycode": KEY_ALT, "physical_keycode": KEY_ALT, "unicode": 0}
	_key_map["enter"] = {"keycode": KEY_ENTER, "physical_keycode": KEY_ENTER, "unicode": 0}
	_key_map["return"] = {"keycode": KEY_ENTER, "physical_keycode": KEY_ENTER, "unicode": 0}
	_key_map["backspace"] = {"keycode": KEY_BACKSPACE, "physical_keycode": KEY_BACKSPACE, "unicode": 0}
	_key_map["up"] = {"keycode": KEY_UP, "physical_keycode": KEY_UP, "unicode": 0}
	_key_map["down"] = {"keycode": KEY_DOWN, "physical_keycode": KEY_DOWN, "unicode": 0}
	_key_map["left"] = {"keycode": KEY_LEFT, "physical_keycode": KEY_LEFT, "unicode": 0}
	_key_map["right"] = {"keycode": KEY_RIGHT, "physical_keycode": KEY_RIGHT, "unicode": 0}
	_key_map["minus"] = {"keycode": KEY_MINUS, "physical_keycode": KEY_MINUS, "unicode": 45}
	_key_map["-"] = {"keycode": KEY_MINUS, "physical_keycode": KEY_MINUS, "unicode": 45}
	_key_map["equal"] = {"keycode": KEY_EQUAL, "physical_keycode": KEY_EQUAL, "unicode": 61}
	_key_map["="] = {"keycode": KEY_EQUAL, "physical_keycode": KEY_EQUAL, "unicode": 61}


func _cleanup_and_quit(code: int) -> void:
	Engine.time_scale = 1.0
	if _main_node != null and is_instance_valid(_main_node):
		if _main_node.get_parent() == get_root():
			get_root().remove_child(_main_node)
		_main_node.free()
		_main_node = null
	quit(code)
