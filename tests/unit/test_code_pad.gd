extends TestCase
## The keys for the code of a room.

var _pad: CodePad
var _completed: Array[String] = []


func before_each() -> void:
	_completed = []
	_pad = CodePad.new()
	_pad.code_completed.connect(func(code: String) -> void: _completed.append(code))
	tree.root.add_child(_pad)


func after_each() -> void:
	_pad.free()


func test_a_code_can_start_with_zero_and_is_said_once() -> void:
	_press("0482")
	assert_eq(_pad.describe(), "0 4 8 2 _")
	assert_eq(_completed, [] as Array[String])
	_press("1")
	assert_eq(_completed, ["04821"] as Array[String])
	_press("9")
	assert_eq(_pad.code, "04821")
	assert_eq(_completed.size(), 1)


func test_a_mistake_can_be_taken_back() -> void:
	_pad.erase()
	_press("12")
	(_pad.get_child(CodePad.DIGITS.length()) as Button).pressed.emit()
	_press("3")
	assert_eq(_pad.code, "13")
	_pad.clear()
	assert_eq(_pad.describe(), "_ _ _ _ _")


func test_a_real_keyboard_works_only_while_it_shows() -> void:
	_type(KEY_7, "7")
	_type(KEY_A, "a")
	assert_eq(_pad.code, "7")
	_type(KEY_BACKSPACE, "")
	assert_eq(_pad.code, "")
	_pad.hide()
	_type(KEY_7, "7")
	assert_eq(_pad.code, "")


func _press(keys: String) -> void:
	for key: String in keys:
		for button: Button in _pad.get_children():
			if button.text == key:
				button.pressed.emit()


func _type(keycode: Key, text: String) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = keycode
	event.unicode = text.unicode_at(0) if text else 0
	event.pressed = true
	tree.root.push_input(event)
