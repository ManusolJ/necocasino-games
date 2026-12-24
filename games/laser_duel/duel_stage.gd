class_name DuelStage
extends Control
## The two duelists, face to face. The game hands it the round's view (docs/protocol.md), and it
## shows it, at once or acting it out. The player is always on the left.

## The moves, as the view names them.
const CHARGE: String = "charge"
const COVER: String = "cover"
const BLAST: String = "blast"

## How tall a duelist is next to the stage, and how far each one is from the middle.
@export_range(0.1, 0.8, 0.01) var duelist_height: float = 0.4
@export_range(0.1, 0.5, 0.01) var distance: float = 0.31
## On a wide screen they don't go farther apart than this.
@export_range(50.0, 500.0, 5.0) var max_distance: float = 230.0
## Where the ground is, from the top.
@export_range(0.5, 1.0, 0.01) var ground: float = 0.88
@export var rival_hair: Color = Color("#f0403c")

@export_group("Pace")
## They look at each other before anyone does anything.
@export_range(0.0, 3.0, 0.1) var tension_seconds: float = 0.6
## Until the lasers get there, and how long they last.
@export_range(0.05, 1.0, 0.05) var reach_seconds: float = 0.15
@export_range(0.1, 3.0, 0.1) var beam_seconds: float = 0.8
## How long the one who is hit shakes before she leaves, and the time to watch her go.
@export_range(0.0, 3.0, 0.1) var zap_seconds: float = 0.6
@export_range(0.0, 3.0, 0.1) var after_seconds: float = 1.3
@export_range(0.0, 20.0, 0.5) var shake_pixels: float = 5.0

var is_animated: bool = true

var _has_rival: bool = false
## The last duel is still on the stage, with someone missing.
var _is_over: bool = false
var _you: int = 0
var _shake: Tween

@onready var _world: Control = %World
@onready var _player: Duelist = %Player
@onready var _rival: Duelist = %Rival
@onready var _player_beam: LaserBeam = %PlayerBeam
@onready var _rival_beam: LaserBeam = %RivalBeam
@onready var _explosion: AnimatedSprite2D = %Explosion
@onready var _charge_sound: AudioStreamPlayer = %ChargeSound
@onready var _laser_sound: AudioStreamPlayer = %LaserSound
@onready var _shield_sound: AudioStreamPlayer = %ShieldSound
@onready var _boom: AudioStreamPlayer = %Boom


func _ready() -> void:
	resized.connect(_fit)
	_explosion.animation_finished.connect(_explosion.hide)
	_dress_player()
	_rival.hide()


## The most charges anyone can have, from the game's rules.
func set_up(max_charges: int) -> void:
	_player.set_max_charges(max_charges)
	_rival.set_max_charges(max_charges)


## The player with nobody in front of her.
func show_alone() -> void:
	_has_rival = false
	_is_over = false
	_dress_player()
	_ready_up(_player)
	_player.set_charges(0)
	_rival.hide()


## The rival falls from the sky when she comes.
func welcome(view: Dictionary) -> void:
	_bring_in(view)
	_show_charges(view)


## Both as `view` says, at once. Without animations, also what they did in the last turn.
func show_view(view: Dictionary) -> void:
	_is_over = false
	_read(view)
	_show_charges(view)
	_dress_player()
	_ready_up(_player)
	_rival.hide()
	if not _has_rival:
		return

	_ready_up(_rival)
	if is_animated or int(view["turn"]) == 0:
		return
	for duelist: Duelist in [_player, _rival]:
		if _is_hit(view, duelist):
			duelist.set_mood(Duelist.CHARRED)
		else:
			duelist.pose(_get_move(view, duelist))


## Both do at the same time what they picked.
func play_turn(view: Dictionary) -> void:
	# She may have come since the last news. The charges have to wait: they tell what each one did.
	_bring_in(view)
	for duelist: Duelist in [_player, _rival]:
		_ready_up(duelist)
		duelist.set_mood(Duelist.GLARE)
	await _pause(tension_seconds)

	var is_shooting: bool = false
	for duelist: Duelist in [_player, _rival]:
		var move: String = _get_move(view, duelist)
		duelist.pose(move)
		is_shooting = is_shooting or _is_shot(move)
		if move == CHARGE:
			_charge_sound.play()
	_show_charges(view)
	if is_shooting:
		await _shoot_it_out(view)
	else:
		await _pause(beam_seconds)
	for duelist: Duelist in [_player, _rival]:
		if not _is_hit(view, duelist):
			duelist.rest()


## The next turn starts. Without animations, what they did in the last one was still there.
func open_turn() -> void:
	if not is_animated:
		_player.rest()
		_rival.rest()


## The end: the winner celebrates, and if she is the player, she is crowned.
func celebrate(winners: Array[int]) -> void:
	_is_over = true
	if winners.size() > 1:
		_player.set_mood(Duelist.LAUGH)
		_rival.set_mood(Duelist.LAUGH)
	elif winners == ([_you] as Array[int]):
		_player.rest()
		_player.crown()
	else:
		_rival.rest()
		_rival.set_mood(Duelist.VICTORIES.pick_random())


## The lasers go as far as the other one, her shield, or the other laser in the middle.
func _shoot_it_out(view: Dictionary) -> void:
	var moves: Array[String] = [_get_move(view, _player), _get_move(view, _rival)]
	var is_clash: bool = _is_shot(moves[0]) and _is_shot(moves[1])
	var duelists: Array[Duelist] = [_player, _rival]
	var beams: Array[LaserBeam] = [_player_beam, _rival_beam]
	var end: Vector2 = (_player.get_eyes() + _rival.get_eyes()) / 2.0
	_laser_sound.play()
	for index: int in 2:
		if not _is_shot(moves[index]):
			continue
		var target: Duelist = duelists[1 - index]
		if not is_clash:
			end = target.get_chest() if _is_hit(view, target) else target.get_shield_edge()
		beams[index].is_blast = moves[index] == BLAST
		beams[index].zoom = _player.zoom
		beams[index].fire(duelists[index].get_eyes(), end, reach_seconds, beam_seconds)
	await _pause(reach_seconds)

	_shake_everything()
	var victim: Duelist = null
	for index: int in 2:
		if _is_hit(view, duelists[index]):
			victim = duelists[index]
		elif moves[index] == COVER:
			duelists[index].take_it()
			_shield_sound.play()
	if is_clash:
		_explode(end, 0.4)
	if victim:
		await _finish_off(victim)
	else:
		await _pause(beam_seconds)


func _finish_off(victim: Duelist) -> void:
	victim.get_zapped()
	await _pause(zap_seconds)

	_explode(victim.get_chest(), 0.55)
	_shake_everything()
	victim.fall(Duelist.FATES.pick_random(), size)
	await _pause(after_seconds)


func _explode(place: Vector2, blast_size: float) -> void:
	_explosion.position = place
	_explosion.scale = Vector2.ONE * _player.zoom * blast_size
	_explosion.show()
	_explosion.play()
	_boom.play()


## Whoever falls loses her sign on the way.
func _dress_player() -> void:
	_player.dress(true, Color.WHITE, "")


func _bring_in(view: Dictionary) -> void:
	if _is_over:
		show_alone()
	var had_rival: bool = _has_rival
	_read(view)
	if _has_rival and not had_rival:
		_ready_up(_rival)
		if is_animated:
			_rival.land(_rival.position, size.y)


func _read(view: Dictionary) -> void:
	_you = int(view["you"])
	_has_rival = view["players"].size() > 1
	if _has_rival:
		_rival.dress(false, rival_hair, view["players"][1 - _you]["name"])


func _show_charges(view: Dictionary) -> void:
	_player.set_charges(int(view["players"][_you]["charges"]))
	if _has_rival:
		_rival.set_charges(int(view["players"][1 - _you]["charges"]))


func _get_move(view: Dictionary, duelist: Duelist) -> String:
	return view["players"][_you if duelist == _player else 1 - _you]["move"]


func _is_shot(move: String) -> bool:
	return move not in [CHARGE, COVER]


## The server says who is left. Two winners are a draw.
func _is_hit(view: Dictionary, duelist: Duelist) -> bool:
	var winners: Array[int] = []
	winners.assign(view["winners"])
	var index: int = _you if duelist == _player else 1 - _you

	return winners.size() == 1 and index not in winners


## On her spot, as if nothing had ever happened to her.
func _ready_up(duelist: Duelist) -> void:
	duelist.is_animated = is_animated
	duelist.rest()
	duelist.zoom = _get_zoom()
	duelist.stand(_get_spot(duelist))


func _fit() -> void:
	for duelist: Duelist in [_player, _rival]:
		duelist.zoom = _get_zoom()
		duelist.position = _get_spot(duelist)


func _get_zoom() -> float:
	return size.y * duelist_height / Duelist.HEIGHT


func _get_spot(duelist: Duelist) -> Vector2:
	var side: float = -1.0 if duelist == _player else 1.0

	return Vector2(size.x / 2.0 + side * minf(size.x * distance, max_distance), size.y * ground)


func _shake_everything() -> void:
	if _shake:
		_shake.kill()
	_shake = create_tween()
	for strength: float in [1.0, -0.7, 0.4, -0.2, 0.0]:
		var move: Vector2 = Vector2(strength, strength * 0.5) * shake_pixels
		_shake.tween_property(_world, "position", move, 0.05)


## A tween and not a timer: it goes away with the game.
func _pause(seconds: float) -> Signal:
	var pause: Tween = create_tween()
	pause.tween_interval(maxf(seconds, 0.01))

	return pause.finished
