extends TestCase
## The coin toss, played against DevHost as in the editor.

const SCENE: String = "res://games/coin_toss/coin_toss.tscn"
## DevHost answers in 0.6 s, and the coin takes at most two seconds more to land.
const UNTIL_ANSWERED: int = 40
const UNTIL_LANDED: int = 180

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


## With 10.000 chips left after losing, an entry of 50.000 dropping early would give it away.
func test_nothing_gives_the_result_away_before_the_coin_lands() -> void:
	_set_balance(60000)
	_press("MaxButton")
	_throw("loss")
	await frames(UNTIL_ANSWERED)
	assert_eq(Host.current_round["state"], "settled", "the answer is here")
	assert_eq(_text("Title"), "¡Al aire!")
	assert_eq(_picker().entry, DevHost.MAX_ENTRY_CHIPS)
	assert_false(Host.get("_answered_request_id") == "", "the site must not be told yet")

	await frames(UNTIL_LANDED)
	assert_eq(_text("Title"), "Ha salido cruz")
	assert_eq(_text("Detail"), "Pierdes 50.000 fichas")
	assert_eq(Host.get("_answered_request_id"), "", "the site was told")


func test_a_win_shows_the_whole_prize() -> void:
	(_game.get_node("%Tails") as Button).button_pressed = true
	_throw("win")
	await frames(UNTIL_ANSWERED + UNTIL_LANDED)
	assert_eq(_text("Title"), "¡Ha salido cruz!")
	assert_eq(_text("Detail"), "Te llevas 195 fichas")


func test_a_double_tap_pays_once() -> void:
	_throw("loss")
	_throw("loss")
	await frames(UNTIL_ANSWERED + UNTIL_LANDED)
	assert_eq(Host.chips, DevHost.START_CHIPS - DevHost.MIN_ENTRY_CHIPS)


func test_a_refusal_puts_everything_back() -> void:
	_throw("unavailable")
	await frames(UNTIL_ANSWERED)
	assert_eq(_text("Title"), "Elige un lado")
	assert_false(_button("PlayButton").disabled)
	assert_eq((_game.get_node("%Coin") as Coin).get("_height"), 0.0)


func test_reduced_motion_shows_the_result_at_once() -> void:
	Host.reduced_motion = true
	_throw("win")
	await frames(UNTIL_ANSWERED)
	assert_eq(_text("Title"), "¡Ha salido cara!")


func test_without_chips_the_game_says_so() -> void:
	_set_balance(DevHost.MIN_ENTRY_CHIPS - 1)
	assert_true(_button("PlayButton").disabled)
	assert_eq(_button("PlayButton").text, "Te faltan fichas")


func _set_balance(chips: int) -> void:
	_dev_host.set("_chips", chips)
	_dev_host.message_received.emit({"type": "chips", "chips": chips})


func _throw(result: String) -> void:
	_dev_host.forced_result = result
	_button("PlayButton").pressed.emit()


func _press(button_name: String) -> void:
	(_picker().get_node("%" + button_name) as Button).pressed.emit()


func _picker() -> EntryPicker:
	return _game.get_node("%EntryPicker")


func _button(button_name: String) -> Button:
	return _game.get_node("%" + button_name)


func _text(label_name: String) -> String:
	return (_game.get_node("%" + label_name) as Label).text
