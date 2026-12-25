class_name PhonePageScroll
extends RefCounted

## Makes a phone screen one tall page: the output and controls first, the
## instructions and program below. One finger scrolls the page, and carries on
## into the list under it (instructions, program or problem text).

signal scrolled

## A finger must travel this far before it is clear what it wants. Smaller than
## Godot's own drag distance, so scrolling is decided before a block is lifted.
const DECIDE_DISTANCE := 8.0
## How much steeper than sideways a swipe must be to count as scrolling.
const STEEPNESS := 1.2
## Resting this long first means "pick this up", whatever way it then moves.
const HOLD_TO_DRAG_MSEC := 250
const MOMENTUM_DECAY := 4.0
const MIN_MOMENTUM := 20.0
const MAX_MOMENTUM := 3500.0
## A pause this long before lifting the finger cancels the momentum.
const PAUSE_MSEC := 80
const WHEEL_STEP := 60.0
## Holding a dragged block this close to the bottom of the screen scrolls down.
const DRAG_EDGE := 36.0
const DRAG_SPEED := 420.0
## A page that stops this close to its top or bottom glides the rest of the way,
## so the output or the code is shown whole.
const SETTLE_DISTANCE := 130.0
const SETTLE_RATE := 12.0

enum Phase { IDLE, UNDECIDED, SCROLLING, REFUSED }

var offset: float = 0.0
var _max_offset: float = 0.0
var _phase: Phase = Phase.IDLE
var _press_position: Vector2 = Vector2.ZERO
var _last_y: float = 0.0
var _press_msec: int = 0
var _last_move_msec: int = 0
var _velocity: float = 0.0
## True after a finger moved the page, until it has settled.
var _settling: bool = false
## The list under the finger, scrolled together with the page.
var _list: ScrollContainer = null
var _list_is_code: bool = false
var _list_remainder: float = 0.0

func set_extent(content_height: float, screen_height: float) -> void:
	_max_offset = maxf(0.0, content_height - screen_height)
	offset = clampf(offset, 0.0, _max_offset)

func stop() -> void:
	_phase = Phase.IDLE
	_velocity = 0.0
	_settling = false

func max_offset() -> float:
	return _max_offset

## Follow the finger. `refused` is asked at the press: true when that spot needs
## the finger for itself (a program line, the snake board during a run).
## Returns true when the event was used for scrolling.
func handle(event: InputEvent, game: Control, code_panels: Array[Control], refused: Callable) -> bool:
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			if button.pressed:
				_begin(button.position, game, code_panels, refused)
			else:
				_end(game)
		elif button.pressed and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_find_list(button.position, game, code_panels)
			var direction := 1.0 if button.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1.0
			_velocity = 0.0
			_scroll_by(direction * WHEEL_STEP * clampf(button.factor, 0.2, 1.0))
			return true
	elif event is InputEventPanGesture:
		var pan := event as InputEventPanGesture
		_find_list(pan.position, game, code_panels)
		_velocity = 0.0
		_scroll_by(pan.delta.y)
		return true
	elif event is InputEventMouseMotion:
		return _move((event as InputEventMouseMotion).position, game)
	return false

## Keep gliding after a flick, and scroll down while a block is held low.
func process(delta: float, dragging: bool, screen_height: float) -> void:
	if dragging:
		_velocity = 0.0
		if PhoneLayout.finger.y > screen_height - DRAG_EDGE:
			_move_page(DRAG_SPEED * delta)
		return
	if _phase != Phase.IDLE:
		return
	if absf(_velocity) < MIN_MOMENTUM:
		_settle(delta)
		return
	if not _scroll_by(_velocity * delta):
		_velocity = 0.0
	_velocity *= exp(-MOMENTUM_DECAY * delta)

func _settle(delta: float) -> void:
	if not _settling:
		return
	var target := 0.0 if offset < _max_offset * 0.5 else _max_offset
	var gap := target - offset
	if absf(gap) > SETTLE_DISTANCE or absf(gap) < 0.5:
		_settling = false
		if absf(gap) < 0.5:
			_move_page(gap)
		return
	_move_page(gap * (1.0 - exp(-SETTLE_RATE * delta)))

func _begin(point: Vector2, game: Control, code_panels: Array[Control], refused: Callable) -> void:
	_velocity = 0.0
	_press_position = point
	_last_y = point.y
	_press_msec = Time.get_ticks_msec()
	_phase = Phase.REFUSED if refused.call(point) else Phase.UNDECIDED
	_find_list(point, game, code_panels)

func _move(point: Vector2, game: Control) -> bool:
	if _phase == Phase.UNDECIDED:
		var travel := point - _press_position
		if travel.length() < DECIDE_DISTANCE:
			return false
		var held := Time.get_ticks_msec() - _press_msec >= HOLD_TO_DRAG_MSEC and _list_is_code
		if held or absf(travel.y) < absf(travel.x) * STEEPNESS:
			_phase = Phase.REFUSED
			return false
		_phase = Phase.SCROLLING
		_settling = true
		_last_move_msec = Time.get_ticks_msec()
		# Lets go of a button that was under the finger, so it is not tapped.
		game.propagate_notification(Control.NOTIFICATION_SCROLL_BEGIN)
	if _phase != Phase.SCROLLING:
		return false
	var step := _last_y - point.y
	_last_y = point.y
	var now := Time.get_ticks_msec()
	var seconds := maxf(0.004, float(now - _last_move_msec) / 1000.0)
	_last_move_msec = now
	_velocity = clampf(lerpf(_velocity, step / seconds, 0.5), -MAX_MOMENTUM, MAX_MOMENTUM)
	_scroll_by(step)
	return true

func _end(game: Control) -> void:
	if _phase == Phase.SCROLLING:
		game.propagate_notification(Control.NOTIFICATION_SCROLL_END)
		if Time.get_ticks_msec() - _last_move_msec > PAUSE_MSEC:
			_velocity = 0.0
	_phase = Phase.IDLE

## Going down, bring the code fully on screen before moving inside its lists;
## going up, rewind the list first. Returns false when nothing could move.
func _scroll_by(distance: float) -> bool:
	var page_first := distance > 0.0 and _list_is_code
	var left := _move_page(distance) if page_first else _move_list(distance)
	left = _move_list(left) if page_first else _move_page(left)
	return not is_equal_approx(left, distance)

## Both return the distance that was left over.
func _move_page(distance: float) -> float:
	var before := offset
	offset = clampf(offset + distance, 0.0, _max_offset)
	if offset != before:
		scrolled.emit()
	return distance - (offset - before)

func _move_list(distance: float) -> float:
	if not is_instance_valid(_list) or distance == 0.0:
		return distance
	var bar := _list.get_v_scroll_bar()
	var limit := maxf(0.0, bar.max_value - bar.page)
	var before := clampf(float(_list.scroll_vertical), 0.0, limit) + _list_remainder
	var after := clampf(before + distance, 0.0, limit)
	_list.scroll_vertical = floori(after)
	_list_remainder = after - floorf(after)
	return distance - (after - before)

func _find_list(point: Vector2, game: Control, code_panels: Array[Control]) -> void:
	_list_remainder = 0.0
	_list = _list_at(point, game)
	_list_is_code = false
	for panel in code_panels:
		if panel.get_global_rect().has_point(point):
			_list_is_code = true

static func _list_at(point: Vector2, parent: Control) -> ScrollContainer:
	for child in parent.get_children():
		var control := child as Control
		if control == null or not control.is_visible_in_tree():
			continue
		if control is ScrollContainer and control.get_global_rect().has_point(point):
			return control as ScrollContainer
		var found := _list_at(point, control)
		if found != null:
			return found
	return null

## Whether something under the finger can be picked up and dragged.
static func draggable_at(point: Vector2, parent: Control) -> bool:
	for child in parent.get_children():
		var control := child as Control
		if control == null or not control.is_visible_in_tree():
			continue
		if control.has_method(&"_get_drag_data") and control.mouse_filter != Control.MOUSE_FILTER_IGNORE and control.get_global_rect().has_point(point):
			return true
		if draggable_at(point, control):
			return true
	return false
