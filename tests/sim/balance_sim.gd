extends SceneTree
## Balance check, not a test: plays the first mission headless with a simple
## strategy and prints what happens. Run:
##   godot --headless --path . -s res://tests/sim/balance_sim.gd -- --strategy=passive|simple|honey
## "honey" is "simple" plus an apiary on the best plot and a promotion whenever it can pay.
## --into=marksman,axeman picks the specialists (the first option of each trade by default).
## --pets=wolf buys two of these animals before the army leaves and gives them away.
## --warriors builds the warriors' hut too and trains warriors and spearmen in turns.
## --shepherd trains a shepherd as soon as the homestead stands.
## --herbalists=2 trains so many herbalists, who go with the army.
## --group=5 sends so many people to the camp together (10 by default).
## --shrine builds the shrine too and trains priests and gusli players in turns.
## --map=map_01 plays another map (meadow_01 by default).
## --tower builds a watchtower by the barn and sends an archer up.
## --attack=300 keeps the army at home for that many seconds, to compare strategies that
## need time to pay off.
## One game is luck, so --runs=12 plays that many with different random numbers
## (starting from --seed=698) and prints a line for each and a summary.

const STEP := World.STEP

var _verbose := true
var _attack_from := 0.0
var _into: PackedStringArray = []
var _pet: StringName = &""
var _warriors := false
var _shepherd := false
var _herbalists := 0
var _group := 10  # so many go to the camp together
var _shrine := false
var _tower := false
var _map := "meadow_01"


func _init() -> void:
	var args := {"strategy": "simple", "runs": "1", "seed": "698", "attack": "0"}
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			args[a.substr(2).get_slice("=", 0)] = a.get_slice("=", 1)
	var runs := int(args["runs"])
	_verbose = runs == 1
	_attack_from = float(args["attack"])
	_into = String(args.get("into", "")).split(",", false)
	_map = args.get("map", _map)
	_pet = args.get("pets", "")
	_warriors = OS.get_cmdline_user_args().has("--warriors")
	_shepherd = OS.get_cmdline_user_args().has("--shepherd")
	_herbalists = int(args.get("herbalists", "0"))
	_group = int(args.get("group", str(_group)))
	_shrine = OS.get_cmdline_user_args().has("--shrine")
	_tower = OS.get_cmdline_user_args().has("--tower")
	var wins := 0
	var times: Array[float] = []
	var lost := 0
	for i in runs:
		var result := _play(args["strategy"], int(args["seed"]) + i)
		wins += int(result["won"])
		times.append(result["time"])
		lost += result["fallen"]
	times.sort()
	if runs > 1:
		print("%s: %d wins in %d games, median length %.0f s, on average %.1f fallen" % [args["strategy"], wins, runs, times[runs / 2], float(lost) / runs])
	quit()


func _play(strategy: String, seed_value: int) -> Dictionary:
	var w := World.new()
	w.auto_tick = false
	root.add_child(w)
	w.load_map("res://data/maps/%s.json" % _map, seed_value)
	if _verbose:
		w.message.connect(func(t): print("%5.0fs  %s" % [w.time, t]))
	var hut: Building = null
	var apiary: Building = null
	var house: Building = null
	var shrine: Building = null
	var tower: Tower = null
	var promoted := 0
	var attacking := false
	var t := 0.0
	while t < 1200.0 and not w.finished:
		w.tick(STEP)
		t += STEP
		if strategy == "passive" or int(t) == int(t - STEP):  # one look a second, however long a step is
			continue
		if _shrine and shrine == null and w.bank.get_amount(&"milk") < 100 and (house != null and house.constructed if _warriors else hut != null and hut.constructed):
			continue  # nothing else is bought until there is enough for the shrine
		var wood := w.units.filter(func(u): return u.owner_id == 0 and u.def.id == &"woodcutter" and not u.dead)
		if hut == null and w.bank.get_amount(&"milk") >= 60:
			hut = _place_near_barn(w, &"hunters_hut")
			if hut != null:
				w.order_build(wood, hut)
		if hut != null and hut.constructed and not hut.dead:
			if _shepherd and not w.units.any(func(u): return u is Shepherd and not u.dead) and not &"shepherd" in hut.queue:
				w.recruit(hut, &"shepherd")
			else:
				w.recruit(hut, &"archer")
			var forest := w._first_building(&"woodcutters_hut", 0)
			if forest != null and w.units.filter(func(u): return u is Herbalist and not u.dead).size() + forest.queue.count(&"herbalist") < _herbalists:
				w.recruit(forest, &"herbalist")
		if _warriors and house == null and hut != null and hut.constructed and w.bank.get_amount(&"milk") >= 80:
			house = _place_near_barn(w, &"warriors_hut")
			if house != null:
				w.order_build(wood, house)
		if house != null and house.constructed and not house.dead:
			w.recruit(house, [&"warrior", &"spearman"][house.slots.used() % 2])
		if _shrine and shrine == null and hut != null and hut.constructed and w.bank.get_amount(&"milk") >= 100:
			shrine = _place_near_barn(w, &"shrine")
			if shrine != null:
				w.order_build(wood, shrine)
		if shrine != null and shrine.constructed and not shrine.dead:
			w.recruit(shrine, [&"priest", &"minstrel"][shrine.slots.used() % 2])
		if strategy == "honey":
			if apiary == null and hut != null and hut.constructed and w.bank.get_amount(&"milk") >= 50:
				apiary = w.place_building(&"apiary", _best_meadow_plot(w), BuildingDef.Front.LEFT)
				if apiary != null:
					w.order_build(wood, apiary)
			for u in w.units:
				if u.owner_id == 0 and not u.dead and not u.def.specializations.is_empty():
					promoted += int(w.promote(u, _choice(u.def)) == "")
		if _tower and tower == null and hut != null and hut.constructed and w.bank.get_amount(&"milk") >= 50:
			tower = _place_near_barn(w, &"watchtower")
			if tower != null:
				w.order_build(wood, tower)
		if tower != null and World.alive(tower) and tower.has_room():
			var free := w.units.filter(func(u): return u.owner_id == 0 and not u.dead and u.def.ranged and u.order == Unit.Order.NONE)
			w.order_enter(free, tower)
		if _pet != &"" and hut != null and hut.constructed and not hut.dead and hut.companions_kept() < 2 and w.count_units(&"archer") + w.count_units(&"hunter") + w.count_units(&"marksman") >= 3:
			w.recruit(hut, _pet)
		for animal in w.companions:
			var people := w.units.filter(func(u): return u.owner_id == 0 and not u.dead and not u.def.is_animal and u.companion == null and u.order == Unit.Order.NONE)
			if animal.is_waiting() and not animal.is_wild() and animal.owner_id == 0 and not people.is_empty():
				w.order_fetch(people, animal)
		var wc := w._first_building(&"woodcutters_hut", 0)
		if wc != null and w.bank.get_amount(&"milk") >= 80:
			w.recruit(wc, &"woodcutter")
		var barn := w._first_building(&"barn", 0)
		if barn != null and w.bank.get_amount(&"milk") >= 100 and w.count_units(&"cow") < 4:
			w.recruit(barn, &"cow")
		var army := w.units.filter(func(u): return u.owner_id == 0 and (u.def.damage > 0 or u is Helper) and not u.dead and u.post == null)
		if army.size() >= 7 and t >= _attack_from and not attacking:
			attacking = true
			if _verbose:
				print("%5.0fs  ATTACK with %d" % [w.time, army.size()])
		if attacking and w.enemy_ai.camp() != null:
			# An order from the player ends an errand, so people on an errand count as free here.
			var idle := army.filter(func(u): return u.order == Unit.Order.NONE or u.is_on_errand())
			# The way to the camp is long: newcomers wait at home until a few can go together.
			var home := barn.center_grid() if barn != null else Vector2.ZERO
			var newcomers := idle.filter(func(u): return barn != null and u.grid_pos.distance_to(home) < 16.0)
			if newcomers.size() < _group:
				idle = idle.filter(func(u): return not u in newcomers)
			if not idle.is_empty():
				var foe := w.nearest_enemy(idle[0], 999.0)
				w.order_attack(idle, foe if foe != null and foe.grid_pos.distance_to(w.enemy_ai.camp().center_grid()) < 8 else w.enemy_ai.camp())
		if attacking and army.size() < 3:
			attacking = false
	print("seed %d %s: won=%s time=%.0f milk=%d honey=%d promoted=%d kills=%d fallen=%d cows=%d people=%d wave=%d" % [
		seed_value, strategy, w.won, w.time, w.milk_total, w.honey_total, promoted, w.enemies_killed, w.fallen.size(),
		w.count_units(&"cow"), w.count_alive(0) - w.count_units(&"cow"), w.enemy_ai.wave])
	var result := {"won": w.won, "time": w.time, "fallen": w.fallen.size()}
	w.free()
	return result


func _choice(def: UnitDef) -> StringName:
	for id in def.specializations:
		if String(id) in _into:
			return id
	return def.specializations[0]


## A hut on the free plot by a road that is nearest to the barn.
func _place_near_barn(w: World, id: StringName) -> Building:
	var def := Library.building(id)
	var barn := w._first_building(&"barn", 0)
	var best := Vector2i.ZERO
	var side := def.front
	var best_d := INF
	for y in w.map.height:
		for x in w.map.width:
			for front in def.sides():
				var d := Vector2(barn.cell).distance_to(Vector2(x, y)) if barn != null else 0.0
				if d < best_d and w.can_place(def, Vector2i(x, y), front) == "":
					best_d = d
					best = Vector2i(x, y)
					side = front
	return w.place_building(id, best, side) if best_d < INF else null


## The free plot with the most flowers in reach, not farther from the barn than people see to it.
func _best_meadow_plot(w: World) -> Vector2i:
	var best := Vector2i.ZERO
	var most := -1
	var barn := w._first_building(&"barn", 0)
	for c in w.flower_meadow:
		if barn != null and Vector2(c).distance_to(barn.center_grid()) > 25.0:
			continue
		if w.can_place(Library.building(&"apiary"), c, BuildingDef.Front.LEFT) == "":
			var flowers := w.flowers_near(Vector2(c) + Vector2.ONE).size()
			if flowers > most:
				most = flowers
				best = c
	return best
