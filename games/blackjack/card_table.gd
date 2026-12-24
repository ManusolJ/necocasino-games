@tool
extends Control
## The table the cards lie on, seen from the player's seat: its far edge curves away, and hides the
## legs of whoever stands behind it. The top of the node is the farthest point of that edge.
##
## Its felt is the theme's, so it goes on under the messages and follows light and dark. A tool
## script, so the editor draws it too.

const POINTS: int = 48

## How much lower the edge is at the sides.
@export_range(0.0, 60.0, 1.0) var curve_depth: float = 12.0
@export_range(0.0, 30.0, 1.0) var rim_width: float = 9.0
@export_range(0.0, 10.0, 0.5) var trim_width: float = 2.0
## Of the wood around the felt, the same in light and dark.
@export var rim_color: Color = Color("#4a2a1a")


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		queue_redraw()


func _draw() -> void:
	var felt: Color = (get_theme_stylebox("panel", "Table") as StyleBoxFlat).bg_color
	var trim: Color = (get_theme_stylebox("panel", "Handle") as StyleBoxFlat).border_color
	var edge: PackedVector2Array = _get_edge(rim_width / 2.0)
	var top: PackedVector2Array = edge.duplicate()
	top.append(size)
	top.append(Vector2(0.0, size.y))
	draw_colored_polygon(top, felt)
	draw_polyline(_get_edge(rim_width), felt.darkened(0.2), rim_width, true)
	draw_polyline(edge, rim_color, rim_width, true)
	draw_polyline(_get_edge(rim_width), trim, trim_width, true)


## The far edge, `down` lower. It goes a little past the sides, to hide the ends of the lines.
func _get_edge(down: float) -> PackedVector2Array:
	var edge: PackedVector2Array = PackedVector2Array()
	for index: int in POINTS + 1:
		var across: float = lerpf(-1.02, 1.02, float(index) / POINTS)
		edge.append(Vector2((across + 1.0) / 2.0 * size.x, across * across * curve_depth + down))

	return edge
