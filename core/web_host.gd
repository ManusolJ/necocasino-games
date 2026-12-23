class_name WebHost
extends HostBackend

## Talks to the casino page around the game, in a web build.
##
## The setting: on the casino site, the game is an <iframe>, a web page shown inside another web
## page. The casino page is the iframe's "parent". The two come from different addresses
## (casino.necobotultimus.org and casino-games.necobotultimus.org), so the browser keeps them
## apart: they can't read each other's variables or call each other's functions. The one way to
## talk across that wall is window.postMessage(): one page posts a text message, the other receives
## it as a "message" event.
##
## Two safety rules make that channel trustworthy (docs/protocol.md, "Messages"):
##   - Only post to the casino's exact origin, never to "*". An origin is scheme + host + port,
##     like "https://casino.necobotultimus.org". With an exact origin, the browser drops the
##     message if some other site has framed the game.
##   - Only accept messages whose origin is the casino and whose sender is the parent page.
##     Anything else could be another tab or an attacker's page posting fake answers.
##
## Godot reaches the browser through JavaScriptBridge, which only exists in web builds:
##   - JavaScriptBridge.eval(code) runs a piece of JavaScript in the page.
##   - JavaScriptBridge.get_interface(name) returns a JavaScript object from the page, whose
##     properties and functions GDScript can then use.
##   - JavaScriptBridge.create_callback(callable) wraps a GDScript function so JavaScript can call
##     it. Godot frees the wrapper as soon as nothing references it, so keep it in a variable.
## Only base types (text, numbers) cross the bridge reliably, which is why every message travels
## as a JSON string and Protocol turns it into a Dictionary.

## The pages allowed to embed and talk to the game: production, and the site running locally with
## `npm start`. Not a secret; the games host also refuses to be framed by anyone else.
const SITE_ORIGINS: Array[String] = [
	"https://casino.necobotultimus.org",
	"http://localhost:4200",
]

## The JavaScript side of the channel, installed in the page as window.necocasinoBridge:
##   - origin: the parent page's origin. Chrome and Safari list it in
##     location.ancestorOrigins; Firefox doesn't, so it falls back to the address of the page that
##     opened the iframe (document.referrer). Opened outside any page, it is "".
##   - listen(deliver): calls deliver(text) for each message from the parent page at that origin.
##   - post(text): posts text to the parent page, at that exact origin only.
## The filtering happens in JavaScript because only JavaScript can compare event.source with
## window.parent; on the GDScript side they would be two different wrapper objects.
const BRIDGE_SCRIPT := """
window.necocasinoBridge = {
	origin: window.location.ancestorOrigins && window.location.ancestorOrigins.length
		? window.location.ancestorOrigins[0]
		: (document.referrer ? new URL(document.referrer).origin : ''),
	listen: function (deliver) {
		window.addEventListener('message', function (event) {
			var fromSite = event.origin === window.necocasinoBridge.origin
				&& event.source === window.parent;
			if (fromSite && typeof event.data === 'string') {
				deliver(event.data);
			}
		});
	},
	post: function (text) {
		window.parent.postMessage(text, window.necocasinoBridge.origin);
	}
};
"""

## window.necocasinoBridge, or null when the game isn't inside the casino (then nothing is sent).
var _bridge: JavaScriptObject
## The callback JavaScript calls with each message; kept here so Godot doesn't free it.
var _deliver: JavaScriptObject


func _ready() -> void:
	JavaScriptBridge.eval(BRIDGE_SCRIPT, true)
	var bridge := JavaScriptBridge.get_interface("necocasinoBridge")
	var origin := str(bridge.origin)
	if not origin in SITE_ORIGINS:
		var hint := "Open it through the site (http://localhost:4200 in development) or press F5."
		push_error(
			'WebHost: the page around this game ("%s") isn\'t the casino. %s' % [origin, hint]
		)
		return

	_bridge = bridge
	_deliver = JavaScriptBridge.create_callback(_on_site_message)
	_bridge.listen(_deliver)


## Turns the message into a JSON string and posts it to the casino page.
func send(message: Dictionary) -> void:
	if _bridge == null:
		return

	_bridge.post(Protocol.encode(message))


## Called from JavaScript with one argument, the message's text. Protocol.decode() returns {} for
## anything that isn't a valid message from the site, and that is dropped.
func _on_site_message(args: Array) -> void:
	var message := Protocol.decode(str(args[0]))
	if message.is_empty():
		return

	message_received.emit(message)
