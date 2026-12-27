class_name LayerDuplicator
## Creates copies of layers, together with their cels.


## Duplicates the layers of [param source_indices], which has to be in ascending order and has to
## contain the children of all group layers. The copies are inserted at [param to_index].
## If [param change_parent] is [code]true[/code], they become children of [param to_parent],
## or are not in a group if it is [code]null[/code].
static func duplicate_layers(
	project: Project,
	source_indices: PackedInt32Array,
	to_index: int,
	change_parent := false,
	to_parent: BaseLayer = null
) -> void:
	Global.transform_content_confirmed.emit()
	var source_layers: Array[BaseLayer] = []
	for index in source_indices:
		source_layers.append(project.layers[index])
	var clones: Array[BaseLayer] = []
	var cels := []  # 2D Array of Cels
	for src_layer in source_layers:
		var clone := _create_clone(project, src_layer)
		clones.append(clone)
		cels.append(_create_cels(project, src_layer, clone))

	for clone in clones:
		var parent_index := source_layers.find(clone.parent)
		if parent_index > -1:  # Swap parent with clone if the parent is one of the source layers
			clone.parent = clones[parent_index]
		else:  # Add (Copy) to the name if its not a child of another copied layer
			clone.name = str(clone.name, " (", Global.tr("copy"), ")")
			if change_parent:
				clone.parent = to_parent

	var indices: PackedInt32Array = range(to_index, to_index + clones.size())
	project.undo_redo.create_action("Add Layer")
	project.undo_redo.add_do_method(project.add_layers.bind(clones, indices, cels))
	project.undo_redo.add_undo_method(project.remove_layers.bind(indices))
	project.undo_redo.add_do_method(project.change_cel.bind(-1, indices[-1]))
	project.undo_redo.add_undo_method(project.change_cel.bind(-1, project.current_layer))
	project.undo_redo.add_do_method(Global.undo_or_redo.bind(false))
	project.undo_redo.add_undo_method(Global.undo_or_redo.bind(true))
	project.undo_redo.commit_action()


static func _create_clone(project: Project, src_layer: BaseLayer) -> BaseLayer:
	var clone: BaseLayer
	if src_layer is LayerTileMap:
		clone = LayerTileMap.new(project, src_layer.tileset)
		clone.place_only_mode = src_layer.place_only_mode
		clone.tile_size = src_layer.tile_size
		clone.tile_shape = src_layer.tile_shape
		clone.tile_layout = src_layer.tile_layout
		clone.tile_offset_axis = src_layer.tile_offset_axis
	else:
		clone = src_layer.get_script().new(project)
		if src_layer is AudioLayer:
			clone.audio = src_layer.audio
	clone.project = project
	clone.index = src_layer.index
	var src_layer_data: Dictionary = src_layer.serialize()
	for link_set in src_layer_data.get("link_sets", []):
		link_set["cels"].clear()  # Clear away the indices
	clone.deserialize(src_layer_data)
	return clone


static func _create_cels(project: Project, src_layer: BaseLayer, clone: BaseLayer) -> Array:
	var cels := []
	for frame in project.frames:
		var src_cel := frame.cels[src_layer.index]
		var new_cel := src_cel.duplicate_cel()
		if src_cel.link_set == null:
			new_cel.set_content(src_cel.copy_content())
		else:
			new_cel.link_set = clone.cel_link_sets[src_layer.cel_link_sets.find(src_cel.link_set)]
			# Make the cels share the same image resource if the cels are linked,
			# Else copy the corresponding contents
			if new_cel.link_set["cels"].size() > 0:
				var linked_cel: BaseCel = new_cel.link_set["cels"][0]
				new_cel.set_content(linked_cel.get_content(), linked_cel.image_texture)
				# Each cel has its own offset, the offset of src_cel should be used here
				# instead of linked_cel's offset (which was set by linked_cel.get_content()).
				new_cel.offset = src_cel.offset
			else:
				new_cel.set_content(src_cel.copy_content())
			new_cel.link_set["cels"].append(new_cel)
		cels.append(new_cel)
	return cels
