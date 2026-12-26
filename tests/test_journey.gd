extends "res://tests/campaign_case.gd"
## What the second half of the campaign brings: captives, places to take and hold, carts of amber,
## a decision that changes the missions after it, and a leader who gives up.


func _kill(w: World, which: Callable) -> void:
	for u in w.units.duplicate():
		if which.call(u):
			w.kill_unit(u, null)


func _enemies_near(at: Vector2, radius: float) -> Callable:
	return func(u: Unit) -> bool: return u.owner_id == World.ENEMY and u.grid_pos.distance_to(at) <= radius


## Our people stand at a place at once.
func _bring(w: World, at: Vector2, most := 99) -> void:
	for u in _ours(w).slice(0, most):
		u.rest()
		u.grid_pos = at
		u.guard_post = at


## To the next stage, whatever has not been done.
func _skip_to(w: World, stage: int) -> void:
	while w.quest.stage < stage:
		w.quest._enter(w.quest.stage + 1)


func _copy(w: World) -> World:
	var state := Snapshot.from_bytes(Snapshot.to_bytes(Snapshot.take(w)))
	var copy := World.new()
	copy.auto_tick = false
	add_node(copy)
	Snapshot.restore(copy, state)
	return copy


# --- captives --------------------------------------------------------------------------------------------

func test_captives_come_along_when_their_guards_are_gone() -> void:
	var w := _start("wolf_ravines")
	var spring := Quest.point([139, 143])
	var waiting: Array = w.quest.captives["spring"].map(w.find_thing)
	check_eq(waiting.map(func(u): return u.def.id), [&"spearman", &"herbalist"], "two people wait")
	check(waiting.all(func(u): return u.owner_id == World.WILD and u.status_text().begins_with(tr("STATE_CAPTIVE"))), "they belong to nobody")
	var names := waiting.map(func(u): return u.display_name)
	run_world(w, 3.0)
	check(waiting.all(func(u): return not u.dead and not u.is_walking()), "nobody hurts them, and they stay")
	_bring(w, spring, 1)
	_look(w)
	check_eq(w.quest.progress(0), "0/2", "not with a guard beside them")
	_kill(w, _enemies_near(spring, 12.0))
	var spoken: Array = []
	w.told.connect(func(_who, key): spoken.append(key))
	_look(w)
	check(waiting.all(func(u): return u.owner_id == World.PLAYER), "now they are ours")
	check_eq(waiting.map(func(u): return u.display_name), names, "with their names")
	check_eq((waiting[0].view as PersonView).figure.side, World.PLAYER, "and in our colours")
	check_eq(spoken, ["C4_FREE_1", "C4_SAY_2"], "somebody is glad, and the story goes on")
	check_eq(w.quest.where(w.quest.goals()[0]), [Quest.point([128, 102])] as Array[Vector2], "the goal knows where it is")


func test_the_mission_without_a_village() -> void:
	var w := _start("wolf_ravines")
	check(not w.buildings.any(func(b): return b.owner_id == World.PLAYER), "no house")
	check_eq(w.companions.filter(func(c): return c.owner_id == World.PLAYER).size(), 2, "two tame wolves")
	_skip_to(w, 2)
	_look(w)
	check(not w.finished, "the camp stands")
	w.destroy_building(w.enemy_ai.camp())
	_look(w)
	check(w.finished and w.won, "the camp has burned, the mission is won")
	var other := _start("wolf_ravines")
	_kill(other, func(u): return u.owner_id == World.PLAYER)
	_look(other)
	check(other.finished and not other.won, "lost with the last of us, though captives still wait")


# --- places -----------------------------------------------------------------------------------------------

func test_a_fire_burns_until_somebody_puts_it_out() -> void:
	var w := _start("kupala")
	_skip_to(w, 1)
	var at := Quest.point(w.quest.places()["nw"]["cell"])
	_kill(w, func(u): return u.owner_id == World.ENEMY)
	run_world(w, 2.0)
	check_eq(w.quest.hold("nw"), 0.0, "nobody is there")
	_bring(w, at)
	run_world(w, 3.0)
	check(w.quest.hold("nw") > 0.2 and w.quest.hold("nw") < 0.8, "it takes some time")
	check(run_world(w, 5.0, func(): return "nw" in w.quest.ours), "then it burns")
	check_eq(w.quest.progress(0), "1/4", "one of four")
	_bring(w, Vector2(78, 136))
	run_world(w, 4.0)
	check("nw" in w.quest.ours, "it burns on alone")
	var foe: Unit = w.enemy_ai.send(at, ["bandit"], "seize", at)[0]
	check(run_world(w, 8.0, func(): return not "nw" in w.quest.ours), "a bandit alone puts it out")
	_bring(w, at)
	run_world(w, 1.0)
	check_eq(w.quest.hold("nw"), 0.0, "nobody lights it while they fight")
	check(not foe.dead or w.quest.hold("nw") == 0.0, "there is a fight")


func test_enough_fires_have_to_burn_for_long_enough() -> void:
	var w := _start("kupala")
	_kill(w, func(u): return u.owner_id == World.ENEMY)
	_skip_to(w, 2)
	w.quest.since = w.time + 1000.0  # nobody comes
	w.quest.more_at = 1e9
	for place in ["nw", "ne"]:
		w.quest.ours.append(place)
		w.quest.held[place] = 6.0
	run_world(w, 3.0)
	check_eq(w.quest.kept, 0.0, "two are not three")
	w.quest.ours.append("sw")
	w.quest.held["sw"] = 6.0
	run_world(w, 5.0)
	check_near(w.quest.kept, 5.0, 1.0, "three count")
	w.quest.kept = 99.0
	_look(w)
	run_world(w, 1.0)
	check(w.finished and w.won, "long enough")


func test_the_feast_takes_what_was_put_aside() -> void:
	var w := _start("kupala")
	w.bank.add(&"milk", 250 - w.bank.get_amount(&"milk"))
	_look(w)
	check_eq(w.quest.reached, [true, false], "enough milk, not enough honey")
	check_near(w.bank.get_amount(&"milk"), 30, 12, "it is on the table now")
	check_eq(w.quest.stage, 0, "the feast is not ready")


func test_a_gate_opens_when_its_place_is_ours() -> void:
	var w := _start("stronghold")
	var yard := Vector2i(94, 107)
	var home := Vector2i(118, 184)
	check(not w.pathfinder.connected(home, yard, World.PLAYER), "the stronghold is closed")
	check(w.pathfinder.connected(home, yard, World.ENEMY), "for us, not for them")
	_skip_to(w, 1)
	var at := Quest.point(w.quest.places()["gate_s"]["cell"])
	for b in w.buildings.duplicate():
		if b is Tower and b.center_grid().distance_to(at) < 9.0:
			w.destroy_building(b)
	_kill(w, _enemies_near(at, 12.0))
	_bring(w, at + Vector2(1.0, 4.0))
	check(run_world(w, 8.0, func(): return "gate_s" in w.quest.ours), "the place is taken")
	w.tick(World.STEP)
	check(w.pathfinder.connected(home, yard, World.PLAYER), "and the way is free")
	_kill(w, func(u): return u.owner_id == World.PLAYER and u.grid_pos.distance_to(at) < 9.0 and u != _ours(w)[0])
	w.enemy_ai.send(at, ["warrior"], "guard", at)
	run_world(w, 8.0)
	check("gate_s" in w.quest.ours, "a gate that is open stays open")


func test_raiders_go_for_a_place() -> void:
	var w := _start("marsh")
	_kill(w, func(u): return not u.def.is_animal)
	var at := Quest.point(w.quest.places()["mound"]["cell"])
	var foe: Unit = w.enemy_ai.send(at + Vector2(-9.0, 9.0), ["bandit"], "seize", at)[0]
	check(EnemyDirector.is_raider(foe), "they count as raiders")
	check(run_world(w, 12.0, func(): return foe.grid_pos.distance_to(at) < 3.0), "they get there")
	run_world(w, 3.0)
	check(foe.grid_pos.distance_to(at) < 4.0, "and stay")


# --- carts ---------------------------------------------------------------------------------------------------

func test_a_cart_changes_hands_and_rolls_home() -> void:
	var w := _start("marsh")
	_skip_to(w, 1)
	var cart := w.carts[0]
	var stood := cart.grid_pos
	run_world(w, 5.0)
	check_eq(cart.grid_pos, stood, "it waits")
	check_eq([cart.owner_id, cart.guards.size()], [World.ENEMY, 4], "with four guards")
	check_eq(w.quest.where(w.quest.goals()[0]), [stood] as Array[Vector2], "the goal shows it")
	_kill(w, _enemies_near(stood, 12.0))
	_bring(w, stood + Vector2(1.0, 1.0))
	check(not run_world(w, 1.5, func(): return cart.owner_id == World.PLAYER), "not at once")
	check(run_world(w, 4.0, func(): return cart.owner_id == World.PLAYER), "but soon")
	w.quest.more_at = 1e9
	for i in 6:
		_bring(w, cart.grid_pos + Vector2(1.0, 0.0))
		run_world(w, 1.0)
	check_near(cart.grid_pos.distance_to(stood), 6.0 * Cart.SPEED, 2.0, "it rolls beside them")
	_bring(w, Vector2(100, 154))
	run_world(w, 1.0)
	var alone := cart.grid_pos
	run_world(w, 3.0)
	check_eq(cart.grid_pos, alone, "and stops without them")
	var copy := _copy(w)
	check_eq([copy.carts[0].grid_pos, copy.carts[0].owner_id, copy.carts[0].ways.size()], [alone, World.PLAYER, 2], "a save remembers it")
	var thief: Unit = w.enemy_ai.send(alone, ["bandit"], "seize", alone)[0]
	check(run_world(w, 5.0, func(): return cart.owner_id == World.ENEMY), "somebody else can take it")
	check_eq([thief.ai_mode, cart.guards], ["escort", [thief.uid]], "and leads it away")
	run_world(w, 4.0)
	check(cart.grid_pos.distance_to(alone) > 2.0, "towards their camp")
	check(not w.finished, "nothing is lost yet")
	cart.ways[World.ENEMY] = []
	_look(w)
	check(w.finished and w.quest.loss == "QUEST_LOST_CARTS", "until it gets there")


func test_the_cart_that_comes_home_ends_the_stage() -> void:
	var w := _start("marsh")
	_skip_to(w, 1)
	_kill(w, func(u): return u.owner_id == World.ENEMY)
	var cart := w.carts[0]
	cart._change_hands(World.PLAYER)
	cart.ways[World.PLAYER] = [cart.grid_pos + Vector2(2.0, 1.0)]
	_bring(w, cart.grid_pos)
	check(run_world(w, 6.0, func(): return w.quest.stage == 2), "home")
	check(cart.arrived, "it stays there")


func test_two_convoys_may_get_away_but_not_three() -> void:
	var w := _start("pass")
	w.time = 110.0
	_look(w)
	check_eq(w.quest.stage, 1, "the first cart sets out in time, ready or not")
	run_world(w, 4.0)
	check_eq(w.carts.size(), 1, "there it is")
	var cart := w.carts[0]
	var from := cart.grid_pos
	run_world(w, 5.0)
	check(cart.grid_pos.distance_to(from) > 3.0, "on its way")
	check(cart.guards.map(w.find_thing).all(func(u): return u.grid_pos.distance_to(cart.grid_pos) < 6.0), "the guards walk with it")
	var guards := cart.guards.map(w.find_thing)
	cart.ways[World.ENEMY] = []
	run_world(w, 2.0)
	check(w.carts.is_empty() and guards.all(func(u): return u.dead), "it is gone, with its guards")
	check_eq([w.quest.carts_lost, w.finished], [1, false], "one is no harm")
	w.quest.carts_lost = 2
	_look(w)
	check(not w.finished, "nor are two")
	w.quest.carts_lost = 3
	_look(w)
	check(w.finished and not w.won, "three are too many")


func test_a_convoy_that_was_stopped_stays_and_pays() -> void:
	var w := _start("pass")
	w.time = 110.0
	_look(w)
	run_world(w, 4.0)
	var cart := w.carts[0]
	_kill(w, func(u): return u.owner_id == World.ENEMY)
	var honey := w.bank.get_amount(&"honey")
	_bring(w, cart.grid_pos)
	check(run_world(w, 6.0, func(): return w.quest.carts_taken == 1), "stopped")
	check_eq(w.bank.get_amount(&"honey"), honey + 10, "there is honey in it")
	check_eq(w.quest.progress(0), "1/4", "it counts")
	_bring(w, Vector2(76, 141))
	w.enemy_ai.send(cart.grid_pos, ["bandit"], "guard", cart.grid_pos)
	run_world(w, 5.0)
	check_eq([cart.owner_id, w.quest.carts_taken], [World.PLAYER, 1], "and nobody takes it back")


# --- a decision ------------------------------------------------------------------------------------------------

func test_a_decision_changes_what_comes_after_it() -> void:
	check_eq(Campaign.choice("marsh"), "returned", "who has not answered gave it back")
	check_eq(Campaign.setup_for("marsh").choices, [], "nothing before it")
	check_eq(Campaign.setup_for("pass").choices, ["returned"], "the missions after it know")
	var helped := _start("pass")
	Campaign.finish("marsh", [], [])
	Campaign.choose("marsh", "kept")
	Campaign.finish("marsh", [], [])
	Settings.read_again()
	check_eq(Campaign.choice("marsh"), "kept", "the answer is remembered")
	check_eq(MatchSetup.from_data(Campaign.setup_for("stronghold").to_data()).choices, ["kept"], "to the end")
	var rich := _start("pass")
	check_eq(_ours(helped).size(), _ours(rich).size() + 2, "people help those who gave it back")
	check(rich.bank.get_amount(&"milk") > helped.bank.get_amount(&"milk"), "the others have more milk")
	check(rich.quest.stages()[1]["raids"].size() > helped.quest.stages()[1]["raids"].size(), "and more enemies")
	check_eq(helped.quest.mission()["story"].map(func(p): return p["key"]), ["C6_STORY_1", "C6_STORY_2", "C6_STORY_GIVEN"], "the story knows it too")
	check(Campaign.mission("pass")["story"].size() == 4, "the file is as it was")


func test_nobody_skips_the_question() -> void:
	var pages: Array = Campaign.mission("marsh")["ending"]
	var screen := StoryScreen.open(pages, "Title", "Go")
	add_node(screen)
	var ended := [0]
	var answers: Array = []
	screen.finished.connect(func(): ended[0] += 1)
	screen.chosen.connect(func(answer): answers.append(answer))
	screen._skip.pressed.emit()
	check_eq(screen._text.text, tr("C5_ASK"), "skipping leads to the question")
	screen._skip_ahead()
	screen._turn()
	check_eq([screen._text.text, ended[0]], [tr("C5_ASK"), 0], "and no further")
	check(not screen._next.visible and not screen._skip.visible, "only the answers are there")
	var buttons := screen._answers.get_children().filter(func(b): return b is Button)
	check_eq(buttons.map(func(b): return b.text), [tr("C5_GIVE"), tr("C5_TAKE")], "two of them")
	buttons[1].pressed.emit()
	check_eq(answers, ["kept"], "one is chosen")
	check_eq(screen._text.text, tr("C5_TAKEN"), "and answered")
	screen._next.pressed.emit()
	check_eq(screen._text.text, tr("C5_END_3"), "the other answer is not heard")
	screen._next.pressed.emit()
	check_eq(ended[0], 1, "over")


# --- the end -----------------------------------------------------------------------------------------------------

func test_the_chief_gives_up_and_nobody_kills_him() -> void:
	var w := _start("stronghold")
	_skip_to(w, 2)
	var chief: Unit = w.units.filter(func(u): return u.def.id == &"chieftain")[0]
	check_eq(chief.display_name, tr("CHIEF_NAME"), "he has a name")
	check_eq(w.quest.where(w.quest.goals()[0]), [chief.grid_pos] as Array[Vector2], "the goal shows him")
	chief.take_damage(100, null)
	_look(w)
	check(not w.finished, "a wound is not enough")
	var left := chief.hp
	chief._calm = 100.0
	run_world(w, 2.0)
	check(chief.hp <= left, "and his wounds do not heal, so the next storm goes on where this one ended")
	chief.take_damage(5000, null)
	check(not chief.dead and chief.owner_id == World.WILD and chief.hp > 0, "he gives up, alive")
	_look(w)
	check(w.finished and w.won, "the mission is won")
	var screen := EndScreen.new()
	screen.setup(w, true)
	add_node(screen)
	check_eq(screen.people.size(), mini(EndScreen.SHOWN, Campaign.candidates(w).size()), "everybody who came to the end is shown")
	check(screen.people.all(func(b): return not b.toggle_mode), "there is nobody to choose any more")


func test_people_of_the_story_do_not_die() -> void:
	var w := _start("kupala")
	var rider: Unit = _ours(w, func(u): return u.in_story)[0]
	check_eq(rider.display_name, tr("HERO_RIDER_NAME"), "he is here")
	check(not rider in Campaign.candidates(w), "he comes by himself, not with the party")
	rider.take_damage(1000, null)
	check(rider.dead and not rider.display_name in w.fallen, "he leaves, but he has not fallen")
	var last := _start("stronghold")
	check(_ours(last, func(u): return u.in_story).is_empty(), "he looks around")
	_skip_to(last, 1)
	check_eq(_ours(last, func(u): return u.in_story).size(), 1, "then he is there again")
	check_eq(_ours(last).size(), _ours(_start("stronghold")).size() + 7, "with friends")


func test_the_menu_when_all_is_done() -> void:
	for id: String in Campaign.missions():
		Campaign.finish(id, [{"id": "archer", "face": "c16", "name": "Dobrawa", "item": "", "animal": ""}], ["c16"])
	var menu := MapMenu.new()
	add_node(menu)
	menu.open(MapMenu.Page.CAMPAIGN)
	check(menu.missions.values().all(func(b): return not b.disabled), "every mission can be played again")


func test_raids_without_an_end_wait_for_the_weak() -> void:
	var w := _start("kupala")
	_kill(w, func(u): return u.owner_id == World.ENEMY)
	_skip_to(w, 2)
	w.quest.since = w.time + 1000.0
	w.quest.more_at = w.time
	_look(w)
	check_eq(w.enemy_ai.raiders_alive(), 4, "one band comes")
	w.enemy_ai.send(Vector2(121, 88), EnemyDirector.band(Quest.CROWD, 0), "seize", Vector2(121, 88))
	w.quest.more_at = w.time
	_look(w)
	check_eq(w.enemy_ai.raiders_alive(), 4 + Quest.CROWD, "no more while so many are here")


func test_a_save_in_the_middle_goes_on_the_same() -> void:
	var w := _start("pass")
	w.time = 110.0
	run_world(w, 20.0)
	var copy := _copy(w)
	for what: StringName in [&"stage", &"since", &"ours", &"held", &"kept", &"more_at", &"convoys_sent", &"captives", &"stood", &"carts_taken", &"carts_lost"]:
		check_eq(copy.quest.get(what), w.quest.get(what), String(what))
	check_eq(copy.carts.size(), 1, "the cart is there")
	check_eq(copy.setup.choices, w.setup.choices, "and what was decided")
	run_world(w, 15.0)
	run_world(copy, 15.0)
	check_eq(copy.carts[0].grid_pos, w.carts[0].grid_pos, "it rolls on the same way")
	check_eq(copy.fingerprint(), w.fingerprint(), "both go on the same")
