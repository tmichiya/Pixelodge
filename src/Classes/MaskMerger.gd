class_name MaskMerger
extends RefCounted
## Finds out what merged layers have to be, so that the picture does not change if the layer that
## they belong to is not merged together with them. Masks stay a mask, and clipped layers stay
## clipped.

const COMBINE_MASKS_SHADER := preload("res://src/Shaders/CombineMasks.gdshader")


## Returns the masks that are combined by merging the layers with the given [param indices], or
## nothing if there are also other layers, or the layer that the masks belong to. Hidden masks are
## only returned if all of them are hidden, because they do not have an effect.
static func get_masks(project: Project, indices: PackedInt32Array) -> Array[BaseLayer]:
	var masks := _get_top_layers(project, indices)
	var masked_layer := masks[0].get_masked_layer() if not masks.is_empty() else null
	if masked_layer == null or indices.has(masked_layer.index):
		return []
	for mask in masks:
		if mask.get_masked_layer() != masked_layer:
			return []
	var visible_masks := masks.filter(func(mask: BaseLayer) -> bool: return mask.visible)
	return masks if visible_masks.is_empty() else visible_masks


## Only the places that every one of the masks would show are shown, if there is any mask with
## this mode. Otherwise, all of the places that are hidden by any mask are hidden.
static func get_mode(masks: Array[BaseLayer]) -> BaseLayer.MaskModes:
	for mask in masks:
		if mask.mask_mode == BaseLayer.MaskModes.SHOW:
			return BaseLayer.MaskModes.SHOW
	return BaseLayer.MaskModes.HIDE


## Returns [code]true[/code] if all of the layers are clipped to the same layer, and that layer is
## not merged. They can be merged together with their own masks.
static func are_clipped(project: Project, indices: PackedInt32Array) -> bool:
	var clipping_base: BaseLayer = null
	for layer in _get_top_layers(project, indices):
		var masked_layer := layer.get_masked_layer()
		if masked_layer and (not layer.visible or indices.has(masked_layer.index)):
			continue
		var layer_base := layer.get_clipping_base()
		if layer_base == null or indices.has(layer_base.index):
			return false
		if clipping_base and layer_base != clipping_base:
			return false
		clipping_base = layer_base
	return clipping_base != null


static func merge(project: Project, frame: Frame, masks: Array[BaseLayer]) -> ImageExtended:
	var images: Array[Image] = []
	var metadata := Image.create_empty(masks.size(), 2, false, Image.FORMAT_R8)
	for i in masks.size():
		var mask := masks[i]
		var cel := frame.cels[mask.index]
		var image: Image
		if mask is GroupLayer:
			image = (mask as GroupLayer).blend_children(frame)
		else:
			image = mask.display_effects(cel)
			if mask.use_cel_image_for_effects:
				image = project.crop_image_to_project_size(image, cel.offset)
		images.append(image)
		metadata.set_pixel(i, 0, Color(cel.get_final_opacity(mask), 0.0, 0.0))
		if mask.mask_mode == BaseLayer.MaskModes.SHOW:
			metadata.set_pixel(i, 1, Color.RED)
	var texture_array := Texture2DArray.new()
	texture_array.create_from_images(images)
	var params := {"layers": texture_array, "metadata": ImageTexture.create_from_image(metadata)}
	var result := ImageExtended.create_custom(
		project.size.x, project.size.y, false, project.get_image_format(), project.is_indexed()
	)
	var generator := ShaderImageEffect.new()
	generator.generate_image(result, COMBINE_MASKS_SHADER, params, project.size)
	return result


## Returns the layers that are not inside of a group that is also going to be merged.
static func _get_top_layers(project: Project, indices: PackedInt32Array) -> Array[BaseLayer]:
	var layers: Array[BaseLayer] = []
	for i in indices:
		var is_inside := project.layers[i].get_ancestors().any(
			func(ancestor: BaseLayer) -> bool: return indices.has(ancestor.index)
		)
		if not is_inside:
			layers.append(project.layers[i])
	return layers
