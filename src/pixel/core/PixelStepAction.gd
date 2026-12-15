class_name PixelStepAction
extends StepAction

## StepAction for the pixel editor: the canvas redraws from `state`, and the
## flags ask PixelGame to do the jobs the machine must not do itself.

var state: PixelEditorState = null
## LOOP: hold this step until the mouse does something.
var waits_for_mouse: bool = false
## Filled in by the canvas once that click arrives.
var click: PixelClick = null
## SAVE: write the drawing to its file.
var save_requested: bool = false
## GRID: the old picture does not fit, so leave its file alone and start another.
var new_file_requested: bool = false
## Friendly note for the status line that does not stop the program.
var hint: String = ""
