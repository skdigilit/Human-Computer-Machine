class_name PixelDrawing
extends RefCounted

## One picture: a grid where every cell holds a hex colour, or
## PixelColors.EMPTY. Storing colours rather than palette numbers keeps a
## picture correct when the program's palette changes.

## Limits for the columns and for the rows.
const MIN_SIZE := 4
const MAX_SIZE := 64

## Columns (x) and rows (y).
var size: Vector2i
## Row by row, left to right.
var cells: PackedStringArray = []
## Names for colours that came from a file and are not in PixelColors.
var color_names: Dictionary = {}

func _init(p_size: Vector2i) -> void:
	size = p_size.clampi(MIN_SIZE, MAX_SIZE)
	cells.resize(size.x * size.y)

func contains(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < size.x and cell.y < size.y

func color_at(cell: Vector2i) -> String:
	return cells[cell.y * size.x + cell.x] if contains(cell) else PixelColors.EMPTY

func paint(cell: Vector2i, hex: String) -> void:
	if contains(cell):
		cells[cell.y * size.x + cell.x] = hex

## True when every painted cell still fits inside a grid of `new_size`. Cells of
## the `blank` colour may be cut off, because nothing visible is lost.
func fits_in(new_size: Vector2i, blank: String = PixelColors.EMPTY) -> bool:
	for y in size.y:
		for x in size.x:
			if (x >= new_size.x or y >= new_size.y) and not color_at(Vector2i(x, y)) in [PixelColors.EMPTY, blank]:
				return false
	return true

## The same picture on another grid size, keeping the top-left corner in place.
## New and empty cells get the `blank` colour.
func resized(new_size: Vector2i, blank: String = PixelColors.EMPTY) -> PixelDrawing:
	var copy := PixelDrawing.new(new_size)
	copy.cells.fill(blank)
	copy.color_names = color_names.duplicate()
	for y in mini(size.y, copy.size.y):
		for x in mini(size.x, copy.size.x):
			var cell := Vector2i(x, y)
			if color_at(cell) != PixelColors.EMPTY:
				copy.paint(cell, color_at(cell))
	return copy
