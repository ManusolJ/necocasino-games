extends TestCase
## What the game accepts from the page around it (docs/protocol.md).


## JSON has no whole numbers, so ids and amounts would arrive as 5121.0.
func test_whole_numbers_arrive_as_ints() -> void:
	var round_text: String = '{"id":5121,"seq":0,"stakedChips":100,"prizeChips":195}'
	var message: Dictionary = Protocol.decode(
		'{"v":1,"type":"round","requestId":"a","chips":125095,"round":%s}' % round_text
	)
	assert_eq(message["chips"], 125095)
	assert_eq(message["round"]["id"], 5121)
	assert_eq(message["round"]["prizeChips"], 195)


func test_an_open_round_has_no_prize() -> void:
	var message: Dictionary = Protocol.decode(
		'{"v":1,"type":"round","requestId":"a","chips":1,"round":{"id":1,"prizeChips":null}}'
	)
	assert_eq(message["round"]["prizeChips"], null)


func test_anything_else_is_dropped() -> void:
	for text: String in [
		"not json",
		"[]",
		'{"v":2,"type":"chips","chips":5}',
		'{"type":"chips","chips":5}',
		'{"v":1,"type":"open","requestId":"a"}',
		'{"v":1,"type":"chips"}',
		'{"v":1,"type":"volume"}',
		'{"v":1,"type":"volume","volume":"0.5"}',
		'{"v":1,"type":"init","chips":5}',
	]:
		assert_eq(Protocol.decode(text), {}, text)


## The site sends whole numbers too: 0 when muted, 1 at full volume.
func test_the_volume_reaches_every_sound() -> void:
	for volume: String in ["0.4", "0", "1"]:
		Host._on_message(Protocol.decode('{"v":1,"type":"volume","volume":%s}' % volume))
		var heard: float = AudioServer.get_bus_volume_linear(Host.MASTER_BUS)
		assert_true(is_equal_approx(heard, float(volume)), volume)
