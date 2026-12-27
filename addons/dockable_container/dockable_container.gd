@tool
class_name DockableContainer
extends Container

## Emitted when a panel has been moved to its own window, or back from it.
signal floating_changed

const SplitHandle := preload("split_handle.gd")
const DockablePanel := preload("dockable_panel.gd")
const DragNDropPanel := preload("drag_n_drop_panel.gd")
const BottomArea := preload("bottom_area.gd")
const DropTarget := preload("drop_target.gd")

@export var tab_alignment := TabBar.ALIGNMENT_CENTER:
	get:
		return _tab_align
	set(value):
		_tab_align = value
		for i in _panel_container.get_child_count():
			var panel := _panel_container.get_child(i) as DockablePanel
			panel.tab_alignment = value
@export var use_hidden_tabs_for_min_size := false:
	get:
		return _use_hidden_tabs_for_min_size
	set(value):
		_use_hidden_tabs_for_min_size = value
		for i in _panel_container.get_child_count():
			var panel := _panel_container.get_child(i) as DockablePanel
			panel.use_hidden_tabs_for_min_size = value
@export var tabs_visible := true:
	get:
		return _tabs_visible
	set(value):
		_tabs_visible = value
		for i in _panel_container.get_child_count():
			var panel := _panel_container.get_child(i) as DockablePanel
			panel.show_tabs = _tabs_visible
## If [code]true[/code] and a panel only has one tab, it shows a thin title instead of that tab,
## even if [member tabs_visible] is [code]true[/code]. The panels can then only be moved to their
## own windows and to the tabs of other panels, but not to the sides of other panels.
## Only takes effect is [member tabs_visible] is [code]true[/code].
@export var hide_single_tab := false:
	get:
		return _hide_single_tab
	set(value):
		_hide_single_tab = value
		for i in _panel_container.get_child_count():
			var panel := _panel_container.get_child(i) as DockablePanel
			panel.hide_single_tab = _hide_single_tab
		queue_sort()
@export var rearrange_group := 0
@export var layout := DockableLayout.new():
	get:
		return _layout
	set(value):
		set_layout(value)
## If `clone_layout_on_ready` is true, `layout` will be cloned checked `_ready`.
## This is useful for leaving layout Resources untouched in case you want to
## restore layout to its default later.
@export var clone_layout_on_ready := true

var _layout := DockableLayout.new()
var _panel_container := Container.new()
var _windows_container := Container.new()
var _split_container := Container.new()
var _drag_n_drop_panel := DragNDropPanel.new()
var _title_container := Control.new()
var _dragged_tab: Control
var _drag_position := Vector2.ZERO
var _is_drag_released := false
var _has_titles := false
var _tab_align := TabBar.ALIGNMENT_CENTER
var _tabs_visible := true
var _use_hidden_tabs_for_min_size := false
var _hide_single_tab := false
var _current_panel_index := 0
var _current_split_index := 0
var _children_names := {}
var _layout_dirty := false
var _bottom_area: BottomArea


func _init() -> void:
	child_entered_tree.connect(_child_entered_tree)
	child_exiting_tree.connect(_child_exiting_tree)


func _ready() -> void:
	set_process_input(false)
	_panel_container.name = "_panel_container"
	add_child(_panel_container)
	move_child(_panel_container, 0)
	_split_container.name = "_split_container"
	_split_container.mouse_filter = MOUSE_FILTER_IGNORE
	_windows_container.name = "_windows_container"
	get_parent().call_deferred("add_child", _windows_container)

	_drag_n_drop_panel.name = "_drag_n_drop_panel"
	add_child(_drag_n_drop_panel)
	_title_container.name = "_title_container"
	_title_container.mouse_filter = MOUSE_FILTER_IGNORE
	# The handles overlap the panels, because the space between the panels is too narrow.
	add_child(_split_container, false, Node.INTERNAL_MODE_BACK)
	add_child(_title_container, false, Node.INTERNAL_MODE_BACK)

	if not _layout:
		set_layout(null)
	elif clone_layout_on_ready and not Engine.is_editor_hint():
		set_layout(_layout.clone())


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_SORT_CHILDREN:
			_resort()
		NOTIFICATION_DRAG_BEGIN:
			var data = get_viewport().gui_get_drag_data()
			if not _can_handle_drag_data(data):
				return
			_dragged_tab = _get_dragged_tab(data)
			_drag_position = get_viewport().get_mouse_position()
			_is_drag_released = false
			_drag_n_drop_panel.enable(true)
			_drag_n_drop_panel.tab_bar_rects = _get_tab_bar_rects()
			set_process_input(true)
		NOTIFICATION_DRAG_END:
			_finish_drag()
			_drag_n_drop_panel.disable()
			set_process_input(false)
		NOTIFICATION_TRANSLATION_CHANGED:
			# This is needed when switching to a language with a different layout,
			# such as from a LTR to a RTL language and vice versa.
			_resort.call_deferred()


func _input(event: InputEvent) -> void:
	assert(get_viewport().gui_is_dragging(), "FIXME: should only be called when dragging")
	if event is InputEventMouse:
		_drag_position = event.position
	if event is InputEventMouseMotion:
		_show_drop_target(_find_drop_target(_drag_position))
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_is_drag_released = not event.pressed


func _child_entered_tree(node: Node) -> void:
	if _is_own_control(node):
		return
	_drag_n_drop_panel.move_to_front()
	_track_and_add_node(node)


func _child_exiting_tree(node: Node) -> void:
	if _is_own_control(node):
		return
	_untrack_node(node)


func _can_drop_data(_position: Vector2, data) -> bool:
	return _can_handle_drag_data(data) and _find_drop_target(_drag_position) != null


func _drop_data(_position: Vector2, data) -> void:
	var tab := _dragged_tab if _dragged_tab else _get_foreign_tab(data)
	_move_to_target(tab, _find_drop_target(_drag_position))
	_dragged_tab = null


func _move_to_target(tab: Control, target: DropTarget) -> void:
	if not target or not is_instance_valid(tab) or target.kind == DropTarget.Kind.HOME:
		return
	if tab is DockableReferenceControl:
		tab = tab.reference_to
	if target.kind == DropTarget.Kind.WINDOW:
		make_floating.call_deferred(tab, _get_dropped_window_position())
		return
	if not _is_managed_node(tab):
		tab.get_parent().remove_child(tab)
		add_child(tab)
	if target.kind == DropTarget.Kind.SPLIT:
		_layout.split_leaf_with_node(target.leaf, tab, target.margin)
	else:
		_layout.move_node_to_leaf(tab, target.leaf, target.leaf.names.size())
		target.leaf.current_tab = target.leaf.names.size() - 1
	_layout_dirty = true
	queue_sort()


## Returns the tab of a [TabContainer] that does not belong to this container.
func _get_foreign_tab(data) -> Control:
	var from_node := get_node(data.from_path)
	while is_instance_valid(from_node) and from_node is not TabContainer:
		from_node = from_node.get_parent()
	if not is_instance_valid(from_node):
		return null
	return from_node.get_tab_control(
		data.tabc_element if data.has("tabc_element") else data.tab_index
	)


func _get_panels() -> Array[DockablePanel]:
	var panels: Array[DockablePanel] = []
	for i in _panel_container.get_child_count():
		panels.append(_panel_container.get_child(i))
	return panels


## Returns the areas of the visible tab bars, which handle the dropped tabs themselves.
func _get_tab_bar_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for panel in _get_panels():
		if panel.tabs_visible:
			rects.append(panel.get_header_rect())
	return rects


## Returns what happens if the dragged tab is dropped at [param point], or [code]null[/code].
func _find_drop_target(point: Vector2) -> DropTarget:
	for panel in _get_panels():
		var rect := panel.get_full_rect()
		if not rect.has_point(point):
			continue
		var is_home := _dragged_tab != null and _dragged_tab.get_parent() == panel
		var header_rect := panel.get_header_rect()
		if header_rect.has_point(point):
			if is_home:
				return DropTarget.new(DropTarget.Kind.HOME, rect)
			return DropTarget.new(DropTarget.Kind.TAB, header_rect, panel.leaf)
		if not hide_single_tab and not (is_home and panel.get_tab_count() == 1):
			var child_rect := panel.get_child_rect()
			var edge := DropTarget.find_edge(child_rect, point)
			if edge >= 0:
				var half := DropTarget.get_half(child_rect, edge)
				var target := DropTarget.new(DropTarget.Kind.SPLIT, half, panel.leaf)
				target.margin = edge
				return target
		if is_home:
			return DropTarget.new(DropTarget.Kind.HOME, rect)
		break
	if not _dragged_tab:
		return null
	var window_size := _dragged_tab.size.max(FloatingWindow.SMALLEST_DEFAULT_SIZE)
	return DropTarget.new(
		DropTarget.Kind.WINDOW, Rect2(point + FloatingWindow.DROP_OFFSET, window_size)
	)


func _show_drop_target(target: DropTarget) -> void:
	if target:
		var is_window := target.kind == DropTarget.Kind.WINDOW
		_drag_n_drop_panel.show_target(target.rect, is_window)
	else:
		_drag_n_drop_panel.show_target(Rect2(), false)


func _get_dragged_tab(data) -> Control:
	if not _can_handle_drag_data(data):
		return null
	var panel := get_node(data.from_path)
	while is_instance_valid(panel) and panel is not TabContainer:
		panel = panel.get_parent()
	if not panel is DockablePanel:
		return null
	return panel.get_tab_control(data.tabc_element if data.has("tabc_element") else data.tab_index)


## Moves the dragged tab if it has been released where no control accepts it,
## such as outside of the main window. Nothing happens if the drag has been canceled.
func _finish_drag() -> void:
	if (
		is_instance_valid(_dragged_tab)
		and _is_drag_released
		and not get_viewport().gui_is_drag_successful()
	):
		_move_to_target(_dragged_tab, _find_drop_target(_drag_position))
	_dragged_tab = null


## Returns the position of a new window whose title bar is at the mouse.
func _get_dropped_window_position() -> Vector2i:
	if not FloatingWindow.can_be_native():
		return Vector2i(_drag_position + FloatingWindow.DROP_OFFSET)
	var mouse := get_window().position + Vector2i(_get_screen_transform() * _drag_position)
	return mouse + Vector2i(FloatingWindow.DROP_OFFSET)


## Converts positions of the interface to pixels of the main window.
func _get_screen_transform() -> Transform2D:
	return get_viewport().get_final_transform()


## Returns the area where the content of a window appears if it is moved back.
func _get_home_rect(content: Control) -> Rect2:
	var node: DockableLayoutNode = _layout.get_leaf_for_node(content)
	if not node:
		return Rect2()
	var rect := _get_visible_rect(node)
	while not rect.has_area() and node.parent:
		var split := node.parent
		var is_first := split.first == node
		rect = _get_visible_rect(split.second if is_first else split.first)
		if rect.has_area():
			var axis := Vector2.AXIS_X if split.is_horizontal() else Vector2.AXIS_Y
			var length := rect.size[axis] * (split.percent if is_first else 1.0 - split.percent)
			var smallest_length := content.get_combined_minimum_size()[axis]
			length = clampf(length, minf(smallest_length, rect.size[axis]), rect.size[axis])
			if is_first == (axis == Vector2.AXIS_X and is_layout_rtl()):
				rect.position[axis] += rect.size[axis] - length
			rect.size[axis] = length
			break
		node = split
	return rect if rect.has_area() else get_global_rect()


## Returns the area of the panels that belong to [param layout_node].
func _get_visible_rect(layout_node: DockableLayoutNode) -> Rect2:
	var rect := Rect2()
	for panel in _get_panels():
		var node: DockableLayoutNode = panel.leaf
		while node and node != layout_node:
			node = node.parent
		if node:
			rect = rect.merge(panel.get_full_rect()) if rect.has_area() else panel.get_full_rect()
	return rect


## Shows where the content of a window has been while its title bar is above that place.
func _on_window_dragged(mouse: Vector2i, window: FloatingWindow) -> void:
	var home_rect := _get_home_rect(window.window_content)
	if home_rect.has_point(_get_main_window_point(mouse)):
		_drag_n_drop_panel.enable(false)
		_drag_n_drop_panel.show_target(home_rect, false)
	else:
		_drag_n_drop_panel.disable()


func _on_window_dropped(mouse: Vector2i, is_canceled: bool, window: FloatingWindow) -> void:
	_drag_n_drop_panel.disable()
	var home_rect := _get_home_rect(window.window_content)
	if not is_canceled and home_rect.has_point(_get_main_window_point(mouse)):
		make_docked.call_deferred(window.window_content)


## Converts the position of the mouse given by a floating window.
func _get_main_window_point(mouse: Vector2i) -> Vector2:
	if not FloatingWindow.can_be_native():
		return mouse
	return _get_screen_transform().affine_inverse() * Vector2(mouse - get_window().position)


func _add_floating_options(tab_container: DockablePanel) -> void:
	var options := PopupMenu.new()
	options.add_item("Make Floating")
	options.id_pressed.connect(_toggle_floating.bind(tab_container))
	options.size.y = 0
	_windows_container.add_child(options)
	tab_container.set_popup(options)


func _toggle_floating(_id: int, tab_container: DockablePanel) -> void:
	make_floating(tab_container.get_tab_control(tab_container.current_tab))


## Moves a panel to its own window. If [param window_position] is not given,
## the window appears where the panel has been.
func make_floating(content: Control, window_position := Vector2i.MAX) -> void:
	if content is DockableReferenceControl:
		content = content.reference_to
	if is_instance_valid(content) and _is_managed_node(content):
		set_control_hidden(content, false)
		_convert_to_window(content, window_position)


## Moves the content of a floating window back to where it has been in the layout.
func make_docked(content: Control) -> void:
	var window := get_floating_window(content)
	if window:
		_convert_to_panel(window)
		_show_docked.call_deferred(content)


func _show_docked(content: Control) -> void:
	if _is_managed_node(content) and not is_control_hidden(content):
		_resort()
		set_control_as_current_tab(content)


## Returns the window of [param content], or [code]null[/code] if it is inside of the container.
func get_floating_window(content: Control) -> FloatingWindow:
	return content.get_parent() as FloatingWindow


func _get_floating_windows() -> Array[FloatingWindow]:
	var windows: Array[FloatingWindow] = []
	for child in _windows_container.get_children():
		if child is FloatingWindow and not child.is_queued_for_deletion():
			windows.append(child)
	return windows


## Converts a panel to floating window.
func _convert_to_window(content: Control, window_position := Vector2i.MAX) -> void:
	var rect := Rect2i(content.get_global_rect())
	if FloatingWindow.can_be_native():
		# The size and position are in pixels of the screen, instead of being scaled.
		rect = Rect2i(get_viewport().get_final_transform() * content.get_global_rect())
		rect.position += get_window().position
	if window_position != Vector2i.MAX:
		rect.position = window_position
	var window := FloatingWindow.new(content, layout.windows.get(content.name, {}), rect)
	window.data_changed.connect(_save_window_properties)
	window.close_requested.connect(make_docked.bind(content))
	window.dragged.connect(_on_window_dragged.bind(window))
	window.dropped.connect(_on_window_dropped.bind(window))
	_windows_container.add_child(window)
	window.visible = not is_control_hidden(content)
	floating_changed.emit()


## Converts a floating window into a panel.
func _convert_to_panel(window: FloatingWindow) -> void:
	var content := window.window_content
	window.remove_child(content)
	window.destroy()
	add_child(content)
	content.owner = window.content_owner
	floating_changed.emit()


func _save_window_properties(window_name: StringName, data: Dictionary) -> void:
	if layout.windows.get(window_name, {}) != data:
		layout.save_window_properties(window_name, data)


func set_control_as_current_tab(control: Control) -> void:
	var window := get_floating_window(control)
	if window:
		window.grab_focus()
		return
	assert(
		control.get_parent_control() == self,
		"Trying to focus a control not managed by this container"
	)
	if is_control_hidden(control):
		push_warning("Trying to focus a hidden control")
		return
	var leaf := _layout.get_leaf_for_node(control)
	if not leaf:
		return
	var position_in_leaf := leaf.find_child(control)
	if position_in_leaf < 0:
		return
	var panel: DockablePanel
	for i in _panel_container.get_child_count():
		var p := _panel_container.get_child(i) as DockablePanel
		if p.leaf == leaf:
			panel = p
			break
	if not panel:
		return
	# The hidden controls of the leaf do not have a tab.
	for i in panel.get_tab_count():
		if panel.get_tab_title(i) == control.name:
			panel.current_tab = i
			break


func set_layout(value: DockableLayout) -> void:
	if value == null:
		value = DockableLayout.new()
	if value == _layout:
		return
	if _layout:
		if _layout.changed.is_connected(queue_sort):
			_layout.changed.disconnect(queue_sort)
		if _layout.changed_dirty.is_connected(mark_layout_dirty):
			_layout.changed_dirty.disconnect(mark_layout_dirty)
	_layout = value
	_layout.changed.connect(queue_sort)
	_layout.changed_dirty.connect(mark_layout_dirty)
	for window in _get_floating_windows():
		window.prevent_data_erasure = true  # We don't want to delete data.
		_convert_to_panel(window)
	for window: String in _layout.windows.keys():
		var panel := find_child(window, false)
		if panel is Control:
			_convert_to_window(panel)
	_layout_dirty = true
	queue_sort()


func mark_layout_dirty():
	_layout_dirty = true


func set_use_hidden_tabs_for_min_size(value: bool) -> void:
	_use_hidden_tabs_for_min_size = value
	for i in _panel_container.get_child_count():
		var panel := _panel_container.get_child(i) as DockablePanel
		panel.use_hidden_tabs_for_min_size = value


func get_use_hidden_tabs_for_min_size() -> bool:
	return _use_hidden_tabs_for_min_size


func set_control_hidden(child: Control, is_hidden: bool) -> void:
	_layout.set_node_hidden(child, is_hidden)
	var window := get_floating_window(child)
	if window:
		window.visible = not is_hidden


func is_control_hidden(child: Control) -> bool:
	return _layout.is_node_hidden(child)


## Places [param control] below the column of panels that contains the first of
## [param main_names]. The other names are panels that can be beside it in the same column.
func set_bottom_control(control: Control, main_names: PackedStringArray) -> void:
	_bottom_area = BottomArea.new(control, main_names)
	add_child(control, false, Node.INTERNAL_MODE_BACK)
	queue_sort()


## Returns [code]true[/code] for the children that are not panels.
func _is_own_control(node: Node) -> bool:
	return (
		node in [_panel_container, _drag_n_drop_panel, _split_container, _title_container]
		or (_bottom_area != null and node == _bottom_area.control)
	)


func get_tabs() -> Array[Control]:
	var tabs: Array[Control] = []
	for i in get_child_count():
		var child := get_child(i)
		if _is_managed_node(child):
			tabs.append(child)
	return tabs


func get_tab_count() -> int:
	var count := 0
	for i in get_child_count():
		var child := get_child(i)
		if _is_managed_node(child):
			count += 1
	return count


func _can_handle_drag_data(data) -> bool:
	if data is Dictionary and data.get("type") in ["tab_container_tab", "tabc_element", "tab"]:
		var tabc := get_node_or_null(data.get("from_path"))
		return (
			tabc
			and tabc.has_method("get_tabs_rearrange_group")
			and tabc.get_tabs_rearrange_group() == rearrange_group
		)
	return false


func _is_managed_node(node: Node) -> bool:
	return (
		node.get_parent() == self
		and not _is_own_control(node)
		and node is Control
		and not node.top_level
	)


func _update_layout_with_children() -> void:
	var names := PackedStringArray()
	_children_names.clear()
	for i in range(1, get_child_count() - 1):
		var c := get_child(i)
		if _track_node(c):
			names.append(c.name)
	# The layout remembers the places of the panels that are in another window.
	for window in _get_floating_windows():
		names.append(window.window_content.name)
	_layout.update_nodes(names)
	_layout_dirty = false


func _track_node(node: Node) -> bool:
	if not _is_managed_node(node):
		return false
	_children_names[node] = node.name
	_children_names[node.name] = node
	if not node.renamed.is_connected(_on_child_renamed):
		node.renamed.connect(_on_child_renamed.bind(node))
	if not node.tree_exiting.is_connected(_untrack_node):
		node.tree_exiting.connect(_untrack_node.bind(node))
	return true


func _track_and_add_node(node: Node) -> void:
	var tracked_name = _children_names.get(node)
	if not _track_node(node):
		return
	if tracked_name and tracked_name != node.name:
		_layout.rename_node(tracked_name, node.name)
	_layout_dirty = true


func _untrack_node(node: Node) -> void:
	_children_names.erase(node)
	_children_names.erase(node.name)
	if node.renamed.is_connected(_on_child_renamed):
		node.renamed.disconnect(_on_child_renamed)
	if node.tree_exiting.is_connected(_untrack_node):
		node.tree_exiting.disconnect(_untrack_node)
	_layout_dirty = true


func _resort() -> void:
	assert(_panel_container, "FIXME: resorting without _panel_container")
	if _panel_container.get_index() != 0:
		move_child(_panel_container, 0)
	if _drag_n_drop_panel.get_index() < get_child_count() - 1:
		_drag_n_drop_panel.move_to_front()

	if _layout_dirty:
		_update_layout_with_children()

	var rect := Rect2(Vector2.ZERO, size)
	fit_child_in_rect(_panel_container, rect)
	fit_child_in_rect(_title_container, rect)
	fit_child_in_rect(_split_container, rect)

	_current_panel_index = 0
	_current_split_index = 0

	var children_list := []
	_has_titles = hide_single_tab and tabs_visible and _count_visible_leaves(_layout.root) > 1
	if _bottom_area:
		_bottom_area.update_column(_layout.root, _has_visible_panels)
	_calculate_panel_and_split_list(children_list, _layout.root)
	if _bottom_area and children_list.is_empty():
		children_list.append(_bottom_area)
	_fit_panel_and_split_list_to_rect(children_list, rect)

	_untrack_children_after(_panel_container, _current_panel_index)
	_untrack_children_after(_split_container, _current_split_index)


func _has_visible_panels(layout_node: DockableLayoutNode) -> bool:
	for node_name in layout_node.get_names():
		var node: Control = _children_names.get(node_name)
		if node and not is_control_hidden(node):
			return true
	return false


func _count_visible_leaves(layout_node: DockableLayoutNode) -> int:
	if layout_node is DockableLayoutSplit:
		return _count_visible_leaves(layout_node.first) + _count_visible_leaves(layout_node.second)
	return int(_has_visible_panels(layout_node))


## Adds the bottom area to the result of [method _calculate_node], if it belongs to the node.
func _calculate_panel_and_split_list(result: Array, layout_node: DockableLayoutNode):
	var control = _calculate_node(result, layout_node)
	if control and _bottom_area and layout_node == _bottom_area.column:
		_bottom_area.content_minimum_size = control.get_layout_minimum_size()
		result.append(_bottom_area)
		return _bottom_area
	return control


## Calculate DockablePanel and SplitHandle minimum sizes, skipping empty
## branches.
##
## Returns a DockablePanel checked non-empty leaves, a SplitHandle checked non-empty
## splits, `null` if the whole branch is empty and no space should be used.
##
## `result` will be filled with the non-empty nodes in this post-order tree
## traversal.
func _calculate_node(result: Array, layout_node: DockableLayoutNode):
	if layout_node is DockableLayoutPanel:
		var nodes: Array[Control] = []
		for n in layout_node.names:
			var node: Control = _children_names.get(n)
			if node:
				assert(node is Control, "FIXME: node is not a control %s" % node)
				assert(
					node.get_parent_control() == self,
					"FIXME: node is not child of container %s" % node
				)
				if is_control_hidden(node):
					node.visible = false
				else:
					nodes.append(node)
		if nodes.is_empty():
			return null
		else:
			var panel := _get_panel(_current_panel_index)
			_current_panel_index += 1
			panel.track_nodes(nodes, layout_node)
			panel.title.visible = _has_titles and nodes.size() == 1
			result.append(panel)
			return panel
	elif layout_node is DockableLayoutSplit:
		# by processing `second` before `first`, traversing `result` from back
		# to front yields a nice pre-order tree traversal
		var second_result = _calculate_panel_and_split_list(result, layout_node.second)
		var first_result = _calculate_panel_and_split_list(result, layout_node.first)
		if first_result and second_result:
			var split := _get_split(_current_split_index)
			_current_split_index += 1
			split.layout_split = layout_node
			split.first_minimum_size = first_result.get_layout_minimum_size()
			split.second_minimum_size = second_result.get_layout_minimum_size()
			result.append(split)
			return split
		elif first_result:
			return first_result
		else:  # NOTE: this returns null if `second_result` is null
			return second_result
	else:
		push_warning("FIXME: invalid Resource, should be branch or leaf, found %s" % layout_node)


## Traverse list from back to front fitting controls where they belong.
##
## Be sure to call this with the result from `_calculate_split_minimum_sizes`.
func _fit_panel_and_split_list_to_rect(panel_and_split_list: Array, rect: Rect2) -> void:
	var control = panel_and_split_list.pop_back()
	if control is DockablePanel:
		var title_rect := Rect2(rect.position, Vector2(rect.size.x, control.get_title_height()))
		control.title.position = title_rect.position
		control.title.size = title_rect.size
		control.title.queue_redraw()
		_panel_container.fit_child_in_rect(control, rect.grow_side(SIDE_TOP, -title_rect.size.y))
	elif control is SplitHandle:
		var split_rects = control.get_split_rects(rect)
		_split_container.fit_child_in_rect(control, control.get_grab_rect(split_rects["self"]))
		_fit_panel_and_split_list_to_rect(panel_and_split_list, split_rects["first"])
		_fit_panel_and_split_list_to_rect(panel_and_split_list, split_rects["second"])
	elif control is BottomArea:
		var bottom_rect: Rect2 = control.get_control_rect(rect)
		fit_child_in_rect(control.control, bottom_rect)
		rect.size.y -= bottom_rect.size.y
		_fit_panel_and_split_list_to_rect(panel_and_split_list, rect)


## Get the idx'th DockablePanel, reusing an instanced one if possible
func _get_panel(idx: int) -> DockablePanel:
	assert(_panel_container, "FIXME: creating panel without _panel_container")
	if idx < _panel_container.get_child_count():
		return _panel_container.get_child(idx)
	var panel := DockablePanel.new()
	panel.tab_alignment = _tab_align
	panel.show_tabs = _tabs_visible
	panel.hide_single_tab = _hide_single_tab
	panel.use_hidden_tabs_for_min_size = _use_hidden_tabs_for_min_size
	panel.set_tabs_rearrange_group(maxi(0, rearrange_group))
	_add_floating_options(panel)
	_title_container.add_child(panel.title)
	_panel_container.add_child(panel)
	panel.tab_layout_changed.connect(_on_panel_tab_layout_changed.bind(panel))
	return panel


## Get the idx'th SplitHandle, reusing an instanced one if possible
func _get_split(idx: int) -> SplitHandle:
	assert(_split_container, "FIXME: creating split without _split_container")
	if idx < _split_container.get_child_count():
		return _split_container.get_child(idx)
	var split := SplitHandle.new()
	_split_container.add_child(split)
	return split


## Helper for removing and freeing all remaining children from node
func _untrack_children_after(node: Control, idx: int) -> void:
	for i in range(idx, node.get_child_count()):
		var child := node.get_child(idx)
		node.remove_child(child)
		child.queue_free()


## Handler for `DockablePanel.tab_layout_changed`, update its DockableLayoutPanel
func _on_panel_tab_layout_changed(tab: int, panel: DockablePanel) -> void:
	_layout_dirty = true
	var control := panel.get_tab_control(tab)
	if control is DockableReferenceControl:
		control = control.reference_to
	if not _is_managed_node(control):
		control.get_parent().remove_child(control)
		add_child(control)
	_layout.move_node_to_leaf(control, panel.leaf, tab)
	queue_sort()


## Handler for `Node.renamed` signal, updates tracked name for node
func _on_child_renamed(child: Node) -> void:
	var old_name: String = _children_names.get(child)
	if old_name == str(child.name):
		return
	_children_names.erase(old_name)
	_children_names[child] = child.name
	_children_names[child.name] = child
	_layout.rename_node(old_name, child.name)
