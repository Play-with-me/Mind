extends SceneTree

# Strict Black-Box Real-Window Player Bot Bridge (Phòng 6 · QA & Verification)
# Must run WITHOUT --headless on a real Vulkan window at 1:1 1280x720 resolution.
# Modes:
#   --session <dir>
#   --trace <json_path> --out <out_dir>

const TARGET_SIZE := Vector2i(1280, 720)
const MIN_WINDOW_SIZE := Vector2i(320, 240)
const STARTUP_WAIT_FRAMES := 8

const VALID_BUTTONS := ["left", "right", "middle", "lmb", "rmb", "mmb"]
const VALID_SCROLL_DIRS := ["up", "down"]
const ACTION_HINTS := {
	"wheel": "use 'scroll' with x, y, direction ('up'|'down')",
	"key": "use 'key_tap' or 'key_hold' with key",
	"rclick": "use 'click' with x, y, button='right'",
	"lclick": "use 'click' with x, y, button='left'",
	"move": "not supported; use 'click', 'hold_mouse', 'drag', or 'scroll'",
}
const ACTION_ALLOWED_KEYS := {
	"click": ["type", "x", "y", "button", "shift"],
	"hold_mouse": ["type", "x", "y", "button", "duration_s", "shift"],
	"drag": ["type", "x1", "y1", "x2", "y2", "button", "steps", "duration_s", "keys_during"],
	"scroll": ["type", "x", "y", "direction", "steps"],
	"key_tap": ["type", "key"],
	"key_hold": ["type", "key", "duration_s"],
	"wait": ["type", "seconds", "frames"],
	"screenshot": ["type", "name"],
	"resize": ["type", "width", "height"],
	"quit": ["type"],
}

var _target_size: Vector2i = TARGET_SIZE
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
	_configure_window_size(TARGET_SIZE)


func _configure_window_size(size: Vector2i) -> void:
	_target_size = size
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_position(Vector2i(0, 0))
	DisplayServer.window_set_size(size)
	get_root().size = size
	get_root().content_scale_size = size


func _clamp_window_size(requested: Vector2i) -> Vector2i:
	var screen_idx: int = DisplayServer.window_get_current_screen()
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(screen_idx)
	var max_w: int = usable.size.x
	var max_h: int = usable.size.y
	if max_w <= 0 or max_h <= 0:
		var scr_sz: Vector2i = DisplayServer.screen_get_size(screen_idx)
		max_w = scr_sz.x if scr_sz.x > 0 else maxi(requested.x, TARGET_SIZE.x)
		max_h = scr_sz.y if scr_sz.y > 0 else maxi(requested.y, TARGET_SIZE.y)
	var min_w: int = mini(MIN_WINDOW_SIZE.x, max_w)
	var min_h: int = mini(MIN_WINDOW_SIZE.y, max_h)
	return Vector2i(clampi(requested.x, min_w, max_w), clampi(requested.y, min_h, max_h))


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
				var actions_raw: Variant = cmd_dict.get("actions", null)
				var validation_errors: Array[String] = []
				var actions: Array = []
				if typeof(actions_raw) != TYPE_ARRAY:
					validation_errors.append("INVALID_ACTION_SCHEMA: cmd_%04d 'actions' must be an array" % cmd_id)
				else:
					actions = actions_raw as Array
					validation_errors = _validate_actions(actions, "cmd_%04d" % cmd_id)

				var res_path: String = session_dir.path_join("result_%04d.json" % cmd_id)
				if not validation_errors.is_empty():
					for err_msg: String in validation_errors:
						printerr("[SCHEMA_ERROR] %s" % err_msg)
					_write_json_atomic(res_path, {
						"cmd_id": cmd_id,
						"ok": false,
						"status": "error",
						"errors": validation_errors,
						"png": "",
						"screenshots": [],
						"frame_count": 0,
						"frame_ms_p95": 0.0,
						"wall_ms": 0.0,
						"quitting": false,
						"width": int(_last_img_size.x),
						"height": int(_last_img_size.y),
					})
					_write_json_atomic(session_dir.path_join("status.json"), {
						"state": "ready",
						"step": cmd_id,
						"png": "",
						"width": int(_last_img_size.x),
						"height": int(_last_img_size.y),
						"pid": OS.get_process_id(),
					})
					Engine.time_scale = 0.0
					next_cmd_id = cmd_id + 1
					await process_frame
					continue

				Engine.time_scale = 1.0
				_frame_times_ms.clear()
				var step_start_usec: int = Time.get_ticks_usec()
				_last_frame_usec = step_start_usec

				var exec_info: Dictionary = await _execute_actions(actions, session_dir)
				var screenshots: Array = exec_info.get("screenshots", []) as Array
				var exec_errors: Array = exec_info.get("errors", []) as Array
				var ok: bool = exec_errors.is_empty()

				var final_png_name: String = ""
				if not _quit_requested:
					await _wait_frames(2)
					final_png_name = "step_%02d.png" % cmd_id
					_capture_png(session_dir.path_join(final_png_name))

				var wall_ms: float = snappedf(float(Time.get_ticks_usec() - step_start_usec) / 1000.0, 0.001)
				var p95_ms: float = _compute_p95(_frame_times_ms)
				_write_json_atomic(res_path, {
					"cmd_id": cmd_id,
					"ok": ok,
					"status": "ok" if ok else "error",
					"errors": exec_errors,
					"png": final_png_name,
					"screenshots": screenshots,
					"frame_count": _frame_times_ms.size(),
					"frame_ms_p95": snappedf(p95_ms, 0.001),
					"wall_ms": wall_ms,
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
	var trace_failed: bool = false

	if typeof(trace_data) == TYPE_DICTIONARY and (trace_data as Dictionary).has("steps"):
		var steps: Array = (trace_data as Dictionary)["steps"] as Array
		for idx: int in range(steps.size()):
			var step_obj: Dictionary = steps[idx] as Dictionary
			var cmd_id: int = int(step_obj.get("cmd_id", idx + 1))
			var actions_raw: Variant = step_obj.get("actions", null)
			var val_errors: Array[String] = []
			var actions: Array = []
			if typeof(actions_raw) != TYPE_ARRAY:
				val_errors.append("INVALID_ACTION_SCHEMA: step %d 'actions' must be an array" % cmd_id)
			else:
				actions = actions_raw as Array
				val_errors = _validate_actions(actions, "step_%d" % cmd_id)
			if not val_errors.is_empty():
				trace_failed = true
				for err_msg: String in val_errors:
					printerr("[SCHEMA_ERROR] %s" % err_msg)
				step_results.append({
					"cmd_id": cmd_id,
					"ok": false,
					"status": "error",
					"errors": val_errors,
					"png": "",
					"screenshots": [],
					"frame_count": 0,
					"frame_ms_p95": 0.0,
					"wall_ms": 0.0,
					"quitting": false,
				})
				break
			_frame_times_ms.clear()
			var step_start_usec: int = Time.get_ticks_usec()
			_last_frame_usec = step_start_usec
			var exec_info: Dictionary = await _execute_actions(actions, out_dir)
			var exec_errors: Array = exec_info.get("errors", []) as Array
			var ok: bool = exec_errors.is_empty()
			if not ok:
				trace_failed = true
			var png_name: String = ""
			if not _quit_requested:
				await _wait_frames(2)
				png_name = "step_%02d.png" % cmd_id
				_capture_png(out_dir.path_join(png_name))
			var wall_ms: float = snappedf(float(Time.get_ticks_usec() - step_start_usec) / 1000.0, 0.001)
			var p95_ms: float = _compute_p95(_frame_times_ms)
			for ft: float in _frame_times_ms:
				all_frame_times.append(ft)
			step_results.append({
				"cmd_id": cmd_id,
				"ok": ok,
				"status": "ok" if ok else "error",
				"errors": exec_errors,
				"png": png_name,
				"screenshots": exec_info.get("screenshots", []),
				"frame_count": _frame_times_ms.size(),
				"frame_ms_p95": snappedf(p95_ms, 0.001),
				"wall_ms": wall_ms,
				"quitting": _quit_requested,
			})
			if _quit_requested or not ok:
				break
	else:
		var flat_actions: Array = []
		if typeof(trace_data) == TYPE_ARRAY:
			flat_actions = trace_data as Array
		elif typeof(trace_data) == TYPE_DICTIONARY:
			var flat_raw: Variant = (trace_data as Dictionary).get("actions", [])
			if typeof(flat_raw) == TYPE_ARRAY:
				flat_actions = flat_raw as Array
			else:
				trace_failed = true
		var val_errors: Array[String] = _validate_actions(flat_actions, "step_1")
		if trace_failed or not val_errors.is_empty():
			trace_failed = true
			if val_errors.is_empty():
				val_errors.append("INVALID_ACTION_SCHEMA: trace 'actions' must be an array")
			for err_msg: String in val_errors:
				printerr("[SCHEMA_ERROR] %s" % err_msg)
			step_results.append({
				"cmd_id": 1,
				"ok": false,
				"status": "error",
				"errors": val_errors,
				"png": "",
				"screenshots": [],
				"frame_count": 0,
				"frame_ms_p95": 0.0,
				"wall_ms": 0.0,
				"quitting": false,
			})
		else:
			_frame_times_ms.clear()
			var step_start_usec: int = Time.get_ticks_usec()
			_last_frame_usec = step_start_usec
			var exec_info: Dictionary = await _execute_actions(flat_actions, out_dir)
			var exec_errors: Array = exec_info.get("errors", []) as Array
			var ok: bool = exec_errors.is_empty()
			if not ok:
				trace_failed = true
			var png_name: String = ""
			if not _quit_requested:
				await _wait_frames(2)
				png_name = "step_01.png"
				_capture_png(out_dir.path_join(png_name))
			var wall_ms: float = snappedf(float(Time.get_ticks_usec() - step_start_usec) / 1000.0, 0.001)
			var p95_ms: float = _compute_p95(_frame_times_ms)
			for ft: float in _frame_times_ms:
				all_frame_times.append(ft)
			step_results.append({
				"cmd_id": 1,
				"ok": ok,
				"status": "ok" if ok else "error",
				"errors": exec_errors,
				"png": png_name,
				"screenshots": exec_info.get("screenshots", []),
				"frame_count": _frame_times_ms.size(),
				"frame_ms_p95": snappedf(p95_ms, 0.001),
				"wall_ms": wall_ms,
				"quitting": _quit_requested,
			})

	_write_json_atomic(out_dir.path_join("replay_results.json"), {
		"trace": trace_path,
		"ok": not trace_failed,
		"initial_png": step0_name,
		"steps": step_results,
		"overall_frame_ms_p95": snappedf(_compute_p95(all_frame_times), 0.001),
		"width": int(_last_img_size.x),
		"height": int(_last_img_size.y),
	})
	print("[BRIDGE] Replay finished: %d steps (ok=%s) written to %s" % [step_results.size(), str(not trace_failed), out_dir])
	if trace_failed:
		_cleanup_and_quit(1)


func _is_json_number(v: Variant) -> bool:
	var t: int = typeof(v)
	return (t == TYPE_INT or t == TYPE_FLOAT) and is_finite(float(v))


func _is_json_int(v: Variant) -> bool:
	if not _is_json_number(v):
		return false
	var fv: float = float(v)
	return floor(fv) == fv


func _is_valid_key_name(key_name: Variant) -> bool:
	if typeof(key_name) != TYPE_STRING:
		return false
	var norm: String = str(key_name).strip_edges().to_lower()
	return not norm.is_empty() and _key_map.has(norm)


func _validate_actions(actions: Array, ctx: String) -> Array[String]:
	var errors: Array[String] = []
	for idx: int in range(actions.size()):
		var prefix: String = "%s[%d]" % [ctx, idx]
		var item: Variant = actions[idx]
		if typeof(item) != TYPE_DICTIONARY:
			errors.append("INVALID_ACTION_SCHEMA: %s must be an object/dictionary" % prefix)
			continue
		var act: Dictionary = item as Dictionary
		if not act.has("type"):
			if act.has("action"):
				errors.append("INVALID_ACTION_SCHEMA: %s missing required 'type' field (do not use 'action')" % prefix)
			else:
				errors.append("INVALID_ACTION_SCHEMA: %s missing required 'type' field" % prefix)
			continue
		var raw_type: Variant = act["type"]
		if typeof(raw_type) != TYPE_STRING or str(raw_type).strip_edges().is_empty():
			errors.append("INVALID_ACTION_SCHEMA: %s 'type' must be a non-empty string" % prefix)
			continue
		var kind: String = str(raw_type).strip_edges().to_lower()
		if not ACTION_ALLOWED_KEYS.has(kind):
			var hint: String = str(ACTION_HINTS.get(kind, ""))
			if not hint.is_empty():
				errors.append("UNKNOWN_ACTION_TYPE: %s unsupported type '%s' (%s)" % [prefix, kind, hint])
			else:
				errors.append("UNKNOWN_ACTION_TYPE: %s unsupported type '%s'" % [prefix, kind])
			continue

		var allowed: Array = ACTION_ALLOWED_KEYS[kind] as Array
		for k: Variant in act.keys():
			var ks: String = str(k)
			if not allowed.has(ks):
				errors.append("INVALID_ACTION_SCHEMA: %s unexpected field '%s' for action '%s'" % [prefix, ks, kind])

		match kind:
			"click":
				if not act.has("x") or not _is_json_number(act["x"]):
					errors.append("INVALID_ACTION_SCHEMA: %s 'click' requires numeric 'x'" % prefix)
				if not act.has("y") or not _is_json_number(act["y"]):
					errors.append("INVALID_ACTION_SCHEMA: %s 'click' requires numeric 'y'" % prefix)
				if act.has("button"):
					if typeof(act["button"]) != TYPE_STRING or not VALID_BUTTONS.has(str(act["button"]).strip_edges().to_lower()):
						errors.append("INVALID_ACTION_SCHEMA: %s invalid 'button' value '%s'" % [prefix, str(act["button"])])
				if act.has("shift") and typeof(act["shift"]) != TYPE_BOOL:
					errors.append("INVALID_ACTION_SCHEMA: %s 'shift' must be a boolean" % prefix)
			"hold_mouse":
				if not act.has("x") or not _is_json_number(act["x"]):
					errors.append("INVALID_ACTION_SCHEMA: %s 'hold_mouse' requires numeric 'x'" % prefix)
				if not act.has("y") or not _is_json_number(act["y"]):
					errors.append("INVALID_ACTION_SCHEMA: %s 'hold_mouse' requires numeric 'y'" % prefix)
				if act.has("button"):
					if typeof(act["button"]) != TYPE_STRING or not VALID_BUTTONS.has(str(act["button"]).strip_edges().to_lower()):
						errors.append("INVALID_ACTION_SCHEMA: %s invalid 'button' value '%s'" % [prefix, str(act["button"])])
				if act.has("duration_s") and (not _is_json_number(act["duration_s"]) or float(act["duration_s"]) <= 0.0):
					errors.append("INVALID_ACTION_SCHEMA: %s 'duration_s' must be a number > 0" % prefix)
				if act.has("shift") and typeof(act["shift"]) != TYPE_BOOL:
					errors.append("INVALID_ACTION_SCHEMA: %s 'shift' must be a boolean" % prefix)
			"drag":
				for coord: String in ["x1", "y1", "x2", "y2"]:
					if not act.has(coord) or not _is_json_number(act[coord]):
						errors.append("INVALID_ACTION_SCHEMA: %s 'drag' requires numeric '%s'" % [prefix, coord])
				if act.has("button"):
					if typeof(act["button"]) != TYPE_STRING or not VALID_BUTTONS.has(str(act["button"]).strip_edges().to_lower()):
						errors.append("INVALID_ACTION_SCHEMA: %s invalid 'button' value '%s'" % [prefix, str(act["button"])])
				if act.has("steps") and (not _is_json_int(act["steps"]) or int(act["steps"]) < 2):
					errors.append("INVALID_ACTION_SCHEMA: %s 'steps' must be an integer >= 2" % prefix)
				if act.has("duration_s") and (not _is_json_number(act["duration_s"]) or float(act["duration_s"]) <= 0.0):
					errors.append("INVALID_ACTION_SCHEMA: %s 'duration_s' must be a number > 0" % prefix)
				if act.has("keys_during"):
					if typeof(act["keys_during"]) != TYPE_ARRAY:
						errors.append("INVALID_ACTION_SCHEMA: %s 'keys_during' must be an array of key names" % prefix)
					else:
						for k_raw: Variant in act["keys_during"] as Array:
							if not _is_valid_key_name(k_raw):
								errors.append("UNKNOWN_KEY_NAME: %s unsupported key '%s' in 'keys_during'" % [prefix, str(k_raw)])
			"scroll":
				if not act.has("x") or not _is_json_number(act["x"]):
					errors.append("INVALID_ACTION_SCHEMA: %s 'scroll' requires numeric 'x'" % prefix)
				if not act.has("y") or not _is_json_number(act["y"]):
					errors.append("INVALID_ACTION_SCHEMA: %s 'scroll' requires numeric 'y'" % prefix)
				if not act.has("direction") or typeof(act["direction"]) != TYPE_STRING or not VALID_SCROLL_DIRS.has(str(act["direction"]).strip_edges().to_lower()):
					errors.append("INVALID_ACTION_SCHEMA: %s 'scroll' requires 'direction' in ['up', 'down']" % prefix)
				if act.has("steps") and (not _is_json_int(act["steps"]) or int(act["steps"]) < 1):
					errors.append("INVALID_ACTION_SCHEMA: %s 'steps' must be an integer >= 1" % prefix)
			"key_tap":
				if not act.has("key") or typeof(act["key"]) != TYPE_STRING or str(act["key"]).strip_edges().is_empty():
					errors.append("INVALID_ACTION_SCHEMA: %s 'key_tap' requires string 'key'" % prefix)
				elif not _is_valid_key_name(act["key"]):
					errors.append("UNKNOWN_KEY_NAME: %s unsupported key '%s'" % [prefix, str(act["key"])])
			"key_hold":
				if not act.has("key") or typeof(act["key"]) != TYPE_STRING or str(act["key"]).strip_edges().is_empty():
					errors.append("INVALID_ACTION_SCHEMA: %s 'key_hold' requires string 'key'" % prefix)
				elif not _is_valid_key_name(act["key"]):
					errors.append("UNKNOWN_KEY_NAME: %s unsupported key '%s'" % [prefix, str(act["key"])])
				if act.has("duration_s") and (not _is_json_number(act["duration_s"]) or float(act["duration_s"]) <= 0.0):
					errors.append("INVALID_ACTION_SCHEMA: %s 'duration_s' must be a number > 0" % prefix)
			"wait":
				var has_secs: bool = act.has("seconds")
				var has_frames: bool = act.has("frames")
				if not has_secs and not has_frames:
					errors.append("INVALID_ACTION_SCHEMA: %s 'wait' requires 'seconds' (>= 0) and/or 'frames' (int >= 1)" % prefix)
				if has_secs and (not _is_json_number(act["seconds"]) or float(act["seconds"]) < 0.0):
					errors.append("INVALID_ACTION_SCHEMA: %s 'seconds' must be a number >= 0" % prefix)
				if has_frames and (not _is_json_int(act["frames"]) or int(act["frames"]) < 1):
					errors.append("INVALID_ACTION_SCHEMA: %s 'frames' must be an integer >= 1" % prefix)
			"screenshot":
				if act.has("name"):
					if typeof(act["name"]) != TYPE_STRING:
						errors.append("INVALID_ACTION_SCHEMA: %s 'name' must be a string" % prefix)
					else:
						var sname: String = str(act["name"]).strip_edges()
						if sname.is_empty() or sname.contains("/") or sname.contains("\\") or sname.contains(".."):
							errors.append("INVALID_ACTION_SCHEMA: %s invalid screenshot 'name' '%s'" % [prefix, sname])
			"resize":
				if not act.has("width") or not _is_json_int(act["width"]) or int(act["width"]) <= 0:
					errors.append("INVALID_ACTION_SCHEMA: %s 'resize' requires positive integer 'width'" % prefix)
				if not act.has("height") or not _is_json_int(act["height"]) or int(act["height"]) <= 0:
					errors.append("INVALID_ACTION_SCHEMA: %s 'resize' requires positive integer 'height'" % prefix)
			"quit":
				pass
	return errors


func _execute_actions(actions: Array, out_dir: String) -> Dictionary:
	var screenshots: Array[String] = []
	var errors: Array[String] = []
	for item: Variant in actions:
		if typeof(item) != TYPE_DICTIONARY:
			var msg: String = "INVALID_ACTION_SCHEMA: action entry must be an object/dictionary"
			printerr("[SCHEMA_ERROR] %s" % msg)
			errors.append(msg)
			break
		var act: Dictionary = item as Dictionary
		var kind: String = str(act.get("type", "")).strip_edges().to_lower()
		match kind:
			"click":
				var pos: Vector2 = _png_to_window_pos(float(act["x"]), float(act["y"]))
				var btn: MouseButton = _parse_mouse_button(str(act.get("button", "left")))
				var shift: bool = bool(act.get("shift", false))
				await _action_click(pos, btn, shift)
			"hold_mouse":
				var pos: Vector2 = _png_to_window_pos(float(act["x"]), float(act["y"]))
				var btn: MouseButton = _parse_mouse_button(str(act.get("button", "left")))
				var dur: float = maxf(float(act.get("duration_s", 1.0)), 0.05)
				var shift: bool = bool(act.get("shift", false))
				await _action_hold_mouse(pos, btn, dur, shift)
			"drag":
				var p1: Vector2 = _png_to_window_pos(float(act["x1"]), float(act["y1"]))
				var p2: Vector2 = _png_to_window_pos(float(act["x2"]), float(act["y2"]))
				var btn: MouseButton = _parse_mouse_button(str(act.get("button", "left")))
				var steps: int = maxi(int(act.get("steps", 12)), 2)
				var dur: float = maxf(float(act.get("duration_s", 0.5)), 0.05)
				var keys_raw: Variant = act.get("keys_during", [])
				var keys_during: Array = keys_raw as Array if typeof(keys_raw) == TYPE_ARRAY else []
				await _action_drag(p1, p2, btn, steps, dur, keys_during)
			"scroll":
				var pos: Vector2 = _png_to_window_pos(float(act["x"]), float(act["y"]))
				var dir_str: String = str(act["direction"]).strip_edges().to_lower()
				var steps: int = maxi(int(act.get("steps", 2)), 1)
				await _action_scroll(pos, dir_str, steps)
			"key_tap":
				var key_name: String = str(act["key"])
				var ok_key: bool = await _action_key_tap(key_name)
				if not ok_key:
					errors.append("UNKNOWN_KEY_NAME: unsupported key '%s'" % key_name)
					break
			"key_hold":
				var key_name: String = str(act["key"])
				var dur: float = maxf(float(act.get("duration_s", 1.0)), 0.05)
				var ok_key: bool = await _action_key_hold(key_name, dur)
				if not ok_key:
					errors.append("UNKNOWN_KEY_NAME: unsupported key '%s'" % key_name)
					break
			"wait":
				if act.has("seconds"):
					await _wait_wall_seconds(maxf(float(act["seconds"]), 0.0))
				if act.has("frames"):
					await _wait_frames(int(act["frames"]))
			"screenshot":
				var shot_name: String = str(act.get("name", "shot")).strip_edges()
				if not shot_name.to_lower().ends_with(".png"):
					shot_name += ".png"
				await _wait_frames(2)
				_capture_png(out_dir.path_join(shot_name))
				screenshots.append(shot_name)
			"resize":
				var req_size := Vector2i(int(act["width"]), int(act["height"]))
				await _action_resize(req_size)
			"quit":
				_quit_requested = true
				break
			_:
				var err_msg: String = "UNKNOWN_ACTION_TYPE: unsupported type '%s'" % kind
				printerr("[SCHEMA_ERROR] %s" % err_msg)
				errors.append(err_msg)
				break
	return {"screenshots": screenshots, "errors": errors}


func _action_resize(requested: Vector2i) -> void:
	var clamped: Vector2i = _clamp_window_size(requested)
	_configure_window_size(clamped)
	await _wait_frames(2)
	var vp_size: Vector2i = get_root().size
	if vp_size.x > 0 and vp_size.y > 0:
		_last_img_size = Vector2(float(vp_size.x), float(vp_size.y))
	else:
		_last_img_size = Vector2(float(clamped.x), float(clamped.y))
	_mouse_pos = Vector2(
		clampf(_mouse_pos.x, 0.0, maxf(_last_img_size.x - 1.0, 0.0)),
		clampf(_mouse_pos.y, 0.0, maxf(_last_img_size.y - 1.0, 0.0))
	)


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


func _action_key_tap(key_name: String) -> bool:
	if not _send_key(key_name, true):
		return false
	await _wait_frames(2)
	_send_key(key_name, false)
	await _wait_frames(2)
	return true


func _action_key_hold(key_name: String, duration_s: float) -> bool:
	if not _send_key(key_name, true):
		return false
	await _wait_wall_seconds(duration_s)
	_send_key(key_name, false)
	await _wait_frames(2)
	return true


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


func _send_key(key_name: String, is_pressed: bool) -> bool:
	var norm: String = key_name.strip_edges().to_lower()
	if not _key_map.has(norm):
		printerr("[SCHEMA_ERROR] UNKNOWN_KEY_NAME: unsupported key '%s'" % key_name)
		return false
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
	return true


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
	for f: int in range(12):
		var fname: String = "f%d" % (f + 1)
		var fkc: Key = (KEY_F1 + f) as Key
		_key_map[fname] = {"keycode": fkc, "physical_keycode": fkc, "unicode": 0}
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
	_key_map["delete"] = {"keycode": KEY_DELETE, "physical_keycode": KEY_DELETE, "unicode": 0}
	_key_map["del"] = {"keycode": KEY_DELETE, "physical_keycode": KEY_DELETE, "unicode": 0}
	_key_map["up"] = {"keycode": KEY_UP, "physical_keycode": KEY_UP, "unicode": 0}
	_key_map["down"] = {"keycode": KEY_DOWN, "physical_keycode": KEY_DOWN, "unicode": 0}
	_key_map["left"] = {"keycode": KEY_LEFT, "physical_keycode": KEY_LEFT, "unicode": 0}
	_key_map["right"] = {"keycode": KEY_RIGHT, "physical_keycode": KEY_RIGHT, "unicode": 0}
	_key_map["minus"] = {"keycode": KEY_MINUS, "physical_keycode": KEY_MINUS, "unicode": 45}
	_key_map["-"] = {"keycode": KEY_MINUS, "physical_keycode": KEY_MINUS, "unicode": 45}
	_key_map["equal"] = {"keycode": KEY_EQUAL, "physical_keycode": KEY_EQUAL, "unicode": 61}
	_key_map["="] = {"keycode": KEY_EQUAL, "physical_keycode": KEY_EQUAL, "unicode": 61}
	_key_map["bracketleft"] = {"keycode": KEY_BRACKETLEFT, "physical_keycode": KEY_BRACKETLEFT, "unicode": 91}
	_key_map["["] = {"keycode": KEY_BRACKETLEFT, "physical_keycode": KEY_BRACKETLEFT, "unicode": 91}
	_key_map["bracketright"] = {"keycode": KEY_BRACKETRIGHT, "physical_keycode": KEY_BRACKETRIGHT, "unicode": 93}
	_key_map["]"] = {"keycode": KEY_BRACKETRIGHT, "physical_keycode": KEY_BRACKETRIGHT, "unicode": 93}
	_key_map["comma"] = {"keycode": KEY_COMMA, "physical_keycode": KEY_COMMA, "unicode": 44}
	_key_map[","] = {"keycode": KEY_COMMA, "physical_keycode": KEY_COMMA, "unicode": 44}
	_key_map["period"] = {"keycode": KEY_PERIOD, "physical_keycode": KEY_PERIOD, "unicode": 46}
	_key_map["."] = {"keycode": KEY_PERIOD, "physical_keycode": KEY_PERIOD, "unicode": 46}
	_key_map["slash"] = {"keycode": KEY_SLASH, "physical_keycode": KEY_SLASH, "unicode": 47}
	_key_map["/"] = {"keycode": KEY_SLASH, "physical_keycode": KEY_SLASH, "unicode": 47}


func _cleanup_and_quit(code: int) -> void:
	Engine.time_scale = 1.0
	if _main_node != null and is_instance_valid(_main_node):
		if _main_node.get_parent() == get_root():
			get_root().remove_child(_main_node)
		_main_node.free()
		_main_node = null
	quit(code)
