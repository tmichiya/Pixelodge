class_name LayerPropertiesPanel
extends ScrollContainer
## The properties of the selected layers, which are always up to date.
## The dialog of the same name shows the same [LayerPropertiesEditor].

const EDITOR := preload("res://src/UI/Timeline/LayerPropertiesEditor.tscn")
## The names in the lists can be long. They are cut off if the panel is narrow.
const SMALLEST_BUTTON_WIDTH := 96

var editor: LayerPropertiesEditor = EDITOR.instantiate()


func _init() -> void:
	editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	editor.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for child in editor.get_children():
		if child is OptionButton:
			child.fit_to_longest_item = false
			child.clip_text = true
			child.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			child.custom_minimum_size.x = SMALLEST_BUTTON_WIDTH
	add_child(editor)


func _ready() -> void:
	visibility_changed.connect(_update_layers)


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		_update_layers()
		_update_columns()


## Nothing is kept while the panel is hidden, so that closed projects can be freed.
func _update_layers() -> void:
	if is_visible_in_tree():
		editor.set_layers(Global.current_project, _get_selected_layers())
	else:
		editor.set_layers(null, [])


## The current layer is the first one, because its values are shown.
func _get_selected_layers() -> Array[BaseLayer]:
	var project := Global.current_project
	var layers: Array[BaseLayer] = [project.layers[project.current_layer]]
	for cel_position in project.selected_cels:
		var layer_index: int = cel_position[1]
		if layer_index < project.layers.size() and project.layers[layer_index] not in layers:
			layers.append(project.layers[layer_index])
	return layers


## Narrow panels have the names above the values.
func _update_columns() -> void:
	var label_width := 0.0
	var value_width := 0.0
	for child in editor.get_children():
		if child is not Control or not child.visible:
			continue
		if child is Label:
			label_width = maxf(label_width, child.get_combined_minimum_size().x)
		else:
			value_width = maxf(value_width, child.get_combined_minimum_size().x)
	var separation := editor.get_theme_constant(&"h_separation")
	# The scroll bar always counts. Otherwise, the result could depend on the previous one.
	var available := size.x - get_v_scroll_bar().get_combined_minimum_size().x
	var columns := 2 if label_width + separation + value_width <= available else 1
	if editor.columns != columns:
		editor.columns = columns
