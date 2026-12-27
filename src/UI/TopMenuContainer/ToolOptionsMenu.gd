class_name ToolOptionsMenu
extends PopupMenu
## Changes the options that are shared by the drawing tools.

enum Options {
	INCREASE_SIZE,
	DECREASE_SIZE,
	INCREASE_DITHERING,
	DECREASE_DITHERING,
	MIX_COLORS,
	HORIZONTAL_MIRROR,
	VERTICAL_MIRROR,
	PIXEL_PERFECT,
	ALPHA_LOCK,
	HIDDEN_AREA_LOCK,
}

## The options that are also buttons of the tool options panel, which handle their shortcuts.
const PANEL_OPTIONS: Dictionary[Options, Dictionary] = {
	Options.HORIZONTAL_MIRROR:
	{
		"text": "Horizontal mirroring",
		"action": &"horizontal_mirror",
		"button": "horizontal_mirror",
	},
	Options.VERTICAL_MIRROR:
	{
		"text": "Vertical mirroring",
		"action": &"vertical_mirror",
		"button": "vertical_mirror",
	},
	Options.PIXEL_PERFECT:
	{
		"text": "Pixel Perfect",
		"action": &"pixel_perfect",
		"button": "pixel_perfect",
	},
	Options.ALPHA_LOCK:
	{
		"text": "Lock alpha",
		"action": &"alpha_lock",
		"button": "alpha_lock",
	},
	Options.HIDDEN_AREA_LOCK:
	{
		"text": "Do not draw on areas hidden by the layers above",
		"action": &"hidden_area_lock",
		"button": "hidden_area_lock",
	},
}


func _init() -> void:
	MenuBuilder.add_labeled_item(
		self, Options.INCREASE_SIZE, "Increase the brush size", &"brush_size_increment"
	)
	MenuBuilder.add_labeled_item(
		self, Options.DECREASE_SIZE, "Decrease the brush size", &"brush_size_decrement"
	)
	add_separator()
	MenuBuilder.add_item(
		self, Options.INCREASE_DITHERING, "Denser dithering", &"dithering_increment", null, true
	)
	MenuBuilder.add_item(
		self, Options.DECREASE_DITHERING, "Sparser dithering", &"dithering_decrement", null, true
	)
	MenuBuilder.add_check_item(self, Options.MIX_COLORS, "Mix colors", &"dithering_mix_colors")
	add_separator()
	for option in PANEL_OPTIONS:
		MenuBuilder.add_labeled_item(
			self, option, PANEL_OPTIONS[option]["text"], PANEL_OPTIONS[option]["action"]
		)
		set_item_as_checkable(item_count - 1, true)
	hide_on_checkable_item_selection = false
	id_pressed.connect(_on_id_pressed)
	about_to_popup.connect(_update_items)


func _on_id_pressed(id: int) -> void:
	match id:
		Options.INCREASE_SIZE:
			_change_brush_size(1)
		Options.DECREASE_SIZE:
			_change_brush_size(-1)
		Options.INCREASE_DITHERING:
			Tools.dithering.level += 1
		Options.DECREASE_DITHERING:
			Tools.dithering.level -= 1
		Options.MIX_COLORS:
			Tools.dithering.is_mixing_colors = not Tools.dithering.is_mixing_colors
		_:
			var button := _get_panel_button(id as Options)
			button.button_pressed = not button.button_pressed
	_update_items()


func _update_items() -> void:
	var has_brush := Tools.get_tool(MOUSE_BUTTON_LEFT).tool_node is BaseDrawTool
	for option: Options in [Options.INCREASE_SIZE, Options.DECREASE_SIZE]:
		set_item_disabled(get_item_index(option), not has_brush)
	set_item_checked(get_item_index(Options.MIX_COLORS), Tools.dithering.is_mixing_colors)
	for option in PANEL_OPTIONS:
		set_item_checked(get_item_index(option), _get_panel_button(option).button_pressed)


func _change_brush_size(amount: int) -> void:
	var tool_node := Tools.get_tool(MOUSE_BUTTON_LEFT).tool_node as BaseDrawTool
	if tool_node != null:
		tool_node.set_brush_size(maxi(tool_node.get_brush_size() + amount, 1))


func _get_panel_button(option: Options) -> BaseButton:
	var panel := Global.control.find_child("Global Tool Options")
	return panel.get(PANEL_OPTIONS[option]["button"])
