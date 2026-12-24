class_name RoomBoard
extends VBoxContainer
## Who is in a room, and the horse each one has bet on.

const RACER: PackedScene = preload("res://games/horse_race/racer.tscn")

## Six of them fit where a small phone shows the track.
@export var row_height: float = 28.0
@export var horse_radius: float = 11.0


## `players` and `you` are the ones in the view (docs/protocol.md).
func show_players(players: Array, you: int) -> void:
	for row: Node in get_children():
		remove_child(row)
		row.queue_free()
	for index: int in players.size():
		var player: Dictionary = players[index]
		var row: HBoxContainer = HBoxContainer.new()
		row.custom_minimum_size.y = row_height
		row.add_theme_constant_override(&"separation", 8)
		add_child(row)
		_add_horse(row, player["horse"])
		var nickname: Label = _add_label(row, "Tú" if index == you else player["name"])
		nickname.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nickname.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		var note: String = "Manda" if index == 0 else ""
		if player["horse"] == null:
			note = "Sin apostar"
		_add_label(row, note).theme_type_variation = &"MutedLabel"


func _add_horse(row: HBoxContainer, horse: Variant) -> void:
	var place: Control = Control.new()
	place.custom_minimum_size = Vector2.ONE * row_height
	row.add_child(place)
	if horse == null:
		return

	var racer: Racer = RACER.instantiate()
	place.add_child(racer)
	racer.dress(int(horse), RaceMap.HORSE_RADIUS)
	racer.scale = Vector2.ONE * horse_radius / RaceMap.HORSE_RADIUS
	racer.position = Vector2.ONE * row_height / 2.0


func _add_label(row: HBoxContainer, text: String) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)

	return label
