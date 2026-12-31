class_name RegisteredColors
extends RefCounted
## Calculates where the colors go that are registered automatically, see [ColorRegistration].
##
## They are only placed in the rows in which there are no colors of the user, from the first one on.
## The colors of the user never move.

enum Sort { OFF, HUE, LIGHTNESS, SATURATION }

## In indexed mode, only the first swatches can be used by the images.
const MAX_INDEXED_COLORS := 255
const HUE_GROUPS := 12
## Colors whose channels differ less than this are treated as grays.
const GRAY_LIMIT := 0.06


## A color together with where it is now, and with the values that it is sorted by.
class Entry:
	var color: Color
	var order := 0
	var index := -1
	var keys := []

	func _init(palette_color: Palette.PaletteColor, sort: Sort) -> void:
		color = palette_color.color
		order = palette_color.registered_order
		index = palette_color.index
		var lightness := snappedf(color.ok_hsl_l, 0.0001)
		match sort:
			Sort.HUE:
				keys = [_get_hue_group(), lightness]
			Sort.LIGHTNESS:
				keys = [lightness]
			Sort.SATURATION:
				keys = [0.0 if _is_gray() else snappedf(color.ok_hsl_s, 0.0001), lightness]
		keys.append(order)

	func _is_gray() -> bool:
		var greatest := maxf(color.r, maxf(color.g, color.b))
		return greatest - minf(color.r, minf(color.g, color.b)) < GRAY_LIMIT

	## Red is in the middle of the first group. The grays come last.
	func _get_hue_group() -> int:
		return HUE_GROUPS if _is_gray() else roundi(color.h * HUE_GROUPS) % HUE_GROUPS

	func is_before(other: Entry) -> bool:
		for i in keys.size():
			if keys[i] != other.keys[i]:
				return keys[i] < other.keys[i]
		return false


## Adds [param new_colors] to [param contents] and sorts all of the registered colors.
## If [param can_move] is [code]false[/code], the ones that already exist stay where they are.
## Returns the new index of every color that has moved. The colors that would be at
## [param max_count] or after it are not added.
static func arrange(
	contents: PaletteColorTools.Result,
	new_colors: PackedColorArray,
	sort: Sort,
	can_move := true,
	max_count := Vector2i.MAX.x
) -> Dictionary[int, int]:
	var old_colors := contents.colors
	var next_order := 1
	for index in old_colors:
		next_order = maxi(next_order, old_colors[index].registered_order + 1)
	var entries: Array[Entry] = []
	var used_rows: Dictionary[int, bool] = {}
	for index in old_colors:
		if old_colors[index].registered_order > 0:
			entries.append(Entry.new(old_colors[index], sort))
		else:
			@warning_ignore("integer_division")
			used_rows[index / contents.width] = true
	for i in new_colors.size():
		var new_color := Palette.PaletteColor.new(new_colors[i], -1, next_order + i)
		entries.append(Entry.new(new_color, sort))
	var free_indices := _get_free_indices(entries.size(), contents.width, used_rows)
	if not can_move or (not entries.is_empty() and free_indices[-1] >= max_count):
		_add_without_moving(contents, entries, used_rows, max_count)
		return {}
	entries.sort_custom(func(a: Entry, b: Entry) -> bool: return a.is_before(b))
	for entry in entries:
		old_colors.erase(entry.index)
	var moves: Dictionary[int, int] = {}
	for i in entries.size():
		var index := free_indices[i]
		old_colors[index] = Palette.PaletteColor.new(entries[i].color, index, entries[i].order)
		if entries[i].index != -1 and entries[i].index != index:
			moves[entries[i].index] = index
			contents.move_index(entries[i].index, index)
	contents.fit_added_rows()
	return moves


static func _get_free_indices(
	count: int, width: int, used_rows: Dictionary[int, bool]
) -> PackedInt32Array:
	var indices := PackedInt32Array()
	var row := 0
	while indices.size() < count:
		if not used_rows.has(row):
			indices.append_array(range(row * width, (row + 1) * width))
		row += 1
	indices.resize(count)
	return indices


static func _add_without_moving(
	contents: PaletteColorTools.Result,
	entries: Array[Entry],
	used_rows: Dictionary[int, bool],
	max_count: int
) -> void:
	for entry in entries:
		if entry.index != -1:
			continue
		var index := 0
		@warning_ignore("integer_division")
		while contents.colors.has(index) or used_rows.has(index / contents.width):
			index += 1
		if index >= max_count:  # All rows are used, so look for a single empty swatch.
			index = 0
			while contents.colors.has(index):
				index += 1
			if index >= max_count:
				return
		contents.colors[index] = Palette.PaletteColor.new(entry.color, index, entry.order)
	contents.fit_added_rows()
