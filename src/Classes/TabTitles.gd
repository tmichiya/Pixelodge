class_name TabTitles
## Draws the title of the selected tab in bold, above a thin line.
##
## A [TabBar] has the same font for all of its tabs, so the title of the selected one is
## transparent, and drawn again by this class.

const LINE_WIDTH := 1.5


static func attach(tab_bar: TabBar) -> void:
	if tab_bar.draw.is_connected(_draw_selected_tab.bind(tab_bar)):
		return
	tab_bar.draw.connect(_draw_selected_tab.bind(tab_bar))
	for item: StringName in [&"font_selected_color", &"font_hovered_selected_color"]:
		tab_bar.add_theme_color_override(item, Color.TRANSPARENT)
	tab_bar.queue_redraw()


static func _draw_selected_tab(tab_bar: TabBar) -> void:
	var tab := tab_bar.current_tab
	if tab < 0 or tab >= tab_bar.tab_count or tab_bar.is_tab_hidden(tab):
		return
	var rect := tab_bar.get_tab_rect(tab)
	if tab < tab_bar.get_tab_offset() or rect.position.x >= tab_bar.size.x:
		return
	var color := DesignColors.get_color(&"text")
	var stylebox := tab_bar.get_theme_stylebox(&"tab_selected")
	var line := TextLine.new()
	var font := tab_bar.get_theme_font(&"font", &"BoldLabel")
	line.add_string(
		tab_bar.atr(tab_bar.get_tab_title(tab)), font, tab_bar.get_theme_font_size(&"font_size")
	)
	var left := rect.position.x + stylebox.get_margin(SIDE_LEFT)
	var right := rect.end.x - stylebox.get_margin(SIDE_RIGHT)
	var separation := tab_bar.get_theme_constant(&"h_separation")
	var icon := tab_bar.get_tab_icon(tab)
	var before := 0.0
	var after := 0.0
	if is_instance_valid(icon):
		before = icon.get_width() + separation
	if tab_bar.tab_close_display_policy != TabBar.CLOSE_BUTTON_SHOW_NEVER:
		after = tab_bar.get_theme_icon(&"close").get_width() + separation
	left += after if tab_bar.is_layout_rtl() else before
	right -= before if tab_bar.is_layout_rtl() else after
	# The bold title can be a bit wider, which the margins of the tab have space for.
	var margin := minf(stylebox.get_margin(SIDE_LEFT), 4.0)
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.width = minf(ceilf(line.get_line_width()), right - left + margin * 2)
	var center := Vector2((left + right) / 2, rect.get_center().y)
	if after == 0.0 and not tab_bar.is_layout_rtl():
		center.x = left + line.width / 2  # Titles start at the same position in all panels.
	line.draw(tab_bar.get_canvas_item(), (center - line.get_size() / 2).floor(), color)
	if tab_bar.theme_type_variation == &"FileTabBar":
		return
	var underline := Rect2(
		rect.position.x + 4, rect.end.y - LINE_WIDTH, rect.size.x - 8, LINE_WIDTH
	)
	tab_bar.draw_rect(underline, color)
