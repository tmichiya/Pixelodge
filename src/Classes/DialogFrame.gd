class_name DialogFrame
extends WindowFrame
## The frame of dialogs that are not inside of the main window, which has the same title bar
## as the dialogs inside of it. The content of the dialog is moved below the title bar.

var title_bar := TitleBar.new()

## Some windows have nothing behind their title bar. They would be transparent there.
var _background := Panel.new()
var _is_updating := false
var _reserved_height := 0.0  ## The height by which the content has been moved.
var _closed_size := Vector2i.ZERO


## Shows the title in the middle, like the title bars that the engine draws in the main window.
class TitleBar:
	extends Control

	const PanelTitle := preload("res://addons/dockable_container/panel_title.gd")

	var text := ""
	var close_button: Button

	func _notification(what: int) -> void:
		if what == NOTIFICATION_THEME_CHANGED:
			custom_minimum_size.y = maxf(
				PanelTitle.get_tab_height(self, &"DialogTabBar"),
				close_button.get_combined_minimum_size().y
			)
		elif what == NOTIFICATION_RESIZED:
			close_button.size = Vector2(close_button.get_combined_minimum_size().x, size.y)
			close_button.position.x = size.x - close_button.size.x

	func _draw() -> void:
		var line := TextLine.new()
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		line.alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.add_string(
			text,
			get_theme_font(&"title_font", &"Window"),
			get_theme_font_size(&"title_font_size", &"Window")
		)
		var margin := close_button.size.x
		line.width = maxf(size.x - margin * 2, 1.0)
		var line_position := Vector2(margin, floorf((size.y - line.get_size().y) / 2))
		line.draw(get_canvas_item(), line_position, get_theme_color(&"title_color", &"Window"))


## Adds a frame to [param window] if the title bar of the system would be shown otherwise.
static func attach(window: Window) -> void:
	if window.borderless or window.is_embedded() or window is FloatingWindow:
		return
	if window is ViewWindow or window == window.get_tree().root:
		return
	window.add_child(DialogFrame.new(window), false, INTERNAL_MODE_BACK)


func _init(window: Window) -> void:
	super(window)
	_background.z_index = RenderingServer.CANVAS_ITEM_Z_MIN
	_background.mouse_filter = MOUSE_FILTER_IGNORE
	_background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_background)
	title_bar.mouse_filter = MOUSE_FILTER_STOP
	title_bar.gui_input.connect(handle_title_input)
	title_bar.close_button = create_button(&"close", "Close", request_close.bind(window))
	title_bar.add_child(title_bar.close_button)
	add_child(title_bar)
	window.title_changed.connect(_update_title)
	window.visibility_changed.connect(_on_window_visibility_changed)


func _ready() -> void:
	super()
	_update_background()
	_update_title()
	_reserve_space()


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and is_node_ready() and not _is_updating:
		_update_background()
		_reserve_space.call_deferred()
	elif what == NOTIFICATION_TRANSLATION_CHANGED:
		_update_title()


func update_layout() -> void:
	super()
	title_bar.size = Vector2(size.x - get_margin(), title_bar.get_combined_minimum_size().y)


func _update_background() -> void:
	var stylebox := get_theme_stylebox(&"panel", &"AcceptDialog")
	if _background.get_theme_stylebox(&"panel") != stylebox:
		_background.add_theme_stylebox_override(&"panel", stylebox)


func _update_title() -> void:
	title_bar.text = _window.atr(_window.title)
	title_bar.queue_redraw()


## Moves the content of the window below the title bar.
func _reserve_space() -> void:
	if _is_updating:
		return
	_is_updating = true
	var height := title_bar.get_combined_minimum_size().y
	if _window is AcceptDialog:
		_window.remove_theme_stylebox_override(&"panel")
		var stylebox := _window.get_theme_stylebox(&"panel", &"AcceptDialog").duplicate()
		stylebox.content_margin_top = stylebox.get_margin(SIDE_TOP) + height
		_window.add_theme_stylebox_override(&"panel", stylebox)
	else:
		for child in _window.get_children():
			if child is Control and not child.top_level and is_zero_approx(child.anchor_top):
				child.offset_top += height - _reserved_height
				if is_zero_approx(child.anchor_bottom):
					child.offset_bottom += height - _reserved_height
	_reserved_height = height
	update_layout()
	_window.child_controls_changed()
	_is_updating = false


## The sizes that dialogs are opened with are those of their content.
## If a dialog has kept its size since it was closed, the title bar is already included.
func _on_window_visibility_changed() -> void:
	if not _window.visible:
		_closed_size = _window.size
		return
	var scale_factor := _window.content_scale_factor
	var smallest_height := ceili(_window.get_contents_minimum_size().y * scale_factor)
	if _window.size != _closed_size and _window.size.y > smallest_height:
		var added_height := roundi(_reserved_height * scale_factor)
		_window.position.y -= roundi(added_height / 2.0)
		_window.size.y += added_height
	update_layout()
