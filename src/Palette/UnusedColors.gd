class_name UnusedColors
extends RefCounted
## Finds the registered colors that no image uses any more, see [ColorRegistration].
##
## Hidden layers, all of the frames, the tiles, and the other image assets of the file count too.

var _palette: Palette
var _is_indexed := false
var _images: Array[Source] = []
var _changes: Array[ColorRegistration.ImageChange] = []
## The colors that are still searched, by their index in the palette. The values are the numbers
## that they have in the image data.
var _searched: Dictionary[int, int] = {}
var _mutex := Mutex.new()


## Copies of the contents of an image, which can be read in a thread.
class Source:
	var pixels: ColorRegistration.Pixels
	## The numbers of the colors in indexed mode, or else it is empty.
	var indices := PackedByteArray()

	func get_pixel_count() -> int:
		return pixels.size.x * pixels.size.y


## If [param checks_all] is [code]false[/code], only the colors that [param changes] have removed
## from an image are searched. All of the others have been found before.
func _init(
	project: Project,
	palette: Palette,
	changes: Array[ColorRegistration.ImageChange],
	checks_all: bool
) -> void:
	_palette = palette
	_is_indexed = project.is_indexed()
	for index in palette.colors:
		var palette_color := palette.colors[index]
		if palette_color.registered_order > 0 and index != palette.transparent_index:
			_searched[index] = PaletteColorTools.get_stored_color(palette_color.color)
	if not checks_all:
		_changes = changes
	if _searched.is_empty() or _keeps_everything(project):
		_searched.clear()
		return
	for asset in project.file.assets:
		_add_images(asset)


## In indexed mode, the undo history of another image asset can bring back the number of a color
## that this one has removed.
func _keeps_everything(project: Project) -> bool:
	return project.file.assets.any(
		func(asset: Project) -> bool:
			if asset == project or not asset.is_indexed():
				return false
			return asset.undo_redo.has_undo() or asset.undo_redo.has_redo()
	)


func _add_images(asset: Project) -> void:
	var is_indexed := asset.is_indexed()
	for image in PaletteColorTools.get_images(asset, _palette if is_indexed else null):
		if image.is_empty():
			continue
		var source := Source.new()
		source.pixels = ColorRegistration.Pixels.new(image)
		if is_indexed:
			source.indices = image.indices_image.get_data()
		_images.append(source)
	for tileset in asset.tilesets:
		for tile in tileset.tiles:
			if not tile.image.is_empty():
				var source := Source.new()
				source.pixels = ColorRegistration.Pixels.new(tile.image)
				_images.append(source)


## Returns the indices of the colors that are not used. Large images are searched in threads,
## without blocking the interface.
func find(tree: SceneTree) -> PackedInt32Array:
	if not _changes.is_empty():
		var count := 0
		for change in _changes:
			count += change.after.size.x * change.after.size.y
		var lost: Dictionary[int, bool] = {}
		await _run(
			tree, func(i: int) -> void: _find_lost(_changes[i], lost), _changes.size(), count
		)
		for index: int in _searched.keys():
			if not lost.has(index):
				_searched.erase(index)
	if not _searched.is_empty():
		var count := 0
		for image in _images:
			count += image.get_pixel_count()
		await _run(tree, _search_image, _images.size(), count)
	return PackedInt32Array(_searched.keys())


func _run(tree: SceneTree, function: Callable, count: int, pixel_count: int) -> void:
	if pixel_count <= ColorRegistration.MAX_IMMEDIATE_PIXELS:
		for i in count:
			function.call(i)
		return
	var task := WorkerThreadPool.add_group_task(function, count)
	while not WorkerThreadPool.is_group_task_completed(task):
		await tree.process_frame
	WorkerThreadPool.wait_for_group_task_completion(task)


## Looks for the colors that the image had before the change, but does not have any more.
func _find_lost(change: ColorRegistration.ImageChange, lost: Dictionary[int, bool]) -> void:
	if change.before == null:
		return
	var before := change.before.get_colors()
	var after := change.after.get_colors()
	for index in _searched:  # Nothing gets removed from it during this step.
		var color := _searched[index]
		if not after.has(color) and before.has(color):
			_mutex.lock()
			lost[index] = true
			_mutex.unlock()


func _search_image(image_index: int) -> void:
	var image := _images[image_index]
	_mutex.lock()
	var searched := _searched.duplicate()
	_mutex.unlock()
	if searched.is_empty():
		return
	var colors := PackedInt32Array()
	if image.indices.is_empty():
		colors = image.pixels.get_colors()
	for index in searched:
		var is_used := false
		if image.indices.is_empty():
			is_used = colors.has(searched[index])
		elif index < 255:
			is_used = image.indices.has(index + 1)
		if is_used:
			_mutex.lock()
			_searched.erase(index)
			_mutex.unlock()
