@tool
extends Control
## The night the platform floats in, with a moon that has ears. The same in light and dark. A tool
## script, so the editor draws it too.

@export var top_color: Color = Color("#1a1038")
@export var bottom_color: Color = Color("#6b2a58")
@export var moon_color: Color = Color("#ffe9b0")
@export var star_color: Color = Color("#fff6dc")
@export_range(0, 200) var stars: int = 60


func _draw() -> void:
	var corners: PackedVector2Array = PackedVector2Array(
		[Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)]
	)
	draw_polygon(corners, [top_color, top_color, bottom_color, bottom_color])

	# The same stars every time, wherever the edges are.
	var dice: RandomNumberGenerator = RandomNumberGenerator.new()
	dice.seed = 9
	for index: int in stars:
		var place: Vector2 = Vector2(dice.randf(), dice.randf()) * size
		var radius: float = dice.randf_range(0.5, 1.4)
		draw_circle(place, radius, Color(star_color, dice.randf_range(0.3, 0.9)))

	_draw_moon(Vector2(size.x * 0.84, size.y * 0.2), size.y * 0.11)


func _draw_moon(center: Vector2, radius: float) -> void:
	draw_circle(center, radius * 1.5, Color(moon_color, 0.08), true, -1.0, true)
	for side: float in [-1.0, 1.0]:
		var ear: PackedVector2Array = PackedVector2Array(
			[
				center + Vector2(side * 0.98, -0.2) * radius,
				center + Vector2(side * 0.85, -1.35) * radius,
				center + Vector2(side * 0.2, -0.95) * radius,
			]
		)
		draw_colored_polygon(ear, moon_color)
	draw_circle(center, radius, moon_color, true, -1.0, true)
