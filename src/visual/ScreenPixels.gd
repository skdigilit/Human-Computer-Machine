class_name ScreenPixels
extends RefCounted

## Draws thin lines that sit exactly on the screen's pixels. The stretch mode
## shrinks the UI on small screens, so a line 1 unit wide can become thinner than
## a pixel, and a graphics card without edge smoothing then skips some of them.

## A hair over one pixel, so rounding never leaves a line just short of it.
const ONE_PIXEL := 1.01

## From `item`'s own units to pixels on the screen.
static func transform_of(item: CanvasItem) -> Transform2D:
	return item.get_viewport().get_final_transform() * item.get_global_transform_with_canvas()

## An upright line `width` units wide, but never thinner than one screen pixel.
static func draw_vertical_line(item: CanvasItem, x: float, top: float, bottom: float, color: Color, width: float) -> void:
	var to_screen := transform_of(item)
	var span := _snapped_span(x, width, to_screen.origin.x, to_screen.get_scale().x)
	item.draw_rect(Rect2(span.x, top, span.y, bottom - top), color)

## A level line `width` units wide, but never thinner than one screen pixel.
static func draw_horizontal_line(item: CanvasItem, y: float, left: float, right: float, color: Color, width: float) -> void:
	var to_screen := transform_of(item)
	var span := _snapped_span(y, width, to_screen.origin.y, to_screen.get_scale().y)
	item.draw_rect(Rect2(left, span.x, right - left, span.y), color)

## `width`, or as much more as `item` needs for one whole screen pixel. For
## outlines, whose exact place does not matter. `extra_scale` is any scale set
## with draw_set_transform.
static func visible_width(item: CanvasItem, width: float, extra_scale: float = 1.0) -> float:
	var item_scale := transform_of(item).get_scale()
	var scale := minf(item_scale.x, item_scale.y) * extra_scale
	return maxf(width, ONE_PIXEL / scale) if scale > 0.0 else width

## Redraw `item` when the window changes size. Without this it would keep line
## widths meant for the old window if its own size in UI units stays the same.
static func redraw_with_window(item: CanvasItem) -> void:
	item.get_viewport().size_changed.connect(item.queue_redraw)

## Where a line centred on `center` starts (x) and how wide it is (y), in the
## item's units, once both are whole screen pixels.
static func _snapped_span(center: float, width: float, origin: float, scale: float) -> Vector2:
	if scale <= 0.0:
		return Vector2(center - width * 0.5, width)
	var pixels := maxf(1.0, roundf(width * scale))
	var start := roundf(center * scale + origin - pixels * 0.5)
	return Vector2((start - origin) / scale, pixels / scale)
