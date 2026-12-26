class_name EditUnit
extends RefCounted
## Makes tools work with blocks of pixels of a certain size, such as the size of a map chip.
## There are two units, and up to one of them can be in use.

signal changed

enum Mode { SIZE, DIVISIONS, FIRST_GRID, SECOND_GRID }

const UNIT_COUNT := 2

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


func is_active() -> bool:
	return get_block().has_area() and not Tools.is_placing_tiles()


## Moves two points to the corners of the blocks they are in, so that the area between them
## covers both of the blocks. If both of them are in the same row or column of blocks,
## [param is_line] makes them stay on the same row or column of pixels.
func expand(origin: Vector2i, dest: Vector2i, is_line := false) -> Array[Vector2i]:
	if not is_active():
		return [origin, dest]
	var block := get_block()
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


## Snaps [param pos] so that its distance from [param start] is a multiple of the unit.
func snap_distance(start: Vector2i, pos: Vector2i) -> Vector2i:
	if not is_active():
		return pos
	return start + Vector2i(Vector2(pos - start).snapped(get_block().size))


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
