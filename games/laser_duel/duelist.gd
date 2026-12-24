class_name Duelist
extends Contestant
## One of the two in the duel: a Contestant with charges over her head, a shield and an aura.

## Arms crossed and red eyes. She shoots like this.
const GLARE: StringName = &"glare"
const FOCUS: StringName = &"flap"
const SMUG: StringName = &"shrug"
const ZAPPED: StringName = &"zap"

## From her feet, in pixels of her picture, when she looks right.
const EYES: Vector2 = Vector2(7.5, -30.0)
const CHEST: Vector2 = Vector2(0.0, -22.0)

@onready var _charges: ChargeMeter = %ChargeMeter
@onready var _shield: Shield = %Shield
@onready var _aura: Aura = %Aura


## Everything over and around her follows her size, which can change at any moment.
func _process(delta: float) -> void:
	super(delta)
	_charges.position.y = -HEIGHT * zoom - 30.0
	_shield.position = CHEST * zoom
	_shield.scale = Vector2(zoom, zoom)
	_aura.position = CHEST * zoom
	_aura.scale = Vector2(zoom, zoom)


## The rival's things have to follow her too.
func dress(is_player: bool, hair: Color, nickname: String) -> void:
	super(is_player, hair, nickname)
	set_process(true)


func set_max_charges(count: int) -> void:
	_charges.most = count


func set_charges(count: int) -> void:
	_charges.count = count


## Does her part of the turn, as the view names it. Anything but charging or covering is a shot.
func pose(move: String) -> void:
	match move:
		"charge":
			set_mood(FOCUS)
			_aura.visible = is_animated
		"cover":
			set_mood(SMUG)
			_shield.open(is_animated)
		_:
			set_mood(GLARE)


## No shield, no aura, and back to breathing.
func rest() -> void:
	_shield.close(is_animated)
	_aura.hide()
	_charges.show()
	set_mood(IDLE)


## A laser on her shield.
func take_it() -> void:
	_shield.flash()


## A laser on her. If she was covered, it went through.
func get_zapped() -> void:
	_shield.break_up()
	_aura.hide()
	set_mood(ZAPPED)


func fall(fate: StringName, room: Vector2) -> void:
	_charges.hide()
	super(fate, room)


func get_eyes() -> Vector2:
	return position + EYES * Vector2(_get_side(), 1.0) * zoom


func get_chest() -> Vector2:
	return position + CHEST * zoom


## Where a laser at the height of her eyes meets the shield.
func get_shield_edge() -> Vector2:
	return get_chest() + Vector2(_get_side() * Shield.RADIUS, EYES.y - CHEST.y) * zoom


func _get_side() -> float:
	return -1.0 if looks_left else 1.0
