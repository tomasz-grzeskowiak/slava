class_name FogOfWar
extends ColorRect
## What the village at this computer knows of the map. Land that none of ours has come near is
## blank parchment; where nobody of ours looks at the moment, strangers cannot be seen and the
## ground is darker. The people and buildings of allies look for us too.
##
## This is only about the picture on this screen and about what a click can hit. The game itself
## does not know of it, so it changes nothing for the other computers of a network game. Computer
## players do not play in a fog: they know where everybody is.

const EVERY := 0.25        # seconds between two looks around
const SEES_MORE := 4       # cells that people see farther than they would attack
const HOUSE_SIGHT := 9
const ABOVE := 40          # over people, trees and arrows, under what the player is drawing
const HIDDEN_LAYER := 1 << 9

var world: World

var _now: Image
var _seen: Image
var _textures: Dictionary = {}
var _discs: Dictionary = {}   # radius -> [white square, mask]
var _known: Dictionary = {}   # uid of a foreign building that we have seen
var _wait := 0.0
var _open := false


func setup(game_world: World) -> void:
	world = game_world
	name = "Fog"
	z_index = ABOVE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_now = Image.create_empty(world.map.width, world.map.height, false, Image.FORMAT_L8)
	_seen = _now.duplicate()
	for key: String in ["now", "now_before", "seen", "seen_before"]:
		_textures[key] = ImageTexture.create_from_image(_now)
	var area := world.world_bounds().grow(600.0)
	position = area.position
	size = area.size
	material = make_material(area)
	world.village_fell.connect(func(side): if side == world.me: open())
	world.game_over.connect(func(_won): open())
	world.building_destroyed.connect(func(b): _known.erase(b.uid))
	look()
	_show_both("now")
	_show_both("seen")


## The same fog for another picture of the map, such as the small one in the corner.
func make_material(area: Rect2, detail := 1.0) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = preload("res://scripts/world/fog_of_war.gdshader")
	for key: String in _textures:
		made.set_shader_parameter(key, _textures[key])
	made.set_shader_parameter("area", Vector4(area.position.x, area.position.y, area.size.x, area.size.y))
	made.set_shader_parameter("cells", Vector2(world.map.width, world.map.height))
	made.set_shader_parameter("detail", detail)
	return made


func _process(delta: float) -> void:
	if _open:
		return
	_wait += delta
	(material as ShaderMaterial).set_shader_parameter("blend", clampf(_wait / EVERY, 0.0, 1.0))
	if _wait >= EVERY:
		_wait = 0.0
		look()


## Everybody of ours looks around.
func look() -> void:
	_now.fill(Color.BLACK)
	var done := {}
	for u in world.units:
		if not u.dead and world.allied(u.owner_id, world.me):
			_uncover(u.grid_cell(), u.sight() + SEES_MORE, done)
	for b in world.buildings:
		if not b.dead and not b is Wall and world.allied(b.owner_id, world.me):
			_uncover(Iso.cell_of(b.center_grid()), HOUSE_SIGHT, done)
	for key: String in ["now", "seen"]:
		# The texture that was new becomes the old one.
		var old: ImageTexture = _textures[key + "_before"]
		_textures[key + "_before"] = _textures[key]
		_textures[key] = old
		old.update(_now if key == "now" else _seen)
		for part: String in [key, key + "_before"]:
			(material as ShaderMaterial).set_shader_parameter(part, _textures[part])
	(material as ShaderMaterial).set_shader_parameter("blend", 0.0)
	_hide_strangers()


func _show_both(key: String) -> void:
	(_textures[key + "_before"] as ImageTexture).update(_now if key == "now" else _seen)


func _uncover(c: Vector2i, radius: int, done: Dictionary) -> void:
	var what := Vector3i(c.x, c.y, radius)
	if done.has(what):
		return  # somebody else of ours stands there too
	done[what] = true
	if not _discs.has(radius):
		_discs[radius] = _make_disc(radius)
	var whole := Rect2i(Vector2i.ZERO, Vector2i.ONE * (radius * 2 + 1))
	for picture: Image in [_now, _seen]:
		picture.blit_rect_mask(_discs[radius][0], _discs[radius][1], whole, c - Vector2i.ONE * radius)


static func _make_disc(radius: int) -> Array:
	var side := radius * 2 + 1
	var white := Image.create_empty(side, side, false, Image.FORMAT_L8)
	white.fill(Color.WHITE)
	var mask := Image.create_empty(side, side, false, Image.FORMAT_LA8)
	for y in side:
		for x in side:
			if Vector2(x - radius, y - radius).length() <= radius + 0.3:
				mask.set_pixel(x, y, Color.WHITE)
	return [white, mask]


## Is a cell in sight now?
func sees(c: Vector2i) -> bool:
	return _open or (world.map.in_bounds(c) and _now.get_pixelv(c).r > 0.5)


func knows(c: Vector2i) -> bool:
	return _open or (world.map.in_bounds(c) and _seen.get_pixelv(c).r > 0.5)


func sees_point(point: Vector2) -> bool:
	return sees(Iso.cell_of(Iso.world_to_grid(point)))


static func hides(node: CanvasItem) -> bool:
	return node.visibility_layer == HIDDEN_LAYER


func _show(node: CanvasItem, on: bool) -> void:
	node.visibility_layer = 1 if on else HIDDEN_LAYER


func _hide_strangers() -> void:
	for u in world.units:
		if not u.dead:
			_show(u, world.allied(u.owner_id, world.me) or sees(u.grid_cell()))
	for b in world.buildings:
		if _known.has(b.uid) or world.allied(b.owner_id, world.me):
			_show(b, true)
			continue
		var plot := Rect2i(b.cell, b.def.plot(b.front))
		var middle := plot.position + plot.size / 2
		if sees(middle) or sees(plot.position) or sees(plot.end - Vector2i.ONE):
			_known[b.uid] = true
		_show(b, _known.has(b.uid))
	for a in world.companions:
		_show(a, world.allied(a.owner_id, world.me) or sees(Iso.cell_of(a.grid_pos)))
	for i in world.items:
		_show(i, knows(Iso.cell_of(i.grid_pos)))
	for trap in world.traps:
		_show(trap, world.allied(trap.owner_id, world.me) or sees(Iso.cell_of(trap.grid_pos)))
	for fx in world.effects.get_children():
		if fx is Node2D and not fx is OrderMarker:
			_show(fx, sees_point(fx.position))


## The whole map lies open: the game is over, or there is nobody left to look around.
func open() -> void:
	if _open:
		return
	_open = true
	_hide_strangers()
	for b in world.buildings:
		_show(b, true)
	create_tween().tween_property(self, "modulate:a", 0.0, 1.5)


func is_open() -> bool:
	return _open


# --- saved games ------------------------------------------------------------------------------

func to_data() -> Dictionary:
	return {"seen": _seen.get_data().compress(FileAccess.COMPRESSION_ZSTD), "known": _known.keys()}


func from_data(data: Dictionary) -> void:
	var cells: PackedByteArray = data["seen"].decompress(world.map.width * world.map.height, FileAccess.COMPRESSION_ZSTD)
	if cells.size() == world.map.width * world.map.height:
		_seen = Image.create_from_data(world.map.width, world.map.height, false, Image.FORMAT_L8, cells)
	for uid: int in data["known"]:
		_known[uid] = true
	look()
	look()
