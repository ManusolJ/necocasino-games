extends TestCase
## What the cards of blackjack add up to, and how they lie on the table.

var _hand: CardHand


func before_each() -> void:
	_hand = (load("res://games/blackjack/card_hand.tscn") as PackedScene).instantiate()
	tree.root.add_child(_hand)
	_hand.size = Vector2(212, 100)


func after_each() -> void:
	_hand.free()


func test_aces_are_eleven_until_that_is_too_much() -> void:
	assert_eq(CardHand.count(["AS", "6H"]), 17)
	assert_eq(CardHand.count(["AS", "6H", "10C"]), 17)
	assert_eq(CardHand.count(["AS", "AH"]), 12)
	assert_eq(CardHand.count(["AS", "AH", "9D"]), 21)
	assert_eq(CardHand.count(["10S", "JH", "QD"]), 30)


func test_a_card_face_down_does_not_count() -> void:
	assert_eq(CardHand.count(["KS", PlayingCard.BACK]), 10)


func test_an_ace_that_can_be_either_is_read_both_ways() -> void:
	assert_eq(CardHand.describe(["AS", "6H"]), "7 o 17")
	assert_eq(CardHand.describe(["AS", "6H", "10C"]), "17")
	assert_eq(CardHand.describe(["AS", "KH"]), "21")


func test_only_two_cards_make_a_blackjack() -> void:
	assert_true(CardHand.is_blackjack(["AS", "10H"]))
	assert_false(CardHand.is_blackjack(["7S", "7H", "7D"]))


## Eleven cards is the longest hand there can be.
func test_a_long_hand_still_fits() -> void:
	var faces: Array[String] = []
	for index: int in 11:
		faces.append("AS")
	_hand.show_faces(faces)
	var last: Control = _hand.get_child(-1)
	assert_true(last.position.x + last.size.x <= _hand.size.x + 0.01)
	assert_true((_hand.get_node("%Total") as Control).position.x >= -0.01)


func test_a_dealt_card_ends_in_its_place() -> void:
	await _hand.deal("AS", Vector2(300, 300))
	await _hand.deal("10H", Vector2(300, 300))
	var dealt: Vector2 = (_hand.get_child(-1) as Control).position
	assert_eq((_hand.get_child(-1) as Control).rotation, 0.0)
	_hand.show_faces(["AS", "10H"])
	await frames(1)
	assert_eq((_hand.get_child(-1) as Control).position, dealt)


## "10" is the only rank with two figures: it has to fit the corner that stays in sight.
func test_every_rank_fits_the_corner() -> void:
	var card: PlayingCard = CardHand.CARD.instantiate()
	tree.root.add_child(card)
	for rank: String in ["A", "10", "Q", "K"]:
		var width: float = card.get_rank_width(rank)
		assert_true(width > 0.0 and width <= card.size.x * PlayingCard.CORNER_WIDTH, rank)
	card.free()
