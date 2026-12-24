class_name RaceWorkshop
extends CanvasLayer
## Where a map is tried while it is being made: it opens over any map run on its own (F6). It runs
## races to watch, runs many at once to see how they turn out, and writes the file the API needs.

const TEST_RACES: int = 1000
## How long it works on the test in each frame, so the window doesn't freeze.
const WORK_MILLISECONDS: int = 12

## Set it before adding the workshop to the tree.
var map: RaceMap

var _random: RandomNumberGenerator = RandomNumberGenerator.new()

@onready var _race: Button = %Race
@onready var _test: Button = %Test
@onready var _export: Button = %Export
@onready var _report: Label = %Report


func _ready() -> void:
	_race.pressed.connect(_run_race)
	_test.pressed.connect(_run_test)
	_export.pressed.connect(_export_map)
	get_viewport().size_changed.connect(_fit_map)
	_fit_map()
	_line_up()
	_check()


func _fit_map() -> void:
	map.fit(get_viewport().get_visible_rect())


## The horses start in any order, as in the casino.
func _line_up() -> void:
	var horses: Array[int] = []
	horses.assign(range(mini(map.get_horse_count(), RaceMap.MAX_HORSES)))
	horses.shuffle()
	map.line_up(horses)


## Whether the map can be raced on. If it can't, it says why.
func _check() -> bool:
	var problems: Array[String] = map.find_problems()
	_report.text = "\n".join(problems)

	return problems.is_empty()


func _run_race() -> void:
	if not _check():
		return

	var race: Dictionary = RaceSimulator.new(map.describe(), _random).run()
	if race.is_empty():
		_report.text = "Nobody can reach the goal"
		return

	_line_up()
	_report.text = "%.1f s" % map.get_pace().get_seconds_at(race["distance"])
	map.run(race)


func _run_test() -> void:
	if not _check():
		return

	_set_disabled(true)
	var simulator: RaceSimulator = RaceSimulator.new(map.describe(), _random)
	var races: Array[Dictionary] = []
	while races.size() < TEST_RACES:
		var until: int = Time.get_ticks_msec() + WORK_MILLISECONDS
		while races.size() < TEST_RACES and Time.get_ticks_msec() < until:
			races.append(simulator.run())
			# A race without an end is long to run, and one is enough to know.
			if races[-1].is_empty():
				_report.text = "Race %d never ended: is there a way to the goal?" % races.size()
				_set_disabled(false)
				return
		_report.text = "%d of %d" % [races.size(), TEST_RACES]
		await get_tree().process_frame
	_report.text = describe_races(races, map.get_pace(), map.get_horse_count())
	_set_disabled(false)


func _export_map() -> void:
	if not _check():
		return

	var path: String = get_export_path(map)
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if not file:
		_report.text = error_string(FileAccess.get_open_error())
		return

	file.store_string(encode(map))
	_report.text = "Saved %s\nCopy it to the API" % path.get_file()


## The map's file, next to its scene.
static func get_export_path(exported: RaceMap) -> String:
	return exported.scene_file_path.get_basename() + ".json"


## With tabs, as Godot's editor leaves a file that is opened in it.
static func encode(exported: RaceMap) -> String:
	return JSON.stringify(exported.describe(), "\t", false) + "\n"


static func describe_races(races: Array[Dictionary], pace: RacePace, horses: int) -> String:
	var seconds: Array[float] = []
	var wins: Array[int] = []
	wins.resize(horses)
	wins.fill(0)
	for race: Dictionary in races:
		seconds.append(pace.get_seconds_at(race["distance"]))
		wins[race["winner"]] += 1
	seconds.sort()

	var lines: Array[String] = [
		"Half end before %.0f s" % seconds[seconds.size() / 2],
		"1 in 20 before %.0f s" % seconds[seconds.size() / 20],
		"1 in 20 after %.0f s" % seconds[seconds.size() * 19 / 20],
		"The longest, %.0f s" % seconds[-1],
		"Wins from each start:",
	]
	for index: int in horses:
		lines.append("  %d: %.0f %%" % [index + 1, 100.0 * wins[index] / races.size()])

	return "\n".join(lines)


func _set_disabled(is_disabled: bool) -> void:
	for button: Button in [_race, _test, _export]:
		button.disabled = is_disabled
