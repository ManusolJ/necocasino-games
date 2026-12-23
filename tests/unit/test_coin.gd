extends TestCase
## The coin on its own, without the game around it.

var _coin: Coin


func before_each() -> void:
	_coin = (load("res://games/coin_toss/coin.tscn") as PackedScene).instantiate()
	tree.root.add_child(_coin)


func after_each() -> void:
	_coin.free()


## Whatever the server says, and however late, the coin has to end up on that side.
func test_it_lands_on_the_side_it_is_told() -> void:
	for side: String in [Coin.TAILS, Coin.HEADS, Coin.HEADS, Coin.TAILS]:
		for wait: int in [1, 13, 70]:
			_coin.toss()
			await frames(wait)
			_coin.land_on(side)
			await _coin.landed
			var up: float = 1.0 if side == Coin.HEADS else -1.0
			assert_true(cos(_coin.get("_angle") as float) * up > 0.999, "%s, %d" % [side, wait])


## The server usually answers at once, and a coin that barely left the table looks broken.
func test_an_instant_answer_still_gets_a_proper_toss() -> void:
	var start: int = Engine.get_process_frames()
	_coin.toss()
	_coin.land_on(Coin.HEADS)
	await _coin.landed
	assert_true(Engine.get_process_frames() - start > _coin.min_air_seconds * 60.0)


func test_a_cancelled_toss_leaves_it_as_it_was() -> void:
	_coin.show_side(Coin.TAILS)
	_coin.toss()
	await frames(20)
	_coin.cancel()
	await frames(20)
	assert_eq(_coin.side, Coin.TAILS)
	assert_eq(_coin.get("_height"), 0.0)
	assert_true(cos(_coin.get("_angle") as float) < -0.999)
