@tool
class_name DockableContainer
extends Container

## Emitted when a panel has been moved to its own window, or back from it.
signal floating_changed
## Emitted when the user has locked or unlocked panels.
signal locks_changed
## Emitted when the user has hidden a panel, instead of [method set_control_hidden].
signal hidden_by_user(control: Control)
## Emitted before the menu of some panels is shown, so that items can be added to it.
signal menu_opening(menu: PopupMenu, contents: Array[Control])
## Emitted if an item that has been added by [signal menu_opening] is pressed.
signal menu_item_pressed(id: int)

enum MenuId { HIDE, MAKE_FLOATING, MAKE_DOCKED, WINDOW_LOCK = 100001, SIZE_LOCK = 100002 }

const SplitHandle := preload("split_handle.gd")
const DockablePanel := preload("dockable_panel.gd")
const DragNDropPanel := preload("drag_n_drop_panel.gd")
const BottomArea := preload("bottom_area.gd")
const DropTarget := preload("drop_target.gd")
const PanelTitle := preload("panel_title.gd")
const SizeLock := preload("size_lock.gd")
const OLD_TITLE_MARGIN := 6.0
const OLD_PANEL_MARGIN := 6.0
const EmptyArea := preload("empty_area.gd")
const Columns := preload("columns.gd")
const DRAG_TYPES: PackedStringArray = [
	"tab_container_tab", "tabc_element", "tab", PanelTitle.DRAG_TYPE
]

@export var tab_alignment := TabBar.ALIGNMENT_LEFT:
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
## even if [member tabs_visible] is [code]true[/code].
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

## The panels that cannot be hidden by the user. Other panels that are dropped on their center
## get their own window.
var main_names := PackedStringArray()
## The panels that are bars of buttons. They are always as small as possible.
var toolbar_names := PackedStringArray()

var _layout := DockableLayout.new()
var _panel_container := Container.new()
var _windows_container := Container.new()
var _split_container := Container.new()
var _drag_n_drop_panel := DragNDropPanel.new()
var _title_container := Control.new()
var _dragged_contents: Array[Control] = []
var _dragged_size := Vector2.ZERO
var _menu := PopupMenu.new()
var _menu_contents: Array[Control] = []
var _drag_position := Vector2.ZERO
var _is_drag_released := false
var _has_titles := false
var _has_low_titles := false
var _tab_align := TabBar.ALIGNMENT_LEFT
var _tabs_visible := true
var _use_hidden_tabs_for_min_size := false
var _hide_single_tab := false
var _current_panel_index := 0
var _current_split_index := 0
var _children_names := {}
var _layout_dirty := false
var _bottom_area: BottomArea
var _columns := Columns.new(self, _get_visible_names)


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
	add_child(_title_container, false, Node.INTERNAL_MODE_BACK)
	# The handles overlap the panels, because the space between the panels is too narrow.
	add_child(_split_container, false, Node.INTERNAL_MODE_BACK)
	_menu.id_pressed.connect(_on_menu_id_pressed)
	_windows_container.add_child(_menu)
	var empty_area := EmptyArea.new()
	empty_area.pressed.connect(_on_empty_area_pressed)
	_windows_container.add_child(empty_area)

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
			_dragged_contents = _get_dragged_contents(data)
			_dragged_size = _get_dragged_size()
			_drag_position = get_viewport().get_mouse_position()
			_is_drag_released = false
			_drag_n_drop_panel.enable(true)
			if data.type != PanelTitle.DRAG_TYPE:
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
	var contents := _dragged_contents
	if contents.is_empty():
		contents = [_get_foreign_tab(data)]
	_move_to_target(contents, _find_drop_target(_drag_position))
	_dragged_contents = []


func _move_to_target(contents: Array[Control], target: DropTarget) -> void:
	contents = contents.filter(is_instance_valid)
	if not target or contents.is_empty() or target.kind == DropTarget.Kind.HOME:
		return
	if target.kind == DropTarget.Kind.WINDOW:
		make_group_floating.call_deferred(contents, _get_dropped_window_position())
		return
	for content in contents:
		if get_floating_window(content):
			_convert_to_panel(content)
		elif not _is_managed_node(content):
			content.get_parent().remove_child(content)
			add_child(content)
	var first_content := contents[0]
	_columns.forget(contents)
	if target.kind in [DropTarget.Kind.SPLIT, DropTarget.Kind.COLUMN]:
		_layout.split_with_node(target.node, first_content, target.margin, target.percent)
	else:
		_layout.move_node_to_leaf(first_content, target.leaf, target.leaf.names.size())
	var leaf := _layout.get_leaf_for_node(first_content)
	for i in range(1, contents.size()):
		_layout.move_node_to_leaf(contents[i], leaf, leaf.names.size())
	if target.kind == DropTarget.Kind.COLUMN:
		_columns.commit(target.columns)
	for content in contents:
		if is_size_locked(content):
			_layout.size_locks[String(content.name)] = Vector2.ZERO  # It keeps its new size.
	_layout_dirty = true
	queue_sort()
	_show_docked.call_deferred(first_content)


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


## Returns the visible panel at a global position.
func get_panel_at(global_point: Vector2) -> DockablePanel:
	for panel in _get_panels():
		if panel.is_visible_in_tree() and panel.get_full_rect().has_point(global_point):
			return panel
	return null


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


## Returns what happens if the dragged panels are dropped at [param point],
## or [code]null[/code]. [param window] is the window that is being dragged, if there is one.
func _find_drop_target(point: Vector2, window: FloatingWindow = null) -> DropTarget:
	var contents := window.get_visible_contents() if window else _dragged_contents
	var panels := _get_panels()
	var home: DockablePanel
	var target_panel: DockablePanel
	for panel in panels:
		if panel.get_full_rect().has_point(point):
			target_panel = panel
		if not contents.is_empty() and contents[0] in panel.get_contents():
			home = panel
	var is_whole_home := home != null and contents.size() == home.get_tab_count()
	var header_rect := target_panel.get_header_rect() if target_panel else Rect2()
	if header_rect.has_point(point):
		if target_panel == home:
			return DropTarget.new(DropTarget.Kind.HOME, home.get_full_rect())
		if not target_panel.tabs_visible and DropTarget.find_edge(header_rect, point, 3) == 2:
			return _create_split_target(_layout.root, get_global_rect(), 2, contents)
		return DropTarget.new(DropTarget.Kind.TAB, header_rect, target_panel.leaf)
	var is_too_narrow := false
	if get_global_rect().has_point(point) and not (is_whole_home and panels.size() == 1):
		var outer_edge := DropTarget.find_edge(get_global_rect(), point, DropTarget.OUTER_EDGE_SIZE)
		if outer_edge >= 2:
			return _create_split_target(_layout.root, get_global_rect(), outer_edge, contents)
		var lengths := _get_dropped_lengths(contents, Vector2.AXIS_X)
		if window and lengths.x > 0:
			# Windows can be larger than small panels like the tools.
			lengths.x = window.size.x / window.content_scale_factor
			lengths.x = minf(lengths.x, _get_home_rect(window.window_content).size.x)
		elif home and lengths.x > 0:
			lengths.x = home.get_full_rect().size.x
		lengths.y += PanelOutline.MARGIN * 2
		var target := _columns.find_target(point, contents, lengths.x, lengths.y)
		if target and target.kind != DropTarget.Kind.WINDOW:
			return target
		is_too_narrow = target != null
	var home_rect := _get_home_rect(window.window_content) if window else Rect2()
	if home_rect.has_point(point):
		return DropTarget.new(DropTarget.Kind.HOME, home_rect)
	if target_panel and not is_too_narrow:
		var target := _find_target_in_panel(point, target_panel, contents, window != null)
		if target_panel == home and (is_whole_home or not target):
			return DropTarget.new(DropTarget.Kind.HOME, home.get_full_rect())
		if target:
			return target
	if window or contents.is_empty():
		return null
	var window_size := _dragged_size.max(_get_smallest_window_size(contents))
	return DropTarget.new(
		DropTarget.Kind.WINDOW, Rect2(point + FloatingWindow.get_drop_offset(), window_size)
	)


## Returns the target if panels are dropped on the content of [param panel].
func _find_target_in_panel(
	point: Vector2, panel: DockablePanel, contents: Array[Control], is_window: bool
) -> DropTarget:
	var is_main := _has_main_name(panel.get_contents())
	var rect := panel.get_full_rect()
	var max_edge := DropTarget.MAX_CANVAS_EDGE_SIZE if is_main else DropTarget.MAX_EDGE_SIZE
	var edge := DropTarget.find_edge(panel.get_child_rect(), point, max_edge)
	if edge >= 0:
		return _create_split_target(panel.leaf, rect, edge, contents)
	# A window can be moved in front of the panels without becoming one of their tabs.
	if is_main or is_window or panel.get_contents().any(func(c): return c in contents):
		return null
	return DropTarget.new(DropTarget.Kind.TAB, rect, panel.leaf)


func _create_split_target(
	node: DockableLayoutNode, area: Rect2, edge: int, contents: Array[Control]
) -> DropTarget:
	var axis := Vector2.AXIS_X if edge < 2 else Vector2.AXIS_Y
	var lengths := _get_dropped_lengths(contents, axis)
	return DropTarget.create_split(node, area, edge, lengths.x, lengths.y)


## Returns the length that panels should have where they are dropped, and the smallest one.
## The first one is zero for toolbars, which are always as small as possible.
func _get_dropped_lengths(contents: Array[Control], axis: int) -> Vector2:
	var smallest_length := 0.0
	var length := 0.0
	for content in contents:
		smallest_length = maxf(smallest_length, Columns.get_smallest_size(content)[axis])
		var content_length := content.size[axis]
		if get_floating_window(content) and _get_home_rect(content).has_area():
			# Windows can be larger than small panels like the tools.
			content_length = minf(content_length, _get_home_rect(content).size[axis])
		length = maxf(length, content_length)
	if _are_toolbars(contents):
		length = 0.0
	return Vector2(length, smallest_length)


func _has_main_name(contents: Array[Control]) -> bool:
	return contents.any(func(c: Control): return c.name in main_names)


func _are_toolbars(contents: Array[Control]) -> bool:
	return contents.all(func(c: Control): return c.name in toolbar_names)


## Returns how much higher the title and the margin of a panel were in older versions.
func _get_old_margin(panel_name: String) -> float:
	if panel_name in toolbar_names:
		return 0.0  # The title is beside them.
	var content := get_node_or_null(NodePath(panel_name))
	var is_padded := content and content.is_in_group(DockableReferenceControl.PADDED_GROUP)
	return OLD_TITLE_MARGIN + (OLD_PANEL_MARGIN if is_padded else 0.0)


## Returns the smallest size of new windows, which can be lower for the toolbars.
func _get_smallest_window_size(contents: Array[Control]) -> Vector2i:
	if _are_toolbars(contents):
		return FloatingWindow.SMALLEST_SIZE
	return FloatingWindow.SMALLEST_DEFAULT_SIZE


func _show_drop_target(target: DropTarget) -> void:
	if target:
		var is_window := target.kind == DropTarget.Kind.WINDOW
		var is_column := target.kind == DropTarget.Kind.COLUMN
		_drag_n_drop_panel.show_target(target.rect, is_window, is_column)
	else:
		_drag_n_drop_panel.show_target(Rect2(), false)


## Returns the panels that are being dragged, or an empty array if they are not from here.
func _get_dragged_contents(data) -> Array[Control]:
	if not _can_handle_drag_data(data):
		return []
	var panel := get_node(data.from_path)
	while is_instance_valid(panel) and panel is not TabContainer:
		panel = panel.get_parent()
	if not panel is DockablePanel:
		return []
	var contents: Array[Control] = (panel as DockablePanel).get_contents()
	if data.type == PanelTitle.DRAG_TYPE:
		return contents
	return [contents[data.tabc_element if data.has("tabc_element") else data.tab_index]]


func _get_dragged_size() -> Vector2:
	var dragged_size := Vector2.ZERO
	for content in _dragged_contents:
		dragged_size = dragged_size.max(content.size)
	return dragged_size.min(size * 0.5)


## Moves the dragged panels if they have been released where no control accepts them,
## such as outside of the main window. Nothing happens if the drag has been canceled.
func _finish_drag() -> void:
	if _is_drag_released and not get_viewport().gui_is_drag_successful():
		_move_to_target(_dragged_contents, _find_drop_target(_drag_position))
	_dragged_contents = []


## Returns the position of a new window whose title bar is at the mouse.
func _get_dropped_window_position() -> Vector2i:
	if not FloatingWindow.can_be_native():
		return Vector2i(_drag_position + FloatingWindow.get_drop_offset())
	var mouse := get_window().position + Vector2i(_get_screen_transform() * _drag_position)
	return mouse + Vector2i(FloatingWindow.get_drop_offset())


## Converts positions of the interface to pixels of the main window.
func _get_screen_transform() -> Transform2D:
	return get_viewport().get_final_transform()


## Returns the area where the content of a window appears if it is moved back.
func _get_home_rect(content: Control) -> Rect2:
	var node: DockableLayoutNode = _layout.get_leaf_for_node(content)
	if not node:
		return Rect2()
	var rect := _get_visible_rect(node)
	if not rect.has_area():
		rect = _columns.get_returning_rect(node, content)
	while not rect.has_area() and node.parent:
		var split := node.parent
		var is_first := split.first == node
		rect = _get_visible_rect(split.second if is_first else split.first)
		if rect.has_area():
			var axis := Vector2.AXIS_X if split.is_horizontal() else Vector2.AXIS_Y
			var length := rect.size[axis] * (split.percent if is_first else 1.0 - split.percent)
			var smallest_length := Columns.get_smallest_size(content)[axis]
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


## Shows where the panels of a window would be placed if it was dropped.
func _on_window_dragged(mouse: Vector2i, window: FloatingWindow) -> void:
	var target := _find_drop_target(_get_main_window_point(mouse), window)
	if target:
		_drag_n_drop_panel.enable(false)
		_drag_n_drop_panel.show_target(target.rect, false, target.kind == DropTarget.Kind.COLUMN)
	else:
		_drag_n_drop_panel.disable()


func _on_window_dropped(mouse: Vector2i, is_canceled: bool, window: FloatingWindow) -> void:
	_drag_n_drop_panel.disable()
	if is_canceled:
		return
	var target := _find_drop_target(_get_main_window_point(mouse), window)
	if not target:
		return
	if target.kind == DropTarget.Kind.HOME:
		for content in window.get_visible_contents():
			make_docked.call_deferred(content)
	else:
		_move_to_target.call_deferred(window.get_visible_contents(), target)


## Converts the position of the mouse given by a floating window.
func _get_main_window_point(mouse: Vector2i) -> Vector2:
	if not FloatingWindow.can_be_native():
		return mouse
	return _get_screen_transform().affine_inverse() * Vector2(mouse - get_window().position)


func _add_menus(panel: DockablePanel) -> void:
	# This menu belongs to the button beside the tabs.
	var options := PopupMenu.new()
	options.about_to_popup.connect(func(): _fill_menu(options, _get_current_content(panel)))
	options.id_pressed.connect(_on_menu_id_pressed)
	_windows_container.add_child(options)
	panel.set_popup(options)
	for grip: PanelTitle in [panel.title, panel.tabs_grip]:
		grip.menu_requested.connect(
			func(at_position: Vector2): open_menu(panel.get_contents(), at_position)
		)
	panel.title.menu_button_pressed.connect(
		func(at_position: Vector2): open_menu(panel.get_contents(), at_position, null, true)
	)
	panel.get_tab_bar().tab_rmb_clicked.connect(
		func(tab: int):
			var contents: Array[Control] = [panel.get_contents()[tab]]
			open_menu(contents, get_viewport().get_mouse_position())
	)


## Opens the menu if the right button has been pressed where a panel has nothing else.
func _on_empty_area_pressed(control: Control, at_position: Vector2) -> void:
	for panel in _get_panels():
		if not panel.is_visible_in_tree() or not panel.get_full_rect().has_point(at_position):
			continue
		var content := _get_current_content(panel)
		var is_in_content := content[0] == control or content[0].is_ancestor_of(control)
		if not is_in_content and control != panel and not panel.is_ancestor_of(control):
			return
		# The panels that show the image use the right button to draw.
		if _has_main_name(content) and not panel.get_header_rect().has_point(at_position):
			return
		if EmptyArea.is_empty(control, content[0] if is_in_content else panel, at_position):
			get_viewport().set_input_as_handled()
			open_menu(content, at_position)
		return


func _get_current_content(panel: DockablePanel) -> Array[Control]:
	return [panel.get_contents()[panel.current_tab]]


## Shows the options of [param contents] at a position of the viewport of [param from_window].
## The position is the right side of the menu if [param is_right_aligned] is [code]true[/code].
func open_menu(
	contents: Array[Control],
	at_position: Vector2,
	from_window: Window = null,
	is_right_aligned := false
) -> void:
	_fill_menu(_menu, contents)
	if not from_window:
		from_window = get_window()
	var menu_position := Vector2i(from_window.get_final_transform() * at_position)
	if not _menu.is_embedded():
		menu_position += from_window.position
	elif from_window != get_window():
		menu_position += from_window.position
	if is_right_aligned:
		menu_position.x -= ceili(_menu.get_contents_minimum_size().x * _menu.content_scale_factor)
	_menu.popup(Rect2i(menu_position, Vector2i.ONE))


func _fill_menu(menu: PopupMenu, contents: Array[Control]) -> void:
	_menu_contents = contents
	menu.clear()
	menu.size = Vector2i.ZERO
	menu.add_item("Hide", MenuId.HIDE)
	menu.set_item_disabled(0, _has_main_name(contents))
	if get_floating_window(contents[0]):
		menu.add_item("Move back to the main window", MenuId.MAKE_DOCKED)
	else:
		menu.add_item("Make Floating", MenuId.MAKE_FLOATING)
	menu.set_item_disabled(-1, contents.any(is_window_locked))
	menu.add_separator()
	menu.add_check_item("Window lock", MenuId.WINDOW_LOCK)
	menu.set_item_checked(-1, contents.any(is_window_locked))
	menu.add_check_item("Size lock", MenuId.SIZE_LOCK)
	menu.set_item_checked(-1, contents.any(is_size_locked))
	menu.set_item_disabled(-1, not contents.any(can_lock_size))
	menu_opening.emit(menu, contents)


func _on_menu_id_pressed(id: int) -> void:
	var contents := _menu_contents.filter(is_instance_valid)
	match id:
		MenuId.HIDE:
			for content: Control in contents:
				hide_by_user(content)
		MenuId.MAKE_FLOATING:
			make_group_floating(contents)
		MenuId.MAKE_DOCKED:
			for content: Control in contents:
				make_docked(content)
		MenuId.WINDOW_LOCK:
			set_window_locked(contents, not contents.any(is_window_locked))
		MenuId.SIZE_LOCK:
			set_size_locked(contents, not contents.any(is_size_locked))
		_:
			menu_item_pressed.emit(id)


func hide_by_user(content: Control) -> void:
	if content.name not in main_names:
		set_control_hidden(content, true)
		hidden_by_user.emit(content)


func _on_window_close_requested(window: FloatingWindow) -> void:
	for content in window.get_visible_contents():
		if content.name in main_names:
			if not is_window_locked(content):
				make_docked(content)
		else:
			hide_by_user(content)


## Shows a hidden panel where it has been before, which is either inside of this container
## or in its own window.
func show_in_place(content: Control) -> void:
	set_control_hidden(content, false)
	var window := get_floating_window(content)
	if window:
		window.show_content(content)
	else:
		_show_docked(content)


## Shows a hidden panel in its own window.
func show_in_window(content: Control) -> void:
	var window := get_floating_window(content)
	if window:
		set_control_hidden(content, false)
		window.grab_focus()
		return
	if is_window_locked(content):
		show_in_place(content)
		return
	set_control_hidden(content, false)
	var window_size := content.get_combined_minimum_size().max(content.size)
	window_size = window_size.min(size * 0.5).max(_get_smallest_window_size([content]))
	content.size = window_size
	content.global_position = get_global_rect().get_center() - window_size / 2
	make_floating(content)


## Moves a panel to its own window. If [param window_position] is not given,
## the window appears where the panel has been.
func make_floating(content: Control, window_position := Vector2i.MAX) -> void:
	if content is DockableReferenceControl:
		content = content.reference_to
	make_group_floating([content], window_position)


## Moves panels to one window, where they have tabs.
func make_group_floating(contents: Array[Control], window_position := Vector2i.MAX) -> void:
	contents = contents.filter(
		func(c: Control): return is_instance_valid(c) and _is_managed_node(c)
	)
	if contents.is_empty():
		return
	for content in contents:
		set_control_hidden(content, false)
	_convert_to_window(contents, window_position)


## Moves a panel of a floating window back to where it has been in the layout.
func make_docked(content: Control) -> void:
	if get_floating_window(content):
		_convert_to_panel(content)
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


## Converts panels to a floating window.
func _convert_to_window(contents: Array[Control], window_position := Vector2i.MAX) -> void:
	var shown_content := contents[0]
	for content in contents:
		if content.is_visible_in_tree():
			shown_content = content
	var area := shown_content.get_global_rect()
	area.size = area.size.min(size.max(FloatingWindow.SMALLEST_DEFAULT_SIZE))
	var rect := Rect2i(area)
	if FloatingWindow.can_be_native():
		# The size and position are in pixels of the screen, instead of being scaled.
		rect = Rect2i(get_viewport().get_final_transform() * area)
		rect.position += get_window().position
	if window_position != Vector2i.MAX:
		rect.position = window_position
	var data: Dictionary = layout.windows.get(contents[0].name, {})
	var window := FloatingWindow.new(contents, data, rect)
	window.smallest_default_size = _get_smallest_window_size(contents)
	window.has_title = not _are_toolbars(contents)
	window.data_changed.connect(_save_window_properties)
	window.close_requested.connect(_on_window_close_requested.bind(window))
	window.dragged.connect(_on_window_dragged.bind(window))
	window.dropped.connect(_on_window_dropped.bind(window))
	window.menu_requested.connect(open_menu.bind(window))
	window.menu_button_pressed.connect(open_menu.bind(window, true))
	window.main_names = main_names
	_windows_container.add_child(window)
	for content in contents:
		if is_control_hidden(content):
			window.set_content_hidden(content, true)
	if shown_content in window.get_visible_contents():
		window.show_content(shown_content)
	floating_changed.emit()


## Moves a panel of a floating window into the container.
func _convert_to_panel(content: Control) -> void:
	var window := get_floating_window(content)
	var content_owner := window.get_content_owner(content)
	window.take_content(content)
	add_child(content)
	content.owner = content_owner
	floating_changed.emit()


func _save_window_properties(window_name: StringName, data: Dictionary) -> void:
	if layout.windows.get(window_name, {}) != data:
		layout.save_window_properties(window_name, data)


func set_control_as_current_tab(control: Control) -> void:
	var window := get_floating_window(control)
	if window:
		window.show_content(control)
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
	restore_windows()


## Creates the windows that belong to the layout, and removes the others.
func restore_windows() -> void:
	for window in _get_floating_windows():
		window.prevent_data_erasure = true  # We don't want to delete data.
		for content in window.contents.duplicate():
			_convert_to_panel(content)
	for window_name: String in _layout.windows.keys():
		var tab_names: PackedStringArray = _layout.windows[window_name].get("tabs", [window_name])
		var contents: Array[Control] = []
		for tab_name in tab_names:
			var panel := get_node_or_null(NodePath(tab_name))
			if panel is Control:
				contents.append(panel)
		if not contents.is_empty():
			_convert_to_window(contents)
	_columns.reset()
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
		window.set_content_hidden(child, is_hidden)


func is_control_hidden(child: Control) -> bool:
	return _layout.is_node_hidden(child)


## Places [param control] below the column of panels that contains the first of
## [param main_names]. The other names are panels that can be beside it in the same column.
func set_bottom_control(control: Control, main_names: PackedStringArray) -> void:
	_bottom_area = BottomArea.new(control, main_names)
	if control is PanelContainer:
		PanelOutline.attach(control, &"FileTabsPanel")
	add_child(control, false, Node.INTERNAL_MODE_BACK)
	queue_sort()


## Returns [code]true[/code] for the children that are not panels.
func _is_own_control(node: Node) -> bool:
	return (
		node in [_panel_container, _drag_n_drop_panel, _split_container, _title_container]
		or (_bottom_area != null and node == _bottom_area.control)
	)


func is_window_locked(content: Control) -> bool:
	return _layout.window_locks.has(String(content.name))


## Panels that are locked cannot be moved by the user.
func set_window_locked(contents: Array, is_locked: bool) -> void:
	for content: Control in contents:
		if is_locked:
			_layout.window_locks[String(content.name)] = true
		else:
			_layout.window_locks.erase(String(content.name))
	_layout.emit_changed()
	locks_changed.emit()


## The main panels use the space that is left by the others.
func can_lock_size(content: Control) -> bool:
	return get_siblings(content).all(func(c: Control): return c.name not in main_names)


## Returns [code]true[/code] if the size of the panel, or of another one of its tabs, is locked.
func is_size_locked(content: Control) -> bool:
	return get_siblings(content).any(
		func(c: Control): return _layout.size_locks.has(String(c.name))
	)


## All tabs of a panel are locked together, because they have the same size.
## Panels that are already locked keep their size, even if they fill more space at the moment.
func set_size_locked(contents: Array, is_locked: bool) -> void:
	var sizes := {}
	for content: Control in contents:
		if not can_lock_size(content):
			continue
		var panel := _get_panel_of(content)
		var siblings := get_siblings(content)
		var new_size := _get_locked_size(siblings)
		if new_size == Vector2.ZERO and panel:
			new_size = panel.get_full_rect().size
		for sibling in siblings:
			sizes[String(sibling.name)] = new_size
	if not is_locked:
		for split: SplitHandle in _split_container.get_children():
			if split.is_locked():
				split.keep_position()
	for content_name: String in sizes:
		if not is_locked:
			_layout.size_locks.erase(content_name)
		elif not _layout.size_locks.has(content_name) or sizes[content_name] != Vector2.ZERO:
			_layout.size_locks[content_name] = sizes[content_name]
	_layout.emit_changed()
	locks_changed.emit()


## Returns the panels that are tabs at the same place, including [param content] itself.
func get_siblings(content: Control) -> Array[Control]:
	var window := get_floating_window(content)
	if window and not is_control_hidden(content):
		return window.get_visible_contents()
	var panel := _get_panel_of(content)
	return panel.get_contents() if panel else ([content] as Array[Control])


func _get_panel_of(content: Control) -> DockablePanel:
	for panel in _get_panels():
		if content in panel.get_contents():
			return panel
	return null


## Returns the size that the tabs of a panel keep, or zero if there is none yet.
func _get_locked_size(contents: Array[Control]) -> Vector2:
	var locked_size := Vector2.ZERO
	for content in contents:
		locked_size = locked_size.max(_layout.size_locks.get(String(content.name), Vector2.ZERO))
	return locked_size


## Returns the part of the size of a panel that is locked.
func _create_size_lock(panel: DockablePanel, nodes: Array[Control], is_row: bool) -> SizeLock:
	var lock := SizeLock.new()
	lock.has_main_panel = _has_main_name(nodes)
	lock.minimum_size = panel.get_layout_minimum_size()
	if lock.has_main_panel:
		return lock
	var locked_size := _get_locked_size(nodes)
	var is_toolbar := _are_toolbars(nodes)
	lock.is_toolbar[Vector2.AXIS_Y if is_row else Vector2.AXIS_X] = is_toolbar
	if locked_size == Vector2.ZERO:
		if is_toolbar:
			lock.set_bar(Vector2.AXIS_Y if is_row else Vector2.AXIS_X)
		return lock
	# Toolbars are always as long as the space that they are in.
	if not is_toolbar or not is_row:
		lock.lock(Vector2.AXIS_X, locked_size.x)
	if not is_toolbar or is_row:
		lock.lock(Vector2.AXIS_Y, locked_size.y)
	return lock


## Updates everything that depends on the locks, after the panels have got their place.
func _apply_locks() -> void:
	var has_new_size := false
	for panel in _get_panels():
		panel.update_window_locks(_layout.window_locks)
		for content in panel.get_contents():
			var content_name := String(content.name)
			if _layout.size_locks.get(content_name, Vector2.ONE) == Vector2.ZERO:
				_layout.size_locks[content_name] = panel.get_full_rect().size
				has_new_size = true
	for window in _get_floating_windows():
		var contents := window.get_visible_contents()
		window.update_locks(contents.any(is_window_locked), contents.any(is_size_locked))
	if has_new_size:
		_layout.emit_changed.call_deferred()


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
	if data is Dictionary and data.get("type") in DRAG_TYPES:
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
		for content in window.contents:
			names.append(content.name)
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
	_layout.remove_old_margins(_get_old_margin)

	var rect := Rect2(Vector2.ZERO, size)
	fit_child_in_rect(_panel_container, rect)
	fit_child_in_rect(_title_container, rect)
	fit_child_in_rect(_split_container, rect)

	var children_list := []
	_has_titles = tabs_visible and _count_visible_leaves(_layout.root) > 1
	if _bottom_area:
		_bottom_area.update_column(_layout.root, _has_visible_panels)
	_has_low_titles = false
	var control = _calculate_all(children_list)
	if control and control.get_layout_minimum_size().y > size.y:
		# The panels would cover each other, so the titles only get the space that they need.
		_has_low_titles = true
		children_list.clear()
		_calculate_all(children_list)
	if _bottom_area and children_list.is_empty():
		children_list.append(_bottom_area)
	_columns.clear_rects()
	_fit_panel_and_split_list_to_rect(children_list.duplicate(), rect)
	for level in Columns.MAX_ROWS:
		if _columns.keep_widths(level):
			_columns.clear_rects()
			_fit_panel_and_split_list_to_rect(children_list.duplicate(), rect)
	_columns.remember()

	_untrack_children_after(_panel_container, _current_panel_index)
	_untrack_children_after(_split_container, _current_split_index)
	_apply_locks()


func _calculate_all(result: Array):
	_current_panel_index = 0
	_current_split_index = 0
	return _calculate_panel_and_split_list(result, _layout.root)


func _has_visible_panels(layout_node: DockableLayoutNode) -> bool:
	return not _get_visible_names(layout_node).is_empty()


func _get_visible_names(layout_node: DockableLayoutNode) -> PackedStringArray:
	var names := PackedStringArray()
	for node_name in layout_node.get_names():
		var node: Control = _children_names.get(node_name)
		if node and not is_control_hidden(node):
			names.append(node_name)
	return names


## Returns [code]true[/code] if the panels of a leaf are above or below other panels.
func _is_row(leaf: DockableLayoutPanel) -> bool:
	return leaf.parent == null or leaf.parent.is_vertical()


func _count_visible_leaves(layout_node: DockableLayoutNode) -> int:
	if layout_node is DockableLayoutSplit:
		return _count_visible_leaves(layout_node.first) + _count_visible_leaves(layout_node.second)
	return int(_has_visible_panels(layout_node))


## Adds the bottom area to the result of [method _calculate_node], if it belongs to the node.
func _calculate_panel_and_split_list(result: Array, layout_node: DockableLayoutNode):
	var control = _calculate_node(result, layout_node)
	if control and _bottom_area and layout_node == _bottom_area.column:
		_bottom_area.content_minimum_size = control.get_layout_minimum_size()
		_bottom_area.update_lock(control.size_lock)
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
			var is_toolbar := _are_toolbars(nodes)
			panel.hide_single_tab = _hide_single_tab or is_toolbar
			panel.title.visible = _has_titles and nodes.size() == 1
			panel.title.is_low = _has_low_titles
			panel.title.side = SIDE_LEFT if _is_row(layout_node) and is_toolbar else SIDE_TOP
			panel.tabs_grip.visible = nodes.size() > 1 or not panel.hide_single_tab
			panel.update_type()
			panel.title.update_menu_button()
			panel.size_lock = _create_size_lock(panel, nodes, _is_row(layout_node))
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
			split.first_lock = first_result.size_lock
			split.second_lock = second_result.size_lock
			split.update_lock()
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
	if control:
		_columns.add_rect(control, rect)
	if control is DockablePanel:
		var title: PanelTitle = control.title
		var is_compact := not title.has_space_for_text(rect.size.x)
		if title.is_compact != is_compact:
			title.is_compact = is_compact
			queue_sort.call_deferred()
		var thickness: float = control.get_title_thickness()
		title.position = rect.position
		title.size = (
			Vector2(thickness, rect.size.y)
			if title.side == SIDE_LEFT
			else Vector2(rect.size.x, thickness)
		)
		title.panel_width = rect.size.x
		title.queue_redraw()
		rect = rect.grow_side(title.side, -thickness)
		rect = rect.grow_side(SIDE_RIGHT, -control.get_end_thickness())
		_panel_container.fit_child_in_rect(control, rect)
		control.queue_redraw()
	elif control is SplitHandle:
		var split_rects = control.get_split_rects(rect)
		_split_container.fit_child_in_rect(control, control.get_grab_rect(split_rects["self"]))
		_fit_panel_and_split_list_to_rect(panel_and_split_list, split_rects["first"])
		_fit_panel_and_split_list_to_rect(panel_and_split_list, split_rects["second"])
	elif control is BottomArea:
		fit_child_in_rect(control.control, control.get_control_rect(rect))
		_fit_panel_and_split_list_to_rect(panel_and_split_list, control.get_content_rect(rect))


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
	_add_menus(panel)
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
	split.columns = _columns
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
	_columns.forget([control])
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
