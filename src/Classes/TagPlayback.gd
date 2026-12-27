class_name TagPlayback
extends RefCounted
## Plays the frames of the current motion in the order that is set by its [AnimationTag]s,
## for example with a tag that is repeated, or that goes back and forth.

var has_looped := false  ## Whether the animation started again at the last frame change.
var _order: Array[int] = []  ## The indices of the frames in the order in which they are played.
var _position := 0
var _direction := 1
var _goes_back := false  ## If [code]true[/code], the direction changes at the ends of the order.
var _last_frame := -1
var _state := []


## Returns [code]true[/code] if a tag changes the order in which the current motion is played.
static func is_needed(project: Project) -> bool:
	var motion_range := project.get_motion_range()
	for tag in project.animation_tags:
		if tag.changes_playback():
			if tag.from - 1 <= motion_range.y and tag.to - 1 >= motion_range.x:
				return true
	return false


## Returns the indices of the frames in the order in which they are played when starting at
## [param frame_index]. If [param is_finite] is [code]true[/code], tags are not repeated endlessly,
## and an animation that goes back and forth ends with its first frame.
static func get_order(project: Project, frame_index: int, is_finite: bool) -> Array[int]:
	var playback_range := project.get_playback_range()
	var clip := SpriteClip.new()
	clip.play_order = project.get_current_motion().play_order
	for i in range(playback_range.x, playback_range.y + 1):
		var frame := SpriteClipFrame.new()
		frame.is_included = project.frames[i].is_included
		clip.frames.append(frame)
	clip.tags = _get_tags(project, playback_range, is_finite)
	var order: Array[int] = []
	var is_inside := frame_index >= playback_range.x and frame_index <= playback_range.y
	if is_finite or not is_inside:
		order = clip.get_playback(not is_finite)
	else:
		order = clip.get_loop_at(frame_index - playback_range.x)
	for i in order.size():
		order[i] += playback_range.x
	return order


## Starts from the beginning the next time that [method advance] is called.
func reset() -> void:
	_state = []


## Returns the index of the frame that comes after [param frame_index],
## or -1 if the animation is over. If [param is_finite] is [code]false[/code], it never is.
## If [param goes_back] is [code]true[/code], it is played backwards after it has ended.
func advance(
	project: Project, frame_index: int, backwards := false, is_finite := false, goes_back := false
) -> int:
	has_looped = false
	var state := _get_state(project, [backwards, is_finite, goes_back])
	if frame_index != _last_frame or state != _state:
		_state = state
		_order = get_order(project, frame_index, is_finite)
		if backwards:
			_order.reverse()
		_direction = 1
		_position = _order.find(frame_index)
		_goes_back = goes_back and not _is_repeated_endlessly(project, frame_index)
	if _order.is_empty():
		return -1
	_position += _direction
	if _position < 0 or _position >= _order.size():
		if is_finite:
			return -1
		has_looped = true
		if _goes_back:
			_direction = -_direction
			_position = clampi(_position + _direction * 2, 0, _order.size() - 1)
		else:
			_position = posmod(_position, _order.size())
	_last_frame = _order[_position]
	return _last_frame


## Returns everything that has an influence on the order.
func _get_state(project: Project, options: Array[bool]) -> Array:
	return [
		project,
		project.get_motion_range(),
		project.frames.map(func(frame: Frame) -> bool: return frame.is_included),
		project.animation_tags.map(func(tag: AnimationTag) -> Dictionary: return tag.serialize()),
		project.get_current_motion().play_order,
		Global.play_only_tags,
		options
	]


static func _is_repeated_endlessly(project: Project, frame_index: int) -> bool:
	return project.animation_tags.any(
		func(tag: AnimationTag) -> bool: return tag.repeat == 0 and tag.has_frame(frame_index)
	)


## Returns the tags with frame numbers that are relative to [param playback_range].
static func _get_tags(
	project: Project, playback_range: Vector2i, is_finite: bool
) -> Array[SpriteTag]:
	var tags: Array[SpriteTag] = []
	var played_tag: AnimationTag = null
	if Global.play_only_tags:
		for tag in project.animation_tags:
			if tag.has_frame(project.current_frame):
				if played_tag == null or tag.get_size() < played_tag.get_size():
					played_tag = tag
	for tag in project.animation_tags:
		if played_tag and tag != played_tag:
			# Tags around the one that is played have no influence.
			if tag.has_frame(project.current_frame):
				continue
		var sprite_tag := SpriteTag.new()
		sprite_tag.from = maxi(tag.from - 1, playback_range.x) - playback_range.x
		sprite_tag.to = mini(tag.to - 1, playback_range.y) - playback_range.x
		sprite_tag.play_order = tag.play_order
		sprite_tag.repeat = tag.repeat
		if tag == played_tag and not is_finite:
			sprite_tag.repeat = 0
		if sprite_tag.from <= sprite_tag.to:
			tags.append(sprite_tag)
	return tags
