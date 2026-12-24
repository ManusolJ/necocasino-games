extends Control
## The last one standing: everyone at the table picks a tile in secret, some tiles blow up, and the
## last Neco-Arc on the platform takes the pot. The rivals are other players.
##
## The round is open from the entry until the player falls, wins or leaves before the start. Nobody
## tells the game when someone else does something, so while it waits for the others it asks, with
## `wait`. It borrows OneStepGame's scene, and talks to Host itself (docs/how-it-works.md, "Games
## with turns").

## IDLE: no round. BUSY: a request or an animation is going on, and nothing can be pressed.
## LOBBY: waiting for players. TURN: the player picks a tile. PICKED: the others still have to.
enum State { IDLE, BUSY, LOBBY, TURN, PICKED }

## The shared theme's label for each kind of message (core/ui_theme.tres).
const PLAIN_STYLE: StringName = &"TitleLabel"
const WIN_STYLE: StringName = &"WinLabel"
const LOSS_STYLE: StringName = &"LossLabel"
## The moves, as the API names them.
const PICK: String = "pick"
const WAIT: String = "wait"
const LEAVE: String = "leave"
## What the view's `phase` can say, besides "over".
const WAITING: String = "waiting"
const PICKING: String = "picking"
const LEFT: String = "left"
## How many of the ones who fall are named in the message.
const MAX_NAMES: int = 2

## From this width the controls share one row, as on a desktop.
@export var wide_layout_width: float = 640.0
## To read who has fallen before the next turn starts.
@export_range(0.0, 5.0, 0.1) var news_seconds: float = 1.2

var _state: State = State.IDLE
## The round on the platform, or 0 when there is none.
var _round_id: int = 0
## The last turn shown, or -1 before the game starts.
var _turn: int = -1
## What a seat costs at the table the player has chosen.
var _stake: int = 0
## Until the game starts, or until the player stays where she is.
var _seconds_left: float = 0.0
## Whether the time to start is running: not while she is alone.
var _is_starting: bool = false
var _until_wait: float = 0.0
## She wants to go, and the answer to something else is on its way.
var _is_leaving: bool = false

@onready var _title: Label = %Title
@onready var _detail: Label = %Detail
@onready var _controls: BoxContainer = %Controls
@onready var _tables: HBoxContainer = %Tables
@onready var _play: Button = %PlayButton
@onready var _stay: Button = %StayButton
@onready var _leave: Button = %LeaveButton
@onready var _win_sound: AudioStreamPlayer = %WinSound
@onready var _arena: Arena = %Arena


func _ready() -> void:
	hide()
	set_process(false)
	resized.connect(_fit_layout)
	_fit_layout()
	_play.pressed.connect(_on_play_pressed)
	_stay.pressed.connect(_pick)
	_leave.pressed.connect(_on_leave_pressed)
	_arena.tile_picked.connect(_arena.move_player)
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
				_pick()
		State.LOBBY, State.PICKED:
			if _state == State.LOBBY and _is_starting:
				_show_start()
			_until_wait -= delta
			if _until_wait <= 0.0:
				Host.act(WAIT)


func _on_initialized() -> void:
	var rules: Dictionary = Host.game["rules"]
	_arena.set_up(int(rules["columns"]), int(rules["rows"]))
	_arena.is_animated = not Host.reduced_motion
	_set_up_tables(rules["entries"])
	if Host.has_open_round():
		_pick_up_round()
	else:
		_invite()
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


## Stays on the tile she is on now.
func _pick() -> void:
	if not Host.act(PICK, {"tile": _arena.get_player_tile(), "turn": _turn}):
		return

	_say("Ya has elegido", "A ver qué hacen las demás")
	_set_state(State.BUSY)


func _on_round_received(game_round: Dictionary) -> void:
	_round_id = game_round["id"]
	_arena.is_animated = not Host.reduced_motion
	var view: Dictionary = game_round["view"]
	_read_clock(view)
	if view["phase"] == LEFT:
		_show_left(game_round)
	elif view["phase"] == WAITING:
		_arena.welcome(view)
		_wait_for_players(view)
	elif int(view["turn"]) > maxi(_turn, 0):
		await _show_turn(game_round)
	elif _turn < 0:
		_arena.welcome(view)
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
		_arena.show_view(Host.current_round["view"])
		_show_result(Host.current_round)
	else:
		_invite()


## Goes on with the open round as the server has it.
func _pick_up_round() -> void:
	_round_id = Host.current_round["id"]
	_stake = Host.current_round["stakedChips"]
	var view: Dictionary = Host.current_round["view"]
	_read_clock(view)
	_arena.show_view(view)
	if view["phase"] == WAITING:
		_wait_for_players(view)
	elif view["yourPick"] == null:
		_give_turn(view)
	else:
		_turn = int(view["turn"])
		_arena.move_player(int(view["yourPick"]))
		_wait_for_picks(view)


func _invite() -> void:
	_is_leaving = false
	_round_id = 0
	_turn = -1
	_arena.show_alone()
	_say("¿Te subes, nya?", "La última en pie se lleva el bote")
	_set_state(State.IDLE)


func _show_left(game_round: Dictionary) -> void:
	_invite()
	_say("Te has ido", "Recuperas %s" % Chips.describe(game_round["prizeChips"]))


func _wait_for_players(view: Dictionary) -> void:
	_turn = -1
	var count: int = view["players"].size()
	var most: int = Host.game["rules"]["maxPlayers"]
	if _is_starting:
		var pot: String = Chips.describe(int(view["potChips"]))
		_say("", "Sois %d de %d. Bote: %s" % [count, most, pot])
		_show_start()
	else:
		var least: int = Host.game["rules"]["minPlayers"]
		_say("Esperando jugadores…", "Hacen falta %d como mínimo" % least)
	_ask_later()
	_set_state(State.LOBBY)
	if _is_leaving:
		Host.act(LEAVE)


func _wait_for_picks(view: Dictionary) -> void:
	var late: Array[String] = []
	for player: Dictionary in view["players"]:
		if int(player["fellOn"]) == 0 and not player["hasPicked"]:
			late.append(player["name"])
	var count: int = late.size()
	var who: String = "Falta " + late[0] if count == 1 else "Faltan %d por elegir" % count
	_say("Ya has elegido", who)
	_ask_later()
	_set_state(State.PICKED)


func _give_turn(view: Dictionary) -> void:
	_is_leaving = false
	_turn = int(view["turn"])
	var blasts: int = Host.game["rules"]["blasts"][_turn]
	var numbers: Array[int] = [_find_standing(view).size(), blasts, view["tiles"].size()]
	_say("", "Quedáis %d. Explotan %d de %d casillas" % numbers)
	_show_seconds()
	_set_state(State.TURN)


## The tiles blow up, and then the next turn or the end.
func _show_turn(game_round: Dictionary) -> void:
	var view: Dictionary = game_round["view"]
	_turn = int(view["turn"])
	_say("¡Que nadie se mueva!", "En juego: %s" % Chips.describe(int(view["potChips"])))
	_set_state(State.BUSY)
	if Host.reduced_motion:
		_arena.show_view(view)
	else:
		await _arena.play_turn(view)

	if game_round["state"] == "settled":
		_show_result(game_round)
		return
	if not Host.reduced_motion:
		_say("¡Sigues en pie!", _describe_fallen(view))
		await _pause(news_seconds).finished
	_give_turn(view)


func _show_result(game_round: Dictionary) -> void:
	var view: Dictionary = game_round["view"]
	var prize: int = game_round["prizeChips"]
	var winners: Array[int] = []
	winners.assign(view["winners"])
	if prize == 0:
		var lost: String = "Pierdes %s" % Chips.describe(game_round["stakedChips"])
		_say("¡Pum! Has caído", lost, LOSS_STYLE)
	else:
		# Splitting it between all of them gives back a little less than the entry.
		var is_win: bool = prize > int(game_round["stakedChips"])
		_say_win(view, winners.size(), prize, WIN_STYLE if is_win else PLAIN_STYLE)
		if is_win:
			_win_sound.play()

	_arena.celebrate(winners)
	_round_id = 0
	_turn = -1
	_set_state(State.IDLE)


func _say_win(view: Dictionary, winners: int, prize: int, style: StringName) -> void:
	var amount: String = "llevas %s" % Chips.describe(prize)
	if winners == 1:
		_say("¡La última en pie!", "Te " + amount, style)
		return

	var is_standing: bool = int(view["players"][int(view["you"])]["fellOn"]) == 0
	var how: String = "¡Quedáis %d en pie!" if is_standing else "¡Caéis las %d a la vez!"
	_say(how % winners, "Repartís el bote: te " + amount, style)


## Who has fallen this turn: "Caen Roja, Azul y 2 más".
func _describe_fallen(view: Dictionary) -> String:
	var names: Array[String] = []
	for player: Dictionary in view["players"]:
		if int(player["fellOn"]) == int(view["turn"]):
			names.append(player["name"])
	if names.is_empty():
		return "No ha caído nadie"
	if names.size() == 1:
		return "Cae " + names[0]
	if names.size() > MAX_NAMES:
		var others: int = names.size() - MAX_NAMES
		return "Caen %s y %d más" % [", ".join(names.slice(0, MAX_NAMES)), others]

	return "Caen " + " y ".join(names)


func _find_standing(view: Dictionary) -> Array:
	return view["players"].filter(
		func(player: Dictionary) -> bool: return int(player["fellOn"]) == 0
	)


## The server's clock goes on while the tiles blow up.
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
	_title.text = "Elige casilla: %d" % mini(ceili(_seconds_left), most)


func _say(title: String, detail: String, style: StringName = PLAIN_STYLE) -> void:
	_title.text = title
	_title.theme_type_variation = style
	_detail.text = detail


func _set_state(state: State) -> void:
	_state = state
	set_process(state != State.IDLE)
	if state == State.TURN:
		_arena.open_tiles()
	else:
		_arena.close_tiles()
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
	_play.text = "Subir" if can_pay else "Te faltan fichas"
	_leave.visible = _state == State.LOBBY
	_leave.disabled = _is_leaving
	_stay.visible = not is_idle and not _leave.visible
	_stay.disabled = _state != State.TURN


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
