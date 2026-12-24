extends Node
## The first scene: opens the game the site asked for in the URL, as in index.html#game=coin_toss.
## In the editor there is no URL, so F5 opens EDITOR_GAME; F6 on a game's own scene works too.

## Change it to the game being built.
const EDITOR_GAME: String = "last_standing"
## Reads the game's name from the page's address.
const GAME_FROM_URL: String = "new URLSearchParams(window.location.hash.slice(1)).get('game') || ''"


func _ready() -> void:
	var kind: String = _requested_game()
	var path: String = "res://games/%s/%s.tscn" % [kind, kind]
	if not kind.is_valid_ascii_identifier() or not ResourceLoader.exists(path):
		push_error('Launcher: there is no game "%s" in this build.' % kind)
		if OS.has_feature("web"):
			JavaScriptBridge.eval("window.necocasinoShell.fail('load')", true)
		return

	get_tree().change_scene_to_file.call_deferred(path)


func _requested_game() -> String:
	if not OS.has_feature("web"):
		return EDITOR_GAME

	return str(JavaScriptBridge.eval(GAME_FROM_URL, true))
