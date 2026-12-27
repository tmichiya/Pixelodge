class_name SpriteClip
extends RefCounted
## An animation that is made by placing [SpritePart]s of the image assets of a [ProjectFile].

## The point of the canvas and of the parts that are at the same position if a part has no offset.
enum Pivot { TOP_LEFT, CENTER, BOTTOM_CENTER }

var name := ""
var size := Vector2i(128, 128)
var pivot := Pivot.CENTER
var play_order := Motion.PlayOrder.FORWARD
var duration_scale := 1.0
## From top to bottom. Groups are followed by their children.
var layers: Array[SpriteLayer] = []
var frames: Array[SpriteClipFrame] = []
var tags: Array[SpriteTag] = []
var onion_skin := SpriteOnionSkin.new()

# What is selected in the sprite panel. Belongs to the clip so that undoing also restores it.
var current_frame := 0
var current_layer := 0
var selected_frames: Array[int] = [0]
var selected_layers: Array[int] = [0]


func _init(_name := "") -> void:
	name = _name


func duplicate() -> SpriteClip:
	var clip := SpriteClip.new(name)
	clip.size = size
	clip.pivot = pivot
	clip.play_order = play_order
	clip.duration_scale = duration_scale
	for layer in layers:
		clip.layers.append(layer.duplicate())
	for frame in frames:
		clip.frames.append(frame.duplicate())
	for tag in tags:
		clip.tags.append(tag.duplicate())
	clip.onion_skin = onion_skin.duplicate()
	clip.current_frame = current_frame
	clip.current_layer = current_layer
	clip.selected_frames = selected_frames.duplicate()
	clip.selected_layers = selected_layers.duplicate()
	return clip


func create_layer(layer_name: String, is_group := false) -> SpriteLayer:
	var layer := SpriteLayer.new()
	layer.name = layer_name
	layer.is_group = is_group
	layer.id = 1
	for other in layers:
		layer.id = maxi(layer.id, other.id + 1)
	return layer


func find_layer(layer_id: int) -> SpriteLayer:
	for layer in layers:
		if layer.id == layer_id:
			return layer
	return null


func get_layer_depth(layer: SpriteLayer) -> int:
	var depth := 0
	var parent := find_layer(layer.parent_id)
	while parent:
		depth += 1
		parent = find_layer(parent.parent_id)
	return depth


func is_layer_visible(layer: SpriteLayer) -> bool:
	while layer:
		if not layer.visible:
			return false
		layer = find_layer(layer.parent_id)
	return true


## Returns [code]false[/code] if the layer is in a collapsed group.
func is_layer_shown_in_list(layer: SpriteLayer) -> bool:
	layer = find_layer(layer.parent_id)
	while layer:
		if not layer.expanded:
			return false
		layer = find_layer(layer.parent_id)
	return true


## Returns the index of the first layer after [param index] that is not one of its children.
func get_layer_end(index: int) -> int:
	var depth := get_layer_depth(layers[index])
	var end := index + 1
	while end < layers.size() and get_layer_depth(layers[end]) > depth:
		end += 1
	return end


## Returns the part of a cell. If [param inherit] is [code]true[/code],
## this can also be the part of a previous frame.
func get_part(frame_index: int, layer: SpriteLayer, inherit := false) -> SpritePart:
	if frame_index < 0 or frame_index >= frames.size() or layer.is_group:
		return null
	if layer.id in frames[frame_index].parts:
		return frames[frame_index].parts[layer.id]
	if inherit and layer.inherits_parts and frame_index > 0:
		return get_part(frame_index - 1, layer, true)
	return null


## Returns the parts that can be seen in a frame, from top to bottom.
func get_visible_parts(frame_index: int) -> Array[SpritePart]:
	var parts: Array[SpritePart] = []
	for layer in layers:
		var part := get_part(frame_index, layer, true)
		if part and is_layer_visible(layer):
			parts.append(part)
	return parts


func get_all_parts() -> Array[SpritePart]:
	var parts: Array[SpritePart] = []
	for frame in frames:
		parts.append_array(frame.parts.values())
	return parts


## Returns the parts of the selected cells. Inherited parts are not included.
func get_selected_parts() -> Array[SpritePart]:
	var parts: Array[SpritePart] = []
	for frame_index in selected_frames:
		for layer_index in selected_layers:
			if layer_index < layers.size():
				var part := get_part(frame_index, layers[layer_index])
				if part:
					parts.append(part)
	return parts


## Returns where the top left corner of something with the size [param part_size] is
## if it does not have an offset.
func get_pivot_position(part_size: Vector2i) -> Vector2i:
	var space := Vector2(size - part_size)
	match pivot:
		Pivot.CENTER:
			return Vector2i((space / 2.0).floor())
		Pivot.BOTTOM_CENTER:
			return Vector2i(floori(space.x / 2.0), int(space.y))
	return Vector2i.ZERO


## Returns the area that [param part] covers in the clip.
func get_part_rect(part: SpritePart) -> Rect2i:
	var part_size := part.get_size()
	return Rect2i(get_pivot_position(part_size) + part.offset, part_size)


## Returns the duration of a frame in seconds.
func get_frame_duration(frame_index: int, fps: float) -> float:
	return frames[frame_index].duration * duration_scale / maxf(fps, 0.01)


## Returns the indices of the frames in the order in which they are played once.
## The first frame is not repeated at the end of a ping-pong animation if [param is_loop] is true.
func get_playback(is_loop := true) -> Array[int]:
	var is_forward := play_order in [Motion.PlayOrder.FORWARD, Motion.PlayOrder.PING_PONG]
	var order := _play_range(0, frames.size() - 1, is_forward, tags)
	if play_order in [Motion.PlayOrder.PING_PONG, Motion.PlayOrder.PING_PONG_BACKWARDS]:
		order.append_array(_play_range(0, frames.size() - 1, not is_forward, tags).slice(1))
		if is_loop and order.size() > 1:
			order.pop_back()
	return order


## Returns the closest frame that is part of the animation in the given direction, or -1.
func get_adjacent_frame(frame_index: int, direction: int, loops: bool) -> int:
	for i in range(1, frames.size()):
		var index := frame_index + direction * i
		if loops:
			index = posmod(index, frames.size())
		elif index < 0 or index >= frames.size():
			return -1
		if frames[index].is_included:
			return index
	return -1


## Returns the frames that get repeated when starting to play at [param frame_index].
## This is the whole clip, unless the frame has a tag that is repeated endlessly.
func get_loop_at(frame_index: int) -> Array[int]:
	var smallest: SpriteTag = null
	for tag in tags:
		if tag.repeat == 0 and tag.has_frame(frame_index):
			if smallest == null or smallest.contains(tag):
				smallest = tag
	if smallest == null:
		return get_playback()
	var order := _play_tag(smallest, true, tags)
	if smallest.is_ping_pong() and order.size() > 1:
		order.pop_back()
	return order


## Returns the frames from [param from] to [param to] in the order in which they are played,
## including the repetitions of [param inner_tags]. Tags that only partially overlap with one
## that comes before them are ignored.
func _play_range(from: int, to: int, is_forward: bool, inner_tags: Array[SpriteTag]) -> Array[int]:
	var order: Array[int] = []
	var index := from if is_forward else to
	while index >= from and index <= to:
		var next_tag: SpriteTag = null
		for tag in inner_tags:
			var starts_here := tag.from == index if is_forward else tag.to == index
			if starts_here and tag.from >= from and tag.to <= to:
				if next_tag == null or tag.contains(next_tag):
					next_tag = tag
		if next_tag:
			order.append_array(_play_tag(next_tag, is_forward, inner_tags))
			index = next_tag.to + 1 if is_forward else next_tag.from - 1
		else:
			if frames[index].is_included:
				order.append(index)
			index += 1 if is_forward else -1
	return order


func _play_tag(tag: SpriteTag, is_forward: bool, all_tags: Array[SpriteTag]) -> Array[int]:
	var inner_tags: Array[SpriteTag] = []
	for other in all_tags:
		if other != tag and tag.contains(other):
			inner_tags.append(other)
	var order: Array[int] = []
	var direction := is_forward != tag.starts_backwards()
	var times := tag.repeat
	if times == 0:
		times = 2 if tag.is_ping_pong() else 1
	for i in times:
		var frame_range := _play_range(
			tag.from, mini(tag.to, frames.size() - 1), direction, inner_tags
		)
		if tag.is_ping_pong():
			# The frame at the turning point is not repeated.
			order.append_array(frame_range if i == 0 else frame_range.slice(1))
			direction = not direction
		else:
			order.append_array(frame_range)
	return order


## Adds a frame, and moves the tags after it. Tags around it become longer.
func insert_frame(index: int, frame: SpriteClipFrame) -> void:
	frames.insert(index, frame)
	for tag in tags:
		if index <= tag.from:
			tag.from += 1
		if index <= tag.to:
			tag.to += 1


func remove_frame(index: int) -> void:
	frames.remove_at(index)
	for tag: SpriteTag in tags.duplicate():
		if index < tag.from:
			tag.from -= 1
		if index <= tag.to:
			tag.to -= 1
		if tag.to < tag.from:
			tags.erase(tag)


func select_cell(frame_index: int, layer_index: int) -> void:
	current_frame = frame_index
	current_layer = layer_index
	selected_frames = [frame_index]
	selected_layers = [layer_index]


## Makes sure that only things that exist are selected.
func validate_selection() -> void:
	current_frame = clampi(current_frame, 0, maxi(frames.size() - 1, 0))
	current_layer = clampi(current_layer, 0, maxi(layers.size() - 1, 0))
	selected_frames = selected_frames.filter(func(i: int): return i < frames.size())
	selected_layers = selected_layers.filter(func(i: int): return i < layers.size())
	if not current_frame in selected_frames:
		selected_frames = [current_frame]
	if not current_layer in selected_layers:
		selected_layers = [current_layer]


func serialize(file: ProjectFile) -> Dictionary:
	var frame_data := []
	for frame in frames:
		var part_data := {}
		for layer_id in frame.parts:
			if frame.parts[layer_id].has_source(file):
				part_data[layer_id] = frame.parts[layer_id].serialize(file)
		frame_data.append(
			{"duration": frame.duration, "is_included": frame.is_included, "parts": part_data}
		)
	return {
		"name": name,
		"size": [size.x, size.y],
		"pivot": pivot,
		"play_order": play_order,
		"duration_scale": duration_scale,
		"layers": layers.map(func(layer: SpriteLayer): return layer.serialize()),
		"frames": frame_data,
		"tags": tags.map(func(tag: SpriteTag): return tag.serialize()),
		"onion_skin": onion_skin.serialize(),
	}


static func deserialize(dict: Dictionary, file: ProjectFile) -> SpriteClip:
	var clip := SpriteClip.new(dict.get("name", ""))
	var saved_size: Array = dict.get("size", [128, 128])
	clip.size = Vector2i(saved_size[0], saved_size[1]).maxi(1)
	clip.pivot = clampi(dict.get("pivot", 1), 0, Pivot.size() - 1) as Pivot
	clip.play_order = (
		clampi(dict.get("play_order", 0), 0, Motion.PlayOrder.size() - 1) as Motion.PlayOrder
	)
	clip.duration_scale = maxf(dict.get("duration_scale", 1.0), 0.01)
	for layer_data: Dictionary in dict.get("layers", []):
		clip.layers.append(SpriteLayer.deserialize(layer_data))
	for frame_data: Dictionary in dict.get("frames", []):
		var frame := SpriteClipFrame.new()
		frame.duration = maxf(frame_data.get("duration", 1.0), 0.0)
		frame.is_included = frame_data.get("is_included", true)
		var part_data: Dictionary = frame_data.get("parts", {})
		for layer_id: String in part_data:
			var part := SpritePart.deserialize(part_data[layer_id], file)
			if part and clip.find_layer(int(layer_id)):
				frame.parts[int(layer_id)] = part
		clip.frames.append(frame)
	for tag_data: Dictionary in dict.get("tags", []):
		var tag := SpriteTag.deserialize(tag_data)
		if tag.to < clip.frames.size():
			clip.tags.append(tag)
	clip.onion_skin = SpriteOnionSkin.deserialize(dict.get("onion_skin", {}))
	return clip
