extends Control
## Cara o cruz: pick a side and an entry, throw, and the server says which side it lands on.

## Each side as the player reads it.
const SIDE_NAMES: Dictionary[String, String] = {Coin.HEADS: "cara", Coin.TAILS: "cruz"}
## The shared theme's label for each kind of message (core/ui_theme.tres).
const PLAIN_STYLE: StringName = &"TitleLabel"
const WIN_STYLE: StringName = &"WinLabel"
const LOSS_STYLE: StringName = &"LossLabel"

## From this width the controls share one row, as on a desktop.
@export var wide_layout_width: float = 640.0

## From the tap on Lanzar until the coin has landed.
var _is_in_play: bool = false

@onready var _coin: Coin = %Coin
@onready var _title: Label = %Title
@onready var _detail: Label = %Detail
@onready var _controls: BoxContainer = %Controls
@onready var _heads: Button = %Heads
@onready var _tails: Button = %Tails
@onready var _entry: EntryPicker = %EntryPicker
@onready var _throw: Button = %Throw
@onready var _toss_sound: AudioStreamPlayer = %TossSound
@onready var _land_sound: AudioStreamPlayer = %LandSound
@onready var _win_sound: AudioStreamPlayer = %WinSound


func _ready() -> void:
	hide()
	resized.connect(_fit_layout)
	_fit_layout()
	_throw.pressed.connect(_on_throw_pressed)
	_coin.landed.connect(_on_coin_landed)
	Host.initialized.connect(_on_initialized)
	Host.chips_changed.connect(_on_chips_changed)
	Host.round_received.connect(_on_round_received)
	Host.request_failed.connect(_on_request_failed)
	Host.start()


func _on_initialized() -> void:
	_coin.show_side(Coin.HEADS)
	_invite()
	_set_in_play(false)
	show()


func _on_throw_pressed() -> void:
	var picked: String = Coin.HEADS if _heads.button_pressed else Coin.TAILS
	if not Host.open_round(_entry.entry, {"call": picked}):
		return

	_set_in_play(true)
	_say("¡Al aire!", "Has elegido %s" % SIDE_NAMES[picked])
	if not Host.reduced_motion:
		_coin.toss()
		_toss_sound.play()


func _on_round_received(game_round: Dictionary) -> void:
	var side: String = game_round["view"]["side"]
	if Host.reduced_motion:
		_coin.show_side(side)
		_show_result()
	else:
		_coin.land_on(side)


func _on_coin_landed() -> void:
	_land_sound.play()
	_show_result()


## The site has already said why, above the frame: the game only goes back to where it was.
func _on_request_failed(_code: String) -> void:
	_coin.cancel()
	_invite()
	_set_in_play(false)


## A round's own balance arrives before the coin lands: it waits, or the entry would give it away.
func _on_chips_changed(_chips: int) -> void:
	if not _is_in_play:
		_refresh_controls()


func _show_result() -> void:
	var prize: int = Host.current_round["prizeChips"]
	var staked: int = Host.current_round["stakedChips"]
	var side: String = SIDE_NAMES[_coin.side]
	if prize > 0:
		_say("¡Ha salido %s!" % side, "Te llevas %s" % Chips.describe(prize), WIN_STYLE)
		_win_sound.play()
	else:
		_say("Ha salido %s" % side, "Pierdes %s" % Chips.describe(staked), LOSS_STYLE)

	_set_in_play(false)
	Host.revealed()


func _invite() -> void:
	var multiplier: float = Host.game["rules"]["payoutMultiplier"]
	_say("Elige un lado", "Si aciertas, ×%s" % String.num(multiplier).replace(".", ","))


func _say(title: String, detail: String, style: StringName = PLAIN_STYLE) -> void:
	_title.text = title
	_title.theme_type_variation = style
	_detail.text = detail


func _set_in_play(is_in_play: bool) -> void:
	_is_in_play = is_in_play
	_refresh_controls()


func _refresh_controls() -> void:
	var min_entry: int = Host.game["minEntryChips"]
	var max_entry: int = Host.game["maxEntryChips"]
	var can_pay: bool = Host.chips >= min_entry

	_entry.set_range(min_entry, max_entry, Host.chips)
	_entry.disabled = _is_in_play or not can_pay
	_heads.disabled = _is_in_play
	_tails.disabled = _is_in_play
	_throw.disabled = _is_in_play or not can_pay
	_throw.text = "Lanzar" if can_pay or _is_in_play else "Te faltan fichas"


func _fit_layout() -> void:
	_controls.vertical = size.x < wide_layout_width
