<p align="center">
  <a href="https://tomasz-grzeskowiak.github.io/slava/"><img src="docs/media/title.webp" width="100%" alt="The first screen of the game: the carved sign SLAVA over a village where night falls, lamps light up and woodcutters build a house"></a>
</p>

<h1 align="center">SLAVA: milk and honey</h1>

<p align="center">
  A real-time strategy game from a Slavic fairy tale, where cows pay for the army.<br>
  Made in Godot 4. Runs on the computer and in the browser.
</p>

<p align="center">
  <a href="https://tomasz-grzeskowiak.github.io/slava/"><img src="docs/media/play-button.png" width="280" alt="Play in the browser"></a><br>
  <sub>53 MB, nothing to install. You need a computer with a mouse and a keyboard.</sub>
</p>

<p align="center">
  <a href="#the-campaign">Campaign</a> ·
  <a href="#under-the-hood">Under the hood</a> ·
  <a href="#run-it">Run it</a> ·
  <a href="docs/HOW_TO_PLAY.md">How to play</a> ·
  <a href="docs/GALLERY.md">Gallery</a> ·
  <a href="#limits">Limits</a>
</p>

---

Your cows graze, walk home and give milk. Milk pays for houses and people, bees make honey, and honey turns a woodcutter into an axeman or a carpenter. Everybody has a name, a face and a job, and whoever falls does not come back. Then bandits come for the cows.

**8** campaign missions · **10** large maps · **24** trades · up to **4** villages in one war · **333** automated tests · Polish and English

**Author:** Tomasz Grześkowiak, with AI support in coding and in making the graphics · [Portfolio](https://tomasz-grzeskowiak.github.io/) · [LinkedIn](https://www.linkedin.com/in/tomasz-grzeskowiak)

SLAVA is strongly inspired by *Polanie* and *Polanie II*, two Polish strategy games in which milk pays for the army. The code, the maps and the pictures are its own.

## See it in motion

<table>
  <tr>
    <td width="50%"><img src="docs/media/milk.webp" width="100%" alt="Cows graze by the barn, bees fly around the hives and woodcutters begin a new house"><br><b>Look after the herd.</b> Cows find the best grass by themselves and bring the milk home.</td>
    <td width="50%"><img src="docs/media/shrine.webp" width="100%" alt="Four woodcutters put up a shrine: a stone foundation, log walls, the frame of the roof and the finished house"><br><b>Build a village.</b> A foundation, log walls, a roof, and smoke over a new shrine.</td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/media/storm.webp" width="100%" alt="An army storms a camp in the snow: lightning strikes the towers, they burn and fall"><br><b>Storm the bandits' camp.</b> Priests call lightning, and burning towers fall.</td>
    <td width="50%"><img src="docs/media/war.webp" width="100%" alt="Two armies fight in the middle of a village on an autumn coast"><br><b>Go to war with other villages.</b> The computer players keep cows and build by the same rules as you.</td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/media/cart.webp" width="100%" alt="A cart full of amber with four guards rolls down a snowy road"><br><b>Stop the carts of amber.</b> Every mission of the campaign has goals of its own.</td>
    <td width="50%"><img src="docs/media/fog.webp" width="100%" alt="The fog of war draws back like a torn parchment, and an enemy army walks out of it"><br><b>Look into the unknown.</b> Land that nobody has seen is blank parchment.</td>
  </tr>
</table>

All films and pictures come from the running game. For the films a script set up some of the scenes and hid the panels, a few run faster than the game, and in the wars computers play all the villages.

## Eight trades, sixteen specialists

<img src="docs/media/trades.jpg" width="100%" alt="Eight groups of three people on a meadow: woodcutter, archer, warrior, spearman, herbalist, shepherd, priest and gusli player, each with the two specialists they can become">

Each group shows a trade and the two specialists it can become. From the left, above: woodcutter, archer, warrior, spearman. Below: herbalist, shepherd, priest, gusli player. A promoted person keeps their name and face, and a promotion never makes anything worse: a test compares every number. [What everybody can do](docs/HOW_TO_PLAY.md#trades)

## Nine lands

<img src="docs/screenshots/50-lands.jpg" width="100%" alt="Nine lands: a valley with a river, an autumn coast, a marsh at dusk, a snowy pass, a lake, golden fields, a red canyon, a grove in blossom and a midsummer night">

Every land has its own colours and plants, and every season something in the air: seeds, leaves, petals or snow. A day lasts ten minutes: shadows grow long, and at night lamps shine in the windows. The ground is painted by a shader while you play, so it stays sharp at every zoom. [How the painted look is made](docs/HOW_IT_IS_MADE.md#how-the-painted-look-is-made)

## The campaign

<table>
  <tr>
    <td width="50%"><img src="docs/screenshots/53-story.jpg" width="100%" alt="The gusli player begins the story of the second mission"></td>
    <td width="50%"><img src="docs/screenshots/57-choice.jpg" width="100%" alt="The witch asks what to do with the amber: give it back to the ancestors or keep it for the village"></td>
  </tr>
</table>

*The Valley of Seven Meadows* has eight missions, told by eight painted heroes. After a victory you choose three people who go on to the next village and keep their name, promotion and animal. One decision in the middle changes the last three missions.

You bring home stolen cows, survive a night of raids, free captives without having a village, lead a cart through the marshes, guard bonfires on a midsummer night and make a chief give up. You can also open a mission straight away: [the marshes](https://tomasz-grzeskowiak.github.io/slava/?chapter=marsh), [the last storm](https://tomasz-grzeskowiak.github.io/slava/?chapter=stronghold).

There are three more ways to play:

- **Scenarios:** eleven maps where you hold back raids and win by burning the camp of the bandits.
- **Skirmish:** one to three computer villages on three levels, alone or in teams, with fog of war.
- **Network game:** up to four people in one local network, with computers on the free places. This one is only in the version for the computer.

## Under the hood

```mermaid
flowchart LR
    You([You]) -->|clicks and keys| Desk[OrderDesk]
    Desk -->|game for one| World
    Desk -->|network game| Net[NetGame<br/>ten turns a second]
    Net --> World[World.tick<br/>30 steps a second]
    Mind[VillageMind<br/>computer players] -->|the same orders| World
    Quest[Quest<br/>missions as data] <--> World
    World <--> Snap[Snapshot<br/>the whole game as data]
    Snap <--> Saves[(Saved games)]
    Snap -->|repairs a computer<br/>that is out of step| Net
    World -->|read only| Scenery[Scenery<br/>light, weather, smoke]
```

The whole game moves in one step function that needs no window. That is why tests can play whole wars, a saved game goes on exactly like the original, and several computers can count the same world.

| The problem | The solution | The result |
|---|---|---|
| In the browser every frame waited for the graphics card. | Measured it, found one question that the engine asks in every frame, and made the page remember the answer. | 9.5 of the 11.8 ms of work in a frame are gone. |
| One map ran at 20 frames a second. | Cut its bridges into short parts, so that the engine skips those off the screen. | 2,957 drawing commands became 159, and 20 frames a second became 51. |
| Up to four computers have to see the same war. | Only orders travel. Once a second the computers compare a fingerprint of the world, and one that is out of step takes over a snapshot ([`net_game.gd`](scripts/net/net_game.gd)). | A test puts a player out of step on purpose, and the game goes on. |
| Can every mission be won, and does it matter what you do? | Wrote a player that follows the goals and one that does nothing, and let them play. | In missions 4 to 8 the first won 48 of 48 games, the second 0 of 10. |
| Decorations must never change a game. | Put light, weather and smoke into a node that only reads the world. | A test plays the same war with and without them and compares both worlds. |
| 24 trades and 80 ready characters would need thousands of frames. | Built people like paper dolls: about 21 pictures each, placed anew in every frame, with shared poses. | All people together take 19 MB. |

Computer players look at their village every second or so, buy what it lacks, lay roads, promote people and send an army when it is stronger than its target ([`village_mind.gd`](scripts/world/village_mind.gd)). Missions, units, houses and maps are data files in [`data/`](data) that can be changed without touching the code.

Made with Godot 4.8, GDScript, shaders, Python and JavaScript: about 19,600 lines of game code, 7,000 lines of tests and simulations and 4,700 lines of [Python tools](tools) that prepare the pictures, draw the maps, compute the sounds and build the web page.

## Run it

You need [Godot 4.8](https://godotengine.org/download) (standard build, not .NET). Import `project.godot` and press **F5**, or in a terminal:

```powershell
godot --path .
```

The tests run without a window:

```powershell
godot --headless --path . --import
godot --headless --path . -s res://tests/run_tests.gd
```

The first import prints a few errors about missing translation files. They are harmless: Godot creates the files during the same import.

## Limits

SLAVA is a prototype, version 0.17.0. The most important gaps:

- Nobody but the author has tried the campaign. Its difficulty was set with tests and a scripted player, so it may be too easy or too hard for others.
- The browser version was tried only in Chrome on Windows. On the built-in graphics of a laptop the missions run at 48 to 75 frames a second, and on battery much slower.
- The network game was tried with several windows on one computer, not with real computers in a network.
- The sounds and songs are computed by a script, and nobody has judged them by ear yet.

[The full list](docs/LIMITS.md) is long and honest.

## Read more

| Document | What is inside |
|---|---|
| [How to play](docs/HOW_TO_PLAY.md) | the first steps, all keys, the table of trades |
| [What works](docs/FEATURES.md) | every feature, the newest first |
| [How it is made](docs/HOW_IT_IS_MADE.md) | folders, the painted look, moving people, the browser version |
| [Tests and measurements](docs/TESTING.md) | what the tests cover, simulations of missions and maps, demo runs |
| [Gallery](docs/GALLERY.md) | more than 40 pictures of the game |
| [Design document](docs/GDD-0.1.md) and [decisions](docs/DECISIONS.md) | the plan of the game and 118 decisions with their reasons and price (in Polish) |

## Credits

Author: Tomasz Grześkowiak (concept, game design, art direction and code). Maps, buildings, animals and people come from the SLAVA art set made for this project.
Engine: [Godot Engine](https://godotengine.org) (MIT licence).
Font of the headings: Bona Nova by Capitalics, Mateusz Machalski and Andrzej Heidrich, from [Google Fonts](https://fonts.google.com/specimen/Bona+Nova) (SIL Open Font License 1.1, see `assets/fonts/OFL.txt`).
