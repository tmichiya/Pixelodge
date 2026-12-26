class_name HiddenAreaLock
extends RefCounted
## Prevents drawing on the areas of a cel that are covered by the visible layers above it.

var enabled := false
## The covered area of each cel. White pixels are covered. Needs to be cleared before every stroke.
var _masks: Dictionary[BaseCel, Image] = {}


## Has to be called before drawing, as the other layers may have changed.
func clear_cache() -> void:
	_masks.clear()


## Returns [code]true[/code] if the pixel at [param canvas_pos] should not be drawn on.
func is_hidden(cel: BaseCel, canvas_pos: Vector2i) -> bool:
	if not enabled or not is_instance_valid(cel):
		return false
	var mask := get_mask(cel)
	if not Rect2i(Vector2i.ZERO, mask.get_size()).has_point(canvas_pos):
		return false
	return mask.get_pixelv(canvas_pos).a > 0.0


## Brings back the covered pixels of [param image]. [param before] is the same image from before
## it was changed, and [param position] is where both of them are located in the canvas.
func restore(cel: BaseCel, image: Image, before: Image, position := Vector2i.ZERO) -> void:
	if not enabled:
		return
	var rect := Rect2i(position, image.get_size())
	image.blit_rect_mask(
		before, get_mask(cel).get_region(rect), Rect2i(Vector2i.ZERO, rect.size), Vector2i.ZERO
	)


func get_mask(cel: BaseCel) -> Image:
	if not _masks.has(cel):
		_masks[cel] = _create_mask(cel)
	return _masks[cel]


func _create_mask(cel: BaseCel) -> Image:
	var project := Global.current_project
	var mask := Image.create_empty(project.size.x, project.size.y, false, Image.FORMAT_RGBA8)
	var frame := cel.get_frame(project)
	if not is_instance_valid(frame):
		return mask
	var layer_index := frame.cels.find(cel)
	project.order_layers(project.frames.find(frame))
	var order := project.ordered_layers.duplicate()
	project.order_layers()
	for i in range(order.find(layer_index) + 1, order.size()):
		var upper_layer := project.layers[order[i]]
		if upper_layer.mask_mode != BaseLayer.MaskModes.NONE:
			continue
		if upper_layer is GroupLayer or not upper_layer.is_visible_in_hierarchy():
			continue
		if _is_clipped_to_upper_layer(upper_layer, layer_index):
			continue
		var upper_cel := frame.cels[order[i]]
		var upper_image := upper_cel.get_image()
		if not is_instance_valid(upper_image) or upper_image.is_empty():
			continue
		var white := Image.create_empty(
			upper_image.get_width(), upper_image.get_height(), false, Image.FORMAT_RGBA8
		)
		white.fill(Color.WHITE)
		var alpha := Image.new()
		alpha.copy_from(upper_image)
		alpha.convert(Image.FORMAT_RGBA8)
		mask.blit_rect_mask(white, alpha, Rect2i(Vector2i.ZERO, white.get_size()), upper_cel.offset)
	return mask


## Clipped layers are only visible inside of the layer they are clipped to,
## so they don't cover anything more than what it already does.
func _is_clipped_to_upper_layer(layer: BaseLayer, drawn_layer_index: int) -> bool:
	if not layer.clipping_mask:
		return false
	var project := Global.current_project
	for i in range(layer.index - 1, drawn_layer_index, -1):
		var other := project.layers[i]
		if other.parent == layer.parent and not other.clipping_mask:
			return other.is_visible_in_hierarchy()
	return false
