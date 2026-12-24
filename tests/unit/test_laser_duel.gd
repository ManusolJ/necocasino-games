extends TableGameCase
## The laser duel, played against DevHost as in the editor.

const RULES: String = "res://games/laser_duel/laser_duel_dev_rules.gd"


func _get_scene() -> String:
	return "res://games/laser_duel/laser_duel.tscn"


func test_the_duel_starts_when_the_rival_comes() -> void:
	assert_false(_rival().visible)
	_restore(_make_lobby())
	assert_false(_rival().visible)
	assert_eq(_text("Title"), "Esperando rival…")
	assert_true(_button("LeaveButton").is_visible_in_tree())
	assert_false(_button("ShootButton").is_visible_in_tree())
	_answer(_make_view([1, 1], [null, null], 0))
	assert_true(_rival().visible)
	assert_eq(int(_game.get("_state")), TURN)
	assert_eq(_text("Detail"), "Bote: 975 fichas. Tienes 1 carga")
	assert_false(_button("LeaveButton").is_visible_in_tree())


## The rival's seat may be the first one. The player is on the left all the same.
func test_the_player_sees_her_own_charges_whatever_her_seat() -> void:
	var view: Dictionary = _make_view([2, 0], ["charge", "shoot"])
	view["you"] = 1
	_restore(view)
	assert_eq(_get_charges(_player()), 0)
	assert_eq(_get_charges(_rival()), 2)
	assert_true(_button("ShootButton").disabled)
	assert_true(_player().position.x < _rival().position.x)


func test_without_a_charge_there_is_no_shot() -> void:
	_restore(_make_view([0, 1], ["shoot", "cover"]))
	assert_true(_button("ShootButton").disabled)
	assert_false(_button("ChargeButton").disabled)
	assert_false(_button("CoverButton").disabled)
	assert_eq(_text("Detail"), "Sin cargas no puedes disparar")


func test_the_big_shot_is_announced_to_both() -> void:
	_restore(_make_view([3, 1], ["charge", "charge"]))
	assert_eq(_button("ShootButton").text, "¡Súper!")
	assert_eq(_text("Detail"), "¡Tu láser atraviesa su escudo!")
	_restore(_make_view([2, 3], ["charge", "charge"]))
	assert_eq(_button("ShootButton").text, "Disparar")
	assert_eq(_text("Detail"), "¡Cuidado! Su láser atraviesa tu escudo")


func test_the_last_turn_is_announced() -> void:
	_restore(_make_view([3, 3], ["charge", "charge"], 14))
	assert_eq(_text("Detail"), "Último turno: si nadie cae, tablas")


func test_what_the_player_presses_is_what_she_does() -> void:
	for pair: Array in [["ChargeButton", "charge"], ["CoverButton", "cover"]]:
		_restore(_make_view([1, 1], [null, null], 0))
		_press(pair[0])
		assert_true(Host.is_busy())
		assert_eq(int(_game.get("_state")), BUSY, "nothing can be pressed")
		assert_true(_button("ChargeButton").disabled)
		_answer(_make_view([1, 1], [pair[1], "cover"]))
		await _settle_turn()


func test_the_picks_reach_the_server() -> void:
	await _open()
	await _move("CoverButton", "win")
	assert_eq(_get_player_move(), "cover")
	await _move("ChargeButton")
	assert_eq(_get_player_move(), "charge")


func test_every_turn_is_told() -> void:
	for turn: Array in [
		["charge", "charge", "¡Cargáis las dos!", "Roja ha cargado"],
		["charge", "cover", "¡Has cargado!", "Roja se ha cubierto"],
		["cover", "charge", "Te cubres de… nada", "Roja ha cargado"],
		["cover", "cover", "¡A cubierto las dos!", "Roja se ha cubierto"],
		["shoot", "cover", "¡Ha parado tu láser!", "Roja se ha cubierto"],
		["cover", "shoot", "¡Has parado su láser!", "Roja ha disparado"],
		["shoot", "shoot", "¡Chocan los láseres!", "Roja ha disparado"],
		["blast", "shoot", "¡Chocan los láseres!", "Roja ha disparado"],
	]:
		_restore(_make_view([1, 1], [null, null], 0))
		_answer(_make_view([1, 1], [turn[0], turn[1]]))
		while _text("Title") == "¡Ya!":
			await frames(1)
		assert_eq(_text("Title"), turn[2])
		assert_eq(_text("Detail"), turn[3])
		await _settle_turn()
		assert_eq(int(_game.get("_state")), TURN)
		assert_true(_player().visible and _rival().visible, "nobody falls")


func test_a_hit_takes_the_pot() -> void:
	await _open()
	await _move("ShootButton", "win")
	assert_eq(_text("Title"), "¡Le has dado!")
	assert_eq(_text("Detail"), "Te llevas 195 fichas")
	assert_eq(Host.chips, DevHost.START_CHIPS + 95)
	assert_false(_rival().visible)
	assert_true(_player().visible)
	assert_true(_button("PlayButton").is_visible_in_tree())


func test_being_hit_loses_the_entry() -> void:
	await _open()
	await _move("ChargeButton", "loss")
	assert_eq(_text("Title"), "¡Te ha dado!")
	assert_eq(_text("Detail"), "Pierdes 100 fichas")
	assert_false(_player().visible)
	assert_true(_rival().visible)
	await _open()
	assert_true(_player().visible, "she is back for the next one")


func test_the_player_has_her_sign_back_after_a_defeat() -> void:
	_restore(_make_view([1, 1], [null, null], 0))
	_answer_with_the_end(_make_view([1, 0], ["charge", "shoot"], 1, [1]), 0)
	await _wait(IDLE)
	_answer(_make_lobby())
	assert_true((_player().get_node("%Tag") as Control).visible)


func test_the_big_shot_goes_through_the_shield() -> void:
	_restore(_make_view([3, 1], ["charge", "charge"]))
	_answer_with_the_end(_make_view([0, 1], ["blast", "cover"], 2, [0]), 975)
	await _settle_turn()
	assert_eq(_text("Title"), "¡Le has dado!")
	assert_false(_rival().visible)


func test_a_draw_splits_the_pot() -> void:
	_restore(_make_view([1, 1], ["charge", "charge"], 14))
	_answer_with_the_end(_make_view([1, 1], ["cover", "cover"], 15, [0, 1]), 487)
	await _settle_turn()
	assert_eq(_text("Title"), "¡Tablas!")
	assert_eq(_text("Detail"), "Repartís el bote: te llevas 487 fichas")
	assert_eq((_game.get_node("%Title") as Label).theme_type_variation, &"TitleLabel", "not a win")
	assert_true(_player().visible and _rival().visible)


## The answer is here long before the lasers get anywhere: nobody may know yet.
func test_nothing_gives_the_result_away_before_the_lasers_do() -> void:
	_restore(_make_view([1, 1], [null, null], 0))
	_answer_with_the_end(_make_view([0, 2], ["shoot", "charge"], 1, [0]), 975)
	await frames(20)
	assert_eq(_text("Title"), "¡Ya!")
	assert_eq(_get_charges(_rival()), 1, "her charges would tell what she did")
	assert_true(_rival().visible)
	await _settle_turn()
	assert_eq(_text("Title"), "¡Le has dado!")


func test_the_player_covers_herself_when_the_time_is_up() -> void:
	await _open()
	_dev_host.forced_result = "win"
	_game.set("_seconds_left", 0.05)
	await frames(10)
	await _settle_turn()
	assert_eq(_get_player_move(), "cover")


## After loading the page again, with the pick already sent.
func test_a_pick_already_sent_comes_back() -> void:
	var view: Dictionary = _make_view([1, 1], ["charge", "shoot"])
	view["yourPick"] = "shoot"
	view["players"][0]["hasPicked"] = true
	_restore(view)
	assert_eq(int(_game.get("_state")), PICKED)
	assert_eq(_text("Title"), "Vas a disparar")
	assert_eq(_text("Detail"), "Falta Roja")
	assert_true(_button("ShootButton").disabled)


func test_a_refused_pick_gives_the_turn_back() -> void:
	await _open()
	await _move("CoverButton", "unavailable")
	assert_false(_button("CoverButton").disabled)
	assert_true(_text("Title").begins_with("Elige"))


func test_reduced_motion_shows_the_result_at_once() -> void:
	Host.reduced_motion = true
	_restore(_make_view([3, 1], ["charge", "charge"]))
	Host.reduced_motion = true
	_answer_with_the_end(_make_view([0, 1], ["blast", "cover"], 2, [0]), 975)
	await frames(1)
	assert_eq(_text("Title"), "¡Le has dado!")


## Nothing moves, but she can't look covered while she picks again.
func test_reduced_motion_clears_the_last_turn_before_the_next() -> void:
	_restore(_make_view([1, 1], [null, null], 0))
	Host.reduced_motion = true
	_answer(_make_view([1, 1], ["cover", "cover"]))
	var shield: Shield = _player().get_node("%Shield")
	assert_true(shield.visible)
	await _settle_turn()
	assert_false(shield.visible)


func test_everything_fits_on_the_smallest_phone_and_on_a_desktop() -> void:
	for screen: Vector2 in [SMALLEST, Vector2(888, 500)]:
		await _resize(screen)
		_restore(_make_view([3, 3], ["charge", "charge"]))
		await frames(2)
		assert_eq(_game.size, screen, "it all fits")
		var stage: Rect2 = (_game.get_node("%DuelStage") as Control).get_global_rect()
		for duelist: Duelist in [_player(), _rival()]:
			var meter: Node2D = duelist.get_node("%ChargeMeter")
			assert_true(stage.grow(-10.0).has_point(meter.global_position), "the charges")
			var nickname: Control = duelist.get_node("%Nickname")
			assert_true(stage.end.y >= nickname.get_global_rect().end.y, "the name")
			assert_true(stage.has_point(duelist.get_shield_edge()), "the shield")
		for button_name: String in ["ChargeButton", "ShootButton", "CoverButton"]:
			var button: Button = _button(button_name)
			assert_true(button.size.x >= TOUCH and button.size.y >= TOUCH, button_name)
			assert_true(_game.get_global_rect().encloses(button.get_global_rect()), button_name)


func test_the_longest_messages_fit_on_the_smallest_phone() -> void:
	await _resize(SMALLEST)
	for text: String in [
		"%s se ha cubierto" % "W".repeat(32),
		"Bote: 19.500 fichas. Tienes 1 carga",
		"¡Cuidado! Su láser atraviesa tu escudo",
		"Repartís el bote: te llevas 9.750 fichas",
	]:
		(_game.get_node("%Detail") as Label).text = text
		await frames(2)
		assert_eq(_game.size.x, SMALLEST.x, text)


## Whatever they pick, the fake server has to follow the rules it announces.
func test_the_dev_rules_keep_their_word() -> void:
	var rules: Script = load(RULES)
	for index: int in 500:
		var result: Dictionary = _start(rules)
		while not result["settled"]:
			var before: Dictionary = result["view"]
			var moves: Array[String] = ["charge", "cover"]
			if before["players"][before["you"]]["charges"] > 0:
				moves.append("shoot")
			result = _play(rules, before, moves.pick_random(), "")
			_check_turn(before, result)


func test_the_debug_buttons_get_their_result() -> void:
	var rules: Script = load(RULES)
	for index: int in 100:
		var view: Dictionary = _start(rules)["view"]
		var win: Dictionary = _play(rules, view, "shoot", "win")
		assert_eq(win["prizeChips"], 195)
		var loss: Dictionary = _play(rules, view, "charge", "loss")
		assert_true(loss["settled"])
		assert_eq(loss["prizeChips"], 0)


func test_the_dev_rules_never_show_a_pick_before_the_turn() -> void:
	var rules: Script = load(RULES)
	for index: int in 100:
		var before: Dictionary = _start(rules)["view"]
		var input: Dictionary = {"move": "charge", "turn": 0}
		var result: Dictionary = rules.call("act", _as_round(before), "pick", input, "")
		if result["view"]["turn"] == 0:
			var rival: Dictionary = result["view"]["players"][1 - before["you"]]
			assert_eq(rival["move"], null)
			assert_eq(rival["charges"], 1)


func test_the_dev_rules_refuse_what_is_not_allowed() -> void:
	var rules: Script = load(RULES)
	var playing: Dictionary = _as_round(_make_view([0, 1], ["shoot", "cover"]))
	for input: Dictionary in [
		{},
		{"move": "shoot", "turn": 1},
		{"move": "blast", "turn": 1},
		{"move": "cover"},
		{"move": "cover", "turn": "1"},
	]:
		var result: Dictionary = rules.call("act", playing, "pick", input, "")
		assert_eq(result.get("error"), "invalid_input", str(input))
	assert_eq(rules.call("act", playing, "leave", {}, "").get("error"), "action_not_allowed")
	var early: Dictionary = {"move": "cover", "turn": 0}
	var lobby: Dictionary = _as_round(_make_lobby())
	assert_eq(rules.call("act", lobby, "pick", early, "").get("error"), "action_not_allowed")
	var odd: Dictionary = rules.call("open_round", {"stakedChips": 150}, {}, "")
	assert_eq(odd.get("error"), "entry_out_of_range")


## The turn as it is written in docs/protocol.md, worked out again.
func _check_turn(before: Dictionary, result: Dictionary) -> void:
	var view: Dictionary = result["view"]
	assert_eq(view["turn"], before["turn"] + 1)
	var falls: Array[bool] = [false, false]
	for index: int in 2:
		var had: int = before["players"][index]["charges"]
		var has: int = view["players"][index]["charges"]
		var move: String = view["players"][index]["move"]
		var other: String = view["players"][1 - index]["move"]
		match move:
			"charge":
				assert_eq(has, mini(had + 1, 3))
				falls[index] = other in ["shoot", "blast"]
			"cover":
				assert_eq(has, had)
				falls[index] = other == "blast"
			"shoot":
				assert_true(had in [1, 2], "a shot with %d charges" % had)
				assert_eq(has, had - 1)
			"blast":
				assert_eq([had, has], [3, 0])
	var is_over: bool = falls[0] or falls[1] or view["turn"] == 15
	assert_eq(result["settled"], is_over)
	if is_over:
		var you: int = view["you"]
		var is_draw: bool = falls == ([false, false] as Array[bool])
		assert_eq(result["prizeChips"], 97 if is_draw else (0 if falls[you] else 195))


## Waits at the table until the rival comes.
func _start(rules: Script) -> Dictionary:
	var result: Dictionary = rules.call("open_round", {"stakedChips": 100}, {}, "")
	while result["view"]["phase"] == "waiting":
		result = rules.call("act", _as_round(result["view"]), "wait", {}, "")

	return result


## Picks, and waits until the rival has.
func _play(rules: Script, view: Dictionary, move: String, outcome: String) -> Dictionary:
	var turn: int = view["turn"]
	var input: Dictionary = {"move": move, "turn": turn}
	var result: Dictionary = rules.call("act", _as_round(view), "pick", input, outcome)
	while result["view"]["turn"] == turn:
		result = rules.call("act", _as_round(result["view"]), "wait", {}, "")

	return result


func _as_round(view: Dictionary) -> Dictionary:
	return {"stakedChips": 100, "view": view}


func _make_lobby() -> Dictionary:
	var view: Dictionary = _make_view([1, 1], [null, null], 0)
	view.merge({"phase": "waiting", "secondsLeft": null}, true)
	view["players"].resize(1)

	return view


## A duel of 500 chips, with the player in the first seat.
func _make_view(
	charges: Array[int], moves: Array, turn: int = 1, winners: Array[int] = []
) -> Dictionary:
	var players: Array[Dictionary] = []
	for index: int in 2:
		players.append(
			{
				"name": ["Tú", "Roja"][index],
				"charges": charges[index],
				"move": moves[index],
				"hasPicked": false,
			}
		)

	return {
		"phase": "over" if winners else "picking",
		"players": players,
		"you": 0,
		"yourPick": null,
		"turn": turn,
		"secondsLeft": null if winners else 10,
		"potChips": 975,
		"winners": winners,
	}


func _get_player_move() -> String:
	var view: Dictionary = Host.current_round["view"]
	return view["players"][int(view["you"])]["move"]


func _get_charges(duelist: Duelist) -> int:
	return (duelist.get_node("%ChargeMeter") as ChargeMeter).count


func _player() -> Duelist:
	return _game.get_node("%Player")


func _rival() -> Duelist:
	return _game.get_node("%Rival")
