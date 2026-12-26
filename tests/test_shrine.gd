extends "res://tests/test_case.gd"
## The shrine and its priests: lightning that is great against buildings and the two ways up.

const STEP := 1.0 / 30.0
const FIELD := Vector2(21.5, 18.5)


func _run(w: World, seconds: float, until := Callable()) -> bool:
	for i in int(seconds / STEP):
		w.tick(STEP)
		if until.is_valid() and until.call():
			return true
	return false


func _quiet_world() -> World:
	var w := make_world()
	w.enemy_ai.time_to_raid = 1e9
	w.enemy_ai._reinforce_timer = 1e9
	w.spawn_unit(&"archer", Vector2(8.5, 30.5), World.PLAYER)  # far away, or the mission would be lost
	for u in w.units.duplicate():
		if u.owner_id == World.PLAYER and u != w.units[-1]:
			w.kill_unit(u, null)
	w.tick(STEP)
	return w


func _bandit(w: World, at: Vector2, health := 1000) -> Unit:
	var b := w.spawn_unit(&"bandit", at, World.ENEMY)
	b._think = 1e9
	b.guard_post = at
	b.held = 1e9  # does not run at whoever hits it
	b.hp = health
	return b


func test_shrine_recruits_both_trades() -> void:
	var shrine := Library.building(&"shrine")
	check(shrine.buildable and shrine.needs_road, "it can be built, by a road")
	check_eq(shrine.recruits, [&"priest", &"minstrel"] as Array[StringName], "priest and gusli player")
	check_eq(shrine.slots, 4, "four places")
	check_eq(Library.unit(&"priest").specializations, [&"volkhv", &"cloud_chaser"] as Array[StringName], "ways up of a priest")
	check_eq(Library.unit(&"minstrel").specializations, [&"storyteller", &"skomorokh"] as Array[StringName], "ways up of a gusli player")
	for side in BuildingDef.Front.values():
		check(Library.texture(shrine.picture(side)) != null, "a picture of side %d" % side)
	var w := _quiet_world()
	w.bank.add(&"milk", 500)
	var b := w.spawn_building(&"shrine", Vector2i(10, 13), BuildingDef.Front.RIGHT, World.PLAYER)
	check(w.recruit(b, &"priest") == "" and w.recruit(b, &"minstrel") == "", "both can be ordered")
	check(_run(w, 25.0, func(): return w.count_units(&"priest") == 1 and w.count_units(&"minstrel") == 1), "both come out")


## Every enemy near the target is hit once, the priest's own side never.
func test_lightning_strikes_an_area_but_not_our_people() -> void:
	var w := _quiet_world()
	var priest := w.spawn_unit(&"priest", FIELD, World.PLAYER)
	var foes := [_bandit(w, FIELD + Vector2(4.0, 0.0)), _bandit(w, FIELD + Vector2(4.0, 1.2)), _bandit(w, FIELD + Vector2(4.8, -0.6))]
	var far := _bandit(w, FIELD + Vector2(4.0, 4.0))
	var friend := w.spawn_unit(&"warrior", FIELD + Vector2(3.4, 0.0), World.PLAYER)
	friend._think = 1e9
	priest.attack(foes[0])
	check(_run(w, 4.0, func(): return foes[0].hp < 1000), "lightning strikes")
	check_eq(foes.map(func(f): return 1000 - f.hp), [priest.def.damage, priest.def.damage, priest.def.damage], "all three get the same")
	check_eq(far.hp, 1000, "one who stands far away gets nothing")
	check_eq(friend.hp, friend.def.max_hp, "a friend among them is safe")
	check(priest.grid_pos.distance_to(FIELD) < 0.1, "from where the priest stands")
	_run(w, 3.0)
	check_eq(1000 - foes[0].hp, priest.def.damage, "and the next one takes its time")


func test_priests_are_great_against_buildings() -> void:
	var seconds := {}
	for id in [&"warrior", &"priest", &"volkhv", &"cloud_chaser"]:
		var w := _quiet_world()
		var person := w.spawn_unit(id, FIELD, World.PLAYER)
		var hut := w.spawn_building(&"hunters_hut", Vector2i(24, 18), BuildingDef.Front.LEFT, World.ENEMY)
		person.attack(hut)
		check(_run(w, 90.0, func(): return hut.dead), "%s brings a hut down" % id)
		seconds[id] = w.time
	check(seconds[&"priest"] < seconds[&"warrior"] * 0.8, "a priest is faster than a warrior: %.0f s and %.0f s" % [seconds[&"priest"], seconds[&"warrior"]])
	check(seconds[&"volkhv"] < seconds[&"priest"] and seconds[&"cloud_chaser"] < seconds[&"priest"], "and both ways up are faster still (%.0f s, %.0f s)" % [seconds[&"volkhv"], seconds[&"cloud_chaser"]])


func test_volkhv_strikes_one_target_hard() -> void:
	var w := _quiet_world()
	var volkhv := w.spawn_unit(&"volkhv", FIELD, World.PLAYER)
	var foes := [_bandit(w, FIELD + Vector2(4.0, 0.0)), _bandit(w, FIELD + Vector2(4.0, 1.0))]
	volkhv.attack(foes[0])
	check(_run(w, 4.0, func(): return foes[0].hp < 1000), "lightning strikes")
	check_eq(foes.map(func(f): return 1000 - f.hp), [volkhv.def.bolt_centre, Library.unit(&"priest").damage], "the target much harder, the other one like a priest")
	check(volkhv.def.bolt_centre >= Library.unit(&"bandit").max_hp, "a bandit falls at once")


func test_cloud_chaser_brings_a_storm() -> void:
	var w := _quiet_world()
	var chaser := w.spawn_unit(&"cloud_chaser", FIELD, World.PLAYER)
	var foes := [_bandit(w, FIELD + Vector2(4.0, 0.0)), _bandit(w, FIELD + Vector2(4.0, 2.0))]
	chaser.attack(foes[0])
	check(_run(w, 4.0, func(): return foes[0].hp < 1000), "the first strike")
	check_eq(1000 - foes[1].hp, chaser.def.damage, "reaches farther than a priest's")
	chaser.command_move(FIELD + Vector2(-5.0, 0.0))
	_run(w, 3.0)
	var all := chaser.def.damage + chaser.def.bolt_more * chaser.def.bolt_more_damage
	check_eq(foes.map(func(f): return 1000 - f.hp), [all, all], "the storm strikes again, also when its master has left")
	w.strike(chaser, foes[0])
	w.kill_unit(chaser, null)
	_run(w, 3.0)
	check_eq(1000 - foes[0].hp, 2 * all, "and even when they have fallen")


func test_promoted_priests_are_no_weaker() -> void:
	var before := Library.unit(&"priest")
	for id in [&"volkhv", &"cloud_chaser"]:
		var after := Library.unit(id)
		check(after.damage >= before.damage and after.bolt_radius >= before.bolt_radius and after.bolt_house >= before.bolt_house and after.attack_range >= before.attack_range, "%s strikes no worse" % id)
