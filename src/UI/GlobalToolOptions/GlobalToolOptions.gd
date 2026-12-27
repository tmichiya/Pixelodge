extends PanelContainer

const SCROLL_BAR_WIDTH := 8.0

var _last_edit_unit := 1  ## The unit that the button turns on.

@onready var grid_container: GridContainer = find_child("GridContainer")
@onready var horizontal_mirror: BaseButton = grid_container.get_node("Horizontal")
@onready var vertical_mirror: BaseButton = grid_container.get_node("Vertical")
@onready var diagonal_xy_mirror: BaseButton = grid_container.get_node("DiagonalXY")
@onready var diagonal_x_minus_y_mirror: BaseButton = grid_container.get_node("DiagonalXMinusY")
@onready var mirror_options: MenuButton = %MirrorOptions
@onready var pixel_perfect: BaseButton = grid_container.get_node("PixelPerfect")
@onready var alpha_lock: BaseButton = grid_container.get_node("AlphaLock")
@onready var hidden_area_lock: BaseButton = grid_container.get_node("HiddenAreaLock")
@onready var edit_unit: BaseButton = grid_container.get_node("EditUnit")
@onready var edit_unit_options: MenuButton = %EditUnitOptions
@onready var dynamics: Button = $"%Dynamics"
@onready var dynamics_panel: PopupPanel = $DynamicsPanel


func _ready() -> void:
	Tools.options_reset.connect(reset_options)
	mirror_options.get_popup().id_pressed.connect(_on_mirror_options_id_pressed)
	horizontal_mirror.button_pressed = Tools.horizontal_mirror
	vertical_mirror.button_pressed = Tools.vertical_mirror
	diagonal_xy_mirror.button_pressed = Tools.diagonal_xy_mirror
	diagonal_x_minus_y_mirror.button_pressed = Tools.diagonal_x_minus_y_mirror
	pixel_perfect.button_pressed = Tools.pixel_perfect
	alpha_lock.button_pressed = Tools.alpha_locked
	hidden_area_lock.button_pressed = Tools.hidden_area_lock.enabled
	edit_unit_options.get_popup().id_pressed.connect(_on_edit_unit_options_id_pressed)
	Tools.edit_unit.changed.connect(_update_edit_unit)
	_update_edit_unit()


func reset_options() -> void:
	horizontal_mirror.button_pressed = false
	vertical_mirror.button_pressed = false
	pixel_perfect.button_pressed = false
	alpha_lock.button_pressed = false
	hidden_area_lock.button_pressed = false
	Tools.edit_unit.active = 0


func _on_resized() -> void:
	var button_width := horizontal_mirror.custom_minimum_size.x
	var width := size.x - get_theme_stylebox(&"panel").get_minimum_size().x
	if width < button_width * grid_container.get_child_count():
		width -= SCROLL_BAR_WIDTH
	grid_container.columns = maxi(1, floori(width / button_width))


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
	var pos := dynamics.global_position + Vector2(0, 32)
	dynamics_panel.popup_on_parent(Rect2(pos, dynamics_panel.size))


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
