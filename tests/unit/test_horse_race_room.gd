extends TestCase
## The horse race with friends, played against DevHost as in the editor. The friends are made up.

const SCENE: String = "res://games/horse_race/horse_race.tscn"
## DevHost answers in 0.6 s, and the game asks for news 1.5 s later.
const UNTIL_ANSWERED: int = 40
const UNTIL_NEWS: int = 140
const RACE_SPEED: float = 6000.0
const SMALLEST: Vector2 = Vector2(360, 500)
## What the game's state can be, in its own order.
const BETTING: int = 0
const LOBBY: int = 4
const RACING: int = 5
const AGAIN: int = 7

var _game: Control
var _dev_host: DevHost
var _runner: Node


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
	# It opens on any map, and these count on the horses of one.
	_game.call("_open_map", _game.call("_find_map", "zigzag"))
	_game.call("_prepare_bet")
	_get_map().speed = RACE_SPEED
	_get_map().countdown_seconds = 0.1


func after_each() -> void:
	tree.current_scene = _runner
	_game.free()
	Host.reduced_motion = false


func test_a_room_shows_its_code_and_costs_nothing_yet() -> void:
	await _make_room()
	assert_eq(_text("Title"), "Sala %s" % Host.current_round["view"]["code"])
	assert_eq(_text("Detail"), "Pasa el código a tus amigos")
	assert_eq(Host.chips, DevHost.START_CHIPS)
	assert_eq(_button("MainButton").text, "Apostar 100")
	assert_eq(_get_rows(), 1)


func test_the_bet_is_paid_once_and_the_horse_can_change() -> void:
	await _make_room()
	_pick(2)
	await _press_and_wait("MainButton")
	assert_eq(Host.chips, DevHost.START_CHIPS - 100)
	_pick(4)
	await _wait_for_move()
	assert_eq(_get_mine()["horse"], 4.0)
	assert_eq(Host.chips, DevHost.START_CHIPS - 100)


## The game may be asking for news at that moment.
func test_a_move_waits_for_the_answer_on_its_way() -> void:
	await _make_room()
	_game.set("_until_wait", 0.0)
	await frames(2)
	assert_true(Host.is_busy(), "asking")
	_press("MainButton")
	assert_true(_button("MainButton").disabled)
	await _wait_for_move()
	assert_true(_get_mine()["horse"] != null)


func test_only_two_different_horses_make_a_race() -> void:
	_answer(_make_view([1, 1], 0))
	assert_true(_button("MainButton").disabled)
	assert_eq(_text("Detail"), "Alguien tiene que ir con otro caballo")
	_answer(_make_view([1, 2], 0))
	assert_false(_button("MainButton").disabled)
	assert_eq(_button("MainButton").text, "¡Que empiece!")
	_answer(_make_view([1, 2, null], 0))
	assert_eq(_text("Detail"), "Falta 1 por apostar")
	_answer(_make_view([1, 2], 1))
	assert_true(_button("MainButton").disabled, "only the host starts it")
	assert_eq(_button("MainButton").text, "Empieza N0")


func test_friends_race_and_the_winner_takes_the_pot() -> void:
	await _join_and_race("win")
	var view: Dictionary = Host.current_round["view"]
	assert_eq(int(_game.get("_state")), AGAIN)
	assert_true(_text("Detail").contains("e llevas "))
	assert_eq(Host.chips, DevHost.START_CHIPS - 1000 + int(Host.current_round["prizeChips"]))
	assert_true(view["players"].any(_is_winner.bind(view)), "someone backed her")


func test_a_defeat_costs_the_bet_and_the_room_can_go_on() -> void:
	await _join_and_race("loss")
	assert_eq(_text("Detail"), "Pierdes 1.000 fichas")
	await _press_and_wait("MainButton")
	assert_eq(int(_game.get("_state")), LOBBY)
	assert_eq(_text("Title"), "Sala 48213")


func test_everyone_can_see_who_goes_with_each_horse() -> void:
	var view: Dictionary = _make_view([2, 2, 0], 1)
	view["phase"] = "racing"
	view["horses"] = [0, 1, 2, 3, 4, 5]
	view["race"] = _make_race()
	_answer(view)
	await frames(2)
	for racer: Racer in _get_map().get_node("%Horses").get_children():
		var names: Array[String] = ["N2", "", "N0, Tú", "", "", ""]
		assert_eq(racer.caption, names[racer.horse])


## One nobody backed gets there first: she goes out of the way and the race doesn't end.
func test_a_horse_without_backers_does_not_win() -> void:
	var view: Dictionary = _make_view([2, 0], 0)
	view["phase"] = "racing"
	view["horses"] = [0, 1, 2, 3, 4, 5]
	view["race"] = _make_race()
	_get_map().draw_seconds = 0.0
	_get_map().speed = 1000.0
	_answer(view)
	var passed: Array[int] = []
	_get_map().passed_by.connect(func(horse: int) -> void: passed.append(horse))
	await frames(45)
	assert_eq(passed, [1] as Array[int])
	assert_eq(_text("Title"), "¡Llega el azul!")
	assert_eq(int(_game.get("_state")), RACING)
	assert_true((_get_map().get_node("%Horses").get_child(1) as Racer).modulate.a < 1.0)


func test_leaving_gives_the_bet_back() -> void:
	await _make_room()
	await _press_and_wait("MainButton")
	await _press_and_wait("SideButton")
	assert_eq(_text("Title"), "Estás fuera de la sala")
	assert_eq(_text("Detail"), "Recuperas 100 fichas")
	assert_eq(Host.chips, DevHost.START_CHIPS)
	assert_eq(int(_game.get("_state")), BETTING)


func test_a_code_without_a_room_goes_back_to_the_start() -> void:
	_press("SideButton")
	_press("SideButton")
	_type_code("00000")
	await frames(UNTIL_ANSWERED)
	assert_eq(_text("Title"), "Elige tu caballo")
	assert_true(_button("SideButton").is_visible_in_tree())


func test_a_room_the_player_cannot_pay_lets_them_look() -> void:
	_dev_host.set("_chips", 150)
	await _join()
	assert_true(_button("MainButton").disabled)
	assert_eq(_button("MainButton").text, "Te faltan fichas")
	assert_false(_button("SideButton").disabled)


func test_a_room_comes_back_after_loading_the_page_again() -> void:
	Host.current_round = _make_round(_make_view([3, null], 1))
	Host.initialized.emit()
	assert_eq(int(_game.get("_state")), LOBBY)
	assert_eq(_get_rows(), 2)
	assert_eq(_button("MainButton").text, "Apostar 1.000")


func test_a_room_that_started_without_the_player_says_so() -> void:
	_answer(_make_view([1, null], 1))
	var round: Dictionary = _make_round(_make_view([1, 2], 1))
	round["state"] = "settled"
	round["prizeChips"] = 0
	round["view"]["phase"] = "left"
	round["view"]["you"] = null
	Host.current_round = round
	Host.round_received.emit(round)
	assert_eq(_text("Title"), "Estás fuera de la sala")
	assert_eq(_text("Detail"), "No has gastado nada")


func test_every_step_fits_on_a_small_phone() -> void:
	_game.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_game.size = SMALLEST
	await frames(2)
	_press("SideButton")
	await _check_fit("the menu")
	_press("SideButton")
	await _check_fit("the code")
	_press("BackButton")
	_press("BackButton")
	await _check_fit("alone")
	_answer(_make_view([1, 2, 3, 4, 5, null], 5))
	await _check_fit("a full room")


func _check_fit(where: String) -> void:
	await frames(2)
	assert_eq(_game.size, SMALLEST, where)
	var whole: Rect2 = _game.get_global_rect()
	for node: Node in _game.find_children("*", "Button", true, false):
		var button: Button = node
		if button.is_visible_in_tree():
			var room: Rect2 = button.get_global_rect()
			assert_true(whole.encloses(room), "%s: %s %s" % [where, button.text, room])
			assert_true(room.size.x >= 40.0 and room.size.y >= 40.0, button.text)
	var stage: Control = _game.get_node("Column/Stage")
	var board: Control = _game.get_node("%RoomBoard")
	if board.visible:
		assert_true(stage.get_global_rect().encloses(board.get_global_rect()), where)


func _make_room() -> void:
	_press("SideButton")
	await _press_and_wait("MainButton")


func _join() -> void:
	_press("SideButton")
	_press("SideButton")
	_type_code("48213")
	await frames(UNTIL_ANSWERED)


## Goes into a friend's room, bets, and lets them start.
func _join_and_race(result: String) -> void:
	await _join()
	_dev_host.forced_result = result
	await _press_and_wait("MainButton")
	for tries: int in 30:
		if int(_game.get("_state")) == AGAIN:
			return
		# The friends may all be on the same horse: then the player changes.
		if _text("Detail").begins_with("Alguien"):
			_pick(posmod(int(_get_mine()["horse"]) + 1, 6))
		await frames(UNTIL_NEWS)
	assert_true(false, "the race never came")


func _type_code(code: String) -> void:
	var pad: CodePad = _game.get_node("%CodePad")
	assert_true(pad.is_visible_in_tree())
	for digit: String in code:
		(pad.get_child(CodePad.DIGITS.find(digit)) as Button).pressed.emit()


func _press(button_name: String) -> void:
	_button(button_name).pressed.emit()


func _press_and_wait(button_name: String) -> void:
	_press(button_name)
	await _wait_for_move()


func _wait_for_move() -> void:
	for frame: int in UNTIL_NEWS:
		await frames(1)
		if not Host.is_busy() and not _game.get("_is_moving"):
			return


func _pick(horse: int) -> void:
	(_game.get_node("%HorsePicker").get_child(horse) as Button).pressed.emit()


## As if the server answered with that room.
func _answer(view: Dictionary) -> void:
	Host.current_round = _make_round(view)
	Host.round_received.emit(Host.current_round)


func _make_round(view: Dictionary) -> Dictionary:
	return {
		"id": 90,
		"state": "open",
		"seq": 0,
		"stakedChips": 0,
		"prizeChips": null,
		"view": view.duplicate(true),
	}


## A room with a player for each of `horses`, `null` for one who hasn't bet.
func _make_view(horses: Array, you: int) -> Dictionary:
	var players: Array = []
	for index: int in horses.size():
		players.append({"name": "N%d" % index, "horse": horses[index]})

	return {
		"phase": "waiting",
		"code": "48213",
		"map": "zigzag",
		"entryChips": 1000,
		"potChips": 975 * horses.size(),
		"players": players,
		"you": you,
		"horses": null,
		"race": null,
	}


## The second horse arrives after 300, and the third wins after 3000.
func _make_race() -> Dictionary:
	var paths: Array = []
	for horse: int in 6:
		var end: int = 300 if horse == 1 else 3000
		paths.append([[0, 100 + horse * 100, 800], [end, 100 + horse * 100, 500]])

	return {"winner": 2, "distance": 3000, "paths": paths}


func _is_winner(player: Dictionary, view: Dictionary) -> bool:
	return player["horse"] == view["horses"][int(view["race"]["winner"])]


func _get_mine() -> Dictionary:
	var view: Dictionary = Host.current_round["view"]

	return view["players"][int(view["you"])]


func _get_rows() -> int:
	return _game.get_node("%RoomBoard").get_child_count()


func _get_map() -> RaceMap:
	return _game.get_node("%Track").get_child(0)


func _button(button_name: String) -> Button:
	return _game.get_node("%" + button_name)


func _text(label_name: String) -> String:
	return (_game.get_node("%" + label_name) as Label).text
