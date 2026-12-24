extends RefCounted
## The fake server's side of the rocket to the moon, for DevHost (core/dev_host.gd). Pays like the
## API.
##
## The prize grows with the height, and the rocket blows up at one drawn when the player pays, which
## nobody sees until the round is over. She takes the height she jumps at, if it is below that.
## Heights are the multiplier in hundredths: 135 is ×1,35.
##
## The chance of getting past any height is 97.5 % divided by its multiplier, so whenever she jumps,
## on average she gets back 97.5 % of the entry.

## Where the rocket starts, and the lowest jump that pays.
const GROUND: int = 100
const MIN_JUMP: int = 101
## The moon: whoever gets there is paid without jumping.
const MAX_HEIGHT: int = 5000
## What a player gets back on average, in hundredths of a percent of the entry.
const RETURN: float = 97.5
## Each second the height is multiplied by e to this. It doubles in less than six seconds.
const GROWTH: float = 0.12
## How long the game waits before it asks again whether the rocket is still flying.
const WAIT_SECONDS: float = 0.5
## Where the debug overlay's Loss makes it blow up, if it is pressed before the launch.
const LOSS_HEIGHT: int = 160
## What init says about the game.
const NAME: String = "Neco-cohete a la luna"
const TYPE: String = "chance"
const RULES: Dictionary = {
	"growthPerSecond": GROWTH,
	"maxHeight": MAX_HEIGHT,
	"waitSeconds": WAIT_SECONDS,
}

## Where this rocket blows up. Over MAX_HEIGHT, it gets to the moon.
static var _explosion: int = 0


static func open_round(_round: Dictionary, input: Dictionary, outcome: String) -> Dictionary:
	if not input.is_empty():
		return {"error": "invalid_input"}

	_explosion = _draw_explosion()
	if outcome:
		_explosion = MAX_HEIGHT + 1 if outcome == "win" else LOSS_HEIGHT

	return {"view": {"height": GROUND, "explosion": null, "outcome": null}, "settled": false}


static func act(
	round_so_far: Dictionary, action: String, input: Dictionary, outcome: String
) -> Dictionary:
	if action not in ["wait", "jump"]:
		return {"error": "action_not_allowed"}
	var lowest: int = round_so_far["view"]["height"]
	if action == "jump":
		lowest = maxi(lowest, MIN_JUMP)
	var height: Variant = input.get("height")
	if input.size() != 1 or not height is int or height < lowest or height > MAX_HEIGHT:
		return {"error": "invalid_input"}

	if outcome:
		_explosion = height if outcome == "loss" else MAX_HEIGHT + 1
	if height >= _explosion:
		return _finish(_explosion, "exploded", 0)
	if action == "wait":
		var view: Dictionary = {"height": height, "explosion": null, "outcome": null}
		return {"view": view, "settled": false}

	var prize: int = round_so_far["stakedChips"] * height / 100
	return _finish(height, "moon" if height == MAX_HEIGHT else "jumped", prize)


## Now that it is over, she can see where it blew up, or would have.
static func _finish(height: int, outcome: String, prize: int) -> Dictionary:
	var explosion: Variant = _explosion if _explosion <= MAX_HEIGHT else null

	return {
		"view": {"height": height, "explosion": explosion, "outcome": outcome},
		"settled": true,
		"prizeChips": prize,
	}


## Over any height H with a chance of RETURN / H, or right on the ground.
static func _draw_explosion() -> int:
	return maxi(floori(RETURN / (1.0 - randf())) + 1, GROUND)
