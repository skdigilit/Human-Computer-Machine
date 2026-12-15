class_name SnakeLevelLibrary
extends RefCounted

## Factory of the Snake mode levels. Each level unlocks a little more of the
## palette so the full game is built up one idea at a time: loop, steer, eat,
## then survive. Briefings follow the office convention — text before the
## first blank line is the task, the rest is the hint.

const CORE_PALETTE: Array[InstructionDef.Op] = [
	InstructionDef.Op.TICK,
	InstructionDef.Op.MOVE,
	InstructionDef.Op.JUMP,
]

static func _with_memory(level: SnakeLevel) -> SnakeLevel:
	level.memory_size = 3
	level.initial_memory = {0: KEY_RIGHT, 1: 0, 2: 0}
	return level

## The core loop commands plus `extra`, as a typed array (Array + Array drops
## the element type, which Level.palette rejects).
static func _palette(extra: Array[InstructionDef.Op]) -> Array[InstructionDef.Op]:
	var ops: Array[InstructionDef.Op] = CORE_PALETTE.duplicate()
	ops.append_array(extra)
	return ops

static func slither() -> SnakeLevel:
	var level := SnakeLevel.new()
	level.title = "Slither"
	level.briefing = (
		"Make the snake move by itself. Give each move a fixed WAIT.\n\n"
		+ "[0] starts with the RIGHT arrow. Try MOVE [0], then WAIT 0.5s -> MOVE.\n"
		+ "WRITE and BUMP can change the value in another slot like [1]; it appears when you use it.\n\n"
		+ "Hitting the wall is fine for this first lesson."
	)
	level.target_score = 0
	level.food_seed = 11
	level.palette = _palette([InstructionDef.Op.WRITE, InstructionDef.Op.BUMP_UP, InstructionDef.Op.BUMP_DOWN] as Array[InstructionDef.Op])
	return _with_memory(level)

static func steer() -> SnakeLevel:
	var level := SnakeLevel.new()
	level.title = "Steer"
	level.briefing = (
		"Turn the snake with the ARROW KEYS. Eat 1 food to finish.\n\n"
		+ "KEY PRESS [0] starts recording every key into [0], even during WAIT.\n"
		+ "Try KEY PRESS [0] -> WAIT -> MOVE [0] -> JUMP back to WAIT. MOVE shows the key it reads.\n"
		+ "A letter is stored too, but only an arrow key steers the snake. Put EAT and GROW inside IF [food] to eat and lengthen the tail.\n"
		+ "[1] keeps count of each one you eat."
	)
	level.target_score = 1
	level.food_seed = 23
	level.palette = _palette([
		InstructionDef.Op.IF,
		InstructionDef.Op.KEY_PRESS,
		InstructionDef.Op.WRITE,
		InstructionDef.Op.BUMP_UP,
		InstructionDef.Op.BUMP_DOWN,
		InstructionDef.Op.EAT,
		InstructionDef.Op.GROW,
	] as Array[InstructionDef.Op])
	_with_memory(level)
	level.memory_size = 3
	level.food_count_slot = 1
	return level

static func snack_time() -> SnakeLevel:
	var level := SnakeLevel.new()
	level.title = "Snack Time"
	level.briefing = (
		"Eat 5 food and grow the snake's tail after each one.\n\n"
		+ "Only EAT when the head is on food, or the machine stops.\n"
		+ "Shape: KEY PRESS [0], WAIT, MOVE [0], check for food, then loop back to WAIT.\n"
		+ "Put EAT, then GROW inside an IF [food] brace. Commands inside run only when the condition is true.\n"
		+ "[1] keeps count of each one you eat."
	)
	level.target_score = 5
	level.food_seed = 37
	level.palette = _palette([
		InstructionDef.Op.IF,
		InstructionDef.Op.KEY_PRESS,
		InstructionDef.Op.WRITE,
		InstructionDef.Op.BUMP_UP,
		InstructionDef.Op.BUMP_DOWN,
		InstructionDef.Op.EAT,
		InstructionDef.Op.GROW,
	] as Array[InstructionDef.Op])
	_with_memory(level)
	level.memory_size = 3
	level.food_count_slot = 1
	return level

static func walls_and_tail() -> SnakeLevel:
	var level := SnakeLevel.new()
	level.title = "Walls & Tail"
	level.briefing = (
		"Now the game must END properly. Hitting the wall or your own tail is GAME OVER. Eat 8 food.\n\n"
		+ "Right after MOVE, add IF [wall] and IF [tail], each with GAME OVER inside its brace.\n"
		+ "Check for food after those. Use EAT, then GROW inside IF [food]. [1] keeps count of each one you eat."
	)
	level.target_score = 8
	level.food_seed = 51
	level.palette = _palette([
		InstructionDef.Op.IF,
		InstructionDef.Op.KEY_PRESS,
		InstructionDef.Op.WRITE,
		InstructionDef.Op.BUMP_UP,
		InstructionDef.Op.BUMP_DOWN,
		InstructionDef.Op.EAT,
		InstructionDef.Op.GROW,
		InstructionDef.Op.GAME_OVER,
	] as Array[InstructionDef.Op])
	_with_memory(level)
	level.memory_size = 3
	level.food_count_slot = 1
	return level

static func full_snake() -> SnakeLevel:
	var level := SnakeLevel.new()
	level.title = "Full Snake"
	level.briefing = (
		"Eat 15 food without crashing. Program the snake to get faster with every food it eats.\n\n"
		+ "[1] starts at 1. Each WAIT lasts its chosen time divided by [1]: 2 means twice as fast, 3 means three times as fast.\n"
		+ "Use EAT, GROW, then BUMP+ [1] inside IF [food]. Keep the speed at 1 or more.\n"
		+ "[2] keeps count of each one you eat.\n"
		+ "(Programmers call one wait-and-move a \"tick\" of the game.)"
	)
	level.target_score = 15
	level.food_seed = 73
	level.palette = _palette([
		InstructionDef.Op.IF,
		InstructionDef.Op.KEY_PRESS,
		InstructionDef.Op.WRITE,
		InstructionDef.Op.BUMP_UP,
		InstructionDef.Op.BUMP_DOWN,
		InstructionDef.Op.EAT,
		InstructionDef.Op.GROW,
		InstructionDef.Op.GAME_OVER,
	] as Array[InstructionDef.Op])
	_with_memory(level)
	level.memory_size = 4
	level.wait_scale_slot = 1
	level.initial_memory[1] = 1
	level.food_count_slot = 2
	level.initial_memory[3] = 0
	return level

## Shared setup for the power-up levels: the Walls & Tail toolkit plus the
## power-up commands, the slot-check brace and the two sound commands.
## [0] holds the key, [1] counts food, [2] is free for the student's shield
## and [3] sets every WAIT's time: its value ÷ 10 seconds.
static func _power_up_level() -> SnakeLevel:
	var level := SnakeLevel.new()
	level.has_power_up = true
	level.palette = _palette([
		InstructionDef.Op.IF,
		InstructionDef.Op.IF_ABOVE_ZERO,
		InstructionDef.Op.KEY_PRESS,
		InstructionDef.Op.WRITE,
		InstructionDef.Op.BUMP_UP,
		InstructionDef.Op.BUMP_DOWN,
		InstructionDef.Op.EAT,
		InstructionDef.Op.GROW,
		InstructionDef.Op.SHIELD,
		InstructionDef.Op.WRAP,
		InstructionDef.Op.GAME_OVER,
		InstructionDef.Op.CHIME,
		InstructionDef.Op.BOOM,
	] as Array[InstructionDef.Op])
	_with_memory(level)
	level.memory_size = 4
	level.food_count_slot = 1
	level.wait_time_slot = 3
	level.initial_memory[3] = 20
	return level

## The power-up only appears and moves; the shield it gives is the student's
## code: remember it in a slot, then WRAP instead of crashing while it is set.
static func shield_up() -> SnakeLevel:
	var level := _power_up_level()
	level.title = "Shield Up"
	level.briefing = (
		"Grab the lightning power-up to get a SHIELD. With the shield, hitting a wall is safe: the snake comes back in from the other side. Eat 16 food.\n\n"
		+ "The machine only moves the power-up when you pick it up with SHIELD. Your program has to remember the shield.\n"
		+ "Inside IF [power-up], put SHIELD, then WRITE 1 [2]. Now 1 in [2] means \"shield on\".\n"
		+ "Right after MOVE, add IF [2] > 0 with WRAP inside. WRAP brings a head that went past a wall back in on the opposite side.\n"
		+ "Then IF [wall] with GAME OVER catches a crash when there is no shield. Keep IF [tail] and IF [food] too.\n"
		+ "Try CHIME when you eat or pick up a shield, and BOOM just before GAME OVER.\n"
		+ "WAIT now takes its time from [3]: [3] ÷ 10 seconds. [3] starts at 20, so each WAIT lasts 2s."
	)
	level.target_score = 16
	level.food_seed = 89
	return level

## Same board, but the shield must wear off: the slot becomes a countdown of
## moves that the student's loop ticks down to 0.
static func shield_timer() -> SnakeLevel:
	var level := _power_up_level()
	level.title = "Shield Timer"
	level.briefing = (
		"Now the shield runs out 15 moves after you pick it up. Eat 16 food.\n\n"
		+ "Use [2] as a countdown: SHIELD, then WRITE 15 [2]. [2] is the number of moves the shield has left.\n"
		+ "Every turn, after MOVE, put BUMP- [2] inside IF [2] > 0, so it counts down and stops at 0.\n"
		+ "Keep IF [2] > 0 with WRAP before IF [wall] with GAME OVER: when [2] reaches 0, the wall is dangerous again.\n"
		+ "Picking up another shield writes 15 again and refills the shield.\n"
		+ "Play CHIME right after SHIELD, so the player hears the shield switch on.\n"
		+ "WAIT still lasts [3] ÷ 10 seconds. WRITE a smaller number into [3] to speed the snake up."
	)
	level.target_score = 16
	level.food_seed = 97
	return level

static func all_levels() -> Array[Level]:
	return [
		slither(),
		steer(),
		snack_time(),
		walls_and_tail(),
		full_snake(),
		shield_up(),
		shield_timer(),
	] as Array[Level]
