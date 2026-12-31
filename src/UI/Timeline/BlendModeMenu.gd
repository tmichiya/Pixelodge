class_name BlendModeMenu
extends PopupMenu
## Changes the blend mode of the selected layers.

## The names and the blend modes, in groups. The first group has no name.
const GROUPS: Dictionary[String, Dictionary] = {
	"":
	{
		"Pass through": BaseLayer.BlendModes.PASS_THROUGH,
		"Normal": BaseLayer.BlendModes.NORMAL,
		"Erase": BaseLayer.BlendModes.ERASE,
	},
	"Darken":
	{
		"Darken": BaseLayer.BlendModes.DARKEN,
		"Multiply": BaseLayer.BlendModes.MULTIPLY,
		"Color burn": BaseLayer.BlendModes.COLOR_BURN,
		"Linear burn": BaseLayer.BlendModes.LINEAR_BURN,
	},
	"Lighten":
	{
		"Lighten": BaseLayer.BlendModes.LIGHTEN,
		"Screen": BaseLayer.BlendModes.SCREEN,
		"Color dodge": BaseLayer.BlendModes.COLOR_DODGE,
		"Add": BaseLayer.BlendModes.ADD,
	},
	"Contrast":
	{
		"Overlay": BaseLayer.BlendModes.OVERLAY,
		"Soft light": BaseLayer.BlendModes.SOFT_LIGHT,
		"Hard light": BaseLayer.BlendModes.HARD_LIGHT,
	},
	"Inversion":
	{
		"Difference": BaseLayer.BlendModes.DIFFERENCE,
		"Exclusion": BaseLayer.BlendModes.EXCLUSION,
		"Subtract": BaseLayer.BlendModes.SUBTRACT,
		"Divide": BaseLayer.BlendModes.DIVIDE,
	},
	"Component":
	{
		"Hue": BaseLayer.BlendModes.HUE,
		"Saturation": BaseLayer.BlendModes.SATURATION,
		"Color": BaseLayer.BlendModes.COLOR,
		"Luminosity": BaseLayer.BlendModes.LUMINOSITY,
	},
	"Masking":
	{
		"Intersection": BaseLayer.BlendModes.INTERSECTION,
		"Match colors": BaseLayer.BlendModes.MATCH_COLORS,
	},
}

## Returns the layers to change, as an [Array] of [BaseLayer]s. The first one is the main one.
var _get_layers: Callable


func _init(get_layers: Callable) -> void:
	_get_layers = get_layers
	about_to_popup.connect(_update_items)
	index_pressed.connect(func(index: int): set_blend_mode(_get_layers.call(), get_item_id(index)))


## Fills the [param button] with the blend modes that all of the [param layers] can have,
## and selects the one of the first layer.
static func fill_button(button: OptionButton, layers: Array[BaseLayer]) -> void:
	button.clear()
	for group in GROUPS:
		if group:
			button.add_separator(group)
		for mode_name: String in GROUPS[group]:
			if can_have_mode(layers, GROUPS[group][mode_name]):
				button.add_item(get_mode_text(mode_name), GROUPS[group][mode_name])
	button.select(button.get_item_index(layers[0].blend_mode))


## Some of the names mean something else in the rest of the application.
static func get_mode_text(mode_name: String) -> String:
	return ContextText.translate(mode_name, ContextText.BLEND_MODE)


## Only groups can be passed through.
static func can_have_mode(layers: Array[BaseLayer], mode: BaseLayer.BlendModes) -> bool:
	return (
		mode != BaseLayer.BlendModes.PASS_THROUGH
		or layers.all(func(layer: BaseLayer): return layer is GroupLayer)
	)


## Changes all of the [param layers], in one step of the undo history if
## [member Global.layer_blend_mode_undoable] is [code]true[/code].
static func set_blend_mode(layers: Array[BaseLayer], mode: BaseLayer.BlendModes) -> void:
	layers = layers.filter(func(layer: BaseLayer): return layer.blend_mode != mode)
	if layers.is_empty():
		return
	if not Global.layer_blend_mode_undoable:
		for layer in layers:
			layer.blend_mode = mode
		_update_canvas()
		return
	var undo_redo := layers[0].project.undo_redo
	undo_redo.create_action("Set Blend Mode")
	for layer in layers:
		undo_redo.add_do_property(layer, "blend_mode", mode)
		undo_redo.add_undo_property(layer, "blend_mode", layer.blend_mode)
	undo_redo.add_do_method(Global.undo_or_redo.bind(false))
	undo_redo.add_do_method(_update_canvas)
	undo_redo.add_undo_method(Global.undo_or_redo.bind(true))
	undo_redo.add_undo_method(_update_canvas)
	undo_redo.commit_action()


static func _update_canvas() -> void:
	Global.canvas.update_all_layers = true
	Global.canvas.draw_layers()


func _update_items() -> void:
	var layers: Array[BaseLayer] = _get_layers.call()
	clear()
	for group in GROUPS:
		if group:
			add_separator()
		for mode_name: String in GROUPS[group]:
			var mode: BaseLayer.BlendModes = GROUPS[group][mode_name]
			if can_have_mode(layers, mode):
				add_radio_check_item(get_mode_text(mode_name), mode)
				set_item_checked(item_count - 1, mode == layers[0].blend_mode)
