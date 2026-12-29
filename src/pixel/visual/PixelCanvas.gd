class_name PixelCanvas
extends StageView

## The pixel editor stage: memory tiles on top (mouse, brush, palette), the
## drawing grid in the middle and the file bar below. It draws a
## PixelEditorState and turns mouse input into PixelClicks for LOOP to read;
## it never paints anything itself, because that is the program's job.

## The next click arrived while LOOP was holding; null when a reset cancels it.
signal click_ready(click: PixelClick)
## The player clicked while the program was not listening.
signal clicked_while_stopped()

## Holding this key, or Shift, paints every cell the mouse moves over, with no
## mouse button needed.
## Shift is there for laptops: macOS ignores the trackpad while a letter is held.
const DRAG_PAINT_KEY := KEY_D
const MARGIN := 24.0
const PHONE_MARGIN := 6.0
const TILE_EDGE := 72.0
const TILE_HEADER := 30.0
const TILE_FILL_ALPHA := 0.14
const TILE_PADDING := 8.0
const GROUP_GAP := 28.0
const ADDRESS_FONT_SIZE := 21
const MOUSE_FONT_SIZE := 22
const MOUSE_TEXT_FIT := 0.9
const PALETTE_COLUMNS := 8
const EMPTY_CELL_COLOR := VisualTheme.PAPER
const GRID_LINE_ALPHA := 0.16
const GRID_LINE_WIDTH := 1.0
const MIN_CELL_FOR_LINES := 6.0
## Fully zoomed out, the grid is 4x smaller than the largest size that fits.
const MIN_ZOOM := 0.25
const MAX_ZOOM := 1.0
const BRUSH_FRAME := VisualTheme.SUN
const MOUSE_FRAME := VisualTheme.SKY
## The mouse memory: one tile for X and one for Y, side by side.
const MOUSE_LABELS: Array[String] = ["X", "Y"]
## Tiles that can sit beside the palette: X, Y and the brush.
const SPECIAL_TILES := 3

var file_bar: PixelFileBar

var _state: PixelEditorState = null
## Grid size as a share of the largest size that fits the stage.
var _zoom: float = MAX_ZOOM
var _show_mouse: bool = false
var _show_brush: bool = false
## Clicks waiting for LOOP to read them, oldest first.
var _clicks: Array[PixelClick] = []
var _listening: bool = false
var _accepts_clicks: bool = false
var _strokes_enabled: bool = false
var _stroke_active: bool = false
## True while a finger is on the canvas.
var _finger_down: bool = false
var _drag_key_held: bool = false
## True while the mouse is painting because of a held key.
var _key_stroke_active: bool = false
var _last_cell: Vector2i = Vector2i.ZERO
var _hover_cell: Vector2i = Vector2i(-1, -1)

func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	file_bar = PixelFileBar.new()
	add_child(file_bar)
	mouse_exited.connect(_on_mouse_exited)

func _ready() -> void:
	ScreenPixels.redraw_with_window(self)

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout_file_bar()
		queue_redraw()
	elif what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		# The release would go to another window.
		_drag_key_held = false

# --- StageView ----------------------------------------------------------------

## Back to an empty stage. Releases a LOOP that is still holding.
func setup(_level: Level) -> void:
	_state = null
	_clicks.clear()
	_accepts_clicks = false
	_stroke_active = false
	_key_stroke_active = false
	queue_redraw()
	if _listening:
		_listening = false
		click_ready.emit(null)

## LOOP holds here until a click arrives; every other step shows at once.
func animate(action: StepAction) -> void:
	var pixel_action := action as PixelStepAction
	if pixel_action == null:
		return
	_state = pixel_action.state
	queue_redraw()
	if not pixel_action.waits_for_mouse:
		return
	if _clicks.is_empty():
		_listening = true
		pixel_action.click = await click_ready
	else:
		pixel_action.click = _clicks.pop_front()

func apply_ui_scale() -> void:
	file_bar.apply_ui_scale()
	_layout_file_bar()
	queue_redraw()

# --- Set by PixelGame ---------------------------------------------------------

## Show the open file's picture before RUN has built the editor.
func show_preview(drawing: PixelDrawing) -> void:
	_state = PixelEditorState.new()
	_state.drawing = drawing
	queue_redraw()

## Only show memory that the program on the right actually uses.
func set_visible_memory(show_mouse: bool, show_brush: bool) -> void:
	_show_mouse = show_mouse
	_show_brush = show_brush
	queue_redraw()

## Whether a finger at `point` would draw on the grid.
func draws_at(point: Vector2) -> bool:
	return _accepts_clicks and _has_drawing() and board_rect().has_point(point)

func set_accepts_clicks(accepts: bool) -> void:
	_accepts_clicks = accepts
	if not accepts:
		_stroke_active = false
		_key_stroke_active = false

## Dragging paints a line only at full speed. Slower, a single drag would queue
## up minutes of steps, so only separate clicks count.
func set_strokes_enabled(enabled: bool) -> void:
	_strokes_enabled = enabled

## Shrink or grow the grid around its centre. Only the view changes, never the
## drawing.
func set_zoom(zoom: float) -> void:
	_zoom = clampf(zoom, MIN_ZOOM, MAX_ZOOM)
	queue_redraw()

func is_listening() -> bool:
	return _listening

# --- Mouse --------------------------------------------------------------------

## Follow the drag key here instead of asking Input, which misses it when a web
## page gets the keyboard mid-press (only repeats arrive) or when the keyboard
## types another alphabet (only the key's place on the keyboard is known).
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and (key.keycode == DRAG_PAINT_KEY or key.physical_keycode == DRAG_PAINT_KEY):
		_drag_key_held = key.pressed

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index != MOUSE_BUTTON_LEFT:
			return
		accept_event()
		_finger_down = button.pressed and _is_finger(event)
		if button.pressed:
			_press(button.position)
		else:
			_stroke_active = false
	elif event is InputEventMouseMotion:
		# Phone browsers report a finger twice: as a touch, and as a mouse with no
		# button down. Listening to that mouse would end the finger's stroke.
		if _finger_down and not _is_finger(event):
			return
		var cell := _cell_at((event as InputEventMouseMotion).position)
		var previous_cell := _hover_cell
		_set_hover_cell(cell)
		# The release is lost if another window takes over mid-stroke (Alt+Tab, a
		# Windows pop-up); without this the brush would keep painting by itself.
		if not (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
			_stroke_active = false
		if not (_accepts_clicks and _strokes_enabled and _has_drawing()):
			return
		if _paint_key_held(event as InputEventMouseMotion):
			if not _key_stroke_active:
				_begin_key_stroke(previous_cell if _state.drawing.contains(previous_cell) else cell)
		else:
			_key_stroke_active = false
		if cell == _last_cell:
			return
		if _key_stroke_active or (_stroke_active and _is_finger(event)):
			_stroke_to(cell)
		else:
			# Keep up with the mouse, so pressing the key mid-drag starts here.
			_last_cell = cell

## Other keys held too mean a shortcut, such as Cmd + Shift + 4, not painting.
func _paint_key_held(event: InputEventMouseMotion) -> bool:
	if event.ctrl_pressed or event.meta_pressed or event.alt_pressed:
		return false
	return _drag_key_held or event.shift_pressed

## A finger paints just by dragging, because a touch screen has no key to hold.
## Touches arrive as emulated mouse events.
func _is_finger(event: InputEvent) -> bool:
	return event.device == InputEvent.DEVICE_ID_EMULATION

## Start painting at the cell the mouse was resting on when the key went down.
func _begin_key_stroke(cell: Vector2i) -> void:
	_key_stroke_active = true
	_last_cell = cell
	if _state.drawing.contains(cell):
		_push_click(PixelClick.on_grid(cell))

## Coming back elsewhere must start a new line, not join up with the old one.
func _on_mouse_exited() -> void:
	_set_hover_cell(Vector2i(-1, -1))
	_key_stroke_active = false

func _press(point: Vector2) -> void:
	if not _accepts_clicks:
		clicked_while_stopped.emit()
		return
	for slot in _palette_size():
		if _palette_tile_rect(slot).has_point(point):
			_push_click(PixelClick.on_palette(slot))
			return
	var cell := _cell_at(point)
	if _has_drawing() and _state.drawing.contains(cell):
		_stroke_active = true
		_last_cell = cell
		# A press can land without any movement first; painting starts from here.
		_set_hover_cell(cell)
		_push_click(PixelClick.on_grid(cell))

## Fill in the cells between two mouse events so fast strokes have no gaps.
func _stroke_to(cell: Vector2i) -> void:
	var from := _last_cell
	_last_cell = cell
	var steps := maxi(absi(cell.x - from.x), absi(cell.y - from.y))
	for i in range(1, steps + 1):
		var between := Vector2i(Vector2(from).lerp(Vector2(cell), float(i) / float(steps)).round())
		if _has_drawing() and _state.drawing.contains(between):
			_push_click(PixelClick.on_grid(between))

func _push_click(click: PixelClick) -> void:
	_clicks.append(click)
	if _listening:
		_listening = false
		click_ready.emit(_clicks.pop_front())

func _set_hover_cell(cell: Vector2i) -> void:
	if cell != _hover_cell:
		_hover_cell = cell
		queue_redraw()

# --- Layout -------------------------------------------------------------------

func _has_drawing() -> bool:
	return _state != null and _state.drawing != null

func _palette_size() -> int:
	return _state.palette.size() if _state != null else 0

func _margin() -> float:
	return PHONE_MARGIN if PhoneLayout.active else VisualTheme.scaled(MARGIN, 8.0, 80.0)

func _tile_header() -> float:
	return VisualTheme.scaled(TILE_HEADER, 16.0, 60.0)

## Tiles shrink on narrow stages so a full palette row always fits.
func _tile_edge() -> float:
	var columns := PALETTE_COLUMNS + SPECIAL_TILES
	if PhoneLayout.active:
		# Only make room for colors that exist, so each is easier to tap.
		columns = clampi(_palette_size(), 1, PALETTE_COLUMNS) + SPECIAL_TILES
	var room := size.x - _margin() * 2.0 - _group_gap() * 2.0
	return maxf(8.0, minf(VisualTheme.scaled(TILE_EDGE, 40.0, 120.0), room / float(columns)))

func _group_gap() -> float:
	return PHONE_MARGIN if PhoneLayout.active else VisualTheme.scaled(GROUP_GAP, 8.0, 70.0)

func _palette_rows() -> int:
	return maxi(1, ceili(float(_palette_size()) / float(PALETTE_COLUMNS)))

func _hud_height() -> float:
	return _margin() + float(_palette_rows()) * (_tile_edge() + _tile_header())

## Left edge of the memory row, so mouse, brush and palette sit centred.
func _hud_left() -> float:
	var width := float(mini(_palette_size(), PALETTE_COLUMNS)) * _tile_edge()
	return (size.x - width - _mouse_group_width() - _brush_group_width()) * 0.5

## Width of the X and Y tiles with the gap after them; 0 while hidden.
func _mouse_group_width() -> float:
	return _tile_edge() * float(MOUSE_LABELS.size()) + _group_gap() if _show_mouse else 0.0

func _brush_group_width() -> float:
	return _tile_edge() + _group_gap() if _show_brush else 0.0

## A memory tile starting `offset` pixels into the memory row.
func _tile_rect_at(offset: float) -> Rect2:
	return Rect2(_hud_left() + offset, _margin() + _tile_header(), _tile_edge(), _tile_edge())

func _palette_tile_rect(slot: int) -> Rect2:
	var first := _tile_rect_at(_mouse_group_width() + _brush_group_width())
	var row_height := _tile_edge() + _tile_header()
	@warning_ignore("integer_division")
	var offset := Vector2(float(slot % PALETTE_COLUMNS) * _tile_edge(), float(slot / PALETTE_COLUMNS) * row_height)
	return Rect2(first.position + offset, first.size)

## The largest board that fits between the memory row and the file bar, scaled by
## the zoom. Cells are always square, so the board has the shape of the grid.
func board_rect() -> Rect2:
	var margin := _margin()
	var top := _hud_height() + margin
	var available := Vector2(size.x - margin * 2.0, size.y - top - margin * 2.0 - PixelFileBar.bar_height())
	var cells := Vector2(_state.drawing.size) if _has_drawing() else Vector2.ONE
	var cell_edge := maxf(1.0 / maxf(cells.x, cells.y), minf(available.x / cells.x, available.y / cells.y) * _zoom)
	var board := cells * cell_edge
	return Rect2(Vector2((size.x - board.x) * 0.5, top + (available.y - board.y) * 0.5), board)

func _cell_size() -> float:
	return board_rect().size.x / float(_state.drawing.size.x) if _has_drawing() else 1.0

func _cell_at(point: Vector2) -> Vector2i:
	if not _has_drawing():
		return Vector2i(-1, -1)
	return Vector2i(((point - board_rect().position) / _cell_size()).floor())

func _cell_rect(cell: Vector2i) -> Rect2:
	var edge := _cell_size()
	return Rect2(board_rect().position + Vector2(cell) * edge, Vector2(edge, edge))

func _layout_file_bar() -> void:
	var margin := _margin()
	var height := PixelFileBar.bar_height()
	file_bar.position = Vector2(margin, size.y - margin - height)
	file_bar.size = Vector2(maxf(1.0, size.x - margin * 2.0), height)

# --- Drawing ------------------------------------------------------------------

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.html(VisualTheme.ROOM_FLOOR_DARK))
	if _state == null:
		return
	_draw_memory()
	if _has_drawing():
		_draw_board()

func _draw_memory() -> void:
	if _show_mouse:
		var values: Array[String] = [PixelClick.NO_VALUE, PixelClick.NO_VALUE]
		if _state.click != null:
			values = [_state.click.x_text(), _state.click.y_text()]
		for i in MOUSE_LABELS.size():
			var rect := _tile_rect_at(_tile_edge() * float(i))
			_draw_tile_frame(rect, MOUSE_FRAME)
			_draw_mouse_header(_header_rect(rect), MOUSE_LABELS[i])
			_draw_centered_text(values[i], rect, MOUSE_FONT_SIZE, VisualTheme.PAPER)
	if _show_brush:
		var rect := _tile_rect_at(_mouse_group_width())
		_draw_tile_frame(rect, BRUSH_FRAME)
		_draw_tile_icon(rect, "paintbrush.fill", BRUSH_FRAME)
		if _state.brush == PixelEditorState.NO_BRUSH:
			_draw_centered_text(PixelClick.NO_VALUE, rect, MOUSE_FONT_SIZE, VisualTheme.PAPER)
		else:
			_draw_swatch(rect, _state.brush)
	for slot in _palette_size():
		var rect := _palette_tile_rect(slot)
		_draw_tile_frame(rect, InstructionDef.COLOR_MEMORY)
		_draw_centered_text("[%d]" % slot, _header_rect(rect), ADDRESS_FONT_SIZE, InstructionDef.COLOR_MEMORY)
		_draw_swatch(rect, _state.palette[slot])

## The mouse picture (as on the READ MOUSE block) next to the letter.
func _draw_mouse_header(header: Rect2, letter: String) -> void:
	var half := Vector2(header.size.x * 0.5, header.size.y)
	_draw_icon("computermouse.fill", Rect2(header.position, half).grow(-header.size.y * 0.14), MOUSE_FRAME)
	_draw_centered_text(letter, Rect2(header.position + Vector2(half.x, 0.0), half), ADDRESS_FONT_SIZE, MOUSE_FRAME)

func _header_rect(tile: Rect2) -> Rect2:
	return Rect2(tile.position.x, tile.position.y - _tile_header(), tile.size.x, _tile_header())

func _draw_tile_frame(rect: Rect2, color_hex: String) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(Color.html(color_hex), TILE_FILL_ALPHA)
	style.border_color = Color.html(color_hex)
	style.set_border_width_all(ceili(ScreenPixels.visible_width(self, VisualTheme.scaled(3.0, 2.0, 10.0))))
	draw_style_box(style, rect)

func _draw_tile_icon(tile: Rect2, symbol: String, color_hex: String) -> void:
	_draw_icon(symbol, _header_rect(tile).grow(-_tile_header() * 0.12), color_hex)

## The colour held by a tile, or an eraser picture for "no colour".
func _draw_swatch(tile: Rect2, color: int) -> void:
	var inner := tile.grow(-minf(VisualTheme.scaled(TILE_PADDING, 4.0, 20.0), tile.size.x * 0.2))
	var hex := PixelColors.hex_at(color)
	draw_rect(inner, Color.html(EMPTY_CELL_COLOR if hex == PixelColors.EMPTY else hex))
	draw_rect(inner, Color.html(VisualTheme.PAPER), false, ScreenPixels.visible_width(self, VisualTheme.scaled(2.0, 1.0, 6.0)))
	if hex == PixelColors.EMPTY:
		_draw_icon(PixelColors.ERASER_ICON, inner.grow(-inner.size.x * 0.15), VisualTheme.INK)

## Draw an SF Symbol as large as fits in `rect`, keeping its shape.
func _draw_icon(symbol: String, rect: Rect2, color_hex: String) -> void:
	var icon := SFSymbols.texture(symbol, Color.html(color_hex))
	if icon == null:
		return
	var icon_size := icon.get_size()
	icon_size *= minf(rect.size.x / icon_size.x, rect.size.y / icon_size.y)
	draw_texture_rect(icon, Rect2(rect.get_center() - icon_size * 0.5, icon_size), false)

func _draw_centered_text(text: String, rect: Rect2, base_font_size: int, color_hex: String) -> void:
	var font := get_theme_default_font()
	var font_size := VisualTheme.scaled_font_size(base_font_size)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
	var room := rect.size.x * MOUSE_TEXT_FIT
	if width > room:
		font_size = maxi(6, floori(float(font_size) * room / width))
	var baseline := rect.get_center().y + (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
	draw_string(font, Vector2(rect.position.x, baseline), text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, font_size, Color.html(color_hex))

func _draw_board() -> void:
	var board := board_rect()
	var drawing := _state.drawing
	draw_rect(board, Color.html(EMPTY_CELL_COLOR))
	for y in drawing.size.y:
		for x in drawing.size.x:
			var cell := Vector2i(x, y)
			var hex := drawing.color_at(cell)
			if hex != PixelColors.EMPTY:
				draw_rect(_cell_rect(cell), Color.html(hex))
	var edge := _cell_size()
	if edge >= MIN_CELL_FOR_LINES:
		var line := Color(Color.html(VisualTheme.INK), GRID_LINE_ALPHA)
		for column in range(1, drawing.size.x):
			var offset := float(column) * edge
			ScreenPixels.draw_vertical_line(self, board.position.x + offset, board.position.y, board.end.y, line, GRID_LINE_WIDTH)
		for row in range(1, drawing.size.y):
			var offset := float(row) * edge
			ScreenPixels.draw_horizontal_line(self, board.position.y + offset, board.position.x, board.end.x, line, GRID_LINE_WIDTH)
	if _accepts_clicks and drawing.contains(_hover_cell):
		draw_rect(_cell_rect(_hover_cell), Color.html(VisualTheme.SKY), false, ScreenPixels.visible_width(self, VisualTheme.scaled(3.0, 1.0, 8.0)))
	draw_rect(board, Color.html(VisualTheme.STATION_FRAME), false, ScreenPixels.visible_width(self, VisualTheme.scaled(4.0, 2.0, 12.0)))
