class_name HorsePicker
extends HBoxContainer
## A button for each horse of a map, to bet on one of them.

signal horse_changed(horse: int)

const RACER: PackedScene = preload("res://games/horse_race/racer.tscn")

## The smallest a button gets: six of them fit across a small phone.
@export var button_size: Vector2 = Vector2(40.0, 48.0)
## Of the horse on each button.
@export var horse_radius: float = 15.0

## The one picked, as a place in `Racer.COLORS`.
var horse: int = 0:
	set(value):
		horse = value
		_refresh()
## Blocks every button, while a round is in play.
var disabled: bool = false:
	set(value):
		disabled = value
		_refresh()


## Shows that many horses. The one already picked stays, if she is one of them.
func offer(count: int) -> void:
	for button: Node in get_children():
		remove_child(button)
		button.queue_free()
	for index: int in count:
		_add_button(index)
	horse = mini(horse, count - 1)


func _add_button(index: int) -> void:
	var button: Button = Button.new()
	button.theme_type_variation = &"ChoiceButton"
	button.toggle_mode = true
	button.custom_minimum_size = button_size
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.tooltip_text = "El %s" % Racer.NAMES[index]
	button.pressed.connect(_pick.bind(index))
	add_child(button)

	var racer: Racer = RACER.instantiate()
	button.add_child(racer)
	racer.dress(index, RaceMap.HORSE_RADIUS)
	racer.scale = Vector2.ONE * horse_radius / RaceMap.HORSE_RADIUS
	button.resized.connect(func() -> void: racer.position = button.size / 2.0)


## Pressing the one already picked must not release her.
func _pick(index: int) -> void:
	var has_changed: bool = index != horse
	horse = index
	if has_changed:
		horse_changed.emit(horse)


func _refresh() -> void:
	for button: Button in get_children():
		button.set_pressed_no_signal(button.get_index() == horse)
		button.disabled = disabled
		button.modulate.a = 0.5 if disabled and not button.button_pressed else 1.0
		var racer: Racer = button.get_child(0)
		racer.pose = Racer.Pose.CHEER if button.button_pressed else Racer.Pose.IDLE
