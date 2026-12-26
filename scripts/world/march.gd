class_name March
extends RefCounted
## People who were sent to attack something far away, or to a far place, arrive together. Those in front slow down
## until the others are near, so an army does not reach the camp one by one. It ends for each
## of them close to the target, when they are hit, or with their next order.

const NEAR := 10.0      # cells to the target where everybody walks at their own pace again
const TOGETHER := 2.5   # so far ahead of the last one is fine
const SLOWEST := 0.45   # nobody stops altogether
const LOOK_GAP := 0.3   # seconds

var _world: World
var _people: Array
var _target: Node2D     # null on the way to a place
var _place := Vector2.ZERO
var _to_place := false
var _last := 0.0        # how far the last one still has to go
var _next_look := 0.0


func _init(world: World = null, people: Array = [], target: Node2D = null, place := Vector2.ZERO) -> void:
	_world = world
	_people = people
	_target = target
	_place = place
	_to_place = target == null


## What part of their own speed a person walks at now.
func pace_of(u: Unit) -> float:
	if not _to_place and not World.alive(_target):
		u.march = null
		return 1.0
	if _world.time >= _next_look:
		_next_look = _world.time + LOOK_GAP
		_people = _people.filter(func(p): return World.alive(p) and p.march == self)
		_last = 0.0
		for p: Unit in _people:
			_last = maxf(_last, _left_for(p))
	var left := _left_for(u)
	if left < NEAR:
		u.march = null
		return 1.0
	return clampf(1.0 - (_last - left - TOGETHER) / 8.0, SLOWEST, 1.0)


func _left_for(u: Unit) -> float:
	return u.grid_pos.distance_to(_place) if _to_place else _world.gap(u, _target)
