# How it works

The idea behind everything here: **a game draws and plays, and never decides anything about chips.** The
server decides what happens and what it pays. That is why a game can be simple, and why nobody can
cheat by changing it in their browser.

To make a game, go to [making-a-game.md](making-a-game.md). This page explains what happens underneath.

## One round, start to finish

Someone plays dice, betting 100 chips on "more than 50":

1. The site opens this project in a frame, at `index.html#game=dice`.
2. `shell/index.html` shows a loading screen while Godot starts.
3. `launcher/` reads the name and opens `games/dice/dice.tscn`.
4. The game says it is **ready**. The site answers with **init**: the balance, the limits, the odds and
   the colours.
5. The player taps Tirar. The game sends **open** with the bet, and the die starts rolling. **Nobody
   knows the result yet.**
6. The site asks the API, which charges the entry, rolls and pays. It answers with **round**: "it was 68".
7. The die stops on 68. The game says **revealed**, and only then does the site change the balance.

The words in bold are the messages in [protocol.md](protocol.md). A game never sees them: it uses `Host`.

## Who talks to whom

```
your game  →  Host  →  WebHost  →  the site  →  the API      in the casino
                    →  DevHost  →  your dev rules            in the editor
```

`Host` is the only way in or out. In a browser it talks to the site through `WebHost`. In the editor,
`DevHost` pretends to be the site and the server. The game can't tell which one is there, so what works
with F6 works in the casino.

## What to read, in order

| File                      | What you learn                                       |
| ------------------------- | ---------------------------------------------------- |
| `games/dice/dice.gd`      | How little a game has to write                       |
| `shared/one_step_game.gd` | The flow every game that settles at once shares      |
| `core/host.gd`            | Everything a game can ask for and be told            |
| `core/dev_host.gd`        | What the fake server checks                          |
| `games/coin_toss/coin.gd` | An animation that waits for a result it doesn't know |
| `core/palette.gd`         | How light and dark work with no code in the games    |

The other scripts are details you can leave for the day you need them.

## What Host gives you

| Use                                           | For                                                                               |
| --------------------------------------------- | --------------------------------------------------------------------------------- |
| `Host.start()`                                | Saying the game is ready. Connect to the signals first                            |
| `Host.initialized`                            | From here on, everything below has its value                                      |
| `Host.game`                                   | The game as the API describes it: `minEntryChips`, `maxEntryChips`, `rules`       |
| `Host.chips`                                  | The balance. It changes as soon as the server answers, so don't show it too early |
| `Host.reduced_motion`                         | The player asked for less motion                                                  |
| `Host.open_round(entry, input)`               | Paying and starting a round                                                       |
| `Host.act(action, input)`                     | A move in the open round                                                          |
| `Host.round_received`, `Host.request_failed`  | Every request ends with exactly one of them                                       |
| `Host.current_round`, `Host.has_open_round()` | The last round, and whether it is still open                                      |
| `Host.is_busy()`                              | A request is waiting for its answer: keep the buttons blocked                     |
| `Host.revealed()`                             | The result is on screen: the site can show the new balance                        |

A game that extends `OneStepGame` needs only `Host.game`, for its `rules`: the rest is done.

## Games with turns

`OneStepGame` is for rounds that settle at once. In blackjack or mines the round stays open while the
player decides, so it doesn't fit. If the game is between players, start from
[`TableGame`](#games-between-players). If not, it extends `Control` and uses `Host` directly, as
`games/blackjack/blackjack.gd` does:

1. Connect to the signals and call `Host.start()`.
2. On `initialized`, check `Host.has_open_round()`. The player may have left a round half played: draw
   it from `Host.current_round["view"]` and go on.
3. Start with `Host.open_round()`. The round that comes back has `"state": "open"`.
4. For each move, call `Host.act("hit")`. The answer is the round again, open or settled.
5. When it is `"settled"`, show `prizeChips`. After showing each answer, call `Host.revealed()`.
6. On `request_failed`, draw `Host.current_round` again and free the buttons that fit it. The round is
   usually still open, and sometimes the server sent a newer one with the refusal.

`games/moon_rocket/moon_rocket.gd` is another one, for a game where the player has to be quick: it runs on its own,
keeps asking the server for news with `wait`, and sends what the player saw when she acted.

**The entry picker.** `OneStepGame` looked after it; now you do. Put `shared/entry_picker.tscn` in your
scene, call `set_range(min, max, Host.chips)` on `initialized` and after each round, read `entry` when the
player pays, and set `disabled` while a round is open.

**The dev rules** get a second function, called for each move. Both return the same, with
`"settled": false` while the round goes on, and `chargeChips` when a move costs more (a double):

```gdscript
static func act(
	round_so_far: Dictionary, action: String, input: Dictionary, outcome: String
) -> Dictionary:
```

**Games played with others.** Nobody tells a game that someone else has done something. While it waits, it asks with
`Host.act("wait")` every `waitSeconds`, which the server answers without counting it as a move. `Host.act()` does
nothing while another answer is on its way, so keep what the player pressed meanwhile and send it next, as `_move()`
in `games/horse_race/horse_race.gd` does. In the API, the players share a table: such a game's rules also implement
`TableRules`, and `TableService` looks after who sits where. For a room with a code, `shared/code_pad.gd` has the keys
to type it. The [protocol](protocol.md#open-act-and-round) has both kinds: the last one standing, with whoever comes,
and the horse race, in a room.

**What the player must not see** (the deck, the mines) never goes in the view, in the dev rules or in the
API: anyone can read it in their browser. In the dev rules, keep it in a `static var`. In the API, `open()`
and `act()` return everything the round has to remember, and `view()` returns only what the player may
see. `CoinTossRules` hides nothing, so don't copy its `view()`. The API's rules also need `act()`, and
`expire()` for the rounds players leave.

### Games between players

In `last_standing` and `laser_duel`, everyone at a table picks in secret, turn after turn. `TableGame`
(`shared/table_game.gd`) does what they share: paying a seat, the waiting room, leaving, asking the server for
news, the time to pick, the messages and the result. The scene inherits `shared/table_game.tscn`, and the script
fills in what its abstract functions say: how the stage shows a view, how it acts out a turn, and the moves.
`games/laser_duel/laser_duel.gd` is the shortest example. The rules and the view need the fields in
[protocol.md](protocol.md#games-between-players), and the tests start from `tests/table_game_case.gd`.

In the editor the rivals are made up by the dev rules. With the real API they are other people.

Things to know while you test one:

- The debug buttons change only the next answer. To force how a move ends, press them after the round
  has opened.
- `DevHost` can't give back a half-played round yet: every F6 starts clean. Step 2 only happens with the
  real API.
