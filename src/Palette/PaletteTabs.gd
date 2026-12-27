class_name PaletteTabs
extends TabBar
## Shows the palettes of the current file, and selects one of them.

signal edit_requested

enum { EDIT, DUPLICATE, REGISTER, DELETE }

var _menu := PopupMenu.new()


func _init() -> void:
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	focus_mode = Control.FOCUS_NONE
	max_tab_width = 140
	tab_alignment = TabBar.ALIGNMENT_LEFT
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_menu.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_ALWAYS
	_menu.add_item("Edit Palette", EDIT)
	_menu.add_item("Duplicate", DUPLICATE)
	_menu.add_item("Register this palette", REGISTER)
	_menu.add_separator()
	_menu.add_item("Delete", DELETE)
	_menu.id_pressed.connect(_on_menu_id_pressed)
	add_child(_menu)


func _ready() -> void:
	tab_selected.connect(_on_tab_selected)
	tab_rmb_clicked.connect(_on_tab_rmb_clicked)
	Palettes.palette_selected.connect(func(_palette_name: String): update())
	Palettes.file_palettes_changed.connect(update)
	update()


## Shows the names of the palettes again, without selecting another one.
func update() -> void:
	set_block_signals(true)
	var palette_names := Global.current_project.palettes.keys()
	# The other tabs stay as they are, since one of them can be the one that is being clicked.
	tab_count = palette_names.size()
	for i in palette_names.size():
		if get_tab_title(i) != palette_names[i]:
			set_tab_title(i, palette_names[i])
			set_tab_tooltip(i, palette_names[i])
	var selected_tab := palette_names.find(Global.current_project.project_current_palette_name)
	if selected_tab != -1 and selected_tab != current_tab:
		current_tab = selected_tab
		ensure_tab_visible(selected_tab)
	set_block_signals(false)


func _on_tab_selected(tab: int) -> void:
	var palette_name: String = Global.current_project.palettes.keys()[tab]
	if palette_name != Global.current_project.project_current_palette_name:
		Palettes.select_palette(palette_name)


func _on_tab_rmb_clicked(tab: int) -> void:
	current_tab = tab
	_menu.set_item_disabled(_menu.get_item_index(DELETE), tab_count <= 1)
	_menu.reset_size()
	_menu.popup_on_parent(Rect2i(get_global_mouse_position(), Vector2i.ONE))


func _on_menu_id_pressed(id: int) -> void:
	var palette := Palettes.current_palette
	match id:
		EDIT:
			edit_requested.emit()
		DUPLICATE:
			Palettes.add_palette(Palettes.copy_palette(palette), "Duplicate palette")
		REGISTER:
			RegisteredPalettesButton.register_current_palette()
		DELETE:
			Palettes.delete_palette(palette)
