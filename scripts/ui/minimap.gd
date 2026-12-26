class_name Minimap
extends Control
## The whole map in the corner of the screen: people, herds and houses as dots, and the part that
## the camera shows. A click or a drag moves the camera there. A place under attack blinks.

const WIDTH := 252.0
const OURS := Color("f4e4b0")
const COWS := Color("ffffff")
const FOES := Color("e0452f")
const WILD := Color("5b4636")
const INK := Color("241812")
const ALARM_TIME := 4.0
const REFRESH := 0.2

var world: World
var camera: RtsCamera
var _area := Rect2()
var _picture: Texture2D
var _alarms: Dictionary = {}  # place -> seconds left
var _wait := 0.0
var _cover: ColorRect  # the fog of war
var _marks: Control    # what lies above it: alarms and the frame of the screen


func setup(game_world: World, game_camera: RtsCamera) -> void:
	world = game_world
	camera = game_camera
	_area = world.world_bounds()
	_picture = world.map.small_picture(world.setup.is_skirmish() or (world.quest != null and world.quest.is_elsewhere()))
	custom_minimum_size = Vector2(WIDTH, roundf(WIDTH * _area.size.y / _area.size.x))
	clip_contents = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	world.attacked.connect(_on_attacked)
	if world.fog != null:
		_cover = ColorRect.new()
		_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
		_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_cover)
	_marks = Control.new()
	_marks.set_anchors_preset(Control.PRESET_FULL_RECT)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	add_child(_marks)


func _on_attacked(node: Node2D) -> void:
	if not world.allied(node.owner_id, world.me) or not world.map.in_bounds(Iso.cell_of(World.target_point(node))):
		return
	var place := _place(node.position)
	for known: Vector2 in _alarms:
		if known.distance_to(place) < 12.0:
			_alarms[known] = maxf(_alarms[known], ALARM_TIME * 0.5)  # one beat for one fight
			return
	_alarms[place] = ALARM_TIME


## From the world to this small picture.
func _place(point: Vector2) -> Vector2:
	return (point - _area.position) / _area.size * size


func to_world(point: Vector2) -> Vector2:
	return _area.position + point / size * _area.size


func _process(delta: float) -> void:
	for place in _alarms.keys():
		_alarms[place] -= delta
		if _alarms[place] <= 0.0:
			_alarms.erase(place)
	_wait -= delta
	if _wait <= 0.0:
		_wait = REFRESH
		queue_redraw()
		_marks.queue_redraw()
		if _cover != null:
			_cover.material = world.fog.make_material(_area, 0.0)
			_cover.visible = not world.fog.is_open()


func _gui_input(event: InputEvent) -> void:
	var held: bool = event is InputEventMouseMotion and (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT != 0
	var pressed: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if held or pressed:
		camera.look_at_point(to_world(event.position))
		queue_redraw()
	accept_event()


func _draw() -> void:
	if world == null:
		return
	if _picture != null:
		draw_texture_rect(_picture, Rect2(Vector2.ZERO, size), false)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color(world.terrain.look["grass"][1]))
	for b in world.buildings:
		if not b.dead and not b.def.decor and not FogOfWar.hides(b):
			var half := 1.5 if b.def.wall else 3.5
			_square(_place(b.position), half, _colour(b.owner_id))
	for u in world.units:
		if not u.dead and u.visible and not FogOfWar.hides(u):
			_dot(_place(u.position), COWS if u.def.is_animal else OURS, u.owner_id)


func _draw_marks() -> void:
	if world.quest != null and not world.finished:
		var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.005)
		for i in world.quest.goals().size():
			if not world.quest.reached[i]:
				for point in world.quest.where(world.quest.goals()[i]):
					var at := _place(Iso.grid_to_world(point))
					_marks.draw_arc(at, 6.5 + beat, 0.0, TAU, 20, INK, 4.0, true)
					_marks.draw_arc(at, 6.5 + beat, 0.0, TAU, 20, Hud.AMBER, 2.0, true)
	for place: Vector2 in _alarms:
		var beat := fmod(_alarms[place], 0.8) / 0.8
		_marks.draw_arc(place, 5.0 + 9.0 * (1.0 - beat), 0.0, TAU, 20, Color(FOES, beat), 2.0, true)
	var seen := camera.visible_rect()
	var frame := Rect2(_place(seen.position), seen.size / _area.size * size).intersection(Rect2(Vector2.ONE, size - Vector2.ONE * 2.0))
	_marks.draw_rect(frame.grow(1.0), Color(INK, 0.7), false, 1.0)
	_marks.draw_rect(frame, OURS, false, 1.5)


func _colour(owner: int) -> Color:
	return OURS if owner == World.PLAYER and world.me == World.PLAYER else World.colour_of(owner)


func _dot(at: Vector2, colour: Color, owner: int) -> void:
	if owner == World.WILD:
		colour = WILD
	elif owner != world.me or (world.me != World.PLAYER and colour != COWS):
		colour = _colour(owner)
	draw_circle(at, 2.7, INK)
	draw_circle(at, 1.8, colour)


func _square(at: Vector2, half: float, colour: Color) -> void:
	draw_rect(Rect2(at - Vector2.ONE * (half + 1.0), Vector2.ONE * (half + 1.0) * 2.0), INK)
	draw_rect(Rect2(at - Vector2.ONE * half, Vector2.ONE * half * 2.0), colour)
