class_name FlyingCompanion
extends Companion
## A falcon: sits on the shoulder of its person, lets them see farther, flies at an enemy,
## strikes and comes back.

enum State { WAITING, COMING, READY, STRIKING, RETURNING, LANDING }

const CHEST := Vector2(0.0, -56.0)  # where it strikes, in pixels from the target's feet
const ARC := 34.0
const FLAP_CLIP := "Falcon_Release"  # the bird beats its wings in this clip of the library
const FLAP_FROM := 17
const FLAP_FRAMES := 6
const WAITING_SIZE := Vector2(24.0, 29.0)

var state := State.WAITING
var _spot := Vector2.ZERO     # where it lands without a person
var _offset := Vector2.ZERO   # of the bird from its ground point, in pixels
var _from := Vector2.ZERO     # the same at the start of this flight
var _whole := 1.0             # length of this flight in cells
var _beat := 0.0
var _shadow: Sprite2D
var _flying := PersonFigure.new()


func _make_picture() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_shadow = Shadow.make(26.0)
	add_child(_shadow)
	_flying.show_only = PersonFigure.Show.BIRD
	_flying.scale = Vector2.ONE * PersonView.FIGURE_SCALE * PersonFigure.BIRD_SIZE
	_flying.dress("drwal_m", "")  # any outfit has the bird; only the bird is drawn
	add_child(_flying)
	_show()


func join(person: Unit) -> void:
	super.join(person)
	_take_off(State.COMING, person.grid_pos)


## Sits down on the ground.
func leave(spot: Vector2) -> void:
	_spot = spot
	if state == State.READY:
		grid_pos = master.grid_pos
		_offset = master.body_point(master.view.shoulder())
	super.leave(spot)
	_take_off(State.LANDING, spot)


## Nobody stays in the air.
func rest() -> void:
	state = State.READY if master != null else State.WAITING
	_show()


func is_waiting() -> bool:
	return state == State.WAITING


func is_perched() -> bool:
	return state == State.READY


# --- simulation --------------------------------------------------------------------

func tick(delta: float) -> void:
	_rest -= delta
	_beat += delta * MotionLibrary.fps(FLAP_CLIP)
	match state:
		State.READY:
			grid_pos = master.grid_pos
			_think -= delta
			if _rest <= 0.0 and _think <= 0.0:
				_think = THINK
				_look_for_prey()
		State.STRIKING:
			if not World.alive(_target):
				_take_off(State.RETURNING, master.grid_pos)
			elif _fly(_target.grid_pos, CHEST, delta):
				_bite()
				_take_off(State.RETURNING, master.grid_pos)
		State.COMING, State.RETURNING:
			if _fly(master.grid_pos, master.body_point(master.view.shoulder()), delta):
				state = State.READY
		State.LANDING:
			if _fly(_spot, Vector2.ZERO, delta):
				state = State.WAITING
	_show()


func _look_for_prey() -> void:
	var foe := world.nearest_enemy(master, def.reach)
	if foe != null:
		_target = foe
		_offset = master.body_point(master.view.shoulder())
		_take_off(State.STRIKING, foe.grid_pos)


func _take_off(new_state: State, goal: Vector2) -> void:
	state = new_state
	_from = _offset
	_whole = maxf(0.3, grid_pos.distance_to(goal))


## One step of a flight. Returns true on arrival.
func _fly(goal: Vector2, height: Vector2, delta: float) -> bool:
	var way := goal - grid_pos
	var step := def.speed * delta
	if way.length() <= step:
		grid_pos = goal
		_offset = height
		return true
	grid_pos += way.normalized() * step
	var t := clampf(1.0 - (way.length() - step) / _whole, 0.0, 1.0)
	_offset = _from.lerp(height, t) + Vector2(0.0, -sin(t * PI) * ARC)
	_flying.show_pose(FLAP_CLIP, MotionLibrary.direction_of(way), FLAP_FROM + fposmod(_beat, FLAP_FRAMES))
	return false


# --- presentation --------------------------------------------------------------------

func _show() -> void:
	var in_air := state not in [State.WAITING, State.READY]
	visible = state != State.READY  # on the shoulder it is drawn with the person
	_flying.visible = in_air
	z_index = 5 if in_air else 0
	position = Iso.grid_to_world(grid_pos)
	_flying.position = _offset - _flying.bird_place() * _flying.scale
	queue_redraw()


func _draw() -> void:
	if state != State.WAITING:
		return
	_draw_ring(20.0)
	var place := Rect2(-WAITING_SIZE.x * 0.5, 3.0 - WAITING_SIZE.y, WAITING_SIZE.x, WAITING_SIZE.y)
	draw_texture_rect_region(MotionLibrary.atlas(), place, MotionLibrary.region(def.id))
