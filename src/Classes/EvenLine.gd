class_name EvenLine
extends RefCounted
## Straight lines whose steps all have the same length, which are the only ones that can be drawn
## while [member Tools.straight_line_mode] is enabled.
##
## Their width is a multiple of their height, or the other way around, so the two ends are enough
## to know all of their pixels.


## Returns the ends of the line from [param origin] that ends the nearest to [param dest].
## If [param angle_step] is not zero, its angle is the one that is the nearest to a multiple of it,
## in degrees. The line covers whole blocks if [param edit_unit] is being used.
static func find_ends(
	origin: Vector2i,
	dest: Vector2i,
	angle_step := 0.0,
	edit_unit: EditUnit = null,
	is_centered := false
) -> Array[Vector2i]:
	var slope := Vector2i.ZERO
	if angle_step > 0.0 and origin != dest:
		var vector := Vector2(dest - origin)
		var angle := deg_to_rad(snappedf(rad_to_deg(vector.angle()), angle_step))
		slope = _find_slope(Vector2.RIGHT.rotated(angle).abs())
		dest = origin + Vector2i((Vector2.RIGHT.rotated(angle) * vector.length()).round())
	var block := Rect2i(Vector2i.ZERO, Vector2i.ONE)
	var number := edit_unit.get_active(EditUnit.SHAPE_ACTIONS) if edit_unit else 0
	var has_unit := edit_unit != null and edit_unit.is_active(number)
	if has_unit:
		block = edit_unit.get_block(number)
	# The number of blocks in both directions, including the ones of both ends.
	var direction := Vector2i.ONE
	var count := Vector2i.ONE
	for axis in 2:
		var origin_block := floori(float(origin[axis] - block.position[axis]) / block.size[axis])
		var dest_block := floori(float(dest[axis] - block.position[axis]) / block.size[axis])
		direction[axis] = 1 if dest_block >= origin_block else -1
		count[axis] = absi(dest_block - origin_block) + 1
	if is_centered:
		count = count * 2 - Vector2i.ONE
	count = _find_count(count, block.size, slope, is_centered, has_unit)
	if not has_unit:
		if not is_centered:
			return [origin, origin + (count - Vector2i.ONE) * direction]
		# If the number of pixels is even, the origin is one of the two in the middle.
		var end := count / 2
		return [origin + (end - count + Vector2i.ONE) * direction, origin + end * direction]
	if is_centered:
		count = (count + Vector2i.ONE) / 2
	dest = origin + (count - Vector2i.ONE) * block.size * direction
	if is_centered:
		return edit_unit.expand_line_from_center(origin, dest)
	return edit_unit.expand(origin, dest, true)


## Like [method find_ends], but returns only the second end, and only one that [param is_allowed]
## returns [code]true[/code] for. If there is none, the line is just the pixel at [param origin].
static func find_allowed_end(
	origin: Vector2i, dest: Vector2i, angle_step: float, is_allowed: Callable
) -> Vector2i:
	var best := find_ends(origin, dest, angle_step)[1]
	if is_allowed.call(best):
		return best
	best = origin
	var target := (dest - origin).abs() + Vector2i.ONE
	var direction := Vector2i(1 if dest.x >= origin.x else -1, 1 if dest.y >= origin.y else -1)
	var best_distance := Vector2(dest - origin).length()
	for axis in 2:  # The axis of the longer side.
		var other := 1 - axis
		for i in ceili(best_distance) * 2 + 1:
			# The numbers of the shorter side, starting with the nearest ones.
			@warning_ignore("integer_division")
			var change := (i + 1) / 2 * (1 if i % 2 else -1)
			if absi(change) >= best_distance:
				break
			var short_count := target[other] + change
			if short_count < 1:
				continue
			for run_change: int in [-1, 1]:
				# The length of the steps, which gets further away from the target.
				@warning_ignore("integer_division")
				var run := target[axis] / short_count + maxi(run_change, 0)
				while run >= 1:
					var count := Vector2i.ONE * short_count
					count[axis] = run * short_count
					var distance := Vector2(count - target).length()
					if distance >= best_distance:
						break
					var end := origin + (count - Vector2i.ONE) * direction
					if (short_count == 1 or _has_angle(run, angle_step)) and is_allowed.call(end):
						best_distance = distance
						best = end
						break
					run += run_change
	return best


## Returns the pixels of the line between the ends that [method find_ends] has returned.
static func get_points(start: Vector2i, end: Vector2i) -> Array[Vector2i]:
	var size := (end - start).abs() + Vector2i.ONE
	var direction := Vector2i(signi(end.x - start.x), signi(end.y - start.y))
	var length := maxi(size.x, size.y)
	var points: Array[Vector2i] = []
	for i in length:
		@warning_ignore("integer_division")
		var offset := Vector2i(i * size.x / length, i * size.y / length)
		points.append(start + offset * direction)
	return points


## Returns the angle of the line in degrees, which only depends on the length of its steps.
static func get_angle(start: Vector2i, end: Vector2i) -> float:
	var size := (end - start).abs() + Vector2i.ONE
	var direction := Vector2(signi(end.x - start.x), signi(end.y - start.y))
	return fposmod(rad_to_deg(-(Vector2(size) * direction).angle()), 360.0)


## Returns the width and the height of a step with the angle of [param direction].
## One of them is zero if the line is horizontal or vertical.
static func _find_slope(direction: Vector2) -> Vector2i:
	if direction.x < direction.y:
		var slope := _find_slope(Vector2(direction.y, direction.x))
		return Vector2i(slope.y, slope.x)
	if is_zero_approx(direction.y):
		return Vector2i(1, 0)
	return Vector2i(roundi(direction.x / direction.y), 1)


## Returns whether steps with this length are the ones of a multiple of [param angle_step].
static func _has_angle(run: int, angle_step: float) -> bool:
	if angle_step <= 0.0:
		return true
	var angle := snappedf(rad_to_deg(Vector2(run, 1).angle()), angle_step)
	return _find_slope(Vector2.RIGHT.rotated(deg_to_rad(angle))) == Vector2i(run, 1)


## Returns the number of blocks that is the nearest to [param target] and makes the line even.
static func _find_count(
	target: Vector2i, block: Vector2i, slope: Vector2i, is_centered: bool, has_unit: bool
) -> Vector2i:
	var best := Vector2i.ZERO
	var best_distance := INF
	# The axis of the longer side, starting with the one that is longer now.
	var longer := Vector2i.AXIS_X if target.x * block.x >= target.y * block.y else Vector2i.AXIS_Y
	for axis: int in [longer, 1 - longer]:
		if slope != Vector2i.ZERO and slope[axis] < slope[1 - axis]:
			continue
		var run := slope[axis] if slope[1 - axis] > 0 else 0
		var is_level := slope != Vector2i.ZERO and run == 0
		var other := 1 - axis
		for i in (target[other] + block[axis] * 2) * 2 + 1:
			# The numbers of the shorter side, starting with the nearest ones.
			@warning_ignore("integer_division")
			var change := (i + 1) / 2 * (1 if i % 2 else -1)
			if absi(change) * block[other] > best_distance:
				break
			var short_count := target[other] + change
			if short_count < 1 or is_level and short_count > 1:
				continue
			for long_count in _get_long_counts(
				target[axis], short_count, Vector2i(block[axis], block[other]), run
			):
				if is_centered and not _can_center(long_count, short_count, has_unit):
					continue
				var count := Vector2i.ONE * short_count
				count[axis] = long_count
				var distance := Vector2((count - target) * block).length()
				if distance < best_distance:
					best_distance = distance
					best = count
	if best == Vector2i.ZERO:  # The blocks can not have this angle.
		return _find_count(target, block, Vector2i.ZERO, is_centered, has_unit)
	return best


## Returns the numbers of blocks of the longer side near [param target] that fit to
## [param short_count]. The x axis of [param block] is the one of the longer side.
static func _get_long_counts(
	target: int, short_count: int, block: Vector2i, run: int
) -> Array[int]:
	var height := short_count * block.y
	if run > 0:
		return [run * height / block.x] if run * height % block.x == 0 else [] as Array[int]
	if short_count == 1:  # The line is level.
		return [target, target + 1]
	# The width has to be a multiple of both the height and the block.
	var step := height / _get_common_divisor(height, block.x)
	var counts: Array[int] = []
	@warning_ignore("integer_division")
	var nearest := target / step
	for i in range(maxi(nearest - 1, 1), nearest + 3):
		counts.append(i * step)
	return counts


## Blocks can only be around the first one if their numbers are odd. Without blocks, the center
## of a line with an even number of pixels can be half a pixel away, but only if its steps
## have an even length, because there would not be any lines like this otherwise.
static func _can_center(long_count: int, short_count: int, has_unit: bool) -> bool:
	if long_count % 2 == 1 and short_count % 2 == 1:
		return true
	@warning_ignore("integer_division")
	return not has_unit and short_count > 1 and long_count / short_count % 2 == 0


static func _get_common_divisor(a: int, b: int) -> int:
	while b > 0:
		var rest := a % b
		a = b
		b = rest
	return a
