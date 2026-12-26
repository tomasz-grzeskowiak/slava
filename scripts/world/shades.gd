class_name Shades
extends CanvasGroup
## The shadows that houses, trees and walls throw on the ground. The sun of the pictures stands
## on the right, so a shadow is the outline of its picture, laid down to the left. All of them
## are drawn as one layer: where two shadows meet it is no darker than in one.
## LEAN is the usual sun. The shaders move the shadows when it stands higher or lower, see Daylight.

const LEAN := 0.62  # how far to the left a shadow falls, for each pixel of height
const FLAT := 0.16
const COLOUR := Color(0.2, 0.18, 0.24)
const STRENGTH := 0.4
const SHADER := preload("res://scripts/world/shade.gdshader")

static var _material: ShaderMaterial
static var _wall_material: ShaderMaterial


func _init() -> void:
	self_modulate = Color(1.0, 1.0, 1.0, STRENGTH)
	fit_margin = 0.0
	clear_margin = 0.0


static func material_of_shade() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = SHADER
		_material.set_shader_parameter(&"shade", COLOUR)
	return _material


static func material_of_wall() -> ShaderMaterial:
	if _wall_material == null:
		_wall_material = ShaderMaterial.new()
		_wall_material.shader = preload("res://scripts/world/wall_shade.gdshader")
	return _wall_material


## The shadow of a still picture that stands on one point `at`, such as a tree. What stands on a
## plot has a HouseShade.
static func of(picture: Sprite2D, at: Vector2) -> Sprite2D:
	var out := Sprite2D.new()
	out.material = material_of_shade()
	follow(out, picture, at)
	return out


static func follow(shade: Sprite2D, picture: Sprite2D, at: Vector2) -> void:
	for property in ["texture", "centered", "offset", "flip_h", "region_enabled", "region_rect"]:
		shade.set(property, picture.get(property))
	var s := picture.scale
	shade.transform = Transform2D(Vector2(s.x, 0.0), Vector2(LEAN, FLAT) * s.y, at)
	# Godot must not leave it out when only its evening shadow reaches the screen.
	var frame := shade.get_rect()
	RenderingServer.canvas_item_set_custom_rect(shade.get_canvas_item(), true, frame.grow_individual(frame.size.y * 0.7, 0.0, frame.size.y * 0.3, 0.0))


## The shadow of a wall `height` pixels high that stands on the line from `a` to `b`.
static func draw_wall(on: CanvasItem, a: Vector2, b: Vector2, height: float) -> void:
	var away := Vector2(-LEAN, -FLAT) * height
	var high := Vector2(0.0, height)
	on.draw_colored_polygon(PackedVector2Array([a, b, b + away, a + away]), COLOUR, PackedVector2Array([Vector2.ZERO, Vector2.ZERO, high, high]))
