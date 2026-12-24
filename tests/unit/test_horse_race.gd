extends TestCase
## The horse race, played against DevHost as in the editor.

const SCENE: String = "res://games/horse_race/horse_race.tscn"
const RULES: String = "res://games/horse_race/horse_race_dev_rules.gd"
const MAPS_DIR: String = "res://games/horse_race/maps/"
## DevHost answers in 0.6 s.
const UNTIL_ANSWERED: int = 40
## More than any race takes at RACE_SPEED, with the answers before and after it.
const UNTIL_SHOWN: int = 600
const RACE_SPEED: float = 6000.0

var _game: Control
var _dev_host: DevHost
var _runner: Node


func before_each() -> void:
	_runner = tree.current_scene
	_dev_host = Host.get_node("Backend")
	_dev_host.set("_chips", DevHost.START_CHIPS)
	_dev_host.set("_round", {})
	await _open_game()


func after_each() -> void:
	tree.current_scene = _runner
	_game.free()
	Host.reduced_motion = false


func test_a_win_pays_what_the_map_says() -> void:
	_pick(3)
	assert_eq(_text("Detail"), "Si gana el verde, ×5,85")
	await _play("win")
	assert_eq(Host.current_round["view"]["horse"], 3.0)
	assert_eq(_text("Title"), "¡Gana el verde!")
	assert_eq(_text("Detail"), "Te llevas 585 fichas")
	assert_eq(Host.chips, DevHost.START_CHIPS + 485)
	assert_true(_button("MainButton").is_visible_in_tree())


func test_a_loss_names_the_horse_on_the_goal() -> void:
	await _play("loss")
	var view: Dictionary = Host.current_round["view"]
	var winner: int = int(view["horses"][int(view["race"]["winner"])])
	assert_false(winner == 0)
	assert_eq(_text("Title"), "¡Gana el %s!" % Racer.NAMES[winner])
	assert_eq(_text("Detail"), "Pierdes 100 fichas")
	for racer: Racer in _get_racers():
		assert_eq(racer.modulate.a == 1.0, racer.horse == winner)


## The round is open until the race has been seen, so neither the chips nor the messages tell.
func test_nothing_gives_the_result_away_during_the_race() -> void:
	_get_map().speed = 280.0
	_dev_host.forced_result = "win"
	_press("MainButton")
	await frames(UNTIL_ANSWERED * 3)
	assert_eq(Host.current_round["state"], "open")
	assert_eq(Host.chips, DevHost.START_CHIPS - 100)
	assert_eq(_text("Detail"), "Vas con el rojo")
	assert_false(_button("MainButton").is_visible_in_tree(), "the track has the whole screen")


func test_the_horses_take_the_places_they_drew() -> void:
	_get_map().countdown_seconds = 2.0
	_press("MainButton")
	await frames(UNTIL_ANSWERED + 90)
	var horses: Array = Host.current_round["view"]["horses"]
	var starts: Node = _get_map().get_node("%Starts")
	for index: int in horses.size():
		var racer: Racer = _get_racers()[index]
		assert_eq(racer.horse, int(horses[index]))
		assert_true(racer.position.is_equal_approx((starts.get_child(index) as Node2D).position))
		assert_eq(racer.is_marked, racer.horse == 0)


func test_a_refused_bet_can_be_made_again() -> void:
	_dev_host.forced_result = "insufficient_chips"
	_press("MainButton")
	await frames(UNTIL_ANSWERED)
	assert_eq(_text("Title"), "Elige tu caballo")
	assert_false(_button("MainButton").disabled)
	await _play("win")
	assert_eq(_text("Detail"), "Te llevas 585 fichas")


## The race is over and the server didn't answer: the prize is still there to ask for.
func test_a_refused_finish_can_be_asked_for_again() -> void:
	_dev_host.forced_result = "win"
	_press("MainButton")
	await frames(UNTIL_ANSWERED)
	_dev_host.forced_result = "unavailable"
	await _wait_until_visible("MainButton")
	assert_eq(Host.current_round["state"], "open")
	assert_eq(_button("MainButton").text, "Ver el resultado")
	_press("MainButton")
	await frames(UNTIL_ANSWERED)
	assert_eq(_text("Detail"), "Te llevas 585 fichas")


## The server finishes a round left open for long, and says so when the game asks.
func test_a_round_the_server_finished_shows_its_prize() -> void:
	_dev_host.forced_result = "win"
	_press("MainButton")
	await frames(UNTIL_ANSWERED)
	var settled: Dictionary = Host.current_round.duplicate(true)
	settled["state"] = "settled"
	settled["prizeChips"] = 585
	Host.current_round = settled
	Host.request_failed.emit("round_settled")
	assert_eq(_text("Detail"), "Te llevas 585 fichas")
	assert_false(_button("MainButton").disabled)


func test_a_race_left_half_seen_is_shown_again() -> void:
	_pick(4)
	_dev_host.forced_result = "win"
	_press("MainButton")
	await frames(UNTIL_ANSWERED)
	var left: Dictionary = Host.current_round
	_game.free()
	await _open_game()
	# DevHost never sends an open round in init, so this does it.
	Host.current_round = left
	Host.initialized.emit()
	_get_map().set("_pace", RacePace.new(RACE_SPEED, 20.0, 8.0))
	assert_eq(_text("Detail"), "Vas con el morado")
	await _wait_until_visible("MainButton")
	assert_eq(_text("Title"), "¡Gana el morado!")
	assert_eq(_text("Detail"), "Te llevas 585 fichas")


func test_less_motion_goes_straight_to_the_end() -> void:
	_get_map().speed = 1.0
	Host.reduced_motion = true
	_dev_host.forced_result = "win"
	_press("MainButton")
	await frames(UNTIL_ANSWERED * 2 + 10)
	assert_eq(_text("Detail"), "Te llevas 585 fichas")


func test_another_horse_makes_the_last_race_old() -> void:
	await _play("loss")
	_pick(5)
	assert_eq(_text("Title"), "Elige tu caballo")
	for racer: Racer in _get_racers():
		assert_eq(racer.modulate.a, 1.0)
		assert_eq(racer.is_marked, racer.horse == 5)
	_pick(5)
	assert_true(_get_horse_button(5).button_pressed, "she stays picked")


## Six horses have to fit on a small phone, and the track as much as it can.
func test_everything_fits_on_a_small_phone() -> void:
	_game.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_game.size = Vector2(360, 500)
	await frames(2)
	assert_eq(_game.size, Vector2(360, 500))
	for index: int in 6:
		var button: Button = _get_horse_button(index)
		var room: Rect2 = button.get_global_rect()
		assert_true(room.size.x >= 40.0 and room.size.y >= 40.0, "%s" % room)
		assert_true(_game.get_global_rect().encloses(room), "%s" % room)
	var track: Control = _game.get_node("%Track")
	var side: float = _get_map().scale.x * RaceMap.SIZE
	assert_true(side <= track.size.y + 0.5, "%s in %s" % [side, track.size])
	assert_true(side >= 180.0, "%s" % side)


func test_the_arrows_go_through_every_map_and_back() -> void:
	var maps: Array = Host.game["rules"]["maps"]
	var seen: Array[String] = []
	for index: int in maps.size():
		_press("NextMap")
		var rules: Dictionary = _game.get("_map_rules")
		seen.append(rules["id"])
		assert_eq(_get_map().scene_file_path.get_file(), "%s.tscn" % rules["id"])
		assert_eq(_text("Title"), _get_map().title)
		assert_eq(_game.get_node("%HorsePicker").get_child_count(), int(rules["horses"]))
		var pays: String = Chips.describe_multiplier(roundi(rules["payoutMultiplier"] * 100.0))
		assert_true(_text("Detail").ends_with(pays))
	assert_eq(seen.size(), maps.size())
	for rules: Dictionary in maps:
		assert_true(rules["id"] in seen)
	assert_eq(seen[-1], "zigzag")
	_press("PreviousMap")
	assert_eq(_game.get("_map_rules"), maps[-1])


## The horse picked may not run on the next map.
func test_a_map_with_fewer_horses_keeps_the_bet_in_it() -> void:
	_pick(5)
	while int((_game.get("_map_rules") as Dictionary)["horses"]) != 4:
		_press("NextMap")
	assert_true(_get_horse_button(3).button_pressed)
	assert_true(_text("Detail").begins_with("Si gana el verde"))
	_speed_up()
	await _play("win")
	assert_eq(Host.current_round["view"]["map"], _game.get("_map_rules")["id"])
	assert_eq(_text("Detail"), "Te llevas 390 fichas")


func test_the_map_cannot_change_during_the_race() -> void:
	assert_true(_button("NextMap").is_visible_in_tree())
	_press("MainButton")
	assert_false(_button("NextMap").is_visible_in_tree())
	await frames(UNTIL_ANSWERED)
	assert_false(_button("NextMap").is_visible_in_tree())


## They are never over the track, whatever the shape of the screen.
func test_the_arrows_fit_next_to_the_track() -> void:
	_game.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for screen: Vector2 in [Vector2(360, 500), Vector2(360, 800), Vector2(888, 500)]:
		_game.size = screen
		await frames(3)
		var side: float = _get_map().scale.x * RaceMap.SIZE
		var track: Rect2 = Rect2(_get_map().global_position, Vector2(side, side))
		for arrow: String in ["PreviousMap", "NextMap"]:
			var room: Rect2 = _button(arrow).get_global_rect()
			assert_true(room.size.x >= 40.0 and room.size.y >= 40.0, "%s" % room)
			assert_true(_game.get_global_rect().encloses(room), "%s in %s" % [room, screen])
			assert_false(room.intersects(track), "%s over %s" % [room, track])

## What the fake server offers is written by hand.
func test_every_map_is_offered_with_its_horses_and_the_same_return() -> void:
	var offered: Dictionary = {}
	for rules: Dictionary in (load(RULES) as GDScript).get_script_constant_map()["RULES"]["maps"]:
		offered[rules["id"]] = rules
	for file: String in DirAccess.get_files_at(MAPS_DIR):
		if not file.ends_with(".tscn"):
			continue
		var map: RaceMap = (load(MAPS_DIR + file) as PackedScene).instantiate()
		tree.root.add_child(map)
		var rules: Dictionary = offered.get(file.get_basename(), {})
		assert_eq(rules.get("horses"), map.get_horse_count(), file)
		assert_eq(
			roundi(rules.get("payoutMultiplier", 0.0) * 100.0), map.get_horse_count() * 975 / 10
		)
		map.free()


func _open_game() -> void:
	_game = (load(SCENE) as PackedScene).instantiate()
	tree.root.add_child(_game)
	# DevHost works out which game is running from the current scene.
	tree.current_scene = _game
	await frames(UNTIL_ANSWERED)
	# It opens on any map, and these count on the horses of one.
	_game.call("_open_map", _game.call("_find_map", "zigzag"))
	_game.call("_prepare_bet")
	_speed_up()


func _speed_up() -> void:
	_get_map().speed = RACE_SPEED
	_get_map().countdown_seconds = 0.1


func _play(result: String) -> void:
	_dev_host.forced_result = result
	_press("MainButton")
	await frames(UNTIL_ANSWERED)
	await _wait_until_visible("MainButton")


func _wait_until_visible(button_name: String) -> void:
	for frame: int in UNTIL_SHOWN:
		if _button(button_name).is_visible_in_tree():
			return
		await frames(1)
	assert_true(false, "%s never came back" % button_name)


func _pick(horse: int) -> void:
	_get_horse_button(horse).pressed.emit()


func _press(button_name: String) -> void:
	_button(button_name).pressed.emit()


func _get_horse_button(horse: int) -> Button:
	return _game.get_node("%HorsePicker").get_child(horse)


func _get_map() -> RaceMap:
	return _game.get_node("%Track").get_child(0)


func _get_racers() -> Array[Node]:
	return _get_map().get_node("%Horses").get_children()


func _button(button_name: String) -> Button:
	return _game.get_node("%" + button_name)


func _text(label_name: String) -> String:
	return (_game.get_node("%" + label_name) as Label).text
