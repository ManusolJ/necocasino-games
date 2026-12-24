# Necocasino Games

The minigames of [Necocasino](https://github.com/ManusolJ/necocasino), the casino of the
[Necobot](https://github.com/ManusolJ/Necobot) Discord bot. Players turn their bot points into
chips and play with them here.

Every game is a scene in this one Godot project, exported to the web and played inside an iframe
on the casino site. The site handles login, chips and the server; a game draws the table and
plays, and the server decides every result and prize.

## How it fits

```
casino site ──────── fetch ────────► casino API ──► database
    │  iframe + postMessage                (decides every result)
    ▼
this game, from casino-games.necobotultimus.org
```

A game never talks to the server. It asks the page around it over `postMessage`, the site calls the
API, and the answer comes back the same way. The messages are in [docs/protocol.md](docs/protocol.md).

## Getting started

You need **Godot 4.8** (the standard build, not .NET). Everyone uses the same version, because another
one rewrites project files that nobody meant to change.

1. Clone the repo and open `project.godot` in Godot 4.8.
2. Press F5 for the game named in `EDITOR_GAME` (`launcher/launcher.gd`), or open any game's scene
   and press F6. Outside a browser it runs against `DevHost`, a fake site that plays the server's
   part itself, so you need neither the casino nor the server.
3. Make your first game with [docs/making-a-game.md](docs/making-a-game.md).

## Layout

```
project.godot
core/        shared by every game: the host (postMessage or DevHost), the protocol, the theme
shared/      what games reuse: the one-step game they inherit, the entry picker, the debug overlay
launcher/    opens the game named in the URL (#game=coin_toss)
games/
  coin_toss/ one folder per game, named by its id in the API
shell/       the custom HTML page that loads the engine and shows progress
assets/      shared art and sounds, such as the casino's coin
tests/       the test runner and unit/, one test file per script or scene
tools/       run_tests.sh, and publish.sh, which CI runs
docs/        how to make a game, how it works, and the reference (below)
```

## Tests

`sh tools/run_tests.sh` imports the project and runs every test in `tests/unit/`, headless, in a few
seconds. Set `GODOT` to your Godot 4.8 executable, unless `godot --version` already says 4.8:
`GODOT=/path/to/Godot sh tools/run_tests.sh`. A test file extends
`TestCase`; each method starting with `test_` is one rule. Any engine error during a test fails it.

## Docs

| Read                                              | To                                                          |
| ------------------------------------------------- | ----------------------------------------------------------- |
| [making-a-game.md](docs/making-a-game.md)         | Build a game step by step, and fix what goes wrong          |
| [making-a-race-map.md](docs/making-a-race-map.md) | Draw a map for the horse race, with its music and sounds    |
| [how-it-works.md](docs/how-it-works.md)           | Understand what happens underneath, and which files to read |
| [game-guide.md](docs/game-guide.md)               | Check the rules, sizes, colours, texts and card art         |
| [protocol.md](docs/protocol.md)                   | Look up the messages between a game and the site            |
| [release.md](docs/release.md)                     | Look up export settings, hosting and releases               |

## Working together

- Every push to `main` goes live, except one that only changes docs, so never leave `main`
  broken. Work on a branch (`feat/dice`, `fix/coin-toss-sound`) and open a pull request.
- One game per folder. Changes to `core/` or to the protocol affect every game: talk about them
  first.
- GDScript follows the [official style guide](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_styleguide.html):
  tabs, `snake_case` files, functions and variables, `PascalCase` classes and nodes. Every
  declaration has a type; the project treats a missing one as an error. `gdformat`
  decides the layout: install it with `pip install gdtoolkit==4.5.0`, and run `gdformat games tests`
  before you push, with any other folder you touched.
- Values to tune (speeds, sizes, textures) are `@export`s, changed in the inspector. Signals go up,
  calls go down: a child never reaches for its parent.
- A fix or a new rule comes with its test. Run them before you push.
- Spanish for every text the player reads; English for everything else.
- Commits follow [Conventional Commits](https://www.conventionalcommits.org/), lowercase and
  imperative: `feat: add the dice table`, `fix: reset controls after an error`.

## License

The code is under the [MIT License](LICENSE). Neco-Arc is a TYPE-MOON character: her likeness in
the art is fan art, not covered by the license, and not ours to license.
