class_name CanvasPane
extends VBoxContainer
## One of the views that a [ViewArea] is split into.
##
## There is only one [Canvas], which gets placed over the pane that is active.
## The other panes show what they had when they were active last, and become active as soon as
## the canvas is clicked in them.

signal activation_requested
signal close_requested
signal menu_requested

## What this pane shows. Only up to date while it is not active.
var state: ViewState
var is_active := false:
	set(value):
		is_active = value
		renderer.visible = not is_active
		renderer.queue_refresh()
		_update_title()
var show_title := false:
	set(value):
		show_title = value
		title_bar.visible = show_title

var title_bar := HBoxContainer.new()
var title_button := Button.new()
var close_button := Button.new()
var content := Control.new()  ## The canvas is placed over this.
var view := Control.new()  ## The part of [member content] without the rulers.
var renderer := ViewRenderer.new()

var _is_forwarding := false


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override(&"separation", 0)
	title_button.flat = true
	title_button.clip_text = true
	title_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	title_button.focus_mode = Control.FOCUS_NONE
	title_button.button_mask = MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT
	title_button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	title_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_button.gui_input.connect(_on_title_gui_input)
	close_button.text = "×"
	close_button.tooltip_text = "Close view"
	KeyBadge.set_action(close_button, &"close_view")
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(func(): close_requested.emit())
	title_bar.add_child(title_button)
	title_bar.add_child(close_button)
	title_bar.visible = false
	add_child(title_bar)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.custom_minimum_size = Vector2(64, 64)
	add_child(content)
	view.clip_contents = true
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	content.add_child(view)
	view.add_child(renderer)
	view.gui_input.connect(_on_view_gui_input)
	view.draw.connect(func(): renderer.draw_checker(view))
	renderer.draw.connect(view.queue_redraw)
	content.resized.connect(_update_view_rect)


func _ready() -> void:
	Global.main_viewport.resized.connect(_update_view_rect)
	Global.project_switched.connect(_update_title)
	Global.cel_switched.connect(_update_title)
	_update_view_rect()
	_update_title()


func set_state(new_state: ViewState) -> void:
	state = new_state
	renderer.state = new_state
	renderer.queue_refresh()
	_update_title()


## The rulers are only visible in the active pane, but leave their space empty in the others,
## so that the image does not move when another pane becomes active.
func _update_view_rect() -> void:
	var ruler_size := Vector2(16, 16) if Global.show_rulers else Vector2.ZERO
	view.position = ruler_size
	view.size = content.size - ruler_size
	renderer.view_size = view.size
	renderer.queue_refresh()


func _update_title() -> void:
	var project := Global.current_project if is_active or state == null else state.project
	if not is_instance_valid(project) or project.frames.is_empty():
		return
	var title := project.name
	if project.file.assets.size() > 1:
		title += " / " + project.asset_name
	title_button.text = title
	title_button.modulate.a = 1.0 if is_active else 0.5


func _on_title_gui_input(event: InputEvent) -> void:
	if event is not InputEventMouseButton or not event.pressed:
		return
	activation_requested.emit()
	if event.button_index == MOUSE_BUTTON_RIGHT:
		menu_requested.emit()


func _on_view_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and not is_active:
		activation_requested.emit()
		_is_forwarding = is_active
		# The canvas has to know where the cursor is before the button is pressed.
		var motion := InputEventMouseMotion.new()
		motion.position = event.position
		motion.global_position = event.global_position
		Global.main_viewport.mouse_entered.emit()
		_forward(motion)
	if _is_forwarding:
		_forward(event)
		view.accept_event()
		if event is InputEventMouseButton and event.button_mask == 0:
			_is_forwarding = false


## Until the button is released, Godot keeps sending the events to the node that was clicked,
## which was this one, because the canvas was somewhere else.
func _forward(event: InputEvent) -> void:
	var xform := (
		Global.main_viewport.get_global_transform().affine_inverse() * view.get_global_transform()
	)
	Global.canvas.get_viewport().push_input(event.xformed_by(xform))
