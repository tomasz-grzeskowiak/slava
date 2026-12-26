extends "res://tests/test_case.gd"
## The whole first mission running headless: data, economy loop, recruitment, orders.


func test_all_definitions_load() -> void:
	for id in Library.unit_ids():
		var def := Library.unit(id)
		check(def.max_hp > 0, "%s has health" % id)
		if def.is_animal:
			for v in def.visual_ids:
				check(AnimalLibrary.has_skin(v) and AnimalLibrary.portrait(v) != null, "%s: coat %s" % [id, v])
		else:
			check(def.visual_ids.size() == def.visual_genders.size(), "%s: one gender per outfit" % id)
		for s in def.specializations:
			var spec := Library.unit(s)
			check(spec != null and spec.tier == 2, "%s: specialisation %s is a level 2 unit" % [id, s])
			check(spec != null and spec.upgrade_cost.has("honey"), "%s: promotion costs honey" % s)
		check(def.tier == 2 or def.specializations.size() in [0, 2], "%s: zero or two specialisations" % id)
	for id in Library.building_ids():
		var b := Library.building(id)
		if b.recruits.is_empty():
			check(b.slots in [0, 4], "%s: no places or four" % id)
		else:
			check_eq(b.slots, 4, "%s has four places" % id)
		check(Library.texture(b.picture(b.front)) != null, "%s texture" % id)


func test_start_state() -> void:
	var w := make_world()
	check_eq(w.bank.get_amount(&"milk"), int(w.economy.start_resources["milk"]), "start milk")
	check_eq(w.count_units(&"cow"), 3, "three cows")
	check_eq(w.count_units(&"woodcutter"), 2, "two woodcutters")
	check_eq(w._first_building(&"hunters_hut", World.PLAYER), null, "the hunters' hut has to be built")
	var barn := w._first_building(&"barn", World.PLAYER)
	check_eq(barn.slots.used(), 3, "cows hold three barn places")
	check_eq(w._first_building(&"woodcutters_hut", World.PLAYER).slots.used(), 2, "woodcutters hold two hut places")
	check(w.enemy_ai.camp() != null, "the bandit camp stands")
	for b in w.buildings:
		for c in b.footprint_cells():
			check(not w.pathfinder.is_walkable(c, World.PLAYER) or (b is Wall and b.passage() == c), "%s blocks its plot" % b.def.id)
		check(w.pathfinder.is_walkable(Iso.cell_of(b.door_point())), "%s door is walkable" % b.def.id)


func test_cows_make_milk() -> void:
	var w := make_world()
	var start := w.bank.get_amount(&"milk")
	var delivered := [0]
	w.milk_delivered.connect(func(_at, amount): delivered[0] += amount)
	for i in 120 * 30:  # two minutes at 30 ticks per second
		w.tick(1.0 / 30.0)
	check(delivered[0] >= 30, "three cows give at least 30 milk in two minutes (got %d)" % delivered[0])
	check_eq(w.bank.get_amount(&"milk"), start + delivered[0], "milk goes to the bank")
	var grazed := 0
	for y in w.map.height:
		for x in w.map.width:
			if w.grass.is_grass(Vector2i(x, y)) and w.grass.get_fraction(Vector2i(x, y)) < 0.5:
				grazed += 1
	check(grazed > 0, "cows leave grazed cells behind")


func test_recruit_woodcutter_uses_a_place() -> void:
	var w := make_world()
	var hut := w._first_building(&"woodcutters_hut", World.PLAYER)
	var price := int(Library.unit(&"woodcutter").cost["milk"])
	w.bank.spend({"milk": w.bank.get_amount(&"milk") - price - 10})  # leave milk for one recruit only
	check_eq(w.recruit(hut, &"woodcutter"), "", "recruit accepted")
	check_eq(w.bank.get_amount(&"milk"), 10, "%d milk paid" % price)
	check_eq(w.recruit(hut, &"woodcutter"), "ERR_NO_MILK", "second recruit lacks milk")
	check_eq(w.recruit(hut, &"archer"), "ERR_CANNOT_RECRUIT", "wrong building")
	for i in 7 * 30:
		w.tick(1.0 / 30.0)
	check_eq(w.count_units(&"woodcutter"), 3, "new woodcutter after 6 s")
	check_eq(hut.slots.used(), 3, "three of four places used")


func test_fifth_unit_is_refused() -> void:
	var w := make_world()
	w.bank.add(&"milk", 1000)
	var hut := w._first_building(&"woodcutters_hut", World.PLAYER)
	for i in 2:
		check_eq(w.recruit(hut, &"woodcutter"), "", "recruit %d" % (i + 3))
	check_eq(w.recruit(hut, &"woodcutter"), "ERR_NO_SLOT", "fifth is refused")


func test_group_move_reaches_targets() -> void:
	var w := make_world()
	var people: Array = []
	for u in w.units:
		if u.owner_id == World.PLAYER and not u.def.is_animal:
			people.append(u)
	check_eq(people.size(), 3, "three people")
	var target := Vector2(20.5, 20.5)
	w.order_move(people, target)
	for i in 20 * 30:
		w.tick(1.0 / 30.0)
	for u in people:
		check(not u.is_walking(), "%s arrived" % u.display_name)
		check(u.grid_pos.distance_to(target) < 2.5, "%s near target (%.2f)" % [u.display_name, u.grid_pos.distance_to(target)])
		check(w.pathfinder.is_walkable(u.grid_cell()), "%s on a walkable cell" % u.display_name)
	for i in people.size():
		for j in range(i + 1, people.size()):
			check(people[i].grid_pos.distance_to(people[j].grid_pos) > 0.4, "units do not stand on one point")


func test_cow_pasture_order() -> void:
	var w := make_world()
	var cow: Cow
	for u in w.units:
		if u is Cow:
			cow = u
			break
	var pasture := Vector2(8.5, 17.5)
	w.order_move([cow], pasture)
	for i in 40 * 30:
		w.tick(1.0 / 30.0)
		if cow.brain.state == CowBrain.State.GRAZING:
			break
	check_eq(cow.brain.state, CowBrain.State.GRAZING, "cow grazes at the new pasture")
	check(cow.grid_pos.distance_to(pasture) <= w.economy.graze_radius + 0.5, "grazes near the ordered point")


func test_pick_and_box_select() -> void:
	var w := make_world()
	var hut := w._first_building(&"woodcutters_hut", World.PLAYER)
	var woodcutter: Unit
	for u in w.units:
		if u.def.id == &"woodcutter":
			woodcutter = u
	w.tick(0.0)
	check_eq(w.pick(woodcutter.position + Vector2(0, -50)), woodcutter, "click on the body picks the unit")
	check_eq(w.pick(hut.position + Vector2(0, -80)), hut, "click on the roof picks the building")
	check_eq(w.pick(Iso.grid_to_world(Vector2(25.5, 8.5))), null, "click on empty meadow picks nothing")
	var box := Rect2(woodcutter.position - Vector2(40, 60), Vector2(80, 80))
	var picked := w.units_in_rect(box)
	check(woodcutter in picked, "box selects the woodcutter")
	for u in picked:
		check_eq(u.owner_id, World.PLAYER, "box selects only own units")


func test_cows_have_names() -> void:
	var w := make_world()
	for u in w.units:
		if u is Cow and u.owner_id == World.PLAYER:
			check(u.display_name != tr("UNIT_COW") and u.display_name != "?", "cow has its own name (%s)" % u.display_name)


func test_building_site_shows_three_steps() -> void:
	var w := make_world()
	w.bank.add(&"milk", 500)
	var barn := w.place_building(&"barn", Vector2i(18, 17), BuildingDef.Front.LEFT)
	check(barn != null, "a building site")
	var seen := []
	for i in 10:
		if seen.is_empty() or seen[-1] != barn._sprite.texture:
			seen.append(barn._sprite.texture)
		barn.add_work(barn.def.build_time * 0.1001)
	check_eq(seen, ["site_foundation", "site_walls", "site_frame"].map(func(id): return Library.texture(id)), "foundation, walls, roof")
	check(barn.constructed, "then it is ready")
	check_eq(barn._sprite.texture, Library.texture("barn_sw"), "and looks like a barn")


func test_ruins_stay_until_somebody_builds_there() -> void:
	var w := make_world()
	w.bank.add(&"milk", 500)
	var barn := w._first_building(&"barn", World.PLAYER)
	var plot := barn.cell
	w.destroy_building(barn)
	barn._process(Building.COLLAPSE + 1.0)
	check(not barn.is_queued_for_deletion(), "the ruins are still there")
	check_eq(barn._sprite.texture, Library.texture("ruins"), "and look like ruins")
	w.tick(0.1)
	check(not barn in w.buildings, "they are no building any more")
	check(w.pathfinder.is_walkable(plot), "and stand in nobody's way")
	check(w.place_building(&"barn", plot, BuildingDef.Front.LEFT) != null, "a new barn fits on the plot")
	check(barn.is_queued_for_deletion(), "and the ruins are gone")
	var second := w._first_building(&"barn", World.PLAYER)
	w.destroy_building(second)
	check(w.place_building(&"barn", plot, BuildingDef.Front.LEFT) != null, "also in the same moment")
	check(not second in w.buildings, "and nobody asks the old one to do anything again")
	var hut := w._first_building(&"woodcutters_hut", World.PLAYER)
	w.destroy_building(hut)
	hut._process(Building.RUINS_STAY + Building.COLLAPSE)
	check(hut.is_queued_for_deletion(), "without a new house they go by themselves")
	var site := w.place_building(&"barn", Vector2i(18, 17), BuildingDef.Front.LEFT)
	site.add_work(site.def.build_time * 0.5)
	w.destroy_building(site)
	site._process(Building.COLLAPSE)
	check(site.is_queued_for_deletion(), "an unfinished house leaves no ruins")
