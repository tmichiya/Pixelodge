class_name PopupFrame
## Draws the frame of menus and popups with a [SharpFrame], so that its corners are not brighter
## than its sides.
##
## The frame is only updated for popups that are visible, or right before they appear.
##
## Popups only leave space for the shadow of a [StyleBoxFlat], which therefore still draws it.
## [Themes] attaches this to all popups on its own.

## The [SharpFrame] of the popup, or false (null would delete the metadata).
const META := &"popup_frame"
## Exists if the theme has changed since the last update.
const OUTDATED_META := &"popup_frame_outdated"

static var _is_updating := false


static func attach(popup: Popup) -> void:
	if popup.has_meta(META):
		return
	var panel := popup.get_child(0, true) as Control
	if not (panel is Panel or panel is PanelContainer):
		return
	popup.set_meta(META, false)
	panel.draw.connect(_draw.bind(popup, panel))
	popup.theme_changed.connect(_on_theme_changed.bind(popup))
	popup.about_to_popup.connect(_update_if_outdated.bind(popup))
	popup.visibility_changed.connect(_update_if_outdated.bind(popup))
	_on_theme_changed(popup)


static func _on_theme_changed(popup: Popup) -> void:
	if _is_updating:
		return
	if popup.visible:
		_update(popup)
		return
	popup.set_meta(OUTDATED_META, true)
	# Do not keep the frame of the previous theme.
	if popup.get_meta(META):
		_is_updating = true
		popup.remove_theme_stylebox_override(&"panel")
		popup.set_meta(META, false)
		_is_updating = false


static func _update_if_outdated(popup: Popup) -> void:
	if popup.has_meta(OUTDATED_META):
		_update(popup)


static func _update(popup: Popup) -> void:
	if _is_updating:
		return
	_is_updating = true
	popup.remove_meta(OUTDATED_META)
	if popup.get_meta(META):
		popup.remove_theme_stylebox_override(&"panel")
		popup.set_meta(META, false)
	var stylebox := popup.get_theme_stylebox(&"panel") as StyleBoxFlat
	if stylebox and stylebox.border_color.a > 0.0 and stylebox.get_border_width_min() > 0:
		if not popup.has_theme_stylebox_override(&"panel"):
			var frame := SharpFrame.new(
				stylebox.border_color,
				stylebox.corner_radius_top_left,
				Vector2i.ZERO,
				stylebox.bg_color
			)
			var shadow := stylebox.duplicate() as StyleBoxFlat
			shadow.bg_color = Color.TRANSPARENT
			shadow.border_color = Color.TRANSPARENT
			popup.set_meta(META, frame)
			popup.add_theme_stylebox_override(&"panel", shadow)
	_is_updating = false


static func _draw(popup: Popup, panel: Control) -> void:
	var frame: Variant = popup.get_meta(META)
	if frame is SharpFrame:
		panel.draw_style_box(frame, Rect2(Vector2.ZERO, panel.size))
