class_name PaletteGrid
extends GridContainer

signal swatch_pressed(mouse_button: int, index: int)
signal swatch_double_clicked(mouse_button: int, index: int, position: Vector2)
signal selection_changed
signal swatch_dropped(source_index: int, target_index: int, mode: PaletteArrangement.Mode)

const DEFAULT_SWATCH_SIZE := Vector2(26, 26)
const MIN_SWATCH_SIZE := Vector2(8, 8)
const MAX_SWATCH_SIZE := Vector2(64, 64)

var swatches: Array[PaletteSwatch] = []
var current_palette: Palette = null
var grid_window_origin := Vector2i.ZERO
var grid_size := Vector2i.ZERO
var swatch_size := DEFAULT_SWATCH_SIZE
## The palette indices of the colors that are selected together, by holding Shift or from the menu.
## They are independent of the left and right colors.
var selected_indices := PackedInt32Array():
	set(value):
		selected_indices = value
		for swatch in swatches:
			swatch.is_selected = swatch.index in selected_indices
		selection_changed.emit()
var _dragged_index := -1
## The buttons whose swatch was not chosen by the user, but has the same color as the button.
var _matched_buttons: Dictionary[int, bool] = {}
## The swatch and the mode that are currently shown while dragging.
var _shown_drop := Vector2i(-1, -1)


func _ready() -> void:
	set_process(false)
	swatch_size = Global.config_cache.get_value("palettes", "swatch_size", DEFAULT_SWATCH_SIZE)
	Palettes.palette_selected.connect(select_palette)
	Tools.color_changed.connect(find_and_select_color)
	Palettes.editor.color_previewed.connect(set_swatch_color)
	Palettes.editor.color_found.connect(flash_swatch)
	Palettes.editor.lock_changed.connect(_on_lock_changed)
	Palettes.registration.swatches_moved.connect(_on_swatches_moved)
	Global.project_color_mode_changed.connect(update_transparent_index)


## The keys can change while the mouse is not moving, so this can't rely on events.
func _process(_delta: float) -> void:
	var swatch := get_viewport().gui_get_hovered_control() as PaletteSwatch
	show_drop_target(swatch.index if swatch in swatches else -1, get_drop_mode())


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN:
		var data = get_viewport().gui_get_drag_data()
		if data is Array and data.size() == 2 and data[0] == "Swatch":
			_dragged_index = data[1].source_index
			_mark_dragged_swatches()
			set_process(true)
	elif what == NOTIFICATION_DRAG_END:
		show_drop_target(-1, PaletteArrangement.Mode.MOVE)
		_dragged_index = -1
		for swatch in swatches:
			swatch.drag_role = PaletteSwatch.DragRole.NONE
		set_process(false)


static func get_drop_mode() -> PaletteArrangement.Mode:
	if Input.is_key_pressed(KEY_SHIFT):
		return PaletteArrangement.Mode.INSERT
	if Input.is_key_pressed(KEY_CTRL):
		return PaletteArrangement.Mode.COPY
	return PaletteArrangement.Mode.MOVE


## Returns the colors that are dragged together with the one at [param palette_index].
func get_dragged_indices(palette_index: int) -> PackedInt32Array:
	if palette_index in selected_indices:
		return selected_indices
	return [palette_index]


## Darkens the swatches of the dragged colors, and marks all others as places for them.
func _mark_dragged_swatches() -> void:
	var dragged := get_dragged_indices(_dragged_index)
	for swatch in swatches:
		var is_source := swatch.index in dragged and not swatch.empty
		swatch.drag_role = (
			PaletteSwatch.DragRole.SOURCE if is_source else PaletteSwatch.DragRole.PLACE
		)


## Marks the swatches where the dragged colors would end up, and shows the colors that would
## exchange places with them. -1 as the target removes the marks.
func show_drop_target(target: int, mode: PaletteArrangement.Mode) -> void:
	var new_drop := Vector2i(target, mode)
	if new_drop == _shown_drop:
		return
	_shown_drop = new_drop
	var targets := PackedInt32Array()
	var incoming: Dictionary[int, Color] = {}
	if target != -1 and target != _dragged_index:
		var dragged := get_dragged_indices(_dragged_index)
		var arrangement := PaletteArrangement.new(
			current_palette, dragged, _dragged_index, target, mode
		)
		targets = arrangement.targets
		if mode == PaletteArrangement.Mode.MOVE:
			for index in dragged:
				var old_index: int = arrangement.slots.get(index, -1)
				if old_index != -1 and not old_index in dragged:
					incoming[index] = current_palette.get_color(old_index)
	for swatch in swatches:
		swatch.drop_mode = mode if swatch.index in targets else -1
		swatch.incoming_color = incoming.get(swatch.index)


## The right button does nothing here, see [DockableContainer].
func is_empty_at(_point: Vector2) -> bool:
	return true


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.ctrl_pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			change_swatch_size(Vector2i.ONE)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			change_swatch_size(-Vector2i.ONE)
		else:
			return
		resize_grid()
		get_window().set_input_as_handled()


func select_palette(_new_palette_name: String) -> void:
	var new_palette := Palettes.current_palette
	if current_palette != new_palette:
		current_palette = new_palette
		selected_indices = []
		grid_window_origin = Vector2.ZERO
		Palettes.editor.last_index = -1
	resize_grid()
	find_and_select_color({"color": Tools._slots[MOUSE_BUTTON_LEFT].color}, MOUSE_BUTTON_LEFT)
	find_and_select_color({"color": Tools._slots[MOUSE_BUTTON_RIGHT].color}, MOUSE_BUTTON_RIGHT)
	_show_selected_swatches()


func _show_selected_swatches() -> void:
	var left_selected := Palettes.left_selected_color
	var right_selected := Palettes.right_selected_color
	select_swatch(MOUSE_BUTTON_LEFT, left_selected, left_selected)
	select_swatch(MOUSE_BUTTON_RIGHT, right_selected, right_selected)


## Colors that were moved automatically stay selected.
func _on_swatches_moved(moves: Dictionary[int, int]) -> void:
	var new_indices := PackedInt32Array()
	for index in selected_indices:
		if moves.get(index, index) != -1:
			new_indices.append(moves.get(index, index))
	selected_indices = new_indices
	resize_grid()
	_show_selected_swatches()


## An unlocked color that is selected changes together with the color picker, which must not happen
## to registered colors that the user did not choose.
func _on_lock_changed() -> void:
	for button in _matched_buttons:
		var index := Palettes.current_palette_get_selected_color_index(button)
		if _matched_buttons[button] and not _can_match_swatch(index):
			unselect_swatch(button, index)
			Palettes._select_color(button, -1)


func _can_match_swatch(index: int) -> bool:
	if Palettes.editor.is_locked or not current_palette.colors.has(index):
		return true
	return current_palette.colors[index].registered_order == 0


func setup_swatches() -> void:
	columns = maxi(1, grid_size.x)  # Columns cannot be 0
	var swatch_count := grid_size.x * grid_size.y
	while swatches.size() > swatch_count:
		var removed_swatch: PaletteSwatch = swatches.pop_back()
		remove_child(removed_swatch)
		removed_swatch.queue_free()
	# Keep the other swatches, since one of them can be the one that is being clicked.
	for swatch in swatches:
		swatch.show_left_highlight = false
		swatch.show_right_highlight = false
		init_swatch(swatch)
	for i in range(swatches.size(), swatch_count):
		var swatch := PaletteSwatch.new()
		swatch.index = i
		init_swatch(swatch)
		swatch.pressed.connect(_on_palette_swatch_pressed.bind(i))
		swatch.double_clicked.connect(_on_palette_swatch_double_clicked.bind(i))
		swatch.dropped.connect(_on_palette_swatch_dropped)
		add_child(swatch)
		swatches.push_back(swatch)


func init_swatch(swatch: PaletteSwatch) -> void:
	swatch.color_index = swatch.index
	var color = current_palette.get_color(swatch.index)
	if color != null:
		swatch.set_swatch_color(color)
		swatch.empty = false
	else:
		swatch.set_swatch_color(PaletteSwatch.DEFAULT_COLOR)
		swatch.empty = true
	swatch.is_transparent_index = _is_transparent_index(swatch.index)
	swatch.is_selected = swatch.index in selected_indices
	swatch.set_swatch_size(swatch_size)


## Marks the swatch that is shown as transparent. Only does so in indexed mode.
func update_transparent_index() -> void:
	for swatch in swatches:
		swatch.is_transparent_index = _is_transparent_index(swatch.index)


func _is_transparent_index(palette_index: int) -> bool:
	return (
		Global.current_project.is_indexed()
		and is_instance_valid(current_palette)
		and current_palette.transparent_index == palette_index
	)


## Called when the color changes, either the left or the right, determined by [param mouse_button].
## If current palette has [param color_info], then select the first slot that has it.
## This is helpful when we select color indirectly (e.g through colorpicker)
func find_and_select_color(color_info: Dictionary, mouse_button: int) -> void:
	var target_color: Color = color_info.get("color", Color(0, 0, 0, 0))
	var palette_color_index: int = color_info.get("index", -1)
	if not is_instance_valid(current_palette):
		return
	var selected_index := Palettes.current_palette_get_selected_color_index(mouse_button)
	if palette_color_index != -1:  # If color has a defined index in palette then prioritize index
		_matched_buttons[mouse_button] = false
		if selected_index == palette_color_index:  # Index already selected
			return
		select_swatch(mouse_button, palette_color_index, selected_index)
		Palettes._select_color(mouse_button, palette_color_index)
		return
	else:  # If it doesn't then select the first match in the palette
		if get_swatch_color(selected_index) == target_color:  # Color already selected
			return
		for color_ind in swatches.size():
			if (
				target_color.is_equal_approx(swatches[color_ind].color)
				or target_color.to_html() == swatches[color_ind].color.to_html()
			):
				var index := convert_grid_index_to_palette_index(color_ind)
				if not _can_match_swatch(index):
					continue
				_matched_buttons[mouse_button] = true
				select_swatch(mouse_button, index, selected_index)
				Palettes._select_color(mouse_button, index)
				return
	# Unselect swatches when tools color is changed
	var swatch_to_unselect := -1
	if mouse_button == MOUSE_BUTTON_LEFT:
		swatch_to_unselect = Palettes.left_selected_color
		Palettes.left_selected_color = -1
	elif mouse_button == MOUSE_BUTTON_RIGHT:
		swatch_to_unselect = Palettes.right_selected_color
		Palettes.right_selected_color = -1

	unselect_swatch(mouse_button, swatch_to_unselect)


## Displays a left/right highlight over a swatch
func select_swatch(mouse_button: int, palette_index: int, old_palette_index: int) -> void:
	if not is_instance_valid(current_palette):
		return
	var index := convert_palette_index_to_grid_index(palette_index)
	var old_index := convert_palette_index_to_grid_index(old_palette_index)
	if index >= 0 and index < swatches.size():
		# Remove highlight from old index swatch and add to index swatch
		if old_index >= 0 and old_index < swatches.size():
			# Old index could be undefined when no swatch was previously selected
			swatches[old_index].show_selected_highlight(false, mouse_button)
		swatches[index].show_selected_highlight(true, mouse_button)


## Selects all swatches from [param from_index] to [param to_index].
func select_range(from_index: int, to_index: int) -> void:
	selected_indices = get_range(mini(from_index, to_index), maxi(from_index, to_index))


## Returns all indices from [param from_index] to [param to_index].
## If both are in the same column, only the swatches of that column are included.
func get_range(from_index: int, to_index: int) -> PackedInt32Array:
	var step := 1
	if from_index % current_palette.width == to_index % current_palette.width:
		step = current_palette.width
	if to_index < from_index:
		step = -step
	return PackedInt32Array(range(from_index, to_index + signi(step), step))


## Returns the selected swatches, or if there are none, those from the main color
## to the secondary color.
func get_selection_or_range() -> PackedInt32Array:
	if not selected_indices.is_empty():
		return selected_indices.duplicate()
	var from := Palettes.left_selected_color
	var to := Palettes.right_selected_color
	if not is_instance_valid(current_palette) or from == -1 or to == -1:
		return PackedInt32Array()
	return get_range(from, to)


## Returns the rectangle of swatches that is selected, in columns and rows. If the selection
## does not have the shape of a rectangle, its first and last swatch are opposite corners.
func get_selected_rect() -> Rect2i:
	var indices := get_selection_or_range()
	if indices.is_empty():
		return Rect2i()
	if selected_indices.is_empty():
		return _get_rect_between(indices[0], indices[-1])
	var rect := _get_rect_between(indices[0], indices[0])
	for index in indices:
		rect = rect.merge(_get_rect_between(index, index))
	if get_corners(rect).all(func(index: int) -> bool: return index in indices):
		return rect
	return _get_rect_between(indices[0], indices[-1])


## Returns the indices of the corners in the order
## top left, top right, bottom left, bottom right.
func get_corners(rect: Rect2i) -> Array[int]:
	var width := current_palette.width
	var first := rect.position.y * width + rect.position.x
	var last_row := first + (rect.size.y - 1) * width
	return [first, first + rect.size.x - 1, last_row, last_row + rect.size.x - 1]


func _get_rect_between(index_1: int, index_2: int) -> Rect2i:
	var width := current_palette.width
	var cell_1 := Vector2i(index_1 % width, index_1 / width)
	var cell_2 := Vector2i(index_2 % width, index_2 / width)
	return Rect2i(cell_1.min(cell_2), (cell_1 - cell_2).abs() + Vector2i.ONE)


## Adds a color to the ones that are selected together, or removes it.
func toggle_selection(index: int) -> void:
	var indices := selected_indices.duplicate()
	if index in indices:
		indices.remove_at(indices.find(index))
	else:
		indices.append(index)
	selected_indices = indices


func unselect_swatch(mouse_button: int, palette_index: int) -> void:
	var index := convert_palette_index_to_grid_index(palette_index)
	if index >= 0 and index < swatches.size():
		swatches[index].show_selected_highlight(false, mouse_button)


func set_swatch_color(palette_index: int, color: Color) -> void:
	var index := convert_palette_index_to_grid_index(palette_index)
	if index >= 0 and index < swatches.size():
		swatches[index].set_swatch_color(color)


## Draws attention to a swatch.
func flash_swatch(palette_index: int) -> void:
	var index := convert_palette_index_to_grid_index(palette_index)
	if index >= 0 and index < swatches.size():
		swatches[index].flash()
		var scroll_container := get_parent() as ScrollContainer
		if scroll_container:
			scroll_container.ensure_control_visible(swatches[index])


func get_swatch_color(palette_index: int) -> Color:
	var index := convert_palette_index_to_grid_index(palette_index)
	if index >= 0 and index < swatches.size():
		return swatches[index].color
	return Color.TRANSPARENT


## Grid index adds grid window origin
func convert_grid_index_to_palette_index(index: int) -> int:
	return (
		(index / grid_size.x + grid_window_origin.y) * current_palette.width
		+ (index % grid_size.x + grid_window_origin.x)
	)


func convert_palette_index_to_grid_index(palette_index: int) -> int:
	var x := palette_index % current_palette.width
	var y := palette_index / current_palette.width
	return (x - grid_window_origin.x) + (y - grid_window_origin.y) * grid_size.x


func resize_grid() -> void:
	if is_instance_valid(current_palette):
		grid_size.x = current_palette.width
		grid_size.y = current_palette.height
	else:
		grid_size = Vector2i.ZERO
	setup_swatches()


func change_swatch_size(size_diff: Vector2) -> void:
	swatch_size += size_diff
	if swatch_size.x < MIN_SWATCH_SIZE.x:
		swatch_size = MIN_SWATCH_SIZE
	elif swatch_size.x > MAX_SWATCH_SIZE.x:
		swatch_size = MAX_SWATCH_SIZE

	for swatch in get_children():
		swatch.set_swatch_size(swatch_size)

	Global.config_cache.set_value("palettes", "swatch_size", swatch_size)


func _on_palette_swatch_pressed(mouse_button: int, index: int) -> void:
	var palette_index := convert_grid_index_to_palette_index(index)
	swatch_pressed.emit(mouse_button, palette_index)


func _on_palette_swatch_double_clicked(mouse_button: int, pos: Vector2, index: int) -> void:
	var palette_index := convert_grid_index_to_palette_index(index)
	swatch_double_clicked.emit(mouse_button, palette_index, pos)


func _on_palette_swatch_dropped(source_index: int, target_index: int) -> void:
	var palette_source_index := convert_grid_index_to_palette_index(source_index)
	var palette_target_index := convert_grid_index_to_palette_index(target_index)
	swatch_dropped.emit(palette_source_index, palette_target_index, get_drop_mode())
