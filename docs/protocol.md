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
| `init`        | `game`, `round`, `chips`, `theme`, `palette`, `reducedMotion` | After `ready`                                       |
| `round`       | `requestId`, `round`, `chips`                                 | The API answered an `open` or an `act`              |
| `error`       | `requestId`, `code`, sometimes `round`                        | The API refused it, or another request is in flight |
| `chips`       | `chips`                                                       | The balance changed outside the game                |
| `theme`       | `theme`, `palette`                                            | The player switched between dark and light          |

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
  "reducedMotion": false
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

`round_out_of_sync` and `round_settled` also carry `round`, the round as the server has it now, so
the game can catch up instead of guessing.

## Versions

`player/current.json` on the games host declares the protocol a build speaks, and the site refuses a
build that speaks another one. A change to this page bumps `v` and ships only after the site speaks
the new version. (Version 1 was rewritten around rounds on 2026-10-26, before any build shipped.)
