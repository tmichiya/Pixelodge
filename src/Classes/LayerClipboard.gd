class_name LayerClipboard
## Copies layers with all of their cels, so that they can be pasted in the same or another project.


## A copy of a layer that does not belong to a project.
class CopiedLayer:
	var layer_script: GDScript
	var data: Dictionary  ## See [method BaseLayer.serialize].
	var parent_index := -1  ## The index in the clipboard, or -1 if the parent was not copied.
	var cels: Array[BaseCel] = []  ## One for each frame.
	var link_indices: PackedInt32Array = []  ## The link set of each cel, or -1.
	var link_hues: Array = []
	var tileset: TileSetCustom
	var audio: AudioStream

	func _init(layer: BaseLayer, other_layers: Array[BaseLayer]) -> void:
		layer_script = layer.get_script()
		data = layer.serialize()
		data["parent"] = -1
		data.erase("link_sets")
		parent_index = other_layers.find(layer.parent)
		if layer is LayerTileMap:
			tileset = layer.tileset
		elif layer is AudioLayer:
			audio = layer.audio
		for link_set in layer.cel_link_sets:
			link_hues.append(link_set["hue"])
		for frame in layer.project.frames:
			var cel := frame.cels[layer.index]
			cels.append(_copy_cel(cel))
			link_indices.append(layer.cel_link_sets.find(cel.link_set))

	func create_layer(project: Project) -> BaseLayer:
		var layer: BaseLayer
		if is_instance_valid(tileset):
			layer = layer_script.new(project, tileset)
			data["tileset_index"] = project.tilesets.find(tileset)
		else:
			layer = layer_script.new(project)
		layer.deserialize(data)
		if is_instance_valid(audio):
			layer.audio = audio
		return layer

	## Returns one cel for each frame of [param project].
	func create_cels(layer: BaseLayer, project: Project) -> Array[BaseCel]:
		var new_cels: Array[BaseCel] = []
		var link_sets: Dictionary[int, Dictionary] = {}
		for i in project.frames.size():
			if i >= cels.size():
				new_cels.append(layer.new_empty_cel())
				continue
			var cel := _copy_cel(cels[i])
			new_cels.append(cel)
			_convert_cel(cel, project)
			if link_indices[i] == -1:
				continue
			if not link_sets.has(link_indices[i]):
				link_sets[link_indices[i]] = {"cels": [], "hue": link_hues[link_indices[i]]}
				layer.cel_link_sets.append(link_sets[link_indices[i]])
			var link_set := link_sets[link_indices[i]]
			if not link_set["cels"].is_empty():
				var first_cel: BaseCel = link_set["cels"][0]
				cel.set_content(first_cel.get_content(), first_cel.image_texture)
			cel.link_set = link_set
			link_set["cels"].append(cel)
		return new_cels

	func _copy_cel(cel: BaseCel) -> BaseCel:
		var new_cel := cel.duplicate_cel()
		new_cel.set_content(cel.copy_content())
		return new_cel

	func _convert_cel(cel: BaseCel, project: Project) -> void:
		if cel is not PixelCel:
			return
		var format := project.get_image_format()
		if cel.image.is_indexed == project.is_indexed() and cel.image.get_format() == format:
			return
		cel.image.convert(format)
		cel.set_indexed_mode(project.is_indexed())
		cel.image_texture.set_image(cel.image)


static var _copied_layers: Array[CopiedLayer] = []


## 3D layers can not be copied, because their objects are not a part of the data of the cels.
static func can_copy(layer: BaseLayer) -> bool:
	return not _get_layer_tree(layer).any(func(l: BaseLayer): return l is Layer3D)


## The tiles of a tilemap belong to the tilesets of its project,
## so tilemap layers can not be pasted in projects that do not have them.
static func can_paste(project: Project) -> bool:
	for copied in _copied_layers:
		if is_instance_valid(copied.tileset) and copied.tileset not in project.tilesets:
			return false
	return not _copied_layers.is_empty()


## Copies [param layer] and all of its children.
static func copy(layer: BaseLayer) -> void:
	Global.transform_content_confirmed.emit(layer.project)
	var layers := _get_layer_tree(layer)
	_copied_layers.clear()
	for l in layers:
		_copied_layers.append(CopiedLayer.new(l, layers))


## Adds the copied layers above the current layer of [param project].
static func paste(project: Project) -> void:
	Global.transform_content_confirmed.emit(project)
	var layers: Array[BaseLayer] = []
	var cels: Array[Array] = []
	for copied in _copied_layers:
		var layer := copied.create_layer(project)
		# Layers with the same name as another one would get a default name instead.
		while project.layers.any(func(l: BaseLayer): return l.name == layer.name):
			layer.name = "%s (%s)" % [layer.name, layer.tr("copy")]
		layers.append(layer)
		cels.append(copied.create_cels(layer, project))
	for i in layers.size():
		var parent_index := _copied_layers[i].parent_index
		if parent_index > -1:
			layers[i].parent = layers[parent_index]
		else:
			layers[i].parent = project.layers[project.current_layer].parent
	var first_index := project.current_layer + 1
	var indices: PackedInt32Array = range(first_index, first_index + layers.size())
	project.undo_redo.create_action("Add Layer")
	project.undo_redo.add_do_method(project.add_layers.bind(layers, indices, cels))
	project.undo_redo.add_undo_method(project.remove_layers.bind(indices))
	project.undo_redo.add_do_method(project.change_cel.bind(-1, indices[-1]))
	project.undo_redo.add_undo_method(project.change_cel.bind(-1, project.current_layer))
	project.undo_redo.add_do_method(Global.undo_or_redo.bind(false))
	project.undo_redo.add_undo_method(Global.undo_or_redo.bind(true))
	project.undo_redo.commit_action()


## Returns all of the children of [param layer], followed by [param layer] itself.
static func _get_layer_tree(layer: BaseLayer) -> Array[BaseLayer]:
	var layers := layer.get_children(true)
	layers.append(layer)
	return layers
