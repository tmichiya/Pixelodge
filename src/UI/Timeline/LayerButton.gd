class_name LayerButton
extends HBoxContainer

enum MenuOptions { PROPERTIES, MASK, FLATTEN, FLATTEN_VISIBLE, MERGE_DOWN, REMOVE, DUPLICATE = 7 }

const CLIPPING_MASK_ICON := preload("res://assets/graphics/layers/clipping_mask.svg")
const MASK_SHOW_ICON := preload("res://assets/graphics/layers/mask_show.svg")
const MASK_HIDE_ICON := preload("res://assets/graphics/layers/mask_hide.svg")
const HIERARCHY_DEPTH_PIXEL_SHIFT := 24
## The width of the line that shows whether the layer is a group.
const TYPE_LINE_WIDTH := 3.0
const GROUP_LINE_GAP := 6.0
## The name can be edited above the frames if there is less space for it.
const SMALLEST_EDIT_WIDTH := 160.0
const EDIT_MARGIN := 24.0
const ARRAY_TEXTURE_TYPES: Array[Texture2D] = [
	preload("res://assets/graphics/layers/type_icons/layer_pixel.svg"),
	preload("res://assets/graphics/layers/type_icons/layer_group.svg"),
	preload("res://assets/graphics/layers/type_icons/layer_3d.svg"),
	preload("res://assets/graphics/layers/type_icons/layer_tilemap.svg"),
	preload("res://assets/graphics/layers/type_icons/layer_sound.svg")
]

var layer_index := 0:
	set(value):
		layer_index = value
		if is_instance_valid(main_button):
			main_button.layer_index = value
		if is_instance_valid(hierarchy_spacer):
			hierarchy_spacer.layer_index = value
var button_pressed := false:
	set(value):
		button_pressed = value
		main_button.button_pressed = value
	get:
		return main_button.button_pressed
var animation_running := false
var audio_playing_at_frame := 0
var audio_player: AudioStreamPlayer

var _has_mask := false
var _has_effects := false
var _old_camera_auto_release_gui_focus: bool
@onready var properties: AcceptDialog = Global.control.find_child("LayerProperties")
@onready var main_button: Button = %LayerMainButton
@onready var expand_button: BaseButton = %ExpandButton
@onready var visibility_button: BaseButton = %VisibilityButton
@onready var lock_button: BaseButton = %LockButton
@onready var label: Label = %LayerNameLabel
@onready var line_edit: LineEdit = %LayerNameLineEdit
@onready var hierarchy_spacer: Control = %LayerHierarchyIndicator
@onready var layer_fx_texture_rect: TextureRect = %LayerFXTextureRect
@onready var layer_type_texture_rect: TextureRect = %LayerTypeTextureRect
@onready var layer_ui_color: ColorRect = $LayerMainButton/LayerUIColor
@onready var linked_button: BaseButton = %LinkButton
@onready var clipping_mask_icon: TextureRect = %ClippingMask
@onready var popup_menu: PopupMenu = $PopupMenu


func _ready() -> void:
	if DisplayServer.is_touchscreen_available():
		mouse_filter = Control.MOUSE_FILTER_PASS
	main_button.layer_index = layer_index
	main_button.hierarchy_depth_pixel_shift = HIERARCHY_DEPTH_PIXEL_SHIFT
	hierarchy_spacer.hierarchy_depth_pixel_shift = HIERARCHY_DEPTH_PIXEL_SHIFT
	Global.cel_switched.connect(_on_cel_switched)
	var layer := Global.current_project.layers[layer_index]
	layer.name_changed.connect(
		func():
			label.text = layer.name
			line_edit.text = layer.name
			update_space()
	)
	layer.visibility_changed.connect(_on_layer_visibility_changed)
	layer.locked_changed.connect(update_buttons)
	layer.ui_color_changed.connect(func(): layer_ui_color.color = layer.get_ui_color())
	for ancestor in layer.get_ancestors():
		ancestor.ui_color_changed.connect(func(): layer_ui_color.color = layer.get_ui_color())
	if layer is PixelLayer:
		linked_button.visible = true
	elif layer is GroupLayer:
		expand_button.visible = true
	elif layer is AudioLayer:
		audio_player = AudioStreamPlayer.new()
		audio_player.stream = layer.audio
		layer.audio_changed.connect(func(): audio_player.stream = layer.audio)
		add_child(audio_player)
		Global.animation_timeline.animation_started.connect(_on_animation_started)
		Global.animation_timeline.animation_looped.connect(_on_animation_looped)
		Global.animation_timeline.animation_finished.connect(_on_animation_finished)
	custom_minimum_size.y = Global.animation_timeline.cel_size
	label.text = layer.name
	line_edit.text = layer.name
	layer_ui_color.color = layer.get_ui_color()
	_has_effects = layer.effects.size() > 0
	layer_type_texture_rect.texture = ARRAY_TEXTURE_TYPES[layer.get_layer_type()]
	layer.effect_added.connect(_on_effects_changed)
	layer.effect_removed.connect(_on_effects_changed)
	for child in $HBoxContainer.get_children():
		if not child is Button:
			continue
		var texture := child.get_child(0)
		if not texture is TextureRect:
			continue
		texture.modulate = Global.modulate_icon_color
	clipping_mask_icon.modulate = Global.modulate_icon_color
	# Visualize how deep into the hierarchy the layer is
	var mask_index := popup_menu.get_item_index(MenuOptions.MASK)
	if LayerMaskMenu.can_have_mask(layer):
		popup_menu.set_item_submenu_node(mask_index, LayerMaskMenu.new(_get_layers_to_change))
	else:
		popup_menu.remove_item(mask_index)
	hierarchy_spacer.layer_index = layer_index
	main_button.resized.connect(update_space)
	Global.animation_timeline.layer_column.names_toggled.connect(update_space)
	update_buttons()


func _draw() -> void:
	var layers := Global.current_project.layers
	if layer_index >= layers.size():
		return
	var is_group := layers[layer_index] is GroupLayer
	var color := DesignColors.get_color(&"folder" if is_group else &"selected")
	var rect := Rect2(0.0, 1.0, TYPE_LINE_WIDTH, size.y - 2.0)
	if not is_group:
		draw_rect(rect, color)
		return
	# The line of groups is interrupted, so that not only the color is different.
	rect.size.y = floorf((rect.size.y - GROUP_LINE_GAP) / 2)
	draw_rect(rect, color)
	rect.position.y = size.y - 1.0 - rect.size.y
	draw_rect(rect, color)


## Shows what there is space for. The name is cut off first, then follow the lines that show in
## which groups the layer is, and the marks. The icon of the type is always shown.
func update_space() -> void:
	var container := layer_type_texture_rect.get_parent() as Control
	var separation := container.get_theme_constant(&"separation")
	var space := main_button.size.x - layer_type_texture_rect.get_combined_minimum_size().x
	space -= (container.get_child(-1) as Control).custom_minimum_size.x + separation
	for mark: TextureRect in [clipping_mask_icon, layer_fx_texture_rect]:
		var mark_width := mark.get_combined_minimum_size().x + separation
		var is_needed := _has_mask if mark == clipping_mask_icon else _has_effects
		mark.visible = is_needed and mark_width <= space
		if mark.visible:
			space -= mark_width
	space -= separation
	hierarchy_spacer.visible = space >= 0.0
	hierarchy_spacer.custom_minimum_size.x = clampf(space, 0.0, hierarchy_spacer.full_width)
	space -= hierarchy_spacer.custom_minimum_size.x + separation
	var is_editing := line_edit.visible
	label.visible = _shows_names() and space > 0.0 and not is_editing
	var text_width := _get_text_width(label.get_theme_font(&"font"), label)
	main_button.tooltip_text = "" if label.visible and text_width <= space else label.text


func _shows_names() -> bool:
	return Global.animation_timeline.layer_column.shows_names


func _get_text_width(font: Font, control: Control) -> float:
	var font_size := control.get_theme_font_size(&"font_size")
	return font.get_string_size(control.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x


func _on_effects_changed(_effect: LayerEffect) -> void:
	_has_effects = Global.current_project.layers[layer_index].effects.size() > 0
	update_space()


func _on_cel_switched() -> void:
	z_index = 1 if button_pressed else 0
	var project := Global.current_project
	var layer := project.layers[layer_index]
	if layer is AudioLayer:
		if not is_instance_valid(audio_player):
			return
		if not layer.is_visible_in_hierarchy():
			audio_player.stop()
			return
		if animation_running:
			var current_frame := project.current_frame
			if (
				current_frame == layer.playback_frame
				or (current_frame == 0 and layer.playback_frame < 0)
				## True when switching cels while the animation is running
				or current_frame != audio_playing_at_frame + 1
			):
				_play_audio(false)
			audio_playing_at_frame = current_frame
		else:
			_play_audio(true)


func _on_layer_visibility_changed() -> void:
	update_buttons()
	var layer := Global.current_project.layers[layer_index]
	if layer is AudioLayer:
		_play_audio(not animation_running)


func _on_animation_started(_dir: bool) -> void:
	animation_running = true
	_play_audio(false)


func _on_animation_looped() -> void:
	var layer := Global.current_project.layers[layer_index]
	if layer is AudioLayer:
		if layer.playback_frame > 0 or not layer.is_visible_in_hierarchy():
			if is_instance_valid(audio_player):
				audio_player.stop()


func _on_animation_finished() -> void:
	animation_running = false
	if is_instance_valid(audio_player):
		audio_player.stop()


func _play_audio(single_frame: bool) -> void:
	if not is_instance_valid(audio_player):
		return
	var project := Global.current_project
	var layer := project.layers[layer_index] as AudioLayer
	if not layer.is_visible_in_hierarchy():
		return
	var audio_length := layer.get_audio_length()
	var frame := project.frames[project.current_frame]
	var frame_pos := frame.position_in_seconds(project, layer.playback_frame)
	if frame_pos >= 0 and frame_pos < audio_length:
		# This also changes the pitch, but the sound stays in time with the frames.
		audio_player.pitch_scale = 1.0 if single_frame else PlaybackSpeedMenu.speed
		audio_player.play(frame_pos)
		audio_playing_at_frame = project.current_frame
		if single_frame:
			var timer := get_tree().create_timer(frame.get_duration_in_seconds(project.fps))
			timer.timeout.connect(func(): audio_player.stop())
	else:
		audio_player.stop()


func update_buttons() -> void:
	var layer := Global.current_project.layers[layer_index]
	if layer is GroupLayer:
		if layer.expanded:
			Global.change_button_texturerect(expand_button.get_child(0), "group_expanded.svg")
		else:
			Global.change_button_texturerect(expand_button.get_child(0), "group_collapsed.svg")

	if layer.visible:
		Global.change_button_texturerect(visibility_button.get_child(0), "layer_visible.svg")
	else:
		Global.change_button_texturerect(visibility_button.get_child(0), "layer_invisible.svg")

	if layer.locked:
		Global.change_button_texturerect(lock_button.get_child(0), "lock.svg")
	else:
		Global.change_button_texturerect(lock_button.get_child(0), "unlock.svg")

	if linked_button:
		if layer.new_cels_linked:  # If new layers will be linked
			Global.change_button_texturerect(linked_button.get_child(0), "linked_layer.svg")
		else:
			Global.change_button_texturerect(linked_button.get_child(0), "unlinked_layer.svg")

	visibility_button.modulate.a = 1
	lock_button.modulate.a = 1
	_update_mask_ui()
	if is_instance_valid(layer.parent):
		if not layer.parent.is_visible_in_hierarchy():
			visibility_button.modulate.a = 0.33
		if layer.parent.is_locked_in_hierarchy():
			lock_button.modulate.a = 0.33


## When pressing a button, change the appearance of other layers (ie: expand or visible)
func _update_buttons_all_layers() -> void:
	Global.animation_timeline.update_layer_expanded_status()
	Global.animation_timeline.update_global_layer_buttons()


func _exit_tree() -> void:
	if line_edit.visible:
		_hide_rename_edit()


func _input(event: InputEvent) -> void:
	if line_edit.visible and _is_press_outside(event):
		# The event is not handled here, so that what is pressed still reacts to it.
		_save_layer_name(line_edit.text)
		return
	if (
		Input.is_action_just_pressed(&"rename_layer")
		and not Global.is_writing_text()
		and layer_index == Global.current_project.current_layer
		and line_edit.visible == false
	):
		_show_rename_edit()
	elif (
		(event.is_action_released(&"ui_accept") or event.is_action_released(&"ui_cancel"))
		and line_edit.visible
		and event.keycode != KEY_SPACE
	):
		_save_layer_name(line_edit.text)


func _on_layer_main_button_pressed() -> void:
	var project := Global.current_project
	Global.transform_content_confirmed.emit()
	var prev_curr_layer := project.current_layer
	if Input.is_action_pressed(&"shift"):
		var layer_diff_sign := signi(layer_index - prev_curr_layer)
		if layer_diff_sign == 0:
			layer_diff_sign = 1
		for i in range(0, project.frames.size()):
			for j in range(prev_curr_layer, layer_index + layer_diff_sign, layer_diff_sign):
				var frame_layer := [i, j]
				if !project.selected_cels.has(frame_layer):
					project.selected_cels.append(frame_layer)
		project.change_cel(-1, layer_index)
	elif Global.is_ctrl_or_cmd_pressed():
		for i in range(0, project.frames.size()):
			var frame_layer := [i, layer_index]
			if !project.selected_cels.has(frame_layer):
				project.selected_cels.append(frame_layer)
		project.change_cel(-1, layer_index)
	else:  # If the button is pressed without Shift or Control
		_select_current_layer()


func _on_main_button_gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		if event.double_click:
			_show_rename_edit()

	elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		_update_popup_menu()
		PopupPlace.open_at_mouse(popup_menu, self)


func _on_layer_name_line_edit_focus_exited() -> void:
	_save_layer_name(line_edit.text)


## Pressing anything besides the text field confirms the name, even if it does not take the focus.
func _is_press_outside(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		var buttons := [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]
		if not event.pressed or not event.button_index in buttons:
			return false
	elif not (event is InputEventScreenTouch and event.pressed):
		return false
	var local_event := line_edit.make_input_local(event)
	return not Rect2(Vector2.ZERO, line_edit.size).has_point(local_event.position)


## Other windows get the events of the mouse themselves.
func _on_window_focus_exited() -> void:
	# The menu of the text field takes the focus too.
	if line_edit.visible and not line_edit.is_menu_visible():
		_save_layer_name(line_edit.text)


func _show_rename_edit() -> void:
	if line_edit.visible:
		return
	# Temporarily disable gui focus release mechanism when renaming layer.
	_old_camera_auto_release_gui_focus = Global.camera.auto_release_gui_focus
	Global.camera.auto_release_gui_focus = false
	var has_space := label.visible and label.size.x >= _get_edit_width()
	label.visible = false
	line_edit.visible = true
	if not has_space:
		line_edit.top_level = true
		line_edit.z_index = 1
		get_tree().process_frame.connect(_update_edit_rect)
		_update_edit_rect()
	line_edit.editable = true
	line_edit.grab_focus()
	line_edit.select_all()
	line_edit.caret_column = line_edit.text.length()
	get_window().focus_exited.connect(_on_window_focus_exited)


## Returns the width that the text field needs for the whole name.
func _get_edit_width() -> float:
	var text_width := _get_text_width(line_edit.get_theme_font(&"font"), line_edit)
	return text_width + EDIT_MARGIN


## Shows the text field above the frames, since the column is too narrow for it.
func _update_edit_rect() -> void:
	var timeline := Global.animation_timeline as Control
	var transform := main_button.get_global_transform()
	var end := timeline.get_global_rect().end.x
	var width := maxf(_get_edit_width(), SMALLEST_EDIT_WIDTH)
	line_edit.size = Vector2(
		minf(width, end - transform.origin.x), line_edit.get_combined_minimum_size().y
	)
	line_edit.global_position = (
		transform.origin + Vector2(0, (main_button.size.y - line_edit.size.y) / 2).floor()
	)


func _hide_rename_edit() -> void:
	if line_edit.top_level:
		get_tree().process_frame.disconnect(_update_edit_rect)
		line_edit.top_level = false
		line_edit.z_index = 0
	Global.camera.auto_release_gui_focus = _old_camera_auto_release_gui_focus
	get_window().focus_exited.disconnect(_on_window_focus_exited)
	line_edit.visible = false
	line_edit.editable = false
	update_space()


func _save_layer_name(new_name: String) -> void:
	# Hiding the text field takes its focus away, which calls this again.
	if not line_edit.visible:
		return
	_hide_rename_edit()
	var project: Project = Global.current_project
	if layer_index >= project.layers.size() or project.layers[layer_index].name == new_name:
		return
	project.undo_redo.create_action("Rename Layer")
	var layer := project.layers[layer_index]
	project.undo_redo.add_do_property(layer, "name", new_name)
	project.undo_redo.add_undo_property(layer, "name", layer.name)
	project.undo_redo.add_do_method(Global.undo_or_redo.bind(false))
	project.undo_redo.add_undo_method(Global.undo_or_redo.bind(true))
	project.undo_redo.commit_action()


func _on_expand_button_pressed() -> void:
	var layer := Global.current_project.layers[layer_index]
	layer.expanded = !layer.expanded
	_update_buttons_all_layers()


func _on_visibility_button_pressed() -> void:
	var project = Global.current_project
	if Global.layer_visibility_undoable:
		project.undo_redo.create_action("Change Layer Visibility")

	Global.transform_content_confirmed.emit()
	var layer := Global.current_project.layers[layer_index]
	if Input.is_key_pressed(KEY_ALT):
		var one_hidden_by_other_layer := false
		for other_layer in Global.current_project.layers:
			if other_layer.hidden_by_other_layer:
				one_hidden_by_other_layer = true
				break
		for other_layer in Global.current_project.layers:
			if other_layer != layer and other_layer not in layer.get_ancestors():
				if Global.layer_visibility_undoable:
					project.undo_redo.add_do_property(
						other_layer, "visible", one_hidden_by_other_layer
					)
					project.undo_redo.add_undo_property(other_layer, "visible", other_layer.visible)
				else:
					other_layer.visible = one_hidden_by_other_layer
			else:
				if Global.layer_visibility_undoable:
					project.undo_redo.add_do_property(other_layer, "visible", true)
					project.undo_redo.add_undo_property(other_layer, "visible", other_layer.visible)
				else:
					other_layer.visible = true

			if Global.layer_visibility_undoable:
				project.undo_redo.add_do_property(
					other_layer, "hidden_by_other_layer", not one_hidden_by_other_layer
				)
				project.undo_redo.add_undo_property(
					other_layer, "hidden_by_other_layer", other_layer.hidden_by_other_layer
				)
			else:
				other_layer.hidden_by_other_layer = not one_hidden_by_other_layer
	else:
		if Global.layer_visibility_undoable:
			project.undo_redo.add_do_property(layer, "visible", not layer.visible)
			project.undo_redo.add_undo_property(layer, "visible", layer.visible)
		else:
			layer.visible = not layer.visible

	if Global.select_layer_on_button_click:
		_select_current_layer()

	if Global.layer_visibility_undoable:
		project.undo_redo.add_do_property(Global.canvas, "update_all_layers", true)
		project.undo_redo.add_undo_property(Global.canvas, "update_all_layers", true)
		project.undo_redo.add_do_method(Global.canvas.queue_redraw)
		project.undo_redo.add_undo_method(Global.canvas.queue_redraw)
		project.undo_redo.add_do_method(_update_buttons_all_layers)
		project.undo_redo.add_undo_method(_update_buttons_all_layers)
		project.undo_redo.add_do_method(Global.undo_or_redo.bind(false))
		project.undo_redo.add_undo_method(Global.undo_or_redo.bind(true))
		project.undo_redo.commit_action()
	else:
		Global.canvas.update_all_layers = true
		Global.canvas.queue_redraw()
		_update_buttons_all_layers()


func _on_lock_button_pressed() -> void:
	var project = Global.current_project
	Global.transform_content_confirmed.emit()
	var layer := Global.current_project.layers[layer_index]

	if Global.layer_locking_undoable:
		project.undo_redo.create_action("Change Layer Locked Status")
		project.undo_redo.add_do_property(layer, "locked", not layer.locked)
		project.undo_redo.add_undo_property(layer, "locked", layer.locked)
	else:
		layer.locked = not layer.locked

	if Global.select_layer_on_button_click:
		_select_current_layer()

	if Global.layer_locking_undoable:
		project.undo_redo.add_do_method(_update_buttons_all_layers)
		project.undo_redo.add_undo_method(_update_buttons_all_layers)
		project.undo_redo.add_do_method(Global.undo_or_redo.bind(false))
		project.undo_redo.add_undo_method(Global.undo_or_redo.bind(true))

		project.undo_redo.commit_action()
	else:
		_update_buttons_all_layers()


func _on_link_button_pressed() -> void:
	Global.transform_content_confirmed.emit()
	var layer := Global.current_project.layers[layer_index]
	if not layer is PixelLayer:
		return
	layer.new_cels_linked = !layer.new_cels_linked
	update_buttons()
	if Global.select_layer_on_button_click:
		_select_current_layer()


func _select_current_layer() -> void:
	Global.current_project.selected_cels.clear()
	var frame_layer := [Global.current_project.current_frame, layer_index]
	if !Global.current_project.selected_cels.has(frame_layer):
		Global.current_project.selected_cels.append(frame_layer)

	Global.current_project.change_cel(-1, layer_index)


func _update_mask_ui() -> void:
	var layer := Global.current_project.layers[layer_index]
	_has_mask = layer.clipping_mask or layer.mask_mode != BaseLayer.MaskModes.NONE
	match layer.mask_mode:
		BaseLayer.MaskModes.SHOW:
			clipping_mask_icon.texture = MASK_SHOW_ICON
		BaseLayer.MaskModes.HIDE:
			clipping_mask_icon.texture = MASK_HIDE_ICON
		_:
			clipping_mask_icon.texture = CLIPPING_MASK_ICON
	update_space()


func _update_popup_menu() -> void:
	var timeline := Global.animation_timeline
	popup_menu.set_item_disabled(
		popup_menu.get_item_index(MenuOptions.MERGE_DOWN), not timeline.can_merge_down(layer_index)
	)
	# The whole image is flattened if a single layer that is not a group is selected.
	var layers := _get_layer_indices()
	var is_whole_image := (
		layers.size() == 1 and Global.current_project.layers[layers[0]] is not GroupLayer
	)
	popup_menu.set_item_text(
		popup_menu.get_item_index(MenuOptions.FLATTEN),
		"Flatten image" if is_whole_image else "Flatten"
	)
	popup_menu.set_item_disabled(
		popup_menu.get_item_index(MenuOptions.REMOVE),
		not timeline.can_remove_layers(_get_layer_indices())
	)


func _on_popup_menu_id_pressed(id: int) -> void:
	if id == MenuOptions.PROPERTIES:
		properties.layer_indices = _get_layer_indices()
		properties.popup_centered_clamped()
	elif id == MenuOptions.FLATTEN:
		var indices := _get_layer_indices()
		Global.animation_timeline.flatten_layers.call_deferred(indices, false)
	elif id == MenuOptions.FLATTEN_VISIBLE:
		var indices := _get_layer_indices()
		Global.animation_timeline.flatten_layers.call_deferred(indices, true)
	elif id == MenuOptions.MERGE_DOWN:
		Global.animation_timeline.merge_down.call_deferred(layer_index)
	elif id == MenuOptions.DUPLICATE:
		Global.animation_timeline.duplicate_layers.call_deferred(_get_layer_indices())
	elif id == MenuOptions.REMOVE:
		Global.animation_timeline.remove_layers.call_deferred(_get_layer_indices())


## Returns the layer of this button first, followed by the other selected ones if it is one of them.
func _get_layers_to_change() -> Array[BaseLayer]:
	var project := Global.current_project
	var layers: Array[BaseLayer] = [project.layers[layer_index]]
	for index in _get_layer_indices():
		if index != layer_index:
			layers.append(project.layers[index])
	return layers


func _get_layer_indices() -> PackedInt32Array:
	var indices := []
	for cel in Global.current_project.selected_cels:
		var l: int = cel[1]
		if not l in indices:
			indices.append(l)
	indices.sort()
	if not layer_index in indices:
		indices = [layer_index]
	return indices
