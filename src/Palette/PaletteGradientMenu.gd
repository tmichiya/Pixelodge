class_name PaletteGradientMenu
extends PopupMenu
## Contains everything that creates new colors out of the ones of the palette.
## It is used by the toolbar, and by the menu of the swatches.

signal gradient_requested(mode: PaletteColorTools.GradientMode)
signal shades_requested
signal corners_requested

enum { SHADES = 10, CORNERS = 11 }

const GRADIENT_NAMES: Dictionary[PaletteColorTools.GradientMode, String] = {
	PaletteColorTools.GradientMode.RGB: "RGB gradient",
	PaletteColorTools.GradientMode.HSV: "HSV gradient",
	PaletteColorTools.GradientMode.OKLAB: "Oklab gradient",
}


func _init() -> void:
	for mode in GRADIENT_NAMES:
		add_radio_check_item(GRADIENT_NAMES[mode], mode)
	add_separator()
	add_item("Create shadows and lights", SHADES)
	add_item("Mix the colors of four corners", CORNERS)
	id_pressed.connect(_on_id_pressed)


## Marks the kind of gradient that has been used last.
func check_mode(checked_mode: PaletteColorTools.GradientMode) -> void:
	for mode in GRADIENT_NAMES:
		set_item_checked(get_item_index(mode), mode == checked_mode)


func _on_id_pressed(id: int) -> void:
	match id:
		SHADES:
			shades_requested.emit()
		CORNERS:
			corners_requested.emit()
		_:
			gradient_requested.emit(id)
