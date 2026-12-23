extends RefCounted
## The fake server's side of the coin toss, for DevHost (core/dev_host.gd). Pays like the API.

## What the player gets back on a win, entry included, as a percentage of the entry.
const PAYOUT_PERCENT: int = 195
## What init says about the game.
const NAME: String = "Cara o cruz"
const TYPE: String = "chance"
const RULES: Dictionary = {"payoutMultiplier": PAYOUT_PERCENT / 100.0}


static func open_round(round_so_far: Dictionary, input: Dictionary, outcome: String) -> Dictionary:
	var picked: Variant = input.get("call")
	if not picked in [Coin.HEADS, Coin.TAILS]:
		return {"error": "invalid_input"}

	var won: bool = outcome == "win" or (outcome == "" and randf() < 0.5)
	var other: String = Coin.TAILS if picked == Coin.HEADS else Coin.HEADS
	var staked: int = round_so_far["stakedChips"]

	return {
		"view": {"call": picked, "side": picked if won else other},
		"settled": true,
		"prizeChips": staked * PAYOUT_PERCENT / 100 if won else 0,
	}
