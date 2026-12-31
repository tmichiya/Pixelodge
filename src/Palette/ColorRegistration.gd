class_name ColorRegistration
extends Node
## Adds the colors that are used in the images to the current palette.
##
## While it is enabled for a file, this happens after every stroke and every other change of the
## images. The colors are registered in an action of their own in the undo history, which is always
## undone and redone together with the one before it, see [method is_companion].
## [RegisteredColors] decides where the colors go.
## The registered colors that no image uses any more are removed in the same way.

signal enabled_changed
signal colors_registered(colors: PackedColorArray)
## Emitted when colors could not be removed from the palette, because the images use them.
signal colors_protected(colors: PackedColorArray)
signal no_colors_found
## Emitted when there is no space for another color in indexed mode.
signal limit_reached
## Emitted after colors have been registered or sorted, with the new indices of those that moved.
signal swatches_moved(moves: Dictionary[int, int])

const COMPANION_ACTION := "Register used colors"
const ADD_ACTION := "Add unregistered colors"
const SORT_ACTION := "Sort registered colors"
## If a change makes more colors than this, the user gets asked first.
const MAX_COLORS_WITHOUT_ASKING := 16
## Images that have more pixels than this together are searched in threads.
const MAX_IMMEDIATE_PIXELS := 512 * 512
const MIN_PIXELS_FOR_THREADS := 64 * 64

var dialog: ConfirmationDialog
## If [code]true[/code], a palette is selected because of the undo history.
var _is_undoing := false
var _is_searching := false
## The changes of the action that is currently being made, see [method record_change].
var _changes: Array[ImageChange] = []
var _used_colors: Variant = null
## The palette before colors were added for a stroke in indexed mode, which needs them right away.
var _contents_before_stroke: PaletteColorTools.Result
var _stroke_palette: Palette
var _last_project_id := 0
var _last_palette_id := 0


## The contents of an image, which can be read in a thread. Copying them does not need any memory
## until the image changes.
class Pixels:
	var size: Vector2i
	var has_mipmaps := false
	var format := Image.FORMAT_RGBA8
	var data: PackedByteArray

	func _init(image: Image, dict: Dictionary = {}) -> void:
		has_mipmaps = image.has_mipmaps()
		format = image.get_format()
		size = Vector2i(dict["width"], dict["height"]) if dict.has("width") else image.get_size()
		data = dict["data"] if dict.has("data") else image.get_data()

	## Returns the number of pixels of each color that is not in [param excluded].
	func count_colors(excluded: Dictionary[int, bool]) -> Dictionary[int, int]:
		if size.x == 0 or size.y == 0:
			return {}
		var images: Array[Image] = [
			Image.create_from_data(size.x, size.y, has_mipmaps, format, data)
		]
		var counts := CanvasColors.count(images)
		for color in excluded:
			counts.erase(color)
		return counts

	## Returns the color of every pixel, see [method PaletteColorTools.get_pixel_data].
	func get_colors() -> PackedInt32Array:
		if size.x == 0 or size.y == 0:
			return PackedInt32Array()
		return PaletteColorTools.get_pixel_data(
			Image.create_from_data(size.x, size.y, has_mipmaps, format, data)
		)


class ImageChange:
	var image: ImageExtended
	## This is [code]null[/code] if the image did not exist before.
	var before: Pixels
	var after: Pixels
	var counts: Dictionary[int, int] = {}

	func _init(new_image: ImageExtended, old_pixels: Pixels, new_pixels: Pixels) -> void:
		image = new_image
		before = old_pixels
		after = new_pixels

	func find_colors(excluded: Dictionary[int, bool]) -> void:
		counts = after.count_colors(excluded)
		if not counts.is_empty() and before != null:
			for color in before.count_colors({}):
				counts.erase(color)


func _ready() -> void:
	Global.project_switched.connect(_on_project_switched)
	Palettes.palette_selected.connect(_on_palette_selected)


## Returns [code]true[/code] if an action has registered the colors of the one before it.
static func is_companion(undo_redo: UndoRedo, action_index: int) -> bool:
	if action_index < 0 or action_index >= undo_redo.get_history_count():
		return false
	return undo_redo.get_action_name(action_index) == COMPANION_ACTION


func undo(undo_redo: UndoRedo) -> void:
	_is_undoing = true
	while is_companion(undo_redo, undo_redo.get_current_action()):
		undo_redo.undo()
	undo_redo.undo()
	_is_undoing = false


func redo(undo_redo: UndoRedo) -> void:
	_is_undoing = true
	undo_redo.redo()
	while is_companion(undo_redo, undo_redo.get_current_action() + 1):
		undo_redo.redo()
	_is_undoing = false


func is_enabled(project := Global.current_project) -> bool:
	return is_instance_valid(project) and project.file.registers_used_colors


## Enabling it also asks about the colors that are already in the images.
func set_enabled(value: bool) -> void:
	var file := Global.current_project.file
	if file.registers_used_colors == value:
		return
	Palettes.editor.finish_editing()
	file.registers_used_colors = value
	file.mark_as_changed()
	if value:
		for asset in file.assets:
			_remember_images(asset)
			asset.checks_all_registered_colors = true
	enabled_changed.emit()
	if value:
		add_missing_colors(false)


func set_sort(sort: RegisteredColors.Sort) -> void:
	var project := Global.current_project
	var file := project.file
	var old_sort := file.registered_colors_sort
	var palette := Palettes.current_palette
	if sort == old_sort or not is_instance_valid(palette):
		return
	Palettes.editor.finish_editing()
	var contents := PaletteEditor.create_result(palette)
	var has_registered_colors := contents.colors.values().any(
		func(color: Palette.PaletteColor) -> bool: return color.registered_order > 0
	)
	if has_registered_colors and not Palettes.editor.can_change_indices(project, palette, true):
		return
	var moves := RegisteredColors.arrange(contents, [], sort)
	if moves.is_empty():
		file.registered_colors_sort = sort
		file.mark_as_changed()
		return
	var undo_redo := project.undo_redo
	undo_redo.create_action(SORT_ACTION)
	undo_redo.add_do_property(file, &"registered_colors_sort", sort)
	undo_redo.add_undo_property(file, &"registered_colors_sort", old_sort)
	_add_contents_to_action(
		project, palette, contents, moves, PaletteEditor.create_result(palette), false
	)
	undo_redo.commit_action()


#region Finding colors


## Asks if the colors of all layers and frames that are not in the palette should be added.
func add_missing_colors(notify_if_none := true) -> void:
	if _is_searching or not is_instance_valid(Palettes.current_palette):
		return
	_is_searching = true
	Global.transform_content_confirmed.emit()
	var project := Global.current_project
	var palette := Palettes.current_palette
	var changes: Array[ImageChange] = []
	for asset in project.file.assets:
		if asset.is_indexed():  # All of its colors come from the palette.
			continue
		for image in PaletteColorTools.get_images(asset):
			changes.append(ImageChange.new(image, null, Pixels.new(image)))
	var counts := await _find_colors(changes, _get_palette_colors(palette))
	_is_searching = false
	if project != Global.current_project or palette != Palettes.current_palette:
		return
	if counts.is_empty():
		if notify_if_none:
			no_colors_found.emit()
		return
	var text := tr("The image has %s colors that are not in the palette. Add them to the palette?")
	if await _ask(text, counts.size()):
		await _register_counts(project, palette, counts, false)
	else:
		_ignore_colors(project, counts)


## Searches all changes at the same time, without blocking the interface if they are large.
func _find_colors(
	changes: Array[ImageChange], excluded: Dictionary[int, bool]
) -> Dictionary[int, int]:
	var pixel_count := 0
	for change in changes:
		pixel_count += change.after.size.x * change.after.size.y
	if pixel_count <= MAX_IMMEDIATE_PIXELS:
		for change in changes:
			change.find_colors(excluded)
	else:
		var task := WorkerThreadPool.add_group_task(
			func(i: int) -> void: changes[i].find_colors(excluded), changes.size()
		)
		while not WorkerThreadPool.is_group_task_completed(task):
			await get_tree().process_frame
		WorkerThreadPool.wait_for_group_task_completion(task)
	var counts: Dictionary[int, int] = {}
	for change in changes:
		for color in change.counts:
			counts[color] = counts.get(color, 0) + change.counts[color]
	return counts


func _get_palette_colors(palette: Palette) -> Dictionary[int, bool]:
	var colors: Dictionary[int, bool] = {}
	for index in palette.colors:
		colors[PaletteColorTools.get_stored_color(palette.colors[index].color)] = true
	return colors


## Waits for the answer of the user.
func _ask(text: String, color_count: int) -> bool:
	while is_instance_valid(dialog):
		await get_tree().process_frame
	dialog = ConfirmationDialog.new()
	dialog.title = "Register used colors"
	dialog.dialog_autowrap = true
	dialog.ok_button_text = "Add colors"
	dialog.cancel_button_text = "Don't add"
	if color_count > CanvasColors.MAX_COLORS:
		dialog.ok_button_text = "Reduce to 256 colors"
		text = tr(
			(
				"The image has %s colors that are not in the palette. "
				+ "Merge similar colors into 256 colors, and add them to the palette?"
			)
		)
	dialog.dialog_text = text % color_count
	var answers: Array[bool] = []
	dialog.confirmed.connect(func() -> void: answers.append(true))
	dialog.canceled.connect(func() -> void: answers.append(false))
	Global.control.add_child(dialog)  # Only children of controls get their theme.
	dialog.popup_centered_clamped(Vector2i(360, 0))
	Global.dialog_open(true)
	while answers.is_empty():
		await get_tree().process_frame
	Global.dialog_open(false)
	dialog.queue_free()
	dialog = null
	return answers[0]


## Remembers that the user did not want these colors, until they are used for drawing.
func _ignore_colors(project: Project, counts: Dictionary[int, int]) -> void:
	for color in counts:
		project.ignored_colors[color] = true


func _register_counts(
	project: Project, palette: Palette, counts: Dictionary[int, int], is_companion_action: bool
) -> void:
	var results: Array[PackedColorArray] = []
	if counts.size() <= CanvasColors.MAX_COLORS:
		results.append(CanvasColors.sort(counts))
	else:
		var task := WorkerThreadPool.add_task(func(): results.append(CanvasColors.sort(counts)))
		while not WorkerThreadPool.is_task_completed(task):
			await get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(task)
	if not is_instance_valid(project.undo_redo):
		return
	register(project, palette, results[0], is_companion_action)
	var palette_colors := _get_palette_colors(palette)
	for color in counts:
		if not palette_colors.has(color):
			project.ignored_colors[color] = true


#endregion
#region Changes of the images


## Has to be called before a tool starts to draw with [param colors].
## In indexed mode, only the colors of the palette can be drawn, so they have to be added first.
func prepare_stroke(colors: Variant) -> void:
	cancel_stroke()
	var project := Global.current_project
	var palette := Palettes.current_palette
	if colors == null or not is_enabled(project) or not project.is_indexed():
		return
	var layer := project.layers[project.current_layer]
	if project.get_current_cel() is not PixelCel or not layer.can_layer_get_drawn():
		return
	Palettes.editor.finish_editing()
	var new_colors := _get_new_colors(palette, colors)
	if new_colors.is_empty():
		return
	var old_contents := PaletteEditor.create_result(palette)
	var contents := PaletteEditor.create_result(palette)
	RegisteredColors.arrange(
		contents,
		new_colors,
		project.file.registered_colors_sort,
		false,
		RegisteredColors.MAX_INDEXED_COLORS
	)
	if contents.colors.size() < old_contents.colors.size() + new_colors.size():
		limit_reached.emit()
	if contents.colors.size() == old_contents.colors.size():
		return
	_contents_before_stroke = old_contents
	_stroke_palette = palette
	_replace_contents(palette, contents)


func cancel_stroke() -> void:
	if _contents_before_stroke == null:
		return
	_replace_contents(_stroke_palette, _contents_before_stroke)
	_contents_before_stroke = null


## Has to be called by the tools when they add their action to the undo history.
## If [param colors] is [code]null[/code], all of the colors that are new get registered.
func note_colors(colors: Variant) -> void:
	_used_colors = colors


## Called for every action of the undo history that changes images.
func record_change(project: Project, redo_data: Dictionary, undo_data: Dictionary) -> void:
	if not is_enabled(project):
		return
	for image in redo_data:
		if image is not ImageExtended:
			continue
		var before: Pixels = null
		if undo_data.has(image):
			if undo_data[image]["data"] == redo_data[image]["data"]:
				continue
			before = Pixels.new(image, undo_data[image])
		_changes.append(ImageChange.new(image, before, Pixels.new(image, redo_data[image])))


func on_action_committed(project: Project) -> void:
	var colors = _used_colors
	var changes := _changes
	_used_colors = null
	_changes = []
	if not is_enabled(project):
		return
	var changed_images: Dictionary[ImageExtended, bool] = {}
	for change in changes:
		changed_images[change.image] = true
	var had_images := not project.known_images.is_empty()
	var old_images := project.current_images
	project.current_images = {}
	for cel in project.get_all_pixel_cels():
		var image := cel.get_image()
		project.current_images[image.get_instance_id()] = true
		if project.known_images.has(image.get_instance_id()):
			continue
		project.known_images[image.get_instance_id()] = true
		if had_images and not changed_images.has(image):
			changed_images[image] = true
			changes.append(ImageChange.new(image, null, Pixels.new(image)))
	var has_lost_images := not project.current_images.has_all(old_images.keys())
	if has_lost_images:
		project.checks_all_registered_colors = true
	if colors is PackedColorArray or not changes.is_empty() or has_lost_images:
		_update_palette.call_deferred(project, colors, changes, has_lost_images)


func _update_palette(
	project: Project, colors: Variant, changes: Array[ImageChange], has_lost_images: bool
) -> void:
	if colors is PackedColorArray:
		await _register_stroke(project, colors, not changes.is_empty())
	elif not changes.is_empty() and not project.is_indexed():
		await _register_changes(project, changes)
	if not changes.is_empty() or has_lost_images:
		await _remove_unused_colors(project, changes)


func _register_stroke(project: Project, colors: PackedColorArray, has_changed: bool) -> void:
	if not is_instance_valid(project.undo_redo):
		return
	var palette := _get_palette(project)
	if _contents_before_stroke != null:
		var old_contents := _contents_before_stroke
		if not has_changed or palette != _stroke_palette:
			cancel_stroke()
			return
		_contents_before_stroke = null
		_commit(project, palette, [], old_contents, true)
		return
	if project.is_indexed() or not is_instance_valid(palette):
		return
	var new_colors := _get_new_colors(palette, colors)
	if not has_changed:
		new_colors = _filter_drawn_colors(project, new_colors)
	for color in new_colors:
		project.ignored_colors.erase(PaletteColorTools.get_stored_color(color))
	if project.color_mode != Image.FORMAT_RGBA8:  # The colors in the image are different.
		new_colors = _filter_drawn_colors(project, new_colors)
	if new_colors.size() <= MAX_COLORS_WITHOUT_ASKING:
		register(project, palette, new_colors, true)
		return
	var counts: Dictionary[int, int] = {}
	for i in new_colors.size():
		counts[PaletteColorTools.get_stored_color(new_colors[i])] = new_colors.size() - i
	await _ask_about_changes(project, counts)


## Drawing over pixels that already have the same color does not change the image.
func _filter_drawn_colors(project: Project, colors: PackedColorArray) -> PackedColorArray:
	var drawn_colors := PackedColorArray()
	for cel_index: Array in project.selected_cels:
		var cel := project.frames[cel_index[0]].cels[cel_index[1]]
		if cel is not PixelCel or colors.is_empty():
			continue
		var data := PaletteColorTools.get_pixel_data(cel.get_image())
		for color in colors:
			if data.has(PaletteColorTools.get_stored_color(color)) and not color in drawn_colors:
				drawn_colors.append(color)
	return drawn_colors


func _register_changes(project: Project, changes: Array[ImageChange]) -> void:
	if not is_instance_valid(project.undo_redo) or not is_instance_valid(_get_palette(project)):
		return
	var version := project.undo_redo.get_version()
	var excluded := project.ignored_colors.duplicate()
	excluded.merge(_get_palette_colors(_get_palette(project)))
	var counts := await _find_colors(changes, excluded)
	if counts.is_empty():
		return
	while is_instance_valid(project.undo_redo) and not project.can_undo:
		await get_tree().process_frame  # Something else is being drawn already.
	if not is_instance_valid(project.undo_redo) or project.undo_redo.get_version() < version:
		return
	for color in _get_palette_colors(_get_palette(project)):
		counts.erase(color)
	if changes.any(func(change: ImageChange) -> bool: return change.before == null):
		_erase_existing_colors(project, changes, counts)
	if counts.size() <= MAX_COLORS_WITHOUT_ASKING:
		await _register_counts(project, _get_palette(project), counts, true)
	else:
		await _ask_about_changes(project, counts)


## Copies of layers and frames do not have any new colors.
func _erase_existing_colors(
	project: Project, changes: Array[ImageChange], counts: Dictionary[int, int]
) -> void:
	if counts.size() > CanvasColors.MAX_COLORS:
		return
	var changed_images: Dictionary[ImageExtended, bool] = {}
	for change in changes:
		changed_images[change.image] = true
	for image in PaletteColorTools.get_images(project):
		if counts.is_empty():
			return
		if changed_images.has(image) or image.is_empty():
			continue
		var data := PaletteColorTools.get_pixel_data(image)
		for color: int in counts.keys():
			if data.has(color):
				counts.erase(color)


func _ask_about_changes(project: Project, counts: Dictionary[int, int]) -> void:
	var text := tr("This has made %s colors that are not in the palette. Add them to the palette?")
	var is_confirmed := await _ask(text, counts.size())
	if not is_instance_valid(project.undo_redo):
		return
	if is_confirmed:
		await _register_counts(project, _get_palette(project), counts, true)
	else:
		_ignore_colors(project, counts)


#endregion
#region Removing colors


## Removes the registered colors that no image uses any more. If something else happens
## during the search, all of them are checked after the next change instead.
func _remove_unused_colors(project: Project, changes: Array[ImageChange]) -> void:
	if not is_enabled(project) or not is_instance_valid(project.undo_redo):
		return
	var palette := _get_palette(project)
	if not is_instance_valid(palette):
		return
	var checks_all := project.checks_all_registered_colors
	project.checks_all_registered_colors = true
	if not _can_remove_colors(project):
		return
	var version := project.undo_redo.get_version()
	var unused := await UnusedColors.new(project, palette, changes, checks_all).find(get_tree())
	if not is_instance_valid(project.undo_redo) or not is_enabled(project):
		return
	if project.undo_redo.get_version() != version or not _can_remove_colors(project):
		return
	if not unused.is_empty():
		Palettes.editor.finish_editing()
	if project.undo_redo.get_version() != version or palette != _get_palette(project):
		return
	project.checks_all_registered_colors = false
	if unused.is_empty():
		return
	var old_contents := PaletteEditor.create_result(palette)
	var contents := PaletteEditor.create_result(palette)
	for index in unused:
		contents.colors.erase(index)
	var moves := RegisteredColors.arrange(
		contents,
		[],
		project.file.registered_colors_sort,
		Palettes.editor.can_change_indices(project, palette),
		RegisteredColors.MAX_INDEXED_COLORS if project.is_indexed() else 1 << 30
	)
	project.undo_redo.create_action(COMPANION_ACTION)
	_add_contents_to_action(project, palette, contents, moves, old_contents, true)
	project.undo_redo.commit_action()


## While something is drawn or moved, the images do not have all of their colors.
func _can_remove_colors(project: Project) -> bool:
	return (
		project.can_undo
		and not project.undo_redo.has_redo()
		and _contents_before_stroke == null
		and not Global.canvas.selection.transformation_handles.is_transforming()
	)


#endregion
#region Changes of the palette


## Adds the colors that the palette does not have yet.
func register(
	project: Project, palette: Palette, colors: PackedColorArray, is_companion_action: bool
) -> void:
	Palettes.editor.finish_editing()
	if not is_instance_valid(palette):
		return
	var new_colors := _get_new_colors(palette, colors)
	if not new_colors.is_empty():
		_commit(
			project, palette, new_colors, PaletteEditor.create_result(palette), is_companion_action
		)


func _commit(
	project: Project,
	palette: Palette,
	new_colors: PackedColorArray,
	old_contents: PaletteColorTools.Result,
	is_companion_action: bool
) -> void:
	var contents := PaletteEditor.create_result(palette)
	var max_count := RegisteredColors.MAX_INDEXED_COLORS if project.is_indexed() else 1 << 30
	var moves := RegisteredColors.arrange(
		contents,
		new_colors,
		project.file.registered_colors_sort,
		Palettes.editor.can_change_indices(project, palette),
		max_count
	)
	var added_colors := PackedColorArray()
	var old_colors: Dictionary[int, bool] = {}
	for index in old_contents.colors:
		old_colors[old_contents.colors[index].color.to_rgba32()] = true
	for index in contents.colors:
		if not old_colors.has(contents.colors[index].color.to_rgba32()):
			added_colors.append(contents.colors[index].color)
	if added_colors.is_empty():
		limit_reached.emit()
		return
	project.undo_redo.create_action(COMPANION_ACTION if is_companion_action else ADD_ACTION)
	_add_contents_to_action(project, palette, contents, moves, old_contents, is_companion_action)
	project.undo_redo.commit_action()
	colors_registered.emit(added_colors)


func _add_contents_to_action(
	project: Project,
	palette: Palette,
	contents: PaletteColorTools.Result,
	moves: Dictionary[int, int],
	old_contents: PaletteColorTools.Result,
	is_companion_action: bool
) -> void:
	var moves_back: Dictionary[int, int] = {}
	for index in moves:
		moves_back[moves[index]] = index
	var undo_redo := project.undo_redo
	undo_redo.add_do_method(_apply_contents.bind(project, palette, contents, moves))
	undo_redo.add_undo_method(_apply_contents.bind(project, palette, old_contents, moves_back))
	if not is_companion_action:
		undo_redo.add_do_method(Global.undo_or_redo.bind(false, -1, -1, project))
		undo_redo.add_undo_method(Global.undo_or_redo.bind(true, -1, -1, project))


func _apply_contents(
	project: Project,
	palette: Palette,
	contents: PaletteColorTools.Result,
	moves: Dictionary[int, int]
) -> void:
	# Another color can take the place of one that is removed, but it does not get selected.
	var all_moves := moves.duplicate()
	for index in palette.colors:
		var new_color: Palette.PaletteColor = contents.colors.get(moves.get(index, index))
		if new_color == null or new_color.color != palette.colors[index].color:
			all_moves[index] = -1
	if project.is_indexed():
		_apply_to_indexed_images(project, palette, contents, moves)
	else:
		PaletteEditor.replace_contents(palette, contents)
	if palette != Palettes.current_palette:
		return
	Palettes.left_selected_color = _get_moved_index(Palettes.left_selected_color, all_moves)
	Palettes.right_selected_color = _get_moved_index(Palettes.right_selected_color, all_moves)
	var last_index := Palettes.editor.last_index
	Palettes.editor.last_index = all_moves.get(last_index, last_index)
	swatches_moved.emit(all_moves)


func _get_moved_index(index: int, moves: Dictionary[int, int]) -> int:
	index = moves.get(index, index)
	return index if Palettes.current_palette.colors.has(index) else -1


## Changes the numbers in the images together with the palette, so that they keep looking the same.
func _apply_to_indexed_images(
	project: Project,
	palette: Palette,
	contents: PaletteColorTools.Result,
	moves: Dictionary[int, int]
) -> void:
	var images := PaletteColorTools.get_images(project, palette)
	var old_indices: Dictionary[int, int] = {}
	var stored_map := PackedByteArray(range(256))
	for index in moves:
		old_indices[moves[index]] = index
		if index < 255 and moves[index] < 255:
			stored_map[index + 1] = moves[index] + 1
	var changed_indices := PackedInt32Array()
	for index in contents.colors:
		var old_color = palette.get_color(old_indices.get(index, index))
		if old_color == null or old_color != contents.colors[index].color:
			changed_indices.append(index)
	if not moves.is_empty():
		var move_indices := func(i: int) -> void: images[i].move_stored_indices(stored_map)
		var task := WorkerThreadPool.add_group_task(move_indices, images.size())
		WorkerThreadPool.wait_for_group_task_completion(task)
	_replace_contents(palette, contents)
	# When a stroke is redone, its color has not been in the palette until now.
	var has_changed := false
	for image in images:
		var data := image.indices_image.get_data()
		for index in changed_indices:
			if index < 255 and data.has(index + 1):
				image.update_colors_from_indices()
				has_changed = true
				break
	if has_changed:
		PaletteColorTools.update_canvas(project)


## Changes the palette without drawing the images in indexed mode again.
func _replace_contents(palette: Palette, contents: PaletteColorTools.Result) -> void:
	ImageExtended.is_palette_rearranged = true
	PaletteEditor.replace_contents(palette, contents)
	ImageExtended.is_palette_rearranged = false


func _get_palette(project: Project) -> Palette:
	if project == Global.current_project:
		return Palettes.current_palette
	return project.palettes.get(project.project_current_palette_name)


func _get_new_colors(palette: Palette, colors: PackedColorArray) -> PackedColorArray:
	var known_colors: Dictionary[int, bool] = {}
	for index in palette.colors:
		known_colors[palette.colors[index].color.to_rgba32()] = true
	var new_colors := PackedColorArray()
	for color in colors:
		if color.a8 == 0 or known_colors.has(color.to_rgba32()):
			continue
		known_colors[color.to_rgba32()] = true
		new_colors.append(Color.hex(color.to_rgba32()))
	return new_colors


#endregion
#region Keeping colors


## Puts the colors back into [param contents] that [param palette] would lose, although the images
## still use them. If [param keeps_places] is [code]false[/code], they are registered again after
## the new colors, instead of replacing the ones that took their places.
## Returns [code]true[/code] if there are such colors.
func protect_colors(
	project: Project, palette: Palette, contents: PaletteColorTools.Result, keeps_places: bool
) -> bool:
	if not is_enabled(project):
		return false
	var kept_colors: Dictionary[int, bool] = {}
	for index in contents.colors:
		kept_colors[contents.colors[index].color.to_rgba32()] = true
	var lost_colors: Dictionary[int, int] = {}  # The first index of every color.
	var lost_indices := PackedInt32Array()
	var indices := palette.colors.keys()
	indices.sort()
	for index: int in indices:
		var color := palette.colors[index].color
		if color.a8 == 0:
			continue
		if not kept_colors.has(color.to_rgba32()):
			lost_colors.get_or_add(color.to_rgba32(), index)
		var new_index := contents.index_map[index] if index < 256 else index
		var new_color: Palette.PaletteColor = contents.colors.get(new_index)
		if new_color == null or new_color.color.to_rgba32() != color.to_rgba32():
			lost_indices.append(index)
	var used_indices := _find_used_indices(project, palette, lost_colors.values(), lost_indices)
	if used_indices.is_empty():
		return false
	var used_colors := PackedColorArray()
	for index in used_indices:
		used_colors.append(palette.colors[index].color)
		if keeps_places:
			contents.colors[index] = palette.colors[index].duplicate()
			if index < 256:
				contents.index_map[index] = index
	if not keeps_places:
		RegisteredColors.arrange(contents, used_colors, RegisteredColors.Sort.OFF, false)
	contents.fit_height()
	colors_protected.emit(used_colors)
	return true


## Returns the smallest height with which the palette does not lose any color that is used.
func get_kept_height(project: Project, palette: Palette, width: int, height: int) -> int:
	if not is_enabled(project) or palette.colors.size() <= width * height:
		return height
	var indices := palette.colors.keys()
	indices.sort()
	var lost_indices := PackedInt32Array(indices.slice(width * height))
	var used_indices := _find_used_indices(project, palette, lost_indices, lost_indices)
	if used_indices.is_empty():
		return height
	var used_colors := PackedColorArray()
	for index in used_indices:
		used_colors.append(palette.colors[index].color)
	colors_protected.emit(used_colors)
	return ceili(palette.colors.size() / float(width))


## Changing a color of the palette only changes the images of the current asset.
func keep_color_of_other_assets(
	project: Project, contents: PaletteColorTools.Result, color: Color
) -> void:
	if not is_enabled(project) or color.a8 == 0:
		return
	for asset in project.file.assets:
		if asset != project and not PaletteColorTools.find_pixels(asset, color).is_empty():
			RegisteredColors.arrange(contents, [color], RegisteredColors.Sort.OFF, false)
			return


## Looks for the colors of [param indices] in normal images,
## and for [param stored_indices] in those that are in indexed mode.
func _find_used_indices(
	project: Project, palette: Palette, indices: Array, stored_indices: PackedInt32Array
) -> PackedInt32Array:
	var used: Dictionary[int, bool] = {}
	for asset in project.file.assets:
		var is_indexed := asset.is_indexed()
		var searched := PackedInt32Array(stored_indices if is_indexed else indices)
		for image in PaletteColorTools.get_images(asset, palette if is_indexed else null):
			if searched.is_empty():
				break
			if image.is_empty():
				continue
			var data = (
				image.indices_image.get_data()
				if is_indexed
				else PaletteColorTools.get_pixel_data(image)
			)
			for i in range(searched.size() - 1, -1, -1):
				var index := searched[i]
				var stored := index + 1
				if not is_indexed:
					stored = PaletteColorTools.get_stored_color(palette.colors[index].color)
				elif index >= 255:
					continue
				if data.has(stored):
					used[index] = true
					searched.remove_at(i)
	var used_indices := PackedInt32Array(used.keys())
	used_indices.sort()
	return used_indices


#endregion


func _remember_images(project: Project) -> void:
	project.known_images.clear()
	for cel in project.get_all_pixel_cels():
		project.known_images[cel.get_image().get_instance_id()] = true
	project.current_images = project.known_images.duplicate()


func _on_project_switched() -> void:
	var project := Global.current_project
	if is_enabled(project) and project.known_images.is_empty():
		_remember_images(project)
	if is_instance_valid(project):  # The other image assets of the file may have changed.
		project.checks_all_registered_colors = true
	enabled_changed.emit()


## Asks about the colors of the images again when another palette of the same file is selected.
func _on_palette_selected(_palette_name: String) -> void:
	var project := Global.current_project
	var palette := Palettes.current_palette
	if not is_instance_valid(project) or not is_instance_valid(palette):
		return
	project.checks_all_registered_colors = true
	var project_id := project.get_instance_id()
	var is_other_palette := (
		project_id == _last_project_id and palette.get_instance_id() != _last_palette_id
	)
	_last_project_id = project_id
	_last_palette_id = palette.get_instance_id()
	if is_other_palette and is_enabled(project) and not _is_undoing:
		if not project.uses_frame_palettes():
			add_missing_colors.call_deferred(false)
