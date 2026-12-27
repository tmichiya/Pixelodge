class_name ActivePanelFrame
extends Control
## Draws a frame around the panel that was used last, above all panels.

var _container: DockableContainer
var _panel: DockableContainer.DockablePanel


func _init(container: DockableContainer) -> void:
	_container = container
	name = "ActivePanelFrame"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)


func _ready() -> void:
	_container.sort_children.connect(queue_redraw)
	resized.connect(queue_redraw)
	get_viewport().gui_focus_changed.connect(
		func(control: Control): _set_panel_at(control.get_global_rect().get_center())
	)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		_set_panel_at((make_input_local(event) as InputEventMouse).position + global_position)


func _draw() -> void:
	if not is_instance_valid(_panel) or not _panel.is_visible_in_tree():
		return
	var rect := _panel.get_full_rect()
	rect.position -= global_position
	draw_rect(rect.grow(-0.5), get_theme_color(&"selected", DesignColors.THEME_TYPE), false, 1.0)


func _set_panel_at(global_point: Vector2) -> void:
	var panel := _container.get_panel_at(global_point)
	# The toolbars are too small to have a frame.
	if panel and panel != _panel and panel.title.side == SIDE_TOP:
		_panel = panel
		queue_redraw()
