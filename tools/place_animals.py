"""Cows of the bandits, wild cows and wild wolves for a map; tools/make_maps.py calls it.

A shepherd can bring all of them to the village. The places are found by rules, not by hand,
and are the same after every run: two stolen cows graze beside the camp, a pair of wild cows and
a third one live on large meadows far from both the village and the camp, and a wolf lives by
the trees.
"""
import random
from collections import deque

GRASS = ".,"
OPEN = GRASS + "_=sfwmb"
TREES = "#OPBTSopif"
STOLEN, WILD_COWS = 2, 3
WOLVES = {"map_08": 2}  # Wolf Ravines; one on the other maps
BANDITS, NOBODY = 1, 2  # World.ENEMY, World.WILD


def steps(rows, start, taken):
    """Steps from a cell to every cell that people can reach."""
    out = {start: 0}
    queue = deque([start])
    while queue:
        x, y = queue.popleft()
        for c in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if c not in out and 0 <= c[1] < len(rows) and 0 <= c[0] < len(rows[0]) and rows[c[1]][c[0]] in OPEN and c not in taken:
                out[c] = out[(x, y)] + 1
                queue.append(c)
    return out


def share_of(rows, c, radius, chars):
    cells = [(x, y) for x in range(c[0] - radius, c[0] + radius + 1) for y in range(c[1] - radius, c[1] + radius + 1)]
    inside = [p for p in cells if 0 <= p[1] < len(rows) and 0 <= p[0] < len(rows[0])]
    return sum(rows[y][x] in chars for x, y in inside) / len(cells)


def animals_for(mission):
    rows = mission["rows"]
    rest = [e for e in mission["entities"] if not is_ours(e)]
    taken = set()
    where = {}
    for e in rest:
        x, y = e["cell"]
        size = e["size"][0] if "size" in e else {"building": 2, "decor": 1}.get(e["type"], 0)
        taken |= {(x + i, y + j) for i in range(size) for j in range(size)}
        if e["type"] == "building":
            where[e["id"]] = (x, y)
    lying = [tuple(e["cell"]) for e in rest if e["type"] == "item"]
    village = steps(rows, near_door(rows, where["barn"], taken), taken)
    camp = steps(rows, near_door(rows, where["bandit_camp"], taken), taken)
    apart = village[near_door(rows, where["bandit_camp"], taken)]
    dice = random.Random(mission["id"])
    free = [c for c in village if rows[c[1]][c[0]] in GRASS and all(abs(c[0] - i[0]) + abs(c[1] - i[1]) > 2 for i in lying)]
    dice.shuffle(free)
    out = []

    def put(entity, good, away=3):
        for ease in (1.0, 0.85, 0.7, 0.55, 0.4):  # narrow maps have no large meadows
            for c in free:
                if good(c, ease) and all(abs(c[0] - o["cell"][0]) + abs(c[1] - o["cell"][1]) >= away * ease for o in out):
                    out.append(dict(entity, cell=list(c)))
                    return c
        raise SystemExit(f"{mission['id']}: no place for {entity}")

    wilderness = lambda c, ease: 0.4 * ease * apart < village[c] < 0.9 * apart and camp[c] > 0.35 * ease * apart
    for _ in range(STOLEN):
        put(dict(type="unit", id="cow", owner=BANDITS), lambda c, ease: 4 <= camp[c] <= 9 and share_of(rows, c, 2, GRASS) > 0.6 * ease, 2)
    cow = dict(type="unit", id="cow", owner=NOBODY)
    first = put(cow, lambda c, ease: wilderness(c, ease) and share_of(rows, c, 4, GRASS) > 0.75 * ease, 8)
    put(cow, lambda c, ease: 2 <= abs(c[0] - first[0]) + abs(c[1] - first[1]) <= 4, 2)
    put(cow, lambda c, ease: wilderness(c, ease) and share_of(rows, c, 3, GRASS) > 0.7 * ease, 14)
    for _ in range(WOLVES.get(mission["id"], 1)):
        put(dict(type="companion", id="wolf", owner=NOBODY), lambda c, ease: wilderness(c, ease) and share_of(rows, c, 1, OPEN) >= ease and 0.2 * ease < share_of(rows, c, 4, TREES) < 0.6 / ease, 9)
    return rest + out


def near_door(rows, corner, taken):
    x, y = corner
    ring = [(i, j) for i in range(x - 1, x + 3) for j in range(y - 1, y + 3)]
    return next(c for c in ring if c not in taken and rows[c[1]][c[0]] in OPEN)


def is_ours(e):
    """Placed by this tool."""
    return e["type"] == "companion" or (e["type"] == "unit" and e["id"] == "cow" and e["owner"] != 0)
