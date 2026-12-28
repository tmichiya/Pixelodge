class_name AnimationPlayback
extends RefCounted
## Plays a motion or a [SpriteClip] of the current project for the [AnimationPreview].
##
## This has its own position, so that the frame that is being edited does not change.

enum Source { CURRENT_MOTION, MOTION, CLIP }

## How many frames can be skipped at once. More of them are only due if the program was stuck.
const MAX_SKIPPED_FRAMES := 100
const SHORTEST_DURATION := 0.01

var source := Source.CURRENT_MOTION
var frame_index := 0  ## The position inside of the motion or clip.
var is_playing := false
var speed := 1.0  ## Does not affect the frame rate of the project.

var _plays_once := false
var _time := 0.0  ## How long the frame has been shown, in frames instead of seconds.
var _order: Array[int] = []
var _position := 0
var _loop_start := 0  ## Tags that are repeated endlessly only affect animations that start in them.
var _motion: Motion
var _clip: SpriteClip
var _source_name := ""


func select_current_motion() -> void:
	source = Source.CURRENT_MOTION
	_restart()


func select_motion(motion: Motion) -> void:
	source = Source.MOTION
	_motion = motion
	_source_name = motion.name
	_restart()


func select_clip(clip: SpriteClip) -> void:
	source = Source.CLIP
	_clip = clip
	_source_name = clip.name
	_restart()


## Returns the motion that is played, or [code]null[/code] if it is a clip.
func get_motion() -> Motion:
	return null if source == Source.CLIP else _motion


## Returns the clip that is played, or [code]null[/code] if it is a motion.
func get_clip() -> SpriteClip:
	return _clip if source == Source.CLIP else null


## Finds the motion or clip again, since undoing replaces them, and other projects have others.
func refresh() -> void:
	var project := Global.current_project
	if source == Source.CLIP:
		var clips := project.file.sprites.clips
		if not _clip in clips:
			_clip = null
			for clip in clips:
				if clip.name == _source_name:
					_clip = clip
		if _clip:
			_source_name = _clip.name
		else:
			select_current_motion()
	if source == Source.MOTION:
		var motions := project.get_motions()
		if not _motion in motions:
			_motion = null
			for motion in motions:
				if motion.name == _source_name:
					_motion = motion
		if _motion:
			_source_name = _motion.name
		else:
			select_current_motion()
	if source == Source.CURRENT_MOTION:
		var motion := project.get_current_motion()
		if motion != _motion:
			_motion = motion
			_restart()
	frame_index = clampi(frame_index, 0, maxi(get_frame_count() - 1, 0))


func get_frame_count() -> int:
	if source == Source.CLIP:
		return _clip.frames.size()
	var motion_range := Global.current_project.get_motion_range(_motion)
	return motion_range.y - motion_range.x + 1


## Returns the frame of the project that is shown, if a motion is played.
func get_project_frame() -> Frame:
	var project := Global.current_project
	return project.frames[project.get_motion_range(_motion).x + frame_index]


func play() -> void:
	_plays_once = false
	is_playing = true
	_loop_start = frame_index
	_order.clear()


## Plays from the first frame to the last one, and stops there.
func play_once() -> void:
	_order = _create_timeline().get_playback(false)
	if _order.is_empty():
		return
	_plays_once = true
	is_playing = true
	_time = 0
	_position = 0
	frame_index = _order[0]


func stop() -> void:
	is_playing = false
	_time = 0


## Shows the next frame that is part of the animation, or the previous one.
func step(direction: int) -> void:
	stop()
	var next := _create_timeline().get_adjacent_frame(frame_index, direction, true)
	if next != -1:
		frame_index = next


## The frame rate can change at any time, and is used immediately.
func advance(seconds: float) -> void:
	if not is_playing:
		return
	_time += seconds * speed * Global.current_project.fps
	for i in MAX_SKIPPED_FRAMES:
		var duration := maxf(_get_duration(), SHORTEST_DURATION)
		if _time < duration:
			return
		_time -= duration
		if not _show_next_frame():
			return
	_time = 0


func _restart() -> void:
	frame_index = 0
	_time = 0
	_loop_start = 0
	_order.clear()
	if _plays_once:
		stop()
		_plays_once = false


func _get_duration() -> float:
	if source == Source.CLIP:
		return _clip.frames[frame_index].duration * _clip.duration_scale if _clip.frames else 1.0
	return get_project_frame().duration * _motion.duration_scale


func _show_next_frame() -> bool:
	var timeline := _create_timeline()
	if timeline.frames.is_empty():
		_time = 0
		return false
	var order := timeline.get_playback(false) if _plays_once else timeline.get_loop_at(_loop_start)
	if order.is_empty():
		_time = 0
		return false
	if order != _order or _position >= order.size() or order[_position] != frame_index:
		_order = order
		_position = order.find(frame_index)
	_position += 1
	if _position >= order.size():
		if _plays_once:
			_position = 0
			_plays_once = false
			stop()
			return false
		_position = 0
	frame_index = order[_position]
	return true


## Returns a clip that has the same order as the motion.
func _create_timeline() -> SpriteClip:
	if source == Source.CLIP:
		return _clip
	var project := Global.current_project
	var motion_range := project.get_motion_range(_motion)
	var timeline := SpriteClip.new()
	timeline.play_order = _motion.play_order
	for i in range(motion_range.x, motion_range.y + 1):
		var frame := SpriteClipFrame.new()
		frame.is_included = project.frames[i].is_included
		timeline.frames.append(frame)
	for tag in project.animation_tags:
		var from := maxi(tag.from - 1, motion_range.x) - motion_range.x
		var to := mini(tag.to - 1, motion_range.y) - motion_range.x
		if from <= to:
			var sprite_tag := SpriteTag.new()
			sprite_tag.from = from
			sprite_tag.to = to
			sprite_tag.play_order = tag.play_order
			sprite_tag.repeat = tag.repeat
			timeline.tags.append(sprite_tag)
	return timeline
