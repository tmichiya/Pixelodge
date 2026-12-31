class_name ContextText
## Translates words that need another translation in some places, such as "Add",
## which is both a button and a blend mode.

const BLEND_MODE := &"Blend mode"
const TOOL := &"Tool"


## Languages without a translation for the [param context] use the general one.
static func translate(text: String, context: StringName) -> String:
	var translated := TranslationServer.translate(text, context)
	return TranslationServer.translate(text) if translated == text else translated
