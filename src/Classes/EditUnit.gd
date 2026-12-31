class_name EditUnit
extends RefCounted
## Makes tools work with blocks of pixels of a certain size, such as the size of a map chip.
## There are two units, and up to one of them can be in use.

signal changed

enum Mode { SIZE, DIVISIONS, FIRST_GRID, SECOND_GRID }

const UNIT_COUNT := 2

## The actions that change the unit while a shape is being drawn, one for each unit.
const SHAPE_ACTIONS: Array[StringName] = [&"shape_edit_unit_1", &"shape_edit_unit_2"]
## The actions that change the unit while something is being moved.
const MOVE_ACTIONS: Array[StringName] = [&"move_edit_unit_1", &"move_edit_unit_2"]

## The unit that is being used. 0 means that pixels are being edited normally.
var active := 0:
	set(value):
		active = value
		Global.config_cache.set_value("tools", "edit_unit_active", active)
		changed.emit()
var modes: Array[Mode] = [Mode.FIRST_GRID, Mode.SECOND_GRID]
## The size in pixels, or the number of divisions of the canvas. Also used as the size when there
## is no second grid.
var values: Array[Vector2i] = [Vector2i(16, 16), Vector2i(32, 32)]
## Actions that have no effect until their keys have been released.
var _ignored_actions: Array[StringName] = []


func load_config() -> void:
	for i in UNIT_COUNT:
		modes[i] = Global.config_cache.get_value("tools", "edit_unit_%s_mode" % (i + 1), modes[i])
		values[i] = Global.config_cache.get_value(
			"tools", "edit_unit_%s_value" % (i + 1), values[i]
		)
	active = Global.config_cache.get_value("tools", "edit_unit_active", 0)


func set_unit(number: int, mode: Mode, value: Vector2i) -> void:
	modes[number - 1] = mode
	values[number - 1] = value.maxi(1)
	Global.config_cache.set_value("tools", "edit_unit_%s_mode" % number, mode)
	Global.config_cache.set_value("tools", "edit_unit_%s_value" % number, values[number - 1])
	changed.emit()


## Returns the area of the first block of the canvas, for the active unit by default.
## Its size is zero if no unit is being used, or if the canvas can't be divided evenly.
func get_block(number := active) -> Rect2i:
	if number < 1 or number > UNIT_COUNT:
		return Rect2i()
	var value := values[number - 1]
	match modes[number - 1]:
		Mode.DIVISIONS:
			var canvas_size := Global.current_project.size
			if canvas_size % value != Vector2i.ZERO:
				return Rect2i()
			return Rect2i(Vector2i.ZERO, canvas_size / value)
		Mode.FIRST_GRID:
			return Rect2i(Global.grids[0].grid_offset, Global.grids[0].grid_size)
		Mode.SECOND_GRID:
			if Global.grids.size() > 1:
				return Rect2i(Global.grids[1].grid_offset, Global.grids[1].grid_size)
	return Rect2i(Vector2i.ZERO, value)


## Returns the unit that is being used while the keys of [param actions] are taken into account.
## They turn on their unit, or turn it off if it is already the active one.
func get_active(actions: Array[StringName]) -> int:
	for i in actions.size():
		if Input.is_action_pressed(actions[i]) and actions[i] not in _ignored_actions:
			return 0 if active == i + 1 else i + 1
	return active


## Makes the keys that are being held not change the unit until they are pressed again.
## Used when they have already done something else, such as duplicating the selection.
func ignore_held_actions(actions: Array[StringName]) -> void:
	for action in actions:
		if Input.is_action_pressed(action) and action not in _ignored_actions:
			_ignored_actions.append(action)


func handle_input(event: InputEvent) -> void:
	for action: StringName in _ignored_actions.duplicate():
		if event.is_action_released(action):
			_ignored_actions.erase(action)


func is_active(number := active) -> bool:
	return get_block(number).has_area() and not Tools.is_placing_tiles()


## Moves two points to the corners of the blocks they are in, so that the area between them
## covers both of the blocks. If both of them are in the same row or column of blocks,
## [param is_line] makes them stay on the same row or column of pixels.
func expand(origin: Vector2i, dest: Vector2i, is_line := false) -> Array[Vector2i]:
	var number := get_active(SHAPE_ACTIONS)
	if not is_active(number):
		return [origin, dest]
	var block := get_block(number)
	for axis in 2:
		var size := block.size[axis]
		var offset := block.position[axis]
		var origin_block := floori(float(origin[axis] - offset) / size)
		var dest_block := floori(float(dest[axis] - offset) / size)
		origin[axis] = origin_block * size + offset
		dest[axis] = dest_block * size + offset
		if is_line and origin_block == dest_block:
			continue
		if dest_block >= origin_block:
			dest[axis] += size - 1
		else:
			origin[axis] += size - 1
	return [origin, dest]


## Returns the area that reaches from [param dest] equally far to the other side of
## [param origin]. Its center is the whole block that contains [param origin].
func get_centered_rect(origin: Vector2i, dest: Vector2i, is_square: bool) -> Rect2i:
	var center := expand(origin, origin)
	var corners := expand(origin, dest)
	var center_size := center[1] - center[0] + Vector2i.ONE
	var size := (corners[1] - corners[0]).abs() * 2 + Vector2i.ONE * 2 - center_size
	if is_square:
		var square_size := maxi(size.x, size.y)
		size = Vector2i(square_size, square_size)
	return Rect2i(center[0] - (size - center_size) / 2, size)


## Returns the ends of a line that reaches from [param dest] equally far to the other side of
## [param origin]. Its center is the middle of the block that contains [param origin].
func expand_line_from_center(origin: Vector2i, dest: Vector2i) -> Array[Vector2i]:
	var center := expand(origin, origin)
	var corners := expand(origin, dest, true)
	for axis in 2:
		if corners[0][axis] != corners[1][axis]:
			corners[0][axis] = center[0][axis] + center[1][axis] - corners[1][axis]
	return corners


## Snaps [param pos] so that its distance from [param start] is a multiple of the unit.
func snap_distance(start: Vector2i, pos: Vector2i) -> Vector2i:
	var number := get_active(MOVE_ACTIONS)
	if not is_active(number):
		return pos
	return start + Vector2i(Vector2(pos - start).snapped(get_block(number).size))


## Returns the index of the block that contains [param pos], from left to right and from top to
## bottom. Returns -1 if [param pos] is outside of the canvas or if no unit is being used.
func get_block_index(pos: Vector2i) -> int:
	var canvas_size := Global.current_project.size
	if not is_active() or not Rect2i(Vector2i.ZERO, canvas_size).has_point(pos):
		return -1
	var block := get_block()
	var first := Vector2i(block.position.x % block.size.x, block.position.y % block.size.y)
	for axis in 2:
		if first[axis] > 0:  # There are incomplete blocks before the first one.
			first[axis] -= block.size[axis]
	var columns := ceili(float(canvas_size.x - first.x) / block.size.x)
	var block_pos := (pos - first) / block.size
	return block_pos.x + block_pos.y * columns
