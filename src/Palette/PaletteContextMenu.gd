class_name PaletteContextMenu
extends PopupMenu
## The menu that appears when a color of the palette is right clicked.

signal delete_requested(indices: PackedInt32Array)
signal edit_requested(index: int)
signal shades_requested(color: Color)

enum { DELETE, EDIT, DUPLICATE, COPY_CODE, SELECT_IN_IMAGE, SET_SECONDARY }

var gradient_menu := PaletteGradientMenu.new()
var _index := -1
var _indices := PackedInt32Array()


func _init() -> void:
	add_item("Delete", DELETE)
	add_item("Edit Color", EDIT)
	add_item("Duplicate", DUPLICATE)
	add_separator()
	add_item("Copy color code", COPY_CODE)
	add_item("Select this color in the image", SELECT_IN_IMAGE)
	add_item("Use as secondary color", SET_SECONDARY)
	add_separator()
	add_child(gradient_menu)
	add_submenu_node_item("Create Gradient", gradient_menu)
	gradient_menu.shades_requested.connect(
		func():
			var palette := Palettes.current_palette
			if is_instance_valid(palette) and palette.get_color(_index) != null:
				shades_requested.emit(palette.get_color(_index))
	)
	id_pressed.connect(_on_id_pressed)


## [param indices] are the colors that are selected together with the one at [param index].
func open(index: int, indices: PackedInt32Array) -> void:
	_index = index
	_indices = indices if index in indices else PackedInt32Array([index])
	reset_size()
	popup_on_parent(Rect2i(get_parent().get_global_mouse_position(), Vector2i.ONE))


func _on_id_pressed(id: int) -> void:
	var palette := Palettes.current_palette
	if not is_instance_valid(palette) or palette.get_color(_index) == null:
		return
	var color: Color = palette.get_color(_index)
	match id:
		DELETE:
			delete_requested.emit(_indices)
		EDIT:
			edit_requested.emit(_index)
		DUPLICATE:
			Palettes.editor.duplicate_colors(_indices)
		COPY_CODE:
			DisplayServer.clipboard_set("#" + color.to_html(color.a < 1.0))
		SELECT_IN_IMAGE:
			_select_in_image(color)
		SET_SECONDARY:
			Tools.assign_color(color, MOUSE_BUTTON_RIGHT, false, _index)


## Selects the pixels of the visible layers of the current frame.
func _select_in_image(color: Color) -> void:
	Global.transform_content_confirmed.emit()
	var project := Global.current_project
	var usage := ColorUsageDialog.find_usage(
		color, _index, project, project.frames[project.current_frame]
	)
	if usage.is_invisible():
		Global.popup_error(tr("This color is not used in the visible layers of this frame."))
	else:
		Global.canvas.selection.select_visible_pixels(usage)
