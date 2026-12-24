@tool
extends Control
## The desert at sunset where the duels are, with a sun that has ears. The same in light and dark. A
## tool script, so the editor draws it too.

@export var top_color: Color = Color("#3a1f5c")
@export var horizon_color: Color = Color("#f0825a")
@export var sun_color: Color = Color("#ffd98a")
@export var mesa_color: Color = Color("#8a3b52")
@export var ground_color: Color = Color("#c4694a")
@export var ground_end_color: Color = Color("#7a3444")
@export var cactus_color: Color = Color("#4a2440")
## Where the desert meets the sky, from the top.
@export_range(0.3, 0.9, 0.01) var horizon: float = 0.68

## Each mesa's left foot, left shoulder, right shoulder and right foot across, and its height.
var _mesas: Array[Array] = [
	[-0.05, 0.02, 0.13, 0.2, 0.2],
	[0.16, 0.19, 0.25, 0.29, 0.11],
	[0.7, 0.75, 0.83, 0.86, 0.15],
	[0.82, 0.88, 1.02, 1.08, 0.25],
]


func _draw() -> void:
	var line: float = size.y * horizon
	_draw_band(0.0, line, top_color, horizon_color)
	_draw_sun(Vector2(size.x * 0.5, line - size.y * 0.09), size.y * 0.2)
	for mesa: Array in _mesas:
		var top: float = line - size.y * mesa[4]
		var corners: PackedVector2Array = PackedVector2Array(
			[
				Vector2(size.x * mesa[0], line),
				Vector2(size.x * mesa[1], top),
				Vector2(size.x * mesa[2], top),
				Vector2(size.x * mesa[3], line),
			]
		)
		draw_colored_polygon(corners, mesa_color)
	_draw_band(line, size.y, ground_color, ground_end_color)
	_draw_cactus(Vector2(size.x * 0.05, size.y * 0.8), size.y * 0.2)
	_draw_cactus(Vector2(size.x * 0.95, size.y * 0.75), size.y * 0.14)


func _draw_band(top: float, bottom: float, from: Color, to: Color) -> void:
	var corners: PackedVector2Array = PackedVector2Array(
		[Vector2(0.0, top), Vector2(size.x, top), Vector2(size.x, bottom), Vector2(0.0, bottom)]
	)
	draw_polygon(corners, [from, from, to, to])


## Half of it is under the horizon, where the ground hides it.
func _draw_sun(center: Vector2, radius: float) -> void:
	draw_circle(center, radius * 1.35, Color(sun_color, 0.15), true, -1.0, true)
	for side: float in [-1.0, 1.0]:
		var ear: PackedVector2Array = PackedVector2Array(
			[
				center + Vector2(side * 0.98, -0.2) * radius,
				center + Vector2(side * 0.85, -1.35) * radius,
				center + Vector2(side * 0.2, -0.95) * radius,
			]
		)
		draw_colored_polygon(ear, sun_color)
	draw_circle(center, radius, sun_color, true, -1.0, true)


func _draw_cactus(foot: Vector2, height: float) -> void:
	var width: float = height * 0.2
	_draw_limb(foot, foot - Vector2(0.0, height), width)
	for side: float in [-1.0, 1.0]:
		var elbow: Vector2 = foot + Vector2(side * height * 0.3, -height * (0.45 + side * 0.08))
		_draw_limb(Vector2(foot.x, elbow.y), elbow, width * 0.7)
		_draw_limb(elbow, elbow - Vector2(0.0, height * 0.28), width * 0.7)


func _draw_limb(from: Vector2, to: Vector2, width: float) -> void:
	draw_line(from, to, cactus_color, width, true)
	draw_circle(to, width / 2.0, cactus_color, true, -1.0, true)
