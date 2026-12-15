class_name PixelClick
extends RefCounted

## Where one mouse click landed: on a palette slot or on a grid cell.
## This is what READ MOUSE puts into the mouse memory.

## Shown in a memory box that holds nothing.
const NO_VALUE := "—"

var target: InstructionDef.ClickTarget
## Column and row, for a click on the grid.
var cell: Vector2i = Vector2i(-1, -1)
## Palette memory slot, for a click on the palette.
var slot: int = -1

static func on_grid(p_cell: Vector2i) -> PixelClick:
	var click := PixelClick.new()
	click.target = InstructionDef.ClickTarget.GRID
	click.cell = p_cell
	return click

static func on_palette(p_slot: int) -> PixelClick:
	var click := PixelClick.new()
	click.target = InstructionDef.ClickTarget.PALETTE
	click.slot = p_slot
	return click

## Text for the X memory: the column, or the palette slot written like its label.
func x_text() -> String:
	return "[%d]" % slot if target == InstructionDef.ClickTarget.PALETTE else str(cell.x)

## Text for the Y memory: the row; the palette has no rows, so it stays empty.
func y_text() -> String:
	return NO_VALUE if target == InstructionDef.ClickTarget.PALETTE else str(cell.y)
