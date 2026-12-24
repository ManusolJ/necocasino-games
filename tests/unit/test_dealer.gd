extends TestCase
## Neco-Arc on her own, without the game around her.

const ROOM: Vector2 = Vector2(400, 140)

var _dealer: Dealer


func before_each() -> void:
	_dealer = (load("res://games/blackjack/dealer.tscn") as PackedScene).instantiate()
	tree.root.add_child(_dealer)
	_dealer.size = ROOM


func after_each() -> void:
	_dealer.free()


func test_a_gesture_ends_in_the_mood_she_had() -> void:
	_dealer.set_mood(Dealer.SHRUG)
	_dealer.make_gesture(Dealer.DEAL)
	assert_eq(_sprite().animation, Dealer.DEAL)
	await frames(60)
	assert_eq(_sprite().animation, Dealer.SHRUG)
	assert_true(_sprite().is_playing())


## The table covers what is under the node: her feet must be there, and her head must not.
func test_the_table_hides_only_her_legs() -> void:
	_dealer.set_mood(Dealer.SHRUG)
	await frames(30)
	assert_true(_get_feet() > ROOM.y)
	var head: float = _get_feet() - 44.0 * _sprite().scale.y
	assert_true(head >= -0.5 * _sprite().scale.y and head < ROOM.y / 4.0, "head at %f" % head)


func test_she_comes_up_from_behind_the_table() -> void:
	_dealer.enter()
	assert_true(_get_feet() - 44.0 * _sprite().scale.y > ROOM.y, "hidden")
	await frames(50)
	assert_eq(_sprite().animation, Dealer.WAVE)
	assert_eq(_dealer.get("_lift"), 0.0)


func test_she_gets_bored_while_the_player_thinks() -> void:
	_dealer.wait_for_player()
	var seen: Array[StringName] = []
	for step: int in Dealer.BOREDOM.size():
		await frames(roundi(_dealer.boredom_seconds * 60.0) + (5 if step == 0 else 0))
		seen.append(_sprite().animation)
	var expected: Array[StringName] = []
	for step: StringName in Dealer.BOREDOM:
		expected.append(Dealer.WALK if step == Dealer.PACE else step)
	assert_eq(seen, expected)


func test_she_walks_the_way_she_faces_and_stays_in_the_room() -> void:
	seed(3)
	_dealer.set_mood(Dealer.IDLE)
	var is_walking: bool = false
	for frame: int in 3000:
		var before: float = _sprite().position.x
		var was_facing_left: bool = _sprite().flip_h
		await frames(1)
		var moved: float = _sprite().position.x - before
		if absf(moved) > 0.01:
			is_walking = true
			assert_eq(was_facing_left, moved < 0.0)
		var margin: float = Dealer.HALF_WIDTH * _sprite().scale.x
		if _sprite().position.x < margin - 0.1 or _sprite().position.x > ROOM.x - margin + 0.1:
			assert_true(false, "out of the room at %f" % _sprite().position.x)
			return
	assert_true(is_walking, "she never moved")


func test_she_dances_on_the_table() -> void:
	_dealer.set_mood(Dealer.DANCE)
	_dealer.call("_react", Dealer.DANCE)
	await frames(60)
	assert_eq(_sprite().animation, Dealer.DANCE)
	assert_true(absf(_get_feet() - ROOM.y) < 0.1, "her feet are on its edge")


func test_her_lasers_cross_the_room_and_go_out() -> void:
	var beam: AnimatedSprite2D = _dealer.get_node("%Beam")
	_dealer.set_mood(Dealer.LAUGH)
	assert_false(beam.visible)
	await frames(50)
	assert_true(beam.is_visible_in_tree())
	assert_true(_sprite().position.x < ROOM.x / 3.0, "she shoots from one side")
	await frames(90)
	assert_false(beam.visible)
	assert_eq(_sprite().animation, Dealer.LAUGH)


## The next round can start while she shoots.
func test_a_new_mood_puts_the_lasers_out() -> void:
	_dealer.set_mood(Dealer.LAUGH)
	await frames(50)
	_dealer.set_mood(Dealer.SHUFFLE)
	assert_false((_dealer.get_node("%Beam") as AnimatedSprite2D).visible)
	await frames(120)
	assert_false((_dealer.get_node("%Beam") as AnimatedSprite2D).visible)
	assert_eq(_sprite().animation, Dealer.SHUFFLE)


func test_she_falls_to_pieces_and_hides() -> void:
	_dealer.set_mood(Dealer.SHOCK)
	_dealer.call("_react", Dealer.BREAK_APART)
	assert_eq(_sprite().animation, Dealer.BREAK_APART)
	await frames(240)
	assert_eq(_sprite().animation, Dealer.SHOCK)
	assert_eq(_dealer.get("_lift"), Dealer.PEEKING)


func test_every_defeat_ends_with_her_hiding_in_the_room() -> void:
	for reaction: StringName in Dealer.DEFEATS:
		_dealer.set_mood(Dealer.SHOCK)
		_dealer.call("_react", reaction)
		await frames(240)
		var expected: StringName = Dealer.CHARRED if reaction == Dealer.ZAP else Dealer.SHOCK
		assert_eq(_sprite().animation, expected, reaction)
		assert_eq(_dealer.get("_lift"), Dealer.PEEKING, reaction)
		assert_eq(_dealer.get("_place"), 0.5, reaction)


## Her shoes were left on the table once.
func test_the_table_swallows_her_whole() -> void:
	_dealer.set_mood(Dealer.SHOCK)
	_dealer.call("_react", Dealer.SWALLOWED)
	while _sprite().animation != Dealer.SWALLOWED:
		await frames(1)
	var lift: float = _dealer.get("_lift")
	while _sprite().animation == Dealer.SWALLOWED:
		assert_true(float(_dealer.get("_lift")) <= lift, "she only goes down")
		lift = _dealer.get("_lift")
		await frames(1)
	# Squashed, she is some 20 pixels tall, and the table hides 12.
	assert_true(lift < -8.0, "nothing of her is left, at %f" % lift)


func test_every_victory_goes_on_until_the_next_round() -> void:
	for reaction: StringName in Dealer.VICTORIES:
		_dealer.set_mood(Dealer.DANCE)
		_dealer.call("_react", reaction)
		await frames(400)
		assert_eq(_sprite().animation, reaction)
		assert_true(_sprite().is_playing(), reaction)


func test_she_never_reacts_the_same_way_twice_in_a_row() -> void:
	for mood: StringName in [Dealer.DANCE, Dealer.SHOCK]:
		var seen: Dictionary[StringName, bool] = {}
		var last: StringName = ""
		for index: int in 60:
			_dealer.set_mood(mood)
			var reaction: StringName = _dealer.get("_reaction")
			assert_false(reaction == last, reaction)
			last = reaction
			seen[reaction] = true
		assert_eq(seen.size(), 4, mood)


func test_she_ends_every_crossing_facing_the_player() -> void:
	for step: StringName in [Dealer.PACE, Dealer.DASH, Dealer.FLY, Dealer.PACE, Dealer.DASH]:
		_dealer.set_mood(Dealer.SHRUG)
		var before: float = _dealer.get("_place")
		_dealer.call("_do", step)
		await frames(200)
		assert_true(absf(before - float(_dealer.get("_place"))) > 0.1, step)
		assert_eq(_sprite().animation, Dealer.SHRUG, step)
		assert_false(_sprite().flip_h, step)


func test_she_blows_up_and_hides() -> void:
	var explosion: AnimatedSprite2D = _dealer.get_node("%Explosion")
	_dealer.set_mood(Dealer.BLOW_UP)
	assert_true(explosion.is_visible_in_tree())
	await frames(240)
	assert_false(explosion.visible)
	assert_eq(_sprite().animation, Dealer.SHOCK)
	assert_eq(_dealer.get("_lift"), Dealer.PEEKING)


func test_her_bed_fits_in_the_room() -> void:
	_dealer.set_mood(Dealer.HOSPITAL)
	await frames(180)
	assert_eq(_sprite().animation, Dealer.HOSPITAL)
	var top: float = _get_feet() - 78.0 * _sprite().scale.y
	assert_true(top >= 0.0 and top < ROOM.y / 4.0, "top at %f" % top)


func test_she_turns_into_a_princess() -> void:
	_dealer.set_mood(Dealer.PRINCESS)
	assert_true((_dealer.get_node("%Pillar") as AnimatedSprite2D).is_visible_in_tree())
	assert_eq(_sprite().animation, Dealer.IDLE)
	await frames(120)
	assert_false((_dealer.get_node("%Pillar") as AnimatedSprite2D).visible)
	assert_eq(_sprite().animation, Dealer.PRINCESS)


func test_the_cat_crosses_the_whole_room() -> void:
	var cat: AnimatedSprite2D = _dealer.get_node("%Cat")
	_dealer.set_mood(Dealer.SHRUG)
	_dealer.call("_do", Dealer.CAT)
	assert_true(cat.visible)
	assert_true(cat.position.x < 0.0)
	await frames(roundi(_dealer.cat_seconds * 60.0) - 5)
	assert_true(cat.position.x > ROOM.x)
	await frames(10)
	assert_false(cat.visible)


## Even if the round starts while she is out of the room.
func test_every_reaction_can_be_cut_short() -> void:
	for reaction: StringName in Dealer.VICTORIES + Dealer.DEFEATS:
		_dealer.set_mood(Dealer.DANCE)
		_dealer.call("_react", reaction)
		await frames(50)
		_dealer.set_mood(Dealer.IDLE)
		var place: float = _dealer.get("_place")
		assert_true(place >= 0.0 and place <= 1.0, reaction)
		_dealer.set_mood(Dealer.SHUFFLE)
		await frames(40)
		assert_eq(_sprite().animation, Dealer.SHUFFLE)
		assert_eq(_dealer.get("_lift"), 0.0, reaction)
		assert_eq(_dealer.get("_place"), 0.5, reaction)


## Wherever she was, the next round finds her ready.
func test_a_new_mood_brings_her_down_and_back() -> void:
	for mood: StringName in [
		Dealer.DANCE, Dealer.SHOCK, Dealer.CHEER, Dealer.HOSPITAL, Dealer.PRINCESS
	]:
		_dealer.set_mood(mood)
		await frames(137)
		_dealer.set_mood(Dealer.SHUFFLE)
		await frames(40)
		assert_eq(_sprite().animation, Dealer.SHUFFLE)
		assert_eq(_dealer.get("_lift"), 0.0, mood)
		assert_eq(_dealer.get("_place"), 0.5, mood)
		assert_eq(_dealer.get("_scale"), 1.0, mood)


func test_with_reduced_motion_she_only_changes_pose() -> void:
	_dealer.is_animated = false
	_dealer.enter()
	_dealer.wait_for_player()
	_dealer.make_gesture(Dealer.DEAL)
	var place: Vector2 = _sprite().position
	await frames(roundi(_dealer.boredom_seconds * 60.0) + 60)
	assert_eq(_sprite().animation, Dealer.IDLE)
	for mood: StringName in [Dealer.LAUGH, Dealer.PRINCESS, Dealer.HOSPITAL, Dealer.SHOCK]:
		_dealer.set_mood(mood)
		await frames(120)
		assert_eq(_sprite().animation, mood)
		assert_false(_sprite().is_playing())
		for light: String in ["%Beam", "%Pillar", "%Explosion", "%Cat"]:
			assert_false((_dealer.get_node(light) as AnimatedSprite2D).visible, light)
	assert_eq(_sprite().position, place)


func _sprite() -> AnimatedSprite2D:
	return _dealer.get_node("%Sprite")


func _get_feet() -> float:
	var picture: float = _sprite().sprite_frames.get_frame_texture(Dealer.IDLE, 0).get_height()

	return _sprite().position.y + (Dealer.FEET - picture / 2.0) * _sprite().scale.y
