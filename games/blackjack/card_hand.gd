class_name CardHand
extends Control
## A row of cards, whose they are and what they add up to. The cards overlap as much as they need to
## fit the node, which also sets their size.

## The most a hand can be worth.
const BLACKJACK: int = 21
const CARD: PackedScene = preload("res://games/blackjack/playing_card.tscn")

## Whose cards they are, as the player reads it.
@export var player_name: String = ""

@export_group("Look")
## A card's width over its height.
@export_range(0.5, 1.0, 0.01) var card_ratio: float = 0.7
## From one card to the next, in card widths, while there is room.
@export_range(0.1, 1.2, 0.01) var card_step: float = 0.6
## Between the total and the first card.
@export var total_gap: float = 8.0
## For the name and the total, beside the cards.
@export var side_width: float = 60.0

@export_group("Deal")
## From the dealer to the table.
@export_range(0.05, 1.0, 0.05) var deal_seconds: float = 0.25
## How tilted a card leaves the dealer, in radians.
@export_range(0.0, 3.0, 0.1) var deal_tilt: float = 0.8

var _cards: Array[PlayingCard] = []

@onready var _name: Label = %NameLabel
@onready var _total: Panel = %Total
@onready var _total_label: Label = %TotalLabel


func _ready() -> void:
	_name.text = player_name
	resized.connect(_refresh)
	_refresh()


## What some cards add up to: aces are 11, or 1 when 11 is too much. Cards face down don't count.
static func count(faces: Array[String]) -> int:
	var low: int = _count_low(faces)

	return low + 10 if _is_soft(faces) else low


## The best hand: 21 with the first two cards.
static func is_blackjack(faces: Array[String]) -> bool:
	return faces.size() == 2 and count(faces) == BLACKJACK


## The total as the player reads it: "7 o 17" while an ace can still be either.
static func describe(faces: Array[String]) -> String:
	var total: int = count(faces)
	if _is_soft(faces) and total < BLACKJACK:
		return "%d o %d" % [total - 10, total]

	return str(total)


func get_faces() -> Array[String]:
	var faces: Array[String] = []
	for card: PlayingCard in _cards:
		faces.append(card.face)

	return faces


## Puts these cards on the table at once, instead of the ones there.
func show_faces(faces: Array[String]) -> void:
	clear()
	for face: String in faces:
		_add(face)
	_refresh()


func clear() -> void:
	for card: PlayingCard in _cards:
		card.queue_free()
	_cards.clear()
	_refresh()


## Brings a card from `origin`, a place on the screen, and returns once it is on the table.
func deal(face: String, origin: Vector2) -> void:
	var card: PlayingCard = _add(face)
	card.size = _get_card_size()
	card.pivot_offset = card.size / 2.0
	card.position = get_global_transform().affine_inverse() * origin - card.pivot_offset
	card.rotation = -deal_tilt

	var tween: Tween = create_tween().set_parallel()
	tween.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for index: int in _cards.size():
		tween.tween_property(_cards[index], "position", _get_place(index), deal_seconds)
	tween.tween_property(card, "rotation", 0.0, deal_seconds)
	tween.tween_property(_total, "position", _get_total_place(), deal_seconds)
	await tween.finished
	_refresh()


## Turns the last card, which was face down, and returns once it shows `face`.
func reveal(face: String) -> void:
	await _cards[-1].turn_to(face)
	_refresh()


static func _count_low(faces: Array[String]) -> int:
	var low: int = 0
	for face: String in faces:
		var rank: String = face.left(-1)
		if rank == "A":
			low += 1
		elif rank in ["J", "Q", "K"]:
			low += 10
		else:
			low += rank.to_int()

	return low


## Whether an ace counts 11.
static func _is_soft(faces: Array[String]) -> bool:
	var has_ace: bool = faces.any(func(face: String) -> bool: return face.begins_with("A"))

	return has_ace and _count_low(faces) + 10 <= BLACKJACK


func _add(face: String) -> PlayingCard:
	var card: PlayingCard = CARD.instantiate()
	card.face = face
	_cards.append(card)
	add_child(card)

	return card


func _get_card_size() -> Vector2:
	return Vector2(size.y * card_ratio, size.y)


func _get_step() -> float:
	var width: float = _get_card_size().x
	var room: float = size.x - side_width - total_gap - width

	return minf(width * card_step, room / maxi(_cards.size() - 1, 1))


## The left end of it all: the total and the cards are centred together.
func _get_start() -> float:
	var cards_width: float = _get_card_size().x + _get_step() * (_cards.size() - 1)

	return (size.x - side_width - total_gap - cards_width) / 2.0


func _get_place(index: int) -> Vector2:
	return Vector2(_get_start() + side_width + total_gap + _get_step() * index, 0.0)


func _get_total_place() -> Vector2:
	var left: float = _get_start() + (side_width - _total.size.x) / 2.0

	return Vector2(left, (size.y - _total.size.y + _name.size.y) / 2.0)


func _refresh() -> void:
	if not is_node_ready():
		return

	for index: int in _cards.size():
		_cards[index].size = _get_card_size()
		_cards[index].position = _get_place(index)
	var total: int = count(get_faces())
	_total.visible = total > 0
	_total_label.text = str(total)
	_total.position = _get_total_place()
