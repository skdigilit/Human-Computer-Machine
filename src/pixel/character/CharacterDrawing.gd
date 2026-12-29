class_name CharacterDrawing
extends RefCounted

## The office game's character, drawn in the "Character" pixel lesson.
## The lesson saves an ordinary .saksm file; the office only ever reads it.

const DEFAULT_STATE_PATH := "user://pixel_character.json"
const FILE_NAME := "character"
const STARTING_SIZE := Vector2i(16, 16)
const INK_SYMBOL := "#"
## White, for cells nobody has painted, such as those a bigger grid adds.
static var blank_color: String = PixelColors.hex_at(PixelColors.Pick.WHITE)
## The character shown until something else is drawn: # is black, . is white.
const STARTING_ROWS: Array[String] = [
	"................",
	"................",
	"................",
	"................",
	"...##......##...",
	"...##...#..##...",
	".......#........",
	"........#.......",
	"..#..........#..",
	"..##........##..",
	"...###....###...",
	".....######.....",
	"................",
	"................",
	"................",
	"................",
]

## Remembers which file is the character. Tests point this at a temporary folder.
static var state_path: String = DEFAULT_STATE_PATH

## The starting character, stretched to fill a grid of any size.
static func starting_picture(grid_size: Vector2i) -> PixelDrawing:
	var drawing := PixelDrawing.new(grid_size)
	for y in drawing.size.y:
		for x in drawing.size.x:
			# Edge to edge, so the face stays even at every size.
			var from := Vector2i((Vector2(x, y) * Vector2(STARTING_SIZE - Vector2i.ONE) / Vector2(drawing.size - Vector2i.ONE)).round())
			var is_ink := STARTING_ROWS[from.y][from.x] == INK_SYMBOL
			drawing.paint(Vector2i(x, y), PixelColors.hex_at(PixelColors.Pick.BLACK if is_ink else PixelColors.Pick.WHITE))
	return drawing

## The saved character, or the starting one when none is saved or it can't be read.
static func current() -> PixelDrawing:
	var path := _saved_path()
	if not path.is_empty():
		var result := PixelDrawingStore.read_file(path)
		if result.drawing != null:
			return result.drawing.resized(result.drawing.size, blank_color)
	return starting_picture(STARTING_SIZE)

## One texture pixel per cell. Empty cells get the grid's paper color, so the
## character looks the same in the game as it does in the editor.
static func texture() -> Texture2D:
	var drawing := current()
	var image := Image.create(drawing.size.x, drawing.size.y, false, Image.FORMAT_RGBA8)
	for y in drawing.size.y:
		for x in drawing.size.x:
			var hex := drawing.color_at(Vector2i(x, y))
			image.set_pixel(x, y, Color.html(VisualTheme.PAPER if hex == PixelColors.EMPTY else hex))
	return ImageTexture.create_from_image(image)

## Where the character's file is, or "". When the game's folder has been moved,
## the file is found again beside the game.
static func _saved_path() -> String:
	var remembered := PixelDrawingStore.remembered_path(state_path)
	if remembered.is_empty() or FileAccess.file_exists(remembered):
		return remembered
	if OS.has_feature("web") or OS.has_feature("editor"):
		return ""
	var beside := PixelDrawingFolder.beside_executable(OS.get_executable_path()).path_join(remembered.get_file())
	return beside if FileAccess.file_exists(beside) else ""
