@tool
extends Control
## The curtain behind the dealer. It is dark in both themes, for her and the table to stand out. A
## tool script, so the editor draws it too.

@export var light_color: Color = Color("#4a141d")
## In the folds.
@export var dark_color: Color = Color("#2c0b11")
## Of each fold.
@export_range(8.0, 100.0, 1.0) var fold_width: float = 30.0


func _draw() -> void:
	var count: int = maxi(ceili(size.x / fold_width), 1)
	var width: float = size.x / count
	for index: int in count:
		var left: float = index * width
		var corners: PackedVector2Array = [
			Vector2(left, 0.0),
			Vector2(left + width, 0.0),
			Vector2(left + width, size.y),
			Vector2(left, size.y),
		]
		draw_polygon(corners, [light_color, dark_color, dark_color, light_color])
