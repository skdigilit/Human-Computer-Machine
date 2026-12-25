class_name SnakeGamepad
extends Control

## Four arrow buttons laid out like a keyboard's arrow keys, for steering the
## snake on a phone. It follows raw touches, because the mouse events Godot makes
## from touches only cover one finger and lose quick thumb-to-thumb changes.

const KEY_SIZE := Vector2(84.0, 52.0)
const KEY_GAP := 6.0
## Empty space above and below the arrows, so a thumb that misses one does not
## hit the control buttons. It belongs to the pad: touching it does nothing.
const TOUCH_MARGIN := 24.0
const KEYS_SIZE := Vector2(KEY_SIZE.x * 3.0 + KEY_GAP * 2.0, KEY_SIZE.y * 2.0 + KEY_GAP)
const ICON_EDGE := 26.0
const KEY_COLOR := "#2A312D"
const KEY_BORDER := "#59655B"
## Stands for the mouse among the finger numbers, which start at 0.
const MOUSE_POINTER := -1
## Column and row of each arrow in the pad.
const KEY_CELLS: Dictionary[Key, Vector2i] = {
	KEY_UP: Vector2i(1, 0),
	KEY_LEFT: Vector2i(0, 1),
	KEY_DOWN: Vector2i(1, 1),
	KEY_RIGHT: Vector2i(2, 1),
}
const KEY_ICONS: Dictionary[Key, String] = {
	KEY_UP: "arrow.up",
	KEY_LEFT: "arrow.left",
	KEY_DOWN: "arrow.down",
	KEY_RIGHT: "arrow.right",
}

## The arrow under each finger that is down (KEY_NONE between the buttons).
var _held: Dictionary[int, Key] = {}

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = KEYS_SIZE

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()

## Feed every input event. Returns an arrow key when a finger lands on it or
## slides onto it from another one, otherwise KEY_NONE.
func read(event: InputEvent) -> Key:
	# Every touch also arrives as a made-up mouse event; count it once.
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return KEY_NONE
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		return _press(touch.index, touch.position) if touch.pressed else _release(touch.index)
	if event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		return _slide(drag.index, drag.position)
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT:
			return _press(MOUSE_POINTER, button.position) if button.pressed else _release(MOUSE_POINTER)
	elif event is InputEventMouseMotion:
		return _slide(MOUSE_POINTER, (event as InputEventMouseMotion).position)
	return KEY_NONE

## Forget every finger, for when something else takes over the screen.
func release_all() -> void:
	if not _held.is_empty():
		_held.clear()
		queue_redraw()

## Where an arrow is drawn, in this control's own coordinates.
func key_rect(key: Key) -> Rect2:
	var origin := (size - KEYS_SIZE) * 0.5
	return Rect2(origin + Vector2(KEY_CELLS[key]) * (KEY_SIZE + Vector2.ONE * KEY_GAP), KEY_SIZE)

## Only fingers that land on the pad steer; one sliding in from the board is a swipe.
func _press(pointer: int, point: Vector2) -> Key:
	if not get_global_rect().has_point(point):
		return KEY_NONE
	_held[pointer] = _key_at(point)
	queue_redraw()
	return _held[pointer]

func _slide(pointer: int, point: Vector2) -> Key:
	if not _held.has(pointer):
		return KEY_NONE
	var key := _key_at(point)
	if key == _held[pointer]:
		return KEY_NONE
	_held[pointer] = key
	queue_redraw()
	return key

func _release(pointer: int) -> Key:
	if _held.erase(pointer):
		queue_redraw()
	return KEY_NONE

## The arrow at a screen position. The gaps belong to the nearest arrow.
func _key_at(point: Vector2) -> Key:
	for key: Key in KEY_CELLS:
		if key_rect(key).grow(KEY_GAP * 0.5).has_point(point - global_position):
			return key
	return KEY_NONE

func _draw() -> void:
	var idle := VisualTheme.make_box_style(KEY_COLOR, KEY_BORDER, VisualTheme.UI_BLOCK_RADIUS)
	var pressed := VisualTheme.make_box_style(VisualTheme.SUN, VisualTheme.PAPER, VisualTheme.UI_BLOCK_RADIUS)
	var held_keys := _held.values()
	for key: Key in KEY_CELLS:
		var is_held := held_keys.has(key)
		var rect := key_rect(key)
		draw_style_box(pressed if is_held else idle, rect)
		var icon := SFSymbols.texture(KEY_ICONS[key], Color.html(VisualTheme.INK if is_held else VisualTheme.PAPER))
		if icon != null:
			var icon_size := icon.get_size() * (ICON_EDGE / maxf(icon.get_width(), icon.get_height()))
			draw_texture_rect(icon, Rect2(rect.get_center() - icon_size * 0.5, icon_size), false)
