class_name InputController
extends Node

# Central Tactical Input Controller (Keyboard + Mouse + RTS Box-Select + Build/Mine/Inspect)
# Works in PROCESS_MODE_ALWAYS so camera/pause/build-queueing work during Tactical Pause.

signal pause_toggle_requested
signal pause_menu_requested
signal xray_state_changed(active: bool)
signal minimap_toggle_requested
signal freecam_state_changed(is_free: bool)
signal auto_combat_changed(enabled: bool)
signal quick_slot_requested(slot_index: int)
signal tech_tree_toggle_requested

const TILE_SIZE: float = 32.0
const BOX_DRAG_THRESHOLD_PX: float = 6.0
const RMB_DRAG_THRESHOLD_PX: float = 5.0
const MINE_HOLD_DELAY_S: float = 0.12
const DIRECTIONAL_DRAG_TRANSPORTS: Array[String] = ["V1", "V3", "V12", "V8a", "V8b", "V13"]
const LINE_DRAG_BUILDINGS: Array[String] = ["T1a", "T1b", "T2", "T6a", "T7a", "T10a", "gravel_road"]
const GROUND_TRANSPORTS: Array[String] = ["V1", "V3", "V12"]
const FLUID_TRANSPORTS: Array[String] = ["V8a", "V8b", "V13"]

var world: SimWorld = null
var camera: GameCamera = null
var renderer: WorldRenderer = null
var overlay: LayerOverlay = null
var hud: GameHUD = null
var build_bar: BuildBar = null
var minimap: Control = null
var tech_tree: TechTreePanel = null
var inspector: BuildingInspector = null
var deposit_popup: Control = null
var audio: AudioManager = null

var gameplay_active: bool = false
var paused: bool = false
var modal_open: bool = false
var auto_combat_enabled: bool = true

var active_building_id: String = ""
var placement_dir: int = 0
var placement_flipped: bool = false
var deconstruct_mode: bool = false
var xray_active: bool = false
var pending_rally_r2_eid: int = -1
var selected_unit_ids: Array[int] = []

var _hover_tile: Vector2i = Vector2i(-1, -1)
var _lmb_down: bool = false
var _lmb_start_screen: Vector2 = Vector2.ZERO
var _lmb_start_world: Vector2 = Vector2.ZERO
var _box_selecting: bool = false
var _shift_lmb_combat: bool = false
var _last_drag_tile: Vector2i = Vector2i(-999, -999)
var _mining_tile: Vector2i = Vector2i(-1, -1)
var _pending_mine_tile: Vector2i = Vector2i(-1, -1)
var _pending_mine_hold_s: float = 0.0
var _rmb_down_screen: Vector2 = Vector2.ZERO
var _rmb_tracking: bool = false

var _drag_building_line: bool = false
var _drag_start_tile: Vector2i = Vector2i(-1, -1)
var _drag_l_horizontal_first: bool = true
var _drag_l_locked_by_f: bool = false
var _drag_first_axis_chosen: bool = false
var _drag_preview_plans: Array[Dictionary] = []
var _last_range_toast_ms: int = -10000


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func set_paused(p_paused: bool) -> void:
	paused = p_paused
	if camera != null:
		camera.set_paused(p_paused)


func set_active_building(bid: String) -> void:
	if _drag_building_line:
		_cancel_drag_build_line()
	if bid != active_building_id and hud != null and hud.has_method("clear_toast"):
		hud.call("clear_toast")
	active_building_id = bid
	if not bid.is_empty():
		deconstruct_mode = false
		pending_rally_r2_eid = -1
		_hide_deposit_popup()
	if renderer != null:
		renderer.set_selected_building_id(bid)
	_sync_overlay_preview()


func set_deconstruct_mode(active: bool) -> void:
	if _drag_building_line:
		_cancel_drag_build_line()
	if active != deconstruct_mode and hud != null and hud.has_method("clear_toast"):
		hud.call("clear_toast")
	deconstruct_mode = active
	if active:
		active_building_id = ""
		pending_rally_r2_eid = -1
		_hide_deposit_popup()
	if renderer != null:
		renderer.set_selected_building_id("")
	if overlay != null:
		overlay.deconstruct_mode_active = active
	_sync_overlay_preview()


func start_rally_targeting(r2_eid: int) -> void:
	if _drag_building_line:
		_cancel_drag_build_line()
	pending_rally_r2_eid = r2_eid
	active_building_id = ""
	deconstruct_mode = false
	if hud != null:
		hud.show_toast("Click trên bản đồ để đặt Điểm Tập kết cho R2")


func toggle_xray() -> void:
	if world != null and not world.sandbox_mode and not _has_unlocked_pipes():
		if xray_active:
			xray_active = false
			if renderer != null:
				renderer.set_tab_xray(false)
			if hud != null:
				hud.set_xray_state(false)
		return
	xray_active = not xray_active
	if renderer != null:
		renderer.set_tab_xray(xray_active)
	if hud != null:
		hud.set_xray_state(xray_active)
	if audio != null:
		audio.play_sfx("ui_xray_toggle")
	xray_state_changed.emit(xray_active)


func _has_unlocked_pipes() -> bool:
	if world == null:
		return false
	if world.sandbox_mode:
		return true
	if world.unlocked_techs.has("t1_power_water"):
		return true
	for pipe_bid: String in ["V8a", "V8b", "V9", "V13"]:
		if _is_building_unlocked(pipe_bid):
			return true
	for ent_var: Variant in world.entities.values():
		var bid: String = str((ent_var as Dictionary).get("building_id", ""))
		if bid in ["V8a", "V8b", "V9", "V13"]:
			return true
	return false


func _is_gameplay_input_blocked() -> bool:
	if modal_open:
		return true
	if tech_tree != null and tech_tree.visible:
		return true
	var vp: Viewport = get_viewport()
	if vp != null and vp.gui_get_focus_owner() is LineEdit:
		return true
	return false


func _process(delta: float) -> void:
	if not gameplay_active or world == null:
		return

	var blocked: bool = _is_gameplay_input_blocked()
	var vp: Viewport = get_viewport()
	var mpos: Vector2 = vp.get_mouse_position() if vp != null else Vector2.ZERO
	var aim_world_pos: Vector2 = camera.screen_to_world(mpos) if camera != null else Vector2.INF

	if blocked:
		if _drag_building_line:
			_cancel_drag_build_line()
		if _box_selecting:
			_box_selecting = false
			if overlay != null:
				overlay.set_selection_box(false)
		_lmb_down = false
		_shift_lmb_combat = false
		_mining_tile = Vector2i(-1, -1)
		_pending_mine_tile = Vector2i(-1, -1)
		_pending_mine_hold_s = 0.0
		_hide_deposit_popup()
		_rmb_tracking = false
		if overlay != null:
			overlay.clear_placement_preview()
		world.set_player_drone_input(Vector2.ZERO, Vector2i(-1, -1), Vector2.INF, false, auto_combat_enabled)
		return

	if _lmb_down and not _box_selecting and _pending_mine_tile != Vector2i(-1, -1) and _mining_tile == Vector2i(-1, -1):
		_pending_mine_hold_s += delta
		if _pending_mine_hold_s >= MINE_HOLD_DELAY_S:
			_mining_tile = _pending_mine_tile
			_show_deposit_popup_at(_mining_tile, mpos)

	if camera != null:
		_hover_tile = camera.screen_to_tile(mpos)
		_sync_overlay_preview()

	# PlayerDrone WASD + Manual Mining + Combat Assist (only when simulation is running and unblocked)
	if not paused:
		var move_vec := Vector2.ZERO
		if camera == null or camera.follow_drone:
			move_vec = _read_move_vector()
		if _read_move_vector() != Vector2.ZERO and deposit_popup != null and deposit_popup.visible:
			_hide_deposit_popup()
		var hovering_ui: bool = (vp != null and vp.gui_get_hovered_control() != null)
		var e_held: bool = Input.is_key_pressed(KEY_E)
		var shift_lmb_held: bool = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.is_key_pressed(KEY_SHIFT)
		var combat_fire: bool = (not hovering_ui) and (e_held or shift_lmb_held)
		world.set_player_drone_input(move_vec, _mining_tile, aim_world_pos, combat_fire, auto_combat_enabled)
	else:
		world.set_player_drone_input(Vector2.ZERO, Vector2i(-1, -1), Vector2.INF, false, auto_combat_enabled)


func _unhandled_input(event: InputEvent) -> void:
	if not gameplay_active or world == null:
		return

	var vp: Viewport = get_viewport()
	if _is_gameplay_input_blocked():
		if event is InputEventKey:
			var blocked_kev: InputEventKey = event as InputEventKey
			if blocked_kev.pressed and not blocked_kev.echo and blocked_kev.keycode == KEY_ESCAPE:
				if tech_tree != null and tech_tree.visible:
					tech_tree.close_panel()
					if vp != null:
						vp.set_input_as_handled()
		return

	if event is InputEventKey:
		var kev: InputEventKey = event as InputEventKey
		if kev.pressed and not kev.echo:
			if _handle_key_press(kev):
				if vp != null:
					vp.set_input_as_handled()
				return

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_on_lmb_pressed(mb.position, mb.shift_pressed)
			else:
				_on_lmb_released(mb.position, mb.shift_pressed)
			if vp != null:
				vp.set_input_as_handled()
			return
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				if _drag_building_line:
					_cancel_drag_build_line()
					_lmb_down = false
					_rmb_tracking = false
					if vp != null:
						vp.set_input_as_handled()
					return
				_rmb_down_screen = mb.position
				_rmb_tracking = true
			elif _rmb_tracking:
				_rmb_tracking = false
				if mb.position.distance_to(_rmb_down_screen) < RMB_DRAG_THRESHOLD_PX:
					_on_rmb_clicked(mb.position, mb.shift_pressed)
					if vp != null:
						vp.set_input_as_handled()
			return

	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		if _lmb_down:
			_on_lmb_drag(mm.position)
		elif (mm.button_mask & (MOUSE_BUTTON_MASK_MIDDLE | MOUSE_BUTTON_MASK_RIGHT)) != 0:
			if deposit_popup != null and deposit_popup.visible:
				if (mm.button_mask & MOUSE_BUTTON_MASK_MIDDLE) != 0 or mm.position.distance_to(_rmb_down_screen) >= RMB_DRAG_THRESHOLD_PX:
					_hide_deposit_popup()


func _handle_key_press(kev: InputEventKey) -> bool:
	if kev.keycode == KEY_ESCAPE:
		if _drag_building_line:
			_cancel_drag_build_line()
			_lmb_down = false
			return true
		if tech_tree != null and tech_tree.visible:
			tech_tree.close_panel()
			return true
		if not active_building_id.is_empty() or deconstruct_mode or pending_rally_r2_eid != -1:
			_cancel_tools()
			return true
		if inspector != null and inspector.visible:
			inspector.close_inspector()
			_hide_deposit_popup()
			return true
		if deposit_popup != null and deposit_popup.visible:
			_hide_deposit_popup()
			return true
		if not selected_unit_ids.is_empty():
			selected_unit_ids.clear()
			if overlay != null:
				overlay.set_selected_units([])
			return true
		pause_menu_requested.emit()
		return true

	if kev.keycode == KEY_T:
		if not tech_tree_toggle_requested.get_connections().is_empty():
			tech_tree_toggle_requested.emit()
		elif tech_tree != null:
			if tech_tree.visible:
				tech_tree.close_panel()
			else:
				tech_tree.open_panel()
		return true

	if kev.keycode == KEY_M or (InputMap.has_action("toggle_map") and kev.is_action_pressed("toggle_map")):
		minimap_toggle_requested.emit()
		if audio != null:
			audio.play_sfx("ui_click")
		return true

	if kev.keycode == KEY_V:
		if camera != null and camera.has_method("toggle_free_cam"):
			var is_free: bool = bool(camera.call("toggle_free_cam"))
			freecam_state_changed.emit(is_free)
			if audio != null:
				audio.play_sfx("ui_click")
		return true

	if kev.keycode == KEY_Q:
		auto_combat_enabled = not auto_combat_enabled
		auto_combat_changed.emit(auto_combat_enabled)
		if audio != null:
			audio.play_sfx("ui_click")
		return true

	if kev.keycode >= KEY_1 and kev.keycode <= KEY_9:
		quick_slot_requested.emit(int(kev.keycode - KEY_1))
		return true

	if kev.keycode == KEY_SPACE or (InputMap.has_action("toggle_pause") and kev.is_action_pressed("toggle_pause")):
		pause_toggle_requested.emit()
		return true

	if kev.keycode == KEY_TAB or (InputMap.has_action("toggle_layer_xray") and kev.is_action_pressed("toggle_layer_xray")):
		if world != null and not world.sandbox_mode and not _has_unlocked_pipes():
			if hud != null:
				hud.show_toast("Cần mở khóa nhánh Điện & Nước [T] để soi Lớp 0 Ngầm", UITheme.COL_WARN)
			return true
		toggle_xray()
		return true

	if kev.keycode == KEY_R or (InputMap.has_action("rotate_building") and kev.is_action_pressed("rotate_building")):
		placement_dir = (placement_dir + 1) % 4
		if _drag_building_line:
			_rebuild_drag_path_preview(_hover_tile)
		else:
			_sync_overlay_preview()
		if audio != null:
			audio.play_sfx("ui_rotate_toggle")
		return true

	if kev.keycode == KEY_F:
		if _drag_building_line:
			_drag_l_horizontal_first = not _drag_l_horizontal_first
			_drag_l_locked_by_f = true
			_rebuild_drag_path_preview(_hover_tile)
		else:
			placement_flipped = not placement_flipped
			_sync_overlay_preview()
		if audio != null:
			audio.play_sfx("ui_rotate_toggle")
		return true

	if kev.keycode == KEY_X:
		var next_d: bool = not deconstruct_mode
		set_deconstruct_mode(next_d)
		if build_bar != null:
			build_bar.set_deconstruct_active(next_d)
		return true

	if kev.keycode == KEY_H and not selected_unit_ids.is_empty() and world.combat_system != null:
		if world.combat_system.has_method("issue_rts_command"):
			world.combat_system.call("issue_rts_command", selected_unit_ids, "hold", Vector2.ZERO, -1)
			if overlay != null:
				var pos_list: Array[Vector2] = _get_selected_unit_positions()
				for p: Vector2 in pos_list:
					overlay.add_rts_command_visual("hold", p, [])
			if audio != null:
				audio.play_sfx("rts_order_hold")
		return true

	return false


func _on_lmb_pressed(screen_pos: Vector2, shift_pressed: bool = false) -> void:
	_lmb_down = true
	_lmb_start_screen = screen_pos
	_lmb_start_world = camera.screen_to_world(screen_pos) if camera != null else screen_pos
	_box_selecting = false
	_shift_lmb_combat = false
	_last_drag_tile = Vector2i(-999, -999)

	var tile: Vector2i = camera.screen_to_tile(screen_pos) if camera != null else Vector2i.ZERO
	_hover_tile = tile

	if pending_rally_r2_eid != -1:
		if world.combat_system != null and world.combat_system.has_method("set_rally_point"):
			if bool(world.combat_system.call("set_rally_point", pending_rally_r2_eid, _lmb_start_world)):
				if overlay != null:
					overlay.add_rts_command_visual("rally_default", _lmb_start_world, [])
				if audio != null:
					audio.play_sfx("rts_order_move")
		pending_rally_r2_eid = -1
		_lmb_down = false
		return

	if not active_building_id.is_empty():
		if active_building_id in DIRECTIONAL_DRAG_TRANSPORTS:
			_drag_building_line = true
			_drag_start_tile = tile
			_drag_l_horizontal_first = ((placement_dir % 2) == 0)
			_drag_l_locked_by_f = false
			_drag_first_axis_chosen = false
			if overlay != null:
				overlay.clear_placement_preview()
			_rebuild_drag_path_preview(tile)
			return
		_try_place_at(tile)
		_last_drag_tile = tile
		return

	if deconstruct_mode:
		_try_deconstruct_at(tile)
		_last_drag_tile = tile
		return

	# Shift + LMB is dedicated to manual drone combat fire: skip mining & box-select
	if shift_pressed:
		_shift_lmb_combat = true
		return

	# Check manual mining (hold 0.12s guard so quick click opens DepositPopupCard instead)
	_pending_mine_tile = Vector2i(-1, -1)
	_pending_mine_hold_s = 0.0
	if world.grid.in_bounds(tile):
		var dep: String = world.grid.get_deposit(tile)
		var g_eid: int = world.grid.get_entity_at(tile, SimWorld.Layer.LAYER_GROUND)
		if g_eid == -1 and not dep.is_empty() and world.can_drone_mine_resource(dep):
			if world.drone.is_in_mine_range(tile):
				_pending_mine_tile = tile
			else:
				var now_ms: int = Time.get_ticks_msec()
				if now_ms - _last_range_toast_ms >= 3000:
					_last_range_toast_ms = now_ms
					if hud != null:
						hud.show_toast("Quá tầm đào tay (> 6 ô) — bay Drone lại gần để đào", UITheme.COL_WARN)


func _on_lmb_drag(screen_pos: Vector2) -> void:
	if camera == null:
		return
	var tile: Vector2i = camera.screen_to_tile(screen_pos)
	_hover_tile = tile

	if _drag_building_line:
		_rebuild_drag_path_preview(tile)
		return

	if not active_building_id.is_empty():
		if tile != _last_drag_tile and active_building_id in LINE_DRAG_BUILDINGS:
			_try_place_at(tile)
			_last_drag_tile = tile
		return

	if deconstruct_mode:
		if tile != _last_drag_tile:
			_try_deconstruct_at(tile)
			_last_drag_tile = tile
		return

	if _shift_lmb_combat or Input.is_key_pressed(KEY_SHIFT):
		return

	if not _box_selecting and screen_pos.distance_to(_lmb_start_screen) >= BOX_DRAG_THRESHOLD_PX:
		_box_selecting = true
		_mining_tile = Vector2i(-1, -1)
		_pending_mine_tile = Vector2i(-1, -1)
		_pending_mine_hold_s = 0.0
		_hide_deposit_popup()

	if _box_selecting and overlay != null:
		var cur_world: Vector2 = camera.screen_to_world(screen_pos)
		var rect := Rect2(_lmb_start_world, Vector2.ZERO).expand(cur_world)
		overlay.set_selection_box(true, rect)


func _on_lmb_released(screen_pos: Vector2, _shift: bool) -> void:
	_lmb_down = false
	_mining_tile = Vector2i(-1, -1)
	_pending_mine_tile = Vector2i(-1, -1)
	_pending_mine_hold_s = 0.0

	if _drag_building_line:
		var end_tile: Vector2i = camera.screen_to_tile(screen_pos) if camera != null else _hover_tile
		_hover_tile = end_tile
		_rebuild_drag_path_preview(end_tile)
		_commit_drag_build_path()
		return

	if _shift_lmb_combat:
		_shift_lmb_combat = false
		return

	if _box_selecting:
		_box_selecting = false
		if overlay != null:
			overlay.set_selection_box(false)
		if camera != null and world.combat_system != null and world.combat_system.has_method("select_units_in_rect"):
			var end_world: Vector2 = camera.screen_to_world(screen_pos)
			var rect := Rect2(_lmb_start_world, Vector2.ZERO).expand(end_world)
			var picked: Array = world.combat_system.call("select_units_in_rect", rect) as Array
			selected_unit_ids.clear()
			for uid_var: Variant in picked:
				selected_unit_ids.append(int(uid_var))
			if overlay != null:
				overlay.set_selected_units(selected_unit_ids)
			if not selected_unit_ids.is_empty() and audio != null:
				audio.play_sfx("rts_select")
		return

	if not active_building_id.is_empty() or deconstruct_mode:
		return

	# Single-click inspect building (L1/L2 priority unless X-Ray active -> L0 first) or Deposit/Water popup
	if camera != null:
		var tile: Vector2i = camera.screen_to_tile(screen_pos)
		var eid: int = _pick_surface_entity_at_tile(tile)
		if eid != -1:
			_hide_deposit_popup()
			if inspector != null:
				inspector.inspect_entity(eid)
			if overlay != null:
				var ent: Dictionary = world.get_entity(eid)
				overlay.selected_radar_eid = eid if str(ent.get("building_id", "")) == "T5" else -1
			if audio != null:
				audio.play_sfx("ui_click")
		else:
			var tile_explored: bool = (world.fog == null or world.fog.get_state(tile) != FogOfWar.UNEXPLORED)
			var has_dep_or_water: bool = false
			if world.grid.in_bounds(tile) and tile_explored:
				has_dep_or_water = (
					not world.grid.get_deposit(tile).is_empty()
					or world.grid.is_water_tile(tile)
					or world.grid.is_shallow_water_tile(tile)
					or world.grid.is_deep_ocean_tile(tile)
				)
			if has_dep_or_water and not xray_active and _show_deposit_popup_at(tile, screen_pos):
				if inspector != null and inspector.visible:
					inspector.close_inspector()
				if overlay != null:
					overlay.selected_radar_eid = -1
				if audio != null:
					audio.play_sfx("ui_click")
			else:
				var fluid_eid: int = world.grid.get_entity_at(tile, SimWorld.Layer.LAYER_FLUID) if world.grid.in_bounds(tile) else -1
				if fluid_eid != -1:
					_hide_deposit_popup()
					if inspector != null:
						inspector.inspect_entity(fluid_eid)
					if overlay != null:
						overlay.selected_radar_eid = -1
					if audio != null:
						audio.play_sfx("ui_click")
				else:
					_hide_deposit_popup()
					if inspector != null and inspector.visible:
						inspector.close_inspector()
					if overlay != null:
						overlay.selected_radar_eid = -1
					if not selected_unit_ids.is_empty():
						selected_unit_ids.clear()
						if overlay != null:
							overlay.set_selected_units([])
					elif hud != null and world.grid.in_bounds(tile) and world.grid.is_rock_wall_tile(tile):
						if tile_explored:
							hud.show_toast("Vách núi đá · Không thể xây dựng hoặc đi xuyên", UITheme.COL_TEXT_SECONDARY)


func _on_rmb_clicked(screen_pos: Vector2, shift_pressed: bool) -> void:
	if _drag_building_line:
		_cancel_drag_build_line()
		_lmb_down = false
		return

	if not active_building_id.is_empty() or deconstruct_mode or pending_rally_r2_eid != -1:
		_cancel_tools()
		return

	if selected_unit_ids.is_empty() or world.combat_system == null or camera == null:
		return
	if not world.combat_system.has_method("issue_rts_command"):
		return

	var wpos: Vector2 = camera.screen_to_world(screen_pos)
	var target_enemy_uid: int = _find_visible_enemy_near(wpos, 28.0)
	var cmd_type: String = "move"
	if target_enemy_uid != -1:
		cmd_type = "attack_target"
	elif shift_pressed:
		cmd_type = "attack_move"

	world.combat_system.call("issue_rts_command", selected_unit_ids, cmd_type, wpos, target_enemy_uid)
	if overlay != null:
		overlay.add_rts_command_visual(cmd_type, wpos, _get_selected_unit_positions(), target_enemy_uid)
	if audio != null:
		audio.play_sfx("rts_order_attack" if cmd_type != "move" else "rts_order_move")


func _rebuild_drag_path_preview(end_tile: Vector2i) -> void:
	if world == null or active_building_id.is_empty() or _drag_start_tile.x < 0 or _drag_start_tile.y < 0:
		return

	var delta: Vector2i = end_tile - _drag_start_tile
	if not _drag_l_locked_by_f:
		if delta == Vector2i.ZERO:
			_drag_first_axis_chosen = false
		elif not _drag_first_axis_chosen:
			if absi(delta.x) > absi(delta.y):
				_drag_l_horizontal_first = true
				_drag_first_axis_chosen = true
			elif absi(delta.y) > absi(delta.x):
				_drag_l_horizontal_first = false
				_drag_first_axis_chosen = true
			else:
				_drag_l_horizontal_first = ((placement_dir % 2) == 0)
				_drag_first_axis_chosen = true

	var path_tiles: Array[Vector2i] = [_drag_start_tile]
	var cur: Vector2i = _drag_start_tile
	if _drag_l_horizontal_first:
		var sx: int = 1 if end_tile.x > cur.x else (-1 if end_tile.x < cur.x else 0)
		while cur.x != end_tile.x:
			cur.x += sx
			path_tiles.append(cur)
		var sy: int = 1 if end_tile.y > cur.y else (-1 if end_tile.y < cur.y else 0)
		while cur.y != end_tile.y:
			cur.y += sy
			path_tiles.append(cur)
	else:
		var sy2: int = 1 if end_tile.y > cur.y else (-1 if end_tile.y < cur.y else 0)
		while cur.y != end_tile.y:
			cur.y += sy2
			path_tiles.append(cur)
		var sx2: int = 1 if end_tile.x > cur.x else (-1 if end_tile.x < cur.x else 0)
		while cur.x != end_tile.x:
			cur.x += sx2
			path_tiles.append(cur)

	var is_fluid_transport: bool = active_building_id in FLUID_TRANSPORTS
	var target_layer: int = SimWorld.Layer.LAYER_FLUID if is_fluid_transport else SimWorld.Layer.LAYER_GROUND
	var matching_transports: Array[String] = FLUID_TRANSPORTS
	if not is_fluid_transport:
		matching_transports = GROUND_TRANSPORTS

	var pending_by_tile: Dictionary = {}
	for q_plan: Dictionary in world.get_build_queue_snapshot():
		if str(q_plan.get("action", "")) == "build" and int(q_plan.get("layer", -1)) == target_layer:
			var q_org: Vector2i = q_plan.get("origin", Vector2i.ZERO) as Vector2i
			pending_by_tile[q_org] = q_plan

	var budget: Dictionary = world.get_core_inventory()
	var total_cost: Dictionary = {}
	var plans: Array[Dictionary] = []

	for i: int in range(path_tiles.size()):
		var tile: Vector2i = path_tiles[i]
		var seg_dir: int = posmod(placement_dir, 4)
		if path_tiles.size() > 1:
			if i < path_tiles.size() - 1:
				seg_dir = SimPorts.vec_to_dir(path_tiles[i + 1] - tile)
			else:
				seg_dir = SimPorts.vec_to_dir(tile - path_tiles[i - 1])

		# If starting click or drag on an existing or queued transport of the same type
		# with a different direction (90° turn or 180° reverse), rotate it in-place
		# instead of trying to place a V4 Junction or failing TILE_OCCUPIED.
		var is_start_corner: bool = (i == 0 and (active_building_id in GROUND_TRANSPORTS or active_building_id in FLUID_TRANSPORTS))
		var corner_eid: int = -1
		var corner_pid: int = -1

		# Check for existing or queued transport on the same target layer -> Auto-Corner (at i==0) or Guarded Auto-V4
		var perp_found: bool = false
		var replace_eid: int = -1
		var replace_pid: int = -1
		if world.grid.in_bounds(tile):
			var existing_eid: int = world.grid.get_entity_at(tile, target_layer)
			if existing_eid != -1:
				var ent: Dictionary = world.get_entity(existing_eid)
				var e_bid: String = str(ent.get("building_id", ""))
				var e_dir: int = posmod(int(ent.get("dir", 0)), 4)
				if is_start_corner and e_bid == active_building_id and e_dir != seg_dir:
					corner_eid = existing_eid
				elif e_bid in matching_transports and (e_dir % 2) != (seg_dir % 2):
					perp_found = true
					replace_eid = existing_eid
			elif pending_by_tile.has(tile):
				var p_plan: Dictionary = pending_by_tile[tile] as Dictionary
				var p_bid: String = str(p_plan.get("building_id", ""))
				var p_dir: int = posmod(int(p_plan.get("dir", 0)), 4)
				if is_start_corner and p_bid == active_building_id and p_dir != seg_dir:
					corner_pid = int(p_plan.get("plan_id", -1))
				elif p_bid in matching_transports and (p_dir % 2) != (seg_dir % 2):
					perp_found = true
					replace_pid = int(p_plan.get("plan_id", -1))

		if corner_eid != -1 or corner_pid > 0:
			plans.append({
				"building_id": active_building_id,
				"origin": tile,
				"tile": tile,
				"dir": seg_dir,
				"layer": target_layer,
				"valid": true,
				"reason": "",
				"is_auto_junction": false,
				"is_auto_corner": true,
				"rotate_eid": corner_eid,
				"rotate_plan_id": corner_pid,
				"replace_eid": -1,
				"replace_plan_id": -1,
			})
			continue

		var v4_unlocked: bool = world.sandbox_mode or _is_building_unlocked("V4")
		if perp_found and v4_unlocked:
			var v4_check: Dictionary = world.can_place_building("V4", tile, seg_dir, target_layer)
			var v4_reason: String = str(v4_check.get("reason", ""))
			var v4_place_ok: bool = bool(v4_check.get("ok", false)) or (v4_reason in ["TILE_OCCUPIED", "BLUEPRINT_OCCUPIED"] and world.grid.in_bounds(tile) and not world.grid.is_water_tile(tile) and not world.grid.is_lava_tile(tile))
			var v4_cost: Dictionary = _get_building_cost("V4")
			var v4_affordable: bool = world.sandbox_mode or _can_afford_from_budget(v4_cost, budget)

			if v4_place_ok and v4_affordable:
				if not world.sandbox_mode:
					_deduct_from_budget(v4_cost, budget)
				_add_to_cost(v4_cost, total_cost)
				plans.append({
					"building_id": "V4",
					"origin": tile,
					"tile": tile,
					"dir": seg_dir,
					"layer": target_layer,
					"valid": true,
					"reason": "",
					"is_auto_junction": true,
					"replace_eid": replace_eid,
					"replace_plan_id": replace_pid,
				})
				continue
			elif not v4_affordable:
				plans.append({
					"building_id": active_building_id,
					"origin": tile,
					"tile": tile,
					"dir": seg_dir,
					"layer": target_layer,
					"valid": false,
					"reason": "INSUFFICIENT_RESOURCES",
					"is_auto_junction": false,
					"replace_eid": -1,
					"replace_plan_id": -1,
				})
				continue

		var check: Dictionary = world.can_place_building(active_building_id, tile, seg_dir, target_layer)
		var is_ok: bool = bool(check.get("ok", false))
		var reason: String = str(check.get("reason", ""))
		if is_ok:
			var b_cost: Dictionary = _get_building_cost(active_building_id)
			if not world.sandbox_mode and not _can_afford_from_budget(b_cost, budget):
				is_ok = false
				reason = "INSUFFICIENT_RESOURCES"
			else:
				if not world.sandbox_mode:
					_deduct_from_budget(b_cost, budget)
				_add_to_cost(b_cost, total_cost)

		plans.append({
			"building_id": active_building_id,
			"origin": tile,
			"tile": tile,
			"dir": seg_dir,
			"layer": target_layer,
			"valid": is_ok,
			"reason": reason,
			"is_auto_junction": false,
			"replace_eid": -1,
			"replace_plan_id": -1,
		})

	_drag_preview_plans = plans
	if overlay != null and overlay.has_method("set_drag_build_path"):
		overlay.call("set_drag_build_path", plans, total_cost)


func _commit_drag_build_path() -> void:
	var placed_any: bool = false
	var last_valid_dir: int = placement_dir
	var first_invalid_reason: String = ""

	for plan: Dictionary in _drag_preview_plans:
		if not bool(plan.get("valid", false)):
			if first_invalid_reason.is_empty():
				first_invalid_reason = str(plan.get("reason", ""))
			continue

		var bid: String = str(plan.get("building_id", ""))
		var origin: Vector2i = plan.get("origin", Vector2i.ZERO) as Vector2i
		var seg_dir: int = posmod(int(plan.get("dir", 0)), 4)
		var target_layer: int = int(plan.get("layer", SimWorld.Layer.LAYER_GROUND))
		var is_auto_c: bool = bool(plan.get("is_auto_corner", false))
		if is_auto_c:
			var rot_pid: int = int(plan.get("rotate_plan_id", -1))
			var rot_eid: int = int(plan.get("rotate_eid", -1))
			if rot_pid > 0 and world.update_queued_build_dir(rot_pid, seg_dir):
				placed_any = true
				last_valid_dir = seg_dir
			elif rot_eid != -1 and world.entities.has(rot_eid):
				(world.entities[rot_eid] as Dictionary)["dir"] = seg_dir
				if world.belts != null and world.belts.slots.has(rot_eid):
					(world.belts.slots[rot_eid] as Dictionary)["dir"] = seg_dir
				if world.fluids != null and world.fluids.pipes.has(rot_eid):
					(world.fluids.pipes[rot_eid] as Dictionary)["flow_dir"] = seg_dir
				placed_any = true
				last_valid_dir = seg_dir
			continue

		var is_auto_j: bool = bool(plan.get("is_auto_junction", false))

		if is_auto_j:
			var rep_pid: int = int(plan.get("replace_plan_id", -1))
			var rep_eid: int = int(plan.get("replace_eid", -1))
			if rep_pid > 0:
				world.cancel_build_plan(rep_pid)
			elif rep_eid != -1:
				world.execute_deconstruct_plan(origin, target_layer)

		var layer_override: int = target_layer if (bid == "V4" or target_layer == SimWorld.Layer.LAYER_FLUID) else -1
		var pid: int = world.queue_build(bid, origin, seg_dir, layer_override)
		if pid > 0:
			placed_any = true
			last_valid_dir = seg_dir

	if placed_any:
		placement_dir = last_valid_dir
		if audio != null:
			audio.play_sfx("build_place", Vector2(_drag_start_tile) * TILE_SIZE)
	elif _drag_preview_plans.size() == 1 and not first_invalid_reason.is_empty():
		if audio != null:
			audio.play_sfx("ui_error")
		if hud != null:
			hud.show_toast(_translate_place_error(first_invalid_reason), GameHUD.COL_ERR_TEXT)

	_cancel_drag_build_line()


func _cancel_drag_build_line() -> void:
	_drag_building_line = false
	_drag_start_tile = Vector2i(-1, -1)
	_drag_l_locked_by_f = false
	_drag_first_axis_chosen = false
	_drag_preview_plans.clear()
	if overlay != null and overlay.has_method("clear_drag_build_path"):
		overlay.call("clear_drag_build_path")


func _is_building_unlocked(bid: String) -> bool:
	if world == null:
		return false
	if world.sandbox_mode:
		return true
	if world.has_method("is_building_unlocked"):
		return bool(world.call("is_building_unlocked", bid))
	var def: Dictionary = world.buildings_by_id.get(bid, {}) as Dictionary
	if def.is_empty():
		return false
	var tech_req: String = str(def.get("tech_node_id", def.get("tech_node", "")))
	return tech_req.is_empty() or world.unlocked_techs.has(tech_req)


func _get_building_cost(bid: String) -> Dictionary:
	if world == null or not world.buildings_by_id.has(bid):
		return {}
	var def: Dictionary = world.buildings_by_id[bid] as Dictionary
	var raw_cost: Variant = def.get("cost", def.get("build_cost", {}))
	if raw_cost is Dictionary:
		return (raw_cost as Dictionary).duplicate()
	var out: Dictionary = {}
	if raw_cost is Array:
		for item_var: Variant in raw_cost as Array:
			if item_var is Dictionary:
				var item: Dictionary = item_var as Dictionary
				var rid: String = str(item.get("resource_id", item.get("id", "")))
				var amt: int = int(item.get("amount", 0))
				if not rid.is_empty() and amt > 0:
					out[rid] = int(out.get(rid, 0)) + amt
	return out


func _can_afford_from_budget(cost: Dictionary, budget: Dictionary) -> bool:
	for res_id_var: Variant in cost.keys():
		var res_id: String = str(res_id_var)
		if int(budget.get(res_id, 0)) < int(cost[res_id_var]):
			return false
	return true


func _deduct_from_budget(cost: Dictionary, budget: Dictionary) -> void:
	for res_id_var: Variant in cost.keys():
		var res_id: String = str(res_id_var)
		budget[res_id] = maxi(0, int(budget.get(res_id, 0)) - int(cost[res_id_var]))


func _add_to_cost(cost: Dictionary, total_cost: Dictionary) -> void:
	for res_id_var: Variant in cost.keys():
		var res_id: String = str(res_id_var)
		total_cost[res_id] = int(total_cost.get(res_id, 0)) + int(cost[res_id_var])


func _try_place_at(tile: Vector2i) -> void:
	if active_building_id == "gravel_road":
		if world.has_method("place_gravel_road"):
			var ok_g: bool = bool(world.call("place_gravel_road", tile))
			if ok_g:
				if audio != null:
					audio.play_sfx("build_place", Vector2(tile) * TILE_SIZE)
			else:
				if audio != null:
					audio.play_sfx("ui_error")
				if hud != null:
					if world.grid.in_bounds(tile) and world.grid.is_rock_wall_tile(tile):
						hud.show_toast(_translate_place_error("INVALID_TERRAIN_ROCK"), GameHUD.COL_ERR_TEXT)
					else:
						hud.show_toast("Không thể rải sỏi (Cần 1 Sỏi trong Core & ô đất trống)", GameHUD.COL_ERR_TEXT)
		return

	var layer_override: int = _resolve_active_layer_override()
	var check: Dictionary = world.can_place_building(active_building_id, tile, placement_dir, layer_override)
	if not bool(check.get("ok", false)):
		if audio != null:
			audio.play_sfx("ui_error")
		if hud != null:
			hud.show_toast(_translate_place_error(str(check.get("reason", ""))), GameHUD.COL_ERR_TEXT)
		return

	var pid: int = world.queue_build(active_building_id, tile, placement_dir, layer_override)
	if pid > 0:
		if audio != null:
			audio.play_sfx("build_place", Vector2(tile) * TILE_SIZE)
		if world.drone != null and not world.drone.is_in_build_range(tile):
			var now_ms: int = Time.get_ticks_msec()
			if now_ms - _last_range_toast_ms >= 4000:
				_last_range_toast_ms = now_ms
				if hud != null:
					hud.show_toast("Đã xếp hàng xây — bay Drone lại gần (≤ 10 ô) để thi công", UITheme.COL_WARN)


func _try_deconstruct_at(tile: Vector2i) -> void:
	var order: Array[int] = [SimWorld.Layer.LAYER_GROUND, SimWorld.Layer.LAYER_FLUID, SimWorld.Layer.LAYER_AIR]
	if xray_active:
		order = [SimWorld.Layer.LAYER_FLUID, SimWorld.Layer.LAYER_GROUND, SimWorld.Layer.LAYER_AIR]
	for lyr: int in order:
		if world.queue_deconstruct(tile, lyr):
			if audio != null:
				audio.play_sfx("deconstruct_start", Vector2(tile) * TILE_SIZE)
			return


func _pick_surface_entity_at_tile(tile: Vector2i) -> int:
	if not world.grid.in_bounds(tile):
		return -1
	var order: Array[int] = [SimWorld.Layer.LAYER_GROUND, SimWorld.Layer.LAYER_AIR]
	if xray_active:
		order = [SimWorld.Layer.LAYER_FLUID, SimWorld.Layer.LAYER_GROUND, SimWorld.Layer.LAYER_AIR]
	for lyr: int in order:
		var eid: int = world.grid.get_entity_at(tile, lyr)
		if eid != -1:
			return eid
	return -1


func _get_ui_scale() -> float:
	if deposit_popup != null and deposit_popup.get_parent() is Control:
		var p: Control = deposit_popup.get_parent() as Control
		if p.scale.x > 0.1:
			return p.scale.x
	return 1.0


func _show_deposit_popup_at(tile: Vector2i, screen_pos: Vector2) -> bool:
	if deposit_popup == null or not deposit_popup.has_method("show_for_tile"):
		return false
	var vp: Viewport = get_viewport()
	var vp_size: Vector2 = vp.get_visible_rect().size if vp != null else Vector2(1280.0, 720.0)
	var s: float = _get_ui_scale()
	var logical_vp: Vector2 = vp_size / s
	var avoid_rects: Array[Rect2] = []
	if hud != null and hud.has_method("get_top_bar_bottom"):
		var top_b: float = float(hud.call("get_top_bar_bottom"))
		if top_b > 0.0:
			avoid_rects.append(Rect2(0.0, 0.0, logical_vp.x, top_b + 4.0))
	if build_bar != null and build_bar.visible:
		avoid_rects.append(Rect2(build_bar.position, build_bar.size))
	if minimap != null and minimap.visible:
		var mm_w: float = 0.0
		if minimap.has_method("get_reserved_width"):
			mm_w = float(minimap.call("get_reserved_width"))
		var mm_b: float = 0.0
		if minimap.has_method("get_reserved_bottom"):
			mm_b = float(minimap.call("get_reserved_bottom"))
		if mm_w > 0.0 and mm_b > 0.0:
			avoid_rects.append(Rect2(logical_vp.x - mm_w, 0.0, mm_w, mm_b + 4.0))
	return bool(deposit_popup.call("show_for_tile", tile, screen_pos / s, logical_vp, avoid_rects))


func _hide_deposit_popup() -> void:
	if deposit_popup != null and deposit_popup.has_method("hide_popup"):
		deposit_popup.call("hide_popup")


func _pick_entity_at_tile(tile: Vector2i) -> int:
	if not world.grid.in_bounds(tile):
		return -1
	var order: Array[int] = [SimWorld.Layer.LAYER_GROUND, SimWorld.Layer.LAYER_AIR, SimWorld.Layer.LAYER_FLUID]
	if xray_active:
		order = [SimWorld.Layer.LAYER_FLUID, SimWorld.Layer.LAYER_GROUND, SimWorld.Layer.LAYER_AIR]
	for lyr: int in order:
		var eid: int = world.grid.get_entity_at(tile, lyr)
		if eid != -1:
			return eid
	return -1


func _find_visible_enemy_near(wpos: Vector2, radius_px: float) -> int:
	if world.combat_system == null or not world.combat_system.has_method("get_enemies_snapshot"):
		return -1
	var enemies: Array = world.combat_system.call("get_enemies_snapshot") as Array
	var best_uid: int = -1
	var best_d2: float = radius_px * radius_px
	for e_var: Variant in enemies:
		var e: Dictionary = e_var as Dictionary
		var epos: Vector2 = e.get("position", Vector2.ZERO) as Vector2
		var etile := Vector2i(int(floor(epos.x / TILE_SIZE)), int(floor(epos.y / TILE_SIZE)))
		if world.fog != null and world.fog.get_state(etile) != FogOfWar.VISIBLE:
			continue
		var d2: float = wpos.distance_squared_to(epos)
		if d2 <= best_d2:
			best_d2 = d2
			best_uid = int(e.get("uid", -1))
	return best_uid


func _get_selected_unit_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	if world.combat_system == null or not world.combat_system.has_method("get_units_snapshot"):
		return out
	var unit_set: Dictionary = {}
	for uid: int in selected_unit_ids:
		unit_set[uid] = true
	for u_var: Variant in (world.combat_system.call("get_units_snapshot") as Array):
		var u: Dictionary = u_var as Dictionary
		if unit_set.has(int(u.get("unit_id", -1))):
			out.append(u.get("position", Vector2.ZERO) as Vector2)
	return out


func _cancel_tools() -> void:
	if _drag_building_line:
		_cancel_drag_build_line()
	active_building_id = ""
	deconstruct_mode = false
	pending_rally_r2_eid = -1
	_hide_deposit_popup()
	if renderer != null:
		renderer.set_selected_building_id("")
	if build_bar != null:
		build_bar.set_selected_building("")
		build_bar.set_deconstruct_active(false)
	if overlay != null:
		overlay.deconstruct_mode_active = false
		overlay.clear_placement_preview()


func _resolve_active_layer_override() -> int:
	if xray_active and active_building_id in ["V4", "V5", "V6"]:
		return SimWorld.Layer.LAYER_FLUID
	return -1


func _sync_overlay_preview() -> void:
	if overlay == null:
		return
	if _drag_building_line:
		return
	if not active_building_id.is_empty() and _hover_tile.x >= 0 and _hover_tile.y >= 0:
		overlay.set_placement_preview(active_building_id, _hover_tile, placement_dir, placement_flipped, _resolve_active_layer_override())
	else:
		overlay.clear_placement_preview()


func _read_move_vector() -> Vector2:
	var v := Vector2.ZERO
	if InputMap.has_action("move_left") and Input.is_action_pressed("move_left"):
		v.x -= 1.0
	elif Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		v.x -= 1.0

	if InputMap.has_action("move_right") and Input.is_action_pressed("move_right"):
		v.x += 1.0
	elif Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		v.x += 1.0

	if InputMap.has_action("move_up") and Input.is_action_pressed("move_up"):
		v.y -= 1.0
	elif Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		v.y -= 1.0

	if InputMap.has_action("move_down") and Input.is_action_pressed("move_down"):
		v.y += 1.0
	elif Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		v.y += 1.0
	return v.normalized() if v.length_squared() > 1.0 else v


func _translate_place_error(reason: String) -> String:
	match reason:
		"TECH_LOCKED": return "Công trình chưa mở khóa trên Cây Công nghệ [T]"
		"INSUFFICIENT_RESOURCES": return "Không đủ tài nguyên trong C1 Core"
		"TILE_OCCUPIED": return "Vị trí bị vướng công trình khác"
		"BLUEPRINT_OCCUPIED": return "Vị trí đang có bản thiết kế chờ xây"
		"REQUIRES_WATER": return "Phải đặt trên mặt Nước / Biển"
		"REQUIRES_WATER_EDGE": return "Phải đặt sát mép Biển / Nước nông ven bờ"
		"REQUIRES_LAVA_EDGE": return "Phải đặt sát hồ Dung nham"
		"REQUIRES_DEPOSIT":
			if world != null and world.grid != null and world.grid.in_bounds(_hover_tile):
				var dep_id: String = world.grid.get_deposit(_hover_tile)
				if not dep_id.is_empty():
					var dep_name: String = str((world.resources_by_id.get(dep_id, {}) as Dictionary).get("name_vi", dep_id))
					return "Mỏ %s không phù hợp với công trình này" % dep_name
			return "Phải đặt trực tiếp lên mỏ tài nguyên phù hợp (ô này không có mỏ)"
		"INVALID_TERRAIN_DEEP_OCEAN": return "Không thể xây công trình này ngoài Đại dương sâu"
		"INVALID_TERRAIN_WATER", "INVALID_TERRAIN_LAVA": return "Không thể xây trên mặt Nước / Dung nham"
		"INVALID_TERRAIN_ROCK": return "Không thể xây trên vách núi đá"
		_: return "Không thể đặt tại vị trí này (%s)" % reason
