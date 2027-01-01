extends Node2D

enum { PAST, FUTURE }

var type := PAST
var opacity := 0.6
var blue_red_color := Color.BLUE
var rate := Global.onion_skinning_past_rate

@onready var canvas := get_parent() as Canvas


func _draw() -> void:
	var project := Global.current_project
	if !Global.onion_skinning:
		return
	rate = Global.onion_skinning_past_rate if type == PAST else Global.onion_skinning_future_rate
	if rate <= 0:
		return

	var color := blue_red_color if Global.onion_skinning_blue_red else Color.WHITE
	draw_set_transform(position, rotation, scale)

	var motion_range := project.get_motion_range()
	for i in range(1, rate + 1):
		var change := project.current_frame
		change += i if type == FUTURE else -i
		if change == clampi(change, motion_range.x, motion_range.y):
			var layer_i := 0
			for cel in project.frames[change].cels:
				var layer := project.layers[layer_i]
				if layer.is_visible_in_hierarchy() and not layer.ignore_onion:
					color.a = opacity / i * FolderOpacity.get_total(layer, project.frames[change])
					draw_texture(cel.get_frame_texture(), cel.offset, color)
				layer_i += 1
	draw_set_transform(position, rotation, scale)
