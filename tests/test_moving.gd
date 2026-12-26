extends "res://tests/test_case.gd"
## Demolishing buildings and roads, and moving buildings and wells to another place.

const STEP := 1.0 / 30.0
const RIGHT := BuildingDef.Front.RIGHT
const LEFT := BuildingDef.Front.LEFT
const PLOT := Vector2i(24, 10)  # open grass without a road
const PASTURE := Vector2i(16, 20)  # the west end of twelve free cells in a row


func _run(w: World, seconds: float, until := Callable()) -> bool:
	for i in int(seconds / STEP):
		w.tick(STEP)
		if until.is_valid() and until.call():
			return true
	return false


func _quiet(w: World) -> void:
	w.enemy_ai.time_to_raid = 1e6


func _hut(w: World) -> Building:
	return w._first_building(&"woodcutters_hut", World.PLAYER)


func _barn(w: World) -> Building:
	return w._first_building(&"barn", World.PLAYER)


func _people(w: World, id: StringName) -> Array:
	return w.units.filter(func(u): return u.def.id == id and u.owner_id == World.PLAYER)


## A road in front of the plot on which a hut would face it.
func _road_for(w: World, def: BuildingDef, at: Vector2i) -> void:
	for c in def.front_cells(at, RIGHT):
		w.lay_road(c)


# --- demolishing --------------------------------------------------------------------

func test_half_of_the_price_comes_back() -> void:
	var w := make_world()
	var hut := _hut(w)
	var price := int(hut.def.cost["milk"])
	check_eq(w.refund_for(hut)["milk"], price / 2, "half for a sound house")
	hut.hp = hut.def.max_hp / 2
	check_eq(w.refund_for(hut)["milk"], price / 4, "less for a damaged one")
	var site := place_by_road(w, &"hunters_hut", PLOT)
	check_eq(w.refund_for(site)["milk"], int(site.def.cost["milk"]), "all of it for a site")


func test_people_live_on_without_their_house() -> void:
	var w := make_world()
	_quiet(w)
	var hut := _hut(w)
	var cells := hut.footprint_cells()
	var people := _people(w, &"woodcutter")
	var milk := w.bank.get_amount(&"milk")
	var back: int = w.refund_for(hut)["milk"]
	var said: Array[String] = []
	w.message.connect(func(text): said.append(text))
	w.demolish(hut)
	check_eq(w.bank.get_amount(&"milk"), milk + back, "the milk is back")
	check(hut.display_name in " ".join(said) and str(back) in " ".join(said), "the player hears about it: %s" % [said])
	check(people.all(func(u): return not u.dead and u.home == null), "its people live on")
	check(cells.all(w.pathfinder.is_walkable), "the plot is free")
	_run(w, 0.2)
	check(not hut in w.buildings and w.can_place(Library.building(&"barn"), hut.cell, hut.front) == "", "something else can stand there")
	check(not hut._stage == hut.def.ruins, "people leave no ruins of their own house")


func test_people_in_training_are_paid_back() -> void:
	var w := make_world()
	var hut := _hut(w)
	var empty := w.refund_for(hut)
	w.bank.add(&"milk", 200)
	check_eq(w.recruit(hut, &"woodcutter"), "", "one is in training")
	check_eq(int(w.refund_for(hut)["milk"]) - int(empty["milk"]), int(Library.unit(&"woodcutter").cost["milk"]), "their price comes back in full")


func test_the_player_cannot_demolish_the_camp() -> void:
	var w := make_world()
	var camp := w.enemy_ai.camp()
	w.demolish(camp)
	check(not camp.dead and w.move_building(camp, PLOT, RIGHT) == "ERR_CANNOT_MOVE", "the camp stays")


# --- moving -------------------------------------------------------------------------

func test_a_moved_hut_is_built_again_by_its_people() -> void:
	var w := make_world()
	_quiet(w)
	var hut := _hut(w)
	var old := hut.footprint_cells()
	var people := _people(w, &"woodcutter")
	var milk := w.bank.get_amount(&"milk")
	var used := hut.slots.used()
	hut.hp = 200
	_road_for(w, hut.def, PLOT)
	check_eq(w.move_building(hut, PLOT, RIGHT), "", "there is room and a road")
	check_eq(w.bank.get_amount(&"milk"), milk, "it costs no milk")
	check(old.all(w.pathfinder.is_walkable) and not w.pathfinder.is_walkable(PLOT), "the old plot is free, the new one is taken")
	check(not hut.constructed and is_equal_approx(hut.build_progress, Building.MOVED), "it is half built")
	check_eq(hut.can_recruit(&"woodcutter"), "ERR_NOT_BUILT", "nobody is trained meanwhile")
	check(people.all(func(u): return u.home == hut) and hut.slots.used() == used, "its people keep their places")
	check(people.any(func(u): return u.order == Unit.Order.BUILD and u.target == hut), "somebody goes to work without being told")
	check(_run(w, 60.0, func(): return hut.constructed), "and puts it up")
	check(hut.hp <= 210, "moving does not repair a house (%d)" % hut.hp)


func test_a_hut_keeps_its_queue_and_its_flag() -> void:
	var w := make_world()
	_quiet(w)
	var hut := _hut(w)
	w.bank.add(&"milk", 200)
	w.recruit(hut, &"woodcutter")
	_run(w, 1.0)
	var progress := hut.progress
	w.set_rally(hut, Iso.cell_center(PASTURE))
	_road_for(w, hut.def, PLOT)
	w.move_building(hut, PLOT, RIGHT)
	_run(w, 0.5)
	check(hut.queue.size() == 1 and hut.progress == progress and progress > 0.0, "training waits")
	check(hut.rally == Iso.cell_center(PASTURE), "the flag stays where it was")
	check(_run(w, 90.0, func(): return hut.queue.is_empty()), "and goes on in the new place")


func test_a_building_goes_only_where_it_could_be_built() -> void:
	var w := make_world()
	var hut := _hut(w)
	var at := hut.cell
	check_eq(w.move_building(hut, PLOT, RIGHT), "ERR_NEEDS_ROAD", "a hut needs a road")
	check_eq(w.move_building(hut, _barn(w).cell, RIGHT), "ERR_CANNOT_PLACE", "there is a barn")
	check(hut.cell == at and hut.constructed, "it did not go anywhere")
	check_eq(w.move_building(hut, at, hut.front), "", "putting it back is fine")
	check(hut.constructed, "and costs no work")


func test_a_barn_can_move_by_one_cell() -> void:
	var w := make_world()
	_quiet(w)
	var barn := _barn(w)
	var at := barn.cell
	var step := Vector2i.ZERO
	for side: Vector2i in [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1)]:
		if w.can_place(barn.def, at + side, barn.front, barn) == "":
			step = side
	check(step != Vector2i.ZERO, "its own walls are not in the way")
	check_eq(w.move_building(barn, at + step, barn.front), "", "it moves")
	for y in range(-1, 3):
		for x in range(-1, 3):
			var c := at + Vector2i(x, y)
			if barn.occupies(c):
				check(not w.pathfinder.is_walkable(c), "%s is under the barn" % c)
	check_eq(w.buildings.count(barn), 1, "there is still one barn")


func test_cows_wait_for_their_barn() -> void:
	var w := make_world()
	_quiet(w)
	var barn := _barn(w)
	var cow: Cow = _people(w, &"cow")[0]
	cow.brain.milk = cow.brain.config.udder_capacity
	var place := Vector2i.ZERO
	for r in range(4, 9):
		for side: Vector2i in [Vector2i(-r, 0), Vector2i(0, -r), Vector2i(r, 0), Vector2i(0, r)]:
			if place == Vector2i.ZERO and w.can_place(barn.def, barn.cell + side, barn.front, barn) == "":
				place = barn.cell + side
	for u in _people(w, &"woodcutter"):  # nobody builds yet
		u.command_move(Iso.cell_center(PLOT))
	check_eq(w.move_building(barn, place, barn.front), "", "the barn moves")
	var total := w.milk_total
	_run(w, 6.0)
	check(cow.home == barn and cow.brain.milk > 1.0, "the cow keeps its milk and its home")
	check_eq(w.milk_total, total, "nothing is delivered to a building site")
	w.order_build(_people(w, &"woodcutter"), barn)
	check(_run(w, 90.0, func(): return w.milk_total > total), "then it brings the milk to the new place")


func test_a_guard_climbs_down_before_the_tower_moves() -> void:
	var w := make_world()
	_quiet(w)
	var def := Library.building(&"watchtower")
	for c in def.front_cells(PLOT, def.front):
		w.lay_road(c)
	var tower: Tower = w.spawn_building(&"watchtower", PLOT, def.front, World.PLAYER)
	var archer: Unit = _people(w, &"archer")[0]
	w.enter_tower(archer, tower)
	check(tower.guest == archer, "somebody is up there")
	var next := PLOT + (Vector2i(3, 0) if def.front == LEFT else Vector2i(0, 3))
	for c in def.front_cells(next, def.front):
		w.lay_road(c)
	check_eq(w.move_building(tower, next, def.front), "", "the tower moves")
	check(tower.guest == null and archer.post == null and not archer.dead, "the guard stands on the ground")
	check(w.can_walk_to(archer.grid_pos), "on a free cell")


func test_bandits_follow_a_house_that_moves() -> void:
	var w := make_quiet_world()
	var hut := _hut(w)
	_road_for(w, hut.def, PLOT)
	var bandit := w.spawn_unit(&"bandit", hut.door_point(), World.ENEMY)
	bandit.attack(hut)
	check(_run(w, 5.0, func(): return hut.hp < hut.def.max_hp), "it is attacked")
	check_eq(w.move_building(hut, PLOT, RIGHT), "", "the hut moves")
	var left := hut.hp
	check(_run(w, 40.0, func(): return hut.hp < left), "the bandit comes after it")
	check(w.gap(bandit, hut) < 2.0, "and stands beside the new place")


func test_an_artefact_and_an_animal_make_room() -> void:
	var w := make_quiet_world()
	var barn := _barn(w)
	var item := w.spawn_item(Library.item_ids()[0], Iso.cell_center(PLOT))
	var dog := w.spawn_companion(&"dog", Iso.cell_center(PLOT + Vector2i(1, 1)), World.PLAYER)
	var falcon := w.spawn_companion(&"falcon", Iso.cell_center(PLOT + Vector2i(0, 1)), World.PLAYER)
	check_eq(w.move_building(barn, PLOT, barn.front), "", "the barn moves onto them")
	_run(w, 3.0)
	for thing in [item, dog, falcon]:
		check(not barn.occupies(Iso.cell_of(thing.grid_pos)), "%s lies beside the barn" % thing.name)


# --- the well ------------------------------------------------------------------------

func test_a_well_is_moved_at_once() -> void:
	var w := make_world()
	for id in [&"well", &"churn", &"trough"]:
		var thing := w._first_building(id, World.PLAYER)
		check(thing != null, "there is a %s in the village" % id)
		var old := thing.cell
		check(not w.pathfinder.is_walkable(old), "nobody walks through the %s" % id)
		check_eq(w.move_building(thing, PLOT, thing.front), "", "it needs no road")
		check(thing.constructed and thing.cell == PLOT and thing.position == Iso.grid_to_world(Vector2(PLOT + Vector2i.ONE)), "and no builders")
		check(w.pathfinder.is_walkable(old) and not w.pathfinder.is_walkable(PLOT), "the old place is free")
		w.demolish(thing)
		check(w.pathfinder.is_walkable(PLOT), "it can be taken away")


func test_bandits_do_not_care_for_the_well() -> void:
	var w := make_world()
	for u in w.units:
		if u.owner_id == World.PLAYER:
			u.dead = true
	for b in w.buildings:
		if b.owner_id == World.PLAYER and not b.def.decor:
			b.dead = true
	var bandit := w.spawn_unit(&"bandit", Iso.cell_center(PLOT), World.ENEMY)
	check(w.raid_objective(bandit) == null, "a well is not worth a raid")
	for n in w.units + w.buildings:
		n.dead = false


func test_the_player_does_not_buy_wells() -> void:
	for id in Library.building_ids():
		var def := Library.building(id)
		if def.decor:
			check(not def.buildable and def.slots == 0 and not def.needs_road, "%s only looks nice" % id)
			check(def.sides().size() == 2 and def.is_mirrored(LEFT) != def.is_mirrored(RIGHT), "%s can look the other way" % id)


# --- roads and palisades ----------------------------------------------------------------

func test_a_line_takes_roads_away() -> void:
	var w := make_world()
	var line := w.road_line(PLOT, PLOT + Vector2i(4, 0))
	for c in line.slice(0, 3):
		w.lay_road(c)
	w.plan_road(line)
	check_eq(w.things_to_clear(PLOT, PLOT + Vector2i(4, 0)).size(), 5, "roads and plans on the line")
	check_eq(w.clear_away(PLOT, PLOT + Vector2i(4, 0)), "", "they can go")
	check(not line.any(w.map.is_road) and w.road_plan.is_empty(), "and they are gone")
	check_eq(w.clear_away(PLOT, PLOT + Vector2i(4, 0)), "ERR_NOTHING_TO_CLEAR", "nothing is left")


func test_the_road_of_a_hut_stays() -> void:
	var w := make_quiet_world()
	var hut := _hut(w)
	for c in hut.front_cells().slice(1):
		w.map.set_road(c, false)
	var last := hut.front_cells()[0]
	w.map.set_road(last, true)
	check_eq(w.clear_away(last, last), "ERR_ROAD_NEEDED", "the last piece has to stay")
	check(w.map.is_road(last), "it is still there")


func test_a_road_goes_and_the_gate_stays() -> void:
	var w := make_quiet_world()
	var line := w.road_line(PLOT, PLOT + Vector2i(4, 0))
	for c in line:
		w.lay_road(c)
	var gate: Wall = w.spawn_building(&"gate", PLOT + Vector2i(2, -1), RIGHT, World.PLAYER)
	check_eq(gate.passage(), PLOT + Vector2i(2, 0), "the road runs through the gate")
	w.clear_away(PLOT, PLOT + Vector2i(4, 0))
	check(not gate.dead and not line.any(w.map.is_road), "a line that starts on the road takes the road")
	check_eq(w.clear_away(gate.cell, gate.cell + Vector2i(0, 2)), "", "one that starts on the gate")
	check(gate.dead, "takes the gate")


func test_a_line_takes_a_palisade_away() -> void:
	var w := make_quiet_world()
	for i in 4:
		w.spawn_building(&"palisade", PLOT + Vector2i(i, 0), RIGHT, World.PLAYER)
	var milk := w.bank.get_amount(&"milk")
	check_eq(w.clear_away(PLOT, PLOT + Vector2i(3, 0)), "", "four pieces go")
	check(w.walls.values().all(func(wall): return wall.owner_id != World.PLAYER), "nothing is left")
	check(w.bank.get_amount(&"milk") > milk, "some milk comes back")
