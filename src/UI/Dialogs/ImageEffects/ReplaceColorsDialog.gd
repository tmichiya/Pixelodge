extends ImageEffect
## Replaces one or more colors of the image with other colors.
##
## The result is shown directly on the canvas, and the colors can be picked from it. Nothing of the
## project changes until the dialog is confirmed. See [member Canvas.preview_images].

const PICKER_ICON := preload("res://assets/graphics/tools/colorpicker.svg")
const SCREEN_MARGIN := 8.0  ## The smallest distance to the edges of the canvas and the window.

## If [code]false[/code], only one color can be replaced at a time.
@export var has_multiple_pairs := false

var _pairs: Array[ColorPair] = []
var _pair_container := VBoxContainer.new()
var _swap_check_box := CheckBox.new()
var _preview_check_box := CheckBox.new()
var _active_picker: Button  ## The eyedropper that gets the next color, or [code]null[/code].
var _blockers: Array[CanvasDialogInput] = []
var _sources: Dictionary[PixelCel, Source] = {}
var _is_refresh_queued := false


class ColorPair:
	extends HBoxContainer
	## The color to look for, and the color that replaces it.

	signal changed
	signal removed

	var target_button := ColorPickerButton.new()
	var target_picker := Button.new()
	var new_button := ColorPickerButton.new()
	var new_picker := Button.new()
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
		_setup_picker(target_picker, "Pick the color to replace from the canvas")
		_setup_picker(new_picker, "Pick the new color from the canvas")
		remove_button.text = "×"
		remove_button.tooltip_text = "Remove"
		remove_button.pressed.connect(func(): removed.emit())
		for node: Control in [
			target_button, target_picker, arrow, new_button, new_picker, remove_button
		]:
			add_child(node)

	## Changes the color that belongs to [param picker].
	func set_picked_color(picker: Button, color: Color) -> void:
		var button := target_button if picker == target_picker else new_button
		if button.color == color:
			return
		button.color = color
		changed.emit()

	func _setup_picker(button: Button, text: String) -> void:
		var icon := TextureRect.new()
		icon.texture = PICKER_ICON
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.set_anchors_preset(Control.PRESET_FULL_RECT)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(icon)
		button.add_to_group(&"UIButtons")
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(28, 28)
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.tooltip_text = text


class Source:
	extends RefCounted
	## What a cel looks like before its colors are replaced.

	var image: Image  ## Has the size of the project.
	var selection: Image  ## Only its visible pixels can change, if it is set.

	var _pixels: PackedInt32Array
	## The pixels with a color, as images for [method Image.blit_rect_mask]. Finding them takes
	## longer than changing their color, and is not needed again when only the new color changes.
	var _masks: Dictionary[int, Image] = {}

	func _init(_image: Image, _selection: Image) -> void:
		image = _image
		selection = _selection
		image.convert(Image.FORMAT_RGBA8)
		_pixels = image.get_data().to_int32_array()

	## Returns the same as [method replace_colors], without changing [member image].
	func get_result(new_colors: Dictionary[int, int]) -> Image:
		var result := image.duplicate() as Image
		var rect := Rect2i(Vector2i.ZERO, image.get_size())
		var filled := Image.create_empty(rect.size.x, rect.size.y, false, Image.FORMAT_RGBA8)
		for key in new_colors:
			var mask := _get_mask(key)
			if not is_instance_valid(mask) or new_colors[key] == key:
				continue
			var bytes := PackedByteArray([0, 0, 0, 0])
			bytes.encode_u32(0, new_colors[key])
			filled.fill(Color8(bytes[0], bytes[1], bytes[2], bytes[3]))
			result.blit_rect_mask(filled, mask, rect, Vector2i.ZERO)
		return result

	func forget_other_colors(new_colors: Dictionary[int, int]) -> void:
		for key: int in _masks.keys():
			if not new_colors.has(key):
				_masks.erase(key)

	func _get_mask(key: int) -> Image:
		if not _masks.has(key):
			_masks[key] = _create_mask(key)
		return _masks[key]

	func _create_mask(key: int) -> Image:
		var mask_data := PackedByteArray()
		mask_data.resize(_pixels.size() * 2)
		if key == 0:
			for i in _pixels.size():
				if (_pixels[i] & 0xFFFFFFFF) >> 24 == 0:
					mask_data[i * 2 + 1] = 255
		else:
			var signed_key := key if key < 0x80000000 else key - 0x100000000
			var i := _pixels.find(signed_key)
			if i == -1:
				return null
			while i != -1:
				mask_data[i * 2 + 1] = 255
				i = _pixels.find(signed_key, i + 1)
		var size := image.get_size()
		var mask := Image.create_from_data(size.x, size.y, false, Image.FORMAT_LA8, mask_data)
		if not is_instance_valid(selection):
			return mask
		var selected := Image.create_empty(size.x, size.y, false, Image.FORMAT_LA8)
		selected.blit_rect_mask(mask, selection, Rect2i(Vector2i.ZERO, size), Vector2i.ZERO)
		return selected


func _init() -> void:
	exclusive = false  # The canvas has to get the input of the mouse.
	dims_application = false


func _ready() -> void:
	super()
	%ShowAnimate.visible = false
	aspect_ratio_container.visible = false
	# An eyedropper is turned off first.
	window_input.connect(_on_window_input)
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
	_preview_check_box.text = "Preview"
	_preview_check_box.tooltip_text = "Shows the result on the canvas"
	_preview_check_box.button_pressed = true
	_preview_check_box.toggled.connect(func(_pressed: bool): update_preview())
	container.add_child(_preview_check_box)


func _about_to_popup() -> void:
	if not has_multiple_pairs:
		for pair in _pairs:
			pair.queue_free()
		_pairs.clear()
	if _pairs.is_empty():
		_add_assigned_colors()
	_preview_check_box.set_pressed_no_signal(true)
	has_been_confirmed = false
	Global.transform_content_confirmed.emit()
	prepare_animator(Global.current_project)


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


## The canvas shows the preview, instead of the dialog.
func set_and_update_preview_image(_frame_idx: int) -> void:
	update_preview()


## Updates the preview once, even if several options change at the same time.
func update_preview() -> void:
	if _is_refresh_queued or not visible:
		return
	_is_refresh_queued = true
	_refresh_preview.call_deferred()


func _refresh_preview() -> void:
	_is_refresh_queued = false
	if not visible:
		return
	var images: Dictionary[PixelCel, ImageExtended] = {}
	if not _preview_check_box.button_pressed:
		Global.canvas.preview_images = images
		return
	var project := Global.current_project
	var new_colors := _get_new_colors()
	var selection: Image
	if selection_checkbox.button_pressed and project.has_selection:
		selection = project.selection_map.return_cropped_copy(project, project.size)
	for cel in _get_shown_cels():
		if not _sources.has(cel):
			var cel_image := project.crop_image_to_project_size(cel.get_image(), cel.offset)
			_sources[cel] = Source.new(cel_image, selection)
		var source := _sources[cel]
		source.forget_other_colors(new_colors)
		var result := ImageExtended.new()
		result.frame_palette = cel.frame_palette
		result.copy_from_custom(source.get_result(new_colors), cel.get_image().is_indexed)
		images[cel] = result
	Global.canvas.preview_images = images


## Returns the cels of the current frame that will change, from the top to the bottom.
## Uses the same conditions as [method ImageEffect._confirmed].
func _get_shown_cels() -> Array[PixelCel]:
	var project := Global.current_project
	var cels: Array[PixelCel] = []
	var layers := project.get_ordered_layers()
	layers.reverse()
	for layer in layers:
		if affect == SELECTED_CELS:
			if [project.current_frame, layer.index] not in project.selected_cels:
				continue
		var cel := project.frames[project.current_frame].cels[layer.index]
		if not cel is PixelCel or not layer.can_layer_get_drawn():
			continue
		if cel is CelTileMap and cel.place_only_mode:
			continue
		cels.append(cel)
	return cels


## Something else than the colors has changed.
func _forget_sources() -> void:
	_sources.clear()
	update_preview()


func _on_SelectionCheckBox_toggled(_button_pressed: bool) -> void:
	_forget_sources()


func _visibility_changed() -> void:
	super()
	var canvas := Global.canvas
	canvas.is_locked = visible
	if visible:
		if not Global.cel_switched.is_connected(_forget_sources):
			Global.cel_switched.connect(_forget_sources)
			Global.project_about_to_switch.connect(hide)
		_block_windows()
		_set_active_picker(_pairs[0].target_picker)
		_forget_sources()
		_move_beside_picture.call_deferred()
		return
	if Global.cel_switched.is_connected(_forget_sources):
		Global.cel_switched.disconnect(_forget_sources)
		Global.project_about_to_switch.disconnect(hide)
	for blocker in _blockers:
		if is_instance_valid(blocker):
			blocker.queue_free()
	_blockers.clear()
	_set_active_picker(null)
	_sources.clear()
	canvas.preview_images = {}


## Only the view of the canvas can be changed in the other windows while the dialog is open.
func _block_windows() -> void:
	var windows: Array[Node] = [get_tree().root]
	windows.append_array(get_tree().root.find_children("*", "Window", true, false))
	for window: Window in windows:
		if window == self or is_ancestor_of(window) or window is Popup or not window.visible:
			continue
		var blocker := CanvasDialogInput.new()
		blocker.canvas_clicked.connect(_on_canvas_clicked)
		blocker.escape_pressed.connect(_on_escape_pressed)
		blocker.enter_pressed.connect(func(): get_ok_button().pressed.emit())
		window.add_child(blocker)
		_blockers.append(blocker)


func _on_canvas_clicked(point: Vector2i) -> void:
	if not is_instance_valid(_active_picker):
		return
	var color := _get_original_color(Global.current_project.tiles.get_canon_position(point))
	if color.a8 == 0:
		return
	for pair in _pairs:
		if pair.is_ancestor_of(_active_picker):
			pair.set_picked_color(_active_picker, color)


## Returns the topmost color that is visible at [param point] in the cels that will change.
func _get_original_color(point: Vector2i) -> Color:
	var project := Global.current_project
	var cels := _get_shown_cels()
	for cel in cels:
		var layer := project.layers[project.frames[project.current_frame].cels.find(cel)]
		if cels.size() > 1 and is_zero_approx(cel.get_final_opacity(layer)):
			continue
		var image := cel.get_image()
		var image_point := point - cel.offset
		if not Rect2i(Vector2i.ZERO, image.get_size()).has_point(image_point):
			continue
		var color := image.get_pixelv(image_point)
		if color.a8 > 0:
			return color
	return Color(0, 0, 0, 0)


## Turns on [param picker] and turns off all others.
func _set_active_picker(picker: Button) -> void:
	_active_picker = picker
	for pair in _pairs:
		for button: Button in [pair.target_picker, pair.new_picker]:
			button.set_pressed_no_signal(button == picker)
	# The same key press should not also close the dialog.
	set_deferred(&"dialog_close_on_escape", not is_instance_valid(picker))


func _on_window_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if is_instance_valid(_active_picker):
			_set_active_picker(null)
			set_input_as_handled()


func _on_escape_pressed() -> void:
	if is_instance_valid(_active_picker):
		_set_active_picker(null)
	else:
		get_cancel_button().pressed.emit()


## Moves the dialog to where it covers as little of the picture as possible.
func _move_beside_picture() -> void:
	if not visible:
		return
	var window := Global.main_viewport.get_window()
	var window_rect := Rect2(Vector2.ZERO, window.get_visible_rect().size)
	var canvas_rect := Global.main_viewport.get_global_rect()
	var dialog_size := Vector2(size)
	var title_height := 0.0
	if is_embedded():
		title_height = get_theme_constant(&"title_height")
	else:
		dialog_size /= window.get_final_transform().get_scale()
	dialog_size.y += title_height
	var picture := _get_picture_rect().intersection(canvas_rect)
	var best_place := Rect2()
	var best_overlap := INF
	for area: Rect2 in [canvas_rect, window_rect]:
		area = area.grow(-SCREEN_MARGIN)
		var free := (area.size - dialog_size).max(Vector2.ZERO)
		# The right side comes first, because it is the closest one to the colors and layers.
		for side: Vector2 in [Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(0, 1)]:
			var place := Rect2(area.position + free * side, dialog_size)
			var overlap := place.intersection(picture).get_area()
			if overlap < best_overlap:
				best_overlap = overlap
				best_place = place
	var start := best_place.position + Vector2(0, title_height)
	position = Vector2i(PopupPlace.get_popup_point(self, window, start).round())


## Returns where the picture is displayed, in the coordinates of the main window.
func _get_picture_rect() -> Rect2:
	var container := Global.main_viewport
	var viewport := container.get_child(0) as SubViewport
	var to_window := container.get_global_transform().scaled_local(
		container.size / Vector2(viewport.size)
	)
	to_window *= viewport.get_final_transform() * viewport.canvas_transform
	return to_window * Rect2(Vector2.ZERO, Global.current_project.size)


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
	for picker: Button in [pair.target_picker, pair.new_picker]:
		picker.toggled.connect(func(pressed: bool): _set_active_picker(picker if pressed else null))
	pair.remove_button.visible = has_multiple_pairs
	_pairs.append(pair)
	_pair_container.add_child(pair)
	_set_active_picker(pair.target_picker)
	update_preview()


func _remove_pair(pair: ColorPair) -> void:
	_pairs.erase(pair)
	if is_instance_valid(_active_picker) and pair.is_ancestor_of(_active_picker):
		_set_active_picker(null)
	pair.queue_free()
	update_preview()
