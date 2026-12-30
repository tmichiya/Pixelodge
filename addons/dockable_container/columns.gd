extends RefCounted
## The columns of panels that are beside each other, from the top to the bottom.
##
## The layout only knows splits with two parts, whose borders are stored as a part of the size.
## This class handles horizontal splits inside of each other as one row of columns, so that only
## the column with the canvas changes its width if another column appears or disappears, and
## only the two columns beside a border change if the border is moved.

const SplitHandle := preload("split_handle.gd")
const SizeLock := preload("size_lock.gd")
const BottomArea := preload("bottom_area.gd")
const DropTarget := preload("drop_target.gd")

## The distance from a border where a panel can be dropped to get a new column.
const EDGE_SIZE := 24.0
## Narrow columns have smaller edges, so that panels can still be dropped on them.
const EDGE_RATIO := 0.25
## New columns do not make the canvas narrower than this, except if they need the space.
const SMALLEST_CANVAS_WIDTH := 200.0
const SEPARATION := SplitHandle.SEPARATION
## Rows of columns can only be inside of each other if a toolbar is beside one of them.
const MAX_ROWS := 3


class Column:
	extends RefCounted
	## The part of the layout, or [code]null[/code] for a column that is about to be added.
	var node: DockableLayoutNode
	## The panels that are visible.
	var names: PackedStringArray
	var rect := Rect2()
	var smallest_width := 0.0
	## The width is zero until it is known.
	var width := 0.0
	## Whether the user has locked the size.
	var is_locked := false
	## Whether the column always is as narrow as possible.
	var is_small := false


## Returns the names of the visible panels in a part of the layout.
var _get_visible_names: Callable
var _container: DockableContainer
var _rects: Dictionary[DockableLayoutNode, Rect2] = {}
var _controls := {}
## The area of [BottomArea], and the part of the layout above it.
var _bottom_node: DockableLayoutNode
var _bottom_height := 0.0
## The widths of the columns by the names of their panels, as a part of the whole width.
var _widths: Dictionary[String, float] = {}
var _small_names: Dictionary[String, bool] = {}
## The visible panels of the columns when the widths have been stored.
var _last_rows: Array = []


func _init(container: DockableContainer, get_visible_names: Callable) -> void:
	_container = container
	_get_visible_names = get_visible_names


## Forgets the widths, because there is another layout.
func reset() -> void:
	_widths.clear()
	_small_names.clear()
	_last_rows.clear()


## Forgets the widths of panels that have been moved to another column.
func forget(contents: Array[Control]) -> void:
	for content in contents:
		_widths.erase(String(content.name))
		_small_names.erase(String(content.name))


## Has to be called before the panels get their place.
func clear_rects() -> void:
	_rects.clear()
	_controls.clear()
	_bottom_node = null
	_bottom_height = 0.0


## Stores the place of a panel, a split or the bottom area.
func add_rect(control: Object, rect: Rect2) -> void:
	var node: DockableLayoutNode
	if control is SplitHandle:
		node = control.layout_split
	elif control is BottomArea:
		node = control.column
		if control.control.visible:
			_bottom_node = node
			_bottom_height = rect.end.y - control.get_content_rect(rect).end.y
	else:
		node = control.leaf
	# The bottom area comes before the panels above it, and is a part of their column.
	if node not in _rects:
		_rects[node] = rect
		_controls[node] = control


## Keeps the widths of the columns if one of them has been added, removed, shown or hidden.
## Returns [code]true[/code] if the panels need another place because of this.
## [param level] is the row of columns, as there can be another row inside of a column.
func keep_widths(level: int) -> bool:
	var rows := _get_rows()
	if level >= rows.size() or _last_rows.is_empty() or _get_row_names(rows) == _last_rows:
		return false
	var row := _get_visible_columns(rows[level])
	if row.size() < 2:
		return false
	for column in row:
		if not column.is_locked:
			column.width = 0
	_fill_widths(row, _get_rect(rows[level]).size.x)
	_apply_widths(rows[level], row)
	return true


## Stores the widths of the columns. They are not changed while only one column is visible,
## so that the others come back as they have been.
func remember() -> void:
	var rows := _get_rows()
	if rows.is_empty() or _container.size.x <= 0:
		return
	if _get_visible_columns(rows[0]).size() < 2:
		return
	for row in rows:
		_store_widths(_get_visible_columns(row))
	_last_rows = _get_row_names(rows)


## Stores the widths that the columns are going to have when panels have been dropped.
func commit(columns: Array[Column]) -> void:
	_store_widths(columns)
	if _last_rows.is_empty():
		_last_rows = [[]]  # This may be the first time that there is more than one column.


func _store_widths(columns: Array[Column]) -> void:
	for column in columns:
		for name in column.names:
			_widths[name] = column.width / _container.size.x
			if column.is_small:
				_small_names[name] = true
			else:
				_small_names.erase(name)


## Moves the border of a split, which only changes the columns on both sides of it. Locked columns
## are moved instead. Returns [code]false[/code] if the split is not between two columns.
func move_border(split: DockableLayoutSplit, position: float) -> bool:
	var sides := _get_sides(split)
	if sides.is_empty():
		return false
	var delta := position - sides[1].rect.position.x + SEPARATION * 0.5
	if sides[2] != sides[1]:
		delta = position - _get_border(split)
	_change_widths(split, sides[0], sides[2], delta)
	return true


## Gives the columns on both sides of a split the same width.
func center_border(split: DockableLayoutSplit) -> bool:
	var sides := _get_sides(split)
	if sides.is_empty():
		return false
	_change_widths(split, sides[0], sides[2], (sides[2].width - sides[0].width) * 0.5)
	return true


func _get_border(split: DockableLayoutSplit) -> float:
	return _get_rect(split.second).position.x - SEPARATION * 0.5


## Returns the column that changes on the first side, the one beside the border on the second side,
## and the one that changes on the second side.
func _get_sides(split: DockableLayoutSplit) -> Array[Column]:
	for row in _get_rows():
		if split != row and not _is_in_row(split, row):
			continue
		var first := _get_visible_columns(split.first)
		var second := _get_visible_columns(split.second)
		var next := second[0]
		first = first.filter(func(c: Column): return not c.is_locked)
		second = second.filter(func(c: Column): return not c.is_locked)
		if not first.is_empty() and not second.is_empty():
			return [first[-1], next, second[0]]
	return []


func _change_widths(
	split: DockableLayoutSplit, first: Column, second: Column, delta: float
) -> void:
	delta = minf(delta, second.width - second.smallest_width)
	delta = roundf(maxf(delta, first.smallest_width - first.width))
	for row in _get_rows():
		if split != row and not _is_in_row(split, row):
			continue
		var columns := _get_visible_columns(row)
		for column in columns:
			if column.node == first.node:
				column.width += delta
			elif column.node == second.node:
				column.width -= delta
			else:
				continue
			column.is_small = _is_toolbar(column) and column.width <= column.smallest_width
		_apply_widths(row, columns)


## Returns what happens if panels are dropped at [param point], or [code]null[/code] if it is
## not near the border of a column. The panels have the width [param length], or zero if they
## should always be as small as possible.
func find_target(
	point: Vector2, contents: Array[Control], length: float, smallest_length: float
) -> DropTarget:
	var rows := _get_rows()
	var area := _find_row(_container.layout.root, true)
	if rows.is_empty() or area != rows[0]:
		area = _get_part_below_toolbars(_container.layout.root)
		var columns: Array[Column] = [_create_column(area)]
		var target := _find_target_in_row(
			point, area, columns, true, contents, length, smallest_length
		)
		if target:
			return target
	for i in rows.size():
		var target := _find_target_in_row(
			point,
			rows[i],
			_get_visible_columns(rows[i]),
			i == 0 and area == rows[0],
			contents,
			length,
			smallest_length
		)
		if target:
			return target
	return null


func _find_target_in_row(
	point: Vector2,
	row: DockableLayoutNode,
	columns: Array[Column],
	has_ends: bool,
	contents: Array[Control],
	length: float,
	smallest_length: float
) -> DropTarget:
	var x := point.x - _container.global_position.x
	var y := point.y - _container.global_position.y
	var rect := _get_rect(row)
	if columns.is_empty() or not (has_ends or (y >= rect.position.y and y < rect.end.y)):
		return null
	for i in range(0 if has_ends else 1, columns.size() + int(has_ends)):
		var before := columns[i - 1] if i > 0 else null
		var after := columns[i] if i < columns.size() else null
		var border := after.rect.position.x if after else before.rect.end.x
		if before and after:
			border -= SEPARATION * 0.5
		var is_near := (
			(before and x <= border and x > border - _get_edge_size(before))
			or (after and x >= border and x < border + _get_edge_size(after))
		)
		if not is_near:
			continue
		for column: Column in [before, after]:
			if column and _is_part_of(column.names, contents):
				return DropTarget.new(DropTarget.Kind.HOME, _to_global(column.rect))
		var new_columns := _add_column(columns, i, contents, length, smallest_length)
		_fill_widths(new_columns, rect.size.x)
		if _sum(new_columns, null) + SEPARATION * (new_columns.size() - 1) > rect.size.x + 1:
			# There is no space for another column, so the panels stay in a window or get one.
			return DropTarget.new(DropTarget.Kind.WINDOW, Rect2())
		var new_rect := _place_columns(new_columns, _get_rect_without(row, contents), null)
		var target := DropTarget.new(DropTarget.Kind.COLUMN, _to_global(new_rect))
		target.node = before.node if before else after.node
		target.margin = DockableLayout.MARGIN_RIGHT if before else DockableLayout.MARGIN_LEFT
		target.columns = new_columns
		return target
	return null


static func _get_edge_size(column: Column) -> float:
	return minf(EDGE_SIZE, column.rect.size.x * EDGE_RATIO)


## Returns the columns after [param contents] have been moved to a new one before the column
## [param index]. The new column gets its width from the canvas, which keeps at least one half.
func _add_column(
	columns: Array[Column],
	index: int,
	contents: Array[Control],
	length: float,
	smallest_length: float
) -> Array[Column]:
	var result: Array[Column] = []
	var added := Column.new()
	for content in contents:
		added.names.append(content.name)
	added.smallest_width = smallest_length
	added.is_small = length <= 0
	var main := _find_main_column(columns)
	var main_width := main.width
	var new_index := 0
	for i in columns.size():
		var column := columns[i]
		if _is_part_of(column.names, contents):
			# The whole column is moved, so it keeps its width.
			added.width = column.width
			added.is_small = column.is_small
			continue
		if i < index:
			new_index += 1
		column.names = Array(column.names).filter(func(n: String): return n not in added.names)
		result.append(column)
	if added.width <= 0:
		var smallest_rest := maxf(main.smallest_width, SMALLEST_CANVAS_WIDTH)
		var largest := minf(main_width * 0.5, main_width - SEPARATION - smallest_rest)
		added.width = roundf(maxf(minf(length, largest), smallest_length))
		if main in result:
			main.width = main_width - SEPARATION - added.width
	result.insert(new_index, added)
	return result


## Returns the smallest size of [param content] in a column. Toolbars can get narrower there.
static func get_smallest_size(content: Control) -> Vector2:
	var smallest_size := content.get_combined_minimum_size()
	if content.has_method(&"get_column_width"):
		smallest_size.x = minf(smallest_size.x, content.get_column_width())
	return smallest_size


## Returns the area where a column that has no visible panels appears if [param content] is
## shown again, or an empty one if the content has no column of its own.
func get_returning_rect(node: DockableLayoutNode, content: Control) -> Rect2:
	for row in _get_rows():
		var columns: Array[Column] = []
		var returning: Column
		for column in _get_columns(row):
			if not column.names.is_empty():
				columns.append(column)
			elif column.node == node or _is_inside(node, column.node):
				returning = column
				returning.names = [content.name]
				returning.smallest_width = get_smallest_size(content).x
				columns.append(column)
		if returning and columns.size() > 1:
			_fill_widths(columns, _get_rect(row).size.x)
			return _to_global(_place_columns(columns, _get_rect(row), returning.node))
	return Rect2()


## Returns the place of the column with [param node] if all columns have a width.
static func _place_columns(columns: Array[Column], rect: Rect2, node: DockableLayoutNode) -> Rect2:
	var x := rect.position.x
	for column in columns:
		if column.node == node:
			return Rect2(x, rect.position.y, column.width, rect.size.y)
		x += column.width + SEPARATION
	return Rect2()


## Determines the unknown widths of columns that are [param total] wide together. The column
## with the canvas gets the space that is left by the others.
func _fill_widths(columns: Array[Column], total: float) -> void:
	var main := _find_main_column(columns)
	var space := total - SEPARATION * (columns.size() - 1)
	var unknown: Array[Column] = []
	for column in columns:
		if column.width > 0 or column == main:
			continue
		column.width = _get_remembered_width(column)
		if column.width <= 0:
			unknown.append(column)
	for column in unknown:
		var largest := (space - _sum(columns, main)) * 0.5
		column.width = minf(_estimate_width(column, columns, main, space), largest)
	var others := 0.0
	var shrinkable := 0.0
	for column in columns:
		if column == main:
			continue
		if not column.is_locked:
			column.width = roundf(maxf(column.width, column.smallest_width))
			if column.is_small:
				column.width = column.smallest_width
			shrinkable += column.width - column.smallest_width
		others += column.width
	var missing := minf(others + main.smallest_width - space, shrinkable)
	if missing > 0:
		for column in columns:
			if column != main and not column.is_locked:
				var part := (column.width - column.smallest_width) / shrinkable
				column.width = floorf(column.width - missing * part)
	main.width = maxf(space - _sum(columns, main), main.smallest_width)


static func _sum(columns: Array[Column], excluded: Column) -> float:
	var sum := 0.0
	for column in columns:
		if column != excluded:
			sum += column.width
	return sum


## Panels that have been in the column until now know its width better than others,
## which may have been hidden for a while.
func _get_remembered_width(column: Column) -> float:
	var width := 0.0
	for name in column.names:
		if not _widths.has(name):
			continue
		var is_recent := _last_rows.any(
			func(row: Array): return row.any(func(names: PackedStringArray): return name in names)
		)
		if is_recent or width == 0:
			width = _widths[name] * _container.size.x
			column.is_small = _small_names.has(name)
		if is_recent:
			break
	return width


## Returns the width of a column that has not been visible yet, which is stored in the layout as
## a part of the space together with the columns beside it.
func _estimate_width(column: Column, columns: Array[Column], main: Column, space: float) -> float:
	var node := column.node
	while node.parent and node.parent.is_horizontal():
		var split := node.parent
		var is_first := split.first == node
		var part := split.percent if is_first else 1.0 - split.percent
		var sibling := split.second if is_first else split.first
		var sibling_width := 0.0
		var has_main := false
		for other in columns:
			if other.node and (other.node == sibling or _is_inside(other.node, sibling)):
				sibling_width += other.width
				has_main = has_main or other == main
		if has_main:
			return (space - _sum(columns, main) + sibling_width - main.width) * part
		if sibling_width > 0:
			return sibling_width * part / maxf(1.0 - part, 0.1)
		node = split
	return 0.0


## Moves the borders of the splits, so that the columns get their width.
## Returns the width of [param node], or -1 if nothing in it is visible.
func _apply_widths(node: DockableLayoutNode, columns: Array[Column]) -> float:
	for column in columns:
		if column.node == node:
			return column.width
	if not _is_row(node):
		return -1.0
	var split := node as DockableLayoutSplit
	var first := _apply_widths(split.first, columns)
	var second := _apply_widths(split.second, columns)
	if first < 0 or second < 0:
		return maxf(first, second)
	var length := first + SEPARATION + second
	if _is_small(split.first, columns):
		split.percent = 0.0
	elif _is_small(split.second, columns):
		split.percent = 1.0
	else:
		split.percent = (first + SEPARATION * 0.5) / length
	return length


static func _is_small(node: DockableLayoutNode, columns: Array[Column]) -> bool:
	for column in columns:
		if (column.node == node or _is_inside(column.node, node)) and not column.is_small:
			return false
	return true


## Returns the splits that contain a row of columns. The first one is the largest,
## and the others are inside of the column with the canvas.
func _get_rows() -> Array[DockableLayoutNode]:
	var rows: Array[DockableLayoutNode] = []
	var row := _find_row(_container.layout.root, true)
	if not row:
		# There are panels that are as wide as the window, above or below the columns.
		row = _find_main_leaf(_container.layout.root)
		var last_row: DockableLayoutNode
		while row:
			if _is_row(row) and _get_visible_columns(row).size() > 1:
				last_row = row
			row = row.parent
		row = last_row
	while row:
		rows.append(row)
		var main := _find_main_column(_get_visible_columns(row))
		row = _find_row(main.node, false) if main and _has_main_name(main) else null
	return rows


## Returns the horizontal split in [param node] that has nothing but toolbars above and below it.
func _find_row(node: DockableLayoutNode, is_root: bool) -> DockableLayoutNode:
	while node is DockableLayoutSplit and not _is_row(node):
		var first := _get_visible_names.call(node.first) as PackedStringArray
		var second := _get_visible_names.call(node.second) as PackedStringArray
		if _are_toolbars(first) and not _are_toolbars(second):
			node = node.second
		elif _are_toolbars(second) and not _are_toolbars(first):
			node = node.first
		else:
			return null
	if not _is_row(node):
		return null
	return node if is_root or _get_visible_columns(node).size() > 1 else null


func _get_part_below_toolbars(node: DockableLayoutNode) -> DockableLayoutNode:
	while node is DockableLayoutSplit and not _is_row(node):
		if not _are_toolbars(_get_visible_names.call(node.first)):
			break
		if _are_toolbars(_get_visible_names.call(node.second)):
			break
		node = node.second
	return node


func _find_main_leaf(node: DockableLayoutNode) -> DockableLayoutNode:
	if node is DockableLayoutSplit:
		var leaf := _find_main_leaf(node.first)
		return leaf if leaf else _find_main_leaf(node.second)
	var names := node.get_names()
	return node if Array(_container.main_names).any(func(n: String): return n in names) else null


## Returns all columns of a row, including the ones without visible panels.
func _get_columns(node: DockableLayoutNode) -> Array[Column]:
	if _is_row(node):
		return _get_columns(node.first) + _get_columns(node.second)
	return [_create_column(node)]


func _get_visible_columns(node: DockableLayoutNode) -> Array[Column]:
	return _get_columns(node).filter(func(c: Column): return not c.names.is_empty())


func _create_column(node: DockableLayoutNode) -> Column:
	var column := Column.new()
	column.node = node
	column.names = _get_visible_names.call(node)
	var visible_node := _get_visible_node(node)
	if not visible_node:
		return column
	var control = _controls[visible_node]
	var lock: SizeLock = control.size_lock
	column.rect = _rects[visible_node]
	column.width = column.rect.size.x
	column.smallest_width = maxf(control.get_layout_minimum_size().x, lock.minimum_size.x)
	column.is_locked = lock.strength.x != SizeLock.NONE
	if column.is_locked:
		column.width = lock.length.x
	column.is_small = (
		column.width < column.smallest_width + 1.0
		and (_is_toolbar(column) or _has_border_at_end(node) or _is_known_as_small(column))
	)
	return column


func _is_known_as_small(column: Column) -> bool:
	return Array(column.names).any(func(n: String): return _small_names.has(n))


static func _has_border_at_end(node: DockableLayoutNode) -> bool:
	var split := node.parent
	if not split or not split.is_horizontal():
		return false
	return split.percent == (0.0 if split.first == node else 1.0)


func _get_rect(node: DockableLayoutNode) -> Rect2:
	var visible_node := _get_visible_node(node)
	return _rects[visible_node] if visible_node else Rect2()


## Returns the space for a new column in [param row] after [param contents] have been moved there.
func _get_rect_without(row: DockableLayoutNode, contents: Array[Control]) -> Rect2:
	var rect := _get_rect(row)
	if _bottom_node and _bottom_node != row and _is_inside(row, _bottom_node):
		# The bottom area will only be below the canvas.
		rect.size.y += _bottom_height
	var node: DockableLayoutNode = row
	while node.parent and not node.parent.is_horizontal():
		var sibling := node.parent.second if node.parent.first == node else node.parent.first
		if _is_part_of(_get_visible_names.call(sibling), contents) and _get_visible_node(sibling):
			rect = rect.merge(_get_rect(sibling))
		node = node.parent
	return rect


## Splits with only one visible part do not have their own place.
func _get_visible_node(node: DockableLayoutNode) -> DockableLayoutNode:
	while node not in _controls:
		if node is not DockableLayoutSplit:
			return null
		var has_first := not (_get_visible_names.call(node.first) as PackedStringArray).is_empty()
		node = node.first if has_first else node.second
	return node


## Returns the column that contains the canvas, or another one if there is none.
func _find_main_column(columns: Array[Column]) -> Column:
	var main: Column
	for column in columns:
		if _has_main_name(column):
			return column
		if column.is_locked or column.is_small:
			continue
		if not main or column.width > main.width:
			main = column
	return main if main or columns.is_empty() else columns[-1]


func _has_main_name(column: Column) -> bool:
	return Array(column.names).any(func(n: String): return n in _container.main_names)


func _is_toolbar(column: Column) -> bool:
	return _are_toolbars(column.names)


func _are_toolbars(names: PackedStringArray) -> bool:
	return Array(names).all(func(n: String): return n in _container.toolbar_names)


func _get_row_names(rows: Array[DockableLayoutNode]) -> Array:
	return rows.map(
		func(row: DockableLayoutNode):
			return _get_visible_columns(row).map(func(c: Column): return c.names)
	)


func _to_global(rect: Rect2) -> Rect2:
	rect.position += _container.global_position
	return rect


static func _is_row(node: DockableLayoutNode) -> bool:
	return node is DockableLayoutSplit and node.is_horizontal()


static func _is_in_row(node: DockableLayoutNode, row: DockableLayoutNode) -> bool:
	while node and node != row and _is_row(node):
		node = node.parent
	return node == row


static func _is_inside(node: DockableLayoutNode, ancestor: DockableLayoutNode) -> bool:
	while node and node != ancestor:
		node = node.parent
	return node == ancestor


static func _is_part_of(names: PackedStringArray, contents: Array[Control]) -> bool:
	return Array(names).all(
		func(n: String): return contents.any(func(c: Control): return c.name == n)
	)
