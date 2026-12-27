class_name PalettePanel
extends Container
# search for palette_focus_local
const CREATE_PALETTE_SCENE_PATH := "res://src/Palette/CreatePaletteDialog.tscn"
const EDIT_PALETTE_SCENE_PATH := "res://src/Palette/EditPaletteDialog.tscn"

var palettes_name_id := {}
var palettes_id_name := {}

var edited_swatch_index := -1
var sort_submenu := PopupMenu.new()
var cleanup_submenu := PopupMenu.new()
var select_submenu := PopupMenu.new()
var gradient_submenu := PopupMenu.new()

var create_palette_dialog: ConfirmationDialog:
	get:
		if not is_instance_valid(create_palette_dialog):
			create_palette_dialog = load(CREATE_PALETTE_SCENE_PATH).instantiate()
			create_palette_dialog.saved.connect(_on_create_palette_dialog_saved)
			add_child(create_palette_dialog)
		return create_palette_dialog
var edit_palette_dialog: ConfirmationDialog:
	get:
		if not is_instance_valid(edit_palette_dialog):
			edit_palette_dialog = load(EDIT_PALETTE_SCENE_PATH).instantiate()
			edit_palette_dialog.deleted.connect(_on_edit_palette_dialog_deleted)
			edit_palette_dialog.exported.connect(_on_edit_palette_dialog_exported)
			edit_palette_dialog.saved.connect(_on_edit_palette_dialog_saved)
			add_child(edit_palette_dialog)
		return edit_palette_dialog

@onready var palette_select: OptionButton = $"%PaletteSelect"
@onready var palette_grid: PaletteGrid = $"%PaletteGrid"

@onready var add_color_button := $"%AddColor"
@onready var delete_color_button := $"%DeleteColor"
@onready var sort_button: MenuButton = %Sort
@onready var sort_button_popup := sort_button.get_popup()
@onready var lock_grid: Button = %LockGrid

## This color picker button itself is hidden, but its popup is used to edit color swatches.
@onready var hidden_color_picker: ColorPickerButton = $"%HiddenColorPickerButton"


func _ready() -> void:
	sort_button_popup.add_check_item("Auto add new colors", 0)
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

	Palettes.palette_selected.connect(select_palette)
	Palettes.new_palette_created.connect(_new_palette_created)
	Palettes.palette_removed.connect(setup_palettes_selector)
	Palettes.new_palette_imported.connect(setup_palettes_selector)
	Global.project_switched.connect(_project_switched)
	Global.palette_panel_updated.connect(redraw_current_palette)
	Global.palette_panel_updated.connect(toggle_add_delete_buttons)
	sort_submenu.id_pressed.connect(sort_pressed)
	sort_button_popup.id_pressed.connect(
		func(id: int):
			if id == 0:
				sort_button_popup.set_item_checked(0, not Palettes.auto_add_colors)
				Palettes.auto_add_colors = sort_button_popup.is_item_checked(0)
	)

	setup_palettes_selector()
	redraw_current_palette()

	# Hide presets from color picker
	hidden_color_picker.get_picker().presets_visible = false
	hidden_color_picker.get_picker().visibility_changed.connect(_on_colorpicker_visibility_changed)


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


## Setup palettes selector with available palettes
func setup_palettes_selector() -> void:
	# Clear selector
	palettes_name_id.clear()
	palettes_id_name.clear()
	palette_select.clear()

	var id := 0
	for palette_name in Palettes.palettes:
		# Add palette selector item
		palette_select.add_item(Palettes.palettes[palette_name].name, id)

		# Map palette name to item id's and otherwise
		palettes_name_id[palette_name] = id
		palettes_id_name[id] = palette_name
		id += 1
	var project := Global.current_project
	if project:
		if project.palettes.size() > 0:
			palette_select.add_separator("")
			id += 1
		for palette_name in project.palettes:
			# Add palette selector item
			var disp_name := Palettes.get_name_without_suffix(
				project.palettes[palette_name].name, true
			)
			palette_select.add_item("%s (project palette)" % disp_name, id)

			# Map palette name to item id's and otherwise
			palettes_name_id[palette_name] = id
			palettes_id_name[id] = palette_name
			id += 1


func select_palette(palette_name: String) -> void:
	var palette_id = palettes_name_id.get(palette_name)
	if palette_id != null:
		palette_select.selected = palette_id
	toggle_add_delete_buttons()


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
	sort_button_popup.set_item_disabled(1, Palettes.current_palette.is_empty())
	if delete_color_button.disabled:
		delete_color_button.mouse_default_cursor_shape = CURSOR_FORBIDDEN
	else:
		delete_color_button.mouse_default_cursor_shape = CURSOR_POINTING_HAND


func _on_AddPalette_pressed() -> void:
	create_palette_dialog.open(Palettes.current_palette)


func _on_EditPalette_pressed() -> void:
	edit_palette_dialog.open(Palettes.current_palette)


func _on_PaletteSelect_item_selected(index: int) -> void:
	Palettes.select_palette(palettes_id_name.get(index))


func _on_add_color_pressed() -> void:
	var button := Tools.picking_color_for
	Palettes.editor.add_color(Tools.get_assigned_color(button), button)


func _on_delete_color_pressed() -> void:
	var indices := palette_grid.selected_indices
	if indices.is_empty():
		indices = [Palettes.current_palette_get_selected_color_index(Tools.picking_color_for)]
	Palettes.editor.remove_colors(indices)


func sort_pressed(id: Palettes.SortOptions) -> void:
	var new_palette := sort_submenu.is_item_checked(Palettes.SortOptions.NEW_PALETTE)
	if id == Palettes.SortOptions.NEW_PALETTE:
		sort_submenu.set_item_checked(Palettes.SortOptions.NEW_PALETTE, not new_palette)
		return
	if not new_palette:
		Palettes.editor.sort(id)
		return

	var action_name := "Sort Palette"
	var palette_to_sort := Palettes.current_palette
	var undo_redo := Global.current_project.undo_redo
	palette_to_sort = palette_to_sort.duplicate()
	if Global.global_palettes_readonly or Palettes.current_palette.is_project_palette:
		undo_redo.create_action(action_name)
		Palettes.undo_redo_add_palette(palette_to_sort, false)
		undo_redo.add_do_method(Palettes.sort_colors.bind(id, palette_to_sort))
		undo_redo.add_do_method(redraw_current_palette)
		commit_undo()
	else:
		Palettes.copy_current_palette()
		Palettes.sort_colors(id)
		redraw_current_palette()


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
## or if there are none, those from the left color to the right color.
func create_gradient(mode: PaletteColorTools.GradientMode) -> void:
	var palette := Palettes.current_palette
	if not is_instance_valid(palette):
		return
	var indices := palette_grid.selected_indices.duplicate()
	if indices.is_empty():
		var from := Palettes.left_selected_color
		var to := Palettes.right_selected_color
		if from != -1 and to != -1:
			var step := 1 if to >= from else -1
			indices = PackedInt32Array(range(from, to + step, step))
	if (
		indices.size() < 3
		or palette.get_color(indices[0]) == null
		or palette.get_color(indices[-1]) == null
	):
		(
			Global
			. popup_error(
				tr(
					(
						"Choose the first and the last color of the gradient as the left and right colors, "
						+ "with at least one swatch between them."
					)
				)
			)
		)
		return
	var selected_indices := palette_grid.selected_indices.duplicate()
	var result := PaletteEditor.create_result(palette)
	var colors := PaletteColorTools.create_gradient(
		mode, palette.get_color(indices[0]), palette.get_color(indices[-1]), indices.size()
	)
	for i in indices.size():
		result.colors[indices[i]] = Palette.PaletteColor.new(colors[i], indices[i])
	Palettes.editor.apply("Create palette gradient", result)
	palette_grid.selected_indices = selected_indices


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


func _update_lock_button() -> void:
	var is_locked := Palettes.editor.is_locked
	lock_grid.set_pressed_no_signal(is_locked)
	var texture_button: TextureRect = lock_grid.get_node("TextureRect")
	Global.change_button_texturerect(texture_button, "lock.png" if is_locked else "unlock.png")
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
	colors_from: int,
	is_global: bool
) -> void:
	Palettes.create_new_palette(
		preset, palette_name, comment, width, height, add_alpha_colors, colors_from, is_global
	)


func _on_edit_palette_dialog_saved(
	palette_name: String, comment: String, width: int, height: int, is_global
) -> void:
	Palettes.current_palette_edit(palette_name, comment, width, height, is_global)
	setup_palettes_selector()
	redraw_current_palette()


func _on_PaletteGrid_swatch_double_clicked(_mb: int, index: int, click_position: Vector2) -> void:
	var color := Palettes.current_palette_get_color(index)
	edited_swatch_index = index
	hidden_color_picker.color = color

	# Open color picker popup with its right bottom corner next to swatch
	var popup := hidden_color_picker.get_popup()
	var popup_position := click_position - Vector2(popup.size)
	popup.popup_on_parent(Rect2i(popup_position, Vector2i.ONE))


func _on_PaletteGrid_swatch_dropped(s_index: int, t_index: int) -> void:
	var action_name: String = "Swatch dropped"
	var undo_redo := Global.current_project.undo_redo
	var palette_in_focus := Palettes.current_palette
	var palette_is_local := palette_in_focus.is_project_palette
	if not palette_is_local:
		# If palette is read only, make a local copy and create action.
		if Global.global_palettes_readonly:
			# Convert palette and create action
			palette_in_focus = palette_in_focus.duplicate()
			undo_redo.create_action(action_name)
			Palettes.undo_redo_add_palette(palette_in_focus, false)
			palette_is_local = true
	else:
		# It is a project palette, create action for it.
		undo_redo.create_action(action_name)
	if Input.is_key_pressed(KEY_SHIFT):
		if palette_is_local:
			undo_redo.add_do_method(Palettes.current_palette_insert_color.bind(s_index, t_index))
			undo_redo.add_undo_method(
				palette_in_focus.set_color_data.bind(palette_in_focus.get_color_data())
			)
			undo_redo.add_undo_property(palette_in_focus, "width", palette_in_focus.width)
			undo_redo.add_undo_property(palette_in_focus, "height", palette_in_focus.height)
			undo_redo.add_undo_property(palette_in_focus, "colors_max", palette_in_focus.colors_max)
		else:
			Palettes.current_palette_insert_color.bind(s_index, t_index)
	elif Input.is_key_pressed(KEY_CTRL):
		var old_color = palette_in_focus.get_color(t_index)
		if palette_is_local:
			undo_redo.add_do_method(Palettes.current_palette_copy_colors.bind(s_index, t_index))
			undo_redo.add_undo_method(palette_in_focus.set_color.bind(t_index, old_color))
		else:
			Palettes.current_palette_copy_colors(s_index, t_index)
	else:
		if palette_is_local:
			undo_redo.add_do_method(Palettes.current_palette_swap_colors.bind(s_index, t_index))
			undo_redo.add_undo_method(Palettes.current_palette_swap_colors.bind(t_index, s_index))
		else:
			Palettes.current_palette_swap_colors(s_index, t_index)
	if palette_is_local:
		undo_redo.add_do_method(redraw_current_palette)
		undo_redo.add_undo_method(redraw_current_palette)
		commit_undo()
	else:
		redraw_current_palette()


## With the left mouse button, the color is assigned to the one of the two colors that is chosen
## in the color picker, or to the other one if Alt is held.
func _on_PaletteGrid_swatch_pressed(mouse_button: int, index: int) -> void:
	# NOTE: here index is relative to palette, not the grid
	if mouse_button == MOUSE_BUTTON_MIDDLE:
		toggle_transparent_index(index)
		return
	Palettes.editor.finish_editing()
	var target := mouse_button
	if mouse_button == MOUSE_BUTTON_LEFT:
		target = Tools.picking_color_for
		if Input.is_key_pressed(KEY_ALT):
			target = MOUSE_BUTTON_LEFT + MOUSE_BUTTON_RIGHT - target
	# Gets previously selected color index
	var old_index := Palettes.current_palette_get_selected_color_index(target)
	if Input.is_key_pressed(KEY_SHIFT) and old_index != -1:  # Select many colors
		palette_grid.select_range(old_index, index)
		return
	palette_grid.selected_indices = []
	if Palettes.current_palette.get_color(index) == null:
		Palettes.editor.add_color(Tools.get_assigned_color(target), target, index)
		return
	if Input.is_key_pressed(KEY_CTRL):  # Delete colors with Ctrl + Click
		Palettes.editor.remove_colors([index])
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


func _on_edit_palette_dialog_deleted(permanent: bool) -> void:
	for asset in Global.current_project.file.assets:
		if not asset.per_frame_palette:
			continue
		if asset.frames.any(func(f: Frame): return f.palette == Palettes.current_palette):
			Global.popup_error(tr("This palette can't be deleted, because some frames use it."))
			return
	if Palettes.current_palette.is_project_palette:
		var undo_redo = Global.current_project.undo_redo
		undo_redo.create_action("Remove project palette")
		undo_redo.add_do_method(Palettes.palette_delete_and_reselect)
		undo_redo.add_undo_method(
			Palettes.add_palette_as_project_palette.bind(Palettes.current_palette)
		)
		undo_redo.add_do_method(setup_palettes_selector)
		undo_redo.add_do_method(redraw_current_palette)
		undo_redo.add_undo_method(setup_palettes_selector)
		undo_redo.add_undo_method(redraw_current_palette)
		undo_redo.add_undo_method(Global.undo_or_redo.bind(true))
		undo_redo.add_do_method(Global.undo_or_redo.bind(false))
		undo_redo.commit_action()
	else:
		Palettes.palette_delete_and_reselect(permanent)
		setup_palettes_selector()
		redraw_current_palette()


func _project_switched() -> void:
	var proj_palette_name := Global.current_project.project_current_palette_name
	setup_palettes_selector()
	# Switch to the recent active project palette if it exists
	if proj_palette_name != "":
		Palettes.select_palette(proj_palette_name)
	Global.current_project.select_frame_palette()
	redraw_current_palette()


func _new_palette_created() -> void:
	setup_palettes_selector()
	redraw_current_palette()


func _on_edit_palette_dialog_exported(path := "") -> void:
	var image := Palettes.current_palette.convert_to_image()
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(
			image.save_png_to_buffer(), Palettes.current_palette.name, "image/png"
		)
	if path.is_empty():
		return
	var extension := path.get_extension().to_lower()
	match extension:
		"png":
			image.save_png(path)
		"jpg", "jpeg":
			image.save_jpg(path)
		"webp":
			image.save_webp(path)
		"pal":
			Palettes.export_pal_palette(Palettes.current_palette, path)
		"gpl":
			Palettes.export_gpl(Palettes.current_palette, path)
		"json":
			Palettes.current_palette.save_to_file(path)


## Helper methods for undo/redo


func commit_undo() -> void:
	var undo_redo := Global.current_project.undo_redo
	undo_redo.add_undo_method(Global.general_undo)
	undo_redo.add_do_method(Global.general_redo)
	undo_redo.commit_action()
