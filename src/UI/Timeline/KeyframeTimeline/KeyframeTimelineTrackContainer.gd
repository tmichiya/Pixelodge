extends Control

@export var timeline: KeyframeTimeline

var box_selecting := false
var box_rect := Rect2()


## The right button does nothing here, see [DockableContainer].
func is_empty_at(_point: Vector2) -> bool:
	return true


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				box_selecting = true
				box_rect = Rect2()
				box_rect.position = event.position
			else:
				box_selecting = false
				timeline.unselect_keyframe()
				timeline.append_keyframes_to_selection(box_rect.abs())
				queue_redraw()
	elif event is InputEventMouseMotion:
		if box_selecting:
			box_rect.end = event.position
			queue_redraw()


func _draw() -> void:
	if box_selecting:
		draw_style_box(get_theme_stylebox(&"pressed", &"CelButton"), box_rect.abs())
