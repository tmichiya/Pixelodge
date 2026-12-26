class_name SpriteGIFExporter
extends RefCounted
## Saves a [SpriteClip] as an animated GIF file.

signal progressed

const MAX_IMAGE_SIZE := 16384

var scale := 1
var is_transparent := true
var background_color := Color.WHITE  ## Is only used if the background is not transparent.
var loops := true


## Returns the images of the animation and their durations, with every repetition of the tags.
func get_frames(sprites: SpriteClips, clip: SpriteClip) -> Array[AImgIOFrame]:
	var images: Dictionary[int, Image] = {}
	var frames: Array[AImgIOFrame] = []
	for frame_index in clip.get_playback(loops):
		if not frame_index in images:
			images[frame_index] = _get_image(sprites, clip, frame_index)
		var frame := AImgIOFrame.new()
		frame.content = images[frame_index]
		frame.duration = clip.get_frame_duration(frame_index, Global.current_project.fps)
		frames.append(frame)
	return frames


func save(frames: Array[AImgIOFrame], path: String) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var exporter := GIFAnimationExporter.new()
	exporter.loops = loops
	await exporter.export_animation(frames, 0, self, "_on_frame_saved", [], file)
	return file.get_error()


func _get_image(sprites: SpriteClips, clip: SpriteClip, frame_index: int) -> Image:
	var image := sprites.renderer.get_frame_image(clip, frame_index)
	if is_transparent:
		# Pixels of a GIF file are either transparent or opaque.
		for x in image.get_width():
			for y in image.get_height():
				var color := image.get_pixel(x, y)
				if color.a > 0.0 and color.a < 1.0:
					color.a = 1.0 if color.a >= 0.5 else 0.0
					image.set_pixel(x, y, color)
				if color.a == 0.0:
					image.set_pixel(x, y, Color.TRANSPARENT)
	else:
		var background := Image.create(clip.size.x, clip.size.y, false, Image.FORMAT_RGBA8)
		background.fill(Color(background_color, 1.0))
		background.blend_rect(image, Rect2i(Vector2i.ZERO, clip.size), Vector2i.ZERO)
		image = background
	if scale > 1:
		image.resize(clip.size.x * scale, clip.size.y * scale, Image.INTERPOLATE_NEAREST)
	return image


func _on_frame_saved() -> void:
	progressed.emit()
