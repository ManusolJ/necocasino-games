class_name Flame
extends Node2D
## What comes out of the rocket, downwards from the origin, in the pixels of its picture.

@export var outer_color: Color = Color("#ff7a2e")
@export var inner_color: Color = Color("#fff0a8")
@export var width: float = 22.0
@export var length: float = 34.0

## How hard the engine is pushing. 1 is as it leaves the ground.
var power: float = 1.0

var _time: float = 0.0


func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()


func _draw() -> void:
	var flicker: float = 1.0 + 0.16 * sin(_time * 47.0) + 0.1 * sin(_time * 31.0)
	_draw_tongue(width, length * power * flicker, outer_color)
	_draw_tongue(width * 0.55, length * power * flicker * 0.6, inner_color)


func _draw_tongue(wide: float, long: float, color: Color) -> void:
	var half: float = wide / 2.0
	var tongue: PackedVector2Array = PackedVector2Array(
		[
			Vector2(-half, 0.0),
			Vector2(half, 0.0),
			Vector2(half * 0.9, long * 0.35),
			Vector2(half * 0.4, long * 0.7),
			Vector2(0.0, long),
			Vector2(-half * 0.4, long * 0.7),
			Vector2(-half * 0.9, long * 0.35),
		]
	)
	draw_colored_polygon(tongue, color)
