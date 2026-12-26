class_name Lightning
extends Node2D
## A flash of lightning that strikes a point on the ground and is gone at once.

const LIFE := 0.35
const HEIGHT := 520.0
const STEPS := 11

var _age := 0.0
var _path := PackedVector2Array()
var _branch := PackedVector2Array()


static func spawn(parent: Node, at: Vector2) -> void:
	var bolt := Lightning.new()
	bolt.position = at
	bolt.z_index = 6
	bolt._path = _jagged(Vector2(randf_range(-90.0, 90.0), -HEIGHT), Vector2(0.0, -40.0), 26.0)
	var from := bolt._path[randi_range(3, 6)]
	bolt._branch = _jagged(from, from + Vector2(randf_range(60.0, 120.0) * (1.0 if randf() < 0.5 else -1.0), 130.0), 12.0)
	parent.add_child(bolt)


static func _jagged(from: Vector2, to: Vector2, wild: float) -> PackedVector2Array:
	var out := PackedVector2Array([from])
	for i in range(1, STEPS):
		out.append(from.lerp(to, float(i) / STEPS) + Vector2(randf_range(-wild, wild), 0.0))
	out.append(to)
	return out


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFE:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var left := 1.0 - _age / LIFE
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 34.0 + 30.0 * (1.0 - left), Color(0.6, 0.85, 1.0, 0.45 * left))
	draw_set_transform(Vector2.ZERO)
	for line in [_path, _branch]:
		draw_polyline(line, Color(0.45, 0.75, 1.0, 0.35 * left), 13.0, true)
		draw_polyline(line, Color(0.93, 0.98, 1.0, left), 3.5, true)
