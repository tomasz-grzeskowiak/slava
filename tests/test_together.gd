extends "res://tests/test_case.gd"
## What a group does together (building, promotions) and how people get well after a fight.

const STEP := 1.0 / 30.0


func _run(w: World, seconds: float, until := Callable()) -> float:
	var t := 0.0
	while t < seconds and not (until.is_valid() and until.call()):
		w.tick(STEP)
		t += STEP
	return t


func _time_to_build(people: int) -> float:
	var w := make_world()
	w.enemy_ai.time_to_raid = INF
	w.bank.add(&"milk", 200)
	var site := place_by_road(w, &"hunters_hut", Vector2i(20, 17))
	var group := []
	for i in people:
		group.append(w.spawn_unit(&"woodcutter", Vector2(23.5 + 0.7 * i, 18.5), World.PLAYER))
	w.order_build(group, site)
	var time := _run(w, 60.0, func(): return site.constructed)
	check(site.constructed, "%d people finish the hut" % people)
	return time


func test_woodcutters_build_together() -> void:
	var one := _time_to_build(1)
	var four := _time_to_build(4)
	check(four < one * 0.4, "four are much quicker than one: %.1f s and %.1f s" % [four, one])


func test_builders_do_not_stand_on_one_spot() -> void:
	var w := make_world()
	w.enemy_ai.time_to_raid = INF
	w.bank.add(&"milk", 200)
	var site := place_by_road(w, &"hunters_hut", Vector2i(20, 17))
	var group := []
	for i in 6:
		group.append(w.spawn_unit(&"woodcutter", Vector2(24.5, 18.5 + 0.3 * i), World.PLAYER))
	w.order_build(group, site)
	_run(w, 4.0, func(): return site.workers() == 6)
	check_eq(site.workers(), 6, "six people work at the same time")
	var spots := {}
	for u in group:
		spots[u.work_spot] = true
	check_eq(spots.size(), 6, "each on their own place")


func test_builders_go_on_to_the_next_site() -> void:
	var w := make_world()
	w.enemy_ai.time_to_raid = INF
	w.bank.add(&"milk", 500)
	var first := place_by_road(w, &"hunters_hut", Vector2i(20, 17))
	var second := place_by_road(w, &"barn", Vector2i(24, 20))
	var u := w.spawn_unit(&"carpenter", Vector2(23.5, 17.5), World.PLAYER)
	u.command_build(first)
	_run(w, 60.0, func(): return second.constructed)
	check(first.constructed and second.constructed, "one order is enough for both")


func test_people_get_well_when_nobody_fights() -> void:
	var w := make_world()
	w.enemy_ai.time_to_raid = INF
	var u := w.spawn_unit(&"woodcutter", Vector2(24.5, 18.5), World.PLAYER)
	u.take_damage(20, null)
	var hurt := u.hp
	_run(w, w.economy.heal_after - 1.0)
	check_eq(u.hp, hurt, "not right after the blow")
	_run(w, 21.0)
	check_near(u.hp - hurt, 20.0 * w.economy.heal_share * u.def.max_hp, 1.5, "then a little every second")
	_run(w, 200.0)
	check_eq(u.hp, u.def.max_hp, "up to full health and no more")


func test_nobody_gets_well_in_a_fight() -> void:
	var w := make_world()
	w.enemy_ai.time_to_raid = INF
	var u := w.spawn_unit(&"woodcutter", Vector2(24.5, 18.5), World.PLAYER)
	var foe := w.spawn_unit(&"bandit", Vector2(25.2, 18.5), World.ENEMY)
	u.hp = 500
	foe.hp = 500
	var before := u.hp
	for i in 20:
		_run(w, 1.0)
		check(u.hp <= before, "no healing between blows")
		before = u.hp
	check(not u.is_recovering(), "still in the fight")


func test_group_promotion_spends_the_honey_there_is() -> void:
	var w := make_world()
	var price := int(Library.unit(&"axeman").upgrade_cost["honey"])
	var group := []
	for i in 4:
		group.append(w.spawn_unit(&"woodcutter", Vector2(23.5 + i, 18.5), World.PLAYER))
	group[2].kills = 3
	group.append(w.spawn_unit(&"archer", Vector2(23.5, 19.5), World.PLAYER))
	check_eq(w.can_become(group, &"axeman").size(), 4, "archers cannot become axemen")
	check_eq(w.promote_group(group, &"axeman"), 0, "nothing without honey")
	w.bank.add(&"honey", price * 2 + 1)
	check_eq(w.promote_group(group, &"axeman"), 2, "two promotions for the honey there is")
	check_eq(w.bank.get_amount(&"honey"), 1, "the rest stays")
	check_eq(group[2].def.id, &"axeman", "the best fighter goes first")
	w.bank.add(&"honey", 1000)
	check_eq(w.promote_group(group, &"axeman"), 2, "later the other two")
	check_eq(group[4].def.id, &"archer", "the archer waits for a trade of their own")


## Two walkers exactly opposite each other used to push for minutes, cows most of all.
func test_people_and_cows_pass_each_other() -> void:
	for id in [&"cow", &"woodcutter"]:
		var w := make_world()
		var a := w.spawn_unit(id, Vector2(18.5, 20.5), World.PLAYER)
		var b := w.spawn_unit(id, Vector2(24.5, 20.5), World.PLAYER)
		if a is Cow:
			a.brain.state = CowBrain.State.FLEEING  # it only walks
			b.brain.state = CowBrain.State.FLEEING
			a.walk_to(Vector2(24.5, 20.5))
			b.walk_to(Vector2(18.5, 20.5))
		else:
			a.command_move(Vector2(24.5, 20.5))
			b.command_move(Vector2(18.5, 20.5))
		var needed := 6.0 / a.def.speed + 1.5
		_run(w, needed)
		check(a.grid_pos.x > 23.5 and b.grid_pos.x < 19.5, "two of %s pass each other: %s, %s" % [id, a.grid_pos, b.grid_pos])


func test_two_with_one_goal_both_arrive() -> void:
	var w := make_world()
	var a := w.spawn_unit(&"cow", Vector2(18.5, 20.5), World.PLAYER)
	var b := w.spawn_unit(&"cow", Vector2(22.5, 20.5), World.PLAYER)
	for cow: Cow in [a, b]:
		cow.brain.state = CowBrain.State.FLEEING
		cow.walk_to(Vector2(20.5, 20.5))
	_run(w, 2.0 / a.def.speed + 1.0)
	check(not a.is_walking() and not b.is_walking(), "nobody keeps walking on the spot")
