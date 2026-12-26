class_name Woods
extends Node
## The trees, bushes and rocks of a map with their shadows. A large map has thousands, so they
## stand in squares of cells and only the squares near the screen are drawn.
## Which picture stands for a tree depends on the look of the land (data/looks.json).

const SQUARE := 16
const TALL := 260.0  # the highest tree in pixels
const BEYOND := 7    # a map without a frame has this many rows of forest around it
const VISUALS := {
	MapData.Prop.OAK: "oak", MapData.Prop.SPRUCE: "spruce", MapData.Prop.BIRCH: "birch",
	MapData.Prop.SMALL_OAK: "small_oak", MapData.Prop.SMALL_SPRUCE: "small_spruce",
	MapData.Prop.ROCKS: "rocks", MapData.Prop.CRAG: "rocks", MapData.Prop.BUSH: "bush",
}

const STIFF := [MapData.Prop.ROCKS, MapData.Prop.CRAG, MapData.Prop.LOG]

var _squares: Dictionary = {}  # square -> [trees, shadows, area on the ground]
var _world: World
var _trees: Dictionary
var _in_wind := ShaderMaterial.new()
var _dice := RandomNumberGenerator.new()  # its own: the look of a map must not change its events


func plant(world: World) -> void:
	_world = world
	_trees = world.terrain.look["trees"]
	var map := world.map
	_dice.seed = hash(map.id)
	_in_wind.shader = preload("res://scripts/world/tree.gdshader")
	if not Scenery.is_rich():
		keep_still()
	for y in map.height:
		for x in map.width:
			var prop := map.props[y * map.width + x]
			if prop != MapData.Prop.NONE:
				var visual := "fallen_log" if prop == MapData.Prop.LOG else String(_trees[VISUALS[prop]])
				_put(Vector2i(x, y), visual, _dice.randf_range(1.5, 2.6) if prop == MapData.Prop.CRAG else 1.0, prop in STIFF)
	if not map.has_frame():
		for y in range(-BEYOND, map.height + BEYOND):
			for x in range(-BEYOND, map.width + BEYOND):
				if not map.in_bounds(Vector2i(x, y)) and _dice.randf() < 0.55:
					_put(Vector2i(x, y), String(_trees["oak" if _dice.randf() < 0.5 else "spruce"]))


func _put(c: Vector2i, visual: String, scale := 1.0, stiff := false) -> void:
	var square := Vector2i((Vector2(c) / SQUARE).floor())
	if not _squares.has(square):
		var trees := Node2D.new()
		trees.y_sort_enabled = true
		_world.entities.add_child(trees)
		var shadows := Node2D.new()
		_world.shades.add_child(shadows)
		_squares[square] = [trees, shadows, _area(square)]
	var jitter := Vector2(_dice.randf_range(-0.22, 0.22), _dice.randf_range(-0.22, 0.22))
	var sprite := Library.make_sprite(visual)
	sprite.position = Iso.grid_to_world(Iso.cell_center(c) + jitter)
	sprite.scale *= scale * _dice.randf_range(0.88, 1.12)
	if _dice.randf() < 0.5:
		Library.mirror(sprite)
	if not stiff:
		sprite.material = _in_wind
	_squares[square][0].add_child(sprite)
	_squares[square][1].add_child(Shades.of(sprite, sprite.position))


## A picture does not catch the trees in the middle of a gust.
func keep_still() -> void:
	_in_wind.set_shader_parameter(&"wind", 0.0)


func _area(square: Vector2i) -> Rect2:
	var first := Vector2(square) * SQUARE
	var top := Iso.grid_to_world(first)
	var left := Iso.grid_to_world(first + Vector2(0, SQUARE))
	var right := Iso.grid_to_world(first + Vector2(SQUARE, 0))
	var bottom := Iso.grid_to_world(first + Vector2(SQUARE, SQUARE))
	return Rect2(left.x, top.y, right.x - left.x, bottom.y - top.y).grow_individual(TALL, TALL, TALL, 0.0)


func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_2d() as RtsCamera
	if camera == null:
		return
	var seen := camera.visible_rect()
	for square: Array in _squares.values():
		var near: bool = (square[2] as Rect2).intersects(seen)
		if square[0].visible != near:
			square[0].visible = near
			square[1].visible = near
