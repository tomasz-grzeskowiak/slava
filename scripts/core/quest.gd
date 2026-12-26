class_name Quest
extends RefCounted
## What has to be done in a mission of the campaign, and what happens on the way. A mission goes
## through stages (data/campaign/*.json). A stage has
##   "say"     who speaks when it begins, and what
##   "goals"   what has to be done; a goal that was reached once stays reached
##   "until"   a time of the game: then the stage ends, whatever was done, and not before
##   "raids"   enemies who come "after" so many seconds, "from" a cell of the map ("burn": they go
##             for the houses, not for the herd; "to": they go for a place, or for the "cart", but
##             only while it is ours)
##   "more"    raids without an end, one "every" so many seconds, "from" each of these cells in turn
##   "convoys" carts of amber with their guards, which try to get along a "way"
##   "arrive"  people who come to us when the stage begins
## The mission itself may have
##   "places"  what has to be taken, held or lit ("cell", "radius", "seconds"): it is ours when our
##             people have been there so long without an enemy, and it is lost the same way, unless
##             it "keeps". A "gate" stands open from then on, a "fire" burns.
##   "carts"   carts of amber that stand on the map from the beginning
##   "captives" people who join us when somebody of ours comes and no guard is near
##   "cows"    those that were stolen and have to come back
## Everything in a list may have an "if": then it is there only for a player who has chosen so in
## an earlier mission, see Campaign.choose().
## The mission is won after the last stage. It is lost when nobody is left, when the building
## "stands" has fallen, when too few of the stolen cows live or when too many carts got away.
##
## World asks look() twice a second, so the story keeps the same time in every game.

enum Outcome { NONE, WON, LOST }

const NEAR := 9.0   # cells from its barn: a cow that was brought back is home
const LOOK := 0.5   # seconds between two looks, see World._check_end()
const CALL := 3.5   # cells; captives come along with somebody so near
const GUARDED := 7.5  # cells; but not while an enemy is so near
const CROWD := 12   # raids without an end wait while so many raiders are on the map

var world: World
var id := ""
var stage := -1
var since := 0.0            # when this stage began
var reached: Array = []     # for each goal of the stage, whether it is done
var sent := 0               # raids of this stage that are on their way or beaten
var stolen: Dictionary = {} # cows that have to come back: number -> key of the name
var rescued: Array = []     # those that are home
var roads := 0              # cells of road that were there at the beginning
var loss := ""              # why the mission was lost, a key
var ours: Array = []        # places that are ours now
var held: Dictionary = {}   # place -> seconds that it has been in our hands
var kept := 0.0             # seconds that enough places have been ours in this stage
var more_sent := 0          # raids of "more" that are on their way or beaten
var more_at := 0.0          # and when the next one comes
var convoys_sent := 0
var captives: Dictionary = {}  # group -> numbers of those who are still there
var stood: Dictionary = {}  # building -> how many the enemy had at the beginning
var carts_taken := 0
var carts_home := 0
var carts_lost := 0
var _tale: Dictionary = {}  # the mission as this player gets it


static func create(game_world: World, chapter: String) -> Quest:
	var quest := Quest.new()
	quest.world = game_world
	quest.id = chapter
	quest._tale = _for_choices(Campaign.mission(chapter), game_world.setup.choices)
	return quest


## A copy without what belongs to another choice.
static func _for_choices(part: Variant, choices: Array) -> Variant:
	if part is Array:
		return part.filter(func(p): return not (p is Dictionary and p.has("if") and not p["if"] in choices)).map(_for_choices.bind(choices))
	if part is Dictionary:
		var out := {}
		for key in part:
			out[key] = _for_choices(part[key], choices)
		return out
	return part


func mission() -> Dictionary:
	return _tale


func places() -> Dictionary:
	return mission().get("places", {})


## The middle of a cell that is given as [x, y].
static func point(cell: Array) -> Vector2:
	return Iso.cell_center(Vector2i(cell[0], cell[1]))


func stages() -> Array:
	return mission()["stages"]


func current() -> Dictionary:
	return stages()[stage] if stage >= 0 else {}


func goals() -> Array:
	return current().get("goals", [])


## The village of this mission does not stand where the map has it.
func is_elsewhere() -> bool:
	return mission().has("camera")


## The hour when the mission begins, see Daylight. Where one is given, the night is part of the
## mission, and the hours go by even for somebody who has switched them off.
func first_hour() -> float:
	return mission().get("hour", Daylight.START)


# --- before the mission ---------------------------------------------------------------------------

## Makes the map that of the mission, before anything stands on it.
func change(map: MapData) -> void:
	map.entities = entities(map.entities)
	map.raids = map.raids.merged(mission().get("raids", {}), true)
	if mission().has("camera"):
		map.start_camera = Vector2(mission()["camera"][0], mission()["camera"][1])


## What stands on the map in this mission: without what the mission leaves out, with what it adds,
## and with new people in place of those the player has met before.
func entities(all: Array) -> Array:
	var change := mission()
	var without: Array = change.get("without", [])
	var out := all.filter(func(e: Dictionary) -> bool: return not _is_left_out(e, without)).duplicate(true)
	out.append_array((change.get("with", []) as Array).duplicate(true))
	for group: Dictionary in change.get("captives", []):
		for i in group["people"].size():
			var at := Vector2i(group["cell"][0] + i % 2, group["cell"][1] + i / 2)
			out.append({"type": "unit", "id": group["people"][i], "owner": World.WILD, "cell": [at.x, at.y], "ai": "captive", "group": group["id"]})
	var carried := world.setup.party.map(func(p: Dictionary): return p["item"])
	out = out.filter(func(e: Dictionary) -> bool: return e.get("type", "") != "item" or not e["id"] in carried)
	var taken := {}
	for face: String in world.setup.known:
		taken[face] = true
	for person: Dictionary in world.setup.party:
		taken[person["face"]] = true
	for e: Dictionary in out:
		if e.has("name"):
			e["name"] = tr(e["name"])  # a cow of the story has a key, people have their names
		var is_captive: bool = e.get("ai", "") == "captive"  # villagers too, with names of their own
		if not e.has("look") and not is_captive:
			continue
		if is_captive or taken.has(e["look"]):
			var fresh := Library.characters(Library.trade(Library.unit(StringName(e["id"])))).filter(func(c: Dictionary) -> bool: return not taken.has(c["id"]))
			e["look"] = fresh[0]["id"] if not fresh.is_empty() else ""
			e["name"] = fresh[0]["name"] if not fresh.is_empty() else ""
		taken[e["look"]] = true
	return out


static func _is_left_out(e: Dictionary, without: Array) -> bool:
	var owner := int(e.get("owner", World.WILD if e["type"] in ["item", "decor"] else World.PLAYER))
	return (("bandits" in without and owner == World.ENEMY)
			or ("cows of others" in without and e.get("id", "") == "cow" and owner != World.PLAYER)
			or ("village" in without and (owner == World.PLAYER or e.get("visual", "") in ["well", "churn", "trough"])))


## Everybody is on the map: the party comes, and the first stage begins.
func begin() -> void:
	for kind: String in mission().get("start", {}):
		world.bank.add(StringName(kind), int(mission()["start"][kind]))
	for face: String in world.setup.known:
		world.meet(face)
	for gift: Dictionary in mission().get("gifts", []):
		world.bank.add(StringName(gift["kind"]), int(gift["count"]))
	for key: String in mission().get("cows", {}):
		for u in world.units:
			if u is Cow and u.owner_id != World.PLAYER and u.display_name == tr(key):
				stolen[u.uid] = key
	for group: Dictionary in mission().get("captives", []):
		captives[group["id"]] = world.units.filter(func(u): return u.ai_mode == "captive" and u.grid_pos.distance_to(point(group["cell"])) < 3.0).map(func(u): return u.uid)
	for b in world.buildings:
		if b.owner_id == World.ENEMY:
			stood[b.def.id] = int(stood.get(b.def.id, 0)) + 1
	for cart: Dictionary in mission().get("carts", []):
		_send_cart(cart)
	Campaign.bring(world, world.setup.party, world.map.start_camera)
	roads = world.map.roads.count(1)
	_enter(0)


func _enter(number: int) -> void:
	stage = number
	since = world.time
	sent = 0
	more_sent = 0
	more_at = since + float(current().get("more", {}).get("after", 0.0))
	convoys_sent = 0
	kept = 0.0
	reached = goals().map(func(_g): return false)
	for group: Dictionary in current().get("arrive", []):
		for i in int(group.get("count", 1)):
			var u := world.spawn_unit(StringName(group["id"]), point(group["cell"]), World.PLAYER, null, group.get("look", ""), world.tr(group["name"]) if group.has("name") else "")
			u.in_story = group.get("in_story", false)
			u.grid_pos = world.free_spot(u.grid_pos, u)
			u.guard_post = u.grid_pos
			u.stand_at(Iso.grid_to_world(u.grid_pos))
	_say(current().get("say", {}))
	world.quest_changed.emit()


func _say(words: Dictionary) -> void:
	if not words.is_empty():
		world.told.emit(words["who"], words["key"])


# --- during the mission -----------------------------------------------------------------------------

func look() -> Outcome:
	_watch_cows()
	_watch_captives()
	_watch_places()
	if _is_lost():
		return Outcome.LOST
	_send_raids()
	for i in reached.size():
		if not reached[i] and count(goals()[i]) >= need(goals()[i]):
			reached[i] = true
			if goals()[i].get("spend", false):  # it goes on the table
				world.bank.add(StringName(goals()[i]["id"]), -need(goals()[i]))
			world.quest_changed.emit()
	var over: bool = world.time >= current()["until"] if current().has("until") else not reached.has(false)
	if over:
		if stage + 1 == stages().size():
			return Outcome.WON
		_enter(stage + 1)
	return Outcome.NONE


## Whose way home from the bandits is over.
func _watch_cows() -> void:
	for uid: int in stolen:
		if uid in rescued:
			continue
		var cow: Unit = world.find_thing(uid)
		if cow == null or cow.dead or cow.owner_id != World.PLAYER or not World.alive(cow.home) or cow.grid_pos.distance_to(cow.home.door_point()) > NEAR:
			continue
		rescued.append(uid)
		_say(mission()["cows"][stolen[uid]])
		world.quest_changed.emit()


func _is_lost() -> bool:
	if world.count_alive(World.PLAYER) == 0:
		loss = "END_DEFEAT_TEXT"
	elif mission().has("stands") and not world.buildings.any(func(b): return b.owner_id == World.PLAYER and not b.dead and b.def.id == StringName(mission()["stands"])):
		loss = "QUEST_LOST_BUILDING"
	elif not stolen.is_empty() and stolen.keys().filter(func(uid): return uid in rescued or World.alive(world.find_thing(uid))).size() < _cows_needed():
		loss = "QUEST_LOST_COWS"
	elif carts_lost > _carts_to_spare():
		loss = "QUEST_LOST_CARTS"
	return loss != ""


func _cows_needed() -> int:
	var most := 0
	for part: Dictionary in stages():
		for goal: Dictionary in part.get("goals", []):
			if goal["kind"] == "rescue":
				most = maxi(most, need(goal))
	return most


## How many carts of all stages may get away before the goal is out of reach.
func _carts_to_spare() -> int:
	var spare := 0
	for part: Dictionary in stages():
		for goal: Dictionary in part.get("goals", []):
			if goal["kind"] == "stop":
				spare += part["convoys"].size() - need(goal)
	return spare


# --- captives ---------------------------------------------------------------------------------------

func _watch_captives() -> void:
	for group: Dictionary in mission().get("captives", []):
		var there: Array = captives.get(group["id"], []).map(world.find_thing).filter(World.alive)
		if there.is_empty():
			continue
		var at: Vector2 = there[0].grid_pos
		if not _somebody(World.PLAYER, at, CALL) or _somebody(World.ENEMY, at, GUARDED):
			continue
		captives[group["id"]] = []
		for u: Unit in there:
			world.join(u, World.PLAYER)
		world.message.emit(world.tr("MSG_FREED") % ", ".join(there.map(func(u): return u.display_name)))
		_say(group.get("say", {}))
		world.quest_changed.emit()


func _somebody(side: int, at: Vector2, radius: float) -> bool:
	return world.units.any(func(u): return u.owner_id == side and not u.dead and not u.def.is_animal and u.grid_pos.distance_to(at) <= radius)


# --- places -----------------------------------------------------------------------------------------

## The places of a mission can be seen on the map from the stage that needs them.
func show_places() -> void:
	for place: String in places():
		world.entities.add_child(Spot.create(self, place))


func is_open(place: String) -> bool:
	return stage >= int(places()[place].get("stage", 0))


## 0 = nobody of ours has been there, 1 = it is ours.
func hold(place: String) -> float:
	return clampf(float(held.get(place, 0.0)) / float(places()[place]["seconds"]), 0.0, 1.0)


func _watch_places() -> void:
	for place: String in places():
		var data: Dictionary = places()[place]
		var is_ours: bool = place in ours
		if not is_open(place) or (is_ours and data.get("keeps", false)):
			continue
		var at := point(data["cell"])
		var we := _somebody(World.PLAYER, at, data["radius"])
		var they := _somebody(World.ENEMY, at, data["radius"])
		if we != they:
			held[place] = clampf(float(held.get(place, 0.0)) + (LOOK if we else -LOOK), 0.0, data["seconds"])
		if not is_ours and hold(place) >= 1.0:
			ours.append(place)
			_on_place_taken(data)
		elif is_ours and hold(place) <= 0.0:
			ours.erase(place)
			world.message.emit(world.tr(data.get("lost_key", "MSG_PLACE_LOST")) % world.tr(data["key"]))
			world.quest_changed.emit()
	for goal in goals():
		if goal["kind"] == "keep" and _ours_of(goal) >= int(goal["of"]):
			kept += LOOK


func _on_place_taken(data: Dictionary) -> void:
	world.message.emit(world.tr(data.get("ours_key", "MSG_PLACE_OURS")) % world.tr(data["key"]))
	if data.get("gate", false):
		for b in world.buildings.duplicate():
			if b is Wall and b.is_gate() and b.owner_id == World.ENEMY and b.center_grid().distance_to(point(data["cell"])) < 5.0:
				world.set_gate(b, Wall.Mode.OPEN)
	_say(data.get("say", {}))
	world.quest_changed.emit()


func _ours_of(goal: Dictionary) -> int:
	return goal["places"].filter(func(p): return p in ours).size()


# --- raids and carts ----------------------------------------------------------------------------------

func _send_raids() -> void:
	var plan: Array = current().get("raids", [])
	while sent < plan.size() and world.time >= since + float(plan[sent]["after"]):
		var raid: Dictionary = plan[sent]
		sent += 1
		_send(raid, raid["from"])
	var more: Dictionary = current().get("more", {})
	if more.get("to") is String and more["to"] == "cart" and _our_cart() == null:
		more_at = world.time + float(more["after"])
	if not more.is_empty() and world.time >= more_at:
		more_at += float(more["every"])
		if world.enemy_ai.raiders_alive() >= CROWD:
			return  # whoever has lost a fight can still turn it round
		var turn: int = more_sent % more["from"].size()
		more_sent += 1
		_send(more.merged({"to": more["to"][turn]}, true) if more.get("to") is Array else more, more["from"][turn])
	var convoys: Array = current().get("convoys", [])
	while convoys_sent < convoys.size() and world.time >= since + float(convoys[convoys_sent]["after"]):
		convoys_sent += 1
		_send_cart(convoys[convoys_sent - 1])


## Enemies set out: "size" bandits, the first "archers" of them with bows, or "people" by trade.
func _send(raid: Dictionary, from: Array) -> void:
	var goal := Vector2.INF
	if raid.get("to", "") == "cart":
		if _our_cart() == null:
			return
		goal = _our_cart().grid_pos
	elif raid.has("to"):
		goal = point(places()[raid["to"]]["cell"])
	var mode := "seize" if raid.has("to") else ("burn" if raid.get("burn", false) else "raid")
	var people := EnemyDirector.band(int(raid.get("size", 0)), int(raid.get("archers", 0))) + (raid.get("people", []) as Array)
	var band := world.enemy_ai.send(point(from), people, mode, goal)
	if raid.get("to", "") == "cart":
		_our_cart().hunters.append_array(band.map(func(u): return u.uid))
	world.raid_started.emit(sent + more_sent)
	world.message.emit(world.tr(raid["key"]) if raid.has("key") else world.tr("MSG_RAID") % people.size())


## A cart that our people bring home now.
func _our_cart() -> Cart:
	for cart in world.carts:
		if cart.owner_id == World.PLAYER and not cart.arrived:
			return cart
	return null


## "cell" is where the cart stands, "way" where the enemy wants to go with it, "home" where we do.
func _send_cart(plan: Dictionary) -> void:
	var cart := Cart.new()
	cart.setup(world, point(plan["cell"]), World.ENEMY)
	cart.waits = plan.get("waits", false)
	if plan.has("way"):
		cart.ways[World.ENEMY] = plan["way"].map(point)
	if plan.has("home"):
		cart.ways[World.PLAYER] = plan["home"].map(point)
	world.add_cart(cart)
	for u in world.enemy_ai.send(cart.grid_pos, EnemyDirector.band(int(plan["size"]), int(plan.get("archers", 0))) + (plan.get("people", []) as Array), "escort", cart.grid_pos):
		cart.guards.append(u.uid)
	if plan.has("key"):
		world.message.emit(world.tr(plan["key"]))


func on_cart_taken(cart: Cart) -> void:
	if cart.owner_id != World.PLAYER:
		world.message.emit(world.tr("MSG_CART_LOST"))
		return
	world.message.emit(world.tr("MSG_CART_OURS"))
	if not cart.ways.has(World.PLAYER):  # it stays with us
		carts_taken += 1
		cart.arrived = true
		for kind: String in mission().get("in_a_cart", {}):
			world.bank.add(StringName(kind), int(mission()["in_a_cart"][kind]))
	world.quest_changed.emit()


## At the end of its way. A cart of the enemy is gone, with those who guard it.
func on_cart_home(cart: Cart) -> void:
	if cart.owner_id == World.PLAYER:
		carts_home += 1
	else:
		carts_lost += 1
		world.message.emit(world.tr("MSG_CART_GONE"))
		world.leave_with(cart)
	world.quest_changed.emit()


# --- goals --------------------------------------------------------------------------------------------

static func need(goal: Dictionary) -> int:
	return int(goal.get("count", 1))


## How much of a goal is done now.
func count(goal: Dictionary) -> int:
	match goal["kind"]:
		"cows":
			return world.count_units(&"cow", World.PLAYER)
		"build":
			return world.buildings.filter(func(b): return b.owner_id == World.PLAYER and not b.dead and b.constructed and b.def.id == StringName(goal["id"])).size()
		"road":
			return world.map.roads.count(1) - roads
		"people":
			return _people(func(u): return String(u.def.id) in goal["ids"])
		"fighters":
			return _people(func(u): return u.def.damage > 0 and not u is Helper and (u.def.id == &"axeman" or Library.trade(u.def) != &"woodcutter"))
		"promoted":
			return _people(func(u): return u.def.tier > 1)
		"guarded":
			return world.buildings.filter(func(b): return b is Tower and b.owner_id == World.PLAYER and not b.dead and b.guest != null).size()
		"rescue":
			return rescued.size()
		"repel":
			return sent - (1 if world.enemy_ai.raiders_alive() > 0 else 0)
		"hold":
			return int(world.time >= current()["until"])
		"stock":
			return world.bank.get_amount(StringName(goal["id"]))
		"free":
			return _groups_of(goal).reduce(func(sum: int, group: Dictionary): return sum + (group["people"].size() if captives[group["id"]].is_empty() else 0), 0)
		"raze":
			return int(stood.get(StringName(goal["id"]), 0)) - _of_enemy(goal["id"])
		"take":
			return _ours_of(goal)
		"keep":
			return int(kept)
		"cart":
			return carts_home
		"stop":
			return carts_taken
		"beat":
			return int(not world.units.any(func(u): return u.owner_id == World.ENEMY and u.def.id == StringName(goal["id"]) and not u.dead))
	push_error("Unknown goal %s" % goal["kind"])
	return 0


## The captives that a goal is about: some of the "groups", or all.
func _groups_of(goal: Dictionary) -> Array:
	return mission().get("captives", []).filter(func(g): return not goal.has("groups") or g["id"] in goal["groups"])


func _of_enemy(building: String) -> int:
	return world.buildings.filter(func(b): return b.owner_id == World.ENEMY and not b.dead and b.def.id == StringName(building)).size()


## Where on the map a goal waits for us now: for the marks on the small map and for a click on the
## goal.
func where(goal: Dictionary) -> Array[Vector2]:
	var out: Array[Vector2] = []
	match goal["kind"]:
		"free":
			for group in _groups_of(goal):
				if not captives[group["id"]].is_empty():
					out.append(point(group["cell"]))
		"raze":
			for b in world.buildings:
				if b.owner_id == World.ENEMY and not b.dead and b.def.id == StringName(goal["id"]):
					out.append(b.center_grid())
		"take", "keep":
			for place: String in goal["places"]:
				if goal["kind"] == "keep" or not place in ours:
					out.append(point(places()[place]["cell"]))
		"cart", "stop":
			for cart in world.carts:
				if not cart.arrived:
					out.append(cart.grid_pos)
		"beat":
			for u in world.units:
				if u.owner_id == World.ENEMY and not u.dead and u.def.id == StringName(goal["id"]):
					out.append(u.grid_pos)
	return out


func _people(which: Callable) -> int:
	return world.units.filter(func(u): return u.owner_id == World.PLAYER and not u.dead and not u.def.is_animal and which.call(u)).size()


## What is shown behind a goal: "2/4", nothing for something that is only done or not.
func progress(number: int) -> String:
	var goal: Dictionary = goals()[number]
	if need(goal) == 1:
		return ""
	return "%d/%d" % [need(goal) if reached[number] else clampi(count(goal), 0, need(goal)), need(goal)]


## Seconds until the stage ends by itself, or -1.
func time_left() -> float:
	return maxf(0.0, current()["until"] - world.time) if current().has("until") else -1.0


## What to do now, in the words of the first goal that is open.
func tip() -> String:
	for i in reached.size():
		if not reached[i] and goals()[i].has("tip"):
			return goals()[i]["tip"]
	return current().get("tip", "")
