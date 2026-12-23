extends TestCase
## What the player can pick to pay for a round.

const MIN_ENTRY: int = 100
const MAX_ENTRY: int = 50000

var _picker: EntryPicker


func before_each() -> void:
	_picker = (load("res://shared/entry_picker.tscn") as PackedScene).instantiate()
	tree.root.add_child(_picker)


func after_each() -> void:
	_picker.free()


func test_more_climbs_through_round_amounts_to_the_maximum() -> void:
	_picker.set_range(MIN_ENTRY, MAX_ENTRY, 125000)
	var seen: Array[int] = [_picker.entry]
	while not _button("MoreButton").disabled:
		_press("MoreButton")
		seen.append(_picker.entry)
	assert_eq(seen, [100, 200, 500, 1000, 2000, 5000, 10000, 20000, 50000] as Array[int])


func test_the_balance_is_the_most_a_player_can_pick() -> void:
	_picker.set_range(MIN_ENTRY, MAX_ENTRY, 230)
	_press("MaxButton")
	assert_eq(_picker.entry, 230)
	assert_true(_button("MoreButton").disabled)
	_press("LessButton")
	assert_eq(_picker.entry, 200, "back to a round amount")


func test_the_entry_only_changes_when_it_no_longer_fits() -> void:
	_picker.set_range(MIN_ENTRY, MAX_ENTRY, 5000)
	_press("MaxButton")
	_picker.set_range(MIN_ENTRY, MAX_ENTRY, 90000)
	assert_eq(_picker.entry, 5000)
	_picker.set_range(MIN_ENTRY, MAX_ENTRY, 700)
	assert_eq(_picker.entry, 700)


func test_a_balance_under_the_minimum_leaves_the_minimum() -> void:
	_picker.set_range(MIN_ENTRY, MAX_ENTRY, 40)
	assert_eq(_picker.entry, MIN_ENTRY)
	assert_true(_button("MaxButton").disabled)


func _button(button_name: String) -> Button:
	return _picker.get_node("%" + button_name)


func _press(button_name: String) -> void:
	_button(button_name).pressed.emit()
