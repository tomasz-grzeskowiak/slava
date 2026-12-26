class_name Companion
extends Node2D
## An animal companion: a falcon (FlyingCompanion), a wolf or a sheepdog (WalkingCompanion).
## It is bought in a building and waits next to it, like a thing that anybody can pick up.
## From then on it is part of that person, goes where they go and bites enemies by itself.
## It has no health of its own. When its person falls, it waits there for somebody else.
## A wild one belongs to nobody (World.WILD); a shepherd can tame it, see World.tame().

const THINK := 0.3  # seconds between two looks around

var uid := 0
var def: CompanionDef
var owner_id := 0
var world: World
var home: Building  # where it was bought; it takes one of the places there
var master: Unit
var grid_pos := Vector2.ZERO
var display_name := ""
var dead := false  # never set; units, buildings and companions answer the same questions
var selected := false:
	set(value):
		selected = value
		queue_redraw()

var _target: Unit
var _rest := 0.0   # seconds until it can bite again
var _think := 0.0


static func create(companion_def: CompanionDef) -> Companion:
	return WalkingCompanion.new() if companion_def.skin != "" else FlyingCompanion.new()


func setup(game_world: World, companion_def: CompanionDef, at: Vector2, owner: int, bought_in: Building) -> void:
	world = game_world
	uid = world.new_uid()
	def = companion_def
	owner_id = owner
	home = bought_in
	grid_pos = at
	display_name = tr(def.name_key)
	name = "%s_%d" % [def.id, uid]
	_make_picture()


func _make_picture() -> void:
	pass


# --- belonging to a person ---------------------------------------------------------

## Goes to its new person. Called by World.pick_up().
func join(person: Unit) -> void:
	master = person
	selected = false


## Leaves its person and waits here for another one.
func leave(_spot: Vector2) -> void:
	master = null
	_target = null


## A building will stand where it waits.
func make_room(spot: Vector2) -> void:
	leave(spot)


## The mission is over.
func rest() -> void:
	pass


## True when it sits somewhere without a person.
func is_waiting() -> bool:
	return false


func is_wild() -> bool:
	return owner_id == World.WILD


## True when it sits on the shoulder and is drawn there, with the person.
func is_perched() -> bool:
	return false


## Damage of one bite with the person it belongs to now.
func strength() -> int:
	return roundi(def.damage * (master.def.companion_bonus if master != null else 1.0))


func tick(_delta: float) -> void:
	pass


func _bite() -> void:
	_target.take_damage(strength(), master)
	if def.slow_share > 0.0:
		_target.slow_down(def.slow_share, def.slow_time)
	master.disturb()
	_rest = def.cooldown


# --- presentation --------------------------------------------------------------------

func _draw_ring(radius: float) -> void:
	if not selected:
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, World.colour_of(owner_id), 3.0, true)
	draw_set_transform(Vector2.ZERO)


func pick_rect() -> Rect2:
	return Rect2(position + Vector2(-20.0, -34.0), Vector2(40.0, 42.0))


## A picture for the panel.
static func portrait(companion_def: CompanionDef) -> Texture2D:
	if companion_def.portrait != "":
		return Library.texture(companion_def.portrait)
	var picture := AtlasTexture.new()
	picture.atlas = MotionLibrary.atlas()
	picture.region = MotionLibrary.region(companion_def.id)
	return picture


func status_text() -> String:
	return tr(def.role_key) + "\n" + tr("HUD_TAME" if is_wild() else "HUD_PICK_UP")
