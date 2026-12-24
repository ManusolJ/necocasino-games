extends TestCase
## Every map in the game, and what a map says and shows. A new one is checked just by being there.

const MAPS_DIR: String = "res://games/horse_race/maps/"
const RACES: int = 100

var _map: RaceMap


func after_each() -> void:
	if is_instance_valid(_map):
		_map.free()


func test_every_map_can_be_raced_on() -> void:
	for path: String in _get_map_paths():
		_open(path)
		assert_eq(_map.find_problems(), [] as Array[String], path)
		assert_false(_map.title.is_empty(), "%s has no title" % path)
		var simulator: RaceSimulator = RaceSimulator.new(_map.describe(), _make_random())
		for race: int in RACES:
			assert_false(simulator.run().is_empty(), path)
		_map.free()


## The API reads the file: if it isn't the map as it is drawn, horses go through walls.
func test_every_map_has_been_exported_since_it_last_changed() -> void:
	for path: String in _get_map_paths():
		_open(path)
		var exported: String = FileAccess.get_file_as_string(RaceWorkshop.get_export_path(_map))
		assert_eq(exported, RaceWorkshop.encode(_map), "Export %s again" % path)
		_map.free()


func test_the_horses_run_the_race_until_someone_wins() -> void:
	_open(MAPS_DIR + "zigzag.tscn")
	_map.countdown_seconds = 0.1
	var race: Dictionary = RaceSimulator.new(_map.describe(), _make_random()).run()
	_map.line_up([3, 0, 5, 1, 4, 2])
	var start: int = Engine.get_process_frames()
	await _map.run(race)
	var seconds: float = (Engine.get_process_frames() - start) / 60.0
	assert_true(absf(seconds - 0.1 - _map.get_pace().get_seconds_at(race["distance"])) < 0.2)

	var horses: Node = _map.get_node("%Horses")
	for index: int in 6:
		var last: Array = race["paths"][index][-1]
		var horse: Racer = horses.get_child(index)
		assert_true(horse.position.distance_to(Vector2(last[1], last[2])) < 0.01)
		assert_eq(horse.modulate.a == 1.0, index == race["winner"])
	assert_eq((horses.get_child(0).get_node("%Number") as Label).text, "4")


func test_a_race_can_be_stopped_for_another() -> void:
	_open(MAPS_DIR + "zigzag.tscn")
	_map.countdown_seconds = 0.1
	var race: Dictionary = RaceSimulator.new(_map.describe(), _make_random()).run()
	_map.line_up([0, 1, 2, 3, 4, 5])
	_map.run(race)
	await frames(30)
	_map.line_up([5, 4, 3, 2, 1, 0])
	var first: Racer = _map.get_node("%Horses").get_child(0)
	await frames(30)
	assert_eq(first.position, Vector2(90, 780))


func test_mistakes_in_a_map_are_named() -> void:
	_open("res://games/horse_race/race_map.tscn")
	assert_eq(_map.find_problems(), [] as Array[String])
	var starts: Node = _map.get_node("%Starts")
	(starts.get_child(0) as Node2D).position = Vector2(20, 780)
	(starts.get_child(2) as Node2D).position = Vector2(180, 900)
	(_map.get_node("%Walls").get_child(0) as Node2D).scale = Vector2(1.01, 1.0)
	assert_eq(
		_map.find_problems(),
		(
			[
				"Border is scaled: move its points instead",
				"Start1 is on Border",
				"Start3 and Start4 overlap",
			]
			as Array[String]
		)
	)


## A wall's script comes last in a scene, and must not undo what was drawn.
func test_a_wall_keeps_its_width_and_its_colour() -> void:
	var wall: Line2D = Line2D.new()
	wall.width = 64.0
	wall.default_color = Color.RED
	wall.set_script(load("res://games/horse_race/race_wall.gd"))
	assert_eq(wall.width, 64.0)
	assert_eq(wall.default_color, Color.RED)
	wall.free()
	var plain: RaceWall = RaceWall.new()
	assert_eq(plain.width, 20.0)
	plain.free()


## Moving a wall and moving its points are the same thing to the server.
func test_a_wall_is_told_where_it_is_drawn() -> void:
	_open("res://games/horse_race/race_map.tscn")
	var wall: RaceWall = RaceWall.new()
	wall.points = PackedVector2Array([Vector2.ZERO, Vector2(100, 0), Vector2(100, 50)])
	wall.closed = true
	wall.position = Vector2(500, 400)
	wall.rotation = PI / 2.0
	_map.get_node("%Walls").add_child(wall)
	assert_eq(
		_map.describe()["walls"][1],
		{
			"thickness": 20,
			"points":
			[
				{"x": 500, "y": 400},
				{"x": 500, "y": 500},
				{"x": 450, "y": 500},
				{"x": 500, "y": 400}
			],
		}
	)


func _open(path: String) -> void:
	_map = (load(path) as PackedScene).instantiate()
	tree.root.add_child(_map)


func _get_map_paths() -> Array[String]:
	var paths: Array[String] = []
	for file: String in DirAccess.get_files_at(MAPS_DIR):
		if file.ends_with(".tscn"):
			paths.append(MAPS_DIR + file)
	assert_false(paths.is_empty())

	return paths


func _make_random() -> RandomNumberGenerator:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 1
	return random
