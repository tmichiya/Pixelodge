class_name Magnifier
extends PanelContainer
## Shows the surroundings of the mouse cursor enlarged, without changing the zoom of the canvas.
##
## It is a second view of the same canvas, so tool previews and selections also appear in it.

const ZOOM_LEVELS: PackedInt32Array = [2, 4, 6, 8, 12, 16, 24, 32]
const DEFAULT_ZOOM := 8
## Canvas nodes that get in the way at a high zoom level are put in this layer,
## which the magnifier does not draw.
const HIDDEN_VISIBILITY_LAYER := 2

var zoom := DEFAULT_ZOOM:
	set(value):
		zoom = value
		Global.config_cache.set_value("magnifier", "zoom", zoom)
		_update_menu()
		_update_view()
## The canvas pixel shown at the center.
var center := Vector2.ZERO

@onready var viewport_container: SubViewportContainer = $View
@onready var viewport: SubViewport = $View/SubViewport
@onready var marker: Control = $Marker
@onready var popup_menu: PopupMenu = $PopupMenu


func _ready() -> void:
	for level in ZOOM_LEVELS:
		popup_menu.add_radio_check_item("%d%%" % (level * 100), level)
	var saved_zoom: int = Global.config_cache.get_value("magnifier", "zoom", DEFAULT_ZOOM)
	viewport.world_2d = Global.canvas.get_viewport().find_world_2d()
	viewport.canvas_cull_mask = ~HIDDEN_VISIBILITY_LAYER & 0xFFFFFFFF
	for node_name: String in [
		"PixelGrid",
		"Grid",
		"ColorIndex",
		"Indicators",
		"MouseGuideContainer",
		"Gizmos3D",
		"Measurements",
		"TileModeIndices",
		"Selection/TransformationHandles"
	]:
		(Global.canvas.get_node(node_name) as CanvasItem).visibility_layer = HIDDEN_VISIBILITY_LAYER
	zoom = saved_zoom if saved_zoom in ZOOM_LEVELS else DEFAULT_ZOOM


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	# Keep showing the last position while the cursor is over the other panels.
	var main_viewport := Global.canvas.get_viewport()
	var cursor := main_viewport.canvas_transform * Global.canvas.current_pixel
	if main_viewport.get_visible_rect().has_point(cursor):
		center = Global.canvas.current_pixel.floor() + Vector2(0.5, 0.5)
	_update_view()


## All of it has its own menu.
func is_empty_at(_point: Vector2) -> bool:
	return false


func _gui_input(event: InputEvent) -> void:
	if event is not InputEventMouseButton or not event.pressed:
		return
	if event.button_index == MOUSE_BUTTON_RIGHT:
		popup_menu.popup_on_parent(Rect2(get_global_mouse_position(), Vector2.ONE))
		accept_event()
	elif event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var step := 1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1
		var level := clampi(ZOOM_LEVELS.find(zoom) + step, 0, ZOOM_LEVELS.size() - 1)
		zoom = ZOOM_LEVELS[level]
		accept_event()


## Returns the transform from canvas pixels to this view.
## It follows the rotation and the flip of the main canvas.
func get_view_transform() -> Transform2D:
	var main_transform := Global.canvas.get_viewport().canvas_transform
	var stretch := zoom * Global.current_project.file.get_pixel_stretch()
	var xform := Transform2D(
		main_transform.x.normalized() * stretch.x,
		main_transform.y.normalized() * stretch.y,
		Vector2.ZERO
	)
	xform.origin = (Vector2(viewport.size) * 0.5).floor() - xform.basis_xform(center)
	return xform


func _update_view() -> void:
	var xform := get_view_transform()
	if viewport.canvas_transform.is_equal_approx(xform):
		return
	viewport.canvas_transform = xform
	marker.queue_redraw()


func _update_menu() -> void:
	for i in popup_menu.item_count:
		popup_menu.set_item_checked(i, popup_menu.get_item_id(i) == zoom)


## Outlines the canvas pixel under the cursor.
func _on_marker_draw() -> void:
	var xform := get_view_transform()
	var pixel := Rect2(center - Vector2(0.5, 0.5), Vector2.ONE)
	var outline: PackedVector2Array = [
		xform * pixel.position,
		xform * Vector2(pixel.end.x, pixel.position.y),
		xform * pixel.end,
		xform * Vector2(pixel.position.x, pixel.end.y),
		xform * pixel.position
	]
	marker.draw_polyline(outline, Color.BLACK, 3.0)
	marker.draw_polyline(outline, Color.WHITE, 1.0)


func _on_popup_menu_id_pressed(id: int) -> void:
	zoom = id
