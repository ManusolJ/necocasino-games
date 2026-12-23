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

You need **Godot 4.8** (the standard build, not .NET) and its export templates (**Editor →
Manage Export Templates → Download**). Everyone uses the same version, so the project files don't
churn.

1. Clone the repo and open `project.godot` in Godot 4.8.
2. Press F5 for the game named in `EDITOR_GAME` (`launcher/launcher.gd`), or open any game's scene
   and press F6. Outside a browser it runs against `DevHost`, a fake site that plays the server's
   part itself, so you need neither the casino nor the server.
3. To try it in a browser, see "Running a game" in [docs/game-guide.md](docs/game-guide.md).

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
docs/        protocol.md, game-guide.md, release.md
```

## Tests

`sh tools/run_tests.sh` imports the project and runs every test in `tests/unit/`, headless, in a few
seconds. Set `GODOT` to the console executable if `godot` isn't on your PATH. A test file extends
`TestCase`; each method starting with `test_` is one rule. Any engine error during a test fails it.

## Docs

- [docs/protocol.md](docs/protocol.md): the messages between a game and the site.
- [docs/game-guide.md](docs/game-guide.md): the rules every game keeps, screens, colours, card
  art, running a game, adding one.
- [docs/release.md](docs/release.md): project and export settings, hosting, releases, the checks
  the first game must pass.

## Working together

- Every push to `main` goes live, so `main` always works. Work on a branch (`feat/dice`, `fix/coin-toss-sound`) and
  open a pull request.
- One game per folder. Changes to `core/` or to the protocol affect every game: talk about them
  first.
- GDScript follows the [official style guide](https://docs.godotengine.org/en/stable/tutorials/scripting/gdscript/gdscript_styleguide.html):
  tabs, `snake_case` files, functions and variables, `PascalCase` classes and nodes. Every
  declaration has a type; the project treats a missing one as an error. `gdformat` (gdtoolkit 4.5.0)
  decides the layout.
- Values to tune (speeds, sizes, textures) are `@export`s, changed in the inspector. Signals go up,
  calls go down: a child never reaches for its parent.
- A fix or a new rule comes with its test. Run them before you push.
- Spanish for every text the player reads; English for everything else.
- Commits follow [Conventional Commits](https://www.conventionalcommits.org/), lowercase and
  imperative: `feat: add the dice table`, `fix: reset controls after an error`.

## License

The code is under the [MIT License](LICENSE). Neco-Arc is a TYPE-MOON character: her likeness in
the art is fan art, not covered by the license, and not ours to license.
