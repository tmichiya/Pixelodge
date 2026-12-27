class_name EditUnitDialog
extends AcceptDialog
## The settings of [EditUnit].

const MODE_NAMES: PackedStringArray = [
	"Size in pixels", "Divisions of the canvas", "Follow the first grid", "Follow the second grid"
]


func _ready() -> void:
	title = "Edit unit settings"
	var grid := GridContainer.new()
	grid.columns = 4
	add_child(grid)
	for i in EditUnit.UNIT_COUNT:
		_add_unit(grid, i + 1)


func _add_unit(grid: GridContainer, number: int) -> void:
	var label := Label.new()
	label.text = "Edit unit %s:" % number
	var mode_button := OptionButton.new()
	for mode_name in MODE_NAMES:
		mode_button.add_item(mode_name)
	mode_button.selected = Tools.edit_unit.modes[number - 1]
	var x_box := _create_spin_box(Tools.edit_unit.values[number - 1].x)
	var y_box := _create_spin_box(Tools.edit_unit.values[number - 1].y)
	for control: Control in [label, mode_button, x_box, y_box]:
		grid.add_child(control)
	var update := func(_value = null) -> void:
		var mode := mode_button.selected as EditUnit.Mode
		Tools.edit_unit.set_unit(number, mode, Vector2i(int(x_box.value), int(y_box.value)))
		# The value is still used as a fallback if the second grid does not exist.
		x_box.editable = mode != EditUnit.Mode.FIRST_GRID
		y_box.editable = x_box.editable
	mode_button.item_selected.connect(update)
	x_box.value_changed.connect(update)
	y_box.value_changed.connect(update)
	update.call()


func _create_spin_box(value: int) -> SpinBox:
	var spin_box := SpinBox.new()
	spin_box.min_value = 1
	spin_box.max_value = 16384
	spin_box.value = value
	return spin_box
