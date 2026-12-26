extends RefCounted
## Base class for tests: assertion helpers that record failures instead of stopping.

var tree: SceneTree
var failures: PackedStringArray = []
var _nodes: Array[Node] = []


func before_each() -> void:
	pass


func after_each() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.free()
	_nodes.clear()


## Adds a node to the running tree and frees it after the test.
func add_node(n: Node) -> Node:
	tree.root.add_child(n)
	_nodes.append(n)
	return n


func check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)


func check_eq(actual, expected, message: String) -> void:
	if actual != expected:
		failures.append("%s: expected %s, got %s" % [message, expected, actual])


func check_near(actual: float, expected: float, tolerance: float, message: String) -> void:
	if absf(actual - expected) > tolerance:
		failures.append("%s: expected %.3f +/- %.3f, got %.3f" % [message, expected, tolerance, actual])


## A fresh world on the first mission map, not ticking on its own.
func make_world(seed_value: int = 698) -> World:
	var w := World.new()
	w.auto_tick = false
	add_node(w)
	w.load_map("res://data/maps/meadow_01.json", seed_value)
	return w


## Pays for a site whose front, as in the picture, looks at a new road.
func place_by_road(w: World, id: StringName, origin: Vector2i) -> Building:
	var def := Library.building(id)
	for c in def.front_cells(origin, def.front):
		w.lay_road(c)
	return w.place_building(id, origin, def.front)

## A quiet world with nothing on the ground and none of our people, for tests that bring
## their own.
func make_quiet_world() -> World:
	var w := make_world()
	w.enemy_ai.time_to_raid = 1e9
	for u in w.units.duplicate():
		if not u.def.is_animal and u.owner_id == World.PLAYER:
			w.kill_unit(u, null)
	for item in w.items:
		item.lie_at(Vector2(-50.0, -50.0))
	return w


## Takes the palisade and the watchtowers of the bandits away, for fights on open ground.
func open_camp(w: World) -> void:
	for b in w.buildings.duplicate():
		if b.owner_id == World.ENEMY and (b is Wall or b is Tower):
			w.destroy_building(b)
	w.tick(1.0 / 30.0)


## Lets the game run for some seconds, or until something is true. Returns whether it is.
func run_world(w: World, seconds: float, until := Callable()) -> bool:
	for i in int(seconds * 30.0):
		if until.is_valid() and until.call():
			return true
		w.tick(1.0 / 30.0)
	return until.is_valid() and until.call()


## True when a person has nothing to do and has come back from small jobs nearby.
func is_resting(u: Unit) -> bool:
	return u.order == Unit.Order.NONE and u._errand_from == Unit.NOWHERE
