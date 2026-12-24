class_name Aura
extends Node2D
## Sparks that run into a duelist who is charging. Drawn in the pixels of her picture: she scales
## it.

@export var color: Color = Color("#ffe27a")
@export_range(1, 60) var sparks: int = 18
@export_range(10.0, 80.0, 1.0) var radius: float = 36.0
## Trips from the edge to her, per second.
@export_range(0.1, 10.0, 0.1) var speed: float = 1.8

var _time: float = 0.0


func _process(delta: float) -> void:
	if visible:
		_time += delta
		queue_redraw()


func _draw() -> void:
	draw_circle(Vector2.ZERO, radius * 0.7, Color(color, 0.12 + 0.06 * sin(_time * 20.0)))
	for index: int in sparks:
		# Each one from its own side and at its own moment.
		var way: Vector2 = Vector2.from_angle(index * 2.4)
		var trip: float = fmod(_time * speed + index * 0.37, 1.0)
		var place: Vector2 = way * radius * (1.0 - trip)
		draw_line(place, place + way * 7.0 * (1.0 - trip * 0.5), Color(color, trip), 1.2)
