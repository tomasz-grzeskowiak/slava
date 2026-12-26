class_name Undergrowth
extends Node2D
## Small things on the ground that nobody bumps into: stones along the water, ferns, flowers and
## mushrooms at the edge of the woods. They are laid out once for a whole map and drawn by the
## graphics card in one go. Which ones grow in a land is in data/looks.json ("stones", "bits").

const SHADER := preload("res://scripts/world/undergrowth.gdshader")
const SHEET := "res://assets/land/bits.png"
const SEASONS := ["summer", "autumn", "winter", "dusk", "red"]  # rows of the picture
const COLUMNS := 8      # three kinds of stones, then plants, see BITS in tools/draw_world.py
const STONES := 3
const FLOWERS := 4      # the only plant with flowers; it grows beside the woods
const BY_THE_WOODS := [3, 3, 4, 5, 5, 6, 6, 7]  # how often each plant is chosen
const ON_THE_MEADOW := [3, 6, 6]  # no flowers: they are the sign of a place for an apiary
const CELL := Vector2(96, 72)
const SCALE := 0.62     # pixels of the map for one of the picture
const SIDES := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

var _map: MapData
var _dice := RandomNumberGenerator.new()  # its own: the look of a map must not change its events
var _groups := FastNoiseLite.new()
var _things: Array[Array] = []  # [place of the feet, column, size, mirrored]


func _init(map: MapData, look: Dictionary) -> void:
	_map = map
	_dice.seed = hash(map.id) + 7
	_groups.seed = _dice.seed
	_groups.frequency = 0.09
	var stones: float = look["stones"]
	for y in map.height:
		for x in map.width:
			var c := Vector2i(x, y)
			if map.is_road(c) or map.terrain_at(c) in [MapData.Terrain.WATER, MapData.Terrain.BRIDGE, MapData.Terrain.FLOWERS, MapData.Terrain.GRAIN]:
				continue
			for side: Vector2i in SIDES:
				if _is(c + side, MapData.Terrain.WATER) and _dice.randf() < stones:
					_shore(c, side)
			_plants(c)
	_things.sort_custom(func(a: Array, b: Array) -> bool: return a[0].y < b[0].y)
	var many := MultiMeshInstance2D.new()
	many.multimesh = _mesh()
	many.texture = load(SHEET)
	many.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var paint := ShaderMaterial.new()
	paint.shader = SHADER
	paint.set_shader_parameter(&"cells", Vector2(COLUMNS, SEASONS.size()))
	paint.set_shader_parameter(&"row", float(SEASONS.find(look["bits"])))
	many.material = paint
	add_child(many)


func count() -> int:
	return _things.size()


## Everything that lies here: [place of the feet, column of the picture, size, mirrored].
func things() -> Array[Array]:
	return _things


func _is(c: Vector2i, terrain: MapData.Terrain) -> bool:
	return _map.in_bounds(c) and _map.terrain_at(c) == terrain


## A few stones where the land ends, a large one and small ones next to it.
func _shore(c: Vector2i, side: Vector2i) -> void:
	var along := Vector2(side.y, side.x)
	var where := _dice.randf_range(-0.4, 0.4)
	for k in _dice.randi_range(1, 3):
		var at := Vector2(c) + Vector2(0.5, 0.5) + Vector2(side) * _dice.randf_range(0.40, 0.60) + along * (where + 0.22 * k * (1 if where < 0.0 else -1))
		var column := 2 if k == 0 and _dice.randf() < 0.18 else _dice.randi_range(0, 1)
		_things.append([Iso.grid_to_world(at), column, _dice.randf_range(0.55, 0.95) if k == 0 else _dice.randf_range(0.28, 0.5), _dice.randf() < 0.5])


## Plants grow thick beside the woods and in small groups on a meadow, with a pebble here and there.
func _plants(c: Vector2i) -> void:
	if not _map.terrain_at(c) in [MapData.Terrain.MEADOW, MapData.Terrain.THICKET, MapData.Terrain.FOREST, MapData.Terrain.MARSH]:
		return
	var woods := 0
	for side: Vector2i in SIDES:
		woods += int(_is(c + side, MapData.Terrain.THICKET) or _is(c + side, MapData.Terrain.FOREST))
	if _map.terrain_at(c) in [MapData.Terrain.THICKET, MapData.Terrain.FOREST]:
		woods = 2 if woods < 4 else 0  # nobody sees the ground deep in the woods
	var thick := 0.34 if woods > 0 else maxf(0.0, _groups.get_noise_2d(c.x, c.y) - 0.12) * 0.7
	for k in 2:
		if _dice.randf() < thick:
			var kinds: Array = BY_THE_WOODS if woods > 0 else ON_THE_MEADOW
			_add(c, kinds[_dice.randi_range(0, kinds.size() - 1)], _dice.randf_range(0.7, 1.15))
	if _dice.randf() < 0.035:
		_add(c, _dice.randi_range(0, 1), _dice.randf_range(0.16, 0.34))


func _add(c: Vector2i, column: int, size: float) -> void:
	var at := Vector2(c) + Vector2(_dice.randf_range(0.1, 0.9), _dice.randf_range(0.1, 0.9))
	_things.append([Iso.grid_to_world(at), column, size, _dice.randf() < 0.5])


func _mesh() -> MultiMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	quad.center_offset = Vector3(0.0, 0.5, 0.0)  # the feet stand at the origin
	var out := MultiMesh.new()
	out.transform_format = MultiMesh.TRANSFORM_2D
	out.use_custom_data = true
	out.mesh = quad
	out.instance_count = _things.size()
	for i in _things.size():
		var thing: Array = _things[i]
		var size: Vector2 = CELL * SCALE * float(thing[2])
		out.set_instance_transform_2d(i, Transform2D(Vector2(-size.x if thing[3] else size.x, 0.0), Vector2(0.0, -size.y), thing[0]))
		out.set_instance_custom_data(i, Color(float(thing[1]), float(thing[1] >= STONES), _dice.randf(), 0.0))
	return out
