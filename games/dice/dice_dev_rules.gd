extends RefCounted
## The fake server's side of dice, for DevHost (core/dev_host.gd). Pays like the API.

const HIGHEST_ROLL: int = 100
## What bets give back on average, in thousandths of the entry.
const RETURN_PER_THOUSAND: int = 975
## What init says about the game.
const NAME: String = "Dados"
const TYPE: String = "chance"
const RULES: Dictionary = {
	"minTarget": 5,
	"maxTarget": 95,
	"houseEdgePercent": (1000 - RETURN_PER_THOUSAND) / 10.0,
}


static func open_round(round_so_far: Dictionary, input: Dictionary, outcome: String) -> Dictionary:
	var target: int = input["target"]
	var is_over: bool = input["direction"] == "over"
	if target < RULES["minTarget"] or target > RULES["maxTarget"]:
		return {"error": "invalid_input"}

	var roll: int = randi_range(1, HIGHEST_ROLL)
	if outcome:
		var is_high: bool = is_over == (outcome == "win")
		roll = randi_range(target + 1, HIGHEST_ROLL) if is_high else randi_range(1, target)

	var chance: int = HIGHEST_ROLL - target if is_over else target
	var staked: int = round_so_far["stakedChips"]
	var prize: int = staked * RETURN_PER_THOUSAND / (chance * 10)

	return {
		"view": {"target": target, "direction": input["direction"], "roll": roll},
		"settled": true,
		"prizeChips": prize if (roll > target) == is_over else 0,
	}
