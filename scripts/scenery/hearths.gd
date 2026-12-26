class_name Hearths
extends Node2D
## Smoke over the houses where people live, and fire on the roofs of houses that are badly damaged.
## Everything is worked out from the clock, so nothing has to be remembered.

const PUFF := preload("res://assets/effects/puff.png")    # silhouette | puff
const FLAME := preload("res://assets/effects/flame.png")  # eight moments side by side
const MOMENTS := 8
const INK := Color(0.2, 0.14, 0.12)
const SMOKE := Color(0.93, 0.91, 0.87)
const SOOT := Color(0.32, 0.28, 0.27)
const RISE := 5.5       # seconds that a puff lives
const PUFFS := 6
const BURNS := 0.5      # a house with less than this part of its health burns
const NO_HEARTH := [&"barn", &"apiary"]

var _world: World
var _time := 40.0
var _smokes := true  # a plain picture shows only the fires


func setup(world: World) -> void:
	_world = world
	z_index = 8
	_smokes = Scenery.is_rich()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


static func burns(b: Building) -> bool:
	return b.constructed and not b.dead and not b.def.decor and (not b is Wall or (b as Wall).is_gate()) and b.hp < b.def.max_hp * BURNS


func _draw() -> void:
	var camera := get_viewport().get_camera_2d() as RtsCamera
	if camera == null:
		return
	var seen := camera.visible_rect().grow(250.0)
	for b in _world.buildings:
		if not b.constructed or b.dead or not seen.has_point(b.position) or not Scenery.in_sight(_world, b):
			continue
		var roof := b.roof_points()
		if burns(b):
			_fire(b, roof)
		elif _smokes and not roof.is_empty() and not b.def.id in NO_HEARTH:
			_smoke(b.position + roof[0].lerp(roof[1], 0.34) + Vector2(0.0, 5.0), b.uid, SMOKE, 1.0, 0.62)


## A row of puffs that grow and drift away with the wind.
func _smoke(from: Vector2, number: int, colour: Color, size: float, strength: float) -> void:
	var puffs := []
	for i in PUFFS:
		var age := fposmod(_time / RISE + float(i) / PUFFS + number * 0.37, 1.0)
		var sway := sin(_time * 0.8 + i * 2.1 + number) * 7.0 * age
		var at := from + Vector2(-58.0 * age * age - 14.0 * age + sway, -104.0 * age) * size
		var round_one := (6.0 + 13.5 * sqrt(age)) * size
		puffs.append([at, round_one, smoothstep(0.0, 0.12, age) * (1.0 - smoothstep(0.45, 1.0, age)) * strength])
	for p: Array in puffs:
		puff(self, p[0], p[1] + 1.4, Color(INK, p[2] * 0.36), true)
	for p: Array in puffs:
		puff(self, p[0], p[1], Color(colour, p[2]))


## A ready picture: hundreds of circles in every frame would be slow.
static func puff(on: CanvasItem, at: Vector2, size: float, colour: Color, line := false) -> void:
	var side := size * 2.8
	on.draw_texture_rect_region(PUFF, Rect2(at - Vector2.ONE * side * 0.5, Vector2.ONE * side), Rect2(0.0 if line else 64.0, 0.0, 64.0, 64.0), colour)


## The less is left of the house, the more it burns.
func _fire(b: Building, roof: PackedVector2Array) -> void:
	var bad := 1.0 - b.hp / (b.def.max_hp * BURNS)
	var count := 2 + int(bad * 3.9)
	var spots := []
	for i in count:
		var u := fposmod(0.21 + b.uid * 0.13 + i * 0.382, 1.0)
		var v := fposmod(0.15 + b.uid * 0.29 + i * 0.27, 0.7)
		if roof.is_empty():  # a tower or a gate
			var frame := b.pick_rect()
			spots.append(Vector2(lerpf(frame.position.x, frame.end.x, 0.25 + 0.5 * u), lerpf(frame.position.y, frame.end.y, 0.12 + 0.6 * v)))
		else:
			spots.append(b.position + roof[0].lerp(roof[1], 0.08 + 0.84 * u).lerp(roof[3].lerp(roof[2], 0.08 + 0.84 * u), v))
	spots.sort_custom(func(a: Vector2, c: Vector2) -> bool: return a.y < c.y)
	_smoke(spots[0] + Vector2(0.0, -14.0), b.uid, SOOT, 1.25 + 0.5 * bad, 0.72)
	for i in spots.size():
		_flame(spots[i], (17.0 + 13.0 * bad) * (0.8 + 0.4 * fposmod(i * 0.61 + b.uid * 0.3, 1.0)), b.uid + i * 3.1)


func _flame(at: Vector2, size: float, seed_of: float) -> void:
	var moment := int(_time * 11.0 + seed_of * 5.0) % MOMENTS
	var wide := size * 1.75
	var tall := wide * 1.6
	draw_texture_rect_region(FLAME, Rect2(at - Vector2(wide * 0.5, tall * 0.96), Vector2(wide, tall)), Rect2(moment * 40.0, 0.0, 40.0, 64.0))
