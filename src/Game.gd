class_name Game
extends Control

## Top-level orchestrator. Owns the level, the program model and the VM, lays
## out every panel, and drives execution by feeding VM StepActions to the
## RoomView animation while keeping the program highlight and status in sync.
##
## Logic lives here; presentation lives in the panels. The VM never touches a
## node and the panels never execute instructions.

# The initial viewport determines the room's grid layout. UI panels may resize
# freely; room width and child coordinates stay stable so the grid-based puzzle
# and character visuals do not shift during window resizes.
const PANEL_GAP := 8.0
const ROOM_WIDTH_RATIO := 0.64
const PALETTE_WIDTH_RATIO := 0.09
const CONTROL_HEIGHT_RATIO := 0.10
const BRIEFING_HEIGHT_RATIO := 0.25
const MIN_ROOM_WIDTH := 720.0
const MIN_PALETTE_WIDTH := 180.0
const MIN_EDITOR_WIDTH := 330.0
const MIN_CONTROL_HEIGHT := 112.0
const MIN_BRIEFING_HEIGHT := 220.0
const MIN_PROGRAM_HEIGHT := 260.0
const MAX_PROGRAM_PAGES := 3
## Instructions the run loop may execute back-to-back before yielding a frame.
const MAX_SYNCHRONOUS_STEPS := 200
const MENU_SCENE := "res://hcm_main.tscn"
const DEFAULT_SAVE_PATH := "user://instruction_pages.json"
const RESIZE_EDGE_THICKNESS := 10.0
const RESIZE_NONE := 0
const RESIZE_PALETTE_SPLIT := 1
const RESIZE_EDITOR_SPLIT := 2
const RESIZE_ROOM_SPLIT := 3
## Share of an upright phone's height given to the stage.
const HCMSettingsScript := preload("res://src/ui/HCMSettings.gd")
const SettingsOverlayScript := preload("res://src/ui/SettingsOverlay.gd")

var _level: Level
var _levels: Array[Level] = []
var _level_index: int = 0
var _program: Program
var _program_pages: Array[Program] = []
var _active_page: int = 0
var _saved_levels: Dictionary = {}
var _save_path: String = DEFAULT_SAVE_PATH
var _settings_path: String = HCMSettingsScript.SETTINGS_PATH
var _vm: VM = null

var _room: StageView
var _palette: InstructionPalette
var _briefing: BriefingNote
var _program_list: ProgramListView
var _control_bar: ControlBar
var _settings: RefCounted
var _settings_layer: CanvasLayer
var _settings_overlay: Control
var _room_visual_size: Vector2 = Vector2.ZERO
var _palette_sidebar_ratio: float = 0.0
var _editor_question_ratio: float = BRIEFING_HEIGHT_RATIO
var _resize_kind: int = RESIZE_NONE
var _resize_cursor_active: bool = false

var _running: bool = false
var _run_loop_active: bool = false
var _busy: bool = false
var _halted: bool = false
var _step_buffered: bool = false
var _manual_step_loop_active: bool = false
var _delay: float = 0.4
var _last_pointer_position: Vector2 = Vector2.ZERO
## A phone shows the panels on one tall page that a finger scrolls.
var _page := PhonePageScroll.new()

# --- Mode hooks ---------------------------------------------------------------
# A game mode (e.g. SnakeGame) subclasses Game and overrides only these. Every
# other part of the orchestrator — layout, drag-drop, pages, settings — is shared.

## The stage panel for this mode.
func _create_stage() -> StageView:
	return RoomView.new()

func _create_program_list() -> ProgramListView:
	return ProgramListView.new()

## Called when an instruction's visible animation or timer has finished.
func _after_animation(_action: StepAction) -> void:
	pass

## The ordered level list for this mode.
func _load_levels() -> Array[Level]:
	return LevelLibrary.all_levels()

## The machine that runs the current program against the current level.
func _create_vm() -> VM:
	return VM.new(_level, _program)

## Settings key remembering which level was open last.
func _level_index_setting_key() -> String:
	return HCMSettingsScript.CURRENT_LEVEL_INDEX

## Where this mode's instruction pages are saved.
func _default_save_path() -> String:
	return DEFAULT_SAVE_PATH

## Pause after `action` before the next instruction runs, in seconds.
func _delay_after(_action: StepAction) -> float:
	return _delay

## Whether the stage needs a finger at `point` for itself right now, so that
## moving it there must not scroll the phone's page.
func _stage_wants_finger(_point: Vector2) -> bool:
	return false

## Touch controls shown under the stage on a phone, or null for none.
func _stage_pad() -> Control:
	return null

## Height those touch controls would like, with the empty space around them.
func _stage_pad_height() -> float:
	return 0.0

## The tallest a phone's stage of this width needs to be when it has a pad.
func _full_stage_height(_width: float) -> float:
	return INF

## Status line shown after a reset.
func _idle_status() -> String:
	return "Drag a move into the list. Press RUN to watch it!"

## Let a mode react to a key press that the shared shortcuts did not consume.
## Return true when handled.
func _handle_mode_key(_key: InputEventKey) -> bool:
	return false

func _ready() -> void:
	_save_path = _default_save_path() if _save_path == DEFAULT_SAVE_PATH else _save_path
	_last_pointer_position = get_viewport().get_mouse_position()
	WindowFitter.fit_once(get_window())
	PhoneLayout.refresh(get_window())
	get_window().size_changed.connect(_on_window_resized)
	_page.scrolled.connect(func() -> void: _layout_phone_panels(get_viewport_rect().size))
	set_process(true)
	VisualTheme.set_viewport_size(get_viewport_rect().size)
	theme = VisualTheme.make_ui_theme()
	_settings = HCMSettingsScript.new()
	_settings.settings_path = _settings_path
	_settings.load_from_disk()
	VisualTheme.user_ui_scale = _settings.get_number(HCMSettingsScript.UI_SCALE)
	# Set before any instruction blocks are built so the first palette / program
	# render already honours the saved accessibility font size.
	InstructionBlock.font_scale = _settings.get_number(HCMSettingsScript.INSTRUCTION_FONT_SCALE, 1.0)
	_levels = _load_levels()
	_level_index = clampi(
		_settings.get_int(_level_index_setting_key()),
		0,
		maxi(0, _levels.size() - 1)
	)
	_level = _levels[_level_index]
	_load_saved_levels()
	_load_level_pages()
	_build_background()
	_build_panels()
	_prepare_column_sizes()
	_layout_panels(get_viewport_rect().size)
	_wire_signals()
	_delay = _control_bar.initial_delay()
	_start_fresh()
	_apply_ui_scale(false)
	_apply_settings()

## Starting column sizes for the large-screen layout, honouring saved splits.
func _prepare_column_sizes() -> void:
	_room_visual_size = _compute_initial_room_size(get_viewport_rect().size)
	var saved_room_width: float = _settings.get_number(HCMSettingsScript.ROOM_WIDTH)
	if saved_room_width > 0.0:
		_room_visual_size.x = saved_room_width
	_room.set_virtual_size(_room_visual_size)
	_palette_sidebar_ratio = _compute_initial_palette_sidebar_ratio(get_viewport_rect().size, _room_visual_size.x)
	var saved_palette_ratio: float = _settings.get_number(HCMSettingsScript.PALETTE_SIDEBAR_RATIO)
	if saved_palette_ratio > 0.0:
		_palette_sidebar_ratio = saved_palette_ratio
	var saved_editor_ratio: float = _settings.get_number(HCMSettingsScript.EDITOR_QUESTION_RATIO)
	if saved_editor_ratio > 0.0:
		_editor_question_ratio = saved_editor_ratio

## Rebuild the panels when a phone is turned, or a window is dragged between
## phone and large-screen proportions. Ordinary resizes only move the panels.
func _on_window_resized() -> void:
	if not PhoneLayout.refresh(get_window()):
		return
	_page.stop()
	VisualTheme.set_viewport_size(get_viewport_rect().size)
	if not PhoneLayout.active:
		_prepare_column_sizes()
	_apply_ui_scale()
	_reset_run()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and _room != null:
		if VisualTheme.set_viewport_size(get_viewport_rect().size):
			_apply_ui_scale(false)
		_layout_panels(get_viewport_rect().size)

func _process(delta: float) -> void:
	if PhoneLayout.active:
		_page.process(delta, get_viewport().gui_is_dragging(), get_viewport_rect().size.y)
	if InstructionBlock.has_active_click_pickup():
		InstructionBlock.update_click_pickup(get_viewport().get_mouse_position(), self)
	elif get_viewport().gui_is_dragging():
		InstructionBlock.update_native_drag_cursor(get_viewport().get_mouse_position(), self)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_last_pointer_position = (event as InputEventMouseMotion).position
		PhoneLayout.finger = _last_pointer_position
	elif event is InputEventMouseButton:
		_last_pointer_position = (event as InputEventMouseButton).position
		PhoneLayout.finger = _last_pointer_position
	if _settings_overlay != null and _settings_overlay.visible:
		if event is InputEventKey:
			var overlay_key := event as InputEventKey
			if overlay_key.pressed and not overlay_key.echo and _matches_key(overlay_key, [KEY_ESCAPE]):
				_close_settings()
				accept_event()
		return
	if event is InputEventMouseButton:
		var click := event as InputEventMouseButton
		if click.button_index == MOUSE_BUTTON_LEFT and click.pressed and InstructionBlock.finish_click_pickup(click.position, self):
			accept_event()
			return
	elif event is InputEventMouseMotion and InstructionBlock.has_active_click_pickup():
		var motion := event as InputEventMouseMotion
		InstructionBlock.update_click_pickup(motion.position, self)
		accept_event()
		return
	if PhoneLayout.active:
		if not get_viewport().gui_is_dragging() and _page.handle(event, self, [_palette, _program_list] as Array[Control], _finger_is_needed_at):
			accept_event()
			return
	elif _handle_resize_input(event):
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed or key.echo:
			return
		if _handle_mode_key(key):
			accept_event()
		elif _is_toggle_instruction_pickup_key(key):
			if InstructionBlock.toggle_keyboard_pickup(_last_pointer_position, self):
				accept_event()
		elif _is_scale_up_key(key):
			if VisualTheme.adjust_user_ui_scale(1):
				_apply_ui_scale()
				_save_ui_scale_setting()
			accept_event()
		elif _is_scale_down_key(key):
			if VisualTheme.adjust_user_ui_scale(-1):
				_apply_ui_scale()
				_save_ui_scale_setting()
			accept_event()
		elif _is_show_hint_key(key):
			_briefing.show_hint()
			accept_event()
		elif _is_delete_hovered_instruction_key(key):
			if _program_list.delete_hovered_instruction():
				accept_event()

# --- Construction -------------------------------------------------------------

func _build_background() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color.html(VisualTheme.ROOM_FLOOR_DARK)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

func _build_panels() -> void:
	_room = _create_stage()
	add_child(_room)

	_control_bar = ControlBar.new()
	add_child(_control_bar)

	_palette = InstructionPalette.new()
	add_child(_palette)

	_briefing = BriefingNote.new()
	_control_bar.set_briefing(_briefing)

	_program_list = _create_program_list()
	add_child(_program_list)

	_settings_layer = CanvasLayer.new()
	_settings_layer.layer = 100
	add_child(_settings_layer)

	_settings_overlay = SettingsOverlayScript.new()
	_settings_overlay.setup(_settings.values)
	_settings_layer.add_child(_settings_overlay)

func _compute_initial_room_size(viewport_size: Vector2) -> Vector2:
	var gap := _panel_gap()
	var available_width := viewport_size.x - gap * 4.0
	var palette_width := maxf(_min_palette_width(), viewport_size.x * PALETTE_WIDTH_RATIO)
	var editor_width := maxf(_min_editor_width(), viewport_size.x - viewport_size.x * ROOM_WIDTH_RATIO - palette_width - gap * 4.0)
	var room_width := available_width - palette_width - editor_width
	if room_width < _min_room_width():
		room_width = _min_room_width()
		editor_width = maxf(_min_editor_width(), available_width - room_width - palette_width)

	var control_height := maxf(_min_control_height(), viewport_size.y * CONTROL_HEIGHT_RATIO)
	var room_height := viewport_size.y - control_height - gap * 3.0
	return Vector2(room_width, room_height)

func _compute_initial_palette_sidebar_ratio(viewport_size: Vector2, room_width: float) -> float:
	var gap := _panel_gap()
	var right_width := maxf(1.0, viewport_size.x - room_width - gap * 4.0)
	var palette_width := minf(right_width, maxf(_min_palette_width(), viewport_size.x * PALETTE_WIDTH_RATIO))
	return clampf(palette_width / right_width, 0.0, 1.0)

## Size every panel from the current window while preserving room coordinates.
func _layout_panels(viewport_size: Vector2) -> void:
	if PhoneLayout.active:
		_layout_phone_panels(viewport_size)
		return
	var gap := _panel_gap()
	if _room_visual_size == Vector2.ZERO:
		_room_visual_size = _compute_initial_room_size(viewport_size)
	if _palette_sidebar_ratio <= 0.0:
		_palette_sidebar_ratio = _compute_initial_palette_sidebar_ratio(viewport_size, _room_visual_size.x)

	var content_width := maxf(1.0, viewport_size.x - gap * 4.0)
	var control_height := clampf(
		maxf(_min_control_height(), viewport_size.y * CONTROL_HEIGHT_RATIO * VisualTheme.effective_ui_scale()),
		minf(viewport_size.y * 0.18, viewport_size.y - gap * 3.0),
		maxf(gap, viewport_size.y * 0.34)
	)
	var top_height := maxf(1.0, viewport_size.y - control_height - gap * 3.0)
	var widths := _adaptive_column_widths(content_width)
	var room_width: float = widths[0]
	var palette_width: float = widths[1]
	var editor_width: float = widths[2]


	_room.position = Vector2(gap, gap)
	_room.size = Vector2(room_width, top_height)
	var actual_room_width := minf(_room.size.x, maxf(1.0, viewport_size.x - gap * 4.0))
	_room.size = Vector2(actual_room_width, top_height)

	_control_bar.position = Vector2(gap, gap * 2.0 + top_height)
	_control_bar.size = Vector2(maxf(1.0, viewport_size.x - gap * 2.0), control_height)

	_palette.position = Vector2(actual_room_width + gap * 2.0, gap)
	_palette.size = Vector2(palette_width, top_height)
	var max_palette_width := maxf(1.0, viewport_size.x - _palette.position.x - gap * 2.0)
	var actual_palette_width := minf(_palette.size.x, max_palette_width)
	_palette.size = Vector2(actual_palette_width, top_height)

	var editor_x := actual_room_width + actual_palette_width + gap * 3.0
	editor_width = maxf(1.0, viewport_size.x - editor_x - gap)
	_program_list.position = Vector2(editor_x, gap)
	_program_list.size = Vector2(editor_width, top_height)

## Phone arrangement: see PhonePanels for where everything goes.
func _layout_phone_panels(viewport_size: Vector2) -> void:
	var pad := _stage_pad()
	var panels := PhonePanels.arrange(
		viewport_size,
		_control_bar.get_combined_minimum_size().y,
		_control_bar.open_problem_height(),
		_palette.get_combined_minimum_size().x,
		_stage_pad_height(),
		_full_stage_height(viewport_size.x - PhonePanels.GAP * 2.0)
	)
	_page.set_extent(panels.content_height, viewport_size.y)
	_place(_room, panels.stage)
	_place(_control_bar, panels.controls)
	if pad != null:
		_place(pad, panels.pad)
	_place(_palette, panels.palette)
	_place(_program_list, panels.program)

## Spots where moving a finger does something other than scroll the page.
func _finger_is_needed_at(point: Vector2) -> bool:
	if _room.get_global_rect().has_point(point):
		return _stage_wants_finger(point)
	return _program_list.get_global_rect().has_point(point) and PhonePageScroll.draggable_at(point, _program_list)

func _place(panel: Control, rect: Rect2) -> void:
	panel.position = rect.position - Vector2(0.0, roundf(_page.offset))
	panel.size = rect.size

func _adaptive_column_widths(content_width: float) -> Array[float]:
	var ui_scale := VisualTheme.effective_ui_scale()
	var base_room_width := _room_visual_size.x if _room_visual_size != Vector2.ZERO else content_width * ROOM_WIDTH_RATIO
	var room_min := minf(base_room_width, maxf(320.0, content_width * 0.24))
	var base_right_width := maxf(1.0, content_width - base_room_width)
	var right_width := clampf(base_right_width * ui_scale, 1.0, content_width - room_min)
	var room_width := content_width - right_width
	var ratio_bounds := _palette_sidebar_ratio_bounds(right_width)
	var palette_ratio := clampf(_palette_sidebar_ratio, ratio_bounds.x, ratio_bounds.y)
	var palette_width := right_width * palette_ratio
	var editor_width := right_width - palette_width
	return [room_width, palette_width, editor_width]

func _palette_sidebar_ratio_bounds(right_width: float) -> Vector2:
	if right_width <= 1.0:
		return Vector2(0.12, 0.88)
	var min_ratio := clampf(_min_palette_width() / right_width, 0.12, 0.65)
	var max_ratio := clampf(1.0 - _min_editor_width() / right_width, 0.35, 0.88)
	if min_ratio > max_ratio:
		return Vector2(0.12, 0.88)
	return Vector2(min_ratio, max_ratio)

func _clamped_editor_question_ratio(stack_height: float) -> float:
	if stack_height <= 1.0:
		return BRIEFING_HEIGHT_RATIO
	var min_ratio := clampf(_min_briefing_height() / stack_height, 0.12, 0.80)
	var max_ratio := clampf(1.0 - _min_program_height() / stack_height, 0.20, 0.88)
	if min_ratio > max_ratio:
		return clampf(_editor_question_ratio, 0.12, 0.88)
	return clampf(_editor_question_ratio, min_ratio, max_ratio)

func _panel_gap() -> float:
	return VisualTheme.scaled(PANEL_GAP, 4.0, 36.0)

func _min_room_width() -> float:
	return MIN_ROOM_WIDTH

func _min_palette_width() -> float:
	return VisualTheme.scaled(MIN_PALETTE_WIDTH, 90.0, 1440.0)

func _min_editor_width() -> float:
	return VisualTheme.scaled(MIN_EDITOR_WIDTH, 170.0, 2560.0)

func _min_control_height() -> float:
	return VisualTheme.scaled(MIN_CONTROL_HEIGHT, 56.0, 880.0)

func _min_briefing_height() -> float:
	return VisualTheme.scaled(MIN_BRIEFING_HEIGHT, 110.0, 1680.0)

func _min_program_height() -> float:
	return VisualTheme.scaled(MIN_PROGRAM_HEIGHT, 130.0, 2080.0)

func _apply_ui_scale(rebuild_dynamic_panels: bool = true) -> void:
	theme = VisualTheme.make_ui_theme()
	if _control_bar:
		_control_bar.apply_ui_scale()
	if _settings_overlay:
		_settings_overlay.apply_ui_scale()
	if rebuild_dynamic_panels:
		if _briefing and _level:
			_briefing.set_level(_level, _level_index, _levels.size())
		if _palette and _level:
			_palette.build(_level)
		if _program_list and _program:
			_program_list.apply_ui_scale()
	if _room:
		_room.apply_ui_scale()
	_layout_panels(get_viewport_rect().size)

func _is_scale_up_key(key: InputEventKey) -> bool:
	return (
		key.unicode == 43
		or _matches_key(key, [KEY_PLUS, KEY_KP_ADD])
		or (_matches_key(key, [KEY_EQUAL]) and key.shift_pressed)
	)

func _is_scale_down_key(key: InputEventKey) -> bool:
	return key.unicode == 45 or _matches_key(key, [KEY_MINUS, KEY_KP_SUBTRACT])

func _is_show_hint_key(key: InputEventKey) -> bool:
	return key.shift_pressed and _matches_key(key, [KEY_H])

func _is_toggle_instruction_pickup_key(key: InputEventKey) -> bool:
	return (
		not key.shift_pressed
		and not key.ctrl_pressed
		and not key.alt_pressed
		and not key.meta_pressed
		and _matches_key(key, [KEY_SPACE])
	)

func _is_delete_hovered_instruction_key(key: InputEventKey) -> bool:
	return (
		not key.ctrl_pressed
		and not key.alt_pressed
		and not key.meta_pressed
		and _matches_key(key, [KEY_X])
	)

func _matches_key(key: InputEventKey, codes: Array[int]) -> bool:
	for code in codes:
		if key.keycode == code or key.physical_keycode == code or key.key_label == code:
			return true
	return false

func _handle_resize_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index != MOUSE_BUTTON_LEFT:
			return false
		if button.pressed:
			_resize_kind = _resize_edge_at(button.position, _event_resize_modifier_pressed(button))
			if _resize_kind != RESIZE_NONE:
				accept_event()
				return true
		elif _resize_kind != RESIZE_NONE:
			_resize_kind = RESIZE_NONE
			_update_resize_cursor(button.position, _event_resize_modifier_pressed(button))
			_save_panel_layout_settings()
			accept_event()
			return true
	elif event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if _resize_kind != RESIZE_NONE:
			_apply_panel_resize(motion.position)
			accept_event()
			return true
		if _event_resize_modifier_pressed(motion):
			_update_resize_cursor(motion.position, true)
		elif _resize_cursor_active:
			Input.set_default_cursor_shape(Input.CURSOR_ARROW)
			_resize_cursor_active = false
	return false

func _event_resize_modifier_pressed(event: InputEventWithModifiers) -> bool:
	return event.ctrl_pressed or event.meta_pressed

func _resize_edge_at(mouse_position: Vector2, modifier_pressed: bool) -> int:
	if not modifier_pressed:
		return RESIZE_NONE
	var edge := _resize_edge_thickness()
	if _vertical_edge_hit(_palette, mouse_position, false, edge):
		return RESIZE_ROOM_SPLIT
	if _vertical_edge_hit(_palette, mouse_position, true, edge):
		return RESIZE_PALETTE_SPLIT
	return RESIZE_NONE

func _update_resize_cursor(mouse_position: Vector2, modifier_pressed: bool) -> void:
	match _resize_edge_at(mouse_position, modifier_pressed):
		RESIZE_PALETTE_SPLIT, RESIZE_ROOM_SPLIT:
			Input.set_default_cursor_shape(Input.CURSOR_HSIZE)
			_resize_cursor_active = true
		RESIZE_EDITOR_SPLIT:
			Input.set_default_cursor_shape(Input.CURSOR_VSIZE)
			_resize_cursor_active = true
		_:
			Input.set_default_cursor_shape(Input.CURSOR_ARROW)
			_resize_cursor_active = false

func _resize_edge_thickness() -> float:
	return VisualTheme.scaled(RESIZE_EDGE_THICKNESS, 6.0, 32.0)

func _horizontal_edge_hit(control: Control, mouse_position: Vector2, bottom_edge: bool, edge: float) -> bool:
	if control == null:
		return false
	var rect := control.get_global_rect()
	var y := rect.end.y if bottom_edge else rect.position.y
	return (
		absf(mouse_position.y - y) <= edge
		and mouse_position.x >= rect.position.x - edge
		and mouse_position.x <= rect.end.x + edge
	)

func _vertical_edge_hit(control: Control, mouse_position: Vector2, right_edge: bool, edge: float) -> bool:
	if control == null:
		return false
	var rect := control.get_global_rect()
	var x := rect.end.x if right_edge else rect.position.x
	return (
		absf(mouse_position.x - x) <= edge
		and mouse_position.y >= rect.position.y - edge
		and mouse_position.y <= rect.end.y + edge
	)

func _apply_panel_resize(mouse_position: Vector2) -> void:
	match _resize_kind:
		RESIZE_PALETTE_SPLIT:
			_resize_palette_split(mouse_position)
		RESIZE_EDITOR_SPLIT:
			_resize_editor_split(mouse_position)
		RESIZE_ROOM_SPLIT:
			_resize_room_split(mouse_position)
	_layout_panels(get_viewport_rect().size)

func _resize_palette_split(mouse_position: Vector2) -> void:
	var right_width := _palette.size.x + _program_list.size.x
	if right_width <= 1.0:
		return
	var palette_width := mouse_position.x - _palette.position.x
	var ratio_bounds := _palette_sidebar_ratio_bounds(right_width)
	_palette_sidebar_ratio = clampf(palette_width / right_width, ratio_bounds.x, ratio_bounds.y)

func _resize_room_split(mouse_position: Vector2) -> void:
	var viewport_size := get_viewport_rect().size
	var gap := _panel_gap()
	var content_width := maxf(1.0, viewport_size.x - gap * 4.0)
	var right_min_width := _min_palette_width() + _min_editor_width()
	var room_min_width := minf(_min_room_width(), maxf(320.0, content_width * 0.24))
	var room_max_width := maxf(room_min_width, content_width - right_min_width)
	var desired_room_width := clampf(mouse_position.x - gap * 2.0, room_min_width, room_max_width)
	var ui_scale := VisualTheme.effective_ui_scale()
	var desired_right_width := maxf(1.0, content_width - desired_room_width)
	var base_room_width := content_width - desired_right_width / ui_scale
	_room_visual_size.x = clampf(base_room_width, room_min_width, room_max_width)

func _resize_editor_split(mouse_position: Vector2) -> void:
	var stack_top := _briefing.position.y
	var stack_height := _briefing.size.y + _program_list.size.y
	if stack_height <= 1.0:
		return
	_editor_question_ratio = _clamped_ratio_for_height(mouse_position.y - stack_top, stack_height)

func _clamped_ratio_for_height(height: float, stack_height: float) -> float:
	var min_ratio := clampf(_min_briefing_height() / stack_height, 0.12, 0.80)
	var max_ratio := clampf(1.0 - _min_program_height() / stack_height, 0.20, 0.88)
	if min_ratio > max_ratio:
		return clampf(height / stack_height, 0.12, 0.88)
	return clampf(height / stack_height, min_ratio, max_ratio)

func _wire_signals() -> void:
	_control_bar.reset_requested.connect(_on_reset)
	_control_bar.step_requested.connect(_on_step)
	_control_bar.play_toggled.connect(_on_play_toggled)
	_control_bar.speed_changed.connect(func(d: float) -> void: _delay = d)
	_control_bar.settings_requested.connect(_open_settings)
	_program_list.program_changed.connect(_on_program_changed)
	_program_list.page_requested.connect(_on_page_requested)
	_program_list.add_page_requested.connect(_on_add_page_requested)
	_briefing.previous_requested.connect(func() -> void: _select_level(_level_index - 1))
	_briefing.next_requested.connect(func() -> void: _select_level(_level_index + 1))
	_briefing.collapsed_changed.connect(_on_briefing_collapsed_changed)
	_room.test_case_swap_requested.connect(_on_test_case_swap_requested)
	_settings_overlay.close_requested.connect(_close_settings)
	_settings_overlay.main_menu_requested.connect(_go_to_main_menu)
	_settings_overlay.settings_confirmed.connect(_on_settings_confirmed)
	_settings_overlay.clear_current_page_requested.connect(_on_clear_current_page_requested)

func _on_briefing_collapsed_changed(_collapsed: bool) -> void:
	_layout_panels(get_viewport_rect().size)

# --- Level / run lifecycle ----------------------------------------------------

## Build (or rebuild) all level-dependent views from scratch.
func _start_fresh() -> void:
	_briefing.set_level(_level, _level_index, _levels.size())
	_palette.build(_level)
	_program_list.setup(_program, _level.memory_size, _active_page, _program_pages.size())
	if PhoneLayout.active:
		# The palette is only as wide as this level's instructions need.
		_layout_panels(get_viewport_rect().size)
	_reset_run()
	_apply_settings()

func _select_level(index: int) -> void:
	if index < 0 or index >= _levels.size() or index == _level_index:
		return
	_save_current_level()
	_level_index = index
	_level = _levels[_level_index]
	_save_current_level_index()
	_load_level_pages()
	_start_fresh()

## Discard the running machine and return the floor to the level's start.
func _reset_run() -> void:
	_running = false
	_halted = false
	_busy = false
	_step_buffered = false
	_vm = null
	_room.setup(_level)
	_room.set_show_expected_outbox_boxes(_settings.is_enabled(HCMSettingsScript.SHOW_OUTBOX_EXPECTED_BOXES), _level)
	_program_list.set_active_line(-1)
	_control_bar.set_running(false)
	_control_bar.set_status(_idle_status())

## Create the VM lazily so edits before the first run are always honoured.
func _ensure_vm() -> void:
	if _vm == null:
		_vm = _create_vm()
		_halted = false

# --- Control bar handlers -----------------------------------------------------

func _on_reset() -> void:
	_reset_run()

func _on_test_case_swap_requested() -> void:
	if _busy:
		_control_bar.set_status("Pause and wait for the current move before swapping tests.")
		return
	_level.select_next_test_case()
	_reset_run()
	_control_bar.set_status(
		"Test set %d of %d loaded. Your program is unchanged."
		% [_level.active_test_case + 1, _level.test_case_count()]
	)

func _on_program_changed() -> void:
	# Any edit invalidates a half-run machine; rewind to a clean state.
	_save_current_level()
	_reset_run()

func _on_page_requested(index: int) -> void:
	if index < 0 or index >= _program_pages.size() or index == _active_page:
		return
	_active_page = index
	_program = _program_pages[_active_page]
	_save_current_level()
	_program_list.setup(_program, _level.memory_size, _active_page, _program_pages.size())
	_reset_run()

func _on_add_page_requested() -> void:
	if _program_pages.size() >= MAX_PROGRAM_PAGES:
		return
	_program_pages.append(Program.new())
	_active_page = _program_pages.size() - 1
	_program = _program_pages[_active_page]
	_save_current_level()
	_program_list.setup(_program, _level.memory_size, _active_page, _program_pages.size())
	_reset_run()

## Clear only the currently visible program-editor page. Its prior contents are
## retained in the save record before the empty page is written, so clearing a
## page never destroys persisted player data.
func _on_clear_current_page_requested() -> void:
	if _program == null or _program.size() == 0:
		return
	_archive_current_page_before_clear()
	_program.clear()
	_program_list.clear_drop_preview()
	_program_list.rebuild()
	_save_current_level()
	_reset_run()
	_control_bar.set_status("Current instruction page cleared.")

# --- Instruction page persistence --------------------------------------------

func _level_save_key() -> String:
	return str(_level_index)

func _load_saved_levels() -> void:
	if not FileAccess.file_exists(_save_path):
		return
	var file := FileAccess.open(_save_path, FileAccess.READ)
	if file == null:
		push_warning("Could not open instruction page save file.")
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary and parsed.get("levels", {}) is Dictionary:
		_saved_levels = parsed.get("levels", {})

func _load_level_pages() -> void:
	_program_pages.clear()
	_active_page = 0
	var saved: Variant = _saved_levels.get(_level_save_key(), {})
	if saved is Dictionary:
		var pages: Variant = saved.get("pages", [])
		if pages is Array:
			for page_data in pages.slice(0, MAX_PROGRAM_PAGES):
				if page_data is Array:
					_program_pages.append(Program.from_data(page_data))
		_active_page = clampi(int(saved.get("active_page", 0)), 0, maxi(0, _program_pages.size() - 1))
	if _program_pages.is_empty():
		_program_pages.append(Program.new())
	_program = _program_pages[_active_page]

## Append a lossless snapshot before clearing a page. These snapshots are kept
## as save metadata and intentionally ignored when loading the active program.
func _archive_current_page_before_clear() -> void:
	var existing: Variant = _saved_levels.get(_level_save_key(), {})
	var level_record: Dictionary = existing.duplicate(true) if existing is Dictionary else {}
	var stored_archives: Variant = level_record.get("cleared_pages", [])
	var cleared_pages: Array = stored_archives.duplicate(true) if stored_archives is Array else []
	cleared_pages.append({
		"page_index": _active_page,
		"instructions": _program.to_data(),
	})
	level_record["cleared_pages"] = cleared_pages
	_saved_levels[_level_save_key()] = level_record

func _save_current_level() -> void:
	var pages: Array = []
	for page in _program_pages:
		pages.append(page.to_data())
	var existing: Variant = _saved_levels.get(_level_save_key(), {})
	var level_record: Dictionary = existing.duplicate(true) if existing is Dictionary else {}
	level_record.merge({
		"active_page": _active_page,
		"pages": pages,
	}, true)
	_saved_levels[_level_save_key()] = level_record
	var file := FileAccess.open(_save_path, FileAccess.WRITE)
	if file == null:
		push_warning("Could not save instruction pages.")
		return
	file.store_string(JSON.stringify({
		"version": 2,
		"levels": _saved_levels,
	}, "\t"))

func _on_play_toggled(should_run: bool) -> void:
	if should_run:
		_running = true
		_run_loop()
	else:
		_running = false

func _on_step() -> void:
	if _running:
		return
	_step_buffered = true
	if _busy:
		_room.speed_up_current_animation()
		return
	_run_manual_steps()

## Consume manual step requests one at a time. Multiple clicks during the same
## instruction collapse into one buffered request for the following instruction.
func _run_manual_steps() -> void:
	if _manual_step_loop_active:
		return
	_manual_step_loop_active = true
	while _step_buffered and not _running and not _halted:
		_step_buffered = false
		await _execute_one()
	_manual_step_loop_active = false

## Auto-advance through the program at the chosen speed until paused or halted.
func _run_loop() -> void:
	if _run_loop_active:
		return
	_run_loop_active = true
	var synchronous_steps := 0
	while _running:
		var action := await _execute_one()
		if _halted or not _running:
			break
		var pause := _delay_after(action) if action != null else _delay
		if pause > 0.0:
			synchronous_steps = 0
			await get_tree().create_timer(pause).timeout
		else:
			# A zero pause runs the next instruction immediately (snake runs a
			# whole frame of checks between ticks). Yield now and then so a
			# mode that never pauses can't freeze the UI.
			synchronous_steps += 1
			if synchronous_steps >= MAX_SYNCHRONOUS_STEPS:
				synchronous_steps = 0
				await get_tree().process_frame
	_running = false
	_run_loop_active = false
	_control_bar.set_running(false)
	if _step_buffered and not _halted:
		_run_manual_steps()

## Execute exactly one instruction and play back its animation. Guarded so
## overlapping triggers (fast clicks, run loop) never interleave. Returns the
## step that ran (null when nothing ran) so the run loop can pace itself.
func _execute_one() -> StepAction:
	if _busy or _halted:
		return null
	_busy = true
	_ensure_vm()

	if _program.size() == 0:
		_control_bar.set_status("Your program is empty — drag in some commands!")
		_busy = false
		return null

	var action := _vm.step()
	if not action.halted:
		_program_list.set_active_line(action.line_index)
	await _room.animate(action)

	# A reset can land while the stage is still animating (a snake wait ends
	# the moment the board is rebuilt); the machine is gone, so just unwind.
	if _vm == null:
		_busy = false
		return null
	_after_animation(action)
	if action.halted:
		_finish(action)
	else:
		_program_list.set_active_line(_vm.pc)
	_busy = false
	return action

## React to the program ending (win, wrong output, or error).
func _finish(action: StepAction) -> void:
	_halted = true
	_running = false
	_control_bar.set_running(false)
	_program_list.set_active_line(-1)
	if action.success:
		_control_bar.set_status("GREAT JOB!", ControlBar.STATUS_TONE_SUCCESS)
	elif action.wrong_outbox:
		_control_bar.set_status("Wrong", ControlBar.STATUS_TONE_ERROR)
	else:
		_control_bar.set_status(action.message)

# --- Settings ----------------------------------------------------------------

func _open_settings() -> void:
	_settings_overlay.setup(_settings.values)
	_settings_overlay.open()

func _close_settings() -> void:
	_settings_overlay.close()

## Leave for the main menu. Closing Settings first saves what was changed in it,
## and the program must stop before the panels it animates are gone.
func _go_to_main_menu() -> void:
	_close_settings()
	_step_buffered = false
	_running = false
	var error := get_tree().change_scene_to_file(MENU_SCENE)
	if error != OK:
		_control_bar.set_running(false)
		_control_bar.set_status("Could not open the main menu.")
		push_error("Could not open %s: %s" % [MENU_SCENE, error_string(error)])

## Applies and saves every setting at once, called when the overlay closes
## rather than live as the user drags sliders or flips toggles.
func _on_settings_confirmed(settings: Dictionary) -> void:
	for key in settings.keys():
		_settings.set_value(key, settings[key])
	VisualTheme.user_ui_scale = clampf(
		_settings.get_number(HCMSettingsScript.UI_SCALE),
		VisualTheme.USER_UI_SCALE_MIN,
		VisualTheme.USER_UI_SCALE_MAX
	)
	# Apply settings first so InstructionBlock.font_scale is set before
	# _apply_ui_scale rebuilds the palette and program blocks with it.
	_apply_settings()
	_apply_ui_scale()

## Persists the UI scale after it was changed via the +/- keyboard shortcuts.
func _save_ui_scale_setting() -> void:
	_settings.set_value(HCMSettingsScript.UI_SCALE, VisualTheme.user_ui_scale)
	if _settings_overlay != null:
		_settings_overlay.setup(_settings.values)

## Persists the room/palette/editor split ratios after a drag-resize ends.
func _save_panel_layout_settings() -> void:
	_settings.set_value(HCMSettingsScript.ROOM_WIDTH, _room_visual_size.x)
	_settings.set_value(HCMSettingsScript.PALETTE_SIDEBAR_RATIO, _palette_sidebar_ratio)
	_settings.set_value(HCMSettingsScript.EDITOR_QUESTION_RATIO, _editor_question_ratio)

func _save_current_level_index() -> void:
	if _settings == null:
		return
	_settings.set_value(_level_index_setting_key(), _level_index)

func _apply_settings() -> void:
	if _settings == null:
		return
	if _briefing:
		_briefing.set_hint_button_visible(_settings.is_enabled(HCMSettingsScript.SHOW_HINT_BUTTON))
	if _room and _level:
		_room.set_show_expected_outbox_boxes(_settings.is_enabled(HCMSettingsScript.SHOW_OUTBOX_EXPECTED_BOXES), _level)
	InstructionBlock.font_scale = _settings.get_number(HCMSettingsScript.INSTRUCTION_FONT_SCALE, 1.0)
	InstructionBlock.click_to_pickup_enabled = _settings.is_enabled(HCMSettingsScript.CLICK_TO_PICKUP_INSTRUCTION_BOX)
	SoftwareCursor.set_size_scale(_settings.get_number(HCMSettingsScript.CURSOR_SIZE))
	_apply_custom_cursor(_settings.is_enabled(HCMSettingsScript.CUSTOM_CURSOR))

const SOFTWARE_CURSOR_SCENE := preload("res://src/visual/SoftwareCursor.tscn")

## The live software cursor overlay, present only while the setting is on.
var _software_cursor: SoftwareCursor = null

## Adds/removes the SoftwareCursor scene, which hides the OS pointer and draws
## the cursor art as a GPU sprite instead (crisp on HiDPI screens, unlike
## Input.set_custom_mouse_cursor's fixed 1x hardware bitmaps).
func _apply_custom_cursor(enabled: bool) -> void:
	InstructionBlock.configure_custom_cursor(enabled)
	if enabled and _software_cursor == null:
		_software_cursor = SOFTWARE_CURSOR_SCENE.instantiate()
		add_child(_software_cursor)
	elif not enabled and _software_cursor != null:
		_software_cursor.queue_free()
		_software_cursor = null
