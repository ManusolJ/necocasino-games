class_name CodePad
extends GridContainer
## Where the player types the code of a room. It has its own keys because a game in the browser can't
## open a phone's keyboard, and it takes the ones of a real keyboard too.

signal code_changed(code: String)
## The last digit is in.
signal code_completed(code: String)

const DIGITS: String = "1234567890"
## In a word, because the font in the browser has no symbol for it.
const ERASE: String = "Borrar"

@export_range(1, 10) var length: int = 5
## The smallest a key gets: six of them fit across a small phone.
@export var key_size: Vector2 = Vector2(40.0, 44.0)

var code: String = ""


func _ready() -> void:
	columns = 6
	for digit: String in DIGITS:
		_add_key(digit, _type.bind(digit))
	_add_key(ERASE, erase).add_theme_font_size_override(&"font_size", 12)


func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if not is_visible_in_tree() or not key.pressed:
		return

	if key.keycode == KEY_BACKSPACE:
		erase()
	elif key.unicode > 0 and DIGITS.contains(char(key.unicode)):
		_type(char(key.unicode))


func clear() -> void:
	code = ""
	code_changed.emit(code)


func erase() -> void:
	code = code.left(-1)
	code_changed.emit(code)


## The digits so far, with a gap for each one to come: "4 8 _ _ _".
func describe() -> String:
	return " ".join(code.rpad(length, "_").split(""))


func _type(digit: String) -> void:
	if code.length() == length:
		return

	code += digit
	code_changed.emit(code)
	if code.length() == length:
		code_completed.emit(code)


func _add_key(text: String, on_pressed: Callable) -> Button:
	var key: Button = Button.new()
	key.text = text
	key.custom_minimum_size = key_size
	key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key.pressed.connect(on_pressed)
	add_child(key)

	return key
