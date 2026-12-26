class_name Campaign
extends RefCounted
## The missions that tell a story, in their order, and how far this player has come. A mission is a
## file in data/campaign: which map, what people say, what has to be done (Quest reads that part).
##
## After a mission the player chooses three people who go on. They keep their name, face, trade and
## what they carry. Whoever has once been in the village never comes back as a new recruit, so
## somebody who fell stays gone.

const FOLDER := "res://data/campaign/"
const LIST := FOLDER + "campaign.json"
const PARTY := 3  # so many people go on to the next mission

static var _list: Dictionary = {}
static var _missions: Dictionary = {}


static func _ensure_loaded() -> void:
	if _list.is_empty():
		_list = JSON.parse_string(FileAccess.get_file_as_string(LIST))
		for id: String in _list["missions"]:
			_missions[id] = JSON.parse_string(FileAccess.get_file_as_string(FOLDER + id + ".json"))


static func missions() -> Array:
	_ensure_loaded()
	return _list["missions"]


static func mission(id: String) -> Dictionary:
	_ensure_loaded()
	return _missions.get(id, {})


## Who tells the story: "name" (a key), "picture" and "face", the part of the picture for a small
## frame as [x, y, side].
static func hero(id: String) -> Dictionary:
	_ensure_loaded()
	return _list["heroes"].get(id, {})


static func heroes() -> Array:
	_ensure_loaded()
	return _list["heroes"].keys()


## The mission before or after this one, or "".
static func neighbour(id: String, step: int) -> String:
	var number := missions().find(id) + step
	return missions()[number] if number >= 0 and number < missions().size() else ""


# --- how far the player has come --------------------------------------------------------------

## Mission -> {"party": people who went on, "known": faces of everybody who was in the village,
## "choice": what was decided at its end}.
static func progress() -> Dictionary:
	return Settings.get_value("campaign", {})


static func is_done(id: String) -> bool:
	return progress().has(id)


static func is_open(id: String) -> bool:
	return neighbour(id, -1) == "" or is_done(neighbour(id, -1))


## The first mission that waits for the player, or "" when all are done.
static func next_open() -> String:
	for id: String in missions():
		if not is_done(id):
			return id
	return ""


## A won mission counts at once, with the people that the game proposes; the player may still
## choose others.
static func finish(id: String, party: Array, known: Array) -> void:
	var all := progress().duplicate(true)
	all[id] = (all.get(id, {}) as Dictionary).merged({"party": party, "known": known}, true)
	Settings.set_value("campaign", all)


## The answers a player can give at the end of a mission, or [].
static func options(id: String) -> Array:
	for words: Dictionary in mission(id).get("ending", []):
		if words.has("choice"):
			return words["choice"]
	return []


## What a player decides at the end of a mission changes the missions after it: everything there
## with an "if" waits for one of these answers, see Quest.
static func choose(id: String, answer: String) -> void:
	var all := progress().duplicate(true)
	all[id] = (all.get(id, {}) as Dictionary).merged({"choice": answer}, true)
	Settings.set_value("campaign", all)


## The answer given at the end of a mission; the first one for somebody who has left before.
static func choice(id: String) -> String:
	return "" if options(id).is_empty() else progress().get(id, {}).get("choice", options(id)[0]["id"])


static func setup_for(id: String) -> MatchSetup:
	var setup := MatchSetup.mission(mission(id)["map"])
	setup.chapter = id
	var before := neighbour(id, -1)
	if is_done(before):
		setup.party = (progress()[before]["party"] as Array).duplicate(true)
	while before != "":
		if choice(before) != "":
			setup.choices.append(choice(before))
		if is_done(before):
			for face: String in progress()[before]["known"]:
				if not face in setup.known:
					setup.known.append(face)
		before = neighbour(before, -1)
	return setup


# --- people who go on ----------------------------------------------------------------------------

## Everybody in the village who can go on, the most experienced first. People of the story come by
## themselves.
static func candidates(world: World) -> Array:
	var people := world.units.filter(func(u): return u.owner_id == World.PLAYER and not u.dead and not u.def.is_animal and not u.in_story)
	people.sort_custom(func(a: Unit, b: Unit) -> bool:
		var one := _experience(a)
		var other := _experience(b)
		return one > other or (one == other and a.uid < b.uid))
	return people


static func _experience(u: Unit) -> int:
	return u.kills + (10 if u.def.tier > 1 else 0) + (3 if u.item != null else 0) + (2 if u.companion != null else 0)


## The faces of all ready-made characters that have been in the village so far, on this way and
## before; whoever is not in the party does not come again.
static func met(world: World) -> Array:
	return world._met.keys().filter(func(face: String) -> bool: return Library.character_name(face) != "")


## What is remembered of a person between two missions.
static func remember(u: Unit) -> Dictionary:
	return {
		"id": String(u.def.id),
		"face": u.face_id,
		"name": u.display_name,
		"item": String(u.item.def.id) if u.item != null else "",
		"animal": String(u.companion.def.id) if u.companion != null else "",
	}


## Puts the party on the map, near a point.
static func bring(world: World, party: Array, at: Vector2) -> void:
	for person: Dictionary in party:
		if Library.unit(StringName(person["id"])) == null:
			continue  # from a version that had other trades
		var u := world.spawn_unit(StringName(person["id"]), at, World.PLAYER, null, person["face"], person["name"])
		u.grid_pos = world.free_spot(at, u)
		u.guard_post = u.grid_pos
		u.stand_at(Iso.grid_to_world(u.grid_pos))
		if Library.item(StringName(person["item"])) != null:
			world.take_item(u, world.spawn_item(StringName(person["item"]), u.grid_pos))
		if Library.companion(StringName(person["animal"])) != null:
			world.pick_up(u, world.spawn_companion(StringName(person["animal"]), u.grid_pos, World.PLAYER))


## Forgets what was read and what was won; for tests.
static func forget() -> void:
	Settings.set_value("campaign", {})
