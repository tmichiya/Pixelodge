class_name SaveWarningDialog
extends ConfirmationDialog
## Asks what to do before saving a file loses something.

signal answered(answer: Answer)

enum Answer { CANCEL, SAVE, SAVE_AS_PXO }

const PXO_ACTION := "save_as_pxo"

var _pxo_button: Button


func _init() -> void:
	exclusive = true
	dialog_autowrap = true
	_pxo_button = add_button("Save as .pxo", true, PXO_ACTION)
	confirmed.connect(func(): answered.emit(Answer.SAVE))
	canceled.connect(func(): answered.emit(Answer.CANCEL))
	custom_action.connect(
		func(_action: StringName):
			hide()
			answered.emit(Answer.SAVE_AS_PXO)
	)


## Asks if the file at [param path] should be saved even if it does not contain
## [param losses], and removes [param unread_contents] of the existing file.
func ask_about_losses(
	path: String, losses: PackedStringArray, unread_contents: PackedStringArray
) -> Answer:
	var texts := PackedStringArray()
	if not losses.is_empty():
		texts.append(tr("%s files cannot store:") % ("." + path.get_extension().to_lower()))
		texts.append(_make_list(losses))
	if not unread_contents.is_empty():
		texts.append(tr("Overwriting the file removes what could not be opened:"))
		texts.append(_make_list(unread_contents))
	texts.append(tr("A .pxo file keeps everything that is open."))
	title = path.uri_decode().get_file()
	ok_button_text = "Save anyway"
	_pxo_button.visible = true
	return await _ask("\n".join(texts))


func ask_about_overwriting(path: String) -> Answer:
	title = "Please Confirm..."
	ok_button_text = "Overwrite"
	_pxo_button.visible = false
	return await _ask(tr("File %s already exists. Overwrite?") % path.uri_decode().get_file())


func _make_list(items: PackedStringArray) -> String:
	return "\n".join(Array(items).map(func(item: String) -> String: return "・" + tr(item)))


func _ask(text: String) -> Answer:
	dialog_text = text
	size = Vector2i(420, 0)
	Global.dialog_open(true)
	popup_centered_clamped()
	var answer: Answer = await answered
	Global.dialog_open(false)
	# Another dialog cannot be opened before this one is closed.
	await get_tree().process_frame
	return answer
