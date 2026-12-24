# Building and releasing

## Project settings

Already in `project.godot`:

| Setting          | Value                             | Why                                                  |
| ---------------- | --------------------------------- | ---------------------------------------------------- |
| Renderer         | Compatibility (WebGL 2)           | The only renderer the web export supports            |
| Main scene       | `launcher/launcher.tscn`          | Opens the game named in the URL                      |
| Theme            | `core/ui_theme.tres`              | The look every game shares                           |
| Viewport         | 360×500, `canvas_items`, `expand` | The smallest frame a phone gives, grown from there   |
| Low processor    | On                                | Redraws only when something changes, to save battery |
| VRAM compression | ETC2/ASTC on                      | Textures that work on phones                         |
| Boot splash      | Felt `#5c1a24`, no image          | Outside the browser only: the shell covers it        |

The audio playback type stays on its web default, Sample: low latency without threads.

## The Web export preset

`export_presets.cfg` is committed (it holds no secrets; credentials go to the ignored
`export_credentials.cfg`). To export, install the 4.8 templates (**Editor → Manage Export
Templates**), then use **Project → Export → Web**, or
`godot --headless --export-release "Web" build/index.html`.

| Option                       | Value                                                                                |
| ---------------------------- | ------------------------------------------------------------------------------------ |
| Export path                  | `build/index.html`                                                                   |
| Thread Support               | Off                                                                                  |
| Extensions Support           | Off                                                                                  |
| VRAM Texture Compression     | For Desktop and For Mobile                                                           |
| HTML → Custom HTML Shell     | `shell/index.html`                                                                   |
| Progressive Web App → Enable | Off                                                                                  |
| Resources → Exclude          | DevHost, its overlay and rules, the workshops, `tests/`, `tools/`, `docs/`, `shell/` |

Single-threaded matters: threads need cross-origin isolation headers, which would block content
the casino loads from other sites (Discord avatars).

The shell (`shell/index.html`) shows the loading screen until the site's `init` reaches the game, and
sends `failed`, once, when the browser has no WebGL 2, something doesn't load, or a phone drops the
game's graphics in the background. Under `/player/` it takes
the engine from `/engine/{godot}/`; anywhere else, from its own folder. Change `GODOT_VERSION` in it
together with Godot.

Every game is 2D, so the shell also gives the browser an empty shader in place of Godot's 3D one
(`skipShaderFor3D`). Preparing the real one froze the browser for about two seconds the first time. A 3D
game would show nothing until that is removed. After a new Godot, check that it still finds the shader: a
first load in a new browser profile should not freeze.

## Where builds live

The R2 bucket `necocasino-games`, served at `casino-games.necobotultimus.org`:

| Path                  | Contents                                                                                    | Cached for          |
| --------------------- | ------------------------------------------------------------------------------------------- | ------------------- |
| `engine/{godot}/`     | The engine's `.js`, `.wasm` and audio worklets, shared by every build of that Godot version | Forever (immutable) |
| `player/{commit}/`    | The HTML shell and `index.pck`                                                              | Forever (immutable) |
| `{kind}/`             | `art.svg`, the card art                                                                     | A day               |
| `player/current.json` | `{ "version": "b690ed2…", "protocol": 1 }`                                                  | 60 s                |

- The site reads `current.json`, then loads `player/{version}/index.html#game={kind}&theme=dark`.
- The engine is about 32 MB raw and about 9 MB compressed (measured 2026-12-23); a returning player
  downloads only a new pack.
- Only the casino site can frame a game (`frame-ancestors`).

## Releasing

Every push to `main` is a release, except one that only changes docs. `.github/workflows/ci.yml` tests,
exports and runs `tools/publish.sh`, which:

1. Uploads the engine to `engine/{godot}/`, unless it is already there.
2. Uploads the build to `player/{commit}/`, and each game's art to `{kind}/`.
3. Uploads `player/current.json` **last**, so a half-finished upload is never live.

Each build has its own folder because browsers keep its files forever. A pull request is tested and
exported, not published. A new game can be on `main` before it is ready: players can't open it until
the API lists it.

The repo needs the secrets `R2_ACCESS_KEY_ID` and `R2_SECRET_ACCESS_KEY` (an R2 token that can only read
and write this bucket) and the variable `CLOUDFLARE_ACCOUNT_ID`.

To move to a new Godot, change it in `project.godot`, `shell/index.html` and `ci.yml`, with its two
checksums from the release's `SHA512-SUMS.txt`.

To go back, revert the commit and push. A release that changes the
protocol bumps `protocol` and goes out only after the site speaks the new version.

## The first game is a test

Coin toss is the spike that proves the approach. It has to pass all of these before the site's game
page is built:

| Check                               | Pass                                                                                    |
| ----------------------------------- | --------------------------------------------------------------------------------------- |
| Cold load, mid-range Android Chrome | Visible progress throughout; about 10 s on "Fast 4G" is accepted, once per player       |
| Warm load (engine cached)           | First frame under 2 s                                                                   |
| iPhone Safari                       | 20 flips, then leave and come back 5 times: no reload, no audio glitches                |
| Shared engine                       | The shell boots the engine from `engine/{godot}/` and the pack from `player/{version}/` |
| Reduced motion                      | The result appears without the flip                                                     |

If a check fails, the fallbacks are, in order: a custom engine build without unused modules, one
engine per build, or plain HTML for the simplest games.
