class_name RaceReplay
extends RefCounted
## Where every horse is in a race that has already been run. The race is the API's, or the
## workshop's: see `RaceSimulator` for what is in it.

## The race has been shown whole.
signal ended

var winner: int
## How far they all go, in map units.
var distance: float

## The turns of each horse, as `[distance, x, y]`.
var _paths: Array
## The turn each one took last.
var _turns: Array[int] = []


func _init(race: Dictionary) -> void:
	winner = race["winner"]
	distance = race["distance"]
	_paths = race["paths"]
	_turns.resize(_paths.size())
	_turns.fill(0)


## Moves on to `gone`, which never goes back. Returns the distance of each turn taken on the way,
## except the end of the race: twice the same one is two horses who crashed.
func advance(gone: float) -> Array[int]:
	var taken: Array[int] = []
	for horse: int in _paths.size():
		var path: Array = _paths[horse]
		while _turns[horse] < path.size() - 2 and path[_turns[horse] + 1][0] <= gone:
			_turns[horse] += 1
			# In a race that comes from the API, every number has decimals.
			taken.append(int(path[_turns[horse]][0]))

	return taken


## Whether she is at the goal already. In a race with friends, one nobody backed can get there first:
## she can't win, so the others go on.
func has_arrived(horse: int, gone: float) -> bool:
	return gone >= _paths[horse][-1][0] and (horse == winner or _paths[horse][-1][0] < distance)


func get_horse_count() -> int:
	return _paths.size()


## Where a horse is, after `advance(gone)`.
func get_place(horse: int, gone: float) -> Vector2:
	var path: Array = _paths[horse]
	var from: Array = path[_turns[horse]]
	var to: Array = path[_turns[horse] + 1]
	var part: float = (
		clampf(inverse_lerp(from[0], to[0], gone), 0.0, 1.0) if to[0] > from[0] else 1.0
	)

	return Vector2(from[1], from[2]).lerp(Vector2(to[1], to[2]), part)
