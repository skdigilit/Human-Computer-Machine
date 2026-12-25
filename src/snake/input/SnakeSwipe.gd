class_name SnakeSwipe
extends RefCounted

## Turns swipes on the snake board into arrow keys, because a phone has no
## keyboard. A long swipe that changes direction counts as several.

const SWIPE_DISTANCE := 24.0

var _tracking: bool = false
var _start: Vector2 = Vector2.ZERO

## Feed every input event. Returns an arrow key once a swipe is long enough,
## otherwise KEY_NONE. Only swipes that begin inside `board` count.
func read(event: InputEvent, board: Rect2) -> Key:
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		_tracking = button.pressed and board.has_point(button.position)
		_start = button.position
	elif event is InputEventMouseMotion and _tracking:
		var travel := (event as InputEventMouseMotion).position - _start
		if travel.length() >= SWIPE_DISTANCE:
			_start = (event as InputEventMouseMotion).position
			if absf(travel.x) > absf(travel.y):
				return KEY_RIGHT if travel.x > 0.0 else KEY_LEFT
			return KEY_DOWN if travel.y > 0.0 else KEY_UP
	return KEY_NONE
