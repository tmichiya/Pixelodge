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
	DRAW_FROM_CENTER,
	STRAIGHT_LINE_MODE,
}

## The options that are also buttons of [GlobalToolOptions], which handles their shortcuts.
const BUTTON_OPTIONS: Dictionary[Options, Dictionary] = {
	Options.HORIZONTAL_MIRROR:
	{
		"text": "Horizontal mirroring",
		"action": &"horizontal_mirror",
	},
	Options.VERTICAL_MIRROR:
	{
		"text": "Vertical mirroring",
		"action": &"vertical_mirror",
	},
	Options.DRAW_FROM_CENTER:
	{
		"text": "Draw from the center",
		"action": &"draw_from_center",
	},
	Options.STRAIGHT_LINE_MODE:
	{
		"text": "Only straight lines with even steps",
		"action": &"straight_line_mode",
	},
	Options.PIXEL_PERFECT:
	{
		"text": "Pixel Perfect",
		"action": &"pixel_perfect",
	},
	Options.ALPHA_LOCK:
	{
		"text": "Lock alpha",
		"action": &"alpha_lock",
	},
	Options.HIDDEN_AREA_LOCK:
	{
		"text": "Do not draw on areas hidden by the layers above",
		"action": &"hidden_area_lock",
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
	for option in BUTTON_OPTIONS:
		MenuBuilder.add_labeled_item(
			self, option, BUTTON_OPTIONS[option]["text"], BUTTON_OPTIONS[option]["action"]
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
			var button := _get_option_button(id as Options)
			button.button_pressed = not button.button_pressed
	_update_items()


func _update_items() -> void:
	var has_brush := Tools.get_tool(MOUSE_BUTTON_LEFT).tool_node is BaseDrawTool
	for option: Options in [Options.INCREASE_SIZE, Options.DECREASE_SIZE]:
		set_item_disabled(get_item_index(option), not has_brush)
	set_item_checked(get_item_index(Options.MIX_COLORS), Tools.dithering.is_mixing_colors)
	for option in BUTTON_OPTIONS:
		set_item_checked(get_item_index(option), _get_option_button(option).button_pressed)


func _change_brush_size(amount: int) -> void:
	var tool_node := Tools.get_tool(MOUSE_BUTTON_LEFT).tool_node as BaseDrawTool
	if tool_node != null:
		tool_node.set_brush_size(maxi(tool_node.get_brush_size() + amount, 1))


func _get_option_button(option: Options) -> BaseButton:
	return Global.control.global_tool_options.buttons[String(BUTTON_OPTIONS[option]["action"])]
