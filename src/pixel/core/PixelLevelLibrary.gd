class_name PixelLevelLibrary
extends RefCounted

## The pixel editor lessons, in order.

const STARTER_GRID_SIZE := 16
const STARTER_COLORS: Array[int] = [
	PixelColors.Pick.BLACK,
	PixelColors.Pick.RED,
	PixelColors.Pick.ORANGE,
	PixelColors.Pick.YELLOW,
	PixelColors.Pick.GREEN,
	PixelColors.Pick.BLUE,
	PixelColors.Pick.ERASER,
]

static func all_levels() -> Array[Level]:
	return [pixel_editor()] as Array[Level]

## The finished editor, ready to draw with and to read line by line.
static func pixel_editor() -> PixelLevel:
	var level := PixelLevel.new()
	level.title = "Pixel Editor"
	level.briefing = (
		"Press RUN, pick a color and draw! The blocks on the right are the whole program.\n\n"
		+ "GRID and ADD COLOR run once to set things up. WAIT stays put until you click, then jumps back up. "
		+ "READ MOUSE puts the place of the click into X and Y. IF CLICK ON checks if that place is on the palette or the grid. PICK COLOR copies a palette color into the brush. "
		+ "PAINT colors the cell at X, Y with the brush. SAVE writes the drawing to its file. "
		+ "Press STEP instead of RUN to watch one block at a time."
	)
	level.palette = [
		InstructionDef.Op.GRID,
		InstructionDef.Op.ADD_COLOR,
		InstructionDef.Op.READ_MOUSE,
		InstructionDef.Op.IF_CLICK,
		InstructionDef.Op.PICK_COLOR,
		InstructionDef.Op.PAINT,
		InstructionDef.Op.SAVE,
		InstructionDef.Op.LOOP,
	] as Array[InstructionDef.Op]
	level.starter_program = _full_editor_program
	return level

static func _full_editor_program() -> Program:
	var program := Program.new()
	_add(program, InstructionDef.Op.GRID, STARTER_GRID_SIZE)
	for color in STARTER_COLORS:
		_add(program, InstructionDef.Op.ADD_COLOR, color)
	var loop_start := _add(program, InstructionDef.Op.READ_MOUSE)
	_add(program, InstructionDef.Op.IF_CLICK, InstructionDef.ClickTarget.PALETTE)
	_add(program, InstructionDef.Op.PICK_COLOR)
	_add(program, InstructionDef.Op.END_IF)
	_add(program, InstructionDef.Op.IF_CLICK, InstructionDef.ClickTarget.GRID)
	_add(program, InstructionDef.Op.PAINT)
	_add(program, InstructionDef.Op.SAVE)
	_add(program, InstructionDef.Op.END_IF)
	var loop := _add(program, InstructionDef.Op.LOOP)
	loop.jump_target_id = loop_start.id
	return program

static func _add(program: Program, op: InstructionDef.Op, param: int = 0) -> Instruction:
	var instruction := Instruction.new(op)
	instruction.param = param
	program.add(instruction)
	return instruction
