class_name PixelFileBar
extends HBoxContainer

## The strip under the drawing: the open file's name, and picture buttons to
## start a new drawing, read the file as text, or find it in its folder. In a
## web browser the last two are replaced by one that downloads the file.

signal new_requested()
signal text_requested()
signal folder_requested()
signal download_requested()

const BAR_HEIGHT := 48.0
const PHONE_BAR_HEIGHT := 40.0
const ICON_WIDTH := 24
const NAME_FONT_SIZE := 20
## Small enough for a name like "character 2.saksm" between the buttons.
const PHONE_NAME_FONT_SIZE := 15
const BUTTON_FILL := "#2A312D"
const BUTTON_BORDER := "#59655B"
const BUTTON_HOVER_FILL := "#3C463F"

var _name_label: Label
var _buttons: Array[Button] = []

func _init() -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add_button("plus", "Start a new drawing (this one stays saved)", new_requested)
	_name_label = Label.new()
	_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.add_theme_color_override("font_color", Color.html(VisualTheme.PAPER))
	add_child(_name_label)
	if OS.has_feature("web"):
		_add_button("square.and.arrow.down.fill", "Download the saved file (drop it on this page to open it again)", download_requested)
	else:
		_add_button("doc.text.fill", "Read the saved file as text", text_requested)
		_add_button("folder.fill", "Show the saved file in its folder", folder_requested)
	apply_ui_scale()

static func bar_height() -> float:
	return PHONE_BAR_HEIGHT if PhoneLayout.active else VisualTheme.scaled(BAR_HEIGHT, 28.0, 120.0)

func set_file_name(file_name: String) -> void:
	_name_label.text = file_name

func apply_ui_scale() -> void:
	add_theme_constant_override("separation", VisualTheme.scaled_int(12, 4, 40))
	VisualTheme.apply_font_size(_name_label, PHONE_NAME_FONT_SIZE if PhoneLayout.active else NAME_FONT_SIZE)
	for button in _buttons:
		button.custom_minimum_size = Vector2.ONE * bar_height()
		button.add_theme_constant_override("icon_max_width", VisualTheme.scaled_int(ICON_WIDTH, 14, 56))

func _add_button(symbol: String, tooltip: String, requested: Signal) -> void:
	var button := Button.new()
	button.icon = SFSymbols.texture(symbol, Color.html(VisualTheme.PAPER))
	button.tooltip_text = tooltip
	button.expand_icon = true
	button.focus_mode = Control.FOCUS_NONE
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	var normal := VisualTheme.make_box_style(BUTTON_FILL, BUTTON_BORDER, VisualTheme.UI_BLOCK_RADIUS)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", VisualTheme.make_box_style(BUTTON_HOVER_FILL, VisualTheme.PAPER, VisualTheme.UI_BLOCK_RADIUS))
	button.add_theme_stylebox_override("pressed", normal)
	button.pressed.connect(func() -> void: requested.emit())
	add_child(button)
	_buttons.append(button)
