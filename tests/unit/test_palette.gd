extends TestCase
## The shared theme follows the player's light or dark choice.

const LIGHT: Dictionary = DevHost.PALETTES["light"]


## A colour that isn't a token would stay the same in light mode. White is an icon's own colours.
func test_every_colour_in_the_theme_is_a_token() -> void:
	var theme: Theme = Palette.UI_THEME
	for type: String in theme.get_color_type_list():
		for item: String in theme.get_color_list(type):
			if not item.begins_with("icon_"):
				_check_token(theme.get_color(item, type), "%s/%s" % [type, item])
	for type: String in theme.get_stylebox_type_list():
		for item: String in theme.get_stylebox_list(type):
			var box: StyleBoxFlat = theme.get_stylebox(item, type)
			_check_token(box.bg_color, "%s/%s fill" % [type, item])
			if box.border_width_top > 0:
				_check_token(box.border_color, "%s/%s border" % [type, item])


func test_recolouring_swaps_the_tokens_and_keeps_their_strength() -> void:
	var theme: Theme = Palette.recolor(Palette.UI_THEME, LIGHT)
	assert_eq(theme.get_color("font_color", "WinLabel").to_html(false), "116e35")
	var primary: StyleBoxFlat = theme.get_stylebox("normal", "PrimaryButton")
	assert_eq(primary.bg_color.to_html(), "735b2cff")
	var hover: StyleBoxFlat = theme.get_stylebox("hover", "PrimaryButton")
	assert_eq(hover.bg_color.to_html(), "735b2ce6", "see-through, as in the theme")
	var panel: StyleBoxFlat = theme.get_stylebox("panel", "ControlsPanel")
	assert_eq(panel.border_color.to_html(), "00000014", "line brings its own strength")


## Recolouring twice, from dark to light and back, has to start from the same theme.
func test_recolouring_leaves_the_theme_itself_alone() -> void:
	Palette.recolor(Palette.UI_THEME, LIGHT)
	var primary: StyleBoxFlat = Palette.UI_THEME.get_stylebox("normal", "PrimaryButton")
	assert_eq(primary.bg_color.to_html(false), "c4a265")


## Wherever a control is, also under a node that doesn't pass a theme on, as a CanvasLayer.
func test_controls_everywhere_follow_the_player() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	var label: Label = Label.new()
	layer.add_child(label)
	tree.root.add_child(layer)
	Host.theme_changed.emit("light", LIGHT)
	assert_eq(label.get_theme_color("font_color").to_html(false), "241a1b")
	Host.theme_changed.emit("dark", DevHost.PALETTES["dark"])
	assert_eq(label.get_theme_color("font_color").to_html(false), "f3ebe6")
	layer.free()


## The theme is drawn in these colours, and DevHost sends them as the site would.
func test_the_dark_palette_is_the_one_the_theme_is_drawn_in() -> void:
	var dark: Dictionary = DevHost.PALETTES["dark"]
	assert_eq(dark.size(), Palette.TOKENS.size())
	for token: String in Palette.TOKENS:
		assert_eq(Color.from_string(dark[token], Color.BLACK), Palette.TOKENS[token], token)


func _check_token(color: Color, where: String) -> void:
	if color.a > 0.0:
		assert_true(Palette.token_of(color) != "", "%s is %s" % [where, color.to_html()])
