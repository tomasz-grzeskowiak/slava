class_name Bridges
extends Node2D
## Wooden bridges over the cells where a road crosses water. Cells that touch make one bridge.
## It follows them from one bank to the other, so a long one over a swamp may bend.
## A bridge is cut into short parts, each with all its triangles in one array: the engine leaves out
## the parts that nobody sees and draws the others with one command each. As lines and polygons the
## bridges of the marshes were 2800 commands in every frame, which a browser needs 40 ms for.

const DECK := Color("b98a58")
const LIGHT := Color("d2a672")
const DARK := Color("7a5236")
const INK := Color("2f211d")
const WIDE := 0.62  # half the width of a deck in cells
const RAIL := 17.0  # height of the rail in pixels
const PLANK := 0.2  # cells
const PART := 20      # planks in one part
const FEATHER := 1.25  # pixels over which an edge fades out
const AROUND := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var _map: MapData


## Triangles that are drawn together, one over the other in the order in which they came.
class Part:
	extends Node2D
	var points := PackedVector2Array()
	var colours := PackedColorArray()
	var corners := PackedInt32Array()

	func _draw() -> void:
		if not corners.is_empty():
			RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), corners, points, colours)

	func quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, near: Color, far: Color) -> void:
		var first := points.size()
		points.append_array([a, b, c, d])
		colours.append_array([near, near, far, far])
		corners.append_array([first, first + 1, first + 2, first, first + 2, first + 3])

	## A piece of a line with soft edges, from one point of it to another.
	func stroke(line: PackedVector2Array, from: int, to: int, colour: Color, width: float) -> void:
		var clear := Color(colour, 0.0)
		for i in range(from, to):
			var a := _across(line, i)
			var b := _across(line, i + 1)
			var half := width * 0.5
			quad(line[i] - a * half, line[i + 1] - b * half, line[i + 1] + b * half, line[i] + a * half, colour, colour)
			for side: float in [-1.0, 1.0]:
				quad(line[i] + a * half * side, line[i + 1] + b * half * side, line[i + 1] + b * (half + FEATHER) * side, line[i] + a * (half + FEATHER) * side, colour, clear)

	func _across(line: PackedVector2Array, i: int) -> Vector2:
		return (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized().orthogonal()


func _init(map: MapData) -> void:
	_map = map


func _is_bridge(c: Vector2i) -> bool:
	return _map.in_bounds(c) and _map.terrain_at(c) == MapData.Terrain.BRIDGE


func _ready() -> void:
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
	var far := right if near == left else left
	for from in range(0, steps, PART):
		var to := mini(from + PART, steps)
		var part := _part()
		part.stroke(Transform2D(0.0, Vector2(0.0, 5.0)) * near, from, to, INK, 11.0)
		part.stroke(Transform2D(0.0, Vector2(0.0, 4.0)) * near, from, to, DARK, 8.0)
		for i in range(from, to):
			var wood := LIGHT if absi(i * 7919 + int(line[0].x)) % 3 == 0 else DECK
			part.quad(left[i], left[i + 1], right[i + 1], right[i], wood, wood)
			part.stroke(PackedVector2Array([left[i + 1], right[i + 1]]), 0, 1, Color(INK, 0.75), 1.4)
	for side: PackedVector2Array in [far, near]:  # over all the planks, the nearer rail last
		for from in range(0, steps, PART):
			var to := mini(from + PART, steps)
			var posts := _part()
			posts.stroke(side, from, to, INK, 1.6)
			for i in range(from, to + int(to == steps), 4):
				var post := side[i]
				posts.stroke(PackedVector2Array([post, post - Vector2(0.0, RAIL + 4.0)]), 0, 1, INK, 7.4)
				posts.stroke(PackedVector2Array([post - Vector2(0.0, 1.0), post - Vector2(0.0, RAIL + 2.6)]), 0, 1, DECK, 4.4)
		var rail := Transform2D(0.0, Vector2(0.0, -RAIL)) * side
		for from in range(0, steps, PART):  # over the posts of its neighbours, too
			var to := mini(from + PART, steps)
			var part := _part()
			part.stroke(rail, from, to, INK, 6.4)
			part.stroke(rail, from, to, LIGHT, 3.4)


func _part() -> Part:
	var part := Part.new()
	add_child(part)
	return part


func _along(line: PackedVector2Array, far: float) -> Vector2:
	for i in line.size() - 1:
		var step := line[i].distance_to(line[i + 1])
		if far <= step:
			return line[i].lerp(line[i + 1], far / maxf(step, 0.0001))
		far -= step
	return line[-1]
