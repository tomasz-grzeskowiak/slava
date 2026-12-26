class_name Advisor
extends RefCounted
## One sentence for somebody who does not know the game yet: what a growing village lacks most
## now. It looks only at the village, not at what was done before, so after a lost herd it speaks
## of cows again. The menu of the game turns it off.

const HERD := 4  # as many as one barn takes
const ARMY := 6
const STORM := 12
const DOORSTEP := 12.0  # an enemy this near to a house is in the village


static func is_on() -> bool:
	return Settings.get_value("advice", true)


## The key of the text, or "" when there is nothing to say.
static func advice(world: World) -> String:
	if world.finished or world.mine().is_over:
		return ""
	var ours := world.buildings.filter(func(b): return b.owner_id == world.me and not b.dead)
	var people := world.units.filter(func(u): return u.owner_id == world.me and not u.dead and not u.def.is_animal)
	var fighters := people.filter(func(u): return u.def.damage > 0 and not u is Helper)
	var has := func(id: StringName) -> bool: return ours.any(func(b): return b.def.id == id)
	if not fighters.is_empty() and _is_raided(world, ours):
		return "ADVICE_DEFEND"
	if world.quest != null:
		return world.quest.tip()
	if ours.any(func(b): return not b.constructed) and not people.any(func(u): return u.order == Unit.Order.BUILD):
		return "ADVICE_SITE"
	if world.count_units(&"cow") + _expected(ours, &"cow") < HERD:
		return "ADVICE_COWS"
	if not has.call(&"apiary"):
		return "ADVICE_APIARY"
	if not (has.call(&"hunters_hut") or has.call(&"warriors_hut")):
		return "ADVICE_HUT"
	if fighters.size() < ARMY:
		return "ADVICE_ARMY"
	if not people.any(func(u): return u.def.tier > 1):
		return "ADVICE_PROMOTE"
	if fighters.size() < STORM:
		return "ADVICE_MORE"
	return "ADVICE_SCOUT" if world.fog != null and not _knows_an_enemy(world) else "ADVICE_STORM"


## Somebody we see is at our door and not at their own: a camp may stand close to the village.
static func _is_raided(world: World, ours: Array) -> bool:
	for u in world.units:
		if u.dead or u.def.damage <= 0 or u.owner_id == World.WILD or world.allied(u.owner_id, world.me) or FogOfWar.hides(u):
			continue
		var near := func(b: Building) -> bool: return b.center_grid().distance_to(u.grid_pos) < DOORSTEP
		if ours.any(near) and not world.buildings.any(func(b): return b.owner_id == u.owner_id and not b.dead and near.call(b)):
			return true
	return false


## Cows that are paid for and will come out of the barn soon.
static func _expected(ours: Array, id: StringName) -> int:
	var sum := 0
	for b: Building in ours:
		sum += b.queue.count(id)
	return sum


static func _knows_an_enemy(world: World) -> bool:
	return world.buildings.any(func(b): return not b.dead and not b.def.decor and not world.allied(b.owner_id, world.me) and b.owner_id != World.WILD and not FogOfWar.hides(b))
