class_name AssetExportDialog
extends ConfirmationDialog
## Saves the current frame of several image assets of the file, each of them as a PNG image that
## has the name of the asset.

const MENU_ID := 300
const MAX_SCALE := 50
const LIST_SIZE := Vector2(380, 240)

var asset_list := Tree.new()
var scale_slider := ValueSlider.new()
var directory_edit := LineEdit.new()

var _file: ProjectFile
var _message_label := Label.new()
var _directory_dialog := FileDialog.new()
var _overwrite_dialog := ConfirmationDialog.new()


static func add_menu_item(menu: PopupMenu) -> void:
	if OS.has_feature("web"):  # Browsers can not save several files in a directory.
		return
	MenuBuilder.add_item(menu, MENU_ID, "Export assets as PNG...", &"export_assets")
	menu.id_pressed.connect(
		func(id: int):
			if id == MENU_ID:
				var dialog := AssetExportDialog.new()
				menu.add_child(dialog)
				dialog.open(Global.current_project.file)
	)


func _init() -> void:
	title = "Export assets as PNG"
	visible = false
	dialog_hide_on_ok = false
	ok_button_text = "Export"
	var container := VBoxContainer.new()
	add_child(container)
	var buttons := HBoxContainer.new()
	container.add_child(buttons)
	for is_selected: bool in [true, false]:
		var button := Button.new()
		button.text = "Select all" if is_selected else "Deselect all"
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_set_all_selected.bind(is_selected))
		buttons.add_child(button)
	asset_list.custom_minimum_size = LIST_SIZE
	asset_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	asset_list.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	asset_list.hide_root = true
	asset_list.columns = 2
	asset_list.item_edited.connect(_update)
	container.add_child(asset_list)
	scale_slider.min_value = 1
	scale_slider.max_value = MAX_SCALE
	scale_slider.prefix = "Scale:"
	scale_slider.suffix = "x"
	scale_slider.custom_minimum_size.y = 24
	scale_slider.value_changed.connect(func(_value: float): _update())
	container.add_child(scale_slider)
	var row := HBoxContainer.new()
	container.add_child(row)
	directory_edit.placeholder_text = "Output folder"
	directory_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	directory_edit.text_changed.connect(func(_text: String): _update())
	row.add_child(directory_edit)
	var browse_button := Button.new()
	browse_button.text = "Browse"
	browse_button.pressed.connect(_browse)
	row.add_child(browse_button)
	container.add_child(_message_label)

	_directory_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	_directory_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_directory_dialog.dir_selected.connect(_on_directory_selected)
	add_child(_directory_dialog)
	_overwrite_dialog.title = "Please Confirm"
	_overwrite_dialog.confirmed.connect(_export)
	add_child(_overwrite_dialog)
	confirmed.connect(_on_confirmed)
	visibility_changed.connect(_on_visibility_changed)


func open(file: ProjectFile) -> void:
	_file = file
	directory_edit.text = Global.config_cache.get_value(
		"export_assets", "directory", Global.config_cache.get_value("data", "current_dir", "")
	)
	var root := asset_list.create_item()
	for asset in file.assets:
		var item := asset_list.create_item(root)
		item.set_cell_mode(0, TreeItem.CELL_MODE_CHECK)
		item.set_editable(0, true)
		item.set_checked(0, true)
		item.set_metadata(0, asset)
	scale_slider.value = Global.config_cache.get_value("export_assets", "scale", 1)
	_update()
	popup_centered_clamped()


## Returns the visible layers of the current frame of [param asset], blended and enlarged.
static func create_image(asset: Project, image_scale: int) -> Image:
	var image := asset.new_empty_image()
	DrawingAlgos.blend_layers(image, asset.frames[asset.current_frame], Vector2i.ZERO, asset)
	image.convert(Image.FORMAT_RGBA8)
	var size := asset.size * image_scale
	image.resize(size.x, size.y, Image.INTERPOLATE_NEAREST)
	return image


static func get_file_name(asset: Project) -> String:
	return asset.asset_name + ".png"


func get_selected_assets() -> Array[Project]:
	var assets: Array[Project] = []
	for item in asset_list.get_root().get_children():
		if item.is_checked(0):
			assets.append(item.get_metadata(0))
	return assets


## Returns why the selected assets can not be saved, or an empty text if they can.
func get_problem() -> String:
	var assets := get_selected_assets()
	if assets.is_empty():
		return tr("No image asset is selected.")
	var names := PackedStringArray()
	for asset in assets:
		if not asset.asset_name.is_valid_filename() or _is_reserved(asset.asset_name):
			return tr("This name can't be used for a file: %s") % asset.asset_name
		# Some file systems do not distinguish between uppercase and lowercase letters.
		if asset.asset_name.to_lower() in names:
			return tr("Several image assets have this name: %s") % asset.asset_name
		names.append(asset.asset_name.to_lower())
	return ""


## Windows does not allow these names, even if they have a file extension.
func _is_reserved(asset_name: String) -> bool:
	var base := asset_name.get_slice(".", 0).strip_edges().to_upper()
	if base in ["CON", "PRN", "AUX", "NUL"]:
		return true
	return base.length() == 4 and base.left(3) in ["COM", "LPT"] and base[3] in "123456789"


func _set_all_selected(is_selected: bool) -> void:
	for item in asset_list.get_root().get_children():
		item.set_checked(0, is_selected)
	_update()


func _update() -> void:
	for item in asset_list.get_root().get_children():
		var asset: Project = item.get_metadata(0)
		var size := asset.size * int(scale_slider.value)
		item.set_text(0, asset.asset_name)
		item.set_text(1, "%s  (%s×%s)" % [get_file_name(asset), size.x, size.y])
	_message_label.text = get_problem()
	get_ok_button().disabled = not _message_label.text.is_empty()


func _browse() -> void:
	_directory_dialog.current_dir = directory_edit.text
	_directory_dialog.use_native_dialog = Global.use_native_file_dialogs
	_directory_dialog.popup_centered_clamped(Vector2i(800, 500))


func _on_directory_selected(path: String) -> void:
	directory_edit.text = path
	_update()


func _on_confirmed() -> void:
	if not get_problem().is_empty():
		return
	if directory_edit.text.is_empty():
		_browse()
		return
	if not DirAccess.dir_exists_absolute(directory_edit.text):
		Global.popup_error(tr("This folder does not exist."))
		return
	var existing := PackedStringArray()
	for asset in get_selected_assets():
		if FileAccess.file_exists(directory_edit.text.path_join(get_file_name(asset))):
			existing.append(get_file_name(asset))
	if existing.is_empty():
		_export()
		return
	_overwrite_dialog.dialog_text = tr("Replace these files?") + "\n" + "\n".join(existing)
	_overwrite_dialog.popup_centered_clamped()


func _export() -> void:
	Global.transform_content_confirmed.emit()
	for asset in get_selected_assets():
		var path := directory_edit.text.path_join(get_file_name(asset))
		if create_image(asset, int(scale_slider.value)).save_png(path) != OK:
			Global.popup_error(tr("Can't save file '%s'.") % path.get_file())
			return
	Global.config_cache.set_value("export_assets", "directory", directory_edit.text)
	Global.config_cache.set_value("export_assets", "scale", int(scale_slider.value))
	Global.notification_label("File(s) exported")
	hide()


func _on_visibility_changed() -> void:
	Global.dialog_open(visible)
	if not visible:
		queue_free()
