class_name Racer
extends Node2D
## A horse on the track. The node is her middle. For now she is a disc with her number.

## The horses, in the server's order.
const COLORS: Array[Color] = [
	Color("#f0403c"),
	Color("#4c7cf4"),
	Color("#ffd35c"),
	Color("#58c848"),
	Color("#a45cf0"),
	Color("#eef0ff"),
]
## What each one is called in the messages, with "el" before it.
const NAMES: Array[String] = ["rojo", "azul", "amarillo", "verde", "morado", "blanco"]
const OUTLINE: Color = Color("#1a1038")

## Which of them she is.
var horse: int = 0
## Points at her, for the player to find the one they bet on.
var is_marked: bool = false:
	set(value):
		is_marked = value
		queue_redraw()

## Who has bet on her, over her head. Only in a race with friends.
var caption: String = "":
	set(value):
		caption = value
		_caption.text = value

var _radius: float = 0.0
var _color: Color = Color.WHITE

@onready var _number: Label = %Number
@onready var _caption: Label = %Caption


func _draw() -> void:
	draw_circle(Vector2.ZERO, _radius, OUTLINE, true, -1.0, true)
	draw_circle(Vector2.ZERO, _radius * 0.86, _color, true, -1.0, true)
	if is_marked:
		var arrow: PackedVector2Array = [Vector2(0, -1.15), Vector2(-0.6, -2.0), Vector2(0.6, -2.0)]
		for index: int in arrow.size():
			arrow[index] *= _radius
		draw_colored_polygon(arrow, _color)
		arrow.append(arrow[0])
		draw_polyline(arrow, OUTLINE, _radius * 0.14, true)


## Turns her into that horse. The number is for whoever can't tell the colours apart.
func dress(new_horse: int, radius: float) -> void:
	horse = new_horse
	_radius = radius
	_color = COLORS[horse]
	_number.text = str(horse + 1)
	queue_redraw()
