class_name ViewHost
extends Control
## Fills a window, or a part of it, with the panes of a [ViewArea].
##
## The first child is either a pane, or a container that is split into several of them.
## The canvas is placed above it, if one of these panes is active.

signal command_requested(id: int)

## Sends the keys to the main window, which is where the keyboard shortcuts are handled.
var forwards_keys := false
var popup_menu := PopupMenu.new()


func _init() -> void:
	clip_contents = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_resize_root)
	child_order_changed.connect(_resize_root)
	ViewArea.fill_menu(popup_menu)
	popup_menu.id_pressed.connect(func(id: int): command_requested.emit(id))
	add_child(popup_menu, false, Node.INTERNAL_MODE_BACK)


func _unhandled_key_input(event: InputEvent) -> void:
	# An embedded window would receive the event again.
	if forwards_keys and not get_window().is_embedded():
		get_tree().root.push_input(event)
		get_viewport().set_input_as_handled()


func get_root() -> Control:
	return get_child(0)


func popup_commands() -> void:
	popup_menu.popup_on_parent(Rect2(get_global_mouse_position(), Vector2.ONE))


func _resize_root() -> void:
	if get_child_count() == 0:
		return
	get_root().position = Vector2.ZERO
	get_root().size = size
