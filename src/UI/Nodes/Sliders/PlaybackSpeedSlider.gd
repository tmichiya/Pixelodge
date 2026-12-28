class_name PlaybackSpeedSlider
extends PresetSlider
## Changes how fast a preview is played, without changing the frame rate of the project.

const SPEEDS: PackedFloat32Array = [0.5, 0.75, 1, 1.5, 2]


func _init() -> void:
	super()
	presets = SPEEDS
	slider.min_value = SPEEDS[0]
	slider.max_value = SPEEDS[-1]
	slider.step = 0.05
	slider.snap_step = 0.25
	slider.suffix = "x"
	slider.custom_minimum_size = Vector2(64, 24)
	slider.tooltip_text = "Speed of the preview"
	display(1)
