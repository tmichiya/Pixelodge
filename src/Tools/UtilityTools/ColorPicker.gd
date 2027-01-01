extends BaseTool

enum { TOP_COLOR, CURRENT_LAYER }

## Whether the options of the right tool have been compared with the default ones of older versions.
const NEW_DEFAULT_CONFIG_KEY := "right_picker_uses_left_color"

var _prev_mode := 0
var _color_slot := 0
var _mode := 0
## The color and its palette index from before the drag. Used when the tool is canceled.
var _previous_color := []


func load_config() -> void:
	if tool_slot.button == MOUSE_BUTTON_RIGHT:
		_replace_old_default()
	super.load_config()


## The right tool used to change the right color by default, which is not the one that the left tool
## draws with. Changes it once, so that the right color can still be chosen afterwards.
func _replace_old_default() -> void:
	if Global.config_cache.get_value("tools", NEW_DEFAULT_CONFIG_KEY, false):
		return
	Global.config_cache.set_value("tools", NEW_DEFAULT_CONFIG_KEY, true)
	var config: Dictionary = Global.config_cache.get_value(tool_slot.kname, kname, {})
	if config.get("color_slot", 0) != 0:
		config = config.duplicate()
		config["color_slot"] = 0
		Global.config_cache.set_value(tool_slot.kname, kname, config)
	Global.config_cache.save(Global.CONFIG_PATH)


func _input(event: InputEvent) -> void:
	var options: OptionButton = $ColorPicker/Options

	if event.is_action_pressed("change_tool_mode"):
		_prev_mode = options.selected
	if event.is_action("change_tool_mode"):
		options.selected = _prev_mode ^ 1
		_color_slot = options.selected
	if event.is_action_released("change_tool_mode"):
		options.selected = _prev_mode
		_color_slot = options.selected


func _on_Options_item_selected(id: int) -> void:
	_color_slot = id
	update_config()
	save_config()


func _on_ExtractFrom_item_selected(index: int) -> void:
	_mode = index
	update_config()
	save_config()


func get_config() -> Dictionary:
	return {"color_slot": _color_slot, "mode": _mode}


func set_config(config: Dictionary) -> void:
	# color_slot is not shared between the two slots unless single tool mode is active.
	if Global.single_tool_mode or not is_syncing:
		_color_slot = config.get("color_slot", _color_slot)
	_mode = config.get("mode", _mode)


func update_config() -> void:
	$ColorPicker/Options.selected = _color_slot
	$ColorPicker/ExtractFrom.selected = _mode


func draw_start(pos: Vector2i) -> void:
	super.draw_start(pos)
	var button := _get_color_button()
	_previous_color = [
		button,
		Tools.get_assigned_color(button),
		Palettes.current_palette_get_selected_color_index(button)
	]
	_pick_color(pos)


func draw_move(pos: Vector2i) -> void:
	super.draw_move(pos)
	_pick_color(pos)


func draw_end(pos: Vector2i) -> void:
	super.draw_end(pos)


func cancel_tool() -> void:
	super()
	Tools.assign_color(_previous_color[1], _previous_color[0], false, _previous_color[2])


## Picks the topmost color of all of the layers, regardless of the options of the tool.
func pick_top_color(pos: Vector2i, button: int) -> void:
	_mode = TOP_COLOR
	_color_slot = 0 if button == MOUSE_BUTTON_LEFT else 1
	_pick_color(pos)


func _get_color_button() -> int:
	return MOUSE_BUTTON_LEFT if _color_slot == 0 else MOUSE_BUTTON_RIGHT


func _pick_color(pos: Vector2i) -> void:
	var project := Global.current_project
	pos = project.tiles.get_canon_position(pos)
	if pos.x < 0 or pos.y < 0 or pos.x > project.size.x - 1 or pos.y > project.size.y - 1:
		return
	if Tools.is_placing_tiles():
		var cel := Global.current_project.get_current_cel() as CelTileMap
		pos -= cel.offset
		Tools.selected_tile_index_changed.emit(cel.get_cell_index_at_coords(pos))
		return
	var image := _get_draw_image()
	var color := Color(0, 0, 0, 0)
	var palette_index := -1
	match _mode:
		TOP_COLOR:
			var curr_frame := project.frames[project.current_frame]
			for layer in project.layers.size():
				var idx := (project.layers.size() - 1) - layer
				if project.layers[idx].is_visible_in_hierarchy():
					var cel := curr_frame.cels[idx]
					if cel.get_image() is ImageExtended:
						image = cel.get_image()
					else:
						image = ImageExtended.create_from_image(
							cel.get_image(), project.is_indexed()
						)
					var final_pos := pos
					final_pos -= cel.offset
					if not image.pos_inside_image(final_pos):
						continue
					color = image.get_pixelv(final_pos)
					# If image is indexed then get index as well
					if cel is PixelCel:
						if image.is_indexed:
							palette_index = (
								image.indices_image.get_pixel(final_pos.x, final_pos.y).r8 - 1
							)
					if not is_zero_approx(color.a):
						break
		CURRENT_LAYER:
			var current_cel := project.get_current_cel()
			pos -= current_cel.offset
			if image.pos_inside_image(pos):
				color = image.get_pixelv(pos)
				if current_cel is PixelCel:
					if image.is_indexed:
						palette_index = image.indices_image.get_pixel(pos.x, pos.y).r8 - 1
						var palette := image.current_palette
						if palette_index >= 0 and palette_index == palette.transparent_index:
							# The pixel looks transparent, but it still has a color.
							color = image.palette[palette_index]
	Tools.assign_color(color, _get_color_button(), false, palette_index)
