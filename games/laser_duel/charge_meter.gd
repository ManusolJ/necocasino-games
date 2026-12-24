@tool
class_name ChargeMeter
extends Node2D
## How many charges a duelist has: a row of lightning bolts. When she has them all they turn red, as
## her next shot goes through a shield.

@export_range(0, 10) var count: int = 1:
	set(value):
		count = value
		queue_redraw()
@export_range(1, 10) var most: int = 3:
	set(value):
		most = value
		queue_redraw()
@export var bolt_size: float = 16.0
@export var gap: float = 5.0
@export var full_color: Color = Color("#ffd35c")
@export var blast_color: Color = Color("#ff5a4a")
@export var empty_color: Color = Color("#1a1038a0")
@export var edge_color: Color = Color("#1a1038")

## A bolt in a square of 1×1 around the origin.
var _bolt: PackedVector2Array = PackedVector2Array(
	[
		Vector2(0.12, -0.5),
		Vector2(-0.32, 0.08),
		Vector2(-0.04, 0.08),
		Vector2(-0.12, 0.5),
		Vector2(0.32, -0.1),
		Vector2(0.04, -0.1),
	]
)


func _draw() -> void:
	var step: float = bolt_size + gap
	for index: int in most:
		var center: Vector2 = Vector2((index - (most - 1) / 2.0) * step, 0.0)
		var shape: PackedVector2Array = Transform2D(0.0, center) * _scale_bolt(bolt_size)
		var color: Color = blast_color if count == most else full_color
		var outline: PackedVector2Array = shape.duplicate()
		outline.append(shape[0])
		draw_polyline(outline, edge_color, 4.0, true)
		draw_colored_polygon(shape, color if index < count else empty_color)
		if index >= count:
			draw_polyline(outline, Color(full_color, 0.9), 1.0, true)


func _scale_bolt(factor: float) -> PackedVector2Array:
	return Transform2D(0.0, Vector2(factor, factor), 0.0, Vector2.ZERO) * _bolt
