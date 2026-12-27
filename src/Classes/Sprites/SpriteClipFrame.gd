class_name SpriteClipFrame
extends RefCounted
## A column of a [SpriteClip].

var duration := 1.0  ## Multiplies the duration of a frame, like [member Frame.duration].
var is_included := true  ## If [code]false[/code], it is skipped by the animation and exports.
var parts: Dictionary[int, SpritePart] = {}  ## The key is [member SpriteLayer.id].


func duplicate() -> SpriteClipFrame:
	var frame := SpriteClipFrame.new()
	frame.duration = duration
	frame.is_included = is_included
	for layer_id in parts:
		frame.parts[layer_id] = parts[layer_id].duplicate()
	return frame
