extends ShaderEffectDialog
## Changes which values become black and white, separately or for all channels at once.

enum Levels { INPUT_BLACK, GAMMA, INPUT_WHITE, OUTPUT_BLACK, OUTPUT_WHITE }
enum Channel { RGB, RED, GREEN, BLUE }

const DEFAULT_VALUES: PackedFloat32Array = [0, 1, 255, 0, 255]

var _channel_button := OptionButton.new()
var _histogram := Histogram.new()
var _sliders: Array[ValueSlider] = []


class Histogram:
	extends Control
	## Shows how many pixels have each value, from black on the left to white on the right.

	const VALUES := 256

	var _counts := PackedInt32Array()

	func _init() -> void:
		custom_minimum_size = Vector2(VALUES, 80)

	func count_pixels(image: Image, channel: Channel) -> void:
		_counts.resize(VALUES)
		_counts.fill(0)
		var copy := image.duplicate() as Image
		copy.convert(Image.FORMAT_RGBA8)
		# Reading a part of the pixels is enough for the histograms of big images.
		var data := copy.get_data()
		@warning_ignore("integer_division")
		var step := maxi(copy.get_width() * copy.get_height() / 65536, 1) * 4
		for i in range(0, data.size(), step):
			if data[i + 3] == 0:
				continue
			if channel == Channel.RGB:
				for j in 3:
					_counts[data[i + j]] += 1
			else:
				_counts[data[i + channel - 1]] += 1
		queue_redraw()

	func get_count(value: int) -> int:
		return _counts[value]

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.4))
		var highest := 0
		for count in _counts:
			highest = maxi(highest, count)
		if highest == 0:
			return
		var width := size.x / VALUES
		for i in _counts.size():
			if _counts[i] == 0:
				continue
			# The square root makes the values that only have a few pixels easier to see.
			var height := maxf(size.y * sqrt(float(_counts[i]) / highest), 1.0)
			draw_rect(Rect2(i * width, size.y - height, width, height), Color.WHITE)


func _ready() -> void:
	shader_inc = load("res://src/Shaders/Effects/Levels.gdshaderinc")
	super()
	for channel_name: String in ["RGB", "Red", "Green", "Blue"]:
		_channel_button.add_item(channel_name)
	_channel_button.item_selected.connect(
		func(_index: int):
			_update_histogram()
			update_preview()
	)
	_options_container.add_child(_channel_button)
	_options_container.add_child(_histogram)
	_sliders.append(_add_slider("Input black", 0, 254, 0))
	_sliders.append(_add_slider("Gamma", 0.1, 10, 1, 0.01))
	_sliders.append(_add_slider("Input white", 1, 255, 255))
	_sliders.append(_add_slider("Output black", 0, 255, 0))
	_sliders.append(_add_slider("Output white", 0, 255, 255))
	_sliders[Levels.INPUT_BLACK].value_changed.connect(_on_input_black_changed)
	_sliders[Levels.INPUT_WHITE].value_changed.connect(_on_input_white_changed)
	affect_option_button.item_selected.connect(func(_index: int): _update_histogram())


func _about_to_popup() -> void:
	for i in _sliders.size():
		_sliders[i].value = DEFAULT_VALUES[i]
	super()


func _forget_sources() -> void:
	super()
	if visible:
		_update_histogram()


func _get_params() -> Dictionary:
	var channel := _channel_button.selected
	return {
		"input_black": animate_panel.get_animated_value(commit_idx, Levels.INPUT_BLACK),
		"gamma": animate_panel.get_animated_value(commit_idx, Levels.GAMMA),
		"input_white": animate_panel.get_animated_value(commit_idx, Levels.INPUT_WHITE),
		"output_black": animate_panel.get_animated_value(commit_idx, Levels.OUTPUT_BLACK),
		"output_white": animate_panel.get_animated_value(commit_idx, Levels.OUTPUT_WHITE),
		"red": channel in [Channel.RGB, Channel.RED],
		"green": channel in [Channel.RGB, Channel.GREEN],
		"blue": channel in [Channel.RGB, Channel.BLUE],
	}


func _update_histogram() -> void:
	var project := Global.current_project
	var image := Image.create_empty(project.size.x, project.size.y, false, Image.FORMAT_RGBA8)
	var frame := project.frames[project.current_frame]
	DrawingAlgos.blend_layers(image, frame, Vector2i.ZERO, project, affect == SELECTED_CELS)
	_histogram.count_pixels(image, _channel_button.selected as Channel)


## The black point must always be darker than the white point.
func _on_input_black_changed(value: float) -> void:
	var white := _sliders[Levels.INPUT_WHITE]
	white.value = maxf(white.value, value + 1)


func _on_input_white_changed(value: float) -> void:
	var black := _sliders[Levels.INPUT_BLACK]
	black.value = minf(black.value, value - 1)
