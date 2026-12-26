extends "res://tests/test_case.gd"
## Roads, buildings that turn their front to a road, and picking everybody of one type.

const STEP := 1.0 / 30.0
const RIGHT := BuildingDef.Front.RIGHT
const LEFT := BuildingDef.Front.LEFT
const SIDES := [0, 1, 2, 3]  # every BuildingDef.Front
const PLOT := Vector2i(24, 10)  # open grass without a road
const FIELD := Vector2i(16, 20)  # the west end of twelve free cells in a row


const AROUND: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1)]


func _run(w: World, seconds: float, until := Callable()) -> bool:
	for i in int(seconds / STEP):
		w.tick(STEP)
		if until.is_valid() and until.call():
			return true
	return false


func _woodcutters(w: World) -> Array:
	return w.units.filter(func(u): return u.def.id == &"woodcutter")


func _hut() -> BuildingDef:
	return Library.building(&"hunters_hut")


# --- roads --------------------------------------------------------------------------

func test_road_line_has_at_most_one_bend() -> void:
	var w := make_world()
	for to in [Vector2i(28, 10), Vector2i(24, 6), Vector2i(28, 14), Vector2i(24, 10)]:
		var line := w.road_line(PLOT, to)
		check_eq(line[0], PLOT, "starts where the button was pressed")
		check_eq(line[-1], to, "ends under the cursor")
		check_eq(line.size(), absi(to.x - PLOT.x) + absi(to.y - PLOT.y) + 1, "no detour to %s" % to)
		for i in range(1, line.size()):
			check_eq((line[i] - line[i - 1]).length_squared(), 1, "every piece touches the last one by a side")


func test_road_bends_around_a_building() -> void:
	var w := make_world()
	var barn := w._first_building(&"barn", World.PLAYER).cell
	var line := w.road_line(barn + Vector2i(-1, 0), barn + Vector2i(1, 3))
	check(line.all(func(c): return w.can_road(c) or w.map.is_road(c)), "the free way is chosen: %s" % [line])


func test_woodcutters_lay_a_road() -> void:
	var w := make_world()
	var cells := w.road_line(PLOT, PLOT + Vector2i(4, 0))
	var milk := w.bank.get_amount(&"milk")
	check_eq(w.plan_road(cells), 5, "five cells are planned")
	check_eq(w.plan_road(cells), 0, "the same cells are not planned twice")
	check_eq(w.bank.get_amount(&"milk"), milk, "a road costs no milk")
	check(not w.map.is_road(PLOT), "a plan is not a road yet")
	w.order_road(w.units)
	check(w.units.all(func(u): return (u.order == Unit.Order.ROAD) == (u.def.id == &"woodcutter")), "only woodcutters go to work")
	var both := [false]
	var done := _run(w, 40.0, func():
		var at := _woodcutters(w).map(func(u): return u.road_cell)
		both[0] = both[0] or (at[0] != at[1] and not GrassField.NONE in at)
		return w.road_plan.is_empty())
	check(done, "the road is finished")
	check(both[0], "they work on different pieces")
	check(cells.all(w.map.is_road), "every cell is a road")
	check(not cells.any(w.grass.is_grass), "no grass grows on it")
	check(cells.all(w.pathfinder.is_walkable), "people can walk on it")
	w.tick(STEP)
	check(_woodcutters(w).all(func(u): return u.order == Unit.Order.NONE), "and they are free again")


func test_carpenter_lays_a_road_twice_as_fast() -> void:
	var time := {}
	for id in [&"woodcutter", &"carpenter"]:
		var w := make_world()
		var person := w.spawn_unit(id, Iso.cell_center(PLOT), World.PLAYER)
		w.plan_road([PLOT] as Array[Vector2i])
		person.command_road()
		var steps := [0]
		_run(w, 10.0, func(): steps[0] += 1; return w.map.is_road(PLOT))
		time[id] = steps[0] * STEP
	check_near(time[&"woodcutter"], time[&"carpenter"] * 2.0, 0.1, "seconds for one cell")


func test_stopped_road_can_be_finished_later() -> void:
	var w := make_world()
	w.plan_road(w.road_line(PLOT, PLOT + Vector2i(3, 0)))
	w.order_road(_woodcutters(w))
	_run(w, 2.0)
	for u in _woodcutters(w):
		u.command_move(Vector2(20.5, 13.5))
	_run(w, 6.0)
	check(not w.road_plan.is_empty(), "the plan waits")
	w.order_road(_woodcutters(w))
	check(_run(w, 40.0, func(): return w.road_plan.is_empty()), "somebody finishes it")


func test_no_road_through_water_trees_or_buildings() -> void:
	var w := make_world()
	for y in w.map.height:
		for x in w.map.width:
			var c := Vector2i(x, y)
			if (w.map.is_blocked(c) or w.is_bridge(c)) and w.can_road(c):
				check(false, "%s must stay free of roads" % c)
				return
	check(not w.can_road(w._first_building(&"barn", World.PLAYER).cell), "not through a building")
	check(not w.can_road(Vector2i(-1, 3)), "not outside the map")


func test_road_can_be_taken_away_but_not_from_a_hut() -> void:
	var w := make_world()
	w.lay_road(PLOT)
	check_eq(w.remove_road(PLOT), "", "a lonely piece goes away")
	check(not w.map.is_road(PLOT) and w.grass.is_grass(PLOT), "and grass grows there again")
	var hut := w._first_building(&"woodcutters_hut", World.PLAYER)
	var front := hut.front_cells().filter(w.map.is_road)
	check_eq(front.size(), 2, "two pieces in front of the hut")
	check_eq(w.remove_road(front[0]), "", "one of them may go")
	check_eq(w.remove_road(front[1]), "ERR_ROAD_NEEDED", "the last one stays")
	check(w.map.is_road(front[1]), "it is still there")
	var barn := w._first_building(&"barn", World.PLAYER)
	for c in barn.front_cells():
		check_eq(w.remove_road(c), "", "a barn does not need its road")


func test_road_takes_the_flowers() -> void:
	var w := make_world()
	var c := Vector2i(19, 9)
	check(c in w.flowers_near(Vector2(19, 9)), "a cell in bloom")
	w.lay_road(c)
	check(not c in w.flowers_near(Vector2(19, 9)), "bees find nothing on a road")
	check_eq(w.can_place(Library.building(&"apiary"), c, LEFT), "ERR_ON_ROAD", "and nothing can stand on it")


# --- walking on roads ------------------------------------------------------------------

## Seconds a unit needs from one point to another in a quiet world.
func _walk_time(w: World, u: Unit, to: Vector2) -> float:
	u.command_move(to)
	for i in int(60.0 / STEP):
		w.tick(STEP)
		if u.grid_pos.distance_to(to) < 0.1:
			return i * STEP
	return INF


func _empty_world() -> World:
	var w := make_world()
	w.enemy_ai.time_to_raid = 1e9
	for u in w.units.duplicate():
		if u.owner_id == World.PLAYER:
			w.kill_unit(u, null)
	return w


func test_people_walk_faster_on_a_road_and_cows_do_not() -> void:
	var from := Iso.cell_center(PLOT)
	var to := from + Vector2(6.0, 0.0)
	for id in [&"woodcutter", &"cow"]:
		var time := []
		for road in [false, true]:
			var w := _empty_world()
			if road:
				for c in w.road_line(PLOT, PLOT + Vector2i(6, 0)):
					w.lay_road(c)
			time.append(_walk_time(w, w.spawn_unit(id, from, World.PLAYER), to))
		var expected: float = Library.economy().road_speed if id == &"woodcutter" else 1.0
		check_near(time[0] / time[1], expected, 0.05, "%s: times faster on a road" % id)


func test_people_choose_the_road_when_it_is_quicker() -> void:
	var w := _empty_world()
	var from := Iso.cell_center(FIELD)
	var to := from + Vector2(11.0, 0.0)
	var straight := w.pathfinder.find_path(from, to, GridPathfinder.Who.PERSON)
	check_eq(straight.size(), 1, "straight across the field without a road")
	for c in w.road_line(FIELD + Vector2i(0, 1), FIELD + Vector2i(11, 1)):
		w.lay_road(c)
	var person := w.spawn_unit(&"woodcutter", from, World.PLAYER)
	var steps := [0, 0]
	person.command_move(to)
	_run(w, 20.0, func():
		steps[0] += 1
		steps[1] += int(w.map.is_road(person.grid_cell()))
		return person.grid_pos.distance_to(to) < 0.1)
	check(steps[1] > steps[0] * 0.6, "they walk along the road beside it (%d of %d steps)" % [steps[1], steps[0]])
	check(steps[0] * STEP < 11.0 / person.def.speed * 0.95, "and arrive sooner than straight across (%.1f s)" % (steps[0] * STEP))
	check_eq(w.pathfinder.find_path(from, to, GridPathfinder.Who.ANIMAL).size(), 1, "a cow still goes straight")
	for c in w.road_line(FIELD + Vector2i(0, 1), FIELD + Vector2i(11, 1)):
		w.remove_road(c)
	check_eq(w.pathfinder.find_path(from, to, GridPathfinder.Who.PERSON), straight, "without the road the old way is back")


func test_people_do_not_make_a_detour_for_a_road() -> void:
	var w := _empty_world()
	for c in w.road_line(PLOT + Vector2i(-1, 5), PLOT + Vector2i(4, 5)):
		w.lay_road(c)
	var from := Iso.cell_center(PLOT + Vector2i(-1, 0))
	check_eq(w.pathfinder.find_path(from, from + Vector2(5.0, 0.0), GridPathfinder.Who.PERSON).size(), 1, "a road five cells away is no help")


# --- fronts -------------------------------------------------------------------------

func test_hut_needs_a_road_at_its_front() -> void:
	var w := make_world()
	w.bank.add(&"milk", 500)
	for id in [&"hunters_hut", &"woodcutters_hut"]:
		for front in SIDES:
			check_eq(w.can_place(Library.building(id), PLOT, front), "ERR_NEEDS_ROAD", "%s without a road" % id)
	w.lay_road(PLOT + Vector2i(2, 2))
	w.lay_road(PLOT + Vector2i(-1, -1))
	for front in SIDES:
		check_eq(w.can_place(_hut(), PLOT, front), "ERR_NEEDS_ROAD", "a road at a corner is not enough")
	w.lay_road(PLOT + Vector2i(1, 2))
	check_eq(w.can_place(_hut(), PLOT, RIGHT), "ERR_NEEDS_ROAD", "the wrong side")
	check_eq(w.can_place(_hut(), PLOT, LEFT), "", "turned to the road it fits")
	check_eq(w.place_building(&"hunters_hut", PLOT, RIGHT), null, "the site is refused")
	check(w.place_building(&"hunters_hut", PLOT, LEFT) != null, "the turned one is laid")


func test_hut_can_face_a_road_on_every_side() -> void:
	for front: BuildingDef.Front in SIDES:
		var w := make_world()
		w.bank.add(&"milk", 500)
		w.enemy_ai.time_to_raid = 1e9
		var road: Vector2i = PLOT + [Vector2i(2, 0), Vector2i(1, 2), Vector2i(-1, 1), Vector2i(0, -1)][front]
		w.lay_road(road)
		for side in SIDES:
			check_eq(w.can_place(_hut(), PLOT, side), "" if side == front else "ERR_NEEDS_ROAD", "road %d, front %d" % [front, side])
		var hut := w.place_building(&"woodcutters_hut", PLOT, front)
		check_eq(hut.door_cell(), road, "the door is at the road (%d)" % front)
		hut.add_work(1e6)
		check(hut.constructed, "built")
		check_eq(hut._sprite.texture, Library.texture("woodcutters_hut" + ["_se", "_sw", "_nw", "_ne"][front]), "painted from this side (%d)" % front)
		check(not hut._sprite.flip_h, "and not mirrored (%d)" % front)
		var count := w.units.size()
		check_eq(w.recruit(hut, &"woodcutter"), "", "it recruits")
		_run(w, 60.0, func(): return w.units.size() > count)
		check(w.units.size() > count, "and somebody comes out (%d)" % front)
		check(w.units.back().grid_pos.distance_to(Iso.cell_center(road)) < 3.0, "at the door (%d)" % front)


func test_every_building_has_a_back() -> void:
	for id in [&"barn", &"woodcutters_hut", &"hunters_hut", &"watchtower"]:
		var def := Library.building(id)
		check_eq(def.sides().size(), 4, "%s has four sides" % id)
		check(def.picture(BuildingDef.Front.FAR_LEFT) != def.visual_id, "%s has a picture of its back" % id)
	check_eq(Library.building(&"gate").sides().size(), 2, "a gate has two")


func test_barn_and_apiary_stand_without_a_road() -> void:
	var w := make_world()
	for front in SIDES:
		check_eq(w.can_place(Library.building(&"barn"), PLOT, front), "", "a barn stands anywhere")
		check_eq(w.can_place(Library.building(&"apiary"), Vector2i(19, 8), front), "", "an apiary anywhere on its meadow")


func test_planned_road_is_not_enough_for_a_hut() -> void:
	var w := make_world()
	w.plan_road(_hut().front_cells(PLOT, RIGHT))
	check_eq(w.can_place(_hut(), PLOT, RIGHT), "ERR_NEEDS_ROAD", "first the road, then the hut")


func test_huts_on_the_map_stand_by_a_road() -> void:
	var w := make_world()
	for b in w.buildings.filter(func(n): return n.owner_id == World.PLAYER):
		check(not b.def.needs_road or b.front_cells().any(w.map.is_road), "%s has a road at its front" % b.def.id)
		check(b.def.front_cells(b.cell, b.front).has(Iso.cell_of(b.door_point())), "%s has the door at its front" % b.def.id)


func test_standing_building_turns() -> void:
	var w := make_world()
	var hut := w._first_building(&"woodcutters_hut", World.PLAYER)
	for side in SIDES:  # its only road is the one at the door
		if side != hut.front:
			for c in hut.def.front_cells(hut.cell, side):
				if w.map.is_road(c):
					w.remove_road(c)
	check_eq(w.turn_building(hut), "ERR_NEEDS_ROAD", "there is no road on another side")
	check_eq(hut.front, RIGHT, "so it stays as it was")
	for c in hut.def.front_cells(hut.cell, BuildingDef.Front.FAR_LEFT):
		w.lay_road(c)
	var before := [hut.door_point(), hut._sprite.offset, hut._sprite.flip_h, hut._sprite.texture]
	check_eq(w.turn_building(hut), "", "now it turns")
	check_eq(hut.front, BuildingDef.Front.FAR_LEFT, "over the side without a road")
	check(hut.def.front_cells(hut.cell, hut.front).has(Iso.cell_of(hut.door_point())), "the door is on the new side")
	check(hut._sprite.texture != before[3], "and the picture shows the back")
	check_eq(w.turn_building(hut), "", "and back again")
	check_eq([hut.door_point(), hut._sprite.offset, hut._sprite.flip_h, hut._sprite.texture], before, "just as before")
	var barn := w._first_building(&"barn", World.PLAYER)
	var seen := {}
	for i in 4:
		check_eq(w.turn_building(barn), "", "a barn turns without a road")
		seen[barn.front] = true
	check_eq(seen.size(), 4, "to all four sides")


func test_cows_find_the_door_of_a_turned_barn() -> void:
	for turns in [1, 2, 3]:
		var w := make_world()
		w.enemy_ai.time_to_raid = 1e9
		for i in turns:
			w.turn_building(w._first_building(&"barn", World.PLAYER))
		var start := w.milk_total
		_run(w, 90.0, func(): return w.milk_total >= start + 30)
		check(w.milk_total >= start + 30, "milk still comes in after %d turns (%d)" % [turns, w.milk_total - start])


# --- picking everybody of one trade -----------------------------------------------------

func test_same_trade_on_the_screen() -> void:
	var w := make_world()
	var first: Unit = _woodcutters(w)[0]
	var near := w.spawn_unit(&"woodcutter", first.grid_pos + Vector2(1.0, 1.0), World.PLAYER)
	var away := w.spawn_unit(&"woodcutter", Vector2(30.5, 24.5), World.PLAYER)
	var axeman := w.spawn_unit(&"axeman", first.grid_pos + Vector2(-1.0, 1.0), World.PLAYER)
	var archer := w.spawn_unit(&"archer", first.grid_pos + Vector2(1.0, 0.0), World.PLAYER)
	var hunter := w.spawn_unit(&"hunter", first.grid_pos + Vector2(1.5, 0.0), World.PLAYER)
	var marksman := w.spawn_unit(&"marksman", first.grid_pos + Vector2(2.0, 0.0), World.PLAYER)
	var screen := Rect2(first.position - Vector2(500, 300), Vector2(1000, 600))
	var picked := w.same_trade_in_rect(first, screen)
	check(first in picked and near in picked, "woodcutters on the screen")
	check(not away in picked, "not those far away")
	check(axeman in picked, "an axeman is a woodcutter too")
	check(picked.all(func(u): return Library.trade(u.def) == &"woodcutter" and u.owner_id == World.PLAYER), "nobody else")
	var shooters := w.same_trade_in_rect(hunter, screen)
	check(archer in shooters and hunter in shooters and marksman in shooters, "a hunter picks archers and marksmen as well")
	check(not first in shooters, "but no woodcutters")
