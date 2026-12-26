class_name Snapshot
extends RefCounted
## The whole state of a game as plain data, and a game from such data. It serves saved games and
## games over the network, where a computer that has got out of step takes over the state of the host.
##
## Objects are read through their script variables, so a new variable is saved without a word here.
## What only belongs to the picture is left out: SKIP names it, and nodes that are not on the lists
## of the world are never saved. Units, buildings, animals and things refer to each other by number.

const VERSION := 1
const LISTS: Array[StringName] = [&"buildings", &"units", &"companions", &"items"]
const SKIP: Array[StringName] = [&"world", &"_world", &"view", &"selected", &"marked", &"def", &"config", &"_stage", &"_base_offset", &"_floor", &"_pieces",
	&"_flash", &"_death_time", &"_figure", &"_flying", &"_notes", &"_growing", &"_levels", &"_tale", &"_sprite"]
## The variables of the world itself. The rest follows from the map and from what stands on it.
const WORLD: Array[StringName] = [&"time", &"finished", &"teams", &"_grass_timer", &"_end_check", &"_song_check", &"_music", &"_storms", &"_searches", &"_last_uid", &"_met"]
# Marks of what plain data cannot say.
const THING := "#"   # [mark, uid]
const OBJECT := "O"  # [mark, number in "objects"]
const LIST := "A"
const TABLE := "D"
const RESOURCE := "R"

var _world: World
var _objects: Array = []      # taking: data of helpers such as SlotPool; restoring: the same data
var _numbers: Dictionary = {}  # helper -> its number while taking, number -> helper while restoring


# --- taking ---------------------------------------------------------------------------------

static func take(world: World) -> Dictionary:
	return Snapshot.new()._take(world)


static func to_bytes(state: Dictionary) -> PackedByteArray:
	var plain := var_to_bytes(state)
	var out := PackedByteArray([0, 0, 0, 0])
	out.encode_u32(0, plain.size())
	out.append_array(plain.compress(FileAccess.COMPRESSION_ZSTD))
	return out


## Returns {} for something that is not a state of this version.
static func from_bytes(bytes: PackedByteArray) -> Dictionary:
	if bytes.size() < 8:
		return {}
	var plain := bytes.slice(4).decompress(mini(bytes.decode_u32(0), 64 * 1024 * 1024), FileAccess.COMPRESSION_ZSTD)
	if plain.is_empty():
		return {}
	var state: Variant = bytes_to_var(plain)
	return state if state is Dictionary and state.get("version", 0) == VERSION else {}


func _take(world: World) -> Dictionary:
	_world = world
	var state := {"version": VERSION, "setup": world.setup.to_data(), "rng": world.rng.state, "roads": world.map.roads, "world": {}}
	for key in WORLD:
		state["world"][key] = _pack(world.get(key))
	state["grass"] = _fields(world.grass)
	for list in LISTS:
		state[list] = world.get(list).filter(func(n): return not n.dead).map(_record)
	state["arrows"] = world.arrows.filter(func(a): return World.alive(a.target) and not a.done).map(_fields)
	state["traps"] = world.traps.map(_fields)
	state["carts"] = world.carts.map(_fields)
	state["bandits"] = _fields(world.enemy_ai)
	state["quest"] = _fields(world.quest) if world.quest != null else {}
	state["villages"] = world.villages.values().map(_fields)
	state["objects"] = _objects
	return state


## What is needed to make the node, and its variables.
func _record(n: Node2D) -> Dictionary:
	return {"id": n.def.id, "fields": _fields(n)}


func _fields(of: Object) -> Dictionary:
	var out := {}
	for property in of.get_property_list():
		var key := StringName(property["name"])
		if not property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE or key in SKIP:
			continue
		var value: Variant = of.get(key)
		if _is_gone(value):
			out[key] = null
			continue
		if value is Node and not _is_known(value):
			continue
		if value is Callable or value is Signal:
			continue
		out[key] = _pack(value)
	return out


static func _is_known(n: Node) -> bool:
	return n is Unit or n is Building or n is Companion or n is Item


## Freed or dead: nobody needs to remember them.
static func _is_gone(value: Variant) -> bool:
	return typeof(value) == TYPE_OBJECT and (not is_instance_valid(value) or (value is Node and _is_known(value) and value.dead))


func _pack(value: Variant) -> Variant:
	if _is_gone(value):
		return null
	if value is Array:
		return [LIST, (value as Array).filter(func(v): return not _is_gone(v)).map(_pack)]
	if value is Dictionary:
		return [TABLE, (value as Dictionary).keys().map(func(k): return [_pack(k), _pack(value[k])])]
	if not value is Object:
		return value
	if value is Node:
		return [THING, value.uid]
	if value is Resource:
		return [RESOURCE, (value as Resource).resource_path]
	if not _numbers.has(value):
		_numbers[value] = _objects.size()
		_objects.append(null)  # keeps the number for those that refer back to it
		_objects[_numbers[value]] = {"script": value.get_script().resource_path, "fields": _fields(value)}
	return [OBJECT, _numbers[value]]


# --- restoring --------------------------------------------------------------------------------

## Fills a new world, which has to be in the tree already.
static func restore(world: World, state: Dictionary) -> void:
	Snapshot.new()._restore(world, state)


func _restore(world: World, state: Dictionary) -> void:
	_world = world
	_objects = state["objects"]
	world.start(MatchSetup.from_data(state["setup"]), state["roads"])
	# Buildings come first, because they shape the ground for everybody else.
	for record: Dictionary in state["buildings"]:
		_make_building(record)
	for record: Dictionary in state["units"]:
		var f: Dictionary = record["fields"]
		var look: String = f["visual_id"] if Library.unit(record["id"]).is_animal else f["face_id"]
		_fill(world.spawn_unit(record["id"], f["grid_pos"], f["owner_id"], null, look, f["display_name"]), {"uid": f["uid"]})
	for record: Dictionary in state["companions"]:
		_fill(world.spawn_companion(record["id"], record["fields"]["grid_pos"], record["fields"]["owner_id"]), {"uid": record["fields"]["uid"]})
	for record: Dictionary in state["items"]:
		_fill(world.spawn_item(record["id"], record["fields"]["grid_pos"]), {"uid": record["fields"]["uid"]})
	# Now everybody can be found by number.
	for i in state["villages"].size():
		_fill(world.villages.values()[i], state["villages"][i])
	for list in LISTS:
		var there: Array = world.get(list)
		for i in there.size():
			_fill(there[i], state[list][i]["fields"])
	for fields: Dictionary in state["arrows"]:
		var arrow := Arrow.new()
		_fill(arrow, fields)
		world.add_arrow(arrow)
	for fields: Dictionary in state["traps"]:
		var trap := Trap.new()
		trap.world = world
		_fill(trap, fields)
		world.put_trap(trap)
	for fields: Dictionary in state.get("carts", []):  # older saves have none
		var cart := Cart.new()
		cart.world = world
		_fill(cart, fields)
		world.add_cart(cart)
	_fill(world.enemy_ai, state["bandits"])
	if world.quest != null:
		_fill(world.quest, state["quest"])
	_fill(world.grass, state["grass"])
	world.grass.refresh_all()
	for key: StringName in state["world"]:
		_put(world, key, state["world"][key])
	world.rng.state = state["rng"]
	_show_all()


func _make_building(record: Dictionary) -> void:
	var f: Dictionary = record["fields"]
	var b := _world.spawn_building(record["id"], f["cell"], f["front"], f["owner_id"], f["constructed"])
	b.uid = f["uid"]
	b.build_progress = f["build_progress"]
	if b is Wall and b.is_gate():
		b.mode = f["mode"]
		if b.constructed:
			_world.close_wall(b)


## The pictures catch up with the variables.
func _show_all() -> void:
	for b in _world.buildings:
		b._update_look()
		b._overlay.queue_redraw()
		if b is Tower and b.guest != null:
			b._place_guest()
	for u in _world.units:
		u.position = u._place if u.post == null else u.position
		u.view.modulate.a = 1.0
		u.queue_redraw()
	for i in _world.items:
		i.visible = i.is_lying()
		i.position = Iso.grid_to_world(i.grid_pos)
	for c in _world.companions:
		c.position = Iso.grid_to_world(c.grid_pos)
		if c is FlyingCompanion:
			c._show()
	for c in _world.villages.values():
		for cell: Vector2i in c.road_plan:
			_world.terrain.refresh(cell)
	_world.terrain.catch_up()


func _fill(object: Object, fields: Dictionary) -> void:
	for key: StringName in fields:
		_put(object, key, fields[key])


func _put(object: Object, key: StringName, packed: Variant) -> void:
	var now: Variant = object.get(key)
	if packed is Array and packed.size() == 2 and packed[0] is String and packed[0] == OBJECT:
		object.set(key, _helper(packed[1], now))
		return
	var value: Variant = _unpack(packed)
	if now is Array:  # keeps the type of its elements
		var list: Array = now.duplicate()
		list.clear()
		list.assign(value)
		object.set(key, list)
	elif now is Dictionary:  # others may hold the same table
		now.clear()
		now.merge(value)
	elif value != null or now is Object:
		object.set(key, value)


func _unpack(packed: Variant) -> Variant:
	if not packed is Array:
		return packed
	match packed[0]:
		LIST:
			return packed[1].map(_unpack)
		TABLE:
			var out := {}
			for pair: Array in packed[1]:
				out[_unpack(pair[0])] = _unpack(pair[1])
			return out
		THING:
			return _world.find_thing(packed[1])
		RESOURCE:
			return load(packed[1])
		OBJECT:
			return _helper(packed[1], null)
	return null


## A helper object: the one that is there already, or a new one. Those that share one get the same.
func _helper(number: int, there: Object) -> Object:
	if _numbers.has(number):
		return _numbers[number]
	var data: Dictionary = _objects[number]
	var path: String = data["script"]
	if there == null or there.get_script().resource_path != path:
		if not path.begins_with("res://scripts/"):
			return null
		there = load(path).new()
		there.set(&"_world", _world)  # where there is such a variable
		there.set(&"world", _world)
	_numbers[number] = there
	_fill(there, data["fields"])
	return there
