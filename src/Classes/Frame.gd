class_name Frame
extends RefCounted
## A class for frame properties.
## A frame is a collection of cels, for each layer.

signal is_included_changed

var cels: Array[BaseCel]  ## The array containing all of the frame's [BaseCel]s. One for each layer.
var duration := 1.0  ## The duration multiplier. This allows for individual frame timing.
## If [code]false[/code], the frame is skipped when the animation is played or exported.
var is_included := true:
	set(value):
		is_included = value
		is_included_changed.emit()
## The [Motion] that this frame belongs to. Set by the [Project], if it is [code]null[/code].
var motion: Motion
## The palette of the frame, only if [member Project.per_frame_palette] is enabled.
var palette: Palette
var user_data := ""  ## User defined data, set in the frame properties.


func _init(_cels: Array[BaseCel] = [], _duration := 1.0) -> void:
	cels = _cels
	duration = _duration


func get_duration_in_seconds(fps: float) -> float:
	return duration * _get_motion_duration_scale() * (1.0 / fps)


func set_duration_in_seconds(seconds: float, fps: float) -> void:
	duration = seconds * fps / _get_motion_duration_scale()


func _get_motion_duration_scale() -> float:
	return motion.duration_scale if is_instance_valid(motion) else 1.0


func position_in_seconds(project: Project, start_from := 0) -> float:
	var pos := 0.0
	var index := project.frames.find(self)
	if index > start_from:
		for i in range(start_from, index):
			if i >= 0:
				var frame := project.frames[i]
				pos += frame.get_duration_in_seconds(project.fps)
			else:
				pos += 1.0 / project.fps
	else:
		if start_from >= project.frames.size():
			return -1.0
		for i in range(start_from, index, -1):
			var frame := project.frames[i]
			pos -= frame.get_duration_in_seconds(project.fps)
	return pos
