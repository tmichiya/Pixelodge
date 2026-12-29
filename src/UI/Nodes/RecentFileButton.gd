class_name RecentFileButton
extends Button
## A row with the name of a file, and the day on which it has been changed.

const HEIGHT := 26
const MARGIN := 8

var _row := HBoxContainer.new()
var _name_label := Label.new()
var _date_label := Label.new()


func _init(path: String) -> void:
	var file_exists := FileAccess.file_exists(path)
	disabled = not file_exists
	tooltip_text = path
	accessibility_name = path.get_file()
	theme_type_variation = &"IconButton"
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if file_exists else CURSOR_ARROW
	custom_minimum_size.y = HEIGHT

	_name_label.text = path.get_file()
	_name_label.theme_type_variation = &"ContentLabel"
	_name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_name_label.size_flags_horizontal = SIZE_EXPAND_FILL
	_date_label.text = (
		get_day_text(FileAccess.get_modified_time(path))
		if file_exists
		else String(TranslationServer.translate("Not found"))
	)
	_row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_row.offset_left = MARGIN
	_row.offset_right = -MARGIN
	_row.add_theme_constant_override(&"separation", 12)
	_row.mouse_filter = MOUSE_FILTER_IGNORE
	for label: Label in [_name_label, _date_label]:
		label.size_flags_vertical = SIZE_SHRINK_CENTER
		_row.add_child(label)
	add_child(_row)


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and disabled:
		for label: Label in [_name_label, _date_label]:
			label.add_theme_color_override(&"font_color", DesignColors.get_color(&"text_disabled"))


## Returns the day of [param unix_time] in the time zone of the system, such as "Today".
static func get_day_text(unix_time: int) -> String:
	var bias: int = Time.get_time_zone_from_system().bias * 60
	var now := int(Time.get_unix_time_from_system())
	var days_ago := floori((now + bias) / 86400.0) - floori((unix_time + bias) / 86400.0)
	if days_ago == 0:
		return TranslationServer.translate("Today")
	if days_ago == 1:
		return TranslationServer.translate("Yesterday")
	var date := Time.get_datetime_dict_from_unix_time(unix_time + bias)
	var this_year := Time.get_datetime_dict_from_unix_time(now + bias).year as int
	var text: String = (
		TranslationServer.translate("{month}-{day}")
		if date.year == this_year
		else TranslationServer.translate("{year}-{month}-{day}")
	)
	return text.format({"year": date.year, "month": date.month, "day": date.day})
