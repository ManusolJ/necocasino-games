# Making a race map

A map for the horse race is a scene: you draw its walls, say where the horses start and where the goal is, and
give it its music and sounds. There is no code to write.

You need Godot 4.8 and this project open in it.

## 1. Make the scene

1. **Scene → New Inherited Scene…** and pick `games/horse_race/race_map.tscn`.
2. Rename the top node (`Zigzag`) and save the scene in `games/horse_race/maps/`, in snake_case:
   `zigzag.tscn`.
3. Give the top node a **Title**, in Spanish. The player reads it when they choose the map.

A map is a square of 1000×1000 units, and a horse is 68 across. Leave at least 90 between two walls if horses
have to fit through.

## 2. Draw it

- **Walls.** Add a `RaceWall` under `Walls` and click its points in the editor. **Width** is how thick it is, and
  **Closed** joins the end to the start. Move the points or the node as you like, but don't scale it. The horses
  bounce off exactly what you see.
- **Starts.** Each `Marker2D` under `Starts` is a horse, from 4 to 6. Duplicate one to add another; its cross is
  as wide as she is. If you copy it from somewhere else, set **Gizmo Extents** to `34`.
- **Goal.** Move `Goal`, and change its **Radius** if you want.
- **Looks.** Colour the walls and `Ground`, and add any other pictures you want. Only what is in `Walls` stops a
  horse.

For a round peg, use a wall with two points one unit apart and a big **Width**, as in `pinball.tscn`.

Some starts are always better than others. It doesn't matter: the horses are shuffled after the bets.

## 3. Give it sound

Each of these nodes takes a file in **Stream**:

| Node         | When it plays                                                                      |
| ------------ | ---------------------------------------------------------------------------------- |
| `Countdown`  | Before the start. **Countdown Seconds**, on the top node, is when the horses leave |
| `Music`      | From the start                                                                     |
| `HurryMusic` | Instead of `Music` once the horses speed up. Without it, `Music` goes on           |
| `Bounce`     | A horse hits a wall                                                                |
| `Crash`      | Two horses hit each other                                                          |
| `Win`        | Someone reaches the goal, whether the player had bet on them or not                |

For music, turn **Loop** on in the **Import** dock. Keep it short, because every player downloads the music of
every game, and use only music we have the rights to.

## 4. Try it

Press **F6**. The buttons on the left are only there while you make the map:

| Button              | What it does                                                        |
| ------------------- | ------------------------------------------------------------------- |
| **Race**            | Runs a new race, and says how long it will be                       |
| **Test 1000 races** | Says how long they last, and whether the goal can always be reached |
| **Export**          | Writes the map's `.json` next to its scene                          |

If something is wrong, such as a horse on a wall, it says so there. If races are too long, open a gap, bring the
goal nearer or raise **Speed**. If many end in a few seconds, put something in front of the goal. The maps we have
end in 13 to 21 seconds half of the time. With **Hurry After** and **Doubling Seconds** you choose when the horses speed up,
and how fast.

## 5. Export it

The server runs the races, so it needs the map too. After every change to walls, starts, goal or pace:

1. Press **Export**. A test fails if you forget.
2. Copy the `.json` to `src/main/resources/horse-race/` in the [API's repo](https://github.com/ManusolJ/api-necocasino).
   Nothing checks that both are the same: if they aren't, the horses go through walls.
3. For a new map, add it to `RULES` in `games/horse_race/horse_race_dev_rules.gd`, with its number of horses and what
   it pays: `3.9` with 4, `4.87` with 5 and `5.85` with 6. Then the fake server offers it too, and you can play it
   with **F6** on `games/horse_race/horse_race.tscn`.
4. Run the tests of both repos.

Publish this repo first and the API a few minutes later: the API offers every map it has, and the game can only open
the ones in its own build.
