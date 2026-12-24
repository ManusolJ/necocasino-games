extends TestCase
## The Neco-Arcs who race: whose skin each one has, what she does and where she looks.

const RACER: PackedScene = preload("res://games/horse_race/racer.tscn")
const MAP: PackedScene = preload("res://games/horse_race/maps/zigzag.tscn")

var _racer: Racer
var _map: RaceMap


func before_each() -> void:
	_racer = RACER.instantiate()
	tree.root.add_child(_racer)
	_racer.dress(2, RaceMap.HORSE_RADIUS)


func after_each() -> void:
	_racer.free()
	if is_instance_valid(_map):
		_map.free()


func test_there_is_a_skin_for_each_horse() -> void:
	var body: Sprite2D = _racer.get_node("%Body")
	assert_eq(body.vframes, Racer.COLORS.size())
	assert_eq(body.frame_coords.y, 2)
	_racer.dress(5, RaceMap.HORSE_RADIUS)
	assert_eq(body.frame_coords.y, 5)


func test_every_frame_of_a_pose_is_in_the_picture() -> void:
	var body: Sprite2D = _racer.get_node("%Body")
	for pose: Racer.Pose in Racer.FRAMES:
		var strip: Vector3i = Racer.FRAMES[pose]
		_racer.pose = pose
		var seen: Dictionary[int, bool] = {}
		for index: int in 90:
			_racer.call("_process", 1.0 / 60.0)
			seen[body.frame_coords.x] = true
		assert_eq(seen.size(), strip.y, "pose %d" % pose)
		assert_true(seen.keys().min() == strip.x and strip.x + strip.y <= body.hframes)


func test_she_looks_where_she_goes() -> void:
	var body: Sprite2D = _racer.get_node("%Body")
	_racer.move_to(Vector2(-10, 0))
	assert_true(body.flip_h)
	_racer.move_to(Vector2(-10, 20))
	assert_true(body.flip_h, "straight down, she keeps looking the same way")
	_racer.move_to(Vector2(5, 20))
	assert_false(body.flip_h)
	assert_eq(_racer.position, Vector2(5, 20))


func test_reduced_motion_keeps_her_still() -> void:
	Host.reduced_motion = true
	_racer.pose = Racer.Pose.RUN
	for index: int in 30:
		_racer.call("_process", 0.1)
		var frame: int = (_racer.get_node("%Body") as Sprite2D).frame_coords.x
		assert_eq(frame, Racer.FRAMES[Racer.Pose.RUN].x)


func test_they_run_and_only_the_winner_cheers() -> void:
	_map = MAP.instantiate()
	tree.root.add_child(_map)
	_map.countdown_seconds = 0.1
	_map.line_up([0, 1])
	var path: Array = [[0, 90, 780], [280, 370, 780]]
	var race: Dictionary = {"winner": 1, "distance": 280.0, "paths": [path, path]}
	_map.run(race)
	assert_eq(_get_poses(), [Racer.Pose.IDLE, Racer.Pose.IDLE], "not before the start")
	await _map.started
	await frames(5)
	assert_eq(_get_poses(), [Racer.Pose.RUN, Racer.Pose.RUN])
	await frames(70)
	assert_eq(_get_poses(), [Racer.Pose.IDLE, Racer.Pose.CHEER])
	_map.line_up([1, 0])
	assert_eq(_get_poses(), [Racer.Pose.IDLE, Racer.Pose.IDLE])


func test_the_one_picked_cheers() -> void:
	var picker: HorsePicker = HorsePicker.new()
	tree.root.add_child(picker)
	picker.offer(4)
	picker.horse = 2
	for button: Node in picker.get_children():
		var is_picked: bool = button.get_index() == 2
		var racer: Racer = button.get_child(0)
		assert_eq(racer.pose, Racer.Pose.CHEER if is_picked else Racer.Pose.IDLE)
	picker.free()


func _get_poses() -> Array:
	return _map.get_node("%Horses").get_children().map(
		func(racer: Racer) -> Racer.Pose: return racer.pose
	)
