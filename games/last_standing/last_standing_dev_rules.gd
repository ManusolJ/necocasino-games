extends RefCounted
## The fake server's side of the last one standing, for DevHost (core/dev_host.gd). Pays like the
## API.
##
## From two to eight players on sixteen tiles. Every turn they all pick a tile in secret, and then
## some tiles blow up, drawn after the picks and without looking at them. The last one standing
## takes the pot. If the last ones fall together, or share the only tile left, they split it.
##
## In the casino the rivals are other players. Here they are made up, to try the game alone: they
## come and pick a few at a time, each time the game asks for news, and pick at random. The pot is
## what everyone paid less the house's share, so on average a player gets back 97.5 % of the entry.

const COLUMNS: int = 4
const ROWS: int = 4
const MIN_PLAYERS: int = 2
const MAX_PLAYERS: int = 8
## What a seat can cost. Everyone at a table pays the same.
const ENTRIES: Array[int] = [100, 1000, 10000]
## The tiles that blow up each turn. The last tile always holds.
const BLASTS: Array[int] = [4, 4, 3, 2, 1, 1]
## The part of the entries that goes to the pot, in thousandths.
const POT_SHARE: int = 975
## From the second player until the game starts, if the table doesn't fill up before.
const START_SECONDS: int = 20
const PICK_SECONDS: int = 15
## What the game takes to show a turn, on top of the time to pick.
const SHOW_SECONDS: int = 7
## How long the game waits before it asks for news, and what that is with the answer's delay.
const WAIT_SECONDS: float = 1.5
const SECONDS_PER_WAIT: int = 2
## Each one's hair has the colour she is named after (games/last_standing/arena.gd).
const RIVALS: Array[String] = ["Roja", "Verde", "Turquesa", "Azul", "Violeta", "Rosa", "Blanca"]
## What init says about the game.
const NAME: String = "La última en pie"
const TYPE: String = "chance"
const RULES: Dictionary = {
	"minPlayers": MIN_PLAYERS,
	"maxPlayers": MAX_PLAYERS,
	"entries": ENTRIES,
	"columns": COLUMNS,
	"rows": ROWS,
	"blasts": BLASTS,
	"pickSeconds": PICK_SECONDS,
	"waitSeconds": WAIT_SECONDS,
}

## How many players will come to this table.
static var _expected: int = MAX_PLAYERS
## The outcome the debug overlay asked for. It waits here until a turn is played.
static var _forced: String = ""


static func open_round(round_so_far: Dictionary, input: Dictionary, outcome: String) -> Dictionary:
	if not input.is_empty():
		return {"error": "invalid_input"}
	if round_so_far["stakedChips"] not in ENTRIES:
		return {"error": "entry_out_of_range"}

	_forced = outcome
	_expected = randi_range(MIN_PLAYERS, MAX_PLAYERS)
	var tiles: Array[int] = []
	tiles.assign(range(COLUMNS * ROWS))
	var view: Dictionary = {
		"phase": "waiting",
		"players": [],
		"you": randi_range(0, mini(2, _expected - 1)),
		"yourPick": null,
		"tiles": tiles,
		"blown": [],
		"turn": 0,
		"secondsLeft": null,
		"potChips": 0,
		"winners": [],
	}
	# Some may be there already.
	for index: int in view["you"] + 1:
		_seat_someone(view, "Tú" if index == view["you"] else "")
	_count_the_table(view, round_so_far["stakedChips"])

	return {"view": view, "settled": false}


static func act(
	round_so_far: Dictionary, action: String, input: Dictionary, outcome: String
) -> Dictionary:
	var view: Dictionary = round_so_far["view"].duplicate(true)
	var is_waiting: bool = view["phase"] == "waiting"
	if outcome:
		_forced = outcome
	match action:
		"wait":
			if not input.is_empty():
				return {"error": "invalid_input"}
		"leave":
			if not is_waiting:
				return {"error": "action_not_allowed"}
			view["phase"] = "left"
			return {"view": view, "settled": true, "prizeChips": round_so_far["stakedChips"]}
		"pick":
			if is_waiting:
				return {"error": "action_not_allowed"}
			if not _is_pick(input, view):
				return {"error": "invalid_input"}
			# Too late for that turn: she stayed where she was, and this only asks for news.
			if input["turn"] == view["turn"] and view["yourPick"] == null:
				view["yourPick"] = input["tile"]
				view["players"][view["you"]]["hasPicked"] = true
		_:
			return {"error": "action_not_allowed"}

	if is_waiting:
		_let_more_in(view, round_so_far["stakedChips"])
	elif view["yourPick"] != null and _has_everyone_picked(view):
		return _play_turn(view)

	return {"view": view, "settled": false}


## Someone else may come, and the game starts when the table is full or the time is up.
static func _let_more_in(view: Dictionary, entry: int) -> void:
	for index: int in randi_range(0, 2):
		if view["players"].size() < _expected:
			_seat_someone(view, "")
	_count_the_table(view, entry)
	if view["players"].size() == MAX_PLAYERS or view["secondsLeft"] == 0:
		view["phase"] = "picking"
		view["secondsLeft"] = PICK_SECONDS


## On a tile of her own.
static func _seat_someone(view: Dictionary, player_name: String) -> void:
	var free: Array[int] = view["tiles"].duplicate()
	var rivals: int = 0
	for player: Dictionary in view["players"]:
		free.erase(player["tile"])
		rivals += 0 if player["name"] == "Tú" else 1
	var seated: Dictionary = {
		"name": player_name if player_name else RIVALS[rivals],
		"tile": free.pick_random(),
		"fellOn": 0,
		"hasPicked": false,
	}
	view["players"].append(seated)


static func _count_the_table(view: Dictionary, entry: int) -> void:
	var count: int = view["players"].size()
	view["potChips"] = entry * count * POT_SHARE / 1000
	if view["secondsLeft"] != null:
		view["secondsLeft"] = maxi(view["secondsLeft"] - SECONDS_PER_WAIT, 0)
	elif count >= MIN_PLAYERS:
		view["secondsLeft"] = START_SECONDS


static func _is_pick(input: Dictionary, view: Dictionary) -> bool:
	if input.size() != 2 or not input.get("tile") is int or not input.get("turn") is int:
		return false

	return input["turn"] < view["turn"] or input["tile"] in view["tiles"]


## Some of the rivals make up their minds. False while there is any left.
static func _has_everyone_picked(view: Dictionary) -> bool:
	var undecided: Array = view["players"].filter(
		func(player: Dictionary) -> bool: return player["fellOn"] == 0 and not player["hasPicked"]
	)
	undecided.shuffle()
	var count: int = randi_range(1, 4)
	for player: Dictionary in undecided.slice(0, count):
		player["hasPicked"] = true

	return undecided.size() <= count


static func _play_turn(view: Dictionary) -> Dictionary:
	var tile: int = view["yourPick"]
	var tiles: Array[int] = view["tiles"].duplicate()
	var blown: Array[int] = _draw_blown(tiles, BLASTS[view["turn"]], tile)
	view["turn"] += 1
	view["blown"] = blown
	view["tiles"] = tiles.filter(func(other: int) -> bool: return other not in blown)
	_move_players(view, tile, tiles)
	_forced = ""
	view["yourPick"] = null
	view["secondsLeft"] = PICK_SECONDS + SHOW_SECONDS

	return _finish_turn(view)


## The tiles that blow up, in order. The debug overlay can ask for the player's to be one or not.
static func _draw_blown(tiles: Array[int], count: int, tile: int) -> Array[int]:
	var others: Array[int] = tiles.duplicate()
	others.shuffle()
	if _forced:
		others.erase(tile)
		others.insert(0 if _forced == "loss" else others.size(), tile)
	var blown: Array[int] = others.slice(0, count)
	blown.shuffle()

	return blown


## Everyone still in goes to a tile, and falls if it blows up.
static func _move_players(view: Dictionary, tile: int, tiles: Array[int]) -> void:
	var choices: Array[int] = tiles
	if _forced:
		# To win, all the rivals have to fall; to lose, someone has to be left.
		choices = view["blown" if _forced == "win" else "tiles"]
	for index: int in view["players"].size():
		var player: Dictionary = view["players"][index]
		player["hasPicked"] = false
		if player["fellOn"] > 0:
			continue
		player["tile"] = tile if index == view["you"] else choices.pick_random()
		if player["tile"] in view["blown"]:
			player["fellOn"] = view["turn"]


## The player's round ends with the game, or as soon as she is out of it.
static func _finish_turn(view: Dictionary) -> Dictionary:
	var standing: Array[int] = _find_players(view, 0)
	var is_over: bool = standing.size() <= 1 or view["tiles"].size() == 1
	if is_over:
		view["winners"] = standing if standing else _find_players(view, view["turn"])
	var is_winner: bool = view["you"] in view["winners"]
	var is_settled: bool = is_over or view["you"] not in standing
	if is_settled:
		view["phase"] = "over"
		view["secondsLeft"] = null

	return {
		"view": view,
		"settled": is_settled,
		"prizeChips": view["potChips"] / view["winners"].size() if is_winner else 0,
	}


## The ones who fell on that turn; 0 for the ones still standing.
static func _find_players(view: Dictionary, fell_on: int) -> Array[int]:
	var found: Array[int] = []
	for index: int in view["players"].size():
		if view["players"][index]["fellOn"] == fell_on:
			found.append(index)

	return found
