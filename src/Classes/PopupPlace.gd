class_name PopupPlace
extends Object
## Opens menus and small settings next to the control, or the point, that they belong to.
##
## A popup is either drawn inside of a window of the application, in the coordinates of that window
## before it is enlarged by the display scale, or it is a window of the operating system, in pixels
## of the screen. [method Window.popup_on_parent] ignores the display scale in the second case.
## [br][br]
## All rectangles are in the coordinates of the viewport of a control, like the ones of
## [method Control.get_global_rect] and [method Control.get_global_mouse_position].


## Opens [param popup] at the mouse.
static func open_at_mouse(popup: Window, control: Control) -> void:
	open(popup, control, Rect2(control.get_global_mouse_position(), Vector2.ONE))


## Opens [param popup] at [param rect], which belongs to the window of [param node].
static func open(popup: Window, node: Node, rect: Rect2) -> void:
	_use_window(popup, node.get_window())
	rect.position = get_popup_point(popup, node.get_window(), rect.position)
	popup.popup(Rect2i(rect.position.round(), rect.size * _get_popup_scale(popup, node)))


## Opens [param popup] directly below [param button], or above it if there is not enough space.
## The right sides are aligned if [param is_right_aligned] is [code]true[/code].
static func open_beside(popup: Window, button: Control, is_right_aligned := false) -> void:
	_use_window(popup, button.get_window())
	var popup_scale := _get_popup_scale(popup, button)
	var popup_size := popup.get_contents_minimum_size() * popup_scale
	var rect := button.get_global_rect()
	var start := get_popup_point(popup, button.get_window(), rect.position)
	var end := get_popup_point(popup, button.get_window(), rect.end)
	rect = Rect2(start, end - start)
	var area := _get_area(popup, button.get_window(), rect.get_center())
	popup.popup(Rect2i(get_rect_beside(rect, popup_size, area, is_right_aligned)))


## Returns the place of a popup with the size [param popup_size] beside [param rect]. It does not
## leave [param area], if that is not empty.
static func get_rect_beside(
	rect: Rect2, popup_size: Vector2, area: Rect2, is_right_aligned := false
) -> Rect2:
	var place := Rect2(Vector2(rect.position.x, rect.end.y), popup_size.ceil())
	if is_right_aligned:
		place.position.x = rect.end.x - place.size.x
	place.position = place.position.round()
	if not area.has_area():
		return place
	place.position.x = maxf(minf(place.position.x, area.end.x - place.size.x), area.position.x)
	var space_above := rect.position.y - area.position.y
	if place.end.y > area.end.y and space_above > area.end.y - rect.end.y:
		place.position.y = maxf(roundf(rect.position.y) - place.size.y, area.position.y)
	return place


## Converts a point of [param window] to the coordinates that [param popup] is placed in.
static func get_popup_point(popup: Window, window: Window, point: Vector2) -> Vector2:
	while window.is_embedded():
		point = Vector2(window.position) + window.get_final_transform() * point
		window = window.get_parent().get_window()
	if popup.is_embedded():
		return point
	return Vector2(window.position) + window.get_final_transform() * point


## Windows that are outside of the main window are often smaller than their menus, so those have to
## be able to leave them.
static func _use_window(popup: Window, window: Window) -> void:
	if not popup is Popup:
		return
	_set_native(popup, window.force_native)
	# Menus do this themselves.
	if not popup is PopupMenu:
		popup.content_scale_factor = _get_popup_scale(popup, window)


## Submenus and lists inside of [param node] would not be visible if they could not leave it too.
static func _set_native(node: Node, is_native: bool) -> void:
	# This can only be changed while the window is hidden.
	if node is Window and node.force_native != is_native and not node.visible:
		node.force_native = is_native
		node.gui_embed_subwindows = false
	for child in node.get_children(true):
		_set_native(child, is_native)


static func _get_popup_scale(popup: Window, node: Node) -> float:
	return 1.0 if popup.is_embedded() else node.get_window().content_scale_factor


## Returns the area for a popup: the window that it is drawn in, or the screen with the point.
static func _get_area(popup: Window, window: Window, point: Vector2) -> Rect2:
	if popup.is_embedded():
		while window.is_embedded():
			window = window.get_parent().get_window()
		return window.get_visible_rect()
	for i in DisplayServer.get_screen_count():
		if Rect2(DisplayServer.screen_get_position(i), DisplayServer.screen_get_size(i)).has_point(
			point
		):
			return DisplayServer.screen_get_usable_rect(i)
	return Rect2()
