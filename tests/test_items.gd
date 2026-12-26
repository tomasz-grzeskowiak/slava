extends "res://tests/test_case.gd"
## Artefacts: who picks up which one without being told, and what they do.

const FIELD := Vector2(12.5, 20.5)


func _person(w: World, id: StringName, at := FIELD) -> Unit:
	return w.spawn_unit(id, at, World.PLAYER)


# --- artefacts ----------------------------------------------------------------------

func test_every_artefact_is_complete() -> void:
	check(Library.item_ids().size() >= 7, "there are artefacts")
	for id in Library.item_ids():
		var def := Library.item(id)
		check(Item.picture(def) != null, "%s has a picture" % id)
		for locale in ["pl", "en"]:
			TranslationServer.set_locale(locale)
			check(TranslationServer.translate(def.name_key) != def.name_key, "%s has a name (%s)" % [id, locale])
			check(not def.effect_text().contains("{") and def.effect_text() != def.effect_key, "%s says what it does (%s): %s" % [id, locale, def.effect_text()])
		TranslationServer.set_locale("pl")
		check(not def.trades.is_empty() and def.trades.all(func(t): return Library.unit(t) != null), "%s is for somebody" % id)


func test_idle_person_takes_an_artefact_that_suits_them() -> void:
	var w := make_quiet_world()
	var archer := _person(w, &"archer")
	var bow := w.spawn_item(&"raven_bow", FIELD + Vector2(5, 0))
	check(run_world(w, 15.0, func(): return archer.item == bow), "the archer takes the bow")
	check(not bow.is_lying(), "it lies there no more")
	check(run_world(w, 15.0, func(): return is_resting(archer)), "and rests again")
	check(archer.grid_pos.distance_to(FIELD) < 1.5, "in the old place")


func test_artefact_of_another_trade_stays_on_the_ground() -> void:
	var w := make_quiet_world()
	var archer := _person(w, &"archer")
	var woodcutter := _person(w, &"woodcutter", FIELD + Vector2(0, 2))
	var axe := w.spawn_item(&"oak_cleaver", FIELD + Vector2(3, 0))
	run_world(w, 10.0)
	check(axe.is_lying(), "an axeman's axe is not for an archer or a woodcutter")
	check(archer.item == null and woodcutter.item == null, "nobody has it")
	check(not w.order_fetch([archer], axe), "not even on the player's word")


func test_specialist_uses_the_artefact_of_the_trade() -> void:
	var w := make_quiet_world()
	for id in [&"archer", &"marksman", &"hunter"]:
		check(Library.item(&"raven_bow").fits(Library.unit(id)), "%s shoots with a bow" % id)
	for id in [&"woodcutter", &"carpenter", &"axeman", &"bandit"]:
		check(not Library.item(&"raven_bow").fits(Library.unit(id)), "%s does not" % id)
	var archer := _person(w, &"archer")
	w.take_item(archer, w.spawn_item(&"raven_bow", FIELD))
	w.bank.add(&"honey", 100)
	check_eq(w.promote(archer, &"marksman"), "", "the archer is promoted")
	check(archer.item != null, "and keeps the bow")


func test_only_a_stronger_artefact_replaces_the_old_one() -> void:
	var w := make_quiet_world()
	var archer := _person(w, &"archer")
	var weak := w.spawn_item(&"raven_bow", FIELD)
	w.take_item(archer, weak)
	var strong := w.spawn_item(&"doe_bow", FIELD + Vector2(3, 0))
	check(run_world(w, 12.0, func(): return archer.item == strong), "the stronger bow is taken")
	check(weak.is_lying() and weak.grid_pos.distance_to(FIELD + Vector2(3, 0)) < 2.0, "the old one stays in its place")
	run_world(w, 12.0)
	check_eq(archer.item, strong, "and nobody changes back")
	var second := _person(w, &"archer", FIELD + Vector2(0, 2))
	check(run_world(w, 15.0, func(): return second.item == weak), "somebody without one takes the weaker")


func test_one_artefact_draws_one_person() -> void:
	var w := make_quiet_world()
	var people: Array[Unit] = []
	for i in 4:
		people.append(_person(w, &"archer", FIELD + Vector2(0, i)))
	var bow := w.spawn_item(&"doe_bow", FIELD + Vector2(5, 0))
	var most := [0]
	run_world(w, 15.0, func():
		most[0] = maxi(most[0], people.filter(func(u): return u.order == Unit.Order.FETCH).size())
		return bow.holder != null)
	check(bow.holder == people[0], "the nearest one has it")
	check_eq(most[0], 1, "the others did not run after it")


## The player sends one person while another one is already on the way: the order wins.
func test_the_player_decides_who_gets_a_thing() -> void:
	for kind in ["artefact", "animal"]:
		var w := make_quiet_world()
		var near := _person(w, &"archer", FIELD + Vector2(5.0, 0.0))
		var chosen := _person(w, &"archer", FIELD + Vector2(-7.0, 0.0))
		var thing: Node2D = w.spawn_item(&"raven_bow", FIELD) if kind == "artefact" else w.spawn_companion(&"falcon", FIELD, World.PLAYER)
		check(run_world(w, 3.0, func(): return near.target == thing), "the near one starts by themselves")
		w.order_fetch([chosen], thing)
		check(not near.is_on_errand(), "and stops when somebody else is sent")
		check(run_world(w, 15.0, func(): return chosen.order == Unit.Order.NONE), "the chosen one goes")
		check(thing == chosen.item or thing == chosen.companion, "and gets it: %s" % thing.name)


func test_animals_go_to_archers_unless_the_player_says_otherwise() -> void:
	var w := make_quiet_world()
	var woodcutter := _person(w, &"woodcutter", FIELD + Vector2(1.0, 0.0))
	var falcon := w.spawn_companion(&"falcon", FIELD, World.PLAYER)
	run_world(w, 5.0)
	check(falcon.is_waiting(), "a woodcutter does not take it unasked")
	var archer := _person(w, &"archer", FIELD + Vector2(4.0, 0.0))
	check(run_world(w, 10.0, func(): return archer.companion == falcon), "an archer does")
	w.take_away(archer, falcon)
	check(run_world(w, 5.0, falcon.is_waiting), "it sits on the ground again")
	w.order_fetch([woodcutter], falcon)
	check(run_world(w, 10.0, func(): return woodcutter.companion == falcon), "on an order a woodcutter has it too")


func test_people_take_an_artefact_on_their_way_but_do_not_leave_an_order() -> void:
	var w := make_quiet_world()
	var archer := _person(w, &"archer")
	var near := w.spawn_item(&"raven_bow", FIELD + Vector2(4, 0))
	var aside := w.spawn_item(&"doe_bow", FIELD + Vector2(5, 5))
	archer.command_move(FIELD + Vector2(9, 0))
	# After the walk the archer may go for the other bow at once.
	check(run_world(w, 12.0, func(): return archer.grid_pos.distance_to(FIELD + Vector2(9, 0)) < 0.1), "the order is done")
	check_eq(near.holder, archer, "the one on the path is taken")
	check(aside.is_lying(), "the one aside waits until the walk is over")


func test_nobody_goes_for_an_artefact_near_an_enemy() -> void:
	var w := make_quiet_world()
	var archer := _person(w, &"archer")
	var bow := w.spawn_item(&"doe_bow", FIELD + Vector2(7, 0))
	var bandit := w.spawn_unit(&"bandit", FIELD + Vector2(13, 0), World.ENEMY)
	bandit.def = bandit.def.duplicate()
	bandit.def.speed = 0.0
	run_world(w, 5.0)
	check(bow.is_lying() and archer.order != Unit.Order.FETCH, "not while a bandit stands there")
	w.kill_unit(bandit, null)
	check(run_world(w, 12.0, func(): return bow.holder == archer), "afterwards somebody goes")


func test_what_the_player_puts_down_stays_down() -> void:
	var w := make_quiet_world()
	var archer := _person(w, &"archer")
	var bow := w.spawn_item(&"raven_bow", FIELD)
	w.take_item(archer, bow)
	w.take_away(archer, bow)
	run_world(w, 10.0)
	check(bow.is_lying(), "the same person does not pick it up again")
	check(w.order_fetch([archer], bow), "but goes when told")
	check(run_world(w, 10.0, func(): return bow.holder == archer), "and has it again")


func test_fallen_person_leaves_the_artefact() -> void:
	var w := make_quiet_world()
	var archer := _person(w, &"archer")
	var bow := w.spawn_item(&"doe_bow", FIELD)
	w.take_item(archer, bow)
	w.kill_unit(archer, null)
	check(bow.is_lying() and bow.grid_pos.distance_to(FIELD) < 1.5, "it lies where they fell")


func test_building_on_an_artefact_moves_it_aside() -> void:
	var w := make_quiet_world()
	w.bank.add(&"milk", 500)
	var origin := Vector2i(11, 22)
	var axe := w.spawn_item(&"forest_axe", Vector2(12.0, 23.0))
	var barn := w.place_building(&"barn", origin, BuildingDef.Front.LEFT)
	check(barn != null and not barn.occupies(Iso.cell_of(axe.grid_pos)), "it can still be reached")


func test_artefacts_lie_where_people_can_walk() -> void:
	for id in ["res://data/maps/meadow_01.json"] + Array(MapMenu.maps()):
		var w := World.new()
		w.auto_tick = false
		add_node(w)
		w.load_map(id, 1)
		check(w.items.size() >= 3, "%s has artefacts" % id)
		var home := w._first_building(&"woodcutters_hut", World.PLAYER).door_cell()
		for item in w.items:
			check(w.pathfinder.connected(home, Iso.cell_of(item.grid_pos)), "%s: %s can be reached" % [id, item.def.id])


# --- what artefacts do ----------------------------------------------------------------

func test_raven_bow_slows_every_third_arrow() -> void:
	var w := make_quiet_world()
	var archer := _person(w, &"archer")
	w.take_item(archer, w.spawn_item(&"raven_bow", FIELD))
	var slow := 0
	for i in 9:
		var arrow := Arrow.new()
		archer.item.loose(arrow)
		slow += int(arrow.slow_share > 0.0)
		arrow.free()
	check_eq(slow, 3, "three of nine")
	var way := []
	for slow_down in [false, true]:
		var bandit := w.spawn_unit(&"bandit", FIELD + Vector2(-2, 4), World.ENEMY)
		bandit.command_move(FIELD + Vector2(8, 4))
		if slow_down:
			bandit.slow_down(0.4, 3.0)
		run_world(w, 2.0)
		way.append(bandit.grid_pos.distance_to(FIELD + Vector2(-2, 4)))
		w.kill_unit(bandit, null)
	check_near(way[1] / way[0], 0.6, 0.07, "an enemy that was hit walks slower")


func test_doe_bow_likes_a_steady_hand() -> void:
	var w := make_quiet_world()
	var archer := _person(w, &"archer")
	var usual := archer.reach()
	w.take_item(archer, w.spawn_item(&"doe_bow", FIELD))
	check_near(archer.reach(), usual, 0.001, "not at once")
	run_world(w, 2.5)
	check_near(archer.reach(), usual * 1.2, 0.001, "farther after two seconds")
	check_eq(_shot(archer), 8, "and harder")
	archer.command_move(FIELD + Vector2(4, 0))
	run_world(w, 0.5)
	check_near(archer.reach(), usual, 0.001, "not on the move")
	check_eq(_shot(archer), 6, "in no way")


## The damage of an arrow of six from this person's bow.
func _shot(archer: Unit) -> int:
	var arrow := Arrow.new()
	arrow.damage = 6
	archer.item.loose(arrow)
	var damage := arrow.damage
	arrow.free()
	return damage


func test_oak_cleaver_hits_those_who_stand_around() -> void:
	var w := make_quiet_world()
	var axeman := _person(w, &"axeman")
	w.take_item(axeman, w.spawn_item(&"oak_cleaver", FIELD))
	var foes: Array[Unit] = []
	for offset in [Vector2(0.9, 0), Vector2(0, 0.9), Vector2(-0.9, 0)]:
		foes.append(w.spawn_unit(&"bandit", FIELD + offset, World.ENEMY))
	axeman.target = foes[0]
	for i in 3:
		axeman.item.strike(10)
	check_eq(foes.map(func(f): return f.def.max_hp - f.hp), [0, 5, 5], "the third blow, half as hard, the two others")


func test_perun_axe_calls_lightning_andis_resting() -> void:
	var w := make_quiet_world()
	var axeman := _person(w, &"axeman")
	w.take_item(axeman, w.spawn_item(&"perun_axe", FIELD))
	var foe := w.spawn_unit(&"bandit", FIELD + Vector2(3, 0), World.ENEMY)
	axeman.item.strike(10)
	var once := foe.def.max_hp - foe.hp
	check_eq(once, roundi(10 * axeman.item.def.storm_share), "it strikes at a distance")
	axeman.item.strike(10)
	check_eq(foe.def.max_hp - foe.hp, once, "and then has to rest")


func test_svarog_hammer_protects_a_building() -> void:
	var w := make_quiet_world()
	var barn := w._first_building(&"barn", World.PLAYER)
	var carpenter := _person(w, &"carpenter", barn.center_grid() + Vector2(4, 0))
	w.take_item(carpenter, w.spawn_item(&"svarog_hammer", carpenter.grid_pos))
	barn.take_damage(100, null)
	check_eq(barn.def.max_hp - barn.hp, 70, "a hundred becomes seventy")
	check(barn.protected > 0.0, "for a while")


# --- is the stronger artefact really better? ------------------------------------------

## What is left of a group after a fight with bandits who run at them, 0..1, averaged.
func _fight(id: StringName, item: StringName, friends: int, foes: int) -> float:
	var left := 0.0
	for game in 3:
		var w := make_quiet_world()
		for u in w.units.duplicate():
			w.kill_unit(u, null)
		var ours: Array[Unit] = []
		for i in friends:
			ours.append(_person(w, id, FIELD + Vector2(i % 2, i * 0.9 + game * 0.2)))
			if item != &"":
				w.take_item(ours[i], w.spawn_item(item, ours[i].grid_pos))
		var bandits: Array[Unit] = []
		for i in foes:
			bandits.append(w.spawn_unit(&"bandit", FIELD + Vector2(11 + i % 3, i * 0.8 - game * 0.3), World.ENEMY))
			bandits[i].ai_mode = "raid"
			bandits[i].command_move(FIELD)
		run_world(w, 40.0, func(): return ours.all(func(u): return u.dead) or bandits.all(func(u): return u.dead))
		for u in ours:
			left += maxf(0.0, u.hp) / u.def.max_hp / friends / 3.0
	return left


func test_stronger_artefacts_win_fights() -> void:
	for row in [[&"archer", 3, 3, [&"", &"raven_bow", &"doe_bow"]], [&"axeman", 3, 7, [&"", &"oak_cleaver", &"perun_axe"]]]:
		var left: Array = row[3].map(func(item): return _fight(row[0], item, row[1], row[2]))
		check(left[1] > left[0] - 0.03, "%s: the first one is no worse than nothing %s" % [row[0], left])
		check(left[2] > left[1] + 0.1 and left[2] > left[0] + 0.1, "%s: the stronger one is clearly better %s" % [row[0], left])
