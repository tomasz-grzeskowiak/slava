class_name Air
extends Node2D
## Shadows of clouds and what the wind carries, over everything on the ground. Both are drawn on
## one rectangle each, which always covers the screen.

const KINDS := {"snow": 1, "leaves": 2, "petals": 3, "seeds": 4}
const MANY := {"snow": 0.9, "leaves": 0.42, "petals": 0.55, "seeds": 0.22}
const FIREFLIES := 5
const WIND := 0.0034  # how fast clouds go

var _sky: Daylight
var _clouds := Quad.new()
var _falling := Quad.new()
var _flies := Quad.new()
var _dark := 0.15
var _time := 0.0


## A rectangle with a shader.
class Quad extends Node2D:
	var look := ShaderMaterial.new()

	func _init() -> void:
		material = look

	func cover(area: Rect2) -> void:
		position = area.position
		scale = area.size
		look.set_shader_parameter(&"area", Vector4(area.position.x, area.position.y, area.size.x, area.size.y))

	func _draw() -> void:
		draw_texture_rect(Quad.white(), Rect2(0.0, 0.0, 1.0, 1.0), false)

	static var _white: ImageTexture

	static func white() -> Texture2D:
		if _white == null:
			var dot := Image.create_empty(1, 1, false, Image.FORMAT_RGBA8)
			dot.fill(Color.WHITE)
			_white = ImageTexture.create_from_image(dot)
		return _white


func setup(world: World, sky: Daylight) -> void:
	_sky = sky
	var look := world.terrain.look
	_dark = float(look["clouds"])
	_clouds.z_index = 20
	_clouds.look.shader = preload("res://scripts/scenery/clouds.gdshader")
	_clouds.look.set_shader_parameter(&"grain", load(LandView.GRAIN))
	add_child(_clouds)
	var falling := String(look["falling"])
	if KINDS.has(falling):
		_falling.z_index = 30
		_falling.look.shader = preload("res://scripts/scenery/falling.gdshader")
		_falling.look.set_shader_parameter(&"what", KINDS[falling])
		_falling.look.set_shader_parameter(&"many", MANY[falling])
		add_child(_falling)
	if falling != "snow":
		_flies.z_index = 30
		_flies.look.shader = preload("res://scripts/scenery/fireflies.gdshader")
		add_child(_flies)


func _process(delta: float) -> void:
	_time += delta
	var camera := get_viewport().get_camera_2d() as RtsCamera
	if camera == null:
		return
	var area := camera.visible_rect().grow(8.0)
	_clouds.cover(area)
	_clouds.look.set_shader_parameter(&"drift", _time * WIND)
	_clouds.look.set_shader_parameter(&"dark", _dark * (1.0 - 0.6 * _sky.lamps) * 1.7)
	for quad: Quad in [_falling, _flies]:
		if quad.is_inside_tree():
			quad.cover(area)
			quad.look.set_shader_parameter(&"time", _time)
			quad.look.set_shader_parameter(&"zoom", camera.zoom.x)
	_flies.visible = _sky.lamps > 0.3
	_flies.look.set_shader_parameter(&"many", 0.34 * smoothstep(0.3, 1.0, _sky.lamps))
