class_name PixelGame
extends Game

## Pixel Editor mode. The program on the right IS the editor: this class only
## swaps in the canvas and machine through Game's mode hooks, and does the file
## work the program asks for. Launched from pixel_main.tscn.

const PIXEL_SAVE_PATH := "user://pixel_pages.json"
## Slider position from which steps run with no pause at all.
const INSTANT_SPEED_FRACTION := 0.99
const DRAW_STATUS := "Click a color, then draw!"

var _store: PixelDrawingStore = null
## Overridable so tests never touch the player's real drawings.
var _drawings_folder: String = ""
var _drawings_state_path: String = PixelDrawingStore.DEFAULT_STATE_PATH
## A hint stays readable until the next click; SAVE must not talk over it.
var _hint_showing: bool = false

func _ready() -> void:
	if _drawings_folder.is_empty():
		_drawings_folder = PixelDrawingFolder.choose()
	super()
	# The editor always runs at full speed; the slider zooms the grid instead.
	_delay = 0.0
	var canvas := _canvas()
	canvas.set_strokes_enabled(true)
	_control_bar.zoom_changed.connect(canvas.set_zoom)
	_control_bar.use_slider_as_zoom(PixelCanvas.MIN_ZOOM)
	canvas.clicked_while_stopped.connect(_show_stopped_status)
	canvas.file_bar.new_requested.connect(_on_new_drawing)
	canvas.file_bar.text_requested.connect(_on_read_file_as_text)
	canvas.file_bar.folder_requested.connect(_on_show_file_in_folder)
	canvas.file_bar.download_requested.connect(_on_download_file)
	get_window().files_dropped.connect(_on_files_dropped)

func _canvas() -> PixelCanvas:
	return _room as PixelCanvas

# --- Game hooks ---------------------------------------------------------------

func _create_stage() -> StageView:
	return PixelCanvas.new()

func _load_levels() -> Array[Level]:
	return PixelLevelLibrary.all_levels()

## Each lesson keeps its own open drawing, so switch files before the reset that
## shows it, and offer only this lesson's colors before the blocks are built.
func _start_fresh() -> void:
	_store = _open_store()
	ChoiceChip.offered_colors = _pixel_level().offered_colors
	super()

func _pixel_level() -> PixelLevel:
	return _level as PixelLevel

func _open_store() -> PixelDrawingStore:
	if _pixel_level().draws_character:
		return PixelDrawingStore.new(_drawings_folder, CharacterDrawing.state_path, CharacterDrawing.FILE_NAME)
	return PixelDrawingStore.new(_drawings_folder, _drawings_state_path)

func _create_vm() -> VM:
	var saved := _store.load_current()
	return PixelVM.new(_level, _program, saved.drawing, saved.error, _pixel_level().make_new_drawing, _pixel_level().blank_color)

func _level_index_setting_key() -> String:
	return HCMSettingsScript.PIXEL_LEVEL_INDEX

func _default_save_path() -> String:
	return PIXEL_SAVE_PATH

## A finger draws while the program runs; otherwise it scrolls the page.
func _stage_wants_finger(point: Vector2) -> bool:
	return _canvas().draws_at(point - _canvas().global_position)

func _idle_status() -> String:
	return "Press RUN to start the Pixel Editor."

## Remind the player to press RUN, or what is wrong with the open file.
func _show_stopped_status() -> void:
	var error := _store.load_current().error
	_control_bar.set_status(error if not error.is_empty() else _idle_status())

## Carry out what the step asked for, now that it has been shown.
func _after_animation(action: StepAction) -> void:
	var pixel_action := action as PixelStepAction
	if pixel_action == null or action.halted:
		return
	if pixel_action.waits_for_mouse:
		_hint_showing = false
		(_vm as PixelVM).complete_loop(pixel_action.click)
	if pixel_action.new_file_requested:
		_store.start_new()
		_refresh_file_name()
	if not pixel_action.hint.is_empty():
		_hint_showing = true
		_control_bar.set_status(pixel_action.hint)
	if pixel_action.save_requested:
		var error := _store.save(pixel_action.state.drawing, pixel_action.state.palette)
		if not error.is_empty():
			_control_bar.set_status(error)
		elif not _hint_showing:
			_control_bar.set_status("Saved in %s" % _store.current_name())

## Unused while the slider is a zoom bar; kept for a speed slider.
func _on_speed_fraction_changed(fraction: float) -> void:
	_delay = 0.0 if fraction >= INSTANT_SPEED_FRACTION else lerpf(ControlBar.SLOW_DELAY, ControlBar.FAST_DELAY, fraction)
	_canvas().set_strokes_enabled(is_zero_approx(_delay))

func _on_play_toggled(should_run: bool) -> void:
	_canvas().set_accepts_clicks(should_run)
	if should_run:
		_control_bar.set_status(DRAW_STATUS)
	super(should_run)

func _on_step() -> void:
	if _running:
		return
	_canvas().set_accepts_clicks(true)
	if _canvas().is_listening():
		_control_bar.set_status("WAIT is holding until you click.")
		return
	super()

func _finish(action: StepAction) -> void:
	_canvas().set_accepts_clicks(false)
	super(action)

## Rewind the program, but keep showing the picture that is in the open file.
func _reset_run() -> void:
	super()
	_hint_showing = false
	_canvas().set_visible_memory(_program_uses([InstructionDef.Op.READ_MOUSE]), _program_uses([InstructionDef.Op.PICK_COLOR, InstructionDef.Op.PAINT]))
	_refresh_file_name()
	var saved := _store.load_current()
	var preview := saved.drawing
	if preview != null:
		preview = preview.resized(preview.size, _pixel_level().blank_color)
	if preview == null and saved.error.is_empty() and _pixel_level().draws_character:
		preview = _pixel_level().make_new_drawing(_program_grid_size())
	_canvas().show_preview(preview)
	if not saved.error.is_empty():
		_control_bar.set_status(saved.error)

## The size the program's first GRID block will make.
func _program_grid_size() -> Vector2i:
	for instruction in _program.instructions:
		if instruction.op == InstructionDef.Op.GRID:
			return Vector2i(instruction.param, instruction.param_y)
	return CharacterDrawing.STARTING_SIZE

func _program_uses(ops: Array[InstructionDef.Op]) -> bool:
	for instruction in _program.instructions:
		if ops.has(instruction.op):
			return true
	return false

## Put the ready-made program on the first page when that page is empty, so
## clearing it and reopening the editor always brings a working one back.
func _load_level_pages() -> void:
	super()
	var pixel_level := _level as PixelLevel
	if pixel_level == null or _program_pages[0].size() > 0:
		return
	_program_pages[0] = pixel_level.make_starter_program()
	_program = _program_pages[_active_page]

# --- Files --------------------------------------------------------------------

func _refresh_file_name() -> void:
	_canvas().file_bar.set_file_name(_store.current_name())

func _on_new_drawing() -> void:
	_store.start_new()
	_restart_with_current_file()

func _on_files_dropped(paths: PackedStringArray) -> void:
	if paths.is_empty() or (_settings_overlay != null and _settings_overlay.visible):
		return
	var error := _store.open_dropped(paths[0])
	if not error.is_empty():
		_control_bar.set_status(error)
		return
	_match_grid_blocks(_store.load_current().drawing.size)
	_restart_with_current_file()
	_control_bar.set_status("Opened %s" % _store.current_name())

## Set the program's GRID blocks to the opened picture's size, so the code and
## the picture agree and running it does not start a different grid.
func _match_grid_blocks(grid_size: Vector2i) -> void:
	for instruction in _program.instructions:
		if instruction.op == InstructionDef.Op.GRID:
			instruction.param = grid_size.x
			instruction.param_y = grid_size.y
	_program_list.rebuild()
	_save_current_level()

## Start the machine over on the open file, still running if it was running.
func _restart_with_current_file() -> void:
	var was_running := _running
	_reset_run()
	if was_running:
		_control_bar.set_running(true)
		_on_play_toggled(true)

## Open the file in the computer's plain text editor for everyone to read.
func _on_read_file_as_text() -> void:
	if not _require_saved_file():
		return
	var path := ProjectSettings.globalize_path(_store.current_path)
	if OS.has_feature("macos"):
		OS.create_process("/usr/bin/open", ["-t", path])
	elif OS.has_feature("windows"):
		if OS.create_process("notepad.exe", [path.replace("/", "\\")]) == -1:
			_control_bar.set_status("Notepad could not be opened.")
	else:
		OS.shell_open(path)

func _on_show_file_in_folder() -> void:
	if _require_saved_file():
		OS.shell_show_in_file_manager(ProjectSettings.globalize_path(_store.current_path))

## Give the player their own copy of the open file; used in a web browser.
func _on_download_file() -> void:
	if not _require_saved_file():
		return
	var error := PixelDrawingDownload.start(_store.current_path)
	_control_bar.set_status(error if not error.is_empty() else "Downloaded %s" % _store.current_name())

func _require_saved_file() -> bool:
	if not _store.has_file():
		_control_bar.set_status("Nothing is saved yet. Draw something first!")
		return false
	return true
