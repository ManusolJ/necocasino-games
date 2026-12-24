extends TableGame
## The last one standing: everyone at the table picks a tile in secret, some tiles blow up, and the
## last Neco-Arc on the platform takes the pot. The rivals are other players.

## How many of the ones who fall are named in the message.
const MAX_NAMES: int = 2

@onready var _stay: Button = %StayButton
@onready var _arena: Arena = %Arena


func _ready() -> void:
	_stay.pressed.connect(_run_out_of_time)
	_arena.tile_picked.connect(_arena.move_player)
	super()


func _prepare() -> void:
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
	_arena.is_animated = not Host.reduced_motion
	_arena.show_alone()
	_say("¿Te subes, nya?", "La última en pie se lleva el bote")


func _welcome(view: Dictionary) -> void:
	_arena.is_animated = not Host.reduced_motion
	_arena.welcome(view)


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


func _show_view(view: Dictionary) -> void:
	_arena.is_animated = not Host.reduced_motion
	_arena.show_view(view)


func _play_turn(view: Dictionary) -> void:
	_say("¡Que nadie se mueva!", "En juego: %s" % Chips.describe(int(view["potChips"])))
	_arena.is_animated = true
	await _arena.play_turn(view)


## Who has fallen this turn: "Caen Roja, Azul y 2 más".
func _tell_news(view: Dictionary) -> void:
	var names: Array[String] = []
	for player: Dictionary in view["players"]:
		if int(player["fellOn"]) == int(view["turn"]):
			names.append(player["name"])

	var who: String = "Caen " + " y ".join(names)
	if names.is_empty():
		who = "No ha caído nadie"
	elif names.size() == 1:
		who = "Cae " + names[0]
	elif names.size() > MAX_NAMES:
		var others: int = names.size() - MAX_NAMES
		who = "Caen %s y %d más" % [", ".join(names.slice(0, MAX_NAMES)), others]
	_say("¡Sigues en pie!", who)


func _describe_turn(view: Dictionary) -> String:
	var standing: Array = view["players"].filter(
		func(player: Dictionary) -> bool: return int(player["fellOn"]) == 0
	)
	var blasts: int = Host.game["rules"]["blasts"][int(view["turn"])]
	var numbers: Array[int] = [standing.size(), blasts, view["tiles"].size()]

	return "Quedáis %d. Explotan %d de %d casillas" % numbers


func _set_moves(are_visible: bool, are_open: bool) -> void:
	_stay.visible = are_visible
	_stay.disabled = not are_open
	if are_open:
		_arena.open_tiles()
	else:
		_arena.close_tiles()


func _show_pick(pick_sent: Variant) -> void:
	_arena.move_player(int(pick_sent))


## Stays on the tile she is on now.
func _run_out_of_time() -> void:
	_pick("tile", _arena.get_player_tile())


func _name_result(view: Dictionary, prize: int) -> String:
	var winners: int = view["winners"].size()
	if prize == 0:
		return "¡Pum! Has caído"
	if winners == 1:
		return "¡La última en pie!"

	var is_standing: bool = int(view["players"][int(view["you"])]["fellOn"]) == 0
	return ("¡Quedáis %d en pie!" if is_standing else "¡Caéis las %d a la vez!") % winners


func _celebrate(winners: Array[int]) -> void:
	_arena.celebrate(winners)
