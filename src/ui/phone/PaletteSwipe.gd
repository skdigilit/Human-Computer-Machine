class_name PaletteSwipe
extends RefCounted

## Lets one finger both scroll the instruction list and drag from it. The
## program sits beside the list, so a sideways pull picks a block up and an
## up-or-down swipe scrolls, but only when there is something to scroll to.

## How much steeper than sideways a swipe must be to count as scrolling.
const SCROLL_STEEPNESS := 1.3

var _block: Control
var _press_position: Vector2 = Vector2.ZERO
var _scroll: ScrollContainer = null

func _init(block: Control) -> void:
	_block = block

## Follow the finger. Call with every input event the block receives.
func track(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		_scroll = null
		_press_position = (event as InputEventMouseButton).global_position
	elif event is InputEventMouseMotion and _scroll != null:
		_scroll.scroll_vertical -= roundi((event as InputEventMouseMotion).relative.y)

## Asked when a drag is about to start: true turns it into a scroll instead.
func claims_drag() -> bool:
	var travel := PhoneLayout.pointer_position(_block) - _press_position
	if absf(travel.y) < absf(travel.x) * SCROLL_STEEPNESS:
		return false
	var scroll := _find_scroll()
	if scroll == null or scroll.get_v_scroll_bar().max_value <= scroll.size.y:
		return false
	_scroll = scroll
	return true

func _find_scroll() -> ScrollContainer:
	var node := _block.get_parent()
	while node != null and not node is ScrollContainer:
		node = node.get_parent()
	return node as ScrollContainer
