class_name GridPresetsMenu
extends PopupMenu
## Saves the settings of all grids under a name, and applies them again later.

const SAVE_ID := 1000
const CONFIG_SECTION := "grid_presets"

var _delete_submenu := PopupMenu.new()


func _init() -> void:
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_delete_submenu.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_child(_delete_submenu)
	id_pressed.connect(_on_id_pressed)
	_delete_submenu.id_pressed.connect(func(id: int): delete_preset(get_preset_names()[id]))
	about_to_popup.connect(update_items)


func _ready() -> void:
	update_items()


static func get_preset_names() -> PackedStringArray:
	if not Global.config_cache.has_section(CONFIG_SECTION):
		return []
	var names := Global.config_cache.get_section_keys(CONFIG_SECTION)
	names.sort()
	return names


## Returns the settings of all grids, in the same form as in the configuration file.
static func get_current_settings() -> Dictionary:
	var settings := {}
	for i in Global.grids.size():
		var grid := Global.grids[i]
		settings[i] = {
			"grid_type": grid.grid_type,
			"grid_size": grid.grid_size,
			"grid_offset": grid.grid_offset,
			"grid_draw_over_tile_mode": grid.grid_draw_over_tile_mode,
			"is_pixelated": grid.is_pixelated,
			"y_separated": "y_separated" in grid.special_flags,
			"grid_color": grid.grid_color,
		}
	return settings


## Saves the current settings. A preset that has the same name gets replaced.
static func save_preset(preset_name: String) -> void:
	# The name is a key of the configuration file, where some characters have a meaning.
	for character: String in ["=", '"', "\n", "[", "]", ";"]:
		preset_name = preset_name.replace(character, "")
	preset_name = preset_name.strip_edges()
	if preset_name.is_empty():
		return
	Global.config_cache.set_value(CONFIG_SECTION, preset_name, get_current_settings())
	Global.config_cache.save(Global.CONFIG_PATH)


static func apply_preset(preset_name: String) -> void:
	var preset: Dictionary = Global.config_cache.get_value(CONFIG_SECTION, preset_name, {})
	if preset.is_empty():
		return
	var grids := preset.duplicate(true)
	Global.config_cache.set_value("preferences", "grids", grids)
	Global.update_grids(grids)
	Global.grids_replaced.emit()


static func delete_preset(preset_name: String) -> void:
	Global.config_cache.erase_section_key(CONFIG_SECTION, preset_name)
	Global.config_cache.save(Global.CONFIG_PATH)


func update_items() -> void:
	clear()
	_delete_submenu.clear()
	var current_grids := get_current_settings()
	var names := get_preset_names()
	for i in names.size():
		add_radio_check_item(names[i], i)
		var preset: Dictionary = Global.config_cache.get_value(CONFIG_SECTION, names[i])
		set_item_checked(i, preset == current_grids)
		_delete_submenu.add_item(names[i], i)
	if not names.is_empty():
		add_separator()
	add_item(tr("Save the current settings as a preset..."), SAVE_ID)
	add_submenu_node_item(tr("Delete a preset"), _delete_submenu)
	set_item_disabled(item_count - 1, names.is_empty())


func _on_id_pressed(id: int) -> void:
	if id != SAVE_ID:
		apply_preset(get_preset_names()[id])
		return
	var dialog := ConfirmationDialog.new()
	dialog.title = "Grid presets"
	var name_edit := LineEdit.new()
	name_edit.placeholder_text = "Name"
	name_edit.custom_minimum_size.x = 240
	dialog.add_child(name_edit)
	dialog.register_text_enter(name_edit)
	add_child(dialog)
	dialog.confirmed.connect(func(): save_preset(name_edit.text))
	dialog.visibility_changed.connect(
		func():
			Global.dialog_open(dialog.visible)
			if not dialog.visible:
				dialog.queue_free()
	)
	dialog.popup_centered()
	name_edit.grab_focus()
