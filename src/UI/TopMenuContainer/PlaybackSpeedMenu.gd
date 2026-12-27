class_name PlaybackSpeedMenu
extends PopupMenu
## Changes how fast the timeline plays the animation, without changing the durations of the frames.

const SPEEDS: PackedFloat32Array = [0.25, 0.5, 1.0, 1.5, 2.0]

## Is not saved, so that an animation does not seem to be slower than it really is by accident.
static var speed := 1.0


func _init() -> void:
	for value in SPEEDS:
		add_radio_check_item("%sx" % String.num(value, 2).trim_suffix(".0"))
	id_pressed.connect(func(id: int): speed = SPEEDS[id])
	about_to_popup.connect(_update_items)


func _update_items() -> void:
	for i in SPEEDS.size():
		set_item_checked(i, is_equal_approx(SPEEDS[i], speed))


## Returns how long [param frame] is displayed while the timeline is playing.
static func get_wait_time(frame: Frame, project: Project) -> float:
	return frame.get_duration_in_seconds(project.fps) / speed
