extends RefCounted
## The fake server's side of blackjack, for DevHost (core/dev_host.gd). Pays like the API.
##
## Six decks, shuffled for every round. The dealer looks for blackjack before the player moves and
## stands on every 17. The player can double on the first two cards, and can't split. With perfect
## play that gives back 98.9 % of the entry; any mistake gives back less.

const DECKS: int = 6
const SUITS: Array[String] = ["S", "H", "D", "C"]
const RANKS: Array[String] = ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
const DEALER_STANDS_ON: int = 17
## What a blackjack gives back, entry included, as a percentage of the entry.
const BLACKJACK_PERCENT: int = 250
## Deals tried to find the result the debug overlay asked for. Some can't happen, such as losing by
## asking for a card with 8: then the last deal stands.
const MAX_TRIES: int = 400
## What init says about the game.
const NAME: String = "Blackjack"
const TYPE: String = "chance"
const RULES: Dictionary = {
	"blackjackMultiplier": BLACKJACK_PERCENT / 100.0,
	"dealerStandsOn": DEALER_STANDS_ON,
}

## What the player must not see: the dealer's second card and the cards still to come.
static var _hole: String = ""
static var _shoe: Array[String] = []


static func open_round(round_so_far: Dictionary, input: Dictionary, outcome: String) -> Dictionary:
	if not input.is_empty():
		return {"error": "invalid_input"}

	var staked: int = round_so_far["stakedChips"]
	var result: Dictionary = {}
	for attempt: int in MAX_TRIES:
		_shuffle([])
		var player: Array[String] = [_draw(), _draw()]
		var up_card: String = _draw()
		_hole = _draw()
		result = _open(player, up_card, staked)
		if _is_as_asked(result, staked, outcome):
			break

	return result


static func act(
	round_so_far: Dictionary, action: String, _input: Dictionary, outcome: String
) -> Dictionary:
	var view: Dictionary = round_so_far["view"]
	if not action in view["actions"]:
		return {"error": "action_not_allowed"}

	var up_card: String = view["dealer"][0]
	var entry: int = round_so_far["stakedChips"]
	var staked: int = entry * 2 if action == "double" else entry
	var result: Dictionary = {}
	for attempt: int in MAX_TRIES:
		var player: Array[String] = []
		player.assign(view["player"])
		if outcome:
			_change_hidden(player, up_card)
		if action != "stand":
			player.append(_draw())
		var is_over: bool = action != "hit" or CardHand.count(player) >= CardHand.BLACKJACK
		result = _settle(player, up_card, staked) if is_over else _go_on(player, up_card)
		if _is_as_asked(result, staked, outcome):
			break
	result["chargeChips"] = staked - entry

	return result


static func _open(player: Array[String], up_card: String, staked: int) -> Dictionary:
	var has_blackjack: bool = CardHand.is_blackjack(player)
	if not has_blackjack and not CardHand.is_blackjack([up_card, _hole]):
		return _go_on(player, up_card)

	return _settle(player, up_card, staked)


static func _go_on(player: Array[String], up_card: String) -> Dictionary:
	var actions: Array[String] = ["hit", "stand"]
	if player.size() == 2:
		actions.append("double")

	return {
		"view": {"player": player, "dealer": [up_card], "actions": actions, "outcome": null},
		"settled": false,
	}


static func _settle(player: Array[String], up_card: String, staked: int) -> Dictionary:
	var dealer: Array[String] = [up_card, _hole]
	var total: int = CardHand.count(player)
	var needs_cards: bool = total <= CardHand.BLACKJACK and not CardHand.is_blackjack(player)
	while needs_cards and CardHand.count(dealer) < DEALER_STANDS_ON:
		dealer.append(_draw())

	var outcome: String = _compare(player, dealer)
	var prizes: Dictionary[String, int] = {
		"blackjack": staked * BLACKJACK_PERCENT / 100,
		"win": staked * 2,
		"push": staked,
		"loss": 0,
	}

	return {
		"view": {"player": player, "dealer": dealer, "actions": [], "outcome": outcome},
		"settled": true,
		"prizeChips": prizes[outcome],
	}


static func _compare(player: Array[String], dealer: Array[String]) -> String:
	var mine: int = CardHand.count(player)
	var theirs: int = CardHand.count(dealer)
	if mine > CardHand.BLACKJACK:
		return "loss"
	if CardHand.is_blackjack(player) != CardHand.is_blackjack(dealer):
		return "blackjack" if CardHand.is_blackjack(player) else "loss"
	if mine == theirs:
		return "push"

	return "win" if mine > theirs or theirs > CardHand.BLACKJACK else "loss"


static func _is_as_asked(result: Dictionary, staked: int, outcome: String) -> bool:
	if outcome.is_empty():
		return true
	if not result["settled"]:
		return false

	return result["prizeChips"] > staked if outcome == "win" else result["prizeChips"] == 0


## Draws again what the player hasn't seen. The dealer has already said there is no blackjack.
static func _change_hidden(player: Array[String], up_card: String) -> void:
	_shuffle(player + ([up_card] as Array[String]))
	_hole = _draw()
	while CardHand.is_blackjack([up_card, _hole]):
		_hole = _draw()


## A new shoe, without the cards already on the table.
static func _shuffle(on_the_table: Array[String]) -> void:
	_shoe.clear()
	for deck: int in DECKS:
		for suit: String in SUITS:
			for rank: String in RANKS:
				_shoe.append(rank + suit)
	for card: String in on_the_table:
		_shoe.erase(card)
	_shoe.shuffle()


static func _draw() -> String:
	return _shoe.pop_back()
