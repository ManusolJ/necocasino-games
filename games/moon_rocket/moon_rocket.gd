extends Control
## The rocket to the moon: the prize grows while it flies, and the player jumps whenever she wants.
## If it blows up with her inside, she loses the entry.
##
## Only the server knows where it blows up. The game flies on its own, and asks all the time whether
## the rocket is still there. When the player jumps, it sends the height she saw, so a slow
## connection doesn't cost her anything. It borrows OneStepGame's scene, and talks to Host itself
## (docs/how-it-works.md, "Games with turns").

## IDLE: no round. LAUNCHING: paid, and waiting for the round. FLYING: she can jump. JUMPING: she
## has, and the server has to say if it was in time. ENDING: it is being shown.
enum State { IDLE, LAUNCHING, FLYING, JUMPING, ENDING }

## The shared theme's label for each kind of message (core/ui_theme.tres).
const PLAIN_STYLE: StringName = &"TitleLabel"
const WIN_STYLE: StringName = &"WinLabel"
const LOSS_STYLE: StringName = &"LossLabel"
## The moves, as the API names them.
const WAIT: String = "wait"
const JUMP: String = "jump"
## Heights are the multiplier in hundredths. This is the ground's.
const GROUND: float = 100.0

## From this width the controls share one row, as on a desktop.
@export var wide_layout_width: float = 640.0
## The jump button is where the play button was: a second tap by mistake must not jump.
@export_range(0.0, 2.0, 0.1) var min_flight_seconds: float = 0.5
## Without news for this long, the rocket stops climbing until there are.
@export_range(0.5, 10.0, 0.1) var max_silence_seconds: float = 1.6
## Between two tries, when a jump doesn't get to the server.
@export_range(0.1, 5.0, 0.1) var retry_seconds: float = 1.0

var _state: State = State.IDLE
## The round being played, or 0 when there is none.
var _round_id: int = 0
## How long the rocket has been climbing.
var _flown: float = 0.0
## Since the player can see it fly: not the same after loading the page again.
var _watched: float = 0.0
var _silence: float = 0.0
var _until_request: float = 0.0
var _jump_height: int = 0

@onready var _title: Label = %Title
@onready var _detail: Label = %Detail
@onready var _controls: BoxContainer = %Controls
@onready var _entry: EntryPicker = %EntryPicker
@onready var _play: Button = %PlayButton
@onready var _jump: Button = %JumpButton
@onready var _win_sound: AudioStreamPlayer = %WinSound
@onready var _stage: RocketStage = %RocketStage


func _ready() -> void:
	hide()
	set_process(false)
	resized.connect(_fit_layout)
	_fit_layout()
	_play.pressed.connect(_on_play_pressed)
	_jump.pressed.connect(_leap)
	_stage.tapped.connect(_leap)
	Host.initialized.connect(_on_initialized)
	Host.chips_changed.connect(func(_chips: int) -> void: _refresh_controls())
	Host.round_received.connect(_on_round_received)
	Host.request_failed.connect(_on_request_failed)
	Host.start()


func _process(delta: float) -> void:
	_until_request -= delta
	if _state == State.FLYING:
		_climb(delta)
	if _until_request > 0.0 or Host.is_busy():
		return
	if _state == State.FLYING:
		Host.act(WAIT, {"height": _get_height()})
	elif _state == State.JUMPING:
		_send_jump()


func _climb(delta: float) -> void:
	_silence += delta
	_watched += delta
	if _silence <= max_silence_seconds:
		# The page may have been asleep: she can't lose what she couldn't see.
		_flown += minf(delta, 0.1)
	_stage.fly(_get_height())
	_refresh_controls()
	if _get_height() == int(Host.game["rules"]["maxHeight"]):
		_go_for_it()


func _on_initialized() -> void:
	_stage.set_up(int(Host.game["rules"]["maxHeight"]))
	if Host.has_open_round():
		_pick_up_round()
	else:
		_invite()
	show()


func _on_play_pressed() -> void:
	if not Host.open_round(_entry.entry):
		return

	_say("¡Motores en marcha!", "Juegas %s" % Chips.describe(_entry.entry))
	_stage.is_animated = not Host.reduced_motion
	_stage.start_engines()
	_set_state(State.LAUNCHING)


func _leap() -> void:
	if _can_jump():
		_go_for_it()


## The height she sees now is the one that counts, whenever the server gets it.
func _go_for_it() -> void:
	_jump_height = _get_height()
	_say("¡Salta!", "Desde %s" % RocketStage.describe_height(_jump_height))
	_set_state(State.JUMPING)
	_send_jump()


## If the game is asking for news right now, it goes with the answer.
func _send_jump() -> void:
	Host.act(JUMP, {"height": _jump_height})
	_until_request = retry_seconds


func _on_round_received(game_round: Dictionary) -> void:
	_round_id = game_round["id"]
	if game_round["state"] == "settled":
		await _show_end(game_round)
	elif _state == State.JUMPING:
		_send_jump()
	else:
		if _state == State.LAUNCHING:
			_take_off(GROUND)
		_silence = 0.0
		_until_request = Host.game["rules"]["waitSeconds"]
	Host.revealed()


## The site has already said why, above the frame. Up there nothing changes: the rocket waits for
## news, and a jump is sent again.
func _on_request_failed(_code: String) -> void:
	if Host.has_open_round():
		_until_request = retry_seconds
		# Another tab may have gone further with this round.
		_flown = maxf(_flown, _get_seconds(Host.current_round["view"]["height"]))
	elif _round_id != 0 and Host.current_round.get("id") == _round_id:
		_show_end(Host.current_round)
	else:
		_invite()


## Goes on from the last height the server knows.
func _pick_up_round() -> void:
	_round_id = Host.current_round["id"]
	_entry.entry = Host.current_round["stakedChips"]
	_stage.is_animated = not Host.reduced_motion
	_stage.start_engines()
	_take_off(Host.current_round["view"]["height"])
	_until_request = Host.game["rules"]["waitSeconds"]


func _take_off(height: float) -> void:
	_flown = _get_seconds(height)
	_watched = 0.0
	_silence = 0.0
	_say("¡Volando!", "Salta antes de que explote")
	_set_state(State.FLYING)


func _invite() -> void:
	_round_id = 0
	_stage.is_animated = not Host.reduced_motion
	_stage.show_ready()
	var pays: String = Chips.describe_multiplier(int(Host.game["rules"]["maxHeight"]))
	_say("¿A la luna, nya?", "Llegar hasta allí paga %s" % pays)
	_set_state(State.IDLE)


func _show_end(game_round: Dictionary) -> void:
	var was_jumping: bool = _state == State.JUMPING
	var view: Dictionary = game_round["view"]
	var explosion: int = 0 if view["explosion"] == null else int(view["explosion"])
	var where: String = RocketStage.describe_height(int(view["height"]))
	_set_state(State.ENDING)
	match view["outcome"]:
		"jumped":
			await _stage.jump(int(view["height"]), explosion)
			_say_win("¡Saltas en %s!" % where, game_round)
		"moon":
			await _stage.land_on_the_moon()
			_say_win("¡Has llegado a la luna!", game_round)
		_:
			var title: String = "¡Tarde! Explotó en %s" if was_jumping else "¡Pum! Explotó en %s"
			var lost: String = Chips.describe(game_round["stakedChips"])
			_say(title % where, "Pierdes %s" % lost, LOSS_STYLE)
			await _stage.explode(explosion)
	_round_id = 0
	_set_state(State.IDLE)


func _say_win(title: String, game_round: Dictionary) -> void:
	_say(title, "Te llevas %s" % Chips.describe(game_round["prizeChips"]), WIN_STYLE)
	_win_sound.play()


func _say(title: String, detail: String, style: StringName = PLAIN_STYLE) -> void:
	_title.text = title
	_title.theme_type_variation = style
	_detail.text = detail


func _set_state(state: State) -> void:
	_state = state
	set_process(state in [State.FLYING, State.JUMPING])
	_refresh_controls()


## The entry stays as it was paid until the round is over: a balance that changes earlier could
## move it, and give the result away.
func _refresh_controls() -> void:
	var is_idle: bool = _state == State.IDLE
	var min_entry: int = Host.game["minEntryChips"]
	var can_pay: bool = Host.chips >= min_entry
	if is_idle:
		_entry.set_range(min_entry, Host.game["maxEntryChips"], Host.chips)
	if _entry.disabled != (not is_idle or not can_pay):
		_entry.disabled = not is_idle or not can_pay
	_play.visible = is_idle
	_play.disabled = not can_pay
	_play.text = "Despegar" if can_pay else "Te faltan fichas"
	_jump.visible = not is_idle
	_jump.disabled = not _can_jump()


func _can_jump() -> bool:
	return _state == State.FLYING and _watched >= min_flight_seconds and _get_height() > GROUND


func _get_height() -> int:
	var rules: Dictionary = Host.game["rules"]
	var height: float = GROUND * exp(rules["growthPerSecond"] * _flown)

	# A hair more, or the height it is picked up at would lose its last hundredth.
	return mini(int(height + 0.001), int(rules["maxHeight"]))


func _get_seconds(height: float) -> float:
	return log(height / GROUND) / float(Host.game["rules"]["growthPerSecond"])


func _fit_layout() -> void:
	_controls.vertical = size.x < wide_layout_width
