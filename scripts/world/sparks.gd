class_name Sparks
extends Node2D
## The sign of a spell on somebody: leaves that rise from whoever is healed, dark flames that
## fall on whoever is cursed. Drawn with a line of ink like everything else, gone after a moment.

enum Kind { HEAL, CURSE }

const LIFE := 0.95
const INK := Color(0.17, 0.11, 0.1)
const LEAF := Color(0.6, 0.84, 0.36)
const BLOSSOM := Color(0.98, 0.9, 0.62)
const FLAME := Color(0.6, 0.3, 0.76)

var _kind := Kind.HEAL
var _age := 0.0
var _seed := randf() * TAU


static func spawn(parent: Node, at: Vector2, kind: Kind) -> void:
	var sparks := Sparks.new()
	sparks.position = at
	sparks.z_index = 5
	sparks._kind = kind
	parent.add_child(sparks)


func _process(delta: float) -> void:
	_age += delta / LIFE
	if _age >= 1.0:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var alpha := smoothstep(0.0, 0.12, _age) * (1.0 - smoothstep(0.6, 1.0, _age))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	var ring := LEAF if _kind == Kind.HEAL else FLAME
	draw_arc(Vector2.ZERO, 18.0 + 26.0 * _age, 0.0, TAU, 36, Color(ring, 0.75 * alpha), 4.0, true)
	draw_set_transform(Vector2.ZERO)
	for i in 7:
		var turn := _seed + i * TAU / 7.0
		var way := Vector2.from_angle(turn + _age * 1.8) * Vector2(24.0, 12.0)
		if _kind == Kind.HEAL:
			_leaf(way + Vector2(0.0, -14.0 - 74.0 * _age - 9.0 * (i % 3)), turn + _age * 4.0, 7.5, BLOSSOM if i % 3 == 0 else LEAF, alpha)
		else:
			_leaf(way + Vector2(0.0, -96.0 + 84.0 * _age + 9.0 * (i % 3)), PI / 2.0, 9.0, FLAME, alpha)


func _leaf(at: Vector2, turn: float, long: float, colour: Color, alpha: float) -> void:
	draw_set_transform(at, turn)
	for wide: float in [1.35, 1.0]:
		var shape := PackedVector2Array([Vector2(-long * wide, 0.0), Vector2(-long * 0.2, -long * 0.5 * wide), Vector2(long * wide, 0.0), Vector2(-long * 0.2, long * 0.5 * wide)])
		draw_colored_polygon(shape, Color(INK if wide > 1.0 else colour, alpha))
	draw_set_transform(Vector2.ZERO)
