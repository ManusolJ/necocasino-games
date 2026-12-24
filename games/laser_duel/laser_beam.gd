class_name LaserBeam
extends Node2D
## The two lasers from a duelist's eyes to wherever they stop, like the ones in her pictures
## (`shared/neco/laser.png`), but as long as they have to be.

@export var glow_color: Color = Color("#ffd21f")
## With every charge.
@export var blast_color: Color = Color("#ff3b2e")
@export var core_color: Color = Color("#fffbe0")

var is_blast: bool = false
## The size of the picture it comes from.
var zoom: float = 1.0

var _from: Vector2 = Vector2.ZERO
var _to: Vector2 = Vector2.ZERO
## How far they have got, from 0 to 1, and how much is left of them.
var _reach: float = 0.0
var _power: float = 0.0
var _time: float = 0.0
var _shot: Tween


func _ready() -> void:
	set_process(false)
	hide()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func fire(from: Vector2, to: Vector2, reach_seconds: float, seconds: float) -> void:
	if _shot:
		_shot.kill()
	_from = from
	_to = to
	_reach = 0.0
	_power = 1.0
	_time = 0.0
	show()
	set_process(true)
	_shot = create_tween()
	_shot.tween_property(self, "_reach", 1.0, reach_seconds)
	_shot.tween_interval(seconds * 0.6)
	_shot.tween_property(self, "_power", 0.0, seconds * 0.4)
	_shot.tween_callback(hide)
	_shot.tween_callback(set_process.bind(false))


func _draw() -> void:
	var tip: Vector2 = _from.lerp(_to, _reach)
	var color: Color = blast_color if is_blast else glow_color
	var width: float = zoom * _power * (1.0 + 0.15 * sin(_time * 60.0))
	var star: float = width * (13.0 if is_blast else 9.0)
	if is_blast:
		width *= 2.2
	# One from each eye, which end together.
	for eye: float in [-1.6, 1.6]:
		var start: Vector2 = _from + Vector2(0.0, eye * zoom)
		draw_line(start, tip, Color(color, 0.25 * _power), width * 7.0, true)
		draw_line(start, tip, Color(color, 0.7 * _power), width * 3.6, true)
		draw_line(start, tip, Color(core_color, _power), width * 1.4, true)
	_draw_star(_from, star, _time * 3.0, color)
	if _reach == 1.0:
		_draw_star(_to, star * 1.2, -_time * 5.0, color)


func _draw_star(center: Vector2, radius: float, turn: float, color: Color) -> void:
	if radius < 0.5:
		return
	draw_circle(center, radius * 0.6, Color(color, 0.35 * _power))
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in 12:
		var length: float = radius if index % 2 == 0 else radius * 0.25
		points.append(center + Vector2.from_angle(turn + TAU * index / 12.0) * length)
	draw_colored_polygon(points, Color(core_color, _power))
