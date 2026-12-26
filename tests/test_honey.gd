extends "res://tests/test_case.gd"
## Flower meadows, apiaries, honey and promotion, run headless on the first map.

const STEP := 1.0 / 30.0
const EAST_MEADOW := Vector2i(20, 16)  # a plot in the middle of the meadow by the river


func _run(w: World, seconds: float) -> void:
	for i in int(seconds / STEP):
		w.tick(STEP)


## A finished apiary on the east meadow, with the cows out of the way.
func _with_apiary(w: World) -> Apiary:
	for u in w.units.duplicate():
		if u is Cow:
			w.kill_unit(u, null)
	return w.spawn_building(&"apiary", EAST_MEADOW, BuildingDef.Front.LEFT, World.PLAYER)


func _first(w: World, id: StringName) -> Unit:
	return w.units.filter(func(u): return u.def.id == id and u.owner_id == World.PLAYER)[0]


func test_apiary_stands_only_on_a_flower_meadow() -> void:
	var w := make_world()
	var apiary := Library.building(&"apiary")
	var barn := Library.building(&"barn")
	var allowed := 0
	for y in w.map.height:
		for x in w.map.width:
			var at := Vector2i(x, y)
			var meadow_cells := 0
			for c in [at, at + Vector2i(1, 0), at + Vector2i(0, 1), at + Vector2i(1, 1)]:
				meadow_cells += int(w.map.is_flower_meadow(c))
			var answer := w.can_place(apiary, at, apiary.front)
			if meadow_cells < 4:
				check_eq(answer, "ERR_NEEDS_FLOWERS", "%s has %d meadow cells of 4" % [at, meadow_cells])
			else:
				check_eq(answer, w.can_place(barn, at, barn.front), "%s on the meadow follows the usual rules" % at)
				allowed += int(answer == "")
	check(allowed > 20, "there is a choice of plots (%d)" % allowed)
	check(allowed < w.map.width * w.map.height / 10, "but only on special ground (%d)" % allowed)


func test_apiary_on_plain_grass_costs_nothing() -> void:
	var w := make_world()
	var said := []
	w.message.connect(func(t): said.append(t))
	var milk := w.bank.get_amount(&"milk")
	check_eq(w.place_building(&"apiary", Vector2i(24, 9), BuildingDef.Front.LEFT), null, "refused on plain grass")
	check_eq(w.bank.get_amount(&"milk"), milk, "no milk is taken")
	check_eq(said, [tr("ERR_NEEDS_FLOWERS")], "and the player hears why")
	check(w.place_building(&"apiary", EAST_MEADOW, BuildingDef.Front.LEFT) is Apiary, "accepted on the meadow")


func test_honey_comes_from_flowers_around() -> void:
	var w := make_world()
	w.enemy_ai.time_to_raid = 1e9
	var apiary := _with_apiary(w)
	_run(w, 60.0)
	check(apiary.flowers > 8, "flowers in reach (%d)" % apiary.flowers)
	var expected := apiary.flowers * w.economy.honey_per_flower
	check_near(w.bank.get_amount(&"honey"), expected, 1.5, "honey after a minute")
	check_eq(w.honey_total, w.bank.get_amount(&"honey"), "all of it is counted")


func test_grazed_meadow_gives_no_honey() -> void:
	var w := make_world()
	w.enemy_ai.time_to_raid = 1e9
	var apiary := _with_apiary(w)
	_run(w, 1.0)
	var before := apiary.flowers
	for c in w.flowers_near(apiary.center_grid(), apiary):
		w.grass.eat(c, 1000.0)
		w.grass.refresh_level(c)
	_run(w, 1.0)
	check(before > 0, "the meadow bloomed")
	check_eq(apiary.flowers, 0, "no flowers on a grazed meadow")
	_run(w, 40.0)
	check(apiary.flowers == before, "they come back with the grass (%d of %d)" % [apiary.flowers, before])


func test_construction_site_gives_no_honey() -> void:
	var w := make_world()
	w.enemy_ai.time_to_raid = 1e9
	var site: Apiary = w.place_building(&"apiary", EAST_MEADOW, BuildingDef.Front.LEFT)
	_run(w, 20.0)
	check_eq(site.flowers, 0, "no bees before it is built")
	check_eq(w.honey_total, 0, "and no honey")


func test_two_apiaries_share_the_flowers() -> void:
	var w := make_world()
	var a := _with_apiary(w)
	var alone := w.flowers_near(a.center_grid(), a)
	var b: Apiary = w.spawn_building(&"apiary", EAST_MEADOW + Vector2i(0, 2), BuildingDef.Front.LEFT, World.PLAYER)
	var of_a := w.flowers_near(a.center_grid(), a)
	var of_b := w.flowers_near(b.center_grid(), b)
	check(not of_a.is_empty() and not of_b.is_empty(), "both have some")
	for c in of_a:
		check(not c in of_b, "%s feeds one apiary only" % c)
	check(of_a.size() + of_b.size() <= alone.size(), "a second apiary on a small meadow adds no flowers")


func test_promotion_keeps_the_person() -> void:
	for pair in [[&"woodcutter", &"axeman"], [&"woodcutter", &"carpenter"], [&"archer", &"hunter"], [&"archer", &"marksman"]]:
		var w := make_world()
		w.bank.add(&"honey", 20)
		var person := _first(w, pair[0])
		var before := [person.uid, person.display_name, person.face_id, person.gender, person.home]
		var places := person.home.slots.used() if person.home != null else 0
		person.kills = 3
		person.hp -= 10
		check_eq(w.promote(person, pair[1]), "", "%s becomes %s" % pair)
		check_eq([person.uid, person.display_name, person.face_id, person.gender, person.home], before, "the same person")
		check_eq(person.home.slots.used() if person.home != null else 0, places, "the same place")
		check_eq(person.kills, 3, "kills are kept")
		check_eq(person.def.id, pair[1], "a new trade")
		check_eq(person.visual_id, person.def.outfit_for(person.gender), "in new clothes")
		check_eq(person.hp, person.def.max_hp - 10, "a wound stays a wound")
		check_eq(w.bank.get_amount(&"honey"), 20 - int(person.def.upgrade_cost["honey"]), "honey is paid")
		check_eq(w.promote(person, pair[1]), "ERR_CANNOT_PROMOTE", "there is no third level")


func test_promotion_needs_honey_and_the_right_trade() -> void:
	var w := make_world()
	var person := _first(w, &"woodcutter")
	check_eq(w.promote(person, &"axeman"), "ERR_NO_HONEY", "not without honey")
	w.bank.add(&"honey", 50)
	check_eq(w.promote(person, &"hunter"), "ERR_CANNOT_PROMOTE", "a woodcutter does not become a hunter")
	check_eq(person.def.id, &"woodcutter", "nothing changed")
	check_eq(w.bank.get_amount(&"honey"), 50, "and nothing was paid")
