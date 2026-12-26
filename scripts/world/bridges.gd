class_name Bridges
extends Node2D
## Wooden bridges over the cells where a road crosses water. Cells that touch make one bridge.
## It follows them from one bank to the other, so a long one over a swamp may bend.

const DECK := Color("b98a58")
const LIGHT := Color("d2a672")
const DARK := Color("7a5236")
const INK := Color("2f211d")
const WIDE := 0.62  # half the width of a deck in cells
const RAIL := 17.0  # height of the rail in pixels
const PLANK := 0.2  # cells
const AROUND := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var _map: MapData


func _init(map: MapData) -> void:
	_map = map


func _is_bridge(c: Vector2i) -> bool:
	return _map.in_bounds(c) and _map.terrain_at(c) == MapData.Terrain.BRIDGE


func _draw() -> void:
	var seen := {}
	for i in _map.terrain.size():
		var c := Vector2i(i % _map.width, i / _map.width)
		if _map.terrain[i] == MapData.Terrain.BRIDGE and not seen.has(c):
			_deck(_line(c, seen))


## The way over a bridge, from bank to bank: the longest of all shortest ways over its cells.
func _line(first: Vector2i, seen: Dictionary) -> PackedVector2Array:
	var came := _spread(_spread(first).keys()[-1])
	for c: Vector2i in came:
		seen[c] = true
	var cells: Array[Vector2i] = [came.keys()[-1]]
	while came[cells[-1]] != cells[-1]:
		cells.append(came[cells[-1]])
	_reach_land(cells)
	cells.reverse()
	_reach_land(cells)
	var line := PackedVector2Array()
	for c in cells:
		line.append(Iso.cell_center(c))
	for round in 4:  # the steps of the grid become a curve
		var smooth := line.duplicate()
		for i in range(1, line.size() - 1):
			smooth[i] = (line[i - 1] + line[i] * 2.0 + line[i + 1]) * 0.25
		line = smooth
	return line


## cell -> the cell before it, for all cells of the bridge, the nearest first.
func _spread(first: Vector2i) -> Dictionary:
	var came := {first: first}
	var open: Array[Vector2i] = [first]
	var next := 0
	while next < open.size():
		for d: Vector2i in AROUND:
			var n := open[next] + d
			if _is_bridge(n) and not came.has(n):
				came[n] = open[next]
				open.append(n)
		next += 1
	return came


## Adds the cell of the road, or of any dry land, where the bridge begins.
func _reach_land(cells: Array[Vector2i]) -> void:
	var before := cells[-2] if cells.size() > 1 else cells[-1]
	var best := cells[-1]
	var best_worth := 0
	for d: Vector2i in AROUND:
		var n := cells[-1] + d
		if n != before and _map.in_bounds(n) and not _map.is_blocked(n) and not _is_bridge(n):
			var worth := 1 + 4 * int(_map.is_road(n)) + int(n - cells[-1] == cells[-1] - before)
			if worth > best_worth:
				best_worth = worth
				best = n
	if best != cells[-1]:
		cells.append(best)


func _deck(line: PackedVector2Array) -> void:
	if line.size() < 2:
		return
	var long := 0.0
	for i in line.size() - 1:
		long += line[i].distance_to(line[i + 1])
	var steps := maxi(2, roundi(long / PLANK))
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in steps + 1:
		var at := _along(line, long * i / steps)
		var way := (_along(line, minf(long, long * i / steps + 0.4)) - _along(line, maxf(0.0, long * i / steps - 0.4))).normalized()
		var side := way.orthogonal() * WIDE
		var arch := Vector2(0.0, 8.0 * minf(1.0, long / 6.0) * sin(PI * i / steps) + 1.0)
		left.append(Iso.grid_to_world(at - side) - arch)
		right.append(Iso.grid_to_world(at + side) - arch)
	# The side that can be seen is the one lower on the screen.
	var near := left if left[steps / 2].y > right[steps / 2].y else right
	draw_polyline(Transform2D(0.0, Vector2(0.0, 5.0)) * near, INK, 11.0, true)
	draw_polyline(Transform2D(0.0, Vector2(0.0, 4.0)) * near, DARK, 8.0, true)
	for i in steps:
		var plank := PackedVector2Array([left[i], left[i + 1], right[i + 1], right[i]])
		draw_colored_polygon(plank, LIGHT if absi(i * 7919 + int(line[0].x)) % 3 == 0 else DECK)
		draw_line(plank[1], plank[2], Color(INK, 0.75), 1.4, true)
	for side: PackedVector2Array in ([left, right] if near == right else [right, left]):
		draw_polyline(side, INK, 1.6, true)
		for i in range(0, steps + 1, 4):
			var post := side[mini(i, steps)]
			draw_line(post, post - Vector2(0.0, RAIL + 4.0), INK, 7.4, true)
			draw_line(post - Vector2(0.0, 1.0), post - Vector2(0.0, RAIL + 2.6), DECK, 4.4, true)
		var rail := Transform2D(0.0, Vector2(0.0, -RAIL)) * side
		draw_polyline(rail, INK, 6.4, true)
		draw_polyline(rail, LIGHT, 3.4, true)


func _along(line: PackedVector2Array, far: float) -> Vector2:
	for i in line.size() - 1:
		var step := line[i].distance_to(line[i + 1])
		if far <= step:
			return line[i].lerp(line[i + 1], far / maxf(step, 0.0001))
		far -= step
	return line[-1]
