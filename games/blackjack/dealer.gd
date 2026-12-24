class_name Dealer
extends Control
## Neco-Arc behind the table. The game tells her what is going on, and she acts it out.
##
## The node is the room she moves in. Its bottom edge is the far edge of the table, drawn over her,
## so her legs stay hidden unless she climbs up. When she hides she goes lower than the table is
## tall, so whatever holds the node has to clip it there. Her animations are in
## `shared/neco/neco_frames.tres`.
## What she does while nothing happens is picked at random, and never says anything about the cards.

## Her moods: she keeps at them until told otherwise.
const IDLE: StringName = &"idle"
## Until the server answers.
const SHUFFLE: StringName = &"shuffle"
## The house wins: she celebrates in one of the ways in `VICTORIES`.
const DANCE: StringName = &"dance"
## The player goes over 21: a swipe of her claws, and she jumps for joy.
const CHEER: StringName = &"cheer"
## The house has a blackjack: she shoots lasers from her eyes, and laughs.
const LAUGH: StringName = &"laugh"
## The player wins: one of the `DEFEATS`, and she ends up hiding behind the table.
const SHOCK: StringName = &"shock"
## She goes over 21: she blows up and falls to pieces.
const BLOW_UP: StringName = &"blow_up"
## She has lost too many rounds in a row: she ends up in bed, on a drip.
const HOSPITAL: StringName = &"hospital"
## She has won as many: she turns into a princess in a pillar of light.
const PRINCESS: StringName = &"princess"
## Nobody wins.
const SHRUG: StringName = &"shrug"

## Her gestures: she does them once and goes back to her mood.
const DEAL: StringName = &"deal"
const POINT: StringName = &"point"
const WAVE: StringName = &"wave"

const WALK: StringName = &"walk"
const JUMP: StringName = &"jump"
const SLEEP: StringName = &"sleep"
const CRAB: StringName = &"crab"
const BREAK_APART: StringName = &"break_apart"
const CLAW: StringName = &"claw"
## Too fast to see, and the brakes.
const DASH: StringName = &"dash"
const SKID: StringName = &"skid"
## Head first, spinning.
const FLY: StringName = &"fly"
const LAND: StringName = &"land"
## Before the lasers, which are another sprite over her.
const GLARE: StringName = &"glare"
const LASER: StringName = &"laser"
## Somersaults, a parade along the table, and a fist through the ceiling.
const FLIP: StringName = &"flip"
const MARCH: StringName = &"march"
const PUNCH: StringName = &"punch"
## An electric shock, and what is left of her.
const ZAP: StringName = &"zap"
const CHARRED: StringName = &"charred"
## By the table.
const SWALLOWED: StringName = &"swallowed"
## Out of the room, head over heels.
const TUMBLE: StringName = &"tumble"
## Not an animation: a walk to the other side of the room.
const PACE: StringName = &"pace"
## Not hers either: a long black cat crosses the room, and she points at it.
const CAT: StringName = &"cat"
## What she does when she wins and when she loses, never the same twice in a row.
const VICTORIES: Array[StringName] = [DANCE, FLIP, MARCH, PUNCH]
const DEFEATS: Array[StringName] = [BREAK_APART, ZAP, SWALLOWED, TUMBLE]
## What she does between rounds, in any order.
const PASTIMES: Array[StringName] = [PACE, DASH, FLY, CAT, WAVE, &"twirl", &"flap"]
## What she does while the player thinks, one after another.
const BOREDOM: Array[StringName] = [
	PACE, &"impatient", PACE, &"phone", &"flute", CRAB, SLEEP
]

## Her picture, in its own pixels: how far down her feet are, how far from the middle she stands,
## and half of what she takes up.
const FEET: float = 54.0
const OFF_CENTER: float = 2.0
const HALF_WIDTH: float = 18.0
## Where she is when hidden, and when only her head shows, in pixels under her usual place.
const OUT_OF_SIGHT: float = -48.0
const PEEKING: float = -12.0
## Where the table has swallowed her, squashed as she is by then.
const SUNK: float = -14.0
## Where her flying head still fits in the room.
const BROKEN: float = -14.0
## High enough to see most of her legs, and low enough for her ears to fit.
const CLIMBED: float = 6.0
## Where she shoots from, for the lasers to cross the room.
const SHOOTING_PLACE: float = 0.12
## The bed is a bigger picture: how much smaller it is drawn, and how far up it stands.
const BED_SIZE: float = 0.55
const BED_LIFT: float = 5.0
## The cat, next to her size, and how far its paws are under the middle of its picture.
const CAT_SIZE: float = 0.6
const CAT_PAWS: float = 26.0

@export_group("Size")
## The part of her over the table while she stands, in pixels of her picture. Less makes her bigger.
@export_range(20.0, 60.0, 1.0) var visible_rows: float = 36.0
## The part the table hides.
@export_range(0.0, 30.0, 1.0) var hidden_rows: float = 12.0

@export_group("Movement")
## From one end of the room to the other.
@export_range(0.5, 10.0, 0.1) var cross_seconds: float = 3.0
@export_range(0.1, 3.0, 0.1) var dash_seconds: float = 0.5
@export_range(0.1, 3.0, 0.1) var fly_seconds: float = 1.4
@export_range(0.5, 10.0, 0.1) var cat_seconds: float = 2.6
## Back to the middle, to shuffle.
@export_range(0.05, 2.0, 0.05) var return_seconds: float = 0.35
@export_range(0.05, 1.0, 0.05) var jump_seconds: float = 0.2
## From one side of the dance to the other.
@export_range(0.2, 5.0, 0.1) var sway_seconds: float = 1.3
## How long she stands there, shocked, before she hides.
@export_range(0.0, 5.0, 0.1) var shock_seconds: float = 1.3
@export_range(0.1, 3.0, 0.1) var zap_seconds: float = 1.0
## Until she is out of the room.
@export_range(0.1, 3.0, 0.1) var tumble_seconds: float = 0.9
## How long the table is left alone when she disappears.
@export_range(0.0, 3.0, 0.1) var absence_seconds: float = 0.7
## How long she stares before the lasers.
@export_range(0.0, 3.0, 0.1) var glare_seconds: float = 0.4
## Between the pillar of light and the princess in it.
@export_range(0.0, 1.0, 0.05) var transform_seconds: float = 0.35

@export_group("Waiting")
## Between one pastime and the next. Longer than any of them takes.
@export_range(2.5, 30.0, 0.5) var min_pastime_seconds: float = 3.0
@export_range(2.5, 30.0, 0.5) var max_pastime_seconds: float = 5.0
## How long the player can think before she gets bored, and between each step and the next.
@export_range(2.5, 60.0, 0.5) var boredom_seconds: float = 5.0

## Off, she stays in the middle and only changes pose, for the players who asked for less motion.
var is_animated: bool = true

var _mood: StringName = IDLE
## The last way she won or lost.
var _reaction: StringName = ""
## What she will do later.
var _routine: Tween
var _movement: Tween
var _cat_walk: Tween
## Where she is, from 0 at the left end of the room to 1 at the right one.
var _place: float = 0.5:
	set(value):
		_place = value
		_place_sprite()
## How far up she is, in pixels of her picture: 0 standing, `hidden_rows` on the table.
var _lift: float = 0.0:
	set(value):
		_lift = value
		_place_sprite()
## Next to her usual size.
var _scale: float = 1.0:
	set(value):
		_scale = value
		_place_sprite()
## Where the cat is, from 0 out of the room on the left to 1 out of it on the right.
var _cat_place: float = 0.0:
	set(value):
		_cat_place = value
		_place_cat()

@onready var _sprite: AnimatedSprite2D = %Sprite
@onready var _beam: AnimatedSprite2D = %Beam
@onready var _pillar: AnimatedSprite2D = %Pillar
@onready var _explosion: AnimatedSprite2D = %Explosion
@onready var _cat: AnimatedSprite2D = %Cat
## What shines over her, once each time.
@onready var _lights: Array[AnimatedSprite2D] = [_beam, _pillar, _explosion]


func _ready() -> void:
	resized.connect(_place_sprite)
	_sprite.animation_finished.connect(_go_back_to_mood)
	for light: AnimatedSprite2D in _lights:
		light.animation_finished.connect(light.hide)
	_place_sprite()


## Comes up from behind the table and says hello.
func enter() -> void:
	set_mood(IDLE)
	if not is_animated:
		return

	_lift = OUT_OF_SIGHT
	_start_moving()
	var rise: PropertyTweener = _movement.tween_property(self, "_lift", 0.0, 0.6)
	rise.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_movement.tween_callback(_play.bind(WAVE))


## Keeps doing `mood` until told otherwise.
func set_mood(mood: StringName) -> void:
	_settle()
	# She only blows up on the way to that one.
	_mood = SHOCK if mood == BLOW_UP else mood
	if not is_animated:
		if mood == HOSPITAL:
			_lie_in_bed()
		_play(_mood)
		return

	if mood not in [HOSPITAL, PRINCESS]:
		_play(_mood)
	match mood:
		IDLE:
			_plan_pastime()
		SHUFFLE:
			_movement.tween_property(self, "_place", 0.5, return_seconds)
		DANCE:
			_react(_pick_another(VICTORIES))
		CHEER:
			_claw_and_bounce()
		LAUGH:
			_shoot_lasers()
		SHOCK:
			_react(_pick_another(DEFEATS))
		BLOW_UP:
			_blow_up()
		HOSPITAL:
			_go_to_hospital()
		PRINCESS:
			_become_a_princess()


## Does `gesture` once, where she is.
func make_gesture(gesture: StringName) -> void:
	_settle()
	if is_animated:
		_play(gesture)


## The player is thinking: she waits, less and less patiently.
func wait_for_player() -> void:
	set_mood(IDLE)
	if not is_animated:
		return

	_start_routine()
	for step: StringName in BOREDOM:
		_routine.tween_interval(boredom_seconds)
		_routine.tween_callback(_do.bind(step))


## Where the cards come from, on the screen.
func get_hands_place() -> Vector2:
	return get_global_transform() * Vector2(_sprite.position.x + 10.0 * _get_zoom(), size.y * 0.8)


## Drops what she was up to and stands on the floor, facing the player.
func _settle() -> void:
	if _routine:
		_routine.kill()
	for light: AnimatedSprite2D in _lights:
		light.hide()
	_scale = 1.0
	_place = clampf(_place, 0.0, 1.0)
	_start_moving()
	_face_left(false)
	if is_animated:
		_movement.set_parallel()
		_movement.tween_property(self, "_lift", 0.0, jump_seconds)
	else:
		_movement.kill()
		_stop_the_cat()
		_place = 0.5
		_lift = 0.0


func _start_routine() -> void:
	if _routine:
		_routine.kill()
	_routine = create_tween()


func _start_moving() -> void:
	if _movement:
		_movement.kill()
	_movement = create_tween()


func _plan_pastime() -> void:
	_start_routine()
	_routine.tween_interval(randf_range(min_pastime_seconds, max_pastime_seconds))
	_routine.tween_callback(func() -> void: _do(PASTIMES.pick_random()))
	_routine.tween_callback(_plan_pastime)


func _do(step: StringName) -> void:
	match step:
		PACE:
			_cross(WALK, cross_seconds)
			_movement.tween_callback(_go_back_to_mood)
		DASH:
			_cross(DASH, dash_seconds)
			_movement.tween_callback(_play.bind(SKID))
		FLY:
			_cross(FLY, fly_seconds)
			_movement.tween_callback(_play.bind(LAND))
		CAT:
			_play(POINT)
			_let_the_cat_cross()
		SLEEP:
			_play(SLEEP)
			_start_moving()
			_movement.tween_property(self, "_lift", hidden_rows, jump_seconds)
		_:
			_play(step)


## Goes to the other side of the room, which takes seconds from end to end.
func _cross(animation: StringName, seconds: float) -> void:
	var place: float = randf_range(0.1, 0.3) if _place >= 0.5 else randf_range(0.7, 0.9)
	_start_moving()
	_face_left(place < _place)
	_play(animation)
	_movement.tween_property(self, "_place", place, absf(place - _place) * seconds)


func _go_back_to_mood() -> void:
	_face_left(false)
	_play(_mood)


func _pick_another(reactions: Array[StringName]) -> StringName:
	var others: Array[StringName] = reactions.duplicate()
	others.erase(_reaction)

	return others.pick_random()


func _react(reaction: StringName) -> void:
	_reaction = reaction
	match reaction:
		DANCE:
			_dance_on_the_table()
		MARCH:
			_march_on_the_table()
		BREAK_APART:
			_break_apart_and_hide()
		ZAP:
			_get_zapped()
		SWALLOWED:
			_sink_into_the_table()
		TUMBLE:
			_tumble_out()
		_:
			_play(reaction)


func _march_on_the_table() -> void:
	_start_moving()
	_play(MARCH)
	_movement.tween_property(self, "_lift", CLIMBED, jump_seconds)
	_movement.tween_callback(_parade)


func _parade() -> void:
	_start_moving()
	_movement.set_loops()
	_movement.tween_callback(_face_left.bind(true))
	_movement.tween_property(self, "_place", 0.2, cross_seconds * 0.6)
	_movement.tween_callback(_face_left.bind(false))
	_movement.tween_property(self, "_place", 0.8, cross_seconds * 0.6)


func _get_zapped() -> void:
	_start_moving()
	_lift = 0.0
	_play(ZAP)
	_movement.tween_interval(zap_seconds)
	_movement.tween_callback(_play.bind(CHARRED))
	_movement.tween_interval(shock_seconds)
	_movement.tween_property(self, "_lift", PEEKING, jump_seconds * 2.0)


func _sink_into_the_table() -> void:
	_start_moving()
	_play(JUMP)
	_movement.tween_property(self, "_lift", CLIMBED, jump_seconds)
	_movement.tween_callback(_play.bind(GLARE))
	_movement.tween_interval(shock_seconds / 2.0)
	_movement.tween_callback(_play.bind(SWALLOWED))
	# Not to the end: she would go back to her mood in plain sight.
	var seconds: float = _get_seconds(SWALLOWED) * 0.8
	_movement.tween_property(self, "_lift", SUNK, seconds)
	_come_back_peeking()


func _tumble_out() -> void:
	_start_moving()
	_play(TUMBLE)
	# Out on the left, whatever the width of the room.
	var margin: float = HALF_WIDTH * _get_zoom()
	var outside: float = -3.0 * margin / (size.x - 2.0 * margin)
	_movement.tween_property(self, "_place", outside, tumble_seconds)
	var rise: PropertyTweener = _movement.parallel().tween_property(
		self, "_lift", hidden_rows, tumble_seconds
	)
	rise.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_come_back_peeking()


## The end of a defeat that took her away: later, her head shows up in the middle.
func _come_back_peeking() -> void:
	_movement.tween_property(self, "_lift", OUT_OF_SIGHT, 0.0)
	_movement.tween_callback(_play.bind(SHOCK))
	_movement.tween_property(self, "_place", 0.5, 0.0)
	_movement.tween_interval(absence_seconds)
	_movement.tween_property(self, "_lift", PEEKING, jump_seconds * 2.0)


func _dance_on_the_table() -> void:
	_start_moving()
	_play(JUMP)
	var rise: PropertyTweener = _movement.tween_property(
		self, "_lift", hidden_rows + 5.0, jump_seconds
	)
	rise.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_movement.tween_property(self, "_lift", hidden_rows, jump_seconds / 2.0)
	_movement.tween_callback(_play.bind(DANCE))
	_movement.tween_callback(_sway)


func _sway() -> void:
	_start_moving()
	_movement.set_loops().set_trans(Tween.TRANS_SINE)
	_movement.tween_property(self, "_place", 0.35, sway_seconds)
	_movement.tween_property(self, "_place", 0.65, sway_seconds)


func _claw_and_bounce() -> void:
	_play(CLAW)
	_movement.chain().tween_interval(_get_seconds(CLAW))
	_movement.tween_callback(_bounce)


func _bounce() -> void:
	_start_moving()
	_movement.set_loops().set_trans(Tween.TRANS_QUAD)
	_movement.tween_property(self, "_lift", 5.0, jump_seconds).set_ease(Tween.EASE_OUT)
	_movement.tween_property(self, "_lift", 0.0, jump_seconds).set_ease(Tween.EASE_IN)


func _shoot_lasers() -> void:
	_start_moving()
	_lift = 0.0
	_face_left(SHOOTING_PLACE < _place)
	_play(DASH)
	var seconds: float = absf(SHOOTING_PLACE - _place) * dash_seconds
	_movement.tween_property(self, "_place", SHOOTING_PLACE, seconds)
	_movement.tween_callback(_face_left.bind(false))
	_movement.tween_callback(_play.bind(GLARE))
	_movement.tween_interval(glare_seconds)
	_movement.tween_callback(_shine.bind(_beam))
	_movement.tween_interval(_get_seconds(LASER))
	_movement.tween_callback(_play.bind(LAUGH))


func _break_apart_and_hide() -> void:
	_start_moving()
	_play(BREAK_APART)
	_movement.tween_property(self, "_lift", BROKEN, jump_seconds)
	_movement.tween_interval(_get_seconds(BREAK_APART) / 2.0)
	_movement.tween_property(self, "_lift", 0.0, jump_seconds)
	_movement.tween_interval(_get_seconds(BREAK_APART) / 2.0 + shock_seconds)
	_movement.tween_property(self, "_lift", PEEKING, jump_seconds * 2.0)


func _blow_up() -> void:
	_shine(_explosion)
	_break_apart_and_hide()


## Down behind the table as she is, and up again in bed.
func _go_to_hospital() -> void:
	_start_moving()
	_play(SHOCK)
	_movement.tween_interval(shock_seconds / 2.0)
	_movement.tween_property(self, "_lift", OUT_OF_SIGHT, jump_seconds * 2.0)
	_movement.tween_property(self, "_place", 0.5, return_seconds)
	_movement.tween_callback(_lie_in_bed.bind(OUT_OF_SIGHT))
	_movement.tween_callback(_play.bind(HOSPITAL))
	var rise: PropertyTweener = _movement.tween_property(self, "_lift", BED_LIFT, 0.6)
	rise.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _lie_in_bed(lift: float = BED_LIFT) -> void:
	_scale = BED_SIZE
	_lift = lift


func _become_a_princess() -> void:
	_play(IDLE)
	_shine(_pillar)
	_movement.chain().tween_interval(transform_seconds)
	_movement.tween_callback(_play.bind(PRINCESS))


func _let_the_cat_cross() -> void:
	_stop_the_cat()
	_cat_place = 0.0
	_cat.show()
	_cat.play(CAT)
	_cat_walk = create_tween()
	_cat_walk.tween_property(self, "_cat_place", 1.0, cat_seconds)
	_cat_walk.tween_callback(_cat.hide)


func _stop_the_cat() -> void:
	if _cat_walk:
		_cat_walk.kill()
	_cat.hide()


## Each light has its own animation, set in the scene.
func _shine(light: AnimatedSprite2D) -> void:
	light.show()
	light.play()


func _play(animation: StringName) -> void:
	_sprite.play(animation)
	if not is_animated:
		_sprite.stop()


func _get_seconds(animation: StringName) -> float:
	var frames: SpriteFrames = _sprite.sprite_frames

	return frames.get_frame_count(animation) / frames.get_animation_speed(animation)


func _face_left(is_left: bool) -> void:
	_sprite.flip_h = is_left
	_sprite.offset.x = -OFF_CENTER if is_left else OFF_CENTER


func _get_zoom() -> float:
	return size.y / visible_rows


func _place_sprite() -> void:
	if not is_node_ready():
		return

	var zoom: float = _get_zoom()
	var margin: float = HALF_WIDTH * zoom
	var picture: Vector2 = _sprite.sprite_frames.get_frame_texture(IDLE, 0).get_size()
	var feet: float = size.y + (hidden_rows - _lift) * zoom
	_sprite.scale = Vector2(zoom, zoom) * _scale
	_sprite.position.x = lerpf(margin, size.x - margin, _place)
	_sprite.position.y = feet - (FEET - picture.y / 2.0) * zoom * _scale
	_place_cat()


## On the edge of the table, in front of her.
func _place_cat() -> void:
	if not is_node_ready():
		return

	var zoom: float = _get_zoom() * CAT_SIZE
	var half: float = _cat.sprite_frames.get_frame_texture(CAT, 0).get_width() / 2.0 * zoom
	_cat.scale = Vector2(zoom, zoom)
	_cat.position.x = lerpf(-half, size.x + half, _cat_place)
	_cat.position.y = size.y - CAT_PAWS * zoom
