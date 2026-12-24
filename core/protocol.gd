class_name Protocol

## The messages of docs/protocol.md, in code: builds the game's, and checks and reads the site's.
##
## Every message is a Dictionary with a "type" ("open", "round"…) and the fields that type needs.
## On the way out, encode() adds "v", the protocol version, and turns it into JSON text. On the way
## in, decode() does the reverse and refuses anything that isn't a message the site may send.
##
## No state and no node: these are static functions, called as Protocol.encode(…) from anywhere.
## That is also why this script isn't an autoload.

## The protocol version this build speaks. The site refuses a build that speaks another one, so
## it only changes together with docs/protocol.md and the site.
const VERSION: int = 1
## Whole-number fields in the site's messages. JSON has a single number type, and Godot reads
## every JSON number as a float (125000 arrives as 125000.0), so decode() turns these back into
## ints. A game's own "view" and "rules" are left alone: each game converts its own.
const GAME_INTS: Array[String] = ["minEntryChips", "maxEntryChips"]
const ROUND_INTS: Array[String] = ["id", "seq", "stakedChips", "prizeChips"]
## The message types the site may send; anything else is dropped.
const SITE_TYPES: Array[String] = ["init", "round", "error", "chips", "theme", "volume"]


## "The game is running." The site answers with init.
static func ready_message() -> Dictionary:
	return {"type": "ready"}


## "Open a round, paying entry_chips, with this opening choice."
static func open_message(request_id: String, entry_chips: int, input: Dictionary) -> Dictionary:
	return {
		"type": "open",
		"requestId": request_id,
		"entryChips": entry_chips,
		"input": input,
	}


## "Apply this move to round round_id, which I last saw at this seq."
static func act_message(
	request_id: String, round_id: int, seq: int, action: String, input: Dictionary
) -> Dictionary:
	return {
		"type": "act",
		"requestId": request_id,
		"roundId": round_id,
		"seq": seq,
		"action": action,
		"input": input,
	}


## "The animation for this answer has finished; show the new balance."
static func revealed_message(request_id: String) -> Dictionary:
	return {"type": "revealed", "requestId": request_id}


## Adds the version and returns the message as JSON text, ready to post.
static func encode(message: Dictionary) -> String:
	var versioned: Dictionary = message.duplicate()
	versioned["v"] = VERSION

	return JSON.stringify(versioned)


## Reads JSON text from the site. Returns the message, with its whole numbers as ints, or {} when
## it isn't valid JSON, speaks another version, has an unknown type or lacks a required field.
## Callers drop {} without further checks.
static func decode(text: String) -> Dictionary:
	var json: JSON = JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return {}

	var message: Dictionary = json.data
	var version: Variant = message.get("v")
	if not (version is float and int(version) == VERSION):
		return {}
	if not message.get("type") in SITE_TYPES or not _is_complete(message):
		return {}

	_to_ints(message, ["v", "chips"])
	if message.get("game") is Dictionary:
		_to_ints(message["game"], GAME_INTS)
	if message.get("round") is Dictionary:
		_to_ints(message["round"], ROUND_INTS)

	return message


## Checks the fields Host reads for each type, so Host never trips over a missing one. Numbers are
## still floats at this point; _to_ints() runs after.
static func _is_complete(message: Dictionary) -> bool:
	match message["type"]:
		"init":
			return message.get("game") is Dictionary and message.get("chips") is float
		"round":
			return message.get("requestId") is String and message.get("round") is Dictionary
		"error":
			return message.get("requestId") is String and message.get("code") is String
		"chips":
			return message.get("chips") is float
		"theme":
			return message.get("theme") is String and message.get("palette") is Dictionary
		"volume":
			return message.get("volume") is float

	return false


## Replaces the float values of `keys` in `target` with ints, in place.
static func _to_ints(target: Dictionary, keys: Array) -> void:
	for key: String in keys:
		if target.get(key) is float:
			target[key] = int(target[key])
