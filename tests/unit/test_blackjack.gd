extends TestCase
## Blackjack, played against DevHost as in the editor.

const SCENE: String = "res://games/blackjack/blackjack.tscn"
const RULES: String = "res://games/blackjack/blackjack_dev_rules.gd"
## DevHost answers in 0.6 s.
const UNTIL_ANSWERED: int = 40
## Of the giant's picture.
const GIANT_HEIGHT: float = 191.0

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


func test_the_dealers_second_card_stays_hidden() -> void:
	await _open()
	assert_eq(Host.current_round["view"]["dealer"].size(), 1)
	assert_eq(_faces("DealerHand").size(), 2)
	assert_eq(_faces("DealerHand")[1], PlayingCard.BACK)
	assert_true(_button("Hit").is_visible_in_tree())
	assert_false(_button("Double").disabled)


func test_a_win_pays_twice() -> void:
	await _open()
	await _move("Stand", "win")
	assert_eq(_text("Detail"), "Te llevas 200 fichas")
	assert_eq(_faces("DealerHand"), _view_cards("dealer"))
	assert_true(_button("PlayButton").is_visible_in_tree())


func test_a_blackjack_pays_more_and_calls_the_giant() -> void:
	await _deal("win")
	assert_eq(_text("Title"), "¡Blackjack!")
	assert_eq(_text("Detail"), "Te llevas 250 fichas")
	var giant: AnimatedSprite2D = _game.get_node("%GiantSprite")
	assert_true(giant.is_visible_in_tree())
	await frames(40)
	var stage: Control = _game.get_node("%Giant")
	var top: float = giant.position.y - giant.scale.y * GIANT_HEIGHT / 2.0
	assert_true(top >= 0.0 and top < stage.size.y / 2.0, "she fills the stage")
	await frames(140)
	assert_false(giant.visible)


func test_three_defeats_in_a_row_send_her_to_hospital() -> void:
	for result: String in ["loss", "win", "win"]:
		await _deal(result)
	assert_eq(_get_mood(), Dealer.SHOCK)
	await _deal("win")
	assert_eq(_get_mood(), Dealer.HOSPITAL)
	await _deal("win")
	assert_eq(_get_mood(), Dealer.SHOCK, "once every three")


func test_three_wins_in_a_row_make_her_a_princess() -> void:
	for index: int in 2:
		await _deal("loss")
		assert_false(_get_mood() == Dealer.PRINCESS)
	await _deal("loss")
	assert_eq(_get_mood(), Dealer.PRINCESS)


## She hides lower than the table is tall: her legs showed up behind the messages once.
func test_nothing_of_the_dealer_shows_under_the_table() -> void:
	var table: Control = _game.get_node("Column/Stage/Room/CardTable")
	var behind: Control = (_game.get_node("%Dealer") as Control).get_parent()
	assert_true(behind.clip_contents)
	assert_true(behind.get_global_rect().end.y <= table.get_global_rect().end.y + 0.5)


func test_a_double_costs_another_entry_and_ends_the_round() -> void:
	await _open()
	var before: int = Host.chips
	await _move("Double", "loss")
	assert_eq(_faces("PlayerHand").size(), 3)
	assert_eq(_text("Detail"), "Pierdes 200 fichas")
	assert_eq(Host.chips, before - DevHost.MIN_ENTRY_CHIPS)


func test_no_double_without_the_chips_for_it() -> void:
	await _open(DevHost.MIN_ENTRY_CHIPS * 2 - 1)
	assert_true(_button("Double").disabled)
	assert_false(_button("Hit").disabled)


## The answer is here long before the cards stop: nobody may know yet.
func test_nothing_gives_the_result_away_before_the_cards_show_it() -> void:
	await _open()
	_dev_host.forced_result = "win"
	_press("Stand")
	await frames(UNTIL_ANSWERED)
	assert_eq(Host.current_round["state"], "settled", "the answer is here")
	assert_eq(_text("Title"), "Te plantas")
	assert_false(Host.get("_answered_request_id") == "", "the site must not be told yet")
	for button_name: String in ["Hit", "Stand", "Double"]:
		assert_true(_button(button_name).disabled, button_name)
	await _wait_for_cards()
	assert_eq(Host.get("_answered_request_id"), "", "the site was told")


func test_a_refused_move_leaves_the_round_as_it_was() -> void:
	await _open()
	var faces: Array[String] = _faces("PlayerHand")
	var title: String = _text("Title")
	await _move("Hit", "unavailable")
	assert_eq(_faces("PlayerHand"), faces)
	assert_eq(_text("Title"), title)
	assert_false(_button("Hit").disabled)


func test_a_refused_entry_clears_the_table() -> void:
	await _deal("unavailable")
	assert_eq(_text("Title"), "¿Jugamos, nya?")
	assert_eq(_faces("PlayerHand").size(), 0)
	assert_false(_button("PlayButton").disabled)


## The server may have closed the round meanwhile, and says so with the refusal.
func test_a_refusal_can_bring_the_end_of_the_round() -> void:
	await _open()
	var over: Dictionary = Host.current_round.duplicate(true)
	over["state"] = "settled"
	over["prizeChips"] = 0
	over["view"] = _make_view(["10S", "8S"], ["10H", "9H"], [], "loss")
	_dev_host.message_received.emit(
		{"type": "error", "requestId": "x", "code": "round_settled", "round": over}
	)
	assert_eq(_text("Title"), "Neco-Arc gana con 19")
	assert_eq(_faces("DealerHand"), ["10H", "9H"] as Array[String])
	assert_true(_button("PlayButton").is_visible_in_tree())


func test_a_round_left_open_comes_back() -> void:
	var init: Dictionary = _dev_host.call("_init_message")
	init["round"] = {
		"id": 7,
		"state": "open",
		"seq": 1,
		"stakedChips": 500,
		"prizeChips": null,
		"view": _make_view(["AS", "2H", "3D"], ["KC"], ["hit", "stand"], null),
	}
	_dev_host.message_received.emit(init)
	assert_eq(_text("Title"), "Tienes 6 o 16")
	assert_eq(_text("Detail"), "Neco-Arc enseña un rey")
	assert_eq((_game.get_node("%EntryPicker") as EntryPicker).entry, 500)
	assert_false(_button("Stand").disabled)
	assert_true(_button("Double").disabled)


func test_reduced_motion_shows_the_cards_at_once() -> void:
	Host.reduced_motion = true
	_dev_host.forced_result = "win"
	_press("PlayButton")
	await frames(UNTIL_ANSWERED)
	assert_eq(_text("Title"), "¡Blackjack!")
	assert_false((_game.get_node("%GiantSprite") as AnimatedSprite2D).visible)


## Whatever the cards, the fake server has to follow the rules it announces.
func test_the_dev_rules_keep_their_word() -> void:
	var rules: Script = load(RULES)
	for index: int in 300:
		var game_round: Dictionary = {"stakedChips": 100, "view": {}}
		var result: Dictionary = rules.call("open_round", game_round, {}, "")
		while not result["settled"]:
			assert_eq(result["view"]["dealer"].size(), 1)
			game_round["view"] = result["view"]
			var total: int = CardHand.count(result["view"]["player"])
			result = rules.call("act", game_round, "hit" if total < 15 else "stand", {}, "")
		_check_result(result)


func test_the_debug_buttons_get_their_result() -> void:
	var rules: Script = load(RULES)
	var view: Dictionary = _make_view(["10S", "6S"], ["9H"], ["hit", "stand", "double"], null)
	var game_round: Dictionary = {"stakedChips": 100, "view": view}
	for action: String in ["hit", "stand", "double"]:
		var staked: int = 200 if action == "double" else 100
		var won: Dictionary = rules.call("act", game_round, action, {}, "win")
		assert_eq(won.get("prizeChips"), staked * 2, action)
		var lost: Dictionary = rules.call("act", game_round, action, {}, "loss")
		assert_eq(lost.get("prizeChips"), 0, action)


func _check_result(result: Dictionary) -> void:
	var player: Array[String] = result["view"]["player"]
	var dealer: Array[String] = result["view"]["dealer"]
	var mine: int = CardHand.count(player)
	var hers: int = CardHand.count(dealer)
	var where: String = "%s against %s" % [player, dealer]
	var expected: int = 0
	if mine > 21:
		assert_eq(dealer.size(), 2, "she needs no cards: " + where)
	elif CardHand.is_blackjack(player):
		expected = 100 if CardHand.is_blackjack(dealer) else 250
	else:
		assert_true(hers >= 17, where)
		if CardHand.is_blackjack(dealer):
			expected = 0
		elif hers > 21 or mine > hers:
			expected = 200
		elif mine == hers:
			expected = 100
	assert_eq(result["prizeChips"], expected, where)


func _make_view(player: Array, dealer: Array, actions: Array, outcome: Variant) -> Dictionary:
	return {"player": player, "dealer": dealer, "actions": actions, "outcome": outcome}


## Deals until a round needs the player: one in eleven ends as it opens. `chips` is what the player
## has before paying.
func _open(chips: int = DevHost.START_CHIPS) -> void:
	await _deal("", chips)
	while not Host.has_open_round():
		await _deal("", chips)


func _deal(result: String, chips: int = DevHost.START_CHIPS) -> void:
	_dev_host.set("_chips", chips)
	_dev_host.message_received.emit({"type": "chips", "chips": chips})
	_dev_host.forced_result = result
	_press("PlayButton")
	await _wait_for_cards()


func _move(button_name: String, result: String) -> void:
	_dev_host.forced_result = result
	_press(button_name)
	await _wait_for_cards()


func _wait_for_cards() -> void:
	while _game.get("_is_busy"):
		await frames(1)


func _view_cards(who: String) -> Array[String]:
	var cards: Array[String] = []
	cards.assign(Host.current_round["view"][who])

	return cards


func _get_mood() -> StringName:
	return (_game.get_node("%Dealer") as Dealer).get("_mood")


func _faces(hand_name: String) -> Array[String]:
	return (_game.get_node("%" + hand_name) as CardHand).get_faces()


func _press(button_name: String) -> void:
	_button(button_name).pressed.emit()


func _button(button_name: String) -> Button:
	return _game.get_node("%" + button_name)


func _text(label_name: String) -> String:
	return (_game.get_node("%" + label_name) as Label).text
