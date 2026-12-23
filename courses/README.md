# Course files

One `.json` file per course. The game reads it again within half a second of it being saved, and rebuilds only the pieces that changed. Moves made in the game's editor are written back to the same file, so **read the file again just before you change it**, and change it quickly.

`tools/course.py` does that safely, one piece at a time. Run it on its own to see how.

## The top of the file

| Key | What it is |
| --- | --- |
| `name` | The course's name |
| `area` | `[x, z, width, depth]` of the floor, seen from above. Balls further than 8 m outside are lost |
| `lost_below` | Balls below this height are lost |
| `spots` | Places to start from: `[name, [x, y, z], direction in degrees]`. The first one is the tee |

Distances are in metres. The course runs towards negative `z`, `x` is to the right and `y` is up.

## Pieces

Every piece has an `id`, a `type` and `at`: `[x, y, z]` of its middle unless it says otherwise below. These work on any piece:

- `turn`: `[x, y, z]` in degrees. The middle number turns it on the spot.
- `color`: such as `"b7bcc0"`.
- `group`: a name shared by pieces that can be picked up together.
- `locked`: `true` stops it being picked up in the editor.
- `surface`: `ice`, `rubber`, `sand` or `stone`, for anything with a `size`. Without it the ground counts as grass.

| Type | What it understands |
| --- | --- |
| `box` | `size` |
| `ramp` | `size` as `[width, height, length]`. `at` is the middle of its low edge |
| `cylinder` | `radius`, `height` |
| `surface` | A painted patch: `size` (the middle number is ignored) and `surface` |
| `disc`, `marker`, `label` | Paint and signs: `radius`; `text`, `width`, `font`; `text`, `font` |
| `light` | `range`, `energy`, `color` |
| `crate`, `barrel` | Always 1.2 m. Barrels explode |
| `bumper` | `radius`, `height` |
| `thruster` | `size` of the area it covers, and `push`, a direction and strength (gravity is 12) |
| `cannon` | `turn` points it |
| `shuttle` | A moving platform: `size`, `travel` from where it starts, `period` in seconds there and back |
| `blinker` | A platform that comes and goes: `size`, `offset` in seconds |
| `gravity_pad` | `radius`. Turn it 180 around `x` to hang it from a ceiling |
| `green` | `size` and `cup`: `[x, z]` of the hole from the middle. `at` is the middle of its underside |
| `script` | `file` in `courses/gadgets/`. See below |

## New gadgets

A file in `courses/gadgets/` also loads while the game runs. It extends a node, and gets `setup(piece)` before it joins the course, where `piece.data` holds its line from the course file:

```gdscript
extends Node3D

func setup(piece: Piece) -> void:
	Build.box(self, Vector3.UP, piece.size(Vector3(4, 1, 1)), Color.RED)

func _physics_process(delta: float) -> void:
	rotate_y(delta)
```

If the code is broken, the game says so and carries on without it.

## Notes from the game

The game writes to `notes/`, next to this folder. Git ignores it.

| File | What it is |
| --- | --- |
| `note-001.jpg`, `note-001.json` | A drawing, with where the camera and ball were, and which pieces the pins and strokes are on. `around` lists what a circle goes round |
| `pins.json` | The pins standing in the course. Take one out once it is dealt with, or add one with `label`, `at` and `text` to point something out |
| `log.txt` | What was moved in the editor, and any problems |
| `open.txt` | The course that is open |
