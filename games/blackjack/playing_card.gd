@tool
class_name PlayingCard
extends Control
## One card, drawn to fill the node: its rank and suit, or its back.
##
## Rank and suit are in the top left corner, the part that shows when another card covers it. The
## colours are the same in light and dark. A tool script, so the editor draws it too.

## What `face` is for a card lying face down.
const BACK: String = ""
## The corner with the rank and the suit, in card widths.
const CORNER_WIDTH: float = 0.42

## The rank and then the suit, as the API names them: "AS", "10H". `BACK` shows the back.
@export var face: String = BACK:
	set(value):
		face = value
		queue_redraw()

@export_group("Look")
## The picture of each suit, by its letter.
@export var suits: Dictionary[String, Texture2D] = {}
## In the middle of the back.
@export var emblem: Texture2D
@export var paper_color: Color = Color("#fbf6ee")
@export var edge_color: Color = Color("#241a1b")
@export var black_color: Color = Color("#241a1b")
@export var red_color: Color = Color("#b42318")
@export var back_color: Color = Color("#7a2331")
@export var back_line_color: Color = Color("#c4a265")

@export_group("Turn")
## From face down to face up.
@export_range(0.05, 1.0, 0.05) var turn_seconds: float = 0.3


func _draw() -> void:
	var is_back: bool = face == BACK
	_draw_box(Rect2(Vector2.ZERO, size), back_color if is_back else paper_color, edge_color, 1)
	if is_back:
		_draw_back()
	else:
		_draw_face()


## Turns the card to show `new_face`, returning once it lies still.
func turn_to(new_face: String) -> void:
	pivot_offset = size / 2.0
	var tween: Tween = create_tween()
	tween.tween_property(self, "scale:x", 0.0, turn_seconds / 2.0)
	tween.tween_callback(set.bind("face", new_face))
	tween.tween_property(self, "scale:x", 1.0, turn_seconds / 2.0)
	await tween.finished


## How wide a rank is drawn.
func get_rank_width(rank: String) -> float:
	var font_size: int = _get_rank_font_size(rank)

	return get_theme_default_font().get_string_size(
		rank, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size
	).x


## "10" is smaller, to fit where one figure does.
func _get_rank_font_size(rank: String) -> int:
	return roundi(size.y * (0.27 if rank.length() == 1 else 0.22))


func _draw_face() -> void:
	var suit: String = face.right(1)
	var rank: String = face.left(-1)
	var color: Color = red_color if suit in ["H", "D"] else black_color
	var font: Font = get_theme_default_font()
	var column: float = size.x * CORNER_WIDTH
	var left: float = size.x * 0.03
	var baseline: Vector2 = Vector2(left + (column - get_rank_width(rank)) / 2.0, size.y * 0.28)
	draw_string(
		font, baseline, rank, HORIZONTAL_ALIGNMENT_LEFT, -1.0, _get_rank_font_size(rank), color
	)

	var picture: Texture2D = suits.get(suit)
	if picture == null:
		return
	var small: float = size.x * 0.26
	var small_place: Vector2 = Vector2(left + (column - small) / 2.0, size.y * 0.34)
	draw_texture_rect(picture, Rect2(small_place, Vector2(small, small)), false, color)
	var big: float = size.x * 0.56
	var big_place: Vector2 = size - Vector2(big, big) - Vector2.ONE * size.x * 0.09
	draw_texture_rect(picture, Rect2(big_place, Vector2(big, big)), false, color)


func _draw_back() -> void:
	var margin: float = size.x * 0.08
	var frame: Rect2 = Rect2(Vector2.ZERO, size).grow(-margin)
	_draw_box(frame, Color.TRANSPARENT, back_line_color, 1)
	if emblem:
		var width: float = size.x * 0.62
		var place: Vector2 = (size - Vector2(width, width)) / 2.0
		draw_texture_rect(emblem, Rect2(place, Vector2(width, width)), false)


func _draw_box(rect: Rect2, fill: Color, border: Color, border_width: int) -> void:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(roundi(size.x * 0.1))
	draw_style_box(box, rect)
