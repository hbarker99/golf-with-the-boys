# Golf with the boys

A pass-and-play golf game for about four friends on a sofa, made in [Godot](https://godotengine.org) 4.8.

So far this is only the **physics sandbox**: one plain area for getting the feel of the clubs, bounces and contraptions before any real holes are built.

## Playing it

If there is a `build` folder, open `build/GolfSandbox.exe`. That folder is not kept in git.

Otherwise, open the folder in Godot 4.8 and press F5. An Xbox pad works straight away, and so do keyboard and mouse. The buttons are listed on screen.

Press Menu (or Tab) for the tuning sliders. "Save and copy" keeps your settings and puts them on the clipboard.

## Where things are

| File | What it does |
| --- | --- |
| `scripts/tuning.gd` | Every number that shapes the feel, with its default |
| `scripts/power_curve.gd` | How the four-section slider turns into power |
| `scripts/ball.gd` | The ball: gravity, rolling, bouncing |
| `scripts/world.gd` | The layout of the sandbox |
| `scripts/contraptions.gd`, `scripts/crate.gd` | Cannon, platforms, pads, things that break |
| `scripts/sandbox.gd` | Aiming, hitting and moving the ball |

## Checks

```
godot --headless --fixed-fps 120 res://tests/tests.tscn
```

## Making the Windows version (the game itself is the small `.pck` file)

```
godot --headless --export-release Windows build/GolfSandbox.exe
```
