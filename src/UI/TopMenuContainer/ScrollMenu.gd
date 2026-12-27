class_name ScrollMenu
extends PopupMenu
## Scrolls the canvas by the size of the first edit unit.

const DIRECTIONS: Array[Vector2] = [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]
const ACTIONS: Array[StringName] = [
	&"scroll_unit_up", &"scroll_unit_down", &"scroll_unit_left", &"scroll_unit_right"
]
const NAMES: PackedStringArray = [
	"Scroll up by edit unit 1",
	"Scroll down by edit unit 1",
	"Scroll left by edit unit 1",
	"Scroll right by edit unit 1"
]


func _init() -> void:
	for i in DIRECTIONS.size():
		MenuBuilder.add_item(self, i, NAMES[i], ACTIONS[i], null, true)
	id_pressed.connect(_on_id_pressed)


func _on_id_pressed(id: int) -> void:
	var camera: CanvasCamera = Global.top_menu_container.get_hovered_camera()
	var direction := camera.screen_to_canvas_direction(DIRECTIONS[id])
	var unit := Vector2(Tools.edit_unit.get_block(1).size)
	if unit == Vector2.ZERO:
		unit = Vector2(Global.grids[0].grid_size)
	camera.offset += direction * unit
	camera.update_transparent_checker_offset()
