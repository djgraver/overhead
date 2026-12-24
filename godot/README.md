# Overhead in Godot

The same surfing game as the browser version in the folder above, rewritten for Godot 4.8 in GDScript: the same wave, surfer, controls, cameras, sizes and scores. The browser version stays as it is.

## Playing and building

- Open `project.godot` in Godot 4.8 and press play. It uses the Compatibility renderer, so it also runs in browsers and on older machines.
- To build it, install the export templates and run `godot --headless --export-release Web build/web/index.html` (make the folder first). The other presets are `Windows`, `macOS` and `Linux`; `build/` is not kept here.
- The browser build is a folder of files to put on any web server. If a host will not serve the `.pck` file, `node tools/page.mjs` turns it into a version that does without.

## Where things are

| | |
|---|---|
| `scripts/main.gd` | the course of the game, from the title to the score |
| `scripts/wave.gd`, `shaders/wave.gdshaderinc` | the shape of the wave, once for riding and once for drawing: change both together |
| `scripts/swell.gd`, `lineup.gd` | sets, sizes, and the sea from above |
| `scripts/player.gd`, `bot.gd` | riding, falling and scoring |
| `scripts/steering.gd` | mouse, keys, touch and gamepad |
| `scripts/surfer.gd`, `motion.gd`, `body_mesh.gd` | the surfer's body and how it moves |
| `scripts/cameras.gd`, `gfx.gd`, `spray.gd`, `trail.gd` | cameras and drawing |
| `scripts/hud.gd`, `size_slider.gd` | everything written on the screen |
| `scripts/sound.gd` | the sea, from loops of filtered noise |

## Tests

Each is a scene in `tests/`, run like `godot res://tests/hands.tscn`. The top of each script says what it takes after `--`.

- `hands` plays whole waves by mouse, keys and touch, and says what went wrong.
- `parity` rides 46 waves and strikes 10 poses next to the browser version's answers, which `node tools/rides.mjs <folder>` writes. It can run with `--headless`.
- `screens` keeps a picture of every screen; `pairs` (with `moments.json`) and `look` (with `shots.json`) draw fixed moments to compare by eye.

`node tools/bake.mjs` compares the tables in `assets/data` with the browser version, and writes them again with `--write`.

## Made with

The surfer's body is from MakeHuman, released CC0. The typeface is Archivo, under the SIL Open Font License in `assets/fonts/OFL.txt`.
