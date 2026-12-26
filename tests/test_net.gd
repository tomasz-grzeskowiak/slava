extends "res://tests/test_case.gd"
## A game over the network, with several computers in one program: each has its own branch of the
## tree and its own connection, and they talk over the loopback address.

const PORT := 24790
var _places: Array[Node] = []


func _open() -> NetGame:
	var place := Node.new()
	place.name = "Computer%d" % _places.size()
	add_node(place)
	_places.append(place)
	tree.set_multiplayer(SceneMultiplayer.new(), place.get_path())
	var net := NetGame.new()
	net.name = "Net"
	place.add_child(net)
	return net


func _poll(times: int, nets: Array, until := Callable()) -> bool:
	for i in times:
		for net: NetGame in nets:
			net.multiplayer.poll()
		if until.is_valid() and until.call():
			return true
		OS.delay_msec(2)
	return not until.is_valid()


func _finish_test(nets: Array) -> void:
	for net: NetGame in nets:
		net._hang_up()
	for place in _places:
		tree.set_multiplayer(null, place.get_path())
	_places.clear()


## A world for each computer when the host has started.
func _worlds(nets: Array, path: String, computers: Array) -> Array:
	var worlds := []
	for net: NetGame in nets:
		net.begun.connect(func(setup: MatchSetup):
			var w := World.new()
			w.set_physics_process(false)
			net.get_parent().add_child(w)
			w.me = net.side_in(setup)
			w.start(setup)
			w.set_physics_process(false)
			net.attach(w)
			worlds.append(w))
	var setup := MatchSetup.new()
	setup.mode = MatchSetup.Mode.SKIRMISH
	setup.map_path = path
	setup.seed_value = 5
	for peer: int in nets[0].players:
		setup.add_seat(MatchSetup.PERSON, -1, nets[0].players[peer])["peer"] = peer
	for level: int in computers:
		setup.add_seat(level)
	nets[0].begin(setup)
	_poll(500, nets, func(): return worlds.size() == nets.size())
	worlds.sort_custom(func(a, b): return a.me < b.me)
	return worlds


func _drive(nets: Array, worlds: Array, steps: int) -> void:
	for i in steps:
		for k in nets.size():
			nets[k]._drive()
		for net: NetGame in nets:
			net.multiplayer.poll()


func _connect(count: int) -> Array:
	var nets := [_open()]
	check_eq(nets[0].host("Ala", PORT, "127.0.0.1"), OK, "the host opens the game")
	for i in range(1, count):
		var net := _open()
		check_eq(net.join("127.0.0.1", ["", "Olek", "Iga"][i], PORT), OK, "somebody joins")
		nets.append(net)
		check(_poll(800, nets, func(): return nets.all(func(n): return n.players.size() == i + 1)), "everybody sees %d players" % (i + 1))
	return nets


func test_guests_see_what_the_host_chooses() -> void:
	var nets := _connect(2)
	nets[0].tell({"fog": true, "rivals": [1, 2]})
	check(_poll(400, nets, func(): return nets[1].choices == {"fog": true, "rivals": [1, 2]}), "the guest knows")
	nets[1].tell({"fog": false})
	_poll(50, nets)
	check_eq(nets[0].choices["fog"], true, "but a guest changes nothing")
	_finish_test(nets)


func test_two_people_play_the_same_game() -> void:
	var nets := _connect(2)
	check_eq(nets[1].players.values(), ["Ala", "Olek"], "both names")
	var worlds := _worlds(nets, MapMenu.maps()[0], [MatchSetup.Level.HARD])
	check_eq(worlds.map(func(w): return w.me), [World.PLAYER, World.FIRST_RIVAL], "each has a village")
	var a: World = worlds[0]
	var b: World = worlds[1]
	_drive(nets, worlds, 30)
	var mine := func(w: World) -> Array: return w.units.filter(func(u): return u.owner_id == w.me and not u.def.is_animal)
	var goal := a.village(World.PLAYER).start + Vector2(5.0, 3.0)
	a.orders.give(&"move", [mine.call(a), goal])
	b.orders.give(&"recruit", [b._first_building(&"barn", b.me), &"cow"])
	b.orders.give(&"move", [mine.call(a).map(func(u): return b.find_thing(u.uid)), Vector2(3.0, 3.0)])  # not theirs
	_drive(nets, worlds, 420)
	_drive([nets[1]], worlds, 12)
	check(mine.call(a).any(func(u): return u.grid_pos.distance_to(goal) < 2.5), "the order of the first is carried out, and nobody else can order their people about")
	check_eq(b.count_units(&"cow"), 4, "the second has bought a cow")
	check_eq(a.count_units(&"cow", b.me), 4, "and the first sees it")
	check(absf(a.time - b.time) < 0.5, "both are at the same time: %.1f and %.1f" % [a.time, b.time])
	check_eq(nets[0].resyncs, 0, "nobody was out of step")
	_finish_test(nets)


## Computers that play together see the same game from another village.
func test_who_watches_does_not_matter() -> void:
	var worlds := []
	for me: int in [World.PLAYER, World.FIRST_RIVAL]:
		var w := World.new()
		add_node(w)
		w.set_physics_process(false)
		w.me = me
		var setup := MatchSetup.skirmish(MapMenu.maps()[4], [MatchSetup.Level.HARD, MatchSetup.Level.HARD], true)
		setup.seats[0]["level"] = MatchSetup.Level.HARD
		w.start(setup)
		worlds.append(w)
	for i in 30 * 200:
		for w: World in worlds:
			w.tick(World.STEP)
		if i % 30 == 0 and worlds[0].fingerprint() != worlds[1].fingerprint():
			check(false, "the games differ after %d s" % (i / 30))
			return
	check(worlds[0].units.size() > 40, "a lot has happened")


func test_out_of_step_is_noticed_and_put_right() -> void:
	var nets := _connect(2)
	var worlds := _worlds(nets, SMALL, [])
	nets[1].state_came.connect(func(state: Dictionary):
		var fresh := World.new()
		nets[1].get_parent().add_child(fresh)
		fresh.me = worlds[1].me
		Snapshot.restore(fresh, state)
		fresh.set_physics_process(false)
		worlds[1].free()
		worlds[1] = fresh
		nets[1].attach(fresh))
	_drive(nets, worlds, 60)
	worlds[1].units[0].grid_pos += Vector2(0.5, 0.0)  # something goes wrong here
	worlds[1].units[0].hp -= 1
	_drive(nets, worlds, 200)
	check_eq(nets[1].resyncs, 1, "the state came once")
	check_eq(nets[0].resyncs, 1, "and once is enough")
	check_eq(worlds[1].find_thing(worlds[0].units[0].uid).hp, worlds[0].units[0].hp, "both are the same again")
	check(absf(worlds[0].time - worlds[1].time) < 0.5, "and at the same time")
	_finish_test(nets)


func test_a_computer_takes_over() -> void:
	var nets := _connect(3)
	var worlds := _worlds(nets, MapMenu.maps()[0], [])
	_drive(nets, worlds, 30)
	nets[2]._hang_up()
	_poll(3000, [nets[0], nets[1]], func(): return nets[0].players.size() == 2)
	_drive([nets[0], nets[1]], worlds, 60)
	for i in 2:
		check(worlds[i].village(World.FIRST_RIVAL + 1).is_computer(), "a computer leads the third village at %d" % i)
	check_eq(nets[0].resyncs, 0, "in the same step")
	nets[0]._hang_up()
	_poll(3000, [nets[1]], func(): return not nets[1].playing)
	check(not worlds[1].driver.is_valid(), "without the host the game goes on alone")
	check(worlds[1].village(World.PLAYER).is_computer() and not worlds[1].mine().is_computer(), "against computers")
	_finish_test([nets[1]])


const SMALL := "res://data/maps/meadow_01.json"
