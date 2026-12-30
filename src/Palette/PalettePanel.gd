class_name PalettePanel
extends Container
# search for palette_focus_local
const CREATE_PALETTE_SCENE_PATH := "res://src/Palette/CreatePaletteDialog.tscn"
const EDIT_PALETTE_SCENE_PATH := "res://src/Palette/EditPaletteDialog.tscn"
const APPLY_TO_IMAGE_ICON := preload("res://assets/graphics/palette/apply_to_image.svg")
const GRADIENT_ICON := preload("res://assets/graphics/palette/gradient.svg")
const REGISTER_COLORS_ICON := preload("res://assets/graphics/palette/register_colors.svg")
## The space between the two frames, in addition to the one between all buttons.
const SPLIT_BUTTON_GAP := 2

var edited_swatch_index := -1
var sort_submenu := PopupMenu.new()
var cleanup_submenu := PopupMenu.new()
var select_submenu := PopupMenu.new()
var gradient_submenu := PopupMenu.new()
var context_menu := PaletteContextMenu.new()
var apply_to_image_button := Button.new()
var register_colors_button := Button.new()
var register_colors_list_button := Button.new()
var register_colors_menu := RegisterColorsMenu.new()
var notice := PaletteNotice.new(self)
var gradient_button := Button.new()
var gradient_list_button := Button.new()
var gradient_menu := PaletteGradientMenu.new()
var palette_tabs := PaletteTabs.new()
var registered_palettes_button := RegisteredPalettesButton.new()
var file_commands := PaletteFileCommands.new()
var canvas_commands := PaletteCanvasCommands.new()

var create_palette_dialog: ConfirmationDialog:
	get:
		if not is_instance_valid(create_palette_dialog):
			create_palette_dialog = load(CREATE_PALETTE_SCENE_PATH).instantiate()
			create_palette_dialog.saved.connect(_on_create_palette_dialog_saved)
			add_child(create_palette_dialog)
		return create_palette_dialog
var shades_dialog: PaletteShadesDialog:
	get:
		if not is_instance_valid(shades_dialog):
			shades_dialog = PaletteShadesDialog.new()
			shades_dialog.colors_confirmed.connect(_on_shades_confirmed)
			add_child(shades_dialog)
		return shades_dialog
var edit_palette_dialog: ConfirmationDialog:
	get:
		if not is_instance_valid(edit_palette_dialog):
			edit_palette_dialog = load(EDIT_PALETTE_SCENE_PATH).instantiate()
			edit_palette_dialog.deleted.connect(
				func(): Palettes.delete_palette(Palettes.current_palette)
			)
			edit_palette_dialog.exported.connect(_on_edit_palette_dialog_exported)
			edit_palette_dialog.saved.connect(_on_edit_palette_dialog_saved)
			add_child(edit_palette_dialog)
		return edit_palette_dialog

var _gradient_mode := PaletteColorTools.GradientMode.RGB

@onready var palette_grid: PaletteGrid = $"%PaletteGrid"

@onready var add_color_button := $"%AddColor"
@onready var delete_color_button := $"%DeleteColor"
@onready var sort_button: MenuButton = %Sort
@onready var sort_button_popup := sort_button.get_popup()
@onready var lock_grid: Button = %LockGrid

## This color picker button itself is hidden, but its popup is used to edit color swatches.
@onready var hidden_color_picker: ColorPickerButton = $"%HiddenColorPickerButton"


func _ready() -> void:
	sort_submenu.add_check_item("Create a new palette", Palettes.SortOptions.NEW_PALETTE)
	sort_submenu.set_item_checked(Palettes.SortOptions.NEW_PALETTE, true)
	sort_submenu.add_item("Reverse colors", Palettes.SortOptions.REVERSE)
	sort_submenu.add_separator()
	sort_submenu.add_item("Sort by hue", Palettes.SortOptions.HUE)
	sort_submenu.add_item("Sort by saturation", Palettes.SortOptions.SATURATION)
	sort_submenu.add_item("Sort by value", Palettes.SortOptions.VALUE)
	sort_submenu.add_separator()
	sort_submenu.add_item("Sort by lightness", Palettes.SortOptions.LIGHTNESS)
	sort_submenu.add_separator()
	sort_submenu.add_item("Sort by red", Palettes.SortOptions.RED)
	sort_submenu.add_item("Sort by green", Palettes.SortOptions.GREEN)
	sort_submenu.add_item("Sort by blue", Palettes.SortOptions.BLUE)
	sort_submenu.add_item("Sort by alpha", Palettes.SortOptions.ALPHA)
	sort_button_popup.add_child(sort_submenu)
	sort_button_popup.add_submenu_node_item("Palette Sort", sort_submenu)
	_setup_cleanup_menus()
	Palettes.editor.lock_changed.connect(_update_lock_button)
	_update_lock_button()
	_setup_apply_to_image_button()
	_setup_register_colors_buttons()

	palette_tabs.edit_requested.connect(_on_EditPalette_pressed)
	palette_grid.get_parent().add_sibling(palette_tabs)
	palette_tabs.get_parent().move_child(palette_tabs, palette_grid.get_parent().get_index())
	add_color_button.get_parent().add_child(registered_palettes_button)
	add_color_button.get_parent().move_child(registered_palettes_button, 0)
	_setup_gradient_buttons()
	Palettes.palette_selected.connect(func(_name: String): toggle_add_delete_buttons())
	Global.project_switched.connect(_project_switched)
	Global.palette_panel_updated.connect(redraw_current_palette)
	Global.palette_panel_updated.connect(toggle_add_delete_buttons)
	sort_submenu.id_pressed.connect(sort_pressed)
	Palettes.registration.swatches_moved.connect(_on_swatches_moved)

	add_child(notice)
	add_child(file_commands)
	add_child(canvas_commands)
	add_child(context_menu)
	context_menu.delete_requested.connect(remove_colors)
	context_menu.edit_requested.connect(
		func(index: int): edit_color(index, get_global_mouse_position())
	)
	redraw_current_palette()

	# Hide presets from color picker
	hidden_color_picker.get_picker().presets_visible = false
	hidden_color_picker.get_picker().visibility_changed.connect(_on_colorpicker_visibility_changed)


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED:
		_update_gradient_tooltip()
	elif what == NOTIFICATION_THEME_CHANGED and is_node_ready():
		_update_apply_to_image_button.call_deferred()


## Deletes colors with the same key as the edit menu, while the mouse is above the palette.
func _input(event: InputEvent) -> void:
	if not (event.is_action_pressed(&"delete") or _is_delete_key(event)):
		return
	var hovered := get_viewport().gui_get_hovered_control()
	if hovered == null or not (hovered == self or is_ancestor_of(hovered)):
		return
	if hovered == palette_tabs:
		return
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	remove_selected_colors()
	get_viewport().set_input_as_handled()


func _is_delete_key(event: InputEvent) -> bool:
	return event is InputEventKey and event.pressed and event.keycode == KEY_DELETE


func _setup_cleanup_menus() -> void:
	cleanup_submenu.add_item("Merge duplicate colors", PaletteColorTools.Cleanup.MERGE_DUPLICATES)
	cleanup_submenu.add_item("Clear unused colors", PaletteColorTools.Cleanup.CLEAR_UNUSED)
	cleanup_submenu.add_item("Remove unused colors and compact", PaletteColorTools.Cleanup.COMPACT)
	cleanup_submenu.add_item(
		"Remove unused colors and reduce size", PaletteColorTools.Cleanup.REDUCE
	)
	cleanup_submenu.id_pressed.connect(clean_up_palette)
	sort_button_popup.add_child(cleanup_submenu)
	sort_button_popup.add_submenu_node_item("Clean Up Colors", cleanup_submenu)
	select_submenu.add_item("Select used colors")
	select_submenu.add_item("Select unused colors")
	select_submenu.add_item("Select duplicate colors")
	select_submenu.add_item("Clear color selection")
	select_submenu.id_pressed.connect(_on_select_submenu_id_pressed)
	sort_button_popup.add_child(select_submenu)
	sort_button_popup.add_submenu_node_item("Select Colors", select_submenu)
	gradient_submenu.add_item("RGB gradient", PaletteColorTools.GradientMode.RGB)
	gradient_submenu.add_item("HSV gradient", PaletteColorTools.GradientMode.HSV)
	gradient_submenu.add_item("Oklab gradient", PaletteColorTools.GradientMode.OKLAB)
	gradient_submenu.id_pressed.connect(create_gradient)
	sort_button_popup.add_child(gradient_submenu)
	sort_button_popup.add_submenu_node_item("Create Gradient", gradient_submenu)
	sort_button_popup.about_to_popup.connect(
		func():
			cleanup_submenu.set_item_disabled(
				PaletteColorTools.Cleanup.REDUCE, not Global.current_project.is_indexed()
			)
	)


## Select and display current palette
func redraw_current_palette() -> void:
	if is_instance_valid(Palettes.current_palette):
		Palettes.select_palette(Palettes.current_palette.name)
		add_color_button.show()
		delete_color_button.show()
		sort_button.show()
	else:
		add_color_button.hide()
		delete_color_button.hide()
		sort_button.hide()


func toggle_add_delete_buttons() -> void:
	if not is_instance_valid(Palettes.current_palette):
		return
	delete_color_button.disabled = Palettes.current_palette.is_empty()
	sort_button_popup.set_item_disabled(0, Palettes.current_palette.is_empty())
	if delete_color_button.disabled:
		delete_color_button.mouse_default_cursor_shape = CURSOR_FORBIDDEN
	else:
		delete_color_button.mouse_default_cursor_shape = CURSOR_POINTING_HAND


func _on_AddPalette_pressed() -> void:
	create_palette_dialog.open(Palettes.current_palette)


func _on_EditPalette_pressed() -> void:
	edit_palette_dialog.open(Palettes.current_palette)


func _on_add_color_pressed() -> void:
	var button := Tools.picking_color_for
	Palettes.editor.add_color(Tools.get_assigned_color(button), button)


## Removes the colors that are selected together, or if there are none, the chosen color.
func remove_selected_colors() -> void:
	var indices := palette_grid.selected_indices
	if indices.is_empty():
		indices = [Palettes.current_palette_get_selected_color_index(Tools.picking_color_for)]
	remove_colors(indices)


func remove_colors(indices: PackedInt32Array) -> void:
	Palettes.editor.remove_colors(indices)
	palette_grid.selected_indices = []


func sort_pressed(id: Palettes.SortOptions) -> void:
	var new_palette := sort_submenu.is_item_checked(Palettes.SortOptions.NEW_PALETTE)
	if id == Palettes.SortOptions.NEW_PALETTE:
		sort_submenu.set_item_checked(Palettes.SortOptions.NEW_PALETTE, not new_palette)
		return
	if not new_palette:
		Palettes.editor.sort(id)
		return

	var palette_to_sort := Palettes.copy_palette(Palettes.current_palette)
	if id == Palettes.SortOptions.REVERSE:
		palette_to_sort.reverse_colors()
	else:
		palette_to_sort.sort(id)
	Palettes.add_palette(palette_to_sort, "Sort Palette")


## Merges or removes colors of the current palette. In indexed mode, the images are updated too.
func clean_up_palette(mode: PaletteColorTools.Cleanup) -> void:
	var palette := Palettes.current_palette
	if not is_instance_valid(palette):
		return
	var project := Global.current_project
	if mode == PaletteColorTools.Cleanup.REDUCE and not project.is_indexed():
		return
	var result := PaletteColorTools.calculate(mode, project, palette)
	Palettes.editor.apply("Clean up palette", result)
	palette_grid.selected_indices = []


## Fills the swatches between two colors with a gradient. Uses the selected swatches,
## or if there are none, those from the main color to the secondary color.
func create_gradient(mode: PaletteColorTools.GradientMode) -> void:
	_set_gradient_mode(mode)
	var palette := Palettes.current_palette
	if not is_instance_valid(palette):
		return
	var indices := palette_grid.get_selection_or_range()
	if (
		indices.size() < 3
		or palette.get_color(indices[0]) == null
		or palette.get_color(indices[-1]) == null
	):
		var message := (
			"Select the swatches from the first to the last color of the gradient, or choose the "
			+ "two colors as the main and secondary color. At least one swatch has to be between them."
		)
		Global.popup_error(tr(message))
		return
	var colors := PaletteColorTools.create_gradient(
		mode, palette.get_color(indices[0]), palette.get_color(indices[-1]), indices.size()
	)
	_fill_swatches(indices, colors, "Create palette gradient")


## Fills the selected rectangle by mixing the colors of its corners.
func mix_corner_colors() -> void:
	var palette := Palettes.current_palette
	if not is_instance_valid(palette):
		return
	var rect := palette_grid.get_selected_rect()
	var corners := PackedColorArray()
	if mini(rect.size.x, rect.size.y) >= 2 and rect.get_area() > 4:
		for index in palette_grid.get_corners(rect):
			if palette.get_color(index) != null:
				corners.append(palette.get_color(index))
	if corners.size() < 4:
		Global.popup_error(
			tr("Select a rectangle of swatches that has a color in each of its four corners.")
		)
		return
	var indices := PackedInt32Array()
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			indices.append(y * palette.width + x)
	if not palette_grid.selected_indices.is_empty():
		palette_grid.selected_indices = indices
	_fill_swatches(
		indices, PaletteColorTools.mix_corners(corners, rect.size), "Mix palette corner colors"
	)


func _fill_swatches(
	indices: PackedInt32Array, colors: PackedColorArray, action_name: String
) -> void:
	var selected_indices := palette_grid.selected_indices.duplicate()
	var result := PaletteEditor.create_result(Palettes.current_palette)
	for i in indices.size():
		result.colors[indices[i]] = Palette.PaletteColor.new(colors[i], indices[i])
	Palettes.editor.apply(action_name, result)
	palette_grid.selected_indices = selected_indices


## Opens the dialog for the shadows and lights of [param color].
func open_shades_dialog(color: Color) -> void:
	if is_instance_valid(Palettes.current_palette):
		shades_dialog.open(color)


## Uses the only selected color, or the one that is chosen in the color picker.
func _open_shades_dialog_for_selection() -> void:
	var color := Tools.get_assigned_color(Tools.picking_color_for)
	var indices := palette_grid.selected_indices
	if indices.size() == 1 and is_instance_valid(Palettes.current_palette):
		var selected_color = Palettes.current_palette.get_color(indices[0])
		if selected_color != null:
			color = selected_color
	open_shades_dialog(color)


func _on_shades_confirmed(colors: PackedColorArray) -> void:
	var first_index := Palettes.editor.add_colors(colors)
	if first_index == -1:
		return
	# The last ones first, so that all of them are visible after scrolling.
	for i in range(colors.size() - 1, -1, -1):
		palette_grid.flash_swatch(first_index + i)


func _set_gradient_mode(mode: PaletteColorTools.GradientMode) -> void:
	_gradient_mode = mode
	Global.config_cache.set_value("palettes", "gradient_mode", mode)
	for menu: PaletteGradientMenu in [gradient_menu, context_menu.gradient_menu]:
		menu.check_mode(mode)
	_update_gradient_tooltip()


func _update_gradient_tooltip() -> void:
	gradient_button.tooltip_text = (
		tr("%s\nFill the selected swatches between the first and the last color")
		% tr(PaletteGradientMenu.GRADIENT_NAMES[_gradient_mode])
	)


func _setup_gradient_buttons() -> void:
	_setup_icon_button(gradient_button, GRADIENT_ICON)
	gradient_button.pressed.connect(func(): create_gradient(_gradient_mode))
	_setup_list_button(gradient_list_button, gradient_menu)
	gradient_list_button.tooltip_text = "Choose how to create colors"
	# The space is on the right side of the other frame, so both can be the first in their row.
	register_colors_button.get_parent().get_parent().add_sibling(
		SplitButton.new([gradient_button], gradient_list_button)
	)
	for menu: PaletteGradientMenu in [gradient_menu, context_menu.gradient_menu]:
		menu.gradient_requested.connect(create_gradient)
		menu.corners_requested.connect(mix_corner_colors)
	gradient_menu.shades_requested.connect(_open_shades_dialog_for_selection)
	context_menu.shades_requested.connect(open_shades_dialog)
	_set_gradient_mode(
		Global.config_cache.get_value(
			"palettes", "gradient_mode", PaletteColorTools.GradientMode.RGB
		)
	)


func _setup_register_colors_buttons() -> void:
	_setup_icon_button(register_colors_button, REGISTER_COLORS_ICON)
	register_colors_button.toggle_mode = true
	register_colors_button.tooltip_text = (
		"Register used colors\nColors that are drawn are added " + "to the palette automatically."
	)
	register_colors_button.toggled.connect(Palettes.registration.set_enabled)
	_setup_list_button(register_colors_list_button, register_colors_menu)
	register_colors_list_button.tooltip_text = "Add and sort the used colors"
	var container := MarginContainer.new()
	for side: StringName in [&"margin_left", &"margin_top", &"margin_bottom"]:
		container.add_theme_constant_override(side, 0)
	container.add_theme_constant_override(&"margin_right", SPLIT_BUTTON_GAP)
	container.add_child(SplitButton.new([register_colors_button], register_colors_list_button))
	apply_to_image_button.add_sibling(container)
	Palettes.registration.enabled_changed.connect(_update_register_colors_button)
	_update_register_colors_button()


func _update_register_colors_button() -> void:
	register_colors_button.set_pressed_no_signal(Palettes.registration.is_enabled())
	_update_apply_to_image_button()


## Opens [param menu] below the small arrow button beside another one.
func _setup_list_button(button: Button, menu: PopupMenu) -> void:
	_setup_icon_button(button, SplitButton.LIST_ICON)
	button.toggle_mode = true
	button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	button.add_child(menu)
	button.pressed.connect(
		func() -> void:
			var rect := button.get_global_rect()
			menu.reset_size()
			menu.popup_on_parent(Rect2(rect.position + Vector2(0, rect.size.y), Vector2.ONE))
	)
	menu.popup_hide.connect(button.set_pressed_no_signal.bind(false))


func _setup_icon_button(button: Button, icon: Texture2D) -> void:
	var texture_rect := TextureRect.new()
	texture_rect.texture = icon
	texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	texture_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	texture_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_rect.modulate = Global.modulate_icon_color
	button.add_child(texture_rect)
	button.custom_minimum_size = Vector2(24, 24)
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_to_group(&"UIButtons")


func _on_select_submenu_id_pressed(id: int) -> void:
	var palette := Palettes.current_palette
	if not is_instance_valid(palette):
		return
	match id:
		0:
			palette_grid.selected_indices = PaletteColorTools.find_used_indices(
				Global.current_project, palette
			)
		1:
			palette_grid.selected_indices = PaletteColorTools.find_unused_indices(
				Global.current_project, palette
			)
		2:
			palette_grid.selected_indices = PaletteColorTools.find_duplicate_indices(palette)
		3:
			palette_grid.selected_indices = []


func _on_lock_grid_toggled(toggled_on: bool) -> void:
	Palettes.editor.is_locked = toggled_on


func _setup_apply_to_image_button() -> void:
	_setup_icon_button(apply_to_image_button, APPLY_TO_IMAGE_ICON)
	apply_to_image_button.toggle_mode = true
	apply_to_image_button.button_pressed = Palettes.editor.is_applied_to_image
	apply_to_image_button.toggled.connect(
		func(toggled_on: bool): Palettes.editor.is_applied_to_image = toggled_on
	)
	lock_grid.add_sibling(apply_to_image_button)
	Global.project_color_mode_changed.connect(_update_apply_to_image_button)
	Global.project_switched.connect(_update_apply_to_image_button)
	_update_apply_to_image_button()


func _update_apply_to_image_button() -> void:
	var is_indexed := Global.current_project != null and Global.current_project.is_indexed()
	var is_registering := Palettes.registration.is_enabled()
	apply_to_image_button.disabled = is_indexed or is_registering
	apply_to_image_button.set_pressed_no_signal(Palettes.editor.changes_image_colors())
	# It keeps looking enabled, since it always is while colors are registered.
	apply_to_image_button.remove_theme_stylebox_override(&"disabled")
	if is_registering:
		apply_to_image_button.add_theme_stylebox_override(
			&"disabled", apply_to_image_button.get_theme_stylebox(&"pressed")
		)
	for child: CanvasItem in apply_to_image_button.get_children():
		var is_faded := is_indexed and not is_registering
		child.modulate.a = 0.5 if is_faded else Global.modulate_icon_color.a
	if is_registering and not is_indexed:
		apply_to_image_button.tooltip_text = (
			"Also change the image\nAlways enabled " + "while used colors are registered."
		)
		return
	apply_to_image_button.tooltip_text = (
		"The image always changes together with the palette in indexed mode."
		if is_indexed
		else (
			"Also change the image\nWhen a color of the palette is edited, "
			+ "the same color changes in all layers and frames."
		)
	)


func _update_lock_button() -> void:
	var is_locked := Palettes.editor.is_locked
	lock_grid.set_pressed_no_signal(is_locked)
	var texture_button: TextureRect = lock_grid.get_node("TextureRect")
	Global.change_button_texturerect(texture_button, "lock.svg" if is_locked else "unlock.svg")
	lock_grid.tooltip_text = (
		"The colors are locked. Choosing a new color does not change the palette."
		if is_locked
		else "The colors are unlocked. The color picker changes the selected color of the palette."
	)


func _on_create_palette_dialog_saved(
	preset: int,
	palette_name: String,
	comment: String,
	width: int,
	height: int,
	add_alpha_colors: bool,
	colors_from: int
) -> void:
	Palettes.create_new_palette(
		preset, palette_name, comment, width, height, add_alpha_colors, colors_from
	)


func _on_edit_palette_dialog_saved(
	palette_name: String, comment: String, width: int, height: int
) -> void:
	Palettes.current_palette_edit(palette_name, comment, width, height)


func _on_PaletteGrid_swatch_double_clicked(mb: int, index: int, click_position: Vector2) -> void:
	if mb == MOUSE_BUTTON_LEFT:
		edit_color(index, click_position)


## Opens a color picker for a color of the palette.
func edit_color(index: int, click_position: Vector2) -> void:
	var color := Palettes.current_palette_get_color(index)
	edited_swatch_index = index
	hidden_color_picker.color = color

	# Open color picker popup with its right bottom corner next to swatch
	var popup := hidden_color_picker.get_popup()
	var popup_position := click_position - Vector2(popup.size)
	popup.popup_on_parent(Rect2i(popup_position, Vector2i.ONE))


func _on_PaletteGrid_swatch_dropped(
	s_index: int, t_index: int, mode: PaletteArrangement.Mode
) -> void:
	var is_group := s_index in palette_grid.selected_indices
	var indices := palette_grid.get_dragged_indices(s_index)
	var new_indices := Palettes.editor.arrange(indices, s_index, t_index, mode)
	palette_grid.selected_indices = new_indices if is_group else PackedInt32Array()


## The main color becomes the one of the swatch, and is also chosen in the color picker. If Alt is
## held, the secondary color changes instead. An empty swatch gets the color of the pen.
## With Shift or Ctrl, several colors can be selected.
func _on_PaletteGrid_swatch_pressed(mouse_button: int, index: int) -> void:
	# NOTE: here index is relative to palette, not the grid
	if mouse_button == MOUSE_BUTTON_MIDDLE:
		toggle_transparent_index(index)
		return
	Palettes.editor.finish_editing()
	var is_empty_swatch: bool = Palettes.current_palette.get_color(index) == null
	if mouse_button == MOUSE_BUTTON_RIGHT:
		if not is_empty_swatch:
			context_menu.open(index, palette_grid.selected_indices)
		return
	var target := MOUSE_BUTTON_RIGHT if Input.is_key_pressed(KEY_ALT) else MOUSE_BUTTON_LEFT
	# Gets previously selected color index
	var old_index := Palettes.current_palette_get_selected_color_index(target)
	if Input.is_key_pressed(KEY_SHIFT) and old_index != -1:  # Select many colors
		palette_grid.select_range(old_index, index)
		return
	if Input.is_key_pressed(KEY_CTRL):
		if not is_empty_swatch:
			palette_grid.toggle_selection(index)
		return
	palette_grid.selected_indices = []
	if target == MOUSE_BUTTON_LEFT:
		Tools.picking_color_for = target
	if is_empty_swatch:
		Palettes.editor.add_color(Tools.get_assigned_color(target), target, index)
		return
	Palettes.current_palette_select_color(target, index)
	palette_grid.select_swatch(target, index, old_index)


## Makes [param index] the one that is shown as transparent, or if it already is,
## makes it visible again. Only works in indexed mode.
func toggle_transparent_index(index: int) -> void:
	var palette := Palettes.current_palette
	if not Global.current_project.is_indexed() or palette.get_color(index) == null:
		return
	var old_index := palette.transparent_index
	var new_index := -1 if index == old_index else index
	Palettes.editor.set_transparent_index(new_index)


func _on_ColorPicker_color_changed(color: Color) -> void:
	if Palettes.current_palette.get_color(edited_swatch_index) == null:
		return
	Palettes.editor.edit_color(edited_swatch_index, color, true)
	for button: int in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		if edited_swatch_index == Palettes.current_palette_get_selected_color_index(button):
			Tools.assign_color(color, button, false, edited_swatch_index)


func _on_colorpicker_visibility_changed() -> void:
	if not hidden_color_picker.get_picker().is_visible_in_tree():
		Palettes.editor.finish_editing()


func _on_swatches_moved(moves: Dictionary[int, int]) -> void:
	edited_swatch_index = moves.get(edited_swatch_index, edited_swatch_index)
	toggle_add_delete_buttons()


func _project_switched() -> void:
	Global.current_project.select_frame_palette()
	redraw_current_palette()


func _on_edit_palette_dialog_exported(path := "") -> void:
	if path.is_empty():
		file_commands.download()
	else:
		file_commands.export_file(path, edit_palette_dialog)
