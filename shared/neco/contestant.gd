class_name Contestant
extends Node2D
## A Neco-Arc who is one of the players. The node is where her feet are, and `Body` is her picture,
## which the stage sizes with `zoom`. Her animations are in `shared/neco/neco_frames.tres`.

const IDLE: StringName = &"idle"
const WALK: StringName = &"walk"
## Too fast to see, and the brakes. For going far.
const DASH: StringName = &"dash"
const SKID: StringName = &"skid"
const JUMP: StringName = &"jump"
## The tile under her is about to blow up.
const SHOCK: StringName = &"shock"
## Something blew up, and it wasn't her.
const LAUGH: StringName = &"laugh"
const PRINCESS: StringName = &"princess"
## The ways to leave when her tile blows up: head over heels, up like a rocket, burnt and hanging in
## the air until she notices, and in pieces.
const TUMBLE: StringName = &"tumble"
const FLY: StringName = &"fly"
const CHARRED: StringName = &"charred"
const BREAK_APART: StringName = &"break_apart"
const FATES: Array[StringName] = [TUMBLE, FLY, CHARRED, BREAK_APART]
## What the winners do.
const VICTORIES: Array[StringName] = [&"dance", &"flip", &"march", &"punch", &"cheer"]
## What she does while she waits, in any order.
const PASTIMES: Array[StringName] = [&"wave", &"twirl", &"flap", &"point", &"claw"]

## Her picture is this far to the side of her feet, in its own pixels.
const OFF_CENTER: float = 2.0
## From her feet to the tip of her ears, in pixels of her picture.
const HEIGHT: float = 44.0
## Between the player's sign and the top of the scene, on the screen.
const SIGN_MARGIN: float = 2.0

@export_group("Movement")
## In heights of hers per second.
@export_range(0.5, 10.0, 0.1) var walk_speed: float = 2.4
## The longest she takes to get anywhere. Past what she can walk in that time, she dashes.
@export_range(0.1, 3.0, 0.05) var max_walk_seconds: float = 0.8
## How long she hangs in the air before she falls.
@export_range(0.0, 3.0, 0.1) var hang_seconds: float = 0.7
@export_range(0.1, 3.0, 0.1) var drop_seconds: float = 0.5
## Until she is out of sight.
@export_range(0.1, 3.0, 0.1) var launch_seconds: float = 0.9

@export_group("Waiting")
@export_range(0.5, 30.0, 0.5) var min_pastime_seconds: float = 2.0
@export_range(0.5, 30.0, 0.5) var max_pastime_seconds: float = 9.0

## Where her name goes, from her feet up. Over her skirt it isn't on the face of whoever is in
## front.
@export var name_height: float = 21.0
## Which way she looks when she isn't going anywhere.
@export var looks_left: bool = false

## Off, she only changes pose and place, for the players who asked for less motion.
var is_animated: bool = true
## The size of her picture.
var zoom: float = 1.0:
	set(value):
		zoom = value
		_body.scale = Vector2(zoom, zoom)
		_nickname.position.y = -name_height * zoom

## What she does when nothing else is going on.
var _mood: StringName = IDLE
var _movement: Tween
var _routine: Tween

@onready var _body: AnimatedSprite2D = %Body
@onready var _pillar: AnimatedSprite2D = %Pillar
@onready var _tag: Control = %Tag
@onready var _nickname: Label = %Nickname


func _ready() -> void:
	_body.animation_finished.connect(_go_back_to_mood)
	_pillar.animation_finished.connect(_pillar.hide)


## The sign stays over her head, and inside the scene in the farthest row, where there is no room.
func _process(_delta: float) -> void:
	_tag.position.y = maxf(-HEIGHT * zoom - _tag.size.y, SIGN_MARGIN - position.y)


## The player's own has a sign over her head, and her natural colour. The others have their name
## over them.
func dress(is_player: bool, hair: Color, nickname: String) -> void:
	_tag.visible = is_player
	_nickname.visible = not is_player
	_nickname.text = nickname
	var dye: ShaderMaterial = _body.material
	dye.set_shader_parameter("is_dyed", not is_player)
	dye.set_shader_parameter("hair", hair)
	set_process(is_player)


## For when she is the only one: no sign and no name.
func undress_labels() -> void:
	_tag.hide()
	_nickname.hide()
	set_process(false)


## Stands at `place`, as if nothing had ever happened to her.
func stand(place: Vector2) -> void:
	_stop()
	position = place
	z_index = 0
	modulate = Color.WHITE
	_body.rotation = 0.0
	_pillar.hide()
	zoom = zoom
	show()
	set_mood(IDLE)


## Falls onto `place` from the sky.
func land(place: Vector2, height: float) -> void:
	stand(place - Vector2(0.0, height))
	_play(JUMP)
	_movement = create_tween()
	var fall_down: PropertyTweener = _movement.tween_property(self, "position", place, 0.45)
	fall_down.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_movement.tween_callback(_go_back_to_mood)


## Goes to `place`, where she is `new_zoom` big. Returns how long it takes.
func go_to(place: Vector2, new_zoom: float) -> float:
	if not is_animated or place.is_equal_approx(position):
		stand(place)
		zoom = new_zoom
		return 0.0

	_stop()
	_face_left(place.x < position.x)
	var seconds: float = position.distance_to(place) / (HEIGHT * zoom * walk_speed)
	_play(WALK if seconds <= max_walk_seconds else DASH)
	var arrival: StringName = IDLE if seconds <= max_walk_seconds else SKID
	seconds = minf(seconds, max_walk_seconds)
	_movement = create_tween()
	_movement.tween_property(self, "position", place, seconds)
	_movement.parallel().tween_property(self, "zoom", new_zoom, seconds)
	_movement.tween_callback(_play.bind(arrival))
	_movement.tween_callback(set_mood.bind(IDLE, arrival == SKID))

	return seconds


## Keeps doing `mood`. With `is_later`, when what she is doing now ends.
func set_mood(mood: StringName, is_later: bool = false) -> void:
	_mood = mood
	if not is_later:
		_go_back_to_mood()
	if _routine:
		_routine.kill()
	if is_animated and mood == IDLE:
		_plan_pastime()


## Her tile has blown up: she leaves, one way or another. `room` is what she has to get out of.
func fall(fate: StringName, room: Vector2) -> void:
	_stop()
	_tag.hide()
	_nickname.hide()
	# Over everyone else, wherever she goes.
	z_index = 1
	_play(fate)
	_movement = create_tween()
	match fate:
		TUMBLE:
			var side: float = 1.0 if position.x > room.x / 2.0 else -1.0
			_face_left(side > 0.0)
			var flight: PropertyTweener = _movement.tween_property(
				self, "position:x", side * room.x / 2.0, launch_seconds
			)
			flight.as_relative()
			var rise: PropertyTweener = _movement.parallel().tween_property(
				self, "position:y", -room.y, launch_seconds
			)
			rise.as_relative().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		FLY:
			# The picture flies to the right.
			_face_left(false)
			_body.rotation = -PI / 2.0
			var rocket: PropertyTweener = _movement.tween_property(
				self, "position:y", -HEIGHT * zoom, launch_seconds
			)
			rocket.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_:
			_movement.tween_interval(hang_seconds)
			_movement.tween_property(self, "zoom", zoom * 0.2, drop_seconds)
			_movement.parallel().tween_property(self, "modulate:a", 0.0, drop_seconds)
	_movement.tween_callback(hide)


## The only one left: she turns into a princess in a pillar of light.
func crown() -> void:
	set_mood(PRINCESS)
	if is_animated:
		_pillar.show()
		_pillar.play()


func _stop() -> void:
	if _movement:
		_movement.kill()
	if _routine:
		_routine.kill()
	_face_left(looks_left)


func _plan_pastime() -> void:
	_routine = create_tween()
	_routine.tween_interval(randf_range(min_pastime_seconds, max_pastime_seconds))
	_routine.tween_callback(func() -> void: _play(PASTIMES.pick_random()))
	_routine.tween_callback(_plan_pastime)


func _go_back_to_mood() -> void:
	_face_left(looks_left)
	_play(_mood)
	# Eight of them breathing in time look like one.
	if is_animated and _mood == IDLE:
		_body.frame = randi() % _body.sprite_frames.get_frame_count(IDLE)


func _play(animation: StringName) -> void:
	_body.play(animation)
	if not is_animated:
		_body.stop()


func _face_left(is_left: bool) -> void:
	_body.flip_h = is_left
	_body.offset.x = -OFF_CENTER if is_left else OFF_CENTER
