class_name Shield
extends Node2D
## A bubble around a duelist who covers herself. Drawn in the pixels of her picture: she scales it.

const RADIUS: float = 31.0

@export var color: Color = Color("#7fe3ff")
@export_range(0.05, 1.0, 0.05) var open_seconds: float = 0.15

## 0 is no bubble and 1 is all of it. Over 1 it is breaking up.
var _size: float = 0.0:
	set(value):
		_size = value
		queue_redraw()
## How bright it is, from a laser it has just stopped.
var _glow: float = 0.0:
	set(value):
		_glow = value
		queue_redraw()
var _change: Tween


func _ready() -> void:
	hide()


func open(is_animated: bool) -> void:
	_start(1.0)
	if is_animated:
		_size = 0.0
		var growth: PropertyTweener = _change.tween_property(self, "_size", 1.0, open_seconds)
		growth.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func close(is_animated: bool) -> void:
	if not visible:
		return
	if not is_animated:
		_start(0.0)
		hide()
		return

	_start(_size)
	_change.tween_property(self, "_size", 0.0, open_seconds)
	_change.tween_callback(hide)


func flash() -> void:
	_start(1.0)
	_glow = 1.0
	_change.tween_property(self, "_glow", 0.0, 0.7)


func break_up() -> void:
	if not visible:
		return

	_start(1.0)
	_change.tween_property(self, "_size", 2.0, 0.35)
	_change.tween_callback(hide)


func _draw() -> void:
	var radius: float = RADIUS * _size
	if radius <= 0.0:
		return
	if _size > 1.0:
		_draw_shards(radius)
		return

	draw_circle(Vector2.ZERO, radius, Color(color, 0.22 + 0.4 * _glow), true, -1.0, true)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 48, Color(color, 0.95), 1.0 + 1.5 * _glow, true)
	draw_arc(Vector2.ZERO, radius * 0.86, -2.7, -1.9, 12, Color(1.0, 1.0, 1.0, 0.8), 1.5, true)


## Pieces of the ring that fly away and fade.
func _draw_shards(radius: float) -> void:
	for index: int in 9:
		var from: float = TAU * index / 9.0
		draw_arc(Vector2.ZERO, radius, from, from + 0.4, 6, Color(color, 2.0 - _size), 2.0, true)


func _start(new_size: float) -> void:
	if _change:
		_change.kill()
	_glow = 0.0
	_size = new_size
	show()
	_change = create_tween()
	# A tween with nothing in it is an error.
	_change.tween_interval(0.001)
