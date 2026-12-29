@tool
extends TabContainer

signal tab_layout_changed(tab)

const PanelTitle := preload("panel_title.gd")
const SizeLock := preload("size_lock.gd")

var leaf: DockableLayoutPanel:
	get:
		return get_leaf()
	set(value):
		set_leaf(value)
var show_tabs := true:
	get:
		return _show_tabs
	set(value):
		_show_tabs = value
		_handle_tab_visibility()
var hide_single_tab := false:
	get:
		return _hide_single_tab
	set(value):
		_hide_single_tab = value
		_handle_tab_visibility()
## Shown above the panel instead of a single tab. It belongs to another container.
var title := PanelTitle.new(self)
## Shown beside the tabs, to move all of them.
var tabs_grip := PanelTitle.new(self, true)

var size_lock: SizeLock

var _leaf: DockableLayoutPanel
var _show_tabs := true
var _hide_single_tab := false
var _locked_tabs: PackedInt32Array = []


func _ready() -> void:
	drag_to_rearrange_enabled = true
	var tab_bar := get_tab_bar()
	tab_bar.select_with_rmb = true
	tab_bar.gui_input.connect(_on_tab_bar_gui_input)
	tab_bar.get_parent().add_child(tabs_grip)
	tab_bar.get_parent().move_child(tabs_grip, 0)


func _enter_tree() -> void:
	active_tab_rearranged.connect(_on_tab_changed)
	tab_selected.connect(_on_tab_selected)
	tab_changed.connect(_on_tab_changed)


func _exit_tree() -> void:
	active_tab_rearranged.disconnect(_on_tab_changed)
	tab_selected.disconnect(_on_tab_selected)
	tab_changed.disconnect(_on_tab_changed)
	if is_instance_valid(get_popup()):
		get_popup().queue_free()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(title):
		title.queue_free()
	elif what == NOTIFICATION_TRANSLATION_CHANGED or what == NOTIFICATION_LAYOUT_DIRECTION_CHANGED:
		_order_header.call_deferred()


## The line and the background of the title are below the tabs and the content.
func _draw() -> void:
	var rect := _add_title(Rect2(Vector2.ZERO, size))
	if title.visible:
		var background := get_theme_stylebox(&"tabbar_background", &"TabContainer")
		draw_style_box(background, Rect2(rect.position, title.size))
		var end := get_end_thickness()
		if end > 0.0:
			draw_style_box(background, Rect2(size.x, 0, end, size.y))
	PanelOutline.draw(self, rect)


## The [TabContainer] moves its menu button when the language changes, as if there were no grip.
func _order_header() -> void:
	var tab_bar := get_tab_bar()
	var header := tab_bar.get_parent()
	if not is_instance_valid(tabs_grip) or tabs_grip.get_parent() != header:
		return
	if tabs_grip.get_index() != 0:
		header.move_child(tabs_grip, 0)
	var bar_index := header.get_child_count() - 1 if is_layout_rtl() else 1
	if tab_bar.get_index() != bar_index:
		header.move_child(tab_bar, bar_index)


func track_nodes(nodes: Array[Control], new_leaf: DockableLayoutPanel) -> void:
	_leaf = null  # avoid using previous leaf in tab_changed signals
	var min_size := mini(nodes.size(), get_child_count())
	# remove spare children
	for i in range(min_size, get_child_count()):
		var child := get_child(min_size) as DockableReferenceControl
		child.reference_to = null
		remove_child(child)
		child.queue_free()
	# add missing children
	for i in range(min_size, nodes.size()):
		var ref_control := DockableReferenceControl.new()
		add_child(ref_control)
	assert(nodes.size() == get_child_count(), "FIXME")
	# setup children
	for i in nodes.size():
		var ref_control := get_child(i) as DockableReferenceControl
		ref_control.reference_to = nodes[i]
		set_tab_title(i, nodes[i].name)
	set_leaf(new_leaf)
	_handle_tab_visibility()


## Returns the controls that the tabs belong to.
func get_contents() -> Array[Control]:
	var contents: Array[Control] = []
	for i in get_tab_count():
		contents.append((get_tab_control(i) as DockableReferenceControl).reference_to)
	return contents


func get_child_rect() -> Rect2:
	var control := get_current_tab_control()
	return control.get_global_rect()


## Returns the global area of the tabs or the title.
func get_header_rect() -> Rect2:
	if title.visible:
		return title.get_global_rect()
	if not tabs_visible:
		return Rect2()
	var bar_rect := (get_tab_bar().get_parent() as Control).get_global_rect()
	return Rect2(global_position, Vector2(size.x, bar_rect.end.y - global_position.y))


## Returns the global area of the panel and its title.
func get_full_rect() -> Rect2:
	return _add_title(get_global_rect())


func _add_title(rect: Rect2) -> Rect2:
	rect = rect.grow_side(title.side, get_title_thickness())
	return rect.grow_side(SIDE_RIGHT, get_end_thickness())


func get_title_thickness() -> float:
	return title.get_thickness() if title.visible else 0.0


## Returns the width of the area at the right side with the button of the menu.
func get_end_thickness() -> float:
	return title.get_end_thickness() if title.visible else 0.0


## Prevents that the controls with a name in [param locked_names] can be dragged.
func update_window_locks(locked_names: Dictionary) -> void:
	var is_any_locked := false
	_locked_tabs.clear()
	for i in get_tab_count():
		var is_locked: bool = locked_names.has(String(get_tab_title(i)))
		is_any_locked = is_any_locked or is_locked
		if is_locked:
			_locked_tabs.append(i)
		set_tab_tooltip(i, tr(PanelTitle.LOCKED_TEXT) if is_locked else "")
	title.is_locked = is_any_locked
	tabs_grip.is_locked = is_any_locked


## The engine can only turn off dragging for all tabs, so this is done when a tab is pressed.
func _on_tab_bar_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var tab := get_tab_bar().get_tab_idx_at_point(event.position)
		drag_to_rearrange_enabled = not (event.pressed and tab in _locked_tabs)


func set_leaf(value: DockableLayoutPanel) -> void:
	if get_tab_count() > 0 and value:
		current_tab = clampi(value.current_tab, 0, get_tab_count() - 1)
	_leaf = value


func get_leaf() -> DockableLayoutPanel:
	return _leaf


func get_layout_minimum_size() -> Vector2:
	# Hiding a tab bar while one of its tabs is pressed would prevent the tab from being dragged.
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		hide()
		show()
	var thickness := get_title_thickness()
	var is_beside := title.side == SIDE_LEFT
	return (
		get_combined_minimum_size()
		+ (Vector2(thickness + get_end_thickness(), 0) if is_beside else Vector2(0, thickness))
	)


func _on_tab_selected(tab: int) -> void:
	if _leaf:
		_leaf.current_tab = tab


func _on_tab_changed(tab: int) -> void:
	if not _leaf:
		return
	var control := get_tab_control(tab)
	if not control:
		return
	var tab_name := control.name
	var name_index_in_leaf := _leaf.find_name(tab_name)
	if name_index_in_leaf != tab:  # NOTE: this handles added tabs (index == -1)
		tab_layout_changed.emit(tab)


func _handle_tab_visibility() -> void:
	if _hide_single_tab and get_tab_count() == 1:
		tabs_visible = false
	else:
		tabs_visible = _show_tabs
	# Needed for https://github.com/godotengine/godot/issues/122187
	get_tab_bar().get_parent().visible = tabs_visible


## Leaves space for the line at the sides without tabs or a title.
func update_type() -> void:
	var type := PanelOutline.TYPE_WITHOUT_HEADER
	if title.visible and title.side == SIDE_LEFT:
		type = PanelOutline.TYPE_BESIDE_HEADER
	elif title.visible or tabs_visible:
		type = PanelOutline.TYPE_BELOW_HEADER
	if theme_type_variation != type:
		theme_type_variation = type
