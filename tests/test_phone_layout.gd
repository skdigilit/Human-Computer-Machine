extends SceneTree

## Phone layout check, driven by real touch events in all three modes: panel
## order, finger-sized blocks, dragging, scrolling, swiping and turning the
## phone. Saves live in a temporary folder. Pass `-- <folder>` for screenshots.

const UPRIGHT := Vector2i(402, 722)
const SMALL := Vector2i(360, 560)
const SIDEWAYS := Vector2i(750, 340)
const DESKTOP := Vector2i(1400, 1000)
const STEPS := 8

var _failures: int = 0
var _root_dir: String

func _init() -> void:
	_run.call_deferred()

func _check(passed: bool, what: String) -> void:
	if not passed:
		_failures += 1
	print("ok    " if passed else "FAIL  ", what)

func _run() -> void:
	_root_dir = OS.get_temp_dir().path_join("hcm_phone_test_%d" % Time.get_ticks_usec())
	DirAccess.make_dir_recursive_absolute(_root_dir)
	PhoneLayout.pixel_ratio_override = 1.0
	root.size = UPRIGHT
	await _frames(3)
	var menu: Control = load("res://hcm_main.tscn").instantiate()
	root.add_child(menu)
	await _frames(3)
	_check(menu.get_node("Center/Options").size.x <= UPRIGHT.x, "the menu fits")
	await _shot("menu")
	menu.free()
	await _office()
	await _mode("snake")
	await _mode("pixel")
	print("ALL PASSED" if _failures == 0 else "FAILED: %d" % _failures)
	quit(_failures)

func _open(mode: String) -> Game:
	var game: Game = load("res://%s_main.tscn" % mode).instantiate()
	game._save_path = _root_dir.path_join(mode + "_pages.json")
	game._settings_path = _root_dir.path_join(mode + "_settings.json")
	if game is PixelGame:
		(game as PixelGame)._drawings_folder = _root_dir.path_join("drawings")
		(game as PixelGame)._drawings_state_path = _root_dir.path_join("state.json")
		CharacterDrawing.state_path = _root_dir.path_join("character_state.json")
	root.add_child(game)
	await _frames(5)
	return game

func _office() -> void:
	var game := await _open("game")
	_check_upright(game, "office")
	await _shot("office_empty")
	await _check_page_scroll(game)
	var inbox := _palette_block(game, 0)
	var outbox := _palette_block(game, 1)
	var landing := game._program_list.get_global_rect().position + Vector2(130, 110)
	await _touch_drag(_middle(inbox), landing)
	_check(game._program.size() == 1, "a finger drags INBOX into the program")
	await _touch_drag(_middle(outbox), landing + Vector2(0, 60), "office_dragging")
	_check(game._program.size() == 2 and game._program.instructions[1].op == InstructionDef.Op.OUTBOX, "and OUTBOX below it")
	await _touch_drag(_middle(game._program_list._blocks[1]), _middle(game._program_list._blocks[0]) - Vector2(0, 20))
	_check(game._program.instructions[0].op == InstructionDef.Op.OUTBOX, "a finger reorders lines")
	await _touch_drag(_middle(game._program_list._blocks[0]), Vector2(200, 20))
	_check(game._program.size() == 1, "dragging a line out deletes it")
	_check(InstructionBlock.click_to_pickup_enabled and game._settings.is_enabled(HCMSettings.SHOW_OUTBOX_EXPECTED_BOXES), "a first launch has pickup and expected boxes on")
	_check(not InstructionBlock.has_active_click_pickup(), "a finished drag leaves nothing in hand")
	await _tap(_middle(_palette_block(game, 1)))
	_check(InstructionBlock.has_active_click_pickup(), "a tap picks a block up")
	await create_timer(0.2).timeout # A tap right after the pickup is ignored on purpose.
	await _tap(landing + Vector2(0, 60))
	_check(game._program.size() == 2 and not InstructionBlock.has_active_click_pickup(), "and the next tap places it")
	await _check_jump_drag(game)

	# Every level: the palette and floor must fit, and blocks stay finger-sized.
	for i in game._levels.size():
		game._select_level(i)
		await _frames(3)
		_check_blocks(game, "level %d" % (i + 1))
	var busiest := 0
	for i in game._levels.size():
		if game._levels[i].palette.size() > game._levels[busiest].palette.size():
			busiest = i
	game._select_level(busiest)
	for op: InstructionDef.Op in game._level.palette:
		game._program.instructions.append(Instruction.new(op))
	for instruction in game._program.instructions:
		if instruction.is_jump():
			instruction.jump_target_id = game._program.instructions[0].id
	game._program_list.rebuild()
	await _frames(3)
	await _shot("office_full")
	_show_code(game, false)
	await _shot("office_full_top")
	_show_code(game, true)
	await _frames(2)
	_check_program_width(game, "office")
	await _check_palette_swipe(game)
	await _check_edge_scroll(game)

	_show_code(game, false)
	game._briefing.set_collapsed(false)
	await _frames(3)
	_check_upright(game, "with the problem open")
	await _shot("office_problem")
	game._briefing.set_collapsed(true)
	game._open_settings()
	await _frames(3)
	_check(game._settings_overlay._panel.size.x <= root.get_visible_rect().size.x, "settings fit")
	await _shot("office_settings")
	game._settings_overlay._select_tab("help")
	await _frames(3)
	_check(game._settings_overlay._panel.size.x <= root.get_visible_rect().size.x, "settings help fits")
	game._close_settings()
	await _resize(SMALL)
	_check_upright(game, "small phone")
	await _shot("office_small")
	await _resize(SIDEWAYS)
	_check_sideways(game, "office")
	await _shot("office_sideways")
	_show_code(game, true)
	await _frames(2)
	await _shot("office_sideways_code")
	await _resize(DESKTOP)
	_check(not PhoneLayout.active and game._palette.position.y == game._room.position.y, "a large window goes back to columns")
	await _shot("office_desktop")
	await _resize(UPRIGHT)
	_check_upright(game, "office again")
	game.free()

func _mode(mode: String) -> void:
	var game := await _open(mode)
	_check_upright(game, mode)
	_check_blocks(game, mode)
	await _shot(mode + "_start")
	if mode == "snake":
		var count := game._program.size()
		_show_code(game, true)
		await _frames(2)
		await _touch_drag(_middle(_palette_block(game, 0)), game._program_list.get_global_rect().position + Vector2(130, 110))
		_check(game._program.size() == count + 1, "a finger adds a snake block")
		for i in game._levels.size():
			game._select_level(i)
			await _frames(2)
			_check_blocks(game, "snake level %d" % (i + 1))
		game._program.clear()
		for op: InstructionDef.Op in game._level.palette:
			game._program.instructions.append(Instruction.new(op))
			if InstructionDef.opens_brace(op):
				game._program.instructions.append(Instruction.new(InstructionDef.Op.END_IF))
		game._on_program_changed()
		game._program_list.rebuild()
		await _frames(3)
		_check_program_width(game, mode)
		await _shot("snake_full")
		_show_code(game, false)
		await _shot("snake_full_top")
		# KEY PRESS then WAIT, looping: a swipe must land in tile [0].
		game._program.instructions.clear()
		for op: InstructionDef.Op in [InstructionDef.Op.KEY_PRESS, InstructionDef.Op.TICK, InstructionDef.Op.JUMP]:
			game._program.instructions.append(Instruction.new(op))
		game._program.instructions[0].address = 0
		game._program.instructions[2].jump_target_id = game._program.instructions[0].id
		game._on_program_changed()
		game._program_list.rebuild()
		await _frames(2)
		await _tap(_middle(game._control_bar._play_button))
		await _frames(20)
		_check(game._running, "tapping RUN starts the snake program")
		var board := game._room.get_global_rect().get_center()
		await _touch_drag(board, board + Vector2(0, 40))
		await _frames(10)
		_check(SnakeKey.direction_for((game._vm as SnakeVM).memory[0]) == InstructionDef.Direction.DOWN, "swiping down on the board records a down arrow in [0]")
		_check(game._page.offset == 0.0, "and does not scroll the page")
		await _check_gamepad(game as SnakeGame)
		game._reset_run()
	else:
		_check_program_width(game, mode)
		var canvas := (game as PixelGame)._canvas()
		await _tap(_middle(game._control_bar._play_button))
		await _frames(4)
		_check(game._running, "tapping RUN starts")
		await _tap(canvas.global_position + canvas._palette_tile_rect(1).get_center())
		await _frames(3)
		await _touch_drag(canvas.global_position + canvas._cell_rect(Vector2i(2, 2)).get_center(), canvas.global_position + canvas._cell_rect(Vector2i(12, 9)).get_center())
		await _frames(3)
		_check(canvas._state.drawing.color_at(Vector2i(12, 9)) != "", "a finger draws a line")
		_check(game._page.offset == 0.0, "and drawing does not scroll the page")
		_check(canvas._tile_edge() >= 32.0, "colors are easy to tap (%d)" % int(canvas._tile_edge()))
		await _shot("pixel_drawn")
	await _resize(SIDEWAYS)
	_check_sideways(game, mode)
	_show_code(game, false)
	if game is SnakeGame:
		var pad := (game as SnakeGame)._gamepad.get_global_rect()
		_check(root.get_visible_rect().encloses(pad) and not pad.intersects(game._room.get_global_rect()) and not pad.intersects(game._control_bar.get_global_rect()), "sideways the gamepad is on screen, clear of the board and controls")
	await _shot(mode + "_sideways")
	if game is SnakeGame:
		await _resize(DESKTOP)
		_check(not (game as SnakeGame)._gamepad.visible, "a large window has no gamepad")
		await _resize(SMALL)
		_show_code(game, false)
		_check(root.get_visible_rect().encloses(game._control_bar._play_button.get_global_rect()), "RUN is on screen with the gamepad on a small phone")
		await _shot("snake_small")
		game._select_level(0)
		await _frames(2)
		_check(not (game as SnakeGame)._gamepad.visible, "a puzzle without KEY PRESS has no gamepad")
	if mode == "pixel":
		_check((game as PixelGame)._canvas().board_rect().size.x >= 130.0, "the canvas is usable sideways")
	await _resize(UPRIGHT)
	game.free()

## Runs while a KEY PRESS loop is going: every arrow must land in tile [0].
func _check_gamepad(game: SnakeGame) -> void:
	var pad := game._gamepad
	_check(pad.global_position.y >= game._room.get_global_rect().end.y and pad.get_global_rect().end.y <= game._control_bar.global_position.y, "the gamepad is between the board and the controls")
	_check((game._room as SnakeArena).board_rect().size.x >= 360.0, "the board fills the width (%d)" % int((game._room as SnakeArena).board_rect().size.x))
	var play := game._control_bar._play_button.get_global_rect()
	_check(root.get_visible_rect().encloses(play), "RUN is on the first screen")
	_check(play.position.y - (pad.global_position + pad.key_rect(KEY_DOWN).end).y >= 30.0, "the arrows are well clear of RUN")
	_check((pad.global_position + pad.key_rect(KEY_UP).position).y - (game._room.global_position + (game._room as SnakeArena).board_rect().end).y >= 30.0, "and of the board")
	for key: Key in SnakeGamepad.KEY_CELLS:
		await _tap(_pad_point(pad, key))
		_check(_stored_direction(game) == SnakeKey.direction_for(key), "gamepad %s is recorded in [0]" % OS.get_keycode_string(key))
	# A second thumb lands before the first one lifts.
	_send_touch(_pad_point(pad, KEY_LEFT), true)
	await _frames(2)
	_send_touch(_pad_point(pad, KEY_UP), true, 1)
	await _frames(2)
	_check(_stored_direction(game) == InstructionDef.Direction.UP, "a second finger steers while the first is still down")
	await _shot("snake_gamepad")
	_send_touch(_pad_point(pad, KEY_LEFT), false)
	_send_touch(_pad_point(pad, KEY_UP), false, 1)
	await _frames(2)
	_check(pad._held.is_empty(), "lifting both fingers releases the buttons")
	await _touch_drag(_pad_point(pad, KEY_UP), _pad_point(pad, KEY_DOWN))
	_check(_stored_direction(game) == InstructionDef.Direction.DOWN, "sliding onto another arrow presses it")
	_check(game._page.offset == 0.0, "and the page stays still")
	var before := _stored_direction(game)
	await _tap(pad.get_global_rect().get_center() + Vector2(0, pad.size.y * 0.5 - 6.0))
	_check(game._running and _stored_direction(game) == before, "a touch just below the arrows does nothing")

func _pad_point(pad: SnakeGamepad, key: Key) -> Vector2:
	return pad.global_position + pad.key_rect(key).get_center()

func _stored_direction(game: SnakeGame) -> int:
	return SnakeKey.direction_for((game._vm as SnakeVM).memory[0])

# --- Checks -------------------------------------------------------------------

func _check_upright(game: Game, what: String) -> void:
	var stage := game._room.get_global_rect()
	var controls := game._control_bar.get_global_rect()
	var palette := game._palette.get_global_rect()
	var program := game._program_list.get_global_rect()
	_check(stage.end.y <= controls.position.y and controls.end.y <= palette.position.y and controls.end.y <= program.position.y, what + ": stage, then controls, then code")
	_check(palette.end.x <= program.position.x, what + ": instructions beside the program")
	_check_inside(game, what)

func _check_sideways(game: Game, what: String) -> void:
	_check(game._room.get_global_rect().end.x <= game._control_bar.global_position.x, what + ": sideways puts the controls beside the stage")
	_check_inside(game, what + " sideways")

func _check_inside(game: Game, what: String) -> void:
	# The page scrolls up and down, so only the sides are fixed.
	var screen := root.get_visible_rect().grow(0.5).grow_individual(0, 5000, 0, 5000)
	var height := root.get_visible_rect().size.y
	var first := maxf(game._control_bar.get_global_rect().end.y, game._room.get_global_rect().end.y) - game._room.global_position.y
	if game._briefing.is_collapsed():
		_check(first < height and first > height * 0.8, "%s: output and controls nearly fill the screen (%d of %d)" % [what, int(first), int(height)])
	_check(game._program_list.size.y > height * 0.85 and game._program_list.size.y < height, "%s: the code nearly fills the screen (%d)" % [what, int(game._program_list.size.y)])
	for panel: Control in [game._room, game._control_bar, game._palette, game._program_list, game._briefing, game._control_bar._settings_button]:
		if not screen.encloses(panel.get_global_rect()):
			_check(false, "%s: %s is on screen %s" % [what, panel.get_class(), panel.get_global_rect()])
	_check(game._program_list.size.y >= 90.0, "%s: room for the program (%d)" % [what, int(game._program_list.size.y)])

func _check_blocks(game: Game, what: String) -> void:
	var smallest := INF
	for i in game._level.palette.size():
		var block := _palette_block(game, i)
		smallest = minf(smallest, block.size.y)
		if block.get_global_rect().end.x > game._palette.get_global_rect().end.x + 0.5:
			_check(false, "%s: block %d fits the palette" % [what, i])
	for block in game._program_list._blocks:
		if block.op != InstructionDef.Op.END_IF:
			smallest = minf(smallest, block.size.y)
	_check(smallest >= 44.0, "%s: blocks are finger-sized (%d)" % [what, int(smallest)])

func _check_program_width(game: Game, what: String) -> void:
	for block in game._program_list._blocks:
		if block.op == InstructionDef.Op.TICK and game is SnakeGame:
			continue # Long calculation; the program scrolls sideways for it.
		var overflow := block.get_global_rect().end.x - game._program_list.get_global_rect().end.x
		if overflow > 0.0:
			_check(false, "%s: '%s' block is cut off by %d" % [what, InstructionDef.word_for(block.op), int(overflow)])

## Drag a jump's arrow, then its target box, onto other lines.
func _check_jump_drag(game: Game) -> void:
	var jump := Instruction.new(InstructionDef.Op.JUMP)
	game._program.add(jump)
	jump.jump_target_id = jump.id
	game._program_list.rebuild()
	await _frames(3)
	var list := game._program_list
	await _touch_drag(_middle(list._blocks[2]._target_button), _middle(list._blocks[0]))
	_check(jump.jump_target_id == game._program.instructions[0].id, "a finger drags the jump arrow to a line")
	_check(not InstructionBlock.has_active_click_pickup(), "which leaves no arrow in hand")
	await _touch_drag(_middle(list._target_boxes[jump.id]), _middle(list._blocks[1]))
	_check(jump.jump_target_id == game._program.instructions[1].id, "and drags the target box to another")
	_check(not InstructionBlock.has_active_click_pickup(), "which leaves no box in hand")
	game._program.remove_at(2)
	list.rebuild()
	await _frames(3)

func _check_palette_swipe(game: Game) -> void:
	var block := _palette_block(game, 2)
	var scroll := game._palette.get_child(game._palette.get_child_count() - 1) as ScrollContainer
	if scroll.get_v_scroll_bar().max_value <= scroll.size.y:
		print("      (palette needs no scrolling)")
		return
	var count := game._program.size()
	await _touch_drag(_middle(block), _middle(block) - Vector2(0, 90))
	_check(scroll.scroll_vertical > 30, "swiping up scrolls the instructions")
	_check(game._program.size() == count, "and adds nothing")
	_check(not InstructionBlock.has_active_click_pickup(), "and picks nothing up")
	scroll.scroll_vertical = 0
	await _frames(2)

func _check_edge_scroll(game: Game) -> void:
	var list := game._program_list
	list._scroll.scroll_vertical = 0
	await _frames(2)
	var from := _middle(_palette_block(game, 0))
	var bottom := Vector2(list.get_global_rect().get_center().x, list.get_global_rect().end.y - 20.0)
	# Straight down would scroll; resting first picks the block up.
	_send_touch(from, true)
	await create_timer(0.3).timeout
	await _slide(from, bottom)
	await create_timer(0.5).timeout
	_check(list._scroll.scroll_vertical > 40, "holding a block at the bottom scrolls the program")
	var count := game._program.size()
	_send_touch(bottom, false)
	await _frames(3)
	_check(game._program.size() == count + 1, "and it can still be dropped")

## Jump the page to the code or back to the stage.
func _show_code(game: Game, code: bool) -> void:
	game._page.stop()
	game._page.offset = game._page.max_offset() if code else 0.0
	game._layout_panels(root.get_visible_rect().size)

func _check_page_scroll(game: Game) -> void:
	_check(game._page.offset == 0.0, "the page starts at the output")
	await _touch_drag(Vector2(200, 600), Vector2(200, 100))
	await create_timer(1.0).timeout
	_check(is_equal_approx(game._page.offset, game._page.max_offset()), "a swipe up brings the code on screen")
	_check(root.get_visible_rect().grow(0.5).encloses(game._program_list.get_global_rect()), "all of the program panel is visible")
	await _shot("office_code_empty")
	await _touch_drag(game._program_list.global_position + Vector2(150, 100), game._program_list.global_position + Vector2(150, 640))
	await create_timer(1.0).timeout
	_check(game._page.offset < 1.0, "a swipe down returns to the output")
	# Pause before lifting, so there is no momentum to carry the page on.
	_send_touch(Vector2(200, 300), true)
	await _slide(Vector2(200, 300), Vector2(200, 230))
	await create_timer(0.15).timeout
	_check(game._page.offset > 50.0, "the page follows the finger")
	_send_touch(Vector2(200, 230), false)
	await create_timer(1.0).timeout
	_check(game._page.offset < 1.0, "stopping just short of the top settles on it")
	# A swipe that starts on a button must scroll, not press it.
	var run := _middle(game._control_bar._settings_button)
	await _touch_drag(run, run - Vector2(0, 200))
	_check(game._page.offset > 100.0 and (game._settings_overlay == null or not game._settings_overlay.visible), "swiping from a button scrolls without pressing it")
	_show_code(game, true)
	await _frames(2)

# --- Fingers ------------------------------------------------------------------

func _palette_block(game: Game, index: int) -> InstructionBlock:
	var blocks := game._palette.find_children("*", "PanelContainer", true, false).filter(func(node: Node) -> bool:
		return node is InstructionBlock and (node as Control).is_visible_in_tree())
	return blocks[index]

func _middle(control: Control) -> Vector2:
	return control.get_global_rect().get_center()

func _touch_drag(from: Vector2, to: Vector2, shot: String = "") -> void:
	_send_touch(from, true)
	await _slide(from, to)
	if not shot.is_empty():
		await _shot(shot)
	_send_touch(to, false)
	await _frames(3)

func _slide(from: Vector2, to: Vector2) -> void:
	await _frames(1)
	for i in range(1, STEPS + 1):
		var drag := InputEventScreenDrag.new()
		drag.position = _to_window(from.lerp(to, float(i) / STEPS))
		drag.relative = _to_window((to - from) / STEPS)
		Input.parse_input_event(drag)
		# Phone browsers also report the finger as a mouse with no button down.
		var ghost := InputEventMouseMotion.new()
		ghost.position = drag.position
		ghost.global_position = drag.position
		Input.parse_input_event(ghost)
		await _frames(1)

func _tap(point: Vector2) -> void:
	_send_touch(point, true)
	await _frames(1)
	_send_touch(point, false)
	await _frames(2)

func _send_touch(point: Vector2, pressed: bool, finger: int = 0) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = finger
	touch.position = _to_window(point)
	touch.pressed = pressed
	Input.parse_input_event(touch)

func _to_window(point: Vector2) -> Vector2:
	return root.get_final_transform() * point

func _resize(to: Vector2i) -> void:
	root.size = to
	await _frames(5)

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _shot(label: String) -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[0].path_join(label + ".png"))
