class_name PaletteEditor
extends Node
## Changes the colors of the current palette. Every change is one step of the undo history.

## Emitted while a color is being edited, before the change is added to the undo history.
signal color_previewed(index: int, color: Color)
## Emitted when a color could not be added, because it already exists at [param index].
signal color_found(index: int)
signal lock_changed

## The time in seconds after which a series of changes that were made without
## pressing a mouse button becomes a step of the undo history.
const EDIT_TIMEOUT := 0.4

## If [code]true[/code], the color picker does not change the colors of the palette.
var is_locked := true:
	set(value):
		if is_locked == value:
			return
		finish_editing()
		is_locked = value
		Global.config_cache.set_value("palettes", "colors_locked", value)
		lock_changed.emit()
## If [code]true[/code], changing a color of the palette also changes it in the image.
## Has no effect in indexed mode, where this always happens.
var is_applied_to_image := false:
	set(value):
		is_applied_to_image = value
		Global.config_cache.set_value("palettes", "apply_to_image", value)
## The last swatch that has been selected. New colors are added after it.
var last_index := -1

var _edited_palette: Palette
var _edited_index := -1
var _colors_before_edit: Dictionary[int, Palette.PaletteColor] = {}
var _is_mouse_edit := false
var _time_since_edit := 0.0
## If [code]true[/code], the edit only ends when [method finish_editing] is called.
var _is_edit_kept_open := false


func _ready() -> void:
	is_locked = Global.config_cache.get_value("palettes", "colors_locked", true)
	is_applied_to_image = Global.config_cache.get_value("palettes", "apply_to_image", false)
	Global.transform_content_confirmed.connect(_on_transform_content_confirmed)
	set_process(false)


func _process(delta: float) -> void:
	if _is_edit_kept_open:
		return
	# The color picker can be in another window, whose events are not sent to this node.
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		if _is_mouse_edit or is_zero_approx(_time_since_edit):
			_is_mouse_edit = true
		else:  # The mouse is about to do something else.
			finish_editing()
		return
	_time_since_edit += delta
	if _is_mouse_edit or _time_since_edit > EDIT_TIMEOUT:
		finish_editing()


## Called when the color of [param button] is changed by the color picker. If the palette is not
## locked, this also changes the selected swatch. Returns its index, or -1 if there is none.
func edit_selected_color(button: int, color: Color) -> int:
	var palette := Palettes.current_palette
	if is_locked or not is_instance_valid(palette):
		return -1
	var index := Palettes.current_palette_get_selected_color_index(button)
	if not palette.colors.has(index):
		return -1
	edit_color(index, color)
	return index


## Changes a color without adding it to the undo history yet.
## If [param keep_open] is [code]true[/code], [method finish_editing] has to be called afterwards.
func edit_color(index: int, color: Color, keep_open := false) -> void:
	var palette := Palettes.current_palette
	if palette != _edited_palette or index != _edited_index:
		finish_editing()
		_edited_palette = palette
		_edited_index = index
		_colors_before_edit = palette.get_color_data()
		_is_mouse_edit = false
		set_process(true)
	_is_edit_kept_open = keep_open
	_time_since_edit = 0.0
	palette.set_color(index, color)
	color_previewed.emit(index, color)


## Adds the changes of [method edit_color] to the undo history.
func finish_editing() -> void:
	if not is_instance_valid(_edited_palette):
		return
	var palette := _edited_palette
	var index := _edited_index
	_edited_palette = null
	_edited_index = -1
	_is_edit_kept_open = false
	set_process(false)
	if not palette.colors.has(index) or palette != Palettes.current_palette:
		return
	# From now on, this is a color of the user.
	palette.colors[index].registered_order = 0
	var old_color := _colors_before_edit[index].color
	var new_color := palette.colors[index].color
	if old_color.to_rgba32() == new_color.to_rgba32():
		return
	var result := create_result(palette)
	palette.set_color_data(_colors_before_edit)
	apply("Change swatch color", result, {}, old_color)


## Adds [param color] to the swatch at [param index], even if the palette already has that color.
## If the index is -1, a color that already exists gets selected, and a new one is added to the
## first empty swatch after the last selected one. The palette grows if it is full.
## Returns the index of the color.
func add_color(color: Color, button: int, index := -1) -> int:
	finish_editing()
	var palette := Palettes.current_palette
	if not is_instance_valid(palette):
		return -1
	var same_index := palette.find_color(color)
	if index < 0 and same_index != -1:
		_select({button: same_index})
		color_found.emit(same_index)
		return same_index
	var result := create_result(palette)
	if index < 0:
		index = palette.find_empty_index(last_index + 1)
	result.colors[index] = Palette.PaletteColor.new(color, index)
	result.fit_height()
	apply("Add palette color", result, {button: index})
	return index


func remove_colors(indices: PackedInt32Array) -> void:
	finish_editing()
	var palette := Palettes.current_palette
	if not is_instance_valid(palette):
		return
	var result := create_result(palette)
	for index in indices:
		result.colors.erase(index)
	if result.colors.size() < palette.colors.size():
		apply("Remove palette color", result)


## Adds a copy of each color to the first empty swatch after it.
func duplicate_colors(indices: PackedInt32Array) -> void:
	finish_editing()
	var palette := Palettes.current_palette
	var new_palette := palette.duplicate()
	for index in indices:
		if not palette.colors.has(index):
			continue
		var new_index := new_palette.find_empty_index(index + 1)
		new_palette.colors[new_index] = Palette.PaletteColor.new(
			palette.colors[index].color, new_index
		)
		while new_palette.is_full():
			new_palette.height += 1
			new_palette.colors_max = new_palette.width * new_palette.height
	if new_palette.colors.size() == palette.colors.size():
		return
	var result := create_result(palette)
	result.colors = new_palette.colors
	result.fit_height()
	apply("Duplicate palette color", result)


## Adds several colors beside each other, in one row if it is wide enough.
## The palette grows if there is no space. Returns the index of the first color.
func add_colors(colors: PackedColorArray) -> int:
	finish_editing()
	var palette := Palettes.current_palette
	if not is_instance_valid(palette) or colors.is_empty():
		return -1
	var first_index := palette.find_empty_range(colors.size())
	var result := create_result(palette)
	for i in colors.size():
		result.colors[first_index + i] = Palette.PaletteColor.new(colors[i], first_index + i)
	result.fit_height()
	apply("Add palette colors", result)
	return first_index


## Moves, copies or inserts the dragged colors. Returns the indices where they are afterwards.
func arrange(
	indices: PackedInt32Array, source: int, target: int, mode: PaletteArrangement.Mode
) -> PackedInt32Array:
	finish_editing()
	var palette := Palettes.current_palette
	var arrangement := PaletteArrangement.new(palette, indices, source, target, mode)
	if source == target or arrangement.targets.is_empty():
		return indices
	if not apply("Move palette color", arrangement.get_result(palette)):
		return indices
	return arrangement.targets


func set_transparent_index(index: int) -> void:
	finish_editing()
	var result := create_result(Palettes.current_palette)
	result.transparent_index = index
	apply("Change transparent index", result)


## Sorts the colors of the current palette. In indexed mode, the images keep looking the same.
func sort(option: Palettes.SortOptions) -> void:
	finish_editing()
	var palette := Palettes.current_palette
	var sorted_palette := palette.duplicate()
	var old_indices: Dictionary[Palette.PaletteColor, int] = {}
	for i in sorted_palette.colors:
		old_indices[sorted_palette.colors[i]] = i
	if option == Palettes.SortOptions.REVERSE:
		sorted_palette.reverse_colors()
	else:
		sorted_palette.sort(option)
	var result := create_result(palette)
	result.colors = sorted_palette.colors
	for new_index in sorted_palette.colors:
		var old_index := old_indices[sorted_palette.colors[new_index]]
		result.move_index(old_index, new_index)
		if old_index != new_index:
			result.colors[new_index].registered_order = 0
	apply("Sort Palette", result)


## Replaces all colors with the ones of [param new_palette]. In indexed mode, the colors that
## the images use stay where they are if there is no new one for them.
func replace_colors(new_palette: Palette) -> void:
	finish_editing()
	var palette := Palettes.current_palette
	var result := create_result(palette)
	result.colors = new_palette.get_color_data()
	result.width = new_palette.width
	result.height = new_palette.height
	result.added_rows = 0
	if Global.current_project.is_indexed():
		for index in PaletteColorTools.find_used_indices(Global.current_project, palette):
			if not result.colors.has(index):
				result.colors[index] = Palette.PaletteColor.new(palette.colors[index].color, index)
	result.fit_height()
	apply("Replace palette colors", result, {}, Color.TRANSPARENT, false)


## Replaces all colors with [param colors]. In indexed mode, the images keep looking the same,
## and the other colors that they use are kept after the new ones.
func replace_with_canvas_colors(colors: PackedColorArray) -> void:
	finish_editing()
	var project := Global.current_project
	var palette := Palettes.current_palette
	var used_indices := PackedInt32Array()
	if project.is_indexed():
		used_indices = PaletteColorTools.find_used_indices(project, palette)
	apply(
		"Replace palette colors",
		PaletteColorTools.create_from_colors(colors, palette, used_indices),
		{},
		Color.TRANSPARENT,
		false
	)


## Returns the unchanged contents of [param palette], to be modified and used in [method apply].
static func create_result(palette: Palette) -> PaletteColorTools.Result:
	var result := PaletteColorTools.Result.new()
	result.colors = palette.get_color_data()
	result.width = palette.width
	result.height = palette.height
	result.transparent_index = palette.transparent_index
	result.added_rows = palette.added_rows
	result.index_map = PackedInt32Array(range(256))
	return result


## Replaces the contents of the current palette as one step of the undo history.
## In indexed mode, the indices of the images change according to the index map of the result.
## [param selection] contains the swatch that gets selected for each mouse button.
## If the only change is a different color for the swatch with [param old_color], and
## [member is_applied_to_image] is enabled, the pixels with that color change too.
## Colors that have to stay in the palette keep their places, or if [param keeps_places] is
## [code]false[/code], are added again. See [method ColorRegistration.protect_colors].
## Returns [code]false[/code] if the images do not allow the change.
func apply(
	action_name: String,
	result: PaletteColorTools.Result,
	selection: Dictionary[int, int] = {},
	old_color := Color.TRANSPARENT,
	keeps_places := true
) -> bool:
	finish_editing()
	var project := Global.current_project
	var palette := Palettes.current_palette
	var old_contents := create_result(palette)
	if old_color.a > 0:
		Palettes.registration.keep_color_of_other_assets(project, result, old_color)
	elif Palettes.registration.protect_colors(project, palette, result, keeps_places):
		if result.has_same_contents(old_contents):
			return false
	var changes_indices := project.is_indexed() and result.index_map != PackedInt32Array(range(256))
	if changes_indices and not can_change_indices(project, palette, true):
		return false
	var undo_redo := project.undo_redo
	var old_selection: Dictionary[int, int] = {
		MOUSE_BUTTON_LEFT: Palettes.left_selected_color,
		MOUSE_BUTTON_RIGHT: Palettes.right_selected_color
	}
	var new_selection: Dictionary[int, int] = old_selection.duplicate()
	for button in new_selection:
		var index := new_selection[button]
		if index >= 0 and index < 256:
			new_selection[button] = result.index_map[index]
	new_selection.merge(selection, true)
	undo_redo.create_action(action_name)
	undo_redo.add_do_method(replace_contents.bind(palette, result))
	undo_redo.add_undo_method(replace_contents.bind(palette, old_contents))
	if changes_indices:
		undo_redo.add_do_method(
			PaletteColorTools.remap_images.bind(project, palette, result.index_map)
		)
		undo_redo.add_undo_method(
			PaletteColorTools.restore_image_indices.bind(
				project, PaletteColorTools.save_image_indices(project, palette)
			)
		)
	if changes_image_colors() and not project.is_indexed() and old_color.a > 0:
		_change_image_color(project, old_color, _get_changed_color(old_contents, result))
	undo_redo.add_do_method(_refresh.bind(new_selection))
	undo_redo.add_undo_method(_refresh.bind(old_selection))
	undo_redo.add_do_method(Global.undo_or_redo.bind(false, -1, -1, project))
	undo_redo.add_undo_method(Global.undo_or_redo.bind(true, -1, -1, project))
	undo_redo.commit_action()
	_select(new_selection)
	return true


## This always happens while the used colors are registered, since they have to stay the same.
func changes_image_colors() -> bool:
	return is_applied_to_image or Palettes.registration.is_enabled()


## Adds the change of a color in all layers and frames to the current undo action.
func _change_image_color(project: Project, old_color: Color, new_color: Color) -> void:
	var pixels := PaletteColorTools.find_pixels(project, old_color)
	if pixels.is_empty():
		return
	project.undo_redo.add_do_method(PaletteColorTools.set_pixels.bind(project, pixels, new_color))
	project.undo_redo.add_undo_method(PaletteColorTools.set_pixels.bind(project, pixels, old_color))


func _get_changed_color(
	old_contents: PaletteColorTools.Result, new_contents: PaletteColorTools.Result
) -> Color:
	for index in new_contents.colors:
		var color := new_contents.colors[index].color
		if color.to_rgba32() != old_contents.colors[index].color.to_rgba32():
			return color
	return Color.TRANSPARENT


## Returns [code]false[/code] if moving colors of the palette would change images that can not be
## adapted. If [param shows_error] is [code]true[/code], the user is told why.
func can_change_indices(project: Project, palette: Palette, shows_error := false) -> bool:
	var error := ""
	if project.is_palette_used_by_other_assets(palette):
		error = "This palette is also used by other image assets of the file."
	elif project.shares_images_with_other_palettes(palette):
		error = "This palette is used by cels that are linked to frames with another palette."
	if not error.is_empty():
		if shows_error:
			Global.popup_error(tr(error))
		return false
	return true


static func replace_contents(palette: Palette, contents: PaletteColorTools.Result) -> void:
	palette.added_rows = contents.added_rows
	palette.replace_contents(
		contents.colors, contents.width, contents.height, contents.transparent_index
	)


## Updates the interface after a change, and keeps the swatches of [param selection] selected,
## unless the user has chosen a color that is not in the palette in the meantime.
func _refresh(selection: Dictionary[int, int]) -> void:
	var kept_selection: Dictionary[int, int] = {}
	for button in selection:
		if Palettes.current_palette_get_selected_color_index(button) != -1:
			kept_selection[button] = selection[button]
	Global.palette_panel_updated.emit()
	_select(kept_selection)


func _select(selection: Dictionary[int, int]) -> void:
	for button in selection:
		var index := selection[button]
		if (
			is_instance_valid(Palettes.current_palette)
			and Palettes.current_palette.colors.has(index)
		):
			Tools.assign_color(Palettes.current_palette.get_color(index), button, false, index)


func _on_transform_content_confirmed(_project: Project = null, _emits_signal := true) -> void:
	finish_editing()
