extends TestCase
## The rocket to the moon, played against DevHost as in the editor.

const SCENE: String = "res://games/moon_rocket/moon_rocket.tscn"
const RULES: String = "res://games/moon_rocket/moon_rocket_dev_rules.gd"
## DevHost answers in 0.6 s.
const UNTIL_ANSWERED: int = 40
const TOUCH: float = 40.0
const SMALLEST: Vector2 = Vector2(360, 500)
## What the game's state can be, in its own order.
const IDLE: int = 0
const FLYING: int = 2
const JUMPING: int = 3
## An explosion that never comes: this one gets to the moon.
const NEVER: int = 5001

var _game: Control
var _dev_host: DevHost
var _runner: Node
var _rules: Script = load(RULES)


func before_each() -> void:
	_runner = tree.current_scene
	_dev_host = Host.get_node("Backend")
	_dev_host.set("_chips", DevHost.START_CHIPS)
	_dev_host.set("_round", {})
	_game = (load(SCENE) as PackedScene).instantiate()
	tree.root.add_child(_game)
	# DevHost works out which game is running from the current scene.
	tree.current_scene = _game
	await frames(UNTIL_ANSWERED)


func after_each() -> void:
	tree.current_scene = _runner
	_game.free()


func test_a_jump_pays_the_height_on_screen() -> void:
	await _launch(NEVER)
	await frames(200)
	var height: int = _get_height()
	assert_true(height > 130, "it climbs")
	_press("JumpButton")
	await _wait(IDLE)
	assert_eq(int(Host.current_round["view"]["height"]), height)
	assert_eq(_text("Title"), "¡Saltas en %s!" % RocketStage.describe_height(height))
	assert_eq(_text("Detail"), "Te llevas %d fichas" % height)
	assert_eq(Host.chips, DevHost.START_CHIPS - 100 + height)


## She saw it in time. That the answer takes long is not her fault.
func test_a_slow_connection_does_not_cost_the_player_anything() -> void:
	await _launch(NEVER)
	await frames(60)
	while not Host.is_busy():
		await frames(1)
	var height: int = _get_height()
	_rules.set("_explosion", height + 1)
	_press("JumpButton")
	assert_eq(int(_game.get("_state")), JUMPING, "it waits for the other answer")
	await _wait(IDLE)
	assert_eq(int(Host.current_round["prizeChips"]), height)


func test_a_jump_after_the_explosion_is_late() -> void:
	await _launch(NEVER)
	await frames(100)
	_rules.set("_explosion", 105)
	_press("JumpButton")
	await _wait(IDLE)
	assert_eq(_text("Title"), "¡Tarde! Explotó en ×1,05")
	assert_eq(_text("Detail"), "Pierdes 100 fichas")


func test_it_blows_up_with_her_inside() -> void:
	await _launch(120)
	while Host.has_open_round():
		await frames(1)
	assert_eq(_text("Title"), "¡Pum! Explotó en ×1,20")
	assert_eq(_text("Counter"), "×1,20", "where it was, even if the news came later")
	assert_false((_game.get_node("%Rocket") as Node2D).visible)
	await _wait(IDLE)
	assert_eq(_text("Detail"), "Pierdes 100 fichas")
	assert_eq(Host.chips, DevHost.START_CHIPS - 100)
	assert_eq(Host.get("_answered_request_id"), "", "the site was told")


func test_the_moon_pays_without_jumping() -> void:
	await _launch(NEVER)
	_fly_to(4990.0)
	await _wait(IDLE)
	assert_eq(_text("Title"), "¡Has llegado a la luna!")
	assert_eq(_text("Detail"), "Te llevas 5.000 fichas")
	assert_eq((_game.get_node("%Sky") as RocketSky).landing, 1.0)


## The jump button shows up where the player has just tapped to pay.
func test_a_double_tap_does_not_jump() -> void:
	_press("PlayButton")
	assert_true(_button("JumpButton").disabled)
	await _wait(FLYING)
	await frames(5)
	assert_true(_button("JumpButton").disabled)
	_tap_the_stage()
	assert_eq(int(_game.get("_state")), FLYING)
	await frames(40)
	assert_false(_button("JumpButton").disabled)


func test_a_tap_on_the_stage_jumps_too() -> void:
	await _launch(NEVER)
	await frames(60)
	_tap_the_stage()
	assert_eq(int(_game.get("_state")), JUMPING)


## Without news it can't go on for long: it might not be there any more.
func test_the_rocket_waits_for_news() -> void:
	await _launch(NEVER)
	await frames(60)
	while Host.is_busy():
		await frames(1)
	_game.set("_silence", 10.0)
	_game.set("_until_request", 10.0)
	var height: int = _get_height()
	await frames(20)
	assert_eq(_get_height(), height)


func test_a_page_that_was_asleep_does_not_leap_ahead() -> void:
	await _launch(NEVER)
	var before: float = _game.get("_flown")
	_game.call("_climb", 30.0)
	assert_true(float(_game.get("_flown")) - before <= 0.11)


func test_a_jump_that_does_not_get_there_is_sent_again() -> void:
	await _launch(NEVER)
	await frames(60)
	while Host.is_busy():
		await frames(1)
	var height: int = _get_height()
	_dev_host.forced_result = "unavailable"
	_press("JumpButton")
	await _wait(IDLE)
	assert_eq(int(Host.current_round["prizeChips"]), height)


func test_a_refused_entry_goes_back_to_the_ground() -> void:
	_dev_host.forced_result = "unavailable"
	_press("PlayButton")
	await _wait(IDLE)
	assert_eq(_text("Title"), "¿A la luna, nya?")
	assert_false((_game.get_node("%Flame") as Node2D).visible)
	assert_false(_button("PlayButton").disabled)


func test_a_flight_left_halfway_goes_on() -> void:
	var init: Dictionary = _dev_host.call("_init_message")
	init["round"] = {
		"id": 7,
		"state": "open",
		"seq": 4,
		"stakedChips": 500,
		"prizeChips": null,
		"view": {"height": 230, "explosion": null, "outcome": null},
	}
	_dev_host.message_received.emit(init)
	assert_eq(int(_game.get("_state")), FLYING)
	assert_eq(_get_height(), 230)
	assert_true(_button("JumpButton").disabled, "first she has to see where she is")


## The empty rocket is still flying when she pays again.
func test_a_new_flight_clears_the_last_one() -> void:
	await _launch(400)
	_fly_to(200.0)
	await frames(40)
	_press("JumpButton")
	await _wait(IDLE)
	assert_true((_game.get_node("%Jumper") as Node2D).visible)
	await _launch(NEVER)
	await frames(100)
	assert_false((_game.get_node("%Jumper") as Node2D).visible)
	assert_true((_game.get_node("%Rocket") as Node2D).visible)
	assert_true((_game.get_node("%Pilot") as Node2D).visible)
	assert_false((_game.get_node("%Caption") as Label).visible)


func test_where_it_would_have_blown_up_is_told_after_the_jump() -> void:
	await _launch(400)
	_fly_to(200.0)
	await frames(40)
	_press("JumpButton")
	await _wait(IDLE)
	assert_true(_text("Counter") != "×4,00", "not yet")
	await frames(90)
	assert_eq(_text("Counter"), "×4,00")
	assert_eq(_text("Caption"), "Aquí habría explotado")


func test_reduced_motion_shows_the_end_at_once() -> void:
	Host.reduced_motion = true
	await _launch(400)
	_fly_to(200.0)
	await frames(40)
	_press("JumpButton")
	while Host.has_open_round():
		await frames(1)
	assert_eq(int(_game.get("_state")), IDLE)
	assert_eq(_text("Counter"), "×4,00")
	assert_true(_text("Title").begins_with("¡Saltas en ×2"))


func test_everything_fits_on_the_smallest_phone_and_on_a_desktop() -> void:
	await _launch(NEVER)
	_fly_to(4000.0)
	for screen: Vector2 in [SMALLEST, Vector2(888, 500)]:
		_game.set_anchors_preset(Control.PRESET_TOP_LEFT)
		_game.size = screen
		await frames(3)
		assert_eq(_game.size, screen, "it all fits")
		var stage: Control = _game.get_node("%RocketStage")
		assert_true(stage.clip_contents)
		var rocket: Node2D = _game.get_node("%Rocket")
		var half: float = RocketStage.ROCKET_HEIGHT / 2.0 * rocket.scale.y
		var counter: Rect2 = (_game.get_node("%Counter") as Label).get_global_rect()
		assert_true(rocket.global_position.y + half <= stage.get_global_rect().end.y)
		assert_true(rocket.global_position.y - half >= counter.end.y - 14.0, "over the number")
		assert_true(_button("JumpButton").size.y >= TOUCH)
		assert_true(_game.get_global_rect().encloses(_button("JumpButton").get_global_rect()))


## The chance of getting past a height is what makes the game fair, so it is worth a big sample.
func test_the_dev_rules_pay_the_same_wherever_she_jumps() -> void:
	for target: int in [110, 200, 400]:
		var paid: float = 0.0
		for index: int in 40000:
			var result: Dictionary = _rules.call("open_round", {}, {}, "")
			var game_round: Dictionary = {"stakedChips": 100, "view": result["view"]}
			result = _rules.call("act", game_round, "jump", {"height": target}, "")
			paid += result["prizeChips"]
		var share: float = paid / 40000.0 / 100.0
		assert_true(absf(share - 0.975) < 0.04, "×%.2f gives back %.3f" % [target / 100.0, share])


func test_the_dev_rules_do_not_tell_where_it_blows_up() -> void:
	var opened: Dictionary = _rules.call("open_round", {}, {}, "win")
	assert_eq(opened["view"]["explosion"], null)
	var game_round: Dictionary = {"stakedChips": 100, "view": opened["view"]}
	var later: Dictionary = _rules.call("act", game_round, "wait", {"height": 150}, "")
	assert_eq(later["view"], {"height": 150, "explosion": null, "outcome": null})


func test_the_dev_rules_refuse_what_is_not_allowed() -> void:
	var view: Dictionary = {"height": 150, "explosion": null, "outcome": null}
	var game_round: Dictionary = {"stakedChips": 100, "view": view}
	_rules.set("_explosion", NEVER)
	for input: Dictionary in [{}, {"height": 149}, {"height": 5001}, {"height": "200"}]:
		for action: String in ["wait", "jump"]:
			var result: Dictionary = _rules.call("act", game_round, action, input, "")
			assert_eq(result.get("error"), "invalid_input", "%s %s" % [action, input])
	view["height"] = 100
	var low: Dictionary = _rules.call("act", game_round, "jump", {"height": 100}, "")
	assert_eq(low.get("error"), "invalid_input", "the ground doesn't pay")
	assert_eq(_rules.call("act", game_round, "stay", {}, "").get("error"), "action_not_allowed")


## Pays, and waits until it flies. It blows up at `explosion`.
func _launch(explosion: int) -> void:
	_press("PlayButton")
	await _wait(FLYING)
	_rules.set("_explosion", explosion)


func _fly_to(height: float) -> void:
	_game.set("_flown", _game.call("_get_seconds", height))


func _wait(state: int) -> void:
	while _game.get("_state") != state:
		await frames(1)


func _get_height() -> int:
	return _game.call("_get_height")


func _tap_the_stage() -> void:
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	_game.get_node("%RocketStage").call("_gui_input", click)


func _press(button_name: String) -> void:
	_button(button_name).pressed.emit()


func _button(button_name: String) -> Button:
	return _game.get_node("%" + button_name)


func _text(label_name: String) -> String:
	return (_game.get_node("%" + label_name) as Label).text
