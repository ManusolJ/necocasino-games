extends Control
## Blackjack against Neco-Arc: get closer to 21 than her without going over.
##
## The round stays open while the player decides, so it can't be a OneStepGame. It borrows that
## game's scene, and this script talks to Host itself (docs/how-it-works.md, "Games with turns").

## The shared theme's label for each kind of message (core/ui_theme.tres).
const PLAIN_STYLE: StringName = &"TitleLabel"
const WIN_STYLE: StringName = &"WinLabel"
const LOSS_STYLE: StringName = &"LossLabel"
## The moves, as the API names them.
const HIT: String = "hit"
const STAND: String = "stand"
const DOUBLE: String = "double"
## The cards that aren't read as a number.
const RANK_NAMES: Dictionary[String, String] = {
	"A": "un as", "J": "una jota", "Q": "una reina", "K": "un rey"
}

## From this width the controls share one row, and so do the hands, as on a desktop.
@export var wide_layout_width: float = 640.0
## She shuffles at least this long, because the server usually answers at once.
@export_range(0.0, 3.0, 0.1) var min_shuffle_seconds: float = 0.7
## Before each card of the dealer's own play, for the player to follow it.
@export_range(0.0, 2.0, 0.1) var suspense_seconds: float = 0.4
## Rounds won or lost in a row for the dealer to make a scene of it.
@export_range(2, 10) var streak_rounds: int = 3

## From the tap that pays until the result is on screen.
var _is_in_play: bool = false
## Waiting for the server, or for the cards to stop moving.
var _is_busy: bool = false
## The round on the table, or 0 when there is none.
var _round_id: int = 0
## Rounds in a row that the dealer has won, or lost if negative, since the game opened.
var _streak: int = 0
var _shuffle: Tween

@onready var _title: Label = %Title
@onready var _detail: Label = %Detail
@onready var _controls: BoxContainer = %Controls
@onready var _entry: EntryPicker = %EntryPicker
@onready var _play: Button = %PlayButton
@onready var _win_sound: AudioStreamPlayer = %WinSound
@onready var _actions: Control = %Actions
@onready var _hit: Button = %Hit
@onready var _stand: Button = %Stand
@onready var _double: Button = %Double
@onready var _dealer: Dealer = %Dealer
@onready var _hands: BoxContainer = %Hands
@onready var _dealer_hand: CardHand = %DealerHand
@onready var _player_hand: CardHand = %PlayerHand
@onready var _giant: GiantNeco = %Giant
@onready var _card_sound: AudioStreamPlayer = %CardSound


func _ready() -> void:
	hide()
	resized.connect(_fit_layout)
	_fit_layout()
	_play.pressed.connect(_on_play_pressed)
	_hit.pressed.connect(func() -> void: _act(HIT, "¡Carta!"))
	_stand.pressed.connect(func() -> void: _act(STAND, "Te plantas"))
	_double.pressed.connect(func() -> void: _act(DOUBLE, "¡Doblas!"))
	Host.initialized.connect(_on_initialized)
	Host.chips_changed.connect(func(_chips: int) -> void: _refresh_controls())
	Host.round_received.connect(_on_round_received)
	Host.request_failed.connect(_on_request_failed)
	Host.start()


func _on_initialized() -> void:
	_dealer.is_animated = not Host.reduced_motion
	if Host.has_open_round():
		_pick_up_round()
	else:
		_clear_table()
		_dealer.enter()
	show()


func _on_play_pressed() -> void:
	if not Host.open_round(_entry.entry):
		return

	_clear_table()
	_set_state(true, true)
	_say("Barajando…", "Juegas %s" % Chips.describe(_entry.entry))
	_dealer.is_animated = not Host.reduced_motion
	_dealer.set_mood(Dealer.SHUFFLE)
	_shuffle = _start_pause(min_shuffle_seconds)


func _act(action: String, title: String) -> void:
	if not Host.act(action):
		return

	_say(title, "Tienes %s" % CardHand.describe(_player_hand.get_faces()))
	_set_state(true, true)


func _on_round_received(game_round: Dictionary) -> void:
	_round_id = game_round["id"]
	_dealer.is_animated = not Host.reduced_motion
	if Host.reduced_motion:
		_show_cards(game_round["view"])
	else:
		await _play_cards(game_round["view"])

	if game_round["state"] == "settled":
		_show_result(game_round)
	else:
		_give_turn()
	Host.revealed()


## The site has already said why, above the frame. The round usually goes on where it was, and
## sometimes the server sent it along, further on or over.
func _on_request_failed(_code: String) -> void:
	if Host.has_open_round():
		_pick_up_round()
	elif _round_id != 0 and Host.current_round.get("id") == _round_id:
		_show_cards(Host.current_round["view"])
		_show_result(Host.current_round)
	else:
		_clear_table()


## Goes on with the open round as the server has it.
func _pick_up_round() -> void:
	_round_id = Host.current_round["id"]
	_entry.entry = Host.current_round["stakedChips"]
	_show_cards(Host.current_round["view"])
	_give_turn()


func _clear_table() -> void:
	_round_id = 0
	_giant.go_away()
	_player_hand.clear()
	_dealer_hand.clear()
	_dealer.set_mood(Dealer.IDLE)
	var multiplier: float = Host.game["rules"]["blackjackMultiplier"]
	var pays: String = Chips.describe_multiplier(roundi(multiplier * 100.0))
	_say("¿Jugamos, nya?", "Un blackjack paga %s" % pays)
	_set_state(false, false)


func _give_turn() -> void:
	var up_card: String = _dealer_hand.get_faces()[0]
	var rank: String = up_card.left(-1)
	_say(
		"Tienes %s" % CardHand.describe(_player_hand.get_faces()),
		"Neco-Arc enseña %s" % RANK_NAMES.get(rank, "un " + rank)
	)
	_dealer.wait_for_player()
	_set_state(true, false)


## The table as `view` says, at once.
func _show_cards(view: Dictionary) -> void:
	_player_hand.show_faces(_read_cards(view["player"]))
	var dealer: Array[String] = _read_cards(view["dealer"])
	if dealer.size() == 1:
		dealer.append(PlayingCard.BACK)
	_dealer_hand.show_faces(dealer)


## Moves the cards from what is on the table to what `view` says, one by one. The dealer's second
## card is only in the view when it is time to turn it.
func _play_cards(view: Dictionary) -> void:
	var player: Array[String] = _read_cards(view["player"])
	var dealer: Array[String] = _read_cards(view["dealer"])
	if _player_hand.get_faces().is_empty():
		if _shuffle and _shuffle.is_running():
			await _shuffle.finished
		_say("¡Ahí van!", _detail.text)
		_dealer.set_mood(Dealer.IDLE)
		await _deal(_player_hand, player[0])
		await _deal(_dealer_hand, dealer[0])
		await _deal(_player_hand, player[1])
		await _deal(_dealer_hand, PlayingCard.BACK)

	for index: int in range(_player_hand.get_faces().size(), player.size()):
		await _deal(_player_hand, player[index])
	if dealer.size() == 1:
		return

	await _start_pause(suspense_seconds).finished
	_dealer.make_gesture(Dealer.POINT)
	_card_sound.play()
	await _dealer_hand.reveal(dealer[1])
	for index: int in range(2, dealer.size()):
		await _start_pause(suspense_seconds).finished
		await _deal(_dealer_hand, dealer[index])
	await _start_pause(suspense_seconds).finished


func _deal(hand: CardHand, face: String) -> void:
	_dealer.make_gesture(Dealer.DEAL)
	_card_sound.play()
	await hand.deal(face, _dealer.get_hands_place())


func _show_result(game_round: Dictionary) -> void:
	var prize: int = game_round["prizeChips"]
	var lost: String = "Pierdes %s" % Chips.describe(game_round["stakedChips"])
	var mine: int = CardHand.count(_player_hand.get_faces())
	var hers: int = CardHand.count(_dealer_hand.get_faces())
	var mood: StringName = Dealer.SHOCK
	match game_round["view"]["outcome"]:
		"blackjack":
			_say("¡Blackjack!", "Te llevas %s" % Chips.describe(prize), WIN_STYLE)
			_streak = mini(_streak, 0) - 1
			_win_sound.play()
			if not Host.reduced_motion:
				_giant.pop_up()
		"win":
			var is_over: bool = hers > CardHand.BLACKJACK
			var title: String = "¡Neco-Arc se pasa!" if is_over else "¡Ganas con %d!" % mine
			_say(title, "Te llevas %s" % Chips.describe(prize), WIN_STYLE)
			_streak = mini(_streak, 0) - 1
			mood = Dealer.BLOW_UP if is_over else Dealer.SHOCK
			_win_sound.play()
		"push":
			_say("Empate a %d" % mine, "Recuperas %s" % Chips.describe(prize))
			mood = Dealer.SHRUG
		_:
			_streak = maxi(_streak, 0) + 1
			if mine > CardHand.BLACKJACK:
				_say("Te pasas con %d" % mine, lost, LOSS_STYLE)
				mood = Dealer.CHEER
			else:
				var has_blackjack: bool = CardHand.is_blackjack(_dealer_hand.get_faces())
				var how: String = "tiene blackjack" if has_blackjack else "gana con %d" % hers
				_say("Neco-Arc " + how, lost, LOSS_STYLE)
				mood = Dealer.LAUGH if has_blackjack else Dealer.DANCE

	if mood != Dealer.SHRUG and _streak % streak_rounds == 0:
		mood = Dealer.PRINCESS if _streak > 0 else Dealer.HOSPITAL
	_dealer.set_mood(mood)
	_round_id = 0
	_set_state(false, false)


func _say(title: String, detail: String, style: StringName = PLAIN_STYLE) -> void:
	_title.text = title
	_title.theme_type_variation = style
	_detail.text = detail


func _set_state(is_in_play: bool, is_busy: bool) -> void:
	_is_in_play = is_in_play
	_is_busy = is_busy
	_refresh_controls()


## The entry stays as it was paid until the round is over: a balance that changes earlier could
## move it, and give the result away.
func _refresh_controls() -> void:
	var min_entry: int = Host.game["minEntryChips"]
	var can_pay: bool = Host.chips >= min_entry
	if not _is_in_play:
		_entry.set_range(min_entry, Host.game["maxEntryChips"], Host.chips)
	_entry.disabled = _is_in_play or not can_pay
	_play.visible = not _is_in_play
	_play.disabled = not can_pay
	_play.text = "Repartir" if can_pay else "Te faltan fichas"

	_actions.visible = _is_in_play
	var allowed: Array = [] if _is_busy else _get_allowed_actions()
	_hit.disabled = not HIT in allowed
	_stand.disabled = not STAND in allowed
	_double.disabled = not DOUBLE in allowed


## What the server accepts now, without the double the player can't pay.
func _get_allowed_actions() -> Array:
	if not Host.has_open_round():
		return []

	var actions: Array = Host.current_round["view"]["actions"].duplicate()
	if Host.chips < Host.current_round["stakedChips"]:
		actions.erase(DOUBLE)

	return actions


func _read_cards(cards: Array) -> Array[String]:
	var faces: Array[String] = []
	faces.assign(cards)

	return faces


## A tween and not a timer: it goes away with the game.
func _start_pause(seconds: float) -> Tween:
	var pause: Tween = create_tween()
	pause.tween_interval(seconds)

	return pause


func _fit_layout() -> void:
	_controls.vertical = size.x < wide_layout_width
	_hands.vertical = _controls.vertical
