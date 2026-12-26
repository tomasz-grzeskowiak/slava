class_name Cow
extends Unit
## A cow: walks between grass and its barn on its own (see CowBrain).
## A move order sets a new pasture point; the cow then grazes around it.
## A cow of the bandits or a wild one has no barn and keeps its milk until a shepherd brings
## it to ours.

const CARE_CHECK := 0.5   # seconds between two looks for a shepherd
const NO_BARN_WAIT := 6.0
const FENCED_FOR := 30.0  # seconds; a palisade may open again

var brain: CowBrain
var pasture_point := Vector2.ZERO
var _care := 0.0
var _fenced := 0.0  # until then it looks only for grass it can walk to


func setup(game_world: World, unit_def: UnitDef, at: Vector2, owner: int, rng: RandomNumberGenerator, look := "", given_name := "") -> void:
	super.setup(game_world, unit_def, at, owner, rng, look, given_name)
	brain = CowBrain.new(self, Library.economy())
	pasture_point = at


func tick(delta: float) -> void:
	if dead:
		return
	_care -= delta
	if _care <= 0.0:
		_care = CARE_CHECK
		world.care_for(self)
	if brain.state == CowBrain.State.DELIVERING and not _has_working_barn():
		brain.wait(NO_BARN_WAIT)
	brain.tick(delta)
	super.tick(delta)


func command_move(point: Vector2) -> void:
	pasture_point = point
	brain.interrupt()


## A shepherd calls: listens for a moment.
func stand_still(seconds: float) -> void:
	path.clear()
	brain.wait(seconds)


## Belongs to our herd from now on and goes to its new barn.
func join_herd(owner: int, barn: Building) -> void:
	owner_id = owner
	home = barn
	barn.slots.occupy(uid)
	if world.quest == null or not uid in world.quest.stolen:  # those have their names already
		display_name = Library.random_name(gender, world.rng, String(def.id))
	pasture_point = barn.rally if barn.rally != Building.NOWHERE else barn.door_point()
	brain.interrupt()
	(view as AnimalView).call_out()
	queue_redraw()


## Its village is gone: nobody's cow, until a shepherd comes.
func run_wild() -> void:
	owner_id = World.WILD
	if is_instance_valid(home):
		home.slots.release(uid)
	home = null
	display_name = tr("HUD_WILD_NAME") % tr(def.name_key)
	pasture_point = grid_pos
	brain.interrupt()
	queue_redraw()


# --- CowBrain body interface -------------------------------------------------

func find_grass() -> Vector2i:
	var eco := brain.config
	var good := world.pathfinder.is_walkable
	if world.time < _fenced:
		good = world.pathfinder.connected.bind(grid_cell(), owner_id)
	var cell := world.grass.find_best(pasture_point, eco.graze_radius, eco.min_grass, uid, good)
	if cell != GrassField.NONE:
		world.grass.reserve(cell, uid)
	return cell


func walk_to(point: Vector2, storm := false) -> bool:
	var found := super.walk_to(point, storm)
	if not found:
		_fenced = world.time + FENCED_FOR
	return found


func graze(cell: Vector2i, want: float) -> float:
	var eaten := world.grass.eat(cell, want)
	if world.grass.refresh_level(cell):
		world.terrain_changed(cell)
	return eaten


func stop_grazing() -> void:
	world.grass.release(uid)


func barn_door() -> Vector2:
	if not World.alive(home):  # one that is being moved will be back
		_find_new_barn()
	return home.door_point() if _has_working_barn() else pasture_point


func deliver_milk(amount: int) -> void:
	if _has_working_barn():
		world.deliver_milk(self, amount)


func _has_working_barn() -> bool:
	return World.alive(home) and home.constructed


## The barn burned down or was never there: move into another one with a free place.
func _find_new_barn() -> void:
	for b in world.buildings:
		if b.def.id == &"barn" and b.owner_id == owner_id and b.constructed and b.slots.has_free():
			home = b
			b.slots.occupy(uid)
			return


func _on_hurt(_attacker: Node2D) -> void:
	brain.flee()


# --- presentation -------------------------------------------------------------

func is_grazing() -> bool:
	return brain.state == CowBrain.State.GRAZING


## Runs from an enemy.
func is_fleeing() -> bool:
	return brain.state == CowBrain.State.FLEEING


func status_text() -> String:
	var eco := brain.config
	var text := "%s\n%s" % [tr(brain.state_key()), tr("HUD_MILK_CARRIED") % [floori(brain.milk), int(eco.udder_capacity)]]
	if owner_id != world.me:
		return text + "\n" + tr("HUD_TAME" if owner_id == World.WILD else "HUD_STOLEN")
	return text + ("\n" + tr("HUD_CARED_FOR") if brain.appetite > 1.0 else "")
