extends "res://tests/test_case.gd"
## Shepherds: their care for cows, the sheepdog, and animals that change sides.

const STEP := 1.0 / 30.0
const FIELD := Vector2(20.5, 20.5)


func _run(w: World, seconds: float, until := Callable()) -> bool:
	for i in int(seconds / STEP):
		w.tick(STEP)
		if until.is_valid() and until.call():
			return true
	return false


## No raids, none of our people and no cows but those of the test.
func _empty_world() -> World:
	var w := make_quiet_world()
	w.spawn_unit(&"archer", Vector2(8.5, 30.5), World.PLAYER)  # or the mission would be lost
	for u in w.units.duplicate():
		if u is Cow:
			w.kill_unit(u, null)
	w.tick(STEP)
	return w


func _barn(w: World) -> Building:
	return w._first_building(&"barn", World.PLAYER)


func _with_dog(w: World, at: Vector2) -> Unit:
	var shepherd := w.spawn_unit(&"shepherd", at, World.PLAYER)
	w.pick_up(shepherd, w.spawn_companion(&"dog", at, World.PLAYER))
	return shepherd


func test_homestead_recruits_a_shepherd() -> void:
	check_eq(Library.building(&"barn").recruits, [&"cow"] as Array[StringName], "a barn is for cows only")
	check_eq(Library.building(&"hunters_hut").recruits, [&"archer", &"shepherd"] as Array[StringName], "archer and shepherd")
	check_eq(Library.unit(&"shepherd").specializations, [&"head_shepherd", &"beekeeper"] as Array[StringName], "ways up of a shepherd")
	var w := _empty_world()
	w.bank.add(&"milk", 100)
	var homestead := w.spawn_building(&"hunters_hut", Vector2i(10, 13), BuildingDef.Front.RIGHT, World.PLAYER)
	check_eq(w.recruit(homestead, &"shepherd"), "", "the homestead takes the order")
	check_eq(homestead.slots.used(), 1, "a shepherd takes one of its places")
	check(_run(w, 12.0, func(): return w.count_units(&"shepherd") == 1), "and comes out")
	var shepherd: Unit = w.units.filter(func(u): return u.def.id == &"shepherd")[0]
	check(shepherd is Shepherd and shepherd.def.damage == 0, "a shepherd does not fight")
	var foe := w.spawn_unit(&"bandit", shepherd.grid_pos + Vector2(3.0, 0.0), World.ENEMY)
	shepherd.attack(foe)
	check(shepherd.order != Unit.Order.ATTACK, "not even on an order")
	var archer: Unit = w.units.filter(func(u): return u.def.id == &"archer")[0]
	var stands := shepherd.grid_pos
	w.order_attack([shepherd, archer], foe)
	check_eq([archer.order, shepherd.order], [Unit.Order.ATTACK, Unit.Order.NONE], "in a group the others go, the shepherd stays")


func test_cows_near_a_shepherd_graze_twice_as_fast() -> void:
	var milk: Array[float] = []
	for cared in [false, true]:
		var w := _empty_world()
		var cow := w.spawn_unit(&"cow", FIELD, World.PLAYER) as Cow
		if cared:
			w.spawn_unit(&"shepherd", FIELD + Vector2(1.0, 0.0), World.PLAYER)
		check(_run(w, 10.0, func(): return cow.is_grazing()), "the cow eats")
		cow.brain.milk = 0.0
		var start := w.time
		_run(w, 60.0, func(): return cow.brain.milk >= 5.0)
		milk.append(w.time - start)
	check(milk[1] < milk[0] * 0.65, "half the time for the same milk: %.1f s and %.1f s" % [milk[0], milk[1]])


func test_care_ends_at_the_circle_and_does_not_add_up() -> void:
	var w := _empty_world()
	var cow := w.spawn_unit(&"cow", FIELD, World.PLAYER) as Cow
	var shepherd := w.spawn_unit(&"shepherd", FIELD + Vector2(5.5, 0.0), World.PLAYER) as Shepherd
	w.care_for(cow)
	check_eq(cow.brain.appetite, 1.0, "too far away")
	shepherd.grid_pos = FIELD + Vector2(4.5, 0.0)
	w.care_for(cow)
	check_eq(cow.brain.appetite, 2.0, "inside")
	w.spawn_unit(&"shepherd", FIELD, World.PLAYER)
	w.care_for(cow)
	check_eq(cow.brain.appetite, 2.0, "two shepherds are not better than one")
	var stolen := w.spawn_unit(&"cow", FIELD, World.ENEMY) as Cow
	w.care_for(stolen)
	check_eq(stolen.brain.appetite, 1.0, "nothing for the cows of bandits")


func test_dog_widens_the_circle_and_hurries_cows() -> void:
	var w := _empty_world()
	var cow := w.spawn_unit(&"cow", FIELD, World.PLAYER) as Cow
	var shepherd := _with_dog(w, FIELD + Vector2(7.0, 0.0)) as Shepherd
	w.care_for(cow)
	check_eq(cow.brain.appetite, 2.0, "the care reaches farther")
	check(cow.stride > 1.2, "the cow walks faster")
	cow.walk_to(FIELD + Vector2(-3.0, 0.0))
	cow._follow_path(STEP)
	check_near(cow.pace, cow.def.speed * 1.3, 0.01, "by the bonus of the dog")
	w.put_down(shepherd)
	w.care_for(cow)
	check_eq([cow.brain.appetite, cow.stride], [1.0, 1.0], "without the dog it is over")


func test_shepherd_follows_the_herd_and_picks_up_a_dog() -> void:
	var w := _empty_world()
	var shepherd := w.spawn_unit(&"shepherd", FIELD, World.PLAYER)
	var dog := w.spawn_companion(&"dog", FIELD + Vector2(2.0, 1.0), World.PLAYER)
	check(_run(w, 8.0, func(): return shepherd.companion == dog), "a waiting dog finds its shepherd")
	var cows := []
	for i in 3:
		cows.append(w.spawn_unit(&"cow", FIELD + Vector2(6.0, i - 1.0), World.PLAYER))
	_run(w, 12.0)
	check(cows.all(func(c): return c.brain.appetite > 1.0), "the whole herd is in the circle")
	shepherd.command_move(FIELD + Vector2(-12.0, 0.0))
	_run(w, 14.0)
	check(shepherd.grid_pos.distance_to(FIELD) > 8.0, "sent away, a shepherd stays there")


func test_shepherd_runs_from_an_enemy() -> void:
	var w := _empty_world()
	var shepherd := w.spawn_unit(&"shepherd", FIELD, World.PLAYER)
	var foe := w.spawn_unit(&"bandit", FIELD + Vector2(3.0, 0.0), World.ENEMY)
	foe._think = 1e9
	shepherd.take_damage(5, foe)
	check_eq(shepherd.order, Unit.Order.MOVE, "runs")
	check(shepherd.path[-1].distance_to(_barn(w).door_point()) < 1.5, "to the barn")


func test_shepherd_takes_over_a_cow_of_the_bandits() -> void:
	var w := _empty_world()
	var shepherd := w.spawn_unit(&"shepherd", FIELD, World.PLAYER)
	var cow := w.spawn_unit(&"cow", FIELD + Vector2(5.0, 0.0), World.ENEMY) as Cow
	check_eq(w.order_tame([shepherd], cow), "", "the order is taken")
	check(_run(w, 10.0, func(): return cow.owner_id == World.PLAYER), "the cow changes sides")
	check_eq(cow.home, _barn(w), "it has a barn")
	check_eq(_barn(w).slots.used(), 1, "and a place in it")
	check(cow.display_name != tr("UNIT_COW"), "and a name")
	_run(w, 2.0)
	check_eq(shepherd.order, Unit.Order.NONE, "the shepherd is free again")
	var before := w.milk_total
	check(_run(w, 90.0, func(): return w.milk_total > before), "it gives milk to us")


func test_no_free_place_no_cow() -> void:
	var w := _empty_world()
	var shepherd := w.spawn_unit(&"shepherd", FIELD, World.PLAYER)
	for i in 4:
		w.spawn_unit(&"cow", FIELD + Vector2(-3.0, i), World.PLAYER, _barn(w))
	var cow := w.spawn_unit(&"cow", FIELD + Vector2(2.0, 0.0), World.WILD)
	check_eq(w.order_tame([shepherd], cow), "ERR_NO_BARN_PLACE", "the player hears that the barn is full")
	check_eq(w.order_tame([w.units[0]], cow), "ERR_NEEDS_SHEPHERD", "others cannot do it at all")
	_run(w, 6.0)
	check_eq(cow.owner_id, World.WILD, "the cow stays wild")


func test_stolen_cow_keeps_its_milk() -> void:
	var w := _empty_world()
	var cow := w.spawn_unit(&"cow", FIELD, World.ENEMY) as Cow
	cow.brain.milk = w.economy.udder_capacity
	_run(w, 20.0)
	check_eq(cow.brain.milk, w.economy.udder_capacity, "nobody milks it")
	check_eq(w.milk_total, 0, "and we get nothing")


func test_shepherd_tames_a_wolf() -> void:
	var w := _empty_world()
	var shepherd := w.spawn_unit(&"shepherd", FIELD, World.PLAYER)
	var wolves := []
	for i in 2:
		wolves.append(w.spawn_companion(&"wolf", FIELD + Vector2(4.0, i * 3.0), World.WILD))
	w.order_tame([shepherd], wolves[0])
	check(_run(w, 10.0, func(): return wolves[0].owner_id == World.PLAYER), "the wolf is ours")
	check_eq(shepherd.companion, wolves[0], "and goes with the shepherd")
	w.order_tame([shepherd], wolves[1])
	check(_run(w, 10.0, func(): return wolves[1].owner_id == World.PLAYER), "so is the second")
	check_eq(shepherd.companion, wolves[0], "the shepherd keeps the first")
	check(World.can_be_taken(wolves[1]), "the second waits for somebody")


func test_gates_do_not_open_for_strays() -> void:
	var w := _empty_world()
	var gate: Wall = w._lay_wall(Library.building(&"gate"), Vector2i(20, 20), BuildingDef.Front.LEFT, World.PLAYER)
	gate.add_work(1000.0)
	var stray := w.spawn_unit(&"cow", Vector2(gate.passage()) + Vector2(0.5, 2.5), World.WILD)
	stray.walk_to(Vector2(gate.passage()) + Vector2(0.5, -2.5))
	check(Array(stray.path).all(func(p): return Iso.cell_of(p) != gate.passage()), "it goes round or stops")


# --- the two ways up ----------------------------------------------------------------

func test_head_shepherd_has_a_larger_circle_and_richer_milk() -> void:
	var w := _empty_world()
	var head := w.spawn_unit(&"head_shepherd", FIELD, World.PLAYER) as Shepherd
	var far := w.spawn_unit(&"cow", FIELD + Vector2(6.8, 0.0), World.PLAYER) as Cow
	head._think = 1e9
	_run(w, 0.5)
	check_eq(far.brain.appetite, head.def.aura_appetite, "a cow this far is still cared for")
	check(head.def.aura_radius > Library.unit(&"shepherd").aura_radius + 2.0, "much farther than with a shepherd")
	check_eq(far.brain.richness, 1.5, "and gives half as much milk again")
	w.kill_unit(head, null)
	w.spawn_unit(&"shepherd", far.grid_pos + Vector2(1.0, 0.0), World.PLAYER)
	_run(w, 0.5)
	check_eq(far.brain.richness, 1.0, "a shepherd does not change the milk")


func test_rich_milk_comes_sooner() -> void:
	var seconds: Array[float] = []
	for id in [&"shepherd", &"head_shepherd"]:
		var w := _empty_world()
		var cow := w.spawn_unit(&"cow", FIELD, World.PLAYER) as Cow
		w.spawn_unit(id, FIELD + Vector2(1.0, 0.0), World.PLAYER)
		check(_run(w, 10.0, func(): return cow.is_grazing()), "the cow eats")
		cow.brain.milk = 0.0
		var start := w.time
		_run(w, 60.0, func(): return cow.brain.milk >= 6.0)
		seconds.append(w.time - start)
	check(seconds[1] < seconds[0] * 0.8, "%.1f s with a shepherd, %.1f s with a head shepherd" % seconds)


func test_head_shepherd_calls_from_afar_and_faster() -> void:
	var seconds: Array[float] = []
	for id in [&"shepherd", &"head_shepherd"]:
		var w := _empty_world()
		var caller := w.spawn_unit(id, FIELD, World.PLAYER)
		var cow := w.spawn_unit(&"cow", FIELD + Vector2(5.5, 0.0), World.WILD)
		check_eq(w.order_tame([caller], cow), "", "%s goes" % id)
		check(_run(w, 20.0, func(): return cow.owner_id == World.PLAYER), "%s calls the cow" % id)
		seconds.append(w.time)
		if id == &"head_shepherd":
			check(caller.grid_pos.distance_to(FIELD) < 0.3, "without taking a step")
	check(seconds[1] < seconds[0] * 0.5, "%.1f s and %.1f s" % seconds)


func test_beekeeper_makes_bees_work() -> void:
	var w := _empty_world()
	var hives: Apiary = null
	for c in w.flower_meadow:
		if hives == null and w.can_place(Library.building(&"apiary"), c, BuildingDef.Front.RIGHT) == "":
			hives = w.spawn_building(&"apiary", c, BuildingDef.Front.RIGHT, World.PLAYER)
	_run(w, 0.6)
	var alone := hives.honey_per_minute()
	check(alone > 0.0, "the bees have flowers")
	var at := w.free_ground(hives.center_grid() + Vector2(3.0, 0.0))
	var keeper := w.spawn_unit(&"beekeeper", at, World.PLAYER)
	check_near(hives.honey_per_minute(), alone * 2.0, 0.001, "twice as much honey")
	w.spawn_unit(&"beekeeper", at, World.PLAYER)
	check_near(hives.honey_per_minute(), alone * 2.0, 0.001, "two of them are not better")
	var cow := w.spawn_unit(&"cow", keeper.grid_pos, World.PLAYER) as Cow
	_run(w, 0.4)
	check_eq(cow.brain.appetite, 2.0, "the cows are not forgotten")
	check(keeper.def.call_reach == Library.unit(&"shepherd").call_reach, "but calls animals like a shepherd")
	for u in w.units.duplicate():
		if u.def.id == &"beekeeper":
			w.kill_unit(u, null)
	w.spawn_unit(&"shepherd", at, World.PLAYER)
	check_near(hives.honey_per_minute(), alone, 0.001, "a shepherd does nothing for bees")


## A beekeeper goes with the herd, but the apiary stays in the circle.
func test_beekeeper_stays_near_the_bees() -> void:
	var w := _empty_world()
	var hives := w.spawn_building(&"apiary", w.flower_meadow[w.flower_meadow.size() / 2], BuildingDef.Front.RIGHT, World.PLAYER) as Apiary
	var at := w.free_ground(hives.center_grid() + Vector2(-2.5, 1.0))
	var keeper := w.spawn_unit(&"beekeeper", at, World.PLAYER) as Shepherd
	for i in 3:
		var cow := w.spawn_unit(&"cow", w.free_ground(at + Vector2(-5.0, i)), World.PLAYER) as Cow
		cow.pasture_point = cow.grid_pos
	var away := 0
	for i in 120:
		_run(w, 0.5)
		away += int(not keeper.cares_for(hives))
	check_eq(away, 0, "the apiary is always in the circle")
