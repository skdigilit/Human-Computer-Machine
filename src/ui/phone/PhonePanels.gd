class_name PhonePanels
extends RefCounted

## Where each panel goes on a phone's scrolling page. The first screenful holds
## the stage and the controls: stacked when upright, side by side when sideways.
## The next one holds the instructions beside the program. Each is a little
## shorter than the screen, so the edge of the other always shows there is more.
## A stage with touch controls has them right below it, or below the controls
## when sideways, where the stage already takes the full height.

const GAP := 6.0
const SECTION_SHARE := 0.92
const MAX_PALETTE_SHARE := 0.5
const LANDSCAPE_STAGE_SHARE := 0.54
const MIN_STAGE_HEIGHT := 200.0
## A stage with a pad is as big as it can be while the pad and the row with RUN
## still fit on the first screen. The rest of the controls continue below it.
const MIN_STAGE_HEIGHT_WITH_PAD := 310.0
const RUN_ROW_HEIGHT := 72.0
const MIN_PAD_SHARE := 0.8

var stage: Rect2
var controls: Rect2
## Touch controls for the stage; empty when it has none.
var pad: Rect2
var palette: Rect2
var program: Rect2
## Height of the whole page.
var content_height: float

## `problem_height` is the part of `controls_height` taken by an opened problem
## statement. It lengthens the page instead of shrinking the stage.
static func arrange(screen: Vector2, controls_height: float, problem_height: float, palette_width: float, pad_height: float = 0.0, full_stage_height: float = INF) -> PhonePanels:
	var panels := PhonePanels.new()
	var inner_width := screen.x - GAP * 2.0
	var section := roundf(screen.y * SECTION_SHARE)
	var top_end := 0.0
	if PhoneLayout.landscape:
		var stage_width := floorf((inner_width - GAP) * LANDSCAPE_STAGE_SHARE)
		panels.stage = Rect2(GAP, GAP, stage_width, section - GAP * 2.0)
		panels.controls = Rect2(stage_width + GAP * 2.0, GAP, inner_width - stage_width - GAP, controls_height)
		top_end = panels.controls.end.y
		if pad_height > 0.0:
			# Give up a little of the pad's empty margin to keep it on the screen.
			var room := screen.y - top_end - GAP * 2.0
			var fitted := room if room < pad_height and room >= pad_height * MIN_PAD_SHARE else pad_height
			panels.pad = Rect2(panels.controls.position.x, top_end + GAP, panels.controls.size.x, fitted)
			top_end = panels.pad.end.y
		top_end = maxf(panels.stage.end.y, top_end)
	else:
		var stage_height := maxf(MIN_STAGE_HEIGHT, section - (controls_height - problem_height) - GAP * 3.0)
		if pad_height > 0.0:
			var room_left := screen.y - RUN_ROW_HEIGHT - pad_height - GAP * 3.0
			stage_height = maxf(MIN_STAGE_HEIGHT_WITH_PAD, minf(room_left, full_stage_height))
		panels.stage = Rect2(GAP, GAP, inner_width, stage_height)
		var controls_top := panels.stage.end.y + GAP
		if pad_height > 0.0:
			panels.pad = Rect2(GAP, controls_top, inner_width, pad_height)
			controls_top = panels.pad.end.y + GAP
		panels.controls = Rect2(GAP, controls_top, inner_width, controls_height)
		top_end = panels.controls.end.y
	var code := Rect2(GAP, top_end + GAP, inner_width, section - GAP)
	panels.content_height = code.end.y + GAP
	var palette_space := minf(palette_width, code.size.x * MAX_PALETTE_SHARE)
	panels.palette = Rect2(code.position, Vector2(palette_space, code.size.y))
	panels.program = Rect2(code.position + Vector2(palette_space + GAP, 0.0), Vector2(code.size.x - palette_space - GAP, code.size.y))
	return panels
