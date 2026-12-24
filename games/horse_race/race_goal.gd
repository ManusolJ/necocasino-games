@tool
class_name RaceGoal
extends Node2D
## What the horses run to: the first to touch it wins. Its art goes under this node, and `color` can
## then be transparent.

@export_range(10.0, 200.0, 1.0) var radius: float = 44.0:
	set(value):
		radius = value
		queue_redraw()
@export var color: Color = Color("#ffd35c"):
	set(value):
		color = value
		queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius, color, true, -1.0, true)
