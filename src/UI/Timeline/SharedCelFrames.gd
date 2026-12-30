class_name SharedCelFrames
extends Control
## Marks the cels that share their content with others, with a thin frame inside of them.
##
## Neighboring cels of the same link set are surrounded by one frame. The frames of the selected
## cels, and of all others that share their content, are brighter. The frames are between
## the edges of the cels, where the selection is marked, and their pictures.

## The distance between the edge of a cel and the frame.
const INSET := 3
const RADIUS := 3

var _cel_container: Container


## This has the same area as [param cel_container] if it is in the same [MarginContainer].
func _init(cel_container: Container) -> void:
	_cel_container = cel_container
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Selected cels are above the other ones.
	z_index = 2


func _ready() -> void:
	_cel_container.child_entered_tree.connect(_on_row_added)
	for row in _cel_container.get_children():
		_on_row_added(row)
	_cel_container.sort_children.connect(queue_redraw)
	Global.cel_switched.connect(queue_redraw)
	Themes.theme_switched.connect(queue_redraw)


## Returns the areas that are surrounded, as the keys, and if they belong to a selected cel.
func get_areas() -> Dictionary[Rect2, bool]:
	var areas: Dictionary[Rect2, bool] = {}
	var project := Global.current_project
	var row_count := _cel_container.get_child_count()
	if row_count != project.layers.size():
		return areas  # The rows are being changed.
	for i in row_count:
		var row := _cel_container.get_child(i) as Control
		var layer_index := row_count - 1 - i
		# Most layers do not have shared cels, and this is also called during the animation.
		if not row.visible or project.layers[layer_index].cel_link_sets.is_empty():
			continue
		var selected_sets := _get_selected_sets(project, layer_index)
		var link_set: Variant = null
		var area := Rect2()
		for button: Control in row.get_children():
			if not button.visible:
				continue
			var cel: BaseCel = button.cel
			var rect := Rect2(row.position + button.position, button.size)
			if link_set != null and is_same(cel.link_set, link_set):
				area = area.merge(rect)
				continue
			if link_set != null:
				areas[area.grow(-INSET)] = _has(selected_sets, link_set)
			link_set = cel.link_set
			area = rect
		if link_set != null:
			areas[area.grow(-INSET)] = _has(selected_sets, link_set)
	return areas


func _draw() -> void:
	var areas := get_areas()
	if areas.is_empty():
		return
	var frame := SharpFrame.new(DesignColors.get_color(&"shared"), RADIUS)
	var selected_frame := SharpFrame.new(DesignColors.get_color(&"shared_selected"), RADIUS)
	for area in areas:
		draw_style_box(selected_frame if areas[area] else frame, area)


func _get_selected_sets(project: Project, layer_index: int) -> Array:
	var link_sets := []
	for index: Array in project.selected_cels:
		if index[1] == layer_index and index[0] < project.frames.size():
			var link_set: Variant = project.frames[index[0]].cels[layer_index].link_set
			if link_set != null:
				link_sets.append(link_set)
	return link_sets


## Link sets contain their cels, so they are not compared by their content.
func _has(link_sets: Array, link_set: Dictionary) -> bool:
	return link_sets.any(func(other: Dictionary): return is_same(other, link_set))


func _on_row_added(row: Node) -> void:
	if row is Container and not row.sort_children.is_connected(queue_redraw):
		row.sort_children.connect(queue_redraw)
