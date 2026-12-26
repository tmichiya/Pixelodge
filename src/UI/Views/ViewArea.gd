class_name ViewArea
extends Control
## The area of the canvas, that can be split into several views of the open projects.
##
## The canvas, together with its rulers, is always shown in the active pane.
## Changing the active pane also changes the current project, frame, layer, palette and camera
## to those of the pane. This way, the rest of the application only has to know about one canvas.

enum MenuOptions { SPLIT_RIGHT, SPLIT_DOWN, NEXT, CLOSE }

var active_pane: CanvasPane
var popup_menu := PopupMenu.new()

@onready var live_view: Control = $LiveView


func _ready() -> void:
	clip_contents = true
	fill_menu(popup_menu)
	popup_menu.id_pressed.connect(run_command)
	add_child(popup_menu)
	active_pane = _create_pane()
	add_child(active_pane)
	move_child(active_pane, 0)
	active_pane.is_active = true
	resized.connect(_update_layout)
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


static func fill_menu(menu: PopupMenu) -> void:
	menu.add_item("Split view to the right", MenuOptions.SPLIT_RIGHT)
	menu.add_item("Split view downwards", MenuOptions.SPLIT_DOWN)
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


func get_panes() -> Array[CanvasPane]:
	var panes: Array[CanvasPane] = []
	var nodes: Array[Node] = [_get_root()]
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


func close_pane(pane: CanvasPane) -> void:
	var panes := get_panes()
	if panes.size() == 1:
		return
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
	active_pane.set_state(ViewState.from_current())
	active_pane.is_active = false
	active_pane = pane
	_update_layout()
	pane.state.apply()
	pane.is_active = true


func _create_pane() -> CanvasPane:
	var pane := CanvasPane.new()
	pane.activation_requested.connect(activate.bind(pane))
	pane.close_requested.connect(close_pane.bind(pane), CONNECT_DEFERRED)
	pane.menu_requested.connect(
		func(): popup_menu.popup_on_parent(Rect2(get_global_mouse_position(), Vector2.ONE))
	)
	return pane


func _get_root() -> Control:
	return get_child(0)


## Puts [param new_node] where [param node] is in the tree of panes.
func _replace_node(node: Control, new_node: Control) -> void:
	var parent := node.get_parent()
	var index := node.get_index()
	parent.remove_child(node)
	parent.add_child(new_node)
	parent.move_child(new_node, index)


func _update_titles() -> void:
	var panes := get_panes()
	for pane in panes:
		pane.show_title = panes.size() > 1


func _update_layout() -> void:
	var root := _get_root()
	root.position = Vector2.ZERO
	root.size = size
	_place_live_view()
	# The containers sort their children at the end of the frame.
	_place_live_view.call_deferred()


func _place_live_view() -> void:
	if not is_instance_valid(active_pane) or not active_pane.is_inside_tree():
		return
	var rect := active_pane.content.get_global_rect()
	live_view.position = rect.position - global_position
	live_view.size = rect.size
