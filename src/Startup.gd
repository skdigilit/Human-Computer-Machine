extends Control

const SNAKE_SCENE := "res://snake_main.tscn"
const PIXEL_SCENE := "res://pixel_main.tscn"
const MAIN_SCENE := "res://game_main.tscn"

const PHONE_MENU_WIDTH := 320.0
const PHONE_TITLE_FONT_SIZE := 30

@onready var _options: VBoxContainer = $Center/Options
@onready var _desktop_menu_width: float = _options.custom_minimum_size.x
@onready var _desktop_title_font_size: int = %Title.get_theme_font_size("font_size")
@onready var _snake_button: Button = %SnakeButton
@onready var _pixel_button: Button = %PixelButton
@onready var _main_button: Button = %MainButton
@onready var _error_label: Label = %ErrorLabel


func _ready() -> void:
	WindowFitter.fit_once(get_window())
	get_window().size_changed.connect(_fit_menu)
	_fit_menu()
	theme = VisualTheme.make_ui_theme()
	%Background.color = Color.html(VisualTheme.ROOM_FLOOR)
	%Title.add_theme_color_override("font_color", Color.html(VisualTheme.PAPER))
	%Subtitle.add_theme_color_override("font_color", Color.html(VisualTheme.PAPER))
	_error_label.add_theme_color_override("font_color", Color.html(VisualTheme.CORAL))
	_style_button(_snake_button, VisualTheme.BOX_FILL)
	_style_button(_pixel_button, VisualTheme.SKY)
	_style_button(_main_button, VisualTheme.SUN)
	_snake_button.pressed.connect(_open_scene.bind(SNAKE_SCENE))
	_pixel_button.pressed.connect(_open_scene.bind(PIXEL_SCENE))
	_main_button.pressed.connect(_open_scene.bind(MAIN_SCENE))
	_snake_button.grab_focus()


## Narrow the menu on a phone; called again whenever the screen changes.
func _fit_menu() -> void:
	PhoneLayout.refresh(get_window())
	_options.custom_minimum_size.x = PHONE_MENU_WIDTH if PhoneLayout.active else _desktop_menu_width
	%Title.add_theme_font_size_override("font_size", PHONE_TITLE_FONT_SIZE if PhoneLayout.active else _desktop_title_font_size)


func _style_button(button: Button, fill: String) -> void:
	VisualTheme.set_button_font_color(button, Color.html(VisualTheme.INK))
	button.add_theme_stylebox_override("normal", VisualTheme.make_box_style(fill, fill))
	button.add_theme_stylebox_override("hover", VisualTheme.make_box_style(fill, VisualTheme.PAPER))
	button.add_theme_stylebox_override("pressed", VisualTheme.make_box_style(VisualTheme.PAPER, fill))
	var focus := VisualTheme.make_box_style(fill, VisualTheme.PAPER)
	focus.draw_center = false
	button.add_theme_stylebox_override("focus", focus)


func _open_scene(path: String) -> void:
	var error := get_tree().change_scene_to_file(path)
	if error != OK:
		_error_label.text = "Could not open the game. Please try again."
		_error_label.show()
		push_error("Could not open %s: %s" % [path, error_string(error)])
