extends Node
## Keeps every game in the casino's colours. Registered as the autoload "Palette".
##
## The look is `core/ui_theme.tres`, the project's theme, edited in Godot's theme editor and drawn
## in the dark palette (TOKENS). When the site sends a palette, this swaps each of those colours for
## the site's, in the theme every control already uses. A game follows the player's light or dark
## choice with no code of its own, as long as its nodes take their colours from the theme.

## The project's theme (Project Settings → GUI → Theme). It changes while the game runs.
const UI_THEME: Theme = preload("res://core/ui_theme.tres")
## The colours the theme may use, by the name the site gives them (docs/game-guide.md, "Colours").
## In the theme, a solid one may also be used see-through.
const TOKENS: Dictionary[String, Color] = {
	"bg": Color("#0b1210"),
	"surface": Color("#2a1216"),
	"felt": Color("#5c1a24"),
	"content": Color("#f3ebe6"),
	"muted": Color("#b8a19f"),
	"accent": Color("#c4a265"),
	"line": Color("#ffffff14"),
	"success": Color("#4ade80"),
	"danger": Color("#ff8f8f"),
}

## The theme as it was drawn: every palette is applied to this, never to the last result.
var _drawn: Theme = UI_THEME.duplicate()


func _ready() -> void:
	Host.initialized.connect(func() -> void: _apply(Host.palette))
	Host.theme_changed.connect(func(_theme: String, colors: Dictionary) -> void: _apply(colors))


## A copy of `source` with each token's colour changed to the one `palette` gives it. Colours that
## aren't tokens stay as they are, and so do tokens the palette lacks.
static func recolor(source: Theme, palette: Dictionary) -> Theme:
	var theme: Theme = source.duplicate()
	for type: String in theme.get_color_type_list():
		for item: String in theme.get_color_list(type):
			theme.set_color(item, type, _swap(theme.get_color(item, type), palette))
	for type: String in theme.get_stylebox_type_list():
		for item: String in theme.get_stylebox_list(type):
			var box: StyleBoxFlat = theme.get_stylebox(item, type).duplicate() as StyleBoxFlat
			if box == null:
				continue
			box.bg_color = _swap(box.bg_color, palette)
			box.border_color = _swap(box.border_color, palette)
			theme.set_stylebox(item, type, box)

	return theme


## The name of the token `color` is, or "" when it is none.
static func token_of(color: Color) -> String:
	for token: String in TOKENS:
		var solid: Color = TOKENS[token]
		if solid.a == 1.0:
			solid.a = color.a
		if solid.is_equal_approx(color):
			return token

	return ""


static func _swap(color: Color, palette: Dictionary) -> Color:
	var token: String = token_of(color)
	if not palette.has(token):
		return color

	var swapped: Color = Color.from_string(str(palette[token]), color)
	if TOKENS[token].a == 1.0:
		swapped.a = color.a

	return swapped


func _apply(palette: Dictionary) -> void:
	UI_THEME.merge_with(recolor(_drawn, palette))
