extends SceneTree
## Finds places for four villages on every map and writes them into the map files ("starts").
## Run it after the maps have changed (tools/make_maps.py, tools/fortify_camps.py):
##   godot --headless --path . -s res://tools/find_starts.gd
## A good place has room for houses, grass for cows, a road, a flower meadow within reach and a
## way to all the others. The first place is the village of the mission; each next one is as far
## as possible from those before it and from the camp of the bandits.

const HOW_MANY := 4
const ROOM := 9           # cells around the middle that are looked at
const OPEN := 0.64        # so much of them has to be free
const FLOWERS_WITHIN := 24.0
const FLOWERS := 30       # cells of a meadow at least
const FROM_CAMP := 34.0
const EDGE := 800.0       # pixels from the edge of the picture of the map


func _init() -> void:
	for path in Array(MapMenu.maps()) + [MapMenu.SMALL_MAP]:
		var world := World.new()
		world.auto_tick = false
		root.add_child(world)
		world.load_map(path)
		var small := world.map.width < 100
		var starts := _find(world, small)
		_write(path, starts)
		print("%s: %s" % [path.get_file(), starts])
		world.free()
	quit()


func _find(world: World, small: bool) -> Array[Vector2i]:
	var home := world._first_building(&"barn", World.PLAYER)
	var out: Array[Vector2i] = [Vector2i(home.center_grid())]
	var camp := world.enemy_ai.camp().center_grid()
	var good: Array[Vector2i] = []
	var step := 1 if small else 3
	for y in range(ROOM, world.map.height - ROOM, step):
		for x in range(ROOM, world.map.width - ROOM, step):
			if _is_good(world, Vector2i(x, y), camp, small):
				good.append(Vector2i(x, y))
	while out.size() < (2 if small else HOW_MANY) and not good.is_empty():
		var best := good[0]
		var best_d := -1.0
		for c in good:
			var d := (Vector2(c).distance_to(camp) - FROM_CAMP) * 0.6 + 40.0
			for other in out:
				d = minf(d, Vector2(c).distance_to(Vector2(other)))
			if d > best_d:
				best_d = d
				best = c
		out.append(best)
	return out


func _is_good(world: World, c: Vector2i, camp: Vector2, small: bool) -> bool:
	var map := world.map
	if not world.pathfinder.is_walkable(c, World.PLAYER) or Vector2(c).distance_to(camp) < (8.0 if small else FROM_CAMP):
		return false
	if map.has_frame() and not map.frame.grow(-EDGE).has_point(Iso.grid_to_world(Vector2(c))):
		return false
	var free := 0
	var all := 0
	var road := 99.0
	for y in range(-ROOM, ROOM + 1):
		for x in range(-ROOM, ROOM + 1):
			var at := c + Vector2i(x, y)
			all += 1
			if map.is_road(at):
				road = minf(road, Vector2(x, y).length())
			elif map.in_bounds(at) and map.has_grass(at) and world.pathfinder.is_walkable(at):
				free += 1
	if road > 6.0 or free < all * (0.4 if small else OPEN):
		return false
	var flowers := world.flower_meadow.filter(func(f): return Vector2(f - c).length() <= FLOWERS_WITHIN)
	return flowers.size() >= (8 if small else FLOWERS) and world.pathfinder.connected(c, world._first_building(&"barn", World.PLAYER).door_cell(), World.PLAYER)


## Only this one line of the file changes.
func _write(path: String, starts: Array[Vector2i]) -> void:
	var text := FileAccess.get_file_as_string(path)
	var old := RegEx.create_from_string(" \"starts\": .*\\n").sub(text, "")
	var line := " \"starts\": [%s],\n" % ", ".join(starts.map(func(c): return "[%d, %d]" % [c.x, c.y]))
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(old.replace(" \"raids\": {", line + " \"raids\": {"))
