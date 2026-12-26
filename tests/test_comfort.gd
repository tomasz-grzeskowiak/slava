extends "res://tests/test_case.gd"
## What makes playing easier: charging, groups, saved games, the fog of war and sound.

const MEADOW := "res://data/maps/meadow_01.json"


func _world(path := MEADOW) -> World:
	var w := World.new()
	w.auto_tick = false
	add_node(w)
	w.load_map(path)
	return w


func _quiet_place(w: World) -> Vector2:
	return w.mine().start if w.setup.is_skirmish() else w._first_building(&"barn", World.PLAYER).center_grid() + Vector2(4.0, 4.0)


func test_those_who_charge_fight_on_the_way() -> void:
	var w := _world()
	var from := _quiet_place(w)
	var goal := from + Vector2(12.0, 0.0)
	var ours: Array = []
	for i in 4:
		ours.append(w.spawn_unit(&"warrior", from + Vector2(0.0, i * 0.8), World.PLAYER))
	var foe := w.spawn_unit(&"bandit", from + Vector2(6.0, 1.5), World.ENEMY)
	w.order_charge(ours, goal)
	check(ours.all(func(u): return u.is_charging()), "all of them charge")
	check(run_world(w, 20.0, func(): return foe.dead), "the bandit on the way is beaten")
	check(run_world(w, 25.0, func(): return ours.all(func(u): return u.dead or u.grid_pos.distance_to(goal) < 3.5)), "then they go on to the place")
	check(run_world(w, 4.0, func(): return ours.all(func(u): return u.dead or not u.is_charging())), "and the charge is over: %s" % [ours.map(func(u): return [u.dead, u.order, u.grid_pos.distance_to(u._charge_to), u.is_charging()])])


func test_an_order_to_walk_ends_a_charge() -> void:
	var w := _world()
	var from := _quiet_place(w)
	var one := w.spawn_unit(&"warrior", from, World.PLAYER)
	w.order_charge([one], from + Vector2(10.0, 0.0))
	w.order_move([one], from + Vector2(-3.0, 0.0))
	check(not one.is_charging(), "a plain walk")
	var healer := w.spawn_unit(&"herbalist", from + Vector2(1.0, 1.0), World.PLAYER)
	w.order_charge([one, healer], from + Vector2(10.0, 0.0))
	check(one.is_charging() and healer.order == Unit.Order.FOLLOW, "a herbalist goes behind")


func test_a_charge_takes_the_houses_too() -> void:
	var w := _world()
	var camp := w.enemy_ai.camp()
	var people: Array = []
	for i in 14:
		people.append(w.spawn_unit(&"swordsman", camp.center_grid() + Vector2(8.0 + i % 4 * 0.7, 6.0 + i / 4 * 0.7), World.PLAYER))
	w.order_charge(people, camp.center_grid() + Vector2(4.0, 4.0))
	check(run_world(w, 60.0, func(): return w.finished), "the camp burns down without a second order")
	check(w.won, "and the mission is won")
	check_eq(w.mine().razed >= 1, true, "it is counted")


func test_groups_and_idle_people() -> void:
	var w := _world()
	var camera := RtsCamera.new()
	w.add_child(camera)
	var hand := SelectionController.new()
	hand.world = w
	hand.camera = camera
	w.add_child(hand)
	var people := w.units.filter(func(u): return u.owner_id == World.PLAYER and not u.def.is_animal)
	hand.set_selection(people)
	hand._on_digit(3, true)
	hand.set_selection([])
	hand._on_digit(3, false)
	check_eq(hand.selected.size(), people.size(), "the group is back")
	w.kill_unit(people[0], null)
	hand._on_digit(3, false)
	check_eq(hand.selected.size(), people.size() - 1, "without the dead")
	var idle := w.idle_builders()
	hand.select_idle()
	check(idle.is_empty() or hand.selected == [idle[0]], "an idle woodcutter is found")


func test_a_saved_game_comes_back() -> void:
	SaveFile.folder = "user://saves_test"
	var w := _world(MapMenu.maps()[2])
	run_world(w, 20.0)
	SaveFile.write(SaveFile.AUTO, w, {"zoom": Vector2.ONE}, false)
	var saved := SaveFile.read(SaveFile.AUTO)
	check_eq(saved["header"]["title"], w.map.title_key, "the menu knows what it is")
	check_eq(saved["view"], {"zoom": Vector2.ONE}, "what was on the screen")
	var again := World.new()
	again.auto_tick = false
	add_node(again)
	Snapshot.restore(again, saved["state"])
	check_eq(again.fingerprint(), w.fingerprint(), "the same game")
	var file := FileAccess.open(SaveFile.path_of(SaveFile.QUICK), FileAccess.WRITE)
	file.store_string("this is not a saved game at all, it only looks long enough")
	file.close()
	check(SaveFile.header(SaveFile.QUICK).is_empty() and SaveFile.read(SaveFile.QUICK).is_empty(), "a broken file is as good as none")
	for slot: String in SaveFile.SLOTS:
		SaveFile.remove(slot)
	check(SaveFile.header(SaveFile.AUTO).is_empty(), "removed")
	SaveFile.folder = "user://saves"


func test_the_fog_hides_strangers() -> void:
	var w := World.new()
	w.auto_tick = false
	add_node(w)
	var setup := MatchSetup.skirmish(MapMenu.maps()[0], [MatchSetup.Level.EASY])
	w.start(setup)
	var before := w.fingerprint()
	var fog := FogOfWar.new()
	w.fog = fog
	w.add_child(fog)
	fog.setup(w)
	check_eq(w.fingerprint(), before, "the game does not notice the fog")
	var theirs := w._first_building(&"barn", World.FIRST_RIVAL)
	var ours := w._first_building(&"barn", World.PLAYER)
	check(FogOfWar.hides(theirs) and not FogOfWar.hides(ours), "their barn is hidden, ours is not")
	check(w.pick_building(theirs.position - Vector2(0.0, 60.0)) == null, "a click does not find it")
	var scout := w.spawn_unit(&"archer", theirs.center_grid() + Vector2(4.0, 4.0), World.PLAYER)
	var guard := w.spawn_unit(&"archer", theirs.center_grid() + Vector2(5.0, 4.0), World.FIRST_RIVAL)
	fog.look()
	check(not FogOfWar.hides(theirs) and not FogOfWar.hides(guard), "a scout sees both")
	var saved := fog.to_data()
	w.kill_unit(scout, null)
	run_world(w, 0.1)
	fog.look()
	check(not FogOfWar.hides(theirs), "the house stays on the map")
	check(FogOfWar.hides(guard), "the people do not")
	check(fog.knows(Iso.cell_of(theirs.center_grid())) and not fog.sees(Iso.cell_of(theirs.center_grid())), "the land is known, but nobody looks")
	fog.from_data(saved)
	check(fog.knows(Iso.cell_of(theirs.center_grid())), "also after a saved game")
	fog.open()
	check(not FogOfWar.hides(guard), "in the end everything is shown")


## Whatever the code asks for by name has a file.
func test_every_sound_exists() -> void:
	var asked := {}
	var name_of_sound := RegEx.create_from_string("(?:sounded\\.emit|tell|hear|sound|tell\\.bind)\\(&\"(\\w+)\"(?: if [^\"]*else &\"(\\w+)\")?")
	for path in ["res://scripts/world/world.gd", "res://scripts/world/arrow.gd", "res://scripts/world/sound_board.gd", "res://scripts/world/selection_controller.gd", "res://scripts/ui/hud.gd", "res://scripts/world/views/person_view.gd"]:
		for found in name_of_sound.search_all(FileAccess.get_file_as_string(path)):
			for i in [1, 2]:
				if found.get_string(i) != "":
					asked[StringName(found.get_string(i))] = true
	for id in SoundBoard.CALM + [SoundBoard.WAR]:
		asked[id] = true
	check(asked.size() >= 20, "many sounds: %d" % asked.size())
	for id: StringName in asked:
		check(SoundBoard.sound(id) != null, "sound %s" % id)


func test_a_faster_game_has_the_same_steps() -> void:
	World.set_speed(3)
	check_eq(Engine.physics_ticks_per_second, 90, "three times as many steps")
	check_eq(World.speed(), 3, "three times")
	World.set_speed(1)
	check_eq(Engine.physics_ticks_per_second, 30, "back")


func test_advice_follows_the_village() -> void:
	var w := _world()
	check_eq(Advisor.advice(w), "ADVICE_COWS", "a herd first")
	for i in 4:
		w.spawn_unit(&"cow", _quiet_place(w) + Vector2(i, 2.0), World.PLAYER)
	check_eq(Advisor.advice(w), "ADVICE_APIARY", "then honey")
	var from := _quiet_place(w)
	w.spawn_building(&"apiary", Iso.cell_of(from) + Vector2i(6, 0), BuildingDef.Front.RIGHT, World.PLAYER)
	w.spawn_building(&"warriors_hut", Iso.cell_of(from) + Vector2i(6, 6), BuildingDef.Front.RIGHT, World.PLAYER)
	check_eq(Advisor.advice(w), "ADVICE_ARMY", "then people who fight")
	for i in 14:
		w.spawn_unit(&"swordsman", from + Vector2(i % 5, 3 + i / 5), World.PLAYER)
	check_eq(Advisor.advice(w), "ADVICE_STORM", "and at last the enemy")
	var raider := w.spawn_unit(&"bandit", from + Vector2(-4, 0), World.ENEMY)
	check_eq(Advisor.advice(w), "ADVICE_DEFEND", "but first the one at the door")
	raider.dead = true
	check_eq(Advisor.advice(w), "ADVICE_STORM", "who is gone again")


# --- on a web page ------------------------------------------------------------------------------

func test_a_web_page_offers_only_what_works_there() -> void:
	check(MapMenu.Page.NETWORK in MapMenu.ways(), "on a computer there is the game over the network")
	Browser.here = true
	check(not MapMenu.Page.NETWORK in MapMenu.ways(), "a page cannot open a port")
	check(MapMenu.Page.SCENARIOS in MapMenu.ways() and MapMenu.Page.SKIRMISH in MapMenu.ways(), "the rest is there")
	var menu := MapMenu.new()
	add_node(menu)
	var words := menu.find_children("*", "Button", true, false).filter(func(b): return b.visible).map(func(b): return b.text)
	check(not tr("MENU_QUIT") in words, "a page is closed, not quit")
	check(tr("MENU_FULL_SCREEN") in words, "but it can fill the screen")
	check(not menu.tabs[MapMenu.Page.NETWORK].visible, "no way to the network from the other pages either")
	Browser.here = OS.has_feature("web")


func test_the_view_rests_when_the_pointer_has_left() -> void:
	var camera := RtsCamera.new()
	add_node(camera)
	camera.notification(Node.NOTIFICATION_WM_MOUSE_EXIT)
	check(camera._outside, "the last place at the edge does not count")
	camera.notification(Node.NOTIFICATION_WM_MOUSE_ENTER)
	check(not camera._outside, "back again")


func test_an_animal_that_has_not_come_yet_has_a_stand_in() -> void:
	check_eq(AnimalLibrary.missing(), [], "on a computer all animals are there")
	var cow := AnimalLibrary._stand_in("siwka")
	check_eq(cow.species, "cow", "another cow stands in for a cow")
	var wolf := AnimalLibrary._coat("wolf", Image.create_empty(1, 1, false, Image.FORMAT_L8))
	check_eq(wolf.species, "wolf", "a wolf without a picture is still a wolf")
	check(AnimalLibrary.skin("wolf") != wolf, "and is not kept for later")
