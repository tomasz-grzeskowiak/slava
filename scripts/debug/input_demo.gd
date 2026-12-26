extends Node
## Feeds real mouse events into the game to check selection and orders end to
## end. Used with --screenshot=...; not part of normal play.
##   --demo=select_move   drag-select the people, right-click the meadow
##   --demo=double        double-click a woodcutter among other people
##   --demo=road          press "Road", drag a road with a bend; the woodcutters lay it.
##                        With --draw=1 the picture shows the road being drawn
##   --demo=build         select the woodcutters, press "Build: hunters' hut", click plots away
##                        from a road (refused) and next to one
##   --demo=turn          the same plot on both sides of a road: the hut turns by itself, R turns it
##   --demo=sides         four huts around crossing roads, one for each side
##   --demo=items         select the archer, right-click a bow on the ground; a second archer takes
##                        the next bow without being told
##   --demo=flag          select the woodcutters' hut, press "Flag", click the meadow; the recruit
##                        walks there
##   --demo=repair        a damaged barn: the woodcutters go and mend it
##   --demo=apiary        press "Build: apiary", click plain grass (refused), then a flower meadow;
##                        with --wait=20 the apiary is finished and selected
##   --demo=promote       select a woodcutter, press the first promotion button
##   --demo=falcon        buy a falcon in the hunters' hut and let the archer pick it up
##   --demo=traps         promote the archer to a hunter, press "Set traps", click three spots;
##                        with --raid=1 a bandit walks into them, with --group=1 three hunters share
##                        the spots
##   --demo=target        press "Attack", click the ground (nothing there), then a bandit in a
##                        crowd; with --camp=1 the bandit camp is the target
##   --demo=wall          press "Palisade", drag a line across the road; the woodcutters build it.
##                        With --draw=1 the picture shows the palisade being drawn
##   --demo=gate          press "Gate", R turns it, place it on a road
##   --demo=gates         click a gate that stands and press "Always open"; three gates show the three
##                        settings with a bandit in front of each
##   --demo=move          click the hunters' or woodcutters' hut, press "Move", choose a free place by
##                        a road; --stop=1 stops with the ghost, --what=well moves the well
##   --demo=demolish      click the hut and press "Demolish"; --sure=1 presses twice
##   --demo=clear         select the woodcutters, press "Remove road" and drag over a road that was
##                        just laid; --stop=1 stops before the button is released
##   --demo=tower         select people, right-click a watchtower: the archer climbs it; with
##                        --raid=1 bandits come
##   --demo=group         double-click a woodcutter in a crowd (all three woodcutter trades are
##                        picked), then promote as many as the honey is enough for
##   --demo=fort          a village behind a palisade, for a picture; --raid=1 attacks it, --tower=1
##                        adds a watchtower with an archer; --ring=x,y,w,h says where
##   --demo=maps          with --menu=1: click a map in the menu, "Maps" and "Stay", then burn the
##                        camp and go back to the menu from the end screen
##   --demo=pack          an archer with a wolf, a hunter with a wolf and a falcon keeper walk over the
##                        meadow; with --raid=1 bandits come
##   --demo=warriors      the six trades of the warriors' hut side by side; with --raid=6 they fight
##                        bandits, with --pick=1 a warrior is selected, --hut=x,y,front adds the hut
##   --demo=trades        all trades in rows, and some of them in the service of an enemy behind
##                        them, for a picture of who is who
##   --demo=helpers       fighters, a herbalist's trade and a musician's trade against bandits;
##                        --who=healer,skomorokh says which helpers come (the first is selected)
##   --demo=lightning     a priest strikes a group of bandits and then a hut of theirs;
##                        --who=cloud_chaser says who does it
##   --demo=storm         an army with helpers storms the bandit camp from the side of its gate; --wait
##                        says how many seconds the fight has gone on, --count=1 prints the end
##   --demo=shrine        a shrine with its people around it; --pick=1 selects a woodcutter instead
##   --demo=bees          a beekeeper between the cows and an apiary
##   --demo=shepherd      a shepherd with a dog among the cows, then a right click on a wild cow
##   --demo=herd          cows of all nine coats on the pasture; the first one is selected
##   --demo=attack        select everyone fit to fight, right-click the nearest bandit
##   --demo=menu          Esc opens the menu of the game with its keys
##   --demo=watch         only looks on for --wait=5 seconds, e.g. at computers with --me=hard
##   --demo=fire          all houses of the village are damaged and burn; --fall=1 brings one down
##   --demo=day           a whole day goes by in --wait=5 seconds
##   --demo=birds         a flock flies over the village
##   --demo=campaign      with --menu=1: the first mission from the menu to the choice of who goes on,
##                        and into the second one; --shots=folder saves a picture of every screen
##   --demo=night         with --chapter=golden_fields: a village with an army and a tower in the
##                        second raid of the night
##   --demo=saves         remembers a group, saves with F5, lets an hour of the village pass, loads with F9
##   --demo=charge        everybody charges to the bandit camp with "Attack" and a click on the ground
##   --demo=victory       burn the bandit camp at once to show the end screen

var main: Node
var done := false
var _shots := ""  # a folder for pictures on the way


func run(game_main: Node) -> void:
	main = game_main
	await _frames(10)
	match String(main._args.get("demo", "")):
		"double":
			await _double()
		"road":
			await _road()
		"turn":
			await _turn()
		"sides":
			await _sides()
		"items":
			await _items()
		"flag":
			await _flag()
		"repair":
			await _repair()
		"build":
			await _build()
		"apiary":
			await _apiary()
		"promote":
			await _promote()
		"falcon":
			await _falcon()
		"traps":
			await _traps()
		"target":
			await _target()
		"wall":
			await _wall()
		"gate":
			await _gate()
		"gates":
			await _gates()
		"move":
			await _move()
		"demolish":
			await _demolish()
		"clear":
			await _clear()
		"tower":
			await _tower()
		"group":
			await _group()
		"fort":
			await _fort()
		"maps":
			await _maps()
		"journey":
			await _journey()
		"campaign":
			await _campaign()
		"night":
			await _night()
		"herd":
			await _herd()
		"shepherd":
			await _shepherd()
		"trades":
			await _trades()
		"helpers":
			await _helpers()
		"lightning":
			await _lightning()
		"shrine":
			await _shrine()
		"storm":
			await _storm()
		"bees":
			await _bees()
		"warriors":
			await _warriors()
		"pack":
			await _pack()
		"attack":
			await _attack()
		"menu":
			await _key(KEY_ESCAPE)
		"watch":
			await get_tree().create_timer(float(main._args.get("wait", "5"))).timeout
		"fire":
			await _fire()
		"day":
			var long := float(main._args.get("wait", "5"))
			create_tween().tween_method(func(hour: float): Daylight.held = fposmod(hour, 1.0), 0.06, 1.06, long)
			await get_tree().create_timer(long).timeout
		"birds":
			for node in main.world.find_children("*", "Wildlife", true, false):
				node.set_out(main.camera.visible_rect())
			await get_tree().create_timer(float(main._args.get("wait", "6"))).timeout
		"saves":
			await _saves()
		"charge":
			await _charge()
		"victory":
			main.world.enemy_ai.camp().take_damage(100000, null)
			await get_tree().create_timer(1.0).timeout
			if main._args.has("again"):
				var button: Button = main.hud._end.find_children("*", "Button", true, false)[0]
				reparent(get_tree().root)  # survive the scene reload to look at the new one
				var at := button.get_global_rect().get_center()
				_mouse_motion(at)
				_mouse_button(at, true)
				await _frames(1)
				_mouse_button(at, false)
				await _frames(5)
				var fresh = get_tree().current_scene
				print("After 'Play again': new scene=%s finished=%s camp=%s" % [fresh != main, fresh.world.finished, fresh.world.enemy_ai.camp() != null])
				get_tree().quit()  # the new scene would run this demo again
		_:
			await _select_move()
	done = true


func _maps() -> void:
	reparent(get_tree().root)  # survives the change of scenes
	var menu: MapMenu = main.get_children().filter(func(n): return n is MapMenu)[0]
	menu.open(MapMenu.Page.SCENARIOS)
	await _frames(5)  # the cards find their places
	var cards := menu.cards
	print("Cards in the menu: ", cards.size())
	await _press_button(cards[int(main._args.get("card", "6"))])
	await _frames(10)
	main = get_tree().current_scene
	var world: World = main.world
	print("Playing: ", tr(world.map.title_key))
	await _press_button(main.hud._maps)
	print("The question is shown: %s, the game waits: %s" % [main.hud.menu != null, world.paused])
	await _press_button(main.hud.menu.find_children("*", "Button", true, false)[0])
	print("After 'Stay': question %s, the game waits: %s" % [main.hud.menu != null, world.paused])
	world.enemy_ai.camp().take_damage(100000, null)
	await get_tree().create_timer(1.0).timeout
	await _press_button(main.hud._end.find_children("*", "Button", true, false)[1])
	await _frames(10)
	main = get_tree().current_scene
	print("Back in the menu: %s" % (main.world == null))
	get_tree().quit()


## Clicks everything a player would click; only the time between the goals is skipped.
func _campaign() -> void:
	reparent(get_tree().root)  # survives the change of scenes
	Campaign.forget()
	var menu: MapMenu = main.get_children().filter(func(n): return n is MapMenu)[0]
	await _press_button(menu._front.find_children("*", "Button", true, false).filter(func(b): return b.text == tr("MENU_CAMPAIGN"))[0])
	await _shot("1-campaign")
	await _press_button(menu.missions["meadow"])
	await _frames(20)
	main = get_tree().current_scene
	var world: World = main.world
	print("Playing: %s, the village waits: %s" % [tr(world.map.title_key), world.paused])
	await _shot("2-story")
	while main.hud._story != null:
		await _press_button(main.hud._story._next)
	print("After the story the village waits: %s" % world.paused)
	await _frames(20)
	await _shot("3-first-goal")
	world.enemy_ai.time_to_raid = 1e9
	world.bank.add(&"milk", 400)
	main.selection.set_selection([world._first_building(&"barn", World.PLAYER)])
	await _frames(5)
	await _press_button(main.hud._actions.find_children("*", "Button", true, false)[0])
	_pass(world, func(): return world.quest.stage == 1, 60.0)
	world.plan_road(world.road_line(Vector2i(15, 18), Vector2i(20, 18)))
	world.order_road(world.idle_builders())
	_pass(world, func(): return world.quest.reached[0], 60.0)
	await _frames(20)
	await _shot("4-road-done")
	world._build_near(&"hunters_hut", Vector2(20, 20), World.PLAYER)
	for i in 5:
		world.spawn_unit(&"archer", Vector2(16.5 + i * 0.7, 20.5), World.PLAYER)
	_pass(world, func(): return world.quest.sent == 1, 60.0)
	await _frames(20)
	await _shot("5-raid")
	while not world.finished and world.time < 600.0:
		_pass(world, func(): return world.finished, 10.0)
		var foes := world.units.filter(func(u): return EnemyDirector.is_raider(u))
		if not foes.is_empty():
			world.order_charge(world.units.filter(func(u): return u.owner_id == World.PLAYER and u.def.damage > 0 and not u.def.is_animal), foes[0].grid_pos)
		await _frames(1)
	print("Mission over after %d s, won: %s" % [world.time, world.won])
	await _frames(20)
	await _shot("6-ending")
	while main.hud._story != null:
		await _press_button(main.hud._story._next)
	await _frames(10)
	await _shot("7-who-goes")
	var people: Array = main.hud._end.people
	await _press_button(people[0])
	await _press_button(people[people.size() - 1])
	var party: Array = Campaign.progress()["meadow"]["party"].map(func(p): return p["name"])
	print("They go on: ", party)
	await _press_button(main.hud._end.find_children("*", "Button", true, false).filter(func(b): return b.text.begins_with(tr("CAMPAIGN_NEXT").get_slice("%", 0)))[0])
	await _frames(20)
	main = get_tree().current_scene
	world = main.world
	while main.hud._story != null:
		await _press_button(main.hud._story._next)
	await _frames(20)
	print("Playing: %s, with us: %s" % [tr(world.map.title_key), world.units.filter(func(u): return u.owner_id == World.PLAYER and u.display_name in party).map(func(u): return u.display_name)])
	await _shot("8-second-mission")
	get_tree().quit()


## The second half of the campaign, clicked: a cart, a mound, a question and the end.
## Start with --chapter=marsh --story=1
func _journey() -> void:
	reparent(get_tree().root)  # survives the change of scenes
	Campaign.forget()
	for id: String in ["meadow", "milk_valley", "golden_fields", "wolf_ravines"]:
		Campaign.finish(id, [], [])
	var world: World = main.world
	await _read_on()
	for id: StringName in [&"herbalist", &"swordsman", &"swordsman", &"shieldbearer", &"marksman", &"marksman", &"guard", &"axeman", &"healer", &"swordsman", &"marksman"]:
		world.spawn_unit(id, world.map.start_camera, World.PLAYER)
	_pass(world, func(): return world.quest.stage == 1, 10.0)
	await _frames(20)
	var goal: Control = main.hud._goals.get_child(0)
	var before: Vector2 = main.camera.position
	_mouse_motion(goal.get_global_rect().get_center())
	await _click(goal.get_global_rect().get_center())
	await _frames(40)
	var cart: Cart = world.carts[0]
	print("A click on the goal: the camera went %d and is %d from the cart" % [main.camera.position.distance_to(before), main.camera.position.distance_to(Iso.grid_to_world(cart.grid_pos))])
	await _shot("1-cart")
	var army := world.units.filter(func(u): return u.owner_id == World.PLAYER and not u.def.is_animal and Library.trade(u.def) != &"woodcutter")
	var go := func(at: Vector2, near: float):
		var idle := army.filter(func(u): return World.alive(u) and u.order == Unit.Order.NONE and u.grid_pos.distance_to(at) > near)
		if not idle.is_empty():
			world.order_charge(idle, at)
	while world.quest.stage == 1 and not world.finished and world.time < 600.0:
		go.call(cart.grid_pos, 3.0)
		_pass(world, func(): return world.quest.stage != 1, 2.0)
		await _frames(1)
	print("The cart is home after %d s: %s" % [world.time, cart.arrived])
	while not world.finished and world.time < 900.0:
		go.call(Quest.point(world.quest.places()["mound"]["cell"]), 4.0)
		_pass(world, func(): return world.finished, 2.0)
		await _frames(1)
	print("Mission over after %d s, won: %s" % [world.time, world.won])
	await _frames(20)
	await _press_button(main.hud._story._skip)
	await _frames(5)
	await _shot("2-question")
	await _press_button(main.hud._story._answers.get_children().filter(func(b): return b is Button)[1])
	await _shot("3-answer")
	await _read_on()
	print("Decided: ", Campaign.choice("marsh"))
	await _press_button(_end_button(tr("CAMPAIGN_NEXT").get_slice("%", 0)))
	await _frames(20)
	main = get_tree().current_scene
	world = main.world
	print("Playing: %s, choices: %s, milk: %d" % [tr(world.map.title_key), world.setup.choices, world.bank.get_amount(&"milk")])
	await _read_on()
	for id: String in ["pass", "kupala"]:
		Campaign.finish(id, [], [])
	main._play(Campaign.setup_for("stronghold"))
	await _frames(20)
	main = get_tree().current_scene
	world = main.world
	await _read_on()
	while world.quest.stage < 2:
		world.quest._enter(world.quest.stage + 1)
	await _frames(5)
	world.units.filter(func(u): return u.def.yields > 0.0)[0].take_damage(5000, null)
	_pass(world, func(): return world.finished, 3.0)
	await _frames(20)
	print("The last mission is won: ", world.won)
	await _shot("4-chief")
	await _read_on()
	await _frames(20)
	await _shot("5-everybody")
	await _press_button(_end_button(tr("MENU_CAMPAIGN")))
	await _frames(20)
	main = get_tree().current_scene
	var menu: MapMenu = main.get_children().filter(func(n): return n is MapMenu)[0]
	print("Back in the menu, missions open: %d of %d" % [menu.missions.values().filter(func(b): return not b.disabled).size(), menu.missions.size()])
	await _shot("6-menu")
	get_tree().quit()


func _read_on() -> void:
	while main.hud._story != null:
		await _press_button(main.hud._story._next)


func _end_button(text: String) -> Button:
	return main.hud._end.find_children("*", "Button", true, false).filter(func(b): return b.text.begins_with(text))[0]


func _night() -> void:
	var world: World = main.world
	var barn := world._first_building(&"barn", World.PLAYER)
	var home := barn.door_point()
	var tower: Tower = world._build_near(&"watchtower", home + Vector2(-5, -6), World.PLAYER)
	var people := []
	for id: StringName in [&"swordsman", &"shieldbearer", &"warrior", &"guard", &"javelineer", &"marksman", &"archer", &"healer", &"swordsman", &"axeman", &"marksman"]:
		people.append(world.spawn_unit(id, home + Vector2(-3 + people.size() % 4, 1 + people.size() / 4), World.PLAYER))
	world.order_enter([people.pop_at(6)], tower)
	var raiders := func(): return world.units.filter(func(u): return EnemyDirector.is_raider(u) and not u.dead)
	var close := func(): return raiders.call().any(func(u): return u.grid_pos.distance_to(home) < 11.0)
	while world.quest.sent < 2 or not close.call():
		_pass(world, func(): return world.quest.sent == 2 and close.call(), 5.0)
		if not raiders.call().is_empty() and world.quest.sent < 2:
			world.order_charge(people.filter(func(u): return World.alive(u) and u.order == Unit.Order.NONE), raiders.call()[0].grid_pos)
		elif world.quest.sent < 2:
			world.order_move(people.filter(World.alive), home + Vector2(-2, 1))
	var near: Unit = raiders.call().filter(func(u): return u.grid_pos.distance_to(home) < 11.0)[0]
	world.order_charge(people.filter(World.alive), near.grid_pos)
	_pass(world, func(): return raiders.call().any(func(u): return u.hp < u.def.max_hp), 12.0)
	main.hud._speech.visible = false
	main.camera.position = Iso.grid_to_world(near.grid_pos.lerp(home, 0.4))
	await get_tree().create_timer(2.0).timeout
	print("Night: %d s, raiders %d, ours %d" % [world.time, raiders.call().size(), people.filter(World.alive).size()])


func _pass(world: World, until: Callable, seconds: float) -> void:
	for i in int(seconds / World.STEP):
		if until.call():
			return
		world.tick(World.STEP)


func _shot(picture: String) -> void:
	if not main._args.has("shots") and _shots == "":
		return
	_shots = _shots if _shots != "" else String(main._args["shots"])
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_shots.path_join(picture + ".png"))


func _saves() -> void:
	reparent(get_tree().root)  # survives the change of scenes
	var world: World = main.world
	main.selection.set_selection(world.units.filter(func(u): return u.owner_id == world.me and not u.def.is_animal))
	var before := world.units.size()
	await _key(KEY_1, true)
	await _key(KEY_F5)
	print("Saved at %.1f s with %d people and cows: %s" % [world.time, before, SaveFile.header(SaveFile.QUICK)])
	for i in 30 * 60:
		world.tick(World.STEP)
	print("Later it is %.1f s" % world.time)
	await _key(KEY_F9)
	await _frames(20)
	main = get_tree().current_scene
	world = main.world
	print("Loaded: %.1f s, %d people and cows, groups %s" % [world.time, world.units.size(), main.selection.groups])
	await _key(KEY_1)
	print("Selected with 1: ", main.selection.selected.size())
	main._picture_taken = false
	main._args.erase("demo")
	await main._take_screenshot(String(main._args["screenshot"]))


func _charge() -> void:
	var world: World = main.world
	var people := world.units.filter(func(u): return u.owner_id == world.me and u.def.damage > 0)
	var camp := world.enemy_ai.camp()
	for i in 10:
		people.append(world.spawn_unit([&"warrior", &"archer"][i % 2], camp.center_grid() + Vector2(9.0 + i % 3, 6.0 + i / 3), world.me))
	main.camera.look_at_point(camp.position)
	main.selection.set_selection(people.slice(-10))
	await _frames(5)
	await _key(KEY_F)
	var at := camp.center_grid() + Vector2(4.0, 3.0)
	await _click(_screen(Iso.grid_to_world(at)))
	print("Charging: ", people.slice(-10).map(func(u): return u.is_charging()))
	await get_tree().create_timer(float(main._args.get("wait", "3"))).timeout


func _press_button(button: Button) -> void:
	print("Button: ", button.text)
	var at := button.get_global_rect().get_center()
	_mouse_motion(at)
	await _click(at)


func _pack() -> void:
	var world: World = main.world
	var at := Iso.world_to_grid(main.camera.position)
	var people := []
	for pair in [[&"archer", &"wolf"], [&"hunter", &"wolf"], [&"archer", &"falcon"], [&"woodcutter", &"dog"]]:
		var person := world.spawn_unit(pair[0], at + Vector2(people.size() * 1.3, 0.0), World.PLAYER)
		world.pick_up(person, world.spawn_companion(pair[1], person.grid_pos + Vector2(0.5, 0.8), World.PLAYER))
		people.append(person)
	main.selection.set_selection(people)
	if main._args.has("raid"):
		for i in int(main._args["raid"]):
			world.spawn_unit(&"bandit", at + Vector2(7.0, i * 1.2 - 1.0), World.ENEMY).ai_mode = "raid"
	else:
		world.order_move(people, at + Vector2(5.0, 3.0))
	await get_tree().create_timer(float(main._args.get("wait", "2"))).timeout
	print(world.companions.map(func(a): return "%s %s" % [a.display_name, a.state]))


func _warriors() -> void:
	var world: World = main.world
	var at := Iso.world_to_grid(main.camera.position)
	var people := []
	var fight: bool = main._args.has("raid")
	if main._args.has("hut"):
		var c: PackedStringArray = String(main._args["hut"]).split(",")
		world.spawn_building(&"warriors_hut", Vector2i(int(c[0]), int(c[1])), int(c[2]), World.PLAYER)
	for id in [&"warrior", &"swordsman", &"shieldbearer", &"spearman", &"javelineer", &"guard"]:
		var i := people.size() - 2.5
		var person := world.spawn_unit(id, at + (Vector2(0.0, i * 1.7) if fight else Vector2(i, -i) * 1.2), World.PLAYER)
		person.facing = Vector2(1.0, 0.0) if fight or people.size() % 2 == 0 else Vector2(0.0, 1.0)
		people.append(person)
	if main._args.has("pick"):
		main.selection.set_selection([people[int(main._args["pick"])]])
	for i in int(main._args.get("raid", "0")):
		var bandit := world.spawn_unit(&"bandit", at + Vector2(3.0, (i - 2.5) * 1.7), World.ENEMY)
		bandit.hp = 200
		bandit.attack(people[i % 6])
	await get_tree().create_timer(float(main._args.get("wait", "2"))).timeout


func _trades() -> void:
	var world: World = main.world
	world.enemy_ai.time_to_raid = 600.0
	var at := Iso.world_to_grid(main.camera.position) + Vector2(-4.0, 8.5)  # an empty meadow
	main.camera.position = Iso.grid_to_world(at + Vector2(0.4, 0.4))
	var rows := [
		[World.PLAYER, [&"carpenter", &"axeman", &"healer", &"witch", &"marksman", &"hunter", &"head_shepherd", &"beekeeper"]],
		[World.PLAYER, [&"swordsman", &"shieldbearer", &"javelineer", &"guard", &"volkhv", &"cloud_chaser", &"storyteller", &"skomorokh"]],
		[World.PLAYER, [&"woodcutter", &"herbalist", &"archer", &"shepherd", &"warrior", &"spearman", &"priest", &"minstrel"]],
		[World.ENEMY, [&"bandit", &"bandit_archer", &"woodcutter", &"archer", &"warrior", &"spearman", &"guard"]],
	]
	for r in rows.size():
		var ids: Array = rows[r][1]
		for i in ids.size():
			var place := at + Vector2(1, -1) * (i - (ids.size() - 1) / 2.0) * 0.85 + Vector2(1, 1) * float([3.0, 1.5, 0.0, -1.7][r])
			var person := world.spawn_unit(ids[i], place, rows[r][0])
			person.facing = Vector2(1, 0) if i < ids.size() / 2.0 else Vector2(0, 1)
			person._think = 1e9  # nobody starts a fight
	await get_tree().create_timer(float(main._args.get("wait", "1.5"))).timeout


## The meadow beside the first huts, where nothing hides the people.
func _open_ground() -> Vector2:
	var at := Iso.world_to_grid(main.camera.position) + Vector2(-3.6, 4.4)
	main.camera.position = Iso.grid_to_world(at + Vector2(0.8, 0.8))
	return at


func _helpers() -> void:
	var world: World = main.world
	world.enemy_ai.time_to_raid = 600.0
	var at := _open_ground()
	var fighters: Array = []
	for i in 4:
		var person := world.spawn_unit([&"warrior", &"axeman", &"spearman", &"warrior"][i], at + Vector2(0.4 * absf(i - 1.5), (i - 1.5) * 1.3), World.PLAYER)
		person.hp = roundi(person.def.max_hp * 0.55)
		fighters.append(person)
	var helpers: Array = []
	for id in String(main._args.get("who", "herbalist,minstrel")).split(","):
		helpers.append(world.spawn_unit(StringName(id), at + Vector2(-1.8, helpers.size() * 1.6 - 0.8), World.PLAYER))
	for i in int(main._args.get("raid", "5")):
		var bandit := world.spawn_unit(&"bandit", at + Vector2(3.4, (i - 2.0) * 1.1), World.ENEMY)
		bandit.hp = 200
		bandit.attack(fighters[i % 4])
	world.order_attack(fighters + helpers, world.units[-1])
	main.selection.set_selection([helpers[0]])
	await get_tree().create_timer(float(main._args.get("wait", "3"))).timeout
	for h in helpers:
		print("%s: %s" % [h.display_name, h.status_text().replace("\n", " | ")])


func _lightning() -> void:
	var world: World = main.world
	world.enemy_ai.time_to_raid = 600.0
	var at := _open_ground()
	var priest := world.spawn_unit(StringName(main._args.get("who", "priest")), at + Vector2(-2.0, 0.0), World.PLAYER)
	var foes: Array = []
	for i in 5:
		var bandit := world.spawn_unit(&"bandit", at + Vector2(2.6, 0.0) + Vector2.from_angle(i * 1.3) * 0.8, World.ENEMY)
		bandit._think = 1e9
		foes.append(bandit)
	if main._args.has("house"):
		world.spawn_building(&"hunters_hut", Iso.cell_of(at) + Vector2i(2, -1), BuildingDef.Front.LEFT, World.ENEMY)
	main.selection.set_selection([priest])
	world.order_attack([priest], world.buildings[-1] if main._args.has("house") else foes[0])
	if main._args.get("wait", "") == "strike":  # until the first bolt is in the air
		var house: Building = world.buildings[-1]
		var whole := house.hp
		while house.hp >= whole:
			await get_tree().process_frame
		await _frames(2)
	else:
		await get_tree().create_timer(float(main._args.get("wait", "3"))).timeout
	print("%s | bandits %s" % [priest.status_text().replace("\n", " | "), foes.map(func(f): return f.hp if World.alive(f) else 0)])


func _storm() -> void:
	var world: World = main.world
	world.enemy_ai.time_to_raid = 600.0
	var camp := world.enemy_ai.camp()
	var gate: Wall = world.buildings.filter(func(b): return b is Wall and b.is_gate())[0]
	var way := (gate.center_grid() - camp.center_grid()).normalized()
	way = Vector2(roundf(way.x), roundf(way.y)).normalized()
	var at := gate.center_grid() + way * 4.5
	var army: Array = []
	var ids := [&"swordsman", &"shieldbearer", &"axeman", &"guard", &"swordsman", &"javelineer", &"marksman", &"archer", &"priest", &"healer", &"storyteller", &"witch"]
	for i in ids.size():
		army.append(world.spawn_unit(ids[i], world.free_ground(at + way * (i / 4) * 1.1 + way.orthogonal() * (i % 4 - 1.5) * 1.1), World.PLAYER))
	main.camera.position = Iso.grid_to_world(gate.center_grid() + way * 0.5)
	world.order_attack(army, camp)
	if main._args.has("look"):
		main.selection.set_selection(world.buildings.filter(func(b): return b.owner_id == World.ENEMY and b.def.id == StringName(main._args["look"])).slice(0, 1))
	var left := float(main._args.get("wait", "3"))
	if main._args.has("count"):
		while left > 0.0 and not world.finished:
			world.tick(1.0 / 30.0)
			left -= 1.0 / 30.0
		print("%.0f s, won %s, %d of %d are left, healed %d" % [world.time, world.won, army.filter(func(u): return World.alive(u)).size(), army.size(), world.healed_total])
		return
	await get_tree().create_timer(left).timeout


func _shrine() -> void:
	var world: World = main.world
	world.enemy_ai.time_to_raid = 600.0
	var at := _open_ground()
	var spot := Iso.cell_of(at) + Vector2i(1, 0)
	var shrine := world.spawn_building(&"shrine", spot, int(main._args.get("front", "0")) as BuildingDef.Front, World.PLAYER)
	var ids := [&"priest", &"minstrel", &"volkhv", &"skomorokh"]
	for i in ids.size():
		var person := world.spawn_unit(ids[i], world.free_ground(shrine.door_point() + Vector2(1.0 * (i - 1.5), 0.6 * (i % 2)) + Vector2(0.6, 0.6)), World.PLAYER, shrine)
		person.facing = Vector2(1, 1)
	var wood := world.units.filter(func(u): return u.def.id == &"woodcutter")
	main.selection.set_selection([wood[0]] if main._args.has("pick") else [shrine])
	await get_tree().create_timer(float(main._args.get("wait", "2"))).timeout


func _fire() -> void:
	var world: World = main.world
	world.enemy_ai.time_to_raid = 600.0
	var houses := world.buildings.filter(func(b): return b.owner_id == World.PLAYER and World.is_house(b))
	for i in houses.size():
		houses[i].hp = int(houses[i].def.max_hp * [0.42, 0.12, 0.25][i % 3])
		houses[i]._overlay.queue_redraw()
	await get_tree().create_timer(float(main._args.get("wait", "2"))).timeout
	if main._args.has("fall"):
		world.destroy_building(houses[0])
		await get_tree().create_timer(float(main._args["fall"])).timeout


func _bees() -> void:
	var world: World = main.world
	world.enemy_ai.time_to_raid = 600.0
	var spot := world.flower_meadow[world.flower_meadow.size() / 2]
	for c in world.flower_meadow:
		if world.can_place(Library.building(&"apiary"), c, BuildingDef.Front.RIGHT) == "":
			spot = c
			break
	var hives := world.spawn_building(&"apiary", spot, BuildingDef.Front.RIGHT, World.PLAYER)
	var at := hives.center_grid() + Vector2(2.5, 1.0)
	main.camera.position = Iso.grid_to_world(at)
	for i in 3:
		world.spawn_unit(&"cow", world.free_ground(at + Vector2.from_angle(i * 1.1) * 2.2), World.PLAYER)
	var keeper := world.spawn_unit(StringName(main._args.get("who", "beekeeper")), at, World.PLAYER)
	main.selection.set_selection([keeper])
	await get_tree().create_timer(float(main._args.get("wait", "3"))).timeout
	print(keeper.status_text().replace("\n", " | "))
	print(hives.status_text().replace("\n", " | "))


func _shepherd() -> void:
	var world: World = main.world
	world.enemy_ai.time_to_raid = 600.0
	var at := Iso.world_to_grid(main.camera.position)
	var shepherd := world.spawn_unit(StringName(main._args.get("who", "shepherd")), at, World.PLAYER)
	world.pick_up(shepherd, world.spawn_companion(&"dog", at + Vector2(0.5, 0.5), World.PLAYER))
	main.selection.set_selection([shepherd])
	if main._args.has("stray"):
		var cow := world.spawn_unit(&"cow", at + Vector2(3.0, -2.0), World.WILD)
		await _frames(3)
		_mouse_motion(_screen(cow.position + Vector2(0.0, -20.0)))
		await _click(_screen(cow.position + Vector2(0.0, -20.0)), false, MOUSE_BUTTON_RIGHT)
		print("Order: %s" % shepherd.status_text().replace("\n", " | "))
		await get_tree().create_timer(float(main._args.get("wait", "2"))).timeout
		print("Owner %d, %s, %s" % [cow.owner_id, cow.display_name, cow.status_text().replace("\n", " | ")])
		return
	await get_tree().create_timer(float(main._args.get("wait", "2"))).timeout
	print(shepherd.status_text().replace("\n", " | "))


func _herd() -> void:
	var world: World = main.world
	var cows := world.units.filter(func(u): return u is Cow and u.owner_id == World.PLAYER)
	var middle: Vector2 = cows[0].grid_pos
	for c in world.pathfinder.spread_cells(Iso.cell_of(middle), 60):
		var spot := Iso.cell_center(c)
		if cows.size() < 9 and world.units.all(func(u): return u.grid_pos.distance_to(spot) > 1.3):
			cows.append(world.spawn_unit(&"cow", spot, World.PLAYER))
	main.camera.position = Iso.grid_to_world(middle)
	await get_tree().create_timer(float(main._args.get("wait", "3"))).timeout
	await _click(_screen(cows[0].position + Vector2(0.0, -30.0)))
	print("Selected: %s, coats: %s" % [main.selection.selected.map(func(n): return n.display_name), cows.map(func(c): return c.visual_id)])


func _double() -> void:
	var world: World = main.world
	for at in [Vector2(18.5, 14.5), Vector2(19.5, 17.5), Vector2(14.5, 18.5), Vector2(30.5, 30.5)]:
		world.spawn_unit(&"woodcutter", at, World.PLAYER)
	world.spawn_unit(&"axeman", Vector2(17.5, 19.5), World.PLAYER)
	await _frames(2)
	var person: Unit = world.units.filter(func(u): return u.def.id == &"woodcutter")[0]
	var at := _screen(person.position + Vector2(0, -50))
	await _click(at)
	print("After one click: ", main.selection.selected.map(func(n): return n.display_name))
	_mouse_button(at, true, MOUSE_BUTTON_LEFT, false, true)
	await _frames(1)
	_mouse_button(at, false)
	await _frames(2)
	print("After a double click: %s of %d woodcutters, one is off the screen" % [main.selection.selected.map(func(n): return "%s (%s)" % [n.display_name, n.def.id]), world.count_units(&"woodcutter")])


func _road() -> void:
	var world: World = main.world
	await _look_at(Vector2(20.0, 17.0))
	var people := await _select_woodcutters(2)
	await _press("build_road")
	print("Hint: ", main.hud._placing_hint.text)
	var from := _screen(Iso.grid_to_world(Vector2(16.5, 20.5)))
	var to := _screen(Iso.grid_to_world(Vector2(21.5, 16.5)))
	_mouse_motion(from)
	_mouse_button(from, true)
	await _frames(1)
	_mouse_motion(to)
	await _frames(2)
	if main._args.has("draw"):
		return
	_mouse_button(to, false)
	await _frames(2)
	print("Planned: %d cells, orders: %s" % [world.road_plan.size(), people.map(func(u): return Unit.Order.keys()[u.order])])
	await _click(_screen(Iso.grid_to_world(Vector2(24.5, 15.5))), false, MOUSE_BUTTON_RIGHT)
	print("Road mode after a right click: ", main.selection.paving)
	await get_tree().create_timer(float(main._args.get("wait", "8"))).timeout
	print("Still to lay: %d, %s" % [world.road_plan.size(), main.hud._status.text])


func _wall() -> void:
	var world: World = main.world
	world.enemy_ai.time_to_raid = 600.0
	world.bank.add(&"milk", 200)
	await _look_at(Vector2(17.0, 21.0))
	await _select_woodcutters(2)
	await _press("build_palisade")
	var from := _screen(Iso.grid_to_world(Vector2(11.5, 20.5)))
	var to := _screen(Iso.grid_to_world(Vector2(20.5, 17.5)))
	_mouse_motion(from)
	_mouse_button(from, true)
	await _frames(1)
	_mouse_motion(to)
	await _frames(2)
	print("Hint: ", main.hud._placing_hint.text)
	if main._args.has("draw"):
		return
	_mouse_button(to, false)
	await _frames(2)
	print("Sites: %d, milk left %d, orders %s" % [world.buildings.filter(func(b): return b is Wall).size(), world.bank.get_amount(&"milk"), main.selection.own_units().map(func(u): return Unit.Order.keys()[u.order])])
	await _click(_screen(Iso.grid_to_world(Vector2(20.5, 18.5))), false, MOUSE_BUTTON_RIGHT)
	print("After a right click on a piece: %d sites, milk %d" % [world.buildings.filter(func(b): return b is Wall and not b.dead).size(), world.bank.get_amount(&"milk")])
	await _click(_screen(Iso.grid_to_world(Vector2(24.5, 15.5))), false, MOUSE_BUTTON_RIGHT)
	print("Palisade mode after a right click elsewhere: ", main.selection.walling)
	await get_tree().create_timer(float(main._args.get("wait", "12"))).timeout
	print("Finished pieces: ", world.buildings.filter(func(b): return b is Wall and b.constructed).size())


func _gate() -> void:
	var world: World = main.world
	world.bank.add(&"milk", 200)
	await _look_at(Vector2(16.0, 19.0))
	await _select_woodcutters(2)
	await _press("build_gate")
	var at := _screen(Iso.grid_to_world(Vector2(15.5, 21.5)))
	_mouse_motion(at)
	await _frames(2)
	print("Gate front %s, %s" % [BuildingDef.Front.keys()[main.selection._ghost_front], "fits" if main.selection._ghost_ok else main.selection.ghost_error])
	await _key(KEY_R)
	_mouse_motion(at + Vector2(1, 0))
	await _frames(2)
	print("After R: front %s, %s" % [BuildingDef.Front.keys()[main.selection._ghost_front], "fits" if main.selection._ghost_ok else main.selection.ghost_error])
	if main._args.has("ghost"):
		return
	await _click(at)
	var gate := world.buildings[-1]
	print("Placed: %s, passage %s, road under it: %s" % [gate.def.id, gate.passage(), world.map.is_road(gate.passage())])
	await get_tree().create_timer(float(main._args.get("wait", "3"))).timeout


func _gates() -> void:
	var world: World = main.world
	world.enemy_ai.time_to_raid = 600.0
	var gates: Array[Wall] = []
	for i in 3:
		var gate: Wall = world.spawn_building(&"gate", Vector2i(13 + i * 3, 21), BuildingDef.Front.LEFT, World.PLAYER)
		gates.append(gate)
	for x in [12, 22]:
		world.spawn_building(&"palisade", Vector2i(x, 21), BuildingDef.Front.RIGHT, World.PLAYER)
	await _look_at(Vector2(17.0, 22.0))
	for i in 3:
		await _click(_screen(gates[i].position + Vector2(0.0, -60.0)))
		await _press("gate_" + ["auto", "open", "shut"][i])
		print("%s: %s" % [gates[i].display_name, gates[i].status_text()])
	await _click(_screen(gates[1].position + Vector2(0.0, -60.0)))
	await get_tree().create_timer(float(main._args.get("wait", "1"))).timeout
	print("Open: ", gates.map(func(g): return g.open))


func _move() -> void:
	var world: World = main.world
	world.enemy_ai.time_to_raid = 600.0
	var b := world._first_building(StringName(main._args.get("what", "woodcutters_hut")), World.PLAYER)
	var origin := GrassField.NONE
	var side := b.front
	var best := INF
	for y in world.map.height:
		for x in world.map.width:
			for front in b.def.sides():
				var away := Vector2(x, y).distance_to(Vector2(b.cell))
				if away > 4.0 and away < best and world.can_place(b.def, Vector2i(x, y), front, b) == "":
					best = away
					origin = Vector2i(x, y)
					side = front
	print("%s: %s -> %s" % [b.display_name, b.cell, origin])
	await _look_at((Vector2(b.cell) + Vector2(origin)) * 0.5 + Vector2.ONE)
	await _click(_screen(b.pick_rect().get_center()))
	await _press("move")
	_mouse_motion(_screen(Iso.grid_to_world(Vector2(origin) + Vector2(b.def.plot(side)) * 0.5)))
	await _frames(3)
	print("Ghost: %s %s" % [main.selection.ghost_error, main.hud._placing_hint.text])
	if main._args.has("stop"):
		return
	await _click(_screen(Iso.grid_to_world(Vector2(origin) + Vector2(b.def.plot(side)) * 0.5)))
	print("Now at %s, built: %s, message: %s" % [b.cell, b.constructed, main.hud._toast.text])
	await get_tree().create_timer(float(main._args.get("wait", "1"))).timeout
	print("Built: %d%%, workers: %d" % [int(b.build_progress * 100.0), b.workers()])


func _demolish() -> void:
	var world: World = main.world
	world.enemy_ai.time_to_raid = 600.0
	var b := world._first_building(StringName(main._args.get("what", "woodcutters_hut")), World.PLAYER)
	await _look_at(b.center_grid())
	await _click(_screen(b.pick_rect().get_center()))
	var milk := world.bank.get_amount(&"milk")
	await _press("demolish")
	print("Asks: %s, stands: %s" % [main.hud._actions.find_child("demolish", true, false).text, not b.dead])
	if main._args.has("sure"):
		await _press("demolish")
		print("Milk: %d -> %d, message: %s" % [milk, world.bank.get_amount(&"milk"), main.hud._toast.text])
	await get_tree().create_timer(float(main._args.get("wait", "0.3"))).timeout


func _clear() -> void:
	var world: World = main.world
	world.enemy_ai.time_to_raid = 600.0
	var people := _builders(world)
	var at := Iso.cell_of(people[0].grid_pos)
	var best: Array[Vector2i] = []
	for dy in range(-6, 7):
		for dx in range(-6, 7):
			var from := at + Vector2i(dx, dy)
			var line := world.road_line(from, from + Vector2i(5, 3))
			if best.is_empty() and line.all(world.can_road):
				best = line
	for c in best:
		world.lay_road(c)
	print("Road: %d cells" % best.size())
	main.selection.set_selection(people)
	await _look_at(Vector2(best[4]) + Vector2(2.0, 2.0))
	await _press("clear_road")
	var from := _screen(Iso.grid_to_world(Iso.cell_center(best[1])))
	var to := _screen(Iso.grid_to_world(Iso.cell_center(best[-1])))
	_mouse_motion(from)
	await _frames(2)
	_mouse_button(from, true)
	_mouse_motion(to)
	await _frames(3)
	print("Hint: ", main.hud._placing_hint.text)
	if main._args.has("stop"):
		return
	_mouse_button(to, false)
	await _frames(3)
	print("Road left: %d cells" % best.filter(world.map.is_road).size())
	await get_tree().create_timer(float(main._args.get("wait", "0.5"))).timeout


func _builders(world: World) -> Array:
	return world.units.filter(func(u): return u.owner_id == World.PLAYER and u.def.build_rate > 0.0)


func _tower() -> void:
	var world: World = main.world
	world.enemy_ai.time_to_raid = 600.0
	for x in range(16, 19):
		world.lay_road(Vector2i(x, 19))
	await _look_at(Vector2(18.0, 18.0))
	var tower: Tower = world.spawn_building(&"watchtower", Vector2i(17, 17), BuildingDef.Front.LEFT, World.PLAYER)
	var people: Array = world.units.filter(func(u): return u.owner_id == World.PLAYER and not u.def.is_animal)
	main.selection.set_selection(people)
	await _click(_screen(tower.position + Vector2(0, -120)), false, MOUSE_BUTTON_RIGHT)
	print("Orders: ", people.map(func(u): return "%s (%s) %s" % [u.display_name, u.def.id, Unit.Order.keys()[u.order]]))
	await get_tree().create_timer(float(main._args.get("wait", "5"))).timeout
	print("In the tower: ", tower.guest.display_name if tower.guest != null else "nobody")
	await _click(_screen(tower.position + Vector2(0, -60)))
	print("Clicked on the tower: %s | %s" % [main.hud._name.text, main.hud._status.text.replace("\n", " | ")])
	if tower.guest != null:
		await _click(_screen(tower.guest.pick_rect().get_center()))
		print("Clicked on the person: %s | %s" % [main.hud._name.text, main.hud._status.text.replace("\n", " | ")])
	if main._args.has("down"):
		await _click(_screen(tower.position + Vector2(0, -60)))
		await _press("come_down")
		print("In the tower after the button: ", tower.guest.display_name if tower.guest != null else "nobody")
	if main._args.has("raid"):
		for i in 3:
			world.spawn_unit(&"bandit", Vector2(20.5 + i, 24.0), World.ENEMY).ai_mode = "raid"
		await get_tree().create_timer(float(main._args.get("raid", "3"))).timeout
		print("Bandits left: %d, tower %d/%d" % [world.count_alive(World.ENEMY) - 4, tower.hp, tower.def.max_hp])


func _group() -> void:
	var world: World = main.world
	world.enemy_ai.time_to_raid = 600.0
	world.bank.add(&"honey", 20)
	var crowd := [&"woodcutter", &"woodcutter", &"axeman", &"carpenter", &"archer", &"hunter", &"marksman"]
	for i in crowd.size():
		world.spawn_unit(crowd[i], Vector2(17.5 + i % 4, 18.0 + i / 4 * 1.3), World.PLAYER)
	await _look_at(Vector2(18.0, 18.0))
	var trade := StringName(main._args.get("trade", "woodcutter"))
	var person: Unit = world.units.filter(func(u): return u.def.id == trade)[-1]
	var at := _screen(person.position + Vector2(0, -70))
	await _click(at)
	_mouse_button(at, true, MOUSE_BUTTON_LEFT, false, true)
	await _frames(1)
	_mouse_button(at, false)
	await _frames(2)
	print("After a double click on a %s: %s" % [trade, main.selection.selected.map(func(n): return n.def.id)])
	var id := "promote_axeman" if trade == &"woodcutter" else "promote_marksman"
	await _press(id)
	print("Message: %s · honey left %d" % [main.hud._toast.text, world.bank.get_amount(&"honey")])
	print("Now: %s" % [main.selection.selected.map(func(n): return n.def.id)])
	await get_tree().create_timer(float(main._args.get("wait", "0.8"))).timeout


func _fort() -> void:
	var world: World = main.world
	world.enemy_ai.time_to_raid = 600.0
	var spec: Array = String(main._args.get("ring", "11,16,12,8")).split(",")
	var ring := Rect2i(int(spec[0]), int(spec[1]), int(spec[2]), int(spec[3]))
	var a := ring.position
	var b := ring.end - Vector2i.ONE
	for ends in [[a, Vector2i(b.x, a.y)], [Vector2i(b.x, a.y), b], [b, Vector2i(a.x, b.y)], [Vector2i(a.x, b.y), a]]:
		world.bank.add(&"milk", 500)
		for site in world.place_wall(world.plan_wall(world.road_line(ends[0], ends[1]))):
			site.add_work(1000.0)
	if main._args.has("tower"):
		world.bank.add(&"milk", 500)
		var def := Library.building(&"watchtower")
		var barn := world._first_building(&"barn", World.PLAYER).cell
		var plots: Array[Vector2i] = []
		for y in world.map.height:
			for x in world.map.width:
				if ring.has_point(Vector2i(x, y)) and world.can_place(def, Vector2i(x, y), def.front) == "":
					plots.append(Vector2i(x, y))
		plots.sort_custom(func(p, q): return Vector2(p).distance_to(barn) < Vector2(q).distance_to(barn))
		if plots.is_empty():
			print("No place for a tower")
		else:
			var tower: Tower = world.place_building(&"watchtower", plots[0], def.front)
			tower.add_work(1000.0)
			world.enter_tower(world.spawn_unit(&"archer", tower.door_point(), World.PLAYER), tower)
			print("Tower at ", plots[0])
	if main._args.has("raid"):
		for i in 4:
			world.spawn_unit(&"bandit", Vector2(b) + Vector2(-2.0 - i, 4.0), World.ENEMY).ai_mode = "raid"
	await get_tree().create_timer(float(main._args.get("wait", "1"))).timeout
	print("Walls: %d, gates %d, damaged %d" % [world.walls.size(), world.buildings.filter(func(x): return x is Wall and x.is_gate()).size(), world.buildings.filter(func(x): return x is Wall and x.hp < x.def.max_hp).size()])


func _turn() -> void:
	var world: World = main.world
	world.bank.add(&"milk", 100)
	await _look_at(Vector2(16.0, 19.0))
	for x in range(16, 21):
		world.lay_road(Vector2i(x, 22))
	await _select_woodcutters(2)
	await _press("build_hunters_hut")
	var plots := [Vector2(18.0, 21.0), Vector2(14.0, 18.0)]  # the second one is not under the panel
	for i in 2:
		_mouse_motion(_screen(Iso.grid_to_world(plots[i])))
		await _frames(2)
		print("Ghost over %s: front %s, %s" % [plots[i], BuildingDef.Front.keys()[main.selection._ghost_front], "fits" if main.selection._ghost_ok else main.selection.ghost_error])
	await _key(KEY_R)
	print("After R: front %s, %s" % [BuildingDef.Front.keys()[main.selection._ghost_front], main.hud._placing_hint.text.replace("\n", " | ")])
	if main._args.has("wrong"):
		return
	for i in 4:  # on through the other sides, back to the one that touches the road
		if not main.selection._ghost_ok:
			await _key(KEY_R)
	await _click(_screen(Iso.grid_to_world(plots[1])))
	var hut := world.buildings[-1]
	print("Placed: %s, front %s" % [hut.def.id, BuildingDef.Front.keys()[hut.front]])
	await get_tree().create_timer(float(main._args.get("wait", "1"))).timeout
	hut = world._first_building(&"woodcutters_hut", World.PLAYER)
	await _look_at(Vector2(15.0, 16.0))
	await _click(_screen(hut.position + Vector2(0, -60)))
	var before := hut.front
	await _press("turn")
	print("Forest hut turned: ", hut.front != before)


func _sides() -> void:
	var world: World = main.world
	world.enemy_ai.time_to_raid = 600.0
	world.bank.add(&"milk", 500)
	await _look_at(Vector2(12.5, 25.0) if main._args.has("ghost") else Vector2(10.5, 23.0))
	for i in range(3, 16):
		world.lay_road(Vector2i(i, 21))
	for i in range(16, 27):
		world.lay_road(Vector2i(9, i))
	await _select_first(&"woodcutter")
	await _press("build_hunters_hut")
	var work: PackedStringArray = String(main._args.get("work", "2")).split(",")  # how far each hut is
	var plots := {BuildingDef.Front.RIGHT: Vector2i(7, 18), BuildingDef.Front.LEFT: Vector2i(11, 19), BuildingDef.Front.FAR_LEFT: Vector2i(10, 23), BuildingDef.Front.FAR_RIGHT: Vector2i(6, 22)}
	for side: BuildingDef.Front in plots:
		if main.selection.placing == null:
			await _press("build_hunters_hut")
		_mouse_motion(_screen(Iso.grid_to_world(Vector2(plots[side]) + Vector2.ONE)))
		await _frames(2)
		for i in 4:
			if main.selection._ghost_front != side:
				await _key(KEY_R)
		if main._args.has("ghost") and side == BuildingDef.Front.FAR_LEFT:
			return
		var count := world.buildings.size()
		await _click(_screen(Iso.grid_to_world(Vector2(plots[side]) + Vector2.ONE)))
		var fits := world.buildings.size() > count
		print("Front %s: %s" % [BuildingDef.Front.keys()[side], "placed" if fits else main.hud._toast.text])
		if fits:
			var hut: Building = world.buildings[-1]
			hut.add_work(hut.def.build_time * float(work[world.buildings.size() % work.size()]))
			if main._args.has("ruins"):
				world.destroy_building(hut)
		await _frames(2)
	await _frames(40)
	if main._args.has("ruins"):
		await get_tree().create_timer(2.0).timeout


func _select_first(id: StringName) -> Unit:
	var u: Unit = main.world.units.filter(func(p): return p.def.id == id and p.owner_id == World.PLAYER)[0]
	main.selection.set_selection([u])
	await _frames(2)
	return u


func _items() -> void:
	var world: World = main.world
	world.enemy_ai.time_to_raid = 600.0
	var first := await _select_archer()
	var here := first.grid_pos
	await _look_at(here + Vector2(1.5, 1.5))
	var bow := world.spawn_item(&"raven_bow", here + Vector2(3.0, 0.0))
	var axe := world.spawn_item(&"oak_cleaver", here + Vector2(0.0, 3.0))
	await _frames(2)
	await _click(_screen(axe.position + Vector2(0, -20)), false, MOUSE_BUTTON_RIGHT)
	print("An axe for an archer: %s" % main.hud._toast.text)
	await _click(_screen(bow.position + Vector2(0, -20)), false, MOUSE_BUTTON_RIGHT)
	print("%s: %s" % [first.display_name, main.hud._status.text.replace("\n", " | ")])
	await get_tree().create_timer(4.0).timeout
	print("%s has %s" % [first.display_name, first.item.display_name if first.item != null else "nothing"])
	var second := world.spawn_unit(&"archer", here + Vector2(-1.0, 2.0), World.PLAYER)
	var better := world.spawn_item(&"doe_bow", here + Vector2(-1.0, 5.0))
	await get_tree().create_timer(float(main._args.get("wait", "5"))).timeout
	print("Without an order: %s has %s, the first bow is %s" % [
			(better.holder.display_name + " (%s)" % ("first" if better.holder == first else "second")) if better.holder != null else "nobody", better.display_name,
			"on the ground" if bow.is_lying() else "with %s" % ("the first" if bow.holder == first else "the second")])
	main.selection.set_selection([better.holder if better.holder != null else second])
	await _frames(2)


func _flag() -> void:
	var world: World = main.world
	world.enemy_ai.time_to_raid = 600.0
	world.bank.add(&"milk", 200)
	var hut := world._first_building(&"woodcutters_hut", World.PLAYER)
	await _look_at(hut.center_grid() + Vector2(1.0, 2.0))
	await _click(_screen(hut.position + Vector2(0, -60)))
	await _press("flag")
	print("Hint: ", main.hud._placing_hint.text)
	var goal := hut.center_grid() + Vector2(-0.5, 5.5)
	await _click(_screen(Iso.grid_to_world(goal)))
	print("Flag at %s, wanted %s" % [hut.rally, goal])
	await _press("recruit_woodcutter")
	var count := world.units.size()
	while world.units.size() == count:
		await _frames(5)
	await get_tree().create_timer(float(main._args.get("wait", "4"))).timeout
	print("The new one stands %.1f cells from the flag" % world.units[-1].grid_pos.distance_to(hut.rally))


func _repair() -> void:
	var world: World = main.world
	world.enemy_ai.time_to_raid = 600.0
	var barn := world._first_building(&"barn", World.PLAYER)
	barn.hp = barn.def.max_hp / 2
	await _look_at(barn.center_grid() + Vector2(1.0, 1.0))
	await get_tree().create_timer(float(main._args.get("wait", "5"))).timeout
	print("Barn %d of %d, builders: %s" % [barn.hp, barn.def.max_hp, world.units.filter(func(u): return u.def.build_rate > 0.0).map(func(u): return Unit.Order.keys()[u.order])])
	await _click(_screen(barn.position + Vector2(0, -150)))


func _look_at(point: Vector2) -> void:
	if not main._args.has("camera"):
		main.camera.position = Iso.grid_to_world(point)
		await _frames(2)


func _build() -> void:
	var world: World = main.world
	await _look_at(Vector2(17.0, 19.0))  # else the plot would be under the bottom panel
	var to_screen: Transform2D = main.camera.get_canvas_transform()
	var woodcutters := await _select_woodcutters(2)
	await _press("build_hunters_hut")
	print("Placing: ", main.selection.placing.id if main.selection.placing != null else "no")
	var before := world.buildings.size()
	await _click(to_screen * Iso.grid_to_world(Vector2(21.0, 21.0)))
	print("Away from a road: %s, message: %s" % ["refused" if world.buildings.size() == before else "PLACED", main.hud._toast.text])
	if main._args.has("refused"):
		return
	var plot := Iso.grid_to_world(Vector2(14.0, 21.0))
	_mouse_motion(to_screen * plot)
	await _frames(2)
	if main._args.has("ghost"):
		return  # screenshot of the placement ghost
	await _click(to_screen * plot)
	var site: Building = world.buildings[world.buildings.size() - 1]
	print("Placed: %s at %s constructed=%s milk=%d" % [site.def.id, site.cell, site.constructed, world.bank.get_amount(&"milk")])
	await get_tree().create_timer(float(main._args.get("wait", "6"))).timeout
	print("Build progress: %.0f%%, builders: %s" % [site.build_progress * 100.0, woodcutters.map(func(u): return Unit.Order.keys()[u.order])])


func _apiary() -> void:
	var world: World = main.world
	world.bank.add(&"milk", 100)
	await _look_at(Vector2(18.0, 17.0))  # else the plot would be under the bottom panel
	var to_screen: Transform2D = main.camera.get_canvas_transform()
	await _select_woodcutters(1)
	await _press("build_apiary")
	var before := world.buildings.size()
	await _click(to_screen * Iso.grid_to_world(Vector2(16.0, 17.0)))
	print("On plain grass: %s, message: %s" % ["refused" if world.buildings.size() == before else "PLACED", main.hud._toast.text])
	if main._args.has("refused"):
		return
	var plot := to_screen * Iso.grid_to_world(Vector2(21.0, 17.0))
	_mouse_motion(plot)
	await get_tree().create_timer(0.4).timeout
	print("Ghost: ", main.hud._placing_hint.text)
	if main._args.has("ghost"):
		return
	await _click(plot)
	var site: Building = world.buildings[world.buildings.size() - 1]
	print("On the flower meadow: %s at %s" % [site.def.id, site.cell])
	await get_tree().create_timer(float(main._args.get("wait", "2"))).timeout
	await _click(to_screen * (site.position + Vector2(0, -50)))
	print("Clicked on it: ", main.hud._status.text.replace("\n", " | "))


func _promote() -> void:
	var world: World = main.world
	world.bank.add(&"honey", 30)
	var person: Unit = (await _select_woodcutters(1))[0]
	for u in world.units:  # the others make room for the picture
		if u.owner_id == World.PLAYER and not u.def.is_animal and u != person:
			u.command_move(u.grid_pos + Vector2(-3.0, 1.0))
	main.camera.position = Iso.grid_to_world(person.grid_pos + Vector2(2.2, 2.2))  # the panel is tall
	await get_tree().create_timer(2.0).timeout
	var before := "%s, %s, face %s" % [person.display_name, person.def.id, person.face_id]
	await _press("promote_axeman")
	print("Promoted: %s -> %s, %s, face %s, honey left %d" % [before, person.display_name, person.def.id, person.face_id, world.bank.get_amount(&"honey")])
	await get_tree().create_timer(float(main._args.get("wait", "0.9"))).timeout


func _falcon() -> void:
	var world: World = main.world
	var hut := world.spawn_building(&"hunters_hut", Vector2i(13, 17), BuildingDef.Front.RIGHT, World.PLAYER)
	world.bank.add(&"milk", 100)
	await _look_at(Vector2(17.0, 21.0))  # else the falcon would wait under the bottom panel
	await _click(_screen(hut.position + Vector2(0, -60)))
	await _press("buy_falcon")
	print("Milk left: %d, %s" % [world.bank.get_amount(&"milk"), main.hud._kind.text])
	await get_tree().create_timer(Library.companion(&"falcon").recruit_time + 0.3).timeout
	var falcon := world.companions[0]
	var archer := await _select_archer()
	var before := archer.sight()
	await _click(_screen(falcon.position + Vector2(0, -12)), false, MOUSE_BUTTON_RIGHT)
	print("%s: %s" % [archer.display_name, main.hud._status.text])
	await get_tree().create_timer(float(main._args.get("wait", "5"))).timeout
	await _click(_screen(Iso.grid_to_world(Vector2(17.0, 18.5))), false, MOUSE_BUTTON_RIGHT)
	await get_tree().create_timer(2.6).timeout
	print("%s has %s, sees %d cells instead of %d" % [archer.display_name, archer.companion.display_name if archer.companion != null else "nothing", archer.sight(), before])


func _traps() -> void:
	var world: World = main.world
	world.bank.add(&"honey", 30)
	var archer := await _select_archer()
	await _press("promote_hunter")
	if main._args.has("group"):
		var hunters: Array = [archer, world.spawn_unit(&"hunter", archer.grid_pos + Vector2(1, 0), World.PLAYER), world.spawn_unit(&"hunter", archer.grid_pos + Vector2(0, 1), World.PLAYER)]
		main.selection.set_selection(hunters)
		await _frames(2)
		await _press("set_traps")
		for spot in [Vector2(14.5, 16.5), Vector2(15.5, 15.5), Vector2(16.5, 14.5), Vector2(17.5, 13.5), Vector2(18.5, 12.5)]:
			await _click(_screen(Iso.grid_to_world(spot)))
		print("Spots given: ", hunters.map(func(u): return "%s %d" % [u.display_name, u.trap_spots.size()]))
		await get_tree().create_timer(float(main._args.get("wait", "9"))).timeout
		print("Traps on the ground: ", hunters.map(func(u): return "%s %d" % [u.display_name, world.traps_of(u).size()]))
		return
	await _press("set_traps")
	for spot in [Vector2(14.5, 16.5), Vector2(15.5, 15.5), Vector2(16.5, 14.5)]:
		await _click(_screen(Iso.grid_to_world(spot)))
	print("%s: %s, spots given: %d, still choosing: %s" % [archer.display_name, archer.def.id, archer.trap_spots.size(), main.selection.trapping])
	await get_tree().create_timer(float(main._args.get("wait", "12"))).timeout
	if main._args.has("raid"):
		var bandit := world.spawn_unit(&"bandit", Vector2(14.5, 19.5), World.ENEMY)
		bandit.command_move(Vector2(14.5, 12.5))
		await get_tree().create_timer(2.2).timeout
	print("Traps on the ground: %d, sprung: %d" % [world.traps_of(archer).size(), world.traps.filter(func(t): return t.sprung).size()])


func _select_archer() -> Unit:
	var archer: Unit = main.world.units.filter(func(u): return u.def.id == &"archer" and u.owner_id == World.PLAYER)[0]
	await _click(_screen(archer.position + Vector2(0, -50)))
	print("Selected: ", main.selection.selected.map(func(n): return n.display_name))
	return archer


func _screen(world_point: Vector2) -> Vector2:
	return main.camera.get_canvas_transform() * world_point


## Picks the people nearest to the viewer, so nobody stands in front of them.
func _select_woodcutters(count: int) -> Array:
	var picked: Array = main.world.units.filter(func(u): return u.def.id == &"woodcutter" and u.owner_id == World.PLAYER)
	picked.sort_custom(func(a, b): return a.position.y > b.position.y)
	picked.resize(count)
	for i in picked.size():
		await _click(main.camera.get_canvas_transform() * (picked[i].position + Vector2(0, -50)), i > 0)
	print("Selected: ", main.selection.selected.map(func(n): return n.display_name))
	return picked


## Presses a button of the selection panel by its name, see Hud._add_button().
func _press(id: String) -> void:
	var button: Button = main.hud._actions.find_child(id, true, false)
	print("Button: ", button.text if button != null else id + " is missing")
	var centre := button.get_global_rect().get_center()
	_mouse_motion(centre)
	await _click(centre)


func _click(at: Vector2, shift := false, button := MOUSE_BUTTON_LEFT) -> void:
	_mouse_button(at, true, button, shift)
	await _frames(1)
	_mouse_button(at, false, button, shift)
	await _frames(2)


func _target() -> void:
	var world: World = main.world
	world.enemy_ai.time_to_raid = 600.0
	var foe: Node2D = world.enemy_ai.camp()
	var people: Array = world.units.filter(func(u): return u.owner_id == World.PLAYER and u.def.damage > 0)
	var aim := Vector2(50, -115)
	if main._args.has("camp"):
		people = []
		for i in 3:
			people.append(world.spawn_unit([&"axeman", &"archer", &"woodcutter"][i], Vector2(24.5 + i * 0.7, 32.0 + i * 0.9), World.PLAYER))
			people[i]._think = 1e9
		await _look_at(Vector2(30.5, 33.5))
	else:
		foe = world.spawn_unit(&"bandit", people[0].grid_pos + Vector2(-0.8, -0.8), World.ENEMY)  # right behind somebody
		await _look_at(Vector2(16.0, 18.0))
		aim = Vector2(0, -30)
	main.selection.set_selection(people)
	await _frames(2)
	await _press("attack")
	await _click(_screen(Iso.grid_to_world(Vector2(20.5, 19.5) if not main._args.has("camp") else Vector2(25.5, 36.5))))
	print("On the ground: %s, message: %s" % ["still choosing" if main.selection.aiming else "DONE", main.hud._toast.text])
	var at := _screen(foe.position + aim)
	print("A plain click would pick: ", world.pick(main.camera.screen_to_world(at)).display_name)
	_mouse_motion(at)
	await _frames(8)
	print("Under the cursor: %s marked=%s, hint: %s" % [foe.display_name, foe.marked, main.hud._placing_hint.text])
	if main._args.has("hover"):
		return
	await _click(at)
	print("Mode: %s, orders: %s" % [main.selection.aiming, people.map(func(u): return "%s -> %s" % [u.display_name, u.target.display_name if World.alive(u.target) else "nobody"])])
	_mouse_motion(at + Vector2(300, 60))
	await get_tree().create_timer(float(main._args.get("wait", "0.4"))).timeout
	print("Marked after the cursor left: %s, panel: %s" % [is_instance_valid(foe) and foe.marked, main.hud._status.text])


func _attack() -> void:
	var world: World = main.world
	var to_screen: Transform2D = main.camera.get_canvas_transform()
	var fighters := world.units.filter(func(u): return u.owner_id == World.PLAYER and u.def.damage > 0)
	main.selection.set_selection(fighters)
	var foe := world.nearest_enemy(fighters[0], 999.0)
	var at: Vector2 = to_screen * (foe.position + Vector2(0, -40))
	_mouse_button(at, true, MOUSE_BUTTON_RIGHT)
	await _frames(1)
	_mouse_button(at, false, MOUSE_BUTTON_RIGHT)
	await get_tree().create_timer(float(main._args.get("wait", "3"))).timeout
	print("Attack orders: ", fighters.map(func(u): return "%s=%s" % [u.display_name, Unit.Order.keys()[u.order]]))
	print("Target: ", "%s hp %d/%d" % [foe.display_name, foe.hp, foe.def.max_hp] if is_instance_valid(foe) else "defeated")


func _select_move() -> void:
	var world: World = main.world
	var camera: RtsCamera = main.camera
	var people: Array[Unit] = []
	for u in world.units:
		if u.owner_id == World.PLAYER and not u.def.is_animal:
			people.append(u)
	# Drag a box around both people.
	var box := Rect2(people[0].position, Vector2.ZERO)
	for u in people:
		box = box.expand(u.position).expand(u.position + Vector2(0, -100))
	box = box.grow(30)
	var to_screen := camera.get_canvas_transform()
	_mouse_button(to_screen * box.position, true)
	await _frames(2)
	_mouse_motion(to_screen * box.end)
	_mouse_button(to_screen * box.end, false)
	await _frames(2)
	print("Selected after drag: ", main.selection.selected.map(func(n): return n.display_name))
	# Right click on the meadow south-east of the village (clear of the HUD panel).
	var target := Iso.grid_to_world(Vector2(21.5, 17.5))
	_mouse_button(to_screen * target, true, MOUSE_BUTTON_RIGHT)
	await _frames(2)
	_mouse_button(to_screen * target, false, MOUSE_BUTTON_RIGHT)
	await get_tree().create_timer(2.0).timeout
	for u in people:
		print("%s walking=%s at %s" % [u.display_name, u.is_walking(), u.grid_pos])


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _mouse_button(at: Vector2, pressed: bool, button := MOUSE_BUTTON_LEFT, shift := false, twice := false) -> void:
	var ev := InputEventMouseButton.new()
	ev.double_click = twice
	ev.shift_pressed = shift
	ev.button_index = button
	ev.pressed = pressed
	ev.position = at
	ev.global_position = at
	Input.parse_input_event(ev)


func _key(code: Key, ctrl := false) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.ctrl_pressed = ctrl
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await _frames(1)


func _mouse_motion(at: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = at
	ev.global_position = at
	Input.parse_input_event(ev)
