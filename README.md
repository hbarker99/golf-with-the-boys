# Golf with the boys

A pass-and-play golf game for about four friends on a sofa, made in [Godot](https://godotengine.org) 4.8.

So far this is only the **physics sandbox**: one plain area for getting the feel of the clubs, bounces and contraptions before any real holes are built.

## Playing it

If there is a `build` folder, open `build/GolfSandbox.exe`. That folder is not kept in git.

Otherwise, open the folder in Godot 4.8 and press F5. An Xbox pad works straight away, and so do keyboard and mouse. The buttons are listed on screen.

The game opens on a toy island. "Local" is where you play: pick who is playing, then the holes. With one player it is practice, where picking a hole starts it at once, and every course in `courses/` is there, testing ones too. X on the pad, or P, goes straight back to the last course. Press Esc in a course to get back to the menu, or Menu and then "Main menu" on the pad.

Every hole gives you 2:30 of thinking time, which only runs while you are deciding on a shot. After that you have 5 seconds a shot. Miss that and the hole is over, with 15 strokes added. In practice it is off, and the page with the holes switches it on. A round has its own switch.

Local play with 2 to 12 is pass and play: one shot each in turn, everyone with their own ball, shots and thinking time, on any number of holes. Every finished hole pays 10 coins a player into one pot. Coins buy things for your ball, which are only for looks, and belong to the computer. The coins, the balls and every result are in `user://club.json`.

"Online", then "Host a game", is the same round with others on their own devices. `scripts/menu/guests.gd` keeps the list of them. The controller at the computer always works too, so a lost connection never stops a game.

While you play:

- **Editor:** click the right stick (or V) to fly around, and pick up, copy, turn and remove pieces.
- **Draw or pin:** click the left stick (or N) to freeze the picture, draw on it and drop pins. It saves to `notes/`.
- **Live changes:** edits to the files in `courses/` show up straight away. See [courses/README.md](courses/README.md).

Press Menu (or Tab) for the tuning sliders. "Save and copy" keeps your settings and puts them on the clipboard.

## Where things are

| File | What it does |
| --- | --- |
| `scripts/tuning.gd` | Every number that shapes the feel, with its default |
| `scripts/power_curve.gd` | How the four-section slider turns into power |
| `scripts/ball.gd` | The ball: gravity, rolling, bouncing |
| `courses/` | The layouts, as text files, and how to write them |
| `scripts/course.gd`, `scripts/piece.gd` | Builds a course from its file |
| `scripts/course_files.gd` | Watches the files, and saves moves and notes |
| `scripts/editor.gd`, `scripts/note_mode.gd` | The editor, and drawing and pins |
| `tools/course.py` | Changes a course file from the command line |
| `scripts/contraptions.gd`, `scripts/crate.gd` | Cannon, platforms, pads, things that break |
| `scripts/main_menu.gd` | The title screen, the menus, the shop and the results |
| `scripts/menu/` | What they are made of: the island, balls and hats, the pot and saved results (`purse.gd`), the scores, and `clubhouse.gd`, which joins it all to the game |
| `menu/` | The island's models, pictures and letters, made by `tools/menu/` |
| `scripts/hud.gd`, `scripts/turn_screen.gd` | What is on screen while you play: power and messages, and the flag, the shots and the news that go with a go |
| `scripts/glyphs.gd` | Draws the buttons, sticks and controller |
| `scripts/round.gd`, `scripts/verdicts.gd` | Pass and play: turns, scores, and what it says at the end |
| `scripts/sandbox.gd` | Aiming, hitting and moving the ball |

## Checks

```
godot --headless --fixed-fps 120 res://tests/tests.tscn
godot --headless --fixed-fps 120 res://tests/tools.tscn -- --courses=/tmp/golf/courses
godot --headless --fixed-fps 120 res://tests/menu.tscn -- --courses=/tmp/golf-menu/courses
godot --headless --fixed-fps 120 res://tests/clock.tscn -- --courses=/tmp/golf-clock/courses
godot --headless --fixed-fps 120 res://tests/round.tscn -- --courses=/tmp/golf-round/courses
godot --headless --fixed-fps 120 res://tests/tour.tscn -- --courses=/tmp/golf-tour/courses
godot --headless --fixed-fps 120 res://tests/ride.tscn -- --courses=/tmp/golf-ride/courses
godot --headless --fixed-fps 120 res://tests/sounds.tscn -- --courses=/tmp/golf-sounds/courses
godot --headless --fixed-fps 120 res://tests/planets.tscn -- --courses=/tmp/golf-planets/courses
godot --fixed-fps 120 res://tests/see_through.tscn
godot --headless --fixed-fps 120 res://tests/dungeon.tscn
godot --headless --fixed-fps 120 res://tests/routes.tscn   # how often each route ends in the lava
```

## Making the Windows version (the game itself is the small `.pck` file)

```
godot --headless --export-release Windows build/GolfSandbox.exe
```
