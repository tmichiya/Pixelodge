class_name InterfaceFont
## Finds the font that the interface uses.

## The name that is saved if the font should be chosen automatically.
const AUTOMATIC := ""
## A font of Windows with narrow kana. It can't be bundled, but it can be chosen in Preferences.
const YU_GOTHIC := "Yu Gothic UI"
## Has the letters and the numbers. The other characters come from [constant JAPANESE_FONT].
const BUNDLED_FONT := preload("res://assets/fonts/Inter-Regular.woff2")
const BUNDLED_BOLD_FONT := preload("res://assets/fonts/Inter-SemiBold.woff2")
const JAPANESE_FONT := preload("res://assets/fonts/PixelodgeUIJP-Regular.woff2")
const NUMBER_FONT := preload("res://assets/fonts/JetBrainsMono-Medium.woff2")
const ROBOTO := preload("res://assets/fonts/Roboto-Regular.ttf")
## How much fonts without a bold version are thickened.
const EMBOLDEN_STRENGTH := 0.6


## If there is no font with that name on this device, it is chosen automatically.
static func get_font(font_name: String) -> Font:
	if font_name == AUTOMATIC or not font_name in Global.get_available_font_names():
		return BUNDLED_FONT
	if font_name == YU_GOTHIC:
		var system_font := SystemFont.new()
		system_font.font_names = [YU_GOTHIC]
		# The hints of the font make the thin lines of the kanji sharper.
		system_font.hinting = TextServer.HINTING_NORMAL
		# Contains the characters that are missing from the font.
		system_font.fallbacks = ROBOTO.fallbacks
		return system_font
	for font in Global.loaded_fonts:
		if font.get_font_name() == font_name:
			return font
	return Global.find_font_from_name(font_name)


## Returns the font of numbers that can be changed. Fonts that have been chosen by the user
## are used for everything.
static func get_number_font() -> Font:
	return NUMBER_FONT if Global.theme_font == BUNDLED_FONT else Global.theme_font


## Returns the font of selected tabs and titles.
static func get_bold_font() -> Font:
	if Global.theme_font != BUNDLED_FONT:
		return _embolden(Global.theme_font)
	var font := FontVariation.new()
	font.base_font = BUNDLED_BOLD_FONT
	font.fallbacks = [_embolden(JAPANESE_FONT)]
	return font


static func _embolden(base_font: Font) -> Font:
	var font := FontVariation.new()
	font.base_font = base_font
	font.variation_embolden = EMBOLDEN_STRENGTH
	return font


## The font used to be saved as its index in a list that depends on the fonts that are installed.
## Replaces the index by the name, or by [constant AUTOMATIC] if it was the default one.
static func convert_old_setting(config: ConfigFile) -> void:
	if not config.has_section_key("preferences", "theme_font_index"):
		return
	var index: int = config.get_value("preferences", "theme_font_index")
	config.erase_section_key("preferences", "theme_font_index")
	if index == 1 or config.has_section_key("preferences", "theme_font_name"):
		return
	var names := PackedStringArray()
	for font in Global.loaded_fonts:
		if font != BUNDLED_FONT and font != JAPANESE_FONT:
			names.append(font.get_font_name())
	if index >= names.size():
		# The list did not contain the same name more than once.
		names = Global.get_available_font_names()
		for font: Font in [BUNDLED_FONT, JAPANESE_FONT]:
			names.remove_at(names.find(font.get_font_name()))
	if index >= 0 and index < names.size():
		config.set_value("preferences", "theme_font_name", names[index])
