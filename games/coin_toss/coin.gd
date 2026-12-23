@tool
class_name Coin
extends Control
## The coin: spins in the air for as long as the server takes, then lands on the side it is told.
##
## Drawn as a disc turning around its horizontal axis: `_angle` 0 shows heads, half a turn shows
## tails, and in between the face is squashed and the rim shows. It fills the node, so the scene
## that holds it sets its size. `toss()` knows nothing about the result; only `land_on()` does.
## A tool script, so the editor draws it too.

## The coin lies on the side given to `land_on()`.
signal landed

## The two sides, as the API names them.
const HEADS: String = "heads"
const TAILS: String = "tails"
## A face seen exactly edge-on would have no height, and nothing can be drawn that flat.
const MIN_SQUASH: float = 0.01

@export_group("Look")
## The face of each side, a square picture filled by the coin.
@export var heads_texture: Texture2D
@export var tails_texture: Texture2D
## The edge of the coin, darker than its faces.
@export var rim_color: Color = Color("#8f7443")
## Thickness of the coin seen edge-on, in coin radiuses.
@export_range(0.0, 0.5, 0.01) var rim_width: float = 0.14

@export_group("Shadow")
## With the coin on the table; see-through.
@export var shadow_color: Color = Color(0.0, 0.0, 0.0, 0.25)
## Its width, and how far under the coin's centre it lies, in coin radiuses.
@export_range(0.0, 1.5, 0.05) var shadow_size: float = 0.9
## Its height over its width.
@export_range(0.0, 1.0, 0.01) var shadow_flatness: float = 0.16
## How much narrower and fainter it is with the coin at the top.
@export_range(0.0, 1.0, 0.05) var shadow_shrink: float = 0.3
@export_range(0.0, 1.0, 0.05) var shadow_fade: float = 0.5

@export_group("Toss")
## How high it goes, in coin radiuses.
@export_range(0.0, 2.0, 0.05) var toss_height: float = 0.6
## How fast it spins in the air.
@export_range(0.5, 6.0, 0.1) var turns_per_second: float = 2.5
## From the table to the top.
@export_range(0.05, 1.0, 0.05) var rise_seconds: float = 0.35
## It stays up at least this long, because the server usually answers at once.
@export_range(0.0, 3.0, 0.1) var min_air_seconds: float = 0.8
## It turns at least this much more while it falls and slows down.
@export_range(0.5, 3.0, 0.1) var min_landing_turns: float = 0.6
## The little bounce once it lands, in coin radiuses.
@export_range(0.0, 0.5, 0.01) var bounce_height: float = 0.08
@export_range(0.0, 0.5, 0.01) var bounce_seconds: float = 0.16

## The side it lies on, or lay on before the toss.
var side: String = HEADS

var _seconds_up: float = 0.0
var _tween: Tween
var _angle: float = 0.0:
	set(value):
		_angle = value
		queue_redraw()
## 0 on the table, 1 at the top of the toss.
var _height: float = 0.0:
	set(value):
		_height = value
		queue_redraw()


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	_seconds_up += delta
	_angle += TAU * turns_per_second * delta


func _draw() -> void:
	var radius: float = minf(size.x, size.y) / 2.0
	_draw_shadow(size / 2.0, radius)
	_draw_coin(size / 2.0 - Vector2(0.0, _height * toss_height * radius), radius)


## Shows `new_side` at once, without moving.
func show_side(new_side: String) -> void:
	_stop()
	side = new_side
	_angle = _angle_of(side)
	_height = 0.0


## Throws the coin. It spins until `land_on()` or `cancel()`.
func toss() -> void:
	_stop()
	_seconds_up = 0.0
	set_process(true)
	_tween = create_tween()
	var rise: PropertyTweener = _tween.tween_property(self, "_height", 1.0, rise_seconds)
	rise.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Takes the toss back: the coin lies as it did before.
func cancel() -> void:
	show_side(side)


## Brings the coin down on `new_side`, then emits `landed`.
func land_on(new_side: String) -> void:
	side = new_side
	var wait: float = maxf(min_air_seconds - _seconds_up, 0.0)
	_tween = create_tween()
	_tween.tween_interval(wait)
	_tween.tween_callback(_fall)


## Slows the spin from full speed to a stop on the right side while the coin comes down.
func _fall() -> void:
	set_process(false)
	var turns: float = ceilf((_angle - _angle_of(side)) / TAU + min_landing_turns)
	var target: float = _angle_of(side) + TAU * turns
	# Easing out starts at twice the average speed: this keeps the first instant at spinning speed.
	var seconds: float = 2.0 * (target - _angle) / (TAU * turns_per_second)

	_tween = create_tween()
	var spin: PropertyTweener = _tween.tween_property(self, "_angle", target, seconds)
	spin.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var fall: PropertyTweener = _tween.parallel().tween_property(self, "_height", 0.0, seconds)
	fall.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(landed.emit)
	_tween.tween_property(self, "_height", bounce_height, bounce_seconds / 2.0)
	_tween.tween_property(self, "_height", 0.0, bounce_seconds / 2.0)


func _stop() -> void:
	set_process(false)
	if _tween:
		_tween.kill()


func _angle_of(any_side: String) -> float:
	return 0.0 if any_side == HEADS else PI


## Smaller and fainter the higher the coin is.
func _draw_shadow(center: Vector2, radius: float) -> void:
	var stretch: Vector2 = Vector2(1.0 - _height * shadow_shrink, shadow_flatness)
	var color: Color = shadow_color
	color.a *= 1.0 - _height * shadow_fade
	draw_set_transform(center + Vector2(0.0, radius * shadow_size), 0.0, stretch)
	draw_circle(Vector2.ZERO, radius * shadow_size, color)


func _draw_coin(center: Vector2, radius: float) -> void:
	var squash: float = absf(cos(_angle))
	var rim: float = rim_width * radius * absf(sin(_angle))
	# The rim is two ellipses, one per edge of the coin, and what lies between them.
	for edge: float in [-rim / 2.0, rim / 2.0]:
		draw_set_transform(center + Vector2(0.0, edge), 0.0, Vector2(1.0, maxf(squash, MIN_SQUASH)))
		draw_circle(Vector2.ZERO, radius, rim_color, true, -1.0, true)
	draw_set_transform(center)
	draw_rect(Rect2(-radius, -rim / 2.0, radius * 2.0, rim), rim_color)

	var face: Texture2D = heads_texture if cos(_angle) >= 0.0 else tails_texture
	if face == null:
		return
	draw_set_transform(center + Vector2(0.0, -rim / 2.0), 0.0, Vector2(1.0, squash))
	draw_texture_rect(face, Rect2(-radius, -radius, radius * 2.0, radius * 2.0), false)
