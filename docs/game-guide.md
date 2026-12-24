# Rules and look

What every game has in common, to check yours against. To build one, start with
[making-a-game.md](making-a-game.md).

## Rules every game keeps

1. It never calls the API and holds no credentials. Everything goes through the site
   ([protocol.md](protocol.md)).
2. It never decides or predicts a result, and never says what it is owed. Randomness in a chance
   game is cosmetic only (particles, an idle wobble); a skill game reports its score, and the
   server decides the prize.
3. It shows no prize or balance change before the `round` that carries it, and only the amounts a
   `round` carries.
4. The entry limits in `init` shape the controls; the server enforces them anyway.
5. It posts to the site's exact origin and ignores messages from anyone else.

## Layout of a game

```
games/{kind}/
  {kind}.tscn          the game's main scene, opened by the launcher
  {kind}.gd
  {kind}_dev_rules.gd  the fake server's rules for this game, for DevHost
  art.svg              the card art for the casino's lists
  ...                  anything else the game needs, in this folder only
```

- `kind` is the game's id in the API, in snake_case (`coin_toss`, `dice`, `texas_holdem`). The
  folder, the scene and the script use it as is (`games/coin_toss/coin_toss.tscn`), and the scene's
  root node is its PascalCase form (`CoinToss`). It is also the game's URL on the site and its
  folder on the games host.
- Shared code lives in `core/` (the host, the protocol, the theme, `Chips` to write amounts) and
  shared pieces of screen in `shared/` (`OneStepGame`, `TableGame`, `EntryPicker`). A game never copies them; if a game needs
  something new from them, change them for everyone.
- Neco-Arc's animations are in `shared/neco/neco_frames.tres`, a `SpriteFrames` for any `AnimatedSprite2D`. All her
  pictures share the same centre, so she stays put when one animation follows another. `shared/neco/contestant.tscn` is
  a Neco-Arc who walks, falls, celebrates and can be dyed, for the games where she is one of the players.

## Screens

- **Size.** A game always fills its frame, with no black bars. 360×500, a
  small phone minus the site's bars, is the smallest area it gets; `canvas_items` with `expand`
  scales that up to the frame and shows more in the longer direction (888×500 units in the desktop
  frame).
  - **Background and scenery** fill the whole visible area.
  - **Controls and information** (buttons, the entry picker, the score) hang from the frame's edges
    with anchors and Containers, never fixed positions: spread out on desktop, inside 360×500 on a
    phone.
  - **A skill game's playing field** (the score decides the prize) keeps one size and shape on
    every screen, centred, with decoration and controls around it. A wider field would make the
    same score mean different things on different devices, and the server pays by score.
  - **A chance game** (the server draws the result) can use the full width freely.
- **Touch.** Nothing tappable under 40×40.
- **Text.** Everything the player reads is in Spanish. Everything else is in English: files, nodes,
  scripts, variables, signals.
- **Sound** starts after the player's first tap inside the frame (browser rules). Bake effects into
  the files: web audio runs in Sample mode, which has no effects, reverb or Doppler. The player's volume,
  from the casino's top bar, needs no code: `Host` applies it to every sound. Don't change the `Master` bus.

## Colours

Each game has its own look. A few things stay the same in every game, because the frame sits
inside the casino page and players move from one game to the next.

- **From the palette:** buttons, inputs, the entry picker and any text the player reads for
  information (amounts, results, instructions), with their focus and disabled states. The site
  sends the palette in `init.palette`, and again in `theme` when the player switches. The
  project's theme, `core/ui_theme.tres`, already has these controls: pick one of the styles below as a
  node's **Theme → Type Variation**. `Palette` (`core/palette.gd`) recolours it for the player's light or
  dark choice, so a game needs no code for it.
  Change the look in the theme editor, using only the dark colours below, as they are or
  see-through; a test checks it.
- **Fixed meaning:** winnings use `success`; losses and errors use `danger`. Every game, every time.
- **Free:** everything else. The table, the background, characters, effects and particles can have
  the game's own colours and mood, and the art may look the same in both themes. Any text or
  control drawn in the game's own colours must still be readable: at least 4.5:1 contrast for text
  and 3:1 for a control's edge.

The styles in the theme:

| Style                                 | On               | For                                        |
| ------------------------------------- | ---------------- | ------------------------------------------ |
| `PrimaryButton`                       | `Button`         | The game's one main action (Lanzar, Tirar) |
| `ChoiceButton`                        | `Button`, toggle | One option of several                      |
| `TitleLabel`, `WinLabel`, `LossLabel` | `Label`          | The big message, plain or as a result      |
| `MutedLabel`                          | `Label`          | Secondary text                             |
| `Table`                               | `Panel`          | The felt behind everything                 |
| `Ring`                                | `Panel`          | A thin circle on the felt                  |
| `ControlsPanel`                       | `PanelContainer` | The bar with the controls                  |
| `WinZone`, `LossZone`                 | `Panel`          | The parts of a bar that win and lose       |
| `Handle`                              | `Panel`          | Something to drag                          |
| `Die`, `DieLabel`                     | `Panel`, `Label` | A die and its number                       |

The palette's values, for the editor and DevHost:

| Token     | Dark        | Light       | Use for                                            |
| --------- | ----------- | ----------- | -------------------------------------------------- |
| `bg`      | `#0b1210`   | `#f6f3ea`   | Background; also the text on an `accent` fill      |
| `surface` | `#2a1216`   | `#ffffff`   | Panels and cards                                   |
| `felt`    | `#5c1a24`   | `#efdedb`   | The table the game sits on                         |
| `content` | `#f3ebe6`   | `#241a1b`   | Text and icons                                     |
| `muted`   | `#b8a19f`   | `#6d5a5c`   | Secondary text and borders of controls             |
| `accent`  | `#c4a265`   | `#735b2c`   | The main button, highlights, the selected choice   |
| `line`    | `#ffffff14` | `#00000014` | Decorative dividers only (too faint for a control) |
| `success` | `#4ade80`   | `#116e35`   | Winnings                                           |
| `danger`  | `#ff8f8f`   | `#b42318`   | Losses and errors                                  |

- A win is said in words too, never by colour alone.
- Colours that mean something in a game (roulette's red and black pockets) stay the same in both
  themes and live in that game's folder.
- Chips are drawn with the casino's official coin (Neco-Arc on a brass disc). It is `assets/chip.png`.

## Card art

One `art.svg` per game: 320×180 with a transparent background. The casino card
paints its felt behind it, `#5c1a24` in dark and `#efdedb` in light, so check the art against
both. Its name strip covers the bottom 44 px, so the artwork needs to be above that.
