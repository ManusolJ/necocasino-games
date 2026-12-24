extends Control
## The horse race: bet on a horse, and watch them bounce around a map until one gets to the goal.
## Alone it is against the house, and in a room with friends they bet against each other.
##
## The server has already run the race when it answers, and the round stays open while it is seen:
## then the game asks to finish it, and that is when the chips come. So it can't be a OneStepGame. It
## borrows that game's scene, and this script talks to Host itself (docs/how-it-works.md, "Games with
## turns").
##
## In a room, nobody tells the game when someone else does something: until the race starts it asks,
## with `wait`, as the last one standing does.

enum State {
	## Picking a horse and an entry, to play alone.
	BETTING,
	## Waiting for the server to take the bet, or to open the door of a room.
	PAYING,
	## Making a room or going into one.
	MENU,
	## Writing the code of a room.
	TYPING,
	## In a room, until the race starts.
	LOBBY,
	## From the draw of the starting places until the result is on screen.
	RACING,
	## The race is over and the server couldn't finish the round: the player can ask again.
	UNFINISHED,
	## The race with friends is over, and they can run another.
	AGAIN,
}

## The shared theme's label for each kind of message (core/ui_theme.tres).
const PLAIN_STYLE: StringName = &"TitleLabel"
const WIN_STYLE: StringName = &"WinLabel"
const LOSS_STYLE: StringName = &"LossLabel"
## The moves, as the API names them.
const FINISH: String = "finish"
const WAIT: String = "wait"
const LEAVE: String = "leave"
const BET: String = "bet"
const START: String = "start"
## What the view's `phase` can say of a room, besides "racing" and "over".
const WAITING: String = "waiting"
const LEFT: String = "left"
const MAP_PATH: String = "res://games/horse_race/maps/%s.tscn"

## From this width the controls share one row, as on a desktop.
@export var wide_layout_width: float = 640.0
## Between the track and the arrows that change the map.
@export var arrow_margin: float = 8.0

var _state: State = State.BETTING
## The round on the track, or 0 when there is none.
var _round_id: int = 0
var _map: RaceMap
## What the server says about that map: `id`, `horses` and `payoutMultiplier`.
var _map_rules: Dictionary = {}
## The room as the server last said, or {} when the player is alone.
var _room: Dictionary = {}
var _until_wait: float = 0.0
## What the player wants to do, while the answer to something else is on its way.
var _next_move: Array = []
## Waiting for the answer to a move of the player's own.
var _is_moving: bool = false

@onready var _title: Label = %Title
@onready var _detail: Label = %Detail
@onready var _panel: Control = $Column/Panel
@onready var _controls: BoxContainer = %Controls
@onready var _entry: EntryPicker = %EntryPicker
@onready var _main: Button = %MainButton
@onready var _side: Button = %SideButton
@onready var _back: Button = %BackButton
@onready var _win_sound: AudioStreamPlayer = %WinSound
@onready var _track: Control = %Track
@onready var _arrows: Control = %MapArrows
@onready var _previous_map: Button = %PreviousMap
@onready var _next_map: Button = %NextMap
@onready var _board: RoomBoard = %RoomBoard
@onready var _horses: HorsePicker = %HorsePicker
@onready var _code_pad: CodePad = %CodePad


func _ready() -> void:
	hide()
	set_process(false)
	resized.connect(_fit_layout)
	_fit_layout()
	_track.resized.connect(_fit_map)
	_main.pressed.connect(_on_main_pressed)
	_side.pressed.connect(_on_side_pressed)
	_back.pressed.connect(_on_back_pressed)
	_previous_map.pressed.connect(_change_map.bind(-1))
	_next_map.pressed.connect(_change_map.bind(1))
	_horses.horse_changed.connect(_on_horse_changed)
	_code_pad.code_changed.connect(func(_code: String) -> void: _show_code())
	_code_pad.code_completed.connect(_join)
	Host.initialized.connect(_on_initialized)
	Host.chips_changed.connect(func(_chips: int) -> void: _refresh_controls())
	Host.round_received.connect(_on_round_received)
	Host.request_failed.connect(_on_request_failed)
	Host.start()


## Only in a room, before the race.
func _process(delta: float) -> void:
	_until_wait -= delta
	if _until_wait <= 0.0:
		Host.act(WAIT)


func _on_initialized() -> void:
	show()
	if Host.has_open_round():
		_pick_up_round()
	else:
		_open_map(_choose_map())
		_prepare_bet()


func _on_main_pressed() -> void:
	match _state:
		State.BETTING:
			_pay(_entry.entry, {"map": _map_rules["id"], "horse": _horses.horse})
		State.MENU:
			_pay(_entry.entry, {"map": _map_rules["id"], "room": "new"})
		State.LOBBY:
			if _has_bet():
				_move(START)
			else:
				_move(BET, {"horse": _horses.horse})
		State.AGAIN:
			_join(_room["code"])
		State.UNFINISHED:
			_finish()


func _on_side_pressed() -> void:
	match _state:
		State.BETTING:
			_open_menu()
		State.MENU:
			_code_pad.clear()
			_set_state(State.TYPING)
			_show_code()
		State.LOBBY:
			_move(LEAVE)
		State.AGAIN:
			_prepare_bet()


func _on_back_pressed() -> void:
	if _state == State.TYPING:
		_open_menu()
	else:
		_prepare_bet()


func _on_horse_changed(horse: int) -> void:
	if _state != State.LOBBY:
		_prepare_bet()
	elif _has_bet():
		_move(BET, {"horse": horse})


## Goes on to another map, to bet alone or for a new room.
func _change_map(step: int) -> void:
	var maps: Array = _get_known_maps()
	_open_map(maps[posmod(maps.find(_map_rules) + step, maps.size())])
	if _state == State.BETTING:
		_prepare_bet()
	else:
		_line_up()
	_say(_map.title, _detail.text)


func _open_menu() -> void:
	_say("Carrera con amigos", "Elige cuánto apuesta cada uno")
	_set_state(State.MENU)


func _show_code() -> void:
	if _state == State.TYPING:
		_say(_code_pad.describe(), "Escribe el código de la sala")


func _join(code: String) -> void:
	_pay(0, {"room": code})


## Opens a round. Going into a room costs nothing yet.
func _pay(entry: int, input: Dictionary) -> void:
	if not Host.open_round(entry, input):
		return

	if input.has("room"):
		_say("Entrando en la sala…", "")
	else:
		_line_up()
		_say("¡Apuesta hecha!", _describe_bet())
	_set_state(State.PAYING)


## Makes a move in the room now, or once the game has the news it is asking for.
func _move(action: String, input: Dictionary = {}) -> void:
	_is_moving = true
	_next_move = [] if Host.act(action, input) else [action, input]
	_refresh_controls()


func _on_round_received(game_round: Dictionary) -> void:
	_round_id = game_round["id"]
	var view: Dictionary = game_round["view"]
	if game_round["state"] == "settled":
		if view.get("phase") == LEFT:
			_show_left(game_round)
		else:
			_show_result(game_round)
		Host.revealed()
		return

	Host.revealed()
	if view.get("phase") == WAITING:
		_wait_in_room(view)
		return

	_room = view if view.has("code") else {}
	_set_state(State.RACING)
	var horses: Array[int] = _read_horses(view)
	if Host.reduced_motion:
		_map.line_up(horses)
	else:
		_line_up()
	_name_everyone()
	if not Host.reduced_motion:
		_say("Se sortean los puestos", _describe_bet())
		await _map.change_places(horses)
	_race(view)


## The site has already said why, above the frame. The round may still be open, or the server may have
## finished it on its own and sent it along.
func _on_request_failed(_code: String) -> void:
	_is_moving = false
	_next_move = []
	if Host.has_open_round():
		if _state == State.LOBBY:
			_ask_later()
			_horses.horse = _get_backed_horse()
			_refresh_controls()
			return
		_say("La carrera ha terminado", "Falta saber si has ganado")
		_set_state(State.UNFINISHED)
	elif _round_id != 0 and Host.current_round.get("id") == _round_id:
		if Host.current_round["view"].get("phase") == LEFT:
			_show_left(Host.current_round)
		else:
			_show_result(Host.current_round)
	else:
		_prepare_bet()


## Shows again, from the start, the race of a round the player left half seen, or goes back to the
## room if it hasn't started.
func _pick_up_round() -> void:
	var view: Dictionary = Host.current_round["view"]
	_round_id = Host.current_round["id"]
	_open_map(_find_map(view["map"]))
	if view.get("phase") == WAITING:
		_wait_in_room(view)
		return

	if view.has("code"):
		_room = view
		_horses.horse = _get_backed_horse()
	else:
		_entry.entry = Host.current_round["stakedChips"]
		_horses.horse = int(view["horse"])
	_map.line_up(_read_horses(view))
	_name_everyone()
	_set_state(State.RACING)
	_race(view)


func _race(view: Dictionary) -> void:
	if Host.reduced_motion:
		_map.show_end(view["race"])
	else:
		_say("Preparados…", _describe_bet())
		await _map.run(view["race"])
	_finish()


func _finish() -> void:
	if Host.act(FINISH):
		_set_state(State.RACING)


func _wait_in_room(view: Dictionary) -> void:
	var is_new: bool = _state != State.LOBBY
	_room = view
	_is_moving = false
	if view["map"] != _map_rules["id"]:
		_open_map(_find_map(view["map"]))
	if is_new and _has_bet():
		_horses.horse = _get_backed_horse()
	_board.show_players(view["players"], int(view["you"]))
	_say("Sala %s" % view["code"], _describe_room())
	_ask_later()
	_set_state(State.LOBBY)
	if _next_move:
		_move(_next_move[0], _next_move[1])


func _show_result(game_round: Dictionary) -> void:
	var view: Dictionary = game_round["view"]
	var winner: int = _read_horses(view)[int(view["race"]["winner"])]
	var prize: int = game_round["prizeChips"]
	var title: String = "¡Gana el %s!" % Racer.NAMES[winner]
	if prize > 0:
		var is_shared: bool = view.has("code") and prize < int(view["potChips"])
		var how: String = "Repartís el bote: te llevas %s" if is_shared else "Te llevas %s"
		_say(title, how % Chips.describe(prize), WIN_STYLE)
		_win_sound.play()
	else:
		_say(title, "Pierdes %s" % Chips.describe(game_round["stakedChips"]), LOSS_STYLE)
	_round_id = 0
	_room = view if view.has("code") else {}
	_set_state(State.AGAIN if _room else State.BETTING)


## The player has gone, or the race has started without them.
func _show_left(game_round: Dictionary) -> void:
	var prize: int = game_round["prizeChips"]
	_prepare_bet()
	_say(
		"Estás fuera de la sala",
		"Recuperas %s" % Chips.describe(prize) if prize > 0 else "No has gastado nada"
	)


func _choose_map() -> Dictionary:
	return _get_known_maps().pick_random()


## The maps this build has: the server can already have a newer one.
func _get_known_maps() -> Array:
	return Host.game["rules"]["maps"].filter(
		func(rules: Dictionary) -> bool: return ResourceLoader.exists(MAP_PATH % rules["id"])
	)


func _find_map(id: String) -> Dictionary:
	var maps: Array = Host.game["rules"]["maps"]

	return maps[maps.find_custom(func(rules: Dictionary) -> bool: return rules["id"] == id)]


func _open_map(rules: Dictionary) -> void:
	if _map:
		_map.free()
	_map_rules = rules
	_map = (load(MAP_PATH % rules["id"]) as PackedScene).instantiate()
	_track.add_child(_map)
	_map.started.connect(func() -> void: _say("¡A correr!", _describe_bet()))
	_map.passed_by.connect(
		func(horse: int) -> void:
			_say("¡Llega el %s!" % Racer.NAMES[horse], "Pero nadie iba con él: ¡sigue la carrera!")
	)
	_fit_map()
	_horses.offer(int(rules["horses"]))


## Alone again. A new bet makes the last race old: the horses go back to the start.
func _prepare_bet() -> void:
	_round_id = 0
	_room = {}
	_is_moving = false
	_next_move = []
	_line_up()
	var pays: String = Chips.describe_multiplier(roundi(_map_rules["payoutMultiplier"] * 100.0))
	_say("Elige tu caballo", "Si gana el %s, %s" % [Racer.NAMES[_horses.horse], pays])
	_set_state(State.BETTING)


## Until the places are drawn, they stand in the order of their numbers.
func _line_up() -> void:
	var horses: Array[int] = []
	horses.assign(range(int(_map_rules["horses"])))
	_map.line_up(horses)
	_map.mark(_horses.horse)


## Points at the player's horse, and writes over each one who else has bet on her.
func _name_everyone() -> void:
	_map.mark(_horses.horse)
	var names: Array[String] = []
	names.resize(int(_map_rules["horses"]))
	for player: Dictionary in _room.get("players", []):
		var horse: int = int(player["horse"])
		var nickname: String = player["name"]
		if _room["players"].find(player) == int(_room["you"]):
			nickname = "Tú"
		names[horse] = "%s, %s" % [names[horse], nickname] if names[horse] else nickname
	_map.name_backers(names)


## Which horse has each starting place.
func _read_horses(view: Dictionary) -> Array[int]:
	var horses: Array[int] = []
	for horse: float in view["horses"]:
		horses.append(int(horse))

	return horses


func _has_bet() -> bool:
	return _room["players"][int(_room["you"])]["horse"] != null


## The player's horse in the room, or the one picked if they haven't bet.
func _get_backed_horse() -> int:
	return int(_room["players"][int(_room["you"])]["horse"]) if _has_bet() else _horses.horse


func _count_backed_horses() -> int:
	var backed: Dictionary[int, bool] = {}
	for player: Dictionary in _room["players"]:
		if player["horse"] != null:
			backed[int(player["horse"])] = true

	return backed.size()


func _describe_bet() -> String:
	return "Vas con el %s" % Racer.NAMES[_horses.horse]


func _describe_room() -> String:
	var players: Array = _room["players"]
	var late: int = players.reduce(
		func(count: int, player: Dictionary) -> int: return count + int(player["horse"] == null), 0
	)
	if players.size() == 1:
		return "Pasa el código a tus amigos"
	if late > 0:
		return "Falta 1 por apostar" if late == 1 else "Faltan %d por apostar" % late
	if _count_backed_horses() < 2:
		return "Alguien tiene que ir con otro caballo"

	return "Bote: %s" % Chips.describe(int(_room["potChips"]))


func _say(title: String, detail: String, style: StringName = PLAIN_STYLE) -> void:
	_title.text = title
	_title.theme_type_variation = style
	_detail.text = detail


func _ask_later() -> void:
	_until_wait = Host.game["rules"]["room"]["waitSeconds"]


func _set_state(state: State) -> void:
	_state = state
	set_process(state == State.LOBBY)
	_refresh_controls()


## The controls make room for the track during the race. The entry stays as it was paid until the
## round is over: a balance that changes earlier could move it, and give the result away.
func _refresh_controls() -> void:
	var is_alone: bool = _state in [State.BETTING, State.UNFINISHED]
	_panel.visible = _state != State.RACING
	_board.visible = _state == State.LOBBY
	_track.visible = _state != State.LOBBY
	_arrows.visible = _state in [State.BETTING, State.MENU] and _get_known_maps().size() > 1
	_fit_map()
	_code_pad.visible = _state == State.TYPING
	_horses.visible = is_alone or _state in [State.LOBBY, State.PAYING]
	_horses.disabled = _state not in [State.BETTING, State.LOBBY] or _is_moving
	_entry.visible = is_alone or _state in [State.MENU, State.PAYING]
	_back.visible = _state in [State.MENU, State.TYPING]
	_refresh_entry()
	_refresh_main()
	_refresh_side()


func _refresh_entry() -> void:
	var is_open: bool = _state in [State.BETTING, State.MENU]
	if is_open:
		var most: int = Host.game["maxEntryChips"]
		if _state == State.MENU:
			most = mini(most, int(Host.game["rules"]["room"]["maxEntryChips"]))
		_entry.set_range(Host.game["minEntryChips"], most, Host.chips)
	_entry.disabled = not is_open or not _can_pay(Host.game["minEntryChips"])


func _refresh_main() -> void:
	var can_pay: bool = _can_pay(Host.game["minEntryChips"])
	_main.visible = _state != State.TYPING
	_main.disabled = false
	match _state:
		State.BETTING, State.PAYING:
			_main.disabled = _state == State.PAYING or not can_pay
			_main.text = "Apostar" if can_pay or _state == State.PAYING else "Te faltan fichas"
		State.MENU:
			_main.disabled = not can_pay
			_main.text = "Crear sala" if can_pay else "Te faltan fichas"
		State.AGAIN:
			_main.text = "Otra carrera"
		State.UNFINISHED:
			_main.text = "Ver el resultado"
		State.LOBBY:
			_refresh_lobby_button()


func _refresh_lobby_button() -> void:
	var entry: int = int(_room["entryChips"])
	if not _has_bet():
		_main.disabled = _is_moving or not _can_pay(entry)
		_main.text = "Apostar %s" % Chips.format(entry) if _can_pay(entry) else "Te faltan fichas"
	elif int(_room["you"]) == 0:
		_main.disabled = _is_moving or _count_backed_horses() < 2
		_main.text = "¡Que empiece!"
	else:
		_main.disabled = true
		_main.text = "Empieza %s" % _room["players"][0]["name"]


func _refresh_side() -> void:
	_side.visible = _state in [State.BETTING, State.PAYING, State.MENU, State.LOBBY, State.AGAIN]
	_side.disabled = _state == State.PAYING or (_state == State.LOBBY and _is_moving)
	match _state:
		State.BETTING:
			_side.text = "Con amigos"
		State.MENU:
			_side.text = "Tengo un código"
		State.LOBBY, State.AGAIN:
			_side.text = "Salir"


func _can_pay(chips: int) -> bool:
	return Host.chips >= chips


## The arrows are next to the track, which leaves them room while they are there.
func _fit_map() -> void:
	if not _map:
		return

	var room: Rect2 = Rect2(Vector2.ZERO, _track.size)
	if _arrows.visible:
		var aside: float = _next_map.size.x + arrow_margin
		room = room.grow_individual(-aside, 0.0, -aside, 0.0)
	_map.fit(room)

	var side: float = _map.scale.x * RaceMap.SIZE
	var middle: float = (_track.size.y - _next_map.size.y) / 2.0
	var left: float = _map.position.x - arrow_margin - _previous_map.size.x
	_previous_map.position = Vector2(left, middle)
	_next_map.position = Vector2(_map.position.x + side + arrow_margin, middle)


func _fit_layout() -> void:
	_controls.vertical = size.x < wide_layout_width
