class_name DebugOverlay
extends CanvasLayer
## The buttons that drive DevHost while a game is being built. It only says what was pressed;
## DevHost, which adds it, does the rest. Neither is in a release (export_presets.cfg).

## The next answer has to be this: "win", "loss" or an error code.
signal result_forced(result: String)
## Between dark and light.
signal theme_switched
## The player's system asks for less motion, or no longer does.
signal reduced_motion_toggled(is_on: bool)

@onready var _win: Button = %Win
@onready var _loss: Button = %Loss
@onready var _error: Button = %Error
@onready var _theme: Button = %Theme
@onready var _reduced: Button = %Reduced


func _ready() -> void:
	_win.pressed.connect(func() -> void: result_forced.emit("win"))
	_loss.pressed.connect(func() -> void: result_forced.emit("loss"))
	_error.pressed.connect(func() -> void: result_forced.emit("unavailable"))
	_theme.pressed.connect(func() -> void: theme_switched.emit())
	_reduced.toggled.connect(func(is_on: bool) -> void: reduced_motion_toggled.emit(is_on))
