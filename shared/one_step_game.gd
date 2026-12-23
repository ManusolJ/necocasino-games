@abstract class_name OneStepGame
extends Control
## The flow of every game whose round settles as it opens: pick, pay, wait for the server, show
## what it drew.
##
## A game's scene inherits `shared/one_step_game.tscn`, which has the table, the messages, the entry
## picker and the play button, and adds its own stage and choices. Its script extends this one and
## fills in the abstract functions. The money and the order of things stay here.

## The shared theme's label for each kind of message (core/ui_theme.tres).
const PLAIN_STYLE: StringName = &"TitleLabel"
const WIN_STYLE: StringName = &"WinLabel"
const LOSS_STYLE: StringName = &"LossLabel"

## What the play button says.
@export var play_text: String = "Jugar"
## From this width the controls share one row, as on a desktop.
@export var wide_layout_width: float = 640.0

## From the tap on the play button until the result is on screen.
var _is_in_play: bool = false

@onready var _title: Label = %Title
@onready var _detail: Label = %Detail
@onready var _controls: BoxContainer = %Controls
@onready var _entry: EntryPicker = %EntryPicker
@onready var _play: Button = %PlayButton
@onready var _win_sound: AudioStreamPlayer = %WinSound


func _ready() -> void:
	hide()
	resized.connect(_fit_layout)
	_fit_layout()
	_play.pressed.connect(_on_play_pressed)
	Host.initialized.connect(_on_initialized)
	Host.chips_changed.connect(_on_chips_changed)
	Host.round_received.connect(_on_round_received)
	Host.request_failed.connect(_on_request_failed)
	Host.start()


## Sets the stage for a new game, once `Host.game` is known.
@abstract func _prepare() -> void

## Says what to do and what it can pay, before a round.
@abstract func _invite() -> void

## The player's choice, sent as the opening `input` (docs/protocol.md).
@abstract func _get_choice() -> Dictionary

## Blocks or frees the game's own controls.
@abstract func _set_choice_disabled(is_disabled: bool) -> void

## Says that the round is on and, if `is_animated`, starts an animation without an end.
@abstract func _start(is_animated: bool) -> void

## Ends on what the server drew, returning once it is on screen: at once unless `is_animated`.
@abstract func _land(view: Dictionary, is_animated: bool) -> void

## Leaves the stage as it was before `_start()`.
@abstract func _cancel() -> void

## What came out, to complete "Ha salido…".
@abstract func _name_outcome(view: Dictionary) -> String


func _say(title: String, detail: String, style: StringName = PLAIN_STYLE) -> void:
	_title.text = title
	_title.theme_type_variation = style
	_detail.text = detail


func _on_initialized() -> void:
	_prepare()
	_invite()
	_set_in_play(false)
	show()


func _on_play_pressed() -> void:
	if not Host.open_round(_entry.entry, _get_choice()):
		return

	_set_in_play(true)
	_start(not Host.reduced_motion)


func _on_round_received(game_round: Dictionary) -> void:
	var view: Dictionary = game_round["view"]
	await _land(view, not Host.reduced_motion)
	_show_result(game_round)


## The site has already said why, above the frame: the game only goes back to where it was.
func _on_request_failed(_code: String) -> void:
	_cancel()
	_invite()
	_set_in_play(false)


## A round's own balance arrives before its result shows: it waits, or the entry would give it away.
func _on_chips_changed(_chips: int) -> void:
	if not _is_in_play:
		_refresh_controls()


func _show_result(game_round: Dictionary) -> void:
	var prize: int = game_round["prizeChips"]
	var staked: int = game_round["stakedChips"]
	var outcome: String = _name_outcome(game_round["view"])
	if prize > 0:
		_say("¡Ha salido %s!" % outcome, "Te llevas %s" % Chips.describe(prize), WIN_STYLE)
		_win_sound.play()
	else:
		_say("Ha salido %s" % outcome, "Pierdes %s" % Chips.describe(staked), LOSS_STYLE)

	_set_in_play(false)
	Host.revealed()


func _set_in_play(is_in_play: bool) -> void:
	_is_in_play = is_in_play
	_refresh_controls()


func _refresh_controls() -> void:
	var min_entry: int = Host.game["minEntryChips"]
	var max_entry: int = Host.game["maxEntryChips"]
	var can_pay: bool = Host.chips >= min_entry

	_entry.set_range(min_entry, max_entry, Host.chips)
	_entry.disabled = _is_in_play or not can_pay
	_set_choice_disabled(_is_in_play)
	_play.disabled = _is_in_play or not can_pay
	_play.text = play_text if can_pay or _is_in_play else "Te faltan fichas"


func _fit_layout() -> void:
	_controls.vertical = size.x < wide_layout_width
