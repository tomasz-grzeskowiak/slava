extends SceneTree
## Balance check, not a test: a simple player goes through a mission of the campaign and does what
## the goals ask for. They look at the village once in two seconds and never move people out of a
## fight, so somebody who plays with a little care does better. Run:
##   godot --headless --path . -s res://tests/sim/campaign_sim.gd -- --chapter=meadow --runs=6
## --seed=698        the first of the random numbers
## --alone=1         without the three people from the mission before
## --idle=1          the player does nothing at all
## --slow=1          half as many people as a careful player, see _wanted()
## --times=1.5       so many times larger raids, to look for the edge
## --choice=kept     the amber of the fifth mission stays in the village (otherwise it goes back)
## --talk=1          prints what happens

const LOOK := 2.0
const LONGEST := 1500.0

var _args := {"chapter": "meadow", "runs": "1", "seed": "698"}
var _w: World
var _orders := 0.0


func _init() -> void:
	Settings.path = "user://settings_sim.cfg"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a:
			_args[a.substr(2).get_slice("=", 0)] = a.get_slice("=", 1)
	_run.call_deferred()


func _run() -> void:
	var times_larger := float(_args.get("times", "1"))
	var mission := Campaign.mission(_args["chapter"])
	for stage: Dictionary in mission["stages"]:
		for raid: Dictionary in stage.get("raids", []) + stage.get("convoys", []) + ([stage["more"]] if stage.has("more") else []):
			if raid.has("size"):
				raid["size"] = roundi(raid["size"] * times_larger)
			for i in roundi(raid.get("people", []).size() * (times_larger - 1.0)):
				raid["people"].append(raid["people"][i])
	if mission.get("raids", {}).has("sizes"):
		mission["raids"]["sizes"] = mission["raids"]["sizes"].map(func(n): return roundi(n * times_larger))
	var wins := 0
	var times: Array[float] = []
	var runs := int(_args["runs"])
	for i in runs:
		times.append(_play(int(_args["seed"]) + i))
		wins += int(_w.won)
		_w.free()
	times.sort()
	print("%s %s: %d of %d won, half of them within %.0f s" % [_args["chapter"], _args.keys().slice(3), wins, runs, times[runs / 2]])
	quit()


## Three people as they come out of the mission before.
func _party(id: String) -> Array:
	if _args.has("alone") or id == "meadow":
		return []
	var out := [
		{"id": "archer", "face": "c16", "name": "Dobrawa", "item": "raven_bow", "animal": ""},
		{"id": "archer", "face": "c12", "name": "Lesław", "item": "", "animal": ""},
		{"id": "woodcutter", "face": "c01", "name": "Witomir", "item": "forest_axe", "animal": ""}]
	if id != "milk_valley":
		out[0]["id"] = "marksman"
	if not id in ["milk_valley", "golden_fields"]:
		out[1]["id"] = "marksman"
		out[2] = {"id": "swordsman", "face": "c40", "name": "Bogdan", "item": "", "animal": ""}
	return out


func _play(seed_value: int) -> float:
	_w = World.new()
	_w.auto_tick = false
	root.add_child(_w)
	var setup := Campaign.setup_for(_args["chapter"])
	setup.seed_value = seed_value
	setup.party = _party(_args["chapter"])
	setup.choices = [_args.get("choice", "returned")]
	if _args.has("talk"):
		_w.message.connect(func(t): print("%5.0f  %s" % [_w.time, t]))
		_w.told.connect(func(who, key): print("%5.0f  [%s] %s" % [_w.time, who, key]))
	_w.start(setup)
	_orders = 0.0
	while _w.time < LONGEST and not _w.finished:
		_w.tick(World.STEP)
		if _w.time >= _orders and not _args.has("idle"):
			_orders = _w.time + LOOK
			_lead()
	var cows := _w.count_units(&"cow", 0)
	print("  %d: %s after %.0f s, stage %d %s, milk %d, honey %d, people %d, cows %d, fallen %d, killed %d %s" % [seed_value, "won" if _w.won else ("lost" if _w.finished else "never ended"),
		_w.time, _w.quest.stage, _w.quest.reached, _w.milk_total, _w.honey_total, _w.count_alive(0) - cows, cows, _w.fallen.size(), _w.enemies_killed, _w.quest.loss])
	return _w.time


# --- the player ------------------------------------------------------------------------------------

func _ours(what: Callable) -> Array:
	return _w.units.filter(func(u): return u.owner_id == 0 and not u.dead and what.call(u))


func _house(id: StringName) -> Building:
	for b in _w.buildings:
		if b.owner_id == 0 and not b.dead and b.def.id == id:
			return b
	return null


func _wanted(careful: int) -> int:
	return ceili(careful / 2.0) if _args.has("slow") else careful


func _build(id: StringName, near: Vector2) -> void:
	var def := Library.building(id)
	if _w.bank.get_amount(&"milk") < int(def.cost["milk"]) or _w.buildings.any(func(b): return b.owner_id == 0 and not b.dead and not b.constructed):
		return
	for spot: Vector2i in World.plots_around(Iso.cell_of(near), 26):
		for front in def.sides():
			if _w.can_place(def, spot, front) == "":
				_w.order_build(_ours(func(u): return u.def.build_rate > 0.0), _w.place_building(id, spot, front))
				return


func _recruit(house: StringName, id: StringName, most: int, now: int) -> void:
	for b in _w.buildings:
		if b.owner_id == 0 and not b.dead and b.constructed and b.def.id == house and now + b.queue.count(id) < most and b.queue.size() < 2 and b.slots.has_free():
			_w.recruit(b, id)
			return


func _lead() -> void:
	var id: String = _args["chapter"]
	if id == "wolf_ravines":
		_lead_ravines(_ours(func(u): return not u.def.is_animal))
		return
	var barn := _house(&"barn")
	if barn == null:
		return
	var home := barn.door_point()
	for site in _w.buildings:
		if site.owner_id == 0 and not site.dead and not site.constructed:
			_w.order_build(_ours(func(u): return u.def.build_rate > 0.0 and u.order == Unit.Order.NONE), site)
	var army := _ours(func(u): return u.def.damage > 0 and not u is Helper and Library.trade(u.def) != &"woodcutter" and u.post == null)
	var foes := _w.units.filter(func(u): return u.owner_id == 1 and not u.dead and EnemyDirector.is_raider(u) and u.grid_pos.distance_to(home) < 24.0)
	if not foes.is_empty():
		_w.order_charge(army.filter(func(u): return u.order == Unit.Order.NONE), foes[0].grid_pos)
	match id:
		"meadow":
			_lead_meadow(home, army)
		"milk_valley":
			_lead_valley(home, army, foes)
		"golden_fields":
			_lead_fields(home, army, foes)
		"marsh":
			_lead_marsh(home, army)
		"pass":
			_lead_pass(home, army)
		"kupala":
			_lead_kupala(home, army, foes)
		"stronghold":
			_lead_stronghold(home, army, foes)


func _lead_meadow(home: Vector2, army: Array) -> void:
	_recruit(&"barn", &"cow", 4, _w.count_units(&"cow", 0))
	if _w.quest.stage == 1:
		if not _w.quest.reached[0] and _w.road_plan.is_empty():
			_w.plan_road(_w.road_line(Vector2i(15, 18), Vector2i(20, 18)))
			_w.order_road(_ours(func(u): return u.def.build_rate > 0.0))
		elif _house(&"hunters_hut") == null:
			_build(&"hunters_hut", home)
	if _w.quest.stage >= 2:
		_recruit(&"hunters_hut", &"archer", _wanted(6) if _w.quest.stage == 3 else 4, army.size())


func _lead_valley(home: Vector2, army: Array, foes: Array) -> void:
	_recruit(&"barn", &"cow", 4, _w.count_units(&"cow", 0))
	var hut := _house(&"hunters_hut")
	if hut == null:
		_build(&"hunters_hut", home)
		return
	var shepherds := _ours(func(u): return u is Shepherd)
	_recruit(&"hunters_hut", &"shepherd", 1, shepherds.size())
	if _w.quest.count({"kind": "build", "id": "barn"}) < 2:
		_build(&"barn", home)
		if shepherds.is_empty() or army.size() < 3:
			_recruit(&"hunters_hut", &"archer", 3, army.size())
		return
	if _house(&"apiary") == null:
		_build(&"apiary", home)
	_recruit(&"hunters_hut", &"archer", 3, army.size())
	if _house(&"warriors_hut") == null:
		_build(&"warriors_hut", home)
	_recruit(&"warriors_hut", &"warrior", _wanted(8), army.size())
	for u in army:
		if _w.quest.count({"kind": "promoted"}) < 3 and not u.def.specializations.is_empty():
			_w.promote(u, u.def.specializations[0])
	# The army goes ahead to the next cow; the shepherd follows when it is quiet there.
	var cows: Array = _w.quest.stolen.keys().map(_w.find_thing).filter(func(c): return World.alive(c) and c.owner_id != 0)
	if cows.is_empty() or shepherds.is_empty() or army.size() < _wanted(6) or not foes.is_empty():
		return
	var cow: Cow = cows[0]
	var there := army.filter(func(u): return u.grid_pos.distance_to(cow.grid_pos) < 9.0)
	if there.size() < army.size() / 2.0:
		var idle := army.filter(func(u): return u.order == Unit.Order.NONE and u.grid_pos.distance_to(cow.grid_pos) >= 9.0)
		if idle.size() * 2 > army.size():
			_w.order_charge(idle, cow.grid_pos)
	elif not _w.units.any(func(u): return u.owner_id == 1 and not u.dead and not u.def.is_animal and u.grid_pos.distance_to(cow.grid_pos) < 8.0):
		if shepherds[0].order == Unit.Order.NONE or shepherds[0].target != cow:
			_w.order_tame(shepherds, cow)


func _lead_fields(home: Vector2, army: Array, foes: Array) -> void:
	var tower := _house(&"watchtower") as Tower
	if tower == null:
		_build(&"watchtower", home)
	elif tower.constructed and tower.guest == null:
		_w.order_enter(army.filter(func(u): return u.def.ranged).slice(0, 1), tower)
	for u in army:
		if not u.def.specializations.is_empty():
			_w.promote(u, u.def.specializations[0])
	_recruit(&"warriors_hut", &"warrior", _wanted(14), army.size())
	_recruit(&"hunters_hut", &"archer", _wanted(14), army.size())
	if foes.is_empty():
		var far := army.filter(func(u): return u.order == Unit.Order.NONE and u.grid_pos.distance_to(home) > 8.0)
		if not far.is_empty():
			_w.order_move(far, home + Vector2(1.0, 2.0))


# --- the second half of the campaign -----------------------------------------------------------------

func _promote(people: Array, most := 99) -> void:
	for u in people:
		if _w.quest.count({"kind": "promoted"}) < most and not u.def.specializations.is_empty() and u.def.damage > 0 and Library.trade(u.def) != &"woodcutter":
			_w.promote(u, u.def.specializations[0])


## Everybody goes to a place and fights on the way. Whoever is there already stays.
func _go(people: Array, at: Vector2, near := 4.0) -> void:
	var idle := people.filter(func(u): return u.order == Unit.Order.NONE and u.grid_pos.distance_to(at) > near)
	if not idle.is_empty():
		_w.order_charge(idle, at)


func _strength(people: Array) -> float:
	var hp := 0.0
	var most := 1.0
	for u in people:
		hp += u.hp
		most += u.def.max_hp
	return hp / most


func _nearest(people: Array, places: Array) -> Vector2:
	var middle: Vector2 = people.reduce(func(sum, u): return sum + u.grid_pos, Vector2.ZERO) / maxf(1.0, people.size())
	return places.reduce(func(best, p): return p if p.distance_to(middle) < best.distance_to(middle) else best, places[0])


func _enemy_near(at: Vector2, radius: float) -> bool:
	return _w.units.any(func(u): return u.owner_id == 1 and not u.dead and u.grid_pos.distance_to(at) < radius)


func _lead_ravines(people: Array) -> void:
	_promote(people)
	for c in _w.companions:
		if c.is_waiting() and c.owner_id == 0:
			_w.order_fetch(people.filter(func(u): return u.def.ranged and u.companion == null).slice(0, 1), c)
	var busy := people.any(func(u): return u.order == Unit.Order.ATTACK)
	if busy or (_strength(people) < (0.4 if _args.has("slow") else 0.75) and not _enemy_near(people[0].grid_pos, 9.0)):
		return  # wounds heal by themselves
	var free := people.filter(func(u): return u.order != Unit.Order.FETCH)
	if _w.quest.stage < 2:
		var places: Array = []
		for goal in _w.quest.goals():
			places.append_array(_w.quest.where(goal))
		if not places.is_empty():
			_go(free, _nearest(people, places), 3.0)
		return
	_storm(free, [&"watchtower", &"bandit_camp"])


## The nearest building of these kinds, the first kind first.
func _storm(people: Array, kinds: Array) -> void:
	for kind in kinds:
		var there := _w.buildings.filter(func(b): return b.owner_id == 1 and not b.dead and b.def.id == kind)
		if not there.is_empty():
			var at := _nearest(people, there.map(func(b): return b.center_grid()))
			_w.order_attack(people.filter(func(u): return u.order == Unit.Order.NONE), there.filter(func(b): return b.center_grid() == at)[0])
			return


## The last who came stay at home and fight whoever comes there. Returns the others.
func _leave_keepers(army: Array, home: Vector2, count: int) -> Array:
	var at_home := army.filter(func(u): return u.grid_pos.distance_to(home) < 30.0)
	var keepers := at_home.slice(-count)
	_go(keepers, home, 8.0)
	return army.filter(func(u): return not u in keepers)


## Never fewer than the mission asks for.
func _raise_army(army: Array, size: int) -> void:
	for goal in _w.quest.goals():
		if goal["kind"] == "fighters":
			size = maxi(size, goal["count"] * (2 if _args.has("slow") else 1))
	_recruit(&"warriors_hut", &"warrior", _wanted(size), army.size())
	_recruit(&"hunters_hut", &"archer", _wanted(size), army.size())


func _lead_marsh(home: Vector2, army: Array) -> void:
	_promote(army)
	_recruit(&"woodcutters_hut", &"herbalist", 2, _ours(func(u): return u is Helper).size())
	_raise_army(army, 12)
	var all := army + _ours(func(u): return u is Helper)
	if _w.quest.stage == 1 and not _w.carts.is_empty():
		_go(all, _w.carts[0].grid_pos, 2.5)
	elif _w.quest.stage == 2:
		_go(all, Vector2(110, 114), 4.0)
	elif not _enemy_near(home, 20.0):
		_go(all, home + Vector2(1, 2), 8.0)


## Meets a cart where the army can be before it.
func _lead_pass(home: Vector2, army: Array) -> void:
	_promote(army)
	_raise_army(army, 14)
	if _w.quest.stage == 0 or _w.carts.all(func(c): return c.arrived):
		_go(army, Vector2(74, 110) if _strength(army) > 0.6 else home, 5.0)
		return
	var middle: Vector2 = army.reduce(func(sum, u): return sum + u.grid_pos, Vector2.ZERO) / maxf(1.0, army.size())
	var best := Vector2.INF
	var soonest := INF
	for cart in _w.carts:
		if cart.arrived:
			continue
		var at := cart.grid_pos
		var far := 0.0
		for next: Vector2 in [at] + cart.ways[1]:
			far += at.distance_to(next)
			at = next
			var walk := middle.distance_to(at) * 1.35 / 2.0
			if walk < far / Cart.SPEED + 6.0:
				if walk + 0.3 * far < soonest:
					soonest = walk + 0.3 * far
					best = at
				break
		if middle.distance_to(cart.grid_pos) < 9.0 or not cart.rolling:
			best = cart.grid_pos
			break
	if best != Vector2.INF:
		_go(army, best, 1.5)


func _lead_kupala(home: Vector2, army: Array, foes: Array) -> void:
	_promote(army, 5)
	var fires := _w.quest.places()
	if _w.quest.stage == 0:
		if _w.quest.count({"kind": "build", "id": "apiary"}) < 2:
			_build(&"apiary", home + Vector2(8, 0))
		_raise_army(army, 8)
		if foes.is_empty():
			_go(army, home + Vector2(4, 0), 9.0)
		return
	_raise_army(army, 16)
	var free := army.filter(func(u): return u.order == Unit.Order.NONE)
	if _w.quest.stage == 1:
		var dark := _w.quest.where(_w.quest.goals()[0])
		if not dark.is_empty() and _strength(army) > 0.6:
			_go(free, _nearest(army, dark), 2.5)
		return
	var ids := fires.keys()
	for i in army.size():
		_go([army[i]], Quest.point(fires[ids[i % (3 if _args.has("slow") else 4)]]["cell"]), 3.0)


func _lead_stronghold(home: Vector2, army: Array, foes: Array) -> void:
	_promote(army)
	for house: StringName in [&"warriors_hut", &"hunters_hut"]:
		if _w.quest.count({"kind": "build", "id": house}) < 2:
			_build(house, home)
	_recruit(&"woodcutters_hut", &"herbalist", 2, _ours(func(u): return u is Helper).size())
	_raise_army(army, 18)
	if _w.quest.stage > 0:  # as the advice says, a few people stay by the barn
		army = _leave_keepers(army, home, 3)
	var all := army + _ours(func(u): return u is Helper)
	if army.is_empty():
		return
	var raid := _w.units.filter(func(u): return EnemyDirector.is_raider(u) and not u.dead)
	if _w.quest.stage == 1 and not raid.is_empty() and army.all(func(u): return u.grid_pos.distance_to(home) < 30.0):
		_go(all, home + Vector2(3, -3), 9.0)  # nobody leaves while a raid is on its way
		return
	if _w.quest.stage == 0 or (_strength(army) < 0.6 and not _enemy_near(army[0].grid_pos, 9.0)):
		if foes.is_empty() and _w.quest.stage == 0:
			_go(all, home + Vector2(3, -3), 9.0)
		return
	if _w.quest.stage == 1:
		if army.size() < _wanted(14) and army.all(func(u): return u.grid_pos.distance_to(home) < 30.0):
			return
		var at := _nearest(army, _w.quest.where(_w.quest.goals()[0]))
		var towers := _w.buildings.filter(func(b): return b.owner_id == 1 and not b.dead and b is Tower and b.center_grid().distance_to(at) < 9.0)
		if not towers.is_empty():
			_w.order_attack(all.filter(func(u): return u.order == Unit.Order.NONE), towers[0])
		else:
			_go(all, at, 3.0)
		return
	var yard := Vector2(94, 107)
	var waiting := all.filter(func(u): return u.grid_pos.distance_to(home) < 30.0)
	var away := all.filter(func(u): return not u in waiting)
	_go(away, yard if away.size() >= 6 else home + Vector2(3, -3), 3.0 if away.size() >= 6 else 9.0)
	if waiting.size() >= 13:  # together, not one by one
		_go(waiting, yard, 3.0)
