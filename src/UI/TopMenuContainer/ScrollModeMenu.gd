class_name ScrollModeMenu
extends PopupMenu
## Chooses how far the canvas can be scrolled.

enum ScrollMode { FREE, STOP_TOP_LEFT, STOP_CENTER }

const CONFIG_KEY := "scroll_mode"

static var scroll_mode := ScrollMode.FREE


func _init() -> void:
	add_radio_check_item("Stop at the edges (align to the top left)", ScrollMode.STOP_TOP_LEFT)
	add_radio_check_item("Stop at the edges (align to the center)", ScrollMode.STOP_CENTER)
	add_radio_check_item("Scroll past the edges", ScrollMode.FREE)
	id_pressed.connect(set_scroll_mode)


func _ready() -> void:
	set_scroll_mode(Global.config_cache.get_value("view_menu", CONFIG_KEY, ScrollMode.FREE))


func set_scroll_mode(id: int) -> void:
	scroll_mode = id as ScrollMode
	for i in item_count:
		set_item_checked(i, get_item_id(i) == id)
	Global.config_cache.set_value("view_menu", CONFIG_KEY, id)
	for camera: CanvasCamera in get_tree().get_nodes_in_group("CanvasCameras"):
		camera.offset = camera.offset


## Returns the offset that is the nearest to [param offset], without leaving the canvas.
static func limit_offset(offset: Vector2, camera: CanvasCamera) -> Vector2:
	var project := Global.current_project
	if scroll_mode == ScrollMode.FREE or project.tiles.mode != Tiles.MODE.NONE:
		return offset
	var view_size := camera.get_viewport_rect().size / camera.zoom
	if view_size.x <= 0.0 or view_size.y <= 0.0:
		return offset
	# Everything is compared in the directions of the screen, because the view can be rotated.
	var center := project.size / 2.0
	var angle := camera.camera_angle
	var cosine := absf(cos(angle))
	var sine := absf(sin(angle))
	var size := Vector2(project.size) * camera.get_pixel_stretch()
	var canvas_size := Vector2(size.x * cosine + size.y * sine, size.x * sine + size.y * cosine)
	var distance := camera.canvas_to_screen_direction(offset - center)
	for axis in 2:
		var hidden_size := canvas_size[axis] - view_size[axis]
		if hidden_size > 0.0:
			distance[axis] = clampf(distance[axis], -hidden_size / 2.0, hidden_size / 2.0)
		elif scroll_mode == ScrollMode.STOP_TOP_LEFT:
			distance[axis] = -hidden_size / 2.0
		else:
			distance[axis] = 0.0
	return center + camera.screen_to_canvas_direction(distance)
