class_name PixelEditorState
extends RefCounted

## Everything the pixel editor program remembers while it runs. PixelVM
## changes it; PixelCanvas only reads it.

const MAX_PALETTE := 16
const NO_BRUSH := -1

## The picture, or null until a GRID block has run.
var drawing: PixelDrawing = null
## Palette memory: each slot holds an index into PixelColors.LIST.
var palette: Array[int] = []
## Brush memory: the colour (index into PixelColors.LIST) PAINT uses.
var brush: int = NO_BRUSH
## The click LOOP last found. Not memory yet: READ MOUSE has to fetch it.
var unread_click: PixelClick = null
## Mouse memory (shown as X and Y): the place READ MOUSE stored, or null.
var click: PixelClick = null
