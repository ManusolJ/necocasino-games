@tool
class_name RocketSky
extends Control
## All the way from the ground to the moon, which has ears. `climb` says how much of it is done, and
## the ground, the clouds, the stars and the moon follow. The same in light and dark. A tool script,
## so the editor draws it too.

## From 0, on the ground, to 1, at the moon.
@export_range(0.0, 1.0, 0.001) var climb: float = 0.0:
	set(value):
		climb = value
		queue_redraw()
## From 0 to 1, how much the moon's own ground has come up.
@export_range(0.0, 1.0, 0.01) var landing: float = 0.0:
	set(value):
		landing = value
		queue_redraw()
## Nothing goes past, for the players who asked for less motion.
@export var is_still: bool = false
## The colours at the top and at the bottom, on the way up.
@export var top_colors: Gradient
@export var bottom_colors: Gradient
@export var hill_color: Color = Color("#4f9e5b")
@export var pad_color: Color = Color("#5a5470")
@export var cloud_color: Color = Color("#ffffff")
@export var star_color: Color = Color("#fff6dc")
@export var moon_color: Color = Color("#ffe9b0")
@export var crater_color: Color = Color("#e3c27e")
## How many stages high the whole trip is.
@export_range(1.0, 100.0, 1.0) var stages: float = 26.0
@export_range(0, 60) var clouds: int = 16
@export_range(0, 200) var stars: int = 70


func _draw() -> void:
	var top: Color = top_colors.sample(climb)
	var bottom: Color = bottom_colors.sample(climb)
	var corners: PackedVector2Array = PackedVector2Array(
		[Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)]
	)
	draw_polygon(corners, [top, top, bottom, bottom])

	_draw_stars()
	_draw_moon()
	if not is_still:
		_draw_clouds()
	_draw_ground()
	if landing > 0.0:
		_draw_moon_ground()


## The higher, the more there are to see. They are far: they hardly move.
func _draw_stars() -> void:
	var light: float = smoothstep(0.15, 0.5, climb)
	if light == 0.0:
		return

	# The same stars every time, wherever the edges are.
	var dice: RandomNumberGenerator = RandomNumberGenerator.new()
	dice.seed = 9
	var slide: float = 0.0 if is_still else climb * 1.5
	for index: int in stars:
		var place: Vector2 = Vector2(dice.randf(), fmod(dice.randf() + slide, 1.0)) * size
		var radius: float = dice.randf_range(0.5, 1.5)
		draw_circle(place, radius, Color(star_color, light * dice.randf_range(0.3, 0.95)))


func _draw_moon() -> void:
	var near: float = smoothstep(0.3, 1.0, climb)
	if near == 0.0 or landing == 1.0:
		return

	var radius: float = size.y * lerpf(0.07, 0.2, near)
	var center: Vector2 = Vector2(size.x * 0.84, lerpf(-radius * 2.0, size.y * 0.3, near))
	draw_circle(center, radius * 1.4, Color(moon_color, 0.1), true, -1.0, true)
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
	draw_circle(center + Vector2(-0.35, 0.3) * radius, radius * 0.2, crater_color, true, -1.0, true)
	draw_circle(center + Vector2(0.4, -0.2) * radius, radius * 0.13, crater_color, true, -1.0, true)


## They go past in the first part of the trip.
func _draw_clouds() -> void:
	var dice: RandomNumberGenerator = RandomNumberGenerator.new()
	dice.seed = 4
	for index: int in clouds:
		var place: Vector2 = Vector2(dice.randf() * size.x, size.y * 0.3)
		place.y += (climb * stages - index * 0.75) * size.y * dice.randf_range(0.9, 1.1)
		var width: float = size.y * dice.randf_range(0.1, 0.2)
		if place.y < -width or place.y > size.y + width:
			continue
		var color: Color = Color(cloud_color, 0.75)
		draw_circle(place, width * 0.5, color, true, -1.0, true)
		draw_circle(place + Vector2(-0.6, 0.12) * width, width * 0.36, color, true, -1.0, true)
		draw_circle(place + Vector2(0.62, 0.1) * width, width * 0.4, color, true, -1.0, true)


func _draw_ground() -> void:
	var fallen: float = climb * stages * size.y
	if is_still and climb > 0.0 or fallen > size.y:
		return

	var line: float = size.y * 0.9 + fallen
	# Where each one is, how wide and how tall.
	var hills: Array[Vector3] = [
		Vector3(0.1, 0.5, 0.16), Vector3(0.9, 0.6, 0.22), Vector3(0.5, 0.9, 0.08)
	]
	for hill: Vector3 in hills:
		var points: PackedVector2Array = PackedVector2Array()
		for step: int in 25:
			var angle: float = PI * step / 24.0
			var across: float = hill.x * size.x - cos(angle) * hill.y * size.x * 0.5
			points.append(Vector2(across, line - sin(angle) * hill.z * size.y))
		draw_colored_polygon(points, hill_color.darkened(0.25 - hill.z))
	draw_rect(Rect2(0.0, line, size.x, size.y), hill_color.darkened(0.3))
	draw_rect(Rect2(size.x * 0.5 - size.y * 0.3, line, size.y * 0.6, size.y * 0.05), pad_color)


## Where the ones who get there land.
func _draw_moon_ground() -> void:
	var line: float = size.y * lerpf(1.1, 0.82, landing)
	var points: PackedVector2Array = PackedVector2Array(
		[Vector2(size.x, size.y * 1.3), Vector2(0.0, size.y * 1.3)]
	)
	for step: int in 25:
		var across: float = step / 24.0
		points.append(Vector2(across * size.x, line - sin(across * PI) * size.y * 0.04))
	draw_colored_polygon(points, moon_color)
	for crater: Vector2 in [Vector2(0.12, 0.09), Vector2(0.52, 0.13), Vector2(0.88, 0.07)]:
		var center: Vector2 = Vector2(crater.x * size.x, line + crater.y * size.y)
		draw_set_transform(center, 0.0, Vector2(1.0, 0.35))
		draw_circle(Vector2.ZERO, size.y * 0.09, crater_color, true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
