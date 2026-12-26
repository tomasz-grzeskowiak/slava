class_name WalkingCompanion
extends Companion
## A wolf or a sheepdog: trots at the heel of its person, runs to catch up, and bites enemies
## who come near them. While the person stands in a watchtower, it waits at the foot of it.
## A wild one strolls around the place where it lives.

enum State { WAITING, FOLLOWING, CHASING, BITING }

const START_FROM := 0.75    # cells; it gets up when its place is this far away
const STOP_AT := 0.2
const CATCH_UP := 1.6       # cells per second more for every cell it is behind
const BITE_FROM := 0.8      # cells between the middles of the two bodies
const POUNCE_FROM := 2.0
const BITE_SLACK := 0.7     # the victim may step back this far and still be bitten
const LEASH := 2.5          # it gives up a chase this far beyond its reach
const LONGEST_WAY := 2.5    # and does not start one when the way is this much longer than its reach
const RUN_FROM := 2.3       # cells per second; slower, it trots
const TROT_STRETCH := 1.15
const STROLL := 2.5         # cells; how far a wild one wanders from its lair
const RADIUS := 26.0
const REPATH := 0.5

var state := State.WAITING
var facing := Vector2.DOWN
var pace := 0.0
var walked := 0.0
var path := PackedVector2Array()
var _moving := false
var _repath := 0.0
var _clip := ""             # the attack, while biting
var _clip_time := 0.0
var _bitten := false
var _lair := Vector2.ZERO
var _goal := Vector2.INF    # where a wild one strolls to
# Drawn between the last two steps of the simulation, like units.
var _place := Vector2.ZERO
var _last_place := Vector2.ZERO
var _last_walked := 0.0
var _drawn_walk := 0.0
var _figure := AnimalFigure.new()
var _still := 0.0           # seconds since the last step
var _pause := 4.0


func _make_picture() -> void:
	add_child(Shadow.make(52.0))
	add_child(_figure)
	_figure.dress(def.skin)
	_figure.look_towards(facing, 0.0, true)
	_figure.show_at("Idle", 0.0)
	_lair = grid_pos
	_place = Iso.grid_to_world(grid_pos)
	_last_place = _place
	position = _place
	_pause = world.rng.randf_range(1.0, 8.0)


func join(person: Unit) -> void:
	super.join(person)
	state = State.FOLLOWING
	_moving = true


## Stays where it is.
func leave(spot: Vector2) -> void:
	super.leave(spot)
	state = State.WAITING
	_moving = false
	_lair = grid_pos
	path.clear()


func make_room(spot: Vector2) -> void:
	grid_pos = spot
	super.make_room(spot)


func rest() -> void:
	state = State.FOLLOWING if master != null else State.WAITING
	_moving = false
	path.clear()


func is_waiting() -> bool:
	return state == State.WAITING


# --- simulation --------------------------------------------------------------------

func tick(delta: float) -> void:
	_last_place = _place
	_last_walked = walked
	_rest -= delta
	_repath -= delta
	match state:
		State.WAITING:
			if is_wild():
				_stroll(delta)
		State.FOLLOWING:
			_follow(delta)
			_think -= delta
			if _rest <= 0.0 and _think <= 0.0:
				_think = THINK
				_look_for_prey()
		State.CHASING:
			_chase(delta)
		State.BITING:
			_tick_bite(delta)
	_place = Iso.grid_to_world(grid_pos)
	position = _place


## The place at the heel of its person, or at the foot of the watchtower.
func _heel() -> Vector2:
	if master.post != null:
		return master.post.door_point()
	return master.grid_pos - master.facing * 0.55 + master.facing.orthogonal() * 0.5


func _follow(delta: float) -> void:
	var goal := _heel()
	var d := grid_pos.distance_to(goal)
	if not _moving:
		# Beside a person who stands still any place will do.
		var beside := not master.is_walking() and master.post == null and grid_pos.distance_to(master.grid_pos) < 1.2
		_moving = d > START_FROM and not beside
		return
	var hurry := (master.pace if master.is_walking() else 0.0) + d * CATCH_UP
	if _go(goal, clampf(hurry, 0.8, def.speed), delta) or d < STOP_AT:
		_moving = master.is_walking()


func _look_for_prey() -> void:
	var foe := world.nearest_enemy(master, def.reach)
	if foe == null:
		return
	if not world.pathfinder.line_clear(grid_pos, foe.grid_pos, 0.3, owner_id):
		if not world.may_search():
			return
		var way := world.pathfinder.find_path(grid_pos, foe.grid_pos, GridPathfinder.Who.ANIMAL, owner_id)
		var length := 0.0
		var from := grid_pos
		for p in way:
			length += from.distance_to(p)
			from = p
		if way.is_empty() or length > def.reach * LONGEST_WAY:
			_think = 1.0  # behind a wall
			return
	_target = foe
	state = State.CHASING


func _chase(delta: float) -> void:
	if not World.alive(_target) or _target.post != null or grid_pos.distance_to(master.grid_pos) > def.reach + LEASH:
		_end_chase()
		return
	var d := grid_pos.distance_to(_target.grid_pos)
	var leaps := AnimalLibrary.has_clip(_figure.species, "Attack_Pounce")
	if _rest <= 0.0 and (d <= BITE_FROM or (leaps and d <= POUNCE_FROM and d > BITE_FROM * 1.4 and world.pathfinder.line_clear(grid_pos, _target.grid_pos, 0.3, owner_id))):
		state = State.BITING
		_clip = "Attack_Bite" if d <= BITE_FROM * 1.4 else "Attack_Pounce"
		_clip_time = 0.0
		_bitten = false
		_moving = false
		_face(_target.grid_pos)
	elif d > BITE_FROM * 0.9:
		_moving = true
		_go(_target.grid_pos, def.speed, delta)
	else:
		_moving = false
		_face(_target.grid_pos)


func _end_chase() -> void:
	_target = null
	state = State.FOLLOWING
	_moving = true


## A bite on the spot or a leap at the victim.
func _tick_bite(delta: float) -> void:
	_clip_time += delta
	var leap := _clip == "Attack_Pounce"
	var strikes := AnimalLibrary.event_time(_figure.species, _clip, "strike" if leap else "bite")
	if World.alive(_target) and not _bitten:
		_face(_target.grid_pos)
		if leap and _clip_time >= AnimalLibrary.event_time(_figure.species, _clip, "leap"):
			var way := _target.grid_pos - grid_pos
			var missing := maxf(0.0, way.length() - BITE_FROM * 0.7)
			grid_pos += way.normalized() * missing * clampf(delta / maxf(delta, strikes - _clip_time + delta), 0.0, 1.0)
		if _clip_time >= strikes:
			_bitten = true
			if grid_pos.distance_to(_target.grid_pos) <= BITE_FROM + BITE_SLACK:
				_bite()
	if _clip_time >= AnimalLibrary.length(_figure.species, _clip):
		state = State.CHASING


## A shepherd calls: listens for a moment.
func stand_still(seconds: float) -> void:
	_goal = Vector2.INF
	_moving = false
	_pause = maxf(_pause, seconds)


## Now and then a wild animal goes to another place nearby.
func _stroll(delta: float) -> void:
	if _goal != Vector2.INF:
		if _go(_goal, 1.0, delta) or path.is_empty():
			_goal = Vector2.INF
			_moving = false
		return
	_pause -= delta
	if _pause > 0.0:
		return
	_pause = world.rng.randf_range(8.0, 20.0)
	var spot := _lair + Vector2.from_angle(world.rng.randf() * TAU) * STROLL * sqrt(world.rng.randf())
	if world.pathfinder.line_clear(grid_pos, spot):
		_goal = spot
		_moving = true


func _face(point: Vector2) -> void:
	if grid_pos.distance_squared_to(point) > 0.0001:
		facing = grid_pos.direction_to(point)


## One step towards a goal, straight or around obstacles. Returns true on arrival.
func _go(goal: Vector2, speed: float, delta: float) -> bool:
	if world.pathfinder.line_clear(grid_pos, goal, 0.2, owner_id):
		path = PackedVector2Array([goal])
	elif (path.is_empty() or _repath <= 0.0) and world.may_search():
		_repath = REPATH
		path = world.pathfinder.find_path(grid_pos, goal, GridPathfinder.Who.ANIMAL, owner_id)
	pace = speed * world.speed_factor(Iso.cell_of(grid_pos), false)
	var left := pace * delta
	while left > 0.0 and not path.is_empty():
		var d := grid_pos.distance_to(path[0])
		_face(path[0])
		var step := minf(d, left)
		grid_pos += facing * step
		walked += step
		left -= step
		if d <= step + 0.0001:
			path.remove_at(0)
	return grid_pos.distance_to(goal) < 0.05


# --- presentation --------------------------------------------------------------------

func _process(delta: float) -> void:
	if world.paused:
		return
	var between := world.step_fraction()
	position = _last_place.lerp(_place, between)
	animate(delta, lerpf(_last_walked, walked, between))


func animate(delta: float, now := walked) -> void:
	_figure.look_towards(facing, delta)
	var stepped := (now - _drawn_walk) * AnimalFigure.CELL_LENGTH
	_drawn_walk = now
	_still = 0.0 if stepped > 0.0 else _still + delta
	if state == State.BITING:
		_figure.show_at(_clip, _clip_time)
	elif _still < 0.12:
		if pace >= RUN_FROM:
			_figure.step("Run", stepped)
		else:
			_figure.step("Trot", stepped, TROT_STRETCH)
	else:
		_idle(delta)
	queue_redraw()


## Stands for a while, then sits down. A wild wolf howls from time to time, a dog barks or
## wags its tail.
func _idle(delta: float) -> void:
	var once: Array = ["Howl", "Bark", "Tail_Wag", "Idle_Look"].filter(func(c): return AnimalLibrary.has_clip(_figure.species, c))
	if _figure.clip in once and not _figure.is_over():
		_figure.play(_figure.clip, delta)
		return
	if state == State.CHASING or _still < 2.5:
		_figure.play("Idle", delta)
		return
	if _figure.clip != "Sit":
		_figure.show_at("Sit", 0.0)
	elif not _figure.is_over() or randf() > delta / 14.0:
		_figure.play("Sit", delta)
	else:
		_figure.show_at(once[randi() % once.size()], 0.0)


func _draw() -> void:
	if state == State.WAITING:
		_draw_ring(RADIUS)


func pick_rect() -> Rect2:
	return Rect2(position + Vector2(-32.0, -46.0), Vector2(64.0, 54.0))
