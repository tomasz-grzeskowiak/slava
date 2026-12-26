class_name OrderMarker
extends Node2D
## A ring on the ground: it shrinks where an order was given (red for an attack), and
## spreads out around a person who was just promoted.

const GOLD := Color(0.95, 0.85, 0.45)
const RED := Color(1.0, 0.35, 0.25)

var spreading := false
var colour := GOLD
var radius := 34.0
var _age := 0.0
const LIFE := 0.6


static func spawn(parent: Node, at: Vector2, outwards := false) -> OrderMarker:
	var node := OrderMarker.new()
	node.spreading = outwards
	node.position = at
	node.z_index = FogOfWar.ABOVE + 1
	parent.add_child(node)
	return node


## Closes in on an enemy or an enemy building that was chosen as the target.
static func spawn_attack(parent: Node, target: Node2D) -> OrderMarker:
	var node := spawn(parent, target.position if target is Unit else Iso.grid_to_world((target as Building).center_grid()))
	node.colour = RED
	node.radius = 70.0 if target is Unit else 190.0
	return node


## The place where a charge goes.
static func spawn_charge(parent: Node, at: Vector2) -> OrderMarker:
	var node := spawn(parent, at)
	node.colour = RED
	node.radius = 60.0
	return node


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFE:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var t := _age / LIFE
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_arc(Vector2.ZERO, lerpf(16.0, 90.0, t) if spreading else lerpf(radius, radius * 0.3, t), 0.0, TAU, 48, Color(colour, 1.0 - t), 3.0, true)
