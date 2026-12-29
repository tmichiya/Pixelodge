extends RefCounted
## A control below a column of panels, which is as wide as the column.
## There is the same space between them as between two panels.

const SplitHandle := preload("split_handle.gd")
const SizeLock := preload("size_lock.gd")

var control: Control
## The part of the layout that is above the control.
var column: DockableLayoutNode
var content_minimum_size := Vector2.ZERO
var size_lock: SizeLock

var _main_names: PackedStringArray


func _init(new_control: Control, main_names: PackedStringArray) -> void:
	control = new_control
	_main_names = main_names


## Finds the largest part of the layout around the main panel that has no other panels
## on its left and right side.
func update_column(root: DockableLayoutNode, has_visible_panels: Callable) -> void:
	column = _find_leaf(root)
	if not column:
		column = root
	while column != root and column.parent:
		var parent := column.parent
		var sibling := parent.second if parent.first == column else parent.first
		if (
			parent.is_horizontal()
			and has_visible_panels.call(column)
			and has_visible_panels.call(sibling)
			and not _has_only_main_names(sibling)
		):
			break
		column = parent


func get_layout_minimum_size() -> Vector2:
	if not control.visible:
		return content_minimum_size
	var minimum_size := control.get_combined_minimum_size()
	return Vector2(
		maxf(content_minimum_size.x, minimum_size.x),
		content_minimum_size.y + SplitHandle.SEPARATION + minimum_size.y
	)


func update_lock(content_lock: SizeLock) -> void:
	size_lock = content_lock
	if control.visible:
		size_lock.add_bottom(control.get_combined_minimum_size(), SplitHandle.SEPARATION)


## Returns the part of the [param rect] of the column that the control needs.
func get_control_rect(rect: Rect2) -> Rect2:
	var height := minf(control.get_combined_minimum_size().y, rect.size.y)
	var top := floorf(rect.end.y - height)
	return Rect2(rect.position.x, top, rect.size.x, rect.end.y - top)


## Returns the part of the [param rect] of the column that is left for the panels.
func get_content_rect(rect: Rect2) -> Rect2:
	if control.visible:
		var height := control.get_combined_minimum_size().y + SplitHandle.SEPARATION
		rect.size.y = maxf(floorf(rect.end.y - height) - rect.position.y, 0.0)
	return rect


func _find_leaf(node: DockableLayoutNode) -> DockableLayoutNode:
	if node is DockableLayoutPanel:
		return node if _main_names[0] in node.names else null
	if node is DockableLayoutSplit:
		var leaf := _find_leaf(node.first)
		return leaf if leaf else _find_leaf(node.second)
	return null


func _has_only_main_names(node: DockableLayoutNode) -> bool:
	for node_name in node.get_names():
		if node_name not in _main_names:
			return false
	return true
