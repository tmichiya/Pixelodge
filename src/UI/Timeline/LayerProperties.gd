extends AcceptDialog
## The properties of the layers that it has been opened for. The [LayerPropertiesPanel] always
## shows the ones of the selected layers instead.

var layer_indices: PackedInt32Array:
	set(value):
		layer_indices = value
		_update_layers()

@onready var editor: LayerPropertiesEditor = $LayerPropertiesEditor


func _on_visibility_changed() -> void:
	if layer_indices.size() == 0:
		return
	Global.dialog_open(visible)
	if visible:
		var project := Global.current_project
		for layer_index in layer_indices:
			var layer := project.layers[layer_index]
			layer.opacity = layer.get_opacity(project.current_frame)
			layer.has_unsaved_opacity = false
		_update_layers()
	else:
		editor.finish_editing()
		layer_indices = []


## The current layer is the first one, if it is one of them.
func _update_layers() -> void:
	var project := Global.current_project
	var layers: Array[BaseLayer] = []
	for layer_index in layer_indices:
		if layer_index == project.current_layer:
			layers.push_front(project.layers[layer_index])
		else:
			layers.append(project.layers[layer_index])
	editor.set_layers(project if layers else null, layers)
