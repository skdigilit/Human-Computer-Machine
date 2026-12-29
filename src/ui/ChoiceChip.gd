class_name ChoiceChip
extends Button

## The picture-menu operand on a block ("jump if [🥕]", "face [→]"). Shows an
## icon for the current choice; clicking opens a popup menu listing every
## choice as icon + word so young players can pick by picture. The chosen index
## is written straight into Instruction.param.

signal choice_changed()

const ICON_TINT := "#3A3526"
const MENU_ICON_TINT := "#F7F2DE"
## Space between menu rows on a phone, so each row is easy to tap.
const PHONE_MENU_SPACING := 18

## Choice tags (InstructionDef.CHOICE_TAG) the current level offers. A tagged
## choice stays out of the menu unless its tag is listed here, so a board with
## no power-up never offers "on power-up". Set by the game per level.
static var enabled_choice_tags: Array[String] = []

## Colors the current level offers; empty offers them all. Set by the game per level.
static var offered_colors: Array[int] = []

var instruction: Instruction
var _choices: Array[Dictionary] = []
var _menu: PopupMenu

func _init(p_instruction: Instruction) -> void:
	instruction = p_instruction
	_choices = InstructionDef.choices_for(instruction.op)
	focus_mode = Control.FOCUS_NONE
	expand_icon = true
	alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	var style := VisualTheme.make_box_style("#F3ECD8", "#B9AE8C")
	add_theme_stylebox_override("normal", style)
	add_theme_stylebox_override("hover", VisualTheme.make_box_style("#FFF3CF", "#B9AE8C"))
	add_theme_stylebox_override("pressed", style)
	_menu = PopupMenu.new()
	_menu.id_pressed.connect(_on_menu_pick)
	add_child(_menu)
	pressed.connect(_open_menu)
	apply_ui_scale()
	refresh()

## Size the chip like the other operand chips, scaled with the instruction font.
func apply_ui_scale() -> void:
	var edge := VisualTheme.scaled(30.0 * InstructionBlock.text_scale(), 18.0, 140.0)
	custom_minimum_size = PhoneLayout.chip_size(Vector2(edge * 1.3, edge))
	add_theme_constant_override("icon_max_width", int(edge * 0.75))
	_rebuild_menu()

## Show the icon and tooltip for the current param.
func refresh() -> void:
	var choice := _current_choice()
	if choice.is_empty():
		icon = null
		text = "?"
		return
	text = ""
	icon = _choice_texture(choice, ICON_TINT)
	tooltip_text = String(choice["label"])

func _current_choice() -> Dictionary:
	if instruction.param >= 0 and instruction.param < _choices.size():
		return _choices[instruction.param]
	return {}

func _rebuild_menu() -> void:
	_menu.clear()
	var font_size := VisualTheme.scaled_int(18.0 * InstructionBlock.font_scale, 10, 72)
	_menu.add_theme_font_size_override("font_size", font_size)
	_menu.add_theme_constant_override("icon_max_width", int(font_size * 1.4))
	if PhoneLayout.active:
		_menu.add_theme_constant_override("v_separation", PHONE_MENU_SPACING)
	for i in _choices.size():
		var choice := _choices[i]
		if not _is_offered(choice) or not _is_color_offered(i):
			continue
		_menu.add_icon_item(_choice_texture(choice, MENU_ICON_TINT), String(choice["label"]), i)

## A choice's picture: a swatch for a colour, otherwise its tinted symbol.
static func _choice_texture(choice: Dictionary, tint: String) -> Texture2D:
	if choice.has(PixelColors.KEY_COLOR):
		return PixelColors.swatch_texture(String(choice[PixelColors.KEY_COLOR]))
	return SFSymbols.texture(String(choice["icon"]), Color.html(tint))

## Untagged choices are always offered; tagged ones only when the level enables the tag.
static func _is_offered(choice: Dictionary) -> bool:
	if not choice.has(InstructionDef.CHOICE_TAG):
		return true
	return enabled_choice_tags.has(String(choice[InstructionDef.CHOICE_TAG]))

func _is_color_offered(index: int) -> bool:
	return instruction.op != InstructionDef.Op.ADD_COLOR or offered_colors.is_empty() or offered_colors.has(index)

## The menu is rebuilt on open so it always matches the current level's tags.
func _open_menu() -> void:
	_rebuild_menu()
	_menu.position = Vector2i(get_screen_position() + Vector2(0.0, size.y))
	_menu.popup()

func _on_menu_pick(id: int) -> void:
	if id == instruction.param:
		return
	instruction.param = id
	refresh()
	choice_changed.emit()
