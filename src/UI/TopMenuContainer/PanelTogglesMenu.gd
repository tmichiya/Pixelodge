class_name PanelTogglesMenu
extends PopupMenu
## Shows and hides the most important panels. They always reappear where they have been,
## either in the main window or in their own one. The main toolbar has buttons for these items.

signal panels_toggled

enum Toggle {COLORS, LAYERS, NAVIGATOR, SPRITES, ANIMATION_PREVIEW, TOOL_OPTIONS, LAYER_PROPERTIES}

## The names of the panels of each item. All of them are shown and hidden together.
const PANEL_NAMES := {
	Toggle.COLORS: ["Palettes", "Color Picker"],
	Toggle.LAYERS: ["Animation Timeline"],
	Toggle.NAVIGATOR: ["Canvas Preview"],
	Toggle.SPRITES: ["Sprite Clips"],
	Toggle.ANIMATION_PREVIEW: ["Animation Preview"],
	Toggle.TOOL_OPTIONS: ["Left Tool Options", "Right Tool Options"],
	Toggle.LAYER_PROPERTIES: ["Layer Properties"],
}

var _container: DockableContainer
var _panels: Dictionary[Toggle, Array] = {}


func _init(container: DockableContainer) -> void:
	_container = container
	hide_on_checkable_item_selection = false
	for toggle: Toggle in PANEL_NAMES:
		var panels: Array[Control] = []
		for panel_name: String in PANEL_NAMES[toggle]:
			panels.append(container.get_node(panel_name))
		_panels[toggle] = panels
	_add_toggle(
		Toggle.COLORS,
		"Color and palette",
		&"toggle_color_panels",
		preload("res://assets/graphics/toolbar/panel_colors.svg")
	)
	_add_toggle(
		Toggle.LAYERS,
		"Layers",
		&"toggle_layer_panel",
		preload("res://assets/graphics/toolbar/panel_layers.svg")
	)
	_add_toggle(
		Toggle.LAYER_PROPERTIES,
		"Layer Properties",
		&"toggle_layer_properties_panel",
		preload("res://assets/graphics/toolbar/panel_layer_properties.svg")
	)
	_add_toggle(
		Toggle.NAVIGATOR,
		"Navigator",
		&"toggle_navigator_panel",
		preload("res://assets/graphics/toolbar/panel_navigator.svg")
	)
	_add_toggle(
		Toggle.SPRITES,
		"Sprite Clips",
		&"toggle_sprite_panel",
		preload("res://assets/graphics/toolbar/panel_sprites.svg")
	)
	_add_toggle(
		Toggle.ANIMATION_PREVIEW,
		"Animation Preview",
		&"toggle_animation_preview_panel",
		preload("res://assets/graphics/toolbar/panel_animation.svg")
	)
	_add_toggle(
		Toggle.TOOL_OPTIONS,
		"Tool options",
		&"toggle_tool_options_panels",
		preload("res://assets/graphics/toolbar/panel_tool_options.svg")
	)
	id_pressed.connect(toggle_panels)


## The panels can also be hidden, or covered by other tabs, in many other ways.
func _process(_delta: float) -> void:
	for toggle in _panels:
		var index := get_item_index(toggle)
		var are_visible := are_shown(toggle)
		if is_item_checked(index) != are_visible:
			set_item_checked(index, are_visible)


## Returns [code]true[/code] if no panel of the item is hidden,
## and at least one of them is not covered by another tab.
func are_shown(toggle: Toggle) -> bool:
	var panels := _get_panels(toggle)
	return (
		not panels.any(_container.is_control_hidden)
		and panels.any(func(panel: Control) -> bool: return panel.is_visible_in_tree())
	)


func toggle_panels(toggle: Toggle) -> void:
	if Global.top_menu_container.zen_mode:
		return
	if are_shown(toggle):
		for panel: Control in _get_panels(toggle):
			_container.set_control_hidden(panel, true)
	else:
		for panel: Control in _get_panels(toggle):
			_container.show_in_place(panel)
	panels_toggled.emit()


func _get_panels(toggle: Toggle) -> Array:
	if toggle == Toggle.TOOL_OPTIONS and Global.single_tool_mode:
		return _panels[toggle].slice(0, 1)  # There are no options of the right tool.
	return _panels[toggle]


func _add_toggle(toggle: Toggle, text: String, action: StringName, icon: Texture2D) -> void:
	MenuBuilder.add_check_item(self, toggle, text, action, icon)
