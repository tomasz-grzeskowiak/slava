class_name Scorch
extends Node2D
## Burnt ground where lightning struck: a dark patch with cracks drawn in ink. It glows for a
## moment and then slowly fades.

const LIFE := 7.0
const INK := Color(0.17, 0.11, 0.1)
const FLAT := Vector2(1.0, 0.5)  # the ground as the camera sees it
const RAYS := 7

var _age := 0.0
var _rings: Array[PackedVector2Array] = []
var _cracks: Array[PackedVector2Array] = []


static func spawn(parent: Node, at: Vector2, radius_in_cells: float) -> void:
	var mark := Scorch.new()
	mark.position = at
	mark._shape(radius_in_cells * AnimalFigure.CELL_LENGTH * 0.42)
	parent.add_child(mark)


## Soft uneven rings, one in another, and cracks that run out of the middle.
func _shape(radius: float) -> void:
	var a := randf() * TAU
	var b := randf() * TAU
	for part: float in [1.0, 0.78, 0.52]:
		var ring := PackedVector2Array()
		for i in 40:
			var turn := i * TAU / 40.0
			ring.append(Vector2.from_angle(turn) * radius * part * (1.0 + 0.1 * sin(turn * 3.0 + a) + 0.07 * sin(turn * 7.0 + b)) * FLAT)
		_rings.append(ring)
	for i in RAYS:
		var turn := a + (i + randf_range(-0.25, 0.25)) * TAU / RAYS
		var crack := PackedVector2Array()
		var long := radius * randf_range(0.75, 1.25)
		for step in 5:
			crack.append(Vector2.from_angle(turn + randf_range(-0.16, 0.16)) * long * (0.12 + 0.22 * step) * FLAT)
		_cracks.append(crack)


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFE:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var left := 1.0 - smoothstep(0.5, 1.0, _age / LIFE)
	for ring in _rings:
		draw_colored_polygon(ring, Color(0.2, 0.13, 0.08, 0.26 * left))
	for crack in _cracks:
		draw_polyline(crack, Color(INK, 0.75 * left), 2.2, true)
	var glow := 1.0 - smoothstep(0.0, 0.14, _age / LIFE)
	if glow > 0.0:
		draw_colored_polygon(_rings[1], Color(0.7, 0.86, 1.0, 0.45 * glow))
		for crack in _cracks:
			draw_polyline(crack, Color(0.93, 0.98, 1.0, glow), 3.0, true)
