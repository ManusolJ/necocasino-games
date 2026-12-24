class_name Racer
extends Node2D
## A horse on the track, who is a Neco-Arc with her hair in her colour. The node is her middle.
##
## `skins.png` has a row for each horse and a column for each frame. They are the colours Neco-Arc
## has in her own game: palettes 12, 19ac, 01, 06, 21 and 14.

enum Pose { IDLE, RUN, CHEER }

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
## The first frame of each pose, how many it has and how many go by in a second.
const FRAMES: Dictionary[Pose, Vector3i] = {
	Pose.IDLE: Vector3i(0, 5, 6),
	Pose.RUN: Vector3i(5, 8, 16),
	Pose.CHEER: Vector3i(13, 2, 8),
}
## How tall she is next to the radius of what hits the walls, and in her picture, in pixels.
const SIZE: float = 2.5
const PICTURE_HEIGHT: float = 90.0
## Where the names over her go: right over her head, or over the arrow.
const CAPTION_TOP: float = -96.0
const MARKED_CAPTION_TOP: float = -122.0

## Which of them she is.
var horse: int = 0
## What she is doing.
var pose: Pose = Pose.IDLE:
	set(value):
		if value != pose:
			# Six of them in step would look like one.
			_time = randf()
		pose = value
		_show_frame()
## Points at her, for the player to find the one they bet on.
var is_marked: bool = false:
	set(value):
		is_marked = value
		_caption.position.y = MARKED_CAPTION_TOP if is_marked else CAPTION_TOP
		queue_redraw()

## Who has bet on her, over her head. Only in a race with friends.
var caption: String = "":
	set(value):
		caption = value
		_caption.text = value

var _radius: float = 0.0
var _color: Color = Color.WHITE
var _time: float = randf()

@onready var _body: Sprite2D = %Body
@onready var _number: Label = %Number
@onready var _caption: Label = %Caption


func _process(delta: float) -> void:
	if not Host.reduced_motion:
		_time += delta
	_show_frame()


func _draw() -> void:
	if is_marked:
		var arrow: PackedVector2Array = [Vector2(0, -1.35), Vector2(-0.6, -2.1), Vector2(0.6, -2.1)]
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
	_body.scale = Vector2.ONE * radius * SIZE / PICTURE_HEIGHT
	_show_frame()
	queue_redraw()


## Goes there, looking where she goes.
func move_to(place: Vector2) -> void:
	look_towards(place)
	position = place


func look_towards(place: Vector2) -> void:
	if not is_equal_approx(place.x, position.x):
		_body.flip_h = place.x < position.x


## With less motion, she only changes from one pose to another.
func _show_frame() -> void:
	if not is_node_ready():
		return

	var frames: Vector3i = FRAMES[pose]
	var step: int = 0 if Host.reduced_motion else int(_time * frames.z) % frames.y
	_body.frame_coords = Vector2i(frames.x + step, horse)
