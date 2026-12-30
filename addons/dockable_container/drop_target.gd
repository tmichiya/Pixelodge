extends RefCounted
## The place where a dragged panel would be dropped.

## The new place is a column if it goes from the top to the bottom, see [code]columns.gd[/code].
enum Kind { HOME, TAB, SPLIT, WINDOW, COLUMN }

## Panels are placed beside all others near the edges of the whole area.
const OUTER_EDGE_SIZE := 12.0

## A panel can be placed beside another one near the edges, in this part of its size.
const EDGE_RATIO := 0.25
const MAX_EDGE_SIZE := 64.0
## The same for the canvas, where panels can also be dropped to get their own window.
const MAX_CANVAS_EDGE_SIZE := 40.0

var kind: Kind
var rect: Rect2
var leaf: DockableLayoutPanel
## The part of the layout that the panel is placed beside.
var node: DockableLayoutNode
var margin := -1
## The position of the border between the panel and [member node].
var percent := 0.5
## The columns with their new widths, if this is one of them.
var columns: Array = []


func _init(new_kind: Kind, new_rect: Rect2, new_leaf: DockableLayoutPanel = null) -> void:
	kind = new_kind
	rect = new_rect
	leaf = new_leaf


## Returns the side of [param area] that is near [param point], as a value of
## the margins of [method DockableLayout.split_with_node], or -1.
static func find_edge(area: Rect2, point: Vector2, max_edge_size := MAX_EDGE_SIZE) -> int:
	var edge_size := (area.size * EDGE_RATIO).minf(max_edge_size)
	var distances: Array[float] = [
		(point.x - area.position.x) / edge_size.x,
		(area.end.x - point.x) / edge_size.x,
		(point.y - area.position.y) / edge_size.y,
		(area.end.y - point.y) / edge_size.y,
	]
	var nearest: float = distances.min()
	return distances.find(nearest) if nearest < 1.0 else -1


## Returns the target beside [param target_node], which has the size [param area].
## The panel gets [param length], but not more than half of the area. If the length is zero,
## the panel is always as small as possible.
static func create_split(
	target_node: DockableLayoutNode, area: Rect2, edge: int, length: float, smallest_length: float
) -> RefCounted:
	var axis := Vector2.AXIS_X if edge < 2 else Vector2.AXIS_Y
	var is_first := edge % 2 == 0
	var shown_length := maxf(minf(length, area.size[axis] * 0.5), smallest_length)
	shown_length = minf(shown_length, area.size[axis])
	var target_rect := area
	target_rect.size[axis] = shown_length
	if not is_first:
		target_rect.position[axis] = area.end[axis] - shown_length
	var target := new(Kind.SPLIT, target_rect)
	target.node = target_node
	target.margin = edge
	var ratio := shown_length / area.size[axis] if length > 0 else 0.0
	target.percent = ratio if is_first else 1.0 - ratio
	return target
