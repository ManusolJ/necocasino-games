class_name RaceSimulator
extends RefCounted
## Runs a race on a map, for the workshop and the fake server. In the casino the API runs them, with
## the same rules (HorseRaceSimulator): change both together.
##
## The horses go straight ahead, all equally fast, and bounce off the walls and each other a little
## at random, until one who can win touches the goal. If another gets there first, she stays there and
## nobody hits her. Instead of moving them bit by bit, it goes from one
## bounce to the next, so nobody can go through a wall.
##
## A race is `{ "winner", "distance", "paths" }`: the starting place of the winner, how far they all
## went, and a list for each horse of `[distance, x, y]`, one for every time she turned. It ends before
## the others' for a horse who got to the goal and couldn't win.

## How far from a clean bounce a horse can turn, in radians.
const MAX_SWERVE: float = 0.25
## How much of her speed takes her away from what she hit, at least: she never slides along it.
const MIN_LEAVE: float = 0.15
## A race this long means that the goal can't be reached.
const MAX_BOUNCES: int = 20000

var _random: RandomNumberGenerator
var _radius: float
var _goal: Vector2
var _goal_radius: float
## Two ends for each stretch of wall, and how near the middle of a horse can get to it.
var _ends: Array[PackedVector2Array] = []
var _reaches: Array[float] = []
var _starts: Array[Vector2] = []

var _places: Array[Vector2] = []
var _directions: Array[Vector2] = []
## The horses still on the track.
var _running: Array[int] = []
## How far the race will have gone when each horse hits a wall or the goal, and which: the number of
## the stretch, or -1 for the goal.
var _hits: Array[float] = []
var _hit_walls: Array[int] = []


## `map` is what `RaceMap.describe()` returns.
func _init(map: Dictionary, random: RandomNumberGenerator) -> void:
	_random = random
	_radius = map["horseRadius"]
	_goal = _read_point(map["goal"])
	_goal_radius = map["goal"]["radius"]
	for wall: Dictionary in map["walls"]:
		var points: Array = wall["points"]
		for index: int in points.size() - 1:
			_ends.append(
				PackedVector2Array([_read_point(points[index]), _read_point(points[index + 1])])
			)
			_reaches.append(_radius + wall["thickness"] / 2.0)
	for start: Dictionary in map["starts"]:
		_starts.append(_read_point(start))


## Runs a race that only the horses on those starts can win, or any of them if there is none. It is
## empty if nobody could reach the goal.
func run(can_win: Array[int] = []) -> Dictionary:
	var paths: Array[Array] = []
	var distance: float = 0.0
	_places = _starts.duplicate()
	_directions.clear()
	_running.assign(range(_places.size()))
	_hits.resize(_places.size())
	_hit_walls.resize(_places.size())
	for horse: int in _places.size():
		_directions.append(Vector2.from_angle(_random.randf_range(-PI, PI)))
		_look_ahead(horse, distance)
		paths.append([_note(horse, distance)])

	for bounce: int in MAX_BOUNCES:
		var next: int = _hits.find(_hits.min())
		var pair: Vector2i = Vector2i(-1, -1)
		var step: float = _hits[next] - distance
		for horse: int in _running:
			for other: int in _running:
				var gap: float = _get_gap(horse, other) if other > horse else INF
				if gap < step:
					step = gap
					pair = Vector2i(horse, other)
		# There is a hole in the walls, and everyone has gone through it.
		if is_inf(step):
			return {}

		distance += step
		for horse: int in _running:
			_places[horse] += _directions[horse] * step

		var turned: Array[int] = []
		if pair.x >= 0:
			turned = _crash(pair.x, pair.y)
		elif _hit_walls[next] < 0:
			if can_win.is_empty() or next in can_win:
				return _finish(next, distance, paths)
			paths[next].append(_note(next, distance))
			_running.erase(next)
			_hits[next] = INF
		else:
			_bounce(next, _places[next] - _get_nearest(_hit_walls[next], _places[next]))
			turned = [next]
		for horse: int in turned:
			_look_ahead(horse, distance)
			paths[horse].append(_note(horse, distance))

	return {}


func _finish(winner: int, distance: float, paths: Array[Array]) -> Dictionary:
	for horse: int in _running:
		paths[horse].append(_note(horse, distance))

	return {"winner": winner, "distance": roundi(distance), "paths": paths}


func _note(horse: int, distance: float) -> Array[int]:
	return [roundi(distance), roundi(_places[horse].x), roundi(_places[horse].y)]


## Whoever was going towards the other bounces off her. Returns who did.
func _crash(horse: int, other: int) -> Array[int]:
	var turned: Array[int] = []
	var away: Vector2 = _places[horse] - _places[other]
	if _directions[horse].dot(away) < 0.0:
		_bounce(horse, away)
		turned.append(horse)
	if _directions[other].dot(-away) < 0.0:
		_bounce(other, -away)
		turned.append(other)

	return turned


## Turns a horse who hit something. `away` goes from it to her.
func _bounce(horse: int, away: Vector2) -> void:
	var normal: Vector2 = away.normalized()
	var swerve: float = _random.randf_range(-MAX_SWERVE, MAX_SWERVE)
	var direction: Vector2 = _directions[horse].bounce(normal).rotated(swerve)
	if direction.dot(normal) < MIN_LEAVE:
		var side: Vector2 = normal.orthogonal()
		side *= 1.0 if direction.dot(side) >= 0.0 else -1.0
		direction = normal * MIN_LEAVE + side * sqrt(1.0 - MIN_LEAVE * MIN_LEAVE)
	_directions[horse] = direction.normalized()


## Finds the first wall in her way, or the goal.
func _look_ahead(horse: int, distance: float) -> void:
	var place: Vector2 = _places[horse]
	var direction: Vector2 = _directions[horse]
	var nearest: float = _get_way_to_circle(place - _goal, direction, _radius + _goal_radius)
	var wall: int = -1
	for index: int in _ends.size():
		var way: float = _get_way_to_wall(index, place, direction)
		if way < nearest:
			nearest = way
			wall = index
	_hits[horse] = distance + nearest
	_hit_walls[horse] = wall


## How far each of two horses can go before they touch. INF if they won't.
func _get_gap(horse: int, other: int) -> float:
	return _get_way_to_circle(
		_places[horse] - _places[other], _directions[horse] - _directions[other], _radius * 2.0
	)


## How far something at `place` goes at `velocity` until it touches a stretch of wall, which is a
## line with round ends. INF if it won't.
func _get_way_to_wall(index: int, place: Vector2, velocity: Vector2) -> float:
	var from: Vector2 = _ends[index][0]
	var to: Vector2 = _ends[index][1]
	var reach: float = _reaches[index]
	var way: float = minf(
		_get_way_to_circle(place - from, velocity, reach),
		_get_way_to_circle(place - to, velocity, reach)
	)

	var along: Vector2 = from.direction_to(to)
	var normal: Vector2 = along.orthogonal()
	normal *= 1.0 if normal.dot(place - from) >= 0.0 else -1.0
	var approach: float = -velocity.dot(normal)
	if approach <= 0.0:
		return way

	var to_side: float = maxf((normal.dot(place - from) - reach) / approach, 0.0)
	var landing: float = along.dot(place + velocity * to_side - from)
	if landing >= 0.0 and landing <= from.distance_to(to):
		way = minf(way, to_side)

	return way


## The same, for a circle in the middle of everything.
func _get_way_to_circle(place: Vector2, velocity: Vector2, reach: float) -> float:
	var approach: float = -place.dot(velocity)
	if approach <= 0.0:
		return INF
	var outside: float = place.length_squared() - reach * reach
	if outside <= 0.0:
		return 0.0
	var speed: float = velocity.length_squared()
	var root: float = approach * approach - speed * outside
	if root < 0.0:
		return INF

	return (approach - sqrt(root)) / speed


func _get_nearest(wall: int, place: Vector2) -> Vector2:
	return Geometry2D.get_closest_point_to_segment(place, _ends[wall][0], _ends[wall][1])


func _read_point(point: Dictionary) -> Vector2:
	return Vector2(point["x"], point["y"])
