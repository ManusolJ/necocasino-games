extends TestCase
## Dice, played against DevHost as in the editor. The money and the order of things, which every
## one-step game shares, are tested with the coin toss.

const SCENE: String = "res://games/dice/dice.tscn"
## DevHost answers in 0.6 s, and the die takes at most a second and a half more to stop.
const UNTIL_ANSWERED: int = 40
const UNTIL_LANDED: int = 120

var _game: Control
var _dev_host: DevHost
var _runner: Node


func before_each() -> void:
	_runner = tree.current_scene
	_dev_host = Host.get_node("Backend")
	_dev_host.set("_chips", DevHost.START_CHIPS)
	_game = (load(SCENE) as PackedScene).instantiate()
	tree.root.add_child(_game)
	# DevHost works out which game is running from the current scene.
	tree.current_scene = _game
	await frames(UNTIL_ANSWERED)


func after_each() -> void:
	tree.current_scene = _runner
	_game.free()


## Never more than the API pays: 97,5 / 95 is 1,026…, and 97,5 / 7 is 13,928…
func test_it_says_the_chance_and_what_it_pays() -> void:
	assert_eq(_text("Detail"), "50% de acertar, ×1,95")
	_track().target = 5
	_press("TargetMore")
	_press("TargetMore")
	_button("Under").button_pressed = true
	assert_eq(_text("Detail"), "7% de acertar, ×13,92")
	_track().target = 95
	_press("TargetMore")
	assert_eq(_text("Detail"), "95% de acertar, ×1,02")
	assert_true(_button("TargetMore").disabled)


func test_the_bet_reaches_the_server_as_it_reads() -> void:
	_track().target = 21
	_press("TargetLess")
	_button("Under").button_pressed = true
	assert_eq(_button("Under").text, "Hasta 20")
	await _play("win")
	assert_eq(Host.current_round["view"]["target"], 20.0)
	assert_eq(Host.current_round["view"]["direction"], "under")
	assert_eq(_text("Title"), "¡Ha salido %d!" % Host.current_round["view"]["roll"])
	assert_eq(_text("Detail"), "Te llevas 487 fichas")


func test_a_new_bet_forgets_the_last_result() -> void:
	await _play("loss")
	assert_eq(_text("Detail"), "Pierdes 100 fichas")
	_press("TargetMore")
	assert_eq(_text("Title"), "Elige tu número")
	assert_eq(_die_text(), "?")


func test_the_bet_is_held_while_the_die_rolls() -> void:
	_dev_host.forced_result = "win"
	_press("PlayButton")
	for button_name: String in ["Under", "Over", "TargetLess", "TargetMore", "PlayButton"]:
		assert_true(_button(button_name).disabled, button_name)
	assert_true(_track().disabled)
	await frames(UNTIL_ANSWERED + UNTIL_LANDED)
	assert_false(_button("Over").disabled)


func test_a_refusal_stops_the_die() -> void:
	_dev_host.forced_result = "unavailable"
	_press("PlayButton")
	await frames(UNTIL_ANSWERED)
	assert_false(_track().is_processing())
	assert_eq(_die_text(), "?")
	assert_false(_button("PlayButton").disabled)


func test_reduced_motion_shows_the_roll_at_once() -> void:
	Host.reduced_motion = true
	_dev_host.forced_result = "win"
	_press("PlayButton")
	assert_false(_track().is_processing())
	await frames(UNTIL_ANSWERED)
	assert_eq(_die_text(), "%d" % Host.current_round["view"]["roll"])
	assert_eq(_text("Detail"), "Te llevas 195 fichas")


func _play(result: String) -> void:
	_dev_host.forced_result = result
	_press("PlayButton")
	await frames(UNTIL_ANSWERED + UNTIL_LANDED)


func _track() -> RollTrack:
	return _game.get_node("%RollTrack")


func _die_text() -> String:
	return (_track().get_node("%DieLabel") as Label).text


func _press(button_name: String) -> void:
	_button(button_name).pressed.emit()


func _button(button_name: String) -> Button:
	return _game.get_node("%" + button_name)


func _text(label_name: String) -> String:
	return (_game.get_node("%" + label_name) as Label).text
