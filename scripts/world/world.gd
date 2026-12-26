class_name World
extends Node2D
## The game on one map: ground, grass, pathfinding, buildings, units, arrows, the villages and
## the bandits. All game logic advances in tick(), so tests can step it without a window.
##
## Sides: every unit and building has an owner_id. 0 and the numbers from 3 on are villages, 1 the
## bandits, 2 wild animals. `me` is the village of the person at this computer. Only pictures,
## messages and defaults for that person may depend on it, never what happens in the game:
## computers that play together all count the same game with another `me`.

signal milk_delivered(at: Vector2, amount: int)
signal unit_spawned(unit: Unit)
signal unit_died(unit: Unit)
signal unit_promoted(unit: Unit)
signal belongings_changed(unit: Unit)  # an artefact or an animal
signal garrison_changed(tower: Tower)
signal gate_changed(gate: Wall)
signal animal_tamed(animal: Node2D)  # a cow or a companion has a new master
signal building_placed(building: Building)
signal building_completed(building: Building)
signal building_destroyed(building: Building)
signal building_turned(building: Building)
signal building_moved(building: Building)
signal rally_changed(building: Building)
signal attacked(node: Node2D)
signal raid_started(wave: int)
signal village_fell(side: int)
signal game_over(won: bool)
signal message(text: String)
signal told(who: String, key: String)  # somebody of the story speaks, see Quest
signal quest_changed  # a goal was reached or a new stage began
signal sounded(what: StringName, at: Vector2)  # something that can be heard, at a point of the map

const STEP := 1.0 / 30.0  # seconds of the game in one step
const PLAYER := 0
const ENEMY := 1
const WILD := 2  # animals that belong to nobody
const FIRST_RIVAL := 3  # further villages have the numbers from here on
const VILLAGES: Array[int] = [PLAYER, FIRST_RIVAL, FIRST_RIVAL + 1, FIRST_RIVAL + 2]
const SEPARATION_PUSH := 0.5
const SQUARE := 2  # cells; nobody is so wide that they reach over a whole square
const HALF_AROUND: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]
const CLOSE_ENOUGH := 0.35  # cells; a walker held up this near its goal has arrived
const SEARCHES_PER_STEP := 3
const SAFE := 7.0  # nobody goes on an errand this near (cells) to an enemy
const PASSING := 0.8  # somebody who walks by takes what lies this near (cells)
const FULL_CREW := 4  # people who repair a badly damaged building without being told
const NEXT_SITE := 12.0  # builders who are done look this far (cells) for more work
const MOVERS := 2  # free builders who go by themselves to put up a building that was moved
const WORTH_HEALING := 3  # so much health has to be missing before a herbalist comes
const CURSE_ENDS := 1.0  # seconds; a curse that is almost over may be thrown again
const STORM_GAP := 0.9  # seconds between two strikes of a storm
const VILLAGE := 14.0  # cells around each of our buildings
const LONGEST_ROAD_CROSSING := 3  # road cells in a row that a gate can span
const SIDE_COLOURS := {
	PLAYER: Color(0.95, 0.78, 0.35), ENEMY: Color(0.95, 0.3, 0.22),
	FIRST_RIVAL: Color(0.36, 0.62, 0.95), FIRST_RIVAL + 1: Color(0.42, 0.8, 0.45), FIRST_RIVAL + 2: Color(0.78, 0.5, 0.92),
}

## When false, nothing advances on its own; call tick() yourself (tests).
var auto_tick := true
var paused := false
## Moves the game in place of the clock when several computers play it together, see NetGame.
var driver := Callable()
var _moved := true
var finished := false
var won := false
var map: MapData
var grass := GrassField.new()
var pathfinder := GridPathfinder.new()
var economy: EconomyConfig
var me := PLAYER
var fog: FogOfWar  # what this screen shows of the map, null when all of it
var villages: Dictionary = {}  # side -> Village
var teams: Dictionary = {}  # side -> team; a side that is not here is on its own
var setup: MatchSetup  # what was started
var orders := OrderDesk.new(self)  # what people at the keyboard tell their villages
var enemy_ai := EnemyDirector.new()
var quest: Quest  # the goals of a mission of the campaign, null in every other game
var units: Array[Unit] = []
var buildings: Array[Building] = []
var walls: Dictionary = {}  # cell -> Wall, also those under construction
var arrows: Array[Arrow] = []
var companions: Array[Companion] = []
var items: Array[Item] = []  # artefacts, on the ground and with people
var traps: Array[Trap] = []
var carts: Array[Cart] = []  # amber on wheels, only in the campaign
var rng := RandomNumberGenerator.new()
var _met := {}  # faces that have come to this world; a ready-made character comes only once
var start_camera := Vector2.ZERO
var flower_meadow: Array[Vector2i] = []  # every cell of it, also under buildings and roads
var time := 0.0

# What belongs to the village of the person at this computer, for the screen.
var bank: ResourceBank:
	get: return mine().bank
var road_plan: Dictionary:
	get: return mine().road_plan
var milk_total: int:
	get: return mine().milk_total
var honey_total: int:
	get: return mine().honey_total
var healed_total: int:
	get: return mine().healed_total
var enemies_killed: int:
	get: return mine().enemies_killed
var fallen: PackedStringArray:
	get: return mine().fallen

var terrain: LandView
var shades: Shades  # shadows of what stands still
var burns: Node2D  # marks of lightning on the ground
var woods: Woods
var entities: Node2D  # y-sorted: units, buildings, trees
var effects: Node2D   # drawn above entities: arrows, floating text, order markers
var _grass_timer := 0.0
var _end_check := 0.0
var _song_check := 0.0
var _music := false  # somebody played a moment ago
var _storms: Array[Dictionary] = []  # clouds that will strike again, see call_lightning()
var _searches := 0
var _last_uid := 0
var _dead_units: Array[Unit] = []
var _dead_buildings: Array[Building] = []


## A number for a new unit, building, animal or thing. Everything on the map has another one,
## and in every game with the same start the same.
func new_uid() -> int:
	_last_uid += 1
	return _last_uid


## A mission: one village against the bandits.
func load_map(path: String, seed_value: int = 698) -> void:
	start(MatchSetup.mission(path, seed_value))


## `roads` is only for a saved game: the roads as they were, and nothing on them yet; see Snapshot.
func start(match_setup: MatchSetup, roads := PackedByteArray()) -> void:
	setup = match_setup
	rng.seed = setup.seed_value
	for seat in setup.seats:
		var village := add_village(seat["side"])
		village.name = seat["name"]
		teams[village.side] = seat["team"]
		if seat["level"] != MatchSetup.PERSON:
			village.mind = VillageMind.new(self, village, seat["level"])
	if not Browser.here:  # a page has no second thread: there every animal is unpacked when it first comes
		AnimalLibrary.prepare(AnimalLibrary.skins())
	economy = Library.economy()
	if villages.is_empty():
		add_village(PLAYER)  # only the land is wanted, see scripts/debug/map_pictures.gd
	map = MapData.load_file(setup.map_path)
	for e in map.errors:
		push_error(e)
	if setup.is_campaign():
		quest = Quest.create(self, setup.chapter)
		quest.change(map)
	if not roads.is_empty():
		map.roads = roads
	pathfinder.setup(map.width, map.height)
	pathfinder.teams = teams
	pathfinder.set_best_pace(maxf(1.0, economy.road_speed))
	grass.setup(map.width, map.height)
	for y in map.height:
		for x in map.width:
			var c := Vector2i(x, y)
			pathfinder.set_blocked(c, map.is_blocked(c))
			pathfinder.set_pace(c, speed_factor(c, true))
			_reset_grass(c, rng.randf_range(0.75, 1.0))
			if map.is_flower_meadow(c):
				flower_meadow.append(c)
	terrain = LandView.new()
	terrain.name = "Terrain"
	add_child(terrain)
	terrain.build(self)
	shades = Shades.new()
	shades.name = "Shades"
	add_child(shades)
	burns = Node2D.new()
	burns.name = "Burns"
	add_child(burns)
	entities = Node2D.new()
	entities.name = "Entities"
	entities.y_sort_enabled = true
	entities.modulate = Color(terrain.look["light"])  # dusk falls on people too
	add_child(entities)
	effects = Node2D.new()
	effects.name = "Effects"
	add_child(effects)
	woods = Woods.new()
	woods.name = "Woods"
	add_child(woods)
	woods.plant(self)
	start_camera = Iso.grid_to_world(map.start_camera)
	enemy_ai.setup(self, map.raids)
	if quest != null:
		quest.show_places()
	if not roads.is_empty():
		return
	_place_entities()
	if setup.is_skirmish():
		for seat in setup.seats:
			_settle(village(seat["side"]), map.starts[seat["start"]])
		start_camera = Iso.grid_to_world(mine().start)
	if quest != null:
		quest.begin()
	terrain.catch_up()


# --- villages ------------------------------------------------------------------------

func add_village(side: int) -> Village:
	var village := Village.new(side, Library.economy().start_resources)
	villages[side] = village
	return village


## The village of a side, or null for bandits and wild animals.
func village(side: int) -> Village:
	return villages.get(side)


## The village of the person at this computer.
func mine() -> Village:
	return villages[me]


static func is_village(side: int) -> bool:
	return side == PLAYER or side >= FIRST_RIVAL


func allied(a: int, b: int) -> bool:
	return a == b or (teams.has(a) and teams.has(b) and teams[a] == teams[b])


## The colour of a side: gold, blue, green and violet for the villages, red for bandits, pale for
## the wild.
static func colour_of(side: int) -> Color:
	return SIDE_COLOURS.get(side, Color(0.9, 0.92, 0.86))


## Tells the people of one village something. Others do not see it.
func say(side: int, text: String) -> void:
	if side == me:
		message.emit(text)


func _reset_grass(c: Vector2i, fraction: float) -> void:
	if not map.has_grass(c):
		grass.clear_cell(c)
		return
	var regrow := economy.flowers_regrow if map.is_flower_meadow(c) else economy.meadow_regrow
	grass.set_cell(c, economy.grass_max, regrow, fraction)


func _place_entities() -> void:
	var present := map.entities
	if setup.is_skirmish():  # the land and what is wild; the villages come later, see _settle()
		present = present.filter(func(e):
			var owner := int(e.get("owner", WILD if e.get("type", "") in ["item", "decor"] else PLAYER))
			return owner == WILD or (owner == ENEMY and setup.bandits))
	for e in present:
		var c := Vector2i(e["cell"][0], e["cell"][1])
		var owner := int(e.get("owner", PLAYER))
		match e.get("type", ""):
			"building":
				var def := Library.building(StringName(e["id"]))
				var front: BuildingDef.Front = BuildingDef.Front[e["front"]] if e.has("front") else def.front
				spawn_building(def.id, c, front, owner)
			"decor":
				if Library.building(StringName(e["visual"])) != null:  # a well, which can be moved
					spawn_building(StringName(e["visual"]), c, BuildingDef.Front.RIGHT, PLAYER)
				else:
					_place_landmark(e, c)
	for e in present:  # nobody else may take the face of somebody whom the map names
		if e.has("look"):
			meet(e["look"])
	for e in present:
		if e.get("type", "") == "unit":
			var c := Vector2i(e["cell"][0], e["cell"][1])
			var owner := int(e.get("owner", PLAYER))
			var def := Library.unit(StringName(e["id"]))
			var home := _first_building(def.building, owner) if is_village(owner) else null
			var u := spawn_unit(def.id, Iso.cell_center(c), owner, home, e.get("look", ""), e.get("name", ""))
			u.ai_mode = e.get("ai", "")
			u.in_story = e.get("in_story", false)
			if e.has("tower"):  # stands guard up there from the beginning
				enter_tower(u, buildings.filter(func(b): return b is Tower and b.cell == Vector2i(e["tower"][0], e["tower"][1]))[0])
		elif e.get("type", "") == "item":
			spawn_item(StringName(e["id"]), Iso.cell_center(Vector2i(e["cell"][0], e["cell"][1])))
		elif e.get("type", "") == "companion":
			spawn_companion(StringName(e["id"]), Iso.cell_center(Vector2i(e["cell"][0], e["cell"][1])), int(e.get("owner", WILD)))


## A new village: a barn with three cows, a forest hut by a road, two woodcutters and an archer.
## The same for everybody.
func _settle(home: Village, place: Vector2) -> void:
	var side := home.side
	var barn := _build_near(&"barn", place, side)
	var hut := _build_near(&"woodcutters_hut", barn.center_grid(), side)
	home.start = _middle_of(barn, hut)
	for i in 3:
		spawn_unit(&"cow", free_ground(barn.door_point() + Vector2(1.5 * i - 1.5, 2.0)), side, barn)
	for id: StringName in [&"woodcutter", &"woodcutter", &"archer"]:
		var u := spawn_unit(id, hut.door_point(), side, hut if id == &"woodcutter" else null)
		u.grid_pos = free_spot(hut.door_point(), u)
		u.stand_at(Iso.grid_to_world(u.grid_pos))


## The middle of a new village. When it falls into a gap that the houses and a well close off,
## the nearest place from which people can walk to the hut.
func _middle_of(barn: Building, hut: Building) -> Vector2:
	var middle := (barn.center_grid() + hut.center_grid()) * 0.5
	if pathfinder.connected(pathfinder.nearest_walkable(Iso.cell_of(middle)), hut.door_cell(), hut.owner_id):
		return middle
	for c: Vector2i in plots_around(Iso.cell_of(middle), 8):
		if pathfinder.connected(c, hut.door_cell(), hut.owner_id):
			return Iso.cell_center(c)
	return middle


## Puts a finished house on the nearest free plot. A hut without a road gets a piece of one.
func _build_near(id: StringName, place: Vector2, side: int) -> Building:
	var def := Library.building(id)
	for with_road: bool in [true, false]:
		for spot: Vector2i in plots_around(Iso.cell_of(place), 14):
			for front in def.sides():
				var why := can_place(def, spot, front, null, side)
				if not def.front_cells(spot, front).all(pathfinder.is_walkable):
					continue  # a door has to open
				if why == "" or (why == "ERR_NEEDS_ROAD" and not with_road):
					if why != "":
						for c in def.front_cells(spot, front):
							lay_road(c)
					return spawn_building(id, spot, front, side)
	push_error("No place for %s near %s" % [id, place])
	return spawn_building(id, Iso.cell_of(place), def.front, side)


## Cells around a point, the nearest first.
static func plots_around(middle: Vector2i, radius: int) -> Array:
	var out := []
	for y in range(-radius, radius + 1):
		for x in range(-radius, radius + 1):
			out.append(Vector2i(x, y))
	out.sort_custom(func(a, b): return a.length_squared() < b.length_squared() or (a.length_squared() == b.length_squared() and (a.y < b.y or (a.y == b.y and a.x < b.x))))
	return out.map(func(c): return c + middle)


## A place near a point where nobody else stands.
func free_spot(point: Vector2, who: Unit) -> Vector2:
	for c in pathfinder.spread_cells(Iso.cell_of(point), 60, who.owner_id):
		if is_free(Iso.cell_center(c), who):
			return Iso.cell_center(c)
	return point


## An old oak, a ruin or somebody's cottage: part of the land. "size" is its plot in cells.
func _place_landmark(e: Dictionary, c: Vector2i) -> void:
	var size := Vector2i(e["size"][0], e["size"][1]) if e.has("size") else Vector2i.ONE
	var node := Node2D.new()
	node.position = Iso.grid_to_world(Vector2(c + size))
	var sprite := Library.make_sprite(e["visual"])
	sprite.material = terrain.grass_look()
	node.add_child(sprite)
	entities.add_child(node)
	shades.add_child(HouseShade.of(sprite, node.position))
	if e.get("blocks", false):
		for y in size.y:
			for x in size.x:
				pathfinder.set_blocked(c + Vector2i(x, y), true)
				grass.clear_cell(c + Vector2i(x, y))


func _first_building(id: StringName, owner: int) -> Building:
	for b in buildings:
		if b.def.id == id and b.owner_id == owner and not b.dead:
			return b
	return null


func spawn_building(id: StringName, c: Vector2i, front: BuildingDef.Front, owner: int, finished_now := true) -> Building:
	var def := Library.building(id)
	assert(def != null, "Unknown building %s" % id)
	var b := _new_building(def)
	b.setup(self, def, c, front, owner, finished_now)
	_take_plot(b)
	buildings.append(b)
	entities.add_child(b)
	if def.wall:
		_redraw_walls(b)
		if finished_now:
			close_wall(b)
	return b


## The ground under a building: nobody walks there and nothing grows there. Ruins go away, and
## whatever lay or waited there finds a place beside it.
func _take_plot(b: Building) -> void:
	for c in b.footprint_cells():
		if b is Wall:
			walls[c] = b
		else:
			pathfinder.set_blocked(c, true)
		grass.clear_cell(c)
		terrain_changed(c)
	for old in entities.get_children():
		if old is Building and old.dead and old.rect_grid().intersects(b.rect_grid()):
			buildings.erase(old)  # it may have fallen in this very step, before _flush()
			_dead_buildings.erase(old)
			old.queue_free()
	for thing in items:
		if thing.is_lying() and b.occupies(Iso.cell_of(thing.grid_pos)):
			thing.lie_at(free_ground(thing.grid_pos))
	for animal in companions:
		if animal.is_waiting() and b.occupies(Iso.cell_of(animal.grid_pos)):
			animal.make_room(free_ground(animal.grid_pos))
	_refresh_roads(b.front_cells())
	_tread(b, true)


func _free_plot(b: Building) -> void:
	for c in b.footprint_cells():
		if b is Wall:
			walls.erase(c)
			if not map.is_blocked(c):
				pathfinder.set_wall(c, GridPathfinder.Barrier.NONE)
		else:
			pathfinder.set_blocked(c, map.is_blocked(c))
		_reset_grass(c, 0.05)
		terrain_changed(c)
	_tread(b, false)


func _tread(b: Building, on: bool) -> void:
	if not b.def.wall and not b.def.decor:
		terrain.tread(b, on)


func _new_building(def: BuildingDef) -> Building:
	if def.makes_honey:
		return Apiary.new()
	if def.wall:
		return Wall.new()
	return Tower.new() if def.garrison > 0 else Building.new()


func _new_unit(def: UnitDef) -> Unit:
	if def.id == &"cow":
		return Cow.new()
	if def.tames:
		return Shepherd.new()
	if def.heal > 0:
		return Herbalist.new()
	return Minstrel.new() if def.song_radius > 0.0 else Unit.new()


func spawn_unit(id: StringName, at: Vector2, owner: int, home: Building = null, look := "", given_name := "") -> Unit:
	var def := Library.unit(id)
	assert(def != null, "Unknown unit %s" % id)
	var unit := _new_unit(def)
	unit.setup(self, def, at, owner, rng, look, given_name)
	unit.home = home
	if home != null:
		home.slots.occupy(unit.uid)
	units.append(unit)
	entities.add_child(unit)
	unit_spawned.emit(unit)
	return unit


## Somebody comes over to a side of their own will, with their name and face.
func join(u: Unit, side: int) -> void:
	u.owner_id = side
	u.ai_mode = ""
	u.guard_post = u.grid_pos
	u.view.change_side()
	u.queue_redraw()


## Somebody of the story is hurt and goes away, to be there again in the next chapter.
func send_home(u: Unit) -> void:
	_lose(u)
	u.leave_for_good()
	_dead_units.append(u)
	say(u.owner_id, tr("MSG_WOUNDED") % u.display_name)


func add_cart(cart: Cart) -> void:
	carts.append(cart)
	entities.add_child(cart)


## A cart and its guards leave the map.
func leave_with(cart: Cart) -> void:
	carts.erase(cart)
	cart.queue_free()
	for u in units.duplicate():
		if u.uid in cart.guards and not u.dead:
			_lose(u)
			u.leave_for_good()
			_dead_units.append(u)


func spawn_companion(id: StringName, at: Vector2, owner: int, home: Building = null) -> Companion:
	var animal := Companion.create(Library.companion(id))
	animal.setup(self, Library.companion(id), at, owner, home)
	companions.append(animal)
	entities.add_child(animal)
	return animal


func spawn_item(id: StringName, at: Vector2) -> Item:
	var item := Item.new()
	item.setup(self, Library.item(id), at)
	items.append(item)
	entities.add_child(item)
	return item


## A free spot beside the door for an animal that waits to be picked up.
func waiting_place(b: Building) -> Vector2:
	var door := Iso.cell_of(b.door_point())
	for c in pathfinder.spread_cells(door, 12):
		var spot := Iso.cell_center(c)
		if c != door and not companions.any(func(a): return a.is_waiting() and a.grid_pos.distance_to(spot) < 0.6):
			return spot
	return b.door_point()


## A face for a new person. The village of a player gets the ready-made characters of the trade
## first, men and women by turns of chance; each of them comes only once. When all have come, and
## for everybody else, it is a face that nobody on the map has, while any is left.
func pick_face(def: UnitDef, owner: int) -> String:
	if is_village(owner) and not village(owner).is_computer():
		var fresh := Library.characters(Library.trade(def)).filter(func(c: Dictionary) -> bool: return not _met.has(c["id"]))
		if not fresh.is_empty():
			return fresh[rng.randi_range(0, fresh.size() - 1)]["id"]
	var gender := def.visual_genders[rng.randi_range(0, def.visual_genders.size() - 1)]
	var faces := Library.faces(def.face_pool, gender)
	var taken := {}
	for u in units:
		taken[u.face_id] = true
	var free := faces.filter(func(f: String) -> bool: return not taken.has(f))
	var pool: Array = free if not free.is_empty() else faces
	return pool[rng.randi_range(0, pool.size() - 1)]


## Remembers that a character has come to the village.
func meet(face: String) -> void:
	_met[face] = true


## A name that nobody in the village has, while the list has any.
func pick_name(gender: String) -> String:
	var taken := {}
	for u in units:
		taken[u.display_name] = true
	for trade in [&"woodcutter", &"archer", &"warrior", &"spearman", &"shepherd"]:
		for person: Dictionary in Library.characters(trade):
			taken[person["name"]] = true  # these belong to the characters
	return Library.random_name(gender, rng, "", taken)


## A coat for a new animal: one that is the rarest in the herds now.
func pick_coat(def: UnitDef) -> String:
	var worn := {}
	for u in units:
		worn[u.visual_id] = int(worn.get(u.visual_id, 0)) + 1
	var least: int = Array(def.visual_ids).map(func(id): return int(worn.get(id, 0))).min()
	var pool := Array(def.visual_ids).filter(func(id): return int(worn.get(id, 0)) == least)
	return pool[rng.randi_range(0, pool.size() - 1)]


# --- economy -------------------------------------------------------------------------

## Pays for a recruit or an animal companion and queues it. Returns "" or an error key.
func recruit(building: Building, unit_id: StringName) -> String:
	var err := building.can_recruit(unit_id)
	if err != "":
		return err
	if not village(building.owner_id).bank.spend(Library.trainee(unit_id).cost):
		return "ERR_NO_MILK"
	if not unit_id in building.def.companions:
		building.slots.reserve()
	building.queue.append(unit_id)
	return ""


func deliver_milk(cow: Cow, amount: int) -> void:
	var home := village(cow.owner_id)
	if home == null:
		return
	home.bank.add(&"milk", amount)
	home.milk_total += amount
	if cow.owner_id != me:
		return
	milk_delivered.emit(Iso.grid_to_world(cow.grid_pos), amount)
	FloatingText.spawn(effects, Iso.grid_to_world(cow.grid_pos) + Vector2(0, -90), "+%d" % amount, Color(0.98, 0.95, 0.86))


func collect_honey(apiary: Apiary, amount: int) -> void:
	var home := village(apiary.owner_id)
	if home == null:
		return
	home.bank.add(&"honey", amount)
	home.honey_total += amount
	if apiary.owner_id == me:
		FloatingText.spawn(effects, apiary.position + Vector2(0, -150), "+%d" % amount, Color(1.0, 0.8, 0.32))


## Cells in bloom that would feed an apiary standing with its middle at `centre`. A cell
## feeds only the nearest one, so a second apiary on the same meadow shares the flowers.
func flowers_near(centre: Vector2, asking: Apiary = null) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var others := buildings.filter(func(b): return b is Apiary and b != asking and not b.dead)
	for c in flower_meadow:
		var middle := Iso.cell_center(c)
		var d := centre.distance_to(middle)
		if d > economy.honey_radius or not grass.in_bloom(c):
			continue
		var taken := others.any(func(b):
			var theirs: float = b.center_grid().distance_to(middle)
			return theirs < d or (theirs == d and (asking == null or b.uid < asking.uid)))
		if not taken:
			out.append(c)
	return out


## Turns a level 1 person into one of their two specialists for honey. The person keeps
## the name, the face, the place in the building and the kills. Returns "" or an error key.
func promote(unit: Unit, into: StringName) -> String:
	if unit.dead or not into in unit.def.specializations:
		return "ERR_CANNOT_PROMOTE"
	var def := Library.unit(into)
	if not is_village(unit.owner_id) or not village(unit.owner_id).bank.spend(def.upgrade_cost):
		return "ERR_NO_HONEY"
	unit.promote(def)
	say(unit.owner_id, tr("MSG_PROMOTED") % [unit.display_name, tr(def.name_key)])
	unit_promoted.emit(unit)
	return ""


## Promotes as many people of a group as the honey is enough for, those with the most kills
## first. Returns how many.
func promote_group(group: Array, into: StringName) -> int:
	var people := can_become(group, into)
	people.sort_custom(func(a, b): return a.kills > b.kills)
	var done := 0
	for u in people:
		if promote(u, into) != "":
			break
		done += 1
	if done > 1:
		say(people[0].owner_id, tr("MSG_PROMOTED_MANY") % [done, people.size(), tr(Library.unit(into).name_key)])
	return done


## People of a group who can take this promotion, whatever it costs.
func can_become(group: Array, into: StringName) -> Array:
	return group.filter(func(u): return alive(u) and u is Unit and is_village(u.owner_id) and into in u.def.specializations)


## A person climbs a watchtower and stays there until they get another order.
func enter_tower(person: Unit, tower: Tower) -> void:
	tower.take_in(person)
	garrison_changed.emit(tower)


func leave_tower(tower: Tower) -> void:
	if tower.guest != null:
		tower.let_out()
		garrison_changed.emit(tower)


## A person takes an animal that waits; one they already had stays behind.
func pick_up(person: Unit, animal: Companion) -> void:
	put_down(person)
	person.refused.erase(animal)
	person.companion = animal
	animal.join(person)
	belongings_changed.emit(person)


## The person's companion sits down here and waits for somebody else.
func put_down(person: Unit) -> void:
	if person.companion == null:
		return
	var animal := person.companion
	person.companion = null
	animal.leave(person.grid_pos)
	belongings_changed.emit(person)


# --- shepherds -------------------------------------------------------------------------

## A shepherd of the same side near a cow makes it graze faster, and a sheepdog also walk
## faster. Several shepherds do not add up. Called by cows from time to time.
func care_for(cow: Cow) -> void:
	cow.brain.appetite = 1.0
	cow.brain.richness = 1.0
	cow.stride = 1.0
	for u in units:
		if not u is Shepherd or u.dead or u.owner_id != cow.owner_id or u.grid_pos.distance_to(cow.grid_pos) > u.care_radius():
			continue
		cow.brain.appetite = maxf(cow.brain.appetite, u.def.aura_appetite)
		cow.brain.richness = maxf(cow.brain.richness, u.def.aura_milk)
		if u.companion != null:
			cow.stride = maxf(cow.stride, u.companion.def.herd_speed)


## How many times more honey an apiary makes: a beekeeper has it in the circle.
func honey_care(apiary: Apiary) -> float:
	var best := 1.0
	for u in units:
		if u is Shepherd and not u.dead and u.owner_id == apiary.owner_id and u.def.aura_honey > best and u.cares_for(apiary):
			best = u.def.aura_honey
	return best


## The nearest apiary of a side within `radius` cells of a point, or null.
func apiary_near(point: Vector2, radius: float, side := PLAYER) -> Apiary:
	var best: Apiary = null
	for b in buildings:
		if b is Apiary and not b.dead and b.owner_id == side and point.distance_to(b.center_grid()) <= radius:
			best = b
			radius = point.distance_to(b.center_grid())
	return best


## Cows of a side whose pasture is within `radius` cells of a point; with `now`, those who are
## there at the moment.
func herd_of(point: Vector2, radius: float, now := false, side := PLAYER) -> Array:
	return units.filter(func(u): return u is Cow and not u.dead and u.owner_id == side and point.distance_to(u.grid_pos if now else u.pasture_point) <= radius)


## True for a living animal that a shepherd of a side can call: a wild one or a cow of bandits or
## of another village.
func can_be_tamed(animal, side := PLAYER) -> bool:
	return alive(animal) and (animal is Cow or (animal is Companion and animal.is_waiting())) and not allied(animal.owner_id, side)


## The animal comes over to our side. A cow needs a free place in a barn; it gets a name and
## goes there. A wolf stays with the shepherd, or waits there when they already have an animal.
## Returns "" or an error key.
func tame(shepherd: Unit, animal: Node2D) -> String:
	if animal is Cow:
		var barn := barn_with_place(shepherd)
		if barn == null:
			return "ERR_NO_BARN_PLACE"
		(animal as Cow).join_herd(shepherd.owner_id, barn)
		say(shepherd.owner_id, tr("MSG_COW_TAMED") % [animal.display_name, shepherd.display_name])
	else:
		animal.owner_id = shepherd.owner_id
		if shepherd.companion == null:
			pick_up(shepherd, animal)
		say(shepherd.owner_id, tr("MSG_TAMED") % [shepherd.display_name, animal.display_name])
	animal_tamed.emit(animal)
	return ""


## The barn for a cow that a shepherd brings: the nearest with a free place.
func barn_with_place(shepherd: Unit) -> Building:
	var best: Building = null
	var best_d := INF
	for b in buildings:
		if b.dead or not b.constructed or b.owner_id != shepherd.owner_id or not &"cow" in b.def.recruits or not b.slots.has_free():
			continue
		var d := shepherd.grid_pos.distance_to(b.center_grid())
		if d < best_d:
			best_d = d
			best = b
	return best


# --- things on the ground ---------------------------------------------------------------

## True for an artefact on the ground and for a tame animal of this side that waits for somebody.
static func can_be_taken(thing, side := PLAYER) -> bool:
	return is_instance_valid(thing) and ((thing is Item and thing.is_lying()) or (thing is Companion and thing.is_waiting() and thing.owner_id == side))


## Would this person take the thing without being told? An artefact has to suit their trade
## and be stronger than the one they carry, if any; an animal goes to an archer who has none.
func wants(person: Unit, thing: Node2D) -> bool:
	if thing in person.refused:
		return false
	if thing is Item:
		return thing.def.fits(person.def) and (person.item == null or thing.def.power > person.item.def.power)
	return person.companion == null and thing.def.suits(person.def)


## The most useful thing that lies near `from` for this person, or null. When several people
## stand around, only the one it suits best goes.
func thing_for(person: Unit, from: Vector2) -> Node2D:
	var best: Node2D = null
	var best_score := INF
	for thing: Node2D in items + companions:
		if not can_be_taken(thing, person.owner_id) or from.distance_to(thing.grid_pos) > economy.notice_things or not wants(person, thing):
			continue
		var score := _bid(person, thing)
		if score < best_score and _is_quiet(thing.grid_pos, person.owner_id) and not _is_for_another(person, thing) and _can_reach(person, thing):
			best_score = score
			best = thing
	return best


## Lower is better: the distance, but strength comes first, and so does a hunter for an animal.
func _bid(person: Unit, thing: Node2D) -> float:
	var gain: float = thing.def.power if thing is Item else person.def.companion_bonus
	return person.grid_pos.distance_to(thing.grid_pos) - 100.0 * gain


func _is_for_another(person: Unit, thing: Node2D) -> bool:
	for u in units:
		if u == person or u.dead or u.owner_id != person.owner_id or u.def.is_animal:
			continue
		if u.order == Unit.Order.FETCH and u.target == thing:
			return true
		if (u.order == Unit.Order.NONE and u.post == null and u.grid_pos.distance_to(thing.grid_pos) <= economy.notice_things
				and wants(u, thing) and _bid(u, thing) < _bid(person, thing) and _can_reach(u, thing)):
			return true
	return false


## True when the player sent somebody else of the same village for it.
func _is_promised(person: Unit, thing: Node2D) -> bool:
	return units.any(func(u): return u != person and not u.dead and u.owner_id == person.owner_id and u.order == Unit.Order.FETCH and u.target == thing and not u.is_on_errand())


func _can_reach(person: Unit, thing: Node2D) -> bool:
	return pathfinder.connected(person.grid_cell(), Iso.cell_of(thing.grid_pos), person.owner_id)


## No enemy of a side near a point.
func _is_quiet(point: Vector2, side := PLAYER) -> bool:
	return not units.any(func(u): return is_foe(side, u) and u.grid_pos.distance_to(point) < SAFE)


## Somebody alive whom people of `side` fight without being told. Nobody fights wild animals,
## and villagers leave the cows of others alone: a shepherd may take them over. Bandits do go
## for cows.
func is_foe(side: int, u: Unit) -> bool:
	return not u.dead and u.owner_id != side and u.owner_id != WILD and side != WILD and not (side != ENEMY and u.def.is_animal) and not allied(side, u.owner_id)


## Somebody walks over an artefact that they would like to have: takes it without stopping.
func take_in_passing(person: Unit) -> void:
	for thing in items:
		if (thing.is_lying() and person.grid_pos.distance_to(thing.grid_pos) <= PASSING and is_village(person.owner_id)
				and wants(person, thing) and not _is_promised(person, thing)):
			take_item(person, thing)
			return


## A person takes an artefact from the ground; the one they had stays there instead.
func take_item(person: Unit, item: Item) -> void:
	var place := item.grid_pos
	var old := person.item
	item.go_with(person)
	person.item = item
	person.refused.erase(item)
	if old != null:
		old.lie_at(free_ground(place))
		if not person.is_on_errand() and old.def.power > item.def.power:
			person.refused.append(old)  # the player wanted it so
	say(person.owner_id, tr("MSG_ITEM_TAKEN") % [person.display_name, item.display_name])
	belongings_changed.emit(person)


## The person's artefact lies on the ground again.
func lay_item(person: Unit) -> void:
	if person.item == null:
		return
	var item := person.item
	person.item = null
	item.lie_at(free_ground(person.grid_pos))
	belongings_changed.emit(person)


## The player takes something from a person, who will not pick it up again without an order.
func take_away(person: Unit, thing: Node2D) -> void:
	person.refused.append(thing)
	if thing is Item:
		lay_item(person)
	else:
		put_down(person)


## A place near a point where a thing can lie: people can walk there and nothing lies there.
func free_ground(point: Vector2) -> Vector2:
	var here := Iso.cell_of(point)
	for c in pathfinder.spread_cells(here, 40):
		var spot := point if c == here else Iso.cell_center(c)
		if not walls.has(c) and not items.any(func(i): return i.is_lying() and i.grid_pos.distance_to(spot) < 0.7):
			return spot
	return point


## Up to `count` enemies of a person within `radius`, the nearest first.
func enemies_around(person: Unit, radius: float, count: int, except: Node2D = null) -> Array:
	var near := units.filter(func(u): return u != except and is_foe(person.owner_id, u) and u.post == null and gap(person, u) <= radius)
	near.sort_custom(func(a, b): return gap(person, a) < gap(person, b))
	return near.slice(0, count)


## A building of ours is under attack: somebody near may carry an artefact that protects it.
func ask_for_ward(b: Building) -> void:
	for item in items:
		if item.holder != null and item.holder.owner_id == b.owner_id and item.ward(b):
			say(b.owner_id, tr("MSG_WARD") % [item.display_name, b.display_name])
			return


## Wounded enough for a herbalist; a scratch heals on its own.
func needs_healing(u: Unit) -> bool:
	return not u.dead and u.post == null and u.def.max_hp - u.hp >= WORTH_HEALING


## The one of the healer's side who needs help most, within `radius` cells of a point: who has
## the smallest part of their health left. Somebody whom another healer treats comes later, and
## so does the healer herself.
func patient_for(healer: Unit, from: Vector2, radius: float) -> Unit:
	var best: Unit = null
	var best_score := INF
	for u in units:
		if u.owner_id != healer.owner_id or not needs_healing(u) or from.distance_to(u.grid_pos) > radius:
			continue
		var score := float(u.hp) / u.def.max_hp + (0.25 if u == healer else 0.0)
		if units.any(func(o): return o is Herbalist and o != healer and not o.dead and o.patient == u and (o.craft == Herbalist.Craft.HEAL or o.order == Unit.Order.HEAL)):
			score += 0.5
		if score < best_score:
			best_score = score
			best = u
	return best


## One touch of a treatment: the patient first, then others in reach as long as she has hands.
func treat(healer: Unit, patient: Unit) -> void:
	var def := healer.def
	var treated: Array = []
	if alive(patient) and needs_healing(patient) and healer.grid_pos.distance_to(patient.grid_pos) <= def.heal_reach + Herbalist.STILL_IN:
		treated.append(patient)
	var others := units.filter(func(u): return u.owner_id == healer.owner_id and needs_healing(u) and not u in treated and healer.grid_pos.distance_to(u.grid_pos) <= def.heal_reach)
	others.sort_custom(func(a, b): return float(a.hp) / a.def.max_hp < float(b.hp) / b.def.max_hp)
	treated.append_array(others.slice(0, def.heal_targets - treated.size()))
	for u: Unit in treated:
		if is_village(healer.owner_id):
			village(healer.owner_id).healed_total += mini(def.heal, u.def.max_hp - u.hp)
		u.mend(def.heal)
		Sparks.spawn(effects, u.position, Sparks.Kind.HEAL)


func _can_be_cursed(witch: Unit, u: Unit) -> bool:
	return is_foe(witch.owner_id, u) and u.post == null and u.def.damage > 0


## The enemy in reach of a curse who stands with most others not cursed yet, or null.
func curse_victim(witch: Unit) -> Unit:
	var near := witch.def.curse_reach + witch.def.curse_radius
	var free := units.filter(func(u): return _can_be_cursed(witch, u) and u.cursed <= CURSE_ENDS and witch.grid_pos.distance_to(u.grid_pos) <= near)
	var best: Unit = null
	var best_score := -INF
	for u: Unit in free:
		var far := witch.grid_pos.distance_to(u.grid_pos)
		if far > witch.def.curse_reach:
			continue
		var score := free.filter(func(o): return o.grid_pos.distance_to(u.grid_pos) <= witch.def.curse_radius).size() - far * 0.01
		if score > best_score:
			best_score = score
			best = u
	return best


func curse(witch: Unit, victim: Unit) -> void:
	if not alive(victim):
		return
	for u in units:
		if _can_be_cursed(witch, u) and u.grid_pos.distance_to(victim.grid_pos) <= witch.def.curse_radius:
			u.curse(witch.def.curse_weaken, witch.def.curse_slow, witch.def.curse_time)
			Sparks.spawn(effects, u.position, Sparks.Kind.CURSE)


## Whom helpers follow: the nearest of ours who attacks somebody now.
func fighter_near(u: Unit, radius: float) -> Unit:
	return nearest_leader(u, units.filter(func(o): return _leads(u, o) and u.grid_pos.distance_to(o.grid_pos) <= radius))


func _leads(u: Unit, o: Unit) -> bool:
	return o != u and not o.dead and o.owner_id == u.owner_id and o.order == Unit.Order.ATTACK and not o is Helper and o.post == null


## The nearest of some fighters. Those who fight hand to hand come before those who shoot from
## behind: that is where help is needed.
func nearest_leader(u: Unit, fighters: Array) -> Unit:
	var best: Unit = null
	var best_d := INF
	for f: Unit in fighters:
		var d := u.grid_pos.distance_to(f.grid_pos) + (100.0 if f.def.ranged else 0.0)
		if d < best_d:
			best_d = d
			best = f
	return best


func hears(u: Unit, musician: Unit) -> bool:
	return not u.dead and not u.def.is_animal and u.owner_id == musician.owner_id and u.grid_pos.distance_to(musician.grid_pos) <= musician.def.song_radius


## Everybody hears the best of the music around: songs do not add up.
func _sing() -> void:
	var musicians := units.filter(func(u): return u is Minstrel and not u.dead)
	if musicians.is_empty() and not _music:
		return
	_music = not musicians.is_empty()
	for u in units:
		var rate := 1.0
		var pace := 1.0
		var guard := 0.0
		for m: Unit in musicians:
			if hears(u, m):
				rate = maxf(rate, m.def.song_rate)
				pace = maxf(pace, m.def.song_pace)
				guard = maxf(guard, m.def.song_guard)
		u.hear(rate, pace, guard)


## True when a trap can lie at a grid point.
func can_trap(point: Vector2) -> bool:
	var c := Iso.cell_of(point)
	return map.in_bounds(c) and pathfinder.is_walkable(c) and not is_bridge(c) and not walls.has(c)


## Traps of one hunter that still lie open.
func traps_of(hunter: Unit) -> Array[Trap]:
	return traps.filter(func(t): return t.setter == hunter and not t.sprung)


## Lays a trap. A hunter who already has all of theirs on the ground takes the oldest one up.
func add_trap(hunter: Unit, at: Vector2) -> Trap:
	var mine := traps_of(hunter)
	if mine.size() >= hunter.def.trap_limit:
		mine[0].done = true
	var trap := Trap.new()
	trap.setup(self, hunter, at)
	put_trap(trap)
	sounded.emit(&"trap", trap.position)
	return trap


func put_trap(trap: Trap) -> void:
	traps.append(trap)
	entities.add_child(trap)


func terrain_changed(c: Vector2i) -> void:
	if terrain != null:
		terrain.update_cell(c)


## Movement speed multiplier on a cell: roads and bridges help people.
func speed_factor(c: Vector2i, person: bool) -> float:
	return economy.road_speed if person and (map.is_road(c) or is_bridge(c)) else 1.0


# --- building --------------------------------------------------------------------

## "" when a building fits with its top corner cell at `origin` and its front on the given
## side, else an error key. A hut must touch a road that is already there with its front.
## `moving` is the building that is to be moved there: its own plot is not in its way.
func can_place(def: BuildingDef, origin: Vector2i, front: BuildingDef.Front, moving: Building = null, side := me) -> String:
	var plot := def.plot(front)
	if def.wall:
		for y in plot.y:
			for x in plot.x:
				var c := origin + Vector2i(x, y)
				var end_post := plot != Vector2i.ONE and c != origin + plot / 2
				if not _wall_fits(c, plot != Vector2i.ONE, side) and not (end_post and _is_wayside(c)):
					return "ERR_CANNOT_PLACE"
		return ""
	for y in plot.y:
		for x in plot.x:
			var c := origin + Vector2i(x, y)
			if def.makes_honey and not map.is_flower_meadow(c):
				return "ERR_NEEDS_FLOWERS"
			var free := map.in_bounds(c) and (pathfinder.is_walkable(c) or (moving != null and moving.occupies(c)))
			if not free or is_bridge(c) or walls.has(c):
				return "ERR_CANNOT_PLACE"
			if map.is_road(c):
				return "ERR_ON_ROAD"
	if not _front_fits(def, origin, front):
		return "ERR_NEEDS_ROAD"
	for u in units:
		if not u.dead and Rect2(Vector2(origin), Vector2(plot)).grow(0.2).has_point(u.grid_pos):
			return "ERR_SOMEBODY_THERE"
	return ""


## Pays for and lays out a construction site. Returns the site or null (and a message).
func place_building(id: StringName, origin: Vector2i, front: BuildingDef.Front, owner := me) -> Building:
	var def := Library.building(id)
	var bank_of := village(owner).bank
	var err := can_place(def, origin, front, null, owner)
	if err == "" and not bank_of.can_afford(def.cost):
		err = "ERR_NO_MILK"
	if err != "":
		say(owner, tr(err))
		return null
	bank_of.spend(def.cost)
	if def.wall:
		return _lay_wall(def, origin, front, owner)
	var b := spawn_building(id, origin, front, owner, false)
	_clear_plans(b)
	_go_round(b)
	building_placed.emit(b)
	return b


## No road will run through the building, and a trap under it is gone.
func _clear_plans(b: Building) -> void:
	for c in b.footprint_cells():
		cancel_road(c)
	for t in traps:
		if b.occupies(Iso.cell_of(t.grid_pos)):
			t.done = true


## Moves a building of a village. It costs no milk, but builders have to put it up again, and
## until then it does not work. People and animals who live there stay its own, also those in
## training. A well needs no builders. Returns "" or an error key.
func move_building(b: Building, origin: Vector2i, front: BuildingDef.Front) -> String:
	if not can_move(b):
		return "ERR_CANNOT_MOVE"
	var err := can_place(b.def, origin, front, b, b.owner_id)
	if err != "":
		return err
	if origin == b.cell and b.def.plot(front) == b.plot:
		if front != b.front:
			_turn_to(b, front)
		return ""
	if b is Tower:
		leave_tower(b)
	var old_front := b.front_cells()
	_free_plot(b)
	b.settle(origin, front)
	_take_plot(b)
	_refresh_roads(old_front)
	_clear_plans(b)
	_go_round(b)
	if b.rally != Building.NOWHERE:
		set_rally(b, b.rally)
	if b.needs_work():
		var free := units.filter(func(u): return not u.dead and u.owner_id == b.owner_id and u.def.build_rate > 0.0 and u.order == Unit.Order.NONE and u.post == null)
		free.sort_custom(func(one, other): return one.distance_to(b.center_grid()) < other.distance_to(b.center_grid()))
		for u in free.slice(0, MOVERS):
			u.command_build(b)
		say(b.owner_id, tr("MSG_MOVED" if _crew(b, null) > 0 else "MSG_MOVED_ALONE") % b.display_name)
	building_moved.emit(b)
	return ""


func can_move(b: Building) -> bool:
	return alive(b) and is_village(b.owner_id) and not b.def.wall


## What comes back when the player takes a building down, see Building.worth(): "milk" -> 30.
func refund_for(b: Building) -> Dictionary:
	var back := {}
	for kind in b.def.cost:
		back[kind] = int(b.def.cost[kind] * b.worth())
	for id in b.queue:  # nobody is trained for nothing
		var price: Dictionary = Library.trainee(id).cost
		for kind in price:
			back[kind] = int(back.get(kind, 0)) + int(price[kind])
	return back


## The player takes a building, or a piece of the palisade, down. The people who live there
## stay in the village.
func demolish(b: Building) -> void:
	if not alive(b) or not is_village(b.owner_id):
		return
	var back := refund_for(b)
	for kind in back:
		village(b.owner_id).bank.add(StringName(kind), back[kind])
	_vacate(b)
	_take_down(b, false)
	if not b is Wall:
		say(b.owner_id, tr("MSG_DEMOLISHED") % b.display_name if int(back.get("milk", 0)) == 0 else tr("MSG_DEMOLISHED_FOR") % [b.display_name, back["milk"]])


## Paths found before a building stood there may now cross it: those people look again.
func _go_round(b: Building) -> void:
	var plot := b.rect_grid().grow(0.5)
	for u in units:
		if u.dead or not u.is_walking():
			continue
		var from := u.grid_pos
		for p in u.path:
			if _touches(from, p, plot):
				u.walk_to(u.path[u.path.size() - 1])
				break
			from = p


## True when the way from a to b leads through a rectangle, or nearly.
static func _touches(a: Vector2, b: Vector2, rect: Rect2) -> bool:
	if not rect.intersects(Rect2(a, Vector2.ZERO).expand(b).grow(0.01)):
		return false
	var steps := int(ceil(a.distance_to(b) / 0.4)) + 1
	for i in steps + 1:
		if rect.has_point(a.lerp(b, float(i) / steps)):
			return true
	return false


func _front_fits(def: BuildingDef, origin: Vector2i, front: BuildingDef.Front) -> bool:
	return not def.needs_road or def.front_cells(origin, front).any(map.is_road)


## Turns a building that stands to the next side, clockwise. A hut turns only to sides with a
## road.
func turn_building(b: Building) -> String:
	if not can_turn(b):
		return "ERR_NEEDS_ROAD"
	_turn_to(b, _next_side(b))
	return ""


func _turn_to(b: Building, side: BuildingDef.Front) -> void:
	var old := b.front_cells()
	_tread(b, false)
	b.turn(side)
	_tread(b, true)
	_refresh_roads(old + b.front_cells())
	building_turned.emit(b)


func can_turn(b: Building) -> bool:
	return alive(b) and not b.def.wall and _next_side(b) != b.front


func _next_side(b: Building) -> BuildingDef.Front:
	var side := b.def.next_front(b.front)
	while side != b.front and not _front_fits(b.def, b.cell, side):
		side = b.def.next_front(side)
	return side


func building_finished(b: Building) -> void:
	if b is Wall:
		close_wall(b)
	building_completed.emit(b)
	if not (b is Wall and not (b as Wall).is_gate()):  # not for every stake
		if is_village(b.owner_id):
			village(b.owner_id).built += 1
		say(b.owner_id, tr("MSG_BUILT") % b.display_name)


## Where a builder stands to work on a building: a free place next to it, near, and not where
## somebody else already works, so that several people can build together.
func work_spot(u: Unit, b: Building) -> Vector2:
	var best := b.door_point()
	var best_cost := INF
	for y in range(b.cell.y - 1, b.cell.y + b.plot.y + 1):
		for x in range(b.cell.x - 1, b.cell.x + b.plot.x + 1):
			var c := Vector2i(x, y)
			if b.occupies(c) or not pathfinder.is_walkable(c, u.owner_id):
				continue
			var spot := Iso.cell_center(c)
			var cost := u.grid_pos.distance_to(spot) + (1.5 if walls.has(c) else 0.0)
			for o in units:
				if o != u and not o.dead and o.order == Unit.Order.BUILD and o.work_spot == spot:
					cost += 3.0
			if cost < best_cost:
				best_cost = cost
				best = spot
	return best


## The next thing for a builder who is done, or null: a construction site nearby, and after
## work on a palisade also a damaged piece of it. Everybody takes another piece of a wall,
## but on a house people work together.
func next_site(u: Unit, after_wall := false) -> Building:
	var best: Building = null
	var best_cost := NEXT_SITE
	for b in buildings:
		if b.dead or b.owner_id != u.owner_id or not b.needs_work() or (b.constructed and not (after_wall and b is Wall)):
			continue
		var cost := u.grid_pos.distance_to(b.center_grid())
		if cost < best_cost and b is Wall:
			for o in units:
				if o != u and not o.dead and o.order == Unit.Order.BUILD and o.target == b:
					cost += 5.0
		if cost < best_cost:
			best_cost = cost
			best = b
	return best


## A damaged building near `from` that this woodcutter should repair without being told, or
## null. The worse the damage, the more people go; nobody goes near an enemy.
func building_to_mend(u: Unit, from: Vector2) -> Building:
	if u.def.build_rate <= 0.0:
		return null
	var best: Building = null
	var best_d := economy.notice_damage
	for b in buildings:
		if b.dead or b.owner_id != u.owner_id or not b.constructed or b.hp >= b.def.max_hp:
			continue
		var d := from.distance_to(b.center_grid())
		if d < best_d and _crew(b, u) < ceili(FULL_CREW * (1.0 - float(b.hp) / b.def.max_hp)) and _is_quiet(b.center_grid(), b.owner_id):
			best_d = d
			best = b
	return best


## People who work on a building or are on the way, without `except`.
func _crew(b: Building, except: Unit) -> int:
	return units.filter(func(u): return u != except and not u.dead and u.order == Unit.Order.BUILD and u.target == b).size()


## True when a person of a side can stand at a grid point.
func can_walk_to(point: Vector2, side := me) -> bool:
	var c := Iso.cell_of(point)
	return map.in_bounds(c) and pathfinder.is_walkable(c, side)


# --- rally flags ---------------------------------------------------------------------

## New people from this building will walk to a point; for a barn it is the pasture of new
## cows. A flag on the building itself, or where nobody can stand, takes the old one away.
func set_rally(b: Building, point: Vector2) -> bool:
	var c := Iso.cell_of(point)
	if b.occupies(c) or not can_walk_to(point, b.owner_id) or not pathfinder.connected(b.door_cell(), c, b.owner_id):
		b.rally = Building.NOWHERE
	else:
		b.rally = point
	rally_changed.emit(b)
	return b.rally != Building.NOWHERE


## A recruit leaves the door: goes to a free place by the flag or makes room for the next one.
func send_out(u: Unit) -> void:
	var b := u.home
	if b == null or b.rally == Building.NOWHERE:
		u.step_out()
		return
	if u.def.is_animal:
		u.command_move(b.rally)
		return
	for c in pathfinder.spread_cells(Iso.cell_of(b.rally), 30, b.owner_id):
		if is_free(Iso.cell_center(c), u):
			u.command_move(Iso.cell_center(c))
			return
	u.command_move(b.rally)


# --- palisade ----------------------------------------------------------------------

## What a palisade drawn along `cells` is made of: a list of [building id, origin, front].
## Where it crosses a road there is a gate, if one fits; cells that cannot be used are left out.
func plan_wall(cells: Array[Vector2i], side := me) -> Array:
	var out := []
	var gated := {}
	var i := 0
	while i < cells.size():
		if not map.is_road(cells[i]) or walls.has(cells[i]):
			i += 1
			continue
		var end := i
		while end + 1 < cells.size() and map.is_road(cells[end + 1]):
			end += 1
		var gate := _gate_over(cells, i, end, side)
		if not gate.is_empty():
			out.append(gate)
			for k in 3:
				gated[gate[1] + (Vector2i(0, k) if gate[2] == BuildingDef.Front.RIGHT else Vector2i(k, 0))] = true
		i = end + 1
	for c in cells:
		if not gated.has(c) and not map.is_road(c) and _wall_fits(c, false, side):
			out.append([&"palisade", c, BuildingDef.Front.RIGHT])
	return out


## The gate for the road cells first..last of a line: [&"gate", origin, front], or nothing if
## none fits. It covers all of them and, if possible, stands in the line with both its ends.
func _gate_over(cells: Array[Vector2i], first: int, last: int, side: int) -> Array:
	var a := cells[first]
	var b := cells[last]
	if last - first >= LONGEST_ROAD_CROSSING or (a.x != b.x and a.y != b.y) or cells.size() < 2:
		return []
	var next := cells[last + 1] - b if last + 1 < cells.size() else b - cells[last - 1]
	var step := ((b - a).sign() if a != b else next).abs()
	var front := BuildingDef.Front.RIGHT if step.x == 0 else BuildingDef.Front.LEFT
	var low := Vector2i(mini(a.x, b.x), mini(a.y, b.y))
	var high := Vector2i(maxi(a.x, b.x), maxi(a.y, b.y))
	var best := []
	var most := -1
	for origin: Vector2i in [low - step, low, low - step * 2]:
		var covers := origin + step * 2 - high
		if covers.x < 0 or covers.y < 0 or can_place(Library.building(&"gate"), origin, front, null, side) != "":
			continue
		var in_line := 0
		for k in 3:
			in_line += int(cells.has(origin + step * k))
		if in_line > most:
			most = in_line
			best = [&"gate", origin, front]
	return best


func wall_price(plan: Array) -> int:
	var sum := 0
	for part in plan:
		sum += int(Library.building(part[0]).cost.get("milk", 0))
	return sum


## Lays out the construction sites of a plan, as many as the milk is enough for.
func place_wall(plan: Array, side := me) -> Array[Building]:
	var out: Array[Building] = []
	for part in plan:
		if can_place(Library.building(part[0]), part[1], part[2], null, side) != "":
			continue  # two parts of one plan may want the same cell
		var b := place_building(part[0], part[1], part[2], side)
		if b == null:
			break  # no more milk
		out.append(b)
	return out


## A palisade needs a free cell. A gate may also stand on a road and replace a palisade.
func _wall_fits(c: Vector2i, gate: bool, side: int) -> bool:
	if not map.in_bounds(c) or is_bridge(c):
		return false
	var there: Wall = walls.get(c)
	if there != null:
		return gate and not there.is_gate() and there.owner_id == side
	return pathfinder.is_walkable(c) and (gate or not map.is_road(c))


## Trees and rocks. The end of a gate may lean on them, so a narrow pass can be closed.
func _is_wayside(c: Vector2i) -> bool:
	return map.in_bounds(c) and map.terrain_at(c) in [MapData.Terrain.THICKET, MapData.Terrain.ROCK] and not walls.has(c)


func _lay_wall(def: BuildingDef, origin: Vector2i, front: BuildingDef.Front, owner: int) -> Building:
	var plot := def.plot(front)
	for y in plot.y:
		for x in plot.x:
			var c := origin + Vector2i(x, y)
			if walls.has(c):
				_take_down(walls[c])
			cancel_road(c)
			for t in traps:
				if Iso.cell_of(t.grid_pos) == c:
					t.done = true
	var b := spawn_building(def.id, origin, front, owner, false)
	building_placed.emit(b)
	return b


## The player decides who goes through a gate.
func set_gate(gate: Wall, mode: Wall.Mode) -> void:
	if not alive(gate) or not gate.is_gate() or gate.mode == mode:
		return
	gate.mode = mode
	if gate.constructed:
		close_wall(gate)
	gate_changed.emit(gate)


## A finished wall closes the way. Whoever stands on it steps aside.
func close_wall(b: Wall) -> void:
	for c in b.footprint_cells():
		if not map.is_blocked(c):
			pathfinder.set_wall(c, b.barrier(c), b.owner_id)
	_go_round(b)
	for u in units:
		if not u.dead and u.post == null and not u.is_walking() and b.occupies(u.grid_cell()) and not pathfinder.is_walkable(u.grid_cell(), u.owner_id):
			u.walk_to(Iso.cell_center(pathfinder.nearest_walkable(u.grid_cell(), 8, u.owner_id)))


## The sides on which a cell of a wall joins another wall.
func wall_sides(c: Vector2i) -> Array:
	var here: Wall = walls.get(c)
	if here == null or here.passage() == c:
		return []
	return Wall.COLUMN.keys().filter(func(side):
		var next: Wall = walls.get(c + side)
		return next != null and next != here and next.passage() != c + side)


func _redraw_walls(b: Wall) -> void:
	var seen := {}
	for c in b.footprint_cells():
		for side in [Vector2i.ZERO] + Wall.COLUMN.keys():
			var w: Wall = walls.get(c + side)
			if w != null and not seen.has(w):
				seen[w] = true
				w.redraw()


# --- roads -----------------------------------------------------------------------

func is_bridge(c: Vector2i) -> bool:
	return map.in_bounds(c) and map.terrain_at(c) == MapData.Terrain.BRIDGE


## True when the building on `plot` has its door towards the cell `c`.
func door_opens_on(plot: Vector2i, c: Vector2i) -> bool:
	return buildings.any(func(b): return not b.dead and not b.def.wall and b.occupies(plot) and b.door_cell() == c)


## True when a road can be laid on a cell.
func can_road(c: Vector2i) -> bool:
	return (map.in_bounds(c) and pathfinder.is_walkable(c) and not map.is_road(c) and not is_bridge(c)
			and (not walls.has(c) or walls[c].passage() == c))


## Cells of a road between two points: straight, or with one bend. Of the two ways to
## bend it takes the one with fewer obstacles, which are the cells that do not `fit`.
func road_line(from: Vector2i, to: Vector2i, fits := func(c): return can_road(c) or map.is_road(c)) -> Array[Vector2i]:
	var best: Array[Vector2i] = []
	var best_blocked := INF
	for bend: Vector2i in [Vector2i(to.x, from.y), Vector2i(from.x, to.y)]:
		var cells: Array[Vector2i] = [from]
		for corner: Vector2i in [bend, to]:
			while cells[-1] != corner:
				cells.append(cells[-1] + (corner - cells[-1]).sign())
		var blocked := cells.filter(func(c): return not fits.call(c)).size()
		if blocked < best_blocked:
			best_blocked = blocked
			best = cells
	return best


## Marks cells for a road. Woodcutters lay it, see order_road(). Returns how many are new.
func plan_road(cells: Array[Vector2i], side := me) -> int:
	var added := 0
	var plan := village(side).road_plan
	for c in cells:
		if can_road(c) and not plan.has(c):
			plan[c] = 0.0
			added += 1
	_refresh_roads(cells)
	return added


## Forgets a planned cell of every village. Returns false when there was no plan for it.
func cancel_road(c: Vector2i) -> bool:
	var planned := false
	for v: Village in villages.values():
		planned = v.road_plan.erase(c) or planned
	if planned:
		terrain.refresh(c)
	return planned


## The nearest planned cell that nobody else is working on.
func next_road_cell(worker: Unit) -> Vector2i:
	var taken := {}
	for u in units:
		if u != worker and not u.dead and u.order == Unit.Order.ROAD:
			taken[u.road_cell] = true
	var best := GrassField.NONE
	var best_d := INF
	for c: Vector2i in village(worker.owner_id).road_plan:
		var d := worker.grid_pos.distance_squared_to(Iso.cell_center(c))
		if d < best_d and not taken.has(c):
			best_d = d
			best = c
	return best


func work_on_road(c: Vector2i, amount: float, side := me) -> void:
	var plan := village(side).road_plan
	plan[c] += amount
	if plan[c] >= economy.road_work:
		lay_road(c)


func lay_road(c: Vector2i) -> void:
	for v: Village in villages.values():
		v.road_plan.erase(c)
	map.set_road(c, true)
	pathfinder.set_pace(c, speed_factor(c, true))
	grass.clear_cell(c)
	terrain_changed(c)
	terrain.refresh(c)


## Takes a road away again; grass grows back. Returns "" or an error key: the last piece in
## front of a hut has to stay.
func remove_road(c: Vector2i, side := me) -> String:
	if village(side).road_plan.erase(c):
		terrain.refresh(c)
		return ""
	if not map.is_road(c):
		return ""
	for b in buildings:
		var front := b.front_cells().filter(map.is_road)
		if not b.dead and b.def.needs_road and front.size() == 1 and front[0] == c:
			return "ERR_ROAD_NEEDED"
	map.set_road(c, false)
	pathfinder.set_pace(c, speed_factor(c, true))
	_reset_grass(c, 0.05)
	terrain_changed(c)
	terrain.refresh(c)
	return ""


## What a line drawn for taking down goes over: pieces of the palisade when it starts on one or
## when there is no road, else roads and planned roads. So a road can be taken away under a
## gate and the gate stays.
func things_to_clear(from: Vector2i, to: Vector2i, side := me) -> Array[Vector2i]:
	var plan := village(side).road_plan
	var is_way := func(c): return map.is_road(c) or plan.has(c)
	var is_wall := func(c): return walls.has(c) and walls[c].owner_id == side
	if not walls.has(from):
		var ways := road_line(from, to, is_way).filter(is_way)
		if not ways.is_empty():
			return ways
	return road_line(from, to, is_wall).filter(is_wall)


## Takes away what things_to_clear() found. Returns "" when something went, else the reason.
func clear_away(from: Vector2i, to: Vector2i, side := me) -> String:
	var why := "ERR_NOTHING_TO_CLEAR"
	var cleared := false
	for c in things_to_clear(from, to, side):
		if map.is_road(c) or village(side).road_plan.has(c):
			var err := remove_road(c, side)
			cleared = cleared or err == ""
			why = err
		elif walls.has(c):  # a gate has three cells and goes with the first
			demolish(walls[c])
			cleared = true
	return "" if cleared else why


func _refresh_roads(cells: Array[Vector2i]) -> void:
	for c in cells:
		terrain.refresh(c)


# --- combat ----------------------------------------------------------------------

## True for a unit or building that is still standing. The argument has no type on
## purpose: a typed one would refuse objects that have already been removed.
static func alive(n) -> bool:
	return is_instance_valid(n) and not n.dead


## Grid point a unit aims at: a unit's feet or a building's centre.
static func target_point(n: Node2D) -> Vector2:
	if n is Unit:
		return (n as Unit).grid_pos
	if n is Building:
		return (n as Building).center_grid()
	if n is Companion or n is Item:
		return n.grid_pos
	return Vector2.ZERO


## Free space between a unit's body and a target (unit or building), in cells.
func gap(u: Unit, t: Node2D) -> float:
	if t is Unit:
		return u.grid_pos.distance_to((t as Unit).grid_pos) - u.def.radius - (t as Unit).def.radius
	var r := (t as Building).rect_grid()
	var closest := u.grid_pos.clamp(r.position, r.end)
	return u.grid_pos.distance_to(closest) - u.def.radius


## Where to walk to reach a target: next to a building, or onto a unit or an animal.
func approach_point(u: Unit, t: Node2D) -> Vector2:
	if not t is Building:
		return target_point(t)
	var b := t as Building
	var best := b.door_point()
	var best_d := INF
	for y in range(b.cell.y - 1, b.cell.y + b.plot.y + 1):
		for x in range(b.cell.x - 1, b.cell.x + b.plot.x + 1):
			var c := Vector2i(x, y)
			if b.occupies(c) or not pathfinder.is_walkable(c, u.owner_id):
				continue
			var d := u.grid_pos.distance_to(Iso.cell_center(c))
			if d < best_d:
				best_d = d
				best = Iso.cell_center(c)
	return best


## One hit: an arrow for ranged units, instant damage for melee. A blow with both hands
## hits twice: the target and another enemy in reach, or the target alone. A wide cut hits
## everybody around, and a blow with a shield stuns.
func add_arrow(arrow: Arrow) -> void:
	arrows.append(arrow)
	effects.add_child(arrow)


func strike(attacker: Unit, t: Node2D) -> void:
	var def := attacker.def
	if def.bolt_radius > 0.0:
		call_lightning(attacker, t)
		return
	if attacker.is_shooting():
		var arrow := Arrow.new()
		arrow.picture = def.missile
		arrow.setup(attacker.grid_pos, t, attacker.might(def.damage_at(gap(attacker, t))), attacker, attacker.body_point(attacker.view.muzzle()))
		if attacker.item != null:
			attacker.item.loose(arrow)
		add_arrow(arrow)
		sounded.emit(&"bow", attacker.position)
		return
	sounded.emit(&"clash" if t is Unit and not (t as Unit).def.is_animal else &"chop", attacker.position.lerp(t.position, 0.6))
	var second := t
	if attacker.item != null:
		attacker.item.strike(def.damage)
	if def.double_clip != "" and attacker.swing_clip == def.double_clip:
		var nearest := INF
		for u in units:
			var d := gap(attacker, u)
			if u != t and is_foe(attacker.owner_id, u) and d <= def.attack_range + Unit.SWING_SLACK and d < nearest:
				nearest = d
				second = u
		second.take_damage(attacker.might(def.damage), attacker)
	if def.sweep_clip != "" and attacker.swing_clip == def.sweep_clip:
		for u: Unit in enemies_around(attacker, def.attack_range + Unit.SWING_SLACK, def.sweep_targets, t):
			u.take_damage(attacker.might(def.damage), attacker)
	t.take_damage(attacker.might(def.damage), attacker)
	if t is Unit and alive(t) and def.bash_clip != "" and attacker.swing_clip == def.bash_clip:
		(t as Unit).stagger(def.bash_time)


## Lightning strikes a target and everything of the enemy around it. Our own people and houses
## are safe. A cloud-chaser's storm stays over the place and strikes again.
func call_lightning(priest: Unit, t: Node2D) -> void:
	var at := target_point(t)
	if t is Building:  # the wall that is nearest, not the middle of a large house
		var r := (t as Building).rect_grid()
		at = at.lerp(priest.grid_pos.clamp(r.position, r.end), 0.4)
	_bolt(priest, priest.owner_id, at, priest.def, true, t)
	if priest.def.bolt_more > 0:
		_storms.append({"by": priest, "side": priest.owner_id, "def": priest.def, "at": at, "left": priest.def.bolt_more, "wait": STORM_GAP})


func _bolt(priest: Unit, side: int, at: Vector2, def: UnitDef, first: bool, t: Node2D = null) -> void:
	var mark := at if first else at + Vector2.from_angle(rng.randf() * TAU) * def.bolt_radius * rng.randf_range(0.3, 0.8)
	Lightning.spawn(effects, Iso.grid_to_world(mark))
	sounded.emit(&"thunder", Iso.grid_to_world(mark))
	Scorch.spawn(burns, Iso.grid_to_world(mark), def.bolt_radius if first else def.bolt_radius * 0.5)
	for u in units.duplicate():
		if u.dead or not is_foe(side, u) or u.post != null or u.grid_pos.distance_to(at) - u.def.radius > def.bolt_radius:
			continue
		var hurt := def.damage if first else def.bolt_more_damage
		if u == t and def.bolt_centre > 0:
			hurt = def.bolt_centre
		u.take_damage(priest.might(hurt) if alive(priest) else hurt, priest if alive(priest) else null)
	for b in buildings.duplicate():
		var r: Rect2 = b.rect_grid()
		if b.dead or allied(b.owner_id, side) or b.def.decor or at.distance_to(at.clamp(r.position, r.end)) > def.bolt_radius:
			continue
		var harm := def.bolt_house if first else def.bolt_more_house
		if b == t and def.bolt_centre_house > 0:
			harm = def.bolt_centre_house
		b.take_damage(harm, priest if alive(priest) else null)


func _tick_storms(delta: float) -> void:
	for storm in _storms:
		storm["wait"] -= delta
		if storm["wait"] <= 0.0:
			storm["wait"] = STORM_GAP
			storm["left"] -= 1
			_bolt(storm["by"] if alive(storm["by"]) else null, storm["side"], storm["at"], storm["def"], false)
	_storms.assign(_storms.filter(func(storm): return storm["left"] > 0))


## The nearest enemy whom a unit can reach. Villagers leave those alone who stand behind the
## palisade of somebody else, unless they can hit them over it.
func nearest_enemy(u: Unit, radius: float, prefer_cows := false) -> Unit:
	var best: Unit = null
	var best_d := INF
	for o in units:
		if not is_foe(u.owner_id, o) or o.post != null:
			continue
		var d := u.grid_pos.distance_to(o.grid_pos)
		if d > radius:
			continue
		if prefer_cows and o.def.is_animal:
			d -= 2.5
		if d < best_d and not is_behind_wall(u, o):
			best_d = d
			best = o
	return best


## The nearest building of an enemy that somebody sees. Walls and gates are only in the way.
func nearest_enemy_house(u: Unit, radius: float) -> Building:
	var best: Building = null
	var best_d := radius
	for b in buildings:
		if b.dead or b is Wall or b.def.decor or not (b.owner_id == ENEMY or is_village(b.owner_id)) or allied(b.owner_id, u.owner_id):
			continue
		var d := gap(u, b)
		if d < best_d:
			best_d = d
			best = b
	return best


## True when a wall of another side stands between a villager and a target that is out of reach
## from here. Bandits do not care.
func is_behind_wall(u: Unit, t: Node2D) -> bool:
	if not is_village(u.owner_id) or not pathfinder.has_foreign_walls(u.owner_id) or gap(u, t) <= u.reach():
		return false
	var to := target_point(t)
	var steps := ceili(u.grid_pos.distance_to(to) / 0.3)
	for i in range(1, steps):
		if pathfinder.is_foreign_wall(Iso.cell_of(u.grid_pos.lerp(to, float(i) / steps)), u.owner_id):
			return true
	return false


## Raid goal anywhere on the map: a cow first, then people, then buildings.
func raid_objective(u: Unit) -> Node2D:
	var best: Node2D = null
	var best_score := INF
	for o in units:
		if o.dead or not is_village(o.owner_id) or o.post != null:
			continue
		var score := u.grid_pos.distance_to(o.grid_pos) + (0.0 if o.def.is_animal else 40.0)
		if score < best_score:
			best_score = score
			best = o
	for b in buildings:
		if b.dead or not is_village(b.owner_id) or b is Wall or b.def.decor:
			continue
		var score := u.grid_pos.distance_to(b.center_grid()) + 80.0
		if score < best_score:
			best_score = score
			best = b
	return best


func is_near_village(point: Vector2, side := me) -> bool:
	return buildings.any(func(b): return b.owner_id == side and not b.dead and not b.def.decor and b.center_grid().distance_to(point) < VILLAGE)


func notify_attacked(n: Node2D) -> void:
	attacked.emit(n)


func kill_unit(u: Unit, attacker: Node2D) -> void:
	if u.dead:
		return
	u.start_dying()
	if alive(attacker) and attacker is Unit:
		(attacker as Unit).kills += 1
	_lose(u)
	if is_village(u.owner_id):
		village(u.owner_id).fallen.append(u.display_name)
		say(u.owner_id, tr("MSG_FALLEN") % u.display_name)
	if not u.def.is_animal and u.owner_id != WILD:
		var by: int = attacker.owner_id if alive(attacker) and attacker is Unit else (PLAYER if villages.size() == 1 else WILD)
		if is_village(by) and not allied(by, u.owner_id):
			village(by).enemies_killed += 1
	_dead_units.append(u)
	unit_died.emit(u)


## Somebody is gone: their place at home is free and their things stay behind.
func _lose(u: Unit) -> void:
	if is_instance_valid(u.home):
		u.home.slots.release(u.uid)
	grass.release(u.uid)
	put_down(u)
	lay_item(u)


func destroy_building(b: Building, attacker: Node2D = null) -> void:
	if b.dead:
		return
	if alive(attacker) and is_village(attacker.owner_id) and not allied(attacker.owner_id, b.owner_id):
		village(attacker.owner_id).razed += 1
	_vacate(b)
	_take_down(b)
	if b.owner_id == me or units.any(func(u): return u.owner_id == me and not u.dead and u.distance_to(b.center_grid()) < VILLAGE):
		message.emit(tr("MSG_DESTROYED") % b.display_name)


## The people of a building that is about to go lose their home, but they live on.
func _vacate(b: Building) -> void:
	for id in b.queue:
		if not id in b.def.companions:
			b.slots.cancel_reservation()
	if b is Tower:
		leave_tower(b)
	for u in units:
		if u.home == b:
			u.home = null
	for a in companions:
		if a.home == b:
			a.home = null


## The building collapses, or its own people take it down, and its plot is free again.
func _take_down(b: Building, ruined := true) -> void:
	b.start_collapse(ruined)
	_free_plot(b)
	_refresh_roads(b.front_cells())
	if b is Wall:
		_redraw_walls(b)
	_dead_buildings.append(b)
	building_destroyed.emit(b)


# --- simulation ------------------------------------------------------------------

func _physics_process(_delta: float) -> void:
	if driver.is_valid():
		_moved = driver.call()
	elif auto_tick and not paused:
		tick(STEP)


## A faster game counts more steps in a second; a step is always equally long, so the game itself
## stays the same.
static func set_speed(times: int) -> void:
	Engine.physics_ticks_per_second = roundi(times / STEP)
	Engine.max_physics_steps_per_frame = 8 * times


static func speed() -> int:
	return roundi(Engine.physics_ticks_per_second * STEP)


## How far the picture is between the last two steps of the game.
func step_fraction() -> float:
	return 1.0 if finished or not auto_tick or not _moved else Engine.get_physics_interpolation_fraction()


func tick(delta: float) -> void:
	if finished:
		return
	time += delta
	_grass_timer += delta
	if _grass_timer >= 0.25:
		for c in grass.tick(_grass_timer):
			terrain_changed(c)
		_grass_timer = 0.0
	_searches = 0
	enemy_ai.tick(delta)
	for v: Village in villages.values():
		if v.mind != null and not v.is_over:
			v.mind.tick(delta)
	for b in buildings:
		b.tick(delta)
	for u in units:
		u.tick(delta)
	for a in arrows:
		if is_instance_valid(a) and a.tick(delta) and World.alive(a.target):
			a.hit()
	for a in companions:
		a.tick(delta)
	for c in carts.duplicate():
		c.tick(delta)
	for i in items:
		i.tick(delta)
	for t in traps:
		t.tick(delta)
	_tick_storms(delta)
	_song_check -= delta
	if _song_check <= 0.0:
		_song_check = 0.25
		_sing()
	_separate(delta)
	_flush()
	_end_check -= delta
	if _end_check <= 0.0:
		_end_check = 0.5
		_check_end()


## Finding a way across the map takes about a millisecond. When a large group gets one
## order, only a few people do it in each step and the rest wait their turn (1/60 s), so
## the picture does not freeze.
func may_search() -> bool:
	_searches += 1
	return _searches <= SEARCHES_PER_STEP


## Removes dead units, fallen buildings and spent arrows after the step.
func _flush() -> void:
	for u in _dead_units:
		units.erase(u)
	_dead_units.clear()
	for b in _dead_buildings:
		buildings.erase(b)
	_dead_buildings.clear()
	for i in range(arrows.size() - 1, -1, -1):
		if not is_instance_valid(arrows[i]):
			arrows.remove_at(i)
		elif arrows[i].done:
			arrows[i].queue_free()
			arrows.remove_at(i)
	for i in range(traps.size() - 1, -1, -1):
		if traps[i].done:
			traps[i].queue_free()
			traps.remove_at(i)


## A mission ends when the camp of the bandits burns or when nobody of the village is left. In a
## skirmish a village falls with its last house, and the last team wins.
func _check_end() -> void:
	if quest != null:
		var outcome := quest.look()
		if outcome != Quest.Outcome.NONE:
			_finish(outcome == Quest.Outcome.WON)
		return
	if not setup.is_skirmish():
		if enemy_ai.camp() == null:
			_finish(true)
		elif count_alive(PLAYER) == 0:
			_finish(false)
		return
	var people := villages.values().filter(func(v): return not v.is_computer())
	for v: Village in villages.values():
		if not v.is_over and not buildings.any(func(b): return b.owner_id == v.side and is_house(b)):
			_abandon(v)
	var left := villages.values().filter(func(v): return not v.is_over)
	if not people.is_empty() and people.all(func(v): return v.is_over):
		_finish(false)  # the computers can settle the rest among themselves
	elif left.is_empty() or left.all(func(v): return allied(v.side, left[0].side)):
		_finish(not left.is_empty() and allied(left[0].side, me))


## A house keeps a village alive: people or cows come from it.
static func is_house(b: Building) -> bool:
	return not b.dead and not b.def.recruits.is_empty()


## The last house is gone: people give up and leave, cows run wild, and what still stands falls.
func _abandon(v: Village) -> void:
	v.is_over = true
	v.road_plan.clear()
	for b in buildings.duplicate():
		if b.owner_id == v.side and not b.dead:
			_vacate(b)
			_take_down(b)
	for u in units.duplicate():
		if u.owner_id != v.side or u.dead:
			continue
		if u is Cow:
			(u as Cow).run_wild()
		else:
			_lose(u)
			u.leave_for_good()
			_dead_units.append(u)
			unit_died.emit(u)
	for a in companions:
		if a.owner_id == v.side:
			a.owner_id = WILD
	message.emit(tr("MSG_VILLAGE_FELL") % name_of(v.side))
	village_fell.emit(v.side)


## Whoever led this village is gone from the keyboard: a computer goes on.
func hand_over(side: int) -> void:
	var v := village(side)
	if v == null or v.is_computer():
		return
	v.mind = VillageMind.new(self, v, MatchSetup.Level.NORMAL)
	for seat in setup.seats:
		if seat["side"] == side:
			seat["level"] = MatchSetup.Level.NORMAL


## What the screen calls a side.
func name_of(side: int) -> String:
	if not is_village(side):
		return tr("SIDE_BANDITS" if side == ENEMY else "SIDE_WILD")
	if village(side) != null and village(side).name != "":
		return village(side).name
	return tr("SIDE_VILLAGE_%d" % VILLAGES.find(side))


## The mission is over. Nothing ticks any more, so nobody keeps a target that is about
## to be removed, and no arrow stays in the air.
func _finish(victory: bool) -> void:
	finished = true
	won = victory
	_flush()  # the last village has just left, and no step comes after this one
	for u in units:
		u.rest()
	for a in companions:
		a.rest()
	for a in arrows:
		a.queue_free()
	arrows.clear()
	game_over.emit(victory)


## Pushes overlapping units apart so groups do not stack on one point. Only those in the same or
## in a neighbouring square of the map can touch.
func _separate(delta: float) -> void:
	var squares := {}
	for u in units:
		if not u.dead:
			var at := Vector2i(int(u.grid_pos.x), int(u.grid_pos.y)) / SQUARE
			if squares.has(at):
				squares[at].append(u)
			else:
				squares[at] = [u]
	var share := minf(1.0, SEPARATION_PUSH * delta * 10.0)
	for at: Vector2i in squares:
		var here: Array = squares[at]
		for i in here.size():
			for k in range(i + 1, here.size()):
				_push_apart(here[i], here[k], share)
		for way: Vector2i in HALF_AROUND:
			for b: Unit in squares.get(at + way, []):
				for a: Unit in here:
					_push_apart(a, b, share)


func _push_apart(a: Unit, b: Unit, share: float) -> void:
	var min_d := a.def.radius + b.def.radius
	var diff := b.grid_pos - a.grid_pos
	if absf(diff.x) >= min_d or absf(diff.y) >= min_d:
		return
	var d := diff.length()
	if d >= min_d:
		return
	var dir := diff / d if d > 0.0001 else Vector2(cos(float(a.uid)), sin(float(a.uid)))
	var push := (min_d - d) * share
	_nudge(a, -dir * push * 0.5)
	_nudge(b, dir * push * 0.5)
	_make_way(a, dir, push * 0.5)
	_make_way(b, -dir, push * 0.5)


## Somebody walks into somebody else: keep to the right. Without this two who meet exactly
## head-on would push each other for ever, and so would two who want to stand on one spot.
func _make_way(u: Unit, ahead: Vector2, step: float) -> void:
	if not u.is_walking() or u.facing.dot(ahead) < 0.3:
		return
	if u.path.size() == 1 and u.grid_pos.distance_to(u.path[0]) < CLOSE_ENOUGH:
		u.path.clear()
		return
	_nudge(u, u.facing.orthogonal() * -step)


func _nudge(u: Unit, offset: Vector2) -> void:
	var p := u.grid_pos + offset
	var c := Iso.cell_of(p)
	if u.held <= 0.0 and u.post == null and pathfinder.is_walkable(c, u.owner_id):
		u.grid_pos = p


# --- orders and queries ------------------------------------------------------------

## True when nobody else stands on a grid point or is on the way to it.
func is_free(point: Vector2, except: Unit) -> bool:
	for u in units:
		if u == except or u.dead:
			continue
		var goal := u.path[u.path.size() - 1] if u.is_walking() else u.grid_pos
		if goal.distance_to(point) < 0.6:
			return false
	return true


## A number that is the same on two computers only if their games are the same.
func fingerprint() -> int:
	var all := [time, rng.state, _last_uid]
	for u in units:
		all.append([u.uid, u.grid_pos, u.hp, u.order, u.owner_id])
	for b in buildings:
		all.append([b.uid, b.hp, b.build_progress, b.progress, b.owner_id])
	for v: Village in villages.values():
		all.append([v.bank.get_amount(&"milk"), v.bank.get_amount(&"honey"), v.is_over])
	return hash(all)


## Something on the map by its number, or null.
func find_thing(uid: int) -> Node2D:
	for list: Array in [units, buildings, companions, items]:
		for thing: Node2D in list:
			if thing.uid == uid:
				return thing
	return null


## The people of a group who are alive and belong to a side: nobody orders others about.
func _own(group: Array, side: int) -> Array:
	return group.filter(func(u): return alive(u) and u is Unit and u.owner_id == side)


## Moves a group: each unit gets its own free cell around the target.
func order_move(group: Array, target: Vector2, side := me) -> void:
	_spread(group, target, side, func(u: Unit, to: Vector2): u.command_move(to))


## Fighters go there together and fight whatever of the enemy they see on the way. Herbalists and
## musicians stay behind them, the others walk along.
func order_charge(group: Array, target: Vector2, side := me) -> void:
	var ours := _own(group, side)
	var fighters := ours.filter(func(u): return u.def.damage > 0 and not u is Helper)
	if fighters.is_empty():
		order_move(group, target, side)
		return
	_spread(fighters, target, side, func(u: Unit, to: Vector2): u.command_charge(to))
	if fighters.size() > 1:
		var march := March.new(self, fighters, null, target)
		for u: Unit in fighters:
			u.march = march
	var others := ours.filter(func(u): return not u in fighters)
	for u in others:
		if u is Helper:
			u.command_follow(nearest_leader(u, fighters))
	others = others.filter(func(u): return not u is Helper)
	if not others.is_empty():
		order_move(others, target, side)


## Sends everybody of a group to their own cell around a place.
func _spread(group: Array, target: Vector2, side: int, send: Callable) -> void:
	var people: Array[Unit] = []
	for u in _own(group, side):
		if u is Cow:
			u.command_move(target)
		else:
			people.append(u)
	if side == me:
		OrderMarker.spawn(effects, Iso.grid_to_world(target))
	if people.is_empty():
		return
	if side == me and not people.any(func(u): return pathfinder.connected(u.grid_cell(), pathfinder.nearest_walkable(Iso.cell_of(target)), side)):
		message.emit(tr("ERR_NO_WAY"))
	if people.size() == 1:
		send.call(people[0], target)
		return
	var cells := pathfinder.spread_cells(Iso.cell_of(target), people.size(), side)
	people.sort_custom(func(a: Unit, b: Unit) -> bool: return a.grid_pos.distance_to(target) < b.grid_pos.distance_to(target))
	for u in people:
		if cells.is_empty():
			send.call(u, target)
			continue
		var best := 0
		for k in cells.size():
			if u.grid_pos.distance_to(Iso.cell_center(cells[k])) < u.grid_pos.distance_to(Iso.cell_center(cells[best])):
				best = k
		send.call(u, Iso.cell_center(cells[best]))
		cells.remove_at(best)


## Fighters attack the target. Herbalists and musicians go behind the nearest of them; without
## fighters a herbalist attacks herself and a musician walks there. Cows, which cannot fight,
## walk there too, and shepherds stay out of it. Fighters who go far arrive together.
func order_attack(group: Array, t: Node2D, side := me) -> void:
	var ours := _own(group, side)
	var fighters := ours.filter(func(u): return u.def.damage > 0 and not u is Helper)
	var others: Array = []
	for u in ours:
		if u is Helper and not fighters.is_empty():
			u.command_follow(nearest_leader(u, fighters))
		elif u.def.damage > 0:
			u.attack(t)
		elif u.def.is_animal or u is Helper:
			others.append(u)
	if not others.is_empty():
		order_move(others, target_point(t), side)
	if fighters.size() > 1:
		var march := March.new(self, fighters, t)
		for u: Unit in fighters:
			u.march = march


## All builders of the group work on the site together; the rest walks next to it. On a
## palisade each builder takes another piece.
func order_build(group: Array, b: Building, side := me) -> void:
	var others: Array = []
	var first := true
	for u in _own(group, side):
		var piece := b
		if b is Wall and not first:
			var free := next_site(u, true)
			piece = free if free is Wall else b
		if u.command_build(piece):
			first = false
		else:
			others.append(u)
	if not others.is_empty():
		order_move(others, b.door_point(), side)


## Woodcutters of the group lay the planned road together; the others stay where they are.
func order_road(group: Array, side := me) -> void:
	for u in _own(group, side):
		u.command_road()


## Sends one person of the group to an artefact on the ground or to an animal that waits: the
## nearest one who would like to have it, or else the nearest who can use it. Returns false
## when nobody can.
func order_fetch(group: Array, thing: Node2D, side := me) -> bool:
	var people := _own(group, side).filter(func(u): return not u.def.is_animal and (thing is Companion or thing.def.fits(u.def)))
	if people.is_empty():
		return false
	var cost := func(u: Unit) -> float: return u.grid_pos.distance_to(thing.grid_pos) + (0.0 if wants(u, thing) else 1000.0)
	people.sort_custom(func(a, b): return cost.call(a) < cost.call(b))
	people[0].command_fetch(thing)
	for u in units:  # whoever was going for it unasked leaves it to them
		if u != people[0] and u.owner_id == side and u.target == thing:
			u.leave_errand()
	return true


## Sends the nearest shepherd of the group to an animal that is not ours. Returns "" or an
## error key.
func order_tame(group: Array, animal: Node2D, side := me) -> String:
	var shepherds := _own(group, side).filter(func(u): return u.def.tames)
	if shepherds.is_empty():
		return "ERR_NEEDS_SHEPHERD"
	if animal is Cow and barn_with_place(shepherds[0]) == null:
		return "ERR_NO_BARN_PLACE"
	var point := target_point(animal)
	shepherds.sort_custom(func(a, b): return a.distance_to(point) < b.distance_to(point))
	shepherds[0].command_tame(animal)
	return ""


## Sends one person of the group up a watchtower: the nearest archer, or else the nearest.
func order_enter(group: Array, tower: Tower, side := me) -> void:
	var people := _own(group, side).filter(func(u): return not u.def.is_animal and u.post == null)
	if people.is_empty() or not alive(tower) or not allied(tower.owner_id, side):
		return
	if not tower.has_room():
		say(side, tr("ERR_NOT_BUILT" if not tower.constructed else "ERR_TOWER_FULL"))
		return
	var cost := func(u: Unit) -> float: return u.grid_pos.distance_to(tower.door_point()) + (0.0 if u.def.ranged else 1000.0)
	people.sort_custom(func(a, b): return cost.call(a) < cost.call(b))
	people[0].command_enter(tower)


## Gives a trap spot to the hunter of the group who will get there first.
func order_trap(group: Array, point: Vector2, side := me) -> void:
	var hunters := _own(group, side).filter(func(u): return u.def.trap_limit > 0)
	if hunters.is_empty() or not can_trap(point):
		return
	hunters.sort_custom(func(a, b): return a.trap_spots.size() * 100.0 + a.distance_to(point) < b.trap_spots.size() * 100.0 + b.distance_to(point))
	hunters[0].command_trap(point)


## Topmost living unit, thing on the ground or building under a world point, or null.
func pick(point: Vector2) -> Node2D:
	var unit := _front_most(units, point)
	if unit != null:
		return unit
	for a in companions:
		if a.is_waiting() and not FogOfWar.hides(a) and a.pick_rect().has_point(point):
			return a
	for i in items:
		if i.is_lying() and not FogOfWar.hides(i) and i.pick_rect().has_point(point):
			return i
	return pick_building(point)


func pick_building(point: Vector2) -> Building:
	return _front_most(buildings, point)


## The enemy at a point, or else the enemy building. Own people who stand in front of an
## enemy do not hide them, so an attack order in a crowd hits the right one.
func pick_enemy(point: Vector2) -> Node2D:
	var theirs := func(n): return n.owner_id != WILD and not allied(n.owner_id, me)
	var unit := _front_most(units.filter(theirs), point)
	return unit if unit != null else _front_most(buildings.filter(theirs), point)


func _front_most(nodes: Array, point: Vector2) -> Node2D:
	var best: Node2D = null
	for n in nodes:
		var hit: bool = not n.dead and not FogOfWar.hides(n) and (n.covers(point) if n is Building else n.pick_rect().has_point(point))
		if hit and (best == null or n.position.y > best.position.y):
			best = n
	return best


func units_in_rect(rect: Rect2, owner: int = me) -> Array[Unit]:
	var out: Array[Unit] = []
	for u in units:
		if not u.dead and u.owner_id == owner and u.post == null and (rect.has_point(u.position) or rect.intersects(u.pick_rect())):
			out.append(u)
	return out


## Own units of the same trade as `like` that can be seen in a rectangle of the map: with a
## woodcutter also axemen and carpenters. People in towers stay out of it, so that an order
## for everybody does not empty the towers.
func same_trade_in_rect(like: Unit, rect: Rect2) -> Array[Unit]:
	var trade := Library.trade(like.def)
	return units_in_rect(rect, like.owner_id).filter(func(u): return Library.trade(u.def) == trade)


func count_units(id: StringName, owner: int = me) -> int:
	var n := 0
	for u in units:
		if not u.dead and u.def.id == id and u.owner_id == owner:
			n += 1
	return n


func count_alive(owner: int) -> int:
	var n := 0
	for u in units:
		if not u.dead and u.owner_id == owner:
			n += 1
	return n


func world_bounds() -> Rect2:
	if map.has_frame():
		return map.frame
	var top := Iso.grid_to_world(Vector2.ZERO)
	var right := Iso.grid_to_world(Vector2(map.width, 0))
	var bottom := Iso.grid_to_world(Vector2(map.width, map.height))
	var left := Iso.grid_to_world(Vector2(0, map.height))
	return Rect2(left.x, top.y, right.x - left.x, bottom.y - top.y)


## Woodcutters of a side who have nothing to do.
func idle_builders(side := me) -> Array[Unit]:
	return units.filter(func(u): return u.owner_id == side and not u.dead and u.def.build_rate > 0.0 and u.order == Unit.Order.NONE and u.post == null)
