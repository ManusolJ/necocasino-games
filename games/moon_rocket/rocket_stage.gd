class_name RocketStage
extends Control
## The rocket, whoever is in it and the sky. The game tells it the height, the multiplier in
## hundredths, and how the flight ends, and it shows it. It knows nothing about the server.

## The player touched the stage: the same as the jump button.
signal tapped

const GROUND: float = 100.0
## The rocket's picture is this tall, in its own pixels.
const ROCKET_HEIGHT: float = 140.0
## Where the pilot's feet are in it, from the middle, and her size next to it.
const SEAT: Vector2 = Vector2(0.0, 9.0)
const PILOT_ZOOM: float = 1.3
const HAPPY: StringName = &"cheer"
## Where whoever was in it when it blew up ends.
const HURT: StringName = &"hospital"

## How tall the rocket is next to the stage, and where its middle flies.
@export_range(0.1, 0.9, 0.01) var rocket_size: float = 0.5
@export_range(0.1, 0.9, 0.01) var cruise: float = 0.62
## Where it stands before it leaves, from the top.
@export_range(0.5, 1.0, 0.01) var pad: float = 0.92
## The part of the trip it needs to get from there to its place.
@export_range(0.001, 0.5, 0.001) var lift_off: float = 0.04
## The height's colours, on the way up.
@export var height_colors: Gradient

@export_group("Pace")
@export_range(0.1, 2.0, 0.05) var leap_seconds: float = 0.5
@export_range(0.5, 10.0, 0.1) var glide_seconds: float = 3.5
## How long the empty rocket goes on, until it blows up.
@export_range(0.1, 3.0, 0.1) var rest_seconds: float = 1.1
@export_range(0.1, 3.0, 0.1) var after_seconds: float = 1.2
@export_range(0.0, 10.0, 0.5) var tremble_pixels: float = 2.5
@export_range(0.0, 20.0, 0.5) var shake_pixels: float = 7.0

var is_animated: bool = true

## Where the moon is.
var _top: float = 5000.0
var _height: float = GROUND
var _is_burning: bool = false
var _time: float = 0.0
## The jump and what comes after it: a new flight stops them.
var _scene: Tween
var _epilogue: Tween
var _shake: Tween

@onready var _sky: RocketSky = %Sky
@onready var _world: Control = %World
@onready var _rocket: Node2D = %Rocket
@onready var _flame: Flame = %Flame
@onready var _pilot: Contestant = %Pilot
@onready var _jumper: Contestant = %Jumper
@onready var _parachute: Sprite2D = %Parachute
@onready var _explosion: AnimatedSprite2D = %Explosion
@onready var _counter: Label = %Counter
@onready var _caption: Label = %Caption
@onready var _engine_sound: AudioStreamPlayer = %EngineSound
@onready var _jump_sound: AudioStreamPlayer = %JumpSound
@onready var _boom: AudioStreamPlayer = %Boom


func _ready() -> void:
	resized.connect(_fit)
	_explosion.animation_finished.connect(_explosion.hide)
	_pilot.undress_labels()
	_jumper.undress_labels()
	show_ready()


func _process(delta: float) -> void:
	_time += delta
	if _is_burning and is_animated:
		# It trembles more and more.
		var strength: float = tremble_pixels * (0.4 + _get_climb(_height))
		var tremble: Vector2 = Vector2(sin(_time * 71.0), sin(_time * 53.0)) * strength
		_rocket.position = _get_place(_height) + tremble


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		tapped.emit()


## The multiplier with its two decimals always, so it doesn't dance: 210 as "×2,10".
static func describe_height(height: int) -> String:
	return "×%s,%02d" % [Chips.format(height / 100), height % 100]


## Where the moon is, from the game's rules.
func set_up(max_height: int) -> void:
	_top = max_height


## The rocket on the ground, with her in it.
func show_ready() -> void:
	for tween: Tween in [_scene, _epilogue, _shake]:
		if tween:
			tween.kill()
	_world.position = Vector2.ZERO
	_height = GROUND
	_sky.is_still = not is_animated
	_sky.landing = 0.0
	_jumper.hide()
	_parachute.hide()
	_explosion.hide()
	_counter.hide()
	_caption.hide()
	_rocket.show()
	_pilot.is_animated = is_animated
	_jumper.is_animated = is_animated
	_pilot.stand(SEAT)
	_pilot.zoom = PILOT_ZOOM
	_set_burning(false)
	_fit()


## Fire and noise, still on the ground.
func start_engines() -> void:
	show_ready()
	_set_burning(true)
	_pilot.set_mood(HAPPY)


## The flight, as high as it has got.
func fly(height: float) -> void:
	if not _is_burning:
		start_engines()
	_height = height
	_counter.show()
	_show_height(height)
	_sky.climb = _get_climb(height)
	_rocket.position = _get_place(height)
	_flame.power = 1.0 + _sky.climb * 1.5
	_engine_sound.pitch_scale = 1.0 + _sky.climb * 0.8


## She leaves, and opens her parachute. Then the rocket goes on without her until `explosion`, where
## it blows up, or to the moon if it is 0. Returns before that, once she is safe.
func jump(height: int, explosion: int) -> void:
	fly(height)
	_pilot.hide()
	var place: Vector2 = Vector2(size.x * 0.2, size.y * 0.72)
	if not is_animated:
		_jumper.stand(place)
		_open_parachute(1.0)
		_jumper.set_mood(HAPPY)
		_end_without_her(explosion)
		return

	_jump_sound.play()
	_jumper.stand(_get_seat_place())
	_jumper.set_mood(Contestant.JUMP)
	_scene = create_tween()
	_scene.tween_property(_jumper, "position:x", place.x, leap_seconds)
	var rise: PropertyTweener = _scene.parallel().tween_property(
		_jumper, "position:y", _jumper.position.y - size.y * 0.12, leap_seconds * 0.5
	)
	rise.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var drop: PropertyTweener = _scene.parallel().tween_property(
		_jumper, "position:y", place.y, leap_seconds * 0.5
	)
	drop.set_delay(leap_seconds * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await _scene.finished

	_jumper.set_mood(HAPPY)
	_scene = create_tween()
	var opening: MethodTweener = _scene.tween_method(_open_parachute, 0.0, 1.0, 0.3)
	opening.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_scene.tween_property(_jumper, "position:y", size.y * 0.94, glide_seconds)
	_epilogue = create_tween()
	var last: float = explosion if explosion > 0 else _top
	_epilogue.tween_method(fly, float(height), last, rest_seconds).set_ease(Tween.EASE_IN)
	_epilogue.tween_callback(_end_without_her.bind(explosion))


## The rocket blows up with her inside. Then, back on the ground, she is in bed.
func explode(height: int) -> void:
	fly(height)
	var place: Vector2 = _get_seat_place()
	_blow_up()
	_jumper.stand(place)
	if not is_animated:
		_jumper.set_mood(Contestant.CHARRED)
		return

	_jumper.fall(Contestant.FATES.pick_random(), size)
	await _pause(after_seconds)

	_epilogue = create_tween()
	_epilogue.tween_property(_sky, "climb", 0.0, after_seconds / 2.0)
	_epilogue.tween_callback(_jumper.stand.bind(Vector2(size.x / 2.0, size.y * pad)))
	_epilogue.tween_callback(_jumper.set_mood.bind(HURT))


## She got there: the moon's ground comes up, and she is crowned on it.
func land_on_the_moon() -> void:
	fly(_top)
	var rocket_place: Vector2 = Vector2(size.x * 0.68, size.y * 0.82 - _get_scale() * 52.0)
	var place: Vector2 = Vector2(size.x * 0.34, size.y * 0.86)
	if is_animated:
		_set_burning(false)
		_flame.show()
		_scene = create_tween()
		_scene.tween_property(_sky, "landing", 1.0, 1.0)
		_scene.parallel().tween_property(_rocket, "position", rocket_place, 1.0)
		await _scene.finished
	_set_burning(false)
	_sky.landing = 1.0
	_rocket.position = rocket_place
	_pilot.hide()
	_jumper.stand(place)
	_jumper.crown()


func _end_without_her(explosion: int) -> void:
	_caption.show()
	if explosion == 0:
		_show_height(_top)
		_caption.text = "¡Llegaba a la luna!"
		_set_burning(false)
		_rocket.hide()
		return

	_show_height(explosion)
	_caption.text = "Aquí habría explotado"
	_blow_up()


func _blow_up() -> void:
	_set_burning(false)
	_rocket.hide()
	if not is_animated:
		return

	_boom.play()
	_explosion.position = _get_place(_height)
	_explosion.scale = Vector2.ONE * _get_scale() * 1.1
	_explosion.show()
	_explosion.play()
	_shake = create_tween()
	for strength: float in [1.0, -0.7, 0.4, -0.2, 0.0]:
		var move: Vector2 = Vector2(strength * 0.5, strength) * shake_pixels
		_shake.tween_property(_world, "position", move, 0.05)


func _open_parachute(part: float) -> void:
	_parachute.visible = part > 0.0
	_parachute.scale = Vector2.ONE * _get_scale() * 0.42 * part
	# Its strings end at her shoulders.
	_parachute.position.y = -Contestant.HEIGHT * _jumper.zoom * 0.6 - 108.0 * _parachute.scale.y


func _set_burning(is_burning: bool) -> void:
	_is_burning = is_burning
	_flame.visible = is_burning
	_flame.power = 1.0
	if is_burning:
		_engine_sound.pitch_scale = 1.0
		_engine_sound.play()
	else:
		_engine_sound.stop()


func _show_height(height: float) -> void:
	_counter.text = describe_height(int(height))
	_counter.modulate = height_colors.sample(_get_climb(height))


## The part of the way to the moon: as the height grows faster and faster, this goes on steadily.
func _get_climb(height: float) -> float:
	return clampf(log(height / GROUND) / log(_top / GROUND), 0.0, 1.0)


func _get_scale() -> float:
	return size.y * rocket_size / ROCKET_HEIGHT


## The middle of the rocket.
func _get_place(height: float) -> Vector2:
	var climb: float = _get_climb(height)
	var on_pad: float = size.y * (pad - rocket_size / 2.0)
	var part: float = smoothstep(0.0, lift_off, climb) if is_animated else ceilf(climb)

	return Vector2(size.x / 2.0, lerpf(on_pad, size.y * cruise, part))


func _get_seat_place() -> Vector2:
	return _get_place(_height) + SEAT * _get_scale()


func _fit() -> void:
	_rocket.scale = Vector2.ONE * _get_scale()
	_rocket.position = _get_place(_height)
	_jumper.zoom = _get_scale() * PILOT_ZOOM
	_sky.climb = _get_climb(_height)
	if _parachute.visible:
		_open_parachute(1.0)


## A tween and not a timer: it goes away with the game.
func _pause(seconds: float) -> Signal:
	var pause: Tween = create_tween()
	pause.tween_interval(maxf(seconds, 0.01))

	return pause.finished
