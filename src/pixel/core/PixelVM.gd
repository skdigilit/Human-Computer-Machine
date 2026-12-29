class_name PixelVM
extends VM

## Runs a pixel editor program over a PixelEditorState. It never touches files
## or nodes: the saved picture is handed in, and SAVE only asks for a write.

var state: PixelEditorState
## The picture from the current file; null when there is none yet.
var _saved_drawing: PixelDrawing = null
## Why the current file could not be read, or "" when it is fine.
var _saved_error: String = ""
## Makes the picture a new drawing starts with, given the grid size.
var _make_new_drawing: Callable
## Colour for the cells a bigger grid adds.
var _blank_color: String = PixelColors.EMPTY

func _init(level: Level, program: Program, saved_drawing: PixelDrawing = null, saved_error: String = "", make_new_drawing: Callable = PixelDrawing.new, blank_color: String = PixelColors.EMPTY) -> void:
	super(level, program)
	_saved_drawing = saved_drawing
	_saved_error = saved_error
	_make_new_drawing = make_new_drawing
	_blank_color = blank_color

func reset() -> void:
	super.reset()
	state = PixelEditorState.new()

func step() -> StepAction:
	var action := PixelStepAction.new()
	action.state = state
	if is_finished():
		return _finish(action, false, "The program ended. Add WAIT at the bottom so it keeps checking the mouse.")

	steps_taken += 1
	var inst := _program.instructions[pc]
	action.op = inst.op
	action.line_index = pc

	match inst.op:
		InstructionDef.Op.GRID:
			_exec_grid(action, Vector2i(inst.param, inst.param_y))
		InstructionDef.Op.ADD_COLOR:
			_exec_add_color(action, inst.param)
		InstructionDef.Op.READ_MOUSE:
			state.click = state.unread_click
		InstructionDef.Op.IF_CLICK:
			_exec_if_click(action, inst.param)
		InstructionDef.Op.END_IF:
			pass
		InstructionDef.Op.PICK_COLOR:
			_exec_pick_color(action)
		InstructionDef.Op.PAINT:
			_exec_paint(action)
		InstructionDef.Op.SAVE:
			_exec_save(action)
		InstructionDef.Op.LOOP:
			_exec_loop(action, inst)
		_:
			_finish(action, false, "That command doesn't work in the Pixel Editor.")

	if not action.halted and not inst.is_jump():
		pc += 1
	return action

## Called once the click that LOOP was waiting for has arrived.
func complete_loop(click: PixelClick) -> void:
	state.unread_click = click
	pc = _program.index_of_id(_program.instructions[pc].jump_target_id)

# --- Opcode handlers ----------------------------------------------------------

## Make the grid, bringing the saved picture back. A picture too big for the
## new grid is never cropped: a fresh file is started and the old one stays.
func _exec_grid(action: PixelStepAction, size: Vector2i) -> void:
	if not _saved_error.is_empty():
		_finish(action, false, _saved_error)
		return
	var existing := state.drawing if state.drawing != null else _saved_drawing
	if existing == null:
		state.drawing = _make_new_drawing.call(size)
	elif existing.fits_in(size, _blank_color):
		state.drawing = existing.resized(size, _blank_color)
	else:
		state.drawing = _make_new_drawing.call(size)
		action.new_file_requested = true
		action.hint = "The old drawing is too big for this grid, so here is a new one. The old file is safe."

func _exec_add_color(action: PixelStepAction, color: int) -> void:
	if state.palette.size() >= PixelEditorState.MAX_PALETTE:
		_finish(action, false, "The palette is full. It has room for %d colors." % PixelEditorState.MAX_PALETTE)
		return
	state.palette.append(color)

func _exec_if_click(action: PixelStepAction, target: int) -> void:
	var closing := _program.matching_end_if(pc)
	if closing < 0:
		_finish(action, false, "This IF is missing its closing brace.")
	elif not _clicked_on(target):
		pc = closing

func _exec_pick_color(action: PixelStepAction) -> void:
	if not _clicked_on(InstructionDef.ClickTarget.PALETTE):
		_finish(action, false, "No palette color was clicked. Put PICK COLOR inside IF CLICK ON [palette].")
		return
	state.brush = state.palette[state.click.slot]

func _exec_paint(action: PixelStepAction) -> void:
	if not _clicked_on(InstructionDef.ClickTarget.GRID):
		_finish(action, false, "No grid cell was clicked. Put PAINT inside IF CLICK ON [grid].")
	elif state.brush == PixelEditorState.NO_BRUSH:
		action.hint = "The brush is empty. Pick a color first!"
	else:
		state.drawing.paint(state.click.cell, PixelColors.hex_at(state.brush))

func _exec_save(action: PixelStepAction) -> void:
	if state.drawing == null:
		_finish(action, false, "There is no drawing to save yet. Add GRID at the top.")
		return
	action.save_requested = true

func _exec_loop(action: PixelStepAction, inst: Instruction) -> void:
	if _program.index_of_id(inst.jump_target_id) < 0:
		_finish(action, false, "WAIT doesn't know where to go. Drag its arrow to a line.")
		return
	action.waits_for_mouse = true
	if not _reads_mouse():
		action.hint = "There was a click, but nothing read it. Add READ MOUSE where WAIT jumps to."

func _reads_mouse() -> bool:
	for instruction in _program.instructions:
		if instruction.op == InstructionDef.Op.READ_MOUSE:
			return true
	return false

## Looks only at the mouse memory, so a click counts once READ MOUSE stored it.
func _clicked_on(target: int) -> bool:
	return state.click != null and state.click.target == target
