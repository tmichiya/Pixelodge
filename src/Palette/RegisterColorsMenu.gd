class_name RegisterColorsMenu
extends PopupMenu
## The menu beside the button that registers the used colors automatically.

enum { ADD_MISSING = 100 }

const SORT_NAMES: Dictionary[RegisteredColors.Sort, String] = {
	RegisteredColors.Sort.OFF: "Off (order of registration)",
	RegisteredColors.Sort.HUE: "Hue",
	RegisteredColors.Sort.LIGHTNESS: "Lightness",
	RegisteredColors.Sort.SATURATION: "Saturation",
}


func _init() -> void:
	add_item("Add unregistered colors…", ADD_MISSING)
	add_separator("Sort registered colors")
	for sort in SORT_NAMES:
		add_radio_check_item(SORT_NAMES[sort], sort)
	id_pressed.connect(_on_id_pressed)
	about_to_popup.connect(_update_checks)


func _update_checks() -> void:
	for sort in SORT_NAMES:
		var is_checked := sort == Global.current_project.file.registered_colors_sort
		set_item_checked(get_item_index(sort), is_checked)


func _on_id_pressed(id: int) -> void:
	if id == ADD_MISSING:
		Palettes.registration.add_missing_colors()
	else:
		Palettes.registration.set_sort(id as RegisteredColors.Sort)
