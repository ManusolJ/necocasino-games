extends Node

## The game's only way to the outside world. Registered as the autoload "Host", so any script can
## reach it as `Host` (Project Settings → Globals → Autoload).
##
## Why it exists: a game never talks to the server.
##
## Host doesn't carry the messages itself. It hands them to a backend (see host_backend.gd):
##   - WebHost, in a web build: talks to the casino page.
##   - DevHost, everywhere else (the editor): pretends to be the casino page and the server, so a
##     game can be played with no casino running.
## The game never knows which one is answering; both send the same messages (docs/protocol.md).
##
## How a game uses it:
##   1. In its _ready(), connect to the signals below, then call Host.start().
##   2. Wait for `initialized`. From then on `game`, `chips`, `theme`, `palette` and
##      `current_round` are filled in.
##   3. When the player commits, call open_round(). For games with turns, call
##      act() for each move while the round is open.
##   4. Every request ends with exactly one signal: `round_received` or `request_failed`.
##   5. When the animation showing a round has finished, call revealed().

signal initialized
signal chips_changed(chips: int)
signal request_failed(code: String)
signal round_received(round: Dictionary)
signal theme_changed(theme: String, palette: Dictionary)

## The audio bus every sound ends in, so a game needs no code for the volume.
const MASTER_BUS: int = 0

## This game as the API describes it: kind, name, type, minEntryChips, maxEntryChips, and the
## game's own `rules` (e.g. coin toss's payoutMultiplier).
var game: Dictionary = {}
## Every colour token of the casino ("bg", "accent"…) as a "#rrggbb" string, for the current theme.
var palette: Dictionary = {}
## The latest round the server sent, or {} when there has been none. While its "state" is "open",
## the game can act() on it; when it is "settled", it holds the prize. After a page reload, init
## brings back a round the player left open.
var current_round: Dictionary = {}

## The player's balance, as the server last reported it. READ ONLUY
var chips: int = 0
## "dark" or "light".
var theme: String = "dark"
## The player asked their system for less motion: show results without the long animation.
var reduced_motion: bool = false

var _backend: HostBackend

var _request_count: int = 0
var _pending_request_id: String = ""
var _answered_request_id: String = ""
var _request_prefix: String = "%08x" % randi()


func _ready() -> void:
	_backend = _assign_host()
	_backend.name = "Backend"
	_backend.message_received.connect(_on_message)
	add_child(_backend)


## Tells the site the game is running. The site answers with init, which emits `initialized`.
func start() -> void:
	_backend.send(Protocol.ready_message())


## True while a request waits for its answer. Disable the main button meanwhile.
func is_busy() -> bool:
	return not _pending_request_id.is_empty()


## True when the server has a round of this game open for the player: act() is allowed.
func has_open_round() -> bool:
	return current_round.get("state") == "open"


## Starts a round, paying `entry_chips`. `input` is the game's opening choice, as listed for the
## game in docs/protocol.md (coin toss: {"call": "heads"}). Answers with round_received or
## request_failed. Returns false without sending anything while another request is in flight.
func open_round(entry_chips: int, input: Dictionary = {}) -> bool:
	if is_busy():
		return false

	_pending_request_id = _next_request_id()
	_backend.send(Protocol.open_message(_pending_request_id, entry_chips, input))

	return true


## Makes a move in the open round ("hit", "stand", "finish"…), with its `input` if it needs one.
## Host adds the round's id and its `seq`, the count of moves the server has applied, so the
## server can refuse a move based on an old state. Answers with round_received or request_failed.
## Returns false without sending while another request is in flight, or when no round is open.
func act(action: String, input: Dictionary = {}) -> bool:
	if is_busy() or not has_open_round():
		return false

	_pending_request_id = _next_request_id()
	_backend.send(
		Protocol.act_message(
			_pending_request_id, current_round["id"], current_round["seq"], action, input
		)
	)

	return true


## Call when the animation for the last round_received has finished. The casino holds the new
## balance back until then, so its top bar doesn't give the result away before the coin lands.
func revealed() -> void:
	if _answered_request_id.is_empty():
		return

	_backend.send(Protocol.revealed_message(_answered_request_id))
	_answered_request_id = ""


## Every message from the site arrives here, already checked by Protocol.decode(). The message
## types and their fields are in docs/protocol.md ("From the site").
func _on_message(message: Dictionary) -> void:
	match message["type"]:
		"init":
			game = message["game"]
			current_round = _as_dictionary(message.get("round"))
			chips = message["chips"]
			reduced_motion = message.get("reducedMotion", false)
			_set_theme(message)
			_set_volume(message.get("volume"))
			initialized.emit()
		"round":
			if message["requestId"] == _pending_request_id:
				_pending_request_id = ""
				_answered_request_id = message["requestId"]
			current_round = message["round"]
			chips = message["chips"]
			round_received.emit(current_round)
			chips_changed.emit(chips)
		"error":
			if message["requestId"] == _pending_request_id:
				_pending_request_id = ""
			# Two codes (round_out_of_sync, round_settled) also carry the round as the server has
			# it, so the game can catch up instead of guessing.
			var latest: Dictionary = _as_dictionary(message.get("round"))
			if not latest.is_empty():
				current_round = latest
			request_failed.emit(message["code"])
		"chips":
			chips = message["chips"]
			chips_changed.emit(chips)
		"theme":
			_set_theme(message)
			theme_changed.emit(theme, palette)
		"volume":
			_set_volume(message["volume"])


func _set_theme(message: Dictionary) -> void:
	theme = message.get("theme", "dark")
	palette = _as_dictionary(message.get("palette"))


## From 0 (muted) to 1. A site that doesn't send it in init leaves the sound as it is.
func _set_volume(volume: Variant) -> void:
	if volume is float:
		AudioServer.set_bus_volume_linear(MASTER_BUS, clampf(volume, 0.0, 1.0))


func _next_request_id() -> String:
	_request_count += 1

	return "%s-%04d" % [_request_prefix, _request_count]


## JSON's null arrives as null, not as an empty Dictionary; this turns it into {}.
func _as_dictionary(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}


## A web build talks to the casino page (WebHost); anything else, the editor included, gets the
## fake one (DevHost). A web build opened outside the casino has no page to talk to: WebHost
## reports it in the browser's console and the game never receives init.
func _assign_host() -> HostBackend:
	if OS.has_feature("web"):
		return WebHost.new()

	# Loaded by path, because releases leave DevHost out (export_presets.cfg).
	var dev_host: GDScript = load("res://core/dev_host.gd")

	return dev_host.new()
