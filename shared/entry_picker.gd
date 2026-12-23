class_name EntryPicker
extends VBoxContainer
## Lets the player pick how many chips a round costs. − and + move through round amounts (100, 200,
## 500, 1.000…), and Mín and Máx jump to the ends. The game calls `set_range()` on init and
## whenever the balance changes, then reads `entry`.

## The amounts − and + stop at are these, times a power of ten.
const STEP_DIGITS: Array[int] = [1, 2, 5]

## The chips picked, always between the ends of the range.
var entry: int = 0
## Blocks every button, while a round is in play.
var disabled: bool = false:
	set(value):
		disabled = value
		_refresh()

var _min_chips: int = 0
var _max_chips: int = 0

@onready var _amount: Label = %Amount
@onready var _min_button: Button = %MinButton
@onready var _less_button: Button = %LessButton
@onready var _more_button: Button = %MoreButton
@onready var _max_button: Button = %MaxButton


func _ready() -> void:
	_min_button.pressed.connect(func() -> void: _pick(_min_chips))
	_max_button.pressed.connect(func() -> void: _pick(_max_chips))
	_less_button.pressed.connect(func() -> void: _pick(_step_below(entry)))
	_more_button.pressed.connect(func() -> void: _pick(_step_above(entry)))
	_refresh()


## The entry can go from `min_chips` to `max_chips`, or to `balance` if that is less. The amount
## already picked stays if it still fits. A balance under the minimum leaves the minimum showing.
func set_range(min_chips: int, max_chips: int, balance: int) -> void:
	_min_chips = min_chips
	_max_chips = maxi(min_chips, mini(max_chips, balance))
	_pick(entry)


func _pick(chips: int) -> void:
	entry = clampi(chips, _min_chips, _max_chips)
	_refresh()


func _refresh() -> void:
	if not is_node_ready():
		return

	_amount.text = Chips.format(entry)
	_min_button.disabled = disabled or entry == _min_chips
	_less_button.disabled = disabled or entry == _min_chips
	_more_button.disabled = disabled or entry == _max_chips
	_max_button.disabled = disabled or entry == _max_chips


func _step_above(chips: int) -> int:
	var power: int = 1
	while STEP_DIGITS[-1] * power <= chips:
		power *= 10
	for digit: int in STEP_DIGITS:
		if digit * power > chips:
			return digit * power

	return chips


func _step_below(chips: int) -> int:
	var below: int = 0
	var step: int = _step_above(0)
	while step < chips:
		below = step
		step = _step_above(step)

	return below
