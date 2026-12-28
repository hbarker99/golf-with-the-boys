# Course files

One `.json` file per course. The game reads it again within half a second of it being saved, and rebuilds only the pieces that changed. Moves made in the game's editor are written back to the same file, so **read the file again just before you change it**, and change it quickly.

`tools/course.py` does that safely, one piece at a time. Run it on its own to see how.

## The top of the file

| Key | What it is |
| --- | --- |
| `name` | The course's name |
| `area` | `[x, z, width, depth]` of the floor, seen from above. Balls further than 8 m outside are lost |
| `lost_below` | Balls below this height are lost |
| `clubs` | Such as `["putter"]`. Both clubs if left out |
| `clock` | `false` for no shot clock on this course. Otherwise you get 2:30 of thinking time for the hole, then 5 seconds a shot, and 15 extra strokes if you miss that |
| `tour` | What the camera shows before you play: a list of shots, each with a `path` it flies through and where to `look` on the way, both lists of `[x, y, z]`, and `seconds`. They cut from one to the next and always end with a swoop down to the ball. Left out, the game makes some up from the spots and the flag |
| `testing` | `true` leaves the course out of rounds, apart from those with their own card and a fixed list of holes: `ROUNDS` in `scripts/main_menu.gd` |
| `lost_above` | The same for balls that fall up. 300 if left out |
| `rooms` | Rooms under the ground, each `[x, y, z, width, height, depth]` from its lowest corner. When the camera is behind one of their walls, you see earth out there instead of the other side. Leave it out for anywhere else |
| `earth` | The colour of that earth, such as `2a1c13`. `earth_dots` is how many dots it has to a metre, for a place that looks like an old console, `"earth_stones": 0` leaves the stones out, and `"earth_beyond": true` also fills any gaps in the far walls |
| `sky` | Leave out for plain daylight. Colors `top`, `horizon`, `bottom`, `sun`, `ambient`, and `sun_energy`, `ambient_energy`, `sun_turn`, `shadows` (how far they reach) |
| `spots` | Places to start from: `[name, [x, y, z], direction in degrees]`. The first one is the tee |

Distances are in metres. The course runs towards negative `z`, `x` is to the right and `y` is up.

## Joins

A rolling ball runs straight over the join between two pieces if their tops are within 6 cm of each other, and loses speed on steps of up to about 11 cm. It rolls onto slopes of up to 38 degrees without bouncing, and by 60 degrees it bounces off like a wall. So keep the tops of floors level, and slopes under 38 degrees.

## Pieces

Every piece has an `id`, a `type` and `at`: `[x, y, z]` of its middle unless it says otherwise below. These work on any piece:

- `turn`: `[x, y, z]` in degrees. The middle number turns it on the spot.
- `color`: such as `"b7bcc0"`.
- `group`: a name shared by pieces that can be picked up together.
- `locked`: `true` stops it being picked up in the editor.
- `chance`: such as `0.4`, for something that only turns up in some games. It is decided again when the course is rebuilt.
- `scenery`: `true` makes a `box`, `cylinder` or `sphere` something you can only look at. `glow` lights it up.
- `weight`: for a `crate`, `barrel` or `sheep`, in place of the one set in the sliders (1.2, 3 and 4; the ball is 1.9). Heavier ones move less when hit, are harder to smash, and fly less far in explosions. Gadgets with loose parts should read the same key.
- `surface`: `ice`, `rubber`, `sand` or `stone`, for anything with a `size`. Without it the ground counts as grass.

| Type | What it understands |
| --- | --- |
| `box` | `size` |
| `ramp` | `size` as `[width, height, length]`. `at` is the middle of its low edge. A curve eases the ball into its foot, reaching up to 2 m out in front, so leave that much floor there |
| `cylinder` | `radius`, `height`, and `top` for a different radius at the top |
| `sphere` | `radius` |
| `rib` | A curved bone, only to look at: `radius`, `thick`, `sweep` in degrees |
| `ground` | Hills, from a `.ground` `file` next to the course: rows of `heights` and `paint`, `step` metres apart, joined up with curves. `at` is the corner with the lowest `x` and `z` |
| `lava` | A flat sheet, with `at` its surface: `size`, or `radius` for a round one. Ground that is higher stays dry |
| `surface` | A painted patch: `size` (the middle number is ignored) and `surface` |
| `disc`, `marker`, `label` | Paint and signs: `radius`; `text`, `width`, `font`; `text`, `font` |
| `light` | `range`, `energy`, `color` |
| `crate`, `barrel` | Always 1.2 m. Barrels explode |
| `crystal` | Stays put until something smashes it: `color` |
| `bumper` | `radius`, `height`. Never slows the ball down: it leaves at least as fast as it came. Flat on top, so it kicks a falling ball straight up |
| `mushroom` | A round bumper, which kicks sideways too: `radius`, `color` |
| `thruster` | `size` of the area it covers, and `push`, a direction and strength (gravity is 12) |
| `cannon` | `turn` points it. `power` multiplies the slider setting |
| `shuttle` | A moving platform: `size`, `travel` from where it starts, `period` in seconds there and back |
| `blinker` | A platform that comes and goes: `size`, and in seconds `period`, `gone` (how long it is away) and `offset` |
| `planet` | A round world that pulls balls towards it: `radius`, `pull` at the ground (12 if left out), `grab`, extra pull at the ground that fades out quickly further up (0 if left out), and `air`, how much it slows a ball near the ground (0 if left out, 0.15 is thin). `sway`, `[x, y, z]`, is an axis to turn to and fro around, by `degrees` in all, with `period` in seconds there and back. `spin`, `[x, y, z]`, turns it for ever, in degrees a second around each axis. `cup`, `[x, y, z]`, puts the hole in it, in that direction from the middle |
| `gravity_pad` | `radius`. Turn it 180 around `x` to hang it from a ceiling |
| `axe` | `at` is the pivot: `length`, `width`, `swing` in degrees, `period` |
| `dragon` | Breathes fire every few seconds, and sometimes turns its head first. `at` is the mouth and `turn` points it: `reach`, `wide`, `every`, `push` |
| `drawbridge` | `at` is the hinge: `size`, and the `angle` it starts at. With `down` and `up` in seconds it moves by itself |
| `lever` | Hit it with a ball to work the piece called `target`. It holds a moving drawbridge down for 25 seconds |
| `whirlwind` | Lifts the ball and throws it roughly at `target`, `[x, y, z]`: `radius`, `height`, and `wobble`, how many degrees off it can be |
| `portal` | `radius`, and `to`, the `id` of the portal it leads to. `speed` sets how fast balls come out of this one. Balls come out of its front, towards its own negative `z` |
| `geyser` | Bubbles, then goes off, now and then: `radius`, `height`, `force` |
| `volcano` | Throws rocks at `over`, `[x, z, width, depth]`. They stay where they land |
| `falling` | A beam that comes down some time in the game and stays: `size`, `wait` as `[soonest, latest]` in seconds |
| `sheep` | In the way |
| `green` | `size` and `cup`: `[x, z]` of the hole from the middle. `at` is the middle of its underside |
| `script` | `file` in `courses/gadgets/`. See below |

### Planets

With a `planet` in the course there is no flat gravity. All planets pull at once, each
by `pull` x `radius` squared / distance squared. Up is away from the one that pulls
hardest where the ball is. On the ground only that one counts, so a big neighbour can't
drag a resting ball along.

- A spot can be anywhere on a planet, about 0.2 above the ground. Its direction is
  measured from the usual forward, made flat at that place.
- Something that stands on a turning planet has to turn with it, so make it a gadget.
  `Planet` has `turning`, `pull_at(at)` and `up_from(at)`, and
  `Planet.strongest(self, at)` finds the one that matters.
- A ball that hasn't come to rest after 25 seconds is lost. `lost_after` at the top of
  the file changes that. `area`, `lost_below` and `lost_above` still count too.
- Crates and rubble fall towards planets as well. Sheep, whirlwinds, volcanoes and
  the like still expect flat ground.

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

### No freezes in the middle of a shot

The first time a graphics card meets a kind of surface it stops to work out how to draw it. So the game draws everything on a course once behind the black screen before play starts, including what is hidden and the see-through version of every wall. A gadget that makes a new kind of material while you play, with a shader of its own, can hand it over early:

```gdscript
func looks_later() -> Array:
	return [_splash_material]
```

Plain `StandardMaterial3D` colours, see-through or glowing, are already covered.

Things a ride makes when it sets off count too: build them hidden at the start, or hand their paint over. `planet_ride.gd` does this for the hole it flies to: a gadget on a planets hole with a shader of its own returns that paint from `static func looks_ahead(course: Course) -> Array`, and keeps the shader in a `static var` so that it is the same one.

Gadget code stays loaded from one hole to the next, so whatever it keeps in a `static var` does too. Keep shaders, textures and models that several holes share there, and only the first hole has to load them. Never keep anything there that belongs to one game, such as nodes or damage.

## Ready for online

Online, one computer will run the game and everyone else will see what it says. New
gadgets should be ready for that:

1. Whatever moves by itself in a fixed pattern works out its place from the course's
   clock, `piece.course.clock`, in seconds. Don't nudge it a bit further each step, and
   don't count the time yourself. A gadget that is rebuilt is then still in step.
2. Chance that matters comes from `piece.course.dice`, never from plain `randf()`.
   Scattered scenery uses a fixed seed.
3. Anything that can touch a ball moves in `_physics_process`, not in `_process`.
4. Deciding that something happens and showing it are separate functions, and the first
   calls the second through `announce`.
5. Never look at the camera, the controller or the window to decide anything.
6. No more loose, rolling things than the hole needs.
7. The clock can go back up to 0.35 s, when somebody on another device hits: their shot
   counts as made when they saw it. So act on `due > last`, never on `due != last`. If that
   isn't enough, `piece.course.rewound` is sent when it happens. For two steps after it, no
   `AnimatableBody3D` can touch anything, and nothing goes back while a ball stands on one.

```gdscript
var _course: Course

func setup(piece: Piece) -> void:
	_course = piece.course

func _physics_process(_delta: float) -> void:
	position.y = sin(_course.clock * 2.0)

func _on_hit(ball: Ball) -> void:
	if ball.linear_velocity.length() > 9.0:
		_course.announce(self, &"shatter", [ball.global_position])

func shatter(at: Vector3) -> void:
	pass  # Take the pane away and throw the bits about.
```

Shuttles, blinkers, axes, cannons and planets already run on the clock. Older gadgets
don't need changing.

### Rides to the next hole

A gadget in the group `ride` can carry everyone from one hole to the next, in place of the next hole's tour. It needs all of these:

```gdscript
signal arrived                                    # everyone is at the next tee

var to := "seaside-pier_3-swing-boat"             # the course it goes to, without .json

func board(color: Color, from: Vector3) -> void:  # a ball has gone in, and gets on
func leave(camera: Camera3D) -> void:             # off it goes. The camera is yours to move
```

In a round it leaves after the scoreboard, but only when `to` really is the next hole. An empty `to` leaves after the last hole, before the final scores. Playing alone, it leaves a few seconds after your ball goes in. Players can skip it, and it gets cut off after 30 seconds.

With `var ahead := true`, the game puts the next hole together out of sight, from just after the hole is over, so that it's there when the ride is. Its pieces then get `setup` before the course is in the game: whatever needs the tree or the other pieces has to wait for `_ready`, and a `surface` won't work. In `lincoln_ride.gd` it's a key in the course file. The first time, all the holes it leads to are drawn before play starts.

With `var changes_over := true` as well, and a `signal halfway`, the next hole takes the place of this one when the ride emits that, at a moment when nobody is looking down. The pigeons do it as the jets go over. The ride itself stays until it has arrived. The next hole waits in the game but switched off, so anything in it that sets the light, or something else there is only one of, does that in `func lit()` rather than in `_ready`: see `lincoln_view.gd`.

A ride that comes down to the tee from behind a wall can also have `var in_sight: Variant = null`. Set it to the tee's place for the last second or so, and whatever hides the tee goes see-through, as it does when you play. The game does this by itself when a tour comes down to the ball.

## Buildings the camera stays out of

The camera goes through most walls, and they fade so that you see the ball. A gadget that builds houses along a street can keep it out of them instead: add a function to `course.buildings` that takes a place and says whether it's indoors. The camera then comes closer to the ball, unless that would put it on top of it. Two marks help with the fading: `set_meta("house", true)` on a mesh means none of it is ground, not even a window sill, and `set_meta("ground", true)` means it's a stretch of ground that can climb.

## Notes from the game

The game writes to `notes/`, next to this folder. Git ignores it.

| File | What it is |
| --- | --- |
| `note-001.jpg`, `note-001.json` | A drawing, with where the camera and ball were, and which pieces the pins and strokes are on. `around` lists what a circle goes round |
| `pins.json` | The pins standing in the course. Take one out once it is dealt with, or add one with `label`, `at` and `text` to point something out |
| `log.txt` | What was moved in the editor, and any problems |
| `open.txt` | The course that is open |

## Looks and models

- `sounds/` holds the recordings. The game itself uses the `golf-` and `crowd-` files (`scripts/sounds.gd` says when), and swapping one for another with the same name needs no new build, only a restart. `sounds/echoes.json` gives a course the echo of a `chapel`, `dungeon`, `cathedral` or `tunnel`: a course that isn't in it has none. The crowd sees a near miss coming if it knows where the cup is: a `green` or `planet` tells it, and a gadget with its own hole can too, with `func cups() -> Array[Vector3]` (see `square_gates.gd`). Where every sound came from is in `sounds/CREDITS.md`. This is a public repository, so only add sounds that anyone may pass on.
- `gadgets/music.gd` plays music on a hole. `songs` lists files in `sounds/`, and each new start begins with the next one. Give the next hole the same `songs` and the music plays straight on. `volume` is in decibels. With `far` it sounds like a band playing streets away. Songs are called `private-...` and git ignores them, because this repo is public, so a fresh copy of the game is quiet there.
- `gadgets/square_band.gd` is the brass band on Lincoln 2, playing along with `music.gd`. A `.beats` file beside a song, a list of the seconds that its beats fall on, keeps them in time. Without one they guess.
- `gadgets/ps1_look.gd` makes a course look like an old console game. Add it as a `script` piece near the top of the file. It picks a texture for every mesh by itself, and its settings are described at the top of the code.
- `gadgets/graveyard.gd` dresses up both lava dungeons: the dragons, the giant bones, the castle's trimmings. It finds most things by their ids, and the rest is in `PLACES` at the top of the code, which the piece can override. Nothing it adds can be hit.
- `gadgets/pier_look.gd` paints the seaside pier and dresses it: the town, the cruise ship, the lamps, the moving sea and sky. `day` is the time of day, from 0 (morning) to 6 (dusk), and it moves on by one during the ride to the next hole. It knows the pieces by their ids, and nothing it adds can be hit. The models come from `tools/models/pier.py`.
- `gadgets/pin_look.gd` gives the neon pinball table its finished look: the printed table, chrome, neon, the kid and the arcade. It touches nothing you can hit: set `"on": false` on the piece called `look` to get the plain blocks back. The models come from `tools/models/pinball.py`. What is printed on the table, and the light on it, come from `tools/models/pinball_print.py`: run that again after moving things on the table.
- `gadgets/underwater.gd` makes it plain that you are under water: light that fades into dark blue with distance, ripples of light, a waterline, bubbles off every ball and muffled sound. It works wherever there is water, on any course, and never changes how a ball moves. It doesn't bend or sway the picture, because that made people feel sick, so please don't add that. `"on": false` turns it off, and `clear` is how many metres you can see.
- `gadgets/city_look.gd` gives the neon street, the last train and the rooftops their finished look: the wet city, the adverts, the taxis and the rain. `model` says which of them. It touches nothing you can hit: set `"on": false` on the piece called `look` to get the plain blocks back. Each place is one big model with its light already in it, so after moving a piece that isn't a gadget, make it again: see `tools/models/neon/README.md`.
- `models/` holds `.glb` files made in Blender. Gadgets load them while the game runs, so a new model doesn't need a new build. The code that makes them is in `tools/models/`. To run it: `pip install bpy`, then `python tools/models/graveyard.py courses/models`.
- `castle-dungeon.json` has gadgets of its own, each explained at the top of its code: `eternal_putter.gd`, `skeleton_arm.gd`, `rack.gd`, `swinging_cage.gd`, `weak_wall.gd`, `portcullis.gd`, `rat_holes.gd`, `rotten_boards.gd`, `cell_bars.gd` and `dungeon_dress.gd`. `bones.gd` isn't a gadget: the others use it to draw bones, bars and chains. `dungeon_look.gd` gives the hole its finished look and touches nothing you can hit: set `"on": false` on the piece called `finish` to get the plainer version back.
- The underwater world's rides are all in `underwater_ride.gd`, one `kind` for each: `rock` (the ship hits one), `torpedo` (the airlock), `manta`, `taxi` (a small submarine with a claw), `pod` and `whale` (the ending, with the scores' last place getting a certificate). Its models come from `tools/models/rides.py`.
- The neon world's rides are all in `neon_ride.gd`, one `kind` for each: `slot`, `jackpot`, `drain`, `lift`, `beam`, and `scores` for the ending. It builds the next hole on the way, only to look at, and stops where the game's own camera starts.
- `neon_1-arcade.json` is one room with three aisles, and its gadgets all start with `arcade_`. `arcade_slot.gd` is a hole in a wall instead of the floor, which spits out balls that come in too fast. `arcade_dance.gd` (pads that kick while lit) and `arcade_claw.gd` (carries a ball to `to`, if it grabs in time) are handy on any course.
- `neon_6-inside-the-game.json` is three lanes on a giant arcade screen, and its gadgets all start with `game_`. `game_bricks.gd` (a wall that hard putts smash gaps in, for good), `game_belt.gd` (a moving floor) and `game_wrap.gd` (out of one edge, in at the other) are handy on any flat course.
- `neon_5-rooftops.json` is a row of roofs with nothing under them, and its gadgets all start with `roof_`. `roof_dish.gd` (a dish that a ball rolls down into, and that can be sunk into a floor), `roof_vent.gd` (puffs that push balls sideways), `roof_awning.gd` (throws a falling ball back up) and `roof_cradle.gd` (a lift between two floors) are handy on any course.
- `neon_4-last-train.json` is an underground station, and its gadgets all start with `metro_`. `metro_train.gd` stops with its doors open on both sides and leaves by the course's clock, with whoever is still on board. `metro_escalator.gd` drags a ball back down a `ramp` of the same size. `metro_glass.gd` (plain sheets of glass) and `metro_gates.gd` are handy on any course. `chance` on a piece means how often it is there at all, so a gadget needs another name for a chance of its own.
- `neon_3-street.json` is a street at night, and its gadgets all start with `street_`. `street_traffic.gd` runs the taxis and the lights by the course's clock: the crossings have to be a whole number of taxi gaps apart, or a taxi stops on one. `street_scooter.gd` ignores those lights and weaves round the bollards. `street_sign.gd` (neon letters) and `street_sweeper.gd` are handy on any course.
- `neon_2-pinball.json` is a pinball table, and its gadgets all start with `pin_`, plus `steel_ball.gd` for the steel pinballs. `pin_rail.gd` (walls that follow points), `pin_booster.gd` (a strip that pushes the ball along), `pin_drive.gd` (keeps a ball moving along a `pier_lane.gd` track) and `pin_saucer.gd` (catches a ball and flings it out) are handy on any course.
- `office_5-meeting.json` has gadgets of its own too: `kevin.gd`, who snores balls about, `laptop.gd`, which snaps shut and squirts them out, `doughnut.gd`, `paper_wave.gd` and `name_card.gd`. One real centimetre is 0.32 m there.
- The `mini-planets_*` holes end with `planet_ride.gd` (a rocket, cannon, comet, crate or escape pod that flies everyone to the next hole, which it builds in the background to fly into) or `black_hole_ride.gd` (the end of the world). `gravity_road.gd` is a road with its own gravity, along any path. `space_dress.gd` puts clay models on plain pieces and stands things along such a road, and changes nothing a ball can hit; the models are made by `tools/models/mini_planets.py`.
- `volcano_1-climb.json` has gadgets of its own too, each explained at the top of its code: `crater.gd` (the road and the rock), `rising_lava.gd`, `lava_blister.gd`, `boulder_man.gd`, `steam_pipe.gd`, `stone_organ.gd`, `glass_bridge.gd`, `lava_fall.gd`, `lava_stream.gd` and `steam_paddle.gd`. `volcano_dress.gd` gives it the finished look and touches nothing you can hit: set `"on": false` on the piece called `dress` to get the plain blocks back.
- `volcano_2-lair.json` is the dragon's lair, and its gadgets all start with `lair_`: `lair_road.gd` (the road, the lava and the walls), `lair_dragon.gd`, `lair_gold.gd`, `lair_knights.gd`, `lair_gong.gd` and `lair_burglar.gd`. Anything loud calls `hear` on the dragon, and at one he wakes up and breathes fire along the road. He can't breathe through anything solid, so the road is scorched where he can see it and clean where it is safe. `lair_dress.gd` gives it the finished look and touches nothing you can hit: set `"on": false` on the piece called `dress` to do without it.
- `basalt.gd` isn't a gadget: the volcano and the lair use it to draw columns of rock.
- The lava world's rides, all in the group `ride`: `floor_drop.gd` (the castle dungeon's green breaks off and falls into the volcano), `dragon_claw.gd` (a claw drags everyone from the climb into the lair) and `eruption.gd` (the ending, with the scores as jets of lava). `ride_kit.gd` isn't a gadget: they share it. `eruption.gd` gets the scores from the game's `hole_finished` signal, which comes just before the last ride leaves.
- The office is six holes, `office_1-desk.json` to `office_6-boss.json`, and `office_ride.gd` carries everyone between them (cable, post trolley, air tube, plughole, paper plane, golf cart). Every gadget is explained at the top of its code. By hole: `keyboard.gd`, `desk_mouse.gd` and `desk_phone.gd`; `cable.gd`, `shoe.gd`, `office_chair.gd` and `robot_hoover.gd`; `paper_feed.gd`, `scanner.gd`, `copier_panel.gd`, `shredder.gd` and `air_tube.gd`; `toaster.gd`, `kettle.gd`, `mug_tower.gd` and `sink.gd`; the meeting's, above; `newtons_cradle.gd`, `paper_slide.gd`, `boss_putter.gd` and `auto_return.gd`.
- `office_look.gd` gives the office its finished look and touches nothing you can hit: set `"on": false` on the piece called `look` to get the plain blocks back. Models hang on pieces by their id, and come from `tools/models/office_*.py`, one for each hole. Run that hole's script again after moving things, for example `python tools/models/office_boss.py courses`.
- `underwater_2-glass-tube.json` is a glass tube that floods: `glass_tube.gd`, `tube_cleaner.gd` and `shark.gd`. `reef_look.gd` gives it the finished look and touches nothing you can hit: set `"on": false` on the piece called `look` to get the plain blocks back.
- `underwater_3-wreck.json` is a shipwreck, with each gadget explained at the top of its code: `ship_deck.gd` (a road along points with a hull curling up beside it, or a round mast), `rotten_deck.gd`, `swinging_anchor.gd`, `capstan.gd`, `ship_cannon.gd` and `octopus.gd`. `sea.gd` puts a whole course under water. `lob.gd` isn't a gadget: others use it to throw a ball to a certain place.
- `underwater_4-jellyfish.json` uses the wreck's `ship_deck.gd` for its field, and has `jelly_field.gd` (drifting jellyfish that are bumpers, and vents that push everything about), `clam.gd` (swallows you and spits you out somewhere good) and `bubble_lift.gd`. The last two work on any course that is under water.
- `underwater_1-ship.json` is a dry ship on the move. `ship.gd` makes the sea, the rocks and the lean: the deck itself never moves, and balls and loose things get a push to the side instead (`lean_now()`), so `"lean": 0` turns it off. `deck_junk.gd` is a piano or deck chairs that slide about, `lifeboat.gd` carries a ball that hits it to a place you choose, and `pool.gd` is a swimming pool you can putt out of. `ship_look.gd` gives it the finished look and touches nothing you can hit: set `"on": false` on the piece called `look` to get the plain blocks back. The models come from `tools/models/ship.py`: run that again after moving the houses or the deck.
- `sea_paint.gd` isn't a gadget: the finished looks of the underwater holes use it for their paint and models, and `tools/models/deep_kit.py` for the shapes. `sea_bed.gd` is the same sort of helper for what lies round a hole: sand, reef, fish, bubbles and shafts of light. `wreck_look.gd` uses both, with models from `tools/models/wreck.py`. So does `jelly_look.gd`, with `tools/models/jelly.py`, `station_look.gd` with `tools/models/station.py`, and `trench_look.gd` with `tools/models/trench.py`.
- `underwater_5-station.json` is dry. `mopper.gd` sweeps balls about, `moon_pool.gd` is a hole that a submarine fills now and then, `sliding_door.gd` never shuts on a ball, and `squid.gd` twists a real stretch of floor (and makes the lights go out in some games). `flood_tank.gd` is a lift: come to rest on the float and it fills. `air_pipe.gd` carries a ball along a `path`. `glass_dome.gd` is only for looks.
- `underwater_6-trench.json` is in the dark. `deep_dark.gd` makes every ball a lamp and grows glowing plants along the edges, `whale_ribs.gd` is a tunnel of ribs that a hard hit knocks out, `anglerfish.gd` is a flag that eats you (it picks one of its `places` for each game, charges a stroke and spits you out further on), and `whale_green.gd` is a green that breathes. It has no `green` piece, because the cup is in the whale.
- Lincoln's rides are all in `lincoln_ride.gd`, one `kind` for each: `flock` (pigeons, with nine jets going over), `knight` (spears everyone on a lance), `sentence` (a judge, a warder and the prison door), `hoover`, `hound` (the dungeon's own hound and guard, from the moonlit dungeon up to the castle walls), `catapult` (the trebuchet, from the walls through a belfry window of the tower and off Great Tom) and `basket` (a workmen's basket, from the tower's trapdoor down to the west door of the nave with the boss). Those last two change the holes over halfway, so part of the way is in the next hole's own place: `way_in`, `bell` and `route`. They borrow the walls' `trebuchet` and `guards`, and `bong` from the tower's `works`. Each is the last piece of its course, called `ride`. The prison chapel has two hoovers: `ride` goes to the last hole, for the round, and `ride-down` goes to the moonlit dungeon. A round takes the one to its own next hole. Playing alone takes the first in the file. If a cup or the next tee moves, change `cup` or `tee` there too. The sounds are made by `hole-ideas/lincoln/rides/make_sounds.py` in the project folder.
- `lincoln_3-castle-yard.json` is the yard of Lincoln Castle, on its real map. Its gadgets all start with `yard_` and share one place and turn, so in all of them x runs across the yard and -z along it. `yard_track.gd` is the bumpy dirt the knights ride on, and its shape is in `yard_ground.gd`. `yard_people.gd` is the audience, two solid rows of it: a ball has to go round unless it bounces clean over their heads. `yard_joust.gd` runs two knights by the clock: the one going your way boots a moving ball on, the one coming back sends it into the crowd, and a ball lying still is left alone. `yard_arrows.gd` drops arrows that stay in the ground all hole, slow a ball down and turn it a little. `yard_dummy.gd` and `yard_tent.gd` (in at one door, out at the other) work on any course. `yard_models.gd` holds the yard's surfaces (planks, woven hurdles, canvas, stone) and reads its models. `yard_castle.gd` puts up the sky, the cathedral, trees and the castle's real buildings, `models/castle-yard-*.glb`. Until one of those files is there, `yard_blocks.gd` draws a plain building in its place, and it's always what a ball hits. The audience in `models/lincoln-audience.glb` is one joined-up crowd made from this course file, so it has to be made again if they move.
- `lincoln_4-prison-chapel.json` is the Victorian prison chapel. `chapel_room.gd` builds the whole fan-shaped room from the numbers at its top: five rows of stalls down to the floor, the rail round the green, the pulpit and thick walls. There's a ceiling that isn't drawn, so nothing leaves the room. The stalls are bouncy and the rows lean forwards, so balls keep tumbling. `chapel_people.gd` puts in the people from `models/lincoln-chapel.glb`: the prisoners, who pass on any ball that touches them, the chaplain, who swats balls back into the rows while looking up, but only those the hymn book really reaches (`reads` and `looks` are the seconds, `REACH` and `LUNGE` in the code how far), and the warder walking to and fro in front of the flag, who boots away any ball that gets too close, up to `BOOTS` times in a row. If the `guests` piece `lends` an "officer", that model takes the warder's place, here and beside the judge.
- `lincoln_5b-castle-dungeon-moonlight.json` is `lincoln_5-castle-dungeon.json` with its finished look: the same two rooms (`tower_bowl.gd`) and the same guard and hound (`tower_folk.gd`). `tower_look.gd` hides their plain blocks and draws the stone, the moonbeams, the candles and the heap of lost balls: `"on": false` puts the blocks back. `tower_lake.gd` is the water. It slows a ball and never loses it, `dry` and `slabs` are the parts that stay out of it, and the candle boats drift off when a ball bumps them. The light is baked into `textures/lincoln-dungeon-light-up.webp` and `-down.webp`, so it has to be made again if a wall moves.
- `lincoln_7-cathedral-tower.json` is a marble run down the inside of the cathedral's central tower. `clock_run.gd` is the run and the tower, all from the numbers at its top, and the other `clock_` gadgets ask it where things are. `clock_cog.gd` is a flat cog that carries balls round, and works on any course. `clock_works.gd` has the pendulum, the bells and the lift that brings back what falls in the hopper, and `clock_tour.gd` the tour party, who borrow the people of `lincoln_life.gd`. `clock_runner.gd` sends one of the private `guests` running all the way down and back up, over the bridge while the pendulum is out of the way. They're never solid, boot a rolling ball the way they're going, and jump over one that lies still or is near the bridge. `clock_look.gd` has all the surfaces and everything on the walls: cogs that mesh, windows, a clock dial that shows the real time from behind, lanterns that flare as a ball goes by, and small bells on cords, hung low over the run, that ring only when a ball hits them and never turn it. The lanterns aren't real lights: they light the corners of every shape, so a big flat thing needs enough corners. All the cogs whirl round when the clock strikes, every 40 seconds. The course sits in the nave's own coordinates, right above its crossing.
- `lincoln_6-nave.json` is the nave of Lincoln Cathedral at 1.6 times its true size. `nave_room.gd` puts up the model, everything solid (from numbers in the code, not from the model) and the 616 chairs, which only slow a ball down and fall over. `nave_moon.gd` is the seven metre moon: a hit brings it down, and so does the organ when a ball goes in. The light is baked into `models/lincoln-nave-*.webp`, one for each part of `models/lincoln-nave.glb`. Both come from `hole-ideas/lincoln-nave/models/` in the project folder: `make_nave.py`, `bake_nave.py`, then `light_files.py`.
- `lincoln_6b-nave-boss.json` is the same nave with a second stage. Once everyone is in, `boss_show.gd` holds the scores back, plays a minute of show cut to the music, and starts stage 2 on the same card. `boss_road.gd` is the road over the pit and everything the ball touches, `boss_giants.gd` the four singers, and `boss_look.gd` the crossing, the pit, the fog and the lamps. All times are seconds of the tune, at the top of `boss_show.gd`; what pushes balls goes by the course's clock alone. The singers' likeness and the tune are `private-` files that git leaves out: without them the singers are plain faced and the show runs on the clock. `sounds/boss-hits.json` has only the tune's loudness, drum and bar times, and `sounds/boss-voices.json` only how loud the choir and the orchestra are. `"skip_first": true` on the piece starts at stage 2.
