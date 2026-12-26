extends "res://tests/test_case.gd"
## Every map of the game: the ten large ones and the small one that most tests use.

const STEP := 1.0 / 30.0


func _all_maps() -> Array:
	return ["res://data/maps/meadow_01.json"] + Array(MapMenu.maps())


func _world(path: String) -> World:
	var w := World.new()
	w.auto_tick = false
	add_node(w)
	w.load_map(path)
	return w


func _done(w: World) -> void:
	_nodes.erase(w)
	w.free()


## True when the map ends right next to this cell.
func _at_edge(w: World, c: Vector2i) -> bool:
	if not w.map.has_frame():
		return c.x == 0 or c.y == 0 or c.x == w.map.width - 1 or c.y == w.map.height - 1
	return not w.map.frame.grow(-Iso.TILE_W).has_point(Iso.grid_to_world(Iso.cell_center(c)))


func test_there_are_ten_maps() -> void:
	check_eq(MapMenu.maps().size(), 10, "maps in the menu")
	for path in MapMenu.maps():
		var map := MapData.load_file(path)
		check(map.errors.is_empty(), "%s: %s" % [path, map.errors])
		for key in [map.title_key, map.subtitle_key, map.brief_key, map.objective_key]:
			check(key != "" and tr(key) != key, "%s has a text for '%s'" % [map.id, key])
		check(map.small_picture() != null, "%s has a small picture" % map.id)


## Tomek's wish: every map has a road that comes in at one edge and leaves at another.
func test_a_road_leads_through_every_map() -> void:
	for path in _all_maps():
		var w := _world(path)
		var seen := {}
		var most := 0.0
		for y in w.map.height:
			for x in w.map.width:
				var first := Vector2i(x, y)
				if seen.has(first) or not w.map.is_road(first) or not _at_edge(w, first):
					continue
				# Everything one can reach from here on roads and bridges alone.
				var ends: Array[Vector2i] = []
				var open: Array[Vector2i] = [first]
				seen[first] = true
				while not open.is_empty():
					var c: Vector2i = open.pop_back()
					if _at_edge(w, c):
						ends.append(c)
					for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						var n: Vector2i = c + d
						if not seen.has(n) and (w.map.is_road(n) or w.is_bridge(n)) and (w.pathfinder.is_walkable(n) or w.pathfinder.is_foreign_wall(n)):
							seen[n] = true
							open.append(n)
				for e in ends:
					most = maxf(most, Iso.grid_to_world(Vector2(e)).distance_to(Iso.grid_to_world(Vector2(first))))
		var size := w.world_bounds().size
		check(most > minf(size.x, size.y) * 0.6, "%s: the road goes through (%.0f of %s)" % [w.map.id, most, size])
		_done(w)


func test_every_map_can_be_played() -> void:
	for path in _all_maps():
		var w := _world(path)
		var id := w.map.id
		var people := w.units.filter(func(u): return u.owner_id == World.PLAYER and not u.def.is_animal)
		var cows := w.units.filter(func(u): return u.owner_id == World.PLAYER and u.def.is_animal)
		check(people.size() == 3 and cows.size() == 3, "%s starts with three people and three cows" % id)
		var strays: Array = w.units.filter(func(u): return u.owner_id != World.PLAYER and u.def.is_animal) + w.companions
		check_eq(strays.map(func(a): return a.owner_id).count(World.ENEMY), 2, "%s: bandits keep two cows" % id)
		check(strays.size() >= 6, "%s: three wild cows and a wolf" % id)
		for a in strays:
			check(w.pathfinder.connected(people[0].grid_cell(), Iso.cell_of(a.grid_pos)), "%s: a shepherd can walk to the %s at %s" % [id, a.def.id, a.grid_pos])
		check(w.units.all(func(u): return u.post != null or w.pathfinder.is_walkable(u.grid_cell())), "%s: everybody stands on free ground" % id)
		var camp := w.enemy_ai.camp()
		check(camp != null, "%s has a bandit camp" % id)
		check(w.pathfinder.find_path(people[0].grid_pos, camp.door_point(), GridPathfinder.Who.PERSON).is_empty(), "%s: the camp is closed" % id)
		check(not w.pathfinder.find_path(people[0].grid_pos, camp.door_point(), GridPathfinder.Who.STORMER).is_empty(), "%s: but its wall can be reached" % id)
		check(w.walls.has(w.pathfinder.wall_ahead) and w.walls[w.pathfinder.wall_ahead].owner_id == World.ENEMY, "%s: and broken" % id)
		check(not w.pathfinder.find_path(camp.door_point(), cows[0].grid_pos, GridPathfinder.Who.STORMER, World.ENEMY).is_empty(), "%s: bandits reach the herd" % id)
		check_eq(w.pathfinder.wall_ahead, GrassField.NONE, "%s: their own gate lets them out" % id)
		var towers := w.buildings.filter(func(b): return b is Tower)
		check(towers.size() == 2 and towers.all(func(t): return t.owner_id == World.ENEMY and t.guest != null and t.guest.def.ranged), "%s: an archer stands in both watchtowers" % id)
		var barn := w._first_building(&"barn", World.PLAYER)
		check(not w.pathfinder.find_path(cows[0].grid_pos, barn.door_point()).is_empty(), "%s: cows reach the barn" % id)
		for b in w.buildings:
			var fort: bool = b is Wall or b is Tower  # of the bandits, who do not spare flowers
			check(b.footprint_cells().all(func(c): return not w.map.is_blocked(c) and (fort or not w.map.is_road(c) and not w.map.is_flower_meadow(c))), "%s: %s stands on free ground" % [id, b.def.id])
			check(not b.def.id == &"palisade" or not w.map.is_road(b.cell), "%s: no stakes on a road" % id)
			if b.def.needs_road and b.owner_id == World.PLAYER:
				check(b.front_cells().any(w.map.is_road), "%s: %s has its front at a road" % [id, b.def.id])
		var apiary := Library.building(&"apiary")
		check(w.flower_meadow.any(func(c): return w.can_place(apiary, c, apiary.front) == ""), "%s has a place for an apiary" % id)
		var hut := Library.building(&"hunters_hut")
		var tower := Library.building(&"watchtower")
		for def: BuildingDef in [hut, tower]:
			var plots := 0
			for i in w.map.terrain.size():
				plots += int(w.can_place(def, Vector2i(i % w.map.width, i / w.map.width), def.front) == "")
				if plots == 3:
					break
			check(plots >= 3, "%s has places for %s without a new road (%d)" % [id, def.id, plots])
		_done(w)


func test_cows_give_milk_on_every_map() -> void:
	for path in _all_maps():
		var w := _world(path)
		w.enemy_ai.time_to_raid = INF
		for i in int(75.0 / STEP):
			w.tick(STEP)
		check(w.milk_total >= 30, "%s: three cows bring milk (%d in 75 s)" % [w.map.id, w.milk_total])
		_done(w)


func test_people_can_walk_almost_everywhere() -> void:
	for path in MapMenu.maps():
		var w := _world(path)
		var open := 0
		var shown := 0
		for y in w.map.height:
			for x in w.map.width:
				var c := Vector2i(x, y)
				if w.map.frame.has_point(Iso.grid_to_world(Iso.cell_center(c))):
					shown += 1
					open += int(w.pathfinder.is_walkable(c))
		check(shown > 20000, "%s is large (%d cells)" % [w.map.id, shown])
		check(open > shown * 0.5, "%s: one can walk on %d of %d cells" % [w.map.id, open, shown])
		_done(w)


func test_bridges_are_as_quick_as_roads() -> void:
	for path in _all_maps():
		var w := _world(path)
		for i in w.map.terrain.size():
			var c := Vector2i(i % w.map.width, i / w.map.width)
			if w.is_bridge(c) and (not w.pathfinder.is_walkable(c) or w.speed_factor(c, true) != w.economy.road_speed):
				check(false, "%s: the bridge at %s" % [w.map.id, c])
				break
		_done(w)


func test_minimap_shows_the_whole_map() -> void:
	var w := _world("res://data/maps/map_01.json")
	var camera := RtsCamera.new()
	w.add_child(camera)
	var small := Minimap.new()
	small.setup(w, camera)
	add_node(small)
	small.size = small.custom_minimum_size
	var area := w.world_bounds()
	check(small.to_world(Vector2.ZERO).is_equal_approx(area.position), "its corner is the corner of the map")
	check(small.to_world(small.size).is_equal_approx(area.end), "and so is the other one")
	var cow := w.units[0].position
	check(small.to_world(small._place(cow)).distance_to(cow) < 1.0, "a dot and a click mean the same place")


func test_camera_stays_on_the_map() -> void:
	var area := MapData.load_file("res://data/maps/map_01.json").frame
	var half := Vector2(800, 450)
	for corner in [Vector2(-9999, -9999), Vector2(9999, 99999), area.get_center()]:
		var middle := RtsCamera.inside(corner, area, half)
		check(area.encloses(Rect2(middle - half, half * 2.0)), "the map fills the screen near %s" % corner)
	check_eq(RtsCamera.inside(area.get_center(), area, half), area.get_center(), "it does not move without need")
	check_eq(RtsCamera.inside(Vector2.ZERO, area, area.size), area.get_center(), "a small map stays in the middle of a large screen")


## A browser needs long for every command, so a whole bridge far away must not cost anything.
func test_bridges_are_drawn_in_short_parts() -> void:
	for path in ["res://data/maps/map_03.json", "res://data/maps/map_08.json", "res://data/maps/map_01.json"]:
		var bridges := Bridges.new(MapData.load_file(path))
		add_node(bridges)
		check(bridges.get_child_count() > 0, "%s has bridges" % path)
		for part: Bridges.Part in bridges.get_children():
			var box := Rect2(part.points[0], Vector2.ZERO)
			for p in part.points:
				box = box.expand(p)
			check(box.size.length() < 700.0, "a part is not longer than a small piece of the screen: %s" % box)
			check(part.corners.size() % 3 == 0 and part.colours.size() == part.points.size(), "whole triangles, each corner with a colour")
