class_name PixelLevel
extends Level

## A pixel editor lesson. There is no win condition: the program is the editor.

## Builds the ready-made program for this lesson; leave unset to start empty.
var starter_program: Callable = Callable()

## The only colors ADD COLOR offers (PixelColors.LIST indices); empty offers all.
var offered_colors: Array[int] = []
## True when this lesson's drawing is the office game's character. It is kept
## apart from the other lesson's drawings and starts with a ready-made picture.
var draws_character: bool = false
## The colour of cells nobody has painted; empty shows the bare grid.
var blank_color: String = PixelColors.EMPTY

## The picture a new drawing starts with: a blank grid, or the character.
func make_new_drawing(grid_size: Vector2i) -> PixelDrawing:
	return CharacterDrawing.starting_picture(grid_size) if draws_character else PixelDrawing.new(grid_size)

func make_starter_program() -> Program:
	return starter_program.call() if starter_program.is_valid() else Program.new()
