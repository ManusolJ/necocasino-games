extends TestCase
## The races of the workshop, on maps made here. The API's simulator passes the same checks.

const RADIUS: int = 30
const GOAL_RADIUS: int = 40
const SEEDS: int = 50


## Everything a race says has to be true of the map: in between two turns she goes straight ahead,
## as far as the race does, and never into a wall.
func test_horses_go_straight_from_turn_to_turn_and_stay_on_the_track() -> void:
	var map: Dictionary = _make_map([[[500, 1000], [500, 300]]])
	for race: Dictionary in _run_races(map):
		for path: Array in race["paths"]:
			assert_eq(path[-1][0], race["distance"])
			for index: int in path.size() - 1:
				var from: Vector2 = Vector2(path[index][1], path[index][2])
				var to: Vector2 = Vector2(path[index + 1][1], path[index + 1][2])
				# Each place is rounded to whole units.
				var gone: int = path[index + 1][0] - path[index][0]
				assert_true(absf(from.distance_to(to) - gone) < 2.0)
				assert_true(to.x > 28 and to.x < 972 and to.y > 28 and to.y < 972, str(to))
				var near: PackedVector2Array = Geometry2D.get_closest_points_between_segments(
					from, to, Vector2(500, 1000), Vector2(500, 300)
				)
				assert_true(near[0].distance_to(near[1]) > RADIUS - 2.0, "through the wall")


func test_the_winner_is_the_only_one_at_the_goal() -> void:
	for race: Dictionary in _run_races(_make_map([])):
		for horse: int in race["paths"].size():
			var last: Array = race["paths"][horse][-1]
			var to_goal: float = Vector2(last[1], last[2]).distance_to(Vector2(900, 100))
			assert_eq(to_goal < RADIUS + GOAL_RADIUS + 2.0, horse == race["winner"])


## Whoever can't win waits at the goal, and the others can go through her.
func test_the_race_goes_on_until_someone_who_can_win_arrives() -> void:
	var arrived_before: int = 0
	for race_seed: int in SEEDS:
		var race: Dictionary = _run_race(_make_map([]), race_seed, [0, 2])
		assert_true(race["winner"] in [0, 2])
		for horse: int in 4:
			var last: Array = race["paths"][horse][-1]
			var has_arrived: bool = last[0] < race["distance"]
			arrived_before += int(has_arrived)
			assert_false(has_arrived and horse in [0, 2])
			var to_goal: float = Vector2(last[1], last[2]).distance_to(Vector2(900, 100))
			var is_there: bool = to_goal < RADIUS + GOAL_RADIUS + 2.0
			assert_eq(is_there, has_arrived or horse == race["winner"])
	assert_true(arrived_before > 0)


func test_horses_never_overlap() -> void:
	for race: Dictionary in _run_races(_make_map([])):
		var replay: RaceReplay = RaceReplay.new(race)
		for distance: int in range(0, race["distance"], 10):
			replay.advance(distance)
			for horse: int in 4:
				for other: int in range(horse + 1, 4):
					var gap: float = replay.get_place(horse, distance).distance_to(
						replay.get_place(other, distance)
					)
					assert_true(gap > RADIUS * 2.0 - 2.0, "%f apart" % gap)


func test_the_same_seed_runs_the_same_race() -> void:
	var map: Dictionary = _make_map([])
	assert_eq(_run_race(map, 7), _run_race(map, 7))
	assert_true(_run_race(map, 7) != _run_race(map, 8))


func test_a_goal_nobody_can_reach_gives_no_race() -> void:
	assert_eq(_run_race(_make_map([[[700, 0], [700, 1000]]]), 1), {})


func test_the_pace_doubles_and_can_be_undone() -> void:
	var pace: RacePace = RacePace.new(100.0, 20.0, 8.0)
	assert_eq(pace.get_distance_at(20.0), 2000.0)
	var before: float = pace.get_distance_at(28.0) - pace.get_distance_at(27.99)
	assert_true(absf(before - 2.0) < 0.01, "twice as fast after 8 s")
	for seconds: float in [0.0, 12.5, 20.0, 31.0, 60.0]:
		assert_true(absf(pace.get_seconds_at(pace.get_distance_at(seconds)) - seconds) < 0.001)


## A square room with four horses at the bottom left and the goal at the top right.
func _make_map(walls: Array) -> Dictionary:
	var lines: Array = [[[0, 0], [1000, 0], [1000, 1000], [0, 1000], [0, 0]]] + walls
	return {
		"horseRadius": RADIUS,
		"goal": {"x": 900, "y": 100, "radius": GOAL_RADIUS},
		"starts": [[100, 700], [100, 900], [300, 700], [300, 900]].map(_to_point),
		"walls": lines.map(_to_wall),
	}


func _to_wall(points: Array) -> Dictionary:
	return {"thickness": 0, "points": points.map(_to_point)}


func _to_point(place: Array) -> Dictionary:
	return {"x": place[0], "y": place[1]}


func _run_races(map: Dictionary) -> Array[Dictionary]:
	var races: Array[Dictionary] = []
	for race_seed: int in SEEDS:
		races.append(_run_race(map, race_seed))
		assert_false(races[-1].is_empty())

	return races


func _run_race(map: Dictionary, race_seed: int, can_win: Array[int] = []) -> Dictionary:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = race_seed
	return RaceSimulator.new(map, random).run(can_win)
