extends RefCounted
## The fake server's side of the laser duel, for DevHost (core/dev_host.gd). Pays like the API.
##
## Two players pick at the same time to charge, shoot or cover. A shot costs a charge, hits whoever
## is charging and is stopped by a cover. With MAX_CHARGES the shot takes them all and goes through
## the cover: without that, covering every turn would never lose. Two shots stop each other. If
## nobody has fallen after TURNS turns, they split the pot.
##
## In the casino the rival is another player. Here she is made up, to try the game alone: she comes
## and picks while the game asks for news. The pot is what both paid less the house's share, so on
## average a player gets back 97.5 % of the entry.

const PLAYERS: int = 2
## What a seat can cost. Both pay the same.
const ENTRIES: Array[int] = [100, 1000, 10000]
## The part of the entries that goes to the pot, in thousandths.
const POT_SHARE: int = 975
const START_CHARGES: int = 1
const MAX_CHARGES: int = 3
const TURNS: int = 15
const PICK_SECONDS: int = 10
## What the game takes to show a turn, on top of the time to pick.
const SHOW_SECONDS: int = 4
## How long the game waits before it asks for news.
const WAIT_SECONDS: float = 1.5
const CHARGE: String = "charge"
const SHOOT: String = "shoot"
const COVER: String = "cover"
## A shot with every charge. Players pick SHOOT, and the view says it was this.
const BLAST: String = "blast"
## What init says about the game.
const NAME: String = "Duelo de láseres"
const TYPE: String = "chance"
const RULES: Dictionary = {
	"minPlayers": PLAYERS,
	"maxPlayers": PLAYERS,
	"entries": ENTRIES,
	"startCharges": START_CHARGES,
	"maxCharges": MAX_CHARGES,
	"turns": TURNS,
	"pickSeconds": PICK_SECONDS,
	"waitSeconds": WAIT_SECONDS,
}

## The outcome the debug overlay asked for. The rival plays for it until the duel ends.
static var _forced: String = ""


static func open_round(round_so_far: Dictionary, input: Dictionary, outcome: String) -> Dictionary:
	if not input.is_empty():
		return {"error": "invalid_input"}
	if round_so_far["stakedChips"] not in ENTRIES:
		return {"error": "entry_out_of_range"}

	_forced = outcome
	var view: Dictionary = {
		"phase": "waiting",
		"players": [],
		"you": 0,
		"yourPick": null,
		"turn": 0,
		"secondsLeft": null,
		"potChips": 0,
		"winners": [],
	}
	# Someone may be there already.
	if randf() < 0.3:
		view["you"] = 1
		_seat_someone(view, "Roja")
	_seat_someone(view, "Tú")
	_start_if_full(view, round_so_far["stakedChips"])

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
			# Too late for that turn: she covered herself, and this only asks for news.
			if input["turn"] == view["turn"] and view["yourPick"] == null:
				view["yourPick"] = input["move"]
				view["players"][view["you"]]["hasPicked"] = true
		_:
			return {"error": "action_not_allowed"}

	if is_waiting:
		if randf() < 0.5:
			_seat_someone(view, "Roja")
			_start_if_full(view, round_so_far["stakedChips"])
		return {"view": view, "settled": false}

	if randf() < 0.5:
		view["players"][1 - view["you"]]["hasPicked"] = true
	if view["yourPick"] != null and view["players"][1 - view["you"]]["hasPicked"]:
		return _play_turn(view)

	return {"view": view, "settled": false}


static func _seat_someone(view: Dictionary, player_name: String) -> void:
	view["players"].append(
		{"name": player_name, "charges": START_CHARGES, "move": null, "hasPicked": false}
	)


static func _start_if_full(view: Dictionary, entry: int) -> void:
	view["potChips"] = entry * view["players"].size() * POT_SHARE / 1000
	if view["players"].size() == PLAYERS:
		view["phase"] = "picking"
		view["secondsLeft"] = PICK_SECONDS


static func _is_pick(input: Dictionary, view: Dictionary) -> bool:
	if input.size() != 2 or not input.get("turn") is int:
		return false
	if input.get("move") not in [CHARGE, SHOOT, COVER]:
		return false

	var charges: int = view["players"][view["you"]]["charges"]
	return input["turn"] < view["turn"] or input["move"] != SHOOT or charges > 0


static func _play_turn(view: Dictionary) -> Dictionary:
	var you: int = view["you"]
	var picks: Array[String] = ["", ""]
	picks[you] = view["yourPick"]
	picks[1 - you] = _pick_for_the_rival(view)
	for index: int in PLAYERS:
		_make_move(view["players"][index], picks[index])
	view["turn"] += 1
	view["yourPick"] = null
	view["secondsLeft"] = PICK_SECONDS + SHOW_SECONDS

	var moves: Array[String] = [view["players"][0]["move"], view["players"][1]["move"]]
	if _hits(moves[0], moves[1]):
		view["winners"] = [0]
	elif _hits(moves[1], moves[0]):
		view["winners"] = [1]
	elif view["turn"] == TURNS:
		view["winners"] = [0, 1]
	var is_over: bool = not view["winners"].is_empty()
	if is_over:
		view["phase"] = "over"
		view["secondsLeft"] = null

	return {
		"view": view,
		"settled": is_over,
		"prizeChips": view["potChips"] / view["winners"].size() if you in view["winners"] else 0,
	}


static func _make_move(player: Dictionary, pick: String) -> void:
	player["hasPicked"] = false
	player["move"] = pick
	if pick == CHARGE:
		player["charges"] = mini(player["charges"] + 1, MAX_CHARGES)
	elif pick == SHOOT and player["charges"] == MAX_CHARGES:
		player["move"] = BLAST
		player["charges"] = 0
	elif pick == SHOOT:
		player["charges"] -= 1


static func _hits(move: String, other: String) -> bool:
	return (move == SHOOT and other == CHARGE) or (move == BLAST and other in [CHARGE, COVER])


## Any move that makes sense, unless the debug overlay asked for something. Real players can't see
## the other's pick: only `_forced` looks at it.
static func _pick_for_the_rival(view: Dictionary) -> String:
	var pick: String = view["yourPick"]
	var hers: int = view["players"][1 - view["you"]]["charges"]
	var yours: int = view["players"][view["you"]]["charges"]
	match _forced:
		"win":
			return CHARGE if pick == SHOOT or hers < MAX_CHARGES else COVER
		"loss":
			if pick == CHARGE and hers > 0 or pick == COVER and hers == MAX_CHARGES:
				return SHOOT
			if pick == SHOOT:
				return SHOOT if hers > 0 else COVER
			return CHARGE

	if hers == MAX_CHARGES and yours == 0:
		return SHOOT
	var choices: Array[String] = [CHARGE]
	if hers > 0:
		choices.append(SHOOT)
	if yours > 0:
		choices.append(COVER)

	return choices.pick_random()
