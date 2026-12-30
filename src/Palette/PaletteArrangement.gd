class_name PaletteArrangement
extends RefCounted
## Calculates where the colors of a palette end up when some of them are dragged to other swatches.

## [constant Mode.MOVE]: Exchange places with the colors that are already there.[br]
## [constant Mode.COPY]: Replace the colors that are already there.[br]
## [constant Mode.INSERT]: Push the colors that are already there to the side.
enum Mode { MOVE, COPY, INSERT }

## The old index of the color of every swatch that is not empty.
var slots: Dictionary[int, int] = {}
## The swatches where the dragged colors end up.
var targets := PackedInt32Array()


## [param indices] are the dragged swatches, and [param source] is the one below the mouse,
## which gets dropped on [param target]. The others keep their distance to it.
func _init(
	palette: Palette, indices: PackedInt32Array, source: int, target: int, mode: Mode
) -> void:
	for i in palette.colors:
		slots[i] = i
	var sources: Array[int] = []
	for i in indices:
		if slots.has(i):
			sources.append(i)
	sources.sort()
	if sources.is_empty():
		return
	if mode == Mode.INSERT:
		_insert(sources, source, target)
		return
	# Colors can't be moved above the first row.
	var offset := maxi(target - source, -sources[0])
	for i in sources:
		targets.append(i + offset)
	if mode == Mode.MOVE:
		_exchange(sources)
	else:
		for i in sources.size():
			slots[targets[i]] = sources[i]


## Returns the contents of the palette after the change.
func get_result(palette: Palette) -> PaletteColorTools.Result:
	var result := PaletteEditor.create_result(palette)
	result.colors.clear()
	for new_index in slots:
		var old_index := slots[new_index]
		result.colors[new_index] = Palette.PaletteColor.new(
			palette.colors[old_index].color, new_index
		)
		if new_index == old_index and not new_index in targets:
			result.colors[new_index].registered_order = palette.colors[old_index].registered_order
		# The original of a copied color stays where it is.
		if new_index == old_index or not slots.get(old_index, -1) == old_index:
			result.move_index(old_index, new_index)
	result.fit_height()
	return result


func _exchange(sources: Array[int]) -> void:
	var displaced: Array[int] = []
	for i in targets:
		if slots.has(i) and not i in sources:
			displaced.append(i)
	for i in sources + displaced:
		slots.erase(i)
	for i in sources.size():
		slots[targets[i]] = sources[i]
	# Every dragged color outside of the targets has left an empty swatch.
	var vacated := sources.filter(func(i: int): return not i in targets)
	for i in displaced.size():
		slots[vacated[i]] = displaced[i]


func _insert(sources: Array[int], source: int, target: int) -> void:
	for i in sources:
		slots.erase(i)
	var empty_before := 0
	for i in target + 1:
		if not slots.has(i):
			empty_before += 1
	# Fill the places that the dragged colors have left, if possible.
	if source < target and empty_before >= sources.size():
		for i in sources.size():
			_push(sources[-1 - i], target - i, -1)
			targets.append(target - i)
		targets.reverse()
	else:
		for i in sources.size():
			_push(sources[i], target + i, 1)
			targets.append(target + i)


## Places a color, and moves the others in [param direction] until there is an empty swatch.
func _push(color: int, index: int, direction: int) -> void:
	while slots.has(index):
		var pushed := slots[index]
		slots[index] = color
		color = pushed
		index += direction
	slots[index] = color
