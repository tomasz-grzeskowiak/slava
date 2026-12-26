class_name Notes
extends Node2D
## Small notes that rise from an instrument while somebody plays it.

const COUNT := 3
const LIFE := 2.4          # seconds from the strings to the sky
const FROM := Vector2(6.0, -62.0)
const RISE := 62.0
const INK := Color(0.17, 0.11, 0.1)
const COLOURS: Array[Color] = [Color(0.98, 0.86, 0.45), Color(0.55, 0.9, 0.84), Color(0.98, 0.93, 0.8)]

var playing := false

var _time := randf() * LIFE
var _loud := 0.0  # fades in and out


func _process(delta: float) -> void:
	var before := _loud
	_loud = move_toward(_loud, float(playing), delta * 2.0)
	if _loud > 0.0 or before > 0.0:
		_time += delta
		queue_redraw()


func _draw() -> void:
	if _loud <= 0.0:
		return
	for i in COUNT:
		var age := fposmod(_time / LIFE + float(i) / COUNT, 1.0)
		var round_number := int(_time / LIFE + float(i) / COUNT)
		var side := 1.0 if (i + round_number) % 2 == 0 else -1.0
		var at := FROM + Vector2(side * (8.0 + 26.0 * age) + 5.0 * sin(age * 9.0 + i), -RISE * age)
		var alpha := _loud * smoothstep(0.0, 0.15, age) * (1.0 - smoothstep(0.65, 1.0, age))
		_draw_note(at, COLOURS[(i + round_number) % COLOURS.size()], alpha, (i + round_number) % 3 == 0, side * 0.12)


## A note with an outline of ink; `pair` = two notes under one beam.
func _draw_note(at: Vector2, colour: Color, alpha: float, pair: bool, tilt: float) -> void:
	draw_set_transform(at, tilt)
	for outline in [true, false]:
		var paint := Color(INK if outline else colour, alpha)
		var wide := 1.7 if outline else 0.0
		var heads := [Vector2.ZERO, Vector2(11.0, -2.0)] if pair else [Vector2.ZERO]
		for head: Vector2 in heads:
			draw_circle(head, 4.0 + wide, paint, true, -1.0, true)
			draw_line(head + Vector2(3.2, 0.0), head + Vector2(3.2, -15.0), paint, 1.9 + 2.0 * wide, true)
		if pair:
			draw_line(Vector2(3.2, -14.0), Vector2(14.2, -16.0), paint, 3.6 + 2.0 * wide, true)
		else:
			draw_line(Vector2(3.2, -14.5), Vector2(8.6, -8.5), paint, 2.4 + 2.0 * wide, true)
	draw_set_transform(Vector2.ZERO)
