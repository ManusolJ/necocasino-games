# Protocol: the game and the site

A game runs in an iframe on the casino site, at `/games/{kind}`, and talks to the page around it
with `window.postMessage`. **The site is the only thing that talks to the API.** This page is the
contract between the two. The owner keeps a copy with the casino's own notes, so tell them about any
change.

## Rounds

Every game is played in rounds. A round is one play by one player, and the server keeps it from the
first chip charged to the prize:

1. **Open.** The player pays the entry, with the game's opening choice if it has one.
2. **Actions,** zero or more. Each one can charge more chips (a raise, a double), reveal something
   (a card) or end the round.
3. **Settled.** When the game's rules say the round is over, the server decides the prize.

| Kind of game                   | Messages                                                                                        |
| ------------------------------ | ----------------------------------------------------------------------------------------------- |
| One step (coin toss, dice)     | `open` with the choice → `round`, already settled                                               |
| Turns (blackjack)              | `open` → `round` with the deal → `act` `hit`, … `act` `stand` → `round`, settled                |
| Skill (catching falling balls) | `open` → `round` → the game plays on its own → `act` `finish` with the score → `round`, settled |

The server draws every result and keeps anything hidden (the deck) to itself. A skill game reports
what happened, its score, and the server decides what that pays. The game never says what it is
owed.

## One request, start to finish

```
Player      Game (this repo)                       Site                         API
  │ picks the entry and a side, taps the main button
  │────────────►│ starts the open-ended animation
  │             │── open {requestId, entryChips, input} ─────►│── POST /rounds ──►│ charges, draws,
  │             │◄── round {requestId, round, chips} ──────────│◄── round, chips ──│ settles: one transaction
  │             │ lands on round.view, shows the prize
  │             │── revealed {requestId} ─────────────────────►│ updates the balance on screen
```

- The animation starts on the tap, before the answer exists, and lands only when `round` arrives.
  Give it a minimum length: the server usually answers in about 100 ms.
- When a `round` arrives settled, the site holds the new balance until `revealed`, so the top bar
  never gives the result away. If `revealed` never comes, it applies the balance 15 s later. While
  the round is still open, the site shows the balance at once: it only moves by the player's own
  spending.

## Messages

Every message is a **JSON string** (Godot's `JavaScriptBridge` passes only base types) of an
object with `v`, the protocol version (now `1`), and `type`. Post to the site's exact origin,
never `"*"`, and drop anything from another origin or with an unknown `type`.

| From the game | Fields                                           | When                                               |
| ------------- | ------------------------------------------------ | -------------------------------------------------- |
| `ready`       | -                                                | The scene is running; the site answers with `init` |
| `failed`      | `reason`: `webgl` or `load`                      | The game can't start or go on (below)              |
| `open`        | `requestId`, `entryChips`, `input`               | The player starts a round                          |
| `act`         | `requestId`, `roundId`, `seq`, `action`, `input` | The player does something in the open round        |
| `revealed`    | `requestId`                                      | The animation for that answer has finished         |

| From the site | Fields                                                        | When                                                |
| ------------- | ------------------------------------------------------------- | --------------------------------------------------- |
| `init`        | `game`, `round`, `chips`, `theme`, `palette`, `reducedMotion`, `volume` | After `ready`                                       |
| `round`       | `requestId`, `round`, `chips`                                 | The API answered an `open` or an `act`              |
| `error`       | `requestId`, `code`, sometimes `round`                        | The API refused it, or another request is in flight |
| `chips`       | `chips`                                                       | The balance changed outside the game                |
| `theme`       | `theme`, `palette`                                            | The player switched between dark and light          |
| `volume`      | `volume`                                                      | The player moved the volume, or muted it            |

### `failed`

Sent once by the HTML shell; the site offers to load the game again. `webgl`: the browser has no
WebGL 2, or a phone dropped the game's graphics in the background, which can happen in the middle of
a round. `load`: something didn't download, or this build doesn't have the game.

### `init`

```json
{
  "v": 1,
  "type": "init",
  "game": {
    "kind": "coin_toss",
    "name": "Cara o cruz",
    "type": "chance",
    "minEntryChips": 100,
    "maxEntryChips": 50000,
    "rules": { "payoutMultiplier": 1.95 }
  },
  "round": null,
  "chips": 125000,
  "theme": "dark",
  "palette": {
    "bg": "#0b1210",
    "surface": "#2a1216",
    "felt": "#5c1a24",
    "accent": "#c4a265"
  },
  "reducedMotion": false,
  "volume": 1
}
```

- `game` is the API's entry for this game (more fields than shown). `type` is `chance` (the server
  draws the result) or `skill` (the score decides the prize). `rules` belongs to the game: the site
  passes it through without reading it.
- The entry limits shape the controls; the server enforces them anyway. A fixed price has
  `minEntryChips` equal to `maxEntryChips`.
- `round` is the player's open round in this game, or `null`. A turn-based game picks it up where it
  was. A game that can't (a skill game halfway through a run) ends it with its closing action, which
  settles it as the rules say.
- `palette` has every colour token (see [game-guide.md](game-guide.md)), as `#rrggbb` or
  `#rrggbbaa`. Build the UI theme from it, so light mode needs no second build.
- `volume` goes from `0` (muted) to `1`. `Host` applies it to everything that sounds, so a game needs no
  code for it. It was added without a new version: a build that doesn't know it plays at full volume.

### `open`, `act` and `round`

```json
{
  "v": 1,
  "type": "open",
  "requestId": "k3f9-0001",
  "entryChips": 100,
  "input": { "call": "heads" }
}
```

```json
{
  "v": 1,
  "type": "act",
  "requestId": "k3f9-0002",
  "roundId": 5122,
  "seq": 0,
  "action": "hit",
  "input": {}
}
```

```json
{
  "v": 1,
  "type": "round",
  "requestId": "k3f9-0001",
  "round": {
    "id": 5121,
    "game": "coin_toss",
    "state": "settled",
    "seq": 0,
    "stakedChips": 100,
    "prizeChips": 195,
    "view": { "call": "heads", "side": "heads" },
    "openedAt": "2026-10-06T18:05:40.000Z",
    "expiresAt": "2026-10-06T18:15:40.000Z",
    "settledAt": "2026-10-06T18:05:40.000Z"
  },
  "chips": 125095
}
```

- `requestId` is made by the game, unique per player action. Sending the same `requestId` twice
  can't charge twice.
- `input` is always an object, `{}` when there is nothing to send.
- `seq` counts the actions applied to the round. An `act` carries the `seq` of the last `round` the
  game received, so a stale tap or a second tab can't apply an action twice.
- `state` is `open` or `settled`. `view` is what the player may see now, and its shape belongs to
  the game (the table below). Hidden things never appear in it until they are revealed.
- `stakedChips` is everything charged in the round so far. `prizeChips` is **gross**, the entry
  included: `null` while open, `0` when nothing is won.
- A round left untouched until `expiresAt` is settled by the server as its rules say: blackjack
  stands, poker folds, a skill game scores 0. Chips already charged stay charged.
- Show only the amounts `round` carries.

| Game        | Opening `input`                                       | Actions                    | `view`                                      |
| ----------- | ----------------------------------------------------- | -------------------------- | ------------------------------------------- |
| `coin_toss` | `{ "call": "heads" or "tails" }`                      | none: it settles on `open` | `{ "call", "side" }`                        |
| `dice`      | `{ "target": 5..95, "direction": "over" or "under" }` | none: it settles on `open` | `{ "target", "direction", "roll": 1..100 }` |
| `blackjack` | `{}`                                                  | `hit`, `stand`, `double`   | `{ "player", "dealer", "actions", "outcome" }` |
| `last_standing` | `{}`                                              | `wait`, `leave`, `pick`    | `{ "phase", "players", "you", "yourPick", "tiles", "blown", "turn", "secondsLeft", "potChips", "winners" }` |
| `laser_duel` | `{}`                                                 | `wait`, `leave`, `pick`    | `{ "phase", "players", "you", "yourPick", "turn", "secondsLeft", "potChips", "winners" }` |
| `horse_race` | `{ "map": "zigzag", "horse": 0..5 }`                 | `finish`                   | `{ "map", "horse", "horses", "race" }` |
| `moon_rocket` | `{}`                                                | `wait`, `jump`             | `{ "height", "explosion", "outcome" }` |
| `horse_race`, in a room | `{ "map": "zigzag", "room": "new" }` or `{ "room": "48213" }` | `wait`, `leave`, `bet`, `start`, `finish` | `{ "phase", "code", "map", "entryChips", "potChips", "players", "you", "horses", "race" }` |

A new game defines its opening `input`, its actions and its `view` here before it is built.
Dice wins when `roll > target` (over) or `roll <= target` (under).

Blackjack, whose `rules` are `{ "blackjackMultiplier": 2.5, "dealerStandsOn": 17 }`:

- `player` and `dealer` are lists of cards, each its rank and its suit (`S`, `H`, `D`, `C`): `"AS"`,
  `"10H"`, `"KD"`. While the round is open, `dealer` has only the card face up. The hidden one appears when
  the round settles.
- `actions` lists the moves allowed now, and is empty once settled. All of them send `{}`. `double` is only
  for the first two cards: it charges the entry again, draws one card and ends the round.
- `outcome` is `null` while open, then `blackjack` (pays 2.5 times the entry, rounded down), `win` (twice
  what was staked), `push` (gives back the stake) or `loss`.
- Six decks, shuffled for every round. The dealer looks for blackjack before the player moves, so the round
  can settle on `open`. She stands on every 17, and draws nothing if the player goes over 21. A player who
  reaches 21 stands without asking. There is no split and no insurance.

### Games between players

`last_standing` and `laser_duel` are played **only between players**: the house takes no seats, and never pays more
than they put in. Everyone at a table has paid the same entry, and each turn they all pick in secret. Each player has
a round of their own, and the ones at a table share its game. In this repo, `TableGame` (`shared/table_game.gd`) looks
after all of this, and in the API, `TurnTableRules` does.

The `rules` of these games have at least `{ "minPlayers", "maxPlayers", "entries": [100, 1000, 10000],
"pickSeconds", "waitSeconds": 1.5 }`, and their `view`:

- `phase` is `waiting` until the game starts, `picking` until it ends for the player, and then `over`, or `left` if
  she went before the start. `open` sits the player at a table of that entry that hasn't started, or at a new one.
- `players` has everyone at the table, with at least her `name` and `hasPicked` for this turn. The order is the one they
  came in, and doesn't change once the game starts. `you` is the player's place in that list.
- `turn` is how many turns have been played.
- `yourPick` is what the player picked for the next turn, until it is played, and `null` if she hasn't.
- `secondsLeft` is what is left for the game to start, or to pick. It is `null` while there aren't `minPlayers`, and
  when the game is over.
- `potChips` is 97.5 % of what everyone at the table has paid, rounded down. `winners` is empty until the game ends.
  Then it has their places in `players`, and they split the pot, rounded down.

Their actions:

- `wait` sends `{}` and changes nothing: it asks for the round as it is now. The game sends it every `waitSeconds`
  while it waits for others, so it has to be cheap, and **must not count for `rate_limited`** at that pace.
- `leave` sends `{}`, only while `phase` is `waiting`. The round settles and `prizeChips` is the whole entry.
- `pick` sends the player's pick and `turn`, the one she has on screen. It can't be changed. A pick for a turn that has
  already been played is not an error: it does the same as `wait`.

What the server has to look after:

- The game starts when the table is full, or 20 seconds after it has `minPlayers`. If someone goes and leaves too few,
  the time stops.
- A turn is played when everyone still in has picked, or when the time is up. Whoever hasn't picked gets the pick each
  game says below. That also covers the players who close the page: the game goes on without waiting for them again.
- `secondsLeft` counts down to that moment. From the second turn on it has to include, on top of `pickSeconds`, what
  the game takes to show the last turn (below), and the server should allow one or two more for the answer to arrive.
- **Nobody's pick may appear in anyone else's view before the turn is played**: only `hasPicked`.
- `seq` counts the player's own actions only. What the others do doesn't change it.
- The round settles when the game ends, or as soon as the player is out of it. The others go on without her.
- A player waiting at a table who stops asking for a while has gone: her round settles as if she had left.
- One account, one seat at each table, and players who come together shouldn't be able to choose the same table. Two
  who agree on their picks win more than their share. In a duel between two accounts of the same person nobody else
  loses, but it moves chips from one to the other.

With the same chance for everyone, a player gets back 97.5 % on average.

At any table shared with others, `wait` is an exception to two rules: it doesn't change `seq`, and once the round has
settled it is not refused. It answers with the round as it ended, so an answer lost on the way does no harm.

**The last one standing.** Its `rules` also have `{ "columns": 4, "rows": 4, "blasts": [4, 4, 3, 2, 1, 1] }`, for 2 to 8
players and 15 seconds to pick. Each turn they all pick a tile, some tiles blow up for good, and whoever is on them
falls.

- Each of the `players` also has the `tile` she is on and `fellOn`, the turn she fell on, or `0` while she stands. Tiles
  count from `0` along each row, starting at the far left.
- `tiles` are the ones left, and `blown` the ones that blew up in the last turn, in order. The next one blows up
  `blasts[turn]` tiles, drawn after the picks and without looking at them.
- `pick` sends `{ "tile": 5, "turn": 2 }`, one of `tiles`. Whoever doesn't pick stays on her tile.
- It ends when one player is left, when none is (the last ones to fall win), or when there is one tile left (whoever
  is on it wins).
- It takes about 7 seconds to show a turn.

**The laser duel.** Its `rules` also have `{ "startCharges": 1, "maxCharges": 3, "turns": 15 }`, for 2 players and 10
seconds to pick. It starts as soon as the second one comes. Nothing in it is drawn: only the picks count.

- `pick` sends `{ "move": "shoot", "turn": 2 }`. Whoever doesn't pick covers herself. The moves:
  - `charge` gives a charge, up to `maxCharges`.
  - `shoot` takes a charge, and is `invalid_input` without one. It hits a player who is charging.
  - `cover` stops a shot.
- With `maxCharges`, `shoot` takes them all and goes through a cover too. In the view that move is `blast`.
- Two shots at once stop each other, whatever their size.
- Each of the `players` also has her `charges`, which both can see, and `move`, what she did in the last turn: `charge`,
  `shoot`, `cover` or `blast`, and `null` before the first one.
- It ends when someone is hit, and the other one wins. After `turns` turns with both still in, both win: they split
  the pot.
- It takes about 4 seconds to show a turn.

Without the `blast`, covering every turn would never lose, and every duel between good players would be a draw.

The horse race, whose `rules` are `{ "maps": [{ "id": "zigzag", "horses": 6, "payoutMultiplier": 5.85 }], "room":
{ "maxEntryChips": 10000, "waitSeconds": 1.5 } }`. Played alone, against the house:


- `map` is one of `rules.maps`, and `horse` one of its horses, counted from `0`. They always have the same colours
  and numbers (`Racer`). If she wins, the round pays the map's `payoutMultiplier`, rounded down: 97.5 % of its number
  of horses, with two decimals.
- The server runs the whole race as the round opens. `horses` says which horse has each starting place of the map.
  They are drawn after the bet: some places win more than others, and nobody can know who gets them.
- `race` is `{ "winner", "distance", "paths" }`: the starting place of the winner, how far they all went, and a list
  for each starting place of `[distance, x, y]`, one for every time that horse turned. She goes straight from one to
  the next. Distances and places are in map units, and the map says how fast they go (`RacePace`).
- The result is in the view while the round is open. It changes nothing: the bet is already made, and nothing the
  player can do changes what it pays.
- `finish` sends `{}` and settles the round. The game sends it when the race has been seen, so the chips come after
  the finish. `paths` is empty from then on.
- A round left open settles by itself after 2 minutes, and pays the same. The game shows an open round from its start.

With friends, in a room, the players bet against each other and share what they put in:

- `open` with `"room": "new"` makes a room on that map, and `entryChips` is what everyone's bet will cost, up to
  `room.maxEntryChips`. With a `code` for `room`, it goes into that one, and `entryChips` is `0`. **Neither charges
  anything**: whoever comes in sees what a bet costs before making it. A room has as many seats as the map has horses.
- `code` is five digits, for the player to pass on. It is text: it can start with `0`. For an hour after a race,
  whoever ran in it can use its code again. The first one to do so gets a new room like that one, and the others
  go into it.
- `players` has everyone in the room, in the order they came: `name`, and `horse`, `null` until they bet. The first
  one is the host. If they leave, it is the next. `you` is the player's place in that list.
- `potChips` is 97.5 % of the bets made, rounded down. Whoever backed the winner splits it, rounded down.
- `phase` is `waiting` until the race starts, then `racing`, and `over` once the player's round has settled. It is
  `left` if they went before the start, and then `you` is `null`. `horses` and `race` are `null` until the start, and
  then the same as for a player alone.
- Every bet is as likely to win: a horse two players backed wins twice as often as one with a single bet, so sharing one
  is as good as being alone on another.
- **Only a horse someone backed can win.** If another one gets to the goal first, she stays there, out of everyone's
  way, and the race goes on: her path in `paths` ends before the others'.

The actions of a room:

- `wait` and `leave`, as in the last one standing. `leave` gives back the bet, if there is one.
- `bet` sends `{ "horse": 2 }` and charges `entryChips`. Until the start it can be sent again to change horse, for
  free. Several players can back the same one.
- `start` sends `{}`. Only the host can, and only once two different horses are backed. Whoever hasn't bet by then is
  left out: their round settles with `phase` `left`.
- `finish` sends `{}`, as for a player alone. Each player's round settles on its own.
- Someone who stops asking for 5 minutes before the start has left. It is that long because a hidden page can't ask,
  and passing on the code means going to another one. During the race, a round left open settles by itself, and pays
  the same.

**The rocket to the moon**, whose `rules` are `{ "growthPerSecond": 0.12, "maxHeight": 5000, "waitSeconds": 0.5 }`. It is
played alone, against the house. The prize grows while the rocket climbs, and the player jumps whenever she wants:

- Heights are the multiplier in hundredths, always whole numbers: `135` is ×1,35. The rocket starts at `100`, and after
  `t` seconds it is at `100 · e^(growthPerSecond · t)`. The game counts that time, not the server.
- The server draws where it blows up as the round opens: `max(floor(97.5 / u) + 1, 100)`, with `u` a random number over 0
  and up to 1. **It may not appear in any view, message or log the player can reach until the round settles.**
- `wait` sends `{ "height": 135 }`: she is still in it at that height. If it blows up there or lower, the round settles
  with nothing. If not, it stays open. The game sends it every `waitSeconds`, so it has to be cheap, and **must not
  count for `rate_limited`** at that pace. As at a table, it doesn't change `seq`, and once the round has settled it
  answers with the round as it ended.
- `jump` sends `{ "height": 135 }`, the height she saw as she jumped, from `101`. If the rocket blows up higher than
  that, she wins the entry times the height divided by 100, rounded down. It doesn't matter when it arrives, so a slow
  connection can't make her lose.
- A `height` lower than the one in the view, or over `maxHeight`, is `invalid_input`.
- `maxHeight` is the moon: a `jump` from there, if she gets that far, ends as `moon`. The game sends it by itself.
- `height` is the last one the server knows, and the game goes on from it after loading the page again. Once settled it
  is where she jumped, or where it blew up.
- `explosion` is `null` while open. Once settled it is where it blew up or would have, or `null` if it was going to
  reach the moon.
- `outcome` is `null` while open, then `jumped`, `moon` or `exploded`.
- A round left open settles like a `jump` from the last height the server knows.

The server doesn't need to check the time. The chance of getting past any height is 97.5 % divided by its multiplier, so
a changed game that says it is somewhere else gets back the same 97.5 % on average.

## Errors

On `error`, stop the animation and put the controls back as they were before the request. The site
shows the Spanish message above the frame, so the game shows nothing of its own. The codes:

| Code                 | Meaning                                                      |
| -------------------- | ------------------------------------------------------------ |
| `busy`               | Another request is still in flight (the site's own)          |
| `insufficient_chips` | Not enough chips for the entry or the action                 |
| `entry_out_of_range` | Below the minimum entry or above the maximum                 |
| `round_already_open` | The player already has an open round in this game            |
| `round_out_of_sync`  | The `seq` is stale: something else moved the round on        |
| `round_settled`      | The round is already over                                    |
| `action_not_allowed` | The rules don't allow that action now (a double after a hit) |
| `invalid_input`      | The `input` doesn't fit the game                             |
| `rate_limited`       | Too many requests too fast                                   |
| `unavailable`        | The server or the database is down                           |
| `room_not_found`     | No room is waiting for players with that code                |
| `room_full`          | Every seat in that room is taken                             |

`round_out_of_sync` and `round_settled` also carry `round`, the round as the server has it now, so
the game can catch up instead of guessing.

## Versions

`player/current.json` on the games host declares the protocol a build speaks, and the site refuses a
build that speaks another one. A change to this page bumps `v` and ships only after the site speaks
the new version, unless the other side can ignore it, as with `volume`. (Version 1 was rewritten around rounds on 2026-10-26, before any build shipped.)
