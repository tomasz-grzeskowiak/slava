# What works in SLAVA

[Back to the README](../README.md)

What the game does in version 0.17, the newest first.

New in 0.16 and 0.17, the campaign:

- **Eight missions, eight ways to win:**

| | Mission | What it asks for |
|---|---|---|
| 1 | Meadow by the river | learn to lead a village, from the fourth cow to the second raid |
| 2 | Milk Valley | a shepherd brings home at least three of five stolen cows, which all have a name and somebody who missed them |
| 3 | Golden Fields | a village at a crossroads: time until dusk to prepare, then five raids from four sides until dawn |
| 4 | Wolf Ravines | no village at all: a handful of people and two wolves free eight captives and burn a camp |
| 5 | Veles' Marshes | take a cart of amber, lead it to the seventh barrow, hold the hill, and then decide what to do with the amber |
| 6 | Perun's Pass | six carts go down two winter roads, and at least four have to be stopped |
| 7 | Kupala's Island | put milk and honey aside for a feast, light four bonfires and keep three of them burning |
| 8 | Oak Stronghold | an army, two of four gates, and the chief himself |

- **A decision with a price:** whoever gives the amber back gets help from the valley in the last three missions. Whoever keeps it begins them with more milk and honey, and with more enemies. The question cannot be skipped, and the ending remembers the answer.
- **A chief who can be beaten in parts:** he stuns with his shield and has far more health than anybody else, but his wounds do not heal, so a storm that failed was not for nothing. He gives up and lives.
- **Goals in stages:** the panel in the corner lists the goals of the present stage, how much is done, and the time until dusk, dawn or the next raid. The advice below follows the goals.
- **Told by eight painted heroes** with stories before and after a mission and a few sentences in the middle of it, in Polish and in English.
- **People who go on:** see above. The game remembers the campaign when it is closed, and a mission can be saved and loaded in the middle like any other game.
- **Missions are data:** the story, goals, raids, carts and people of a mission are one file in [`data/campaign/`](../data/campaign), without code.

New since 0.12: the picture and the browser version. The rules, the prices and the difficulty of the scenarios are those of 0.12, but two faults were mended. On Dragon Lake the middle of the first village was a gap between the barn and the well where nobody could walk, so a computer that played there could not call people home. And after a won skirmish the counters of cows and people broke.

- **Day and night:** a day lasts ten minutes. The light turns from white to gold, shadows get long, and at night lamps shine in the windows and doors. Nobody sees less at night, and the hours can be switched off. Veles' Marshes and Kupala's Island keep their evening.
- **A living land:** gusts of wind run over the grass and the trees, clouds cast shadows, and every season has something in the air: seeds, autumn leaves, petals or snow. Water has waves at the shore, reeds, water lilies or ice floes. In winter snow lies on the roofs.
- **A living village:** smoke rises over the houses, bees fly around the hives, butterflies over the flowers, storks, cranes, gulls or crows cross the sky, and people leave footprints in snow and sand and dust on the roads.
- **Fights that can be seen:** blows throw sparks and splinters, a badly damaged house burns until somebody repairs it, and a falling one leaves a cloud of dust and planks.
- **Shadows that belong:** the shadow of a house is computed from its picture as two walls on the edges of the plot, so it starts where the wall stands and moves with the sun.
- **Carved interface:** panels are boards in a carved frame, with strips of embroidery, and the pointer shows what a click will do: walk, attack, build or nothing. Titles and names are set in Bona Nova, a Polish typeface. The camera glides, and zoom goes to the place under the pointer.
- **First screen:** a real village lives behind the menu. It is a saved game that two computers play on.
- **For slower computers:** full decorations and the hours can be switched off in the game menu (F1).

From the versions before:

- **Computer villages:** a computer player looks at its village every second or so, buys the first thing its village lacks, finds a plot and lays a road to it, promotes people, picks up artefacts, sends archers up the towers, calls everybody home when the village is attacked, and sends an army when it is stronger than its target. It gives the same orders as you and gets nothing for free, but it does know the whole map. The levels differ in speed, size and courage, not in rules.
- **Teams:** up to four villages on each of the ten large maps, alone or allied, each with its own colour. Allies share what they see and do not fight each other.
- **Network game:** every computer plays the whole game by itself and only orders travel, in turns of a tenth of a second. Every second the computers compare a fingerprint of their worlds; if one is out of step, it gets the state of the host and the game goes on.
- **Fog of war:** unknown land is blank parchment with a torn, inked edge, and land that nobody watches is hatched and hides strangers. It belongs to skirmishes and network games; the campaign and the scenarios keep the open map.
- **Sound and music:** 23 kinds of sounds and three songs, all computed by one script (`tools/make_sounds.py`): plucked strings, a pipe and a drum. The calm song gives way to the war song when people fight near the camera.
- **Saved games:** F5 saves and F9 loads. The game also saves itself every three minutes and when you leave, and the menu offers to go on.
- **Charge:** an army sent with **F** and a click on the ground walks together and fights whoever it meets.
- **Quick keys:** groups on 1 to 9, the next idle woodcutter (N), the place of the last alert (Space), home (H), speed from 1 to 4 (+ and −).
- **Help in the game:** a line of advice says what the village lacks most, and the game menu (F1) lists the keys and has the volume of sounds and music. After a skirmish a table compares the villages.

- **Two trades in every house:** the forest hut (before: woodcutters' hut) also trains herbalists, and shepherds moved from the barn to the homestead (before: hunters' hut).
- **Healing:** a herbalist walks to the wounded by herself, also in a fight, and gives one person 6 health every 4 seconds; a healer treats up to four at once. A witch heals too and curses the enemies her friends fight against.
- **Shrine:** it costs 100 milk. The lightning of a priest strikes the place where the target stands and every enemy around it, but spares your own people. It is the best weapon against houses, towers and palisades: one bolt breaks several stakes.
- **Music:** everybody in the circle of a gusli player strikes faster; two players do not add up, the better one counts. The panel of each person says what they hear.
- **A fortified camp:** on every map the bandits have a palisade, a gate wherever a road goes in, and two watchtowers with archers. Their gate opens only for them. People whom you send to attack the camp break through where the way is shortest, and nobody attacks the wall without an order.
- **An army arrives together:** on a long way the quick ones slow down until the others are near. Before, people reached the camp one by one: on Golden Fields the same army of specialists lost four games out of four, and now it wins all four.
- **Helpers stay behind:** herbalists and musicians in a group that attacks follow the nearest fighter instead of walking to the enemy.
- **A painted world:** nine lands, each with its own colours taken from a painted map: a milk valley, an amber coast in autumn, a marsh at dusk, a snowy pass, a lake, golden fields, a red canyon, a grove in blossom and a midsummer night. Stones lie along the water, and ferns and mushrooms grow at the edge of the woods. See [How the painted look is made](HOW_IT_IS_MADE.md#how-the-painted-look-is-made).
- **Large maps:** each of the ten maps is a grid of 224 × 224 cells. People can walk everywhere except on water, rock and in thick forest: 53 to 85% of the cells, depending on the map. They can walk behind trees and rocks, too.
- **Minimap:** the whole map in the corner, with your people, cows and houses, the bandits and the wild animals. A click or a drag moves the camera, and a place under attack blinks.
- **Eighty villagers with names:** ten for each of the eight first trades, with a face, hair and beard that fit together.
- **Trades you can tell apart:** woodcutters are broad and wear leather aprons, archers are slim and green, warriors wear red, spearmen blue, shepherds white wool, priests carry a tall staff and gusli players their instrument. Bandits are black from head to foot and stand on a red ring, and their palisade and towers are dark, too.
- **People who storm the camp defend themselves:** those nearby turn on an attacker together and then go back to the camp. Whoever breaks a wall or a tower finishes that first, so two towers do not make people run to and fro.
- **Warriors' hut:** two trades with a sword and a spear. The *warrior* becomes a *swordsman* with a great sword, whose wide cut hits two more enemies, or a *shieldbearer*, who takes 40% less damage and can stun with the shield. The *spearman* strikes from farther away than anybody with a sword and becomes a *javelineer*, who throws from 4.5 cells and still thrusts up close, or a *guard* with a shield and 30% less damage taken.
- **Shepherd:** does not fight. Cows within 5 cells graze twice as fast. With a sheepdog the care reaches 8 cells and the cows in it walk 30% faster. A ring on the ground shows how far the care reaches. A right click on a wild cow, a wild wolf or a cow of the bandits sends the shepherd to call it. Every map has two stolen cows by the camp, three wild cows and at least one wolf.
- **Wolf and sheepdog:** both walk beside their person, sit down when nothing happens and run into a fight. The wolf bites every 1.8 seconds and slows the enemy down. The dog bites weakly and is there for the herd. A homestead keeps four animals.
- **Animals move:** cows graze, chew, turn their heads, walk, run and fall, in eight directions, and come in nine coats. The first cows of a village never look the same.
- **Gates with three settings:** automatic, always open or always shut. A gate that stays open lets the bandits in too.
- **Moving and demolishing:** any building can go to another free place that fits the rules. It costs no milk, but it arrives half finished, free woodcutters put it up again, and until then nobody is trained there. Its people, its animals and its queue stay. Moving does not repair a damaged house. Demolishing gives back half of the milk, less for a damaged building and all of it for a site; the people live on. The well, the churn and the trough can be moved at once.
- **Artefacts:** seven weapons and tools lie on the maps, each for one trade and with a power from 1 to 3. A free person within 8 cells takes one that suits them and is stronger than their own, and leaves the old one on the ground. Nobody goes for one while an enemy is near. The panel shows what a person carries and what it does; **Put down** gives it to somebody else.
- **Woodcutters repair by themselves:** a free woodcutter, carpenter or axeman mends a damaged building nearby and then walks back to where they stood. An order from the player always comes first.
- **Rally flags:** every building that recruits has a flag. New people walk to it, a new cow grazes there.
- **Buildings face four ways:** the barn, the three huts and the shrine are painted from all four sides, so a road can come to a hut from anywhere. **R** turns through all four, and the ghost picks a side with a road by itself. An arrow shows where the door is, also when it is behind the house.
- **Building in three steps:** a stone foundation, log walls, the frame of the roof, and then the house. A destroyed house leaves burnt ruins for a while; you can build on them at once.
- **Maps that are easy to read:** roads are light with a dark edge, every thick forest has a rim of trees, a road crosses water on a bridge with rails, and the pointer changes over places where the selected people cannot go.
- **Ten maps:** a menu shows them with a short description. On every map a road comes in at one edge and leaves at another; a test walks it.
- **Palisade and gates:** draw a line and the woodcutters build it piece by piece. Where it crosses a road it gets a gate, which opens by itself for your people and cows and stays shut for bandits. Bandits walk round a short wall and break through a closed ring.
- **Watchtower:** one person climbs it, best an archer. From up there they see 3 cells and shoot 2 cells farther, and bandits have to bring down the tower first.
- **Group orders:** several woodcutters work on one building and then go on to the next site nearby. A group of hunters shares out the traps. One click promotes as many people of a group as the honey is enough for, those with the most kills first.
- **Double click takes the whole trade:** woodcutters, carpenters and axemen together, or archers, marksmen and hunters together, as many as are on the screen. The same goes for the other trades with their specialists.
- **Healing:** whoever has not fought for 8 seconds gets back 1% of their health a second. This is true for bandits too.
- **Roads:** drag on the map and the selected woodcutters lay a road, straight or with one bend. The preview shows where it can go. People walk 40% faster on it and choose it when that saves time; so do the bandits. A road costs no milk, only time, and it takes grass from the cows and flowers from the bees. A right click takes a piece away, and **Remove road** a whole line, but never the last piece in front of a hut. Bridges are as quick as roads.
- **Buildings have a front and can be turned:** the front of a hut and of a tower must touch a road. A standing building can be turned too, a hut only to a side with a road.
- **Targets are marked:** an enemy or an enemy building gets a red mark under the cursor and as long as the selected people attack it, and the panel shows its name and health. In a crowd the click takes the enemy, not your own person in front of them.
- **Specialists:** honey turns a person into one of two specialists, and a promotion never makes anything worse: a test compares every number with the trade before it. The *axeman* swings an axe in each hand; every third blow uses both and hits two enemies. The *carpenter* builds and repairs twice as fast. The *marksman* shoots from 8 cells instead of 5, does the same damage as an archer up close and two thirds more from 3 cells on. The *hunter* lays up to three traps that hurt an enemy and hold them for 4 seconds, and an animal hits twice as hard at a hunter's side. Everybody keeps their name, face, place in the building, kills and wounds.
- **Animal companions:** an animal costs milk and works like an item that can be picked up, put down and passed on. The falcon sits on the shoulder, lets its person see 3 cells farther, and every 5 seconds strikes an enemy by itself. One person has one animal. When a person falls, the animal waits there for somebody else.
- **Flower meadows and honey:** every map has meadows with visible flowers, and an apiary can stand nowhere else. Every cell in bloom within four cells gives 0.3 honey a minute. A grazed cell loses its flowers until the grass grows back, so cows and bees compete for the same ground. Two apiaries on one meadow share its flowers.
- **Motion:** people stand, look around, run, keep a fighting stance, strike in three ways, shoot, get hit, fall, hammer and cheer, in eight directions. The damage lands on the frame where the axe hits, and an arrow leaves the bow when the string is let go. Feet do not slide, because steps follow the distance covered.
- **Everyone has their own face:** faces, hats and outfits are separate layers (152 faces, 15 hats and 49 outfits in the data), so neighbours look different and a promotion changes the clothes, not the person. The portrait in the panel is a bust of its own: a coat in the colours of the trade and of the side, the person's own head and the hat of the outfit, in the full size of the art pack.
- **Combat:** melee and bows (arrows fly to the target), health bars, hit flashes, death. A new order breaks off a swing; stepping out of reach avoids the blow. Units defend themselves and stop chasing after a few cells. A death frees the unit's place in its building, and the end screen names the fallen.
- **Building:** construction sites cost milk, block their plot and grow as woodcutters work; buildings can be damaged, repaired and destroyed. A ghost shows green or red where a building fits, and the hint says why it does not.
- **Enemy:** camp guards with a leash, raids that grow wave by wave and get an archer from the third wave, archers in two towers, guards that come back over time. Raid timing comes from the map file.
- **Scenario:** objective panel, next-raid timer, alerts when the herd or village is attacked, pause (P), victory and defeat screen with time, milk, kills and the fallen, and **Play again**.
- **Maps are JSON files** with one character per cell: grass, flower meadows, forest, water, bridges, sand, marsh, grain, rock and single trees.
- **Camera:** WASD or arrow keys, screen-edge scrolling, middle-mouse drag, mouse-wheel zoom towards the cursor.
- **Selection:** click, double click for a whole trade, drag box, Shift to add. Selection rings, health bars and a panel with portrait, name, health and status.
- **Movement:** A* pathfinding on the grid with path smoothing (0.3 ms for a route across the small map, up to 2 ms for the longest one on a large map), people who pass each other on the right, and a group order that gives each unit its own cell.
- **Milk economy:** each cow finds the best free grass nearby, grazes, walks to the barn and gives 10 milk. Grass regrows slowly, and grazed land turns pale on the map. A right-click sends cows to a new pasture.
- **Recruitment:** a building has four unit places. A recruit costs milk and takes a few seconds; a fifth unit is refused, and an unfinished building cannot recruit.
- **Individual units:** villagers get Old Slavic names (cows get folk names like Krasula or Mućka) and keep their own look.
- **Polish interface**, with English already working (`--locale=en`).
- **Data-driven:** units, buildings, economy numbers, maps and names live in `data/` and can be edited without touching code.
