# SLAVA: milk and honey

A 2D real-time strategy game set in a fairy-tale world of the early Slavs, built in Godot 4.
The economy runs on milk: cows walk out to graze, come back to the barn and give milk, and milk pays for a small band of named villagers.

SLAVA is strongly inspired by *Polanie* and *Polanie II*, two Polish strategy games in which milk pays for the army. The code, the maps and the pictures are its own.

**[Play it in the browser](https://tomasz-grzeskowiak.github.io/slava/)** (53 MB, a computer with a mouse and a keyboard, nothing to install)

**Author:** Tomasz Grześkowiak, with AI-assisted coding · [Portfolio](https://tomasz-grzeskowiak.github.io/) · [LinkedIn](https://www.linkedin.com/in/tomasz-grzeskowiak)

**Status:** prototype 0.17.0, for the computer and as a [web page](#play-in-the-browser). There are four ways to play:

- **Campaign:** *The Valley of Seven Meadows*. Eight missions, each with its own goals, told by painted heroes. After a victory you choose three people who go on to the next village, and one decision in the middle changes the missions after it.
- **Scenarios:** eleven maps where bandits raid your village and you win by storming their fortified camp.
- **Skirmish:** up to three computer villages on the same map. They keep cows and bees, lay roads, build houses, promote people and go to war by the same rules and at the same prices as you.
- **Network game:** up to four people in one local network, together or against each other, with computers on the free places.

The herd makes milk, bees make honey, woodcutters lay roads and build, and people of eight trades are promoted to one of sixteen specialists. Herbalists heal, priests call lightning, gusli players make everybody around them quicker, and falcons, wolves and sheepdogs go with their people. The honest gaps are listed under [Limits](#limits).

![The first screen: the sign of the game and, behind the menu, a village that lives its own life](docs/screenshots/47-title.jpg)

## Under the hood

- **Computer opponents** keep cows, lay roads, build, promote people and go to war by the same rules and at the same prices as a person ([`village_mind.gd`](scripts/world/village_mind.gd)).
- **Network game without a game server:** every computer counts the whole game and only orders travel. Once a second the computers compare a fingerprint of their worlds, and one that is out of step is repaired from a snapshot ([`net_game.gd`](scripts/net/net_game.gd)).
- **From the desktop to a web page:** measuring showed that one question of the engine to the graphics card took 9.5 of the 11.8 ms of work in every frame, and that two programs which the game never uses took 1.8 seconds at the start. Both are gone. Missions run at 48 to 84 frames a second on the built-in graphics of a laptop, depending on the map ([how](#play-in-the-browser)). The same measuring found that the bridges of one map were 2,800 drawing commands in every frame: now they are a few dozen, and that map went from 20 to 51 frames a second.
- **333 automated tests** play the game without a window: walking, milk and honey, fights, the campaign, saves, the network game. One of them plays the same war with and without decorations and compares the results.
- **Python tools** turn the painted originals into game pictures, draw the ten large maps, compute the sounds and build the web version ([`tools/`](tools)).
- **117 decisions** are written down with their reasons and their price, in Polish ([`DECISIONS.md`](docs/DECISIONS.md)).

Made with Godot 4.8, GDScript, shaders, Python and JavaScript.

## Pictures

![The gusli player begins the story of the second mission](docs/screenshots/53-story.jpg)

![Night on Golden Fields, the third mission: the army meets a raid by the barn, two minutes before dawn](docs/screenshots/54-night-raid.jpg)

![After a victory: who goes on to the next mission?](docs/screenshots/55-who-goes.jpg)

![Nine lands: a valley with a river, an autumn coast, a marsh at dusk, a snowy pass, a lake, golden fields, a red canyon, a grove in blossom and a midsummer night](docs/screenshots/50-lands.jpg)

![A whole day in a village in a few seconds: morning, sunset, a night with lamps and fireflies](docs/screenshots/day.gif)

![War of three villages on the Amber Coast: the green army of a computer player breaks into the village from the forest](docs/screenshots/42-village-war.jpg)

![Two armies meet at the edge of the unknown, a village holds back an attack, and houses burn](docs/screenshots/war.gif)

![Fog of war: land that nobody has seen is blank parchment with a torn edge, and an army has just walked out of it](docs/screenshots/43-fog.jpg)

In the war pictures computers play all villages, also the yellow one.

![An army with a priest, a healer, a witch and a storyteller breaks into the fortified camp of the bandits](docs/screenshots/36-storm.jpg)

![The same storm in motion; then a cloud-chaser's lightning and a witch's curse](docs/screenshots/storm.gif)

![All 24 trades side by side, with enemies in black behind them](docs/screenshots/35-trades.jpg)

![Archers with a wolf and a dog help a woodcutter against three bandits](docs/screenshots/33-wolf.jpg)

![The warriors' hut and its people hold back a raid](docs/screenshots/27-warriors.jpg)

![A village behind a palisade with two gates and a watchtower; four bandits are breaking through](docs/screenshots/17-fort.jpg)

![The campaign: eight missions and the three people who have come to the end](docs/screenshots/52-campaign.jpg)

![Perun's Pass: a cart of amber with its guards rolls down a snowy road, and the house spirit gives advice](docs/screenshots/56-cart.jpg)

![Oak Stronghold: an army waits in front of a gate with a tower, and the way is taken by standing there](docs/screenshots/59-stronghold.jpg)

![The witch asks what to do with the amber: give it back to the ancestors or keep it for the village](docs/screenshots/57-choice.jpg)

![Kupala's Island in the evening: people guard a bonfire inside its ring](docs/screenshots/58-bonfires.jpg)

![The scenarios: ten maps, from a milk valley to a midsummer night island](docs/screenshots/18-maps.jpg)

![A shepherd calls a wild cow into the herd; warriors with swords, spears and shields hold a line; a wolf and a dog attack bandits](docs/screenshots/village.gif)

![Woodcutters lay a road and build a hut beside it; villagers fight off a raid](docs/screenshots/motion.gif)

![An axeman fights with two axes; an archer calls a falcon; a hunter lays a trap and a bandit steps into it](docs/screenshots/specialists.gif)

![An archer shoots at bandits from the watchtower](docs/screenshots/19-tower.jpg)

![Kupala's Island at night: a palisade with two gates](docs/screenshots/20-island.jpg)

![Winter evening on Perun's Pass: snow on the roofs, light in the doors](docs/screenshots/34-winter.jpg)

![A village at night](docs/screenshots/48-night.jpg)

![Badly damaged houses burn](docs/screenshots/49-fire.jpg)

## How to play

Choose **Campaign** in the menu: its first mission teaches the game step by step. The goals stand in the corner with a line of advice for the next one, and **F1** shows all keys. When you know the game, **Scenarios** offers eleven maps to choose from.

1. Your cows graze and bring milk to the barn on their own. Milk pays for buildings and recruits.
2. Double-click a woodcutter to select all of that trade on the screen, press a **Build** button in the bottom panel and click a free plot. The woodcutters walk over and build it; they repair damaged buildings nearby by themselves, and a right click sends them to one farther away.
   A hut has to touch a road with its front. Press **Road** and drag on the map to lay one, and press **R** to turn a building to any of its four sides before you place it. A barn and an apiary may stand anywhere, also without a road.
   For defence press **Palisade** and draw a line round the village, or build a **Watchtower**, select an archer and right-click the tower.
   Every building can be moved (**M**) or demolished (**Delete**, twice). A moved house has to be put up again, and half of the milk comes back for a demolished one. **Remove road** takes away a road or a palisade along a line you draw.
3. Spend milk on more cows (barn) and on people. Two trades live in every other house: woodcutters and herbalists in the **forest hut**, archers and shepherds in the **homestead**, warriors and spearmen in the **warriors' hut**, priests and gusli players in the **shrine**. You start with a barn and a forest hut and build the rest yourself. Each building holds four units. Press **Flag** and click the map to choose where new units go.
   Cows give more milk near a **shepherd**. Select the shepherd and right-click a wild cow, a wolf or a cow stolen by the bandits, and the animal becomes yours, if a barn has a free place.
4. Build an **apiary** for honey. It stands only on a flower meadow, and the game lights up the allowed ground. More flowers around mean more honey, and cows eat flowers, so keep the herd away.
5. Select one person or a whole group and spend honey on a promotion. Every trade has two ways to go, see [the table](#trades).
6. Buy a **falcon**, a **wolf** or a **sheepdog** in the homestead for milk. It waits by the door; select a person and right-click the animal, and it stays with them. **Leave here** in the panel puts it down for somebody else. An archer who stands nearby with nothing to do takes a free falcon or wolf without being told, and a shepherd takes a dog.
   **Artefacts** lie on every map in a golden light. Whoever can use one picks it up when they are near and have nothing better; a right click sends somebody to one farther away.
7. A hunter can lay three traps: press **Set traps** and click the ground. A good place is on the road from the bandit camp or behind a bridge.
8. In a scenario the bandits raid every 100 seconds, starting at 2:30; in the campaign every mission has its own raids. They go for the cows first. Villagers with no order fight enemies in sight by themselves; a hurt cow runs to the barn.
9. To attack, right-click an enemy or the bandit camp, or press **Attack** (**F**) and left-click the target. A red mark shows whom your people are attacking. The camp has a palisade with gates, two watchtowers with archers and three guards, and it calls new ones. Your people break a way through by themselves, and those who walk faster wait for the others, so one order is enough. But go with at least eight promoted people, or with a dozen others.
   People who rest get well slowly, and a herbalist heals them much faster.
10. You win a scenario when the camp burns. You lose when no cow or villager is left.

**Campaign:** a mission is won when its goals are reached, not when the camp burns. The heroes tell what happens in a corner of the screen; a click sends them away. After a victory choose up to three people: they keep their name, face, promotion, artefact and animal, and stand in your next village from the start. Whoever falls does not come back. A mission can be played again at any time from the campaign page.
Some goals wait somewhere on the map: click the goal and the camera goes there, and the small map shows the place with an amber ring. **To take a place**, stand in its ring until it fills, with no enemy inside. **A cart** rolls while its people walk beside it, stops when it is alone, and belongs to whoever stands next to it without an enemy nearby. **Captives** join you when their guards are gone and you come close.

**Skirmish:** pick one to three opponents, give each a level (easy, normal, hard) and say whether they play alone, with you or with each other. Bandits and fog of war can be switched on or off. A village falls when it loses its last house, and the last team standing wins. To send an army, select it, press **F** and click the ground near the enemy: people walk together, fight whoever they meet and burn the houses they reach.

**Network game:** one person presses **Open a game**, the others see it in the list or type the address of the host. The host chooses the map, the teams and the computers. When somebody leaves, a computer leads their village.

## Trades

| House | Trade | Promotion 1 | Promotion 2 |
|---|---|---|---|
| Forest hut | Woodcutter: builds, repairs, fights with an axe | Axeman: an axe in each hand | Carpenter: builds twice as fast |
| Forest hut | Herbalist: heals one person at a time, fights very weakly | Healer: heals up to four at once | Witch: curses, so that enemies hit 40% weaker and walk 40% slower |
| Homestead | Archer: shoots from 5 cells | Marksman: from 8 cells, harder from afar | Hunter: lays traps, animals bite twice as hard |
| Homestead | Shepherd: cows graze twice as fast nearby, calls animals | Head shepherd: a wider circle, cows give half as much milk again, calls from 6 cells and twice as fast | Beekeeper: cows and bees, an apiary nearby gives twice the honey |
| Warriors' hut | Warrior: a sword | Swordsman: a great sword that hits three | Shieldbearer: takes 40% less damage, stuns |
| Warriors' hut | Spearman: hits from farther away | Javelineer: throws from 4.5 cells | Guard: a spear and a shield |
| Shrine | Priest: lightning that hits everybody in a circle and does 70 damage to buildings | Volkhv: one great bolt in the middle | Cloud-chaser: a wider circle and more bolts |
| Shrine | Gusli player: people around strike 25% faster | Storyteller: and take 25% less damage | Skomorokh: strike 45% faster and run 25% faster |

The barn holds only cows. A promotion never makes anything worse: a test compares every number with the trade before it.

## What works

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
- **Missions are data:** the story, goals, raids, carts and people of a mission are one file in [`data/campaign/`](data/campaign), without code.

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
- **A painted world:** nine lands, each with its own colours taken from a painted map: a milk valley, an amber coast in autumn, a marsh at dusk, a snowy pass, a lake, golden fields, a red canyon, a grove in blossom and a midsummer night. Stones lie along the water, and ferns and mushrooms grow at the edge of the woods. See [How the painted look is made](#how-the-painted-look-is-made).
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

![A cloud-chaser strikes the same place three times](docs/screenshots/37-lightning.jpg)

![A healer behind the fighters treats several people at once](docs/screenshots/38-healer.jpg)

![A witch curses the bandits: the dark marks show whose blows are weaker](docs/screenshots/39-witch.jpg)

![The shrine with a priest, a gusli player and their specialists](docs/screenshots/40-shrine.jpg)

![A beekeeper between the apiary and the cows; the circle shows how far the care reaches](docs/screenshots/41-beekeeper.jpg)

![A shepherd with a dog: the grey cow was wild a moment ago and now belongs to the herd](docs/screenshots/28-shepherd.jpg)

![Moving the forest hut: the old one fades and the new place is green](docs/screenshots/29-moving.jpg)

![Cows of nine coats on the pasture](docs/screenshots/30-herd.jpg)

![Three gates: automatic, always open, always shut](docs/screenshots/31-gates.jpg)

![All eighty villagers with their portraits and names, ten for each trade](docs/screenshots/32-characters.jpg)

![Placing an apiary: only flower meadows are lit up, and the hint shows the honey per minute](docs/screenshots/10-apiary-placement.jpg)

![Miłka, a woodcutter a moment ago, is now an axeman with two axes and the same face](docs/screenshots/12-promotion.jpg)

![Dobrawa carries a falcon on her shoulder; the panel shows it in the portrait](docs/screenshots/13-falcon.jpg)

![A new archer took the Bow of the Silent Doe; an axe waits for a woodcutter](docs/screenshots/24-artefacts.jpg)

![Four huts around a crossroads, each painted from another side and with its front to the road](docs/screenshots/25-sides.jpg)

![Building in three steps: a stone foundation, log walls, the frame of the roof, and the finished hut](docs/screenshots/26-building.jpg)

![A flag shows where new woodcutters go](docs/screenshots/23-flag.jpg)

![The bandit camp is chosen as the target: a red frame on the map, name and health in the panel](docs/screenshots/16-target.jpg)

![A hunter's trap holds a bandit while the villagers fight him](docs/screenshots/14-traps.jpg)

![Drawing a palisade: the preview shows where the gate will stand](docs/screenshots/22-palisade.jpg)

![Two of four woodcutters became axemen with one click, as many as the honey was enough for](docs/screenshots/21-group.jpg)

![Drawing a road with one bend: the preview is green where it can go](docs/screenshots/15-road.jpg)

![Placing a hut: its front has to touch the road, so on this side it is refused](docs/screenshots/06-placement.jpg)

![The end screen after the bandit camp burns](docs/screenshots/08-victory.jpg)

![Milk Valley from above: the village, the roads to the river and, in the corner, the whole map](docs/screenshots/02-map-overview.jpg)

![Setting up a skirmish: three opponents, their levels and teams, bandits and fog](docs/screenshots/44-skirmish.jpg)

![A network game before the start: who sits where, and which places the computers take](docs/screenshots/45-network.jpg)

![The end of a skirmish: what each village recruited, lost, built and razed](docs/screenshots/46-end.jpg)

## Run it

You need [Godot 4.8](https://godotengine.org/download) (standard build, not .NET).

1. Open Godot, choose **Import**, pick `project.godot` in this folder.
2. Press **F5**.

Or from a terminal in this folder:

```powershell
godot --path .
```

Controls: left click selects (double click for the whole trade on the screen, drag for a box, Shift to add). Right click moves, attacks an enemy or an enemy building, sends somebody up a watchtower, to an artefact or to an animal, or builds and repairs with woodcutters; for cows it sets a new pasture, and for a selected building it sets the flag. WASD or the screen edge moves the camera, the mouse wheel zooms, R turns a building, M moves it, Delete pressed twice demolishes it, F and a left click choose a target to attack or a place to charge at, P pauses, Esc cancels. F1 shows the whole list in the game.

To try the network game on one computer, start the game twice: open a game in one window, and join it from the other with the address `127.0.0.1`. The game uses UDP ports 24690 (the game) and 24691 (finding games), so Windows Firewall may ask for permission.

## Play in the browser

The same game also runs on a [web page](https://tomasz-grzeskowiak.github.io/slava/), with nothing to install: the campaign, scenarios, skirmishes, sounds and saved games. Only the network game is missing, because a page cannot open the ports it needs.

![The page before the game: the sign, the Play button and the most important keys over a painted village](docs/screenshots/51-web-page.jpg)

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

## Tests

The game logic runs in one step function (`World.tick`), so tests can simulate minutes of play without a window.

```powershell
godot --headless --path . --import
godot --headless --path . -s res://tests/run_tests.gd
```

To run one file only, add `-- --file=test_roads`.

The first import reports missing `ui.pl.translation` and `ui.en.translation` files, with a few lines about `p_image` in between. That is harmless: Godot creates the files during the same import.

333 tests cover (a script error while a test runs counts as a failure too):
- the core: grid maths, the resource bank, the four-place limit, grass growth and reservations, pathfinding, the map file, and the cow's decision cycle with a fake body;
- the whole mission: cows really deliver milk within two minutes, recruitment pays and fills a place, a group order reaches its target, picking and box selection;
- combat and building: an archer shoots from range, people who storm the camp turn on a guard and then go back to the camp, two woodcutters beat a bandit, a death frees the place, placement rules, two woodcutters finish a hut that then recruits, repair, a site shows its three steps, ruins make room for a new house, a click beside a roof does not hit the house, an enemy behind an own person can be chosen as the target, the mark goes when the attack ends, a hurt cow runs home, the first raid starts on time and reaches the village, guards stay home, victory and defeat;
- honey and promotion: every plot on the map is checked for the flower meadow rule, a refused apiary costs nothing, honey follows the number of flowers, a grazed meadow gives none, two apiaries share, a promoted person stays the same person;
- specialists and animals: no promotion lowers any number, two axes are in the picture in every pose, both axes hit two enemies, the marksman hits harder only from afar, traps behind the bridge catch a raider in a real raid, a falcon is bought, picked up, swapped for another and left behind by the fallen, and it hits twice as hard for a hunter;
- healing, curses and music: a herbalist goes to the most wounded by herself and comes back, a healer treats four, a curse weakens and slows, two songs do not add up, helpers walk behind the fighters, a beekeeper's circle doubles the honey, a head shepherd calls from afar;
- lightning: it hits everybody in the circle but nobody of ours, a volkhv does more to one target and a cloud-chaser more around it, houses suffer most, one bolt breaks several stakes;
- the bandits' camp: the ring is closed on every map, a raid leaves by the gate without breaking the wall, an army sent with one order arrives together, makes a small hole, burns the camp and wins, nobody storms it without an order, archers in the towers shoot until the tower falls, and our orders cannot take their walls away;
- the warriors' hut: a wide cut hits three enemies, a shield stuns and takes part of the damage away, a javelin flies from afar and a thrust comes up close, a promotion in the middle of a blow does not break the picture;
- the shepherd and the herd: cows in the ring graze twice as fast, a dog makes the ring wider and the cows quicker, a wild cow and a stolen one join the herd, nobody joins a full barn, the shepherd never attacks and runs home when hurt;
- wolves, dogs and cows: every motion of every coat exists, steps match the distance covered, a wolf bites and slows down, a dog goes to a shepherd by itself, both sit when they wait;
- moving and demolishing: the milk that comes back, people who live on without a house, a moved hut that is put up again by its own people, a barn that moves by one cell, cows that wait for their barn with full udders, a guard who climbs down before the tower moves, bandits who follow a house that moved, a road that goes while the gate over it stays;
- roads and fronts: woodcutters share the work on a road and can come back to it later, no road goes through water, trees or buildings, the last piece in front of a hut stays, a hut without a road at its front is refused on all four sides, a barn and an apiary are not, people walk faster on a road and choose it only when it saves time, cows do neither, a turned building has its door and picture on the right side, and a double click takes one trade from the screen only;
- maps: all ten large maps and the small one load, a road runs from edge to edge, more than half of the cells can be walked on, people reach the bandit camp and bandits the herd, there is room for an apiary, a hut and a tower, cows bring milk within 75 seconds, bridges are as quick as roads, a dot and a click on the minimap mean the same place, and the camera shows nothing outside the map;
- defence: a line across a road gets a gate, also in a pass between trees, the milk is enough for as many pieces as it pays, only our people go through a gate, bandits walk round a short wall and break a closed one, the archer in the tower shoots farther and is not hit, and a fallen building goes away with its shadow;
- working together: four woodcutters are much quicker than one and each has their own place, they go on to the next site, people get well only when nobody fights, a group promotion spends the honey there is, and two people or two cows who meet head-on pass each other;
- artefacts, repairs and flags: every effect does what its text says, only a stronger artefact of the right trade is taken, one artefact draws one person, a person whom the player sends always gets it, three archers or axemen come out of a fight in better shape with a stronger artefact, woodcutters repair and go back, recruits stop at the flag;
- villages: all start with the same things, share nothing, fight or stay friends as the teams say, a gate opens only for its village, a village falls with its last house, and the same start gives the same game;
- saved games and the network: a game taken in the middle of a war of two villages and restored goes on exactly like the original, two players in one network game have the same world after minutes of play, a player who was put out of step on purpose is noticed and put right, and a computer takes over the village of a player who left;
- the campaign: every text exists in both languages, every mission can begin on its map and its raiders find the way, the first mission is played from goal to goal, a stolen cow counts when she is home, too few cows or a burnt barn lose the mission, the night ends at dawn, three people come to the next mission with their trade, artefact and wolf while the fallen do not, missions open one after another, and a mission restored in the middle goes on exactly like the original;
- the second half of the campaign: captives join only when no guard is near, a bonfire goes out when a bandit stands there alone, a gate opens when its place is taken and stays open, a cart changes hands, rolls home or is lost, two carts may get away but not three, the feast really takes the milk, a decision is remembered and changes people, stores, raids and words, the question cannot be skipped, and the chief gives up alive;
- comfort: people who charge fight on the way and then walk on, groups come back, a broken file is refused, the fog hides strangers, a faster game takes the same steps, and the advice follows what the village lacks;
- the picture around the game: a game with all decorations is step for step the same as one without them, every house has a roof and lamps in the right places, the light changes without jumps and is never dark, every land has all its colours, small plants never cover a road or look like a flower meadow, the village behind the menu can be loaded, and the camera glides only for a player;
- motion: every outfit, face and clip in the data exists, the damage and the arrow come on the right frame, a new order stops a swing, steps match the distance covered, the picture looks where the person moves, and no reference in the pose file is broken.

Demo runs send real mouse events into the running game (select, press a HUD button, click the map) and save a screenshot:

```powershell
godot --path . -- --demo=double --screenshot=double.png
godot --path . -- --demo=road --screenshot=road.png
godot --path . -- --demo=turn --screenshot=turn.png
godot --path . -- --demo=build --screenshot=build.png
godot --path . -- --demo=target --camp=1 --screenshot=target.png
godot --path . -- --demo=apiary --wait=21 --screenshot=apiary.png
godot --path . -- --demo=falcon --wait=8 --screenshot=falcon.png
godot --path . -- --demo=traps --raid=1 --screenshot=traps.png
godot --path . -- --advance=166 --demo=attack --screenshot=attack.png
godot --path . -- --demo=wall --wait=12 --screenshot=wall.png
godot --path . -- --demo=tower --raid=3 --screenshot=tower.png
godot --path . -- --demo=group --screenshot=group.png
godot --path . -- --demo=items --screenshot=items.png
godot --path . -- --demo=flag --screenshot=flag.png
godot --path . -- --demo=sides --screenshot=sides.png
godot --path . -- --demo=sides --work=0.2,0.5,0.9,2 --screenshot=steps.png
godot --path . -- --demo=sides --ruins=1 --screenshot=ruins.png
godot --path . -- --demo=repair --screenshot=repair.png
godot --path . -- --menu=1 --demo=maps    # from the menu into a game and back; prints what happens
godot --path . -- --menu=1 --story=1 --demo=campaign    # the first mission of the campaign and the way into the second
godot --path . -- --chapter=marsh --story=1 --demo=journey    # the cart, the barrow, the question and the end of the campaign
godot --path . -- --chapter=golden_fields --demo=night --screenshot=night.png
godot --path . -- --demo=warriors --raid=6 --screenshot=warriors.png
godot --path . -- --demo=shepherd --stray=1 --wait=6 --screenshot=shepherd.png
godot --path . -- --demo=pack --raid=3 --screenshot=pack.png
godot --path . -- --demo=gates --screenshot=gates.png
godot --path . -- --demo=herd --screenshot=herd.png
godot --path . -- --demo=move --stop=1 --screenshot=move.png
godot --path . -- --demo=demolish --sure=1 --screenshot=demolish.png
godot --path . -- --demo=clear --screenshot=clear.png
godot --path . -- --demo=helpers --who=witch --raid=3 --wait=5 --screenshot=witch.png
godot --path . -- --demo=lightning --house=1 --wait=strike --screenshot=lightning.png
godot --path . -- --demo=shrine --screenshot=shrine.png
godot --path . -- --demo=storm --wait=4 --screenshot=storm.png
godot --path . -- --demo=trades --screenshot=trades.png
godot --path . -- --demo=charge --screenshot=charge.png
godot --path . -- --demo=saves --screenshot=saves.png
godot --path . -- --demo=fire --hour=0.8 --screenshot=fire.png
```

`--hour=0.8` holds the time of the day for a picture: 0 is dawn, 0.35 noon, 0.65 sunset, 0.8 night.

A skirmish can start without the menu. With `--me`, a computer plays your village too, and `--advance` skips the first seconds:

```powershell
godot --path . -- --map=res://data/maps/map_02.json --rivals=hard,normal --fog=1
godot --path . -- --map=res://data/maps/map_02.json --me=hard --rivals=hard,hard --advance=600
```

`tests/sim/campaign_sim.gd` plays the missions of the campaign with a simple player who does what the goals ask for:

| Mission | A player who follows the goals | The same with half of the army | Without the three people from before | Who does nothing |
|---|---|---|---|---|
| Meadow by the river | won 8 of 8, 3 minutes | won 8 of 8 | the first mission | never finishes: nobody attacks before the goals are reached |
| Milk Valley | won 10 of 10, 5 minutes | won 5 of 5 | won 5 of 5 | lost 4 of 4, after about 20 minutes |
| Golden Fields | won 6 of 6, 7 minutes, up to 5 lost | won 6 of 6, up to 9 lost | won 6 of 6, up to 10 lost | lost 6 of 6 |

Missions 4 to 8, played six times each:

| Mission | A player who follows the goals | The same after keeping the amber | Without the three people from before (3 games) | Who does nothing (2 games) |
|---|---|---|---|---|
| Wolf Ravines | won 6 of 6, 4 minutes, up to 6 lost | before the decision | won 3 of 3, up to 10 lost | never finishes |
| Veles' Marshes | won 6 of 6, 3 minutes, up to 5 lost | before the decision | won 3 of 3 | never finishes |
| Perun's Pass | won 6 of 6, 5 minutes, up to 2 lost | won 6 of 6, 7 minutes, up to 8 lost | won 3 of 3 | lost 2 of 2 |
| Kupala's Island | won 6 of 6, 8 minutes, up to 8 lost | won 6 of 6, 7 minutes, up to 9 lost | won 3 of 3, up to 10 lost | never finishes |
| Oak Stronghold | won 6 of 6, 5 minutes, up to 14 lost | won 6 of 6, 7 to 14 minutes, up to 32 lost, mostly with a second storm | won 3 of 3, 10 minutes, up to 26 lost | lost 2 of 2 |

The script knows what to do and never hesitates, so a person will need more time and lose more.

```powershell
godot --headless --path . -s res://tests/sim/campaign_sim.gd -- --chapter=golden_fields --runs=3
```

`tests/sim/balance_sim.gd` plays a whole scenario with a script and prints what happens; it is a balance check, not a test. Each strategy played 4 games with different random numbers on each of the 11 maps, 44 games in all:

| Strategy | Won | Villagers and cows lost per game, from map to map |
|---|---|---|
| do nothing | 0 of 44 | all of them |
| woodcutters and archers, attack as soon as there are 7 | 3 of 44 | 15.5 to 33.8 |
| the same with an apiary and promotions | 21 of 44 | 11.0 to 23.0 |
| the same with a warriors' hut instead, attack with 10 | 31 of 44 | 5.2 to 12.8 |
| with a warriors' hut and a shepherd | 44 of 44 | 3.0 to 13.0 |
| with a warriors' hut, wait until minute 5 | 42 of 44 | 4.0 to 11.5 |
| wait, with an apiary and promotions | 39 of 44 | 3.5 to 17.2 |
| wait, with a warriors' hut, an apiary and promotions | 43 of 44 | 2.5 to 10.0 |
| the same with two healers | 42 of 44 | 1.8 to 11.5 |
| the same with two healers and a shrine | 44 of 44 | 2.0 to 8.8 |

A hurried attack almost never works, and every map can be won by a player who prepares. Golden Fields is the hardest one, because the camp is far away and the village is empty while the army walks. The scripts lay no roads, traps or palisades and call no wild animals, and they do not aim the lightning.

Scenarios are as hard as they were in 0.11, although the game now takes 30 steps a second instead of 60. The first comparison said otherwise: with longer steps an axeman struck 5% less often, because the rest of a step was lost after every blow. Now it goes over to the next blow, and the number of blows does not depend on the length of a step.

`tests/sim/skirmish_sim.gd` lets computer players play each other. In six games with different levels the higher one won every time; twelve games of equal players ended 6 to 4 with two draws after the time limit.

```powershell
godot --headless --path . -s res://tests/sim/skirmish_sim.gd -- --map=map_03 --levels=hard,normal --minutes=20
```

```powershell
godot --headless --path . -s res://tests/sim/balance_sim.gd -- --strategy=simple
godot --headless --path . -s res://tests/sim/balance_sim.gd -- --map=map_07 --strategy=honey --attack=300 --into=marksman,axeman --runs=16
```

`tests/bench/people_bench.gd` measures how long it takes to draw many people. On a laptop with an RTX 4070, 100 people who all move in every frame take about 5 ms per frame, because each of them is drawn twice, first the outline and then the pictures. A whole frame of the game on a large map with 33 people takes 1.6 to 2.9 ms, depending on the zoom. The heaviest scene is a late skirmish of four villages with fog and about 130 people and cows. On this laptop with its charger a frame of it takes 7 to 14 ms, depending on the zoom and on the fighting, so 70 to 140 frames a second; the decorations are about 1 ms of that. On battery the same scene took 22 to 26 ms in version 0.13, about 40 frames a second. One step of the game logic, 30 times a second, takes about 1 ms on average with two villages of computers.

```powershell
godot --path . --disable-vsync -s res://tests/bench/people_bench.gd -- --people=100
```

## Project layout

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
| `docs/` | game design document 0.1 and technical decisions (in Polish), screenshots |

The art comes from the SLAVA art set (world illustrations, houses, animals and the people's motion library 1.0). The import scripts put the pictures the game needs into `art_src/`: `import_assets.py` the landmarks, trees and rocks, `import_buildings.py` the houses with their four views, the building site and the ruins, `import_items.py` the artefacts, `make_defences.py` cuts the palisade, gate and tower paintings into pieces that make a wall of any length, and `make_backs.py` makes the back of the watchtower and the flag. `import_motion.py` copies the needed clips and outfits; `clothes.py` cuts and dyes the clothes of each trade, `heads.py` puts the heads together from separate faces, hairstyles and hats, and `beards.py` adds the beards. `make_portraits.py` makes the coats, heads and hats of the portraits. `import_animals.py` packs the frames of the cows, the wolf and the dog: about 200 MB of source files become 31 MB. The scripts record the SHA-256 of their source files. The large originals stay outside the repository.

### How the painted look is made

The paintings of the art set stay as they are. `tools/ink.py` only makes them a little sharper and fuller when they are scaled down, and draws a thin dark contour around them, so that a cow, a house and a person stand out from the ground in the same way. `tools/draw_world.py` does this for all pictures of `art_src/` in a few seconds. It also makes what the art set does not have: trees for each season, birches and willows put together from the leaves of the painted oak, and small stones, ferns and mushrooms cut out of the painted groups.

A person is put together in the game from about 21 pictures, so a contour around each of them would cut the body into pieces. The alpha channel therefore holds two things, how much of a point the picture covers and how far it is from the edge, and `person_figure.gdshader` draws the outlines of all parts first and the pictures on top. The contour then goes around the whole person in every pose.

The ground is not a picture. `land.gdshader` paints it from the plan of the map: the shader knows how far each point is from water, a road or rock, and makes ragged shores, waves, grass, flowers and roads with ruts from that, so it is sharp at every zoom. The strokes of the brush come from the painted maps: `tools/make_brush.py` cuts patches of open meadow, water, sand and snow out of them, takes the colour away and lays them over each other until they make one picture without a seam. The shader adds it to the colours of a land in `data/looks.json`.

The stones and plants on the ground, about ten thousand on a map, are drawn by the graphics card in one go (`undergrowth.gd`).

Until version 0.13 the game looked like an ink drawing with flat colours. That made everything match, but it also threw away most of what was painted, so 0.14 went back to the paintings.

`tools/make_maps.py` makes the ten maps in about four seconds from a short description of each one: the roads and meadows of the painted map, and hand-drawn shapes for water, rock, fields and landmarks. The script adds ragged edges, forests, flower meadows, the two camps and the animals, and `fortify_camps.py` puts the palisade, the gates and the towers around the camp of the bandits. The same maps come out of every run.

The library has no poses with two axes, a great sword, a javelin or a sword without a shield. `tools/extra_gear.cjs` makes them by running the library's own motion code (it needs Node.js) with other weapons in the hands; `import_motion.py` calls it. With `--plain` the same script rebuilds the library's own poses, and all 9,456 compared poses came out byte for byte the same.

There is no sheepdog in the animal pack. `tools/render_dog.cjs` draws it with the pack's own program for the wolf, with another coat, ears, tail and a collar, after the dog painted in the art set.

### How the picture lives

Everything that moves around the game sits in one node, `Scenery`, which the world does not know about. It reads the game and never writes to it or uses its dice. A test plays the same war with and without it and compares the fingerprints of both worlds, so decorations cannot put a network game out of step.

Wind, waves, clouds and falling leaves are a few lines in shaders and cost almost nothing. A shadow is not a skewed copy of the picture: for each point of the ground `house_shade.gdshader` asks which point of the wall stands between it and the sun. Smoke was the only slow part. Drawing its circles anew took 2 ms a frame, and with a ready picture of a puff it is too little to measure.

### How people are animated

No finished frames are stored. A person is about 21 pictures (head, chest, sleeves, boots, tool) that are placed anew for each frame, like a paper doll. All people share the same poses, so a new outfit costs a few pictures instead of a new set of frames: people take 19 MB in total. Animals are different: their pack has finished frames, so the game keeps them as small pictures with 256 colours and draws one frame at a time (`AnimalLibrary`, `AnimalFigure`). `MotionLibrary` reads the data, `PersonFigure` draws one pose and fills in the steps between recorded frames, and `PersonView` picks the clip from what the unit is doing. The game logic does not know about pictures.

## Design documents

- [docs/GDD-0.1.md](docs/GDD-0.1.md): game design document 0.1 (Polish): concept, economy, units and specialisations, equipment and companions, gods, architecture, character and animation pipeline, MVP scope and roadmap.
- [docs/DECISIONS.md](docs/DECISIONS.md): log of technical decisions (Polish).

## Limits

These are honest gaps of prototype 0.17:

- The story of the campaign has one fork. The last three missions have the same goals after both answers, and the endings differ by one speech.
- The difficulty of the campaign was set with tests and a scripted player and accepted by the author. Nobody else has tried it yet, so it may be too easy or too hard for others.
- The heroes who tell the story are pictures and words, without voices. Only two of them walk on the map, the rider and the chief, and they wear the clothes of an ordinary javelineer and shieldbearer.
- The cart of amber is one picture: its wheels do not turn and nobody pulls it.
- The game was seen on one computer only, a laptop with an RTX 4070 and an Intel UHD card. Slower ones may need the plain picture.
- The browser version was tried in Chrome on Windows only, not in Firefox, Safari or on a Mac. The button for the full screen asks the browser in the right way, but the browsers used for testing do not allow it to any page, so nobody has seen it work yet.
- On battery the browser version is much slower: the same laptop drew 29 frames a second in the first mission of the campaign and 19 in the menu, instead of about 80.
- The browser version needs a mouse and a keyboard. On phones the page says so. When the page is closed, up to a minute of a game can be lost, because the game saves itself once a minute.
- Night is only a look. Nobody sleeps, and nobody sees less.
- Snow lies on the roofs in one thickness; it neither grows nor melts. Rain and thunderstorms do not exist.
- Birds, bees and butterflies are decoration: they belong to nobody and do nothing.
- The network game was tried with two and three windows on one computer, not with real computers in a network. Playing over the internet needs a forwarded port (UDP 24690) at the host. Everybody needs the same version of the game.
- In a network game the speed is fixed and saves cannot be loaded. When the host closes the game, the others do not go on together: each of them plays on alone with computers.
- Computer players see through the fog. They build no palisades and no traps, and they never move or demolish a house.
- Skirmishes were tested by computers against each other and by random orders, not by people. Nobody knows yet if "normal" feels normal.
- The sounds and songs were measured (pitch, loudness, spectrum), but nobody has judged them by ear.
- The campaign and the scenarios have no fog of war, because their difficulty was settled without it.
- Trees cannot be cut and rocks cannot be cleared. The maps are new drawings with the plan of the paintings, not the paintings themselves: a few of their details, such as the windmill, the lighthouse and the stairs in the cliffs, are not there.
- In the scenarios every map has one bandit camp and the same plan of raids.
- Nobody climbs the tower step by step: the person disappears at the ladder and shows up at the top. It holds one person, and a woodcutter up there can only look out.
- Nobody has ladders or rams. Bandits and villagers hit a palisade with what they have, and only lightning is made for walls.
- Bandits do not repair their walls and towers, and an archer who fell from a tower is not replaced.
- The shrine has no gods yet: priests do not choose a patron, and nobody brings gifts.
- The witch has no special motion for the curse; she uses the gesture of the library for casting.
- The watchtower and the apiary have one painting each. The back of the tower is its half without the ladder, mirrored; the apiary, the well, the churn and the trough turn between two mirror images.
- The landmarks (sacred oak, burial mound and others) are only something to look at and to walk around, and they stay where they are.
- A building is moved in one step: nobody carries planks, the house disappears from the old place and stands half finished on the new one.
- Seven of the 36 artefacts in the art set work. The others belong to trades, animals or rules that do not exist yet. The weapon in a person's hand does not change with the artefact.
- Three artefacts are stronger here than in the art set, because measured fights showed that their first numbers made almost no difference.
- A road does not have to lead anywhere: a short piece in front of a hut is enough. Animals do not walk faster on it.
- The carpenter only works faster and has nothing special to build. Woodcutters cannot clear logs and rocks yet.
- Animals that go with people have no health of their own and cannot be attacked. Wild wolves attack nobody.
- A tamed cow needs a free place in a barn; four places are quickly taken, so a big herd needs a second barn.
- Bandits hold two stolen cows from the start, but they do not steal more during a raid.
- Bandits do not notice traps and never avoid them.
- Heads and chests have two pictures, front and back. Seen straight from the front, a person still looks a little to the side. Faces do not blink or talk. The back of a villager's head is made by a script from the painted hair, and beards were fitted to the faces by hand.
- There are 80 ready characters and more villagers than that in a long game or a skirmish, so names and faces come back.
- Seen straight from the front or the back, a bow and a hammer hide behind the body, so shooting, working and falling use six of the eight views.
- Chopping is imported but waits for clearing logs. Arrows and javelins never miss.
- Nobody puts a weapon away: a swordsman carries the great sword in both hands also on a quiet walk.
- All houses share the pictures of the building site and the ruins, painted from one side, so on two sides they are mirrored. An apiary, a tower and a palisade still grow out of the ground from the bottom up.
- The houses, the people and the animals come from different art sets. One contour brings them together, but up close a house still has finer strokes than a person, because the moving parts of a body were painted small. There is no painted birch or willow in the art set; a script puts them together.
- The bandits have no strategy beyond "nearest cow first"; guards only defend the camp.
- The balance of the scenarios was checked by a scripted simulation only, not by play testers.

## Credits

Author: Tomasz Grześkowiak (concept, game design, art direction and code). Maps, buildings, animals and people come from the SLAVA art set made for this project.
Engine: [Godot Engine](https://godotengine.org) (MIT licence).
Font of the headings: Bona Nova by Capitalics, Mateusz Machalski and Andrzej Heidrich, from [Google Fonts](https://fonts.google.com/specimen/Bona+Nova) (SIL Open Font License 1.1, see `assets/fonts/OFL.txt`).
