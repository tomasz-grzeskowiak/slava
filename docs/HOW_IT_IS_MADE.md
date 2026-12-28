# How SLAVA is made

[Back to the README](../README.md)

## Folders

| Folder | What is inside |
|---|---|
| `scripts/core/` | pure game logic without nodes: grid, grass, pathfinding, resources, unit places, cow brain, map loader, the set-up of a game, saved games |
| `scripts/defs/` | definition classes (`UnitDef`, `BuildingDef`, `CompanionDef`, `ItemDef`, `EconomyConfig`) |
| `scripts/world/` | map nodes: world, units, cows, buildings, apiaries, arrows, animal companions, artefacts, traps, palisades, towers, villages and the computer player, enemy director, fog of war, sound, the painted ground (`land_view.gd` and its shader), small stones and plants, woods, bridges, shadows, camera, selection |
| `scripts/world/views/` | what the player sees of a unit: animated people and animals |
| `scripts/scenery/` | what only pleases the eye: hours, lamps, clouds, snow and leaves, smoke and fire, birds, footprints, sparks |
| `scripts/net/` | the network game and the search for games in the local network |
| `scripts/ui/` | the interface and its look (`carving.gd`), the minimap, the menus and the village behind them, the advice and the end screen |
| `data/` | unit, building, companion and artefact definitions, economy numbers, maps, colours and life of the land (`looks.json`), lamps and roofs of the houses, the saved village of the first screen, names, faces |
| `assets/` | game-ready art, `manifest.json` (scale and anchor point of every still image), `people/` (pictures and baked motion of people) and `animals/` (packed frames of cows, the wolf and the dog) |
| `assets/ui/`, `assets/effects/` | frames, buttons, pointers, icons, the sign, smoke and fire, all drawn by `tools/draw_ui.py` |
| `assets/fonts/` | Bona Nova Bold for headings, with its licence |
| `assets/audio/` | sounds and songs made by `tools/make_sounds.py` |
| `art_src/` | the painted originals that the pictures of the game are made from, and the plans of the maps; Godot does not import this folder |
| `translations/ui.csv` | Polish and English texts |
| `tests/` | headless tests, a small test runner, the balance simulation and a drawing benchmark |
| `tools/` | Python and Node.js scripts: import of still art, people, heads and animals, the painted look, the large maps and the animals on them, the fortified camps, palisade pieces, artefact icons, buildings from four sides, the back of the tower, ZIP packaging, the browser version (`export_web.py`) and its page (`tools/web/`) |
| `docs/` | game design document 0.1 and technical decisions (in Polish), guides, pictures and films |

The art comes from the SLAVA art set (world illustrations, houses, animals and the people's motion library 1.0). The import scripts put the pictures the game needs into `art_src/`: `import_assets.py` the landmarks, trees and rocks, `import_buildings.py` the houses with their four views, the building site and the ruins, `import_items.py` the artefacts, `make_defences.py` cuts the palisade, gate and tower paintings into pieces that make a wall of any length, and `make_backs.py` makes the back of the watchtower and the flag. `import_motion.py` copies the needed clips and outfits; `clothes.py` cuts and dyes the clothes of each trade, `heads.py` puts the heads together from separate faces, hairstyles and hats, and `beards.py` adds the beards. `make_portraits.py` makes the coats, heads and hats of the portraits. `import_animals.py` packs the frames of the cows, the wolf and the dog: about 200 MB of source files become 31 MB. The scripts record the SHA-256 of their source files. The large originals stay outside the repository.

## How the painted look is made

The paintings of the art set stay as they are. `tools/ink.py` only makes them a little sharper and fuller when they are scaled down, and draws a thin dark contour around them, so that a cow, a house and a person stand out from the ground in the same way. `tools/draw_world.py` does this for all pictures of `art_src/` in a few seconds. It also makes what the art set does not have: trees for each season, birches and willows put together from the leaves of the painted oak, and small stones, ferns and mushrooms cut out of the painted groups.

A person is put together in the game from about 21 pictures, so a contour around each of them would cut the body into pieces. The alpha channel therefore holds two things, how much of a point the picture covers and how far it is from the edge, and `person_figure.gdshader` draws the outlines of all parts first and the pictures on top. The contour then goes around the whole person in every pose.

The ground is not a picture. `land.gdshader` paints it from the plan of the map: the shader knows how far each point is from water, a road or rock, and makes ragged shores, waves, grass, flowers and roads with ruts from that, so it is sharp at every zoom. The strokes of the brush come from the painted maps: `tools/make_brush.py` cuts patches of open meadow, water, sand and snow out of them, takes the colour away and lays them over each other until they make one picture without a seam. The shader adds it to the colours of a land in `data/looks.json`.

The stones and plants on the ground, about ten thousand on a map, are drawn by the graphics card in one go (`undergrowth.gd`).

Until version 0.13 the game looked like an ink drawing with flat colours. That made everything match, but it also threw away most of what was painted, so 0.14 went back to the paintings.

`tools/make_maps.py` makes the ten maps in about four seconds from a short description of each one: the roads and meadows of the painted map, and hand-drawn shapes for water, rock, fields and landmarks. The script adds ragged edges, forests, flower meadows, the two camps and the animals, and `fortify_camps.py` puts the palisade, the gates and the towers around the camp of the bandits. The same maps come out of every run.

The library has no poses with two axes, a great sword, a javelin or a sword without a shield. `tools/extra_gear.cjs` makes them by running the library's own motion code (it needs Node.js) with other weapons in the hands; `import_motion.py` calls it. With `--plain` the same script rebuilds the library's own poses, and all 9,456 compared poses came out byte for byte the same.

There is no sheepdog in the animal pack. `tools/render_dog.cjs` draws it with the pack's own program for the wolf, with another coat, ears, tail and a collar, after the dog painted in the art set.

## How the picture lives

Everything that moves around the game sits in one node, `Scenery`, which the world does not know about. It reads the game and never writes to it or uses its dice. A test plays the same war with and without it and compares the fingerprints of both worlds, so decorations cannot put a network game out of step.

Wind, waves, clouds and falling leaves are a few lines in shaders and cost almost nothing. A shadow is not a skewed copy of the picture: for each point of the ground `house_shade.gdshader` asks which point of the wall stands between it and the sun. Smoke was the only slow part. Drawing its circles anew took 2 ms a frame, and with a ready picture of a puff it is too little to measure.

## How people are animated

No finished frames are stored. A person is about 21 pictures (head, chest, sleeves, boots, tool) that are placed anew for each frame, like a paper doll. All people share the same poses, so a new outfit costs a few pictures instead of a new set of frames: people take 19 MB in total. Animals are different: their pack has finished frames, so the game keeps them as small pictures with 256 colours and draws one frame at a time (`AnimalLibrary`, `AnimalFigure`). `MotionLibrary` reads the data, `PersonFigure` draws one pose and fills in the steps between recorded frames, and `PersonView` picks the clip from what the unit is doing. The game logic does not know about pictures.

## The browser version

The same game also runs on a [web page](https://tomasz-grzeskowiak.github.io/slava/), with nothing to install: the campaign, scenarios, skirmishes, sounds and saved games. Only the network game is missing, because a page cannot open the ports it needs.

![The page before the game: the sign, the Play button and the most important keys over a painted village](screenshots/51-web-page.jpg)

To make the page yourself you need Python 3.14 and the export templates of Godot 4.8. The script needs only `web_nothreads_release.zip` from them:

```powershell
$env:GODOT = "C:\path\to\godot.exe"
python tools/export_web.py --templates C:\path\to\templates --serve 8060
```

It writes the page to `build/web/` and as `build/slava-<version>-web.zip`, and shows it at http://localhost:8060. The page is a folder of plain files: it needs no special server settings.

- **Size:** a visitor downloads 53 MB before the menu opens, 43 MB of the game and 10 MB of the engine. Six coats of cows, the wolf and the dog, another 23 MB, come while the menu is already open, and a game waits until they are there. The download starts while one reads the page, but not on phones and not in a browser that saves data.
- **Pictures:** the paintings are packed as WebP with a small loss; the version for the computer keeps them exact.
- **Time:** in Chrome on an imitated line of 50 Mb/s the game was ready after 10 seconds. From the public page, on a slow line of 4 to 9 Mb/s, it took one to two minutes. From "Play" to the menu it takes 4 to 5 seconds.
- **Speed:** measured in Chrome on the small graphics card of a laptop (Intel UHD) at 1600 x 900: a scenario runs at 77 to 84 frames a second, a late skirmish of four villages with 123 people and cows at 49 to 57. The missions of the campaign, measured for 0.17 in their first seconds: 48 (Wolf Ravines) to 69 (Meadow by the river).
- **What the page does for the engine** (`tools/web/page.js`): it answers a question that stopped every frame until the graphics card was idle, it leaves out two programs for three-dimensional scenes that took 1.8 seconds to build, and on very sharp screens it draws fewer points when a small card cannot keep up. In two of more than 30 test starts the browser took the graphics card away from the game, for a reason not found; the page then starts the game again, or later says what happened and offers a button.

`?lang=pl` or `?lang=en` in the address chooses the language; without it the page asks the browser.
