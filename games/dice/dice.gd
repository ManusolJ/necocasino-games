extends OneStepGame
## Dados: pick a number, bet that the roll goes over it or not, and the server rolls 1 to 100. The
## less likely the bet, the more it pays.

## The bet, as the API names it.
const OVER: String = "over"
const UNDER: String = "under"

@onready var _track: RollTrack = %RollTrack
@onready var _less: Button = %TargetLess
@onready var _more: Button = %TargetMore
@onready var _under: Button = %Under
@onready var _over: Button = %Over
@onready var _roll_sound: AudioStreamPlayer = %RollSound
@onready var _land_sound: AudioStreamPlayer = %LandSound


func _ready() -> void:
	_less.pressed.connect(func() -> void: _pick_target(_track.target - 1))
	_more.pressed.connect(func() -> void: _pick_target(_track.target + 1))
	_over.toggled.connect(_on_over_toggled)
	_track.target_changed.connect(func(_target: int) -> void: _change_bet())
	super()


func _prepare() -> void:
	_track.min_target = int(Host.game["rules"]["minTarget"])
	_track.max_target = int(Host.game["rules"]["maxTarget"])
	_change_bet()


func _invite() -> void:
	var chance: int = _track.get_win_percent()
	_say("Elige tu número", "%d%% de acertar, %s" % [chance, _describe_pay(chance)])


func _get_choice() -> Dictionary:
	return {"target": _track.target, "direction": OVER if _track.is_over else UNDER}


func _set_choice_disabled(is_disabled: bool) -> void:
	_under.disabled = is_disabled
	_over.disabled = is_disabled
	_track.disabled = is_disabled
	_less.disabled = is_disabled or _track.target == _track.min_target
	_more.disabled = is_disabled or _track.target == _track.max_target


func _start(is_animated: bool) -> void:
	_say("¡Ahí va!", "Has elegido %s" % _describe_bet().to_lower())
	if is_animated:
		_track.roll()
		_roll_sound.play()


func _land(view: Dictionary, is_animated: bool) -> void:
	var number: int = int(view["roll"])
	if not is_animated:
		_track.show_roll(number)
		return

	_track.land_on(number)
	await _track.landed
	_land_sound.play()


func _cancel() -> void:
	_track.clear()


func _name_outcome(view: Dictionary) -> String:
	return str(int(view["roll"]))


func _on_over_toggled(is_over: bool) -> void:
	_track.is_over = is_over
	_change_bet()


func _pick_target(target: int) -> void:
	_track.target = target
	_change_bet()


## A new bet makes the last result old: the die forgets it, and the messages say what it can pay.
func _change_bet() -> void:
	_track.clear()
	_under.text = "Hasta %d" % _track.target
	_over.text = "Más de %d" % _track.target
	_set_choice_disabled(_is_in_play)
	_invite()


func _describe_bet() -> String:
	return _over.text if _track.is_over else _under.text


## What the API pays for that chance, never rounded up. Whole numbers, because 97.5 / 50 in
## decimals can fall just short of 1.95.
func _describe_pay(chance: int) -> String:
	var edge: float = Host.game["rules"]["houseEdgePercent"]
	var return_per_thousand: int = 1000 - roundi(edge * 10.0)

	return Chips.describe_multiplier(return_per_thousand * 100 / (chance * 10))
