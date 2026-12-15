class_name PixelDrawing
extends RefCounted

## One picture: a square grid where every cell holds a hex colour, or
## PixelColors.EMPTY. Storing colours rather than palette numbers keeps a
## picture correct when the program's palette changes.

const MIN_SIZE := 4
const MAX_SIZE := 64

var size: int
## Row by row, left to right.
var cells: PackedStringArray = []
## Names for colours that came from a file and are not in PixelColors.
var color_names: Dictionary = {}

func _init(p_size: int) -> void:
	size = clampi(p_size, MIN_SIZE, MAX_SIZE)
	cells.resize(size * size)

func contains(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.y >= 0 and cell.x < size and cell.y < size

func color_at(cell: Vector2i) -> String:
	return cells[cell.y * size + cell.x] if contains(cell) else PixelColors.EMPTY

func paint(cell: Vector2i, hex: String) -> void:
	if contains(cell):
		cells[cell.y * size + cell.x] = hex

## True when every painted cell still fits inside a grid of `new_size`.
func fits_in(new_size: int) -> bool:
	for y in size:
		for x in size:
			if (x >= new_size or y >= new_size) and color_at(Vector2i(x, y)) != PixelColors.EMPTY:
				return false
	return true

## The same picture on another grid size, keeping the top-left corner in place.
func resized(new_size: int) -> PixelDrawing:
	var copy := PixelDrawing.new(new_size)
	copy.color_names = color_names.duplicate()
	for y in mini(size, copy.size):
		for x in mini(size, copy.size):
			var cell := Vector2i(x, y)
			copy.paint(cell, color_at(cell))
	return copy
