class_name VillageMind
extends RefCounted
## A computer player: looks after one village. It gives the same orders as a person at the
## keyboard, pays the same prices and gets nothing for free. What it has over a person: it
## knows the whole map, and it never forgets anything.
##
## Every second or so ("think" in LEVELS) it looks at the village (_look) and then
##   - buys the first thing on its list that is still missing (WISHES),
##   - gives work to builders, shepherds and people who could use an artefact,
##   - calls everybody to defend the village,
##   - sends an army when it is stronger than the village it wants to take.
## The three levels differ in how fast it thinks, how much it builds and when it dares to attack.

enum Mood { AT_HOME, ON_THE_WAY, GOING_BACK }

const LEVELS := {
	MatchSetup.Level.EASY: {"think": 3.5, "wishes": 12, "people": 12, "first_attack": 660.0, "rest": 200.0, "courage": 1.0, "patience": 180.0, "army": 5, "tames": false},
	MatchSetup.Level.NORMAL: {"think": 1.5, "wishes": 23, "people": 28, "first_attack": 450.0, "rest": 120.0, "courage": 1.3, "patience": 180.0, "army": 9, "tames": true},
	MatchSetup.Level.HARD: {"think": 0.7, "wishes": 99, "people": 46, "first_attack": 330.0, "rest": 60.0, "courage": 1.5, "patience": 240.0, "army": 12, "tames": true},
}
## What the village should have, in this order: [house or trade, how many]. A trade counts
## together with its specialists.
const WISHES := [
	[&"woodcutter", 2], [&"cow", 4], [&"hunters_hut", 1], [&"archer", 2], [&"shepherd", 1],
	[&"apiary", 1], [&"warriors_hut", 1], [&"warrior", 2], [&"archer", 3], [&"spearman", 1], [&"woodcutter", 3], [&"spearman", 2],
	[&"barn", 2], [&"cow", 6], [&"herbalist", 1], [&"warriors_hut", 2], [&"warrior", 4], [&"spearman", 4], [&"cow", 8],
	[&"shrine", 1], [&"minstrel", 1], [&"priest", 2], [&"watchtower", 1],
	[&"hunters_hut", 2], [&"archer", 7], [&"apiary", 2], [&"warriors_hut", 3], [&"warrior", 6], [&"spearman", 6], [&"priest", 3],
	[&"barn", 3], [&"cow", 12], [&"woodcutters_hut", 2], [&"herbalist", 3], [&"woodcutter", 5], [&"watchtower", 2],
]
const HOME := 26.0          # cells; people so near the village count as being at home
const ALARM := 13.0         # cells from a house; an enemy there is a threat
const PLOTS_A_STEP := 25    # places looked at in one step of the game, so that nothing stutters
const SEARCH_RADIUS := 19
const WILD_REACH := 45.0    # cells; how far a shepherd goes for a wild cow
const IN_SIGHT := 9.0       # cells; an army fights people so near before it burns houses
const GIVE_UP := 0.4        # an army that has less of its strength left turns back

var world: World
var home: Village
var side := 0
var level := MatchSetup.Level.NORMAL
var mood := Mood.AT_HOME

var _wait := 0.0
var _next_attack := 0.0
var _army: Array = []
var _army_strength := 1.0
var _goal_side := -1
var _errands := 0.0      # until the next look for artefacts and animals
var _site := {}          # the plot found last: "id", "cell", "front"
var _search := {}        # a search that goes on: "id", "plots", "next", "spare"
var _no_plot := {}       # house -> time until which there is no point in looking again

# What _look() sees.
var _people: Array = []
var _cows: Array = []
var _houses: Array = []  # buildings without walls and decoration, also sites
var _builders: Array = []
var _fighters: Array = []  # with helpers, without those in towers
var _threats: Array = []


func _init(game_world: World, village: Village, how_good: int) -> void:
	world = game_world
	home = village
	side = village.side
	level = how_good as MatchSetup.Level
	_wait = 1.0 + 0.31 * World.VILLAGES.find(side)
	_next_attack = _rule("first_attack")


func _rule(what: String) -> Variant:
	return LEVELS[level][what]


func tick(delta: float) -> void:
	if not _search.is_empty():
		_go_on_searching()
	_wait -= delta
	if _wait > 0.0:
		return
	_wait += float(_rule("think"))
	_look()
	if _houses.is_empty():
		return
	_defend()
	_shop()
	_give_work()
	_promote()
	_lead_army()
	_errands -= float(_rule("think"))
	if _errands <= 0.0:
		_errands = 7.0
		_run_errands()


func _look() -> void:
	_people.clear()
	_cows.clear()
	_builders.clear()
	_fighters.clear()
	_threats.clear()
	for u in world.units:
		if u.dead or u.owner_id != side:
			continue
		if u.def.is_animal:
			_cows.append(u)
			continue
		_people.append(u)
		if u.post != null:
			continue
		if u.def.build_rate > 0.0:
			_builders.append(u)
		elif u is Helper or u.def.damage > 0:
			_fighters.append(u)
	# Two people always stay to build; the rest of the woodcutters can fight.
	_builders.sort_custom(func(a, b): return a.def.build_rate > b.def.build_rate or (a.def.build_rate == b.def.build_rate and a.uid < b.uid))
	_fighters.append_array(_builders.slice(2))
	_houses = world.buildings.filter(func(b): return not b.dead and b.owner_id == side and not b.def.wall and not b.def.decor)
	for u in world.units:
		if world.is_foe(side, u) and _houses.any(func(b): return b.center_grid().distance_to(u.grid_pos) < ALARM):
			_threats.append(u)


# --- buying ------------------------------------------------------------------------------

func _count(id: StringName) -> int:
	if Library.building(id) != null:
		return _houses.filter(func(b): return b.def.id == id).size()
	var n := 0
	for u in _cows if id == &"cow" else _people:
		if u.def.id == id or Library.trade(u.def) == id:
			n += 1
	for b in _houses:
		n += b.queue.count(id)
	return n


## Buys the first thing that is missing and can be had now. When there is not enough milk for it,
## the village saves up.
func _shop() -> void:
	var milk := home.bank.get_amount(&"milk")
	if not _threats.is_empty() and _strength(_threats) > _strength(_at_home()) * 0.7:
		for id: StringName in [&"warrior", &"spearman", &"archer"]:
			if _train(id):
				return
	var wishes := WISHES.slice(0, int(_rule("wishes")))
	for wish: Array in _rebuild() + wishes + _growth():
		var id: StringName = wish[0]
		if _count(id) >= int(wish[1]):
			continue
		var house := Library.building(id)
		if house != null:
			if world.time < float(_no_plot.get(id, 0.0)) or _sites().size() >= 2:
				continue
			if not _find_plot(id):
				return  # still looking
			if milk >= int(house.cost.get("milk", 0)):
				_build(id)
			return
		var where := _house_for(id)
		if where == null:
			continue
		if milk >= int(Library.trainee(id).cost.get("milk", 0)):
			world.recruit(where, id)
		return
	_spend_the_rest(milk)


## Whatever the list says, a village cannot live without these.
func _rebuild() -> Array:
	return [[&"barn", 1], [&"woodcutters_hut", 1]]


## When the list is done the village goes on growing, hut by hut, until it has as many people as
## its level allows.
func _growth() -> Array:
	var out := []
	if _people.size() >= int(_rule("people")) or level == MatchSetup.Level.EASY:
		return out
	for i in range(1, 9):
		out.append_array([[&"warriors_hut", 2 + i], [&"warrior", 4 + 2 * i], [&"spearman", 4 + 2 * i], [&"hunters_hut", 1 + i], [&"archer", 3 + 4 * i]])
		if i % 2 == 0:
			out.append_array([[&"barn", 2 + i / 2], [&"cow", 8 + 2 * i], [&"priest", 1 + i], [&"apiary", 1 + i / 2]])
	return out


## Everything on the list is there: animals for the archers.
func _spend_the_rest(milk: int) -> void:
	if milk < 90:
		return
	for b in _houses:
		if b.constructed and &"wolf" in b.def.companions and b.companions_kept() < b.def.companion_slots and _people.any(func(u): return u.companion == null and Library.trade(u.def) == &"archer"):
			if world.recruit(b, &"wolf") == "":
				return


func _train(id: StringName) -> bool:
	var where := _house_for(id)
	return where != null and world.recruit(where, id) == ""


## A finished house with a free place that trains this, the one with the shortest queue.
func _house_for(id: StringName) -> Building:
	var best: Building = null
	for b in _houses:
		if b.can_recruit(id) == "" and id in b.def.recruits and b.queue.size() < 2 and (best == null or b.queue.size() < best.queue.size()):
			best = b
	return best


func _sites() -> Array:
	return _houses.filter(func(b): return not b.constructed)


# --- where to build -----------------------------------------------------------------------

## True when there is a plot for a house in _site. Looking for one takes a while.
func _find_plot(id: StringName) -> bool:
	if _site.get("id", &"") == id:
		if world.can_place(Library.building(id), _site["cell"], _site["front"], null, side) == "":
			return true
		_site = {}
	if _search.get("id", &"") != id:
		var middle := Iso.cell_of(home.start)
		if id == &"barn" and _count(&"barn") > 0:  # more cows need more grass
			middle += Vector2i(Vector2.from_angle(world.rng.randf() * TAU) * 9.0)
		_search = {"id": id, "plots": World.plots_around(middle, SEARCH_RADIUS), "next": 0, "spare": {}}
	return false


func _go_on_searching() -> void:
	var def := Library.building(_search["id"])
	var plots: Array = _search["plots"]
	var from: int = _search["next"]
	for i in range(from, mini(from + PLOTS_A_STEP, plots.size())):
		var c: Vector2i = plots[i]
		if not world.map.in_bounds(c) or not world.pathfinder.is_walkable(c, side):
			continue
		for front in def.sides():
			var why := world.can_place(def, c, front, null, side)
			if (why != "" and why != "ERR_NEEDS_ROAD") or not _leaves_room(def, c, front):
				continue
			if why == "":
				_site = {"id": def.id, "cell": c, "front": front}
				_search = {}
				return
			if (_search["spare"] as Dictionary).is_empty():
				_search["spare"] = {"cell": c, "front": front}
	_search["next"] = from + PLOTS_A_STEP
	if _search["next"] < plots.size():
		return
	# Nothing by a road: lead one to the nearest free plot, or forget it for a while.
	var spare: Dictionary = _search["spare"]
	_search = {}
	_no_plot[def.id] = world.time + 45.0
	if not spare.is_empty() and home.road_plan.is_empty():
		_lead_road(def.front_cells(spare["cell"], spare["front"]))
		_no_plot[def.id] = world.time + 15.0


## Houses stand at least one cell apart, so that everybody can pass, and huts keep off the
## flowers.
func _leaves_room(def: BuildingDef, c: Vector2i, front: BuildingDef.Front) -> bool:
	var plot := Rect2(Vector2(c), Vector2(def.plot(front)))
	if not def.makes_honey and world.map.is_flower_meadow(c + def.plot(front) / 2):
		return false
	if def.makes_honey and world.flowers_near(plot.get_center()).size() < 14:
		return false
	if not def.front_cells(c, front).all(world.pathfinder.is_walkable):
		return false
	var around := plot.grow(1.1)
	return not world.buildings.any(func(b): return not b.dead and (b.rect_grid().intersects(around) or plot.intersects(Rect2(Vector2(b.door_cell()), Vector2.ONE).grow(0.6))))


## A road from the front of a plot to the nearest one there is.
func _lead_road(front: Array[Vector2i]) -> void:
	var goal := GrassField.NONE
	for c: Vector2i in World.plots_around(front[0], 24):
		if world.map.is_road(c) and world.pathfinder.is_walkable(c, side):
			goal = c
			break
	if goal == GrassField.NONE:
		return
	var way: Array[Vector2i] = front.duplicate()
	way.append_array(world.pathfinder.astar.get_id_path(front[0], goal))
	world.plan_road(way, side)


func _build(id: StringName) -> void:
	var site := world.place_building(id, _site["cell"], _site["front"], side)
	_site = {}
	if site != null:
		_houses.append(site)


# --- work ----------------------------------------------------------------------------------

func _give_work() -> void:
	var free := _builders.filter(func(u): return (u.order == Unit.Order.NONE or u.is_on_errand()) and not u in _army)
	if free.is_empty():
		return
	var sites := _sites()
	if not sites.is_empty():
		world.order_build(free, sites[0], side)
	elif not home.road_plan.is_empty():
		world.order_road(free, side)
	else:
		for u: Unit in free:
			if u.grid_pos.distance_to(home.start) > HOME * 0.7:
				world.order_move([u], home.start, side)
	for b in _houses:  # an archer up every tower
		if b is Tower and b.has_room() and _threats.is_empty():
			var archers := _people.filter(func(u): return u.def.ranged and u.post == null and not u in _army and u.order == Unit.Order.NONE)
			world.order_enter(archers, b, side)


## Honey goes to those who have fought most. Of the two ways one is a matter of chance.
func _promote() -> void:
	var honey := home.bank.get_amount(&"honey")
	var best: Unit = null
	for u: Unit in _people:
		if u.def.specializations.is_empty() or int(Library.unit(u.def.specializations[0]).upgrade_cost.get("honey", 0)) > honey:
			continue
		if best == null or _worth_promoting(u) > _worth_promoting(best):
			best = u
	if best != null:
		world.promote(best, best.def.specializations[world.rng.randi_range(0, 1)])


func _worth_promoting(u: Unit) -> float:
	return u.kills + (0.5 if u.def.damage > 0 and u.def.build_rate <= 0.0 else 0.0) - u.uid * 0.00001


## Artefacts nearby for whom they suit, wild cows for the shepherds.
func _run_errands() -> void:
	if not _threats.is_empty():
		return
	for item in world.items:
		if not item.is_lying() or item.grid_pos.distance_to(home.start) > WILD_REACH or not world._is_quiet(item.grid_pos, side):
			continue
		if _people.any(func(u): return u.target == item):
			continue
		var who := _people.filter(func(u): return u.order == Unit.Order.NONE and u.post == null and not u in _army and world.wants(u, item) and world._can_reach(u, item))
		if not who.is_empty():
			world.order_fetch(who, item, side)
	for animal in world.companions:
		if World.can_be_taken(animal, side):
			world.order_fetch(_people.filter(func(u): return u.companion == null and u.order == Unit.Order.NONE and animal.def.suits(u.def)), animal, side)
	if not _rule("tames"):
		return
	for u in _people:
		if not u.def.tames or u.order != Unit.Order.NONE or world.barn_with_place(u) == null:
			continue
		var best: Unit = null
		for cow in world.units:
			if cow is Cow and not cow.dead and cow.owner_id == World.WILD and cow.grid_pos.distance_to(home.start) < WILD_REACH and world._is_quiet(cow.grid_pos, side):
				if best == null or cow.grid_pos.distance_to(u.grid_pos) < best.grid_pos.distance_to(u.grid_pos):
					best = cow
		if best != null and world.pathfinder.connected(u.grid_cell(), best.grid_cell(), side):
			world.order_tame([u], best, side)


# --- war -----------------------------------------------------------------------------------

## How much people are worth in a fight: health and blows count alike.
static func _strength(people: Array) -> float:
	var sum := 0.0
	for u: Unit in people:
		var blow := maxf(u.def.damage, 4.0 if u is Helper else 1.0) / maxf(0.5, u.def.attack_cooldown)
		sum += sqrt(u.hp * blow)
	return sum


func _at_home() -> Array:
	return _fighters.filter(func(u): return not u in _army)


## Everybody who is not away runs to where the enemy is. When that is not enough, the army
## turns back.
func _defend() -> void:
	if _threats.is_empty():
		_help_allies()
		return
	var near := _at_home()
	if _strength(near) < _strength(_threats):
		near.append_array(_builders.slice(0, 2).filter(func(u): return u.order != Unit.Order.BUILD))
	var free := near.filter(func(u): return u.order == Unit.Order.NONE or u.order == Unit.Order.MOVE or u.is_on_errand())
	if not free.is_empty():
		var foe := _nearest(_threats, free[0].grid_pos)
		if foe != null:
			world.order_attack(free, foe, side)
	if mood == Mood.ON_THE_WAY and _strength(near) < _strength(_threats) * 0.6 and _army_distance(home.start) < _army_distance(_goal_place()):
		_turn_back()


## Fighters who are not in the army help a village of the same team; then they go home.
func _help_allies() -> void:
	var free := _at_home().filter(func(u): return u.order == Unit.Order.NONE)
	if free.is_empty():
		return
	for v: Village in world.villages.values():
		if v.side == side or v.is_over or not world.allied(v.side, side):
			continue
		var foes := world.units.filter(func(u): return world.is_foe(side, u) and u.grid_pos.distance_to(v.start) < HOME)
		if foes.size() >= 3 and free.size() >= 4:
			world.order_attack(free, _nearest(foes, free[0].grid_pos), side)
			return
	var lost := free.filter(func(u): return u.grid_pos.distance_to(home.start) > HOME)
	if not lost.is_empty():
		world.order_move(lost, home.start, side)


static func _nearest(things: Array, point: Vector2) -> Node2D:
	var best: Node2D = null
	for t: Node2D in things:
		if best == null or World.target_point(t).distance_squared_to(point) < World.target_point(best).distance_squared_to(point):
			best = t
	return best


func _lead_army() -> void:
	_army = _army.filter(World.alive)
	match mood:
		Mood.AT_HOME:
			_gather()
		Mood.ON_THE_WAY:
			_storm()
		Mood.GOING_BACK:
			if _army.is_empty() or _army.all(func(u): return u.grid_pos.distance_to(home.start) < HOME or u.order == Unit.Order.NONE):
				_army = []
				mood = Mood.AT_HOME


## Leaves when the village is strong enough for one of the others, or when it has waited long.
func _gather() -> void:
	if world.time < _next_attack or not _threats.is_empty():
		return
	var ready := _fighters.filter(func(u): return (u.order == Unit.Order.NONE or u.is_on_errand()) and u.hp > u.def.max_hp * 0.6)
	if ready.size() < int(_rule("army")):
		return
	var goal := _weakest_rival()
	if goal < 0:
		return
	var ours := _strength(ready)
	if ours < _strength_of(goal) * float(_rule("courage")) and world.time < _next_attack + float(_rule("patience")):
		return
	_goal_side = goal
	_army = ready
	_army_strength = ours
	mood = Mood.ON_THE_WAY
	_send(_army)


func _strength_of(other: int) -> float:
	return _strength(world.units.filter(func(u): return not u.dead and u.owner_id == other and not u.def.is_animal and (u.def.damage > 0 or u is Helper)))


## A village that is weak or near.
func _weakest_rival() -> int:
	var best := -1
	var best_score := INF
	for v: Village in world.villages.values():
		if v.is_over or world.allied(v.side, side):
			continue
		var score := _strength_of(v.side) + v.start.distance_to(home.start) * 0.5
		if score < best_score:
			best_score = score
			best = v.side
	return best


func _storm() -> void:
	var far := _army_distance(home.start) > HOME
	if _army.is_empty() or (far and _strength(_army) < _army_strength * GIVE_UP):
		_turn_back()
		return
	if world.village(_goal_side).is_over:
		_goal_side = _weakest_rival()
		if _goal_side < 0 or _strength(_army) < _army_strength * 0.6:
			_turn_back()
			return
	if not _fight_those_near():
		_send(_army.filter(func(u): return u.order == Unit.Order.NONE or u.is_on_errand()))


## People before houses: whoever hits a wall while somebody shoots at them dies. Each of the army
## who has no enemy in hand takes the nearest one.
func _fight_those_near() -> bool:
	var any := false
	var busy := func(u): return u.order == Unit.Order.ATTACK and u.target is Unit and World.alive(u.target)
	for u: Unit in _army:
		if u is Helper or u.def.bolt_house > 0 or busy.call(u):
			continue
		var best: Unit = null
		var best_d := IN_SIGHT
		for foe in world.units:
			if world.is_foe(side, foe) and foe.post == null and u.grid_pos.distance_to(foe.grid_pos) < best_d and not world.is_behind_wall(u, foe):
				best = foe
				best_d = u.grid_pos.distance_to(foe.grid_pos)
		if best != null:
			u.attack(best)
			any = true
	return any and _army.all(func(u): return u.order != Unit.Order.NONE)


## To the nearest house of the village.
func _send(people: Array) -> void:
	if people.is_empty():
		return
	var here: Vector2 = people[0].grid_pos
	var goals := world.buildings.filter(func(b): return not b.dead and b.owner_id == _goal_side and World.is_house(b))
	var goal := _nearest(goals, here)
	if goal == null:
		return
	var fighters := people.filter(func(u): return not u is Helper)
	if fighters.is_empty():
		var with := _army.filter(func(u): return not u is Helper)
		for u: Helper in people:
			if not with.is_empty():
				u.command_follow(world.nearest_leader(u, with))
		return
	world.order_attack(people, goal, side)


func _goal_place() -> Vector2:
	return world.village(_goal_side).start


func _army_distance(point: Vector2) -> float:
	var sum := 0.0
	for u in _army:
		sum += u.grid_pos.distance_to(point)
	return sum / maxi(1, _army.size())


func _turn_back() -> void:
	mood = Mood.GOING_BACK
	_next_attack = world.time + float(_rule("rest"))
	world.order_move(_army, home.start, side)
