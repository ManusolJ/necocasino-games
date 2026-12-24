class_name DevHost
extends HostBackend

## A fake casino page and server, so a game can be built and played with F5.
##
## It answers the same messages, with the same shapes and the same checks, that the real site and
## API would: a fake init, fake rounds, and errors such as "insufficient_chips". Nothing it does
## is real or saved; it starts again with START_CHIPS every run.
##
## Two details keep it honest:
##   - Every answer waits ANSWER_DELAY seconds, so the game's animations already cope with waiting.
##   - Every answer goes through Protocol.encode() and Protocol.decode(), the same JSON round trip
##     WebHost's messages take, so the game sees the same types in the editor as in the browser.
##
## The generic part (chips, round ids, seq, limits, forced errors) is here. The game-specific part
## (what the round's "view" holds, what wins) comes from games/{kind}/{kind}_dev_rules.gd, when it
## exists. That file may define NAME, TYPE and RULES constants for init, and two static functions:
##   open_round(round, input, outcome) -> Dictionary
##   act(round, action, input, outcome) -> Dictionary
## `round` is the round so far, and `outcome` is "win", "loss", or "" to pick one. Both return
## { view, settled, prizeChips (when settled), chargeChips (optional, for a raise or a double) },
## and open_round() can add `stakedChips` when opening costs something else than the entry: 0 for a
## room, which is paid later. They can also return { error } with an error code from
## docs/protocol.md. Without the file, every round settles
## as soon as it opens, paying double or nothing.
##
## The debug overlay drives it through `forced_result` and switch_theme().

const OVERLAY: PackedScene = preload("res://shared/debug_overlay.tscn")
## How long each answer takes, in seconds.
const ANSWER_DELAY: float = 0.6
## The fake balance at the start of each run.
const START_CHIPS: int = 125000
## The entry limits, the same as the proposal for the real API.
const MIN_ENTRY_CHIPS: int = 100
const MAX_ENTRY_CHIPS: int = 50000
## How long an untouched round stays open; only shown in the round's expiresAt.
const ROUND_TIMEOUT_SECONDS: int = 600
## The values of `forced_result` that are outcomes; any other value is an error code.
const OUTCOMES: Array[String] = ["", "win", "loss"]
## The casino's colour tokens, as the real site sends them in init and theme.
const PALETTES := {
	"dark":
	{
		"bg": "#0b1210",
		"surface": "#2a1216",
		"felt": "#5c1a24",
		"content": "#f3ebe6",
		"muted": "#b8a19f",
		"accent": "#c4a265",
		"line": "#ffffff14",
		"success": "#4ade80",
		"danger": "#ff8f8f",
	},
	"light":
	{
		"bg": "#f6f3ea",
		"surface": "#ffffff",
		"felt": "#efdedb",
		"content": "#241a1b",
		"muted": "#6d5a5c",
		"accent": "#735b2c",
		"line": "#00000014",
		"success": "#116e35",
		"danger": "#b42318",
	},
}

## Applies to the next answer only, then resets: "" lets the rules pick, "win" or "loss" forces the
## outcome, and an error code such as "insufficient_chips" makes the request fail with it.
var forced_result := ""

## The fake server's state: the balance, the theme, which game is running, its fake rules, the open
## round ({} when none) and the id the next round will get.
var _chips: int = START_CHIPS
var _theme: String = "dark"
var _kind: String = ""
var _rules: Script
var _round: Dictionary = {}
var _next_round_id: int = 1


func _ready() -> void:
	var overlay: DebugOverlay = OVERLAY.instantiate()
	overlay.result_forced.connect(func(result: String) -> void: forced_result = result)
	overlay.theme_switched.connect(switch_theme)
	# The site only says this in init, so there is no message to imitate.
	overlay.reduced_motion_toggled.connect(func(is_on: bool) -> void: Host.reduced_motion = is_on)
	add_child(overlay)


## Receives a message from Host as the site would, and answers it after ANSWER_DELAY. The `await`
## pauses only this function; the game keeps running meanwhile. "revealed" needs no answer.
func send(message: Dictionary) -> void:
	await get_tree().create_timer(ANSWER_DELAY).timeout
	match message.get("type"):
		"ready":
			_load_game()
			_answer(_init_message())
		"open":
			_answer(_open(message))
		"act":
			_answer(_act(message))


## Switches between dark and light, as the player would in the casino. The answer is deferred to
## the end of the frame, like a real message, so a caller can connect to theme_changed first.
func switch_theme() -> void:
	_theme = "light" if _theme == "dark" else "dark"
	_answer.call_deferred({"type": "theme", "theme": _theme, "palette": PALETTES[_theme]})


## Works out which game is running from its scene, res://games/{kind}/{kind}.tscn, and loads its
## fake rules if it has them. Any other scene runs as "dev_game" with the generic rules.
func _load_game() -> void:
	var scene := get_tree().current_scene
	var path := scene.scene_file_path if scene else ""
	_kind = path.get_file().get_basename() if path.begins_with("res://games/") else "dev_game"
	var rules_path := "res://games/%s/%s_dev_rules.gd" % [_kind, _kind]
	_rules = load(rules_path) if ResourceLoader.exists(rules_path) else null


## The init the real site sends after ready: the game, no open round, the balance and the theme.
func _init_message() -> Dictionary:
	var constants := _rules.get_script_constant_map() if _rules else {}

	return {
		"type": "init",
		"game":
		{
			"kind": _kind,
			"name": constants.get("NAME", _kind.capitalize()),
			"type": constants.get("TYPE", "chance"),
			"minEntryChips": MIN_ENTRY_CHIPS,
			"maxEntryChips": MAX_ENTRY_CHIPS,
			"rules": constants.get("RULES", {}),
		},
		"round": null,
		"chips": _chips,
		"theme": _theme,
		"palette": PALETTES[_theme],
		"reducedMotion": false,
	}


## Answers "open": the game's fake rules and the server's checks, then the entry is charged and the
## round answered.
func _open(message: Dictionary) -> Dictionary:
	var request_id: String = message["requestId"]
	var entry: int = message["entryChips"]
	var outcome := _take_forced_result()
	if not outcome in OUTCOMES:
		return _error(request_id, outcome)
	if not _round.is_empty():
		return _error(request_id, "round_already_open")

	var opened := {
		"id": _next_round_id,
		"game": _kind,
		"state": "open",
		"seq": 0,
		"stakedChips": entry,
		"prizeChips": null,
		"view": {},
		"openedAt": _timestamp(0),
		"expiresAt": _timestamp(ROUND_TIMEOUT_SECONDS),
		"settledAt": null,
	}
	# The rules file's functions are static, so they're called on the script itself with call().
	var result: Dictionary = (
		_rules.call("open_round", opened, message["input"], outcome)
		if _rules
		else _double_or_nothing(entry, outcome)
	)
	if result.has("error"):
		return _error(request_id, result["error"])

	# Going into a room someone else has made, the entry is theirs, and there is nothing to check.
	var is_joining: bool = result.has("stakedChips") and entry == 0
	if not is_joining and (entry < MIN_ENTRY_CHIPS or entry > MAX_ENTRY_CHIPS):
		return _error(request_id, "entry_out_of_range")
	opened["stakedChips"] = result.get("stakedChips", entry)
	if opened["stakedChips"] > _chips:
		return _error(request_id, "insufficient_chips")

	_next_round_id += 1
	_chips -= opened["stakedChips"]
	_round = opened

	return _apply(request_id, result)


## Answers "act": the round must be the open one and the seq current, then the game's fake rules
## decide the move, and any extra charge (a double, a raise) is taken.
func _act(message: Dictionary) -> Dictionary:
	var request_id: String = message["requestId"]
	var outcome := _take_forced_result()
	if not outcome in OUTCOMES:
		return _error(request_id, outcome)
	if _round.is_empty() or _round["id"] != message["roundId"]:
		return _error(request_id, "round_settled")
	if _round["seq"] != message["seq"]:
		return _error(request_id, "round_out_of_sync", _round)

	var result: Dictionary = (
		_rules.call("act", _round, message["action"], message["input"], outcome)
		if _rules
		else _double_or_nothing(_round["stakedChips"], outcome)
	)
	if result.has("error"):
		return _error(request_id, result["error"])

	var charge: int = result.get("chargeChips", 0)
	if charge > _chips:
		return _error(request_id, "insufficient_chips")

	_chips -= charge
	_round["stakedChips"] += charge
	_round["seq"] += 1
	_round["expiresAt"] = _timestamp(ROUND_TIMEOUT_SECONDS)

	return _apply(request_id, result)


## Writes the rules' result into the round. A settled round pays its prize and stops being the open
## one. Returns the "round" message for Host.
func _apply(request_id: String, result: Dictionary) -> Dictionary:
	var current := _round
	current["view"] = result.get("view", {})
	if result.get("settled", false):
		var prize: int = result.get("prizeChips", 0)
		current["state"] = "settled"
		current["prizeChips"] = prize
		current["settledAt"] = _timestamp(0)
		_chips += prize
		_round = {}

	return {"type": "round", "requestId": request_id, "round": current, "chips": _chips}


## The rules for a game without a rules file: settles at once, paying twice the stake or nothing.
func _double_or_nothing(staked: int, outcome: String) -> Dictionary:
	var won := outcome == "win" or (outcome == "" and randf() < 0.5)

	return {"view": {}, "settled": true, "prizeChips": staked * 2 if won else 0}


## An "error" message. `latest` is the round as it stands, for the codes that carry it.
func _error(request_id: String, code: String, latest: Dictionary = {}) -> Dictionary:
	var message := {"type": "error", "requestId": request_id, "code": code}
	if not latest.is_empty():
		message["round"] = latest

	return message


## Reads forced_result and clears it, so it only affects one answer.
func _take_forced_result() -> String:
	var result := forced_result
	forced_result = ""

	return result


## A UTC time like the API's, "2026-10-30T18:05:40Z", `seconds_from_now` from now.
func _timestamp(seconds_from_now: int) -> String:
	var unix := int(Time.get_unix_time_from_system()) + seconds_from_now

	return Time.get_datetime_string_from_unix_time(unix) + "Z"


## Hands an answer to Host through the same JSON round trip a real message takes.
func _answer(message: Dictionary) -> void:
	message_received.emit(Protocol.decode(Protocol.encode(message)))
