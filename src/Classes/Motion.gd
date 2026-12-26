class_name Motion
extends RefCounted
## A named animation of a project, such as "Idle" or "Walk".
##
## Every [Frame] belongs to one motion. The frames of all motions are in [member Project.frames],
## one motion after the other, and the timeline only shows those of the current motion.
## This way, everything that has to do with layers applies to all motions at once,
## and versions of Pixelorama that do not know about motions can still open the project.
## The motions, and their order, are determined by the frames. See [method Project.get_motions].

enum PlayOrder { FORWARD, BACKWARDS, PING_PONG, PING_PONG_BACKWARDS }

var name := ""
var play_order := PlayOrder.FORWARD
## Multiplies the duration of all frames of the motion.
var duration_scale := 1.0
var user_data := ""  ## User defined data, set in the motion properties.


func _init(_name := "") -> void:
	name = _name


func duplicate() -> Motion:
	var new_motion := Motion.new(name)
	new_motion.play_order = play_order
	new_motion.duration_scale = duration_scale
	new_motion.user_data = user_data
	return new_motion


func starts_backwards() -> bool:
	return play_order in [PlayOrder.BACKWARDS, PlayOrder.PING_PONG_BACKWARDS]


func is_ping_pong() -> bool:
	return play_order in [PlayOrder.PING_PONG, PlayOrder.PING_PONG_BACKWARDS]


func serialize() -> Dictionary:
	var dict := {"name": name, "play_order": play_order, "duration_scale": duration_scale}
	if not user_data.is_empty():
		dict["user_data"] = user_data
	return dict


func deserialize(dict: Dictionary) -> void:
	name = dict.get("name", name)
	play_order = clampi(dict.get("play_order", play_order), 0, PlayOrder.size() - 1) as PlayOrder
	duration_scale = maxf(dict.get("duration_scale", duration_scale), 0.01)
	user_data = dict.get("user_data", user_data)
