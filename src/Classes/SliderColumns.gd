class_name SliderColumns
extends RefCounted
## Gives the lines of all of the sliders that are below each other the same start and end,
## even if the sliders are in different containers. Each window and each docked panel is
## handled separately. [ValueSlider]s use this on their own.

## Sliders belong to the same column if they share at least this part of the wider one.
const SHARED_PART := 0.6

static var _sliders: Dictionary[int, Array] = {}  ## By the instance ID of the window or panel.
static var _queued: Dictionary[int, bool] = {}


## Called when [param slider] enters the tree. Returns the ID that the other methods need.
static func add(slider: ValueSlider) -> int:
	var id := _find_scope(slider).get_instance_id()
	if not _sliders.has(id):
		_sliders[id] = []
	_sliders[id].append(slider)
	queue_update(id)
	return id


static func remove(slider: ValueSlider, id: int) -> void:
	if not _sliders.has(id):
		return
	_sliders[id].erase(slider)
	if _sliders[id].is_empty():
		_sliders.erase(id)
		_queued.erase(id)
	else:
		queue_update(id)


## Updates the lines before the next frame is drawn.
static func queue_update(id: int) -> void:
	if not _sliders.has(id) or _queued.has(id):
		return
	_queued[id] = true
	update_if_queued.bind(id).call_deferred()


static func update_if_queued(id: int) -> void:
	if not _queued.erase(id):
		return
	var sliders: Array[ValueSlider] = []
	for slider: ValueSlider in _sliders.get(id, []):
		if slider.show_progress and slider.is_visible_in_tree():
			sliders.append(slider)
	for column in _find_columns(sliders):
		_align(column)


## Returns the window or the docked panel that contains [param node].
static func _find_scope(node: Node) -> Node:
	while node.get_parent() and node is not Window:
		if node.get_parent() is DockableContainer:
			break
		node = node.get_parent()
	return node


static func _find_columns(sliders: Array[ValueSlider]) -> Array[Array]:
	var columns: Array[Array] = []
	for slider in sliders:
		var column: Array = [slider]
		for other: Array in columns.duplicate():
			if other.any(_is_same_column.bind(slider)):
				column = other + column
				columns.erase(other)
		columns.append(column)
	return columns


static func _is_same_column(a: ValueSlider, b: ValueSlider) -> bool:
	var rect_a := a.get_global_rect()
	var rect_b := b.get_global_rect()
	var shared := minf(rect_a.end.x, rect_b.end.x) - maxf(rect_a.position.x, rect_b.position.x)
	return shared >= maxf(rect_a.size.x, rect_b.size.x) * SHARED_PART


static func _align(column: Array) -> void:
	var bounds := _get_shared_bounds(column, func(slider): return slider.get_own_line_bounds())
	if bounds.y - bounds.x >= ValueSlider.SMALLEST_LINE_LENGTH:
		_set_lines(column, ValueSlider.LineForm.BESIDE_TEXT, bounds)
		return
	# The bands of colors always stay beside the text.
	var bands := column.filter(func(slider): return slider is ColorSlider)
	var lines := column.filter(func(slider): return slider is not ColorSlider)
	if not bands.is_empty():
		bounds = _get_shared_bounds(bands, func(slider): return slider.get_own_line_bounds())
		_set_lines(bands, ValueSlider.LineForm.BESIDE_TEXT, bounds)
	if lines.is_empty():
		return
	bounds = _get_shared_bounds(lines, func(slider): return slider.get_wide_line_bounds())
	var form := ValueSlider.LineForm.BELOW_TEXT
	if lines.any(func(slider): return not slider.has_space_for_line()):
		form = ValueSlider.LineForm.NONE
	_set_lines(lines, form, bounds)


## Returns the part that is inside of the bounds of all of the [param sliders].
static func _get_shared_bounds(sliders: Array, get_bounds: Callable) -> Vector2:
	var shared := Vector2(-INF, INF)
	for slider: ValueSlider in sliders:
		var bounds: Vector2 = get_bounds.call(slider) + Vector2.ONE * _get_offset(slider)
		shared = Vector2(maxf(shared.x, bounds.x), minf(shared.y, bounds.y))
	return shared


static func _set_lines(sliders: Array, form: ValueSlider.LineForm, bounds: Vector2) -> void:
	for slider: ValueSlider in sliders:
		slider.set_line(form, bounds - Vector2.ONE * _get_offset(slider))


## The position of the side of [param slider] where its text starts, in the direction of the text.
static func _get_offset(slider: ValueSlider) -> float:
	var rect := slider.get_global_rect()
	return -rect.end.x if slider.is_layout_rtl() else rect.position.x
