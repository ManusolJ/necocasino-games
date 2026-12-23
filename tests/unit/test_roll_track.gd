extends TestCase
## The bar and the die on their own, without the game around them.

var _track: RollTrack


func before_each() -> void:
	_track = (load("res://games/dice/roll_track.tscn") as PackedScene).instantiate()
	tree.root.add_child(_track)
	_track.size = Vector2(200, 148)
	_track.min_target = 5
	_track.max_target = 95


func after_each() -> void:
	_track.free()


func test_the_die_stops_on_the_number_it_is_told() -> void:
	var die: Control = _track.get_node("%Die")
	for number: int in [100, 1, 37]:
		_track.roll()
		await frames(5)
		_track.land_on(number)
		await _track.landed
		assert_eq((_track.get_node("%DieLabel") as Label).text, str(number))
		var center: float = die.position.x + die.size.x / 2.0
		assert_true(absf(center - _x_of(number - 0.5)) < 0.01, "%d" % number)
		assert_true(die.position.x >= 0.0 and die.position.x + die.size.x <= _track.size.x)


func test_an_instant_answer_still_gets_a_proper_roll() -> void:
	var start: int = Engine.get_process_frames()
	_track.roll()
	_track.land_on(50)
	await _track.landed
	assert_true(Engine.get_process_frames() - start > _track.min_roll_seconds * 60.0)


## The strip has to match what the server counts as a win: the numbers over the target, or up to it.
func test_the_green_part_is_what_wins() -> void:
	var win_zone: Control = _track.get_node("%WinZone")
	_track.target = 80
	_track.is_over = true
	assert_eq(_track.get_win_percent(), 20)
	assert_eq([win_zone.anchor_left, win_zone.anchor_right], [0.8, 1.0].map(_as_single))
	_track.is_over = false
	assert_eq(_track.get_win_percent(), 80)
	assert_eq([win_zone.anchor_left, win_zone.anchor_right], [0.0, 0.8].map(_as_single))


func test_dragging_stays_within_the_limits() -> void:
	var seen: Array[int] = []
	_track.target_changed.connect(func(target: int) -> void: seen.append(target))
	_drag(_x_of(30.0), _track.size.x)
	_drag(_x_of(30.0), 0.0)
	assert_eq(seen, [30, 95, 30, 5] as Array[int])


## Touching the handle without moving it isn't a new bet.
func test_touching_the_handle_changes_nothing() -> void:
	var handle: Control = _track.get_node("%Handle")
	for target: int in [5, 50, 95]:
		_track.target = target
		var center: float = handle.position.x + handle.size.x / 2.0
		_drag(center, center)
		assert_eq(_track.target, target)


func test_a_round_in_play_holds_the_handle() -> void:
	_track.disabled = true
	_drag(_x_of(30.0), _x_of(60.0))
	assert_eq(_track.target, 50)


## Where a number is on the bar.
func _x_of(number: float) -> float:
	var bar: Control = _track.get_node("%Bar")
	return bar.position.x + number / RollTrack.HIGHEST_ROLL * bar.size.x


## Anchors are stored with less precision than a float has.
func _as_single(value: float) -> float:
	return Vector2(value, 0.0).x


func _drag(from: float, to: float) -> void:
	_send_button(from, true)
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position.x = to
	_track.call("_gui_input", motion)
	_send_button(to, false)


func _send_button(x: float, is_pressed: bool) -> void:
	var button: InputEventMouseButton = InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = is_pressed
	button.position.x = x
	_track.call("_gui_input", button)
