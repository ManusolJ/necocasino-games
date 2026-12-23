class_name HostBackend extends Node

## The shape WebHost and DevHost share, so Host can use either without knowing which.
##
## A backend only carries messages: send() takes one from Host towards the site, and
## message_received hands Host one that came back. Messages are Dictionaries shaped as in
## docs/protocol.md. Everything else (request ids, the open round, signals for the game) lives in
## Host, once, so the editor and the browser run the same game code.

## A message from the site, already checked by Protocol.decode().
signal message_received(message: Dictionary)


## Sends one of the game's messages (built by Protocol) to the site. Each backend replaces this.
func send(_message: Dictionary) -> void:
	pass
