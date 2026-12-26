extends "res://tests/test_case.gd"
## Fighting, building, raids and the end of the mission, run headless on the first map.

const STEP := 1.0 / 30.0
## Open meadow between the village and the river, clear of buildings.
const FIELD := Vector2(21.5, 18.5)


func _run(w: World, seconds: float, until := Callable()) -> void:
	for i in int(seconds / STEP):
		w.tick(STEP)
		if until.is_valid() and until.call():
			return


func _player(w: World, id: StringName) -> Array:
	return w.units.filter(func(u): return u.owner_id == World.PLAYER and u.def.id == id and not u.dead)


func test_archer_shoots_from_range() -> void:
	var w := make_world()
	var archer := w.spawn_unit(&"archer", FIELD, World.PLAYER)
	var bandit := w.spawn_unit(&"bandit", FIELD + Vector2(4.0, 0.0), World.ENEMY)
	bandit.guard_post = bandit.grid_pos
	var start := archer.grid_pos
	_run(w, 1.5, func(): return not w.arrows.is_empty())
	check(not w.arrows.is_empty(), "the archer looses an arrow at a bandit in sight")
	check(archer.grid_pos.distance_to(start) < 0.05, "and shoots without walking closer")
	_run(w, 1.0)
	check(bandit.hp < bandit.def.max_hp, "the arrow hurts the bandit (%d hp)" % bandit.hp)


func test_woodcutters_beat_a_bandit() -> void:
	var w := make_world()
	var a := w.spawn_unit(&"woodcutter", FIELD, World.PLAYER)
	var b := w.spawn_unit(&"woodcutter", FIELD + Vector2(0.0, 0.6), World.PLAYER)
	var bandit := w.spawn_unit(&"bandit", FIELD + Vector2(2.0, 0.3), World.ENEMY)
	bandit.ai_mode = "raid"
	_run(w, 30.0, func(): return bandit.dead)
	check(bandit.dead, "two woodcutters kill one bandit")
	check_eq(w.enemies_killed, 1, "the kill is counted")
	var kills := 0
	for u in w.units:
		if u.owner_id == World.PLAYER:
			kills += u.kills
	check_eq(kills, 1, "one defender has the kill")
	check(a.hp < a.def.max_hp or b.hp < b.def.max_hp or kills > 0, "the fight really happened")
	check(not bandit in w.units, "the dead bandit leaves the unit list")


func test_people_who_storm_the_camp_defend_themselves() -> void:
	var w := make_quiet_world()
	open_camp(w)
	var camp := w.enemy_ai.camp()
	for u in w.units.filter(func(n): return n.owner_id == World.ENEMY and not n.def.is_animal):
		w.kill_unit(u, null)
	var people: Array = []
	for i in 6:
		people.append(w.spawn_unit(&"archer", camp.door_point() + Vector2(i * 0.6 - 1.5, 5.0), World.PLAYER))
	var bandit := w.spawn_unit(&"bandit", camp.door_point(), World.ENEMY)
	w.order_attack(people, camp)
	check(people.all(func(u): return u.target == camp), "everybody goes for the camp")
	_run(w, 40.0, func(): return bandit.dead)
	check(bandit.dead, "but they kill the guard who attacks them")
	_run(w, 3.0)
	var alive := people.filter(func(u): return not u.dead)
	check(alive.size() >= 5 and alive.all(func(u): return u.target == camp), "and then go on with the camp")
	w.order_move(alive, FIELD)
	_run(w, 1.0)
	check(alive.all(func(u): return u.order == Unit.Order.MOVE and u._storm == null), "a new order ends it")


func test_death_frees_the_place() -> void:
	var w := make_world()
	var hut := w._first_building(&"woodcutters_hut", World.PLAYER)
	var woodcutter: Unit = _player(w, &"woodcutter")[0]
	var name := woodcutter.display_name
	check_eq(hut.slots.used(), 2, "two woodcutters live in the hut")
	woodcutter.take_damage(1000, null)
	w.tick(STEP)
	check(woodcutter.dead, "the woodcutter falls")
	check_eq(hut.slots.used(), 1, "the place is free again")
	check(name in w.fallen, "the fallen are remembered by name")
	w.bank.add(&"milk", 100)
	check_eq(w.recruit(hut, &"woodcutter"), "", "a new woodcutter can take the place")


func test_placement_rules() -> void:
	var w := make_world()
	var def := Library.building(&"hunters_hut")
	var barn := w._first_building(&"barn", World.PLAYER)
	check(w.can_place(def, barn.cell, def.front) != "", "cannot build on another building")
	check(w.can_place(def, Vector2i(0, 0), def.front) != "", "cannot build in the border forest")
	check(w.can_place(def, Vector2i(w.map.width - 1, 5), def.front) != "", "cannot build over the map edge")
	w.lay_road(Vector2i(22, 18))
	check_eq(w.can_place(def, Vector2i(20, 17), def.front), "", "can build on open meadow by a road")
	w.bank.spend({"milk": w.bank.get_amount(&"milk")})
	check_eq(w.place_building(&"hunters_hut", Vector2i(20, 17), def.front), null, "no milk, no construction site")
	check_eq(w.buildings.filter(func(b): return not b.def.decor and b.owner_id == World.PLAYER).size(), 2, "nothing was placed")


func test_woodcutters_build_a_hut() -> void:
	var w := make_world()
	var milk := w.bank.get_amount(&"milk")
	var site := place_by_road(w, &"hunters_hut", Vector2i(20, 17))
	check(site != null, "the construction site is laid")
	check_eq(w.bank.get_amount(&"milk"), milk - int(Library.building(&"hunters_hut").cost["milk"]), "the site is paid in milk")
	check(not site.constructed, "it starts unfinished")
	check_eq(site.can_recruit(&"archer"), "ERR_NOT_BUILT", "no recruiting before it is finished")
	for c in site.footprint_cells():
		check(not w.pathfinder.is_walkable(c), "the site blocks its plot")
	var finished := [false]
	w.building_completed.connect(func(b): finished[0] = b == site)
	w.order_build(_player(w, &"woodcutter"), site)
	_run(w, 40.0, func(): return site.constructed)
	check(site.constructed, "two woodcutters finish the hut (%.0f%%)" % (site.build_progress * 100.0))
	check(finished[0], "the world reports the finished building")
	check_eq(site.hp, site.def.max_hp, "a finished building has full health")
	w.bank.add(&"milk", 100)
	check_eq(w.recruit(site, &"archer"), "", "the new hut recruits archers")


func test_woodcutter_repairs() -> void:
	var w := make_world()
	var hut := w._first_building(&"woodcutters_hut", World.PLAYER)
	hut.take_damage(150, null)
	var damaged := hut.hp
	check(hut.needs_work(), "a damaged building needs work")
	w.order_build([_player(w, &"woodcutter")[0]], hut)
	_run(w, 12.0)
	check(hut.hp > damaged, "the woodcutter repairs it (%d -> %d)" % [damaged, hut.hp])


func test_hurt_cow_runs_home() -> void:
	var w := make_world()
	var cow: Cow = _player(w, &"cow")[0]
	cow.grid_pos = FIELD
	var bandit := w.spawn_unit(&"bandit", FIELD + Vector2(5.0, 5.0), World.ENEMY)
	cow.take_damage(5, bandit)
	check_eq(cow.brain.state, CowBrain.State.FLEEING, "a hurt cow flees")
	_run(w, 20.0, func(): return cow.brain.state != CowBrain.State.FLEEING)
	check(cow.grid_pos.distance_to(cow.home.door_point()) < 1.5, "it runs to its barn")


func test_raid_goes_for_the_herd() -> void:
	var w := make_world()
	var hits := [0]
	w.attacked.connect(func(n): if n.owner_id == World.PLAYER: hits[0] += 1)
	_run(w, w.enemy_ai.first_raid + 1.0, func(): return w.enemy_ai.wave > 0)
	check_eq(w.enemy_ai.wave, 1, "the first raid starts on time")
	var raiders := w.units.filter(func(u): return u.ai_mode == "raid")
	check_eq(raiders.size(), int(w.enemy_ai.sizes[0]), "the first raid has the planned size")
	_run(w, 90.0, func(): return hits[0] > 0)
	check(hits[0] > 0, "raiders cross the river and attack the village")


func test_guards_stay_home() -> void:
	var w := make_world()
	var guards := w.units.filter(func(u): return u.ai_mode == "guard")
	check_eq(guards.size(), 3, "three guards at the camp")
	_run(w, 20.0)
	for g in guards:
		check(g.grid_pos.distance_to(g.guard_post) < 2.0, "%s stays at its post" % g.display_name)


func test_burning_the_camp_wins() -> void:
	var w := make_world()
	var result := [null]
	w.game_over.connect(func(won): result[0] = won)
	var camp := w.enemy_ai.camp()
	var cells := camp.footprint_cells()
	camp.take_damage(100000, null)
	_run(w, 1.0)
	check(w.finished, "the mission ends")
	check_eq(result[0], true, "destroying the camp is a victory")
	for c in cells:
		check(w.pathfinder.is_walkable(c), "the burned plot can be walked again")
	var hp := w.units[0].hp
	_run(w, 1.0)
	check_eq(w.units[0].hp, hp, "nothing moves after the end")


func test_losing_everyone_is_defeat() -> void:
	var w := make_world()
	var result := [null]
	w.game_over.connect(func(won): result[0] = won)
	for u in w.units.duplicate():
		if u.owner_id == World.PLAYER:
			u.take_damage(1000, null)
	_run(w, 1.0)
	check_eq(result[0], false, "losing every cow and person is a defeat")
	check_eq(w.fallen.size(), 6, "all six are listed as fallen")


## The panel keeps describing the selected unit after the last tick of the mission,
## when fallen enemies are still being removed from the map.
func test_status_after_the_mission_ends() -> void:
	var w := make_world()
	var a := w.spawn_unit(&"woodcutter", Vector2(21.5, 18.5), World.PLAYER)
	var b := w.spawn_unit(&"bandit", Vector2(22.3, 18.5), World.ENEMY)
	a.attack(b)
	w.tick(1.0 / 60.0)
	check_eq(a.order, Unit.Order.ATTACK, "the fight goes on")
	w._finish(false)
	w.units.erase(b)
	b.free()
	check_eq(World.alive(b), false, "a removed unit is not alive")
	check_eq(a.status_text(), a.tr(a.def.role_key), "nobody attacks any more")
	check_eq(a.order, Unit.Order.NONE, "orders end with the mission")


## Routes for a big group are spread over steps; still everybody must set off at once
## as far as a player can tell.
func test_big_group_sets_off_together() -> void:
	var w := make_world()
	var army: Array = []
	for i in 14:
		army.append(w.spawn_unit(&"woodcutter", Vector2(14.5 + (i % 5) * 0.6, 20.5 + (i / 5) * 0.6), World.PLAYER))
	w.order_attack(army, w.enemy_ai.camp())
	w.tick(1.0 / 60.0)
	var first := army.filter(func(u): return u.is_walking()).size()
	check(first >= 1 and first <= World.SEARCHES_PER_STEP, "a few leave in the first step (%d)" % first)
	for i in 9:
		w.tick(1.0 / 60.0)
	check_eq(army.filter(func(u): return u.is_walking()).size(), army.size(), "all are on their way after 10 steps (0.17 s)")


# --- choosing a target ------------------------------------------------------------------

func test_enemy_in_a_crowd_can_be_picked() -> void:
	var w := make_world()
	var mine := _player(w, &"woodcutter")[0] as Unit
	var bandit := w.spawn_unit(&"bandit", mine.grid_pos + Vector2(-0.4, -0.4), World.ENEMY)
	var both := mine.pick_rect().intersection(bandit.pick_rect()).get_center()
	check_eq(w.pick(both), mine, "a left click takes the person in front")
	check_eq(w.pick_enemy(both), bandit, "an attack takes the enemy behind")
	var camp := w.enemy_ai.camp()
	for u in w.units:
		u.dead = u.owner_id == World.ENEMY
	check_eq(w.pick_enemy(camp.pick_rect().get_center()), camp, "an enemy building can be a target")
	check_eq(w.pick_enemy(w._first_building(&"barn", World.PLAYER).pick_rect().get_center()), null, "an own building cannot")


func test_target_is_marked_while_somebody_selected_attacks_it() -> void:
	var w := make_world()
	var selection := SelectionController.new()
	selection.world = w
	selection.camera = RtsCamera.new()
	w.add_child(selection.camera)
	w.add_child(selection)
	var people := _player(w, &"woodcutter")
	var camp := w.enemy_ai.camp()
	var bandit := w.spawn_unit(&"bandit", people[0].grid_pos + Vector2(2.0, 0.0), World.ENEMY)
	selection.set_selection(people)
	people[0].attack(camp)
	people[1].attack(bandit)
	selection._update_marks()
	check(camp.marked and bandit.marked, "both targets are marked")
	check_eq(selection.targets().size(), 2, "and listed")
	people[0].command_move(people[0].grid_pos + Vector2(1.0, 0.0))
	selection._update_marks()
	check(not camp.marked, "a new order takes the mark away")
	w.kill_unit(bandit, null)
	selection._update_marks()
	check_eq(selection.targets().size(), 0, "a dead enemy is no target")
	people[0].attack(camp)
	selection.set_selection([])
	selection._update_marks()
	check(not camp.marked, "without a selection nothing is marked")


func test_empty_corner_of_a_picture_is_not_the_building() -> void:
	var w := make_world()
	var barn := w._first_building(&"barn", World.PLAYER)
	check_eq(w.pick_building(barn.pick_rect().get_center()), barn, "a click on the wall")
	check_eq(w.pick_building(barn.position + Vector2(-95, -50)), barn, "and at the foot of the building")
	var corner := barn.pick_rect().position + Vector2(4, 4)
	check(barn.pick_rect().has_point(corner), "beside the roof")
	check(w.pick_building(corner) != barn, "there is only grass")
