class_name LayerDisplayAid
extends Node
## Items of the view menu that help to see which pixels are on the current layer.
## They only change how the canvas is displayed, and not the exported images.

enum Options {
	DIRECT = 300,
	BACKGROUND_NONE,
	BACKGROUND_30,
	BACKGROUND_50,
	BACKGROUND_70,
	HIGHLIGHT,
	CHECK_LOWER,
}

const HIGHLIGHT_COLOR := Color(1.0, 0.9, 0.2, 0.8)
const HIGHLIGHT_DURATION := 0.5

const BACKGROUND_OPACITIES: Dictionary[int, float] = {
	Options.BACKGROUND_NONE: 0.0,
	Options.BACKGROUND_30: 0.3,
	Options.BACKGROUND_50: 0.5,
	Options.BACKGROUND_70: 0.7,
}

var shows_layer_directly := false
## If [code]true[/code], the current layer is temporarily not displayed, not even directly.
var is_checking_lower_layers := false
var background_opacity := 0.3
var highlights_layer := false

var _menu: PopupMenu
var _layer: BaseLayer  ## The last layer that was current.
var _tween: Tween
var _background_submenu := PopupMenu.new()


## Adds the items to [param menu].
func _init(menu: PopupMenu) -> void:
	_menu = menu
	MenuBuilder.add_check_item(
		menu, Options.DIRECT, "Show the active layer directly", &"show_layer_directly"
	)
	_background_submenu.add_radio_check_item("None", Options.BACKGROUND_NONE)
	for id: int in [Options.BACKGROUND_30, Options.BACKGROUND_50, Options.BACKGROUND_70]:
		_background_submenu.add_radio_check_item("%d%%" % (BACKGROUND_OPACITIES[id] * 100), id)
	MenuBuilder.add_submenu(menu, "Composite image in the background", _background_submenu)
	MenuBuilder.add_check_item(
		menu, Options.CHECK_LOWER, "Check the lower layers", &"check_lower_layers"
	)
	MenuBuilder.add_check_item(menu, Options.HIGHLIGHT, "Highlight the layer when switching")
	menu.add_separator()
	menu.id_pressed.connect(_on_id_pressed)
	_background_submenu.id_pressed.connect(_on_id_pressed)
	menu.add_child(self)


func _ready() -> void:
	background_opacity = Global.config_cache.get_value(
		"view_menu", "layer_background_opacity", background_opacity
	)
	highlights_layer = Global.config_cache.get_value("view_menu", "highlights_layer", false)
	Global.cel_switched.connect(_update_canvas)
	Global.cel_switched.connect(_on_cel_switched)
	_update_items()


func _on_id_pressed(id: int) -> void:
	if id == Options.DIRECT:
		shows_layer_directly = not shows_layer_directly
		is_checking_lower_layers = false
	elif id == Options.CHECK_LOWER:
		is_checking_lower_layers = not is_checking_lower_layers
	elif id in BACKGROUND_OPACITIES:
		background_opacity = BACKGROUND_OPACITIES[id]
		Global.config_cache.set_value("view_menu", "layer_background_opacity", background_opacity)
	elif id == Options.HIGHLIGHT:
		highlights_layer = not highlights_layer
		Global.config_cache.set_value("view_menu", "highlights_layer", highlights_layer)
	else:
		return
	_update_items()
	_update_canvas()


func _update_items() -> void:
	_menu.set_item_checked(_menu.get_item_index(Options.DIRECT), shows_layer_directly)
	_menu.set_item_checked(_menu.get_item_index(Options.HIGHLIGHT), highlights_layer)
	_menu.set_item_checked(_menu.get_item_index(Options.CHECK_LOWER), is_checking_lower_layers)
	for id in BACKGROUND_OPACITIES:
		_background_submenu.set_item_checked(
			_background_submenu.get_item_index(id),
			is_equal_approx(BACKGROUND_OPACITIES[id], background_opacity)
		)


func _update_canvas() -> void:
	var project := Global.current_project
	var layer_index := -1
	var hidden_index := -1
	# The place of the layer in the texture of the canvas is not always its index.
	if is_checking_lower_layers:
		hidden_index = project.ordered_layers.find(project.current_layer)
	elif shows_layer_directly and project.get_current_cel() is not AudioCel:
		layer_index = project.ordered_layers.find(project.current_layer)
	# The preview and the tile mode use the same material.
	var material := Global.canvas.material as ShaderMaterial
	material.set_shader_parameter("direct_layer", layer_index)
	material.set_shader_parameter("hidden_layer", hidden_index)
	material.set_shader_parameter("background_opacity", background_opacity)


func _on_cel_switched() -> void:
	var project := Global.current_project
	var layer := project.layers[project.current_layer]
	var is_new_layer := layer != _layer and is_instance_valid(_layer)
	# Opening another file is not a switch of the layer.
	var is_same_project := is_new_layer and _layer.project == project
	_layer = layer
	if is_new_layer and is_checking_lower_layers:
		# The lower layers are only shown for a short time, so do not hide another layer.
		is_checking_lower_layers = false
		_update_items()
		_update_canvas()
	if highlights_layer and is_same_project and layer is not AudioLayer:
		_highlight(project.ordered_layers.find(project.current_layer))


## Shows the pixels of the layer in another color, which fades away.
func _highlight(layer_index: int) -> void:
	if is_instance_valid(_tween):
		_tween.kill()
	var material := Global.canvas.material as ShaderMaterial
	material.set_shader_parameter("highlighted_layer", layer_index)
	material.set_shader_parameter("highlight_color", HIGHLIGHT_COLOR)
	_tween = create_tween()
	_tween.tween_property(
		material,
		"shader_parameter/highlight_color",
		Color(HIGHLIGHT_COLOR, 0.0),
		HIGHLIGHT_DURATION
	)
	_tween.tween_callback(material.set_shader_parameter.bind("highlighted_layer", -1))
