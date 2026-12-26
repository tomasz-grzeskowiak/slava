class_name Cart
extends Node2D
## A cart full of amber from the burial mounds. Nobody can break it, it only changes hands. It rolls
## along the way of the side it belongs to while somebody of that side is beside it and nobody of
## the enemy. Whoever is alone with a cart of the others for a few seconds takes it over.
## What that means for a mission is up to Quest.

const NEAR := 4.5   # cells; people so near belong to the cart
const SPEED := 1.15
const TAKE := 3.0   # seconds alone with it
const LOOK := 0.5
const HERE := 1.2   # cells; so near a point of the way is passed
const BESIDE := 1.7 # where the guards walk
const HEIGHT := 120.0

var uid := 0
var world: World
var owner_id := World.ENEMY
var grid_pos := Vector2.ZERO
var ways: Dictionary = {}  # side -> the points it still has to pass; without one it stands
var path := PackedVector2Array()
var waits := false  # it does not set out before it has changed hands
var guards: Array[int] = []  # people who walk with it
var hunters: Array[int] = []  # enemies who are after it, wherever it goes
var grip := 0.0  # seconds that others have been alone with it
var rolling := false
var arrived := false
var _look := 0.0
var _way_on := false  # false while a wall closes the road
var _rolled := 0.0

var _place := Vector2.ZERO
var _last_place := Vector2.ZERO
var _lean := 0.0  # to which side of the screen it has been going lately
var _sprite: Sprite2D


func setup(game_world: World, at: Vector2, side: int) -> void:
	world = game_world
	uid = world.new_uid()
	owner_id = side
	grid_pos = at


func _ready() -> void:
	name = "cart_%d" % uid
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var shadow := Shadow.make(150.0)
	add_child(shadow)
	_sprite = Library.make_sprite("amber_cart")
	add_child(_sprite)
	_place = Iso.grid_to_world(grid_pos)
	_last_place = _place
	position = _place


# --- simulation ---------------------------------------------------------------------------------

func tick(delta: float) -> void:
	_last_place = _place
	if arrived:
		return
	_look -= delta
	if _look <= 0.0:
		_look += LOOK
		_look_around()
	if rolling and _way_on:
		_roll(delta)
	_place = Iso.grid_to_world(grid_pos)


## Who is beside the cart, and what follows from it.
func _look_around() -> void:
	var there := {}
	for u in world.units:
		if not u.dead and not u.def.is_animal and u.owner_id != World.WILD and u.grid_pos.distance_to(grid_pos) <= NEAR:
			there[u.owner_id] = true
	var held := there.erase(owner_id)
	grip = 0.0 if held or there.is_empty() else grip + LOOK
	if grip >= TAKE:
		_change_hands(there.keys()[0])
		held = true
		there.clear()
	rolling = held and there.is_empty() and not arrived and not waits
	if rolling:
		_find_way()
	_lead_guards()
	for u in _of(hunters, World.ENEMY):
		u.guard_post = grid_pos
	queue_redraw()


func _change_hands(side: int) -> void:
	owner_id = side
	grip = 0.0
	waits = false
	path.clear()
	guards.clear()
	if side == World.ENEMY:  # those who have taken it bring it home
		for u in world.units:
			if u.owner_id == side and not u.dead and u.grid_pos.distance_to(grid_pos) <= NEAR:
				u.ai_mode = "escort"
				guards.append(u.uid)
	world.quest.on_cart_taken(self)


## The next piece of the way. A palisade across the road stops the cart, and its guards break it.
func _find_way() -> void:
	var way: Array = ways.get(owner_id, [])
	while not way.is_empty() and grid_pos.distance_to(way[0]) < HERE:
		way.pop_front()
		path.clear()
	if way.is_empty():
		_way_on = false
		if ways.has(owner_id):
			arrived = true
			rolling = false
			world.quest.on_cart_home(self)
		return
	if not path.is_empty():
		return
	var who := GridPathfinder.Who.STORMER if world.pathfinder.has_foreign_walls(owner_id) else GridPathfinder.Who.PERSON
	path = world.pathfinder.find_path(grid_pos, way[0], who, owner_id)
	_way_on = not path.is_empty()
	var wall: Wall = world.walls.get(world.pathfinder.wall_ahead)
	if wall != null and grid_pos.distance_to(Iso.cell_center(world.pathfinder.wall_ahead)) < NEAR:
		_way_on = false
		path.clear()
		for u in _of(guards, owner_id):
			u.attack(wall, true)


func _roll(delta: float) -> void:
	var left := SPEED * delta
	while left > 0.0 and not path.is_empty():
		var to := path[0]
		var d := grid_pos.distance_to(to)
		var step := (to - grid_pos).limit_length(left)
		_lean = lerpf(_lean, signf(step.x - step.y) if absf(step.x - step.y) > 0.3 * step.length() else 0.0, minf(1.0, step.length() * 0.5))
		_rolled += step.length()
		grid_pos += step
		left -= d
		if left >= 0.0:
			path.remove_at(0)


func _of(people: Array[int], side: int) -> Array:
	return people.map(world.find_thing).filter(func(u): return World.alive(u) and u.owner_id == side)


## They walk around the cart and fight whoever comes near, see EnemyDirector.
func _lead_guards() -> void:
	var people := _of(guards, owner_id) if owner_id == World.ENEMY else []
	for i in people.size():
		people[i].guard_post = grid_pos + Vector2.from_angle(TAU * i / people.size() + 0.4) * BESIDE


# --- presentation ---------------------------------------------------------------------------------

func _process(_delta: float) -> void:
	if world.paused:
		return
	position = _last_place.lerp(_place, world.step_fraction())
	if absf(_lean) > 0.35 and _sprite.flip_h != (_lean > 0.0):
		Library.mirror(_sprite)
	_sprite.position.y = -absf(sin(_rolled * 5.0)) * 1.6


## A ring in the colour of its side; a second one closes while somebody takes it over.
func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_arc(Vector2.ZERO, 96.0, 0.0, TAU, 56, Color(World.colour_of(owner_id), 0.8), 3.0, true)
	if grip > 0.0:
		draw_arc(Vector2.ZERO, 106.0, -PI / 2.0, -PI / 2.0 + TAU * grip / TAKE, 56, Hud.LINEN, 6.0, true)
	draw_set_transform(Vector2.ZERO)
