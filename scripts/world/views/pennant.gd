class_name Pennant
extends Node2D
## A small flag in the colour of a village on a pole beside its house. In a game with several
## villages it tells whose house this is.

const INK := Color(0.17, 0.11, 0.10)
const HEIGHT := 78.0
const CLOTH := Vector2(46.0, 24.0)

var colour := Color.WHITE:
	set(value):
		colour = value
		queue_redraw()
var _time := 0.0


func _ready() -> void:
	_time = position.x * 0.013 + position.y * 0.007  # they do not all wave together
	set_process(DisplayServer.get_name() != "headless")


func _process(delta: float) -> void:
	_time += delta
	skew = 0.05 * sin(_time * 2.1)
	scale.x = 1.0 + 0.05 * sin(_time * 3.3)


func _draw() -> void:
	var top := Vector2(0.0, -HEIGHT)
	draw_line(Vector2.ZERO, top + Vector2(0.0, -7.0), INK, 7.0, true)
	draw_line(Vector2(0.0, -1.0), top + Vector2(0.0, -5.0), Color(0.62, 0.45, 0.28), 3.0, true)
	var cloth := PackedVector2Array()
	var steps := 6
	for i in steps + 1:
		cloth.append(top + _wave(float(i) / steps))
	cloth.append(top + Vector2(CLOTH.x * 0.72, CLOTH.y * 0.5) + Vector2(0.0, _bend(0.72)))
	for i in range(steps, -1, -1):
		cloth.append(top + _wave(float(i) / steps) + Vector2(0.0, CLOTH.y))
	draw_colored_polygon(cloth, colour)
	var shade := PackedVector2Array([top + Vector2(0.0, CLOTH.y * 0.62)])
	for i in range(1, steps):
		shade.append(top + _wave(float(i) / steps) + Vector2(0.0, CLOTH.y * 0.62))
	for i in range(steps - 1, -1, -1):
		shade.append(top + _wave(float(i) / steps) + Vector2(0.0, CLOTH.y))
	draw_colored_polygon(shade, colour.darkened(0.22))
	cloth.append(cloth[0])
	draw_polyline(cloth, INK, 3.0, true)


static func _bend(along: float) -> float:
	return sin(along * 5.0) * 4.0


static func _wave(along: float) -> Vector2:
	return Vector2(CLOTH.x * along, _bend(along))
