class_name SnakeLevel
extends Level

## A Snake puzzle. Reuses Level's title / briefing / palette; the inbox and
## outbox fields stay empty because Snake has no expected output — the win is
## reaching `target_score` instead.

## Board is grid_size x grid_size cells. 0 means "use the Settings value".
var grid_size: int = 0
## How many cells long the snake starts.
var start_length: int = 3
## Score that completes the level; 0 means play forever.
var target_score: int = 5
## Seed for food placement so every RESET (and every headless test) plays the
## same. Levels pick their own so they don't all start with food in one spot.
var food_seed: int = 1
## Seed rolled for the current run so food and power-ups land somewhere new on
## every RESET; 0 means none was rolled, so food_seed is used (headless tests).
var _rolled_seed: int = 0
## Optional writable speed divisor for WAIT; -1 keeps fixed waits.
var wait_scale_slot: int = -1
## Optional slot whose value ÷ 10 is every WAIT's time in seconds, replacing
## the block's own time; -1 keeps the time chosen on the WAIT block.
var wait_time_slot: int = -1
## Optional slot the VM keeps in sync with how much food has been eaten so
## far; -1 means the level's briefing doesn't state a food count to track.
var food_count_slot: int = -1

## Whether a power-up sits on the board alongside the food. The engine only
## places it and lets SHIELD pick it up; what it does is the student's code.
var has_power_up: bool = false

## Set from Settings by SnakeGame; applies to every level whose grid_size is 0.
static var grid_size_override: int = SnakeState.DEFAULT_GRID_SIZE

## Pick a fresh random seed so the next board places food and the power-up
## at new random cells. Called once per RESET so preview and VM agree.
func roll_board_seed() -> void:
	_rolled_seed = randi_range(1, 0x7fffffff)

## Seed for placing food and the power-up on the board.
func board_seed() -> int:
	return _rolled_seed if _rolled_seed != 0 else food_seed

## Grid size after applying the Settings override.
func effective_grid_size() -> int:
	var chosen := grid_size if grid_size > 0 else grid_size_override
	return maxi(chosen, SnakeState.MIN_GRID_SIZE)
