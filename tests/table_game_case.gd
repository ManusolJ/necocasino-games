class_name TableGameCase
extends TestCase
## Base of the tests of the games between players (`TableGame`): opens the game's scene, and plays
## it against DevHost, as in the editor, or against answers made up by the test.

## DevHost answers in 0.6 s.
const UNTIL_ANSWERED: int = 40
## The smallest thing a finger can hit, and the smallest screen.
const TOUCH: float = 40.0
const SMALLEST: Vector2 = Vector2(360, 500)
## What the game's state can be, in its own order.
const IDLE: int = 0
const BUSY: int = 1
const LOBBY: int = 2
const TURN: int = 3
const PICKED: int = 4

var _game: Control
var _dev_host: DevHost
var _runner: Node


func before_each() -> void:
	_runner = tree.current_scene
	_dev_host = Host.get_node("Backend")
	_dev_host.set("_chips", DevHost.START_CHIPS)
	_dev_host.set("_round", {})
	_game = (load(_get_scene()) as PackedScene).instantiate()
	tree.root.add_child(_game)
	# DevHost works out which game is running from the current scene.
	tree.current_scene = _game
	await frames(UNTIL_ANSWERED)


func after_each() -> void:
	tree.current_scene = _runner
	_game.free()


## The game's main scene. Every test script says its own.
func _get_scene() -> String:
	return ""


## As if the page had been loaded again halfway through a round.
func _restore(view: Dictionary) -> void:
	var init: Dictionary = _dev_host.call("_init_message")
	init["round"] = _make_round(view)
	_dev_host.message_received.emit(init)


## The answer to `wait`, or to a pick.
func _answer(view: Dictionary) -> void:
	_dev_host.message_received.emit(
		{"type": "round", "requestId": "x", "round": _make_round(view), "chips": 1000}
	)


## The answer that ends the round.
func _answer_with_the_end(view: Dictionary, prize: int) -> void:
	var over: Dictionary = _make_round(view)
	over.merge({"state": "settled", "prizeChips": prize}, true)
	_dev_host.message_received.emit(
		{"type": "round", "requestId": "x", "round": over, "chips": 1000}
	)


## The server closed the round meanwhile, and says so with a refusal.
func _settle(view: Dictionary, prize: int) -> void:
	var over: Dictionary = Host.current_round.duplicate(true)
	over.merge({"state": "settled", "prizeChips": prize, "view": view}, true)
	_dev_host.message_received.emit(
		{"type": "error", "requestId": "x", "code": "round_settled", "round": over}
	)


func _make_round(view: Dictionary) -> Dictionary:
	return {
		"id": 7,
		"state": "open",
		"seq": 1,
		"stakedChips": 500,
		"prizeChips": null,
		"view": view.duplicate(true),
	}


## Pays, and waits until everyone is there and the game starts.
func _open() -> void:
	_press("PlayButton")
	await _wait(TURN)


## Presses one of the moves, and waits until it is her turn again or the round is over.
func _move(button_name: String, result: String = "") -> void:
	_dev_host.forced_result = result
	_press(button_name)
	await _settle_turn()


func _settle_turn() -> void:
	while _game.get("_state") not in [IDLE, TURN]:
		_game.set("_until_wait", 0.0)
		await frames(1)


## Doesn't wait between one question and the next.
func _wait(state: int) -> void:
	while _game.get("_state") != state:
		_game.set("_until_wait", 0.0)
		await frames(1)


func _resize(size: Vector2) -> void:
	_game.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_game.size = size
	await frames(2)


func _press(button_name: String) -> void:
	_button(button_name).pressed.emit()


func _button(button_name: String) -> Button:
	return _game.get_node("%" + button_name)


func _text(label_name: String) -> String:
	return (_game.get_node("%" + label_name) as Label).text
