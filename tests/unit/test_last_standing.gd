extends TestCase
## The last one standing, played against DevHost as in the editor.

const SCENE: String = "res://games/last_standing/last_standing.tscn"
const RULES: String = "res://games/last_standing/last_standing_dev_rules.gd"
## DevHost answers in 0.6 s.
const UNTIL_ANSWERED: int = 40
## The smallest thing a finger can hit, and the smallest screen.
const TOUCH: float = 40.0
const SMALLEST: Vector2 = Vector2(360, 500)
## What the game's state can be, in its own order.
const IDLE: int = 0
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
	_game = (load(SCENE) as PackedScene).instantiate()
	tree.root.add_child(_game)
	# DevHost works out which game is running from the current scene.
	tree.current_scene = _game
	await frames(UNTIL_ANSWERED)


func after_each() -> void:
	tree.current_scene = _runner
	_game.free()


## The rivals are other players: nobody is there until they come.
func test_the_player_is_alone_until_others_come() -> void:
	assert_eq(_get_visible_people(), 1)
	_restore(_make_lobby(1, null))
	assert_eq(_get_visible_people(), 1)
	assert_eq(_text("Title"), "Esperando jugadores…")
	assert_true(_button("LeaveButton").is_visible_in_tree())
	_answer(_make_lobby(3, 12))
	assert_eq(_get_visible_people(), 3)
	assert_eq(_text("Title"), "Empieza en 12")
	assert_eq(_text("Detail"), "Sois 3 de 8. Bote: 1.462 fichas")


func test_someone_can_go_before_the_start() -> void:
	_restore(_make_lobby(4, 12))
	_answer(_make_lobby(2, 10))
	await frames(1)
	assert_eq(_get_visible_people(), 2)


func test_leaving_gives_the_entry_back() -> void:
	_press("PlayButton")
	await _wait(LOBBY)
	assert_eq(Host.chips, DevHost.START_CHIPS - 100)
	_press("LeaveButton")
	assert_true(_button("LeaveButton").disabled)
	await _wait(IDLE)
	assert_eq(Host.chips, DevHost.START_CHIPS)
	assert_eq(_text("Title"), "Te has ido")
	assert_eq(_text("Detail"), "Recuperas 100 fichas")
	assert_true(_button("PlayButton").is_visible_in_tree())


## The game may be asking for news at that moment.
func test_leaving_waits_for_the_answer_on_its_way() -> void:
	_press("PlayButton")
	await _wait(LOBBY)
	_game.set("_until_wait", 0.0)
	await frames(2)
	assert_true(Host.is_busy(), "asking")
	_press("LeaveButton")
	await _wait(IDLE)
	assert_eq(_text("Title"), "Te has ido")


func test_the_game_says_who_is_late_without_saying_what_the_others_picked() -> void:
	var view: Dictionary = _make_view([3, 1, 7], [0, 0, 0], [1, 3, 5, 7])
	_restore(view)
	view["yourPick"] = 5
	view["players"][0]["hasPicked"] = true
	view["players"][1]["hasPicked"] = true
	_answer(view)
	assert_eq(_text("Title"), "Ya has elegido")
	assert_eq(_text("Detail"), "Falta N2")
	assert_eq(int(_game.get("_state")), PICKED)


## After loading the page again, with the pick already sent.
func test_a_pick_already_sent_comes_back() -> void:
	var view: Dictionary = _make_view([3, 1], [0, 0], [1, 3, 5])
	view["yourPick"] = 5
	view["players"][0]["hasPicked"] = true
	_restore(view)
	assert_eq(_arena().get_player_tile(), 5)
	assert_eq(int(_game.get("_state")), PICKED)


## The page was asleep, and two turns have gone by.
func test_old_news_do_not_leave_anyone_behind() -> void:
	_restore(_make_view([3, 1, 7], [0, 0, 0], [1, 3, 5, 7, 9]))
	var view: Dictionary = _make_view([3, 1, 7], [0, 2, 3], [3, 5])
	view["turn"] = 3
	view["blown"] = [7]
	_answer(view)
	await _wait(TURN)
	assert_eq(_get_visible_people(), 1)
	assert_eq(_platform().get_tiles(), [3, 5] as Array[int])


func test_each_table_has_its_price() -> void:
	(_game.get_node("%Tables").get_child(1) as Button).pressed.emit()
	_press("PlayButton")
	await _wait(LOBBY)
	assert_eq(int(Host.current_round["stakedChips"]), 1000)


func test_a_table_the_player_cannot_pay_is_closed() -> void:
	(_game.get_node("%Tables").get_child(2) as Button).pressed.emit()
	_dev_host.message_received.emit({"type": "chips", "chips": 1500})
	var tables: Array[Node] = _game.get_node("%Tables").get_children()
	assert_true((tables[2] as Button).disabled)
	assert_true((tables[1] as Button).button_pressed, "the dearest one she can pay")
	_dev_host.message_received.emit({"type": "chips", "chips": 50})
	assert_true(_button("PlayButton").disabled)

func test_the_player_is_on_the_tile_the_server_says() -> void:
	await _open()
	var view: Dictionary = Host.current_round["view"]
	assert_eq(_arena().get_player_tile(), int(view["players"][int(view["you"])]["tile"]))
	assert_eq(_get_visible_people(), view["players"].size())
	assert_true(_button("StayButton").is_visible_in_tree())
	assert_false(_button("StayButton").disabled)


func test_a_tap_moves_the_player_and_the_button_sends_it() -> void:
	await _open()
	var tile: int = 5 if _arena().get_player_tile() != 5 else 6
	_tap(tile)
	assert_eq(_arena().get_player_tile(), tile)
	assert_eq(int(Host.current_round["view"]["turn"]), 0, "nothing is sent yet")
	await _stay("win")
	var view: Dictionary = Host.current_round["view"]
	assert_eq(int(view["players"][int(view["you"])]["tile"]), tile)


func test_a_win_takes_the_whole_pot() -> void:
	await _open()
	await _stay("win")
	assert_eq(_text("Title"), "¡La última en pie!")
	var pot: int = Host.current_round["view"]["potChips"]
	assert_eq(pot, Host.current_round["view"]["players"].size() * 975 / 10)
	assert_eq(_text("Detail"), "Te llevas %d fichas" % pot)
	assert_eq(_get_visible_people(), 1)
	assert_true(_button("PlayButton").is_visible_in_tree())


func test_a_fall_loses_the_entry_and_the_others_stay() -> void:
	await _open()
	await _stay("loss")
	assert_eq(_text("Title"), "¡Pum! Has caído")
	assert_eq(_text("Detail"), "Pierdes 100 fichas")
	assert_true(_get_visible_people() > 0)
	await _open()
	var players: int = Host.current_round["view"]["players"].size()
	assert_eq(_get_visible_people(), players, "everyone is back for the next round")
	assert_eq(_platform().get_tiles().size(), 16)


## The answer is here long before the tiles stop blowing up: nobody may know yet.
func test_nothing_gives_the_result_away_before_the_tiles_do() -> void:
	await _open()
	_dev_host.forced_result = "win"
	_press("StayButton")
	while Host.has_open_round():
		_game.set("_until_wait", 0.0)
		await frames(1)
	await frames(5)
	assert_eq(_text("Title"), "¡Que nadie se mueva!")
	assert_eq(_get_visible_people(), Host.current_round["view"]["players"].size())
	assert_false(Host.get("_answered_request_id") == "", "the site must not be told yet")
	assert_true(_button("StayButton").disabled)
	await _wait(IDLE)
	assert_eq(Host.get("_answered_request_id"), "", "the site was told")


func test_when_the_time_is_up_she_stays_where_she_is() -> void:
	await _open()
	var tile: int = _arena().get_player_tile()
	_game.set("_seconds_left", 0.05)
	await frames(10)
	await _settle_turn()
	var view: Dictionary = Host.current_round["view"]
	assert_eq(int(view["turn"]), 1)
	assert_eq(int(view["players"][int(view["you"])]["tile"]), tile)


func test_a_refused_pick_gives_the_turn_back() -> void:
	await _open()
	var tile: int = _arena().get_player_tile()
	_tap(5 if tile != 5 else 6)
	await _stay("unavailable")
	assert_eq(_arena().get_player_tile(), tile, "as the server has it")
	assert_false(_button("StayButton").disabled)
	assert_true(_text("Title").begins_with("Elige casilla"))


func test_a_refused_entry_goes_back_to_the_start() -> void:
	_dev_host.forced_result = "unavailable"
	_press("PlayButton")
	await _wait(IDLE)
	assert_eq(_text("Title"), "¿Te subes, nya?")
	assert_false(_button("PlayButton").disabled)


func test_a_round_left_open_comes_back() -> void:
	_restore(_make_view([3, 3, 7, 1], [0, 0, 1, 0], [1, 3, 5, 9]))
	await frames(1)
	assert_eq(_text("Detail"), "Quedáis 3. Explotan 4 de 4 casillas")
	assert_eq(_get_visible_people(), 3)
	assert_eq(_platform().get_tiles(), [1, 3, 5, 9] as Array[int])


func test_the_pot_is_split_between_the_last_ones() -> void:
	_restore(_make_view([3, 3], [0, 0], [3]))
	_settle(_make_view([3, 3], [0, 0], [3], [0, 1]), 1950)
	assert_eq(_text("Title"), "¡Quedáis 2 en pie!")
	assert_eq(_text("Detail"), "Repartís el bote: te llevas 1.950 fichas")
	_restore(_make_view([3, 3], [0, 0], [3]))
	_settle(_make_view([3, 3], [1, 1], [5], [0, 1]), 1950)
	assert_eq(_text("Title"), "¡Caéis las 2 a la vez!")


## A hole can't be picked, and neither can anything while the tiles blow up.
func test_only_a_standing_tile_can_be_picked_and_only_in_her_turn() -> void:
	_restore(_make_view([3, 1], [0, 0], [1, 3]))
	_tap(8)
	assert_eq(_arena().get_player_tile(), 3)
	_tap(1)
	assert_eq(_arena().get_player_tile(), 1)
	_press("StayButton")
	_tap(3)
	assert_eq(_arena().get_player_tile(), 1)


func test_reduced_motion_shows_the_result_at_once() -> void:
	Host.reduced_motion = true
	await _open()
	await _stay("win")
	assert_eq(_text("Title"), "¡La última en pie!")
	assert_eq(_get_visible_people(), 1)


## What flies off the platform must not show up over the messages.
func test_nobody_shows_under_the_stage() -> void:
	assert_true(_arena().clip_contents)
	var message: Control = _game.get_node("Column/Message")
	assert_true(_arena().get_global_rect().end.y <= message.global_position.y + 0.5)


func test_every_tile_is_big_enough_for_a_finger_on_the_smallest_phone() -> void:
	_game.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_game.size = SMALLEST
	await frames(2)
	assert_eq(_game.size, SMALLEST, "it all fits")
	for tile: int in 16:
		var corners: PackedVector2Array = _platform().get_corners(tile)
		assert_true(corners[1].x - corners[0].x >= TOUCH, "%d is too narrow" % tile)
		assert_true(corners[3].y - corners[0].y >= TOUCH, "%d is too low" % tile)
		assert_eq(_platform().find_tile(_platform().get_spot(tile)), tile)


func test_the_players_sign_fits_in_the_farthest_row() -> void:
	_game.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_game.size = SMALLEST
	await _open()
	_tap(0)
	await frames(80)
	assert_eq(_arena().get_player_tile(), 0)
	var you: int = Host.current_round["view"]["you"]
	var sign_board: Control = _game.get_node("%People").get_child(you).get_node("%Tag")
	assert_true(sign_board.global_position.y >= _arena().global_position.y)


## The messages at their longest, with the highest entry there is.
func test_the_longest_messages_fit_on_the_smallest_phone() -> void:
	_game.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_game.size = SMALLEST
	for text: String in [
		"Repartís el bote: te llevas 39.000 fichas",
		"Caen %s, %s y 2 más" % ["W".repeat(32), "W".repeat(32)],
		"Quedáis 8. Explotan 4 de 16 casillas",
	]:
		(_game.get_node("%Detail") as Label).text = text
		await frames(2)
		assert_eq(_game.size.x, SMALLEST.x, text)


## Whatever they pick, the fake server has to follow the rules it announces.
func test_the_dev_rules_keep_their_word() -> void:
	var rules: Script = load(RULES)
	for index: int in 300:
		var result: Dictionary = _start(rules)
		var count: int = result["view"]["players"].size()
		assert_true(count >= 2 and count <= 8, "%d players" % count)
		var left: int = 16
		while not result["settled"]:
			var turn: int = result["view"]["turn"]
			result = _play(rules, result["view"], result["view"]["tiles"].pick_random(), "")
			left -= rules.get("BLASTS")[turn]
			assert_eq(result["view"]["turn"], turn + 1)
			assert_eq(result["view"]["blown"].size(), rules.get("BLASTS")[turn])
			assert_eq(result["view"]["tiles"].size(), left)
		_check_end(result, count * 975 / 10)


func test_the_debug_buttons_get_their_result() -> void:
	var rules: Script = load(RULES)
	for outcome: String in ["win", "loss"]:
		for index: int in 100:
			var view: Dictionary = _start(rules)["view"]
			var result: Dictionary = _play(rules, view, 3, outcome)
			assert_true(result["settled"], outcome)
			assert_eq(result["prizeChips"], view["potChips"] if outcome == "win" else 0, outcome)


func test_the_dev_rules_never_show_a_pick_before_the_turn() -> void:
	var rules: Script = load(RULES)
	for index: int in 50:
		var before: Dictionary = _start(rules)["view"]
		var input: Dictionary = {"tile": 3, "turn": 0}
		var result: Dictionary = rules.call("act", _as_round(before), "pick", input, "")
		if result["view"]["turn"] == 0:
			for player: int in before["players"].size():
				var was: int = before["players"][player]["tile"]
				assert_eq(result["view"]["players"][player]["tile"], was)


func test_the_dev_rules_refuse_what_is_not_allowed() -> void:
	var rules: Script = load(RULES)
	var playing: Dictionary = _as_round(_make_view([3, 1], [0, 0], [1, 3]))
	for input: Dictionary in [
		{}, {"tile": 8, "turn": 1}, {"tile": "3", "turn": 1}, {"tile": 3}, {"tile": 3, "turn": "1"}
	]:
		var result: Dictionary = rules.call("act", playing, "pick", input, "")
		assert_eq(result.get("error"), "invalid_input", str(input))
	var late: Dictionary = rules.call("act", playing, "leave", {}, "")
	assert_eq(late.get("error"), "action_not_allowed")
	var early: Dictionary = {"tile": 3, "turn": 0}
	var lobby: Dictionary = _as_round(_make_lobby(2, 9))
	assert_eq(rules.call("act", lobby, "pick", early, "").get("error"), "action_not_allowed")
	var odd: Dictionary = rules.call("open_round", {"stakedChips": 150}, {}, "")
	assert_eq(odd.get("error"), "entry_out_of_range")


## Waits at the table until the game starts.
func _start(rules: Script) -> Dictionary:
	var result: Dictionary = rules.call("open_round", {"stakedChips": 100}, {}, "")
	while result["view"]["phase"] == "waiting":
		result = rules.call("act", _as_round(result["view"]), "wait", {}, "")

	return result


## Picks, and waits until everyone has.
func _play(rules: Script, view: Dictionary, tile: int, outcome: String) -> Dictionary:
	var turn: int = view["turn"]
	var input: Dictionary = {"tile": tile, "turn": turn}
	var result: Dictionary = rules.call("act", _as_round(view), "pick", input, outcome)
	while result["view"]["turn"] == turn:
		result = rules.call("act", _as_round(result["view"]), "wait", {}, "")

	return result


func _as_round(view: Dictionary) -> Dictionary:
	return {"stakedChips": 100, "view": view}


## The pot goes to whoever is left, or to the last ones to fall if nobody is.
func _check_end(result: Dictionary, pot: int) -> void:
	var view: Dictionary = result["view"]
	assert_eq(view["potChips"], pot)
	var standing: Array[int] = []
	var last: Array[int] = []
	for index: int in view["players"].size():
		var fell_on: int = view["players"][index]["fellOn"]
		if fell_on == 0:
			standing.append(index)
		elif fell_on == view["turn"]:
			last.append(index)
	var you: int = view["you"]
	if you not in standing and standing.size() > 1 and view["tiles"].size() > 1:
		assert_eq(result["prizeChips"], 0, "the others go on without her")
		return

	var winners: Array[int] = standing if standing else last
	assert_eq(view["winners"], winners)
	assert_eq(result["prizeChips"], pot / winners.size() if you in winners else 0)


## A table of 500 chips before the start, with the player in the first seat.
func _make_lobby(count: int, seconds: Variant) -> Dictionary:
	var places: Array[int] = []
	var falls: Array[int] = []
	for index: int in count:
		places.append(index * 2)
		falls.append(0)
	var tiles: Array[int] = []
	tiles.assign(range(16))
	var view: Dictionary = _make_view(places, falls, tiles)
	view.merge({"phase": "waiting", "turn": 0, "secondsLeft": seconds}, true)
	view["potChips"] = 500 * count * 975 / 1000

	return view


## A game of 500 chips after the first turn, with the player in the first seat.
func _make_view(
	places: Array[int], falls: Array[int], tiles: Array[int], winners: Array[int] = []
) -> Dictionary:
	var players: Array[Dictionary] = []
	for index: int in places.size():
		players.append(
			{
				"name": "N%d" % index,
				"tile": places[index],
				"fellOn": falls[index],
				"hasPicked": false,
			}
		)

	return {
		"phase": "over" if winners else "picking",
		"players": players,
		"you": 0,
		"yourPick": null,
		"tiles": tiles,
		"blown": [],
		"turn": 1,
		"secondsLeft": 15,
		"potChips": 3900,
		"winners": winners,
	}


## As if the page had been loaded again halfway through a round.
func _restore(view: Dictionary) -> void:
	var init: Dictionary = _dev_host.call("_init_message")
	init["round"] = _make_round(view)
	_dev_host.message_received.emit(init)


## The answer to `wait`.
func _answer(view: Dictionary) -> void:
	_dev_host.message_received.emit(
		{"type": "round", "requestId": "x", "round": _make_round(view), "chips": 1000}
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


## The server closed the round meanwhile, and says so with a refusal.
func _settle(view: Dictionary, prize: int) -> void:
	var over: Dictionary = Host.current_round.duplicate(true)
	over.merge({"state": "settled", "prizeChips": prize, "view": view}, true)
	_dev_host.message_received.emit(
		{"type": "error", "requestId": "x", "code": "round_settled", "round": over}
	)


## Pays, and waits until everyone is there and the game starts.
func _open() -> void:
	_press("PlayButton")
	await _wait(TURN)


func _stay(result: String) -> void:
	_dev_host.forced_result = result
	_press("StayButton")
	await _settle_turn()


## Until it is her turn again, or the round is over.
func _settle_turn() -> void:
	while _game.get("_state") not in [IDLE, TURN]:
		_game.set("_until_wait", 0.0)
		await frames(1)


## Doesn't wait between one question and the next.
func _wait(state: int) -> void:
	while _game.get("_state") != state:
		_game.set("_until_wait", 0.0)
		await frames(1)


func _tap(tile: int) -> void:
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = _platform().get_spot(tile)
	_platform().call("_gui_input", click)


func _get_visible_people() -> int:
	return _game.get_node("%People").get_children().filter(
		func(someone: Contestant) -> bool: return someone.visible
	).size()


func _arena() -> Arena:
	return _game.get_node("%Arena")


func _platform() -> Platform:
	return _game.get_node("%Platform")


func _press(button_name: String) -> void:
	_button(button_name).pressed.emit()


func _button(button_name: String) -> Button:
	return _game.get_node("%" + button_name)


func _text(label_name: String) -> String:
	return (_game.get_node("%" + label_name) as Label).text
