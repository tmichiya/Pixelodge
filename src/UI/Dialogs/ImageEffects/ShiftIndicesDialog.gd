extends ImageEffect
## Shifts the palette index of the pixels of images that use the indexed color mode.
## The palette itself does not change.

var amount := 0
var wrap := true
var include_transparent := false


## Returns the new index of every possible index of [param palette].
## Indices without a color are skipped, and so is the transparent index,
## unless [param shift_transparent] is [code]true[/code].
static func create_shift_map(
	palette: Palette, shift: int, wrap_around: bool, shift_transparent: bool
) -> PackedInt32Array:
	var map := PackedInt32Array(range(256))
	var indices := palette.colors.keys()
	if not shift_transparent:
		indices.erase(palette.transparent_index)
	indices.sort()
	for i in indices.size():
		if indices[i] >= map.size():
			break
		var new_i := i + shift
		if wrap_around:
			new_i = posmod(new_i, indices.size())
		else:
			new_i = clampi(new_i, 0, indices.size() - 1)
		map[indices[i]] = indices[new_i]
	return map


func _confirmed() -> void:
	if not Global.current_project.is_indexed():
		return
	has_been_confirmed = true
	Global.top_menu_container.last_applied_effect = self
	Global.top_menu_container.effects_menu.set_item_disabled(0, false)
	Global.top_menu_container.effects_menu.set_item_text(0, "Re-apply Shift Color Indices")
	var projects: Array[Project] = [Global.current_project]
	if affect == ALL_PROJECTS:
		projects = Global.projects
	for project in projects:
		if not project.is_indexed():
			continue
		var undo_data := _get_undo_data(project)
		var shifted_images: Array[ImageExtended] = []
		for cel_index in _get_affected_cels(project):
			var cel := project.frames[cel_index[0]].cels[cel_index[1]]
			# Linked cels share the same image.
			if _can_shift(project, cel_index) and not cel.get_image() in shifted_images:
				_shift(cel.get_image(), cel, project)
				shifted_images.append(cel.get_image())
		_commit_undo("Draw", undo_data, project)


func update_preview() -> void:
	var project := Global.current_project
	preview_image.copy_from(selected_cels)
	preview_image.fill(Color(0, 0, 0, 0))
	for cel_index in _get_affected_cels(project):
		if cel_index[0] != _preview_idx or not _can_shift(project, cel_index):
			continue
		var cel := project.frames[cel_index[0]].cels[cel_index[1]]
		var source := cel.get_image() as ImageExtended
		var image := ImageExtended.new()
		image.is_indexed = true
		image.copy_from(source)
		image.indices_image.copy_from(source.indices_image)
		image.select_palette("", false)
		_shift(image, cel, project)
		preview_image.blend_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), cel.offset)
	preview.texture = ImageTexture.create_from_image(preview_image)


## Returns the frame and layer indices of the cels that will change, from bottom to top.
func _get_affected_cels(project: Project) -> Array:
	if affect == SELECTED_CELS:
		var cels := project.selected_cels.duplicate()
		cels.sort()
		return cels
	var cels := []
	for i in project.frames.size():
		if affect != FRAME or i == project.current_frame:
			for j in project.layers.size():
				cels.append([i, j])
	return cels


func _can_shift(project: Project, cel_index: Array) -> bool:
	var cel := project.frames[cel_index[0]].cels[cel_index[1]]
	return (
		project.layers[cel_index[1]].can_layer_get_drawn()
		and cel is PixelCel
		and cel is not CelTileMap
	)


func _shift(image: ImageExtended, cel: BaseCel, project: Project) -> void:
	var palette := image.current_palette
	if not is_instance_valid(palette):
		return
	var map := create_shift_map(palette, amount, wrap, include_transparent)
	var undrawn_index := -1
	var transparent_index := palette.transparent_index
	if include_transparent and palette.colors.has(transparent_index) and amount != 0:
		undrawn_index = map[transparent_index]
	var mask: Image
	if selection_checkbox.button_pressed and project.has_selection:
		mask = project.selection_map.return_cropped_copy(project, project.size)
	image.remap_palette_indices(map, undrawn_index, mask, cel.offset)


func _on_amount_slider_value_changed(value: float) -> void:
	amount = int(value)
	update_preview()


func _on_wrap_check_box_toggled(toggled_on: bool) -> void:
	wrap = toggled_on
	update_preview()


func _on_transparent_check_box_toggled(toggled_on: bool) -> void:
	include_transparent = toggled_on
	update_preview()
