class_name PaletteShadesDialog
extends ConfirmationDialog
## Creates darker and lighter variations of a color, and adds them to the palette.

signal colors_confirmed(colors: PackedColorArray)

const CONTENT_WIDTH := 320
const DEFAULT_COUNT := 7
const DEFAULT_RANGE := 50
const DEFAULT_HUE_SHIFT := 40

var color := Color.BLACK
var count_slider := _create_slider(3, 15, DEFAULT_COUNT)
var range_slider := _create_slider(0, 100, DEFAULT_RANGE)
var hue_shift_slider := _create_slider(0, 100, DEFAULT_HUE_SHIFT)
var preview := Preview.new()


## Shows the colors beside each other. The original one has a white frame.
class Preview:
	extends Control

	const HEIGHT := 32

	var colors := PackedColorArray()
	var framed_index := -1

	func _init() -> void:
		custom_minimum_size.y = HEIGHT

	func get_color_rect(index: int) -> Rect2:
		var start := roundf(size.x * index / colors.size())
		var end := roundf(size.x * (index + 1) / colors.size())
		return Rect2(start, 0, end - start, size.y)

	func _draw() -> void:
		for i in colors.size():
			draw_rect(get_color_rect(i), Color(colors[i], 1.0))
		if framed_index >= 0 and framed_index < colors.size():
			var rect := get_color_rect(framed_index)
			draw_rect(rect.grow(-1), Color.WHITE, false, 2.0)
			draw_rect(rect.grow(-2.5), Color.BLACK, false, 1.0)


func _init() -> void:
	title = "Create shadows and lights"
	ok_button_text = "Add to palette"

	var container := VBoxContainer.new()
	container.add_theme_constant_override(&"separation", 12)
	container.custom_minimum_size.x = CONTENT_WIDTH
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 16)
	grid.add_theme_constant_override(&"v_separation", 4)
	_add_row(grid, "Number of colors:", count_slider)
	_add_row(grid, "Brightness range:", range_slider)
	_add_row(grid, "Hue shift:", hue_shift_slider)
	container.add_child(grid)
	container.add_child(preview)
	var hint := Label.new()
	hint.text = "Shadows turn blue, lights turn yellow. 0 keeps the hue."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size.x = CONTENT_WIDTH
	container.add_child(hint)
	add_child(container)
	confirmed.connect(func(): colors_confirmed.emit(preview.colors))
	visibility_changed.connect(_on_visibility_changed)


func open(new_color: Color) -> void:
	color = new_color
	_update_preview()
	reset_size()
	popup_centered_clamped()


func _create_slider(minimum: int, maximum: int, value: int) -> ValueSlider:
	var slider := ValueSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(_value: float): _update_preview())
	return slider


func _add_row(grid: GridContainer, text: String, slider: ValueSlider) -> void:
	var label := Label.new()
	label.text = text
	grid.add_child(label)
	grid.add_child(slider)


func _update_preview() -> void:
	var count := int(count_slider.value)
	preview.colors = PaletteColorTools.create_shades(
		color, count, range_slider.value / 100.0, hue_shift_slider.value
	)
	preview.framed_index = PaletteColorTools.get_original_shade_index(count)
	preview.queue_redraw()


func _on_visibility_changed() -> void:
	Global.dialog_open(visible)
