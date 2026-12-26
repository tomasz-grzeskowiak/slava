class_name Blows
extends Node2D
## What flies about when something is hit: ink strokes around a blow, chips of wood, dust and planks
## when a house falls, straw and dust when one is finished. Nothing here lasts for more than a
## moment or two.

const INK := Color(0.2, 0.14, 0.12)
const WOOD := [Color(0.72, 0.46, 0.26), Color(0.58, 0.35, 0.20), Color(0.86, 0.64, 0.36)]
const DUST := Color(0.91, 0.83, 0.68)
const CHEST := Vector2(0.0, -54.0)
const LASTS := {"clash": 0.24, "arrow": 0.22, "chips": 0.55, "fall": 1.5, "built": 1.0, "rise": 1.1}
const MOST := 60

var _world: World
var _camera: RtsCamera
var _dice := RandomNumberGenerator.new()
var _now: Array[Dictionary] = []  # what is in the air: kind, at, age, bits


func setup(world: World, camera: RtsCamera) -> void:
	_world = world
	_camera = camera
	z_index = 9
	world.sounded.connect(_on_sound)
	world.building_destroyed.connect(_on_destroyed)
	world.building_completed.connect(func(b): if not b is Wall: _add("built", b.position, 14, float(b.plot.x + b.plot.y) * 0.5))
	world.unit_promoted.connect(func(u): _add("rise", u.position, 9))


func _on_sound(what: StringName, at: Vector2) -> void:
	match what:
		&"clash":
			_add("clash", at + CHEST, 5)
		&"arrow":
			_add("arrow", at + CHEST, 3)
		&"chop", &"hammer":
			_add("chips", at + Vector2(0.0, -46.0), 4)


func _on_destroyed(b: Building) -> void:
	_add("fall", b.position, 9 if b is Wall else 22, 0.6 if b is Wall else float(b.plot.x + b.plot.y) * 0.5)
	if not b is Wall and _camera.visible_rect().has_point(b.position) and Scenery.in_sight(_world, b):
		_camera.shake(6.0)


func _add(kind: String, at: Vector2, many: int, wide := 1.0) -> void:
	if _now.size() >= MOST or not _camera.visible_rect().grow(200.0).has_point(at):
		return
	if _world.fog != null and not _world.fog.sees_point(at):
		return
	var bits: Array[PackedFloat32Array] = []
	for i in many:
		bits.append(PackedFloat32Array([_dice.randf(), _dice.randf(), _dice.randf(), _dice.randf()]))
	_now.append({"kind": kind, "at": at, "age": 0.0, "bits": bits, "wide": wide})


func _process(delta: float) -> void:
	if _now.is_empty():
		return
	for one in _now:
		one["age"] += delta / LASTS[one["kind"]]
	_now = _now.filter(func(one): return one["age"] < 1.0)
	queue_redraw()


func _draw() -> void:
	for one in _now:
		var age: float = one["age"]
		draw_set_transform(one["at"])
		match one["kind"]:
			"clash":
				_star(one["bits"], age, 21.0, Color(1.0, 0.93, 0.66))
			"arrow":
				_star(one["bits"], age, 13.0, Color(1.0, 0.97, 0.88))
			"chips":
				_chips(one["bits"], age, 26.0, 1.0)
			"fall":
				_dust(one["bits"], age, 52.0 * one["wide"], 1.0)
				_chips(one["bits"], age, 74.0 * one["wide"], 2.3)
			"built":
				_dust(one["bits"], age, 50.0 * one["wide"], 0.62)
			"rise":
				_rays(one["bits"], age)
	draw_set_transform(Vector2.ZERO)


## Short strokes that fly apart, light with a line of ink.
func _star(bits: Array[PackedFloat32Array], age: float, far: float, tone: Color) -> void:
	var alpha := 1.0 - age * age
	for i in bits.size():
		var way := Vector2.from_angle((i + bits[i][0] * 0.8) * TAU / bits.size())
		var from := way * far * (0.25 + 0.5 * age)
		var to := way * far * (0.55 + 0.65 * age + 0.3 * bits[i][1])
		draw_line(from, to, Color(INK, alpha), 5.2 * (1.0 - 0.5 * age), true)
		draw_line(from.lerp(to, 0.12), from.lerp(to, 0.9), Color(tone, alpha), 2.6 * (1.0 - 0.5 * age), true)


## Splinters and planks: thrown up, they turn and fall.
func _chips(bits: Array[PackedFloat32Array], age: float, far: float, size: float) -> void:
	var alpha := 1.0 - smoothstep(0.65, 1.0, age)
	for bit in bits:
		var way := Vector2.from_angle(bit[0] * TAU) * far * (0.35 + bit[1]) * age
		var at := Vector2(way.x, way.y * 0.5 - sin(PI * minf(1.0, age * 1.15)) * far * (0.5 + 0.8 * bit[2]))
		var along := Vector2.from_angle(bit[3] * TAU + age * (6.0 + 6.0 * bit[1]))
		var half := along * (3.0 + 5.0 * bit[2]) * size
		draw_line(at - half * 1.12, at + half * 1.12, Color(INK, alpha), 4.0 * sqrt(size) + 1.6, true)
		draw_line(at - half, at + half, Color(WOOD[int(bit[3] * 2.99)], alpha), 3.4 * sqrt(size), true)


func _dust(bits: Array[PackedFloat32Array], age: float, far: float, strength: float) -> void:
	var alpha := smoothstep(0.0, 0.1, age) * (1.0 - smoothstep(0.4, 1.0, age)) * strength
	for pass_of in 2:
		for bit in bits:
			var way := Vector2.from_angle(bit[0] * TAU) * far * (0.5 + 0.75 * bit[1]) * (0.45 + 0.75 * sqrt(age))
			var at := Vector2(way.x, way.y * 0.5 - far * 0.35 - 40.0 * age * bit[2])
			var big := far * (0.16 + 0.16 * bit[3]) * (0.7 + 0.8 * age)
			if pass_of == 0:
				Hearths.puff(self, at, big + 1.4, Color(INK, alpha * 0.5), true)
			else:
				Hearths.puff(self, at, big, Color(DUST.lightened(0.1), alpha * 0.92))


## Somebody has learnt a new trade: golden strokes rise around them.
func _rays(bits: Array[PackedFloat32Array], age: float) -> void:
	var alpha := smoothstep(0.0, 0.15, age) * (1.0 - smoothstep(0.55, 1.0, age))
	for i in bits.size():
		var turn: float = (i + bits[i][0] * 0.5) * TAU / bits.size() + age * 0.8
		var foot := Vector2(cos(turn) * 34.0, sin(turn) * 17.0 - 10.0 - 70.0 * age * (0.6 + 0.6 * bits[i][1]))
		var up := Vector2(0.0, -11.0 - 9.0 * bits[i][2])
		draw_line(foot, foot + up, Color(INK, alpha), 5.0, true)
		draw_line(foot + up * 0.1, foot + up * 0.92, Color(1.0, 0.82, 0.36, alpha), 2.6, true)

