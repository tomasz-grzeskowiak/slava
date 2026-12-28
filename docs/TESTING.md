# Tests, simulations and measurements

[Back to the README](../README.md)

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
