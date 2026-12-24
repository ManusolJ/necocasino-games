class_name GiantNeco
extends Control
## A huge Neco-Arc who pops up over the table when the player gets a blackjack, and goes away on her
## own. She rises from the bottom edge of the node, which hides the rest of her.
##
## Only the picture is hidden while she is away: a container gives no size to a hidden node.

## Her height over the node's.
@export_range(0.2, 1.5, 0.05) var zoom: float = 0.95
@export_range(0.05, 1.0, 0.05) var rise_seconds: float = 0.3
@export_range(0.1, 5.0, 0.1) var stay_seconds: float = 1.3

var _tween: Tween

@onready var _sprite: AnimatedSprite2D = %GiantSprite


func _ready() -> void:
	_sprite.hide()


func pop_up() -> void:
	go_away()
	var frame: Vector2 = _sprite.sprite_frames.get_frame_texture(_sprite.animation, 0).get_size()
	var height: float = size.y * zoom
	_sprite.scale = Vector2.ONE * height / frame.y
	_sprite.position = Vector2(size.x / 2.0, size.y + height / 2.0)
	_sprite.play()
	_sprite.show()

	_tween = create_tween()
	var rise: PropertyTweener = _tween.tween_property(
		_sprite, "position:y", size.y - height / 2.0, rise_seconds
	)
	rise.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(stay_seconds)
	_tween.tween_property(_sprite, "position:y", size.y + height / 2.0, rise_seconds)
	_tween.tween_callback(go_away)


func go_away() -> void:
	if _tween:
		_tween.kill()
	_sprite.stop()
	_sprite.hide()
