class_name ViewArea
extends Control
## The area of the canvas, that can be split into several views of the open projects.
##
## The canvas, together with its rulers, is always shown in the active pane.
## Changing the active pane also changes the current project, frame, layer, palette and camera
## to those of the pane. This way, the rest of the application only has to know about one canvas.

enum MenuOptions { SPLIT_RIGHT, SPLIT_DOWN, NEXT, CLOSE, NEW_WINDOW }

var active_pane: CanvasPane
var host := ViewHost.new()  ## Contains the panes that are in the main window.
var windows: Array[ViewWindow] = []

@onready var live_view: Control = $LiveView


func _ready() -> void:
	clip_contents = true
	host.command_requested.connect(run_command)
	host.resized.connect(_update_layout)
	add_child(host)
	active_pane = _create_pane()
	host.add_child(active_pane)
	active_pane.is_active = true
	_update_layout()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"split_view_right"):
		run_command(MenuOptions.SPLIT_RIGHT)
	elif event.is_action_pressed(&"split_view_down"):
		run_command(MenuOptions.SPLIT_DOWN)
	elif event.is_action_pressed(&"next_view"):
		run_command(MenuOptions.NEXT)
	elif event.is_action_pressed(&"close_view"):
		run_command(MenuOptions.CLOSE)
	elif event.is_action_pressed(&"open_view_window"):
		run_command(MenuOptions.NEW_WINDOW)


static func fill_menu(menu: PopupMenu) -> void:
	menu.add_item("Split view to the right", MenuOptions.SPLIT_RIGHT)
	menu.add_item("Split view downwards", MenuOptions.SPLIT_DOWN)
	menu.add_item("Open view in a new window", MenuOptions.NEW_WINDOW)
	menu.add_item("Next view", MenuOptions.NEXT)
	menu.add_item("Close view", MenuOptions.CLOSE)


func run_command(id: int) -> void:
	match id:
		MenuOptions.SPLIT_RIGHT:
			split(false)
		MenuOptions.SPLIT_DOWN:
			split(true)
		MenuOptions.NEXT:
			var panes := get_panes()
			activate(panes[(panes.find(active_pane) + 1) % panes.size()])
		MenuOptions.CLOSE:
			close_pane(active_pane)
		MenuOptions.NEW_WINDOW:
			open_window()


## Returns the panes of all windows, starting with those of the main window.
func get_panes() -> Array[CanvasPane]:
	var panes := _get_panes_in(host)
	for window in windows:
		panes.append_array(_get_panes_in(window.host))
	return panes


func _get_panes_in(pane_host: ViewHost) -> Array[CanvasPane]:
	var panes: Array[CanvasPane] = []
	var nodes: Array[Node] = [pane_host.get_root()]
	while not nodes.is_empty():
		var node: Node = nodes.pop_front()
		if node is CanvasPane:
			panes.append(node)
		elif node is SplitContainer:
			# The internal nodes, such as the draggers, are not included.
			nodes = node.get_children() + nodes
	return panes


## Divides the active pane in two, and shows the same as before in both.
func split(is_vertical: bool) -> CanvasPane:
	var old_pane := active_pane
	var container := SplitContainer.new()
	container.vertical = is_vertical
	container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	container.dragged.connect(func(_offset: int): _update_layout())
	container.sort_children.connect(_update_layout)
	_replace_node(old_pane, container)
	container.add_child(old_pane)
	var new_pane := _create_pane()
	container.add_child(new_pane)
	new_pane.set_state(ViewState.from_current())
	_update_titles()
	_update_layout()
	return new_pane


## Shows the same as the active pane in a window of its own, that can be moved to another monitor.
func open_window() -> ViewWindow:
	var state := ViewState.from_current()
	var window := ViewWindow.new()
	window.host.command_requested.connect(run_command)
	window.host.resized.connect(_update_layout)
	window.close_requested.connect(close_window.bind(window))
	var pane := _create_pane()
	window.host.add_child(pane)
	windows.append(window)
	add_child(window)
	pane.set_state(state)
	_update_titles()
	var window_size := (size * 0.75).max(Vector2(480, 480))
	window_size.y += window.get_header_height()
	window_size *= window.content_scale_factor
	window.popup_centered(window_size)
	_update_layout()
	return window


## If the canvas is in [param window], it returns to the main window.
## The images stay open, since they still have their tabs there.
func close_window(window: ViewWindow) -> void:
	if window.host.is_ancestor_of(active_pane):
		activate(_get_panes_in(host)[0])
	windows.erase(window)
	window.queue_free()
	_update_titles()


func close_pane(pane: CanvasPane) -> void:
	for window in windows:
		if window.host.get_root() == pane:
			close_window(window)
			return
	if pane == host.get_root():
		return
	var panes := get_panes()
	if pane == active_pane:
		panes.erase(pane)
		activate(panes[0])
	var container := pane.get_parent()
	container.remove_child(pane)
	pane.queue_free()
	var sibling := container.get_child(0) as Control
	container.remove_child(sibling)
	_replace_node(container, sibling)
	container.queue_free()
	_update_titles()
	_update_layout()


## Moves the canvas to [param pane], and shows what the pane was showing.
func activate(pane: CanvasPane) -> void:
	if pane == active_pane:
		return
	Global.transform_content_confirmed.emit()
	# Otherwise, the keys pressed in another window would keep going to a text field of this one.
	get_tree().root.gui_release_focus()
	active_pane.set_state(ViewState.from_current())
	active_pane.is_active = false
	active_pane = pane
	_update_layout()
	pane.state.apply()
	pane.is_active = true


func _create_pane() -> CanvasPane:
	var pane := CanvasPane.new()
	pane.activation_requested.connect(activate.bind(pane))
	pane.content.item_rect_changed.connect(_update_layout)
	pane.close_requested.connect(close_pane.bind(pane), CONNECT_DEFERRED)
	pane.menu_requested.connect(func(): _get_host(pane).popup_commands())
	return pane


func _get_host(pane: CanvasPane) -> ViewHost:
	var node := pane.get_parent()
	while node is not ViewHost:
		node = node.get_parent()
	return node


## Puts [param new_node] where [param node] is in the tree of panes.
func _replace_node(node: Control, new_node: Control) -> void:
	var parent := node.get_parent()
	var index := node.get_index()
	parent.remove_child(node)
	parent.add_child(new_node)
	parent.move_child(new_node, index)


func _update_titles() -> void:
	for pane in get_panes():
		pane.show_title = get_panes().size() > 1


func _update_layout() -> void:
	_place_live_view()
	# The containers sort their children at the end of the frame.
	_place_live_view.call_deferred()


func _place_live_view() -> void:
	if not is_instance_valid(active_pane) or not active_pane.is_inside_tree():
		return
	var active_host := _get_host(active_pane)
	if live_view.get_parent() != active_host:
		live_view.reparent(active_host, false)
	var rect := active_pane.content.get_global_rect()
	live_view.position = rect.position - active_host.global_position
	live_view.size = rect.size
	# The camera needs the new size right now, not after the containers have sorted their children.
	for container: Container in [live_view, Global.main_viewport.get_parent()]:
		container.notification(Container.NOTIFICATION_SORT_CHILDREN)
