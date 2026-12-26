extends "res://tests/test_case.gd"
## Palisade, gate and watchtower.

const STEP := 1.0 / 30.0
const RIGHT := BuildingDef.Front.RIGHT
const LEFT := BuildingDef.Front.LEFT
const PEN := Rect2i(18, 17, 5, 5)  # free ground without roads


func _run(w: World, seconds: float, until := Callable()) -> bool:
	for i in int(seconds / STEP):
		w.tick(STEP)
		if until.is_valid() and until.call():
			return true
	return false


func _quiet(w: World) -> void:
	w.enemy_ai.time_to_raid = INF
	w.enemy_ai._reinforce_timer = INF
	w.bank.add(&"milk", 1000)


func _woodcutters(w: World) -> Array:
	return w.units.filter(func(u): return u.def.id == &"woodcutter" and u.owner_id == World.PLAYER)


## Cells under walls of the village.
func _ours(w: World) -> Array:
	return w.walls.keys().filter(func(c): return w.walls[c].owner_id == World.PLAYER)


## Cells along the edge of a rectangle, in order.
func _ring(r: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for x in r.size.x:
		out.append(r.position + Vector2i(x, 0))
	for y in range(1, r.size.y):
		out.append(r.position + Vector2i(r.size.x - 1, y))
	for x in range(r.size.x - 2, -1, -1):
		out.append(r.position + Vector2i(x, r.size.y - 1))
	for y in range(r.size.y - 2, 0, -1):
		out.append(r.position + Vector2i(0, y))
	return out


func _wall_around(w: World, r: Rect2i) -> void:
	for c in _ring(r):
		w.spawn_building(&"palisade", c, RIGHT, World.PLAYER)


func _tower(w: World, origin: Vector2i) -> Tower:
	var def := Library.building(&"watchtower")
	for c in def.front_cells(origin, def.front):
		w.lay_road(c)
	return w.spawn_building(&"watchtower", origin, def.front, World.PLAYER)


# --- palisade -------------------------------------------------------------------------

func test_palisade_plan_has_a_gate_on_the_road() -> void:
	var w := make_world()
	_quiet(w)
	var cells := w.road_line(Vector2i(10, 20), Vector2i(20, 20))  # across the road at x = 15
	var plan := w.plan_wall(cells)
	var gates := plan.filter(func(p): return p[0] == &"gate")
	check_eq(gates.size(), 1, "one gate")
	check_eq(gates[0].slice(1), [Vector2i(14, 20), LEFT], "it stands over the road and lies along the wall")
	check_eq(plan.size(), 1 + 8, "the other eight cells get stakes")
	var milk := w.bank.get_amount(&"milk")
	check_eq(w.place_wall(plan).size(), 9, "everything is laid out")
	check_eq(w.bank.get_amount(&"milk"), milk - w.wall_price(plan), "and paid")
	check(w.plan_wall(cells).is_empty(), "the same line again brings nothing new")
	check(w.map.is_road(Vector2i(15, 20)), "the road under the gate stays")


func test_palisade_plan_leaves_out_what_does_not_fit() -> void:
	var w := make_world()
	_quiet(w)
	var barn := w._first_building(&"barn", World.PLAYER).cell
	var plan := w.plan_wall(w.road_line(barn + Vector2i(-3, 0), barn + Vector2i(4, 0)))
	check(not plan.is_empty(), "there is room next to the barn")
	check(plan.all(func(p): return not w._first_building(&"barn", World.PLAYER).occupies(p[1])), "but not in it")
	var along: Array[Vector2i] = []
	for y in range(16, 24):
		along.append(Vector2i(15, y))
	check(w.plan_wall(along).is_empty(), "a palisade along a road does not block it")


## A road may run between trees that leave no room for the ends of a gate.
func test_gate_closes_a_narrow_pass() -> void:
	var w := make_world()
	_quiet(w)
	w.bank.add(&"milk", 500)
	var cells := w.road_line(Vector2i(17, 22), Vector2i(25, 22))  # trees, two cells of road, trees
	for c in cells:
		if c.x in [21, 22]:
			w.lay_road(c)
		else:
			w.map.terrain[c.y * w.map.width + c.x] = MapData.Terrain.THICKET
			w.pathfinder.set_blocked(c, true)
	var gates := w.plan_wall(cells).filter(func(p): return p[0] == &"gate")
	check_eq(gates.size(), 1, "a gate fits there")
	var road := cells.filter(w.map.is_road)
	var trees := cells.filter(w.map.is_blocked)
	check(road.size() == 2 and trees.size() >= 2, "the pass is two cells wide")
	var gate := w.place_wall(gates)[0]
	gate.add_work(1000.0)
	check_eq(road.filter(w.pathfinder.is_wall).size(), 2, "the whole road is closed")
	w.demolish(gate)
	check(road.all(w.pathfinder.is_walkable), "the road is open again")
	check(not trees.any(w.pathfinder.is_walkable), "and the trees are still trees")


func test_a_fallen_building_goes_away_with_its_shadow() -> void:
	var w := make_quiet_world()
	var shadows := w.shades.get_child_count()
	var fallen: Array[Building] = [
		w.spawn_building(&"palisade", Vector2i(20, 20), LEFT, World.PLAYER),
		w.spawn_building(&"gate", Vector2i(24, 20), LEFT, World.PLAYER), _tower(w, Vector2i(20, 24))]
	check_eq(w.shades.get_child_count(), shadows + 3, "each of them has a shadow")
	for b in fallen:
		w.destroy_building(b)
		b._process(0.5)
		check(b._shadow().modulate.a <= 1.0 and not b.is_queued_for_deletion(), "%s falls" % b.def.id)
		b._process(60.0)
		check(b.is_queued_for_deletion(), "%s is gone after a while" % b.def.id)


func test_palisade_stops_when_the_milk_ends() -> void:
	var w := make_world()
	w.bank.spend({"milk": w.bank.get_amount(&"milk")})
	w.bank.add(&"milk", 10)
	var plan := w.plan_wall(w.road_line(Vector2i(20, 20), Vector2i(26, 20)))
	check_eq(w.place_wall(plan).size(), 3, "three pieces for 10 milk")
	check_eq(w.bank.get_amount(&"milk"), 1, "the rest stays")


func test_woodcutters_build_a_palisade_piece_by_piece() -> void:
	var w := make_world()
	_quiet(w)
	var cells := w.road_line(Vector2i(20, 20), Vector2i(26, 20))
	var sites := w.place_wall(w.plan_wall(cells))
	check(cells.all(w.pathfinder.is_walkable), "a construction site does not stop anybody yet")
	w.order_build(w.units, sites[0])
	var people := _woodcutters(w)
	check(people[0].target != people[1].target, "each of them takes another piece")
	check(_run(w, 60.0, func(): return sites.all(func(b): return b.constructed)), "the whole palisade stands after one order")
	check(not cells.any(w.pathfinder.is_walkable), "and nobody walks through it")
	_run(w, 1.0)
	check(people.all(func(u): return u.order == Unit.Order.NONE), "then the work is over")
	check(w.units.all(func(u): return u.post != null or w.pathfinder.is_walkable(u.grid_cell())), "nobody is stuck in the wall")


func test_gate_lets_only_our_people_through() -> void:
	var w := make_world()
	_quiet(w)
	_wall_around(w, PEN)
	var inside := Vector2(PEN.get_center()) + Vector2(0.5, 0.5)
	var outside := inside + Vector2(0.0, 5.0)
	var who := GridPathfinder.Who
	check(w.pathfinder.find_path(outside, inside, who.PERSON).is_empty(), "a closed ring keeps people out")
	check(not w.pathfinder.connected(Iso.cell_of(outside), Iso.cell_of(inside)), "the areas are not connected")
	var gate: Wall = w._lay_wall(Library.building(&"gate"), Vector2i(PEN.position.x + 1, PEN.end.y - 1), LEFT, World.PLAYER)
	gate.add_work(1000.0)
	check_eq(gate.passage(), Vector2i(PEN.position.x + 2, PEN.end.y - 1), "the passage is in the middle")
	check_eq(_ours(w).size(), _ring(PEN).size(), "the gate took the place of three cells of stakes")
	for kind in [who.PERSON, who.ANIMAL]:
		var path := w.pathfinder.find_path(outside, inside, kind)
		check(not path.is_empty(), "people and cows walk in through the gate")
	check(w.pathfinder.connected(Iso.cell_of(outside), Iso.cell_of(inside)), "the areas are connected now")
	w.pathfinder.find_path(outside, inside, who.STORMER, World.ENEMY)
	check(w.pathfinder.wall_ahead != GrassField.NONE, "a bandit has to break something")
	var u := w.spawn_unit(&"archer", outside, World.PLAYER)
	u.command_move(inside)
	var was_open := [false]
	_run(w, 8.0, func():
		was_open[0] = was_open[0] or gate.open
		return u.order == Unit.Order.NONE)
	check(PEN.has_point(u.grid_cell()), "the archer is inside")
	check(was_open[0], "the gate opened")
	_run(w, 2.0)
	u.command_move(inside + Vector2(0.0, -1.0))
	_run(w, 3.0)
	check(not gate.open, "and closed behind them")


func test_bandits_break_through() -> void:
	var w := make_world()
	_quiet(w)
	_wall_around(w, PEN)
	var inside := Vector2(PEN.get_center()) + Vector2(0.5, 0.5)
	w.spawn_unit(&"cow", inside, World.PLAYER)
	var bandit := w.spawn_unit(&"bandit", inside + Vector2(0.0, 4.0), World.ENEMY)
	bandit.ai_mode = "raid"
	var count := w.walls.size()
	check(_run(w, 5.0, func(): return bandit.target is Wall and bandit.swing_time >= 0.0), "the bandit hits the palisade")
	var piece: Wall = bandit.target
	var archer := w.spawn_unit(&"archer", inside + Vector2(1.0, 0.0), World.PLAYER)
	bandit.hp = 1000
	_run(w, 6.0)
	check(bandit.target == piece or not World.alive(piece), "arrows from behind the wall do not draw the bandit off")
	check(_run(w, 60.0, func(): return not World.alive(archer)), "and gets to those behind it in the end")
	check_eq(w.walls.size(), count - 1, "through one hole")


func test_bandits_walk_round_a_short_wall() -> void:
	var w := make_world()
	_quiet(w)
	for x in range(20, 26):
		w.spawn_building(&"palisade", Vector2i(x, 21), RIGHT, World.PLAYER)
	w.pathfinder.find_path(Vector2(23.5, 25.5), Vector2(23.5, 19.5), GridPathfinder.Who.STORMER, World.ENEMY)
	check_eq(w.pathfinder.wall_ahead, GrassField.NONE, "a few steps aside are quicker than breaking it")


func test_cow_behind_a_palisade_eats_what_it_can_reach() -> void:
	var w := make_world()
	_quiet(w)
	for u in w.units:
		if u.def.is_animal:
			w.kill_unit(u, null)
	var pen := Rect2i(17, 7, 7, 7)
	for c in _ring(pen):
		if w.pathfinder.is_walkable(c):
			w.spawn_building(&"palisade", c, RIGHT, World.PLAYER)
	var cow: Cow = w.spawn_unit(&"cow", Vector2(20.5, 10.5), World.PLAYER, w._first_building(&"barn", World.PLAYER))
	cow.pasture_point = Vector2(26.5, 10.5)  # on the other side
	_run(w, 40.0)
	check(cow.brain.milk > 0.5, "it finds grass inside (%.1f)" % cow.brain.milk)


func test_taking_a_palisade_away() -> void:
	var w := make_world()
	_quiet(w)
	var at := Vector2i(24, 21)
	var milk := w.bank.get_amount(&"milk")
	var site: Wall = w.place_building(&"palisade", at, RIGHT)
	w.demolish(site)
	check_eq(w.bank.get_amount(&"milk"), milk, "an unfinished piece gives the milk back")
	var piece: Wall = w.spawn_building(&"palisade", at, RIGHT, World.PLAYER)
	w.demolish(piece)
	check_eq(w.bank.get_amount(&"milk"), milk + int(Library.building(&"palisade").cost["milk"]) / 2, "half of it for a finished one")
	check(w.pathfinder.is_walkable(at) and _ours(w).is_empty(), "the way is free again")
	_run(w, 0.1)
	check(not piece in w.buildings, "it is gone")


func test_nothing_else_is_built_on_a_palisade() -> void:
	var w := make_world()
	_quiet(w)
	var at := Vector2i(24, 21)
	w.place_building(&"palisade", at, RIGHT)
	check(not w.can_road(at), "no road")
	check(not w.can_trap(Iso.cell_center(at)), "no trap")
	check_eq(w.can_place(Library.building(&"barn"), at, LEFT), "ERR_CANNOT_PLACE", "no barn")
	check_eq(w.can_place(Library.building(&"palisade"), at, RIGHT), "ERR_CANNOT_PLACE", "no second palisade")


# --- watchtower -----------------------------------------------------------------------

func test_tower_needs_a_road_at_the_ladder() -> void:
	var w := make_world()
	_quiet(w)
	var def := Library.building(&"watchtower")
	check_eq(w.can_place(def, Vector2i(24, 20), def.front), "ERR_NEEDS_ROAD", "like every house")
	check(place_by_road(w, &"watchtower", Vector2i(24, 20)) is Tower, "with a road it can stand")


func test_archer_climbs_the_tower() -> void:
	var w := make_world()
	_quiet(w)
	var tower := _tower(w, Vector2i(24, 20))
	var archer := w.spawn_unit(&"archer", Vector2(21.5, 23.5), World.PLAYER)
	var cutter := w.spawn_unit(&"woodcutter", Vector2(23.5, 23.5), World.PLAYER)
	w.order_enter([cutter, archer], tower)
	check_eq([cutter.order, archer.order], [Unit.Order.NONE, Unit.Order.ENTER], "the archer goes, though the woodcutter is nearer")
	check(_run(w, 10.0, func(): return archer.post == tower), "the archer is in the tower")
	check_eq(tower.guest, archer, "the tower knows it")
	check_near(archer.reach(), archer.def.attack_range + tower.def.garrison_range, 0.001, "shoots farther")
	check_eq(archer.sight(), archer.def.sight + tower.def.garrison_sight, "sees farther")
	check(archer.position.y > tower.position.y and archer.position.y < tower.position.y + tower._front_layer.position.y, "is drawn between the two layers of the tower")
	w.order_enter([cutter], tower)
	check_eq(cutter.order, Unit.Order.NONE, "there is room for one")
	check(not archer in w.units_in_rect(Rect2(archer.position - Vector2(300, 500), Vector2(600, 700))), "a box around the tower does not pick the archer")
	archer.command_move(Vector2(20.5, 23.5))
	check(archer.post == null and tower.guest == null, "an order brings the archer down")
	_run(w, 6.0)
	check(archer.grid_pos.distance_to(Vector2(20.5, 23.5)) < 0.1, "and on the way")


func test_nobody_reaches_the_archer_in_the_tower() -> void:
	var w := make_world()
	_quiet(w)
	var tower := _tower(w, Vector2i(24, 20))
	var archer := w.spawn_unit(&"archer", Vector2(24.5, 23.0), World.PLAYER)
	w.enter_tower(archer, tower)
	var bandit := w.spawn_unit(&"bandit", Vector2(25.0, 27.5), World.ENEMY)
	bandit.ai_mode = "raid"
	bandit.hp = 1000
	check(w.nearest_enemy(bandit, 100.0) != archer, "bandits do not see a target up there")
	check(_run(w, 3.0, func(): return bandit.hp < 1000), "the archer shoots first, from more than 5 cells")
	check(_run(w, 15.0, func(): return tower.hp < tower.def.max_hp), "the bandit goes for the tower")
	check_eq(archer.hp, archer.def.max_hp, "the archer is unhurt")
	check_eq(archer.post, tower, "and stays there")
	tower.take_damage(10000, bandit)
	check(archer.post == null and not archer.dead, "when the tower falls, the archer is on the ground")
	_run(w, 0.2)
	check(w.pathfinder.is_walkable(archer.grid_cell()), "on a free cell")


func test_order_against_a_far_enemy_brings_the_archer_down() -> void:
	var w := make_world()
	_quiet(w)
	var tower := _tower(w, Vector2i(24, 20))
	var archer := w.spawn_unit(&"archer", Vector2(24.5, 23.0), World.PLAYER)
	w.enter_tower(archer, tower)
	_run(w, 1.0)
	check_eq(archer.post, tower, "with nobody near the archer stays")
	archer.attack(w.enemy_ai.camp())
	_run(w, 0.5)
	check_eq(archer.post, null, "an order to attack the camp is an order to go there")


# --- settings of a gate ------------------------------------------------------------------

## A closed pen with a gate in its lower side; returns the gate.
func _pen_with_gate(w: World) -> Wall:
	for c in _ring(PEN):
		w._lay_wall(Library.building(&"palisade"), c, RIGHT, World.PLAYER).add_work(1000.0)
	var gate: Wall = w._lay_wall(Library.building(&"gate"), Vector2i(PEN.position.x + 1, PEN.end.y - 1), LEFT, World.PLAYER)
	gate.add_work(1000.0)
	return gate


func test_gate_can_stay_open_or_shut() -> void:
	var w := make_quiet_world()
	var gate := _pen_with_gate(w)
	var inside := Vector2(PEN.get_center()) + Vector2(0.5, 0.5)
	var outside := Vector2(gate.passage()) + Vector2(0.5, 3.5)
	var Who := GridPathfinder.Who
	var walks := func(who): return not w.pathfinder.find_path(outside, inside, who, World.ENEMY if who == Who.STORMER else World.PLAYER).is_empty() and w.pathfinder.wall_ahead == GrassField.NONE
	check(walks.call(Who.PERSON) and walks.call(Who.ANIMAL) and not walks.call(Who.STORMER), "automatic: ours only")
	w.set_gate(gate, Wall.Mode.OPEN)
	w.tick(0.3)
	check(gate.open, "it stands open with nobody near")
	check(walks.call(Who.PERSON) and walks.call(Who.ANIMAL) and walks.call(Who.STORMER), "open: everybody")
	var raider := w.spawn_unit(&"bandit", outside, World.ENEMY)
	raider.command_move(inside)
	check(run_world(w, 8.0, func(): return raider.grid_pos.distance_to(inside) < 0.5), "a bandit walks in")
	w.kill_unit(raider, null)
	w.set_gate(gate, Wall.Mode.SHUT)
	w.tick(0.3)
	check(not gate.open, "it is shut")
	check(not walks.call(Who.PERSON) and not walks.call(Who.ANIMAL) and not walks.call(Who.STORMER), "shut: nobody")
	var woodcutter := w.spawn_unit(&"woodcutter", outside, World.PLAYER)
	var said := []
	w.message.connect(func(text): said.append(text))
	w.order_move([woodcutter], inside)
	run_world(w, 3.0)
	check(woodcutter.grid_pos.distance_to(outside) < 1.0, "our people stay outside too")
	check(tr("ERR_NO_WAY") in said, "and the player hears why")
	w.set_gate(gate, Wall.Mode.AUTO)
	w.order_move([woodcutter], inside)
	check(run_world(w, 8.0, func(): return woodcutter.grid_pos.distance_to(inside) < 0.5), "automatic again: they walk in")


func test_shutting_a_gate_stops_those_on_the_way() -> void:
	var w := make_quiet_world()
	var gate := _pen_with_gate(w)
	var inside := Vector2(PEN.get_center()) + Vector2(0.5, 0.5)
	var under := w.spawn_unit(&"woodcutter", Iso.cell_center(gate.passage()), World.PLAYER)
	var walker := w.spawn_unit(&"archer", Vector2(gate.passage()) + Vector2(0.5, 4.5), World.PLAYER)
	walker.command_move(inside)
	run_world(w, 0.3)
	w.set_gate(gate, Wall.Mode.SHUT)
	run_world(w, 4.0)
	check(not gate.occupies(under.grid_cell()), "whoever stood in the gate stepped aside")
	check(not PEN.has_point(walker.grid_cell()), "whoever was on the way stays outside")


func test_gate_setting_survives_the_building_of_it() -> void:
	var w := make_quiet_world()
	var gate: Wall = w._lay_wall(Library.building(&"gate"), Vector2i(20, 20), LEFT, World.PLAYER)
	w.set_gate(gate, Wall.Mode.SHUT)
	check(w.pathfinder.is_walkable(gate.passage()), "a site stops nobody")
	gate.add_work(1000.0)
	check(not w.pathfinder.is_walkable(gate.passage()), "ready, it is shut at once")
