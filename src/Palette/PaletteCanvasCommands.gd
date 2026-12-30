class_name PaletteCanvasCommands
extends Node
## Makes palettes out of the colors that the visible layers of the current frame use.
## Has to be a child of the palette panel.

enum MenuId { ADD = 100011, REPLACE }

var _is_busy := false


func fill_menu(menu: PopupMenu) -> void:
	menu.add_item("Create a new palette with the canvas colors", MenuId.ADD)
	menu.add_item("Replace with canvas colors", MenuId.REPLACE)


func press_menu_item(id: int) -> void:
	start(id == MenuId.REPLACE)


## Collects the colors without blocking the interface, and asks if there are too many of them.
func start(is_replacing: bool) -> void:
	if _is_busy or not is_instance_valid(Palettes.current_palette):
		return
	_is_busy = true
	Global.transform_content_confirmed.emit()
	var project := Global.current_project
	var images := CanvasColors.get_visible_images(project, project.frames[project.current_frame])
	var counts: Dictionary[int, int] = {}
	await _run(func(): counts.merge(CanvasColors.count(images)))
	if counts.is_empty():
		_is_busy = false
		Global.popup_error(tr("There are no colors in the visible layers of this frame."))
		return
	if counts.size() > CanvasColors.MAX_COLORS:
		_ask(counts, is_replacing, project)
		return
	await _finish(counts, is_replacing, project)


func _finish(counts: Dictionary[int, int], is_replacing: bool, project: Project) -> void:
	var results: Array[PackedColorArray] = []
	await _run(func(): results.append(CanvasColors.sort(counts)))
	_is_busy = false
	# Another file may have been opened in the meantime.
	if project != Global.current_project or not is_instance_valid(Palettes.current_palette):
		return
	if is_replacing:
		Palettes.editor.replace_with_canvas_colors(results[0])
	else:
		Palettes.add_canvas_palette(results[0])


func _run(action: Callable) -> void:
	var task := WorkerThreadPool.add_task(action)
	while not WorkerThreadPool.is_task_completed(task):
		await Palettes.get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(task)


func _ask(counts: Dictionary[int, int], is_replacing: bool, project: Project) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = (
		"Replace with canvas colors"
		if is_replacing
		else "Create a new palette with the canvas colors"
	)
	dialog.ok_button_text = "Reduce to 256 colors"
	dialog.dialog_autowrap = true
	dialog.dialog_text = (
		tr("The visible layers have %s colors. Similar colors can be merged into 256 colors.")
		% counts.size()
	)
	dialog.confirmed.connect(_finish.bind(counts, is_replacing, project))
	dialog.canceled.connect(func(): _is_busy = false)
	dialog.visibility_changed.connect(
		func():
			if not dialog.visible:
				Global.dialog_open(false)
				dialog.queue_free()
	)
	get_parent().add_child(dialog)  # Only children of controls get their theme.
	dialog.popup_centered_clamped(Vector2i(360, 0))
	Global.dialog_open(true)
