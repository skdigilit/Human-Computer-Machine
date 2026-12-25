class_name PhonePanels
extends RefCounted

## Where each panel goes on a phone's scrolling page. The first screenful holds
## the stage and the controls: stacked when upright, side by side when sideways.
## The next one holds the instructions beside the program. Each is a little
## shorter than the screen, so the edge of the other always shows there is more.

const GAP := 6.0
const SECTION_SHARE := 0.92
const MAX_PALETTE_SHARE := 0.5
const LANDSCAPE_STAGE_SHARE := 0.54
const MIN_STAGE_HEIGHT := 200.0

var stage: Rect2
var controls: Rect2
var palette: Rect2
var program: Rect2
## Height of the whole page.
var content_height: float

## `problem_height` is the part of `controls_height` taken by an opened problem
## statement. It lengthens the page instead of shrinking the stage.
static func arrange(screen: Vector2, controls_height: float, problem_height: float, palette_width: float) -> PhonePanels:
	var panels := PhonePanels.new()
	var inner_width := screen.x - GAP * 2.0
	var section := roundf(screen.y * SECTION_SHARE)
	var top_end := 0.0
	if PhoneLayout.landscape:
		var stage_width := floorf((inner_width - GAP) * LANDSCAPE_STAGE_SHARE)
		panels.stage = Rect2(GAP, GAP, stage_width, section - GAP * 2.0)
		panels.controls = Rect2(stage_width + GAP * 2.0, GAP, inner_width - stage_width - GAP, controls_height)
		top_end = maxf(panels.stage.end.y, panels.controls.end.y)
	else:
		var stage_height := maxf(MIN_STAGE_HEIGHT, section - (controls_height - problem_height) - GAP * 3.0)
		panels.stage = Rect2(GAP, GAP, inner_width, stage_height)
		panels.controls = Rect2(GAP, panels.stage.end.y + GAP, inner_width, controls_height)
		top_end = panels.controls.end.y
	var code := Rect2(GAP, top_end + GAP, inner_width, section - GAP)
	panels.content_height = code.end.y + GAP
	var palette_space := minf(palette_width, code.size.x * MAX_PALETTE_SHARE)
	panels.palette = Rect2(code.position, Vector2(palette_space, code.size.y))
	panels.program = Rect2(code.position + Vector2(palette_space + GAP, 0.0), Vector2(code.size.x - palette_space - GAP, code.size.y))
	return panels
