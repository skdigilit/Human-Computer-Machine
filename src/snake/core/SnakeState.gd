class_name SnakeState
extends RefCounted

## Pure board state for Snake: where the body is, which way it faces, where the
## food is, the score, and which arrow keys were pressed since the last tick.
## No scene dependencies, so SnakeVM tests run headless and SnakeArena only
## ever reads from it.

const MIN_GRID_SIZE := 5
const MAX_GRID_SIZE := 100
const DEFAULT_GRID_SIZE := 15
## Cell used for "nothing here" (no food / no power-up on the board).
const OFF_BOARD := Vector2i(-1, -1)

## Cell offset for each InstructionDef.Direction, indexed by the enum value.
const DIRECTION_STEPS: Array[Vector2i] = [
	Vector2i(-1, 0),  # LEFT
	Vector2i(0, -1),  # UP
	Vector2i(1, 0),   # RIGHT
	Vector2i(0, 1),   # DOWN
]

var grid_size: int = DEFAULT_GRID_SIZE
## Body cells, head first.
var body: Array[Vector2i] = []
var heading: InstructionDef.Direction = InstructionDef.Direction.RIGHT
var food: Vector2i = Vector2i(-1, -1)
## Power-up cell, or off the board when the level has none.
var power_up: Vector2i = OFF_BOARD
var has_power_up: bool = false
var score: int = 0
## Extra cells the tail keeps on upcoming moves, queued by GROW.
var grow_pending: int = 0
## Directions whose arrow key was pressed since the last tick.
var pressed_keys: Dictionary = {}
var _rng := RandomNumberGenerator.new()

## Lay the snake horizontally in the middle of the board, facing right, with
## food placed by the seeded RNG. The power-up is placed after the food, so
## levels without one draw the exact same food as before it existed.
func reset(p_grid_size: int, start_length: int, seed_value: int, p_has_power_up: bool = false) -> void:
	grid_size = clampi(p_grid_size, MIN_GRID_SIZE, MAX_GRID_SIZE)
	_rng.seed = seed_value
	body.clear()
	var centre := grid_size / 2
	var length := clampi(start_length, 1, grid_size - 2)
	for i in length:
		body.append(Vector2i(centre - i, centre))
	heading = InstructionDef.Direction.RIGHT
	score = 0
	grow_pending = 0
	pressed_keys.clear()
	has_power_up = p_has_power_up
	power_up = OFF_BOARD
	spawn_food()
	if has_power_up:
		spawn_power_up()

func head() -> Vector2i:
	return body[0]

func is_inside(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < grid_size and cell.y < grid_size

func head_on_wall() -> bool:
	return not is_inside(head())

func head_on_food() -> bool:
	return head() == food

func head_on_power_up() -> bool:
	return has_power_up and head() == power_up

## True when the head overlaps any other body cell.
func head_on_tail() -> bool:
	var h := head()
	for i in range(1, body.size()):
		if body[i] == h:
			return true
	return false

## Turn the snake. A U-turn into its own neck is ignored (classic rule), and
## the call reports whether the heading actually changed.
func face(direction: InstructionDef.Direction) -> bool:
	if body.size() > 1 and _is_opposite(direction, heading):
		return false
	heading = direction
	return true

## Advance one cell. The tail only follows when no growth is pending.
func move() -> void:
	body.push_front(head() + DIRECTION_STEPS[heading])
	if grow_pending > 0:
		grow_pending -= 1
	else:
		body.pop_back()

## Consume the food under the head. Returns false when there is none.
func eat() -> bool:
	if not head_on_food():
		return false
	score += 1
	spawn_food()
	return true

func grow() -> void:
	grow_pending += 1

## Pick up the power-up under the head and place a new one elsewhere.
## Returns false when there is none.
func collect_power_up() -> bool:
	if not head_on_power_up():
		return false
	spawn_power_up()
	return true

## Bring a head that has gone past a wall back in from the opposite edge.
## Returns false (and changes nothing) while the head is still on the board.
func wrap_head() -> bool:
	if not head_on_wall():
		return false
	body[0] = Vector2i(posmod(head().x, grid_size), posmod(head().y, grid_size))
	return true

## Put food on a random free cell (never under the body or the power-up).
## Off the board when the snake has filled everything.
func spawn_food() -> void:
	food = _random_free_cell(power_up)

## Put the power-up on a random free cell (never under the body or the food).
func spawn_power_up() -> void:
	power_up = _random_free_cell(food)

## A random cell not under the body and not `also_taken`; OFF_BOARD when full.
func _random_free_cell(also_taken: Vector2i) -> Vector2i:
	var free: Array[Vector2i] = []
	var occupied := {also_taken: true}
	for cell in body:
		occupied[cell] = true
	for y in grid_size:
		for x in grid_size:
			var cell := Vector2i(x, y)
			if not occupied.has(cell):
				free.append(cell)
	if free.is_empty():
		return OFF_BOARD
	return free[_rng.randi_range(0, free.size() - 1)]

## Remember an arrow press until the next tick clears it.
func press_key(direction: InstructionDef.Direction) -> void:
	pressed_keys[direction] = true

func key_pressed(direction: InstructionDef.Direction) -> bool:
	return pressed_keys.has(direction)

func clear_keys() -> void:
	pressed_keys.clear()

static func _is_opposite(a: InstructionDef.Direction, b: InstructionDef.Direction) -> bool:
	return DIRECTION_STEPS[a] == -DIRECTION_STEPS[b]
