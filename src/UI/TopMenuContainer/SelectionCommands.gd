class_name SelectionCommands
extends Node
## Commands of the selection menu that store the shape of the selection, without its content.
## In image files, the selected pixels are white and the rest is transparent.

enum Options { COPY = 200, PASTE, LOAD, SAVE }

## The part of the selection that has pixels.
static var _copied_map: Image
static var _copied_position := Vector2i.ZERO

var _menu: PopupMenu
var _file_dialog: FileDialog


## Adds the items of the commands to [param menu].
func _init(menu: PopupMenu) -> void:
	_menu = menu
	MenuBuilder.add_item(menu, Options.COPY, "Copy selection", &"copy_selection")
	MenuBuilder.add_item(menu, Options.PASTE, "Paste selection", &"paste_selection")
	menu.add_separator()
	MenuBuilder.add_item(menu, Options.LOAD, "Load selection...", &"load_selection")
	MenuBuilder.add_item(menu, Options.SAVE, "Save selection...", &"save_selection")
	menu.add_separator()
	MenuBuilder.add_submenu(menu, "Copy the coordinates as text", SelectionTextMenu.new())
	menu.add_separator()
	menu.id_pressed.connect(_on_id_pressed)
	menu.about_to_popup.connect(_update_items)
	menu.add_child(self)


## Remembers the shape and the position of the selection. The clipboard does not change.
static func copy_selection(project: Project) -> void:
	Global.canvas.selection.transform_content_confirm()
	if not project.has_selection:
		return
	_copied_map = project.selection_map.get_region(project.selection_map.get_used_rect())
	_copied_position = project.selection_map.get_selection_rect(project).position


## Replaces the selection with the copied one, at the same position.
## If that is outside of the canvas, it is moved to the top left.
static func paste_selection(project: Project) -> void:
	if not is_instance_valid(_copied_map):
		return
	var position := _copied_position
	var canvas_rect := Rect2i(Vector2i.ZERO, project.size)
	if not canvas_rect.intersects(Rect2i(position, _copied_map.get_size())):
		position = Vector2i.ZERO
	select_map(project, _copied_map, position)


## Replaces the selection with [param map], and leaves out what is outside of the canvas.
static func select_map(project: Project, map: Image, position: Vector2i) -> void:
	var image := Image.create_empty(project.size.x, project.size.y, false, map.get_format())
	image.blit_rect(map, Rect2i(Vector2i.ZERO, map.get_size()), position)
	Global.canvas.selection.select_visible_pixels(image)


static func save_selection(project: Project, path: String) -> Error:
	if path.get_extension().to_lower() != "png":
		path += ".png"
	var map := project.selection_map.return_cropped_copy(project, project.size)
	var image := Image.create_empty(project.size.x, project.size.y, false, Image.FORMAT_RGBA8)
	var white := Image.create_empty(project.size.x, project.size.y, false, Image.FORMAT_RGBA8)
	white.fill(Color.WHITE)
	image.blit_rect_mask(white, map, Rect2i(Vector2i.ZERO, project.size), Vector2i.ZERO)
	return image.save_png(path)


## Selects the opaque pixels of the image in [param path]. If the whole image is opaque,
## such as when it is black and white, the bright pixels are selected instead.
static func load_selection(project: Project, path: String) -> void:
	var image := Image.load_from_file(path)
	if not is_instance_valid(image) or image.is_empty():
		Global.popup_error(TranslationServer.translate("Can't load file '%s'.") % path.get_file())
		return
	image.convert(Image.FORMAT_RGBA8)
	var uses_alpha := image.detect_alpha() != Image.ALPHA_NONE
	var map := SelectionMap.new()
	map.copy_from(Image.create(image.get_width(), image.get_height(), false, Image.FORMAT_LA8))
	for y in image.get_height():
		for x in image.get_width():
			var color := image.get_pixel(x, y)
			if (color.a if uses_alpha else color.get_luminance()) >= 0.5:
				map.select_pixel(Vector2i(x, y))
	select_map(project, map, Vector2i.ZERO)


func _update_items() -> void:
	var has_selection := Global.current_project.has_selection
	_menu.set_item_disabled(_menu.get_item_index(Options.COPY), not has_selection)
	_menu.set_item_disabled(_menu.get_item_index(Options.SAVE), not has_selection)
	_menu.set_item_disabled(_menu.get_item_index(Options.PASTE), not is_instance_valid(_copied_map))


func _on_id_pressed(id: int) -> void:
	var project := Global.current_project
	match id:
		Options.COPY:
			copy_selection(project)
		Options.PASTE:
			paste_selection(project)
		Options.LOAD:
			_show_file_dialog(FileDialog.FILE_MODE_OPEN_FILE)
		Options.SAVE:
			if project.has_selection:
				Global.canvas.selection.transform_content_confirm()
				_show_file_dialog(FileDialog.FILE_MODE_SAVE_FILE)


func _show_file_dialog(file_mode: FileDialog.FileMode) -> void:
	if not is_instance_valid(_file_dialog):
		_file_dialog = FileDialog.new()
		_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
		_file_dialog.current_dir = Global.config_cache.get_value("data", "current_dir", "")
		_file_dialog.file_selected.connect(_on_file_selected)
		_file_dialog.visibility_changed.connect(
			func(): Global.dialog_open(_file_dialog.visible, true)
		)
		add_child(_file_dialog)
	var is_saving := file_mode == FileDialog.FILE_MODE_SAVE_FILE
	_file_dialog.file_mode = file_mode
	_file_dialog.title = "Save selection" if is_saving else "Load selection"
	_file_dialog.filters = ["*.png ; PNG Image"]
	_file_dialog.use_native_dialog = Global.use_native_file_dialogs
	_file_dialog.popup_centered_clamped(Vector2i(800, 500))


func _on_file_selected(path: String) -> void:
	var project := Global.current_project
	if _file_dialog.file_mode == FileDialog.FILE_MODE_OPEN_FILE:
		load_selection(project, path)
	elif save_selection(project, path) == OK:
		Global.notification_label("File saved")
	else:
		Global.popup_error(tr("Can't save file '%s'.") % path.get_file())
