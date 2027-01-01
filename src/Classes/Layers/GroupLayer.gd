class_name GroupLayer
extends BaseLayer
## A class for group layer properties

## The memory that can be used by the textures of the children while they are being blended.
const MAX_BLEND_BYTES := 256 * 1024 * 1024

var expanded := true
## What [member _blended_image] was made of, to find out what has changed since then.
var _blended_inputs: Array[BlendInput] = []
var _blended_metadata: PackedByteArray
var _blended_image: Image  ## The blended children, without the effects of the group.
var _blend_generator := ShaderImageEffect.new()


## An image that is blended together with the other children of the group.
class BlendInput:
	var layer: BaseLayer
	var image: Image
	var offset := Vector2i.ZERO
	var size := Vector2i.ZERO
	## The contents of the image. It does not use memory until the image is changed.
	var data: PackedByteArray

	func _init(_layer: BaseLayer, _image: Image, _offset := Vector2i.ZERO) -> void:
		layer = _layer
		image = _image if is_instance_valid(_image) else Image.new()
		offset = _offset
		if image.get_format() != Image.FORMAT_RGBA8 and not image.is_empty():
			image = Image.new()
			image.copy_from(_image)
			image.convert(Image.FORMAT_RGBA8)
		size = image.get_size()
		data = image.get_data()


func _init(_project: Project, _name := "") -> void:
	super(_project, _name)
	blend_mode = BlendModes.PASS_THROUGH


## Blends all of the images of children layer of the group layer into a single image.
## Only the area that has changed since the last time is being blended.
func blend_children(frame: Frame, animate_params := true, apply_effects := true) -> Image:
	var image := ImageExtended.create_custom(
		project.size.x, project.size.y, false, project.get_image_format(), project.is_indexed()
	)
	if project.uses_frame_palettes():
		image.set_frame_palette(frame.palette)
	if DisplayServer.get_name() == "headless":
		_blend_children_headless(image, frame)
		return image
	var inputs: Array[BlendInput] = []
	_add_blend_inputs(inputs, frame, animate_params, apply_effects)
	if inputs.is_empty():
		return image
	var metadata_image := Image.create(inputs.size(), 4, false, Image.FORMAT_R8)
	for i in inputs.size():
		var layer := inputs[i].layer
		DrawingAlgos.set_layer_metadata_image(
			layer, frame.cels[layer.index], metadata_image, i, true, animate_params, true
		)
	var layers: Array[BaseLayer] = []
	for input in inputs:
		layers.append(input.layer)
	metadata_image = FolderOpacity.add_to_metadata(
		metadata_image,
		FolderOpacity.get_sections(layers, get_children(true), frame, animate_params)
	)
	var changed_rect := _get_changed_rect(inputs, metadata_image.get_data())
	if changed_rect.has_area():
		_blend_inputs(inputs, metadata_image, changed_rect, image)
	for input in inputs:
		# Only the contents are needed from now on.
		input.image = null
		input.layer = null
	_blended_inputs = inputs
	_blended_metadata = metadata_image.get_data()
	image.blit_rect(_blended_image, Rect2i(Vector2i.ZERO, project.size), Vector2i.ZERO)
	if apply_effects:
		image = display_effects(frame.cels[index], animate_params, image)
	return image


func _blend_children_headless(image: Image, frame: Frame) -> void:
	for layer in get_children(false):
		if layer is not GroupLayer:
			DrawingAlgos.blend_layers_headless(
				image, project, layer, frame.cels[layer.index], Vector2i.ZERO
			)
		elif layer.is_blender():
			image.blend_rect(
				layer.blend_children(frame), Rect2i(Vector2i.ZERO, project.size), Vector2i.ZERO
			)
		else:
			var behind: Image = image.duplicate()
			layer._blend_children_headless(image, frame)
			var cel_opacity := frame.cels[layer.index].get_final_opacity(layer)
			if cel_opacity < 1.0:
				FolderOpacity.fade_image(behind, image, cel_opacity)


## Adds the images of the children to [param inputs]. If a child group is set to pass through mode,
## its children are added as separate images, instead of being blended together first.
func _add_blend_inputs(
	inputs: Array[BlendInput], frame: Frame, animate_params: bool, apply_effects: bool
) -> void:
	for layer in get_children(false):
		var cel := frame.cels[layer.index]
		if layer is GroupLayer:
			if layer.is_blender():
				inputs.append(BlendInput.new(layer, layer.blend_children(frame)))
			else:
				layer._add_blend_inputs(inputs, frame, animate_params, apply_effects)
		elif apply_effects and layer.has_visible_effects():
			var cel_image: Image = layer.display_effects(cel, animate_params)
			var offset := cel.offset if layer.use_cel_image_for_effects else Vector2i.ZERO
			inputs.append(BlendInput.new(layer, cel_image, offset))
		else:
			inputs.append(BlendInput.new(layer, cel.get_image(), cel.offset))


## Returns the area where [member _blended_image] is not up to date.
func _get_changed_rect(inputs: Array[BlendInput], metadata: PackedByteArray) -> Rect2i:
	var canvas_rect := Rect2i(Vector2i.ZERO, project.size)
	if (
		not is_instance_valid(_blended_image)
		or _blended_image.get_size() != project.size
		or _blended_inputs.size() != inputs.size()
		or _blended_metadata != metadata
	):
		return canvas_rect
	var changed_rect := Rect2i()
	for i in inputs.size():
		var old := _blended_inputs[i]
		var new := inputs[i]
		if old.offset != new.offset or old.size != new.size:
			return canvas_rect
		if old.data == new.data:
			continue
		var rect := DrawingAlgos.get_changed_rect(old.data, new.data, new.size)
		rect.position += new.offset
		changed_rect = changed_rect.merge(rect) if changed_rect.has_area() else rect
	return changed_rect.intersection(canvas_rect)


## Updates [param rect] of [member _blended_image]. [param target] has the format of the result.
func _blend_inputs(
	inputs: Array[BlendInput], metadata_image: Image, rect: Rect2i, target: ImageExtended
) -> void:
	if not is_instance_valid(_blended_image) or _blended_image.get_size() != project.size:
		_blended_image = Image.create_empty(
			project.size.x, project.size.y, false, project.get_image_format()
		)
	var metadata := ImageTexture.create_from_image(metadata_image)
	# Large areas are divided into strips, so that not all of the layers have to fit into
	# the video memory at once.
	@warning_ignore("integer_division")
	var strip_height := maxi(MAX_BLEND_BYTES / (rect.size.x * 4 * inputs.size()), 16)
	for y in range(rect.position.y, rect.end.y, strip_height):
		var strip := Rect2i(rect.position.x, y, rect.size.x, mini(strip_height, rect.end.y - y))
		var textures: Array[Image] = []
		for input in inputs:
			var texture := Image.create_empty(strip.size.x, strip.size.y, false, Image.FORMAT_RGBA8)
			if not input.image.is_empty():
				texture.blit_rect(
					input.image, Rect2i(Vector2i.ZERO, input.size), input.offset - strip.position
				)
			textures.append(texture)
		var texture_array := Texture2DArray.new()
		texture_array.create_from_images(textures)
		var blended := ImageExtended.create_custom(
			strip.size.x, strip.size.y, false, target.get_format(), target.is_indexed
		)
		if is_instance_valid(target.frame_palette):
			blended.set_frame_palette(target.frame_palette)
		_blend_generator.generate_image(
			blended,
			DrawingAlgos.blend_layers_shader,
			{"layers": texture_array, "metadata": metadata},
			strip.size,
			true,
			false
		)
		_blended_image.blit_rect(blended, Rect2i(Vector2i.ZERO, strip.size), strip.position)


# Overridden Methods:


func serialize() -> Dictionary:
	var data := super.serialize()
	data["type"] = get_layer_type()
	data["expanded"] = expanded
	return data


func deserialize(dict: Dictionary) -> void:
	super.deserialize(dict)
	expanded = dict.expanded


func get_layer_type() -> int:
	return Global.LayerTypes.GROUP


func new_empty_cel() -> BaseCel:
	return GroupCel.new()


func get_default_name(number: int) -> String:
	return tr("Group") + " %s" % number


func accepts_child(_layer: BaseLayer) -> bool:
	return true


func can_layer_be_moved() -> bool:
	return can_layer_be_modified()


func is_blender() -> bool:
	# The alpha of the entire group is needed for masks, so its children have to be blended first.
	return blend_mode != BlendModes.PASS_THROUGH or is_part_of_mask()
