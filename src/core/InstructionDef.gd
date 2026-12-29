class_name InstructionDef
extends RefCounted

## Central catalogue describing every instruction the machine understands.
## Keeping all per-opcode metadata (display name, colour, whether it needs an
## operand or a jump target) in one place means the UI and the VM never disagree
## about how an instruction behaves.

## The complete set of opcodes available in the game.
enum Op {
	INBOX,        ## Grab the next value from the inbox into the worker's hands.
	OUTBOX,       ## Drop the held value onto the outbox.
	COPYFROM,     ## Copy a value from a memory tile into the worker's hands.
	COPYTO,       ## Copy the held value onto a memory tile.
	ADD,          ## Add a memory tile's value to the held value.
	SUB,          ## Subtract a memory tile's value from the held value.
	BUMP_UP,      ## Increment a memory tile by one; the result ends up in hands.
	BUMP_DOWN,    ## Decrement a memory tile by one; the result ends up in hands.
	JUMP,         ## Unconditionally continue from another instruction.
	JUMP_IF_ZERO, ## Jump only when the held value equals zero.
	JUMP_IF_NEG,  ## Jump only when the held value is negative.
	# --- Snake mode (see src/snake). Appended so saved integer opcodes stay stable.
	TICK,         ## "wait": pause for the stepper's time, clearing the key latch (a game tick).
	JUMP_IF,      ## Jump when a chosen game condition holds (key pressed / head on tile).
	FACE,         ## Point the snake in a chosen direction.
	MOVE,         ## Read a direction key from Snake memory and move one cell.
	EAT,          ## Eat the food under the head: score and spawn new food.
	GAME_OVER,    ## End the game and show the score.
	WRITE,        ## Snake: put a chosen number into a memory slot.
	FACE_FROM,    ## Snake: face the direction stored in a memory slot.
	KEY_PRESS,    ## Snake: copy the latest pressed key into a memory slot.
	IF,           ## Snake: execute the enclosed commands when the condition holds.
	END_IF,       ## Structural closing brace; created with IF.
	GROW,         ## Snake: keep one extra tail cell on the next move.
	SHIELD,       ## Snake: pick up the shield power-up under the head (its effect is the student's code).
	WRAP,         ## Snake: bring a head that left the board back in from the opposite edge.
	IF_ABOVE_ZERO, ## Snake: execute the enclosed commands when a memory slot holds more than 0.
	CHIME,        ## Snake: play a short happy sound.
	BOOM,         ## Snake: play a low crash sound.
	# --- Pixel editor mode (see src/pixel).
	GRID,         ## Pixel: make the drawing grid, bringing the saved picture back.
	ADD_COLOR,    ## Pixel: put a colour in the next palette memory slot.
	IF_CLICK,     ## Pixel: execute the enclosed commands when the click landed on the chosen target.
	PICK_COLOR,   ## Pixel: copy the clicked palette colour into the brush memory.
	PAINT,        ## Pixel: colour the clicked cell with the brush.
	SAVE,         ## Pixel: write the drawing to its .saksm file.
	LOOP,         ## Pixel: shown as "wait". Hold for a mouse click, then continue from the target line.
	READ_MOUSE,   ## Pixel: copy where the click was into the X and Y mouse memory.
}

## How an instruction consumes its operand, used by the UI to decide what kind
## of editing affordance to show next to the block.
enum OperandKind {
	NONE,    ## No operand (e.g. inbox / outbox).
	ADDRESS, ## A memory tile index, cycled by clicking the operand chip.
	JUMP,    ## A target instruction, chosen by the jump-target picker.
}

## A second, independent operand slot. A jump can carry one of these on top of
## its target (e.g. "jump if [key ←] -> 07"), which the address/jump
## OperandKind above cannot express. Stored in Instruction.param as an int.
enum ParamKind {
	NONE,    ## No extra parameter.
	CHOICE,  ## An index into choices_for(op); picked from an icon menu.
	STEPPER, ## A number nudged with -/+ buttons (see stepper_range_for).
	STEPPER_XY, ## Two such numbers: X in Instruction.param, Y in Instruction.param_y.
}

## Snake "jump if" conditions, in menu order. Values are the Instruction.param
## the chip stores, so reordering this enum would silently change saved programs.
enum Condition {
	KEY_LEFT, KEY_UP, KEY_RIGHT, KEY_DOWN, ## The arrow key was pressed since the last tick.
	ON_FOOD,  ## The head sits on the food.
	ON_TAIL,  ## The head ran into the snake's own body.
	ON_WALL,  ## The head left the grid.
	ON_POWER_UP, ## The head sits on the power-up.
}

## Snake headings, in menu order (also the Instruction.param for FACE).
enum Direction { LEFT, UP, RIGHT, DOWN }

## What a mouse click can land on in the pixel editor (the Instruction.param
## for IF_CLICK, in menu order).
enum ClickTarget { PALETTE, GRID }

## Grid sizes the GRID block steps through, for X and Y alike, in cells.
const GRID_STEPPER_STEP := 4
const GRID_STEPPER_DEFAULT := 16

## Stepper values are stored as integer tenths of a second so save files stay
## all-int and repeated +/- presses never drift.
const TICK_STEPPER_MIN := 1
const TICK_STEPPER_MAX := 30
const TICK_STEPPER_STEP := 1
const TICK_STEPPER_DEFAULT := 5

## Palette colours echo the original game: green for inbox, teal for outbox,
## salmon for memory moves, orange for arithmetic, blue/lavender for control
## flow. Inbox and outbox split the I/O family by hue so an input and an output
## station never read the same at a glance.
const COLOR_IO := "#7DA33B"
const COLOR_OUTBOX := "#3E9E96"
const COLOR_MEMORY := "#C76B5A"
const COLOR_MATH := "#D98E3B"
const COLOR_JUMP := "#7B86C4"
## Snake families: violet for the clock, mint for snake actions, rose for the end.
const COLOR_TICK := "#9B6BC9"
const COLOR_SNAKE := "#3FA37A"
const COLOR_END := "#B9485C"
## Gold for the sound blocks, so noise-makers stand apart from snake actions.
const COLOR_SOUND := "#C9A227"

## Tag on a choice that only makes sense on boards with a power-up; ChoiceChip
## hides tagged choices unless the level enables them.
const CHOICE_TAG := "tag"
const CHOICE_TAG_POWER_UP := "power_up"

## The family glyph shown alongside a command so the action reads at a glance:
## arrows for I/O, vertical arrows for memory, +/- for math, the hook for jump.
## The UI renders this glyph in its own, larger label (see InstructionBlock),
## so it is kept separate from the command word here.
static func glyph_for(op: Op) -> String:
	match op:
		Op.INBOX: return "\u2192"        # ->
		Op.OUTBOX: return "\u2192"       # ->
		Op.COPYFROM: return "\u2193"     # down, onto the floor
		Op.COPYTO: return "\u2191"       # up, off the floor
		Op.ADD: return "+"
		Op.SUB: return "\u2212"          # minus
		Op.BUMP_UP: return "\u25B2"      # up triangle
		Op.BUMP_DOWN: return "\u25BC"    # down triangle
		Op.WRITE: return "\u2191"
		Op.FACE_FROM: return "\u2193"
		Op.JUMP, Op.JUMP_IF_ZERO, Op.JUMP_IF_NEG, Op.JUMP_IF: return "\u21B4"  # hook
	return ""

## SF Symbol drawn in place of the text glyph when non-empty. Snake commands
## lean on icons so young players can read a block without the word.
static func icon_for(op: Op) -> String:
	match op:
		Op.TICK: return "timer"
		Op.JUMP_IF: return "arrow.turn.down.right"
		# The theme font has no hook arrow. Desktops borrow one from a system
		# font, but a web page cannot, so it draws the same shape as a picture.
		Op.JUMP, Op.JUMP_IF_ZERO, Op.JUMP_IF_NEG: return "arrow.turn.right.down" if OS.has_feature("web") else ""
		Op.FACE: return "location.north.fill"
		Op.MOVE: return ""
		Op.EAT: return "fork.knife"
		Op.GROW: return "scribble"
		Op.GAME_OVER: return "flag.checkered"
		Op.SHIELD: return "shield.fill"
		Op.WRAP: return "arrow.left.arrow.right"
		Op.CHIME: return "music.note"
		Op.BOOM: return "burst.fill"
		Op.GRID: return "squareshape.split.3x3"
		Op.ADD_COLOR: return "paintpalette.fill"
		Op.PICK_COLOR: return "eyedropper"
		Op.PAINT: return "paintbrush.fill"
		Op.SAVE: return "square.and.arrow.down.fill"
		Op.LOOP: return "repeat"
		Op.READ_MOUSE: return "computermouse.fill"
	return ""

## The command word, lowercase one-words matching the design system's style.
static func word_for(op: Op) -> String:
	match op:
		Op.INBOX: return "inbox"
		Op.OUTBOX: return "outbox"
		Op.COPYFROM: return "copyfrom"
		Op.COPYTO: return "copyto"
		Op.ADD: return "add"
		Op.SUB: return "sub"
		Op.BUMP_UP: return "bump+"
		Op.BUMP_DOWN: return "bump-"
		Op.JUMP: return "jump"
		Op.JUMP_IF_ZERO: return "jump =0"
		Op.JUMP_IF_NEG: return "jump <0"
		Op.TICK: return "wait"
		Op.JUMP_IF: return "jump if"
		Op.IF: return "if"
		Op.END_IF: return ""
		Op.FACE: return "face"
		Op.MOVE: return "move"
		Op.EAT: return "eat"
		Op.GROW: return "grow"
		Op.GAME_OVER: return "game over"
		Op.WRITE: return "write"
		Op.FACE_FROM: return "face from"
		Op.KEY_PRESS: return "key press"
		Op.SHIELD: return "shield"
		Op.WRAP: return "wrap"
		Op.IF_ABOVE_ZERO: return "if"
		Op.CHIME: return "chime"
		Op.BOOM: return "boom"
		Op.GRID: return "grid"
		Op.ADD_COLOR: return "add color"
		Op.IF_CLICK: return "if click on"
		Op.PICK_COLOR: return "pick color"
		Op.PAINT: return "paint"
		Op.SAVE: return "save"
		Op.LOOP: return "wait"
		Op.READ_MOUSE: return "read mouse"
	return "?"

## Whether the glyph precedes the word. Outbox trails its arrow ("outbox ->")
## to suggest a value leaving; every other command leads with its glyph.
static func glyph_leads(op: Op) -> bool:
	return op != Op.OUTBOX

## Combined single-string label (glyph + word). Used for debug / headless text;
## the interactive UI builds the two parts separately so it can size the glyph.
static func label_for(op: Op) -> String:
	if glyph_leads(op):
		return glyph_for(op) + " " + word_for(op)
	return word_for(op) + " " + glyph_for(op)

## Block fill colour for an opcode, grouped by behaviour family.
static func color_for(op: Op) -> Color:
	match op:
		Op.INBOX:
			return Color.html(COLOR_IO)
		Op.OUTBOX, Op.SAVE:
			return Color.html(COLOR_OUTBOX)
		Op.COPYFROM, Op.COPYTO, Op.WRITE, Op.FACE_FROM, Op.KEY_PRESS, Op.ADD_COLOR, Op.PICK_COLOR, Op.READ_MOUSE:
			return Color.html(COLOR_MEMORY)
		Op.ADD, Op.SUB, Op.BUMP_UP, Op.BUMP_DOWN:
			return Color.html(COLOR_MATH)
		Op.JUMP, Op.JUMP_IF_ZERO, Op.JUMP_IF_NEG, Op.JUMP_IF, Op.IF, Op.IF_ABOVE_ZERO, Op.IF_CLICK, Op.END_IF:
			return Color.html(COLOR_JUMP)
		Op.TICK, Op.LOOP:
			return Color.html(COLOR_TICK)
		Op.FACE, Op.MOVE, Op.EAT, Op.GROW, Op.SHIELD, Op.WRAP, Op.PAINT, Op.GRID:
			return Color.html(COLOR_SNAKE)
		Op.CHIME, Op.BOOM:
			return Color.html(COLOR_SOUND)
		Op.GAME_OVER:
			return Color.html(COLOR_END)
	return Color.WHITE

## One-line explanation shown as a hover tooltip on a command block, so players
## can learn what each instruction does without leaving the editor.
static func tooltip_for(op: Op) -> String:
	match op:
		Op.INBOX:
			return "inbox\nGrab the next value from the IN tray into your hands."
		Op.OUTBOX:
			return "outbox\nDrop the value in your hands onto the OUT tray."
		Op.COPYFROM:
			return "copyfrom [tile]\nCopy the tile's value into your hands. The tile keeps its value.\nClick the number to choose the tile."
		Op.COPYTO:
			return "copyto [tile]\nCopy the value in your hands onto a tile. You keep holding it.\nClick the number to choose the tile."
		Op.ADD:
			return "add [tile]\nAdd the tile's value to the value in your hands."
		Op.SUB:
			return "sub [tile]\nSubtract the tile's value from the value in your hands."
		Op.BUMP_UP:
			return "bump+ [tile]\nAdd 1 to this memory tile. In Snake, using another slot makes it visible."
		Op.BUMP_DOWN:
			return "bump- [tile]\nSubtract 1 from this memory tile."
		Op.JUMP:
			return "jump\nAlways continue from the target line.\nClick the arrow to choose the target."
		Op.JUMP_IF_ZERO:
			return "jump =0\nJump to the target line only if the held value is zero."
		Op.JUMP_IF_NEG:
			return "jump <0\nJump to the target line only if the held value is negative."
		Op.TICK:
			return "wait [time] ->\nStay on this line for the full shown time, then go to the arrow's target.\nKeys pressed during WAIT are available to KEY PRESS.\nUse - and + to change the time. With no target, continue to the next line."
		Op.IF:
			return "if [condition]\nRun the commands inside the brace only when this condition is true.\nDrop commands above the closing brace to put them inside. Drag the header to move the whole block."
		Op.END_IF:
			return "End of IF. Drop above this bar to add a command inside; drop below it to continue outside."
		Op.JUMP_IF:
			return "jump if [condition]\nJump to the target line only if the condition is true right now.\nClick the picture to choose: an arrow key, or what the head is on."
		Op.FACE:
			return "face [direction]\nTurn the snake to face that way. It cannot turn straight back on itself."
		Op.MOVE:
			return "move [slot] [key]\nRead the key shown in this memory slot. An arrow key turns and moves the snake; another character stays visible but does not move it."
		Op.EAT:
			return "eat\nEat the food under the head: +1 score and new food appears. Use GROW to lengthen the tail."
		Op.GROW:
			return "grow\nKeep one extra tail cell on the next MOVE. Each GROW adds one cell."
		Op.GAME_OVER:
			return "game over\nStop the game and show the final score."
		Op.WRITE:
			return "write [number] [slot]\nPut a number into a memory slot. In Snake, only a recorded arrow key steers MOVE."
		Op.FACE_FROM:
			return "face from [slot]\nTurn using the direction stored in this memory slot."
		Op.KEY_PRESS:
			return "key press [slot]\nStart recording every printable or arrow key in this memory slot, even during WAIT. A key pressed earlier is copied here when this line runs."
		Op.SHIELD:
			return "shield\nPick up the shield power-up under the head. A new one appears somewhere else.\nThe shield only works if your program remembers it: WRITE a number into a slot."
		Op.WRAP:
			return "wrap\nIf the head has gone past a wall, bring it back in from the opposite side.\nDoes nothing while the head is still on the board."
		Op.IF_ABOVE_ZERO:
			return "if [slot] > 0\nRun the commands inside the brace only when this memory slot holds a number bigger than 0.\nClick the number to choose the slot."
		Op.CHIME:
			return "chime\nPlay a short happy sound."
		Op.BOOM:
			return "boom\nPlay a low crash sound."
		Op.GRID:
			return "grid [X] [Y]\nMake a grid of cells to draw on. If there is a saved drawing, it comes back.\nX is how many cells go across, Y is how many go down. Use - and + to change them."
		Op.ADD_COLOR:
			return "add color [color]\nPut a color in the next free slot of the palette memory.\nClick the color to choose another one."
		Op.IF_CLICK:
			return "if click on [place]\nRun the commands inside the brace only when the place in the mouse memory X and Y is on the palette or the grid.\nClick the picture to choose."
		Op.PICK_COLOR:
			return "pick color\nCopy the palette color in the mouse memory into the brush memory."
		Op.PAINT:
			return "paint\nColor the cell at X, Y with the color in the brush memory."
		Op.SAVE:
			return "save\nWrite the drawing into its .saksm file."
		Op.LOOP:
			return "wait ->\nStay on this line until the mouse clicks, then go back to the arrow's target.\nUse READ MOUSE there to find out where the click was."
		Op.READ_MOUSE:
			return "read mouse\nPut the place of the last click into the mouse memory.\nOn the grid, X is the column and Y is the row, counting from 0. On the palette, X is the color's slot and Y is empty."
	return ""

## What kind of operand (if any) this opcode carries.
static func operand_kind_for(op: Op) -> OperandKind:
	match op:
		Op.COPYFROM, Op.COPYTO, Op.ADD, Op.SUB, Op.BUMP_UP, Op.BUMP_DOWN, Op.WRITE, Op.FACE_FROM, Op.KEY_PRESS, Op.MOVE, Op.IF_ABOVE_ZERO:
			return OperandKind.ADDRESS
		Op.JUMP, Op.JUMP_IF_ZERO, Op.JUMP_IF_NEG, Op.JUMP_IF, Op.LOOP:
			return OperandKind.JUMP
		Op.TICK:
			# The clock closes its own loop: it pauses, then continues from its
			# target line, so one block is the whole game tick. An unset target
			# falls through to the next line (see SnakeVM._exec_tick), which is
			# what every program saved before the target existed does.
			return OperandKind.JUMP
	return OperandKind.NONE

## Whether this opcode opens a brace that END_IF closes. Every brace-aware
## piece (Program, the list's silhouette, the VM) asks here, so a new brace
## command only has to be added once.
static func opens_brace(op: Op) -> bool:
	return op == Op.IF or op == Op.IF_ABOVE_ZERO or op == Op.IF_CLICK

## What kind of extra parameter (if any) this opcode carries.
static func param_kind_for(op: Op) -> ParamKind:
	match op:
		Op.TICK, Op.WRITE:
			return ParamKind.STEPPER
		Op.GRID:
			return ParamKind.STEPPER_XY
		Op.JUMP_IF, Op.IF, Op.FACE, Op.IF_CLICK, Op.ADD_COLOR:
			return ParamKind.CHOICE
	return ParamKind.NONE

## Menu entries for a CHOICE parameter: [{"icon": sf_symbol, "label": text}, ...].
## The array index is the value stored in Instruction.param.
static func choices_for(op: Op) -> Array[Dictionary]:
	match op:
		Op.JUMP_IF, Op.IF:
			return [
				{"icon": "arrow.left.square.fill", "label": "key left"},
				{"icon": "arrow.up.square.fill", "label": "key up"},
				{"icon": "arrow.right.square.fill", "label": "key right"},
				{"icon": "arrow.down.square.fill", "label": "key down"},
				{"icon": "carrot.fill", "label": "on food"},
				{"icon": "ellipsis", "label": "on tail"},
				{"icon": "rectangle.split.3x3", "label": "on wall"},
				{"icon": "bolt.fill", "label": "on power-up", CHOICE_TAG: CHOICE_TAG_POWER_UP},
			]
		Op.FACE:
			return [
				{"icon": "arrow.left", "label": "left"},
				{"icon": "arrow.up", "label": "up"},
				{"icon": "arrow.right", "label": "right"},
				{"icon": "arrow.down", "label": "down"},
			]
		Op.IF_CLICK:
			return [
				{"icon": "paintpalette.fill", "label": "palette"},
				{"icon": "squareshape.split.3x3", "label": "grid"},
			]
		Op.ADD_COLOR:
			return PixelColors.LIST
	return []

## Inclusive [min, max, step] for a STEPPER parameter, in the op's own units
## (tenths of a second for tick).
static func stepper_range_for(op: Op) -> Vector3i:
	match op:
		Op.TICK:
			return Vector3i(TICK_STEPPER_MIN, TICK_STEPPER_MAX, TICK_STEPPER_STEP)
		Op.WRITE:
			return Vector3i(-9, 99, 1)
		Op.GRID:
			return Vector3i(PixelDrawing.MIN_SIZE, PixelDrawing.MAX_SIZE, GRID_STEPPER_STEP)
	return Vector3i(0, 0, 1)

## Starting parameter for a freshly placed block.
static func default_param_for(op: Op) -> int:
	match op:
		Op.TICK:
			return TICK_STEPPER_DEFAULT
		Op.WRITE:
			return 0
		Op.IF:
			return Condition.ON_FOOD
		Op.FACE:
			return Direction.RIGHT
		Op.GRID:
			return GRID_STEPPER_DEFAULT
	return 0

## Human-readable form of a parameter, used for stepper chips and debug text.
static func param_text_for(op: Op, param: int) -> String:
	match param_kind_for(op):
		ParamKind.STEPPER, ParamKind.STEPPER_XY:
			return "%.1fs" % (param / 10.0) if op == Op.TICK else str(param)
		ParamKind.CHOICE:
			var choices := choices_for(op)
			if param >= 0 and param < choices.size():
				return String(choices[param]["label"])
			return "?"
	return ""
