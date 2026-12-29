class_name SettingsOverlay
extends Control

signal close_requested()
## Emitted once when the overlay closes, carrying every setting the user
## may have changed while it was open (settings are not applied live).
signal settings_confirmed(settings: Dictionary)
## Requests that the active instruction workspace page be cleared.
signal clear_current_page_requested()
## The player wants to leave this game for the screen that lists all of them.
signal main_menu_requested()

const TAB_ACCESSIBILITY := "accessibility"
const TAB_DATA := "data"
const TAB_PLAYER := "player"
const TAB_HELP := "help"
const KEYBOARD_SHORTCUTS := [
	{"input": "Space", "action": "Pick up or place the instruction under the pointer."},
	{"input": "X", "action": "Delete the hovered instruction from the program."},
	{"input": "Hold Shift or D + drag", "action": "In the Pixel Editor, paint every cell the mouse crosses. Use Shift with a trackpad."},
	{"input": "Shift + H", "action": "Show or hide the hint for the current level."},
	{"input": "+ / Numpad +", "action": "Increase the interface scale."},
	{"input": "- / Numpad -", "action": "Decrease the interface scale."},
	{"input": "Esc", "action": "Close Settings and return to the game."},
]
const MOUSE_SHORTCUTS := [
	{"input": "Left click", "action": "Use buttons and controls, including level and instruction-page selectors."},
	{"input": "Click address", "action": "Cycle the floor tile used by a numbered instruction."},
	{"input": "Click jump arrow", "action": "With click-to-pickup off, cycle a jump through the available target lines."},
	{"input": "Drag instruction", "action": "With click-to-pickup off, add an instruction from the palette or reorder a program line."},
	{"input": "Drop outside", "action": "Delete a program instruction by dropping or placing it outside the program."},
	{"input": "Drag jump target", "action": "With click-to-pickup off, drop a jump arrow or target box on a line to set its destination."},
	{"input": "Mouse wheel", "action": "Scroll long problem statements and programs."},
	{"input": "Ctrl/Cmd + left-drag", "action": "Resize the room, palette, problem, and program panels from a divider."},
	{"input": "Click, then click", "action": "With click-to-pickup enabled, pick up and place instructions or jump targets without holding the mouse button."},
]
## Granularity of the cursor-size slider (multiplier steps).
const CURSOR_SIZE_STEP := 0.25
## Instruction-font-size slider bounds and granularity (multiplier).
const INSTRUCTION_FONT_MIN := 1.0
const INSTRUCTION_FONT_MAX := 2.0
const INSTRUCTION_FONT_STEP := 0.1
## Snake board presets (cells per side).
const SNAKE_GRID_PRESETS := [15, 25, 35, 40, 50]
const PHONE_EDGE := 8.0
const PHONE_SLIDER_WIDTH := 84.0
const PHONE_SHORTCUT_WIDTH := 108.0
const PHONE_BUTTON_FONT_SIZE := 15
## Small enough to share one row with the menu and close buttons.
const PHONE_TITLE_FONT_SIZE := 17
const MENU_BUTTON_TEXT := "Main menu"
const PHONE_MENU_BUTTON_TEXT := "Menu"
const HCMSettingsScript := preload("res://src/ui/HCMSettings.gd")

var _settings: Dictionary = {}
var _active_tab := TAB_ACCESSIBILITY
var _panel: PanelContainer
var _tab_buttons: Dictionary = {}
var _content_scroll: ScrollContainer
var _content: VBoxContainer
var _toggles: Dictionary = {}
## key -> HSlider, so _sync_toggles can refresh numeric rows too.
var _sliders: Dictionary = {}
var _grid_size_buttons: Dictionary = {}
var _grid_size_label: Label

func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP

func _ready() -> void:
	theme = VisualTheme.make_ui_theme()
	set_anchors_preset(Control.PRESET_FULL_RECT)
	offset_left = 0.0
	offset_top = 0.0
	offset_right = 0.0
	offset_bottom = 0.0
	_build()

func setup(settings: Dictionary) -> void:
	_settings = settings.duplicate()
	_sync_toggles()

func open() -> void:
	visible = true
	_active_tab = TAB_ACCESSIBILITY
	_refresh_tabs()
	_refresh_content()

func close() -> void:
	visible = false
	settings_confirmed.emit(_settings.duplicate())

func apply_ui_scale() -> void:
	theme = VisualTheme.make_ui_theme()
	if get_child_count() > 0:
		for child in get_children():
			child.queue_free()
		_tab_buttons.clear()
		_toggles.clear()
		_sliders.clear()
		_build()
		_sync_toggles()

func _build() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color.html(VisualTheme.ROOM_FLOOR_DARK)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = _panel_size()
	_panel.add_theme_stylebox_override("panel", _panel_style())
	center.add_child(_panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, VisualTheme.scaled_int(18, 8, 48))
	_panel.add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", VisualTheme.scaled_int(14, 6, 36))
	margin.add_child(root)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", VisualTheme.scaled_int(10, 4, 28))
	root.add_child(header)

	var title := Label.new()
	title.text = "Settings"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color", Color.html(VisualTheme.PAPER))
	VisualTheme.apply_font_size(title, PHONE_TITLE_FONT_SIZE if PhoneLayout.active else 30, 14, 72)
	header.add_child(title)

	var menu_button := _make_button(PHONE_MENU_BUTTON_TEXT if PhoneLayout.active else MENU_BUTTON_TEXT)
	menu_button.tooltip_text = "Leave this game and choose another"
	menu_button.pressed.connect(func() -> void: main_menu_requested.emit())
	header.add_child(menu_button)

	var close_button := _make_button("X")
	close_button.tooltip_text = "Close"
	close_button.pressed.connect(func() -> void: close_requested.emit())
	header.add_child(close_button)

	# A phone is too narrow for side tabs, so they go in rows above the content.
	var body: BoxContainer = VBoxContainer.new() if PhoneLayout.active else HBoxContainer.new()
	body.add_theme_constant_override("separation", VisualTheme.scaled_int(14, 6, 36))
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	var tabs: Container
	if PhoneLayout.active:
		tabs = HFlowContainer.new()
	else:
		tabs = VBoxContainer.new()
		tabs.custom_minimum_size = Vector2(VisualTheme.scaled(260.0, 170.0, 380.0), 0)
		tabs.add_theme_constant_override("separation", VisualTheme.scaled_int(VisualTheme.UI_PANEL_RADIUS, 6, 72))
	body.add_child(tabs)

	_add_tab_button(tabs, TAB_ACCESSIBILITY, "Accessibility")
	_add_tab_button(tabs, TAB_DATA, "Data")
	_add_tab_button(tabs, TAB_PLAYER, "Player")
	_add_tab_button(tabs, TAB_HELP, "Help")

	_content_scroll = ScrollContainer.new()
	_content_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_content_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_content_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_content_scroll)

	_content = VBoxContainer.new()
	_content.add_theme_constant_override("separation", VisualTheme.scaled_int(12, 5, 32))
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_scroll.add_child(_content)

	_refresh_tabs()
	_refresh_content()

func _add_tab_button(parent: Container, key: String, text: String) -> void:
	var button := _make_button(text)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.pressed.connect(_select_tab.bind(key))
	parent.add_child(button)
	_tab_buttons[key] = button

func _select_tab(key: String) -> void:
	_active_tab = key
	_refresh_tabs()
	_refresh_content()

func _refresh_tabs() -> void:
	for key in _tab_buttons.keys():
		var button: Button = _tab_buttons[key]
		_apply_button_style(button, key == _active_tab)

func _refresh_content() -> void:
	for child in _content.get_children():
		child.queue_free()
	_content_scroll.set_deferred("scroll_vertical", 0)
	_toggles.clear()
	_sliders.clear()
	_grid_size_buttons.clear()
	_grid_size_label = null

	match _active_tab:
		TAB_ACCESSIBILITY:
			_add_accessibility_options()
		TAB_DATA:
			_add_data_options()
		TAB_PLAYER:
			_add_player_options()
		TAB_HELP:
			_add_help_options()

func _add_accessibility_options() -> void:
	_add_toggle(HCMSettingsScript.SHOW_HINT_BUTTON, "Show hint button")
	_add_toggle(HCMSettingsScript.SHOW_OUTBOX_EXPECTED_BOXES, "Show expected outbox boxes")
	_add_toggle(HCMSettingsScript.CLICK_TO_PICKUP_INSTRUCTION_BOX, "Click to pickup instruction box")
	_add_toggle(HCMSettingsScript.CUSTOM_CURSOR, "Custom cursor")
	_add_slider(HCMSettingsScript.CURSOR_SIZE, "Cursor size",
			SoftwareCursor.MIN_SIZE_SCALE, SoftwareCursor.MAX_SIZE_SCALE, CURSOR_SIZE_STEP)
	_add_slider(HCMSettingsScript.INSTRUCTION_FONT_SCALE, "Instruction font size",
			INSTRUCTION_FONT_MIN, INSTRUCTION_FONT_MAX, INSTRUCTION_FONT_STEP)

## Player tab: Snake board size. Shown in both scenes since the settings file
## is shared; it only affects the Snake scene.
func _add_player_options() -> void:
	_grid_size_label = Label.new()
	_grid_size_label.add_theme_color_override("font_color", Color.html(VisualTheme.PAPER))
	VisualTheme.apply_font_size(_grid_size_label, 18, 10, 48)
	_content.add_child(_grid_size_label)
	var presets := HFlowContainer.new()
	presets.add_theme_constant_override("h_separation", VisualTheme.scaled_int(VisualTheme.UI_PANEL_RADIUS, 6, 72))
	presets.add_theme_constant_override("v_separation", VisualTheme.scaled_int(VisualTheme.UI_PANEL_RADIUS, 6, 72))
	_content.add_child(presets)
	for dimension in SNAKE_GRID_PRESETS:
		var button := _make_button(_cells_text(dimension))
		button.toggle_mode = true
		button.pressed.connect(_on_grid_size_selected.bind(dimension))
		presets.add_child(button)
		_grid_size_buttons[dimension] = button
	_sync_grid_size()

func _on_grid_size_selected(dimension: int) -> void:
	_settings[HCMSettingsScript.SNAKE_GRID_SIZE] = dimension
	_sync_grid_size()

func _sync_grid_size() -> void:
	var dimension := int(_settings.get(HCMSettingsScript.SNAKE_GRID_SIZE, SnakeState.DEFAULT_GRID_SIZE))
	if is_instance_valid(_grid_size_label):
		_grid_size_label.text = "Snake board size: " + _cells_text(dimension)
	for preset in _grid_size_buttons:
		var button: Button = _grid_size_buttons[preset]
		button.set_pressed_no_signal(preset == dimension)
		_apply_button_style(button, preset == dimension)

func _add_data_options() -> void:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", _row_style())
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(row)

	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, VisualTheme.scaled_int(14, 6, 32))
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, VisualTheme.scaled_int(10, 5, 28))
	row.add_child(margin)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", VisualTheme.scaled_int(10, 5, 24))
	margin.add_child(content)

	var title := Label.new()
	title.text = "Instruction workspace"
	title.add_theme_color_override("font_color", Color.html(VisualTheme.PAPER))
	VisualTheme.apply_font_size(title, 22, 12, 60)
	content.add_child(title)

	var description := Label.new()
	description.text = "Remove all placed instructions from the current page."
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.add_theme_color_override("font_color", Color.html(VisualTheme.PAPER))
	VisualTheme.apply_font_size(description, 16, 9, 42)
	content.add_child(description)

	var clear_button := _make_button("Clear current page")
	clear_button.tooltip_text = "Remove every instruction from the current page"
	clear_button.pressed.connect(func() -> void: clear_current_page_requested.emit())
	content.add_child(clear_button)

func _add_help_options() -> void:
	_add_shortcut_section("Keyboard", KEYBOARD_SHORTCUTS)
	_add_shortcut_section("Mouse", MOUSE_SHORTCUTS)

func _add_shortcut_section(title_text: String, shortcuts: Array) -> void:
	var title := Label.new()
	title.text = title_text
	title.add_theme_color_override("font_color", Color.html(VisualTheme.SUN))
	VisualTheme.apply_font_size(title, 22, 12, 60)
	_content.add_child(title)

	for shortcut in shortcuts:
		_add_shortcut_row(str(shortcut["input"]), str(shortcut["action"]))

func _add_shortcut_row(input_text: String, action_text: String) -> void:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", _row_style())
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(row)

	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, VisualTheme.scaled_int(14, 6, 32))
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, VisualTheme.scaled_int(10, 5, 28))
	row.add_child(margin)

	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", VisualTheme.scaled_int(16, 7, 36))
	margin.add_child(line)

	var input_label := Label.new()
	input_label.text = input_text
	input_label.custom_minimum_size.x = VisualTheme.scaled(190.0, 120.0, 300.0)
	if PhoneLayout.active:
		input_label.custom_minimum_size.x = PHONE_SHORTCUT_WIDTH
		input_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	input_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	input_label.add_theme_color_override("font_color", Color.html(VisualTheme.SUN))
	VisualTheme.apply_font_size(input_label, 17, 9, 44)
	line.add_child(input_label)

	var action_label := Label.new()
	action_label.text = action_text
	action_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	action_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	action_label.add_theme_color_override("font_color", Color.html(VisualTheme.PAPER))
	VisualTheme.apply_font_size(action_label, 17, 9, 44)
	line.add_child(action_label)

func _add_empty_section(title_text: String) -> void:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", _row_style())
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(row)

	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, VisualTheme.scaled_int(14, 6, 32))
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, VisualTheme.scaled_int(10, 5, 28))
	row.add_child(margin)

	var title := Label.new()
	title.text = title_text
	title.add_theme_color_override("font_color", Color.html(VisualTheme.PAPER))
	VisualTheme.apply_font_size(title, 24, 12, 64)
	margin.add_child(title)

func _add_toggle(key: String, text: String) -> void:
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", _row_style())
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(row)

	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, VisualTheme.scaled_int(14, 6, 32))
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, VisualTheme.scaled_int(10, 5, 28))
	row.add_child(margin)

	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", VisualTheme.scaled_int(12, 6, 28))
	margin.add_child(line)

	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color.html(VisualTheme.PAPER))
	VisualTheme.apply_font_size(label, 18, 10, 48)
	line.add_child(label)

	_wrap_on_phone(label)
	var toggle := CheckButton.new()
	toggle.button_pressed = bool(_settings.get(key, false))
	toggle.toggled.connect(_on_toggle_changed.bind(key))
	line.add_child(toggle)
	_toggles[key] = toggle

## Adds a labelled HSlider row (same visual row style as the toggles) whose
## value is shown as a percentage; applied only once the overlay closes.
## `value_text` formats the number shown beside the slider; defaults to a percentage.
func _add_slider(key: String, text: String, min_value: float, max_value: float, step: float, value_text: Callable = Callable()) -> void:
	if not value_text.is_valid():
		value_text = _percent_text
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", _row_style())
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(row)

	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, VisualTheme.scaled_int(14, 6, 32))
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, VisualTheme.scaled_int(10, 5, 28))
	row.add_child(margin)

	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", VisualTheme.scaled_int(12, 6, 28))
	margin.add_child(line)

	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color.html(VisualTheme.PAPER))
	VisualTheme.apply_font_size(label, 18, 10, 48)
	line.add_child(label)

	_wrap_on_phone(label)
	var value_label := Label.new()
	value_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value_label.add_theme_color_override("font_color", Color.html(VisualTheme.PAPER))
	VisualTheme.apply_font_size(value_label, 18, 10, 48)

	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.value = float(_settings.get(key, min_value))
	slider.custom_minimum_size = Vector2(PHONE_SLIDER_WIDTH if PhoneLayout.active else VisualTheme.scaled(240.0, 150.0, 420.0), 0)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(_on_slider_changed.bind(key, value_label, value_text))
	line.add_child(slider)

	value_label.text = value_text.call(slider.value)
	line.add_child(value_label)
	_sliders[key] = slider

## Let a long setting name use two lines instead of pushing its control away.
func _wrap_on_phone(label: Label) -> void:
	if PhoneLayout.active:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		VisualTheme.apply_font_size(label, PHONE_BUTTON_FONT_SIZE)

func _on_toggle_changed(enabled: bool, key: String) -> void:
	_settings[key] = enabled

func _on_slider_changed(value: float, key: String, value_label: Label, value_text: Callable) -> void:
	_settings[key] = value
	value_label.text = value_text.call(value)

static func _percent_text(value: float) -> String:
	return "%d%%" % roundi(value * 100.0)

static func _cells_text(value: float) -> String:
	return "%d x %d" % [roundi(value), roundi(value)]

func _sync_toggles() -> void:
	_sync_grid_size()
	for key in _toggles.keys():
		var toggle: CheckButton = _toggles[key]
		toggle.set_pressed_no_signal(bool(_settings.get(key, false)))
	for key in _sliders.keys():
		var slider: HSlider = _sliders[key]
		slider.set_value_no_signal(float(_settings.get(key, slider.min_value)))

func _make_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	VisualTheme.apply_button_size(button, Vector2(60, 48), PHONE_BUTTON_FONT_SIZE if PhoneLayout.active else 20, 36.0)
	_apply_button_style(button, false)
	return button

func _panel_size() -> Vector2:
	var viewport_size := get_viewport_rect().size
	if PhoneLayout.active:
		return viewport_size - Vector2.ONE * PHONE_EDGE * 2.0
	return Vector2(
		clampf(viewport_size.x * 0.74, VisualTheme.scaled(860.0, 560.0, 1200.0), VisualTheme.scaled(1480.0, 920.0, 1800.0)),
		clampf(viewport_size.y * 0.76, VisualTheme.scaled(660.0, 440.0, 920.0), VisualTheme.scaled(1060.0, 700.0, 1280.0))
	)

func _apply_button_style(button: Button, active: bool) -> void:
	var fill := VisualTheme.SUN if active else "#2A312D"
	var border := "#A06D11" if active else "#59655B"
	var text := Color.html(VisualTheme.INK) if active else Color.html(VisualTheme.PAPER)
	var normal := VisualTheme.make_box_style(fill, border, VisualTheme.UI_CHIP_RADIUS)
	var hover := VisualTheme.make_box_style("#E7B840" if active else "#3C463F", border, VisualTheme.UI_CHIP_RADIUS)
	for style in [normal, hover]:
		style.content_margin_left = VisualTheme.scaled(16.0, 8.0, 40.0)
		style.content_margin_right = VisualTheme.scaled(16.0, 8.0, 40.0)
		style.content_margin_top = VisualTheme.scaled(8.0, 4.0, 24.0)
		style.content_margin_bottom = VisualTheme.scaled(8.0, 4.0, 24.0)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", normal)
	VisualTheme.set_button_font_color(button, text)

func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color.html(VisualTheme.ROOM_WALL)
	style.border_color = Color.html(VisualTheme.PAPER)
	style.set_border_width_all(VisualTheme.scaled_int(4, 2, 18))
	style.set_corner_radius_all(VisualTheme.scaled_int(VisualTheme.UI_PANEL_RADIUS, 6, 72))
	return style

func _row_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color.html("#222922")
	style.border_color = Color.html("#59655B")
	style.set_border_width_all(VisualTheme.scaled_int(2, 1, 10))
	style.set_corner_radius_all(VisualTheme.scaled_int(VisualTheme.UI_BLOCK_RADIUS, 3, 40))
	return style
