class_name SpritePanel
extends VBoxContainer
## Edits the [SpriteClip]s of the current file: their layers, frames, and the parts in them.

enum ClipOption { ADD, DUPLICATE, REMOVE, MOVE_LEFT, MOVE_RIGHT, PROPERTIES }
enum LayerOption { ADD, ADD_GROUP, DUPLICATE, REMOVE, INHERIT, VISIBLE, LABEL_COLOR, PROPERTIES }
enum FrameOption { ADD, DUPLICATE, REMOVE, INCLUDE, DURATION, ADD_TAG }
enum PartOption {
	COPY, PASTE, INSERT, APPEND, REMOVE, IMPORT_AREAS, IMPORT_FRAMES, PROPERTIES, EDIT_SOURCE
}

const REGISTER_ORDER_ID := 100
const IMPORT_ID := 200

var tab_bar := TabBar.new()
var register_button := Button.new()
var register_options := MenuButton.new()
var grid := SpriteGrid.new()
var registration := PartRegistration.new()
var clip_menu := PopupMenu.new()
var layer_menu := PopupMenu.new()
var label_menu := PopupMenu.new()
var frame_menu := PopupMenu.new()
var part_menu := PopupMenu.new()
var clip_dialog := ConfirmationDialog.new()
var clip_name_edit := LineEdit.new()
var clip_size_slider := _create_size_slider()
var pivot_button := OptionButton.new()
var play_order_button := OptionButton.new()
var duration_slider := ValueSlider.new()
var layer_dialog := ConfirmationDialog.new()
var layer_name_edit := LineEdit.new()
var size_dialog := ConfirmationDialog.new()
var fixed_size_slider := _create_size_slider()
var import_dialog := ConfirmationDialog.new()
var import_slider := ValueSlider.new()
var clip_size_dialog := ClipSizeDialog.new()
var source_dialog := PartSourceDialog.new()
var tag_dialog := SpriteTagDialog.new()
var tag_menu := PopupMenu.new()

var _sprites: SpriteClips
var _edited_layer: SpriteLayer
var _is_new_clip := false
var _menu_tag: SpriteTag
var _assets_key := 0


func _ready() -> void:
	var tabs := HBoxContainer.new()
	add_child(tabs)
	tabs.add_child(_create_button("+", "Add clip", _show_new_clip_dialog))
	tab_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab_bar.drag_to_rearrange_enabled = true
	tab_bar.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	tab_bar.tab_clicked.connect(func(tab: int): _sprites.select_clip(tab))
	tab_bar.tab_rmb_clicked.connect(_on_tab_rmb_clicked)
	tab_bar.active_tab_rearranged.connect(
		func(to: int): _sprites.move_clip(_sprites.current_index, to)
	)
	tab_bar.gui_input.connect(_on_tab_bar_gui_input)
	tabs.add_child(tab_bar)

	var buttons := HFlowContainer.new()
	add_child(buttons)
	register_button.text = "Register parts"
	register_button.tooltip_text = "Choose the areas of the canvas that become sprite parts"
	register_button.toggle_mode = true
	register_button.toggled.connect(func(toggled: bool): registration.is_active = toggled)
	register_options.icon = SplitButton.LIST_ICON
	register_options.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	register_options.tooltip_text = "Options"
	buttons.add_child(SplitButton.new([register_button], register_options))
	buttons.add_child(_create_button("+ Layer", "Add layer", func(): _sprites.add_layer()))
	buttons.add_child(_create_button("+ Group", "Add group", func(): _sprites.add_layer(true)))
	buttons.add_child(_create_button("+ Frame", "Add frame", func(): _sprites.add_frame()))
	var size_button := MenuButton.new()
	size_button.text = "Clip size"
	size_button.flat = false
	size_button.get_popup().add_item("Change the clip size")
	size_button.get_popup().add_item("Fit the clip to its parts")
	size_button.get_popup().id_pressed.connect(_on_size_button_id_pressed)
	buttons.add_child(size_button)
	buttons.add_child(_create_button("Clip properties", "Clip properties", _show_clip_dialog))
	if not OS.has_feature("web"):
		var export_button := MenuButton.new()
		export_button.text = "Export"
		export_button.flat = false
		SpriteExportDialog.fill_menu(export_button.get_popup())
		export_button.get_popup().id_pressed.connect(
			func(id: int): Global.top_menu_container.show_sprite_export_dialog(id)
		)
		buttons.add_child(export_button)

	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.frame_menu_requested.connect(_show_frame_menu)
	grid.layer_menu_requested.connect(_show_layer_menu)
	grid.cell_menu_requested.connect(_show_part_menu)
	grid.layer_properties_requested.connect(_show_layer_dialog)
	grid.tag_menu_requested.connect(_show_tag_menu)
	grid.tag_properties_requested.connect(func(tag: SpriteTag): tag_dialog.open(_sprites, tag))
	grid.gui_input.connect(_on_grid_gui_input)
	add_child(grid)

	_setup_menus()
	_setup_dialogs()
	add_child(clip_size_dialog)
	add_child(source_dialog)
	add_child(tag_dialog)
	registration.active_changed.connect(
		func(): register_button.set_pressed_no_signal(registration.is_active)
	)
	Global.canvas.add_child(registration)
	Tools.part_registration = registration
	Global.project_switched.connect(_on_project_switched)
	visibility_changed.connect(_on_visibility_changed)
	if is_instance_valid(Global.current_project):
		_on_project_switched()


func _process(_delta: float) -> void:
	if not is_visible_in_tree() or _sprites == null:
		return
	var key := _sprites.renderer.get_assets_key()
	if key != _assets_key:
		_assets_key = key
		grid.queue_redraw()


func _create_button(text: String, tooltip: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.tooltip_text = tooltip
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(action)
	return button


func _create_size_slider() -> ValueSliderV2:
	var slider: ValueSliderV2 = (
		preload("res://src/UI/Nodes/Sliders/ValueSliderV2.tscn").instantiate()
	)
	slider.min_value = Vector2.ONE
	slider.max_value = Vector2(1024, 1024)
	slider.allow_greater = true
	slider.show_ratio = false
	slider.suffix_x = "px"
	slider.suffix_y = "px"
	return slider


func _setup_menus() -> void:
	var options := register_options.get_popup()
	for text: String in [
		"Same size as the first part", "Drag every time", "Same size as the clip", "Fixed size…"
	]:
		options.add_radio_check_item(text)
	options.add_separator("Layer order")
	for text: String in ["Top to bottom", "Bottom to top", "Only the current layer"]:
		options.add_radio_check_item(text, REGISTER_ORDER_ID + options.item_count - 5)
	options.add_separator()
	options.add_item("Register the next areas…", IMPORT_ID)
	options.add_item("Register the next frames…", IMPORT_ID + 1)
	options.about_to_popup.connect(_update_register_options)
	options.id_pressed.connect(_on_register_options_id_pressed)

	_fill_menu(
		clip_menu,
		{
			ClipOption.ADD: "Add clip",
			ClipOption.DUPLICATE: "Duplicate clip",
			ClipOption.REMOVE: "Remove clip",
			ClipOption.MOVE_LEFT: "Move clip left",
			ClipOption.MOVE_RIGHT: "Move clip right",
			ClipOption.PROPERTIES: "Clip properties",
		}
	)
	clip_menu.id_pressed.connect(_on_clip_menu_id_pressed)
	_fill_menu(
		layer_menu,
		{
			LayerOption.ADD: "Add layer",
			LayerOption.ADD_GROUP: "Add group",
			LayerOption.DUPLICATE: "Duplicate layers",
			LayerOption.REMOVE: "Remove layers",
		}
	)
	layer_menu.add_separator()
	layer_menu.add_check_item("Show layer", LayerOption.VISIBLE)
	layer_menu.add_check_item("Empty cells show the previous part", LayerOption.INHERIT)
	for color_name in AssetPanel.LABEL_COLORS:
		var icon_image := Image.create_empty(12, 12, false, Image.FORMAT_RGBA8)
		icon_image.fill(AssetPanel.LABEL_COLORS[color_name])
		label_menu.add_icon_item(ImageTexture.create_from_image(icon_image), color_name)
	label_menu.id_pressed.connect(
		func(id: int): _set_layer_properties(&"label_color", AssetPanel.LABEL_COLORS.values()[id])
	)
	layer_menu.add_submenu_node_item("Label color", label_menu, LayerOption.LABEL_COLOR)
	layer_menu.add_item("Layer properties", LayerOption.PROPERTIES)
	layer_menu.id_pressed.connect(_on_layer_menu_id_pressed)
	_fill_menu(
		frame_menu,
		{
			FrameOption.ADD: "Add frame",
			FrameOption.DUPLICATE: "Duplicate frames",
			FrameOption.REMOVE: "Remove frames",
			FrameOption.DURATION: "Change the duration",
			FrameOption.ADD_TAG: "Add tag",
		}
	)
	frame_menu.add_check_item("Include in the animation", FrameOption.INCLUDE)
	frame_menu.id_pressed.connect(_on_frame_menu_id_pressed)
	_fill_menu(tag_menu, {0: "Tag properties", 1: "Remove tag"})
	tag_menu.id_pressed.connect(_on_tag_menu_id_pressed)
	_fill_menu(
		part_menu,
		{
			PartOption.EDIT_SOURCE: "Edit the source image",
			PartOption.COPY: "Copy parts",
			PartOption.PASTE: "Paste parts",
			PartOption.INSERT: "Insert parts as new frames",
			PartOption.APPEND: "Paste parts at the end",
			PartOption.REMOVE: "Remove parts",
			PartOption.IMPORT_AREAS: "Register the next areas…",
			PartOption.IMPORT_FRAMES: "Register the next frames…",
			PartOption.PROPERTIES: "Part properties",
		}
	)
	part_menu.id_pressed.connect(_on_part_menu_id_pressed)


func _fill_menu(menu: PopupMenu, items: Dictionary) -> void:
	for id: int in items:
		menu.add_item(items[id], id)
	add_child(menu)


func _setup_dialogs() -> void:
	for text: String in ["Top left", "Center", "Bottom center"]:
		pivot_button.add_item(text)
	for text: String in ["Forward", "Backwards", "Ping-Pong", "Ping-Pong, backwards first"]:
		play_order_button.add_item(text)
	duration_slider.min_value = 0.01
	duration_slider.max_value = 10
	duration_slider.step = 0.01
	duration_slider.allow_greater = true
	duration_slider.suffix = "x"
	_setup_dialog(
		clip_dialog,
		"Clip properties",
		{
			"Name:": clip_name_edit,
			"Size:": clip_size_slider,
			"Pivot:": pivot_button,
			"Play order:": play_order_button,
			"Duration:": duration_slider,
		}
	)
	clip_dialog.register_text_enter(clip_name_edit)
	clip_dialog.confirmed.connect(_on_clip_dialog_confirmed)
	_setup_dialog(layer_dialog, "Layer properties", {"Name:": layer_name_edit})
	layer_dialog.register_text_enter(layer_name_edit)
	layer_dialog.confirmed.connect(
		func(): _sprites.set_layer_property(_edited_layer, &"name", layer_name_edit.text)
	)
	fixed_size_slider.value = registration.fixed_size
	_setup_dialog(size_dialog, "Size of the parts", {"Size:": fixed_size_slider})
	size_dialog.confirmed.connect(
		func():
			registration.fixed_size = fixed_size_slider.value
			registration.size_mode = PartRegistration.SizeMode.FIXED
	)
	import_slider.min_value = 1
	import_slider.max_value = 64
	import_slider.allow_greater = true
	_setup_dialog(import_dialog, "Register parts", {"Number of parts:": import_slider})
	import_dialog.confirmed.connect(
		func():
			if import_dialog.get_meta(&"frames"):
				_sprites.import_next_frames(int(import_slider.value))
			else:
				_sprites.import_next_areas(int(import_slider.value))
	)


func _setup_dialog(dialog: ConfirmationDialog, title: String, rows: Dictionary) -> void:
	dialog.title = title
	var container := GridContainer.new()
	container.columns = 2
	for text: String in rows:
		var label := Label.new()
		label.text = text
		container.add_child(label)
		var control: Control = rows[text]
		control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if control is not ValueSliderV2:
			control.custom_minimum_size = Vector2(200, 24)
		container.add_child(control)
	dialog.add_child(container)
	dialog.visibility_changed.connect(func(): Global.dialog_open(dialog.visible))
	add_child(dialog)


func update_view() -> void:
	if tab_bar.tab_count != _sprites.clips.size():
		tab_bar.clear_tabs()
		for clip in _sprites.clips:
			tab_bar.add_tab(clip.name)
	for i in _sprites.clips.size():
		tab_bar.set_tab_title(i, _sprites.clips[i].name)
	tab_bar.current_tab = _sprites.current_index
	grid.refresh()
	grid.ensure_current_cell_visible()


func _show_new_clip_dialog() -> void:
	_show_clip_dialog(true)


func _show_clip_dialog(is_new := false) -> void:
	_is_new_clip = is_new
	var clip := _sprites.get_current()
	clip_dialog.title = "Add clip" if is_new else "Clip properties"
	clip_name_edit.text = _get_unused_clip_name() if is_new else clip.name
	clip_size_slider.value = clip.size
	pivot_button.selected = clip.pivot
	play_order_button.selected = Motion.PlayOrder.FORWARD if is_new else clip.play_order
	duration_slider.value = 1.0 if is_new else clip.duration_scale
	clip_dialog.popup_centered_clamped(Vector2i(340, 0))
	clip_name_edit.grab_focus()
	clip_name_edit.select_all()


func _get_unused_clip_name() -> String:
	var names := _sprites.clips.map(func(clip: SpriteClip): return clip.name)
	var number := 1
	while tr("Clip %s") % number in names:
		number += 1
	return tr("Clip %s") % number


func _show_layer_dialog(layer: SpriteLayer) -> void:
	_edited_layer = layer
	layer_name_edit.text = layer.name
	layer_dialog.popup_centered_clamped(Vector2i(300, 0))
	layer_name_edit.grab_focus()
	layer_name_edit.select_all()


func _show_import_dialog(frames: bool) -> void:
	import_dialog.set_meta(&"frames", frames)
	import_dialog.popup_centered_clamped(Vector2i(340, 0))


func _show_layer_menu() -> void:
	var clip := _sprites.get_current()
	var layer := clip.layers[clip.current_layer]
	var index := layer_menu.get_item_index(LayerOption.INHERIT)
	layer_menu.set_item_checked(index, layer.inherits_parts)
	layer_menu.set_item_disabled(index, layer.is_group)
	layer_menu.set_item_checked(layer_menu.get_item_index(LayerOption.VISIBLE), layer.visible)
	_popup_menu(layer_menu)


func _show_frame_menu() -> void:
	var clip := _sprites.get_current()
	var has_frames := not clip.frames.is_empty()
	for option: int in FrameOption.values():
		var index := frame_menu.get_item_index(option)
		frame_menu.set_item_disabled(index, option != FrameOption.ADD and not has_frames)
	frame_menu.set_item_checked(
		frame_menu.get_item_index(FrameOption.INCLUDE),
		has_frames and clip.frames[clip.current_frame].is_included
	)
	_popup_menu(frame_menu)


func _show_tag_menu(tag: SpriteTag) -> void:
	_menu_tag = tag
	_popup_menu(tag_menu)


func _show_part_menu() -> void:
	var clip := _sprites.get_current()
	var has_parts := not clip.get_selected_parts().is_empty()
	var has_current := clip.get_part(clip.current_frame, clip.layers[clip.current_layer]) != null
	for option: int in PartOption.values():
		var is_enabled := has_parts
		if option in [PartOption.PASTE, PartOption.INSERT, PartOption.APPEND]:
			is_enabled = _sprites.can_paste()
		elif option >= PartOption.IMPORT_AREAS:
			is_enabled = has_current
		if option == PartOption.EDIT_SOURCE:
			var part := _get_current_part()
			is_enabled = part != null and part.has_source(Global.current_project.file)
		part_menu.set_item_disabled(part_menu.get_item_index(option), not is_enabled)
	_popup_menu(part_menu)


func _popup_menu(menu: PopupMenu) -> void:
	menu.popup_on_parent(Rect2(get_global_mouse_position(), Vector2.ONE))


func _set_layer_properties(property: StringName, value: Variant) -> void:
	var clip := _sprites.get_current()
	_sprites.edit(
		"Change layer properties",
		func():
			for index in clip.selected_layers:
				clip.layers[index].set(property, value)
	)


func _update_register_options() -> void:
	var options := register_options.get_popup()
	for i in PartRegistration.SizeMode.size():
		options.set_item_checked(options.get_item_index(i), i == registration.size_mode)
	for i in SpriteClips.RegisterOrder.size():
		options.set_item_checked(
			options.get_item_index(REGISTER_ORDER_ID + i), i == _sprites.register_order
		)
	var clip := _sprites.get_current()
	var has_part := clip.get_part(clip.current_frame, clip.layers[clip.current_layer]) != null
	for i in 2:
		options.set_item_disabled(options.get_item_index(IMPORT_ID + i), not has_part)


func _on_register_options_id_pressed(id: int) -> void:
	if id >= IMPORT_ID:
		_show_import_dialog(id == IMPORT_ID + 1)
	elif id >= REGISTER_ORDER_ID:
		_sprites.register_order = (id - REGISTER_ORDER_ID) as SpriteClips.RegisterOrder
	elif id == PartRegistration.SizeMode.FIXED:
		size_dialog.popup_centered_clamped(Vector2i(300, 0))
	else:
		registration.size_mode = id as PartRegistration.SizeMode


func _on_size_button_id_pressed(id: int) -> void:
	if id == 0:
		clip_size_dialog.open(_sprites)
	else:
		_sprites.fit_clip_to_parts()


func _on_clip_menu_id_pressed(id: int) -> void:
	var index := _sprites.current_index
	match id:
		ClipOption.ADD:
			_show_new_clip_dialog()
		ClipOption.DUPLICATE:
			var copy := _sprites.get_current().duplicate()
			copy.name += " (2)"
			_sprites.add_clip(copy, index + 1, "Duplicate clip")
		ClipOption.REMOVE:
			_sprites.remove_clip(index)
		ClipOption.MOVE_LEFT:
			_sprites.move_clip(index, index - 1)
		ClipOption.MOVE_RIGHT:
			_sprites.move_clip(index, index + 1)
		ClipOption.PROPERTIES:
			_show_clip_dialog()


func _on_layer_menu_id_pressed(id: int) -> void:
	var clip := _sprites.get_current()
	var layer := clip.layers[clip.current_layer]
	match id:
		LayerOption.ADD:
			_sprites.add_layer()
		LayerOption.ADD_GROUP:
			_sprites.add_layer(true)
		LayerOption.DUPLICATE:
			_sprites.duplicate_layers()
		LayerOption.REMOVE:
			_sprites.remove_layers()
		LayerOption.INHERIT:
			_set_layer_properties(&"inherits_parts", not layer.inherits_parts)
		LayerOption.VISIBLE:
			_set_layer_properties(&"visible", not layer.visible)
		LayerOption.PROPERTIES:
			_show_layer_dialog(layer)


func _on_frame_menu_id_pressed(id: int) -> void:
	var clip := _sprites.get_current()
	match id:
		FrameOption.ADD:
			_sprites.add_frame()
		FrameOption.DUPLICATE:
			_sprites.duplicate_frames()
		FrameOption.REMOVE:
			_sprites.remove_frames()
		FrameOption.INCLUDE:
			var is_included := clip.frames[clip.current_frame].is_included
			_sprites.set_frame_property(&"is_included", not is_included)
		FrameOption.DURATION:
			grid.edit_duration(clip.current_frame)
		FrameOption.ADD_TAG:
			tag_dialog.open_new(_sprites)


func _on_tag_menu_id_pressed(id: int) -> void:
	if id == 0:
		tag_dialog.open(_sprites, _menu_tag)
	else:
		_sprites.remove_tag(_menu_tag)


func _on_part_menu_id_pressed(id: int) -> void:
	match id:
		PartOption.COPY:
			_sprites.copy_parts()
		PartOption.PASTE:
			_sprites.paste_parts(SpriteClips.PasteMode.REPLACE)
		PartOption.INSERT:
			_sprites.paste_parts(SpriteClips.PasteMode.INSERT)
		PartOption.APPEND:
			_sprites.paste_parts(SpriteClips.PasteMode.APPEND)
		PartOption.REMOVE:
			_sprites.remove_parts()
		PartOption.IMPORT_AREAS:
			_show_import_dialog(false)
		PartOption.IMPORT_FRAMES:
			_show_import_dialog(true)
		PartOption.PROPERTIES:
			source_dialog.open(_sprites)
		PartOption.EDIT_SOURCE:
			edit_source()


## Shows the frame that the current part comes from on the canvas.
func edit_source() -> void:
	var part := _get_current_part()
	var file := Global.current_project.file
	if part == null or not part.has_source(file):
		return
	Global.transform_content_confirmed.emit()
	file.set_active_asset(part.asset)
	part.asset.selected_cels.clear()
	part.asset.change_cel(part.asset.frames.find(part.frame))


## Returns the part that can be seen in the current cell, even if it belongs to a previous frame.
func _get_current_part() -> SpritePart:
	var clip := _sprites.get_current()
	return clip.get_part(clip.current_frame, clip.layers[clip.current_layer], true)


func _on_clip_dialog_confirmed() -> void:
	var clip := _sprites.get_current()
	var set_properties := func(target: SpriteClip):
		target.name = clip_name_edit.text
		target.size = clip_size_slider.value
		target.pivot = pivot_button.selected as SpriteClip.Pivot
		target.play_order = play_order_button.selected as Motion.PlayOrder
		target.duration_scale = duration_slider.value
	if _is_new_clip:
		var new_clip := _sprites.create_clip("")
		set_properties.call(new_clip)
		_sprites.add_clip(new_clip, _sprites.current_index + 1)
	else:
		_sprites.edit("Change clip properties", set_properties.bind(clip))


func _on_tab_rmb_clicked(tab: int) -> void:
	_sprites.select_clip(tab)
	clip_menu.set_item_disabled(
		clip_menu.get_item_index(ClipOption.REMOVE), _sprites.clips.size() == 1
	)
	clip_menu.set_item_disabled(clip_menu.get_item_index(ClipOption.MOVE_LEFT), tab == 0)
	clip_menu.set_item_disabled(
		clip_menu.get_item_index(ClipOption.MOVE_RIGHT), tab == _sprites.clips.size() - 1
	)
	_popup_menu(clip_menu)


func _on_tab_bar_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.double_click:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_show_clip_dialog()


func _on_grid_gui_input(event: InputEvent) -> void:
	if event is not InputEventKey or not event.pressed or grid.duration_edit.visible:
		return
	if event.keycode in [KEY_DELETE, KEY_BACKSPACE]:
		_sprites.remove_parts()
	elif event.is_command_or_control_pressed() and event.keycode == KEY_C:
		_sprites.copy_parts()
	elif event.is_command_or_control_pressed() and event.keycode == KEY_V:
		_sprites.paste_parts(SpriteClips.PasteMode.REPLACE)
	else:
		return
	grid.accept_event()


func _on_project_switched() -> void:
	var new_sprites := Global.current_project.file.sprites
	if new_sprites == _sprites:
		return
	if _sprites:
		_sprites.changed.disconnect(update_view)
	_sprites = new_sprites
	_sprites.changed.connect(update_view)
	grid.set_sprites(_sprites)
	update_view()


func _on_visibility_changed() -> void:
	if not is_visible_in_tree():
		registration.is_active = false
