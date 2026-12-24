@tool
class_name RaceMap
extends Node2D
## A track and everything on it. Each map is a scene that inherits `race_map.tscn`
## (docs/making-a-race-map.md): this one has the parts, and shows a race that has already been run.
##
## The server runs the races, so it needs the map too: `describe()` is what it is told. It is
## square, from (0, 0) to (SIZE, SIZE), and whoever shows it scales it.

## The countdown is over and the horses leave.
signal started
## A horse got to the goal and couldn't win: `horse` is her place in `Racer.COLORS`.
signal passed_by(horse: int)

const RACER: PackedScene = preload("res://games/horse_race/racer.tscn")
## Opens when the map runs on its own (F6). It isn't in a release (export_presets.cfg).
const WORKSHOP: String = "res://games/horse_race/workshop/workshop.tscn"
const SIZE: float = 1000.0
const HORSE_RADIUS: float = 34.0
const MIN_HORSES: int = 4
const MAX_HORSES: int = 6
## How the ones who can't win any more look.
const OUT_ALPHA: float = 0.55

## What the player reads when they choose the map, in Spanish.
@export var title: String = ""

@export_group("Pace")
## How far a horse goes in a second.
@export_range(50.0, 1000.0, 10.0) var speed: float = 280.0
## When the horses start to speed up, and how long they take to go twice as fast each time.
@export_range(0.0, 120.0, 1.0) var hurry_after: float = 20.0
@export_range(1.0, 60.0, 0.5) var doubling_seconds: float = 8.0
## From the first beep to the start.
@export_range(0.0, 10.0, 0.1) var countdown_seconds: float = 3.0
## How long the horses take to go to the starting places they have drawn.
@export_range(0.0, 3.0, 0.1) var draw_seconds: float = 0.8

var _racers: Array[Racer] = []
var _replay: RaceReplay
var _pace: RacePace
var _seconds: float = 0.0
## Before the horses leave: while they change places, and during the countdown.
var _pause: Tween

@onready var _walls: Node2D = %Walls
@onready var _starts: Node2D = %Starts
@onready var _goal: RaceGoal = %Goal
@onready var _horses: Node2D = %Horses
@onready var _music: AudioStreamPlayer = %Music
@onready var _hurry_music: AudioStreamPlayer = %HurryMusic
@onready var _countdown: AudioStreamPlayer = %Countdown
@onready var _bounce: AudioStreamPlayer = %Bounce
@onready var _crash: AudioStreamPlayer = %Crash
@onready var _win: AudioStreamPlayer = %Win


func _ready() -> void:
	set_process(false)
	if not Engine.is_editor_hint() and get_tree().current_scene == self:
		# Without its type: a release doesn't have it.
		var workshop: Node = (load(WORKSHOP) as PackedScene).instantiate()
		workshop.set("map", self)
		get_tree().root.add_child.call_deferred(workshop)


func _process(delta: float) -> void:
	_seconds += delta
	var gone: float = minf(_pace.get_distance_at(_seconds), _replay.distance)
	_play_turns(_replay.advance(gone))
	_place_racers(gone)
	_send_off(gone)
	if _seconds >= hurry_after and _hurry_music.stream and not _hurry_music.playing:
		_music.stop()
		_hurry_music.play()
	if gone >= _replay.distance:
		set_process(false)
		_replay.ended.emit()


## Makes the track as big as it can be in `room`, and puts it in the middle.
func fit(room: Rect2) -> void:
	var side: float = minf(room.size.x, room.size.y)
	scale = Vector2.ONE * side / SIZE
	position = room.position + (room.size - Vector2.ONE * side) / 2.0


## Puts a horse on each starting place: `horses` says which one, as a place in `Racer.COLORS`.
func line_up(horses: Array[int]) -> void:
	stop()
	for racer: Racer in _racers:
		racer.free()
	_racers.clear()
	for index: int in horses.size():
		var racer: Racer = RACER.instantiate()
		_horses.add_child(racer)
		racer.dress(horses[index], HORSE_RADIUS)
		racer.position = _get_place(_starts.get_child(index) as Node2D)
		_racers.append(racer)


## Points at that horse, and at no other.
func mark(horse: int) -> void:
	for racer: Racer in _racers:
		racer.is_marked = racer.horse == horse


## Writes over each horse who has bet on her. `names` has one for each horse, in `Racer.COLORS`' order.
func name_backers(names: Array[String]) -> void:
	for racer: Racer in _racers:
		racer.caption = names[racer.horse]


## Moves the horses that are lined up to other starting places, in the order of `horses`, and returns
## once they are there. After `stop()` it never does.
func change_places(horses: Array[int]) -> void:
	stop()
	_racers.sort_custom(
		func(one: Racer, other: Racer) -> bool:
			return horses.find(one.horse) < horses.find(other.horse)
	)
	_pause = create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	for index: int in _racers.size():
		_horses.move_child(_racers[index], index)
		var start: Vector2 = _get_place(_starts.get_child(index) as Node2D)
		_racers[index].look_towards(start)
		_racers[index].pose = Racer.Pose.RUN
		_pause.tween_property(_racers[index], "position", start, draw_seconds)
	await _pause.finished

	_pose_everyone(Racer.Pose.IDLE)


## Shows a race with the horses that are lined up, and returns when someone wins. After
## `stop()` it never returns.
func run(race: Dictionary) -> void:
	stop()
	_replay = RaceReplay.new(race)
	_pace = get_pace()
	_seconds = 0.0
	_place_racers(0.0)

	_countdown.play()
	_pause = create_tween()
	_pause.tween_interval(countdown_seconds)
	await _pause.finished

	started.emit()
	_pose_everyone(Racer.Pose.RUN)
	_music.play()
	set_process(true)
	await _replay.ended

	_stop_music()
	_win.play()
	_show_winner()


## Shows only how a race ended, with the horses that are lined up.
func show_end(race: Dictionary) -> void:
	stop()
	_replay = RaceReplay.new(race)
	_replay.advance(_replay.distance)
	_place_racers(_replay.distance)
	_show_winner()


func stop() -> void:
	set_process(false)
	_replay = null
	if _pause:
		_pause.kill()
	_countdown.stop()
	_stop_music()
	_pose_everyone(Racer.Pose.IDLE)
	for racer: Racer in _racers:
		racer.modulate.a = 1.0


func get_pace() -> RacePace:
	return RacePace.new(speed, hurry_after, doubling_seconds)


func get_horse_count() -> int:
	return _starts.get_child_count()


## What the server has to know to run a race here, in whole units.
func describe() -> Dictionary:
	var goal: Dictionary = _to_point(_get_place(_goal))
	goal["radius"] = roundi(_goal.radius)

	return {
		"horseRadius": roundi(HORSE_RADIUS),
		"goal": goal,
		"starts": _starts.get_children().map(_describe_start),
		"walls": _get_walls().map(_describe_wall),
		"pace":
		{"speed": speed, "hurryAfterSeconds": hurry_after, "doublingSeconds": doubling_seconds},
	}


## What has to be fixed before anyone can race here, to be read by whoever is making the map.
func find_problems() -> Array[String]:
	var problems: Array[String] = []
	if get_horse_count() < MIN_HORSES or get_horse_count() > MAX_HORSES:
		problems.append(
			"Starts has %d places: from %d to %d" % [get_horse_count(), MIN_HORSES, MAX_HORSES]
		)
	for node: Node in _walls.get_children():
		var wall: RaceWall = node as RaceWall
		if not wall:
			problems.append("%s is in Walls and isn't a RaceWall" % node.name)
		elif wall.points.size() < 2:
			problems.append("%s needs two points" % wall.name)
		elif not wall.scale.is_equal_approx(Vector2.ONE):
			problems.append("%s is scaled: move its points instead" % wall.name)
	for start: Node2D in _starts.get_children():
		problems.append_array(_find_start_problems(start))

	return problems


func _find_start_problems(start: Node2D) -> Array[String]:
	var problems: Array[String] = []
	var place: Vector2 = _get_place(start)
	for other: Node2D in _starts.get_children():
		if (
			other.get_index() > start.get_index()
			and place.distance_to(_get_place(other)) < HORSE_RADIUS * 2.0
		):
			problems.append("%s and %s overlap" % [start.name, other.name])
	for wall: RaceWall in _get_walls():
		var points: PackedVector2Array = _get_points(wall)
		for index: int in points.size() - 1:
			var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(
				place, points[index], points[index + 1]
			)
			if place.distance_to(nearest) < HORSE_RADIUS + wall.width / 2.0:
				problems.append("%s is on %s" % [start.name, wall.name])
				break
	if place.distance_to(_get_place(_goal)) < HORSE_RADIUS + _goal.radius:
		problems.append("%s is on the goal" % start.name)

	return problems


func _get_walls() -> Array[RaceWall]:
	var walls: Array[RaceWall] = []
	for node: Node in _walls.get_children():
		if node is RaceWall:
			walls.append(node)

	return walls


func _describe_wall(wall: RaceWall) -> Dictionary:
	return {"thickness": roundi(wall.width), "points": Array(_get_points(wall)).map(_to_point)}


func _describe_start(start: Node2D) -> Dictionary:
	return _to_point(_get_place(start))


## The corners of a wall on the map. A closed one ends where it starts.
func _get_points(wall: RaceWall) -> PackedVector2Array:
	var points: PackedVector2Array = wall.points
	if wall.closed and points.size() > 2:
		points.append(points[0])

	return _walls.transform * wall.transform * points


## Where something in one of the map's groups is, wherever its group is.
func _get_place(node: Node2D) -> Vector2:
	return (
		node.position if node.get_parent() == self else node.get_parent().transform * node.position
	)


func _to_point(place: Vector2) -> Dictionary:
	return {"x": roundi(place.x), "y": roundi(place.y)}


func _place_racers(gone: float) -> void:
	for index: int in _racers.size():
		_racers[index].move_to(_replay.get_place(index, gone))


## The ones who have arrived and can't win stay at the goal, out of the way.
func _send_off(gone: float) -> void:
	for index: int in _racers.size():
		if (
			index != _replay.winner
			and _racers[index].modulate.a == 1.0
			and _replay.has_arrived(index, gone)
		):
			_racers[index].modulate.a = OUT_ALPHA
			_racers[index].pose = Racer.Pose.IDLE
			_win.play()
			passed_by.emit(_racers[index].horse)


func _show_winner() -> void:
	_pose_everyone(Racer.Pose.IDLE)
	_racers[_replay.winner].pose = Racer.Pose.CHEER
	for index: int in _racers.size():
		_racers[index].modulate.a = 1.0 if index == _replay.winner else OUT_ALPHA


func _pose_everyone(pose: Racer.Pose) -> void:
	for racer: Racer in _racers:
		racer.pose = pose


## Two horses who turn at once have hit each other.
func _play_turns(turns: Array[int]) -> void:
	if turns.is_empty():
		return

	var has_crashed: bool = turns.any(func(turn: int) -> bool: return turns.count(turn) > 1)
	(_crash if has_crashed else _bounce).play()


func _stop_music() -> void:
	_music.stop()
	_hurry_music.stop()
