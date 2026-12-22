# Build rules - Raad (Godot)

The Unity project paid for these rules in lost hours (`Am-studi-o/raad-unity`, `Docs/BUILD-RULES.md`).
They carry over unchanged; only the tools changed.

## 1. One place builds the scene

`scripts/game.gd::_build_world()` builds the world: village, player, camera, enemy, HUD. Nothing is
placed by hand in the editor, so nothing can be silently missing from a build. A system that is not
called from `_build_world()` does not exist in the game.

## 2. The build says what it contains

Every run prints:

```
[RAAD-GODOT] village=houses=N props=M landmarks=L colliders=K
[RAAD-GODOT] hud=present bars=N buttons=3
[RAAD-GODOT] player=present sword=back sockets=2
[RAAD-GODOT] enemy=present hp=30
[RAAD-GODOT] result=ok
```

`-- --validate` turns those numbers into a pass/fail gate and exits non-zero on a fail. CI runs it
before the export, so a scene without HUD or player never reaches Pages.

## 3. Never publish a build you have not seen

A log line is not a screenshot. Before a build goes to the user, render it and look at the image.
`-- --shot=/path.png` renders the running game to a PNG (used under `xvfb-run` on a machine with no
screen), and `-- --aerial` renders the village from above.

## 4. Numbers live in one file

Every gameplay number is in `scripts/spec.gd`, ported from Unity's `CombatNumbers.cs` /
`PlaceholderNumbers.cs`, with the same [M] / placeholder tags. Do not type a duration or a speed
into a script.

## 5. Layout is a street grid, not a corridor

Houses are placed against `RaadSpec.STREETS`, never along a single line. The Unity build lost a day
to coordinates carried over from the old straight corridor.

## 6. Every building has a collider

A house, landmark or wall without a static collider is a hole the player walks through. The
validator fails when `colliders < houses`.

## 7. One build per batch of changes

Do not build for every fix. Collect the changes, review them, build once.

## 8. Do not say "done" about something you have not seen

Scene, image or build - look at the file or the log. If you cannot look, say so.
