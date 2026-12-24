class_name Arena
extends Control
## The platform and everyone on it. The game hands it the round's view (docs/protocol.md), and it
## shows it, at once or acting it out. Everything that leaves the platform is clipped at its edges.

signal tile_picked(tile: int)

const CONTESTANT: PackedScene = preload("res://shared/neco/contestant.tscn")
const BLAST: PackedScene = preload("res://games/last_standing/blast.tscn")
## The rivals' hair, in the order they came. The fake server names them after it.
const HAIR: Array[Color] = [
	Color("#f0403c"),
	Color("#58c848"),
	Color("#38d0c4"),
	Color("#4c7cf4"),
	Color("#a45cf0"),
	Color("#ff88c0"),
	Color("#eef0ff"),
]

## How tall a contestant is next to the depth of her tile.
@export_range(0.5, 3.0, 0.05) var contestant_height: float = 1.25

@export_group("Pace")
## The red light runs over the tiles this many times, faster and faster, before it stops.
@export_range(0, 30) var flashes: int = 9
@export_range(0.01, 1.0, 0.01) var flash_seconds: float = 0.1
## How long a tile trembles before it blows up, and the pause until the next one.
@export_range(0.0, 2.0, 0.05) var doom_seconds: float = 0.4
@export_range(0.0, 2.0, 0.05) var blast_seconds: float = 0.35
## For the last ones to leave.
@export_range(0.0, 3.0, 0.1) var after_seconds: float = 0.9
@export_range(0.0, 20.0, 0.5) var shake_pixels: float = 5.0

var is_animated: bool = true

## Everyone at the table, in the server's order, also the ones who have fallen.
var _crew: Array[Contestant] = []
## The tile each one is on, or -1 if she has fallen.
var _places: Array[int] = []
## What the others are called, in the same order. Empty while there is no round.
var _names: Array[String] = []
## The last game is still on the platform, with holes in it and people missing.
var _is_over: bool = false
var _you: int = 0
## What is on the platform is a game that has ended.
var _is_over: bool = false
var _shake: Tween

@onready var _world: Control = %World
@onready var _platform: Platform = %Platform
@onready var _people: Node2D = %People
@onready var _blasts: Node2D = %Blasts
@onready var _boom: AudioStreamPlayer = %Boom


func _ready() -> void:
	resized.connect(_place_everyone)
	_platform.tile_picked.connect(func(tile: int) -> void: tile_picked.emit(tile))


## The size of the platform, from the game's rules.
func set_up(columns: int, rows: int) -> void:
	_platform.columns = columns
	_platform.rows = rows


## The player on a full platform, while there is no round. Where she is means nothing.
func show_alone() -> void:
	var tiles: Array[int] = []
	tiles.assign(range(_platform.columns * _platform.rows))
	_platform.picked = -1
	_platform.set_tiles(tiles)
	_places = [tiles.pick_random()]
	_names = []
	_is_over = false
	_you = 0
	_is_over = false
	_dress_everyone()
	_place_everyone()


## The platform as `view` says, at once.
func show_view(view: Dictionary) -> void:
	_is_over = false
	_read_places(view, 0)
	var tiles: Array[int] = []
	tiles.assign(view["tiles"])
	_platform.set_tiles(tiles)
	_dress_everyone()
	_place_everyone()


## The ones who have come since the last view fall from the sky onto their first tile. If someone
## has gone, the others stay as they are.
func welcome(view: Dictionary) -> void:
	if _is_over:
		# The same players may be back, and then the names wouldn't tell one game from the other.
		show_alone()
	var before: Array[String] = _names.duplicate()
	var names: Array[String] = _read_names(view)
	if names == before and not _is_over:
		return
	if _is_over or names.slice(0, before.size()) != before:
		show_view(view)
		return

	_read_places(view, 0)
	_dress_everyone()
	for index: int in range(before.size(), names.size()):
		_place(index)
		if is_animated:
			_crew[index].land(_crew[index].position, size.y * randf_range(1.0, 1.6))


## Everyone goes to the tile she picked, and the ones in `blown` blow up with whoever is there.
func play_turn(view: Dictionary) -> void:
	# Someone may have come, or some other tiles blown up, if the last news are old.
	welcome(view)
	var tiles: Array[int] = []
	tiles.assign(view["tiles"] + view["blown"])
	_platform.set_tiles(tiles)
	_platform.picked = -1
	_read_places(view, view["turn"])
	var seconds: float = 0.0
	for index: int in _crew.size():
		if _places[index] >= 0:
			seconds = maxf(seconds, _send(index))
		else:
			_crew[index].hide()
	await _pause(seconds + 0.2)

	await _run_the_light()
	for tile: int in view["blown"]:
		await _blow_up(tile)
	await _pause(after_seconds)


## The player tries another tile. Nobody else knows.
func move_player(tile: int) -> void:
	_places[_you] = tile
	_platform.picked = tile
	_send(_you)


## Lets the player pick a tile, from the one she is on.
func open_tiles() -> void:
	_platform.picked = _places[_you]
	_platform.is_open = true


func close_tiles() -> void:
	_platform.is_open = false


func get_player_tile() -> int:
	return _places[_you]


## The end: the winners celebrate, and if the player is the only one, she is crowned.
func celebrate(winners: Array[int]) -> void:
	_is_over = true
	_platform.picked = -1
	for index: int in _crew.size():
		if _places[index] < 0:
			continue
		if winners == ([_you] as Array[int]) and index == _you:
			_crew[index].crown()
		else:
			_crew[index].set_mood(Contestant.VICTORIES.pick_random())


## The ones who fell before `turn` aren't on the platform any more. With 0, none who fell is.
func _read_places(view: Dictionary, turn: int) -> void:
	_you = int(view["you"])
	_names = _read_names(view)
	_places.clear()
	for player: Dictionary in view["players"]:
		var fell_on: int = int(player["fellOn"])
		var is_here: bool = fell_on == 0 or fell_on == turn
		_places.append(int(player["tile"]) if is_here else -1)


func _read_names(view: Dictionary) -> Array[String]:
	var names: Array[String] = []
	for player: Dictionary in view["players"]:
		names.append(player["name"])

	return names


func _dress_everyone() -> void:
	while _crew.size() < _places.size():
		var contestant: Contestant = CONTESTANT.instantiate()
		_people.add_child(contestant)
		_crew.append(contestant)
	while _crew.size() > _places.size():
		_crew.pop_back().queue_free()

	var rivals: int = 0
	for index: int in _crew.size():
		_crew[index].is_animated = is_animated
		var nickname: String = _names[index] if index < _names.size() else ""
		_crew[index].dress(index == _you, HAIR[rivals % HAIR.size()], nickname)
		if index != _you:
			rivals += 1


func _place_everyone() -> void:
	for index: int in _crew.size():
		_place(index)


func _place(index: int) -> void:
	if _places[index] < 0:
		_crew[index].hide()
		return

	_crew[index].stand(_get_place(index))
	_crew[index].zoom = _get_zoom(_places[index])


func _send(index: int) -> float:
	return _crew[index].go_to(_get_place(index), _get_zoom(_places[index]))


func _get_zoom(tile: int) -> float:
	return _platform.get_size_on(tile) * contestant_height / Contestant.HEIGHT


## Side by side with the others on her tile. The ones in the middle stand a little nearer.
func _get_place(index: int) -> Vector2:
	var tile: int = _places[index]
	var spot: Vector2 = _platform.get_spot(tile)
	var count: int = _places.count(tile)
	if count == 1:
		return spot

	var before: int = _places.slice(0, index).count(tile)
	var across: float = float(before) / (count - 1) - 0.5
	var width: float = _platform.get_tile_width(tile) * (0.35 if count == 2 else 0.6)
	var nearer: float = _platform.get_size_on(tile) * 0.12 * (before % 2)

	return spot + Vector2(across * width, nearer)


## Only for show: where it goes says nothing.
func _run_the_light() -> void:
	var tiles: Array[int] = _platform.get_tiles()
	for index: int in flashes:
		var others: Array[int] = tiles.duplicate()
		others.erase(_platform.hot)
		_platform.hot = others.pick_random()
		await _pause(flash_seconds)


func _blow_up(tile: int) -> void:
	_platform.hot = tile
	for index: int in _crew.size():
		if _places[index] == tile:
			_crew[index].set_mood(Contestant.SHOCK)
	await _pause(doom_seconds)

	_platform.drop(tile)
	_boom.play()
	_shake_everything()
	var blast: AnimatedSprite2D = BLAST.instantiate()
	blast.position = _platform.get_spot(tile)
	blast.scale = Vector2.ONE * _platform.get_tile_width(tile) / 90.0
	blast.animation_finished.connect(blast.queue_free)
	_blasts.add_child(blast)
	blast.play()
	var fates: Array[StringName] = Contestant.FATES.duplicate()
	fates.shuffle()
	for index: int in _crew.size():
		if _places[index] == tile:
			_places[index] = -1
			_crew[index].fall(fates[index % fates.size()], size)
	await _pause(blast_seconds)


func _shake_everything() -> void:
	if _shake:
		_shake.kill()
	_shake = create_tween()
	for strength: float in [1.0, -0.7, 0.4, -0.2, 0.0]:
		var move: Vector2 = Vector2(strength * 0.5, strength) * shake_pixels
		_shake.tween_property(_world, "position", move, 0.05)


## A tween and not a timer: it goes away with the game.
func _pause(seconds: float) -> Signal:
	var pause: Tween = create_tween()
	pause.tween_interval(maxf(seconds, 0.01))

	return pause.finished
