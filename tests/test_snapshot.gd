extends "res://tests/test_case.gd"
## A game from a saved state goes on exactly like the one it was taken from.

const STEP := 1.0 / 30.0


func _start(path: String, levels: Array, bandits: bool) -> World:
	var w := World.new()
	w.auto_tick = false
	add_node(w)
	var setup := MatchSetup.skirmish(path, levels.slice(1), bandits)
	setup.seats[0]["level"] = levels[0]
	w.start(setup)
	return w


func _copy(w: World) -> World:
	var bytes := Snapshot.to_bytes(Snapshot.take(w))
	check(bytes.size() < 600 * 1024, "small enough to send: %d kB" % (bytes.size() / 1024))
	var state := Snapshot.from_bytes(bytes)
	check(not state.is_empty(), "it can be read")
	var copy := World.new()
	copy.auto_tick = false
	add_node(copy)
	Snapshot.restore(copy, state)
	return copy


func _compare(w: World, seconds: float, what: String) -> void:
	var copy := _copy(w)
	check_eq(copy.units.size(), w.units.filter(func(u): return not u.dead).size(), "%s: people and cows" % what)
	check_eq(copy.fingerprint(), w.fingerprint(), "%s: the same at first" % what)
	for i in int(seconds / STEP):
		w.tick(STEP)
		copy.tick(STEP)
		if w.fingerprint() != copy.fingerprint():
			var differ := []
			for k in mini(w.units.size(), copy.units.size()):
				var a := w.units[k]
				var b := copy.units[k]
				if a.grid_pos != b.grid_pos or a.hp != b.hp or a.order != b.order:
					differ.append("%s %s %s/%s %s/%s" % [a.name, a.uid, a.order, b.order, a.grid_pos, b.grid_pos])
			check(false, "%s: differs after %.2f s: %s" % [what, i * STEP, differ.slice(0, 5)])
			return
	check(true, what)


func test_a_mission_goes_on_the_same() -> void:
	var w := World.new()
	w.auto_tick = false
	add_node(w)
	w.load_map(MapMenu.maps()[0])
	var people := w.units.filter(func(u): return u.owner_id == World.PLAYER and not u.def.is_animal)
	w.bank.add(&"milk", 2000)
	w.bank.add(&"honey", 200)
	for id: StringName in [&"herbalist", &"shepherd", &"minstrel", &"priest", &"hunter", &"spearman"]:
		people.append(w.spawn_unit(id, people[0].grid_pos + Vector2(people.size() * 0.5, 2.0), World.PLAYER))
	w.pick_up(people[2], w.spawn_companion(&"falcon", people[2].grid_pos, World.PLAYER))
	w.pick_up(people[-1], w.spawn_companion(&"wolf", people[-1].grid_pos, World.PLAYER))
	w.order_trap(people, people[0].grid_pos + Vector2(6.0, 0.0))
	w.plan_road([Iso.cell_of(people[0].grid_pos + Vector2(3.0, 3.0))])
	run_world(w, 5.0)
	w.order_attack(people, w.enemy_ai.camp())
	run_world(w, 28.0)
	_compare(w, 30.0, "on the march")


func test_villages_of_computers_go_on_the_same() -> void:
	var w := _start(MapMenu.maps()[4], [MatchSetup.Level.HARD, MatchSetup.Level.NORMAL], true)
	run_world(w, 390.0)
	_compare(w, 45.0, "war of two villages")


func test_a_broken_file_is_refused() -> void:
	check_eq(Snapshot.from_bytes(PackedByteArray()), {}, "nothing")
	check_eq(Snapshot.from_bytes("this is not a saved game, sorry".to_utf8_buffer()), {}, "some text")
