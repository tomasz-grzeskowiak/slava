# How to play SLAVA

[Back to the README](../README.md)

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

## Controls

Left click selects (double click for the whole trade on the screen, drag for a box, Shift to add). Right click moves, attacks an enemy or an enemy building, sends somebody up a watchtower, to an artefact or to an animal, or builds and repairs with woodcutters; for cows it sets a new pasture, and for a selected building it sets the flag. WASD or the screen edge moves the camera, the mouse wheel zooms, R turns a building, M moves it, Delete pressed twice demolishes it, F and a left click choose a target to attack or a place to charge at, P pauses, Esc cancels. F1 shows the whole list in the game.

To try the network game on one computer, start the game twice: open a game in one window, and join it from the other with the address `127.0.0.1`. The game uses UDP ports 24690 (the game) and 24691 (finding games), so Windows Firewall may ask for permission.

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
