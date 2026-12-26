extends "res://tests/test_case.gd"
## Animals: their pictures and motions, the coats of cows, companions that walk, the shepherd.


func test_every_coat_has_all_motions() -> void:
	check_eq(AnimalLibrary.skins_of("cow").size(), 9, "nine coats")
	for skin: String in AnimalLibrary.skins():
		var entry: Dictionary = AnimalLibrary._entries[skin]
		var frames := 0
		for clip: String in AnimalLibrary._species[entry["species"]]:
			frames += AnimalLibrary.frames(entry["species"], clip) * 8
		var rects: Array = entry["rects"]
		check_eq(rects.size(), frames * AnimalLibrary.RECT, "%s: a place for every frame" % skin)
		var size: Array = entry["size"]
		for i in range(0, rects.size(), AnimalLibrary.RECT):
			if rects[i] < 1 or rects[i + 1] < 1 or rects[i] + rects[i + 2] >= size[0] or rects[i + 1] + rects[i + 3] >= size[1]:
				check(false, "%s: frame %d lies in the picture" % [skin, i / AnimalLibrary.RECT])
				break


func test_picture_of_an_animal_unpacks() -> void:
	AnimalLibrary.ensure_loaded()
	var image := AnimalLibrary.unpack("dog", true)
	var size: Array = AnimalLibrary._entries["dog"]["size"]
	check_eq(image.get_size(), Vector2i(size[0], size[1]), "the whole picture")
	var r: Array = AnimalLibrary._entries["dog"]["rects"]
	check(image.get_region(Rect2i(r[0], r[1], r[2], r[3])).get_data().count(0) < r[2] * r[3] * 0.8, "with an animal in it")


func test_cows_of_a_herd_look_different() -> void:
	var w := make_world()
	var barn := w._first_building(&"barn", World.PLAYER)
	for u in w.units.duplicate():
		if u is Cow:
			w.kill_unit(u, null)
	w.tick(0.1)
	for i in 9:
		w.spawn_unit(&"cow", barn.door_point(), World.PLAYER)
	var coats := {}
	for u in w.units:
		if u is Cow and u.owner_id == World.PLAYER:
			coats[u.visual_id] = true
	check_eq(coats.size(), 9, "nine cows, nine coats")
	var tenth := w.spawn_unit(&"cow", barn.door_point(), World.PLAYER)
	check(AnimalLibrary.has_skin(tenth.visual_id), "the tenth looks like one of them")


func test_cow_lowers_its_head_to_eat() -> void:
	var w := make_world()
	var cow: Cow = w.units.filter(func(u): return u is Cow)[0]
	check(run_world(w, 20.0, cow.is_grazing), "it grazes")
	var view: AnimalView = cow.view
	for i in 60:
		view.animate(1.0 / 30.0)
	check_eq(view.figure.clip, "Graze_Loop", "with its head down")
	cow.brain.interrupt()
	view.animate(1.0 / 30.0)
	check_eq(view.figure.clip, "Graze_Start", "then it raises the head")
	for i in 60:
		view.animate(1.0 / 30.0)
	check(view.figure.clip in ["Idle_Chew", "Idle_Look", "Moo"], "and chews")


func test_cow_runs_from_an_enemy() -> void:
	var w := make_world()
	var cow: Cow = w.units.filter(func(u): return u is Cow)[0]
	cow.grid_pos = Vector2(20.5, 20.5)
	cow.take_damage(3, null)
	check(cow.is_fleeing(), "it flees")
	for i in 3:
		w.tick(1.0 / 30.0)
		cow.view.animate(1.0 / 30.0)
	check_eq(cow.view.figure.clip, "Run", "at a gallop")


# --- wolves and dogs ---------------------------------------------------------------

const FIELD := Vector2(20.5, 20.5)


func _with_animal(w: World, id: StringName, animal: StringName) -> Unit:
	var person := w.spawn_unit(id, FIELD, World.PLAYER)
	w.pick_up(person, w.spawn_companion(animal, FIELD + Vector2(0.6, 0.0), World.PLAYER))
	return person


func test_wolf_stays_at_heel() -> void:
	var w := make_quiet_world()
	var person := _with_animal(w, &"archer", &"wolf")
	var wolf: WalkingCompanion = person.companion
	person.command_move(FIELD + Vector2(6.0, 4.0))
	run_world(w, 1.5)
	check(person.is_walking() and wolf.grid_pos.distance_to(person.grid_pos) < 1.6, "it trots along (%.2f)" % wolf.grid_pos.distance_to(person.grid_pos))
	check(run_world(w, 8.0, func(): return not person.is_walking()), "they arrive")
	run_world(w, 1.0)
	check(wolf.grid_pos.distance_to(person.grid_pos) < 1.3, "together")
	var place := wolf.grid_pos
	run_world(w, 3.0)
	check_eq(wolf.grid_pos, place, "and it does not fidget")
	check_eq(wolf.is_waiting(), false, "it belongs to somebody")


func test_wolf_bites_and_slows_an_enemy() -> void:
	var w := make_quiet_world()
	var person := _with_animal(w, &"archer", &"wolf")
	person.def = person.def.duplicate()
	person.def.damage = 0  # only the wolf fights
	var bandit := w.spawn_unit(&"bandit", FIELD + Vector2(4.0, 0.0), World.ENEMY)
	bandit.def = bandit.def.duplicate()
	bandit.def.damage = 0
	bandit.hp = 1000
	var wolf := person.companion
	check(run_world(w, 5.0, func(): return bandit.hp < 1000), "it bites")
	check_eq(1000 - bandit.hp, wolf.def.damage, "as hard as the definition says")
	check(bandit.slowed > 0.0, "the victim limps")
	run_world(w, 10.0)
	var bites := (1000 - bandit.hp) / wolf.def.damage
	check(bites >= 4 and bites <= 7, "and goes on biting (%d bites)" % bites)
	bandit.grid_pos = FIELD + Vector2(12.0, 0.0)
	check(run_world(w, 5.0, func(): return wolf.state == WalkingCompanion.State.FOLLOWING), "far away it lets go")
	run_world(w, 3.0)
	check(wolf.grid_pos.distance_to(person.grid_pos) < 1.6, "and comes back")


func test_wolf_of_a_hunter_bites_twice_as_hard() -> void:
	var w := make_quiet_world()
	var person := _with_animal(w, &"hunter", &"wolf")
	check_eq(person.companion.strength(), person.companion.def.damage * 2, "twice")


func test_wolf_does_not_go_through_a_palisade() -> void:
	var w := make_quiet_world()
	var person := _with_animal(w, &"archer", &"wolf")
	person.def = person.def.duplicate()
	person.def.damage = 0
	var ring: Array[Vector2i] = []
	for i in range(-3, 4):
		for c: Vector2i in [Vector2i(i, -3), Vector2i(i, 3), Vector2i(-3, i), Vector2i(3, i)]:
			var cell := Iso.cell_of(FIELD) + c
			if not w.walls.has(cell):
				w.spawn_building(&"palisade", cell, BuildingDef.Front.RIGHT, World.PLAYER)
	var bandit := w.spawn_unit(&"bandit", FIELD + Vector2(4.4, 0.0), World.ENEMY)
	bandit.def = bandit.def.duplicate()
	bandit.def.damage = 0
	bandit.def.speed = 0.0
	run_world(w, 5.0)
	check_eq(bandit.hp, bandit.def.max_hp, "the bandit is safe outside")
	check(person.companion.grid_pos.distance_to(FIELD) < 3.0, "the wolf stays inside")


func test_wolf_waits_when_its_person_falls() -> void:
	var w := make_quiet_world()
	var person := _with_animal(w, &"archer", &"wolf")
	var wolf := person.companion
	w.kill_unit(person, null)
	check(wolf.is_waiting() and wolf.master == null, "it sits down")
	var other := w.spawn_unit(&"archer", FIELD + Vector2(2.0, 1.0), World.PLAYER)
	check(run_world(w, 8.0, func(): return other.companion == wolf), "and the next archer takes it unasked")


func test_animals_find_their_people() -> void:
	var w := make_quiet_world()
	var woodcutter := w.spawn_unit(&"woodcutter", FIELD, World.PLAYER)
	var dog := w.spawn_companion(&"dog", FIELD + Vector2(1.0, 1.0), World.PLAYER)
	run_world(w, 4.0)
	check(dog.is_waiting(), "nobody but a shepherd takes a dog unasked")
	w.order_fetch([woodcutter], dog)
	check(run_world(w, 5.0, func(): return woodcutter.companion == dog), "on an order anybody can have it")
	var wild := w.spawn_companion(&"wolf", FIELD + Vector2(-2.0, 1.0), World.WILD)
	var archer := w.spawn_unit(&"archer", FIELD + Vector2(-1.0, 1.0), World.PLAYER)
	run_world(w, 4.0)
	check(wild.is_wild() and archer.companion == null, "a wild wolf does not listen to an archer")


func test_nobody_fights_wild_animals_or_stolen_cows() -> void:
	var w := make_quiet_world()
	var archer := w.spawn_unit(&"archer", FIELD, World.PLAYER)
	var wild := w.spawn_unit(&"cow", FIELD + Vector2(2.0, 0.0), World.WILD)
	var stolen := w.spawn_unit(&"cow", FIELD + Vector2(0.0, 2.0), World.ENEMY)
	run_world(w, 5.0)
	check(wild.hp == wild.def.max_hp and stolen.hp == stolen.def.max_hp, "people leave cows alone")
	check(w._is_quiet(FIELD), "and are not afraid of them")
	var bandit := w.spawn_unit(&"bandit", wild.grid_pos + Vector2(0.8, 0.0), World.ENEMY)
	check(w.nearest_enemy(bandit, 6.0) != wild and w.raid_objective(bandit) != wild, "bandits do not chase wild cows")
	var kills := w.enemies_killed
	w.kill_unit(stolen, archer)
	check_eq(w.enemies_killed, kills, "a cow is no beaten bandit")
