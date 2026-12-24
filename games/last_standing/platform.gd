@tool
class_name Platform
extends Control
## The floating platform: tiles in rows and columns, seen from the front and a little above. Tile 0
## is the farthest on the left, and they count along each row. Tap one to pick it.
##
## The node covers the whole scene, sky included. A tool script, so the editor draws it too.

signal tile_picked(tile: int)

@export var columns: int = 4
@export var rows: int = 4

@export_group("Shape")
## The sky over the platform, as part of the height: the heads in the last row need it.
@export_range(0.0, 0.5, 0.01) var sky_part: float = 0.17
## How thick the tiles are, as part of the height.
@export_range(0.0, 0.2, 0.01) var thickness_part: float = 0.06
## Width of the nearest edge next to the height, when there is room for it.
@export_range(0.5, 4.0, 0.05) var max_proportion: float = 1.75
@export_range(0.0, 60.0, 1.0) var side_margin: float = 12.0
## How wide the far edge is next to the near one, and how much more depth the near rows show.
@export_range(0.3, 1.0, 0.01) var far_scale: float = 0.78
@export_range(0.0, 2.0, 0.05) var depth: float = 0.25

@export_group("Colours")
@export var light_tile: Color = Color("#f6e3c5")
@export var dark_tile: Color = Color("#d98a94")
@export var picked_tile: Color = Color("#ffd35c")
@export var hot_tile: Color = Color("#ff4630")
@export var joint: Color = Color("#4a1d33")

@export_group("Movement")
@export_range(0.1, 3.0, 0.1) var drop_seconds: float = 0.5
@export_range(0.0, 10.0, 0.5) var shake_pixels: float = 2.0

## The tile the player is on, or -1.
var picked: int = -1:
	set(value):
		picked = value
		queue_redraw()
## Lit in red, or -1.
var hot: int = -1:
	set(value):
		hot = value
		set_process(hot >= 0)
		queue_redraw()
## Whether a tap picks a tile.
var is_open: bool = false:
	set(value):
		is_open = value
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if is_open else CURSOR_ARROW

## How far down each tile is: 0 in its place, 1 gone.
var _fallen: Dictionary[int, float] = {}


func _ready() -> void:
	set_process(false)


## A hot tile trembles.
func _process(_delta: float) -> void:
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if not is_open or not click or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return

	var tile: int = find_tile(click.position)
	if tile >= 0:
		accept_event()
		tile_picked.emit(tile)


func _draw() -> void:
	for tile: int in columns * rows:
		_draw_tile(tile)


## Leaves only `tiles`, at once.
func set_tiles(tiles: Array[int]) -> void:
	hot = -1
	_fallen.clear()
	for tile: int in columns * rows:
		if tile not in tiles:
			_fallen[tile] = 1.0
	queue_redraw()


func drop(tile: int) -> void:
	hot = -1
	var fall: Tween = create_tween()
	var sink: MethodTweener = fall.tween_method(_sink.bind(tile), 0.0, 1.0, drop_seconds)
	sink.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func get_tiles() -> Array[int]:
	var tiles: Array[int] = []
	for tile: int in columns * rows:
		if tile not in _fallen:
			tiles.append(tile)

	return tiles


## The tile under `point` that is still there, or -1.
func find_tile(point: Vector2) -> int:
	for tile: int in get_tiles():
		if Geometry2D.is_point_in_polygon(point, get_corners(tile)):
			return tile

	return -1


## Clockwise from the far left one.
func get_corners(tile: int) -> PackedVector2Array:
	var column: int = tile % columns
	var row: int = tile / columns

	return PackedVector2Array(
		[
			_project(column, row),
			_project(column + 1, row),
			_project(column + 1, row + 1),
			_project(column, row + 1),
		]
	)


## Where someone stands on `tile`: a little nearer than its middle.
func get_spot(tile: int) -> Vector2:
	var corners: PackedVector2Array = get_corners(tile)

	return (corners[0] + corners[1]).lerp(corners[2] + corners[3], 0.62) / 2.0


func get_tile_width(tile: int) -> float:
	var corners: PackedVector2Array = get_corners(tile)

	return (corners[1].x - corners[0].x + corners[2].x - corners[3].x) / 2.0


## How big things look on `tile`, next to the depth of a tile of the nearest row.
func get_size_on(tile: int) -> float:
	var nearest: int = columns * (rows - 1)
	var near_corners: PackedVector2Array = get_corners(nearest)

	return (near_corners[3].y - near_corners[0].y) * get_tile_width(tile) / get_tile_width(nearest)


func _sink(amount: float, tile: int) -> void:
	_fallen[tile] = amount
	queue_redraw()


## A corner of the grid on the screen.
func _project(column: float, row: float) -> Vector2:
	var down: float = row / rows
	down = down * (1.0 + depth * down) / (1.0 + depth)
	var top: float = size.y * sky_part
	var bottom: float = size.y * (1.0 - thickness_part * 1.5)
	var width: float = minf(size.x - 2.0 * side_margin, size.y * max_proportion)
	width *= lerpf(far_scale, 1.0, down)

	return Vector2(size.x / 2.0 + (column / columns - 0.5) * width, lerpf(top, bottom, down))


func _draw_tile(tile: int) -> void:
	var fallen: float = _fallen.get(tile, 0.0)
	if fallen >= 1.0:
		return

	var move: Vector2 = Vector2(0.0, fallen * size.y * 0.25)
	if tile == hot:
		move += Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * shake_pixels
	var top: PackedVector2Array = get_corners(tile)
	for index: int in top.size():
		top[index] += move

	var color: Color = light_tile if (tile % columns + tile / columns) % 2 == 0 else dark_tile
	if tile == hot:
		color = hot_tile
	elif tile == picked:
		color = picked_tile
	color.a = 1.0 - fallen
	var edge: Color = Color(joint, color.a)
	var down: Vector2 = Vector2(0.0, size.y * thickness_part)
	var side: PackedVector2Array = PackedVector2Array(
		[top[3], top[2], top[2] + down, top[3] + down]
	)
	draw_colored_polygon(side, Color(color.lerp(joint, 0.55), color.a))
	_draw_outline(side, edge)
	draw_colored_polygon(top, color)
	_draw_outline(top, edge)


func _draw_outline(corners: PackedVector2Array, color: Color) -> void:
	corners.append(corners[0])
	draw_polyline(corners, color, 1.5, true)
