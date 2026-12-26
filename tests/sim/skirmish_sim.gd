extends SceneTree
## Computer players against each other, without a window. Prints how the villages grow and who
## wins. Not a test: a way to see whether the computer plays well and whether the places are fair.
##   godot --headless --path . -s res://tests/sim/skirmish_sim.gd -- --map=map_01 --levels=hard,normal
## --minutes=25  a game that is not over then counts as a draw
## --seed=1  --bandits  --log (what happens)  --every=60 (seconds between two reports)

const STEP := 1.0 / 30.0


func _init() -> void:
	var args := {"map": "map_01", "levels": "normal,normal", "minutes": "25", "seed": "1", "every": "60"}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			args[a.substr(2).get_slice("=", 0)] = a.get_slice("=", 1)
	var levels := Array(String(args["levels"]).split(",")).map(func(l): return MatchSetup.Level[String(l).to_upper()])
	var setup := MatchSetup.skirmish("res://data/maps/%s.json" % args["map"], levels.slice(1), "--bandits" in OS.get_cmdline_user_args(), int(args["seed"]))
	setup.seats[0]["level"] = levels[0]
	var w := World.new()
	w.auto_tick = false
	root.add_child(w)
	w.start(setup)
	var log := "--log" in OS.get_cmdline_user_args()
	w.village_fell.connect(func(side): print("%5.0f s: village %d falls" % [w.time, side]))
	if log:
		w.building_placed.connect(func(b): print("%5.0f s: %d builds %s at %s" % [w.time, b.owner_id, b.def.id, b.cell]))
	var moods := {}
	var next := 0.0
	var began := Time.get_ticks_usec()
	var worst := 0
	var slow := 0
	while w.time < float(args["minutes"]) * 60.0 and not w.finished:
		var t := Time.get_ticks_usec()
		w.tick(STEP)
		t = Time.get_ticks_usec() - t
		worst = maxi(worst, t)
		slow += int(t > 16000)
		if log and w.time >= next:
			next += float(args["every"])
			for v: Village in w.villages.values():
				print("%5.0f s: %d  milk %d (%d) honey %d cows %d people %s houses %s kills %d fallen %d" % [w.time, v.side, v.bank.get_amount(&"milk"), v.milk_total, v.honey_total,
						w.count_units(&"cow", v.side), _people(w, v.side), _houses(w, v.side), v.enemies_killed, v.fallen.size()])
		if log:
			for v: Village in w.villages.values():
				if moods.get(v.side, 0) != v.mind.mood:
					moods[v.side] = v.mind.mood
					print("%5.0f s: %d is %s with %d people" % [w.time, v.side, VillageMind.Mood.keys()[v.mind.mood], v.mind._army.size()])
	var steps := w.time / STEP
	var winner := "draw"
	if w.finished:
		winner = ",".join(w.villages.values().filter(func(v): return not v.is_over).map(func(v): return str(v.side)))
	print("%s seed %s %s: winner %s at %.0f s, step %.2f ms, worst %.0f, over 16 ms: %d of %d" % [args["map"], args["seed"], args["levels"], winner, w.time,
			(Time.get_ticks_usec() - began) / 1000.0 / steps, worst / 1000.0, slow, steps])
	quit()


func _people(w: World, side: int) -> String:
	var n := {}
	for u in w.units:
		if u.owner_id == side and not u.dead and not u.def.is_animal:
			n[String(u.def.id)] = int(n.get(String(u.def.id), 0)) + 1
	return str(n).replace("\"", "")


func _houses(w: World, side: int) -> String:
	var n := {}
	for b in w.buildings:
		if b.owner_id == side and not b.dead and not b.def.decor:
			var id := String(b.def.id) + ("" if b.constructed else "*")
			n[id] = int(n.get(id, 0)) + 1
	return str(n).replace("\"", "")
