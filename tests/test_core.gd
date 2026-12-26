extends "res://tests/test_case.gd"
## Pure logic: grid maths, resources, unit places, grass, pathfinding, map file.


func test_iso_round_trip() -> void:
	for g in [Vector2(0, 0), Vector2(3.5, 7.25), Vector2(43, 1), Vector2(-2, 5)]:
		var back := Iso.world_to_grid(Iso.grid_to_world(g))
		check(back.is_equal_approx(g), "round trip of %s gave %s" % [g, back])
	check_eq(Iso.cell_of(Vector2(2.99, 0.01)), Vector2i(2, 0), "cell_of")


func test_iso_matches_tilemap() -> void:
	var layer := TileMapLayer.new()
	var tiles := TileSet.new()
	tiles.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	tiles.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	tiles.tile_size = Vector2i(int(Iso.TILE_W), int(Iso.TILE_H))
	layer.tile_set = tiles
	add_node(layer)
	var offset := Iso.grid_to_world(Vector2(0.5, 0.5)) - layer.map_to_local(Vector2i.ZERO)
	for c in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(7, 3), Vector2i(20, 31)]:
		var expected := Iso.grid_to_world(Iso.cell_center(c))
		var actual := layer.map_to_local(c) + offset
		check(actual.is_equal_approx(expected), "cell %s: tilemap %s vs iso %s" % [c, actual, expected])


func test_resource_bank() -> void:
	var bank := ResourceBank.new({"milk": 40})
	check_eq(bank.get_amount(&"milk"), 40, "start milk")
	check_eq(bank.get_amount(&"honey"), 0, "start honey")
	check(bank.can_afford({"milk": 40}), "can afford exact amount")
	check(not bank.spend({"milk": 30, "honey": 1}), "cannot spend missing honey")
	check_eq(bank.get_amount(&"milk"), 40, "failed spend changes nothing")
	check(bank.spend({"milk": 30}), "spend milk")
	check_eq(bank.get_amount(&"milk"), 10, "milk after spending")


func test_slot_pool_holds_four() -> void:
	var pool := SlotPool.new(4)
	for i in 3:
		check(pool.occupy(i + 1), "occupy %d" % i)
	check(pool.reserve(), "reserve the fourth place")
	check(not pool.has_free(), "full with a reservation")
	check(not pool.reserve(), "no fifth reservation")
	check(pool.occupy(9), "reservation turns into a unit")
	check_eq(pool.used(), 4, "four used")
	pool.release(2)
	check(pool.has_free(), "release frees a place")


func test_grass_eat_and_regrow() -> void:
	var g := GrassField.new()
	g.setup(4, 4)
	var c := Vector2i(1, 1)
	g.set_cell(c, 100.0, 10.0, 1.0)
	check_eq(g.level(c), 0, "full cell is lush")
	check_near(g.eat(c, 70.0), 70.0, 0.001, "eat 70")
	check_near(g.eat(c, 50.0), 30.0, 0.001, "only 30 left")
	g.refresh_level(c)
	check_eq(g.level(c), 3, "eaten cell is bare")
	var changed := g.tick(5.0)
	check_near(g.get_amount(c), 50.0, 0.001, "regrows 10 per second")
	check(c in changed, "level change is reported")
	g.tick(100.0)
	check_near(g.get_amount(c), 100.0, 0.001, "regrowth stops at maximum")


func test_grass_reservation() -> void:
	var g := GrassField.new()
	g.setup(6, 6)
	g.set_cell(Vector2i(2, 2), 100.0, 1.0)
	g.set_cell(Vector2i(4, 4), 100.0, 1.0)
	var walk := func(_c): return true
	var first := g.find_best(Vector2(2.5, 2.5), 5, 10.0, 1, walk)
	check_eq(first, Vector2i(2, 2), "nearest full cell")
	g.reserve(first, 1)
	var second := g.find_best(Vector2(2.5, 2.5), 5, 10.0, 2, walk)
	check_eq(second, Vector2i(4, 4), "another cow takes another cell")
	g.release(1)
	check_eq(g.reserved_by(first), -1, "release frees the cell")


func test_pathfinder_goes_around_wall() -> void:
	var pf := GridPathfinder.new()
	pf.setup(10, 10)
	for y in range(0, 8):
		pf.set_blocked(Vector2i(5, y), true)
	var path := pf.find_path(Vector2(1.5, 1.5), Vector2(8.5, 1.5))
	check(not path.is_empty(), "path exists")
	var prev := Vector2(1.5, 1.5)
	for p in path:
		check(pf.line_clear(prev, p, 0.0), "segment %s -> %s crosses the wall" % [prev, p])
		prev = p
	check(path[path.size() - 1].is_equal_approx(Vector2(8.5, 1.5)), "ends at goal")


func test_pathfinder_unreachable_and_blocked_goal() -> void:
	var pf := GridPathfinder.new()
	pf.setup(10, 10)
	for y in 10:
		pf.set_blocked(Vector2i(5, y), true)
	check(pf.find_path(Vector2(1.5, 1.5), Vector2(8.5, 1.5)).is_empty(), "no path through a full wall")
	var path := pf.find_path(Vector2(1.5, 1.5), Vector2(5.5, 3.5))
	check(not path.is_empty(), "blocked goal falls back to a nearby cell")
	check(pf.is_walkable(Iso.cell_of(path[path.size() - 1])), "fallback goal is walkable")


func test_spread_cells_are_unique() -> void:
	var pf := GridPathfinder.new()
	pf.setup(10, 10)
	var cells := pf.spread_cells(Vector2i(5, 5), 6)
	check_eq(cells.size(), 6, "six formation cells")
	var seen := {}
	for c in cells:
		check(not seen.has(c), "cell %s used twice" % c)
		seen[c] = true


func test_map_file_is_valid() -> void:
	var map := MapData.load_file("res://data/maps/meadow_01.json")
	check(map.errors.is_empty(), "map errors: %s" % ", ".join(map.errors))
	check_eq(map.width, 44, "width")
	check_eq(map.height, 44, "height")
	check(map.is_blocked(Vector2i(0, 0)), "corner is forest")
	check(not map.entities.is_empty(), "map has entities")


## line_clear() keeps its own copy of the blocked cells; it must follow every change.
func test_straight_line_follows_blocked_cells() -> void:
	var pf := GridPathfinder.new()
	pf.setup(10, 10)
	var a := Vector2(0.5, 5.5)
	var b := Vector2(9.5, 5.5)
	check(pf.line_clear(a, b), "an empty field is clear")
	pf.set_blocked(Vector2i(5, 5), true)
	check(not pf.line_clear(a, b), "a blocked cell stands in the way")
	check(pf.line_clear(Vector2(0.5, 7.5), Vector2(9.5, 7.5)), "but not two rows away")
	pf.set_blocked(Vector2i(5, 5), false)
	check(pf.line_clear(a, b), "clear again when the cell is free")
	check(not pf.line_clear(a, Vector2(12.0, 5.5)), "nothing is clear outside the map")
	check(pf.line_clear(Vector2(0.1, 0.1), Vector2(0.1, 0.1)), "a point is a clear line")
