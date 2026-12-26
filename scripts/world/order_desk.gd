class_name OrderDesk
extends RefCounted
## Everything a person tells their village passes through here: clicks on the map and buttons on
## the screen. In a game for one the order is carried out at once. In a game over the network it
## goes to all computers first (NetGame), and all of them carry it out in the same step.
##
## Units, buildings, animals and things travel as their numbers (uid), see pack().
## What somebody may not do is refused in carry_out(), so a computer cannot order the people of
## another village about.

const THING := "#"  # marks a number that stands for something on the map

var world: World
## Set by a game over the network: gets the order instead of carry_out().
var post := Callable()


func _init(game_world: World) -> void:
	world = game_world


## Gives an order in the name of the person at this computer. Returns what came of it, or null
## when it has only been sent off.
func give(what: StringName, args: Array = []) -> Variant:
	if post.is_valid():
		post.call(what, pack(args))
		return null
	return carry_out(world.me, what, args)


## An order without references to live objects.
static func pack(value: Variant) -> Variant:
	if value is Array:
		return (value as Array).map(pack)
	if value is Object:
		return [THING, value.uid if World.alive(value) else 0]
	return value


## The same order with the objects of this computer; those that are gone are null.
func unpack(value: Variant) -> Variant:
	if not value is Array:
		return value
	if value.size() == 2 and value[0] is String and value[0] == THING:
		return world.find_thing(int(value[1]))
	return (value as Array).map(unpack)


func carry_out(side: int, what: StringName, args: Array) -> Variant:
	if world.finished or world.village(side) == null or world.village(side).is_over:
		return null
	var why := ""
	match what:
		&"move":
			world.order_move(args[0], args[1], side)
		&"attack":
			if World.alive(args[1]):
				world.order_attack(args[0], args[1], side)
		&"charge":
			world.order_charge(args[0], args[1], side)
		&"build":
			if World.alive(args[1]) and args[1] is Building and args[1].owner_id == side:
				world.order_build(args[0], args[1], side)
		&"road":
			world.order_road(args[0], side)
		&"fetch":
			if World.alive(args[1]) and not world.order_fetch(args[0], args[1], side):
				why = tr("ERR_ITEM_UNFIT") % args[1].display_name
		&"tame":
			if World.alive(args[1]):
				why = tr(world.order_tame(args[0], args[1], side))
		&"enter":
			if args[1] is Tower:
				world.order_enter(args[0], args[1], side)
		&"leave_tower":
			if _is_own(args[0], side):
				world.leave_tower(args[0])
		&"trap":
			if world.can_trap(args[1]):
				world.order_trap(args[0], args[1], side)
			else:
				why = tr("ERR_CANNOT_TRAP")
		&"recruit":
			if _is_own(args[0], side):
				why = tr(world.recruit(args[0], args[1]))
		&"promote":
			var people := world._own(args[0], side)
			if people.size() == 1:
				why = tr(world.promote(people[0], args[1]))
			elif world.promote_group(people, args[1]) == 0:
				why = tr("ERR_NO_HONEY")
		&"take_away":
			if _is_own(args[0], side) and args[1] != null and args[1] in [args[0].item, args[0].companion]:
				world.take_away(args[0], args[1])
		&"place":
			var site := world.place_building(args[0], args[1], args[2], side)
			if site != null:
				world.order_build(args[3], site, side)
			return site
		&"wall":
			_build_wall(side, args[0], args[1])
		&"plan_road":
			if world.plan_road(_cells(args[0]), side) > 0:
				world.order_road(args[1], side)
			elif not args[0].any(world.map.is_road):
				why = tr("ERR_CANNOT_ROAD")
		&"remove_road":
			why = tr(world.remove_road(args[0], side))
		&"clear":
			why = tr(world.clear_away(args[0], args[1], side))
		&"move_building":
			if _is_own(args[0], side):
				why = tr(world.move_building(args[0], args[1], args[2]))
		&"turn_building":
			if _is_own(args[0], side):
				why = tr(world.turn_building(args[0]))
		&"demolish":
			if _is_own(args[0], side):
				world.demolish(args[0])
		&"gate":
			if _is_own(args[0], side):
				world.set_gate(args[0], args[1])
		&"rally":
			if _is_own(args[0], side) and not world.set_rally(args[0], args[1]) and not args[0].occupies(Iso.cell_of(args[1])):
				why = tr("ERR_CANNOT_FLAG")
		_:
			push_error("Unknown order: %s" % what)
	if why != "":
		world.say(side, why)
	return why


static func _is_own(thing: Variant, side: int) -> bool:
	return World.alive(thing) and thing.owner_id == side


static func _cells(list: Array) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	out.assign(list)
	return out


func _build_wall(side: int, line: Array, builders: Array) -> void:
	var plan := world.plan_wall(_cells(line), side)
	if plan.is_empty():
		if not line.any(func(c): return world.walls.has(c)):
			world.say(side, tr("ERR_CANNOT_WALL"))
		return
	var sites := world.place_wall(plan, side)
	if not sites.is_empty():
		world.order_build(builders, sites[0], side)
	if sites.size() < plan.size():
		world.say(side, tr("MSG_WALL_SHORT") % [sites.size(), plan.size()])
