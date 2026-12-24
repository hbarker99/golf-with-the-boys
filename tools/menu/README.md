# The menu's island

`menu/isle.glb`, `menu/hats.glb`, the words on the flags and the dimples are made here, from the
first sketch of the menus. The game only needs what is in `menu/`. Come here to change the island.

1. `npm pack three@0.160.0`, and put these from it next to `world.js`: `build/three.min.js`,
   `examples/jsm/exporters/GLTFExporter.js` and `examples/jsm/utils/TextureUtils.js` (as `utils/TextureUtils.js`).
   Copy `menu/title.ttf` here too.
2. Serve this folder on port 8124, for example with `python3 -m http.server 8124`.
3. `node run.js` (needs Playwright). It writes to `/tmp/isle`. Copy the files into `menu/`.
4. Open the project in Godot, or run `godot --headless --import`.

- `world.js` is the island itself, and the hats.
- `export.js` joins everything that never moves into one mesh, and keeps the parts that do by name.
  `scripts/menu/isle.gd` finds them by those names, and has a copy of the road that `export.js` prints.
