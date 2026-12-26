class_name CowBrain
extends RefCounted
## What a cow decides: find grass, graze until the udder is full, walk to the
## barn, give milk, repeat. The cow node (or a test double) is the `body` and
## must provide:
##   find_grass() -> Vector2i          best free grass cell or GrassField.NONE
##   walk_to(point: Vector2) -> bool   start walking (grid space), false if no path
##   is_walking() -> bool
##   grid_cell() -> Vector2i
##   graze(cell: Vector2i, want: float) -> float   grass really eaten
##   stop_grazing()                    free the reserved cell
##   barn_door() -> Vector2            grid point in front of the barn
##   distance_to(point: Vector2) -> float
##   deliver_milk(amount: int)

enum State { IDLE, TO_PASTURE, GRAZING, TO_BARN, DELIVERING, FLEEING }

var state := State.IDLE
var milk := 0.0
var target := GrassField.NONE
var appetite := 1.0  # cows under the care of a shepherd eat faster
var richness := 1.0  # and with a head shepherd they give more milk from the same grass
var config: EconomyConfig
var _timer := 0.0
var _body: Object


func _init(body: Object, economy: EconomyConfig) -> void:
	_body = body
	config = economy


func tick(delta: float) -> void:
	match state:
		State.IDLE:
			_timer -= delta
			if _timer > 0.0:
				return
			if _udder_full():
				_go_home()
				return
			target = _body.find_grass()
			if target == GrassField.NONE:
				_timer = 2.0  # nothing to eat nearby, look again later
				if milk >= 1.0:
					_go_home()
				return
			if _body.walk_to(Iso.cell_center(target)):
				state = State.TO_PASTURE
			else:
				_body.stop_grazing()
				target = GrassField.NONE
				_timer = 1.0
		State.TO_PASTURE:
			if _body.is_walking():
				return
			if _body.grid_cell() == target:
				state = State.GRAZING
			else:
				_rest(0.5)
		State.GRAZING:
			var want := config.graze_rate * appetite * delta
			var eaten: float = _body.graze(target, want)
			milk = minf(config.udder_capacity, milk + eaten * config.milk_per_grass * richness)
			if _udder_full():
				_go_home()
			elif eaten < want * 0.5:
				_rest(0.0)  # this cell is eaten out, pick another one
		State.TO_BARN:
			if _body.is_walking():
				return
			if _body.distance_to(_body.barn_door()) < 0.9:
				state = State.DELIVERING
				_timer = config.deliver_time
			elif not _body.walk_to(_body.barn_door()):
				_rest(2.0)
		State.FLEEING:
			if not _body.is_walking():
				_rest(2.5)
		State.DELIVERING:
			_timer -= delta
			if _timer <= 0.0:
				var whole := floori(milk + 0.001)
				if whole > 0:
					_body.deliver_milk(whole)
				milk = maxf(0.0, milk - whole)
				_rest(1.0)


## Hit by an enemy: run to the barn, then go back to grazing.
func flee() -> void:
	_body.stop_grazing()
	target = GrassField.NONE
	if _body.walk_to(_body.barn_door()):
		state = State.FLEEING
	else:
		_rest(1.0)


## Player order: walk somewhere and start the cycle again from there.
func interrupt() -> void:
	_body.stop_grazing()
	target = GrassField.NONE
	state = State.IDLE
	_timer = 0.5


## Stands where it is for some seconds.
func wait(seconds: float) -> void:
	_rest(seconds)


## Float sums of small bites can end a hair below capacity.
func _udder_full() -> bool:
	return milk >= config.udder_capacity - 0.001


func _go_home() -> void:
	_body.stop_grazing()
	target = GrassField.NONE
	if _body.walk_to(_body.barn_door()):
		state = State.TO_BARN
	else:
		_rest(2.0)


func _rest(seconds: float) -> void:
	_body.stop_grazing()
	target = GrassField.NONE
	state = State.IDLE
	_timer = seconds


func state_key() -> String:
	match state:
		State.TO_PASTURE:
			return "COW_TO_PASTURE"
		State.GRAZING:
			return "COW_GRAZING"
		State.TO_BARN:
			return "COW_TO_BARN"
		State.DELIVERING:
			return "COW_DELIVERING"
		State.FLEEING:
			return "COW_FLEEING"
	return "COW_IDLE"
