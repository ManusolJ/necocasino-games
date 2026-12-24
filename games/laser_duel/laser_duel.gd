extends TableGame
## The laser duel: two players pick at the same time to charge, shoot or cover, until one falls. A
## shot needs a charge, and with all of them it goes through the cover.

## The picks, as the API names them.
const CHARGE: String = "charge"
const SHOOT: String = "shoot"
const COVER: String = "cover"

@onready var _moves: HBoxContainer = %Moves
@onready var _charge: Button = %ChargeButton
@onready var _shoot: Button = %ShootButton
@onready var _cover: Button = %CoverButton
@onready var _stage: DuelStage = %DuelStage


func _ready() -> void:
	_charge.pressed.connect(_pick.bind("move", CHARGE))
	_shoot.pressed.connect(_pick.bind("move", SHOOT))
	_cover.pressed.connect(_pick.bind("move", COVER))
	super()


func _prepare() -> void:
	_stage.set_up(int(Host.game["rules"]["maxCharges"]))


func _invite() -> void:
	_stage.is_animated = not Host.reduced_motion
	_stage.show_alone()
	_say("¿Un duelo, nya?", "Carga, dispara o cúbrete a la vez")


func _say_alone() -> void:
	_say("Esperando rival…", "Empieza en cuanto llegue alguien")


func _welcome(view: Dictionary) -> void:
	_stage.is_animated = not Host.reduced_motion
	_stage.welcome(view)


func _show_view(view: Dictionary) -> void:
	_stage.is_animated = not Host.reduced_motion
	_stage.show_view(view)


func _play_turn(view: Dictionary) -> void:
	_say("¡Ya!", "En juego: %s" % Chips.describe(int(view["potChips"])))
	_stage.is_animated = true
	await _stage.play_turn(view)


func _tell_news(view: Dictionary) -> void:
	var rival: Dictionary = _get_rival(view)
	var mine: String = _get_player(view)["move"]
	var hers: String = rival["move"]
	var title: String = "¡A cubierto las dos!"
	if _is_shot(mine) and _is_shot(hers):
		title = "¡Chocan los láseres!"
	elif _is_shot(mine):
		title = "¡Ha parado tu láser!"
	elif _is_shot(hers):
		title = "¡Has parado su láser!"
	elif mine == CHARGE:
		title = "¡Cargáis las dos!" if hers == CHARGE else "¡Has cargado!"
	elif hers == CHARGE:
		title = "Te cubres de… nada"
	var did: Dictionary = {CHARGE: "ha cargado", COVER: "se ha cubierto"}
	_say(title, "%s %s" % [rival["name"], did.get(hers, "ha disparado")])


## The most urgent thing to know. The charges are on the stage too.
func _describe_turn(view: Dictionary) -> String:
	var rules: Dictionary = Host.game["rules"]
	var most: int = rules["maxCharges"]
	var charges: int = _get_player(view)["charges"]
	if int(view["turn"]) == 0:
		return "Bote: %s. Tienes %s" % [Chips.describe(int(view["potChips"])), _count(charges)]
	if int(view["turn"]) == int(rules["turns"]) - 1:
		return "Último turno: si nadie cae, tablas"
	if int(_get_rival(view)["charges"]) == most:
		return "¡Cuidado! Su láser atraviesa tu escudo"
	if charges == most:
		return "¡Tu láser atraviesa su escudo!"
	if charges == 0:
		return "Sin cargas no puedes disparar"

	return "Tienes %s" % _count(charges)


## The shot says when it is the big one, and is closed without a charge.
func _set_moves(are_visible: bool, are_open: bool) -> void:
	_moves.visible = are_visible
	_charge.disabled = not are_open
	_cover.disabled = not are_open
	if are_open:
		_stage.open_turn()
		var charges: int = _get_player(Host.current_round["view"])["charges"]
		_shoot.text = "¡Súper!" if charges == int(Host.game["rules"]["maxCharges"]) else "Disparar"
		_shoot.disabled = charges == 0
	else:
		_shoot.disabled = true


func _describe_pick(pick_sent: Variant) -> String:
	match pick_sent:
		CHARGE:
			return "Vas a cargar"
		SHOOT:
			return "Vas a disparar"
		_:
			return "Vas a cubrirte"


## As the server does with whoever doesn't pick.
func _run_out_of_time() -> void:
	_pick("move", COVER)


func _name_result(view: Dictionary, prize: int) -> String:
	if prize == 0:
		return "¡Te ha dado!"

	return "¡Le has dado!" if view["winners"].size() == 1 else "¡Tablas!"


func _celebrate(winners: Array[int]) -> void:
	_stage.celebrate(winners)


func _is_shot(move: String) -> bool:
	return move not in [CHARGE, COVER]


func _count(charges: int) -> String:
	return "1 carga" if charges == 1 else "%d cargas" % charges


func _get_player(view: Dictionary) -> Dictionary:
	return view["players"][int(view["you"])]


func _get_rival(view: Dictionary) -> Dictionary:
	return view["players"][1 - int(view["you"])]
