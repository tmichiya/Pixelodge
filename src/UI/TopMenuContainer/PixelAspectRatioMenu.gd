class_name PixelAspectRatioMenu
extends PopupMenu
## Changes how wide and how tall the pixels of the file look, without changing the images.

const RATIOS: Array[Vector2i] = [
	Vector2i(1, 1),
	Vector2i(1, 2),
	Vector2i(2, 1),
	Vector2i(3, 4),
	Vector2i(4, 3),
	Vector2i(4, 5),
	Vector2i(5, 4),
]
const CUSTOM_ID := 100


func _init() -> void:
	for i in RATIOS.size():
		add_radio_check_item("%s:%s" % [RATIOS[i].x, RATIOS[i].y], i)
	add_separator()
	add_radio_check_item("Custom...", CUSTOM_ID)
	id_pressed.connect(_on_id_pressed)
	about_to_popup.connect(_update_items)


static func set_ratio(ratio: Vector2i, project := Global.current_project) -> void:
	var file := project.file
	if file.pixel_aspect_ratio == ratio:
		return
	project.undo_redo.create_action("Change the pixel aspect ratio")
	project.undo_redo.add_do_property(file, "pixel_aspect_ratio", ratio)
	project.undo_redo.add_undo_property(file, "pixel_aspect_ratio", file.pixel_aspect_ratio)
	project.undo_redo.add_do_method(update_cameras)
	project.undo_redo.add_undo_method(update_cameras)
	project.undo_redo.add_do_method(Global.undo_or_redo.bind(false))
	project.undo_redo.add_undo_method(Global.undo_or_redo.bind(true))
	project.undo_redo.commit_action()


static func update_cameras() -> void:
	for camera: CanvasCamera in Global.get_tree().get_nodes_in_group("CanvasCameras"):
		camera.offset = camera.offset
		camera.update_transparent_checker_offset()


func _on_id_pressed(id: int) -> void:
	if id == CUSTOM_ID:
		_open_custom_dialog()
	else:
		set_ratio(RATIOS[id])


func _update_items() -> void:
	var ratio := Global.current_project.file.pixel_aspect_ratio
	for i in RATIOS.size():
		set_item_checked(get_item_index(i), RATIOS[i] == ratio)
	set_item_checked(get_item_index(CUSTOM_ID), not ratio in RATIOS)


func _open_custom_dialog() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "Pixel aspect ratio"
	var sliders: Array[ValueSlider] = []
	var container := VBoxContainer.new()
	for axis in 2:
		var slider := ValueSlider.new()
		slider.custom_minimum_size = Vector2(200, 24)
		slider.min_value = 1
		slider.max_value = ProjectFile.MAX_PIXEL_ASPECT
		slider.prefix = ["Width:", "Height:"][axis]
		slider.value = Global.current_project.file.pixel_aspect_ratio[axis]
		container.add_child(slider)
		sliders.append(slider)
	dialog.add_child(container)
	add_child(dialog)
	dialog.confirmed.connect(
		func(): set_ratio(Vector2i(int(sliders[0].value), int(sliders[1].value)))
	)
	dialog.visibility_changed.connect(
		func():
			Global.dialog_open(dialog.visible)
			if not dialog.visible:
				dialog.queue_free()
	)
	dialog.popup_centered()
