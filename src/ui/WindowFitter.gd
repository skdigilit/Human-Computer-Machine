class_name WindowFitter
extends RefCounted

## Makes the game window fit the screen it opens on. Windows opens a window at
## exactly the size it is asked for, even when the monitor (minus its taskbar
## and title bar) is smaller, so a fixed size gets cropped. There the game starts
## maximized instead, and un-maximizes to a size that also fits.

## Smallest area, in UI units, that shows every panel without cropping. The
## stretch mode scales this to the window, so any window size shows it all.
const WINDOWS_CONTENT_SIZE := Vector2i(1720, 1080)
## Share of the free screen area that the un-maximized window fills.
const RESTORED_SCREEN_FRACTION := 0.85

static var _fitted: bool = false

## Fit the window once per launch, so later scene changes keep whatever size the
## player has chosen. Every entry scene calls this; only the first call acts.
static func fit_once(window: Window) -> void:
	if _fitted or not OS.has_feature("windows"):
		return
	_fitted = true
	window.content_scale_size = WINDOWS_CONTENT_SIZE
	if DisplayServer.get_name() == "headless" or Engine.is_embedded_in_editor():
		return
	var border_before := window.position - window.get_position_with_decorations()
	var border_total := window.get_size_with_decorations() - window.size
	var usable := DisplayServer.screen_get_usable_rect(window.current_screen)
	var restored := restored_rect(usable, border_before, border_total)
	window.mode = Window.MODE_WINDOWED
	window.size = restored.size
	window.position = restored.position
	window.mode = Window.MODE_MAXIMIZED

## Content area of a centred window that keeps the UI's shape and, together with
## its title bar and borders, stays inside `usable`.
static func restored_rect(usable: Rect2i, border_before: Vector2i, border_total: Vector2i) -> Rect2i:
	var room := Vector2(usable.size) * RESTORED_SCREEN_FRACTION - Vector2(border_total)
	var content := Vector2(WINDOWS_CONTENT_SIZE)
	var content_size := Vector2i((content * minf(room.x / content.x, room.y / content.y)).floor())
	@warning_ignore("integer_division")
	var outer_position := usable.position + (usable.size - content_size - border_total) / 2
	return Rect2i(outer_position + border_before, content_size)
