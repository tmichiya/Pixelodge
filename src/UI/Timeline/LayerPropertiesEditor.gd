class_name LayerPropertiesEditor
extends GridContainer
## Shows and changes the properties of one or more layers.
## It is used by the dialog and the panel, which can be open at the same time.
##
## While it is visible, it follows every change of the layers, no matter what has changed them.
## This never changes the values or the undo history.

## The layers to change. The first one is the one whose values are shown.
## They stay the same until [method set_layers] is called, even if another layer is selected.
var layers: Array[BaseLayer] = []
var project: Project

## What is shown now. See [method _get_state].
var _shown_state := []
var _shown_frame := -1
## The layers that a dialog has been opened for.
var _dialog_layers: Array[BaseLayer] = []
## The name of the last change, its layers, and the version of the undo history after it.
var _last_change := []
## If [code]true[/code], [member BaseLayer.opacity] of all layers is the one of the current frame.
var _has_frame_opacity := false

@onready var name_line_edit: LineEdit = $NameLineEdit
@onready var opacity_slider: ValueSlider = $OpacityContainer/OpacitySlider
@onready var opacity_keyframe_button: TextureButton = %OpacityKeyframeButton
@onready var blend_modes_button: OptionButton = $BlendModeOptionButton
@onready var layer_mask_button: OptionButton = $LayerMaskOptionButton
@onready var ignore_onion_check_button: CheckButton = $OnionIgnoreButton
@onready var use_cel_image_button: CheckButton = $UseCelImageButton
@onready var play_at_frame_slider: ValueSlider = $PlayAtFrameSlider
@onready var user_data_text_edit: TextEdit = $UserDataTextEdit
@onready var ui_color_picker_button: ColorPickerButton = $UIColorPickerButton
@onready var tileset_option_button: OptionButton = $TilesetOptionButton
@onready var place_only_mode_check_button: CheckButton = $PlaceOnlyModeCheckButton
@onready var tile_size_slider: ValueSliderV2 = $TileSizeSlider
@onready var tile_shape_option_button: OptionButton = $TileShapeOptionButton
@onready var tile_layout_option_button: OptionButton = $TileLayoutOptionButton
@onready var tile_offset_axis_button: OptionButton = $TileOffsetAxisButton
@onready var audio_file_dialog: FileDialog = $AudioFileDialog
@onready var place_only_confirmation_dialog: ConfirmationDialog = $PlaceOnlyConfirmationDialog
@onready
var export_tileset_confirmation_dialog: ConfirmationDialog = $ExportTilesetConfirmationDialog


func _ready() -> void:
	audio_file_dialog.use_native_dialog = Global.use_native_file_dialogs
	for dialog_child in audio_file_dialog.find_children("", "Window", true, false):
		if dialog_child is Window:
			dialog_child.always_on_top = audio_file_dialog.always_on_top
	for option in LayerMaskMenu.OPTION_NAMES:
		layer_mask_button.add_item(LayerMaskMenu.OPTION_NAMES[option], option)
	Global.project_about_to_switch.connect(finish_editing)


func _process(_delta: float) -> void:
	if is_visible_in_tree():
		refresh()


## While a name or a value is being written, keys without Control or Alt are not shortcuts.
func _shortcut_input(event: InputEvent) -> void:
	if event is not InputEventKey or event.is_command_or_control_pressed() or event.alt_pressed:
		return
	var focus_owner := get_viewport().gui_get_focus_owner()
	if focus_owner is not LineEdit and focus_owner is not TextEdit:
		return
	if is_ancestor_of(focus_owner):
		get_viewport().set_input_as_handled()


## Shows the [param new_layers], after what is being written has been used for the previous ones.
func set_layers(new_project: Project, new_layers: Array[BaseLayer]) -> void:
	if new_project == project and new_layers == layers:
		return
	finish_editing()
	project = new_project
	layers = new_layers
	_has_frame_opacity = false
	refresh()


## Uses the value that is being written, and leaves the text fields.
func finish_editing() -> void:
	_finish_typing()
	for text_field: Control in [name_line_edit, user_data_text_edit]:
		if text_field.has_focus():
			text_field.release_focus()


## Gives [member BaseLayer.opacity] of the layers the value of the current frame.
## Only the current layer always has it.
func use_frame_opacity() -> void:
	if _has_frame_opacity:
		return
	for layer in layers:
		if layer.index != project.current_layer:
			layer.opacity = layer.get_opacity(project.current_frame)
	_has_frame_opacity = true


## Updates what is shown, if it has changed.
func refresh() -> void:
	if project != null:
		layers = layers.filter(func(layer: BaseLayer) -> bool: return layer in project.layers)
	if layers.is_empty():
		_shown_state = []
		return
	if project.current_frame != _shown_frame:
		_finish_typing()
		_shown_frame = project.current_frame
		_has_frame_opacity = false
	var state := _get_state()
	if state == _shown_state:
		return
	_shown_state = state
	var layer := layers[0]
	if name_line_edit.text != layer.name:  # Otherwise, the caret would move while writing.
		name_line_edit.text = layer.name
	if user_data_text_edit.text != layer.user_data:
		user_data_text_edit.text = layer.user_data
	if ui_color_picker_button.color != layer.ui_color:
		ui_color_picker_button.color = layer.ui_color
	_show_opacity()
	BlendModeMenu.fill_button(blend_modes_button, layers)
	layer_mask_button.select(layer_mask_button.get_item_index(LayerMaskMenu.get_option(layer)))
	ignore_onion_check_button.set_pressed_no_signal(layer.ignore_onion)
	use_cel_image_button.set_pressed_no_signal(layer.use_cel_image_for_effects)
	if layer is AudioLayer:
		play_at_frame_slider.max_value = project.frames.size()
		_show_value(play_at_frame_slider, layer.playback_frame + 1)
	elif layer is LayerTileMap:
		_show_tilemap(layer)
	_show_rows(&"VisualLayers", layer is not AudioLayer)
	_show_rows(&"AudioLayers", layer is AudioLayer)
	_show_rows(&"TilemapLayers", layer is LayerTileMap)
	_show_rows(&"TilemapLayersPlaceOnly", layer is LayerTileMap and layer.place_only_mode)


## Returns everything that the shown values depend on.
func _get_state() -> Array:
	var layer := layers[0]
	var state := [
		layers.duplicate(),
		project.current_frame,
		TranslationServer.get_locale(),
		layer.name,
		layer.user_data,
		layer.ui_color,
		_get_shown_opacity(),
		layer.get_opacity(project.current_frame),
		layer.animated_params["opacity"].keys(),
		layer.blend_mode,
		LayerMaskMenu.get_option(layer),
		layer.ignore_onion,
		layer.use_cel_image_for_effects
	]
	if layer is AudioLayer:
		state.append_array([layer.playback_frame, project.frames.size()])
	elif layer is LayerTileMap:
		state.append_array(
			[
				layer.tileset,
				layer.place_only_mode,
				layer.tile_size,
				layer.tile_shape,
				layer.tile_layout,
				layer.tile_offset_axis
			]
		)
		for i in project.tilesets.size():
			state.append(project.tilesets[i].get_text_info(i))
	return state


## The opacity of layers that are not the current one can still be the one of another frame.
func _get_shown_opacity() -> float:
	var layer := layers[0]
	if _has_frame_opacity or layer.index == project.current_layer:
		return layer.opacity
	return layer.get_opacity(project.current_frame)


## The keyframe button has a dot if the opacity is different from the one of the current frame.
func _show_opacity() -> void:
	var layer := layers[0]
	var opacity := _get_shown_opacity()
	_show_value(opacity_slider, opacity * 100.0)
	ShaderLoader.get_proper_keyframe_texture(
		opacity_keyframe_button, layer, "opacity", project.current_frame
	)
	var is_changed := not is_equal_approx(opacity, layer.get_opacity(project.current_frame))
	KeyframeMark.set_changed(opacity_keyframe_button, is_changed)


func _show_tilemap(layer: LayerTileMap) -> void:
	tileset_option_button.clear()
	for i in project.tilesets.size():
		tileset_option_button.add_item(project.tilesets[i].get_text_info(i))
	tileset_option_button.select(project.tilesets.find(layer.tileset))
	place_only_mode_check_button.disabled = layer.place_only_mode
	place_only_mode_check_button.set_pressed_no_signal(layer.place_only_mode)
	if not _get_sliders().slice(2).any(_is_typing):
		tile_size_slider.set_value_no_signal(layer.tile_size)
	for button: OptionButton in [
		tile_shape_option_button, tile_layout_option_button, tile_offset_axis_button
	]:
		var id: int = layer.tile_shape
		if button == tile_layout_option_button:
			id = layer.tile_layout
		elif button == tile_offset_axis_button:
			id = layer.tile_offset_axis
		button.select(button.get_item_index(id))


## The groups only tell which rows belong together. There can be several of these editors,
## so they must not be used to change all nodes of the scene tree.
func _show_rows(group: StringName, are_visible: bool) -> void:
	for child in get_children():
		if child is Control and child.is_in_group(group):
			child.visible = are_visible


## The number that is being written is not replaced.
func _show_value(slider: ValueSlider, value: float) -> void:
	if _is_typing(slider):
		slider.set_value_no_signal(value)
	else:
		slider.set_value_no_signal_update_display(value)


func _get_sliders() -> Array[ValueSlider]:
	return [opacity_slider, play_at_frame_slider] + tile_size_slider.get_sliders()


func _is_typing(slider: ValueSlider) -> bool:
	return slider.state == ValueSlider.TYPING


func _finish_typing() -> void:
	for slider in _get_sliders():
		slider.finish_typing()


## Starts a change that is merged with the previous one while a text is being written or a slider
## is being dragged, but only if nothing else, such as another layer, has been changed since then.
func _create_merged_action(action_name: String) -> void:
	var change := [action_name, layers, project.undo_redo.get_version()]
	var merge_mode := UndoRedo.MERGE_ENDS if change == _last_change else UndoRedo.MERGE_DISABLE
	project.undo_redo.create_action(action_name, merge_mode)


func _commit_merged_action(action_name: String) -> void:
	_commit_action()
	_last_change = [action_name, layers.duplicate(), project.undo_redo.get_version()]


## Runs the [param updates] and [method Global.undo_or_redo] after the change, and after undoing it.
func _commit_action(updates: Array[Callable] = []) -> void:
	var undo_redo := project.undo_redo
	for update in updates:
		undo_redo.add_do_method(update)
		undo_redo.add_undo_method(update)
	undo_redo.add_do_method(Global.undo_or_redo.bind(false, -1, -1, project))
	undo_redo.add_undo_method(Global.undo_or_redo.bind(true, -1, -1, project))
	undo_redo.commit_action()


func _add_property(object: Object, property: StringName, value: Variant) -> void:
	project.undo_redo.add_do_property(object, property, value)
	project.undo_redo.add_undo_property(object, property, object.get(property))


func _on_name_line_edit_text_changed(new_text: String) -> void:
	_change_while_editing("Rename Layer", &"name", new_text)


func _on_user_data_text_edit_text_changed() -> void:
	_change_while_editing("Change Layer User Data", &"user_data", user_data_text_edit.text)


func _on_ui_color_picker_button_color_changed(color: Color) -> void:
	_change_while_editing("Change Layer Color", &"ui_color", color)


func _change_while_editing(action_name: String, property: StringName, value: Variant) -> void:
	if layers.is_empty():
		return
	_create_merged_action(action_name)
	for layer in layers:
		_add_property(layer, property, value)
	_commit_merged_action(action_name)


func _on_opacity_slider_value_changed(value: float) -> void:
	if layers.is_empty():
		return
	use_frame_opacity()
	var new_opacity := value / 100.0
	if Global.layer_opacity_undoable:
		var action_name := "Change Layer Opacity"
		_create_merged_action(action_name)
		for layer in layers:
			_add_property(layer, &"opacity", new_opacity)
		project.undo_redo.add_do_method(Global.canvas.queue_redraw_all_layers)
		project.undo_redo.add_undo_method(Global.canvas.queue_redraw_all_layers)
		_commit_merged_action(action_name)
	else:
		for layer in layers:
			layer.opacity = new_opacity
		Global.canvas.queue_redraw_all_layers()


## Adds a keyframe with the opacity at the current frame.
func _on_opacity_keyframe_button_pressed() -> void:
	if layers.is_empty():
		return
	use_frame_opacity()
	for layer in layers:
		layer.add_keyframe_undo_redo("opacity", project.current_frame, project, layer.opacity)


func _on_blend_mode_option_button_item_selected(index: int) -> void:
	if not layers.is_empty():
		BlendModeMenu.set_blend_mode(layers, blend_modes_button.get_item_id(index))


func _on_layer_mask_option_button_item_selected(index: int) -> void:
	if not layers.is_empty():
		LayerMaskMenu.set_option(layers, layer_mask_button.get_item_id(index))


func _on_onion_ignore_button_toggled(toggled_on: bool) -> void:
	if layers.is_empty():
		return
	project.undo_redo.create_action("Change Layer Onion Skinning Ignore Status")
	for layer in layers:
		_add_property(layer, &"ignore_onion", toggled_on)
	_commit_action([Global.canvas.refresh_onion])


func _on_use_cel_image_button_toggled(toggled_on: bool) -> void:
	if layers.is_empty():
		return
	project.undo_redo.create_action("Change Layer Effect Image Using Status")
	for layer in layers:
		_add_property(layer, &"use_cel_image_for_effects", toggled_on)
	_commit_action()


func _on_audio_file_button_pressed() -> void:
	_dialog_layers = layers.duplicate()
	audio_file_dialog.popup_centered_clamped()


func _on_audio_file_dialog_file_selected(path: String) -> void:
	var audio_stream: AudioStream
	if path.to_lower().get_extension() == "mp3":
		var file := FileAccess.open(path, FileAccess.READ)
		audio_stream = AudioStreamMP3.new()
		audio_stream.data = file.get_buffer(file.get_length())
	elif path.to_lower().get_extension() == "wav":
		var file := FileAccess.open(path, FileAccess.READ)
		audio_stream = AudioStreamWAV.load_from_buffer(file.get_buffer(file.get_length()))
	for layer in _dialog_layers:
		if layer is AudioLayer:
			layer.audio = audio_stream


func _on_play_at_frame_slider_value_changed(value: float) -> void:
	for layer in layers:
		if layer is AudioLayer:
			layer.playback_frame = value - 1


func _on_tileset_option_button_item_selected(index: int) -> void:
	var new_tileset := project.tilesets[index]
	var undo_redo := project.undo_redo
	undo_redo.create_action("Set Tileset")
	for layer in _get_tilemap_layers(layers):
		var previous_tileset := layer.tileset
		undo_redo.add_do_method(layer.set_tileset.bind(new_tileset))
		undo_redo.add_undo_method(layer.set_tileset.bind(previous_tileset))
		for cel in _get_tilemap_cels(layer):
			undo_redo.add_do_method(cel.set_tileset.bind(new_tileset, false))
			undo_redo.add_do_method(cel.update_cel_portions)
			undo_redo.add_undo_method(cel.set_tileset.bind(previous_tileset, false))
			undo_redo.add_undo_method(cel.update_cel_portions)
	_commit_action([Global.canvas.draw_layers, func() -> void: Global.cel_switched.emit()])


func _on_place_only_mode_check_button_toggled(toggled_on: bool) -> void:
	if not toggled_on:
		return
	place_only_mode_check_button.set_pressed_no_signal(false)
	_dialog_layers = layers.duplicate()
	place_only_confirmation_dialog.popup_centered_clamped()


func _on_place_only_confirmation_dialog_confirmed() -> void:
	project.undo_redo.create_action("Set place-only mode")
	for layer in _get_tilemap_layers(_dialog_layers):
		_add_property(layer, &"place_only_mode", true)
		for cel in _get_tilemap_cels(layer):
			_add_property(cel, &"place_only_mode", true)
	_commit_action([func() -> void: Global.cel_switched.emit()])


func _on_tile_size_slider_value_changed(value: Vector2) -> void:
	_change_tilemaps(&"tile_size", Vector2i(value))


func _on_tile_shape_option_button_item_selected(index: int) -> void:
	_change_tilemaps(&"tile_shape", tile_shape_option_button.get_item_id(index))


func _on_tile_layout_option_button_item_selected(index: int) -> void:
	_change_tilemaps(&"tile_layout", tile_layout_option_button.get_item_id(index))


func _on_tile_offset_axis_button_item_selected(index: int) -> void:
	_change_tilemaps(&"tile_offset_axis", tile_offset_axis_button.get_item_id(index))


func _change_tilemaps(property: StringName, value: Variant) -> void:
	project.undo_redo.create_action("Change tilemap settings")
	for layer in _get_tilemap_layers(layers):
		_add_property(layer, property, value)
		for cel in _get_tilemap_cels(layer):
			_add_property(cel, property, value)
	_commit_action(
		[
			func() -> void: Global.canvas.queue_redraw(),
			func() -> void: Global.grid_updated.emit(),
		]
	)


func _get_tilemap_layers(from: Array[BaseLayer]) -> Array[LayerTileMap]:
	var tilemap_layers: Array[LayerTileMap] = []
	for layer in from:
		if layer is LayerTileMap and layer in project.layers:
			tilemap_layers.append(layer)
	return tilemap_layers


func _get_tilemap_cels(layer: LayerTileMap) -> Array[CelTileMap]:
	var cels: Array[CelTileMap] = []
	for frame in project.frames:
		var cel := frame.cels[layer.index]
		if cel is CelTileMap:
			cels.append(cel)
	return cels


func _on_export_tileset_button_pressed() -> void:
	export_tileset_confirmation_dialog.selected_tileset = _get_tilemap_layers(layers)[0].tileset
	export_tileset_confirmation_dialog.popup_centered_clamped()
