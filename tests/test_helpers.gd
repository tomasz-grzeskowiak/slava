extends "res://tests/test_case.gd"
## The people who help the fighters: the herbalist of the forest hut with her two ways up, and
## the gusli player of the shrine with theirs.

const STEP := 1.0 / 30.0
const FIELD := Vector2(21.5, 18.5)


func _run(w: World, seconds: float, until := Callable()) -> bool:
	for i in int(seconds / STEP):
		w.tick(STEP)
		if until.is_valid() and until.call():
			return true
	return false


## No raids and nobody near but the people of the test.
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


## Stands still and does not look for a fight.
func _still(w: World, id: StringName, at: Vector2, owner: int, health := 0) -> Unit:
	var u := w.spawn_unit(id, at, owner)
	u._think = 1e9
	u.guard_post = at
	if health > 0:
		u.hp = health
	return u


func test_forest_hut_recruits_both_trades() -> void:
	check_eq(Library.building(&"woodcutters_hut").recruits, [&"woodcutter", &"herbalist"] as Array[StringName], "woodcutter and herbalist")
	check_eq(Library.unit(&"herbalist").specializations, [&"healer", &"witch"] as Array[StringName], "ways up of a herbalist")
	var w := _quiet_world()
	w.bank.add(&"milk", 100)
	var hut := w._first_building(&"woodcutters_hut", World.PLAYER)
	check_eq(w.recruit(hut, &"herbalist"), "", "she can be ordered")
	check(_run(w, 12.0, func(): return w.count_units(&"herbalist") == 1), "and comes out")
	check(w.units.filter(func(u): return u.def.id == &"herbalist")[0] is Herbalist, "with her craft")


func test_herbalist_heals_the_most_wounded_first() -> void:
	var w := _quiet_world()
	var herbalist := w.spawn_unit(&"herbalist", FIELD, World.PLAYER) as Herbalist
	var scratched := _still(w, &"warrior", FIELD + Vector2(1.5, 0.0), World.PLAYER, 50)
	var wounded := _still(w, &"warrior", FIELD + Vector2(-1.5, 0.0), World.PLAYER, 12)
	for u: Unit in [scratched, wounded]:
		u._calm = -1e9  # they do not get well on their own
	check(_run(w, 5.0, func(): return wounded.hp >= 12 + 2 * herbalist.def.heal), "two touches in one treatment")
	check_eq(scratched.hp, 50, "the one with a scratch waits")
	check_eq(w.healed_total, 2 * herbalist.def.heal, "counted")
	check(_run(w, 200.0, func(): return wounded.hp == 60 and scratched.hp >= 58), "in the end both are well")
	check(_run(w, 5.0, func(): return herbalist.craft == Herbalist.Craft.NONE), "then she stops")


func test_herbalist_walks_to_the_wounded_and_back() -> void:
	var w := _quiet_world()
	var herbalist := w.spawn_unit(&"herbalist", FIELD, World.PLAYER) as Herbalist
	var wounded := _still(w, &"spearman", FIELD + Vector2(-5.5, 0.0), World.PLAYER, 35)
	wounded._calm = -1e9
	check(_run(w, 4.0, func(): return herbalist.order == Unit.Order.HEAL), "she sees somebody wounded and goes")
	check(herbalist.is_on_errand(), "of her own will")
	check(_run(w, 60.0, func(): return wounded.hp >= 48), "and heals")
	check(_run(w, 20.0, func(): return herbalist.grid_pos.distance_to(FIELD) < 0.8), "then she comes back")
	herbalist.command_move(FIELD + Vector2(0.0, 4.0))
	wounded.hp = 20
	_run(w, 0.6)
	check_eq(herbalist.order, Unit.Order.MOVE, "an order of the player goes first")


func test_healer_treats_several_at_once_and_cows_too() -> void:
	var w := _quiet_world()
	var healer := w.spawn_unit(&"healer", FIELD, World.PLAYER)
	var wounded: Array[Unit] = []
	for i in 5:
		wounded.append(_still(w, &"cow" if i == 0 else &"warrior", FIELD + Vector2.from_angle(i * TAU / 5.0) * 1.8, World.PLAYER, 5 if i == 0 else 10 + i))
		wounded[-1]._calm = -1e9
	var foe := _still(w, &"bandit", FIELD + Vector2(0.0, 3.2), World.ENEMY, 5)
	foe.def = foe.def.duplicate()
	foe.def.damage = 0
	foe.def.sight = 0
	check(_run(w, 5.0, func(): return wounded[0].hp > 5), "the cow gets better")
	check_eq(wounded.filter(func(u): return u.hp > (5 if u.def.is_animal else 10 + wounded.find(u))).size(), healer.def.heal_targets, "four at once")
	check_eq(foe.hp, 5, "but no enemy")


func test_witch_curses_enemies_who_stand_together() -> void:
	var w := _quiet_world()
	var witch := w.spawn_unit(&"witch", FIELD, World.PLAYER)
	var near := [_still(w, &"bandit", FIELD + Vector2(3.0, 0.0), World.ENEMY, 1000), _still(w, &"bandit", FIELD + Vector2(3.6, 0.8), World.ENEMY, 1000)]
	var far := _still(w, &"bandit", FIELD + Vector2(3.0, 5.5), World.ENEMY, 1000)
	var bandit := Library.unit(&"bandit")
	check(_run(w, 4.0, func(): return near[0].cursed > 0.0), "the curse falls")
	check(near[1].cursed > 0.0, "on the other one too")
	check_eq(far.cursed, 0.0, "but not on one who stands far away")
	check_eq(near[0].might(bandit.damage), roundi(bandit.damage * 0.6), "a blow is much weaker")
	check(near[0].slowed > 0.0, "and steps are slower")
	witch.command_move(FIELD + Vector2(-9.0, 0.0))
	check(_run(w, witch.def.curse_time + 0.5, func(): return near[0].cursed == 0.0), "it ends")
	check_eq(near[0].might(bandit.damage), bandit.damage, "and the strength comes back")


func test_curse_helps_in_a_fight() -> void:
	var left: Array[int] = []
	for helped in [false, true]:
		var w := _quiet_world()
		var warrior := w.spawn_unit(&"warrior", FIELD, World.PLAYER)
		warrior.hp = 60
		for offset in [Vector2(2.5, 0.0), Vector2(2.5, 0.8), Vector2(2.5, -0.8)]:
			w.spawn_unit(&"bandit", FIELD + offset, World.ENEMY).attack(warrior)
		if helped:
			var witch := w.spawn_unit(&"witch", FIELD + Vector2(-2.0, 0.0), World.PLAYER)
			witch.def = witch.def.duplicate()
			witch.def.heal = 0  # only the curse
			witch.def.damage = 0
		_run(w, 14.0, func(): return warrior.dead)
		left.append(maxi(0, warrior.hp) + 40 * warrior.kills)
	check(left[1] > left[0], "with a curse the warrior does better (%d, %d)" % left)


func test_music_makes_blows_faster_and_does_not_add_up() -> void:
	var blows: Array[float] = []
	for musicians in [0, 1, 3]:
		var w := _quiet_world()
		var warrior := w.spawn_unit(&"warrior", FIELD, World.PLAYER)
		for i in musicians:
			w.spawn_unit(&"minstrel", FIELD + Vector2(-2.0, i - 1.0), World.PLAYER)
		var foe := _still(w, &"bandit", FIELD + Vector2(0.8, 0.0), World.ENEMY, 100000)
		foe.def = foe.def.duplicate()
		foe.def.damage = 0
		warrior.attack(foe)
		_run(w, 40.0)
		blows.append((100000 - foe.hp) / float(warrior.def.damage))
	var rate := Library.unit(&"minstrel").song_rate
	check(absf(blows[1] / blows[0] - rate) < 0.12, "%d and %d blows, that is %d%% faster" % [blows[0], blows[1], roundi(blows[1] / blows[0] * 100.0 - 100.0)])
	check(absf(blows[2] - blows[1]) <= 1.0, "three musicians are not better than one")


func test_song_ends_at_the_circle_and_is_for_our_people() -> void:
	var w := _quiet_world()
	var minstrel := w.spawn_unit(&"minstrel", FIELD, World.PLAYER)
	var radius := minstrel.def.song_radius
	var near := _still(w, &"archer", FIELD + Vector2(-radius + 0.5, 0.0), World.PLAYER)
	var far := _still(w, &"archer", FIELD + Vector2(-radius - 0.8, 0.0), World.PLAYER)
	var cow := _still(w, &"cow", FIELD + Vector2(0.0, 1.5), World.PLAYER)
	var foe := _still(w, &"bandit", FIELD + Vector2(1.5, 0.0), World.ENEMY)
	_run(w, 0.5)
	check(near.hears_music(), "somebody in the circle hears it")
	check(not far.hears_music() and not cow.hears_music() and not foe.hears_music(), "nobody outside, no cow and no enemy does")
	check(minstrel.hears_music() or minstrel.def.damage == 0, "the musician does not fight anyway")
	w.kill_unit(minstrel, null)
	_run(w, 0.5)
	check(not near.hears_music(), "when the music stops, so does the help")


func test_storyteller_protects_and_skomorokh_hurries() -> void:
	var w := _quiet_world()
	var storyteller := w.spawn_unit(&"storyteller", FIELD, World.PLAYER)
	var warrior := _still(w, &"warrior", FIELD + Vector2(1.0, 0.0), World.PLAYER, 60)
	_run(w, 0.5)
	warrior.take_damage(20, null)
	check_eq(warrior.hp, 60 - roundi(20 * (1.0 - storyteller.def.song_guard)), "the story takes a part of the damage")
	w.kill_unit(storyteller, null)
	var skomorokh := w.spawn_unit(&"skomorokh", FIELD, World.PLAYER)
	_run(w, 0.5)
	check_near(warrior.song_pace, skomorokh.def.song_pace, 0.001, "the dance makes people run")
	check(warrior.song_rate > Library.unit(&"minstrel").song_rate, "and hit faster than a gusli player")
	check_eq(warrior.song_guard, 0.0, "but does not protect")
	warrior.command_move(FIELD + Vector2(1.0, 3.0))
	_run(w, 0.6)
	check_near(warrior.pace, warrior.def.speed * skomorokh.def.song_pace * w.speed_factor(warrior.grid_cell(), true), 0.01, "the pace is real")


func test_helpers_stay_behind_the_fighters() -> void:
	var w := _quiet_world()
	var group: Array = []
	for i in 3:
		group.append(w.spawn_unit(&"warrior", FIELD + Vector2(0.0, i - 1.0), World.PLAYER))
	var herbalist := w.spawn_unit(&"herbalist", FIELD + Vector2(1.0, 0.0), World.PLAYER)
	var minstrel := w.spawn_unit(&"minstrel", FIELD + Vector2(1.0, 1.0), World.PLAYER)
	var foe := _still(w, &"bandit", FIELD + Vector2(-7.0, 0.0), World.ENEMY, 400)
	foe.hp = 4000
	foe.def = foe.def.duplicate()
	foe.def.max_hp = 4000
	w.order_attack(group + [herbalist, minstrel], foe)
	check_eq([herbalist.order, minstrel.order], [Unit.Order.FOLLOW, Unit.Order.FOLLOW], "they follow")
	check(_run(w, 12.0, func(): return foe.hp < 3900), "the fight begins")
	_run(w, 1.5)
	for helper: Unit in [herbalist, minstrel]:
		var d := helper.grid_pos.distance_to(foe.grid_pos)
		check(d > 1.5 and d < 5.0, "%s is near but not in front (%.1f cells)" % [helper.def.id, d])
	w.kill_unit((minstrel as Helper).leader, null)
	_run(w, 1.0)
	check(World.alive((minstrel as Helper).leader), "when the leader falls, they follow somebody else")
	w.kill_unit(foe, null)
	check(_run(w, 25.0, func(): return herbalist.order != Unit.Order.FOLLOW and minstrel.order != Unit.Order.FOLLOW), "after the fight they stop")


func test_helpers_alone_are_not_lost() -> void:
	var w := _quiet_world()
	var herbalist := w.spawn_unit(&"herbalist", FIELD, World.PLAYER)
	var minstrel := w.spawn_unit(&"minstrel", FIELD + Vector2(0.0, 1.0), World.PLAYER)
	var foe := _still(w, &"bandit", FIELD + Vector2(-4.0, 0.0), World.ENEMY, 40)
	w.order_attack([herbalist, minstrel], foe)
	check_eq([herbalist.order, minstrel.order], [Unit.Order.ATTACK, Unit.Order.MOVE], "a herbalist can hit, a musician only walks there")
	check(_run(w, 12.0, func(): return foe.hp < 40), "a weak blow, but a blow")


func test_promoted_helpers_keep_what_they_could() -> void:
	for id in [&"healer", &"witch"]:
		var before := Library.unit(&"herbalist")
		var after := Library.unit(id)
		check(after.heal >= before.heal and after.heal_reach >= before.heal_reach and after.heal_targets >= before.heal_targets and after.heal_rest <= before.heal_rest, "%s heals no worse" % id)
	for id in [&"storyteller", &"skomorokh"]:
		var before := Library.unit(&"minstrel")
		var after := Library.unit(id)
		check(after.song_rate >= before.song_rate and after.song_radius >= before.song_radius, "%s plays no worse" % id)
	var w := _quiet_world()
	var herbalist := w.spawn_unit(&"herbalist", FIELD, World.PLAYER)
	var wounded := _still(w, &"warrior", FIELD + Vector2(1.0, 0.0), World.PLAYER, 10)
	check(_run(w, 3.0, func(): return (herbalist as Herbalist).craft == Herbalist.Craft.HEAL), "in the middle of a treatment")
	w.bank.add(&"honey", 50)
	check_eq(w.promote(herbalist, &"healer"), "", "she becomes a healer")
	check(_run(w, 6.0, func(): return wounded.hp >= 16), "and goes on")
