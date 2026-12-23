@tool
class_name RollTrack
extends Control
## The bar from 1 to 100: its green part wins, the handle marks the player's target, and the die
## rolls along it until the server says where to stop.
##
## The bar leaves half a die free at each side, so the die can stop over any number.
##
## The player drags the handle to change `target`. `roll()` knows nothing about the result; only
## `land_on()` does, and the numbers the die shows meanwhile mean nothing.

## The player moved the target.
signal target_changed(target: int)
## The die lies on the number given to `land_on()`.
signal landed

const HIGHEST_ROLL: int = 100
## Between the die and the bar.
const DIE_GAP: float = 6.0

@export_group("Roll")
## Seconds the die takes to cross the bar.
@export_range(0.2, 3.0, 0.1) var sweep_seconds: float = 0.7
## Seconds between the numbers it shows while it rolls.
@export_range(0.02, 0.5, 0.01) var shuffle_seconds: float = 0.06
## How high it hops, in die heights.
@export_range(0.0, 1.0, 0.05) var hop_height: float = 0.3
## It rolls at least this long, because the server usually answers at once.
@export_range(0.0, 3.0, 0.1) var min_roll_seconds: float = 0.9
## From the moment it heads for its number until it stops.
@export_range(0.1, 2.0, 0.1) var landing_seconds: float = 0.6

## Set by the game from its `rules`.
var min_target: int = 1
var max_target: int = HIGHEST_ROLL - 1
## The numbers over it win, or the numbers up to it.
var target: int = 50:
	set(value):
		target = clampi(value, min_target, max_target)
		_refresh()
var is_over: bool = true:
	set(value):
		is_over = value
		_refresh()
## The handle can't be dragged while a round is in play.
var disabled: bool = false

var _is_dragging: bool = false
var _seconds_rolling: float = 0.0
var _seconds_to_shuffle: float = 0.0
var _tween: Tween
## Where the die is, from 0 at the left end to 1 at the right one.
var _place: float = 0.5:
	set(value):
		_place = value
		_refresh()
## 0 on the bar, 1 at the top of a hop.
var _hop: float = 0.0:
	set(value):
		_hop = value
		_refresh()

@onready var _bar: Panel = %Bar
@onready var _win_zone: Panel = %WinZone
@onready var _handle: Panel = %Handle
@onready var _handle_label: Label = %HandleLabel
@onready var _die: Panel = %Die
@onready var _die_label: Label = %DieLabel


func _ready() -> void:
	set_process(false)
	resized.connect(_refresh)
	_refresh()


func _process(delta: float) -> void:
	_seconds_rolling += delta
	var sweep: float = pingpong(_seconds_rolling / sweep_seconds + 0.5, 1.0)
	_place = sweep
	_hop = absf(sin(_seconds_rolling / sweep_seconds * TAU))
	_die.rotation = sin(_seconds_rolling / sweep_seconds * PI) * 0.3
	_shuffle(delta)


func _gui_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button and button.button_index == MOUSE_BUTTON_LEFT:
		_is_dragging = button.pressed and not disabled
		if _is_dragging:
			_drag_to(button.position.x)
	elif event is InputEventMouseMotion and _is_dragging and not disabled:
		_drag_to((event as InputEventMouseMotion).position.x)


## Shows a number at once, without rolling.
func show_roll(number: int) -> void:
	_stop()
	_die_label.text = str(number)
	_place = _place_of(number)


## Hides the number until there is one.
func clear() -> void:
	_stop()
	_die_label.text = "?"
	_place = 0.5


## Rolls the die along the bar until `land_on()`, `show_roll()` or `clear()`.
func roll() -> void:
	_stop()
	_seconds_rolling = 0.0
	set_process(true)


## Brings the die to rest on `number`, then emits `landed`.
func land_on(number: int) -> void:
	_tween = create_tween()
	_tween.tween_interval(maxf(min_roll_seconds - _seconds_rolling, 0.0))
	_tween.tween_callback(_settle_on.bind(number))


func get_win_percent() -> int:
	return HIGHEST_ROLL - target if is_over else target


func _settle_on(number: int) -> void:
	set_process(false)
	_tween = create_tween().set_parallel()
	var slide: PropertyTweener = _tween.tween_property(
		self, "_place", _place_of(number), landing_seconds
	)
	slide.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_die, "rotation", 0.0, landing_seconds)
	var drop: PropertyTweener = _tween.tween_property(self, "_hop", 0.0, landing_seconds)
	drop.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_shuffle_until_the_end, 0.0, 1.0, landing_seconds)
	_tween.chain().tween_callback(
		func() -> void:
			_die_label.text = str(number)
			landed.emit()
	)


func _stop() -> void:
	set_process(false)
	if _tween:
		_tween.kill()
	_hop = 0.0
	_die.rotation = 0.0


func _shuffle(delta: float) -> void:
	_seconds_to_shuffle -= delta
	if _seconds_to_shuffle <= 0.0:
		_seconds_to_shuffle = shuffle_seconds
		_die_label.text = str(randi_range(1, HIGHEST_ROLL))


## The place where it stops gives the number away a moment early, so the die keeps changing.
func _shuffle_until_the_end(_progress: float) -> void:
	_shuffle(get_process_delta_time())


func _drag_to(x: float) -> void:
	var before: int = target
	target = roundi((x - _bar.position.x) / _bar.size.x * HIGHEST_ROLL)
	if target != before:
		target_changed.emit(target)


func _place_of(number: int) -> float:
	return (number - 0.5) / HIGHEST_ROLL


func _refresh() -> void:
	if not is_node_ready():
		return

	var edge: float = float(target) / HIGHEST_ROLL
	_win_zone.anchor_left = edge if is_over else 0.0
	_win_zone.anchor_right = 1.0 if is_over else edge
	_handle_label.text = str(target)
	_handle.position.x = _bar.position.x + edge * _bar.size.x - _handle.size.x / 2.0

	var floor_y: float = _bar.position.y - _die.size.y - DIE_GAP
	_die.position.x = _bar.position.x + _place * _bar.size.x - _die.size.x / 2.0
	_die.position.y = floor_y - _hop * hop_height * _die.size.y
