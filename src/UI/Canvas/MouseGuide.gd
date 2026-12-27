extends Line2D

enum Types { VERTICAL, HORIZONTAL }
const INPUT_WIDTH := 4
const DOTTED_LINE_TEXTURE := preload("res://assets/graphics/dotted_line.png")

@export var type := 0
var track_mouse := true


func _ready() -> void:
	# Add a subtle difference to the normal guide color by mixing in some green
	default_color = Global.guide_color.lerp(Color(0.2, 0.92, 0.2), .6)
	texture = DOTTED_LINE_TEXTURE
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	texture_mode = Line2D.LINE_TEXTURE_TILE
	await get_tree().process_frame
	await get_tree().process_frame
	width = 2.0 / get_viewport().canvas_transform.get_scale().x
	draw_guide_line()


func draw_guide_line() -> void:
	if type == Types.HORIZONTAL:
		set_point_position(0, Vector2(-19999, 0))
		set_point_position(1, Vector2(19999, 0))
	else:
		set_point_position(0, Vector2(0, 19999))
		set_point_position(1, Vector2(0, -19999))


func _input(event: InputEvent) -> void:
	if !Global.show_mouse_guides or !Global.can_draw:
		visible = false
		return
	visible = true
	if event is InputEventMouseMotion:
		var mouse_point := get_local_mouse_position().snapped(Vector2(0.5, 0.5))
		var project_size := Global.current_project.size
		if Rect2(Vector2.ZERO, project_size).has_point(mouse_point):
			visible = true
		else:
			visible = false
			return
		if type == Types.HORIZONTAL:
			set_point_position(0, Vector2(points[0].x, mouse_point.y))
			set_point_position(1, Vector2(points[1].x, mouse_point.y))
		else:
			set_point_position(0, Vector2(mouse_point.x, points[0].y))
			set_point_position(1, Vector2(mouse_point.x, points[1].y))
	queue_redraw()


func _draw() -> void:
	width = 2.0 / get_viewport().canvas_transform.get_scale().x
