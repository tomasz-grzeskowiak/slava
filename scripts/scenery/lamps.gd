class_name Lamps
extends Node2D
## Light from the windows and doors of houses, candles and the fire of the shrine. It comes on in
## the evening. Points: data/lights.json.

const POINTS := "res://data/lights.json"
## kind: colour, radius of the glow, radius and strength of the light in the middle, flicker
const KINDS := {
	"window": [Color(1.0, 0.66, 0.24), 54.0, 13.0, 0.55, 0.05],
	"slit": [Color(1.0, 0.60, 0.20), 34.0, 8.0, 0.95, 0.06],
	"door": [Color(1.0, 0.56, 0.20), 74.0, 26.0, 0.50, 0.08],
	"glow": [Color(1.0, 0.58, 0.22), 66.0, 22.0, 0.32, 0.08],
	"candles": [Color(1.0, 0.72, 0.36), 42.0, 13.0, 0.55, 0.16],
	"fire": [Color(1.0, 0.52, 0.16), 92.0, 18.0, 0.8, 0.22],
}
const POOL := 150.0  # radius of the light on the ground at a door

static var _points: Dictionary = {}
static var _glow: GradientTexture2D

var _sky: Daylight
var _world: World
var _time := 0.0


func setup(world: World, sky: Daylight) -> void:
	_world = world
	_sky = sky
	z_index = 7
	var bright := CanvasItemMaterial.new()
	bright.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	bright.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED  # as strong at night as by day
	material = bright


static func points() -> Dictionary:
	if _points.is_empty():
		_points = JSON.parse_string(FileAccess.get_file_as_string(POINTS))
	return _points


## A soft round light, one picture for everybody.
static func glow() -> Texture2D:
	if _glow == null:
		var fade := Gradient.new()
		fade.offsets = PackedFloat32Array([0.0, 0.25, 0.55, 1.0])
		fade.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.55), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.0)])
		_glow = GradientTexture2D.new()
		_glow.gradient = fade
		_glow.fill = GradientTexture2D.FILL_RADIAL
		_glow.fill_from = Vector2(0.5, 0.5)
		_glow.fill_to = Vector2(1.0, 0.5)
		_glow.width = 128
		_glow.height = 128
	return _glow


## Where a picture of a house lets light out: [point from the lowest corner of its plot, kind].
static func lights_of(b: Building) -> Array:
	var out := []
	var id := b.def.picture(b.front)
	var info := Library.visual(id)
	for p: Array in points().get(id, []):
		var at := (Vector2(p[0], p[1]) - Vector2(info["anchor"][0], info["anchor"][1])) * float(info["scale"])
		out.append([Vector2(-at.x, at.y) if b.def.is_mirrored(b.front) else at, String(p[2])])
	return out


func _process(delta: float) -> void:
	_time += delta
	visible = _sky.lamps > 0.02
	if visible:
		queue_redraw()


func _draw() -> void:
	var camera := get_viewport().get_camera_2d() as RtsCamera
	if camera == null:
		return
	var seen := camera.visible_rect().grow(260.0)
	for b in _world.buildings:
		if b.dead or not b.constructed or b is Wall or not seen.has_point(b.position) or not Scenery.in_sight(_world, b):
			continue
		for light: Array in lights_of(b):
			var kind: Array = KINDS[light[1]]
			var place: Vector2 = light[0]
			var phase := _time * 5.0 + b.uid * 1.7 + place.x
			var flicker: float = 1.0 + kind[4] * (sin(phase) + sin(phase * 2.3 + 1.0) * 0.6)
			var strength := _sky.lamps * flicker
			_shine(b.position + place, Vector2.ONE * kind[1], Color(kind[0], 0.30 * strength))
			_shine(b.position + place, Vector2.ONE * kind[2], Color(kind[0].lerp(Color.WHITE, 0.25), kind[3] * strength))
			if light[1] in ["door", "fire"]:  # on the ground in front of it
				var ground := Iso.grid_to_world(Iso.cell_center(b.door_cell())) if light[1] == "door" else b.position + place + Vector2(0.0, 40.0)
				_shine(ground, Vector2(POOL, POOL * 0.5), Color(kind[0], 0.34 * strength))


func _shine(at: Vector2, radius: Vector2, colour: Color) -> void:
	draw_texture_rect(glow(), Rect2(at - radius, radius * 2.0), false, colour)
