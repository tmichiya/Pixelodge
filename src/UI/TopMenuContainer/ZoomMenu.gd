class_name ZoomMenu
extends PopupMenu
## The menu that changes the zoom level of the view that the mouse is on.

enum Options { ZOOM_IN = 100, ZOOM_OUT, ZOOM_100, FIT_TO_FRAME }

const ZOOM_IN_ICON := preload("res://assets/graphics/toolbar/zoom_in.svg")
const ZOOM_OUT_ICON := preload("res://assets/graphics/toolbar/zoom_out.svg")
## The zoom levels that can be chosen directly. They are also the ids of their items.
const LEVELS: PackedInt32Array = [1, 2, 3, 4, 6, 8, 12, 16, 20, 24, 28, 32, 36, 40, 44, 48, 56, 64]


func _ready() -> void:
	for level in LEVELS:
		if level == 1:
			add_radio_check_item("Actual size", level)
		else:
			add_radio_check_item("%sx" % level, level)
	add_separator()
	MenuBuilder.add_labeled_item(self, Options.ZOOM_IN, "Zoom in", &"zoom_in", ZOOM_IN_ICON)
	MenuBuilder.add_labeled_item(self, Options.ZOOM_OUT, "Zoom out", &"zoom_out", ZOOM_OUT_ICON)
	MenuBuilder.add_item(self, Options.ZOOM_100, "Switch to the actual size", &"zoom_100")
	MenuBuilder.add_item(self, Options.FIT_TO_FRAME, "Fit to window", &"zoom_fit_to_frame")
	about_to_popup.connect(_update_items)
	id_pressed.connect(_on_id_pressed)


func _update_items() -> void:
	for level in LEVELS:
		set_item_checked(get_item_index(level), is_equal_approx(Global.camera.zoom.x, level))


func _on_id_pressed(id: int) -> void:
	var camera: CanvasCamera = Global.top_menu_container.get_hovered_camera()
	var view_center: Vector2 = camera.viewport_container.size / 2.0
	match id:
		Options.ZOOM_IN:
			camera.zoom_camera(1, view_center)
		Options.ZOOM_OUT:
			camera.zoom_camera(-1, view_center)
		Options.ZOOM_100:
			camera.zoom_100()
		Options.FIT_TO_FRAME:
			camera.fit_to_frame(Global.current_project.size)
		_:
			camera.zoom = Vector2(id, id)


## Changes the zoom level of the main canvas.
func set_level(level: int) -> void:
	Global.camera.zoom = Vector2(level, level)
