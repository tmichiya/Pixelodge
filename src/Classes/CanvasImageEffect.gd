class_name CanvasImageEffect
extends ImageEffect
## An image effect that shows its result directly on the canvas, instead of in its dialog.
##
## Nothing of the project changes until the dialog is confirmed, see [member Canvas.preview_images].
## Until then, only the view of the canvas can be changed outside of the dialog.

const SCREEN_MARGIN := 8.0  ## The smallest distance to the edges of the canvas and the window.

var _preview_check_box := CheckBox.new()
var _blockers: Array[CanvasDialogInput] = []
var _is_refresh_queued := false
var _original_frame := -1  ## The frame that was displayed before another one has been previewed.


func _init() -> void:
	exclusive = false  # The canvas has to get the input of the mouse.
	dims_application = false


func _ready() -> void:
	super()
	aspect_ratio_container.visible = false
	_preview_check_box.text = "Preview"
	_preview_check_box.tooltip_text = "Shows the result on the canvas"
	_preview_check_box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_preview_check_box.button_pressed = true
	_preview_check_box.toggled.connect(func(_pressed: bool): update_preview())
	# The options of the effects are added later, but it stays below them.
	$HSplitContainer/VBoxContainer.add_child(_preview_check_box, false, INTERNAL_MODE_BACK)


func _about_to_popup() -> void:
	_preview_check_box.set_pressed_no_signal(true)
	has_been_confirmed = false
	Global.transform_content_confirmed.emit()
	prepare_animator(Global.current_project)
	commit_idx = Global.current_project.current_frame


## The values of an animated effect are different in every frame, so the canvas shows the frame.
func set_and_update_preview_image(frame_idx: int) -> void:
	# The slider also changes while its limits are adapted to the frames.
	if not visible or not animate_panel.preview_slider.visible:
		return
	var project := Global.current_project
	if frame_idx == project.current_frame or frame_idx >= project.frames.size():
		return
	if _original_frame == -1:
		_original_frame = project.current_frame
	project.change_cel(frame_idx)


## Updates the preview once, even if several options change at the same time.
func update_preview() -> void:
	commit_idx = Global.current_project.current_frame
	if _is_refresh_queued or not visible:
		return
	_is_refresh_queued = true
	_refresh_preview.call_deferred()


func display_animate_dialog() -> void:
	super()
	var animate_dialog: Popup = animate_panel.get_parent()
	# The dialog is often at the right side of the window, where the options would not be visible.
	var area := Rect2i(DisplayServer.screen_get_usable_rect(current_screen))
	if animate_dialog.is_embedded():
		area = Rect2i(get_tree().root.get_visible_rect())
	if animate_dialog.position.x + animate_dialog.size.x > area.end.x:
		animate_dialog.size.y = mini(animate_dialog.size.y, 250)
		if position.y + size.y + animate_dialog.size.y <= area.end.y:
			animate_dialog.position = position + Vector2i(0, size.y)
		else:
			animate_dialog.position.x = position.x - animate_dialog.size.x
	animate_dialog.position = animate_dialog.position.clamp(
		area.position, (area.end - animate_dialog.size).max(area.position)
	)


func _refresh_preview() -> void:
	_is_refresh_queued = false
	if not visible:
		return
	var images: Dictionary[PixelCel, ImageExtended] = {}
	if _preview_check_box.button_pressed:
		commit_idx = Global.current_project.current_frame
		for cel in _get_shown_cels():
			var result := ImageExtended.new()
			result.frame_palette = cel.frame_palette
			result.copy_from_custom(_get_preview_image(cel), cel.get_image().is_indexed)
			images[cel] = result
	Global.canvas.preview_images = images


## Returns what [param cel] will look like, with the size of the project.
func _get_preview_image(cel: PixelCel) -> Image:
	var image := Global.current_project.crop_image_to_project_size(cel.get_image(), cel.offset)
	commit_action(image)
	return image


## Returns the cels of the current frame that will change, from the top to the bottom.
## Uses the same conditions as [method ImageEffect._confirmed].
func _get_shown_cels() -> Array[PixelCel]:
	var project := Global.current_project
	var cels: Array[PixelCel] = []
	var layers := project.get_ordered_layers()
	layers.reverse()
	for layer in layers:
		if affect == SELECTED_CELS:
			if [project.current_frame, layer.index] not in project.selected_cels:
				continue
		var cel := project.frames[project.current_frame].cels[layer.index]
		if not cel is PixelCel or not layer.can_layer_get_drawn():
			continue
		if cel is CelTileMap and cel.place_only_mode:
			continue
		cels.append(cel)
	return cels


## Called if the cels that are shown have changed, or the pixels of them that can change.
func _forget_sources() -> void:
	update_preview()


func _on_SelectionCheckBox_toggled(_button_pressed: bool) -> void:
	_forget_sources()


func _on_AffectOptionButton_item_selected(index: int) -> void:
	_show_original_frame()
	super(index)


func _show_original_frame() -> void:
	if _original_frame != -1:
		Global.current_project.change_cel(_original_frame)
	_original_frame = -1


func _visibility_changed() -> void:
	super()
	var canvas := Global.canvas
	canvas.is_locked = visible
	if visible:
		if not Global.cel_switched.is_connected(_forget_sources):
			Global.cel_switched.connect(_forget_sources)
			Global.project_about_to_switch.connect(hide)
		_block_windows()
		_forget_sources()
		_move_beside_picture.call_deferred()
		return
	if Global.cel_switched.is_connected(_forget_sources):
		Global.cel_switched.disconnect(_forget_sources)
		Global.project_about_to_switch.disconnect(hide)
	for blocker in _blockers:
		if is_instance_valid(blocker):
			blocker.queue_free()
	_blockers.clear()
	_forget_sources()
	canvas.preview_images = {}
	_show_original_frame()


## Only the view of the canvas can be changed in the other windows while the dialog is open.
func _block_windows() -> void:
	var windows: Array[Node] = [get_tree().root]
	windows.append_array(get_tree().root.find_children("*", "Window", true, false))
	for window: Window in windows:
		if window == self or is_ancestor_of(window) or window is Popup or not window.visible:
			continue
		var blocker := CanvasDialogInput.new()
		blocker.canvas_clicked.connect(_on_canvas_clicked)
		blocker.escape_pressed.connect(_on_escape_pressed)
		blocker.enter_pressed.connect(func(): get_ok_button().pressed.emit())
		window.add_child(blocker)
		_blockers.append(blocker)


## Meant to be replaced by the inherited scripts.
func _on_canvas_clicked(_point: Vector2i) -> void:
	pass


func _on_escape_pressed() -> void:
	get_cancel_button().pressed.emit()


## Moves the dialog to where it covers as little of the picture as possible.
func _move_beside_picture() -> void:
	if not visible:
		return
	var window := Global.main_viewport.get_window()
	var window_rect := Rect2(Vector2.ZERO, window.get_visible_rect().size)
	var canvas_rect := Global.main_viewport.get_global_rect()
	var dialog_size := Vector2(size)
	var title_height := 0.0
	if is_embedded():
		title_height = get_theme_constant(&"title_height")
	else:
		dialog_size /= window.get_final_transform().get_scale()
	dialog_size.y += title_height
	var picture := _get_picture_rect().intersection(canvas_rect)
	var best_place := Rect2()
	var best_overlap := INF
	for area: Rect2 in [canvas_rect, window_rect]:
		area = area.grow(-SCREEN_MARGIN)
		var free := (area.size - dialog_size).max(Vector2.ZERO)
		# The right side comes first, because it is the closest one to the colors and layers.
		for side: Vector2 in [Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(0, 1)]:
			var place := Rect2(area.position + free * side, dialog_size)
			var overlap := place.intersection(picture).get_area()
			if overlap < best_overlap:
				best_overlap = overlap
				best_place = place
	var start := best_place.position + Vector2(0, title_height)
	position = Vector2i(PopupPlace.get_popup_point(self, window, start).round())


## Returns where the picture is displayed, in the coordinates of the main window.
func _get_picture_rect() -> Rect2:
	var container := Global.main_viewport
	var viewport := container.get_child(0) as SubViewport
	var to_window := container.get_global_transform().scaled_local(
		container.size / Vector2(viewport.size)
	)
	to_window *= viewport.get_final_transform() * viewport.canvas_transform
	return to_window * Rect2(Vector2.ZERO, Global.current_project.size)
