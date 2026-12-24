extends RefCounted
## The fake server's side of the horse race, for DevHost (core/dev_host.gd). Pays like the API.

const MAP_PATH: String = "res://games/horse_race/maps/%s.json"
## What init says about the game.
const NAME: String = "Carrera de caballos"
const TYPE: String = "chance"
## A map pays 97.5 % of its number of horses, without going over two decimals.
const RULES: Dictionary = {
	"maps": [{"id": "zigzag", "horses": 6, "payoutMultiplier": 5.85}],
}


static func open_round(_round_so_far: Dictionary, input: Dictionary, outcome: String) -> Dictionary:
	var rules: Dictionary = _find_map(input["map"])
	var horse: int = input["horse"]
	if rules.is_empty() or horse < 0 or horse >= rules["horses"]:
		return {"error": "invalid_input"}

	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MAP_PATH % rules["id"]))
	var race: Dictionary = RaceSimulator.new(map, RandomNumberGenerator.new()).run()
	var horses: Array = range(rules["horses"])
	horses.shuffle()
	# The debug overlay can ask for a win or a loss: the horse changes places with another.
	var winner: int = race["winner"]
	if outcome and (horses[winner] == horse) != (outcome == "win"):
		var place: int = horses.find(horse) if outcome == "win" else (winner + 1) % horses.size()
		var moved: int = horses[winner]
		horses[winner] = horses[place]
		horses[place] = moved

	return {
		"view": {"map": rules["id"], "horse": horse, "horses": horses, "race": race},
		"settled": false,
	}


static func act(
	round_so_far: Dictionary, action: String, _input: Dictionary, _outcome: String
) -> Dictionary:
	if action != "finish":
		return {"error": "action_not_allowed"}

	var view: Dictionary = round_so_far["view"].duplicate(true)
	view["race"]["paths"] = []
	var has_won: bool = view["horses"][view["race"]["winner"]] == view["horse"]
	var percent: int = roundi(_find_map(view["map"])["payoutMultiplier"] * 100.0)

	return {
		"view": view,
		"settled": true,
		"prizeChips": round_so_far["stakedChips"] * percent / 100 if has_won else 0,
	}


static func _find_map(id: String) -> Dictionary:
	for rules: Dictionary in RULES["maps"]:
		if rules["id"] == id:
			return rules

	return {}
