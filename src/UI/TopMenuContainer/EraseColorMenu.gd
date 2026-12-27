class_name EraseColorMenu
extends PopupMenu
## Chooses the color that is left behind by the eraser, and by deleting or cutting pixels.

enum EraseColor { TRANSPARENT, SECONDARY }

const CONFIG_KEY := "erase_color"

static var erase_color := EraseColor.TRANSPARENT


func _init() -> void:
	add_radio_check_item("Transparent color", EraseColor.TRANSPARENT)
	add_radio_check_item("Secondary color", EraseColor.SECONDARY)
	id_pressed.connect(set_erase_color)


func _ready() -> void:
	set_erase_color(Global.config_cache.get_value("tools", CONFIG_KEY, EraseColor.TRANSPARENT))


func set_erase_color(id: int) -> void:
	erase_color = id as EraseColor
	for i in item_count:
		set_item_checked(i, get_item_id(i) == id)
	Global.config_cache.set_value("tools", CONFIG_KEY, id)


static func is_secondary() -> bool:
	return erase_color == EraseColor.SECONDARY


static func get_color() -> Color:
	return Tools.get_assigned_color(MOUSE_BUTTON_RIGHT) if is_secondary() else Color.TRANSPARENT
