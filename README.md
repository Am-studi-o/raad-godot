# Raad - Stage 1 (Godot)

A Godot 4.8 port of the stage 1 village slice from the Unity project
[`Am-studi-o/raad-unity`](https://github.com/Am-studi-o/raad-unity) (branch `stage1-night`).

Why Godot: the Unity WebGL build on GitHub Actions took ~25 minutes per run and its failures were
found after the fact. Godot exports headless, has no licence step, and this build takes minutes.

## What the slice has

- A player that moves with the keyboard (WASD, Shift sprint) or a touch stick, with a third-person
  camera that follows, turns and pulls in when geometry is in the way (`SpringArm3D`).
- Raad's sword on his back: it is drawn to his hand on the damage frame of every attack and goes
  back when the swing ends.
- HUD: health and stamina bars, ATK / JUMP / DODGE touch buttons, the enemy's health.
- One enemy that walks to the player, winds up and strikes; 30 HP, three clean light hits.
- The village: the same street grid, square and pockets as Unity's `VillageSpec.cs`, dressed with
  the Quaternius Medieval Village pack (CC0, see `assets/village/SOURCE.md`) instead of cubes.

## Numbers

All combat and movement numbers are in `scripts/spec.gd`, ported from Unity's `CombatNumbers.cs`:
light 0.32 s to the damage frame / 0.71 s total / 10 damage / 12 stamina; heavy 0.33 / 0.74 / 24 / 30;
dodge 0.433 s over 2.32 m with i-frames from 0.067 s to 0.350 s; stamina 100, regen 25.2/s after
0.6 s. Values the Unity spec marked as placeholders keep that mark.

## Controls

| Action | Keyboard | Touch |
| --- | --- | --- |
| Move | WASD / arrows | stick on the left |
| Sprint | Shift | - |
| Light attack | J | ATK |
| Heavy attack | K | - |
| Jump | Space | JUMP |
| Dodge | Q or L | DODGE |
| Look | right-drag, wheel zooms | drag on the right |

## Build

```bash
godot --headless --path . --import
godot --headless --path . -- --validate
godot --headless --path . --export-release "Web" build/web/index.html
```

GitHub Actions does the same three steps and publishes `build/web` to Pages (`.github/workflows/web.yml`).
Read `Docs/BUILD-RULES.md` before changing anything in `scripts/`.
