extends RefCounted
## The fake server's side of the horse race, for DevHost (core/dev_host.gd). Pays like the API.
##
## In a room, the friends are made up: they come and bet one at a time, each time the game asks for
## news. When the room isn't the player's, its host starts the race once everyone has bet. Any code
## opens a room but NO_ROOM.

const MAP_PATH: String = "res://games/horse_race/maps/%s.json"
## What init says about the game.
const NAME: String = "Carrera de caballos"
const TYPE: String = "chance"
## A map pays 97.5 % of its number of horses, without going over two decimals.
const RULES: Dictionary = {
	"maps":
	[
		{"id": "zigzag", "horses": 6, "payoutMultiplier": 5.85},
		{"id": "spiral", "horses": 6, "payoutMultiplier": 5.85},
		{"id": "windmill", "horses": 4, "payoutMultiplier": 3.9},
		{"id": "pinball", "horses": 5, "payoutMultiplier": 4.87},
		{"id": "cat", "horses": 6, "payoutMultiplier": 5.85},
		{"id": "hourglass", "horses": 5, "payoutMultiplier": 4.87},
	],
	"room": {"maxEntryChips": 10000, "waitSeconds": 1.5},
}
## The part of the bets that goes to the pot of a room, in thousandths.
const POT_SHARE: int = 975
const NO_ROOM: String = "00000"
const FRIENDS: Array[String] = ["Ana", "Luis", "Marta", "Un amigo con el nombre largo", "Sofía"]
## What a bet costs in a room that isn't the player's.
const FRIENDS_ENTRY: int = 1000

## How many players the room will have.
static var _expected: int = 0
## The outcome the debug overlay asked for. In a room, it waits here until the race starts.
static var _forced: String = ""


static func open_round(round_so_far: Dictionary, input: Dictionary, outcome: String) -> Dictionary:
	if input.has("room"):
		return _open_room(round_so_far["stakedChips"], input, outcome)

	var rules: Dictionary = _find_map(input["map"])
	var horse: int = input["horse"]
	if rules.is_empty() or horse < 0 or horse >= rules["horses"]:
		return {"error": "invalid_input"}

	var view: Dictionary = {"map": rules["id"], "horse": horse}
	_run(view, range(rules["horses"]), horse, outcome)

	return {"view": view, "settled": false}


static func act(
	round_so_far: Dictionary, action: String, input: Dictionary, outcome: String
) -> Dictionary:
	var view: Dictionary = round_so_far["view"].duplicate(true)
	if action == "finish" and view["race"] != null:
		return _finish(view, round_so_far["stakedChips"])
	if view.get("phase") != "waiting":
		return {"error": "action_not_allowed"}

	if outcome:
		_forced = outcome
	var me: Dictionary = view["players"][view["you"]]
	var charge: int = 0
	match action:
		"wait":
			_let_friends_move(view)
		"leave":
			view["phase"] = "left"
			view["you"] = null
			return {"view": view, "settled": true, "prizeChips": round_so_far["stakedChips"]}
		"bet":
			charge = view["entryChips"] if me["horse"] == null else 0
			me["horse"] = input["horse"]
			_count_pot(view)
		"start":
			if view["you"] != 0 or _find_backed(view).size() < 2:
				return {"error": "action_not_allowed"}
			_start(view)
		_:
			return {"error": "action_not_allowed"}

	return {"view": view, "settled": false, "chargeChips": charge}


static func _open_room(entry: int, input: Dictionary, outcome: String) -> Dictionary:
	if input["room"] == NO_ROOM:
		return {"error": "room_not_found"}

	var is_new: bool = input["room"] == "new"
	_forced = outcome
	_expected = randi_range(2, FRIENDS.size() + 1)
	var view: Dictionary = {
		"phase": "waiting",
		"code": "%05d" % randi_range(1, 99999) if is_new else input["room"],
		"map": input.get("map", RULES["maps"][0]["id"]),
		"entryChips": entry if is_new else FRIENDS_ENTRY,
		"potChips": 0,
		"players": [],
		"you": 0 if is_new else 1,
		"horses": null,
		"race": null,
	}
	if not is_new:
		view["players"].append({"name": FRIENDS[0], "horse": null})
	view["players"].append({"name": "Tú", "horse": null})

	return {"view": view, "settled": false, "stakedChips": 0}


## One of them comes in or bets, and a host who isn't the player starts once everyone is ready.
static func _let_friends_move(view: Dictionary) -> void:
	var players: Array = view["players"]
	for index: int in players.size():
		if index != view["you"] and players[index]["horse"] == null:
			players[index]["horse"] = randi_range(0, _find_map(view["map"])["horses"] - 1)
			_count_pot(view)
			return
	if players.size() < _expected:
		players.append({"name": FRIENDS[players.size() - 1], "horse": null})
	elif view["you"] != 0 and players[view["you"]]["horse"] != null:
		if _find_backed(view).size() >= 2:
			_start(view)


static func _start(view: Dictionary) -> void:
	var me: Dictionary = view["players"][view["you"]]
	view["players"] = view["players"].filter(
		func(player: Dictionary) -> bool: return player["horse"] != null
	)
	view["you"] = view["players"].find(me)
	view["phase"] = "racing"
	_run(view, _find_bets(view), me["horse"], _forced)
	_forced = ""


## Draws the starting places and runs a race that the horse of one of the `bets` wins, any of them as
## likely. The winner changes places with the one who got to the goal.
static func _run(view: Dictionary, bets: Array, horse: int, outcome: String) -> void:
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MAP_PATH % view["map"]))
	var horses: Array = range(_find_map(view["map"])["horses"])
	horses.shuffle()
	var can_win: Array[int] = []
	can_win.assign(bets.map(func(other: int) -> int: return horses.find(other)))
	var race: Dictionary = RaceSimulator.new(map, RandomNumberGenerator.new()).run(can_win)
	var winner: int = bets.pick_random()
	# The debug overlay can ask for a win or a loss.
	if outcome and (winner == horse) != (outcome == "win"):
		var others: Array = bets.filter(func(other: int) -> bool: return other != horse)
		winner = horse if outcome == "win" else others.pick_random()
	var place: int = race["winner"]
	horses[horses.find(winner)] = horses[place]
	horses[place] = winner
	view["horses"] = horses
	view["race"] = race


static func _finish(view: Dictionary, staked: int) -> Dictionary:
	view["race"]["paths"] = []
	var winner: int = view["horses"][view["race"]["winner"]]
	var prize: int = 0
	if view.has("code"):
		view["phase"] = "over"
		var backers: Array = view["players"].filter(
			func(player: Dictionary) -> bool: return player["horse"] == winner
		)
		if view["players"][view["you"]] in backers:
			prize = view["potChips"] / backers.size()
	elif view["horse"] == winner:
		prize = staked * roundi(_find_map(view["map"])["payoutMultiplier"] * 100.0) / 100

	return {"view": view, "settled": true, "prizeChips": prize}


static func _count_pot(view: Dictionary) -> void:
	var bets: int = 0
	for player: Dictionary in view["players"]:
		bets += 1 if player["horse"] != null else 0
	view["potChips"] = view["entryChips"] * bets * POT_SHARE / 1000


## The horse of each player who has bet.
static func _find_bets(view: Dictionary) -> Array:
	var bets: Array = []
	for player: Dictionary in view["players"]:
		if player["horse"] != null:
			bets.append(player["horse"])

	return bets


## The horses someone has bet on, once each.
static func _find_backed(view: Dictionary) -> Array:
	var backed: Array = []
	for horse: int in _find_bets(view):
		if horse not in backed:
			backed.append(horse)

	return backed


static func _find_map(id: String) -> Dictionary:
	for rules: Dictionary in RULES["maps"]:
		if rules["id"] == id:
			return rules

	return {}
