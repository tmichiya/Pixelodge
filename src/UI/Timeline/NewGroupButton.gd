class_name NewGroupButton
extends Button
## Creates a group layer. If layers are dropped on the button, they are placed in the new group.


func _ready() -> void:
	pressed.connect(
		func(): Global.animation_timeline.on_add_layer_list_id_pressed(Global.LayerTypes.GROUP)
	)
	mouse_exited.connect(func(): Global.animation_timeline.drag_highlight.hide())


func _can_drop_data(_position: Vector2, data: Variant) -> bool:
	var highlight: ColorRect = Global.animation_timeline.drag_highlight
	highlight.visible = data is Array and data[0] is String and data[0] == "Layer"
	if highlight.visible:
		highlight.global_position = global_position
		highlight.size = size
	return highlight.visible


func _drop_data(_position: Vector2, data: Variant) -> void:
	group_layers(Global.current_project, data[1])


## Moves the layers with the given [param indices], together with all of their children, to a new
## group. It takes the place of the highest one of the layers, and their order does not change.
static func group_layers(project: Project, indices: PackedInt32Array) -> void:
	Global.transform_content_confirmed.emit()
	var from_indices := project.get_indices_with_children(indices)
	if from_indices.is_empty():
		return
	var top_layer := project.layers[from_indices[-1]]
	var group := GroupLayer.new(project)
	group.parent = top_layer.parent
	var cels := []
	for frame in project.frames:
		cels.append(group.new_empty_cel())
	var from_parents := []
	var to_parents := []
	for index in from_indices:
		var parent := project.layers[index].parent
		from_parents.append(parent)
		# The children of the groups that are moved stay in them.
		var is_child := is_instance_valid(parent) and from_indices.has(parent.index)
		to_parents.append(parent if is_child else group)

	var new_index := top_layer.index + 1
	var to_indices: PackedInt32Array = range(new_index - from_indices.size(), new_index)
	project.undo_redo.create_action("Group layers")
	project.undo_redo.add_do_method(project.add_layers.bind([group], [new_index], [cels]))
	project.undo_redo.add_do_method(project.move_layers.bind(from_indices, to_indices, to_parents))
	project.undo_redo.add_do_method(project.change_cel.bind(-1, new_index))
	project.undo_redo.add_do_method(Global.undo_or_redo.bind(false))
	project.undo_redo.add_undo_method(
		project.move_layers.bind(to_indices, from_indices, from_parents)
	)
	project.undo_redo.add_undo_method(project.remove_layers.bind([new_index]))
	project.undo_redo.add_undo_method(project.change_cel.bind(-1, project.current_layer))
	project.undo_redo.add_undo_method(Global.undo_or_redo.bind(true))
	project.undo_redo.commit_action()
	# The timeline scrolls to every layer that has been moved, so wait until it is done.
	for i in 2:
		await Global.get_tree().process_frame
	var timeline := Global.animation_timeline
	if group.index < timeline.layer_vbox.get_child_count():
		timeline.timeline_scroll.ensure_control_visible(
			timeline.layer_vbox.get_child(timeline.layer_vbox.get_child_count() - 1 - group.index)
		)
