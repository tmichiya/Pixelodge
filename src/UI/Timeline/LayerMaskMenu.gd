class_name LayerMaskMenu
extends PopupMenu
## Changes how the selected layers and the ones below them affect each other.

enum Options { NONE, CLIPPING, SHOW, HIDE }

const OPTION_NAMES: Dictionary[Options, String] = {
	Options.NONE: "None",
	Options.CLIPPING: "Clip to the layer below",
	Options.SHOW: "Show the layer below only here",
	Options.HIDE: "Hide the layer below here",
}

## Returns the layers to change, as an [Array] of [BaseLayer]s. The first one is the main one.
var _get_layers: Callable


func _init(get_layers: Callable) -> void:
	_get_layers = get_layers
	for option in OPTION_NAMES:
		add_radio_check_item(OPTION_NAMES[option], option)
		if option == Options.NONE:
			add_separator()
	about_to_popup.connect(_update_items)
	id_pressed.connect(func(id: int): set_option(_get_layers.call(), id))


static func can_have_mask(layer: BaseLayer) -> bool:
	return layer is not AudioLayer


static func get_option(layer: BaseLayer) -> Options:
	match layer.mask_mode:
		BaseLayer.MaskModes.SHOW:
			return Options.SHOW
		BaseLayer.MaskModes.HIDE:
			return Options.HIDE
	return Options.CLIPPING if layer.clipping_mask else Options.NONE


## Changes all of the [param layers] in one step of the undo history.
## A layer can only either be clipped or be a mask, not both.
static func set_option(layers: Array[BaseLayer], option: Options) -> void:
	layers = layers.filter(
		func(layer: BaseLayer): return can_have_mask(layer) and get_option(layer) != option
	)
	if layers.is_empty():
		return
	var mask_mode := BaseLayer.MaskModes.NONE
	if option == Options.SHOW:
		mask_mode = BaseLayer.MaskModes.SHOW
	elif option == Options.HIDE:
		mask_mode = BaseLayer.MaskModes.HIDE
	var undo_redo := layers[0].project.undo_redo
	undo_redo.create_action("Change layer mask")
	for layer in layers:
		undo_redo.add_do_property(layer, "clipping_mask", option == Options.CLIPPING)
		undo_redo.add_do_property(layer, "mask_mode", mask_mode)
		undo_redo.add_undo_property(layer, "clipping_mask", layer.clipping_mask)
		undo_redo.add_undo_property(layer, "mask_mode", layer.mask_mode)
	for is_undo: bool in [false, true]:
		var add_method := undo_redo.add_undo_method if is_undo else undo_redo.add_do_method
		for layer in layers:
			# Updates the layer buttons, which may have been re-created by the time of the call.
			add_method.call(func(): layer.visibility_changed.emit())
		add_method.call(Global.canvas.queue_redraw_all_layers)
		add_method.call(Global.undo_or_redo.bind(is_undo))
	undo_redo.commit_action()


func _update_items() -> void:
	var layer: BaseLayer = _get_layers.call()[0]
	for option in OPTION_NAMES:
		var index := get_item_index(option)
		set_item_checked(index, can_have_mask(layer) and option == get_option(layer))
		set_item_disabled(index, not can_have_mask(layer))
