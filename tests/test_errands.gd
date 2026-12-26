extends "res://tests/test_case.gd"
## Things people do by themselves: mend a damaged building nearby, and walk from the door to
## the rally flag.

const FIELD := Vector2(12.5, 20.5)


func _person(w: World, id: StringName, at := FIELD) -> Unit:
	return w.spawn_unit(id, at, World.PLAYER)


# --- repairs --------------------------------------------------------------------------

func _damaged(w: World, share: float) -> Building:
	var barn := w._first_building(&"barn", World.PLAYER)
	barn.hp = int(barn.def.max_hp * (1.0 - share))
	return barn


func test_woodcutters_repair_a_damaged_building_nearby() -> void:
	for id in [&"woodcutter", &"carpenter", &"axeman"]:
		var w := make_quiet_world()
		var barn := _damaged(w, 0.1)
		var start := barn.center_grid() + Vector2(1.0, 7.0)
		var person := _person(w, id, start)
		check(run_world(w, 60.0, func(): return barn.hp == barn.def.max_hp), "%s repairs it" % id)
		check(run_world(w, 15.0, func(): return is_resting(person)), "%s is free again" % id)
		check(person.grid_pos.distance_to(start) < 1.5, "%s is back in the old place" % id)


func test_archers_do_not_repair_and_far_buildings_wait() -> void:
	var w := make_quiet_world()
	var barn := _damaged(w, 0.5)
	var archer := _person(w, &"archer", barn.center_grid() + Vector2(1.0, 4.0))
	var far := _person(w, &"woodcutter", barn.center_grid() + Vector2(0.0, 16.0))
	run_world(w, 5.0)
	check_eq(archer.order, Unit.Order.NONE, "an archer is no builder")
	check_eq(far.order, Unit.Order.NONE, "too far away")


func test_repair_waits_until_the_enemy_is_gone() -> void:
	var w := make_quiet_world()
	var barn := _damaged(w, 0.5)
	var person := _person(w, &"woodcutter", barn.center_grid() + Vector2(0.0, 7.0))
	var bandit := w.spawn_unit(&"bandit", barn.center_grid() + Vector2(-5, 0), World.ENEMY)
	bandit.def = bandit.def.duplicate()
	bandit.def.speed = 0.0
	run_world(w, 1.0)
	check(person.order != Unit.Order.BUILD, "nobody repairs next to a bandit")


func test_an_order_of_the_player_comes_first() -> void:
	var w := make_quiet_world()
	var barn := _damaged(w, 0.5)
	var person := _person(w, &"woodcutter", barn.center_grid() + Vector2(0.0, 6.0))
	var goal := person.grid_pos + Vector2(2, 8)
	check(run_world(w, 5.0, func(): return person.order == Unit.Order.BUILD), "the person repairs")
	person.command_move(goal)
	check_eq(person.order, Unit.Order.MOVE, "and leaves the work when told")
	run_world(w, 15.0, func(): return person.order == Unit.Order.NONE)
	check(person.grid_pos.distance_to(goal) < 0.7, "for the place the player chose")


func test_the_worse_the_damage_the_more_people() -> void:
	for pair in [[0.1, 1], [0.45, 2], [0.95, 4]]:
		var w := make_quiet_world()
		var barn := _damaged(w, pair[0])
		for i in 6:
			_person(w, &"woodcutter", barn.center_grid() + Vector2(i - 3.0, 7.0))
		var most := 0
		for i in 60:
			w.tick(1.0 / 30.0)
			most = maxi(most, w.units.filter(func(u): return u.order == Unit.Order.BUILD).size())
		check_eq(most, pair[1], "%d%% damage" % roundi(pair[0] * 100.0))


func test_carpenter_and_hammer_repair_faster() -> void:
	var speed := []
	for kind in [&"woodcutter", &"carpenter", &"master"]:
		var w := make_quiet_world()
		var barn := _damaged(w, 0.8)
		var person := _person(w, &"carpenter" if kind == &"master" else kind, barn.door_point())
		if kind == &"master":
			w.take_item(person, w.spawn_item(&"master_hammer", person.grid_pos))
		person.command_build(barn)
		run_world(w, 3.0)
		var before := barn.hp
		run_world(w, 5.0)
		speed.append(float(barn.hp - before))
	check_near(speed[1] / speed[0], Library.unit(&"carpenter").build_rate / Library.unit(&"woodcutter").build_rate, 0.06, "a carpenter: %s" % [speed])
	check_near(speed[2] / speed[1], 1.3, 0.05, "with the master's hammer")


# --- rally flags ----------------------------------------------------------------------

func test_recruit_walks_to_the_flag() -> void:
	var w := make_quiet_world()
	w.bank.add(&"milk", 500)
	var hut := w._first_building(&"woodcutters_hut", World.PLAYER)
	check(w.set_rally(hut, FIELD), "the flag stands")
	for i in 3:
		check_eq(w.recruit(hut, &"woodcutter"), "", "one more")
	var people := func(): return w.units.filter(func(u): return u.def.id == &"woodcutter" and not u.dead)
	check(run_world(w, 120.0, func(): return people.call().size() == 3 and people.call().all(func(u): return u.order == Unit.Order.NONE and not u.is_walking())), "three came")
	check(people.call().all(func(u): return u.grid_pos.distance_to(FIELD) < 2.5), "to the flag")
	var spots: Array = people.call().map(func(u): return Iso.cell_of(u.grid_pos))
	check(spots[0] != spots[1] and spots[1] != spots[2] and spots[0] != spots[2], "each on another spot")


func test_flag_stands_only_where_people_can_go() -> void:
	var w := make_quiet_world()
	var hut := w._first_building(&"woodcutters_hut", World.PLAYER)
	check(not w.set_rally(hut, Vector2(0.5, 0.5)), "not in the forest")
	check(w.set_rally(hut, FIELD), "on the grass")
	check(not w.set_rally(hut, hut.center_grid()), "a click on the building takes it down")
	check_eq(hut.rally, Building.NOWHERE, "it is gone")


func test_new_cow_grazes_at_the_flag() -> void:
	var w := make_quiet_world()
	w.bank.add(&"milk", 500)
	var barn := w._first_building(&"barn", World.PLAYER)
	w.set_rally(barn, Vector2(19.5, 18.5))
	var cows := w.units.filter(func(u): return u is Cow)
	check_eq(w.recruit(barn, &"cow"), "", "a cow is bought")
	check(run_world(w, 60.0, func(): return w.units.filter(func(u): return u is Cow).size() > cows.size()), "it comes")
	var cow: Cow = w.units.filter(func(u): return u is Cow and not u in cows)[0]
	check(run_world(w, 30.0, func(): return cow.grid_pos.distance_to(Vector2(19.5, 18.5)) < 3.0), "and goes to its pasture")
