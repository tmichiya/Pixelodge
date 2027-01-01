class_name GlobalToolOptions
extends Control
## The options that are shared by the drawing tools. Their buttons are shown by [MainToolbar],
## and the ones that are not in it are the children of this hidden node.

var mouse_controls_popup := MouseControlsPopup.new()

var _last_edit_unit := 1  ## The unit that the button turns on.

@onready var mouse_controls: Button = $MouseControls
@onready var horizontal_mirror: Button = $Horizontal
@onready var vertical_mirror: Button = $Vertical
@onready var diagonal_xy_mirror: Button = $DiagonalXY
@onready var diagonal_x_minus_y_mirror: Button = $DiagonalXMinusY
@onready var mirror_options: MenuButton = $MirrorOptions
@onready var draw_from_center: Button = $DrawFromCenter
@onready var straight_line_mode: Button = $StraightLineMode
@onready var pixel_perfect: Button = $PixelPerfect
@onready var alpha_lock: Button = $AlphaLock
@onready var hidden_area_lock: Button = $HiddenAreaLock
@onready var edit_unit: Button = $EditUnit
@onready var edit_unit_options: MenuButton = $EditUnitOptions
@onready var dynamics: Button = $Dynamics
@onready var dynamics_panel: PopupPanel = $Dynamics/DynamicsPanel
## The buttons by the names of the items of the toolbar, which are also their input actions.
@onready var buttons: Dictionary[String, Button] = {
	"mouse_controls": mouse_controls,
	"horizontal_mirror": horizontal_mirror,
	"vertical_mirror": vertical_mirror,
	"diagonal_xy_mirror": diagonal_xy_mirror,
	"diagonal_x_minus_y_mirror": diagonal_x_minus_y_mirror,
	"mirror_options": mirror_options,
	"draw_from_center": draw_from_center,
	"straight_line_mode": straight_line_mode,
	"pixel_perfect": pixel_perfect,
	"alpha_lock": alpha_lock,
	"hidden_area_lock": hidden_area_lock,
	"edit_unit": edit_unit,
	"edit_unit_options": edit_unit_options,
	"dynamics": dynamics,
}


func _ready() -> void:
	Tools.options_reset.connect(reset_options)
	add_child(mouse_controls_popup)
	mouse_controls.pressed.connect(open_mouse_controls)
	KeyBadge.set_action(mouse_controls, &"mouse_controls")
	mirror_options.get_popup().id_pressed.connect(_on_mirror_options_id_pressed)
	horizontal_mirror.button_pressed = Tools.horizontal_mirror
	vertical_mirror.button_pressed = Tools.vertical_mirror
	diagonal_xy_mirror.button_pressed = Tools.diagonal_xy_mirror
	diagonal_x_minus_y_mirror.button_pressed = Tools.diagonal_x_minus_y_mirror
	draw_from_center.button_pressed = Tools.draw_from_center
	straight_line_mode.button_pressed = Tools.straight_line_mode
	pixel_perfect.button_pressed = Tools.pixel_perfect
	alpha_lock.button_pressed = Tools.alpha_locked
	hidden_area_lock.button_pressed = Tools.hidden_area_lock.enabled
	edit_unit_options.get_popup().id_pressed.connect(_on_edit_unit_options_id_pressed)
	Tools.edit_unit.changed.connect(_update_edit_unit)
	_update_edit_unit()


func reset_options() -> void:
	horizontal_mirror.button_pressed = false
	vertical_mirror.button_pressed = false
	draw_from_center.button_pressed = false
	straight_line_mode.button_pressed = false
	pixel_perfect.button_pressed = false
	alpha_lock.button_pressed = false
	hidden_area_lock.button_pressed = false
	Tools.edit_unit.active = 0


## The shortcuts of buttons only work while they are visible, but the ones that have been removed
## from the toolbar, or that are in a hidden one, should still be usable with the keyboard.
func _shortcut_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	for button: Button in buttons.values():
		if button.shortcut == null or not button.shortcut.matches_event(event):
			continue
		if button.is_visible_in_tree() and button.get_window() == get_window():
			continue
		button.button_pressed = not button.button_pressed
		button.pressed.emit()
		get_viewport().set_input_as_handled()
		return


## Returns the name of an option in the list of the items of the toolbar.
func get_item_text(item: String) -> String:
	return tr(buttons[item].tooltip_text).get_slice("\n", 0)


func get_item_icon(item: String) -> Texture2D:
	return (buttons[item].get_node("TextureRect") as TextureRect).texture


## Moves a button back to this node.
func take_back(button: Button) -> void:
	button.get_parent().remove_child(button)
	add_child(button)


func open_mouse_controls() -> void:
	mouse_controls_popup.open(mouse_controls)


func _on_Horizontal_toggled(toggled_on: bool) -> void:
	Tools.horizontal_mirror = toggled_on
	Global.config_cache.set_value("tools", "horizontal_mirror", toggled_on)
	Global.show_y_symmetry_axis = toggled_on
	Global.current_project.y_symmetry_axis.visible = (
		Global.show_y_symmetry_axis and Global.show_guides
	)

	var texture_button: TextureRect = horizontal_mirror.get_node("TextureRect")
	var file_name := "horizontal_mirror_on.svg"
	if not toggled_on:
		file_name = "horizontal_mirror_off.svg"
	Global.change_button_texturerect(texture_button, file_name)


func _on_Vertical_toggled(toggled_on: bool) -> void:
	Tools.vertical_mirror = toggled_on
	Global.config_cache.set_value("tools", "vertical_mirror", toggled_on)
	Global.show_x_symmetry_axis = toggled_on
	# If the button is not pressed but another button is, keep the symmetry guide visible
	Global.current_project.x_symmetry_axis.visible = (
		Global.show_x_symmetry_axis and Global.show_guides
	)

	var texture_button: TextureRect = vertical_mirror.get_node("TextureRect")
	var file_name := "vertical_mirror_on.svg"
	if not toggled_on:
		file_name = "vertical_mirror_off.svg"
	Global.change_button_texturerect(texture_button, file_name)


func _on_diagonal_xy_toggled(toggled_on: bool) -> void:
	Tools.diagonal_xy_mirror = toggled_on
	Global.config_cache.set_value("tools", "diagonal_xy_mirror", toggled_on)
	Global.show_xy_symmetry_axis = toggled_on
	# If the button is not pressed but another button is, keep the symmetry guide visible
	Global.current_project.diagonal_xy_symmetry_axis.visible = (
		Global.show_xy_symmetry_axis and Global.show_guides
	)

	var texture_button: TextureRect = diagonal_xy_mirror.get_node("TextureRect")
	var file_name := "xy_mirror_on.svg"
	if not toggled_on:
		file_name = "xy_mirror_off.svg"
	Global.change_button_texturerect(texture_button, file_name)


func _on_diagonal_x_minus_y_toggled(toggled_on: bool) -> void:
	Tools.diagonal_x_minus_y_mirror = toggled_on
	Global.config_cache.set_value("tools", "diagonal_x_minus_y_mirror", toggled_on)
	Global.show_x_minus_y_symmetry_axis = toggled_on
	# If the button is not pressed but another button is, keep the symmetry guide visible
	Global.current_project.diagonal_x_minus_y_symmetry_axis.visible = (
		Global.show_x_minus_y_symmetry_axis and Global.show_guides
	)

	var texture_button: TextureRect = diagonal_x_minus_y_mirror.get_node("TextureRect")
	var file_name := "x_minus_y_mirror_on.svg"
	if not toggled_on:
		file_name = "x_minus_y_mirror_off.svg"
	Global.change_button_texturerect(texture_button, file_name)


func _on_draw_from_center_toggled(toggled_on: bool) -> void:
	Tools.draw_from_center = toggled_on
	Global.config_cache.set_value("tools", "draw_from_center", toggled_on)
	var texture_button: TextureRect = draw_from_center.get_node("TextureRect")
	var file_name := "draw_from_center_on.svg"
	if not toggled_on:
		file_name = "draw_from_center_off.svg"
	Global.change_button_texturerect(texture_button, file_name)


func _on_straight_line_mode_toggled(toggled_on: bool) -> void:
	Tools.straight_line_mode = toggled_on
	Global.config_cache.set_value("tools", "straight_line_mode", toggled_on)
	var texture_button: TextureRect = straight_line_mode.get_node("TextureRect")
	var file_name := "straight_line_mode_on.svg"
	if not toggled_on:
		file_name = "straight_line_mode_off.svg"
	Global.change_button_texturerect(texture_button, file_name)


func _on_PixelPerfect_toggled(button_pressed: bool) -> void:
	Tools.pixel_perfect = button_pressed
	Global.config_cache.set_value("tools", "pixel_perfect", button_pressed)
	var texture_button: TextureRect = pixel_perfect.get_node("TextureRect")
	var file_name := "pixel_perfect_on.svg"
	if !button_pressed:
		file_name = "pixel_perfect_off.svg"
	Global.change_button_texturerect(texture_button, file_name)


func _on_alpha_lock_toggled(toggled_on: bool) -> void:
	Tools.alpha_locked = toggled_on
	Global.config_cache.set_value("tools", "alpha_locked", toggled_on)
	var texture_button: TextureRect = alpha_lock.get_node("TextureRect")
	var file_name := "alpha_lock_on.svg"
	if not toggled_on:
		file_name = "alpha_lock_off.svg"
	Global.change_button_texturerect(texture_button, file_name)


func _on_hidden_area_lock_toggled(toggled_on: bool) -> void:
	Tools.hidden_area_lock.enabled = toggled_on
	Global.config_cache.set_value("tools", "hidden_area_lock", toggled_on)
	var texture_button: TextureRect = hidden_area_lock.get_node("TextureRect")
	var file_name := "hidden_area_lock_on.svg"
	if not toggled_on:
		file_name = "hidden_area_lock_off.svg"
	Global.change_button_texturerect(texture_button, file_name)


func _on_edit_unit_pressed() -> void:
	Tools.edit_unit.active = _last_edit_unit if Tools.edit_unit.active == 0 else 0


func _on_edit_unit_options_id_pressed(id: int) -> void:
	if id <= EditUnit.UNIT_COUNT:
		Tools.edit_unit.active = 0 if Tools.edit_unit.active == id else id
		return
	var dialog := EditUnitDialog.new()
	add_child(dialog)
	dialog.visibility_changed.connect(
		func():
			if not dialog.visible:
				dialog.queue_free()
	)
	dialog.popup_centered_clamped()


func _update_edit_unit() -> void:
	var active := Tools.edit_unit.active
	if active > 0:
		_last_edit_unit = active
	edit_unit.set_pressed_no_signal(active > 0)
	var state := "on" if active > 0 else "off"
	Global.change_button_texturerect(
		edit_unit.get_node("TextureRect"), "edit_unit_%s_%s.svg" % [_last_edit_unit, state]
	)
	for number in range(1, EditUnit.UNIT_COUNT + 1):
		var popup := edit_unit_options.get_popup()
		popup.set_item_checked(popup.get_item_index(number), active == number)


func _on_Dynamics_pressed() -> void:
	var pos := dynamics.global_position + Vector2(0, dynamics.size.y + 4)
	var panel_size := dynamics_panel.get_contents_minimum_size()
	PopupPlace.open(dynamics_panel, dynamics, Rect2(pos, panel_size))


func _on_mirror_options_id_pressed(id: int) -> void:
	var project := Global.current_project
	if id == 0:
		project.x_symmetry_point = project.size.x - 1
		project.y_symmetry_point = project.size.y - 1
		project.xy_symmetry_point = project.size * 0.5
	elif id == 1:
		project.x_symmetry_point = Global.camera.camera_screen_center.x * 2
		project.y_symmetry_point = Global.camera.camera_screen_center.y * 2
		project.xy_symmetry_point = Global.camera.camera_screen_center
	project.x_minus_y_symmetry_point = project.xy_symmetry_point
	for i in project.y_symmetry_axis.points.size():
		var new_pos := project.y_symmetry_axis.points[i]
		new_pos.x = project.x_symmetry_point / 2 + 0.5
		project.y_symmetry_axis.set_point_position(i, new_pos)
	for i in project.x_symmetry_axis.points.size():
		var new_pos := project.x_symmetry_axis.points[i]
		new_pos.y = project.y_symmetry_point / 2 + 0.5
		project.x_symmetry_axis.set_point_position(i, new_pos)

	project.diagonal_xy_symmetry_axis.set_point_position(0, Vector2(19999, -19999))
	project.diagonal_xy_symmetry_axis.set_point_position(
		1, Vector2(-19999, 19999) + project.xy_symmetry_point * 2.0
	)
	project.diagonal_x_minus_y_symmetry_axis.set_point_position(0, Vector2(-19999, -19999))
	project.diagonal_x_minus_y_symmetry_axis.set_point_position(
		1, Vector2(19999, 19999) + project.x_minus_y_symmetry_point * 2.0
	)
