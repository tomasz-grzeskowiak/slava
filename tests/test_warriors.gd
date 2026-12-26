extends "res://tests/test_case.gd"
## The warriors' hut: a warrior and a spearman, and the two ways up for each of them.

const STEP := 1.0 / 30.0
const FIELD := Vector2(21.5, 18.5)


func _run(w: World, seconds: float, until := Callable()) -> bool:
	for i in int(seconds / STEP):
		w.tick(STEP)
		if until.is_valid() and until.call():
			return true
	return false


## No raids and nobody but the people of the test.
func _quiet_world() -> World:
	var w := make_world()
	w.enemy_ai.time_to_raid = 1e9
	w.enemy_ai._reinforce_timer = 1e9
	for u in w.units.duplicate():
		if u.owner_id == World.PLAYER and not u.def.is_animal:
			w.kill_unit(u, null)
	w.tick(STEP)
	return w


## A bandit who stands still and does not look for a fight.
func _bandit(w: World, at: Vector2, health := 1000) -> Unit:
	var b := w.spawn_unit(&"bandit", at, World.ENEMY)
	b._think = 1e9
	b.guard_post = at
	b.hp = health
	return b


func test_hut_recruits_both_trades() -> void:
	var hut := Library.building(&"warriors_hut")
	check(hut.buildable, "it can be built")
	check_eq(hut.recruits, [&"warrior", &"spearman"] as Array[StringName], "warrior and spearman")
	check_eq(hut.slots, 4, "four places")
	check_eq(Library.unit(&"warrior").specializations, [&"swordsman", &"shieldbearer"] as Array[StringName], "ways up of a warrior")
	check_eq(Library.unit(&"spearman").specializations, [&"javelineer", &"guard"] as Array[StringName], "ways up of a spearman")
	var w := _quiet_world()
	w.bank.add(&"milk", 500)
	var b := w.spawn_building(&"warriors_hut", Vector2i(10, 13), BuildingDef.Front.RIGHT, World.PLAYER)
	check(w.recruit(b, &"warrior") == "" and w.recruit(b, &"spearman") == "", "both can be ordered")
	check(_run(w, 25.0, func(): return w.count_units(&"warrior") == 1 and w.count_units(&"spearman") == 1), "both come out")


func test_swordsman_hits_harder_and_wide() -> void:
	var w := _quiet_world()
	var swordsman := w.spawn_unit(&"swordsman", FIELD, World.PLAYER)
	check(swordsman.def.damage >= Library.unit(&"warrior").damage * 1.5, "half as hard again at least")
	var foes: Array[Unit] = [_bandit(w, FIELD + Vector2(0.7, 0.0)), _bandit(w, FIELD + Vector2(0.4, 0.6)), _bandit(w, FIELD + Vector2(0.4, -0.6)), _bandit(w, FIELD + Vector2(-0.6, 0.3))]
	swordsman.attack(foes[0])
	check(_run(w, 3.0, func(): return foes[0].hp < 1000), "the first blow lands")
	check_eq(foes.filter(func(f): return f.hp == 1000 - swordsman.def.damage).size(), 3, "the wide cut reaches the target and two more")
	var others := foes.slice(1).map(func(f): return f.hp)
	check(_run(w, 3.0, func(): return foes[0].hp < 1000 - swordsman.def.damage), "the second blow lands")
	check_eq(foes.slice(1).map(func(f): return f.hp), others, "the chop hits its target alone")


func test_shields_stop_a_part_of_every_blow() -> void:
	var w := _quiet_world()
	for id in [&"shieldbearer", &"guard"]:
		var person := w.spawn_unit(id, FIELD, World.PLAYER)
		person.take_damage(20, null)
		check_eq(person.def.max_hp - person.hp, roundi(20.0 * (1.0 - person.def.armour)), "%s: the shield takes its part" % id)
		var left := person.hp
		person.take_damage(1, null)
		check_eq(left - person.hp, 1, "%s: no blow does nothing" % id)
	check(Library.unit(&"shieldbearer").armour > Library.unit(&"guard").armour, "the shield-bearer is the harder of the two")


func test_shield_bash_stuns() -> void:
	var w := _quiet_world()
	var person := w.spawn_unit(&"shieldbearer", FIELD, World.PLAYER)
	var foe := _bandit(w, FIELD + Vector2(0.8, 0.0))
	person.attack(foe)
	check(_run(w, 8.0, func(): return foe.held > 0.0), "one of the blows stuns")
	check_eq(person.swing_clip, "Shield_Bash", "the one with the shield")
	foe.command_move(FIELD + Vector2(5.0, 0.0))
	person.command_move(FIELD)
	var at := foe.grid_pos
	_run(w, person.def.bash_time * 0.8)
	check(foe.grid_pos.distance_to(at) < 0.05, "a stunned bandit does not walk")
	_run(w, 2.0)
	check(foe.grid_pos.distance_to(at) > 1.0, "after a moment they do")


func test_spear_reaches_farther_than_an_axe() -> void:
	var w := _quiet_world()
	var spearman := w.spawn_unit(&"spearman", FIELD, World.PLAYER)
	var foe := _bandit(w, FIELD + Vector2(1.9, 0.0))
	spearman.attack(foe)
	check(_run(w, 3.0, func(): return foe.hp < 1000), "the thrust lands")
	check(spearman.grid_pos.distance_to(foe.grid_pos) > 1.2, "from more than a cell away")
	check(w.gap(spearman, foe) > foe.def.attack_range, "where a bandit's axe does not reach")


func test_javelineer_throws_from_afar_and_thrusts_up_close() -> void:
	var w := _quiet_world()
	var person := w.spawn_unit(&"javelineer", FIELD, World.PLAYER)
	var foe := _bandit(w, FIELD + Vector2(4.5, 0.0))
	person.attack(foe)
	var thrown := [false]
	check(_run(w, 5.0, func():
		thrown[0] = thrown[0] or not w.arrows.filter(func(a): return a.picture == "throw").is_empty()
		return foe.hp < 1000), "the javelin hits")
	check(thrown[0], "a javelin flew")
	check_eq(person.swing_clip if person.swing_clip != "" else "Attack_Throw", "Attack_Throw", "with a throw")
	check(person.grid_pos.distance_to(FIELD) < 0.5, "without coming nearer")
	person.command_move(person.grid_pos)
	_run(w, 2.0)
	foe.grid_pos = person.grid_pos + Vector2(0.9, 0.0)
	foe.guard_post = foe.grid_pos
	foe.hp = 1000
	person.attack(foe)
	check(_run(w, 3.0, func(): return foe.hp < 1000), "up close it hits too")
	check_eq(person.swing_clip, "Javelin_Thrust", "with a thrust")
	check(w.arrows.is_empty(), "and nothing flies")


func test_double_click_takes_the_whole_trade() -> void:
	for id in [&"swordsman", &"shieldbearer"]:
		check_eq(Library.trade(Library.unit(id)), &"warrior", "%s belongs to the warriors" % id)
	for id in [&"javelineer", &"guard"]:
		check_eq(Library.trade(Library.unit(id)), &"spearman", "%s belongs to the spearmen" % id)


## A new weapon has other motions, so the picture must not keep the old one.
func test_promotion_in_the_middle_of_a_blow() -> void:
	var w := make_quiet_world()
	for id in Library.unit_ids():
		var def := Library.unit(id)
		for into in def.specializations:
			for clip in def.attack_clips + def.melee_clips:
				var person := w.spawn_unit(id, Vector2(24.5, 10.5), World.PLAYER)
				var figure := (person.view as PersonView).figure
				person.swing_clip = clip
				person.swing_time = 0.1
				person.view.animate(0.1)
				check_eq(figure.clip, clip, "%s is in the middle of a blow" % id)
				person.promote(Library.unit(into))
				check(MotionLibrary.can_do(person.visual_id, figure.clip), "%s: %s fits the new weapon" % [into, figure.clip])
				person.view.animate(0.1)
				check(MotionLibrary.can_do(person.visual_id, figure.clip), "%s: so does the next motion" % into)
