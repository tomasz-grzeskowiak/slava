class_name Arrow
extends Node2D
## An arrow, a javelin or the flame of a witch in flight. It follows its target and hits when it arrives; if the
## target dies first, the arrow just falls. Moved by World.tick().

const SPEED := 10.0  # cells per second
const ARC := 5.0     # height of the flight curve in pixels, per cell of distance
const SIZES := {"arrow": Vector2(6.4, 48.0), "throw": Vector2(8.1, 100.4)}  # as drawn in the hand
const WISP := "wisp"
const HIT_HEIGHT := 56.0  # chest of a standing person

var grid_pos := Vector2.ZERO
var target: Node2D
var picture := "arrow"  # a layer of the motion library, or WISP
var damage := 0
var shooter: Node2D
var slow_share := 0.0  # a raven's arrow slows down whoever it hits
var slow_time := 0.0
var done := false
var _start := Vector2.ZERO
var _total := 1.0
var _muzzle := Vector2.ZERO
var _goal := Vector2.ZERO


## `muzzle` is where it leaves the bow or the glove, in pixels from the shooter's feet.
func setup(from: Vector2, foe: Node2D, amount: int, by: Node2D, muzzle := Vector2(0.0, -HIT_HEIGHT)) -> void:
	grid_pos = from
	_start = from
	target = foe
	damage = amount
	shooter = by
	_muzzle = muzzle
	_goal = World.target_point(foe)
	_total = maxf(0.3, from.distance_to(_goal))


func _ready() -> void:
	z_index = 5
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_update_position()


## The arrow has reached its target.
func hit() -> void:
	if slow_time > 0.0 and target is Unit:
		(target as Unit).slow_down(slow_share, slow_time)
	target.world.sounded.emit(&"arrow", position)
	target.take_damage(damage, shooter if World.alive(shooter) else null)


## Returns true when the arrow reached its target this step.
func tick(delta: float) -> bool:
	if done:
		return false
	if not World.alive(target):
		done = true
		return false
	_goal = World.target_point(target)
	var d := grid_pos.distance_to(_goal)
	var step := SPEED * delta
	if d <= step:
		grid_pos = _goal
		done = true
		_update_position()
		return true
	grid_pos += (_goal - grid_pos) / d * step
	_update_position()
	return false


func _update_position() -> void:
	position = Iso.grid_to_world(grid_pos)
	queue_redraw()


func _draw() -> void:
	if done:
		return
	var t := clampf(1.0 - grid_pos.distance_to(_goal) / _total, 0.0, 1.0)
	var height := ARC * _total
	var end := Vector2(0.0, -HIT_HEIGHT)
	var tip := _muzzle.lerp(end, t) + Vector2(0.0, -sin(t * PI) * height)
	var ground := Iso.grid_to_world(_goal) - Iso.grid_to_world(_start)
	var heading := ground + end - _muzzle + Vector2(0.0, -cos(t * PI) * PI * height)
	draw_set_transform(tip, heading.angle() + PI / 2.0)
	if picture == WISP:
		_draw_wisp(t * _total)
		return
	var size: Vector2 = SIZES[picture]
	draw_texture_rect_region(MotionLibrary.atlas(), Rect2(-size.x * 0.5, 0.0, size.x, size.y), MotionLibrary.region(picture))


## A small violet flame with a tail, outlined in ink. It flickers as it flies.
func _draw_wisp(flown: float) -> void:
	var sway := 3.0 * sin(flown * 9.0)
	for layer: Array in [[1.35, Color(0.17, 0.11, 0.1)], [1.0, Color(0.55, 0.28, 0.74)], [0.55, Color(0.86, 0.68, 0.98)]]:
		var wide: float = layer[0]
		draw_colored_polygon(PackedVector2Array([Vector2(0.0, -8.0 * wide), Vector2(6.5 * wide, 1.0), Vector2(3.0 * wide, 9.0 * wide),
				Vector2(sway, 24.0 * wide), Vector2(-3.0 * wide, 9.0 * wide), Vector2(-6.5 * wide, 1.0)]), layer[1])
