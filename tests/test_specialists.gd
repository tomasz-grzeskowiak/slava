extends "res://tests/test_case.gd"
## The four specialists (two axes, building, long shots, traps) and animal companions.

const STEP := 1.0 / 30.0
const FIELD := Vector2(21.5, 18.5)
const FAR := Vector2(8.5, 30.5)  # across the river, out of everybody's sight


func _run(w: World, seconds: float, until := Callable()) -> bool:
	for i in int(seconds / STEP):
		w.tick(STEP)
		if until.is_valid() and until.call():
			return true
	return false


## A world where no raid comes and nobody but the people of the test takes part.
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


func _hut(w: World) -> Building:
	return w.spawn_building(&"hunters_hut", Vector2i(10, 13), BuildingDef.Front.RIGHT, World.PLAYER)


func _with_falcon(w: World, id: StringName, at: Vector2) -> Unit:
	var person := w.spawn_unit(id, at, World.PLAYER)
	w.pick_up(person, w.spawn_companion(&"falcon", at, World.PLAYER))
	_run(w, 0.5, func(): return person.companion.state == FlyingCompanion.State.READY)
	return person


# --- trades ------------------------------------------------------------------------

func test_each_trade_has_two_different_ways_up() -> void:
	check_eq(Library.unit(&"woodcutter").specializations, [&"axeman", &"carpenter"] as Array[StringName], "woodcutter")
	check_eq(Library.unit(&"archer").specializations, [&"marksman", &"hunter"] as Array[StringName], "archer")
	var woodcutter := Library.unit(&"woodcutter")
	var archer := Library.unit(&"archer")
	check(Library.unit(&"axeman").max_hp > woodcutter.max_hp, "the axeman is tougher")
	check_eq(Library.unit(&"carpenter").build_rate, woodcutter.build_rate * 2.0, "the carpenter works twice as fast")
	check(Library.unit(&"marksman").attack_range >= archer.attack_range + 3.0, "the marksman shoots much farther")
	check(Library.unit(&"hunter").trap_limit > 0 and Library.unit(&"hunter").companion_bonus > 1.0, "the hunter has traps and a stronger animal")


func test_no_promotion_is_a_step_back() -> void:
	for id in Library.unit_ids():
		var before := Library.unit(id)
		for option in before.specializations:
			var after := Library.unit(option)
			for stat in ["max_hp", "speed", "sight", "damage", "attack_range", "attack_rate", "build_rate", "heal", "heal_reach", "heal_targets", "aura_radius", "aura_appetite",
					"aura_milk", "aura_honey", "call_reach", "call_rate", "bolt_radius", "bolt_house", "song_radius", "song_rate", "song_pace", "song_guard"]:
				check(after.get(stat) >= before.get(stat), "%s has %s %s, %s has %s" % [option, stat, after.get(stat), id, before.get(stat)])
			check(after.shortest_cooldown() <= before.shortest_cooldown(), "%s hits as often as %s" % [option, id])
			check(after.heal_rest <= before.heal_rest or before.heal == 0, "%s heals as often as %s" % [option, id])
			for gap in [-0.2, 0.0, 1.0, 2.9, 3.0, before.attack_range]:
				check(after.damage_at(gap) >= before.damage_at(gap), "%s hits as hard as %s at %.1f cells" % [option, id, gap])


func test_axeman_holds_two_axes_in_every_pose() -> void:
	var axe := MotionLibrary.layer("axe")
	for clip in ["Idle", "Idle_Look", "Idle_Relax", "Walk", "Run", "Combat_Idle", "Hit", "Victory", "Axes_Right", "Axes_Left", "Axes_Both"]:
		var wrong := 0
		for direction in MotionLibrary.DIRECTIONS:
			for frame in MotionLibrary.frames(clip):
				var at := MotionLibrary.pose_address("topornik_m", clip, direction, frame)
				var axes := 0
				for i in MotionLibrary.poses[at]:
					axes += int(MotionLibrary.poses.decode_s16(at + MotionLibrary.POSE_HEAD + i * MotionLibrary.POSE_PART) == axe)
				wrong += int(axes != 2)
		check_eq(wrong, 0, "poses of %s without two axes" % clip)


func test_axeman_uses_both_hands_in_turn() -> void:
	var w := _quiet_world()
	var axeman := w.spawn_unit(&"axeman", FIELD, World.PLAYER)
	var foe := _bandit(w, FIELD + Vector2(0.8, 0.0))
	axeman.attack(foe)
	var seen: Array[String] = []
	var blows: Array[int] = []
	var hp := foe.hp
	for i in int(6.0 / STEP):
		w.tick(STEP)
		if axeman.swing_clip != "" and (seen.is_empty() or seen[-1] != axeman.swing_clip):
			seen.append(axeman.swing_clip)
		if foe.hp != hp:
			blows.append(hp - foe.hp)
			hp = foe.hp
		if blows.size() == 4:
			break
	var one := axeman.def.damage
	check_eq(seen.slice(0, 4), ["Axes_Right", "Axes_Left", "Axes_Both", "Axes_Right"] as Array[String], "right, left, both")
	check_eq(blows, [one, one, 2 * one, one] as Array[int], "both axes together hit twice")


func test_blow_with_both_axes_hits_two_enemies() -> void:
	var w := _quiet_world()
	var axeman := w.spawn_unit(&"axeman", FIELD, World.PLAYER)
	var a := _bandit(w, FIELD + Vector2(0.8, 0.0))
	var b := _bandit(w, FIELD + Vector2(0.0, 0.9))
	var far := _bandit(w, FIELD + Vector2(0.0, 3.0))
	axeman.swing_clip = "Axes_Both"
	w.strike(axeman, a)
	check_eq([1000 - a.hp, 1000 - b.hp, 1000 - far.hp], [8, 8, 0], "one axe for each enemy in reach")
	axeman.swing_clip = "Axes_Left"
	w.strike(axeman, a)
	check_eq([1000 - a.hp, 1000 - b.hp], [16, 8], "a cut with one axe hits the target only")


func test_axeman_wins_where_a_woodcutter_falls() -> void:
	var left := {}
	for id in [&"woodcutter", &"axeman"]:
		var w := _quiet_world()
		var one := w.spawn_unit(id, FIELD, World.PLAYER)
		for offset in [Vector2(1.2, 0.0), Vector2(0.0, 1.2)]:
			w.spawn_unit(&"bandit", FIELD + offset, World.ENEMY).ai_mode = "raid"
		_run(w, 40.0, func(): return one.dead or one.kills == 2)
		left[id] = one.hp
	check(left[&"woodcutter"] <= 0, "two bandits beat a woodcutter (%d hp left)" % left[&"woodcutter"])
	check(left[&"axeman"] > 0, "but not an axeman (%d hp left)" % left[&"axeman"])


func test_marksman_is_an_archer_near_and_stronger_far() -> void:
	var def := Library.unit(&"marksman")
	var archer := Library.unit(&"archer")
	check(def.far_damage > archer.damage, "hits harder from afar")
	for case in [[7.0, def.far_damage], [1.5, archer.damage]]:
		var w := _quiet_world()
		var marksman := w.spawn_unit(&"marksman", FIELD, World.PLAYER)
		var foe := _bandit(w, FIELD + Vector2(case[0], 0.0))
		marksman.attack(foe)
		_run(w, 4.0, func(): return foe.hp < 1000)
		check_eq(1000 - foe.hp, case[1], "damage at %.1f cells" % case[0])
		check(marksman.grid_pos.distance_to(FIELD) < 0.05, "shot from where the marksman stands")


func test_everybody_hurts_an_enemy_who_runs_into_them() -> void:
	for id in Library.unit_ids():
		var def := Library.unit(id)
		if def.damage > 0:
			check(def.damage_at(-0.2) > 0, "%s with overlapping bodies" % id)
			check(def.damage_at(def.attack_range) >= def.damage, "%s at full reach" % id)


# --- traps -------------------------------------------------------------------------

func test_traps_behind_the_bridge_catch_a_real_raid() -> void:
	var w := make_world(1)
	var hunter := w.spawn_unit(&"hunter", Vector2(17.4, 24.5), World.PLAYER)
	for x in [17.4, 16.6, 18.2]:
		w.order_trap([hunter], Vector2(x, 27.3))
	_run(w, 30.0, func(): return hunter.order == Unit.Order.NONE)
	check_eq(w.traps_of(hunter).size(), 3, "three traps lie behind the bridge")
	hunter.command_move(Vector2(21.5, 12.5))
	var caught := _run(w, w.enemy_ai.first_raid + 30.0, func(): return w.units.any(func(u): return u.ai_mode == "raid" and u.held > 0.0))
	check(caught, "a raider steps into a trap")


func test_hunter_sets_traps_one_after_another() -> void:
	var w := _quiet_world()
	var hunter := w.spawn_unit(&"hunter", FIELD, World.PLAYER)
	var spots := [FIELD + Vector2(2.0, 0.0), FIELD + Vector2(2.0, 1.5)]
	for s in spots:
		w.order_trap([hunter], s)
	check(_run(w, 20.0, func(): return hunter.order == Unit.Order.NONE), "the hunter finishes the work")
	check_eq(w.traps.size(), 2, "two traps lie on the ground")
	for i in w.traps.size():
		check(w.traps[i].grid_pos.distance_to(spots[i]) < 0.35, "trap %d lies where it was ordered (%s)" % [i, w.traps[i].grid_pos])
	w.order_trap([hunter], FIELD + Vector2(-2.0, 0.0))
	hunter.command_move(FIELD)
	_run(w, 5.0)
	check_eq(w.traps.size(), 2, "a new order stops the work")


func test_trap_hurts_and_holds_an_enemy_once() -> void:
	var w := _quiet_world()
	var hunter := w.spawn_unit(&"hunter", FAR, World.PLAYER)
	var trap := w.add_trap(hunter, FIELD + Vector2(1.0, 0.0))
	var bandit := _bandit(w, FIELD + Vector2(3.0, 0.0), 40)
	bandit.command_move(FIELD + Vector2(-3.0, 0.0))
	check(_run(w, 5.0, func(): return trap.sprung), "the bandit steps into it")
	check_eq(bandit.hp, 40 - hunter.def.trap_damage, "and is hurt")
	var caught := bandit.grid_pos
	_run(w, hunter.def.trap_hold - 0.3)
	check(bandit.grid_pos.distance_to(caught) < 0.01, "it cannot walk")
	_run(w, 2.0)
	check(bandit.grid_pos.distance_to(caught) > 0.5, "later it gets free")
	check(w.traps.is_empty(), "the trap is spent")


func test_trapped_enemy_still_fights_back() -> void:
	var w := _quiet_world()
	var bandit := w.spawn_unit(&"bandit", FIELD, World.ENEMY)
	bandit.held = 5.0
	var woodcutter := w.spawn_unit(&"woodcutter", FIELD + Vector2(0.8, 0.0), World.PLAYER)
	bandit.attack(woodcutter)
	_run(w, 2.0)
	check(woodcutter.hp < woodcutter.def.max_hp, "whoever stands next to it gets hit")


func test_trap_ignores_own_people_and_cows() -> void:
	var w := _quiet_world()
	var trap := w.add_trap(w.spawn_unit(&"hunter", FAR, World.PLAYER), FIELD)
	w.spawn_unit(&"woodcutter", FIELD, World.PLAYER)
	w.spawn_unit(&"cow", FIELD, World.PLAYER)
	_run(w, 1.0)
	check(not trap.sprung, "nobody from the village is caught")


func test_fourth_trap_replaces_the_oldest() -> void:
	var w := _quiet_world()
	var hunter := w.spawn_unit(&"hunter", FIELD, World.PLAYER)
	for i in 4:
		w.add_trap(hunter, FIELD + Vector2(2.0 + i, 0.0))
	w.tick(STEP)
	check_eq(w.traps.size(), hunter.def.trap_limit, "three at a time")
	check_near(w.traps[0].grid_pos.x, FIELD.x + 3.0, 0.01, "the first one is gone")


func test_no_trap_in_water_or_under_a_building() -> void:
	var w := _quiet_world()
	var hut := _hut(w)
	check(not w.can_trap(hut.center_grid()), "not under a building")
	for y in w.map.height:
		for x in w.map.width:
			var c := Vector2i(x, y)
			if w.map.terrain_at(c) in [MapData.Terrain.WATER, MapData.Terrain.BRIDGE]:
				if w.can_trap(Iso.cell_center(c)):
					check(false, "no trap in the river at %s" % c)
					return
	var hunter := w.spawn_unit(&"hunter", FIELD, World.PLAYER)
	w.add_trap(hunter, Vector2(21.5, 16.5))
	w.bank.add(&"milk", 500)
	for u in w.units.filter(func(n): return n is Cow):
		w.kill_unit(u, null)
	check(place_by_road(w, &"hunters_hut", Vector2i(21, 16)) != null, "a building may be placed on a trap")
	w.tick(STEP)
	check(w.traps.is_empty(), "the trap under it is taken away")


# --- companions --------------------------------------------------------------------

func test_falcon_is_bought_for_milk_and_waits() -> void:
	var w := _quiet_world()
	var hut := _hut(w)
	w.bank.add(&"milk", 500)
	var milk := w.bank.get_amount(&"milk")
	var price := 0
	for id: StringName in [&"falcon", &"falcon", &"wolf", &"dog"]:
		check_eq(w.recruit(hut, id), "", "a %s" % id)
		price += int(Library.companion(id).cost["milk"])
	check_eq(w.recruit(hut, &"falcon"), "ERR_NO_PERCH", "a hut keeps four")
	check_eq(milk - w.bank.get_amount(&"milk"), price, "four are paid")
	check_eq(hut.slots.used(), 0, "animals take no places of people")
	_run(w, 40.0)
	var ours := w.companions.filter(func(c): return c.home == hut)
	check_eq(ours.size(), 4, "all are ready")
	check(ours[0].is_waiting() and ours[0].grid_pos.distance_to(ours[1].grid_pos) > 0.5, "side by side, not one on another")
	check_eq(w.recruit(hut, &"archer"), "", "archers are still recruited")


func test_person_calls_a_falcon_and_becomes_one_with_it() -> void:
	var w := _quiet_world()
	var falcon := w.spawn_companion(&"falcon", FIELD, World.PLAYER)
	var near := w.spawn_unit(&"archer", FIELD + Vector2(4.0, 0.0), World.PLAYER)
	var far := w.spawn_unit(&"archer", FIELD + Vector2(8.0, 0.0), World.PLAYER)
	var woodcutter := w.spawn_unit(&"woodcutter", FIELD + Vector2(2.0, 0.0), World.PLAYER)
	var sight := near.sight()
	w.order_fetch([far, woodcutter, near], falcon)
	check_eq([far.order, woodcutter.order], [Unit.Order.NONE, Unit.Order.NONE], "one person goes, not the whole group")
	check(_run(w, 8.0, func(): return falcon.state == FlyingCompanion.State.READY), "the falcon comes")
	check_eq(near.companion, falcon, "to the nearest archer, though a woodcutter stands closer")
	check_eq(near.sight(), sight + falcon.def.sight_bonus, "who now sees farther")
	near.command_move(FIELD + Vector2(0.0, -3.0))
	_run(w, 6.0)
	check_eq(falcon.grid_pos, near.grid_pos, "and it goes wherever they go")
	var second := w.spawn_companion(&"falcon", near.grid_pos + Vector2(1.0, 0.0), World.PLAYER)
	w.order_fetch([near], second)
	_run(w, 6.0)
	check_eq(near.companion, second, "one animal each: a new one")
	check(falcon.is_waiting() and falcon.master == null, "and the old one waits again")


func test_falcon_strikes_by_itself_and_returns() -> void:
	var w := _quiet_world()
	var archer := _with_falcon(w, &"archer", FIELD)
	archer._think = 1e9
	var falcon := archer.companion
	var bandit := _bandit(w, FIELD + Vector2(6.0, 0.0))
	bandit.held = 1e9  # or it would run to the archer
	check(_run(w, 3.0, func(): return bandit.hp < 1000), "it strikes without an order")
	check_eq(1000 - bandit.hp, falcon.def.damage, "once")
	check(_run(w, 2.0, func(): return falcon.state == FlyingCompanion.State.READY), "and comes back")
	_run(w, 1.0)
	check_eq(1000 - bandit.hp, falcon.def.damage, "then it rests")
	check(_run(w, falcon.def.cooldown, func(): return 1000 - bandit.hp == 2 * falcon.def.damage), "and strikes again")


func test_hunters_falcon_is_twice_as_strong() -> void:
	var w := _quiet_world()
	var archer := _with_falcon(w, &"archer", FIELD)
	check_eq(archer.companion.strength(), archer.companion.def.damage, "with an archer")
	var falcon := archer.companion
	w.bank.add(&"honey", 20)
	check_eq(w.promote(archer, &"hunter"), "", "the archer becomes a hunter")
	check_eq(archer.companion, falcon, "and keeps the falcon")
	check_eq(falcon.strength(), falcon.def.damage * 2, "which now hits twice as hard")


func test_falcon_outlives_its_person() -> void:
	var w := _quiet_world()
	var archer := _with_falcon(w, &"archer", FIELD)
	var falcon := archer.companion
	_bandit(w, FIELD + Vector2(6.0, 0.0))
	check(_run(w, 3.0, func(): return falcon.state == FlyingCompanion.State.STRIKING), "it is in the air")
	archer.take_damage(1000, null)
	_run(w, 3.0)
	check(falcon.is_waiting(), "the falcon lands")
	check(falcon.grid_pos.distance_to(FIELD) < 0.2, "where its person fell")
	var other := w.spawn_unit(&"woodcutter", FIELD + Vector2(0.0, 2.0), World.PLAYER)
	w.order_fetch([other], falcon)
	_run(w, 5.0)
	check_eq(other.companion, falcon, "and somebody else takes it")


func test_falcon_place_in_the_hut_stays_taken() -> void:
	var w := _quiet_world()
	var hut := _hut(w)
	var falcon := w.spawn_companion(&"falcon", FIELD, World.PLAYER, hut)
	w.pick_up(w.spawn_unit(&"archer", FIELD, World.PLAYER), falcon)
	_run(w, 1.0)
	check_eq(hut.companions_kept(), 1, "an animal with a person still belongs to its hut")
	hut.take_damage(10000, null)
	_run(w, 1.0)
	check(falcon.home == null and falcon.state == FlyingCompanion.State.READY, "the animal survives the hut")


func test_nobody_stays_in_the_air_after_the_mission() -> void:
	var w := _quiet_world()
	var archer := _with_falcon(w, &"archer", FIELD)
	_bandit(w, FIELD + Vector2(6.0, 0.0))
	check(_run(w, 3.0, func(): return archer.companion.state == FlyingCompanion.State.STRIKING), "the falcon is in the air")
	w.enemy_ai.camp().take_damage(100000, null)
	_run(w, 1.0)
	check(w.finished, "the mission is over")
	check_eq(archer.companion.state, FlyingCompanion.State.READY, "the falcon sits on the shoulder")
