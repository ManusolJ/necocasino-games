extends Control
## The horse race: bet on a horse, and watch them bounce around a map until one gets to the goal.
##
## The server has already run the race when it answers, and the round stays open while it is seen:
## then the game asks to finish it, and that is when the chips come. So it can't be a OneStepGame. It
## borrows that game's scene, and this script talks to Host itself (docs/how-it-works.md, "Games with
## turns").

enum State {
	## Picking a horse and an entry.
	BETTING,
	## Waiting for the server to take the bet.
	PAYING,
	## From the draw of the starting places until the result is on screen.
	RACING,
	## The race is over and the server couldn't finish the round: the player can ask again.
	UNFINISHED,
}

## The shared theme's label for each kind of message (core/ui_theme.tres).
const PLAIN_STYLE: StringName = &"TitleLabel"
const WIN_STYLE: StringName = &"WinLabel"
const LOSS_STYLE: StringName = &"LossLabel"
## The only move, as the API names it.
const FINISH: String = "finish"
const MAP_PATH: String = "res://games/horse_race/maps/%s.tscn"

## From this width the controls share one row, as on a desktop.
@export var wide_layout_width: float = 640.0

var _state: State = State.BETTING
## The round on the track, or 0 when there is none.
var _round_id: int = 0
var _map: RaceMap
## What the server says about that map: `id`, `horses` and `payoutMultiplier`.
var _map_rules: Dictionary = {}

@onready var _title: Label = %Title
@onready var _detail: Label = %Detail
@onready var _panel: Control = $Column/Panel
@onready var _controls: BoxContainer = %Controls
@onready var _entry: EntryPicker = %EntryPicker
@onready var _play: Button = %PlayButton
@onready var _win_sound: AudioStreamPlayer = %WinSound
@onready var _track: Control = %Track
@onready var _horses: HorsePicker = %HorsePicker


func _ready() -> void:
	hide()
	resized.connect(_fit_layout)
	_fit_layout()
	_track.resized.connect(_fit_map)
	_play.pressed.connect(_on_play_pressed)
	_horses.horse_changed.connect(func(_horse: int) -> void: _prepare_bet())
	Host.initialized.connect(_on_initialized)
	Host.chips_changed.connect(func(_chips: int) -> void: _refresh_controls())
	Host.round_received.connect(_on_round_received)
	Host.request_failed.connect(_on_request_failed)
	Host.start()


func _on_initialized() -> void:
	show()
	if Host.has_open_round():
		_pick_up_round()
	else:
		_open_map(_choose_map())
		_prepare_bet()


func _on_play_pressed() -> void:
	if _state == State.UNFINISHED:
		_finish()
		return

	if not Host.open_round(_entry.entry, {"map": _map_rules["id"], "horse": _horses.horse}):
		return

	_line_up()
	_say("¡Apuesta hecha!", _describe_bet())
	_set_state(State.PAYING)


func _on_round_received(game_round: Dictionary) -> void:
	_round_id = game_round["id"]
	if game_round["state"] == "settled":
		_show_result(game_round)
		Host.revealed()
		return

	Host.revealed()
	_set_state(State.RACING)
	var horses: Array[int] = _read_horses(game_round["view"])
	if Host.reduced_motion:
		_map.line_up(horses)
		_map.mark(_horses.horse)
	else:
		_say("Se sortean los puestos", _describe_bet())
		await _map.change_places(horses)
	_race(game_round["view"])


## The site has already said why, above the frame. If the race was over, its round may still be open,
## or the server may have finished it on its own and sent it along.
func _on_request_failed(_code: String) -> void:
	if Host.has_open_round():
		_say("La carrera ha terminado", "Falta saber si has ganado")
		_set_state(State.UNFINISHED)
	elif _round_id != 0 and Host.current_round.get("id") == _round_id:
		_show_result(Host.current_round)
	else:
		_prepare_bet()


## Shows again, from the start, the race of a round the player left half seen.
func _pick_up_round() -> void:
	var view: Dictionary = Host.current_round["view"]
	_round_id = Host.current_round["id"]
	_entry.entry = Host.current_round["stakedChips"]
	for rules: Dictionary in Host.game["rules"]["maps"]:
		if rules["id"] == view["map"]:
			_open_map(rules)
	_horses.horse = int(view["horse"])
	_map.line_up(_read_horses(view))
	_map.mark(_horses.horse)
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


func _show_result(game_round: Dictionary) -> void:
	var view: Dictionary = game_round["view"]
	var winner: int = _read_horses(view)[int(view["race"]["winner"])]
	var prize: int = game_round["prizeChips"]
	var title: String = "¡Gana el %s!" % Racer.NAMES[winner]
	if prize > 0:
		_say(title, "Te llevas %s" % Chips.describe(prize), WIN_STYLE)
		_win_sound.play()
	else:
		_say(title, "Pierdes %s" % Chips.describe(game_round["stakedChips"]), LOSS_STYLE)
	_round_id = 0
	_set_state(State.BETTING)


## The maps this build has: the server can already have a newer one.
func _choose_map() -> Dictionary:
	var known: Array = Host.game["rules"]["maps"].filter(
		func(rules: Dictionary) -> bool: return ResourceLoader.exists(MAP_PATH % rules["id"])
	)

	return known.pick_random()


func _open_map(rules: Dictionary) -> void:
	if _map:
		_map.free()
	_map_rules = rules
	_map = (load(MAP_PATH % rules["id"]) as PackedScene).instantiate()
	_track.add_child(_map)
	_map.started.connect(func() -> void: _say("¡A correr!", _describe_bet()))
	_fit_map()
	_horses.offer(int(rules["horses"]))


## A new bet makes the last race old: the horses go back to the start.
func _prepare_bet() -> void:
	_round_id = 0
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


## Which horse has each starting place.
func _read_horses(view: Dictionary) -> Array[int]:
	var horses: Array[int] = []
	for horse: float in view["horses"]:
		horses.append(int(horse))

	return horses


func _describe_bet() -> String:
	return "Vas con el %s" % Racer.NAMES[_horses.horse]


func _say(title: String, detail: String, style: StringName = PLAIN_STYLE) -> void:
	_title.text = title
	_title.theme_type_variation = style
	_detail.text = detail


func _set_state(state: State) -> void:
	_state = state
	_refresh_controls()


## The controls make room for the track during the race. The entry stays as it was paid until the
## round is over: a balance that changes earlier could move it, and give the result away.
func _refresh_controls() -> void:
	var min_entry: int = Host.game["minEntryChips"]
	var can_pay: bool = Host.chips >= min_entry
	var is_betting: bool = _state == State.BETTING
	if is_betting:
		_entry.set_range(min_entry, Host.game["maxEntryChips"], Host.chips)
	_entry.disabled = not is_betting or not can_pay
	_horses.disabled = not is_betting
	_panel.visible = _state != State.RACING

	if _state == State.UNFINISHED:
		_play.disabled = false
		_play.text = "Ver el resultado"
	else:
		_play.disabled = not is_betting or not can_pay
		_play.text = "Apostar" if can_pay or not is_betting else "Te faltan fichas"


func _fit_map() -> void:
	if _map:
		_map.fit(Rect2(Vector2.ZERO, _track.size))


func _fit_layout() -> void:
	_controls.vertical = size.x < wide_layout_width
