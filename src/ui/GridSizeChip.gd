class_name GridSizeChip
extends VBoxContainer

## The operand on a GRID block: one stepper for X (columns) and one for Y
## (rows). They are stacked so the block also fits a phone's narrow program.

signal value_changed()

const AXIS_FONT_SIZE := 17
const PHONE_ROW_SPACING := 3

var x_stepper: StepperChip
var y_stepper: StepperChip

func _init(instruction: Instruction) -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	add_theme_constant_override("separation", PHONE_ROW_SPACING if PhoneLayout.active else VisualTheme.scaled_int(4, 1, 20))
	x_stepper = _add_axis("X", instruction, &"param")
	y_stepper = _add_axis("Y", instruction, &"param_y")

## A letter and the stepper that changes `property` of the instruction.
func _add_axis(letter: String, instruction: Instruction, property: StringName) -> StepperChip:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_theme_constant_override("separation", PhoneLayout.BLOCK_SPACING if PhoneLayout.active else VisualTheme.scaled_int(6, 2, 28))
	var label := Label.new()
	label.text = letter
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", Color.html(StepperChip.VALUE_TEXT))
	VisualTheme.apply_ui_font(label)
	VisualTheme.apply_font_size_mult(label, AXIS_FONT_SIZE, InstructionBlock.text_scale(), 6, 320)
	row.add_child(label)
	var stepper := StepperChip.new(instruction, property)
	stepper.value_changed.connect(func() -> void: value_changed.emit())
	row.add_child(stepper)
	add_child(row)
	return stepper
