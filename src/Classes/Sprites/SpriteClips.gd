class_name SpriteClips
extends RefCounted
## The [SpriteClip]s of a [ProjectFile], and everything that changes them.
##
## They have their own undo history, since they do not belong to one of the image assets.
## See [method ProjectFile.undo].

signal changed

## The order in which the layers get used when registering several parts.
enum RegisterOrder { DOWN, UP, FIXED }
enum PasteMode { REPLACE, INSERT, APPEND }

var clips: Array[SpriteClip] = []
var current_index := 0
var undo_redo := UndoRedo.new()
var renderer: SpriteRenderer
var register_order := RegisterOrder.DOWN
var export_settings := {}  ## The settings of the last exports, see [SpriteExportDialog].
## If [code]true[/code], undoing affects the clips before it affects the current image asset.
var was_edited_last := false

var _file: ProjectFile
## The copied parts, for every combination of the selected frames and layers.
var _clipboard: Array[Array] = []


func _init(file: ProjectFile) -> void:
	_file = file
	renderer = SpriteRenderer.new(file)
	undo_redo.max_steps = Global.max_undo_steps
	clips.append(create_clip(tr("Clip %s") % 1))


## Has to be called when the file gets closed, because of the circular references.
func remove() -> void:
	undo_redo.free()
	clips.clear()
	_clipboard.clear()
	renderer.clear()


func get_current() -> SpriteClip:
	return clips[current_index]


func create_clip(clip_name: String) -> SpriteClip:
	var clip := SpriteClip.new(clip_name)
	clip.layers.append(clip.create_layer(tr("Parts %s") % 1))
	return clip


## Returns [code]true[/code] if nothing has been added to the clips.
func is_empty() -> bool:
	return clips.size() == 1 and clips[0].frames.is_empty() and clips[0].layers.size() == 1


## Calls [param change], and makes it possible to undo everything that it does to the clips.
## If [param merge] is [code]true[/code], it is undone together with previous changes
## that have the same name and were made shortly before.
func edit(action_name: String, change: Callable, merge := false) -> void:
	var before := _capture()
	change.call()
	for clip in clips:
		clip.validate_selection()
	var after := _capture()
	undo_redo.create_action(action_name, UndoRedo.MERGE_ENDS if merge else UndoRedo.MERGE_DISABLE)
	undo_redo.add_do_method(_restore.bind(after))
	undo_redo.add_undo_method(_restore.bind(before))
	undo_redo.commit_action(false)
	was_edited_last = true
	_file.mark_as_changed()
	changed.emit()


func undo() -> void:
	var action_name := undo_redo.get_current_action_name()
	undo_redo.undo()
	was_edited_last = true
	_file.mark_as_changed()
	Global.notification_label(MenuBuilder.get_undo_text("Undo", action_name))


func redo() -> void:
	undo_redo.redo()
	was_edited_last = true
	_file.mark_as_changed()
	Global.notification_label(
		MenuBuilder.get_undo_text("Redo", undo_redo.get_current_action_name())
	)


func select_clip(index: int) -> void:
	current_index = clampi(index, 0, clips.size() - 1)
	changed.emit()


## Selects a cell of the current clip. Multiple frames or layers can be selected with
## [method set_selection].
func select_cell(frame_index: int, layer_index: int) -> void:
	get_current().select_cell(frame_index, layer_index)
	get_current().validate_selection()
	changed.emit()


func set_selection(frames: Array[int], layers: Array[int]) -> void:
	get_current().selected_frames = frames
	get_current().selected_layers = layers
	get_current().validate_selection()
	changed.emit()


func add_clip(clip: SpriteClip, index: int, action_name := "Add clip") -> void:
	edit(
		action_name,
		func():
			clips.insert(index, clip)
			current_index = index
	)


func remove_clip(index: int) -> void:
	if clips.size() == 1:
		return
	edit(
		"Remove clip",
		func():
			clips.remove_at(index)
			current_index = clampi(current_index, 0, clips.size() - 1)
	)


func move_clip(from: int, to: int) -> void:
	edit(
		"Move clip",
		func():
			var clip: SpriteClip = clips.pop_at(from)
			clips.insert(to, clip)
			current_index = to
	)


## Adds an empty frame after the current one.
func add_frame() -> void:
	var clip := get_current()
	edit(
		"Add frame",
		func():
			var frame := SpriteClipFrame.new()
			var index := 0
			if not clip.frames.is_empty():
				frame.duration = clip.frames[clip.current_frame].duration
				index = clip.current_frame + 1
			clip.insert_frame(index, frame)
			clip.select_cell(index, clip.current_layer)
	)


## Adds a copy after each of the selected frames.
func duplicate_frames() -> void:
	var clip := get_current()
	if clip.frames.is_empty():
		return
	edit(
		"Duplicate frames",
		func():
			var indices := clip.selected_frames.duplicate()
			indices.sort()
			var copies: Array[int] = []
			for i in indices.size():
				var index: int = indices[i] + i
				clip.insert_frame(index + 1, clip.frames[index].duplicate())
				copies.append(index + 1)
			clip.selected_frames = copies
			clip.current_frame = copies[-1]
	)


func remove_frames() -> void:
	var clip := get_current()
	if clip.frames.is_empty():
		return
	edit(
		"Remove frames",
		func():
			var indices := clip.selected_frames.duplicate()
			indices.sort()
			indices.reverse()
			for index: int in indices:
				clip.remove_frame(index)
			clip.current_frame = clip.selected_frames.min()
			clip.selected_frames = [clip.current_frame]
	)


## Moves the selected frames, or copies of them, to the space before the frame [param to].
func move_frames(to: int, copy := false) -> void:
	var clip := get_current()
	edit(
		"Duplicate frames" if copy else "Move frames",
		func():
			var indices := clip.selected_frames.duplicate()
			indices.sort()
			var moved: Array[SpriteClipFrame] = []
			for index: int in indices:
				moved.append(clip.frames[index].duplicate() if copy else clip.frames[index])
			var target := to
			if not copy:
				for index: int in indices:
					if index < to:
						target -= 1
				for frame in moved:
					clip.frames.erase(frame)
			clip.selected_frames = []
			for i in moved.size():
				if copy:
					clip.insert_frame(target + i, moved[i])
				else:
					clip.frames.insert(target + i, moved[i])  # The tags stay where they are.
				clip.selected_frames.append(target + i)
			clip.current_frame = target
	)


## Adds a tag for the selected frames.
func add_tag(tag: SpriteTag) -> void:
	var clip := get_current()
	edit("Add tag", func(): clip.tags.append(tag))


func remove_tag(tag: SpriteTag) -> void:
	var clip := get_current()
	edit("Remove tag", func(): clip.tags.erase(tag))


## Adds a layer or a group above the current layer.
func add_layer(is_group := false) -> void:
	var clip := get_current()
	var layer_name := _get_unused_layer_name(tr("Group %s") if is_group else tr("Parts %s"))
	edit(
		"Add group" if is_group else "Add layer",
		func():
			var layer := clip.create_layer(layer_name, is_group)
			layer.parent_id = clip.layers[clip.current_layer].parent_id
			clip.layers.insert(clip.current_layer, layer)
			clip.select_cell(clip.current_frame, clip.current_layer)
	)


## Returns the selected layers and all of their children, from top to bottom.
func get_selected_branches() -> Array[SpriteLayer]:
	var clip := get_current()
	var branches: Array[SpriteLayer] = []
	for i in clip.layers.size():
		if i in clip.selected_layers:
			for j in range(i, clip.get_layer_end(i)):
				if not clip.layers[j] in branches:
					branches.append(clip.layers[j])
	return branches


## Adds a copy of the selected layers above the first one of them.
func duplicate_layers() -> void:
	var clip := get_current()
	edit(
		"Duplicate layers",
		func():
			var originals := get_selected_branches()
			var index := clip.layers.find(originals[0])
			var new_ids: Dictionary[int, int] = {}
			var copies := 0
			for original in originals:
				var copy := original.duplicate()
				copy.id = clip.create_layer("").id
				new_ids[original.id] = copy.id
				# The groups come before their children.
				copy.parent_id = new_ids.get(original.parent_id, original.parent_id)
				clip.layers.insert(index + copies, copy)
				copies += 1
				for frame in clip.frames:
					if original.id in frame.parts:
						frame.parts[copy.id] = frame.parts[original.id].duplicate()
			clip.select_cell(clip.current_frame, index)
	)


## At least one layer that can have parts is kept.
func remove_layers() -> void:
	var clip := get_current()
	var removed := get_selected_branches()
	if clip.layers.all(func(layer: SpriteLayer): return layer.is_group or layer in removed):
		return
	edit(
		"Remove layers",
		func():
			for layer in removed:
				clip.layers.erase(layer)
				for frame in clip.frames:
					frame.parts.erase(layer.id)
			clip.select_cell(clip.current_frame, mini(clip.current_layer, clip.layers.size() - 1))
	)


## Moves the selected layers to the space above [param target], or to the bottom if it is
## [code]null[/code]. They become children of the group with the ID [param parent_id].
func move_layers(target: SpriteLayer, parent_id: int) -> void:
	var clip := get_current()
	var moved := get_selected_branches()
	var parent := clip.find_layer(parent_id)
	if parent in moved:
		return
	while target in moved:
		var next := clip.layers.find(target) + 1
		target = clip.layers[next] if next < clip.layers.size() else null
	edit(
		"Move layers",
		func():
			var current := clip.layers[clip.current_layer]
			for layer in moved:
				clip.layers.erase(layer)
			var index := clip.layers.find(target) if target else clip.layers.size()
			for i in moved.size():
				if not clip.find_layer(moved[i].parent_id) in moved:
					moved[i].parent_id = parent_id
				clip.layers.insert(index + i, moved[i])
			clip.select_cell(clip.current_frame, clip.layers.find(current))
	)


## Changes a property of the selected frames.
func set_frame_property(property: StringName, value: Variant) -> void:
	var clip := get_current()
	if clip.frames.is_empty():
		return
	edit(
		"Change frame properties",
		func():
			for index in clip.selected_frames:
				clip.frames[index].set(property, value),
		true
	)


func set_layer_property(layer: SpriteLayer, property: StringName, value: Variant) -> void:
	edit("Change layer properties", func(): layer.set(property, value))


## Changes the size of the current clip, and moves everything in it by [param movement].
func resize_clip(new_size: Vector2i, movement: Vector2i) -> void:
	var clip := get_current()
	new_size = new_size.maxi(1)
	if new_size == clip.size and movement == Vector2i.ZERO:
		return
	edit(
		"Change clip size",
		func():
			var positions: Dictionary[SpritePart, Vector2i] = {}
			for part in clip.get_all_parts():
				positions[part] = clip.get_part_rect(part).position + movement
			clip.size = new_size
			for part in positions:
				part.offset += positions[part] - clip.get_part_rect(part).position
	)


## Makes the current clip as small as possible without cutting off any of its parts.
func fit_clip_to_parts() -> void:
	var clip := get_current()
	var area := Rect2i()
	for part in clip.get_all_parts():
		var part_rect := clip.get_part_rect(part)
		area = area.merge(part_rect) if area.has_area() else part_rect
	if area.has_area():
		resize_clip(area.size, -area.position)


## Removes the parts of the selected cells.
func remove_parts() -> void:
	var clip := get_current()
	if clip.get_selected_parts().is_empty():
		return
	edit(
		"Remove parts",
		func():
			for frame_index in clip.selected_frames:
				for layer_index in clip.selected_layers:
					clip.frames[frame_index].parts.erase(clip.layers[layer_index].id)
	)


## Moves the selected cells, or copies them, by a number of frames and layers.
## Empty cells also replace the cells that they are moved to.
func move_parts(movement: Vector2i, copy := false) -> void:
	var clip := get_current()
	if movement == Vector2i.ZERO or clip.frames.is_empty():
		return
	var frames: Array[int] = []
	var layers: Array[int] = []
	for index in clip.selected_frames:
		frames.append(index + movement.x)
	for index in clip.selected_layers:
		layers.append(index + movement.y)
	if frames.min() < 0 or frames.max() >= clip.frames.size():
		return
	if layers.min() < 0 or layers.max() >= clip.layers.size():
		return
	edit(
		"Duplicate parts" if copy else "Move parts",
		func():
			var parts := _get_selected_cells(clip)
			if not copy:
				for frame_index in clip.selected_frames:
					for layer_index in clip.selected_layers:
						clip.frames[frame_index].parts.erase(clip.layers[layer_index].id)
			_set_cells(clip, parts, frames, layers)
			clip.current_frame += movement.x
			clip.current_layer += movement.y
			clip.selected_frames = frames
			clip.selected_layers = layers
	)


func copy_parts() -> void:
	if not get_current().frames.is_empty():
		_clipboard = _get_selected_cells(get_current())


func can_paste() -> bool:
	return not _clipboard.is_empty()


## Pastes the copied cells. The current cell becomes the top left one of them.
func paste_parts(mode: PasteMode) -> void:
	var clip := get_current()
	if not can_paste():
		return
	edit(
		"Paste parts",
		func():
			var first_frame := clip.current_frame
			if mode == PasteMode.APPEND or clip.frames.is_empty():
				first_frame = clip.frames.size()
			var duration := 1.0
			if not clip.frames.is_empty():
				duration = clip.frames[clip.current_frame].duration
			var frames: Array[int] = []
			for i in _clipboard.size():
				frames.append(first_frame + i)
				if mode != PasteMode.REPLACE or first_frame == clip.frames.size():
					var frame := SpriteClipFrame.new()
					frame.duration = duration
					clip.insert_frame(first_frame + i, frame)
			var layers: Array[int] = []
			for i in _clipboard[0].size():
				layers.append(clip.current_layer + i)
			_set_cells(clip, _clipboard, frames, layers)
			clip.selected_frames = frames
			clip.selected_layers = layers
			clip.current_frame = first_frame
	)


## Adds a part to the first empty cell, starting from the current one.
## Frames are added when there are no empty cells left.
func register_part(asset: Project, frame: Frame, rect: Rect2i) -> void:
	var clip := get_current()
	edit(
		"Register part",
		func():
			var cell := Vector2i(clip.current_frame, _get_first_part_layer())
			while clip.get_part(cell.x, clip.layers[cell.y]):
				cell = get_next_cell(cell)
			var part := SpritePart.new()
			part.asset = asset
			part.frame = frame
			part.rect = rect
			_set_part(cell, part)
	)


## Registers up to [param count] areas that come after the one of the current part,
## from left to right and then from top to bottom.
func import_next_areas(count: int) -> void:
	var clip := get_current()
	var first := _get_current_part()
	if first == null or not first.has_source(_file):
		return
	var parts: Array[SpritePart] = []
	var rect := first.rect
	for i in count:
		rect.position.x += rect.size.x
		if rect.end.x > first.asset.size.x:
			rect.position = Vector2i(0, rect.end.y)
		if rect.end.x > first.asset.size.x or rect.end.y > first.asset.size.y:
			break
		var part := first.duplicate()
		part.rect = rect
		parts.append(part)
	_import(clip, parts)


## Registers the same area of up to [param count] frames that come after the one of the current
## part in its motion.
func import_next_frames(count: int) -> void:
	var clip := get_current()
	var first := _get_current_part()
	if first == null or not first.has_source(_file):
		return
	var parts: Array[SpritePart] = []
	var index := first.asset.frames.find(first.frame)
	for i in range(index + 1, mini(index + 1 + count, first.asset.frames.size())):
		if first.asset.frames[i].motion != first.frame.motion:
			break
		var part := first.duplicate()
		part.frame = first.asset.frames[i]
		parts.append(part)
	_import(clip, parts)


## Returns the frame and layer of the cell that is used after [param cell].
func get_next_cell(cell: Vector2i) -> Vector2i:
	var clip := get_current()
	if register_order == RegisterOrder.FIXED:
		return cell + Vector2i.RIGHT
	var direction := 1 if register_order == RegisterOrder.DOWN else -1
	while true:
		cell.y += direction
		if cell.y < 0 or cell.y >= clip.layers.size():
			cell.x += 1
			cell.y = -1 if direction == 1 else clip.layers.size()
		elif not clip.layers[cell.y].is_group:
			break
	return cell


func serialize() -> Dictionary:
	return {
		"current": current_index,
		"clips": clips.map(func(clip: SpriteClip): return clip.serialize(_file)),
		"export_settings": export_settings,
	}


## All of the image assets must have been loaded before calling this.
func deserialize(dict: Dictionary) -> void:
	export_settings = dict.get("export_settings", {})
	var loaded: Array[SpriteClip] = []
	for clip_data: Dictionary in dict.get("clips", []):
		var clip := SpriteClip.deserialize(clip_data, _file)
		if clip.layers.all(func(layer: SpriteLayer): return layer.is_group):
			clip.layers.append(clip.create_layer(tr("Parts %s") % 1))
		clip.select_cell(0, 0)
		loaded.append(clip)
	if not loaded.is_empty():
		set_clips(loaded, dict.get("current", 0))


## Replaces the clips without adding this to the undo history.
func set_clips(new_clips: Array[SpriteClip], index := 0) -> void:
	clips = new_clips
	select_clip(index)


func _get_current_part() -> SpritePart:
	var clip := get_current()
	return clip.get_part(clip.current_frame, clip.layers[clip.current_layer])


## Adds [param parts] after the current cell, until there is a cell that is not empty.
func _import(clip: SpriteClip, parts: Array[SpritePart]) -> void:
	if parts.is_empty():
		return
	edit(
		"Register part",
		func():
			var cell := Vector2i(clip.current_frame, clip.current_layer)
			for part in parts:
				cell = get_next_cell(cell)
				if clip.get_part(cell.x, clip.layers[cell.y]):
					break
				_set_part(cell, part)
	)


## Returns copies of the parts of the selected cells, or null for empty cells.
func _get_selected_cells(clip: SpriteClip) -> Array[Array]:
	var frames := clip.selected_frames.duplicate()
	var layers := clip.selected_layers.duplicate()
	frames.sort()
	layers.sort()
	var cells: Array[Array] = []
	for frame_index: int in frames:
		var column := []
		for layer_index: int in layers:
			var part := clip.get_part(frame_index, clip.layers[layer_index])
			column.append(part.duplicate() if part else null)
		cells.append(column)
	return cells


## Cells outside of the clip and cells of groups are ignored.
func _set_cells(
	clip: SpriteClip, cells: Array[Array], frames: Array[int], layers: Array[int]
) -> void:
	frames.sort()
	layers.sort()
	for i in cells.size():
		if frames[i] >= clip.frames.size():
			break
		for j in cells[i].size():
			if layers[j] >= clip.layers.size() or clip.layers[layers[j]].is_group:
				continue
			var parts := clip.frames[frames[i]].parts
			if cells[i][j]:
				parts[clip.layers[layers[j]].id] = cells[i][j].duplicate()
			else:
				parts.erase(clip.layers[layers[j]].id)


func _set_part(cell: Vector2i, part: SpritePart) -> void:
	var clip := get_current()
	while cell.x >= clip.frames.size():
		var frame := SpriteClipFrame.new()
		if not clip.frames.is_empty():
			frame.duration = clip.frames[-1].duration
		clip.frames.append(frame)
	clip.frames[cell.x].parts[clip.layers[cell.y].id] = part
	clip.select_cell(cell.x, cell.y)


## Returns the index of the current layer, or if it is a group, of the first one below it
## that can have parts.
func _get_first_part_layer() -> int:
	var clip := get_current()
	for i in clip.layers.size():
		var index := (clip.current_layer + i) % clip.layers.size()
		if not clip.layers[index].is_group:
			return index
	return 0


func _get_unused_layer_name(text: String) -> String:
	var names := get_current().layers.map(func(layer: SpriteLayer): return layer.name)
	var number := 1
	while text % number in names:
		number += 1
	return text % number


func _capture() -> Dictionary:
	return {
		"clips": clips.map(func(clip: SpriteClip): return clip.duplicate()),
		"current": current_index,
	}


func _restore(state: Dictionary) -> void:
	clips.assign(state.clips.map(func(clip: SpriteClip): return clip.duplicate()))
	current_index = state.current
	changed.emit()
