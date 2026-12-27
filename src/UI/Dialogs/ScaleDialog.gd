class_name ScaleDialog
extends ConfirmationDialog
## Scales the selected pixels, or the entire canvas if there is no selection.

const MENU_ID := 200
const INTERPOLATIONS: Dictionary[String, int] = {
	"Nearest": Image.INTERPOLATE_NEAREST,
	"Bilinear": Image.INTERPOLATE_BILINEAR,
	"Cubic": Image.INTERPOLATE_CUBIC,
	"Lanczos": Image.INTERPOLATE_LANCZOS,
	"Scale3X": DrawingAlgos.Interpolation.SCALE3X,
	"cleanEdge": DrawingAlgos.Interpolation.CLEANEDGE,
	"OmniScale": DrawingAlgos.Interpolation.OMNISCALE,
}

var width_slider := ValueSlider.new()
var height_slider := ValueSlider.new()
var ratio_button := CheckBox.new()
var interpolation_button := OptionButton.new()
var size_label := Label.new()

var _original_size := Vector2i.ONE


static func add_menu_item(menu: PopupMenu) -> void:
	MenuBuilder.add_item(menu, MENU_ID, "Scale...", &"scale_selection")
	var dialog := ScaleDialog.new()
	menu.add_child(dialog)
	menu.id_pressed.connect(
		func(id: int):
			if id == MENU_ID:
				dialog.popup_centered()
	)


func _init() -> void:
	title = "Scale"
	visible = false
	for slider: ValueSlider in [width_slider, height_slider]:
		slider.min_value = 1
		slider.max_value = 800
		slider.allow_greater = true
		slider.suffix = "%"
		slider.custom_minimum_size = Vector2(200, 24)
		slider.value_changed.connect(_on_value_changed)
	ratio_button.text = "Keep the aspect ratio"
	ratio_button.button_pressed = true
	ratio_button.toggled.connect(func(_pressed: bool): _on_value_changed(width_slider.value))
	for interpolation_name in INTERPOLATIONS:
		interpolation_button.add_item(interpolation_name, INTERPOLATIONS[interpolation_name])
	var grid := GridContainer.new()
	grid.columns = 2
	var rows: Dictionary[String, Control] = {
		"Width:": width_slider, "Height:": height_slider, "Interpolation:": interpolation_button
	}
	for text in rows:
		var label := Label.new()
		label.text = text
		grid.add_child(label)
		rows[text].size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(rows[text])
	var vbox := VBoxContainer.new()
	vbox.add_child(grid)
	vbox.add_child(ratio_button)
	size_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	vbox.add_child(size_label)
	add_child(vbox)
	about_to_popup.connect(_on_about_to_popup)
	visibility_changed.connect(func(): Global.dialog_open(visible))
	confirmed.connect(
		func(): ImageCommands.scale_to(_get_new_size(), interpolation_button.get_selected_id())
	)


func _on_about_to_popup() -> void:
	_original_size = ImageCommands.get_scalable_size()
	width_slider.value = 100
	height_slider.value = 100
	_on_value_changed(100)


func _get_new_size() -> Vector2i:
	var factor := Vector2(width_slider.value, height_slider.value) / 100.0
	return Vector2i((Vector2(_original_size) * factor).round()).max(Vector2i.ONE)


func _on_value_changed(value: float) -> void:
	if ratio_button.button_pressed:
		width_slider.set_value_no_signal_update_display(value)
		height_slider.set_value_no_signal_update_display(value)
	var new_size := _get_new_size()
	size_label.text = (
		"%s×%s → %s×%s" % [_original_size.x, _original_size.y, new_size.x, new_size.y]
	)
