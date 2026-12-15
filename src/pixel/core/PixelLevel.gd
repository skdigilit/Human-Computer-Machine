class_name PixelLevel
extends Level

## A pixel editor lesson. There is no win condition: the program is the editor.

## Builds the ready-made program for this lesson; leave unset to start empty.
var starter_program: Callable = Callable()

func make_starter_program() -> Program:
	return starter_program.call() if starter_program.is_valid() else Program.new()
