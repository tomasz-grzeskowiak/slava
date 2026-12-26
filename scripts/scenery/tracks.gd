class_name Tracks
extends MultiMeshInstance2D
## Footprints in snow and sand, and dust behind those who walk on a dry road.

const MOST := 1400
const EVERY := 0.1     # seconds between two looks at who has walked where
const STEP := 24.0     # pixels between two footprints
const DUST_STEP := 46.0
const FOOT_LASTS := 26.0
const DUST_LASTS := 0.9

var _world: World
var _next := 0
var _time := 0.0
var _wait := 0.0
var _last: Dictionary = {}  # uid -> where the last mark is
var _left: Dictionary = {}  # uid -> the left foot is next
var _snow := false
var _dice := RandomNumberGenerator.new()


func setup(world: World) -> void:
	_world = world
	_snow = world.terrain.look["falling"] == "snow"
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	multimesh = MultiMesh.new()
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = MOST
	texture = _dot()
	var look := ShaderMaterial.new()
	look.shader = preload("res://scripts/scenery/marks.gdshader")
	material = look
	for i in MOST:
		multimesh.set_instance_custom_data(i, Color(-1000.0, 1.0, 0.0))
	# The marks lie all over the map: Godot may not decide from their middle if they can be seen.
	RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), true, world.world_bounds().grow(500.0))


static func _dot() -> Texture2D:
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.8, 0.98])
	fade.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	var out := GradientTexture2D.new()
	out.gradient = fade
	out.fill = GradientTexture2D.FILL_RADIAL
	out.fill_from = Vector2(0.5, 0.5)
	out.fill_to = Vector2(1.0, 0.5)
	out.width = 32
	out.height = 32
	return out


func _process(delta: float) -> void:
	_time += delta
	(material as ShaderMaterial).set_shader_parameter(&"now", _time)
	_wait -= delta
	var camera := get_viewport().get_camera_2d() as RtsCamera
	if _wait > 0.0 or camera == null:
		return
	_wait = EVERY
	var seen := camera.visible_rect().grow(150.0)
	for u in _world.units:
		if u.dead or u.post != null or not seen.has_point(u.position):
			continue
		var before: Vector2 = _last.get(u.uid, Vector2.INF)
		var gone := u.position.distance_to(before)
		if before == Vector2.INF or gone > 120.0:
			_last[u.uid] = u.position
		elif gone >= STEP:
			_walked(u, before, gone)


func _walked(u: Unit, before: Vector2, gone: float) -> void:
	var c := u.grid_cell()
	if not _world.map.in_bounds(c) or not Scenery.in_sight(_world, u) or _world.is_bridge(c):
		_last[u.uid] = u.position
		return
	var road := _world.map.is_road(c)
	var sand := _world.map.terrain_at(c) == MapData.Terrain.SAND
	if (_snow and not road) or (sand and not road):
		var way := (u.position - before) / gone
		var left: bool = not _left.get(u.uid, false)
		_left[u.uid] = left
		var side := Vector2(-way.y, way.x * 0.5) * (4.5 if left else -4.5) * (1.6 if u.def.is_animal else 1.0)
		var tone := Color(0.50, 0.58, 0.72, 0.62) if _snow else Color(0.62, 0.48, 0.30, 0.55)
		var shape := Transform2D(way.angle(), Vector2(9.0, 5.0), 0.0, u.position + side)
		_put(shape, tone, FOOT_LASTS, 0.0)
		_last[u.uid] = u.position
	elif road and not _snow and gone >= DUST_STEP:
		for i in 2:
			var at := u.position + Vector2(_dice.randf_range(-9.0, 9.0), _dice.randf_range(-4.0, 3.0))
			var size := _dice.randf_range(9.0, 17.0)
			_put(Transform2D(0.0, Vector2(size, size * 0.72), 0.0, at), Color(Color(_world.terrain.look["soil"][2]).lightened(0.25), 0.42), DUST_LASTS * _dice.randf_range(0.8, 1.3), 1.0)
		_last[u.uid] = u.position


func _put(shape: Transform2D, tone: Color, lasts: float, puff: float) -> void:
	multimesh.set_instance_transform_2d(_next, shape)
	multimesh.set_instance_color(_next, tone)
	multimesh.set_instance_custom_data(_next, Color(_time, lasts, puff))
	_next = (_next + 1) % MOST
