class_name CanvasRotationMenu
extends PopupMenu
## Rotates the whole canvas, with all of its cels, even if there is a selection.

## The items, with how many times each of them rotates by 90 degrees clockwise.
const ROTATIONS: Dictionary[String, int] = {"Right 90°": 1, "Left 90°": 3, "180°": 2}


func _init() -> void:
	var actions: Array[StringName] = [
		&"rotate_canvas_right", &"rotate_canvas_left", &"rotate_canvas_180"
	]
	for text in ROTATIONS:
		MenuBuilder.add_item(self, ROTATIONS[text], text, actions[item_count])
	id_pressed.connect(ImageCommands.rotate_canvas)
