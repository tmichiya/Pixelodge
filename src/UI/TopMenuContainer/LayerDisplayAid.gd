class_name LayerDisplayAid
extends Node
## Items of the view menu that help to see which pixels are on the current layer.
## They only change how the canvas is displayed, and not the exported images.

enum Options { DIRECT = 300, BACKGROUND_NONE, BACKGROUND_30, BACKGROUND_50, BACKGROUND_70 }

const BACKGROUND_OPACITIES: Dictionary[int, float] = {
	Options.BACKGROUND_NONE: 0.0,
	Options.BACKGROUND_30: 0.3,
	Options.BACKGROUND_50: 0.5,
	Options.BACKGROUND_70: 0.7,
}

var shows_layer_directly := false
var background_opacity := 0.3

var _menu: PopupMenu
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
	menu.add_separator()
	menu.id_pressed.connect(_on_id_pressed)
	_background_submenu.id_pressed.connect(_on_id_pressed)
	menu.add_child(self)


func _ready() -> void:
	background_opacity = Global.config_cache.get_value(
		"view_menu", "layer_background_opacity", background_opacity
	)
	Global.cel_switched.connect(_update_canvas)
	_update_items()


func _on_id_pressed(id: int) -> void:
	if id == Options.DIRECT:
		shows_layer_directly = not shows_layer_directly
	elif id in BACKGROUND_OPACITIES:
		background_opacity = BACKGROUND_OPACITIES[id]
		Global.config_cache.set_value("view_menu", "layer_background_opacity", background_opacity)
	else:
		return
	_update_items()
	_update_canvas()


func _update_items() -> void:
	_menu.set_item_checked(_menu.get_item_index(Options.DIRECT), shows_layer_directly)
	for id in BACKGROUND_OPACITIES:
		_background_submenu.set_item_checked(
			_background_submenu.get_item_index(id),
			is_equal_approx(BACKGROUND_OPACITIES[id], background_opacity)
		)


func _update_canvas() -> void:
	var project := Global.current_project
	var layer_index := -1
	# The place of the layer in the texture of the canvas is not always its index.
	if shows_layer_directly and project.get_current_cel() is not AudioCel:
		layer_index = project.ordered_layers.find(project.current_layer)
	# The preview and the tile mode use the same material.
	var material := Global.canvas.material as ShaderMaterial
	material.set_shader_parameter("direct_layer", layer_index)
	material.set_shader_parameter("background_opacity", background_opacity)
