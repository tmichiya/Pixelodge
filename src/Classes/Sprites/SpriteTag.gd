class_name SpriteTag
extends RefCounted
## A named range of the frames of a [SpriteClip], that can have its own play order.

var name := ""
var color := Color("5b6ee1")
var from := 0  ## The index of the first frame.
var to := 0  ## The index of the last frame.
var play_order := Motion.PlayOrder.FORWARD
## How often the range is played. Going back in a ping-pong animation counts as another time.
## If it is 0, the range is repeated until the animation is stopped,
## but only when it starts playing from inside of the range.
var repeat := 1


func duplicate() -> SpriteTag:
	var tag := SpriteTag.new()
	tag.name = name
	tag.color = color
	tag.from = from
	tag.to = to
	tag.play_order = play_order
	tag.repeat = repeat
	return tag


func has_frame(frame_index: int) -> bool:
	return frame_index >= from and frame_index <= to


func contains(other: SpriteTag) -> bool:
	return other.from >= from and other.to <= to


func starts_backwards() -> bool:
	return play_order in [Motion.PlayOrder.BACKWARDS, Motion.PlayOrder.PING_PONG_BACKWARDS]


func is_ping_pong() -> bool:
	return play_order in [Motion.PlayOrder.PING_PONG, Motion.PlayOrder.PING_PONG_BACKWARDS]


func serialize() -> Dictionary:
	return {
		"name": name,
		"color": color.to_html(),
		"from": from,
		"to": to,
		"play_order": play_order,
		"repeat": repeat,
	}


static func deserialize(dict: Dictionary) -> SpriteTag:
	var tag := SpriteTag.new()
	tag.name = dict.get("name", "")
	tag.color = Color(dict.get("color", "5b6ee1"))
	tag.from = maxi(dict.get("from", 0), 0)
	tag.to = maxi(dict.get("to", 0), tag.from)
	tag.play_order = (
		clampi(dict.get("play_order", 0), 0, Motion.PlayOrder.size() - 1) as Motion.PlayOrder
	)
	tag.repeat = maxi(dict.get("repeat", 1), 0)
	return tag
