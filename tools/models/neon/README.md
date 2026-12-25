# The finished look of the neon city

These draw the neon concept pictures, and turn the same scenes into the models that `courses/gadgets/city_look.gd` shows. They need `bpy`, `numpy` and `pillow`, and Bungee, Monoton and Pacifico from Google Fonts in a folder `fonts` here. `GAME` is the folder of the game, for the scripts that read a course.

1. `python ads.py ~/art/ads` draws the adverts.
2. `python street_art.py crossing picture.png` draws a concept picture. Each hole has its own `*_art.py`.
3. `python to_game.py street_game street out 32` builds `out/street.glb` with its light worked out, and `out/ads.jpg` and `out/wall*.png`. `street_parts` builds what moves, and `rides_parts` what the rides between the holes are made of. Use -1 for 32 to keep the light from last time after a small change.
4. `python mirror.py street_game out/street-sides.jpg` draws what the wet ground reflects.

They go into the game as `courses/models/neon-*.glb` and `courses/textures/neon-*` and `*-sides.jpg`.
