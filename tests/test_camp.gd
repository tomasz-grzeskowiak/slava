extends "res://tests/test_case.gd"
## The palisade, the gates and the watchtowers of the bandit camp: how the bandits use them and
## how our people get in.

const STEP := 1.0 / 30.0
const NORTH := Vector2(33.0, 24.5)  # outside, on the side without a gate


## No raids and nobody of ours but one archer far away. Without `guards` only the archers in the
## towers are left.
func _world(guards := false) -> World:
	var w := make_quiet_world()
	w.enemy_ai._reinforce_timer = 1e9
	w.spawn_unit(&"archer", Vector2(8.5, 30.5), World.PLAYER)
	if not guards:
		for u in w.units.duplicate():
			if u.owner_id == World.ENEMY and not u.def.is_animal and u.post == null:
				w.kill_unit(u, null)
	w.tick(STEP)
	return w


func _towers(w: World) -> Array:
	return w.buildings.filter(func(b): return b is Tower and b.owner_id == World.ENEMY)


func _walls(w: World) -> int:
	return w.buildings.filter(func(b): return b is Wall and b.owner_id == World.ENEMY and not b.dead).size()


func _army(w: World, count: int, at: Vector2) -> Array:
	var out: Array = []
	for i in count:
		out.append(w.spawn_unit([&"swordsman", &"axeman", &"shieldbearer"][i % 3], at + Vector2(i % 4 * 0.8 - 1.2, -(i / 4) * 0.8), World.PLAYER))
	return out


func _is_inside(w: World, u: Unit) -> bool:
	return Rect2(w.enemy_ai.camp().rect_grid()).grow(4.0).has_point(u.grid_pos)


func test_the_gate_is_open_for_bandits_only() -> void:
	var w := _world()
	var camp := w.enemy_ai.camp()
	var gates := w.buildings.filter(func(b): return b is Wall and b.is_gate())
	check(not gates.is_empty(), "there is a gate")
	var passage: Vector2i = gates[0].passage()
	check(not w.pathfinder.is_walkable(passage, World.PLAYER), "closed for our people and animals")
	check(w.pathfinder.is_walkable(passage, World.ENEMY) and w.pathfinder.is_foreign_wall(passage), "it is a wall of the bandits")
	var who := GridPathfinder.Who
	for kind in [who.PERSON, who.ANIMAL]:
		check(w.pathfinder.find_path(NORTH, camp.door_point(), kind).is_empty(), "no way in")
	w.pathfinder.find_path(NORTH, camp.door_point(), who.STORMER)
	check(w.pathfinder.is_foreign_wall(w.pathfinder.wall_ahead), "only through the wall")
	check(w.pathfinder.find_path(NORTH, camp.door_point(), who.PERSON).is_empty(), "the search of a stormer leaves everything closed")
	var bandit := w.spawn_unit(&"bandit", camp.door_point(), World.ENEMY)
	bandit.guard_post = Vector2(25.5, 33.5)  # beside the road outside
	bandit.ai_mode = "guard"
	var was_open := [false]
	check(run_world(w, 15.0, func():
		was_open[0] = was_open[0] or gates.any(func(g): return g.open)
		return bandit.grid_pos.distance_to(bandit.guard_post) < 1.6), "a bandit walks out")
	check(was_open[0], "and the gate opened")


func test_a_raid_leaves_through_the_gate() -> void:
	var w := _world()
	var before := _walls(w)
	var raiders := w.enemy_ai.launch_raid()
	check(run_world(w, 25.0, func(): return raiders.all(func(u): return not _is_inside(w, u))), "everybody is out")
	check_eq(_walls(w), before, "without breaking their own wall")


## They walk up to the wall, make a hole, go in and burn the camp, all after one order.
func test_an_army_storms_the_camp() -> void:
	var w := _world(true)
	var army := _army(w, 12, NORTH)
	var camp := w.enemy_ai.camp()
	var before := _walls(w)
	w.order_attack(army, camp)
	check(run_world(w, 40.0, func(): return _walls(w) < before), "they break the palisade")
	check(run_world(w, 40.0, func(): return army.any(func(u): return not u.dead and _is_inside(w, u))), "go in")
	check(before - _walls(w) <= 3, "through a small hole (%d pieces)" % (before - _walls(w)))
	check(run_world(w, 120.0, func(): return camp.dead), "and burn the camp")
	run_world(w, 1.0)
	check(w.finished and w.won, "which wins the mission")
	check(army.filter(func(u): return not u.dead).size() >= 8, "with few losses (%d of 12 are left)" % army.filter(func(u): return not u.dead).size())


func test_nobody_storms_the_camp_without_an_order() -> void:
	var w := _world(true)
	for u in w.units.duplicate():
		if u.post != null:
			u.def = u.def.duplicate()
			u.def.attack_range = 0.1  # the towers keep quiet
	for u in w.units:
		if u.owner_id == World.ENEMY and not u.def.is_animal and u.post == null:
			u._think = 1e9
	var before := _walls(w)
	var warrior := w.spawn_unit(&"warrior", NORTH, World.PLAYER)
	check(w.units.any(func(u): return u.owner_id == World.ENEMY and not u.def.is_animal and u.grid_pos.distance_to(NORTH) < warrior.sight() + 3.0), "bandits are near")
	run_world(w, 8.0)
	check_eq(_walls(w), before, "the wall stands")
	check_eq(warrior.order, Unit.Order.NONE, "the warrior waits")
	check(warrior.grid_pos.distance_to(NORTH) < 0.5, "where they were")


func test_archers_in_the_towers_shoot_until_the_tower_falls() -> void:
	var w := _world()
	var tower: Tower = _towers(w)[0]
	var archer := tower.guest
	check(archer != null and archer.post == tower, "an archer stands up there")
	var outside := tower.center_grid() + Vector2(-6.0, 0.0)
	var target := w.spawn_unit(&"shieldbearer", w.free_ground(outside), World.PLAYER)
	target._think = 1e9
	target.def = target.def.duplicate()
	target.def.damage = 0  # stands still
	check(run_world(w, 8.0, func(): return target.hp < target.def.max_hp), "and shoots over the palisade")
	archer.take_damage(10, target)
	check_eq([archer.hp, tower.hp], [archer.def.max_hp, tower.def.max_hp - 10], "a hit goes to the tower")
	var near := w.enemy_ai.guards_alive()
	tower.take_damage(10000, null)
	run_world(w, 0.2)
	check(not archer.dead and archer.post == null, "when it falls, the archer is on the ground")
	check(w.pathfinder.is_walkable(archer.grid_cell()) and _is_inside(w, archer), "inside")
	check_eq(w.enemy_ai.guards_alive(), near, "and is not one of the three guards")


## Two towers shoot at the same person: that person does not run from one to the other.
func test_towers_do_not_confuse_people() -> void:
	var w := _world()
	var towers := _towers(w)
	var army := _army(w, 4, Vector2(26.0, 33.5))
	for u: Unit in army:
		u.hp = 100000
	w.order_attack(army, towers[0])
	check(run_world(w, 90.0, func(): return towers[0].dead), "the first tower falls")
	check_eq(towers[1].hp, towers[1].def.max_hp, "before anybody touches the second")
	check(run_world(w, 60.0, func(): return towers[1].dead or army.all(func(u): return u.order == Unit.Order.NONE)), "then they defend themselves or wait")


## Everybody else gets in through the hole, too.
func test_a_hole_opens_the_camp() -> void:
	var w := _world()
	var camp := w.enemy_ai.camp()
	var person := w.spawn_unit(&"archer", NORTH, World.PLAYER)
	person.def = person.def.duplicate()
	person.def.damage = 0
	person.command_move(camp.door_point())
	check_eq(person.order, Unit.Order.MOVE, "an order to go into the closed camp")
	run_world(w, 10.0, func(): return person.order == Unit.Order.NONE)
	check(not _is_inside(w, person) and person.grid_pos.y > 25.4, "ends at the wall")
	w.destroy_building(w.walls[Vector2i(33, 27)])
	run_world(w, 0.1)
	check(w.pathfinder.connected(Iso.cell_of(NORTH), Iso.cell_of(camp.door_point())), "a hole joins inside and outside")
	person.command_move(Vector2(33.5, 28.5))
	check(run_world(w, 10.0, func(): return _is_inside(w, person)), "now the way is free")


func test_lightning_makes_a_wide_hole() -> void:
	var w := _world()
	var before := _walls(w)
	var priest := w.spawn_unit(&"priest", NORTH, World.PLAYER)
	w.order_attack([priest], w.walls[Vector2i(33, 27)])
	check(run_world(w, 20.0, func(): return _walls(w) < before), "stakes fall")
	check(before - _walls(w) >= 2, "several at once (%d)" % (before - _walls(w)))


func test_the_panel_tells_whose_wall_it_is() -> void:
	var w := _world()
	var known := {}
	for b in w.buildings:
		if b.owner_id != World.ENEMY or known.has(b.def.id):
			continue
		known[b.def.id] = true
		if b.def.buildable:
			check(b.role_text() != b.def.role_key + "_ENEMY" and b.role_text() != tr(b.def.role_key), "%s of the bandits has its own text" % b.def.id)
			check(b.status_text().begins_with(b.role_text()), "which the panel shows")
	check_eq(known.size(), 4, "camp, palisade, gate and watchtower")
	w.clear_away(Vector2i(28, 27), Vector2i(36, 27))
	w.demolish(_towers(w)[0])
	check_eq([_walls(w) > 0, _towers(w).size()], [true, 2], "and nobody of ours can take them away with a click")


## From the village to the camp: the quick ones must not arrive alone.
func test_an_army_arrives_together() -> void:
	var w := World.new()
	w.auto_tick = false
	add_node(w)
	w.load_map("res://data/maps/map_01.json", 5)
	w.enemy_ai.time_to_raid = 1e9
	var camp := w.enemy_ai.camp()
	var home := w._first_building(&"barn", World.PLAYER).door_point()
	var army: Array = []
	for i in 8:
		army.append(w.spawn_unit([&"spearman", &"shieldbearer", &"archer", &"swordsman"][i % 4], w.free_ground(home + Vector2(i % 4, i / 4)), World.PLAYER))
	var quick: Unit = army[0]
	quick.def = quick.def.duplicate()
	quick.def.speed *= 1.3
	w.order_attack(army, camp)
	var far := func(u: Unit) -> float: return w.gap(u, camp)
	run_world(w, 90.0, func(): return army.map(far).min() < March.NEAR + 2.0)
	var spread: float = army.map(far).max() - army.map(far).min()
	check(army.map(far).min() < March.NEAR + 2.0, "they are nearly there")
	check(spread < 6.0, "and close together (%.1f cells)" % spread)
	check(quick.march != null, "the quick one waits for the others")
	quick.take_damage(1, null)
	w.order_move([army[1]], home)
	check(army[1].march == null, "a new order ends it")
	run_world(w, 20.0)
	check(army[2].march == null, "and so does the fight")
