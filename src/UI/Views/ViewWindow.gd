class_name ViewWindow
extends Window
## A window outside of the main one, that shows views of the open projects.

const TITLE := "Pixelodge"
const PanelTitle := preload("res://addons/dockable_container/panel_title.gd")

var host := ViewHost.new()
var frame: WindowFrame
var maximize_button: Button

var _header := HBoxContainer.new()
var _grip := Grip.new()


## The dots and the name at the top of the window, which move it.
class Grip:
	extends Control

	func _init() -> void:
		size_flags_horizontal = SIZE_EXPAND_FILL
		mouse_default_cursor_shape = CURSOR_MOVE
		tooltip_text = "Drag to move the panel. Right-click for more options."

	func _notification(what: int) -> void:
		if what == NOTIFICATION_THEME_CHANGED:
			custom_minimum_size = Vector2(PanelTitle.DOTS_LENGTH, PanelTitle.get_tab_height(self))
		elif what == NOTIFICATION_TRANSLATION_CHANGED:
			queue_redraw()

	func _draw() -> void:
		var center := Vector2(PanelTitle.DOTS_POSITION, floorf(size.y / 2))
		PanelTitle.draw_dots(self, center, false, get_theme_color(&"font_color", &"Label"))
		PanelTitle.draw_name(self, tr("Views"), get_theme_color(&"font_color", &"BoldLabel"))


func _init() -> void:
	title = TITLE
	visible = false  # The property below cannot be changed otherwise.
	# Even if the dialogs are embedded in the main window, this has to be able to leave it.
	force_native = true
	gui_embed_subwindows = true
	min_size = Vector2i(160, 120)
	var background := Panel.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	add_to_group(FloatingWindow.SCALED_WINDOWS_GROUP)
	host.forwards_keys = true
	add_child(host)
	frame = WindowFrame.new(self)
	_header.add_theme_constant_override(&"separation", 0)
	_grip.gui_input.connect(_on_grip_gui_input)
	_header.add_child(_grip)
	_header.add_child(
		WindowFrame.create_button(&"minimize", "Minimize", func(): mode = MODE_MINIMIZED)
	)
	maximize_button = WindowFrame.create_button(&"maximize", "Maximize", frame.toggle_maximized)
	_header.add_child(maximize_button)
	_header.add_child(
		WindowFrame.create_button(&"close", "Close", WindowFrame.request_close.bind(self))
	)
	add_child(_header)
	add_child(frame)
	size_changed.connect(_update_layout)
	_header.minimum_size_changed.connect(_update_layout)


func _ready() -> void:
	content_scale_factor = get_tree().root.content_scale_factor
	_update_layout()


func get_header_height() -> float:
	return _header.get_combined_minimum_size().y


func _update_layout() -> void:
	if not is_node_ready():
		return
	var margin := frame.get_margin()
	var area := Rect2(Vector2.ZERO, Vector2(size) / content_scale_factor)
	_header.position = Vector2.ZERO
	_header.size = Vector2(area.size.x - margin, get_header_height())
	area = area.grow_individual(-margin, -_header.size.y, -margin, -margin)
	host.position = area.position
	host.size = area.size


func _on_grip_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			host.popup_commands()
		return
	frame.handle_title_input(event)
