extends BaseTool

const CONFIG_KEY := "move_tool_selects_layer"

## If [code]true[/code], the layer that is under the cursor is selected before it is moved.
static var auto_select_layer := false

var _start_pos := Vector2i(Vector2.INF)
var _offset: Vector2i
var _snap_to_grid := false  ## Holding Ctrl while moving.
var _undo_data := {}
var _moves_folder := false
## The cels inside of the selected folders, which are moved together until the button is released.
var _folder_cels: Array[BaseCel] = []
var _auto_select_button := CheckBox.new()

@onready var selection_node := Global.canvas.selection


func _ready() -> void:
	super()
	auto_select_layer = Global.config_cache.get_value("tools", CONFIG_KEY, false)
	_auto_select_button.text = "Select the layer automatically"
	_auto_select_button.button_pressed = auto_select_layer
	_auto_select_button.toggled.connect(set_auto_select_layer)
	_auto_select_button.add_to_group(&"move_tool_auto_select_buttons")
	add_child(_auto_select_button)


static func set_auto_select_layer(value: bool) -> void:
	auto_select_layer = value
	Global.config_cache.set_value("tools", CONFIG_KEY, value)
	for button: CheckBox in Global.get_tree().get_nodes_in_group(&"move_tool_auto_select_buttons"):
		button.set_pressed_no_signal(value)


func _input(event: InputEvent) -> void:
	if _start_pos == Vector2i(Vector2.INF):
		return
	if event.is_action_pressed(&"transform_snap_grid"):
		_snap_to_grid = true
		_offset = _offset.snapped(Global.grids[0].grid_size)
	elif event.is_action_released(&"transform_snap_grid"):
		_snap_to_grid = false


func draw_start(pos: Vector2i) -> void:
	var project := Global.current_project
	if auto_select_layer and not project.has_selection:
		Tools.change_layer_automatically(pos)
	super(pos)
	if not project.layers[project.current_layer].can_layer_be_moved():
		return
	_start_pos = pos
	_offset = pos
	_moves_folder = project.has_selected_folder()
	if _moves_folder:
		_folder_cels = project.get_movable_cels()
	_undo_data = _get_undo_data()
	if Tools.is_placing_tiles():
		# Clear selection if it it present.
		if project.has_selection:
			Global.canvas.selection.clear_selection(true)
			project.selection_map_changed()
	else:
		if project.has_selection:
			selection_node.transformation_handles.store_drag_state()
			selection_node.transformation_handles.begin_transform()
	for cel in _get_offset_cels():
		cel.prev_offset = cel.offset
	Global.canvas.sprite_changed_this_frame = true
	Global.canvas.measurements.update_measurement(Global.MeasurementMode.MOVE)


func draw_move(pos: Vector2i) -> void:
	super(pos)
	var project := Global.current_project
	if _start_pos == Vector2i(Vector2.INF):  # The layer could not be moved when the drag started.
		return
	if not project.layers[project.current_layer].can_layer_be_moved():
		return
	pos = _snap_position(pos)

	if project.has_selection and not Tools.is_placing_tiles():
		selection_node.transformation_handles.move_transform(pos - _offset)
	else:
		for cel in _get_offset_cels():
			cel.change_offset(cel.offset + pos - _offset)
		Global.canvas.move_preview_location = pos - _start_pos
	_offset = pos
	Global.canvas.sprite_changed_this_frame = true
	Global.canvas.measurements.update_measurement(Global.MeasurementMode.MOVE)


func draw_end(pos: Vector2i) -> void:
	var project := Global.current_project
	if not project.layers[project.current_layer].can_layer_be_moved():
		super.draw_end(pos)
		return
	if _start_pos != Vector2i(Vector2.INF):
		if project.has_selection and not Tools.is_placing_tiles():
			# Everything is undone at once, when the transformation of the selection is confirmed.
			_undo_data.clear()
		else:
			_commit_undo("Draw")

	_reset_tool()
	super(pos)


func cancel_tool() -> void:
	super()
	if _start_pos != Vector2i(Vector2.INF):
		if Global.current_project.has_selection and not Tools.is_placing_tiles():
			selection_node.transformation_handles.revert_drag()
		else:
			for cel in _get_offset_cels():
				cel.change_offset(cel.prev_offset)
		_undo_data.clear()
	_reset_tool()


func _reset_tool() -> void:
	Global.canvas.move_preview_location = Vector2i.ZERO
	_start_pos = Vector2.INF
	_snap_to_grid = false
	_moves_folder = false
	_folder_cels = []
	Global.canvas.sprite_changed_this_frame = true
	Global.canvas.measurements.update_measurement(Global.MeasurementMode.NONE)


func _get_affected_cels() -> Array[BaseCel]:
	return _folder_cels if _moves_folder else Global.current_project.get_movable_cels()


## Returns the cels whose offset is changed if there is no selection. Locked layers stay.
func _get_offset_cels() -> Array[BaseCel]:
	if _moves_folder:
		return _folder_cels
	var project := Global.current_project
	return _get_selected_draw_cels().filter(
		func(cel: BaseCel) -> bool:
			var layer_index := cel.get_frame(project).cels.find(cel)
			return not project.layers[layer_index].is_locked_in_hierarchy()
	)


func _move_image(image: Image, pixel_diff: Vector2i) -> void:
	var image_copy := Image.new()
	image_copy.copy_from(image)
	image.fill(Color(0, 0, 0, 0))
	image.blit_rect(image_copy, Rect2i(Vector2i.ZERO, image.get_size()), pixel_diff)


func _snap_position(pos: Vector2) -> Vector2:
	if Input.is_action_pressed("transform_snap_axis"):
		var angle := pos.angle_to_point(_start_pos)
		if absf(angle) <= PI / 4 or absf(angle) >= 3 * PI / 4:
			pos.y = _start_pos.y
		else:
			pos.x = _start_pos.x
	if _snap_to_grid:  # Snap to grid
		var grid_size := Global.grids[0].grid_size
		pos = pos.snapped(grid_size)
		# The part below only corrects the offset for situations when there is no selection
		# Offsets when there is selection is controlled in _input() function
		if not Global.current_project.has_selection:
			var move_offset: Vector2 = _start_pos - (_start_pos / grid_size) * grid_size
			pos += move_offset
		return pos

	return Tools.edit_unit.snap_distance(_start_pos, pos)


func _commit_undo(action: String) -> void:
	var project := Global.current_project
	var used_tilesets := project.update_tilemaps(_undo_data, TileSetPanel.TileEditingMode.AUTO)
	var redo_data := _get_undo_data()
	var frame := -1
	var layer := -1
	if Global.animation_timeline.animation_timer.is_stopped() and project.selected_cels.size() == 1:
		frame = project.current_frame
		if project.get_current_cel() is not GroupCel:
			layer = project.current_layer

	project.undo_redo.create_action(action)
	var layers_to_update := PackedInt32Array()
	for l in Global.current_project.layers:
		if l is LayerTileMap:
			if l.tileset in used_tilesets:
				layers_to_update.append(l.index)
	project.deserialize_cel_undo_data(redo_data, _undo_data)
	# we may be on a different layer during undo/redo
	Global.current_project.undo_redo.add_do_property(
		Global.canvas, "mandatory_update_layers", layers_to_update
	)
	Global.current_project.undo_redo.add_undo_property(
		Global.canvas, "mandatory_update_layers", layers_to_update
	)
	for cel in _get_offset_cels():
		project.undo_redo.add_do_method(cel.change_offset.bind(cel.offset))
		if cel is CelTileMap:
			project.undo_redo.add_do_method(cel.re_order_tilemap)
		project.undo_redo.add_undo_method(cel.change_offset.bind(cel.prev_offset))
		if cel is CelTileMap:
			project.undo_redo.add_undo_method(cel.re_order_tilemap)
	project.undo_redo.add_do_method(Global.undo_or_redo.bind(false, frame, layer))
	project.undo_redo.add_undo_method(Global.undo_or_redo.bind(true, frame, layer))
	project.undo_redo.commit_action()
	_undo_data.clear()


func _get_undo_data() -> Dictionary:
	var data := {}
	var project := Global.current_project
	var cels: Array[BaseCel] = []
	if _moves_folder or Global.animation_timeline.animation_timer.is_stopped():
		for cel in _get_affected_cels():
			cels.append(cel)
	else:
		for frame in project.frames:
			var cel := frame.cels[project.current_layer]
			cels.append(cel)
	project.serialize_cel_undo_data(cels, data)
	return data
