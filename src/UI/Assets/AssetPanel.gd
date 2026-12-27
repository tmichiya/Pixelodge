class_name AssetPanel
extends VBoxContainer
## Lists the image assets of the current file, and switches between them. See [ProjectFile].

enum MenuOptions { ADD, DUPLICATE, REMOVE, RENAME, MOVE_UP, MOVE_DOWN, LABEL_COLOR }

const THUMBNAIL_SIZE := 32
const LABEL_COLORS: Dictionary[String, Color] = {
	"None": Color.TRANSPARENT,
	"Red": Color("d95763"),
	"Green": Color("6abe30"),
	"Blue": Color("5b6ee1"),
	"Yellow": Color("fbf236"),
	"Orange": Color("df7126"),
	"Purple": Color("9b59d0"),
	"Gray": Color("847e87"),
	"White": Color.WHITE,
}

var add_button := Button.new()
var duplicate_button := Button.new()
var remove_button := Button.new()
var item_list := ItemList.new()
var popup_menu := PopupMenu.new()
var label_menu := PopupMenu.new()
var rename_dialog := ConfirmationDialog.new()
var name_edit := LineEdit.new()
var remove_dialog := ConfirmationDialog.new()
var thumbnail_timer := Timer.new()

var _file: ProjectFile
var _menu_asset: Project
var _thumbnails: Dictionary[Project, Texture2D] = {}


func _ready() -> void:
	var buttons := HBoxContainer.new()
	add_child(buttons)
	add_button.text = "Add"
	add_button.tooltip_text = "Add a new image asset"
	add_button.pressed.connect(add_asset)
	duplicate_button.text = "Duplicate"
	duplicate_button.tooltip_text = "Duplicate the image asset"
	duplicate_button.pressed.connect(func(): duplicate_asset(Global.current_project))
	remove_button.text = "Remove"
	remove_button.tooltip_text = "Remove the image asset"
	remove_button.pressed.connect(func(): confirm_removal(Global.current_project))
	for button: Button in [add_button, duplicate_button, remove_button]:
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.clip_text = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons.add_child(button)

	item_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	item_list.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	item_list.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	item_list.fixed_icon_size = Vector2i(THUMBNAIL_SIZE, THUMBNAIL_SIZE)
	item_list.allow_rmb_select = true
	item_list.item_clicked.connect(_on_item_clicked)
	item_list.item_activated.connect(func(index: int): show_rename_dialog(_file.assets[index]))
	item_list.set_drag_forwarding(_get_list_drag_data, _can_drop_list_data, _drop_list_data)
	add_child(item_list)

	_setup_menu()
	rename_dialog.title = "Rename image asset"
	rename_dialog.add_child(name_edit)
	rename_dialog.register_text_enter(name_edit)
	rename_dialog.confirmed.connect(_on_rename_dialog_confirmed)
	remove_dialog.title = "Please Confirm"
	remove_dialog.dialog_text = "Remove this image asset? This can't be undone."
	remove_dialog.confirmed.connect(func(): _file.remove_asset(_menu_asset))
	for dialog: Window in [rename_dialog, remove_dialog]:
		dialog.visibility_changed.connect(func(): Global.dialog_open(dialog.visible))
		add_child(dialog)

	thumbnail_timer.one_shot = true
	thumbnail_timer.wait_time = 0.5
	thumbnail_timer.timeout.connect(_update_active_thumbnail)
	add_child(thumbnail_timer)
	Global.project_switched.connect(_on_project_switched)
	Global.cel_switched.connect(thumbnail_timer.start)
	Global.project_data_changed.connect(func(_project: Project): thumbnail_timer.start())
	visibility_changed.connect(thumbnail_timer.start)
	if is_instance_valid(Global.current_project):
		_on_project_switched()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"go_to_next_asset"):
		select_adjacent_asset(1)
	elif event.is_action_pressed(&"go_to_previous_asset"):
		select_adjacent_asset(-1)


func _setup_menu() -> void:
	popup_menu.add_item("Add a new image asset", MenuOptions.ADD)
	popup_menu.add_item("Duplicate the image asset", MenuOptions.DUPLICATE)
	popup_menu.add_item("Remove the image asset", MenuOptions.REMOVE)
	popup_menu.add_item("Rename image asset", MenuOptions.RENAME)
	popup_menu.add_separator()
	popup_menu.add_item("Move Up", MenuOptions.MOVE_UP)
	popup_menu.add_item("Move Down", MenuOptions.MOVE_DOWN)
	popup_menu.add_separator()
	for color_name in LABEL_COLORS:
		var icon_image := Image.create_empty(12, 12, false, Image.FORMAT_RGBA8)
		icon_image.fill(LABEL_COLORS[color_name])
		label_menu.add_icon_item(ImageTexture.create_from_image(icon_image), color_name)
	label_menu.id_pressed.connect(
		func(id: int): set_label_color(_menu_asset, LABEL_COLORS.values()[id])
	)
	popup_menu.add_child(label_menu)
	popup_menu.add_submenu_node_item("Label color", label_menu, MenuOptions.LABEL_COLOR)
	popup_menu.id_pressed.connect(_on_popup_menu_id_pressed)
	add_child(popup_menu)


func update_list() -> void:
	item_list.clear()
	for asset in _file.assets:
		var index := item_list.add_item(asset.asset_name, _thumbnails.get(asset))
		item_list.set_item_tooltip_enabled(index, false)
		if asset.label_color.a > 0:
			var background := asset.label_color
			background.a *= 0.4
			item_list.set_item_custom_bg_color(index, background)
		if asset == Global.current_project:
			item_list.select(index)
	remove_button.disabled = _file.assets.size() == 1


func add_asset() -> void:
	_file.set_active_asset(_file.create_asset())
	_file.mark_as_changed()


func duplicate_asset(asset: Project) -> void:
	var copy := _file.duplicate_asset(asset)
	if is_instance_valid(copy):
		_file.set_active_asset(copy)
		_file.mark_as_changed()


func confirm_removal(asset: Project) -> void:
	_menu_asset = asset
	remove_dialog.popup_centered_clamped()


func set_label_color(asset: Project, color: Color) -> void:
	asset.label_color = color
	_file.mark_as_changed()
	update_list()


func show_rename_dialog(asset: Project) -> void:
	_menu_asset = asset
	name_edit.text = asset.asset_name
	rename_dialog.popup_centered_clamped(Vector2i(300, 0))
	name_edit.grab_focus()
	name_edit.select_all()


func select_adjacent_asset(direction: int) -> void:
	var index := _file.assets.find(Global.current_project)
	_file.set_active_asset(_file.assets[posmod(index + direction, _file.assets.size())])


func _on_project_switched() -> void:
	var new_file := Global.current_project.file
	if new_file != _file:
		if _file and _file.assets_changed.is_connected(update_list):
			_file.assets_changed.disconnect(update_list)
		_file = new_file
		_file.assets_changed.connect(update_list)
		_thumbnails.clear()
		_update_all_thumbnails.call_deferred()
	update_list()
	thumbnail_timer.start()


func _update_all_thumbnails() -> void:
	if not is_visible_in_tree():
		return
	for asset in _file.assets:
		_update_thumbnail(asset)
	update_list()


func _update_active_thumbnail() -> void:
	if not is_visible_in_tree():
		return
	if _thumbnails.size() < _file.assets.size():
		_update_all_thumbnails()
		return
	_update_thumbnail(Global.current_project)
	var index := _file.assets.find(Global.current_project)
	if index != -1 and index < item_list.item_count:
		item_list.set_item_icon(index, _thumbnails.get(Global.current_project))


func _update_thumbnail(asset: Project) -> void:
	if asset.frames.is_empty():
		return
	var image := asset.new_empty_image()
	DrawingAlgos.blend_layers(image, asset.frames[asset.current_frame], Vector2i.ZERO, asset)
	var longest_side := maxi(image.get_width(), image.get_height())
	var scale_factor := float(THUMBNAIL_SIZE) / longest_side
	var thumbnail_size := Vector2i((image.get_size() * scale_factor).max(Vector2.ONE))
	image.resize(thumbnail_size.x, thumbnail_size.y, Image.INTERPOLATE_NEAREST)
	_thumbnails[asset] = ImageTexture.create_from_image(image)


func _on_item_clicked(index: int, _at_position: Vector2, mouse_button: int) -> void:
	var asset := _file.assets[index]
	if mouse_button == MOUSE_BUTTON_LEFT:
		_file.set_active_asset(asset)
	elif mouse_button == MOUSE_BUTTON_RIGHT:
		_menu_asset = asset
		var options := {
			MenuOptions.REMOVE: _file.assets.size() == 1,
			MenuOptions.MOVE_UP: index == 0,
			MenuOptions.MOVE_DOWN: index == _file.assets.size() - 1
		}
		for option: int in options:
			popup_menu.set_item_disabled(popup_menu.get_item_index(option), options[option])
		popup_menu.popup_on_parent(Rect2(get_global_mouse_position(), Vector2.ONE))


func _on_popup_menu_id_pressed(id: int) -> void:
	match id:
		MenuOptions.ADD:
			add_asset()
		MenuOptions.DUPLICATE:
			duplicate_asset(_menu_asset)
		MenuOptions.REMOVE:
			confirm_removal(_menu_asset)
		MenuOptions.RENAME:
			show_rename_dialog(_menu_asset)
		MenuOptions.MOVE_UP:
			_file.move_asset(_menu_asset, _file.assets.find(_menu_asset) - 1)
		MenuOptions.MOVE_DOWN:
			_file.move_asset(_menu_asset, _file.assets.find(_menu_asset) + 1)


func _on_rename_dialog_confirmed() -> void:
	if name_edit.text.strip_edges().is_empty():
		return
	_menu_asset.asset_name = name_edit.text.strip_edges()
	_file.mark_as_changed()
	update_list()


func _get_list_drag_data(at_position: Vector2) -> Variant:
	var index := item_list.get_item_at_position(at_position, true)
	if index == -1:
		return null
	var preview := Label.new()
	preview.text = _file.assets[index].asset_name
	item_list.set_drag_preview(preview)
	return ["Asset", _file.assets[index]]


func _can_drop_list_data(_at_position: Vector2, data: Variant) -> bool:
	return typeof(data) == TYPE_ARRAY and data[0] == "Asset" and data[1] in _file.assets


func _drop_list_data(at_position: Vector2, data: Variant) -> void:
	_file.move_asset(data[1], item_list.get_item_at_position(at_position))
