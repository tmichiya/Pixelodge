extends ImageEffect
## Replaces one or more colors of the image with other colors.

## If [code]false[/code], only one color can be replaced at a time.
@export var has_multiple_pairs := false

var _pairs: Array[ColorPair] = []
var _pair_container := VBoxContainer.new()
var _swap_check_box := CheckBox.new()


class ColorPair:
	extends HBoxContainer
	## The color to look for, and the color that replaces it.

	signal changed
	signal removed

	var target_button := ColorPickerButton.new()
	var new_button := ColorPickerButton.new()
	var remove_button := Button.new()

	func _init(target: Color, new_color: Color) -> void:
		var arrow := Label.new()
		arrow.text = "→"
		target_button.color = target
		new_button.color = new_color
		target_button.tooltip_text = "Color to replace"
		new_button.tooltip_text = "New color"
		for button: ColorPickerButton in [target_button, new_button]:
			button.custom_minimum_size = Vector2(64, 28)
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.color_changed.connect(func(_color: Color): changed.emit())
		remove_button.text = "×"
		remove_button.tooltip_text = "Remove"
		remove_button.pressed.connect(func(): removed.emit())
		for node: Control in [target_button, arrow, new_button, remove_button]:
			add_child(node)


func _ready() -> void:
	super()
	%ShowAnimate.visible = false
	var container: VBoxContainer = $HSplitContainer/VBoxContainer
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_pair_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_pair_container)
	container.add_child(scroll)
	if has_multiple_pairs:
		var add_button := Button.new()
		add_button.text = "Add color"
		add_button.pressed.connect(_add_assigned_colors)
		container.add_child(add_button)
	_swap_check_box.text = "Swap the colors"
	_swap_check_box.tooltip_text = "The new colors are also replaced with the original ones"
	_swap_check_box.toggled.connect(func(_pressed: bool): update_preview())
	container.add_child(_swap_check_box)


func _about_to_popup() -> void:
	if not has_multiple_pairs:
		for pair in _pairs:
			pair.queue_free()
		_pairs.clear()
	if _pairs.is_empty():
		_add_assigned_colors()
	super()


func commit_action(cel: Image, project := Global.current_project) -> void:
	var mask: Image
	if selection_checkbox.button_pressed and project.has_selection:
		mask = project.selection_map.return_cropped_copy(project, project.size)
	replace_colors(cel, _get_new_colors(), mask)


## Replaces the colors that are keys of [param new_colors] with its values. Both are stored as
## [method Color.to_abgr32]. If [param mask] is given, only its visible pixels are changed.
static func replace_colors(
	image: Image, new_colors: Dictionary[int, int], mask: Image = null
) -> void:
	if new_colors.is_empty():
		return
	var image_format := image.get_format()
	image.convert(Image.FORMAT_RGBA8)
	# This way each pixel can be compared at once.
	var pixels := image.get_data().to_int32_array()
	var image_width := image.get_width()
	var has_changed := false
	for i in pixels.size():
		var pixel := pixels[i] & 0xFFFFFFFF
		if pixel >> 24 == 0:
			pixel = 0  # All fully transparent pixels are the same color.
		if not new_colors.has(pixel):
			continue
		if is_instance_valid(mask):
			@warning_ignore("integer_division")
			if mask.get_pixel(i % image_width, i / image_width).a == 0:
				continue
		pixels[i] = new_colors[pixel]
		has_changed = true
	if has_changed:
		image.set_data(
			image_width, image.get_height(), false, Image.FORMAT_RGBA8, pixels.to_byte_array()
		)
	image.convert(image_format)


func _get_new_colors() -> Dictionary[int, int]:
	var new_colors: Dictionary[int, int] = {}
	if _swap_check_box.button_pressed:
		for pair in _pairs:
			new_colors[_get_key(pair.new_button.color)] = _get_key(pair.target_button.color)
	for pair in _pairs:
		new_colors[_get_key(pair.target_button.color)] = _get_key(pair.new_button.color)
	return new_colors


func _get_key(color: Color) -> int:
	return 0 if color.a8 == 0 else color.to_abgr32()


func _add_assigned_colors() -> void:
	var pair := ColorPair.new(
		Tools.get_assigned_color(MOUSE_BUTTON_LEFT), Tools.get_assigned_color(MOUSE_BUTTON_RIGHT)
	)
	pair.changed.connect(update_preview)
	pair.removed.connect(_remove_pair.bind(pair))
	pair.remove_button.visible = has_multiple_pairs
	_pairs.append(pair)
	_pair_container.add_child(pair)
	update_preview()


func _remove_pair(pair: ColorPair) -> void:
	_pairs.erase(pair)
	pair.queue_free()
	update_preview()
