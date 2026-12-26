class_name LandView
extends Node2D
## The ground of every map: meadows, roads, water, sand, rock and fields, painted by
## land.gdshader from small plans with one point per map cell. Nothing is a finished picture, so
## a map can be large, and what changes during the game (grazed grass, trodden yards, new roads)
## is drawn the same way as what was there before. Changes of grass fade in.
## The colours of a kind of land are in data/looks.json.

const LOOKS := "res://data/looks.json"
const GRAIN := "res://assets/land/grain.png"
const BRUSH := "res://assets/land/brush.png"
const SHADER := preload("res://scripts/world/land.gdshader")
const FADE := 0.8  # full change per second
const DEEP := 7.0  # cells from the shore to the darkest water
const FRAME := 700.0  # the land goes on this far (pixels) beyond the edge of a map without a frame

static var _looks: Dictionary = {}

var look: Dictionary = {}
var _map: MapData
var _grass: GrassField
var _world: World
var _ground: Image
var _land: Image
var _ground_texture: ImageTexture
var _land_texture: ImageTexture
var _material := ShaderMaterial.new()
var _fading: Dictionary = {}  # cell -> colour it is on the way to
var _ground_changed := false
var _land_changed := false
var _trodden: Dictionary = {}  # cell -> how much, 0..1
var _bounds := Rect2()


static func looks() -> Dictionary:
	if _looks.is_empty():
		_looks = JSON.parse_string(FileAccess.get_file_as_string(LOOKS))
	return _looks


## The colours and trees of a map.
static func look_of(map: MapData) -> Dictionary:
	return looks().get(map.look, looks()["meadow"])


func build(world: World) -> void:
	_world = world
	_map = world.map
	_grass = world.grass
	look = look_of(_map)
	_bounds = world.world_bounds()
	if not _map.has_frame():
		_bounds = _bounds.grow(FRAME)
	var size := Vector2i(_map.width, _map.height)
	_ground = Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			_ground.set_pixel(x, y, _wanted(Vector2i(x, y)))
	_land = _plan_of_land(size)
	_ground_texture = ImageTexture.create_from_image(_ground)
	_land_texture = ImageTexture.create_from_image(_land)
	_material.shader = SHADER
	_material.set_shader_parameter(&"ground", _ground_texture)
	_material.set_shader_parameter(&"land", _land_texture)
	_material.set_shader_parameter(&"cover", ImageTexture.create_from_image(_plan_of_cover(size)))
	_material.set_shader_parameter(&"grain", load(GRAIN))
	_material.set_shader_parameter(&"brush", load(BRUSH))
	_material.set_shader_parameter(&"power", float(look["brush"]))
	_material.set_shader_parameter(&"cells", Vector2(size))
	_material.set_shader_parameter(&"tile", Vector2(Iso.TILE_W, Iso.TILE_H))
	for key in ["grass", "wood", "soil", "water", "stone", "sand", "crop", "petal"]:
		_material.set_shader_parameter(StringName(key), PackedColorArray((look[key] as Array).map(func(c): return Color(c))))
	_material.set_shader_parameter(&"under_flowers", Color(look["under_flowers"]))
	var shore: Array = look["shore"]
	_material.set_shader_parameter(&"shore_life", Vector3(shore[0], shore[1], shore[2]))
	_material.set_shader_parameter(&"growth", float(look["growth"]))
	_material.set_shader_parameter(&"rich", 1.0 if Scenery.is_rich() else 0.0)
	material = _material
	add_child(Undergrowth.new(_map, look))
	add_child(Bridges.new(_map))
	queue_redraw()


func _draw() -> void:
	draw_rect(_bounds, Color.WHITE)


## A picture does not show ripples on their way.
func keep_still() -> void:
	_material.set_shader_parameter(&"still", 1.0)


func _plan_of_land(size: Vector2i) -> Image:
	var depth := _depths(size)
	var bytes := PackedByteArray()
	bytes.resize(size.x * size.y * 4)
	for i in size.x * size.y:
		var t := _map.terrain[i]
		var wet := t == MapData.Terrain.WATER or t == MapData.Terrain.BRIDGE
		bytes[i * 4] = 255 if wet else 0
		bytes[i * 4 + 1] = 255 if t == MapData.Terrain.THICKET or t == MapData.Terrain.FOREST else 0
		bytes[i * 4 + 2] = int(255.0 * clampf(depth[i] / DEEP, 0.0, 1.0))
	return Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, bytes)


func _plan_of_cover(size: Vector2i) -> Image:
	var bytes := PackedByteArray()
	bytes.resize(size.x * size.y * 4)
	for i in size.x * size.y:
		match _map.terrain[i]:
			MapData.Terrain.SAND:
				bytes[i * 4] = 255
			MapData.Terrain.ROCK:
				bytes[i * 4 + 1] = 255
			MapData.Terrain.GRAIN:
				bytes[i * 4 + 2] = 255
			MapData.Terrain.MARSH:
				bytes[i * 4 + 3] = 255
	return Image.create_from_data(size.x, size.y, false, Image.FORMAT_RGBA8, bytes)


## How far every water cell is from the shore, in two sweeps over the map.
func _depths(size: Vector2i) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(size.x * size.y)
	for i in out.size():
		var t := _map.terrain[i]
		out[i] = 99.0 if t == MapData.Terrain.WATER or t == MapData.Terrain.BRIDGE else 0.0
	for way in [1, -1]:
		for k in out.size():
			var i: int = k if way == 1 else out.size() - 1 - k
			if out[i] == 0.0:
				continue
			var x := i % size.x
			var y := i / size.x
			var best := out[i]
			if x - way >= 0 and x - way < size.x:
				best = minf(best, out[i - way] + 1.0)
			if y - way >= 0 and y - way < size.y:
				best = minf(best, out[i - way * size.x] + 1.0)
				for side: int in [-1, 1]:
					if x + side >= 0 and x + side < size.x:
						best = minf(best, out[i - way * size.x + side] + 1.41)
			out[i] = best
	return out


# --- what changes during the game --------------------------------------------------------

## The ground under a building and at its door, or grass again when it is gone.
func tread(b: Building, on: bool) -> void:
	for c in b.footprint_cells() + b.front_cells():
		if on:
			_trodden[c] = 1.0 if b.occupies(c) else 0.75
		else:
			_trodden.erase(c)
		update_cell(c)


## A road was laid, planned or taken away.
func refresh(c: Vector2i) -> void:
	if _ground == null or not _map.in_bounds(c):
		return
	var now := _ground.get_pixelv(c)
	now.a = float(_map.is_road(c))
	_ground.set_pixelv(c, now)
	_ground_changed = true
	var plan := _land.get_pixelv(c)
	plan.a = float(not _map.is_road(c) and _world.road_plan.has(c))
	_land.set_pixelv(c, plan)
	_land_changed = true
	update_cell(c)


func update_cell(c: Vector2i) -> void:
	if _ground != null and _map.in_bounds(c):
		_fading[c] = _wanted(c)


## Shows every change at once; the pictures of skipped time have to match the game.
func catch_up() -> void:
	_fade(1.0)
	_show()


func _process(delta: float) -> void:
	if not _fading.is_empty():
		_fade(FADE * delta)
	_show()


func _show() -> void:
	if _ground_changed:
		_ground_texture.update(_ground)
	if _land_changed:
		_land_texture.update(_land)
	_ground_changed = false
	_land_changed = false


func _fade(step: float) -> void:
	var by := maxf(step, 1.0 / 255.0)  # one step of the texture at least, or slow changes never arrive
	for c: Vector2i in _fading.keys():
		var now := _ground.get_pixelv(c)
		var goal: Color = _fading[c]
		var next := Color(move_toward(now.r, goal.r, by), move_toward(now.g, goal.g, by), move_toward(now.b, goal.b, by), goal.a)
		_ground.set_pixelv(c, next)
		if absf(next.r - goal.r) + absf(next.g - goal.g) + absf(next.b - goal.b) < 0.004:
			_fading.erase(c)
	_ground_changed = true


## Red: how far the cell is grazed. Green: flowers. Blue: how far it is trodden. Alpha: road.
func _wanted(c: Vector2i) -> Color:
	var road := float(_map.is_road(c))
	var trodden: float = _trodden.get(c, 0.0)
	if not _grass.is_grass(c):
		return Color(0.0, 0.0, trodden, road)
	var flowers := _map.is_flower_meadow(c) and _grass.in_bloom(c)
	return Color([0.0, 0.3, 0.62, 1.0][_grass.level(c)], float(flowers), trodden, road)


## Material for a picture that stands on a tuft of grass: the tuft takes the colour of the land.
func grass_look() -> ShaderMaterial:
	var out := ShaderMaterial.new()
	out.shader = preload("res://scripts/world/building.gdshader")
	out.set_shader_parameter(&"ground", Color(look["grass"][1]).darkened(0.12))
	out.set_shader_parameter(&"share", 1.0)
	out.set_shader_parameter(&"snow", 1.0 if look["falling"] == "snow" else 0.0)
	return out
