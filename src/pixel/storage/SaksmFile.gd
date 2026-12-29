class_name SaksmFile
extends RefCounted

## Turns a PixelDrawing into the text of a .saksm file and back. The text is
## meant to be read by people: the palette lists one symbol per colour, and
## the pixels are those symbols laid out in the shape of the picture.

const EXTENSION := "saksm"
const HEADER := "saksm 1"
const GRID_WORD := "grid"
const COLORS_WORD := "colors"
const PIXELS_WORD := "pixels"
const EMPTY_SYMBOL := "."
const SYMBOLS := "0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ"

## What reading a file produced: a drawing, or a message saying what is wrong.
class ReadResult:
	var drawing: PixelDrawing = null
	var error: String = ""

## Palette slots keep their own numbers, so `2` in the file is slot [2] on
## screen. Colours no longer in the palette are listed after them.
static func write(drawing: PixelDrawing, palette: Array[int]) -> String:
	var lines := PackedStringArray([HEADER, "", "%s %d x %d" % [GRID_WORD, drawing.size.x, drawing.size.y], "", COLORS_WORD])
	var symbol_of := {PixelColors.EMPTY: EMPTY_SYMBOL}
	var next := 0
	for color in palette:
		var hex := PixelColors.hex_at(color)
		lines.append(("%s = %s %s" % [SYMBOLS[next], PixelColors.name_at(color), hex]).strip_edges())
		if not symbol_of.has(hex):
			symbol_of[hex] = SYMBOLS[next]
		next += 1
	for hex in drawing.cells:
		if symbol_of.has(hex) or next >= SYMBOLS.length():
			continue
		lines.append("%s = %s %s" % [SYMBOLS[next], _name_for(drawing, hex), hex])
		symbol_of[hex] = SYMBOLS[next]
		next += 1
	lines.append("")
	lines.append(PIXELS_WORD)
	for y in drawing.size.y:
		var row := PackedStringArray()
		for x in drawing.size.x:
			row.append(symbol_of.get(drawing.color_at(Vector2i(x, y)), EMPTY_SYMBOL))
		lines.append(" ".join(row))
	return "\n".join(lines) + "\n"

static func _name_for(drawing: PixelDrawing, hex: String) -> String:
	for i in PixelColors.LIST.size():
		if PixelColors.hex_at(i) == hex:
			return PixelColors.name_at(i)
	return String(drawing.color_names.get(hex, PixelColors.CUSTOM_NAME))

## Read a file's text. Blank lines and extra spaces are fine, since people may
## edit these by hand; anything unclear is reported with its line number.
static func read(text: String) -> ReadResult:
	var result := ReadResult.new()
	var lines := text.replace("\r", "").split("\n")
	var drawing: PixelDrawing = null
	var hex_of := {EMPTY_SYMBOL: PixelColors.EMPTY}
	var section := ""
	var seen_header := false
	var row := 0
	for i in lines.size():
		var line := lines[i].strip_edges()
		if line.is_empty():
			continue
		if not seen_header:
			if line != HEADER:
				return _fail(result, i, "the file should start with \"%s\"" % HEADER)
			seen_header = true
		elif line == COLORS_WORD or line == PIXELS_WORD:
			section = line
		elif line.begins_with(GRID_WORD + " ") and section.is_empty():
			var size := _read_size(line)
			if size == Vector2i.ZERO:
				return _fail(result, i, "the grid should look like \"grid 16 x 16\", from %d to %d" % [PixelDrawing.MIN_SIZE, PixelDrawing.MAX_SIZE])
			drawing = PixelDrawing.new(size)
		elif drawing == null:
			return _fail(result, i, "the grid size is missing")
		elif section == COLORS_WORD:
			if not _read_color(line, hex_of, drawing):
				return _fail(result, i, "a color should look like \"0 = red #E0393E\"")
		elif section == PIXELS_WORD:
			var symbols := line.replace(" ", "").replace("\t", "")
			if row >= drawing.size.y:
				return _fail(result, i, "there are more than %d rows of pixels" % drawing.size.y)
			if symbols.length() != drawing.size.x:
				return _fail(result, i, "this row has %d pixels, but the grid needs %d" % [symbols.length(), drawing.size.x])
			for x in symbols.length():
				if not hex_of.has(symbols[x]):
					return _fail(result, i, "\"%s\" is not in the list of colors" % symbols[x])
				drawing.paint(Vector2i(x, row), hex_of[symbols[x]])
			row += 1
		else:
			return _fail(result, i, "\"%s\" was not expected here" % line.left(20))
	if drawing == null:
		return _fail(result, lines.size() - 1, "the grid size is missing")
	if row != drawing.size.y:
		return _fail(result, lines.size() - 1, "there are %d rows of pixels, but the grid needs %d" % [row, drawing.size.y])
	result.drawing = drawing
	return result

static func _fail(result: ReadResult, line_index: int, reason: String) -> ReadResult:
	result.error = "Line %d: %s." % [line_index + 1, reason]
	return result

## Columns and rows from "grid 16 x 12", or zero when it is not a size we support.
static func _read_size(line: String) -> Vector2i:
	var parts := line.trim_prefix(GRID_WORD).replace(" ", "").split("x")
	if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
		return Vector2i.ZERO
	var size := Vector2i(parts[0].to_int(), parts[1].to_int())
	var is_supported := size == size.clampi(PixelDrawing.MIN_SIZE, PixelDrawing.MAX_SIZE)
	return size if is_supported else Vector2i.ZERO

## Add one "0 = red #E0393E" line to the symbol table. No hex means "empty".
static func _read_color(line: String, hex_of: Dictionary, drawing: PixelDrawing) -> bool:
	var parts := line.split("=", true, 1)
	var symbol := parts[0].strip_edges()
	if parts.size() != 2 or symbol.length() != 1 or not SYMBOLS.contains(symbol):
		return false
	var description := parts[1].strip_edges()
	var hash_at := description.find("#")
	if hash_at < 0:
		hex_of[symbol] = PixelColors.EMPTY
		return description == PixelColors.ERASER_NAME
	var hex := description.substr(hash_at).to_upper()
	if hex.length() != 7 or not hex.substr(1).is_valid_hex_number():
		return false
	hex_of[symbol] = hex
	drawing.color_names[hex] = description.left(hash_at).strip_edges()
	return true
