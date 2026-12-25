class_name PhonePanels
extends RefCounted

## Where each panel goes on a phone. Upright: the stage on top, a slim control
## strip under it, then the instructions beside the program. Sideways: stage and
## controls on the left, instructions and program on the right.

const GAP := 6.0
const MAX_PALETTE_SHARE := 0.5
const LANDSCAPE_LEFT_SHARE := 0.5
const MIN_STAGE_HEIGHT := 120.0

var stage: Rect2
var controls: Rect2
var palette: Rect2
var program: Rect2

## `stage_share` is the part of an upright screen's height given to the stage.
static func arrange(screen: Vector2, stage_share: float, controls_height: float, palette_width: float) -> PhonePanels:
	var panels := PhonePanels.new()
	var inner_width := screen.x - GAP * 2.0
	var code := Rect2(GAP, GAP, inner_width, screen.y - GAP * 2.0)
	if PhoneLayout.landscape:
		var left_width := floorf((inner_width - GAP) * LANDSCAPE_LEFT_SHARE)
		var stage_height := maxf(MIN_STAGE_HEIGHT, screen.y - controls_height - GAP * 3.0)
		panels.stage = Rect2(GAP, GAP, left_width, stage_height)
		panels.controls = Rect2(GAP, stage_height + GAP * 2.0, left_width, controls_height)
		code.position.x = left_width + GAP * 2.0
		code.size.x = inner_width - left_width - GAP
	else:
		var stage_height := maxf(MIN_STAGE_HEIGHT, roundf(screen.y * stage_share))
		panels.stage = Rect2(GAP, GAP, inner_width, stage_height)
		panels.controls = Rect2(GAP, panels.stage.end.y + GAP, inner_width, controls_height)
		code.position.y = panels.controls.end.y + GAP
		code.size.y = maxf(1.0, screen.y - code.position.y - GAP)
	var palette_space := minf(palette_width, code.size.x * MAX_PALETTE_SHARE)
	panels.palette = Rect2(code.position, Vector2(palette_space, code.size.y))
	panels.program = Rect2(code.position + Vector2(palette_space + GAP, 0.0), Vector2(code.size.x - palette_space - GAP, code.size.y))
	return panels
