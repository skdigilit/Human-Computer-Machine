class_name PhoneLayout
extends RefCounted

## Decides whether the game is on a small screen and, if so, switches the UI to
## units the size of a screen point (a CSS pixel in a browser). Everything drawn
## in those units keeps a readable, finger-sized size, instead of the desktop's
## 1900-unit canvas being shrunk until nothing can be tapped.

## A block or button this tall is comfortable to press and drag with a finger.
const TOUCH_HEIGHT := 48.0
const CHIP_MIN_SIZE := Vector2(32.0, 36.0)
## Block text is a little smaller than on a large screen, so whole blocks fit
## beside the palette. Only the text shrinks; blocks stay finger-sized.
const BLOCK_TEXT_SCALE := 0.76
## Space left and right of a block's text, and around the palette's blocks.
const BLOCK_PADDING := 5
const PALETTE_PADDING := 5
const BLOCK_SPACING := 3
## Portrait screens narrower than this use the phone arrangement.
const MAX_PORTRAIT_WIDTH := 900.0
## Landscape screens shorter than this do too (a phone on its side).
const MAX_LANDSCAPE_HEIGHT := 500.0
## The short side is never laid out narrower than this; smaller screens scale.
const MIN_SHORT_SIDE := 360.0
## How far a dragged block floats above the finger, so the finger never hides it.
const DRAG_LIFT := 28.0

static var active: bool = false
static var landscape: bool = false
## Where the finger last was, taken from input events: a touch does not move
## the system pointer everywhere, so asking for the mouse position can be wrong.
static var finger: Vector2 = Vector2.ZERO
## Pixels per screen point; tests set this, 0 asks the display.
static var pixel_ratio_override: float = 0.0

## The canvas size used on large screens, restored when leaving phone layout.
static var _desktop_canvas: Vector2i = Vector2i.ZERO

## Match the arrangement to the window. Returns true when the arrangement
## itself changed (phone or not, upright or sideways) and panels need rebuilding.
static func refresh(window: Window) -> bool:
	# Headless runs have a tiny dummy window that is not a phone.
	if DisplayServer.get_name() == "headless" and pixel_ratio_override <= 0.0:
		return false
	var points := Vector2(window.size) / _pixel_ratio(window)
	if points.x <= 0.0 or points.y <= 0.0:
		return false
	var was_active := active
	var was_landscape := landscape
	landscape = points.x > points.y
	active = points.y < MAX_LANDSCAPE_HEIGHT if landscape else points.x < MAX_PORTRAIT_WIDTH
	if active:
		if not was_active:
			_desktop_canvas = window.content_scale_size
		var enlarge := maxf(1.0, MIN_SHORT_SIDE / minf(points.x, points.y))
		_set_canvas(window, Vector2i((points * enlarge).round()))
	elif was_active:
		_set_canvas(window, _desktop_canvas)
	return active != was_active or (active and landscape != was_landscape)

## Grow a small operand chip to something a finger can hit.
static func chip_size(desktop_size: Vector2) -> Vector2:
	return desktop_size.max(CHIP_MIN_SIZE) if active else desktop_size

## Enlarge an operand chip that was sized from its (smaller) phone text.
static func grow_chip(chip: Control) -> void:
	if active:
		chip.custom_minimum_size = chip_size(chip.custom_minimum_size)

## The pointer in viewport coordinates, for a finger or a mouse.
static func pointer_position(control: Control) -> Vector2:
	return finger if active else control.get_global_mouse_position()

## Float a drag preview above the finger. Unchanged for a mouse.
static func lift_preview(preview: Control) -> Control:
	if not active:
		return preview
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(preview)
	var preview_size := preview.get_combined_minimum_size()
	preview.position = Vector2(-preview_size.x * 0.5, -preview_size.y - DRAG_LIFT)
	return holder

static func _pixel_ratio(window: Window) -> float:
	if pixel_ratio_override > 0.0:
		return pixel_ratio_override
	return maxf(1.0, DisplayServer.screen_get_scale(window.current_screen))

## Only assign real changes: assigning resizes the viewport and signals again.
static func _set_canvas(window: Window, canvas: Vector2i) -> void:
	if window.content_scale_size != canvas:
		window.content_scale_size = canvas
