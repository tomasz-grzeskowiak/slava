class_name Wall
extends Building
## A piece of the palisade: one cell of stakes, or a gate three cells long whose middle own
## people and animals can walk through. Neighbouring pieces join up by themselves. Others have
## to break through, see GridPathfinder.Who.STORMER. The player can also leave a gate open,
## then everybody walks in, or keep it shut, then nobody does.
## A wall is thin, so its parts are sorted by the line they stand on, not by the corner of
## the plot: whoever stands behind is hidden, whoever stands in front is not.
## Pictures: tools/make_defences.py.

enum Mode { AUTO, OPEN, SHUT }

const OPEN_FOR := 1.7        # the gate opens when somebody of ours is this near (cells)
const LOOK_EVERY := 0.2
const POST_EVERY := 4        # a carved post in every fourth cell of a straight wall
const AWAY_Y := Vector2i(0, -1)
const TOWARDS_Y := Vector2i(0, 1)
const AWAY_X := Vector2i(-1, 0)
const TOWARDS_X := Vector2i(1, 0)
const COLUMN := {AWAY_Y: 0, TOWARDS_Y: 1, AWAY_X: 2, TOWARDS_X: 3}  # in the picture

const STAKES_HEIGHT := 118.0  # for the shadow
const GATE_HEIGHT := 190.0
const EVERY_SIDE := [AWAY_X, AWAY_Y, TOWARDS_X, TOWARDS_Y]  # from the back to the front

var mode := Mode.AUTO  # of a gate, see World.set_gate()
var open := false
var _pieces: Array[Node2D] = []  # one for each cell, sorted on their own
var _ground_shade := Node2D.new()
var _look := 0.0


func _make_picture() -> void:
	position = Iso.grid_to_world(center_grid())
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_overlay.z_index = 1
	for c in footprint_cells():
		var piece := Node2D.new()
		piece.position = Iso.grid_to_world(Iso.cell_center(c)) - position
		piece.draw.connect(_draw_piece.bind(piece, c))
		add_child(piece)
		_pieces.append(piece)
	_ground_shade.position = position
	_ground_shade.material = Shades.material_of_wall()
	_ground_shade.draw.connect(_draw_shade)
	world.shades.add_child(_ground_shade)
	tree_exiting.connect(_ground_shade.queue_free)


## The direction in which a wall with its front on `side` runs.
static func along(side: BuildingDef.Front) -> Vector2i:
	return TOWARDS_Y if side == BuildingDef.Front.RIGHT else TOWARDS_X


func is_gate() -> bool:
	return plot != Vector2i.ONE


## What a finished piece is for those who walk here.
func barrier(c: Vector2i) -> GridPathfinder.Barrier:
	if c != passage() or mode == Mode.SHUT:
		return GridPathfinder.Barrier.PALISADE
	return GridPathfinder.Barrier.NONE if mode == Mode.OPEN else GridPathfinder.Barrier.GATE


## The cell people walk through, or NONE for stakes.
func passage() -> Vector2i:
	return cell + plot / 2 if is_gate() else GrassField.NONE


func tick(delta: float) -> void:
	_look -= delta
	if _look > 0.0 or not is_gate() or not constructed or dead:
		return
	_look = LOOK_EVERY
	var middle := center_grid()
	var wanted := mode == Mode.OPEN
	if mode == Mode.AUTO:
		wanted = world.units.any(func(u): return not u.dead and u.post == null and world.allied(u.owner_id, owner_id) and u.grid_pos.distance_to(middle) < OPEN_FOR)
	if wanted != open:
		open = wanted
		redraw()


func redraw() -> void:
	queue_redraw()
	_overlay.queue_redraw()
	_ground_shade.queue_redraw()
	for piece in _pieces:
		piece.queue_redraw()


# --- presentation -------------------------------------------------------------------

func _shown() -> float:
	return clampf(0.15 + 0.85 * build_progress, 0.0, 1.0) if not constructed else 1.0


func _update_look() -> void:
	var tint := _paint()
	if not constructed:
		tint = Color(0.92, 0.85, 0.72, 0.92)
	elif _flash > 0.0:
		tint = Color(1.0, 0.6, 0.55)
	for piece in _pieces:
		piece.modulate = tint
	redraw()


func _draw_piece(piece: Node2D, c: Vector2i) -> void:
	var sides := world.wall_sides(c)
	if not is_gate():
		draw_stakes(piece, Vector2.ZERO, c, sides, _shown())
		return
	draw_stakes(piece, Vector2.ZERO, c, sides, _shown(), [AWAY_X, AWAY_Y], false)
	draw_gate(piece, Vector2.ZERO, c - passage(), front, open, _shown())
	draw_stakes(piece, Vector2.ZERO, c, sides, _shown(), [TOWARDS_X, TOWARDS_Y], false)


func _shadow() -> CanvasItem:
	return _ground_shade


func _draw_shade() -> void:
	if dead:
		return
	for c in footprint_cells():
		var middle := Iso.cell_center(c)
		var tall := (GATE_HEIGHT if is_gate() else STAKES_HEIGHT) * _shown()
		for side: Vector2i in world.wall_sides(c):
			if is_gate() and open and (c + side == passage() or c == passage()):
				continue  # daylight in the doorway
			Shades.draw_wall(_ground_shade, Iso.grid_to_world(middle) - position, Iso.grid_to_world(middle + Vector2(side) * 0.5) - position, tall)


## Half a cell of stakes towards each side in `sides`, and a post where they do not simply
## run straight on. `shown` is the part that stands already, from the ground up.
static func draw_stakes(on: CanvasItem, at: Vector2, c: Vector2i, sides: Array, shown := 1.0, only := EVERY_SIDE, with_post := true, tint := Color.WHITE) -> void:
	var info := Library.visual("defence_palisade")
	var picture := Library.texture("defence_palisade")
	var size := Vector2(info["tile"][0], info["tile"][1])
	var scale := float(info["scale"])
	var ground := float(info["ground"])
	var row := posmod(c.x * 5 + c.y * 3, int(info["variants"]))
	for side: Vector2i in only:
		if side == TOWARDS_X and with_post and _has_post(c, sides):
			_draw_post(on, at, info, picture, scale, shown, tint)
		if not side in sides:
			continue
		var region := Rect2(Vector2(COLUMN[side], row) * size, size)
		var place := Vector2(0.0 if side in [AWAY_Y, TOWARDS_X] else -size.x, -ground)
		_draw_risen(on, picture, at, region, place, scale, shown, tint)


static func _has_post(c: Vector2i, sides: Array) -> bool:
	var straight: bool = sides.size() == 2 and sides[0] == -sides[1]
	return not straight or posmod(c.x + c.y, POST_EVERY) == 0


static func _draw_post(on: CanvasItem, at: Vector2, info: Dictionary, picture: Texture2D, scale: float, shown: float, tint: Color) -> void:
	var r: Array = info["post"]
	_draw_risen(on, picture, at, Rect2(r[0], r[1], r[2], r[3]), -Vector2(info["post_foot"][0], info["post_foot"][1]), scale, shown, tint)


## Only the lower part of a picture: a wall under construction rises from the ground.
static func _draw_risen(on: CanvasItem, picture: Texture2D, at: Vector2, region: Rect2, place: Vector2, scale: float, shown: float, tint: Color) -> void:
	var hidden := region.size.y * (1.0 - shown)
	region = region.grow_individual(0.0, -hidden, 0.0, 0.0)
	on.draw_texture_rect_region(picture, Rect2(at + (place + Vector2(0.0, hidden)) * scale, region.size * scale), region, tint)


## The part of the gate that stands on one of its three cells: `step` is where that cell lies
## from the passage. The picture shows a gate along y; along x it is the mirror image.
static func draw_gate(on: CanvasItem, at: Vector2, step: Vector2i, side: BuildingDef.Front, opened: bool, shown := 1.0, tint := Color.WHITE) -> void:
	var info := Library.visual("defence_gate")
	var scale := float(info["scale"])
	var size := Vector2(info["size"][0], info["size"][1])
	var anchor := Vector2(info["anchor"][0], info["anchor"][1])
	var half := Iso.TILE_W * 0.25 / scale  # half a cell of the wall in the picture
	var along := step.x + step.y  # -1: away, 1: towards the player
	var left := 0.0 if along == 1 else anchor.x + (-half if along == 0 else half)
	var right := size.x if along == -1 else anchor.x + (half if along == 0 else -half)
	var region := Rect2(left + (size.x if opened else 0.0), 0.0, right - left, size.y)
	# From this cell to the middle one, where the anchor of the picture is.
	var middle := at - Iso.grid_to_world(Vector2(step))
	var place := Vector2(left, 0.0) - anchor
	var hidden := size.y * (1.0 - shown)
	region = region.grow_individual(0.0, -hidden, 0.0, 0.0)
	if side == BuildingDef.Front.RIGHT:
		on.draw_texture_rect_region(Library.texture("defence_gate"), Rect2(middle + (place + Vector2(0.0, hidden)) * scale, region.size * scale), region, tint)
	else:
		on.draw_set_transform(middle, 0.0, Vector2(-1.0, 1.0))
		on.draw_texture_rect_region(Library.texture("defence_gate"), Rect2((place + Vector2(0.0, hidden)) * scale, region.size * scale), region, tint)
		on.draw_set_transform(Vector2.ZERO)


func _height() -> float:
	return 230.0 if is_gate() else 140.0


func _picture_top() -> float:
	return -_height() * _shown() - 6.0


func _bar_width() -> float:
	return 90.0 if is_gate() else 46.0


func covers(point: Vector2) -> bool:
	return pick_rect().has_point(point)


func status_text() -> String:
	if not is_gate() or not constructed or not world.allied(owner_id, world.me):
		return super.status_text()
	return tr(["GATE_AUTO", "GATE_OPEN", "GATE_SHUT"][mode])


func pick_rect() -> Rect2:
	var width := 150.0 if is_gate() else 58.0
	return Rect2(position + Vector2(-width * 0.5, -_height() * 0.85), Vector2(width, _height() * 0.85 + 12.0))
