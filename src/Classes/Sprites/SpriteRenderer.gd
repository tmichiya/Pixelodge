class_name SpriteRenderer
extends RefCounted
## Creates the images of the parts and frames of the [SpriteClip]s of a [ProjectFile].
##
## The images are kept until something that they depend on changes.

const MAX_CACHED_FRAMES := 256

var _file: ProjectFile
var _sources: Dictionary[Frame, Dictionary] = {}
var _frames: Dictionary[int, Texture2D] = {}
var _asset_keys: Dictionary[Project, int] = {}
var _asset_keys_time := -1
var _frame_versions: Dictionary[Frame, int] = {}


func _init(file: ProjectFile) -> void:
	_file = file


func clear() -> void:
	_sources.clear()
	_frames.clear()
	_asset_keys.clear()
	_frame_versions.clear()


## Has to be called to see changes of [param frame] that are not a part of the undo history yet,
## for example while the user is drawing.
func refresh_frame(frame: Frame) -> void:
	_frame_versions[frame] = _frame_versions.get(frame, 0) + 1


## Returns a number that changes if any of the assets look different than before.
func get_assets_key() -> int:
	return _file.assets.map(_get_asset_key).hash()


## Returns the image of [param part] the way it is placed in the clip.
func get_part_image(part: SpritePart) -> Image:
	var image := Image.create(
		maxi(part.rect.size.x, 1), maxi(part.rect.size.y, 1), false, Image.FORMAT_RGBA8
	)
	if part.has_source(_file):
		image.blit_rect(_get_source_image(part.asset, part.frame), part.rect, Vector2i.ZERO)
	transform_image(image, part)
	return image


## Flips and rotates [param image] like [param part].
static func transform_image(image: Image, part: SpritePart) -> void:
	if part.flip_h:
		image.flip_x()
	if part.flip_v:
		image.flip_y()
	match part.rotation:
		SpritePart.Rotation.CLOCKWISE:
			image.rotate_90(CLOCKWISE)
		SpritePart.Rotation.HALF:
			image.rotate_180()
		SpritePart.Rotation.COUNTERCLOCKWISE:
			image.rotate_90(COUNTERCLOCKWISE)


func get_part_texture(part: SpritePart) -> Texture2D:
	return _get_cached_texture([&"part", _get_part_key(part)], func(): return get_part_image(part))


func get_frame_texture(clip: SpriteClip, frame_index: int) -> Texture2D:
	var parts := clip.get_visible_parts(frame_index)
	return _get_cached_texture(
		[clip.size, clip.pivot, parts.map(_get_part_key)], func(): return blend_parts(clip, parts)
	)


func get_frame_image(clip: SpriteClip, frame_index: int) -> Image:
	return blend_parts(clip, clip.get_visible_parts(frame_index))


## Blends [param parts], which are sorted from top to bottom.
func blend_parts(clip: SpriteClip, parts: Array[SpritePart]) -> Image:
	var result := Image.create(clip.size.x, clip.size.y, false, Image.FORMAT_RGBA8)
	var is_simple := parts.all(
		func(part: SpritePart):
			return part.opacity >= 1.0 and part.blend_mode == BaseLayer.BlendModes.NORMAL
	)
	if is_simple or DisplayServer.get_name() == "headless":
		for i in range(parts.size() - 1, -1, -1):
			var image := get_part_image(parts[i])
			if parts[i].opacity < 1.0:
				for x in image.get_width():
					for y in image.get_height():
						var color := image.get_pixel(x, y)
						color.a *= parts[i].opacity
						image.set_pixel(x, y, color)
			result.blend_rect(
				image,
				Rect2i(Vector2i.ZERO, image.get_size()),
				clip.get_part_rect(parts[i]).position
			)
		return result
	# See [method DrawingAlgos.set_layer_metadata_image]. The first layer is an empty one,
	# so that the blend mode of the bottom part has nothing to be blended with.
	var images: Array[Image] = [result.duplicate()]
	var metadata := Image.create(parts.size() + 1, 4, false, Image.FORMAT_R8)
	metadata.set_pixel(0, 1, Color.RED)
	for i in range(parts.size() - 1, -1, -1):
		var part := parts[i]
		var part_image := get_part_image(part)
		var layer_image: Image = result.duplicate()
		layer_image.blit_rect(
			part_image,
			Rect2i(Vector2i.ZERO, part_image.get_size()),
			clip.get_part_rect(part).position
		)
		metadata.set_pixel(images.size(), 0, Color(part.blend_mode / 255.0, 0, 0))
		metadata.set_pixel(images.size(), 1, Color(part.opacity, 0, 0))
		images.append(layer_image)
	var texture_array := Texture2DArray.new()
	texture_array.create_from_images(images)
	var params := {"layers": texture_array, "metadata": ImageTexture.create_from_image(metadata)}
	var effect := ShaderImageEffect.new()
	effect.generate_image(result, DrawingAlgos.blend_layers_shader, params, clip.size)
	return result


func _get_source_image(asset: Project, frame: Frame) -> Image:
	var key := get_source_key(asset, frame)
	if frame in _sources and _sources[frame].key == key:
		return _sources[frame].image
	var image := Image.create(asset.size.x, asset.size.y, false, Image.FORMAT_RGBA8)
	DrawingAlgos.blend_layers(image, frame, Vector2i.ZERO, asset)
	_sources[frame] = {"key": key, "image": image}
	return image


## Returns a number that changes if [param frame] of [param asset] looks different than before.
func get_source_key(asset: Project, frame: Frame) -> int:
	return [_get_asset_key(asset), frame.get_instance_id(), _frame_versions.get(frame, 0)].hash()


func _get_part_key(part: SpritePart) -> Array:
	if not part.has_source(_file):
		return [0, part.get_appearance()]
	return [get_source_key(part.asset, part.frame), part.get_appearance()]


## The keys can't change in the middle of a frame of the application.
func _get_asset_key(asset: Project) -> int:
	if _asset_keys_time != Engine.get_process_frames():
		_asset_keys_time = Engine.get_process_frames()
		_asset_keys.clear()
	if not asset in _asset_keys:
		var values := [asset.get_instance_id(), asset.content_version, asset.size]
		for layer in asset.layers:
			values.append([layer.visible, layer.opacity, layer.blend_mode, layer.mask_mode])
		if asset.is_indexed() and is_instance_valid(Palettes.current_palette):
			for index in Palettes.current_palette.colors:
				values.append(Palettes.current_palette.colors[index].color)
		_asset_keys[asset] = values.hash()
	return _asset_keys[asset]


func _get_cached_texture(values: Array, create_image: Callable) -> Texture2D:
	var key := values.hash()
	if not key in _frames:
		if _frames.size() >= MAX_CACHED_FRAMES:
			_frames.clear()
		_frames[key] = ImageTexture.create_from_image(create_image.call())
	return _frames[key]
