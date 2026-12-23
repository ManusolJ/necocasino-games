extends OneStepGame
## Cara o cruz: pick a side and an entry, throw, and the server says which side it lands on.

## Each side as the player reads it.
const SIDE_NAMES: Dictionary[String, String] = {Coin.HEADS: "cara", Coin.TAILS: "cruz"}

@onready var _coin: Coin = %Coin
@onready var _heads: Button = %Heads
@onready var _tails: Button = %Tails
@onready var _toss_sound: AudioStreamPlayer = %TossSound
@onready var _land_sound: AudioStreamPlayer = %LandSound


func _prepare() -> void:
	_coin.show_side(Coin.HEADS)


func _invite() -> void:
	var multiplier: float = Host.game["rules"]["payoutMultiplier"]
	var pays: String = Chips.describe_multiplier(roundi(multiplier * 100.0))
	_say("Elige un lado", "Si aciertas, %s" % pays)


func _get_choice() -> Dictionary:
	return {"call": _get_picked_side()}


func _set_choice_disabled(is_disabled: bool) -> void:
	_heads.disabled = is_disabled
	_tails.disabled = is_disabled


func _start(is_animated: bool) -> void:
	_say("¡Al aire!", "Has elegido %s" % SIDE_NAMES[_get_picked_side()])
	if is_animated:
		_coin.toss()
		_toss_sound.play()


func _land(view: Dictionary, is_animated: bool) -> void:
	var side: String = view["side"]
	if not is_animated:
		_coin.show_side(side)
		return

	_coin.land_on(side)
	await _coin.landed
	_land_sound.play()


func _cancel() -> void:
	_coin.cancel()


func _name_outcome(view: Dictionary) -> String:
	return SIDE_NAMES[view["side"]]


func _get_picked_side() -> String:
	return Coin.HEADS if _heads.button_pressed else Coin.TAILS
