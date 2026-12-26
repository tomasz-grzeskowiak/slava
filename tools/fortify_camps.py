"""The palisade of the bandit camp with its gates and two watchtowers, for every map.

  python tools/fortify_camps.py      does it again for all maps in data/maps

tools/make_maps.py calls fortify() for a new map. The wall is a ring around the camp. Forest,
rocks and water close it where they are in the way. A gate stands wherever a road crosses the
ring; without a road there is one on the side from which one comes from the village. A road leads
through every gate and joins the one that is nearest. The two watchtowers stand inside, on both
sides of the gate that is nearest to the village, each with an archer from the beginning. With
them, three guards on the ground are enough. Cows of the bandits graze outside.
"""
import heapq
import json
import math
import re
import sys
from collections import deque
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from place_animals import BANDITS, GRASS, OPEN, near_door, steps  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
MARGIN = 4  # cells between the camp and the wall
GUARDS = 3  # besides the archers in the towers
ROAD, BRIDGE = "_", "="


def is_ours(e):
    """Placed by this tool."""
    return e.get("owner") == BANDITS and (e["id"] in ("palisade", "gate", "watchtower") or "tower" in e)


def fortify(mission):
    rows = [list(r) for r in mission["rows"]]
    rest = [e for e in mission["entities"] if not is_ours(e)]
    for e in [e for e in rest if e.get("ai") == "guard"][GUARDS:]:
        rest.remove(e)
    mission["raids"]["guards"] = GUARDS
    kind = lambda c: rows[c[1]][c[0]] if 0 <= c[1] < len(rows) and 0 <= c[0] < len(rows[0]) else "#"
    solid = set()
    for e in rest:
        x, y = e["cell"]
        size = e["size"] if "size" in e else [2, 2] if e["type"] == "building" else [1, 1] if e.get("blocks") else [0, 0]
        solid |= {(x + i, y + j) for i in range(size[0]) for j in range(size[1])}
    walkable = lambda c: kind(c) in OPEN and c not in solid
    corners = {e["id"]: tuple(e["cell"]) for e in rest if e["type"] == "building"}
    camp, barn = corners["bandit_camp"], corners["barn"]
    x0, y0, x1, y1 = camp[0] - MARGIN, camp[1] - MARGIN, camp[0] + 1 + MARGIN, camp[1] + 1 + MARGIN
    # name of the side: its cells without the corners, the step outwards, the front of a gate and of a tower
    sides = {
        "west": ([(x0, y) for y in range(y0 + 1, y1)], (-1, 0), "RIGHT", "RIGHT"),
        "east": ([(x1, y) for y in range(y0 + 1, y1)], (1, 0), "RIGHT", "FAR_LEFT"),
        "north": ([(x, y0) for x in range(x0 + 1, x1)], (0, -1), "LEFT", "LEFT"),
        "south": ([(x, y1) for x in range(x0 + 1, x1)], (0, 1), "LEFT", "FAR_RIGHT"),
    }
    ring = {(x, y) for x in range(x0, x1 + 1) for y in range(y0, y1 + 1) if x in (x0, x1) or y in (y0, y1)}
    far = steps(rows, near_door(rows, barn, solid), solid)  # from the village, before the wall stands

    def gate_at(side, want, on_road):
        """The best three cells on a side for a gate whose passage lies near `want`, on the road if there is one."""
        cells, out, _, _ = sides[side]
        best = None
        for i in range(1, len(cells) - 1):
            middle = cells[i]
            lanes = [(middle[0] + k * out[0], middle[1] + k * out[1]) for k in (-2, -1, 0, 1, 2)]
            if all(walkable(c) for c in lanes) and lanes[-1] in far and not any(c in solid or kind(c) in "~=" for c in (cells[i - 1], cells[i + 1])):
                score = math.dist(middle, want) + 0.3 * abs(i - (len(cells) - 1) / 2) + (3.0 * sum(kind(c) != ROAD for c in lanes[1:4]) if on_road else 0.0)
                if best is None or score < best[0]:
                    best = (score, side, cells[i - 1:i + 2])
        return best

    gates = []
    for side, (cells, *_ ) in sides.items():
        crossing = [c for c in cells if kind(c) == ROAD]
        if crossing:
            found = gate_at(side, tuple(sum(v) / len(crossing) for v in zip(*crossing)), True)
            if found:
                gates.append(found)
    if not gates:
        nearest = lambda side: min((far.get((c[0] + sides[side][1][0], c[1] + sides[side][1][1]), 9999) for c in sides[side][0]))
        for side in sorted(sides, key=nearest):
            cells = sides[side][0]
            found = gate_at(side, cells[len(cells) // 2], False)
            if found:
                gates.append(found)
                break
    if not gates:
        raise SystemExit(f"{mission['id']}: no place for a gate")
    gates.sort(key=lambda g: far[tuple(a + b for a, b in zip(g[2][1], sides[g[1]][1]))])

    out = []
    gated = set()
    for _, side, three in gates:
        gated |= set(three)
        out.append(dict(type="building", id="gate", cell=min(three), owner=BANDITS, front=sides[side][2]))
    stakes = sorted(c for c in ring - gated if walkable(c))
    out += [dict(type="building", id="palisade", cell=c, owner=BANDITS) for c in stakes]
    for x, y in stakes:
        if rows[y][x] == ROAD:
            rows[y][x] = "."

    def lay_road(start, goal, allowed):
        """The shortest road from a cell to one that is a goal, rather beside flowers than over them."""
        came, cost, queue = {start: None}, {start: 0.0}, [(0.0, start)]
        while queue:
            so_far, c = heapq.heappop(queue)
            if goal(c):
                while c is not None:
                    if kind(c) in GRASS:
                        rows[c[1]][c[0]] = ROAD
                    c = came[c]
                return
            for n in ((c[0] + 1, c[1]), (c[0] - 1, c[1]), (c[0], c[1] + 1), (c[0], c[1] - 1)):
                price = so_far + {"_": 0.2, ".": 1.0}.get(kind(n), 4.0)
                if walkable(n) and allowed(n) and price < min(cost.get(n, 1e9), 30.0):
                    cost[n], came[n] = price, c
                    heapq.heappush(queue, (price, n))

    inner = {(x, y) for x in range(x0 + 1, x1) for y in range(y0 + 1, y1)}
    roads_in = {c for c in inner if kind(c) == ROAD}
    roads_out = {(x, y) for x in range(x0 - 16, x1 + 17) for y in range(y0 - 16, y1 + 17) if kind((x, y)) == ROAD} - inner - ring
    door = {(camp[0] + i, camp[1] + 2) for i in (0, 1)} | {(camp[0] + 2, camp[1] + i) for i in (0, 1)}
    for _, side, three in gates:
        out_x, out_y = sides[side][1]
        x, y = three[1]
        if kind(three[1]) in GRASS:
            rows[y][x] = ROAD
        lay_road((x + out_x, y + out_y), lambda c: c in roads_out, lambda c: c not in ring and c not in inner)
        lay_road((x - out_x, y - out_y), lambda c: c in (roads_in or door), lambda c: c in inner)

    # The towers: two by two cells along the wall, one on each side of the passage. Where only one
    # fits there, the other one stands at the next free place along the wall.
    _, gate_side, three = gates[0]
    passage = three[1]
    lanes = {tuple(p + k * a for p, a in zip(g[2][1], sides[g[1]][1])) for g in gates for k in range(-4, 1)}
    spots = []  # how far from the passage, on which side of it, the plot and the front
    for side, (cells, away, _, front) in sides.items():
        for i in range(len(cells) - 1):
            plot = {(c[0] - k * away[0], c[1] - k * away[1]) for c in cells[i:i + 2] for k in (1, 2)}
            if all(walkable(c) and kind(c) != ROAD for c in plot) and not lanes & plot:
                offset = sum(cells[i]) + 0.5 - sum(passage) if side == gate_side else 0
                spots.append((math.dist([v + 1 for v in min(plot)], [v + 0.5 for v in passage]), offset, min(plot), plot, front))
    spots.sort(key=lambda s: s[:3])
    towers = [next((s for s in spots if half(s[1])), None) for half in (lambda o: o < 0, lambda o: o > 0)]
    towers = [t for t in towers if t]
    towers += [s for s in spots if all(math.dist(s[2], t[2]) >= 3 for t in towers)][:2 - len(towers)]
    for tower in towers:
        out.append(dict(type="building", id="watchtower", cell=tower[2], owner=BANDITS, front=tower[4]))
        out.append(dict(type="unit", id="bandit_archer", cell=tower[2], owner=BANDITS, ai="tower", tower=tower[2]))

    # Nobody stands where a wall or a tower is now, and cows graze outside.
    built = ring.union(*(t[3] for t in towers))
    inside = {(x, y) for x in range(x0, x1 + 1) for y in range(y0, y1 + 1)}
    for e in rest:
        c = tuple(e["cell"])
        if e.get("owner") != BANDITS or e["type"] != "unit":
            continue
        others = {tuple(o["cell"]) for o in rest if o is not e and o["type"] in ("unit", "item")}
        if e["id"] == "cow":
            ok = lambda p: p not in inside and min(math.dist(p, r) for r in ring) >= 2 and kind(p) in GRASS and p in far
        else:
            ok = lambda p: p in inside - built and walkable(p) and p not in lanes
        if not ok(c):
            around = [(c[0] + i, c[1] + j) for i in range(-9, 10) for j in range(-9, 10)]
            e["cell"] = list(min((p for p in around if ok(p) and p not in others and p not in solid), key=lambda p: (math.dist(p, c), p)))
    mission["rows"] = ["".join(r) for r in rows]
    mission["entities"] = rest + [{**e, "cell": list(e["cell"]), **({"tower": list(e["tower"])} if "tower" in e else {})} for e in out]
    return mission


def save(mission, path):
    text = json.dumps(mission, ensure_ascii=False, indent=1)
    text = re.sub(r"\[\s+(-?[\d.]+),\s+(-?[\d.]+)\s+\]", r"[\1, \2]", text)  # points on one line
    path.write_text(text + "\n", encoding="utf-8", newline="\n")


def picture(mission):
    """The camp in letters, to look at: + stakes, G gate, W watchtower, @ camp, x bandit, c cow."""
    x, y = next(e["cell"] for e in mission["entities"] if e["id"] == "bandit_camp")
    marks = {}
    for e in mission["entities"]:
        if e["type"] == "building":
            size = {"gate": (1, 3) if e.get("front") == "RIGHT" else (3, 1), "palisade": (1, 1)}.get(e["id"], (2, 2))
            for i in range(size[0]):
                for j in range(size[1]):
                    marks[e["cell"][0] + i, e["cell"][1] + j] = {"gate": "G", "palisade": "+", "watchtower": "W", "bandit_camp": "@"}.get(e["id"], "H")
    for e in mission["entities"]:
        if e["type"] == "unit" and "tower" not in e:
            marks[tuple(e["cell"])] = "c" if e["id"] == "cow" else "x"
    return "\n".join("".join(marks.get((i, j), mission["rows"][j][i] if 0 <= j < len(mission["rows"]) and 0 <= i < len(mission["rows"][0]) else " ") for i in range(x - 10, x + 12)) for j in range(y - 8, y + 10))


def main():
    for path in sorted((ROOT / "data" / "maps").glob("*.json")):
        mission = fortify(json.loads(path.read_text(encoding="utf-8")))
        save(mission, path)
        print(path.stem)
        if "--show" in sys.argv:
            print(picture(mission))


if __name__ == "__main__":
    main()
