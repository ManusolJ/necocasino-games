@abstract class_name TableGame
extends Control
## The flow of every game between players at a table: pay a seat, wait for the others, and then,
## turn after turn, everyone picks in secret and the server says what happened.
##
## The round is open from the entry until the player is out, wins or leaves before the start. Nobody
## tells the game when someone else does something, so while it waits for the others it asks, with
## `wait`. A game's scene inherits `shared/table_game.tscn` and adds its stage and its moves. Its
## script extends this one and fills in the abstract functions. What its `rules` and its view need
## to have is in docs/protocol.md, "Games between players".

## IDLE: no round. BUSY: a request or an animation is going on, and nothing can be pressed.
## LOBBY: waiting for players. TURN: the player picks. PICKED: the others still have to.
enum State { IDLE, BUSY, LOBBY, TURN, PICKED }

## The shared theme's label for each kind of message (core/ui_theme.tres).
const PLAIN_STYLE: StringName = &"TitleLabel"
const WIN_STYLE: StringName = &"WinLabel"
const LOSS_STYLE: StringName = &"LossLabel"
## The moves, as the API names them.
const PICK: String = "pick"
const WAIT: String = "wait"
const LEAVE: String = "leave"
## What the view's `phase` can say, besides "picking" and "over".
const WAITING: String = "waiting"
const LEFT: String = "left"

## What the play button says.
@export var play_text: String = "Jugar"
## Before the seconds left to pick.
@export var turn_text: String = "Elige"
## From this width the controls share one row, as on a desktop.
@export var wide_layout_width: float = 640.0
## To read what has happened before the next turn starts.
@export_range(0.0, 5.0, 0.1) var news_seconds: float = 1.2

var _state: State = State.IDLE
## The round on the stage, or 0 when there is none.
var _round_id: int = 0
## The last turn shown, or -1 before the game starts.
var _turn: int = -1
## What a seat costs at the table the player has chosen.
var _stake: int = 0
## Until the game starts, or until the player runs out of time to pick.
var _seconds_left: float = 0.0
## Whether the time to start is running: not while there aren't enough players.
var _is_starting: bool = false
var _until_wait: float = 0.0
## She wants to go, and the answer to something else is on its way.
var _is_leaving: bool = false

@onready var _title: Label = %Title
@onready var _detail: Label = %Detail
@onready var _controls: BoxContainer = %Controls
@onready var _tables: HBoxContainer = %Tables
@onready var _play: Button = %PlayButton
@onready var _leave: Button = %LeaveButton
@onready var _win_sound: AudioStreamPlayer = %WinSound


func _ready() -> void:
	hide()
	set_process(false)
	resized.connect(_fit_layout)
	_fit_layout()
	_play.pressed.connect(_on_play_pressed)
	_leave.pressed.connect(_on_leave_pressed)
	Host.initialized.connect(_on_initialized)
	Host.chips_changed.connect(func(_chips: int) -> void: _refresh_controls())
	Host.round_received.connect(_on_round_received)
	Host.request_failed.connect(_on_request_failed)
	Host.start()


func _process(delta: float) -> void:
	_seconds_left = maxf(_seconds_left - delta, 0.0)
	match _state:
		State.TURN:
			_show_seconds()
			if _seconds_left == 0.0:
				_run_out_of_time()
		State.LOBBY, State.PICKED:
			if _state == State.LOBBY and _is_starting:
				_show_start()
			_until_wait -= delta
			if _until_wait <= 0.0:
				Host.act(WAIT)


## Sets the stage for a new game, once `Host.game` is known.
@abstract func _prepare() -> void

## The stage and the message while there is no round.
@abstract func _invite() -> void

## The ones who have come since the last view take their place on the stage.
@abstract func _welcome(view: Dictionary) -> void

## The stage as `view` says, at once.
@abstract func _show_view(view: Dictionary) -> void

## Acts out the turn that has just been played, returning once it is over.
@abstract func _play_turn(view: Dictionary) -> void

## Says what has happened in the turn, when the game goes on.
@abstract func _tell_news(view: Dictionary) -> void

## What the player has to know to pick, under the seconds she has left.
@abstract func _describe_turn(view: Dictionary) -> String

## Shows and frees the game's own controls.
@abstract func _set_moves(are_visible: bool, are_open: bool) -> void

## Sends something with `_pick()`: whatever the server does with those who don't pick.
@abstract func _run_out_of_time() -> void

## The big message at the end.
@abstract func _name_result(view: Dictionary, prize: int) -> String

## The winners celebrate.
@abstract func _celebrate(winners: Array[int]) -> void


## Puts back a pick the server already has, after loading the page again.
func _show_pick(_pick_sent: Variant) -> void:
	pass


## The big message once the player has picked.
func _describe_pick(_pick_sent: Variant) -> String:
	return "Ya has elegido"


## Nobody else has come, or not enough.
func _say_alone() -> void:
	var least: int = Host.game["rules"]["minPlayers"]
	_say("Esperando jugadores…", "Hacen falta %d como mínimo" % least)


func _say(title: String, detail: String, style: StringName = PLAIN_STYLE) -> void:
	_title.text = title
	_title.theme_type_variation = style
	_detail.text = detail


## Sends the player's pick for this turn, in the action's `key`.
func _pick(key: String, value: Variant) -> void:
	if not Host.act(PICK, {key: value, "turn": _turn}):
		return

	_say(_describe_pick(value), "A ver qué pasa…")
	_set_state(State.BUSY)


func _on_initialized() -> void:
	_prepare()
	_set_up_tables(Host.game["rules"]["entries"])
	if Host.has_open_round():
		_pick_up_round()
	else:
		_go_idle()
	show()


func _on_play_pressed() -> void:
	if not Host.open_round(_stake):
		return

	_say("Buscando mesa…", "Juegas %s" % Chips.describe(_stake))
	_set_state(State.BUSY)


## If the game is asking for news right now, it leaves with the answer.
func _on_leave_pressed() -> void:
	_is_leaving = true
	Host.act(LEAVE)
	_refresh_controls()


func _on_round_received(game_round: Dictionary) -> void:
	_round_id = game_round["id"]
	var view: Dictionary = game_round["view"]
	_read_clock(view)
	if view["phase"] == LEFT:
		_show_left(game_round)
	elif view["phase"] == WAITING:
		_welcome(view)
		_wait_for_players(view)
	elif int(view["turn"]) > maxi(_turn, 0):
		await _show_turn(game_round)
	elif _turn < 0:
		_welcome(view)
		_give_turn(view)
	else:
		_wait_for_picks(view)
	Host.revealed()


## The site has already said why, above the frame. The round usually goes on where it was, and
## sometimes the server sent it along, already over.
func _on_request_failed(_code: String) -> void:
	_is_leaving = false
	if Host.has_open_round():
		if _state in [State.LOBBY, State.PICKED]:
			_ask_later()
			_refresh_controls()
		else:
			_pick_up_round()
	elif _round_id != 0 and Host.current_round.get("id") == _round_id:
		if Host.current_round["view"]["phase"] == LEFT:
			_show_left(Host.current_round)
			return
		_show_view(Host.current_round["view"])
		_show_result(Host.current_round)
	else:
		_go_idle()


## Goes on with the open round as the server has it.
func _pick_up_round() -> void:
	_round_id = Host.current_round["id"]
	_stake = Host.current_round["stakedChips"]
	var view: Dictionary = Host.current_round["view"]
	_read_clock(view)
	_show_view(view)
	if view["phase"] == WAITING:
		_wait_for_players(view)
	elif view["yourPick"] == null:
		_give_turn(view)
	else:
		_turn = int(view["turn"])
		_show_pick(view["yourPick"])
		_wait_for_picks(view)


func _go_idle() -> void:
	_is_leaving = false
	_round_id = 0
	_turn = -1
	_invite()
	_set_state(State.IDLE)


## The player has gone, or the server has given up her seat because the game had stopped asking.
func _show_left(game_round: Dictionary) -> void:
	_go_idle()
	_say("Te has ido", "Recuperas %s" % Chips.describe(game_round["prizeChips"]))


func _wait_for_players(view: Dictionary) -> void:
	_turn = -1
	if _is_starting:
		var pot: String = Chips.describe(int(view["potChips"]))
		var most: int = Host.game["rules"]["maxPlayers"]
		_say("", "Sois %d de %d. Bote: %s" % [view["players"].size(), most, pot])
		_show_start()
	else:
		_say_alone()
	_ask_later()
	_set_state(State.LOBBY)
	if _is_leaving:
		Host.act(LEAVE)


func _wait_for_picks(view: Dictionary) -> void:
	var late: Array[String] = []
	for player: Dictionary in view["players"]:
		# Whoever is out of the game doesn't pick any more.
		if int(player.get("fellOn", 0)) == 0 and not player["hasPicked"]:
			late.append(player["name"])
	var count: int = late.size()
	var who: String = "Falta " + late[0] if count == 1 else "Faltan %d por elegir" % count
	_say(_describe_pick(view["yourPick"]), who)
	_ask_later()
	_set_state(State.PICKED)


func _give_turn(view: Dictionary) -> void:
	_is_leaving = false
	_turn = int(view["turn"])
	_say("", _describe_turn(view))
	_show_seconds()
	_set_state(State.TURN)


## What happened in the turn, and then the next one or the end.
func _show_turn(game_round: Dictionary) -> void:
	var view: Dictionary = game_round["view"]
	_turn = int(view["turn"])
	_set_state(State.BUSY)
	if Host.reduced_motion:
		_show_view(view)
	else:
		await _play_turn(view)

	if game_round["state"] == "settled":
		_show_result(game_round)
		return
	_tell_news(view)
	await _pause(news_seconds).finished
	_give_turn(view)


func _show_result(game_round: Dictionary) -> void:
	var view: Dictionary = game_round["view"]
	var prize: int = game_round["prizeChips"]
	var staked: int = game_round["stakedChips"]
	var winners: Array[int] = []
	winners.assign(view["winners"])
	var title: String = _name_result(view, prize)
	if prize == 0:
		_say(title, "Pierdes %s" % Chips.describe(staked), LOSS_STYLE)
	else:
		# Splitting it between all of them gives back a little less than the entry.
		var is_win: bool = prize > staked
		var is_split: bool = winners.size() > 1
		var how: String = "Repartís el bote: te llevas %s" if is_split else "Te llevas %s"
		_say(title, how % Chips.describe(prize), WIN_STYLE if is_win else PLAIN_STYLE)
		if is_win:
			_win_sound.play()

	_celebrate(winners)
	_round_id = 0
	_turn = -1
	_set_state(State.IDLE)


## The server's clock goes on while a turn is shown.
func _read_clock(view: Dictionary) -> void:
	_is_starting = view["secondsLeft"] != null
	_seconds_left = view["secondsLeft"] if _is_starting else 0.0


func _ask_later() -> void:
	_until_wait = Host.game["rules"]["waitSeconds"]


func _show_start() -> void:
	_title.text = "Empieza en %d" % ceili(_seconds_left)


## The server gives more time than it says, for the animations.
func _show_seconds() -> void:
	var most: int = Host.game["rules"]["pickSeconds"]
	_title.text = "%s: %d" % [turn_text, mini(ceili(_seconds_left), most)]


func _set_state(state: State) -> void:
	_state = state
	set_process(state != State.IDLE)
	_refresh_controls()


## One button for each entry, where the other games have their picker.
func _set_up_tables(entries: Array) -> void:
	for button: Node in _tables.get_children():
		button.free()
	var group: ButtonGroup = ButtonGroup.new()
	for amount: float in entries:
		var entry: int = int(amount)
		var button: Button = Button.new()
		button.text = Chips.format(entry)
		button.toggle_mode = true
		button.button_group = group
		button.theme_type_variation = &"ChoiceButton"
		button.custom_minimum_size.y = 48.0
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.set_meta(&"entry", entry)
		button.pressed.connect(func() -> void: _stake = entry)
		_tables.add_child(button)


## The table stays as it was paid until the round is over: a balance that changes earlier could
## move it, and give the result away.
func _refresh_controls() -> void:
	var is_idle: bool = _state == State.IDLE
	var can_pay: bool = _refresh_tables(is_idle)
	_play.visible = is_idle
	_play.disabled = not can_pay
	_play.text = play_text if can_pay else "Te faltan fichas"
	_leave.visible = _state == State.LOBBY
	_leave.disabled = _is_leaving
	_set_moves(not is_idle and not _leave.visible, _state == State.TURN)


## Changes to a cheaper table when the player can't pay for hers any more. Returns whether there is
## one she can pay.
func _refresh_tables(is_idle: bool) -> bool:
	var best: Button = null
	for button: Button in _tables.get_children():
		var can_pay: bool = int(button.get_meta(&"entry")) <= Host.chips
		button.disabled = not is_idle or not can_pay
		if is_idle and can_pay and (best == null or int(button.get_meta(&"entry")) <= _stake):
			best = button
	if best:
		_stake = best.get_meta(&"entry")
	for button: Button in _tables.get_children():
		button.set_pressed_no_signal(int(button.get_meta(&"entry")) == _stake)

	return best != null


## A tween and not a timer: it goes away with the game.
func _pause(seconds: float) -> Tween:
	var pause: Tween = create_tween()
	pause.tween_interval(seconds)

	return pause


func _fit_layout() -> void:
	_controls.vertical = size.x < wide_layout_width
