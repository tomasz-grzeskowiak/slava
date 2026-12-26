class_name Building
extends Node2D
## A building on a rectangle of cells. Recruitment buildings hold four unit
## places (SlotPool) and train one recruit at a time. A new building starts as
## a construction site: woodcutters add work until it is finished. The front, with the
## door, faces one of the four sides; huts have a road there. Recruits go from the door to the
## rally flag, if there is one.

var uid := 0
var def: BuildingDef
var owner_id := 0
var world: World
const CHARRED := Color(0.76, 0.67, 0.66)
const TARGET_RED := Color(0.95, 0.3, 0.22)
const NOWHERE := Vector2.INF
const COLLAPSE := 1.5  # seconds until a destroyed building is gone
const RUINS_STAY := 40.0
const MOVED := 0.5  # a building that was moved is half built already
const SOLD_FOR := 0.5  # the part of the price that a finished building is still worth

var cell := Vector2i.ZERO
var front := BuildingDef.Front.RIGHT
var plot := Vector2i.ONE  # size in cells, as it lies now
var slots: SlotPool
var queue: Array[StringName] = []  # units and companions in training
var progress := 0.0  # recruitment progress of queue[0], 0..1
var hp := 1
var dead := false
var constructed := true
var build_progress := 1.0
var display_name := ""
var rally := NOWHERE  # where new people and animals go, see World.set_rally()
var protected := 0.0  # seconds left under the care of Svarog's hammer
var selected := false:
	set(value):
		selected = value
		queue_redraw()
		_overlay.queue_redraw()
var marked := false:  # the target of the selected people, see SelectionController
	set(value):
		marked = value
		queue_redraw()
		_overlay.queue_redraw()

var _sprite: Sprite2D
var _pennant: Pennant  # in a skirmish: whose house it is
var _overlay := Node2D.new()  # drawn above the sprite: health and build bars
var _flash := 0.0
var _mended := 0.0  # the part of the next health point that is ready
var _health_before := 0  # of a building that was moved; 0 = it has never been finished
var _protection := 0.0
var _death_time := -1.0
var _shade: HouseShade  # the shadow, it lies in World.shades
var _base_offset := Vector2.ZERO
var _stage := ""  # the picture of the building site on display, or ""


func setup(game_world: World, building_def: BuildingDef, at: Vector2i, side: BuildingDef.Front, owner: int, finished := true) -> void:
	world = game_world
	uid = world.new_uid()
	def = building_def
	owner_id = owner
	cell = at
	front = side
	plot = def.plot(side)
	slots = SlotPool.new(def.slots)
	display_name = tr(def.name_key)
	name = "%s_%d" % [def.id, uid]
	_make_picture()
	if world.setup.is_skirmish() and World.is_village(owner) and not (def.wall or def.decor):
		_pennant = Pennant.new()
		_pennant.colour = World.colour_of(owner)
		add_child(_pennant)
		_stand()
	add_child(_overlay)
	_overlay.draw.connect(_draw_overlay)
	constructed = finished
	build_progress = 1.0 if finished else 0.0
	hp = def.max_hp if finished else maxi(1, def.max_hp / 10)
	_update_look()


func _make_picture() -> void:
	_stand()


## Places the node on the front (lowest on screen) corner of the plot, so y-sorting works.
func _stand() -> void:
	position = Iso.grid_to_world(Vector2(cell + plot))
	if _pennant != null:  # beside the left corner of the plot
		_pennant.position = Iso.grid_to_world(Vector2(cell.x + 0.1, cell.y + plot.y - 0.1)) - position
	if _sprite == null:
		_dress()
		_sprite.material = world.terrain.grass_look()
		_shade = HouseShade.of(_sprite, position)
		world.shades.add_child(_shade)
		tree_exiting.connect(_shade.queue_free)
	_dress()


func footprint_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in plot.y:
		for x in plot.x:
			out.append(cell + Vector2i(x, y))
	return out


func occupies(c: Vector2i) -> bool:
	return c.x >= cell.x and c.y >= cell.y and c.x < cell.x + plot.x and c.y < cell.y + plot.y


func front_cells() -> Array[Vector2i]:
	return def.front_cells(cell, front)


## The cell in front of the door. When only the other end of the front touches a road,
## people use that one.
func door_cell() -> Vector2i:
	var cells := front_cells()
	var door := cells[def.door]
	if world.map.is_road(door):
		return door
	for c in cells:
		if world.map.is_road(c):
			return c
	return door


## Grid point in front of the building where units appear and cows give milk.
func door_point() -> Vector2:
	var door := door_cell()
	var walkable := world.pathfinder.nearest_walkable(door, 3)
	return Iso.cell_center(walkable if walkable != GrassField.NONE else door)


## Shows the front on another side, see World.turn_building().
func turn(side: BuildingDef.Front) -> void:
	front = side
	_dress()
	_update_look()


## Stands on another plot from now on, see World.move_building(). People have to put a house up
## again; until then it is a site that keeps its places, its queue and the damage it had.
func settle(at: Vector2i, side: BuildingDef.Front) -> void:
	cell = at
	front = side
	plot = def.plot(side)
	if not def.decor:
		if constructed:
			_health_before = hp
		constructed = false
		build_progress = minf(build_progress, MOVED)
		hp = clampi(_site_health(), 1, _full_health())
		_stage = _site()
	_stand()
	_update_look()
	_overlay.queue_redraw()


## The picture of the building from this side, or of its site while it is being built.
func _dress() -> void:
	var picture := Library.make_building_sprite(def, front) if _stage == "" else Library.make_sprite(_stage)
	if _stage != "" and front % 2 == BuildingDef.Front.LEFT:  # painted with the opening on the right
		Library.mirror(picture)
	if _sprite == null:
		_sprite = picture
		add_child(_sprite)
	else:
		_sprite.region_enabled = false
		for property in ["texture", "flip_h", "offset", "scale"]:
			_sprite.set(property, picture.get(property))
		picture.free()
	_base_offset = _sprite.offset
	if _sprite.material != null:
		var id := def.picture(front) if _stage == "" else _stage
		_sprite.material.set_shader_parameter(&"height", float(Library.visual(id).get("grass", 1e4)))
		var roof := Library.roof(id)
		_sprite.material.set_shader_parameter(&"has_roof", not roof.is_empty())
		_sprite.material.set_shader_parameter(&"roof", roof)


## Corners of the side of the roof that can be seen, in pixels from the node: both ends of the
## ridge, then the eaves from right to left. Empty when the picture has none.
func roof_points() -> PackedVector2Array:
	if _sprite == null or _stage != "":
		return []
	return Transform2D(0.0, _sprite.scale, 0.0, _base_offset * _sprite.scale) * Library.roof(def.picture(front))


## The picture of the site for the work done so far, or "" for a finished building.
func _site() -> String:
	if constructed or def.sites.is_empty():
		return ""
	return def.sites[mini(int(build_progress * def.sites.size()), def.sites.size() - 1)]


func center_grid() -> Vector2:
	return Vector2(cell) + Vector2(plot) * 0.5


func rect_grid() -> Rect2:
	return Rect2(Vector2(cell), Vector2(plot))


func can_recruit(unit_id: StringName) -> String:
	if not constructed:
		return "ERR_NOT_BUILT"
	if unit_id in def.companions:
		return "" if companions_kept() < def.companion_slots else "ERR_NO_PERCH"
	if not unit_id in def.recruits:
		return "ERR_CANNOT_RECRUIT"
	if not slots.has_free():
		return "ERR_NO_SLOT"
	return ""


## Animals from this building, wherever they are now, and those still in training.
func companions_kept() -> int:
	var n := queue.filter(func(id): return id in def.companions).size()
	return n + world.companions.filter(func(c): return c.home == self).size()


# --- construction and damage ------------------------------------------------------

func needs_work() -> bool:
	return not dead and (not constructed or hp < def.max_hp)


## Work from builders. Finishes a construction site, or repairs at half speed.
func add_work(amount: float) -> void:
	if dead:
		return
	if not constructed:
		build_progress = minf(1.0, build_progress + amount / maxf(0.1, def.build_time))
		hp = maxi(hp, mini(_site_health(), _full_health()))
		if build_progress >= 1.0:
			constructed = true
			hp = _full_health()
			_health_before = 0
			world.building_finished(self)
		_update_look()
	else:
		_mended += amount * def.max_hp / def.build_time * 0.5
		hp = mini(def.max_hp, hp + int(_mended))
		_mended -= int(_mended)
	_overlay.queue_redraw()


func _site_health() -> int:
	return int(def.max_hp * (0.1 + 0.9 * build_progress))


## Health when the work on the site is done. Moving a house does not repair it.
func _full_health() -> int:
	return _health_before if _health_before > 0 else def.max_hp


## The part of the price that comes back when the player takes the building down: all of it for
## a site that was never finished, else half, and less for a damaged one.
func worth() -> float:
	if not constructed and _health_before == 0:
		return 1.0
	return SOLD_FOR * maxi(hp, _health_before) / def.max_hp


func take_damage(amount: int, attacker: Node2D) -> void:
	if dead:
		return
	if World.is_village(owner_id) and protected <= 0.0:
		world.ask_for_ward(self)
	hp -= maxi(1, roundi(amount * (1.0 - _protection))) if protected > 0.0 else amount
	_flash = 0.15
	_overlay.queue_redraw()
	if hp <= 0:
		world.destroy_building(self, attacker)
	else:
		world.notify_attacked(self)


## Blows take less of its health for a while.
func protect(share: float, seconds: float) -> void:
	protected = seconds
	_protection = share
	_overlay.queue_redraw()


## `ruined` = destroyed by an enemy; the player's own people clean up after themselves.
func start_collapse(ruined := true) -> void:
	dead = true
	selected = false
	queue.clear()
	_death_time = 0.0
	_overlay.queue_redraw()
	if ruined and def.ruins != "" and constructed:
		_leave_ruins()


## The house sinks into its own ruins, which stay for a while. Nothing stands in anybody's
## way any more, and a new building on the plot clears them, see World.spawn_building().
func _leave_ruins() -> void:
	var house: Sprite2D = _sprite.duplicate()
	add_child(house)
	house.modulate = Color(0.45, 0.4, 0.35)
	create_tween().tween_property(house, "modulate:a", 0.0, COLLAPSE)
	_flash = 0.0
	_stage = def.ruins
	_dress()
	_sprite.modulate = Color.WHITE
	_shade.follow(_sprite, position)


func tick(delta: float) -> void:
	if protected > 0.0:
		protected -= delta
		if protected <= 0.0:
			_overlay.queue_redraw()
	if dead or not constructed or queue.is_empty():
		return
	progress += delta / maxf(0.1, Library.trainee(queue[0]).recruit_time)
	if progress >= 1.0:
		progress = 0.0
		var id: StringName = queue.pop_front()
		if id in def.companions:
			world.spawn_companion(id, world.waiting_place(self), owner_id, self)
		else:
			if World.is_village(owner_id):
				world.village(owner_id).recruited += 1
			world.send_out(world.spawn_unit(id, door_point(), owner_id, self))


# --- presentation -------------------------------------------------------------------

func _process(delta: float) -> void:
	if _death_time >= 0.0:
		_death_time += delta
		var ruined := _stage != "" and _stage == def.ruins
		var stay := RUINS_STAY if ruined else 0.0
		modulate = Color(Color.WHITE if ruined else Color(0.45, 0.4, 0.35), clampf(stay + COLLAPSE - _death_time, 0.0, 1.0))
		_shadow().modulate.a = modulate.a
		if _death_time >= stay + COLLAPSE:
			queue_free()
		return
	if _flash > 0.0:
		_flash -= delta
		_update_look()


## What lies in World.shades for this building.
func _shadow() -> CanvasItem:
	return _shade


func _update_look() -> void:
	if _stage != _site():
		_stage = _site()
		_dress()
	# Without pictures of the site the building rises from the ground: only the lower part of
	# it shows, growing with the work done.
	var size := _sprite.texture.get_size()
	if not constructed and _stage == "":
		var shown := size.y * clampf(0.12 + 0.88 * build_progress, 0.0, 1.0)
		_sprite.region_enabled = true
		_sprite.region_rect = Rect2(0.0, size.y - shown, size.x, shown)
		_sprite.offset = _base_offset + Vector2(0.0, size.y - shown)
	elif _sprite.region_enabled:
		_sprite.region_enabled = false
		_sprite.offset = _base_offset
	_shade.follow(_sprite, position)
	if not constructed and _stage == "":
		_sprite.modulate = Color(0.92, 0.85, 0.72, 0.92)
	elif _flash > 0.0:
		_sprite.modulate = Color(1.0, 0.6, 0.55)
	else:
		_sprite.modulate = _paint()
	queue_redraw()


## The colour of a finished building: the bandits build with charred wood.
func _paint() -> Color:
	return CHARRED if owner_id == World.ENEMY and (def.wall or def.garrison > 0) else Color.WHITE


func _plot_points() -> PackedVector2Array:
	var corners := [Vector2(cell), Vector2(cell.x + plot.x, cell.y), Vector2(cell + plot), Vector2(cell.x, cell.y + plot.y)]
	var pts := PackedVector2Array()
	for c in corners:
		pts.append(Iso.grid_to_world(c) - position)
	return pts


func _draw() -> void:
	if dead:
		return
	var pts := _plot_points()
	if not constructed and _stage == "":
		draw_colored_polygon(pts, Color(0.45, 0.33, 0.2, 0.45))
	if selected or marked:
		pts.append(pts[0])
		draw_polyline(pts, World.colour_of(owner_id) if world.allied(owner_id, world.me) else TARGET_RED, 2.5, true)


func _draw_overlay() -> void:
	if dead:
		return
	if marked:  # corners of a frame around the whole picture
		var frame := pick_rect()
		frame.position -= position
		for i in 4:
			var corner := frame.position + frame.size * Vector2(i % 2, i / 2)
			var inwards := Vector2(1 - 2 * (i % 2), 1 - 2 * (i / 2)) * 28.0
			_overlay.draw_polyline(PackedVector2Array([corner + Vector2(inwards.x, 0.0), corner, corner + Vector2(0.0, inwards.y)]), TARGET_RED, 5.0, true)
	var top := _picture_top()
	var w := _bar_width()
	if protected > 0.0:  # a golden line around the plot
		var pts := _plot_points()
		pts.append(pts[0])
		_overlay.draw_polyline(pts, Color(1.0, 0.78, 0.25, 0.9), 5.0, true)
	if not constructed:
		_overlay.draw_rect(Rect2(-w / 2, top, w, 8), Color(0.1, 0.07, 0.05, 0.85))
		_overlay.draw_rect(Rect2(-w / 2 + 1, top + 1, (w - 2) * build_progress, 6), Color(0.9, 0.7, 0.3))
	elif selected or marked or hp < def.max_hp:
		var fill := Color(0.45, 0.75, 0.3) if world.allied(owner_id, world.me) else Color(0.85, 0.32, 0.24)
		_overlay.draw_rect(Rect2(-w / 2, top, w, 7), Color(0.1, 0.07, 0.05, 0.85))
		_overlay.draw_rect(Rect2(-w / 2 + 1, top + 1, (w - 2) * clampf(float(hp) / def.max_hp, 0.0, 1.0), 5), fill)


## Where the health bar lies above the node: over the roof, or over the part already built.
func _picture_top() -> float:
	return _base_offset.y * _sprite.scale.y + 10.0 if constructed else _sprite.offset.y * _sprite.scale.y - 14.0


func _bar_width() -> float:
	return 90.0


func pick_rect() -> Rect2:
	var size := _sprite.texture.get_size() * _sprite.scale
	var top_left := position + _base_offset * _sprite.scale
	return Rect2(top_left, size).grow_individual(-size.x * 0.08, -size.y * 0.05, -size.x * 0.08, 0.0)


## True when a click at this point hits the building: the empty corners beside the roof belong
## to whatever is behind them. A few pixels off is close enough.
func covers(point: Vector2) -> bool:
	if not pick_rect().has_point(point):
		return false
	for near: Vector2 in [Vector2.ZERO, Vector2(6, 0), Vector2(-6, 0), Vector2(0, 6), Vector2(0, -6)]:
		if _sprite.is_pixel_opaque((point + near - position) / _sprite.scale):
			return true
	return false


func status_text() -> String:
	if not constructed:
		return tr("HUD_UNDER_CONSTRUCTION") % int(build_progress * 100.0) + "\n" + tr("HUD_WORKERS") % workers()
	return role_text()


## What it is for. The same thing in the hands of the bandits needs other advice.
func role_text() -> String:
	return tr(def.role_key + "_ENEMY" if def.buildable and not world.allied(owner_id, world.me) and (def.wall or def.garrison > 0) else def.role_key)


## People who work on this building now.
func workers() -> int:
	var n := 0
	for u in world.units:
		if u.working and u.order == Unit.Order.BUILD and u.target == self:
			n += 1
	return n
