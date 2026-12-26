extends "res://tests/test_case.gd"
## Several villages on one map.

const SMALL := "res://data/maps/meadow_01.json"
const RIVAL := World.FIRST_RIVAL


func _skirmish(path := SMALL, rivals: Array = [MatchSetup.Level.EASY], bandits := false) -> World:
	var w := World.new()
	w.auto_tick = false
	add_node(w)
	w.start(MatchSetup.skirmish(path, rivals, bandits))
	for v: Village in w.villages.values():
		v.mind = null  # these tests give the orders themselves
	return w


func test_every_village_starts_the_same() -> void:
	for path in Array(MapMenu.maps()) + [SMALL]:
		var count: int = mini(3, MapData.load_file(path).starts.size() - 1)
		var w := World.new()
		w.auto_tick = false
		add_node(w)
		w.start(MatchSetup.skirmish(path, [0, 0, 0].slice(0, count)))
		var id: String = path.get_file()
		for v: Village in w.villages.values():
			var houses := w.buildings.filter(func(b): return b.owner_id == v.side and World.is_house(b))
			check_eq(houses.map(func(b): return String(b.def.id)), ["barn", "woodcutters_hut"], "%s: houses of %d" % [id, v.side])
			check_eq([w.count_units(&"cow", v.side), w.count_units(&"woodcutter", v.side), w.count_units(&"archer", v.side)], [3, 2, 1], "%s: people of %d" % [id, v.side])
			check(houses.all(func(b): return b.center_grid().distance_to(w.map.starts[w.setup.seats[World.VILLAGES.find(v.side)]["start"]]) < 12.0), "%s: near the place chosen for it" % id)
			check_eq(v.bank.get_amount(&"milk"), int(w.economy.start_resources["milk"]), "%s: milk" % id)
			check(w.pathfinder.connected(Iso.cell_of(houses[0].door_point()), Iso.cell_of(w._first_building(&"barn", World.PLAYER).door_point()), v.side), "%s: a way between the villages" % id)
			check(w.pathfinder.connected(w.pathfinder.nearest_walkable(Iso.cell_of(v.start)), houses[1].door_cell(), v.side), "%s: people of %d can come home" % [id, v.side])
			check(not w.herd_of(houses[0].center_grid(), 12.0, false, v.side).is_empty(), "%s: a herd" % id)
		check(w.enemy_ai.camp() == null and not w.units.any(func(u): return u.owner_id == World.ENEMY), "%s: no bandits" % id)
		check(w.units.all(func(u): return w.pathfinder.is_walkable(u.grid_cell())), "%s: nobody stands in a wall" % id)
		for n in _nodes:
			n.free()
		_nodes.clear()


func test_villages_do_not_share() -> void:
	var w := _skirmish()
	w.village(RIVAL).bank.add(&"milk", 500)
	var ours := w.bank.get_amount(&"milk")
	var barn := w._first_building(&"barn", RIVAL)
	check_eq(w.recruit(barn, &"cow"), "", "the rival buys a cow")
	check_eq(w.bank.get_amount(&"milk"), ours, "not with our milk")
	var cow: Cow = w.units.filter(func(u): return u is Cow and u.owner_id == RIVAL)[0]
	w.deliver_milk(cow, 10)
	check_eq(w.milk_total, 0, "their milk is not ours")
	check_eq(w.village(RIVAL).milk_total, 10, "it is theirs")
	w.plan_road([Vector2i(30, 30)], RIVAL)
	check(w.road_plan.is_empty() and not w.village(RIVAL).road_plan.is_empty(), "their road plan is not ours")


func test_villages_fight() -> void:
	var w := _skirmish()
	var ours := w.spawn_unit(&"warrior", Vector2(24.5, 20.5), World.PLAYER)
	var theirs := w.spawn_unit(&"warrior", Vector2(26.5, 20.5), RIVAL)
	check(w.is_foe(World.PLAYER, theirs) and w.is_foe(RIVAL, ours), "they are enemies")
	check(run_world(w, 5.0, func(): return ours.order == Unit.Order.ATTACK and theirs.order == Unit.Order.ATTACK), "both fight without being told")
	var cow: Cow = w.units.filter(func(u): return u is Cow and u.owner_id == RIVAL)[0]
	check(not w.is_foe(World.PLAYER, cow), "nobody attacks a cow without an order")
	check(w.can_be_tamed(cow, World.PLAYER) and not w.can_be_tamed(cow, RIVAL), "but a shepherd may take it")


func test_allies_do_not_fight() -> void:
	var w := _skirmish()
	w.teams[RIVAL] = w.teams[World.PLAYER]
	var ours := w.spawn_unit(&"warrior", Vector2(24.5, 20.5), World.PLAYER)
	var theirs := w.spawn_unit(&"warrior", Vector2(26.5, 20.5), RIVAL)
	run_world(w, 2.0)
	check(ours.order == Unit.Order.NONE and theirs.order == Unit.Order.NONE, "they stand in peace")
	check(w.finished and w.won, "one team is left, so the game is over")


func test_a_gate_opens_only_for_its_village() -> void:
	var w := _skirmish()
	var pen := Rect2i(18, 17, 5, 5)
	for y in pen.size.y:
		for x in pen.size.x:
			if x in [0, 4] or y in [0, 4]:
				w._lay_wall(Library.building(&"palisade"), pen.position + Vector2i(x, y), BuildingDef.Front.RIGHT, RIVAL).add_work(1000.0)
	var gate: Wall = w._lay_wall(Library.building(&"gate"), Vector2i(19, 21), BuildingDef.Front.LEFT, RIVAL)
	gate.add_work(1000.0)
	var inside := Vector2(20.5, 19.5)
	var outside := Vector2(20.5, 24.5)
	var who := GridPathfinder.Who
	check(not w.pathfinder.find_path(outside, inside, who.PERSON, RIVAL).is_empty(), "their people walk in")
	check(w.pathfinder.connected(Iso.cell_of(outside), Iso.cell_of(inside), RIVAL), "for them inside and outside are one")
	check(w.pathfinder.find_path(outside, inside, who.PERSON, World.PLAYER).is_empty(), "ours do not")
	check(not w.pathfinder.connected(Iso.cell_of(outside), Iso.cell_of(inside), World.PLAYER), "for us it is closed")
	w.pathfinder.find_path(outside, inside, who.STORMER, World.PLAYER)
	check(w.walls.has(w.pathfinder.wall_ahead), "we have to break something")
	w.teams[World.PLAYER] = w.teams[RIVAL]
	check(not w.pathfinder.find_path(outside, inside, who.PERSON, World.PLAYER).is_empty(), "an ally walks in")


func test_a_village_falls_with_its_last_house() -> void:
	var w := _skirmish(MapMenu.maps()[0], [0, 0])
	var other := RIVAL + 1
	var fell := []
	w.village_fell.connect(func(side): fell.append(side))
	var over := []
	w.game_over.connect(func(victory): over.append(victory))
	for b in w.buildings.duplicate():
		if b.owner_id == RIVAL:
			w.destroy_building(b)
	run_world(w, 1.0)
	check_eq(fell, [RIVAL], "the first rival is out")
	check(not w.finished, "the second one is not")
	check(not w.units.any(func(u): return u.owner_id == RIVAL), "their people are gone")
	check(w.units.filter(func(u): return u is Cow and u.owner_id == World.WILD).size() >= 3, "their cows run wild")
	for b in w.buildings.duplicate():
		if b.owner_id == other:
			w.destroy_building(b)
	run_world(w, 1.0)
	check_eq(over, [true], "we have won")
	# The numbers on the screen would break when the pictures of these people have faded away.
	check(not w.units.any(func(u): return u.dead), "those who left with the last house are off the list")


func test_the_same_start_gives_the_same_game() -> void:
	var states := []
	for i in 2:
		var w := _skirmish(MapMenu.maps()[0], [0], true)
		w.order_attack(w.units.filter(func(u): return u.owner_id == World.PLAYER), w._first_building(&"barn", RIVAL))
		run_world(w, 40.0)
		states.append(w.units.map(func(u): return [u.uid, u.grid_pos, u.hp]))
	check_eq(states[0], states[1], "two games with the same orders")
