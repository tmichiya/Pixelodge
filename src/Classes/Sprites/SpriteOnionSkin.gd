class_name SpriteOnionSkin
extends RefCounted
## Determines how the frames before and after the current one of a [SpriteClip] are shown.

enum Direction { PREVIOUS, NEXT, BOTH }

var enabled := false
var direction := Direction.BOTH
var loops := false  ## Makes the first frame come after the last one.
var is_in_front := false
var is_tinted := false  ## Shows previous frames in red, and next frames in blue.
var opacity := 0.5


func duplicate() -> SpriteOnionSkin:
	return deserialize(serialize())


func serialize() -> Dictionary:
	return {
		"enabled": enabled,
		"direction": direction,
		"loops": loops,
		"is_in_front": is_in_front,
		"is_tinted": is_tinted,
		"opacity": opacity,
	}


static func deserialize(dict: Dictionary) -> SpriteOnionSkin:
	var onion_skin := SpriteOnionSkin.new()
	onion_skin.enabled = dict.get("enabled", false)
	onion_skin.direction = (clampi(dict.get("direction", 2), 0, Direction.size() - 1) as Direction)
	onion_skin.loops = dict.get("loops", false)
	onion_skin.is_in_front = dict.get("is_in_front", false)
	onion_skin.is_tinted = dict.get("is_tinted", false)
	onion_skin.opacity = clampf(dict.get("opacity", 0.5), 0.0, 1.0)
	return onion_skin
