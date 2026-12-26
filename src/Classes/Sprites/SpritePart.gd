class_name SpritePart
extends RefCounted
## An area of a frame of an image asset, placed in a [SpriteClip].
##
## It only refers to the image, so changes to the image also show up in the clip,
## and the same image can be used as often as needed.

enum Rotation { NONE, CLOCKWISE, HALF, COUNTERCLOCKWISE }

var asset: Project
var frame: Frame
var rect := Rect2i()  ## The area of the frame.
## The distance from the position that is determined by the [enum SpriteClip.Pivot] of the clip.
var offset := Vector2i.ZERO
var flip_h := false
var flip_v := false
var rotation := Rotation.NONE  ## Applied after flipping.
var blend_mode := BaseLayer.BlendModes.NORMAL
var opacity := 1.0


func duplicate() -> SpritePart:
	var part := SpritePart.new()
	part.asset = asset
	part.frame = frame
	part.rect = rect
	part.offset = offset
	part.flip_h = flip_h
	part.flip_v = flip_v
	part.rotation = rotation
	part.blend_mode = blend_mode
	part.opacity = opacity
	return part


## Returns [code]false[/code] if the asset or its frame have been deleted.
## The part is kept, because the frame can come back by undoing.
func has_source(file: ProjectFile) -> bool:
	return is_instance_valid(asset) and asset in file.assets and frame in asset.frames


## Returns the size that the part has in the clip.
func get_size() -> Vector2i:
	if rotation in [Rotation.CLOCKWISE, Rotation.COUNTERCLOCKWISE]:
		return Vector2i(rect.size.y, rect.size.x)
	return rect.size


## Returns something that is different if the part looks different, even if its image does not.
func get_appearance() -> Array:
	return [rect, offset, flip_h, flip_v, rotation, blend_mode, opacity]


func serialize(file: ProjectFile) -> Dictionary:
	return {
		"asset": file.assets.find(asset),
		"frame": asset.frames.find(frame),
		"rect": [rect.position.x, rect.position.y, rect.size.x, rect.size.y],
		"offset": [offset.x, offset.y],
		"flip_h": flip_h,
		"flip_v": flip_v,
		"rotation": rotation,
		"blend_mode": blend_mode,
		"opacity": opacity,
	}


## Returns [code]null[/code] if the part refers to something that does not exist.
static func deserialize(dict: Dictionary, file: ProjectFile) -> SpritePart:
	var part := SpritePart.new()
	var asset_index: int = dict.get("asset", -1)
	if asset_index < 0 or asset_index >= file.assets.size():
		return null
	part.asset = file.assets[asset_index]
	var frame_index: int = dict.get("frame", -1)
	if frame_index < 0 or frame_index >= part.asset.frames.size():
		return null
	part.frame = part.asset.frames[frame_index]
	var saved_rect: Array = dict.get("rect", [0, 0, 1, 1])
	var saved_offset: Array = dict.get("offset", [0, 0])
	part.rect = Rect2i(saved_rect[0], saved_rect[1], saved_rect[2], saved_rect[3])
	part.offset = Vector2i(saved_offset[0], saved_offset[1])
	part.flip_h = dict.get("flip_h", false)
	part.flip_v = dict.get("flip_v", false)
	part.rotation = clampi(dict.get("rotation", 0), 0, Rotation.size() - 1) as Rotation
	part.blend_mode = int(dict.get("blend_mode", 0)) as BaseLayer.BlendModes
	part.opacity = clampf(dict.get("opacity", 1.0), 0.0, 1.0)
	return part
