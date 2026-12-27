class_name LayerMenu
extends PopupMenu
## The menu with the commands for the selected layers.

enum Options {
	ADD,
	ADD_GROUP,
	ADD_TILEMAP,
	ADD_3D,
	ADD_AUDIO,
	DUPLICATE,
	COPY,
	PASTE,
	REMOVE,
	MOVE_UP,
	MOVE_DOWN,
	PROPERTIES,
	VISIBLE,
	LOCKED,
	LINK_NEW_CELS,
	MERGE_DOWN,
	FLATTEN_VISIBLE,
	FLATTEN,
	SELECT_ABOVE,
	SELECT_BELOW,
}
enum MaskOptions { NONE, CLIPPING, SHOW, HIDE }

var other_layers_submenu := PopupMenu.new()
var blend_mode_submenu := PopupMenu.new()
var mask_submenu := PopupMenu.new()
var select_submenu := PopupMenu.new()


func _ready() -> void:
	MenuBuilder.add_labeled_item(self, Options.ADD, "Add new layer", &"new_layer")
	MenuBuilder.add_item(self, Options.ADD_GROUP, "Add new group", &"new_group_layer")
	other_layers_submenu.add_item("Tilemap layer", Options.ADD_TILEMAP)
	other_layers_submenu.add_item("3D layer", Options.ADD_3D)
	other_layers_submenu.add_item("Audio layer", Options.ADD_AUDIO)
	other_layers_submenu.id_pressed.connect(_on_id_pressed)
	MenuBuilder.add_submenu(self, "Add other layers", other_layers_submenu)
	add_separator()
	MenuBuilder.add_labeled_item(self, Options.DUPLICATE, "Duplicate layer", &"clone_layer")
	MenuBuilder.add_item(self, Options.COPY, "Copy layer", &"copy_layer")
	MenuBuilder.add_item(self, Options.PASTE, "Paste layer", &"paste_layer")
	MenuBuilder.add_labeled_item(self, Options.REMOVE, "Delete layer", &"remove_layer")
	MenuBuilder.add_labeled_item(self, Options.MOVE_UP, "Move layer up", &"move_layer_up")
	MenuBuilder.add_labeled_item(self, Options.MOVE_DOWN, "Move layer down", &"move_layer_down")
	MenuBuilder.add_item(self, Options.PROPERTIES, "Layer properties...", &"layer_properties")
	add_separator()
	blend_mode_submenu.about_to_popup.connect(_update_blend_mode_submenu)
	blend_mode_submenu.index_pressed.connect(_on_blend_mode_index_pressed)
	MenuBuilder.add_submenu(self, "Blend mode", blend_mode_submenu)
	mask_submenu.add_radio_check_item("None", MaskOptions.NONE)
	mask_submenu.add_separator()
	mask_submenu.add_radio_check_item("Clip to the layer below", MaskOptions.CLIPPING)
	mask_submenu.add_radio_check_item("Mask: Show the layer below only here", MaskOptions.SHOW)
	mask_submenu.add_radio_check_item("Mask: Hide the layer below here", MaskOptions.HIDE)
	mask_submenu.id_pressed.connect(_on_mask_id_pressed)
	MenuBuilder.add_submenu(self, "Layer mask", mask_submenu)
	var label_color_menu := LabelColorMenu.new(_get_selected_layers, "Change Layer Color")
	label_color_menu.other_selected.connect(_on_id_pressed.bind(Options.PROPERTIES))
	MenuBuilder.add_submenu(self, "Label color", label_color_menu)
	MenuBuilder.add_check_item(self, Options.VISIBLE, "Show layer")
	MenuBuilder.add_check_item(self, Options.LOCKED, "Lock layer")
	MenuBuilder.add_check_item(self, Options.LINK_NEW_CELS, "Share cels when adding frames")
	add_separator()
	MenuBuilder.add_labeled_item(
		self, Options.MERGE_DOWN, "Merge with the layer below", &"merge_down_layer"
	)
	MenuBuilder.add_item(self, Options.FLATTEN_VISIBLE, "Flatten visible layers")
	MenuBuilder.add_item(self, Options.FLATTEN, "Flatten image", &"flatten_image")
	add_separator()
	MenuBuilder.add_labeled_item(
		select_submenu, Options.SELECT_ABOVE, "Select the layer above", &"go_to_next_layer"
	)
	MenuBuilder.add_labeled_item(
		select_submenu, Options.SELECT_BELOW, "Select the layer below", &"go_to_previous_layer"
	)
	select_submenu.id_pressed.connect(_on_id_pressed)
	MenuBuilder.add_submenu(self, "Select layer", select_submenu)
	about_to_popup.connect(_update_items)
	id_pressed.connect(_on_id_pressed)


## Selects the layer that is [param direction] places above the current one,
## or continues from the other end.
static func select_adjacent_layer(direction: int) -> void:
	var project := Global.current_project
	Global.transform_content_confirmed.emit()
	project.selected_cels.clear()
	project.change_cel(-1, posmod(project.current_layer + direction, project.layers.size()))


func _update_items() -> void:
	var project := Global.current_project
	var layer := project.layers[project.current_layer]
	set_item_checked(get_item_index(Options.VISIBLE), layer.visible)
	set_item_checked(get_item_index(Options.LOCKED), layer.locked)
	var link_index := get_item_index(Options.LINK_NEW_CELS)
	set_item_checked(link_index, layer.new_cels_linked)
	set_item_disabled(link_index, layer is not PixelLayer)
	var timeline := Global.animation_timeline
	var buttons: Dictionary[Options, Button] = {
		Options.REMOVE: timeline.remove_layer,
		Options.MOVE_UP: timeline.move_up_layer,
		Options.MOVE_DOWN: timeline.move_down_layer,
		Options.MERGE_DOWN: timeline.merge_down_layer,
	}
	for option in buttons:
		set_item_disabled(get_item_index(option), buttons[option].disabled)
	set_item_disabled(get_item_index(Options.COPY), not LayerClipboard.can_copy(layer))
	set_item_disabled(get_item_index(Options.PASTE), not LayerClipboard.can_paste(project))
	var mask := MaskOptions.NONE
	if layer.clipping_mask:
		mask = MaskOptions.CLIPPING
	elif layer.mask_mode == BaseLayer.MaskModes.SHOW:
		mask = MaskOptions.SHOW
	elif layer.mask_mode == BaseLayer.MaskModes.HIDE:
		mask = MaskOptions.HIDE
	for option: MaskOptions in MaskOptions.values():
		mask_submenu.set_item_checked(mask_submenu.get_item_index(option), option == mask)


## Shows the same blend modes as the timeline.
func _update_blend_mode_submenu() -> void:
	var button: OptionButton = Global.animation_timeline.blend_modes_button
	blend_mode_submenu.clear()
	for i in button.item_count:
		if button.is_item_separator(i):
			blend_mode_submenu.add_separator()
		else:
			blend_mode_submenu.add_radio_check_item(button.get_item_text(i))
			blend_mode_submenu.set_item_checked(i, i == button.selected)
	for i in button.item_count:
		blend_mode_submenu.set_item_disabled(i, button.disabled)


func _on_blend_mode_index_pressed(index: int) -> void:
	var button: OptionButton = Global.animation_timeline.blend_modes_button
	button.select(index)
	button.item_selected.emit(index)


func _on_mask_id_pressed(id: int) -> void:
	var mask_modes: Dictionary[int, BaseLayer.MaskModes] = {
		MaskOptions.SHOW: BaseLayer.MaskModes.SHOW, MaskOptions.HIDE: BaseLayer.MaskModes.HIDE
	}
	_get_layer_button().change_mask(
		id == MaskOptions.CLIPPING, mask_modes.get(id, BaseLayer.MaskModes.NONE)
	)


func _on_id_pressed(id: int) -> void:
	var project := Global.current_project
	var timeline := Global.animation_timeline
	match id:
		Options.ADD:
			timeline.on_add_layer_list_id_pressed(Global.LayerTypes.PIXEL)
		Options.ADD_GROUP:
			timeline.on_add_layer_list_id_pressed(Global.LayerTypes.GROUP)
		Options.ADD_TILEMAP:
			timeline.on_add_layer_list_id_pressed(Global.LayerTypes.TILEMAP)
		Options.ADD_3D:
			timeline.on_add_layer_list_id_pressed(Global.LayerTypes.THREE_D)
		Options.ADD_AUDIO:
			timeline.on_add_layer_list_id_pressed(Global.LayerTypes.AUDIO)
		Options.DUPLICATE:
			timeline._on_CloneLayer_pressed()
		Options.COPY:
			if LayerClipboard.can_copy(project.layers[project.current_layer]):
				LayerClipboard.copy(project.layers[project.current_layer])
		Options.PASTE:
			if LayerClipboard.can_paste(project):
				LayerClipboard.paste(project)
		Options.REMOVE:
			timeline._on_RemoveLayer_pressed()
		Options.MOVE_UP:
			timeline.change_layer_order(true)
		Options.MOVE_DOWN:
			timeline.change_layer_order(false)
		Options.PROPERTIES:
			_get_layer_button().popup_menu.id_pressed.emit(LayerButton.MenuOptions.PROPERTIES)
		Options.VISIBLE:
			_get_layer_button().visibility_button.pressed.emit()
		Options.LOCKED:
			_get_layer_button().lock_button.pressed.emit()
		Options.LINK_NEW_CELS:
			_get_layer_button().linked_button.pressed.emit()
		Options.MERGE_DOWN:
			timeline._on_MergeDownLayer_pressed()
		Options.FLATTEN_VISIBLE:
			timeline.flatten_layers.call_deferred(_get_all_layer_indices(), true)
		Options.FLATTEN:
			timeline.flatten_layers.call_deferred(_get_all_layer_indices())
		Options.SELECT_ABOVE:
			select_adjacent_layer(1)
		Options.SELECT_BELOW:
			select_adjacent_layer(-1)


func _get_selected_layers() -> Array[BaseLayer]:
	var project := Global.current_project
	var layers: Array[BaseLayer] = [project.layers[project.current_layer]]
	for cel_index in project.selected_cels:
		if project.layers[cel_index[1]] not in layers:
			layers.append(project.layers[cel_index[1]])
	return layers


func _get_layer_button() -> LayerButton:
	for button: LayerButton in Global.animation_timeline.layer_vbox.get_children():
		if button.layer_index == Global.current_project.current_layer:
			return button
	return null


func _get_all_layer_indices() -> PackedInt32Array:
	return PackedInt32Array(range(Global.current_project.layers.size()))
