# Making a game, step by step

This guide builds a small game from nothing: **Par o impar**. The player calls odd or even, and the
server rolls a die. Follow it once, and your own game is the same steps with other pieces.

It is for games that settle as soon as you play: pick, pay, see the result. For games with decisions
during the round (blackjack, mines), read this first and then
[Games with turns](how-it-works.md#games-with-turns).

You need Godot 4.8 and this project open in it. You don't need the casino, the API or any chips.

**The steps**

1. [Decide what the game and the server say to each other](#1-decide-what-they-say)
2. [Write the fake server](#2-write-the-fake-server)
3. [Build the scene](#3-build-the-scene)
4. [Write the script](#4-write-the-script)
5. [Play it](#5-play-it)
6. [Write its test](#6-write-its-test)
7. [Draw its card](#7-draw-its-card)
8. [Make it real](#8-make-it-real)
9. [Publish it](#9-publish-it)

---

## 1. Decide what they say

The game never decides a result. It sends the player's choice, and the server answers with what
happened. So the first step is writing down three small things:

|                                                                  | For Par o impar                 |
| ---------------------------------------------------------------- | ------------------------------- |
| **Kind**: its id, in snake_case. It names every file and folder. | `odd_even`                      |
| **Input**: what the player chose.                                | `{ "pick": "odd" }` or `"even"` |
| **View**: what the server drew, all the game needs to show it.   | `{ "pick": "odd", "roll": 5 }`  |

Also decide its **rules**: the numbers the game shows, such as `{ "payoutMultiplier": 1.95 }`. They come
from the server too, so changing the odds never means changing the game.

Then check the odds: what a win pays, times how often it happens, has to stay a little under 100 %.
Here, 1.95 × 50 % = 97.5 %, so the casino keeps 2.5 %. If the options pay differently, check each one,
and remember that their chances add up to 100 %: 60 % at ×1.62, 30 % at ×3.25 and 10 % at ×9.75 keep
about 2.5 % each. Use two decimals at most.

Add a row with the input and the view to the table in [protocol.md](protocol.md#open-act-and-round).

## 2. Write the fake server

In the editor there is no server. `DevHost` plays its part, and this file, the **dev rules**, tells it
how your game works. In the FileSystem dock, make the folder `games/odd_even/` and in it the script
`odd_even_dev_rules.gd`:

```gdscript
extends RefCounted
## The fake server's side of odd or even, for DevHost (core/dev_host.gd). Pays like the API.

## What a win gives back, entry included, as a percentage of the entry.
const PAYOUT_PERCENT: int = 195
## What init says about the game.
const NAME: String = "Par o impar"
const TYPE: String = "chance"
const RULES: Dictionary = {"payoutMultiplier": PAYOUT_PERCENT / 100.0}


static func open_round(round_so_far: Dictionary, input: Dictionary, outcome: String) -> Dictionary:
	var picked_odd: bool = input["pick"] == "odd"
	var roll: int = randi_range(1, 6)
	# The debug overlay can ask for a win or a loss: the next number has the other parity.
	if outcome and (roll % 2 == 1) != (picked_odd == (outcome == "win")):
		roll = roll % 6 + 1

	var staked: int = round_so_far["stakedChips"]
	var has_won: bool = (roll % 2 == 1) == picked_odd

	return {
		"view": {"pick": input["pick"], "roll": roll},
		"settled": true,
		"prizeChips": staked * PAYOUT_PERCENT / 100 if has_won else 0,
	}
```

- `NAME`, `TYPE` and `RULES` are what the game is told when it opens.
- `outcome` is `"win"` or `"loss"` when you force one with the debug buttons, and `""` otherwise.
- `prizeChips` counts the entry too: a win of 1.95 times on 100 chips is `195`. A loss is `0`.
- The name has to be exactly `{kind}_dev_rules.gd`, or `DevHost` won't find it.

## 3. Build the scene

You start from a scene that already has the table, the messages, the entry picker and the play
button. You add the two things that are yours: what is on the **stage**, and the player's **choices**.

1. **Scene → New Inherited Scene…** and pick `shared/one_step_game.tscn`. The yellowish nodes are the
   inherited ones: you can fill them in, but not delete them.
2. Rename the top node to `OddEven` (your kind in PascalCase) and save the scene as
   `games/odd_even/odd_even.tscn`.
3. **The stage.** Under `Column/Stage`, add a `CenterContainer`, and in it a `Label` called `Number`:
   - **Text**: `?`
   - **Theme Overrides → Font Sizes → Font Size**: `96`
4. **The choices.** They have to fit in one row with short texts: on the smallest phone there are
   about 328×60 px for them. Under `Column/Panel/Controls`, add an `HBoxContainer` called `Picks` and drag it to
   the top of `Controls`. Set its **Container Sizing** to horizontal **Fill** and **Expand**, and
   vertical **Shrink End**.
5. In `Picks`, add two `Button`s, `Odd` and `Even`. For both:
   - **Text**: `Impar` and `Par`
   - **Toggle Mode**: on
   - **Custom Minimum Size**: `y` = `48`
   - **Container Sizing**: horizontal **Fill** and **Expand**
   - **Theme → Type Variation**: `ChoiceButton`. That gives them the casino's look, in light and dark.
   - **Button Group**: on `Odd`, click the empty field and choose **ButtonGroup** under **New**. Then
     choose **Copy** in that same menu, and **Paste** in the one on `Even`. Sharing the group is what
     makes one button release the other.
6. On `Odd`, turn **Button Pressed** on: something has to be picked from the start.
7. Right-click `Number`, `Odd` and `Even`, and turn on **Access as Unique Name**. A `%` appears next to
   them, and the script can find them wherever they are.

Your tree now looks like this; the nodes in bold are new:

- OddEven
  - Table
  - Column
    - Stage
      - **CenterContainer**
        - **Number** `%`
    - Message (Title, Detail)
    - Panel
      - Controls
        - **Picks**
          - **Odd** `%`
          - **Even** `%`
        - EntryPicker
        - PlayButton
  - WinSound

## 4. Write the script

Select `OddEven`, attach a new script at `games/odd_even/odd_even.gd`, and put this in it:

```gdscript
extends OneStepGame
## Par o impar: pick one, and the server rolls a die from 1 to 6.

## The choice, as the API names it.
const ODD: String = "odd"
const EVEN: String = "even"

## The number keeps changing at least this long, because the server usually answers at once.
@export_range(0.1, 3.0, 0.1) var spin_seconds: float = 0.8

@onready var _number: Label = %Number
@onready var _odd: Button = %Odd
@onready var _even: Button = %Even


func _ready() -> void:
	set_process(false)
	super()


## Only for show: the server has the real number.
func _process(_delta: float) -> void:
	_number.text = str(randi_range(1, 6))


func _prepare() -> void:
	_number.text = "?"


func _invite() -> void:
	var multiplier: float = Host.game["rules"]["payoutMultiplier"]
	var pays: String = Chips.describe_multiplier(roundi(multiplier * 100.0))
	_say("¿Par o impar?", "Si aciertas, %s" % pays)


func _get_choice() -> Dictionary:
	return {"pick": ODD if _odd.button_pressed else EVEN}


func _set_choice_disabled(is_disabled: bool) -> void:
	_odd.disabled = is_disabled
	_even.disabled = is_disabled


func _start(is_animated: bool) -> void:
	_say("¡Ahí va!", "Has elegido impar" if _odd.button_pressed else "Has elegido par")
	_number.text = "?"
	set_process(is_animated)


func _land(view: Dictionary, is_animated: bool) -> void:
	if is_animated:
		await get_tree().create_timer(spin_seconds).timeout
	set_process(false)
	_number.text = str(int(view["roll"]))


func _cancel() -> void:
	set_process(false)
	_number.text = "?"


func _name_outcome(view: Dictionary) -> String:
	return str(int(view["roll"]))
```

Save it, select `OddEven` again and set **Play Text** to `Tirar` in the inspector.

You only wrote what is special about this game. `OneStepGame` calls each function at the right moment:

| Function                   | When it runs                                                                       | What it does here                            |
| -------------------------- | ---------------------------------------------------------------------------------- | -------------------------------------------- |
| `_prepare()`               | Once, when the game opens                                                          | Puts `?` on the stage                        |
| `_invite()`                | When the game opens, and after a refusal. After a round the result stays on screen | Says what to do and what it pays             |
| `_get_choice()`            | When the player pays                                                               | Returns the **input** from step 1            |
| `_set_choice_disabled(is)` | When a round starts and ends                                                       | Blocks and frees your buttons                |
| `_start(is_animated)`      | Right after paying, with no result yet                                             | Starts an animation that could go on forever |
| `_land(view, is_animated)` | When the server answers                                                            | Ends on the real number, from the **view**   |
| `_cancel()`                | When the server refuses                                                            | Puts the stage back as it was                |
| `_name_outcome(view)`      | For the result message                                                             | Completes "Ha salido…"                       |

Three things to get right in every game:

- **`_start()` doesn't know the result.** It has to look good for as long as the server takes.
- **`_land()` returns when the result is on screen.** `OneStepGame` waits for it before showing the
  prize, so `await` your animation there, and make sure it always ends.
- **`is_animated` is false when the player asked for less motion.** Show the result at once. The answer
  still takes a moment, so clear the last result in `_start()`, or it looks like the new one.

And three that depend on your game:

- If you add your own `_ready()`, call `super()` in it, as here.
- If the choice changes what a win pays, call `_invite()` yourself when the choice changes, or the
  message keeps the old number. `_change_bet()` in `games/dice/dice.gd` does it.
- If something has to spin and then stop on the result, start from `games/coin_toss/coin.gd`. `toss()`
  spins it with no end, `land_on()` slows it down onto the result, and it emits `landed` when it
  stops, which is what `_land()` waits for.

## 5. Play it

Press **F6** with your scene open. You play with 125,000 fake chips. The game doesn't show the balance,
because in the casino the site does.

The small buttons in the corner only exist in the editor. Try all of them:

| Button        | What to check                                                              |
| ------------- | -------------------------------------------------------------------------- |
| **Win, Loss** | The next round ends that way, and the message matches what is on the stage |
| **Error**     | The next round is refused: everything goes back, and you can play again    |
| **Theme**     | Light and dark both read well                                              |
| **Reduced**   | The next round shows its result with no animation                          |

Then make the window as small and as wide as you can. The smallest a phone gives is 360×500.

[game-guide.md](game-guide.md) has the rules on sizes, colours and texts.

## 6. Write its test

Create `tests/unit/test_odd_even.gd`. It opens the real scene and plays it against `DevHost`:

```gdscript
extends TestCase
## Odd or even, played against DevHost as in the editor.

const SCENE: String = "res://games/odd_even/odd_even.tscn"
## DevHost answers in 0.6 s, and the number spins for a moment more.
const UNTIL_SHOWN: int = 120

var _game: Control
var _dev_host: DevHost
var _runner: Node


func before_each() -> void:
	_runner = tree.current_scene
	_dev_host = Host.get_node("Backend")
	_dev_host.set("_chips", DevHost.START_CHIPS)
	_game = (load(SCENE) as PackedScene).instantiate()
	tree.root.add_child(_game)
	# DevHost works out which game is running from the current scene.
	tree.current_scene = _game
	await frames(40)


func after_each() -> void:
	tree.current_scene = _runner
	_game.free()


func test_the_pick_reaches_the_server_and_its_number_shows() -> void:
	(_game.get_node("%Even") as Button).button_pressed = true
	_dev_host.forced_result = "win"
	(_game.get_node("%PlayButton") as Button).pressed.emit()
	await frames(UNTIL_SHOWN)
	assert_eq(Host.current_round["view"]["pick"], "even")
	assert_eq(_text("Number"), "%d" % Host.current_round["view"]["roll"])
	assert_eq(_text("Detail"), "Te llevas 195 fichas")


func test_a_refusal_stops_the_number() -> void:
	_dev_host.forced_result = "unavailable"
	(_game.get_node("%PlayButton") as Button).pressed.emit()
	await frames(UNTIL_SHOWN)
	assert_eq(_text("Number"), "?")


func _text(label_name: String) -> String:
	return (_game.get_node("%" + label_name) as Label).text
```

Run every test from the project's folder, in Git Bash on Windows, with the path to your Godot 4.8:

```bash
GODOT=/path/to/Godot sh tools/run_tests.sh
```

It prints a lot while it imports the project. The line that counts is the one like
`38 tests, 0 failure(s)`: each failure is listed above it, starting with `FAIL`. Warnings after that line,
about leaked instances or resources still in use, are Godot closing.

Leave out what `OneStepGame` already does (charging once, holding the result until it lands): the coin
toss tests it for everyone. To know a test is worth having, break the game on purpose and see it fail.

## 7. Draw its card

Put an `art.svg` in the game's folder: 320×180, transparent, with nothing important in the bottom 44 px.
Copy `games/dice/art.svg` to start from. More in [Card art](game-guide.md#card-art).

Then select it in the FileSystem dock and, in the **Import** dock, choose **Skip File (not exported)** and
press **Reimport**. Only the casino's site uses it.

## 8. Make it real

Until now the server was fake. The real rules live in the
[API's repo](https://github.com/ManusolJ/api-necocasino), and take two new files there: the
rules and their test. The site's code needs no change.

**The rules.** Copy
[`CoinTossRules.java`](https://github.com/ManusolJ/api-necocasino/blob/main/src/main/java/com/necocasino/games/CoinTossRules.java)
to `OddEvenRules.java` and change what is different:

- The class and its constructor are called `OddEvenRules`.
- `HEADS` and `TAILS` become `ODD = "odd"` and `EVEN = "even"`, and `readCall()` goes: `open()` checks the
  input here.
- `kind()` returns `"odd_even"`.
- `describe()` returns the same **rules** as your `RULES`.
- `open()` checks the **input**, draws with `random`, and returns the **view** and the prize:

```java
@Override
public GameStep open(int entryChips, ObjectNode input) {
    String pick = input.path("pick").asString("");

    if (input.size() != 1 || !(pick.equals(ODD) || pick.equals(EVEN))) {
        throw new ApiException(ErrorCode.INVALID_INPUT);
    }

    int roll = random.nextInt(1, 7);
    boolean won = pick.equals(roll % 2 == 1 ? ODD : EVEN);

    return new GameStep(
        JsonNodeFactory.instance.objectNode().put("pick", pick).put("roll", roll),
        0,
        won ? prize(entryChips) : 0);
}
```

The `0` is what the move charges on top of the entry: nothing here.

**Their test.** Copy
[`CoinTossRulesTest.java`](https://github.com/ManusolJ/api-necocasino/blob/main/src/test/java/com/necocasino/games/CoinTossRulesTest.java)
to `OddEvenRulesTest.java`: what a win pays, and the inputs it refuses. Then run these two, the same
checks that run before a release. The second needs Docker running.

```bash
./mvnw spotless:apply
./mvnw verify
```

**Its place in the casino.** The name, the texts, the risk and the entry limits aren't code. Once the API
with your rules is running, an admin opens **Administrar juegos** in the site's user menu, where the game
waits under **Por añadir**. It starts hidden from players, so you can open it and try it first.

Don't write a migration for this: if the game was already added by hand, it stops the API from starting.

**Try the two together** before publishing: [Running a game with the site](#running-a-game-with-the-site).

## 9. Publish it

1. **This repo first.** Merge into `main`, and wait until its run in the **Actions** tab is green: that
   run is what publishes the games. Nobody sees yours yet.
2. **Then the API**, a minute later, with the rules.
3. **Then add the game** in **Administrar juegos**, still hidden. Open it, play a few rounds, and turn
   **Oculto** off. That is when players see it.

Don't turn **Oculto** off before the first step has finished, or players would open a game that isn't there.

**Before you merge**

- [ ] Win, loss, error, light, dark and reduced motion all look right.
- [ ] It works at 360×500 and on a wide window.
- [ ] Its test is written, and all of them pass.
- [ ] `gdformat games tests` has been run (see the [README](../README.md#working-together)).
- [ ] The dev rules and the API's rules say the same: input, view, multiplier.
- [ ] It has its `art.svg`.
- [ ] Its input and view are in [protocol.md](protocol.md).

---

## Running a game with the site

You need Python 3, and Godot's web export template. Install the template once:
**Editor → Manage Export Templates…**, tick **Web Single-Threaded** and press **Install Selected Templates**.

1. Export: **Project → Export… → Web → Export Project**, to `build/index.html`, with **Export With Debug**
   off.
2. Serve that folder, from the project's folder: `python -m http.server 8060 --directory build`
   (`python3` on macOS and Linux).
3. Start the API and the casino's site, if they aren't running yet:
   [the site's README](https://github.com/ManusolJ/necocasino#running-it-locally) explains how.
4. Open the game: `http://localhost:4200/games/dice`, for example. For your own game, use the copy of the
   API with your rules in it, put your Discord id in its `CASINO_ADMIN_IDS`, and add the game in
   **Administrar juegos**. The local database is new on every start, so you have to add it again each time.

The game's card has no picture here. Only the published version has it.

If the page doesn't load your game, close Godot: its own browser preview uses the same port.

## When something goes wrong

| What you see                                                                       | Why, and what to do                                                                                                                                               |
| ---------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `Class "…" must implement "OneStepGame._cancel()"`                                 | A function from the table in step 4 is missing.                                                                                                                   |
| `Node not found: "%Number"`                                                        | Turn on **Access as Unique Name** on that node, or check its name.                                                                                                |
| `Variable "…" has no static type`                                                  | Every variable needs its type: `var roll: int = 5`.                                                                                                               |
| `Invalid access to property or key 'payoutMultiplier'`, and the game never appears | `DevHost` didn't find your dev rules, or their `RULES` has no such name. The file is `games/{kind}/{kind}_dev_rules.gd` and the scene `games/{kind}/{kind}.tscn`. |
| `Invalid access to property or key 'roll'` or `'pick'`                             | The view (`roll`) or the input (`pick`) has no such name. Compare your script with your dev rules.                                                                |
| The result never shows and the buttons stay blocked                                | If the Debugger shows a red error, fix that first: one in the dev rules looks like this. If not, `_land()` never finished: what it awaits has to end every time.  |
| A number shows as `5.0`                                                            | Numbers inside `view` and `rules` arrive with decimals. Use `int(view["roll"])`.                                                                                  |
| A test says `… is e6de80ff`                                                        | The shared theme has a colour that isn't one of the [palette's](game-guide.md#colours), so it wouldn't change in light mode.                                      |
| An SVG has lost its text                                                           | Godot doesn't draw text in an SVG. Turn it into paths in your drawing program, or export a PNG.                                                                   |
| In the browser, the loading screen never goes away                                 | A web build needs the casino's page around it. Open it from the site.                                                                                             |
| Files you didn't touch show up as changed                                          | The project was opened with another Godot version. Everyone uses 4.8.                                                                                             |
