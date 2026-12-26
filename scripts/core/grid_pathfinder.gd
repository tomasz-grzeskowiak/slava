class_name GridPathfinder
extends RefCounted
## A* on the map grid (AStarGrid2D) plus path smoothing.
## Paths are lists of grid-space points; the last point is the exact goal.
## Animals take the shortest way. People take the quickest one: they are faster on a road
## (set_pace), so a longer way along a road may win over a straight one across the grass.
## A gate lets through the side that owns it and its allies; everybody else needs to break it.
## Those who storm (STORMER) walk like people, but a wall of another side does not stop them for
## good: their way may lead through one, at the price of the time it takes to break it. Such a
## path ends in front of the wall and `wall_ahead` tells which cell is in the way.

enum Who { ANIMAL, PERSON, STORMER }
## A PALISADE stops everybody, a GATE only the other side.
enum Barrier { NONE, PALISADE, GATE }

## A straight line may take this much longer than the way it replaces: nobody zigzags to
## win a blink.
const LINE_SLACK := 1.02
## How many cells of a path one straight line may replace. Looking further made the search
## on a large winding map twice as slow and the way no better.
const LINE_REACH := 32
## Those who storm would rather walk this many cells more than break a wall.
const WALL_PRICE := 24.0

var astar := AStarGrid2D.new()        # by distance
var _by_time := AStarGrid2D.new()     # by the time a person needs
var width := 0
var height := 0
## Side -> team. Sides of one team open their gates for each other. World.teams.
var teams: Dictionary = {}
## The wall on the way that find_path() found last, or GrassField.NONE. Only for stormers.
var wall_ahead := GrassField.NONE

# Copy of the blocked cells for line_clear(), which looks at thousands of points and
# would spend most of its time on function calls. 1 = blocked; the map has a blocked
# border one cell wide, so points just outside need no extra check.
var _solid := PackedByteArray()
# Time per cell of distance, laid out like _solid: for people, and 1.0 everywhere.
var _slow := PackedFloat32Array()
var _even := PackedFloat32Array()
var _best_pace := 1.0
var _walls: Dictionary = {}  # side -> {cell -> Barrier}
var _sides: Dictionary = {}  # cell with a wall -> its side
var _region := PackedInt32Array()  # number of the closed-off area each cell is in, all gates shut
var _region_old := true


func setup(w: int, h: int) -> void:
	width = w
	height = h
	for grid: AStarGrid2D in [astar, _by_time]:
		grid.region = Rect2i(0, 0, w, h)
		grid.cell_size = Vector2.ONE
		grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		grid.update()
	_solid.resize((w + 2) * (h + 2))
	_solid.fill(1)
	for times: PackedFloat32Array in [_slow, _even]:
		times.resize(_solid.size())
		times.fill(1.0)
	for y in h:
		for x in w:
			_solid[_index(Vector2i(x, y))] = 0


func in_bounds(c: Vector2i) -> bool:
	return astar.is_in_boundsv(c)


func set_blocked(c: Vector2i, blocked: bool) -> void:
	if in_bounds(c):
		astar.set_point_solid(c, blocked)
		_by_time.set_point_solid(c, blocked)
		_solid[_index(c)] = int(blocked)
		_region_old = true


## Puts a wall of a side on a cell that is free otherwise, or takes it away (Barrier.NONE).
func set_wall(c: Vector2i, wall: Barrier, side := 0) -> void:
	if _sides.has(c):
		_walls[_sides[c]].erase(c)
		_sides.erase(c)
	if wall != Barrier.NONE:
		_sides[c] = side
		if not _walls.has(side):
			_walls[side] = {}
		_walls[side][c] = wall
	set_blocked(c, wall == Barrier.PALISADE)


func allied(a: int, b: int) -> bool:
	return a == b or (teams.has(a) and teams.has(b) and teams[a] == teams[b])


func is_wall(c: Vector2i) -> bool:
	return _sides.has(c)


## A wall of somebody who is not an ally of `side`.
func is_foreign_wall(c: Vector2i, side := 0) -> bool:
	return _sides.has(c) and not allied(_sides[c], side)


func has_foreign_walls(side := 0) -> bool:
	for other: int in _walls:
		if not allied(other, side) and not _walls[other].is_empty():
			return true
	return false


## The fastest pace that set_pace() will ever get. Call it before set_pace().
func set_best_pace(pace: float) -> void:
	_best_pace = pace
	_by_time.fill_weight_scale_region(_by_time.region, pace)


## How fast people cross a cell: 1.0 = plain ground, 2.0 = twice as fast.
func set_pace(c: Vector2i, pace: float) -> void:
	_slow[_index(c)] = 1.0 / pace
	# Weights start at 1.0 on the fastest ground, or the distance to the goal would be
	# an overestimate and A* would miss the best way.
	_by_time.set_point_weight_scale(c, _best_pace / pace)


func _index(c: Vector2i) -> int:
	return (c.y + 1) * (width + 2) + c.x + 1


## Can anybody of `side` stand here? With ANYBODY every gate is open.
const ANYBODY := -1
func is_walkable(c: Vector2i, side := ANYBODY) -> bool:
	return in_bounds(c) and not astar.is_point_solid(c) and (side == ANYBODY or not is_foreign_wall(c, side))


## True when an animal or a person of a side can walk from one cell to the other without
## breaking anything. Fills the whole map area by area after a change.
func connected(a: Vector2i, b: Vector2i, side := 0) -> bool:
	if not is_walkable(a, side) or not is_walkable(b, side):
		return false
	if a == b:
		return true
	if _region_old:
		_region_old = false
		_number_regions()
	var goals := _areas_at(b)
	var open := _areas_at(a)
	var seen := {}
	while not open.is_empty():
		var area: int = open.pop_back()
		if area in goals:
			return true
		seen[area] = true
		for other: int in _walls:  # through the gates that open for them
			if not allied(other, side):
				continue
			for c: Vector2i in _walls[other]:
				if _walls[other][c] == Barrier.GATE:
					var beside := _areas_at(c)
					if area in beside:
						open.append_array(beside.filter(func(n): return not seen.has(n)))
	return false


## The area a cell is in; for a gate the areas on its sides.
func _areas_at(c: Vector2i) -> Array:
	var here := _region[_index(c)]
	if here != 0:
		return [here]
	var row := width + 2
	var at := _index(c)
	return [at - 1, at + 1, at - row, at + row].map(func(n): return _region[n]).filter(func(n): return n != 0)


func _number_regions() -> void:
	_region.resize(_solid.size())
	_region.fill(0)
	var row := width + 2
	for walls: Dictionary in _walls.values():
		for c: Vector2i in walls:
			_solid[_index(c)] = 1
	var count := 0
	for first in _solid.size():
		if _solid[first] != 0 or _region[first] != 0:
			continue
		count += 1
		_region[first] = count
		var open := PackedInt32Array([first])
		while not open.is_empty():
			var at := open[-1]
			open.remove_at(open.size() - 1)
			for n: int in [at - 1, at + 1, at - row, at + row]:
				if _solid[n] == 0 and _region[n] == 0:
					_region[n] = count
					open.append(n)
	for walls: Dictionary in _walls.values():
		for c: Vector2i in walls:
			_solid[_index(c)] = int(walls[c] == Barrier.PALISADE)


## Walkable cell closest to `c`, searching rings up to `max_radius`. Returns `c` if walkable.
func nearest_walkable(c: Vector2i, max_radius: int = 8, side := ANYBODY) -> Vector2i:
	if is_walkable(c, side):
		return c
	for r in range(1, max_radius + 1):
		var best := GrassField.NONE
		var best_d := INF
		for y in range(c.y - r, c.y + r + 1):
			for x in range(c.x - r, c.x + r + 1):
				if absi(x - c.x) != r and absi(y - c.y) != r:
					continue
				var p := Vector2i(x, y)
				if is_walkable(p, side):
					var d := Vector2(p - c).length()
					if d < best_d:
						best_d = d
						best = p
		if best != GrassField.NONE:
			return best
	return GrassField.NONE


## Path from `from` to `to` in grid space for somebody of `side`, the quickest for people or
## else the shortest. Empty when no route exists.
func find_path(from: Vector2, to: Vector2, who := Who.ANIMAL, side := 0) -> PackedVector2Array:
	var result := PackedVector2Array()
	wall_ahead = GrassField.NONE
	var start := nearest_walkable(Iso.cell_of(from), 2, side)
	var goal_cell := Iso.cell_of(to)
	var goal := to
	if not is_walkable(goal_cell, side):
		goal_cell = nearest_walkable(goal_cell, 8, side)
		if goal_cell == GrassField.NONE:
			return result
		goal = Iso.cell_center(goal_cell)
	if start == GrassField.NONE:
		return result
	var grid := astar if who == Who.ANIMAL else _by_time
	var storm := who == Who.STORMER
	_prepare_walls(grid, side, storm, true)
	var cells := grid.get_id_path(start, goal_cell)
	if not cells.is_empty():
		if storm:
			for i in range(1, cells.size()):
				if is_foreign_wall(cells[i], side):
					wall_ahead = cells[i]
					cells = cells.slice(0, i)
					goal = Iso.cell_center(cells[-1])
					break
		var points := PackedVector2Array()
		for i in range(1, cells.size() - 1):
			points.append(Iso.cell_center(cells[i]))
		points.append(goal)
		result = smooth(from, points, _even if who == Who.ANIMAL else _slow, _solid)
	_prepare_walls(grid, side, storm, false)
	return result


## Before one search the walls of the others get ready for it: their gates shut, or, for those
## who storm, all of their walls can be crossed at a price. Afterwards everything is as before.
func _prepare_walls(grid: AStarGrid2D, side: int, storm: bool, on: bool) -> void:
	for other: int in _walls:
		if allied(other, side):
			continue
		var walls: Dictionary = _walls[other]
		for c: Vector2i in walls:
			var gate: bool = walls[c] == Barrier.GATE
			if storm:
				grid.set_point_solid(c, not on and not gate)
				grid.set_point_weight_scale(c, _best_pace * (WALL_PRICE if on else _slow[_index(c)]))
			elif gate:
				grid.set_point_solid(c, on)
			if gate:
				_solid[_index(c)] = int(on)


## Drops waypoints that can be skipped along a straight, clear line that is not slower.
func smooth(from: Vector2, points: PackedVector2Array, slow: PackedFloat32Array, solid: PackedByteArray) -> PackedVector2Array:
	if points.size() < 2:
		return points
	var times := PackedFloat32Array()  # when each point is reached along the whole path
	var time := 0.0
	var last := from
	for p in points:
		time += last.distance_to(p) * 0.5 * (slow[_index(Iso.cell_of(last))] + slow[_index(Iso.cell_of(p))])
		times.append(time)
		last = p
	var out := PackedVector2Array()
	var anchor := from
	var left_at := 0.0
	var i := 0
	while i < points.size():
		var far := i
		for j in range(mini(points.size() - 1, i + LINE_REACH), i, -1):
			if _line_ok(anchor, points[j], 0.3, slow, solid, (times[j] - left_at) * LINE_SLACK + 0.1):
				far = j
				break
		out.append(points[far])
		anchor = points[far]
		left_at = times[far]
		i = far + 1
	return out


## True when a body of radius `clearance` can walk straight from a to b.
## With a `side` the gates of others count as shut.
func line_clear(a: Vector2, b: Vector2, clearance: float = 0.3, side := ANYBODY) -> bool:
	if side == ANYBODY or not has_foreign_walls(side):
		return _line_ok(a, b, clearance, _even, _solid, INF)
	_shut_gates(side, true)
	var clear := _line_ok(a, b, clearance, _even, _solid, INF)
	_shut_gates(side, false)
	return clear


func _shut_gates(side: int, on: bool) -> void:
	for other: int in _walls:
		if not allied(other, side):
			for c: Vector2i in _walls[other]:
				if _walls[other][c] == Barrier.GATE:
					_solid[_index(c)] = int(on)


## True when the straight line is clear and takes no longer than `limit`.
func _line_ok(a: Vector2, b: Vector2, clearance: float, slow: PackedFloat32Array, solid: PackedByteArray, limit: float) -> bool:
	if not is_walkable(Iso.cell_of(a)) or not is_walkable(Iso.cell_of(b)):
		return false
	var dist := a.distance_to(b)
	if dist < 0.001:
		return true
	var side := (b - a).orthogonal() / dist * clearance
	var row := width + 2
	var steps := int(ceil(dist / 0.2))
	var left_over := limit * steps / dist  # counted in steps
	for s in steps + 1:
		var p := a.lerp(b, float(s) / steps)
		var left := p - side
		var right := p + side
		var at := int(p.y + 1.0) * row + int(p.x + 1.0)
		left_over -= slow[at]
		if (left_over < -1.0 or solid[at] != 0
				or solid[int(left.y + 1.0) * row + int(left.x + 1.0)] != 0
				or solid[int(right.y + 1.0) * row + int(right.x + 1.0)] != 0):
			return false
	return true


## Up to `count` walkable cells around `center`, nearest first (formation slots).
func spread_cells(center: Vector2i, count: int, side := ANYBODY) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var start := nearest_walkable(center, 8, side)
	if start == GrassField.NONE:
		return out
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty() and out.size() < count:
		var c: Vector2i = queue.pop_front()
		out.append(c)
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if not seen.has(n) and is_walkable(n, side):
				seen[n] = true
				queue.append(n)
	return out
