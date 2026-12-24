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


func _invite() -> void:
	_arena.is_animated = not Host.reduced_motion
	_arena.show_alone()
	_say("¿Te subes, nya?", "La última en pie se lleva el bote")


func _welcome(view: Dictionary) -> void:
	_arena.is_animated = not Host.reduced_motion
	_arena.welcome(view)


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
