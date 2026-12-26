class_name Wildlife
extends Node2D
## Birds that fly over the land, butterflies over the flowers and bees around the hives. By day only.
## Drawn with a line of ink like everything else.

const INK := Color(0.2, 0.14, 0.12)
## kind: how many fly together, size, body, wings, tips of the wings, beak and legs
const BIRDS := {
	"stork": [Vector2i(1, 3), 1.25, Color(0.97, 0.95, 0.90), Color(0.97, 0.95, 0.90), Color(0.2, 0.17, 0.18), Color(0.84, 0.32, 0.18)],
	"crow": [Vector2i(4, 9), 0.75, Color(0.25, 0.23, 0.28), Color(0.30, 0.28, 0.33), Color(0.2, 0.18, 0.22), Color(0.3, 0.26, 0.24)],
	"gull": [Vector2i(3, 6), 0.85, Color(0.98, 0.97, 0.94), Color(0.85, 0.87, 0.89), Color(0.32, 0.32, 0.36), Color(0.93, 0.70, 0.26)],
	"crane": [Vector2i(5, 7), 1.05, Color(0.68, 0.71, 0.76), Color(0.60, 0.64, 0.70), Color(0.25, 0.25, 0.30), Color(0.5, 0.42, 0.36)],
}
const HIGH := 240.0
const FIRST := 6.0
const PAUSE := Vector2(24.0, 60.0)  # seconds between two flocks
const BUTTERFLIES := 7
const BEES := 7

var _world: World
var _sky: Daylight
var _dice := RandomNumberGenerator.new()
var _time := 0.0
var _kind := ""
var _wait := FIRST
var _flock: Array[Dictionary] = []
var _way := Vector2.ZERO
var _butterflies: Array[Dictionary] = []
var _petals: Array[Color] = []


func setup(world: World, sky: Daylight) -> void:
	_world = world
	_sky = sky
	_kind = String(world.terrain.look["birds"])
	z_index = 32
	if world.terrain.look["falling"] != "snow":
		_petals.assign((world.terrain.look["petal"] as Array).map(func(c): return Color(c)))


func _process(delta: float) -> void:
	_time += delta
	var camera := get_viewport().get_camera_2d() as RtsCamera
	if camera == null:
		return
	var seen := camera.visible_rect()
	var day := _sky.lamps < 0.5
	if BIRDS.has(_kind):
		_fly(delta, seen, day)
	if not _petals.is_empty():
		_flutter(delta, seen, day)
	queue_redraw()


func _fly(delta: float, seen: Rect2, day: bool) -> void:
	if _flock.is_empty():
		_wait -= delta
		if _wait <= 0.0 and day:
			set_out(seen)
		return
	for bird in _flock:
		bird["at"] += _way * delta
	var left := seen.grow(1200.0)
	if _flock.all(func(b): return not left.has_point(b["at"])):
		_flock.clear()
		_wait = _dice.randf_range(PAUSE.x, PAUSE.y)


## A flock crosses the picture from one side to the other.
func set_out(seen: Rect2) -> void:
	var from_left := _dice.randf() < 0.5
	_way = Vector2(_dice.randf_range(130.0, 170.0) * (1.0 if from_left else -1.0), _dice.randf_range(-34.0, 34.0))
	var start := Vector2(seen.position.x - 160.0 if from_left else seen.end.x + 160.0, seen.position.y + seen.size.y * _dice.randf_range(0.25, 0.9))
	var many: Vector2i = BIRDS[_kind][0]
	for i in _dice.randi_range(many.x, many.y):
		var place := Vector2(-52.0 * ceili(i / 2.0) * signf(_way.x), 34.0 * ceili(i / 2.0) * (1.0 if i % 2 == 1 else -1.0))  # a wedge
		if _kind != "crane":
			place += Vector2(_dice.randf_range(-40.0, 40.0), _dice.randf_range(-30.0, 30.0))
		_flock.append({"at": start + place, "phase": _dice.randf() * TAU, "high": HIGH + _dice.randf_range(-20.0, 20.0)})


func _flutter(delta: float, seen: Rect2, day: bool) -> void:
	for fly in _butterflies.duplicate():
		fly["age"] += delta
		var goal: Vector2 = fly["home"] + Vector2(sin(fly["age"] * 0.7 + fly["seed"]) * 90.0, sin(fly["age"] * 0.53 + fly["seed"] * 2.0) * 44.0)
		fly["at"] = (fly["at"] as Vector2).lerp(goal, minf(1.0, delta * 1.4))
		if not day or not seen.grow(260.0).has_point(fly["at"]) or fly["age"] > fly["life"]:
			_butterflies.erase(fly)
	if not day or _butterflies.size() >= BUTTERFLIES or _world.flower_meadow.is_empty():
		return
	for attempt in 6:  # somewhere on the screen where flowers are
		var c: Vector2i = _world.flower_meadow[_dice.randi_range(0, _world.flower_meadow.size() - 1)]
		var at := Iso.grid_to_world(Iso.cell_center(c))
		if seen.grow(120.0).has_point(at) and _world.grass.in_bloom(c) and (_world.fog == null or _world.fog.sees(c)):
			_butterflies.append({"home": at, "at": at, "age": 0.0, "seed": _dice.randf() * 50.0, "life": _dice.randf_range(14.0, 40.0), "colour": _petals[_dice.randi_range(0, 2)].lightened(0.1)})
			return


func _draw() -> void:
	for fly in _butterflies:
		_draw_butterfly(fly)
	if _sky.lamps < 0.5 and not _petals.is_empty():
		_draw_bees()
	for bird in _flock:  # shadows first, on the ground
		draw_set_transform(bird["at"], 0.0, Vector2(1.0, 0.5))
		draw_circle(Vector2.ZERO, 13.0, Color(Shades.COLOUR, 0.16))
	for bird in _flock:
		_draw_bird(bird)
	draw_set_transform(Vector2.ZERO)


## Seen from above and a little from the side: one wing towards us, one away from us.
func _draw_bird(bird: Dictionary) -> void:
	var look: Array = BIRDS[_kind]
	var size: float = look[1]
	var beat: float = _time * (4.2 if _kind != "crow" else 7.0) + bird["phase"]
	var gliding := smoothstep(-0.2, 0.5, sin(_time * 0.45 + bird["phase"]))  # it rests its wings now and then
	var flap := sin(beat) * (1.0 - 0.85 * gliding)
	draw_set_transform(bird["at"] - Vector2(0.0, bird["high"] + flap * 3.0), 0.0, Vector2(size * signf(_way.x), size))
	var long := _kind in ["stork", "crane"]
	if long:
		_shape([Vector2(-11, 0), Vector2(-25, 1.4), Vector2(-25, -0.4), Vector2(-11, -1.6)], look[5])
	_wing(Vector2(1, -1), Vector2(-3.0, -25.0 - 13.0 * flap), look)
	_shape([Vector2(-13, -1), Vector2(-6, -3.4), Vector2(6, -3.2), Vector2(12, -1), Vector2(6, 3.0), Vector2(-6, 3.0)], look[2])
	if long:
		_shape([Vector2(8, -2.2), Vector2(20, -3.2), Vector2(24, -1.6), Vector2(20, 0.2), Vector2(8, 1.8)], look[2])
		_shape([Vector2(23, -2.4), Vector2(33, -1.0), Vector2(23, -0.2)], look[5])
	else:
		_shape([Vector2(9, -3.4), Vector2(14, -3.6), Vector2(16, -1), Vector2(13, 1.6), Vector2(8, 2.0)], look[2])
		_shape([Vector2(15.5, -2.0), Vector2(20, -0.4), Vector2(15.5, 0.4)], look[5])
	_wing(Vector2(1, 1), Vector2(-6.0, 22.0 - 19.0 * flap), look)


func _wing(root: Vector2, tip: Vector2, look: Array) -> void:
	var middle := root.lerp(tip, 0.55) + Vector2(3.0, 0.0)
	_shape([root + Vector2(6, 0), middle + Vector2(4.5, 0), tip, middle + Vector2(-8.5, 0), root + Vector2(-6.5, 0)], look[3])
	_shape([middle.lerp(tip, 0.15) + Vector2(3.6, 0), tip, middle.lerp(tip, 0.15) + Vector2(-7.4, 0)], look[4])


func _shape(points: Array, colour: Color) -> void:
	var line := PackedVector2Array(points)
	if Geometry2D.triangulate_polygon(line).is_empty():
		return
	draw_colored_polygon(line, colour)
	line.append(line[0])
	draw_polyline(line, INK, 1.1, true)


func _draw_butterfly(fly: Dictionary) -> void:
	var alpha: float = smoothstep(0.0, 1.0, fly["age"]) * (1.0 - smoothstep(fly["life"] - 1.0, fly["life"], fly["age"]))
	var open := 0.25 + 0.75 * absf(sin(_time * 9.0 + fly["seed"]))
	var at: Vector2 = fly["at"] - Vector2(0.0, 34.0 + 10.0 * sin(_time * 2.1 + fly["seed"]))
	draw_set_transform(fly["at"], 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 3.4, Color(Shades.COLOUR, 0.22 * alpha))
	for side: float in [-1.0, 1.0]:
		draw_set_transform(at, 0.25 * sin(_time + fly["seed"]), Vector2(side * open, 1.0))
		var wing := PackedVector2Array([Vector2(0.4, -0.5), Vector2(4.8, -6.6), Vector2(8.6, -5.2), Vector2(7.2, -0.6), Vector2(6.2, 4.4), Vector2(2.6, 4.8)])
		draw_colored_polygon(wing, Color(fly["colour"], alpha))
		wing.append(wing[0])
		draw_polyline(wing, Color(INK, alpha), 1.1, true)
	draw_set_transform(at)
	draw_line(Vector2(0.0, -3.6), Vector2(0.0, 4.2), Color(INK, alpha), 1.8, true)


func _draw_bees() -> void:
	var camera := get_viewport().get_camera_2d() as RtsCamera
	var seen := camera.visible_rect().grow(120.0)
	if camera.zoom.x < 0.6:
		return
	for b in _world.buildings:
		if not b is Apiary or not b.constructed or b.dead or not seen.has_point(b.position) or not Scenery.in_sight(_world, b):
			continue
		for i in BEES:
			var t := _time * (0.8 + 0.13 * i) + i * 2.4 + b.uid
			var at := b.position + Vector2(sin(t) * 74.0 + sin(t * 2.7) * 20.0, -62.0 + cos(t * 1.31) * 34.0 + sin(t * 5.0) * 7.0)
			draw_set_transform(at)
			draw_circle(Vector2(-0.6, -2.0), 2.0, Color(1.0, 1.0, 1.0, 0.5))
			draw_circle(Vector2.ZERO, 2.4, INK)
			draw_circle(Vector2(0.3, 0.0), 1.5, Color(0.96, 0.74, 0.24))
