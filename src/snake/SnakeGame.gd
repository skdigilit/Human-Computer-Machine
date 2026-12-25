class_name SnakeGame
extends Game

## Snake mode orchestrator. Everything on screen is the office game's UI —
## palette, briefing, program list, control bar, settings — only the stage,
## the machine, the level list and a few bits of pacing/input differ, so this
## overrides just Game's mode hooks.
##
## Launched from snake_main.tscn as its own scene.

const SNAKE_SAVE_PATH := "user://snake_pages.json"
## Read-only compatibility for instruction pages saved with the former key rows.
## Game._save_current_level preserves their metadata without rewriting it.
var _key_handlers_by_page: Array[Array] = []
## Swipes on the board stand in for arrow keys on a phone.
var _swipe := SnakeSwipe.new()
## Arrow buttons under the board on a phone.
var _gamepad := SnakeGamepad.new()

func _ready() -> void:
	super()
	_control_bar.set_speed_visible(false)
	# The wait block in the program shows the arena countdown progress.
	if _room is SnakeArena:
		(_room as SnakeArena).wait_progress.connect(_on_wait_progress)

## A phone has no arrow keys, so the gamepad and swipes on the board press them.
func _input(event: InputEvent) -> void:
	var overlay_open := _settings_overlay != null and _settings_overlay.visible
	if PhoneLayout.active and not overlay_open and not get_viewport().gui_is_dragging():
		_press_arrow(_swipe.read(event, _room.get_global_rect()))
		if _gamepad.visible:
			_press_arrow(_gamepad.read(event))
	else:
		_gamepad.release_all()
	super(event)

## Act as if this arrow key was pressed on a keyboard.
func _press_arrow(arrow: Key) -> void:
	if arrow == KEY_NONE:
		return
	var key := InputEventKey.new()
	key.keycode = arrow
	key.pressed = true
	_handle_mode_key(key)

# --- Game hooks ----------------------------------------------------------------

func _create_stage() -> StageView:
	return SnakeArena.new()

func _build_panels() -> void:
	super()
	add_child(_gamepad)

func _layout_panels(viewport_size: Vector2) -> void:
	_gamepad.visible = PhoneLayout.active and _level_uses_keys()
	super(viewport_size)

func _stage_pad() -> Control:
	return _gamepad if _gamepad.visible else null

func _stage_pad_height() -> float:
	return SnakeGamepad.KEYS_SIZE.y + SnakeGamepad.TOUCH_MARGIN * 2.0 if _gamepad.visible else 0.0

func _full_stage_height(width: float) -> float:
	return (_room as SnakeArena).phone_height_for(width)

## The first puzzle has no KEY PRESS, so arrows would do nothing there.
func _level_uses_keys() -> bool:
	return _level != null and _level.palette.has(InstructionDef.Op.KEY_PRESS)

func _load_levels() -> Array[Level]:
	return SnakeLevelLibrary.all_levels()

func _create_vm() -> VM:
	var vm := SnakeVM.new(_level, _program)
	vm.key_handler_slots = _current_handler_slots()
	return vm

func _after_animation(action: StepAction) -> void:
	if action.op == InstructionDef.Op.TICK and _vm is SnakeVM:
		(_vm as SnakeVM).complete_wait()
	if _vm is SnakeVM:
		_program_list.set_memory_snapshot((_vm as SnakeVM).memory, (_vm as SnakeVM).memory_key_flags, (_level as SnakeLevel).wait_scale_slot, (_level as SnakeLevel).wait_time_slot)

func _level_index_setting_key() -> String:
	return HCMSettingsScript.SNAKE_LEVEL_INDEX

func _default_save_path() -> String:
	return SNAKE_SAVE_PATH

## No pause between steps: a wait is spent inside the arena's animate call
## (so the highlight stays on the wait block while it fills), and every other
## instruction runs on the next frame so a whole game frame of checks feels
## instant.
func _delay_after(_action: StepAction) -> float:
	return 0.0

## Swipes steer once a program has started; before that they scroll the page.
func _stage_wants_finger(point: Vector2) -> bool:
	var arena := _room as SnakeArena
	return _vm != null and not _halted and arena.board_rect().has_point(point - arena.global_position)

## The gamepad follows the same rule as the board.
func _finger_is_needed_at(point: Vector2) -> bool:
	if _gamepad.visible and _gamepad.get_global_rect().has_point(point):
		return _vm != null and not _halted
	return super(point)

func _idle_status() -> String:
	if PhoneLayout.active:
		return "KEY PRESS [0] records arrows. MOVE [0] reads the stored one."
	return "KEY PRESS [0] records keys. WAIT, then MOVE [0] reads the stored key."

## Capture printable keys while a run is active. Armed KEY PRESS slots update
## immediately; a key pressed before arming is buffered for that instruction.
func _handle_mode_key(key: InputEventKey) -> bool:
	var value := SnakeKey.from_event(key)
	if value == SnakeKey.NONE or not _vm is SnakeVM or _halted:
		return false
	(_vm as SnakeVM).press_key(value)
	(_room as SnakeArena).update_memory((_vm as SnakeVM).memory, (_vm as SnakeVM).memory_key_flags)
	_program_list.set_memory_snapshot((_vm as SnakeVM).memory, (_vm as SnakeVM).memory_key_flags, (_level as SnakeLevel).wait_scale_slot, (_level as SnakeLevel).wait_time_slot)
	return true

func _on_play_toggled(should_run: bool) -> void:
	if _room is SnakeArena:
		(_room as SnakeArena).set_manual_wait(false)
		(_room as SnakeArena).set_wait_paused(not should_run)
	super(should_run)

func _on_step() -> void:
	if _running:
		return
	if _room is SnakeArena:
		var arena := _room as SnakeArena
		arena.set_manual_wait(true)
		arena.set_wait_paused(false)
		# Finish this WAIT only; repeated clicks must not queue the next line.
		if arena.is_waiting():
			return
	super()

## The board size comes from Settings, so refresh the override before the
## arena and machine are rebuilt. A new board seed is rolled here so food and
## the power-up start somewhere different on every RESET.
func _reset_run() -> void:
	SnakeLevel.grid_size_override = _settings.get_int(HCMSettingsScript.SNAKE_GRID_SIZE, SnakeState.DEFAULT_GRID_SIZE)
	if _level is SnakeLevel:
		(_level as SnakeLevel).roll_board_seed()
	_apply_level_choice_tags()
	super()
	(_room as SnakeArena).set_visible_memory_slots(_memory_slots_in_program())
	var initial_values: Array[int] = []
	var initial_flags: Array[bool] = []
	for i in _level.memory_size:
		initial_values.append(int(_level.initial_memory.get(i, StepAction.NULL_VALUE)))
		initial_flags.append(i == 0)
	_program_list.set_memory_snapshot(initial_values, initial_flags, (_level as SnakeLevel).wait_scale_slot, (_level as SnakeLevel).wait_time_slot)

## Offer "on power-up" in the condition menus only on boards that have one.
func _apply_level_choice_tags() -> void:
	var tags: Array[String] = []
	var snake_level := _level as SnakeLevel
	if snake_level and snake_level.has_power_up:
		tags.append(InstructionDef.CHOICE_TAG_POWER_UP)
	ChoiceChip.enabled_choice_tags = tags

func _memory_slots_in_program() -> Array[int]:
	var slots: Array[int] = []
	if _level.memory_size > 0:
		slots.append(0)
	var snake_level := _level as SnakeLevel
	if snake_level and snake_level.wait_scale_slot >= 0:
		slots.append(snake_level.wait_scale_slot)
	if snake_level and snake_level.wait_time_slot >= 0:
		slots.append(snake_level.wait_time_slot)
	if snake_level and snake_level.food_count_slot >= 0:
		slots.append(snake_level.food_count_slot)
	for instruction in _program.instructions:
		if InstructionDef.operand_kind_for(instruction.op) != InstructionDef.OperandKind.ADDRESS:
			continue
		if instruction.address >= 0 and instruction.address < _level.memory_size and not slots.has(instruction.address):
			slots.append(instruction.address)
	return slots

## A changed board size in Settings restarts the current run on the new board.
func _apply_settings() -> void:
	super()
	if _room == null or _level == null:
		return
	var wanted: int = _settings.get_int(HCMSettingsScript.SNAKE_GRID_SIZE, SnakeState.DEFAULT_GRID_SIZE)
	if wanted != SnakeLevel.grid_size_override:
		_reset_run()

# --- Legacy key-handler metadata --------------------------------------------

func _load_level_pages() -> void:
	super()
	_key_handlers_by_page.clear()
	var level_record: Variant = _saved_levels.get(_level_save_key(), {})
	var stored: Variant = level_record.get("key_handlers_by_page", []) if level_record is Dictionary else []
	for i in _program_pages.size():
		var page_slots: Variant = stored[i] if stored is Array and i < stored.size() else []
		_key_handlers_by_page.append(_validated_slots(page_slots))

func _current_handler_slots() -> Array[int]:
	if _active_page >= 0 and _active_page < _key_handlers_by_page.size():
		return _validated_slots(_key_handlers_by_page[_active_page])
	return _default_slots()

func _validated_slots(raw: Variant) -> Array[int]:
	var slots := _default_slots()
	if raw is Array:
		for i in mini(4, raw.size()):
			slots[i] = clampi(int(raw[i]), -1, maxi(0, _level.memory_size - 1))
	return slots

func _default_slots() -> Array[int]:
	return [-1, -1, -1, -1] as Array[int]

# --- Wait progress -------------------------------------------------------------

## Mirror the countdown onto the wait block; 1.0 (done) clears it.
func _on_wait_progress(line_index: int, elapsed_fraction: float) -> void:
	if elapsed_fraction >= 1.0:
		_program_list.set_line_progress(-1, 0.0)
	else:
		_program_list.set_line_progress(line_index, elapsed_fraction)
