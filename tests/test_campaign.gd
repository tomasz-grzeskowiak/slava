extends "res://tests/campaign_case.gd"
## The campaign: its missions, goals, story and the people who go on.


# --- the missions as data ----------------------------------------------------------------------------

## Every key of a text in a part of a mission, wherever it is.
func _keys(part: Variant, out: Dictionary) -> void:
	if part is Array:
		for p in part:
			_keys(p, out)
	elif part is Dictionary:
		for key in part:
			if key in ["key", "tip", "more", "brief_key", "until_key", "lost_key", "ours_key", "name"] and part[key] is String:
				out[part[key]] = true
			else:
				_keys(part[key], out)


func test_every_mission_is_whole() -> void:
	check_eq(Campaign.missions().size(), 8, "missions")
	var words := {}
	for id: String in Campaign.missions():
		var mission := Campaign.mission(id)
		check(FileAccess.file_exists(mission["map"]), "%s: the map" % id)
		_keys(mission, words)
		for cow: String in mission.get("cows", {}):
			words[cow] = true
		var talk: Array = mission["story"] + mission["ending"] + mission.get("cows", {}).values()
		for group: Dictionary in mission.get("captives", []):
			talk.append(group["say"])
		for stage: Dictionary in mission["stages"]:
			talk.append(stage["say"])
			check(not stage["goals"].is_empty(), "%s: a stage without a goal" % id)
			for goal: Dictionary in stage["goals"]:
				check(goal.has("tip"), "%s: %s has no advice" % [id, goal["key"]])
				for place: String in goal.get("places", []):
					check(mission["places"].has(place), "%s: there is no %s" % [id, place])
		for part: Dictionary in talk:
			check(not Campaign.hero(part["who"]).is_empty(), "%s: nobody is called %s" % [id, part["who"]])
	for hero: String in Campaign.heroes():
		words[Campaign.hero(hero)["name"]] = true
		check(StoryScreen.picture(hero) != null, "%s has a picture" % hero)
		var face: AtlasTexture = StoryScreen.picture(hero, true)
		check(Rect2(Vector2.ZERO, face.atlas.get_size()).encloses(face.region), "%s: the face is in the picture" % hero)
	var before := TranslationServer.get_locale()
	for locale: String in ["pl", "en"]:
		TranslationServer.set_locale(locale)
		for key: String in words:
			if key == key.to_upper():  # people have their names written out
				check(tr(key) != key and tr(key) != "", "%s has no words for %s" % [locale, key])
	TranslationServer.set_locale(before)


func test_every_mission_can_begin() -> void:
	for id: String in Campaign.missions():
		for choice: String in ["returned", "kept"] if Campaign.missions().find(id) > Campaign.missions().find("marsh") else ["returned"]:
			_begin(id, choice)


func _begin(id: String, choice: String) -> void:
	var setup := Campaign.setup_for(id)
	setup.choices = [choice]
	var w := World.new()
	w.auto_tick = false
	add_node(w)
	w.start(setup)
	id = "%s (%s)" % [id, choice]
	check(w.map.errors.is_empty(), "%s: %s" % [id, w.map.errors])
	check_eq(w.quest.stage, 0, "%s: the first stage" % id)
	var home := Iso.cell_of(w.map.start_camera)
	for b in w.buildings:
		if b.owner_id == World.PLAYER and b.def.id == &"barn":
			home = b.door_cell()
	check_eq(w.quest.mission().has("stands"), w.buildings.any(func(b): return b.owner_id == World.PLAYER and b.def.id == &"barn") and w.quest.id not in ["meadow", "milk_valley"], "%s: what has to stand is there" % id)
	for u: Unit in w.units:
		check(w.pathfinder.is_walkable(u.grid_cell()) or u.post != null, "%s: %s stands on free ground at %s" % [id, u.display_name, u.grid_cell()])
	var faces := _ours(w).map(func(u): return u.face_id)
	for face in faces:
		check_eq(faces.count(face), 1, "%s: one person with the face %s" % [id, face])
	for b in w.buildings:
		if b.owner_id == World.PLAYER and not b.def.recruits.is_empty() and b.def.id != &"barn":
			check(w._front_fits(b.def, b.cell, b.front), "%s: %s stands by a road" % [id, b.def.id])
	for stage: Dictionary in w.quest.stages():
		var last := -1.0
		for raid: Dictionary in stage.get("raids", []):
			check(float(raid["after"]) > last, "%s: raids in their order" % id)
			last = float(raid["after"])
			if stage.has("until"):
				check(raid["after"] < stage["until"], "%s: before the stage ends" % id)
			_can_come(w, id, raid["from"], home)
		for from: Array in stage.get("more", {}).get("from", []):
			_can_come(w, id, from, home)
		for cart: Dictionary in stage.get("convoys", []) + w.quest.mission().get("carts", []):
			for cell: Array in [cart["cell"]] + cart["way"] + cart.get("home", []):
				_can_come(w, id, cell, home, 0.0)
	for place: String in w.quest.places():
		_can_come(w, id, w.quest.places()[place]["cell"], home, 0.0)
	for group: Dictionary in w.quest.mission().get("captives", []):
		check_eq(w.quest.captives[group["id"]].size(), group["people"].size(), "%s: everybody of %s waits" % [id, group["id"]])
	_nodes.erase(w)
	w.free()


func _can_come(w: World, id: String, cell: Array, home: Vector2i, away := 20.0) -> void:
	var from := Vector2i(cell[0], cell[1])
	check(w.pathfinder.is_walkable(from, World.ENEMY), "%s: free ground at %s" % [id, from])
	check(w.pathfinder.connected(from, home, World.ENEMY), "%s: and a way from %s" % [id, from])
	check(from.distance_to(home) > away, "%s: %s is not next to the village" % [id, from])


func test_the_night_of_the_mission_is_a_night() -> void:
	var mission := Campaign.mission("golden_fields")
	var lamps := func(time: float) -> float: return Daylight.light_at(fposmod(mission["hour"] + time / Daylight.DAY, 1.0))[3]
	var dusk: float = mission["stages"][0]["until"]
	var dawn: float = mission["stages"][1]["until"]
	check(lamps.call(0.0) == 0.0, "it begins by day")
	check(lamps.call(dusk) > 0.7, "lamps burn at dusk: %.2f" % lamps.call(dusk))
	check_eq(lamps.call((dusk + dawn) / 2.0), 1.0, "a night between them")
	check_near(fposmod(mission["hour"] + dawn / Daylight.DAY, 1.0), 0.0, 0.01, "and it ends at dawn")


# --- goals --------------------------------------------------------------------------------------------

func test_the_first_mission_from_goal_to_goal() -> void:
	var w := _start("meadow")
	var spoken: Array = []
	w.told.connect(func(_who, key): spoken.append(key))
	_look(w)
	check_eq(w.quest.stage, 0, "three cows are not four")
	check_eq(w.quest.progress(0), "3/4", "shown so")
	w.spawn_unit(&"cow", _ours(w)[0].grid_pos, World.PLAYER)
	_look(w)
	check_eq(w.quest.stage, 1, "a fourth cow opens the next stage")
	check_eq(spoken, ["C1_SAY_2"], "and somebody speaks")
	check_eq(Advisor.advice(w), "C1_TIP_ROAD", "the advice follows the goals")
	for x in 5:
		w.lay_road(Vector2i(24 + x, 14))
	_look(w)
	check_eq(w.quest.reached, [true, false], "the road is there, the house is not")
	w._build_near(&"hunters_hut", Vector2(25, 11), World.PLAYER)
	_look(w)
	check_eq(w.quest.stage, 2, "now both")
	for i in 3:
		w.spawn_unit(&"archer", _ours(w)[0].grid_pos + Vector2(i, 1), World.PLAYER)
	_look(w)
	check_eq(w.quest.stage, 3, "four archers")
	check_eq(w.enemy_ai.raiders_alive(), 0, "nobody comes at once")
	check(run_world(w, 14.0, func(): return w.enemy_ai.raiders_alive() == 2), "then two raiders")
	check_eq(w.quest.count(w.quest.goals()[0]), 0, "a raid counts when it is beaten")
	for u in w.units.duplicate():
		if EnemyDirector.is_raider(u):
			w.kill_unit(u, null)
	_look(w)
	check_eq(w.quest.count(w.quest.goals()[0]), 1, "one is beaten")
	check(run_world(w, 80.0, func(): return w.enemy_ai.raiders_alive() == 3), "three more come")
	for u in w.units.duplicate():
		if EnemyDirector.is_raider(u):
			w.kill_unit(u, null)
	_look(w)
	check(w.finished and w.won, "and the mission is won")
	check(w.enemy_ai.camp() != null, "though the camp still stands")


func test_a_goal_that_was_reached_stays_reached() -> void:
	var w := _start("milk_valley")
	w.spawn_unit(&"shepherd", _ours(w)[0].grid_pos, World.PLAYER)
	_look(w)
	check_eq(w.quest.reached, [false, true, false], "a shepherd is there")
	w.kill_unit(_ours(w, func(u): return u is Shepherd)[0], null)
	_look(w)
	check_eq(w.quest.reached, [false, true, false], "nobody takes the goal back")


func test_a_cow_counts_when_she_is_home() -> void:
	var w := _start("milk_valley")
	check_eq(w.quest.stolen.size(), 5, "five cows are missing")
	var spoken: Array = []
	w.told.connect(func(_who, key): spoken.append(key))
	var cow: Cow = w.find_thing(w.quest.stolen.find_key("COW_DUCHESS"))
	check_eq(cow.display_name, tr("COW_DUCHESS"), "she has a name")
	var shepherd := w.spawn_unit(&"shepherd", cow.grid_pos, World.PLAYER)
	check_eq(w.tame(shepherd, cow), "", "a shepherd calls her")
	check_eq(cow.display_name, tr("COW_DUCHESS"), "she keeps her name")
	_look(w)
	check_eq(w.quest.rescued.size(), 0, "the way home is long")
	cow.grid_pos = cow.home.door_point() + Vector2(0.0, 1.0)
	_look(w)
	check_eq(w.quest.rescued, [cow.uid], "now she is home")
	check_eq(spoken, ["C2_COW_2"], "somebody is glad")
	w.kill_unit(cow, null)
	_look(w)
	check_eq(w.quest.rescued.size(), 1, "she was saved, whatever comes later")


func test_too_few_cows_lose_the_mission() -> void:
	var w := _start("milk_valley")
	var cows := w.quest.stolen.keys()
	for uid: int in cows.slice(0, 2):
		w.kill_unit(w.find_thing(uid), null)
	_look(w)
	check(not w.finished, "three of five are enough")
	w.kill_unit(w.find_thing(cows[2]), null)
	_look(w)
	check(w.finished and not w.won, "two are not")
	check_eq(w.quest.loss, "QUEST_LOST_COWS", "and the player is told why")


func test_the_night_ends_at_dawn_and_not_before() -> void:
	var w := _start("golden_fields")
	check_eq(w.enemy_ai.camp(), null, "no camp on this map")
	check_eq(w.units.filter(func(u): return u.owner_id == World.ENEMY).size(), 0, "and no bandits by day")
	check(w.bank.get_amount(&"honey") >= 40, "there is honey in the jars")
	_look(w)
	check(not w.finished, "a map without a camp is not won at once")
	w.time = w.quest.current()["until"] - 0.2
	_look(w)
	check_eq(w.quest.stage, 1, "dusk comes though nothing was done")
	run_world(w, 9.0)
	check_eq(w.enemy_ai.raiders_alive(), int(w.quest.current()["raids"][0]["size"]), "the first raid is on its way")
	check(w.quest.time_left() > 100.0, "dawn is far")
	w.time = w.quest.current()["until"] - 0.2
	_look(w)
	check(w.finished and w.won, "at dawn it is won")


func test_the_barn_has_to_stand() -> void:
	var w := _start("golden_fields")
	_look(w)
	for b in w.buildings.duplicate():
		if b.def.id == &"barn":
			w.destroy_building(b)
	_look(w)
	check(w.finished and not w.won, "lost with the barn")
	check_eq(w.quest.loss, "QUEST_LOST_BUILDING", "and the player is told why")


func test_raiders_with_torches_go_for_the_houses() -> void:
	var w := _start("golden_fields")
	for u in w.units.duplicate():
		u.grid_pos = Vector2(76.5, 150.5)  # the village is empty
	var from := Iso.cell_center(Vector2i(98, 98))
	var raiders := w.enemy_ai.send(from, EnemyDirector.band(2, 1), "burn")
	check_eq(raiders.map(func(u): return u.def.id), [&"bandit_archer", &"bandit"], "an archer first")
	check(run_world(w, 5.0, func(): return raiders.all(func(u): return u.target is Building)), "they look for a house")
	var herd := w.enemy_ai.send(from, EnemyDirector.band(1, 0))
	check(run_world(w, 5.0, func(): return herd[0].target is Cow), "others look for the herd")


# --- people who go on ----------------------------------------------------------------------------------

func test_three_people_go_on_with_all_they_have() -> void:
	var w := _start("meadow")
	var people := _ours(w)
	var hero: Unit = people[0]
	hero.promote(Library.unit(&"axeman"))
	hero.kills = 5
	w.take_item(hero, w.items.filter(func(i): return i.def.id == &"forest_axe")[0])
	var archer: Unit = people[2]
	w.pick_up(archer, w.spawn_companion(&"wolf", archer.grid_pos, World.PLAYER))
	w.kill_unit(people[1], null)
	_look(w)
	var chosen := Campaign.candidates(w)
	check_eq(chosen.map(func(u): return u.display_name), [hero.display_name, archer.display_name], "the living, the best first")
	Campaign.finish("meadow", chosen.map(Campaign.remember), Campaign.met(w))
	Settings.read_again()  # as after the game was closed
	check(Campaign.is_done("meadow") and Campaign.is_open("milk_valley"), "the next mission is open")
	check(not Campaign.is_open("golden_fields"), "but not the one after it")
	check_eq(Campaign.next_open(), "milk_valley", "that is the one to play")
	var setup := MatchSetup.from_data(bytes_to_var(var_to_bytes(Campaign.setup_for("milk_valley").to_data())))
	var next := World.new()
	next.auto_tick = false
	add_node(next)
	next.start(setup)
	var again: Unit = _ours(next, func(u): return u.face_id == hero.face_id)[0]
	check_eq([again.display_name, again.def.id, again.item.def.id], [hero.display_name, &"axeman", &"forest_axe"], "name, trade and axe")
	var other: Unit = _ours(next, func(u): return u.face_id == archer.face_id)[0]
	check(other.companion != null and other.companion.def.id == &"wolf", "the wolf comes too")
	check_eq(_ours(next).size(), 5, "two come, three were there")
	check_eq(_ours(next, func(u): return u.face_id == people[1].face_id).size(), 0, "who fell does not come back")
	check_eq(next.items.filter(func(i): return i.def.id == &"forest_axe").size(), 1, "there is only one such axe")
	for i in 12:
		check(next.pick_face(Library.unit(&"woodcutter"), World.PLAYER) != people[1].face_id, "not even as a recruit")


func test_the_player_chooses_who_goes() -> void:
	var w := _start("meadow")
	for i in 3:
		w.spawn_unit(&"archer", _ours(w)[0].grid_pos + Vector2(i, 2), World.PLAYER)
	w._finish(true)
	var screen := EndScreen.new()
	screen.setup(w, true)
	add_node(screen)
	check_eq(screen.people.size(), 6, "six could go")
	check_eq(screen.people.filter(func(b): return b.button_pressed).size(), 3, "three are proposed")
	screen.people[5].button_pressed = true
	check(not screen.people[5].button_pressed, "a fourth has to wait")
	screen.people[0].button_pressed = false
	screen.people[5].button_pressed = true
	var names: Array = Campaign.progress()["meadow"]["party"].map(func(p): return p["name"])
	check_eq(names.size(), 3, "three go")
	check_eq(names[2], Campaign.candidates(w)[5].display_name, "with the one who was chosen")


func test_the_menu_opens_missions_one_after_another() -> void:
	var menu := MapMenu.new()
	add_node(menu)
	menu.open(MapMenu.Page.CAMPAIGN)
	check_eq(menu.missions.keys(), Campaign.missions(), "a card for every mission")
	check_eq(menu.missions.values().map(func(b): return b.disabled), range(8).map(func(i): return i > 0), "only the first is open")
	check(menu._campaign.is_visible_in_tree() and not menu.cards[0].is_visible_in_tree(), "the maps are on other pages")
	var started: Array = []
	menu.chosen.connect(func(setup): started.append(setup.chapter))
	menu.missions["meadow"].pressed.emit()
	check_eq(started, ["meadow"], "a click starts it")
	menu.open(MapMenu.Page.SCENARIOS)
	check(menu.cards.all(func(b): return not b.disabled), "scenarios are all open")
	check(menu.cards[0].is_visible_in_tree(), "and shown")
	check_eq(menu.make_setup(MapMenu.maps()[0]).is_campaign(), false, "they have no story")


# --- saves and screens -----------------------------------------------------------------------------------

func test_a_saved_mission_goes_on_the_same() -> void:
	var w := _start("milk_valley")
	var shepherd := w.spawn_unit(&"shepherd", _ours(w)[0].grid_pos, World.PLAYER)
	var cow: Cow = w.find_thing(w.quest.stolen.find_key("COW_RAMBLER"))
	w.tame(shepherd, cow)
	cow.grid_pos = cow.home.door_point() + Vector2(0.0, 1.0)
	w.kill_unit(w.find_thing(w.quest.stolen.find_key("COW_BRAWLER")), null)
	run_world(w, 3.0)
	var state := Snapshot.from_bytes(Snapshot.to_bytes(Snapshot.take(w)))
	var copy := World.new()
	copy.auto_tick = false
	add_node(copy)
	Snapshot.restore(copy, state)
	for what: StringName in [&"stage", &"since", &"reached", &"sent", &"stolen", &"rescued", &"roads", &"loss"]:
		check_eq(copy.quest.get(what), w.quest.get(what), String(what))
	run_world(w, 20.0)
	run_world(copy, 20.0)
	check_eq(copy.fingerprint(), w.fingerprint(), "both go on the same")
	check(not copy.finished, "a cow that is dead is not lost twice")
	SaveFile.folder = "user://saves_test_campaign"
	SaveFile.write(SaveFile.QUICK, w, {}, false)
	SaveFile.finish()
	check_eq(SaveFile.header(SaveFile.QUICK)["kind"], "MENU_CAMPAIGN", "the menu says that it belongs to the campaign")
	SaveFile.remove(SaveFile.QUICK)
	SaveFile.folder = "user://saves"


func test_the_story_is_told_page_by_page() -> void:
	var pages: Array = Campaign.mission("golden_fields")["ending"]
	var screen := StoryScreen.open(pages, "Title", "Go")
	add_node(screen)
	var ended := [0]
	screen.finished.connect(func(): ended[0] += 1)
	check_eq(screen._text.text, tr(pages[0]["key"]), "the first words")
	check(screen._skip.visible and screen._next.text == tr("STORY_NEXT"), "there is more")
	screen._next.pressed.emit()
	check_eq(screen._name.text, tr("HERO_RIDER"), "somebody else speaks")
	screen._next.pressed.emit()
	check_eq(screen._next.text, "Go", "the last page")
	check_eq(ended[0], 0, "not over yet")
	screen._next.pressed.emit()
	check_eq(ended[0], 1, "over")


func test_people_speak_one_after_another() -> void:
	var box := SpeechBox.new()
	add_node(box)
	box.say("bard", "C1_END_2")
	box.say("housewife", "C1_SAY_1")
	check_eq(box._text.text, tr("C1_END_2"), "the first one")
	box._process(3.0)
	check_eq(box._text.text, tr("C1_END_2"), "the other one waits")
	box._process(SpeechBox.PATIENCE)
	check_eq(box._text.text, tr("C1_SAY_1"), "then the next")
	box._process(30.0)
	check(not box.visible, "then nobody")


func test_every_kind_of_goal_is_known() -> void:
	var w := _start("golden_fields")
	for id: String in Campaign.missions():
		for stage: Dictionary in Campaign.mission(id)["stages"]:
			for goal: Dictionary in stage["goals"]:
				check(w.quest.count(goal) >= 0, "%s: %s" % [id, goal["kind"]])
	check_eq(w.quest.count({"kind": "fighters"}), 2, "woodcutters are not fighters")
	check_eq(w.quest.count({"kind": "guarded"}), 0, "nobody is in a tower")
