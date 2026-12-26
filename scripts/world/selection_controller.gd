class_name SelectionController
extends Node2D
## Mouse selection and orders.
## Left click picks one unit or building, a double click on an own unit picks everybody of
## the same trade on the screen, a left drag selects a box of own units, Shift adds to the
## selection. Right click gives the order that fits what is under the cursor: attack an
## enemy, build or repair an own building (woodcutters), lay a planned road, pick up an
## animal that waits or an artefact, climb a watchtower, or move (cows: a new pasture point).
## A shepherd calls a wild animal or a cow of the bandits.
## With a building that recruits selected, a right click puts its rally flag there.
## Placement mode (start_placement) shows a ghost of a building under the
## cursor; left click lays the construction site, R turns it, right click or Esc cancels.
## The ghost turns to a road by itself when the side it faces has none.
## Attack mode (start_aiming): a left click on an enemy or their building sends the selected
## fighters there; on the ground it sends them to that place, and they fight whoever they meet on
## the way. A right click on an enemy does the first without the mode, Ctrl and a right click the
## second. The targets of the selected people, and an enemy under the cursor, carry a red mark.
## Ctrl and a digit remember the selection, the digit alone brings it back, and pressed twice it
## takes the camera there. N goes from one idle woodcutter to the next.
## Road mode (start_road): a left drag plans a road with at most one bend and the selected
## woodcutters lay it; a right click on a road takes it away, elsewhere it ends the mode.
## Palisade mode (start_wall) works the same way: the drawn line becomes construction sites,
## with a gate wherever it crosses a road.
## Clearing mode (start_clearing): the drawn line takes roads or pieces of a palisade away.
## move_selected() shows the ghost of a building that already stands; the click moves it there.
## demolish_selected() has to be called twice within a few seconds.
## Flag mode (start_flag): the next left click puts up the rally flag of the selected building.
## For an apiary the flower meadows light up, because it can stand nowhere else.
## Trap mode (start_trapping) sends the selected hunters to the clicked spots until
## every trap they can have is given out, or until right click or Esc.

signal selection_changed(selected: Array)
signal placement_changed(active: bool)

const DRAG_THRESHOLD := 8.0
const OK_TINT := Color(0.55, 1.0, 0.55, 0.6)
const BAD_TINT := Color(1.0, 0.45, 0.4, 0.55)
const MEADOW_TINT := Color(1.0, 0.85, 0.35, 0.2)
const BLOOM_TINT := Color(1.0, 0.8, 0.25, 0.3)
const FLAG_LINE := Color(1.0, 0.92, 0.7)
const PLAN_TINT := Color(1.0, 0.9, 0.6, 0.6)
const CLEAR_TINT := Color(1.0, 0.35, 0.25, 0.45)
const LEAVING := 0.45  # how much of a building shows while its new place is chosen
const TWICE := 400  # ms between two presses of a digit that take the camera there
const TIME_TO_CONFIRM := 4000  # ms between the two clicks that demolish a building

var world: World
var camera: RtsCamera
var selected: Array = []
var groups: Dictionary = {}  # digit -> the people and buildings it stands for
var placing: BuildingDef
var moving: Building  # the building that `placing` belongs to when it is moved, or null
var trapping := false
var paving := false
var walling := false
var clearing := false
var aiming := false
var flagging := false
var _shape := Input.CURSOR_ARROW
var ghost_error := ""  # why the ghost cannot stand where it is, or ""

var _last_group := 0
var _group_time := 0
var _last_idle: Unit
var _press_screen := Vector2.ZERO
var _pressing := false
var _double := false
var _marked: Array = []  # enemies with a red mark now
var _aimed: Node2D  # the enemy under the cursor that a click would attack
var _cursor := Vector2.ZERO  # where the mouse is on the screen
var _on_map := false  # false while the mouse is on a panel
var _drag_rect := Rect2()
var _ghost: Sprite2D
var _ghost_cell := Vector2i.ZERO
var _ghost_front := BuildingDef.Front.RIGHT
var _ghost_ok := false
var _road_from := GrassField.NONE  # where the road or palisade being drawn starts
var _pointed := Vector2i.ZERO  # the cell under the cursor in road, palisade and clearing mode
var _confirm_until := 0  # ms; a second demolish_selected() before that does it


func _ready() -> void:
	z_index = 100
	world.unit_died.connect(func(_u): _drop_dead())
	world.building_destroyed.connect(func(_b): _drop_dead())
	world.rally_changed.connect(func(_b): queue_redraw())
	world.building_turned.connect(func(_b): queue_redraw())
	world.building_moved.connect(func(_b): queue_redraw())


func _process(_delta: float) -> void:
	var lost := (trapping and own_hunters().is_empty()) or (is_drawing() and own_builders().is_empty()) or (aiming and own_fighters().is_empty())
	if lost or (flagging and own_recruiter() == null) or (placing != null and moving != null and not World.alive(moving)):
		cancel_placement()
	_update_marks()
	_update_cursor()
	if _shown_apiary() != null or placing != null or not own_hunters().is_empty():
		queue_redraw()  # flowers come and go while cows graze, hunters go from trap to trap


## The pointer says no where the selected people cannot walk.
func _update_cursor() -> void:
	var shape := Input.CURSOR_ARROW
	if aiming or _aimed != null:
		shape = Input.CURSOR_CROSS
	elif _on_map and placing == null and not (trapping or is_drawing() or flagging or world.finished):
		var at := camera.screen_to_world(_cursor)
		var movers := selected.any(func(n): return World.alive(n) and n is Unit and n.owner_id == world.me)
		var known := world.fog == null or world.fog.knows(Iso.cell_of(Iso.world_to_grid(at)))
		if not own_builders().is_empty() and _is_work(world.pick_building(at)):
			shape = Input.CURSOR_CAN_DROP
		elif movers and known and not world.can_walk_to(Iso.world_to_grid(at)) and world.pick(at) == null:
			shape = Input.CURSOR_FORBIDDEN
	if shape != _shape:
		_shape = shape
		Input.set_default_cursor_shape(shape)


## Something of ours to build or to mend.
func _is_work(b: Building) -> bool:
	return b != null and b.owner_id == world.me and b.needs_work()


## Every movement passes here first; those over a panel never get to _unhandled_input().
func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_on_map = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_on_map = true
		_cursor = (event as InputEventMouseMotion).position
	if world.finished:
		return
	if is_drawing():
		_line_input(event)
		return
	if aiming or flagging:
		_aim_input(event)
		return
	if placing != null or trapping:
		_placement_input(event)
		return
	if event.is_action_pressed(&"attack") and not own_fighters().is_empty():
		start_aiming()
		return
	if event.is_action_pressed(&"turn"):
		turn_selected()
		return
	if event.is_action_pressed(&"move_building"):
		move_selected()
		return
	if event.is_action_pressed(&"demolish"):
		demolish_selected()
		return
	if event.is_action_pressed(&"deselect"):
		set_selection([])
		return
	if event.is_action_pressed(&"idle"):
		select_idle()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_9:
		_on_digit(event.physical_keycode - KEY_0, event.is_command_or_control_pressed())
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_pressing = true
				_press_screen = mb.position
				_double = mb.double_click
			elif _pressing:
				_pressing = false
				_finish_left(mb.position, mb.shift_pressed)
				_drag_rect = Rect2()
				queue_redraw()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			if mb.is_command_or_control_pressed() and not own_fighters().is_empty():
				_charge(camera.screen_to_world(mb.position))
			else:
				_order(camera.screen_to_world(mb.position))
	elif event is InputEventMouseMotion and _pressing:
		var a := camera.screen_to_world(_press_screen)
		var b := camera.screen_to_world((event as InputEventMouseMotion).position)
		_drag_rect = Rect2(a, Vector2.ZERO).expand(b)
		queue_redraw()


## Something other than the selection that Esc would end first.
func is_busy() -> bool:
	return placing != null or trapping or is_drawing() or aiming or flagging


func _on_digit(digit: int, remember: bool) -> void:
	if remember:
		groups[digit] = selected.filter(func(n): return World.alive(n) and (n is Unit or n is Building) and n.owner_id == world.me)
		world.message.emit(tr("MSG_GROUP") % [digit, groups[digit].size()])
		return
	var members: Array = groups.get(digit, []).filter(func(n): return World.alive(n) and n.owner_id == world.me)
	if members.is_empty():
		return
	set_selection(members)
	var now := Time.get_ticks_msec()
	if _last_group == digit and now - _group_time < TWICE:
		camera.look_at_point(_middle_of(members))
	_last_group = digit
	_group_time = now


static func _middle_of(nodes: Array) -> Vector2:
	var sum := Vector2.ZERO
	for n in nodes:
		sum += n.position
	return sum / nodes.size()


## The next woodcutter without work; the camera goes there.
func select_idle() -> void:
	var idle := world.idle_builders()
	if idle.is_empty():
		world.message.emit(tr("MSG_NO_IDLE"))
		return
	_last_idle = idle[(idle.find(_last_idle) + 1) % idle.size()]
	set_selection([_last_idle])
	camera.look_at_point(_last_idle.position)


func _finish_left(screen_point: Vector2, additive: bool) -> void:
	var picked: Array = []
	if screen_point.distance_to(_press_screen) < DRAG_THRESHOLD:
		var hit := world.pick(camera.screen_to_world(screen_point))
		if _double and hit is Unit and hit.owner_id == world.me:
			picked.append_array(world.same_trade_in_rect(hit, camera.visible_rect()))
		elif hit != null:
			picked.append(hit)
	else:
		# The box always spans press -> release, even if a motion event was missed.
		var a := camera.screen_to_world(_press_screen)
		var b := camera.screen_to_world(screen_point)
		picked.append_array(world.units_in_rect(Rect2(a, Vector2.ZERO).expand(b)))
	if additive:
		var merged := selected.duplicate()
		for p in picked:
			if p is Unit and p.owner_id == world.me and not p in merged:
				merged.append(p)
		# Shift adds own units only; buildings and enemies replace the selection.
		set_selection(merged.filter(func(n): return n is Unit and n.owner_id == world.me))
	else:
		set_selection(picked)


## Right click: attack, build / repair or move, depending on what is under the cursor.
func _order(world_point: Vector2) -> void:
	var movers := own_units()
	if movers.is_empty():
		if own_recruiter() != null:
			_put_flag(world_point)
		return
	var foe := world.pick_enemy(world_point)
	var hit := world.pick(world_point)
	var stray := foe if foe is Cow else hit
	if world.can_be_tamed(stray, world.me) and (foe == null or movers.any(func(u): return u.def.tames)):
		_give(&"tame", [movers, stray], stray.position)
		return
	if hit is Unit:
		hit = world.pick_building(world_point)  # our people do not hide what stands behind them
	if foe != null:
		_attack(foe)
	elif hit is Companion or hit is Item:
		_give(&"fetch", [movers, hit], hit.position)
	elif hit is Building and (hit as Building).needs_work() and movers.any(func(u): return u.def.build_rate > 0.0):
		_give(&"build", [movers, hit], world_point)
	elif hit is Tower and hit.owner_id == world.me and movers.any(func(u): return not u.def.is_animal):
		_give(&"enter", [movers, hit], Iso.grid_to_world(hit.door_point()))
	elif world.road_plan.has(Iso.cell_of(Iso.world_to_grid(world_point))) and not own_builders().is_empty():
		world.orders.give(&"road", [movers])
	else:
		_give(&"move", [movers, Iso.world_to_grid(world_point)], world_point)


## Gives an order and marks its place, unless it is refused at once.
func _give(what: StringName, args: Array, mark: Vector2) -> void:
	var why: Variant = world.orders.give(what, args)
	if why == null or why is String and why == "":
		OrderMarker.spawn(world.effects, mark)
		world.sounded.emit(&"order", camera.position)
	else:
		world.sounded.emit(&"refuse", camera.position)


## The only selected thing, when it is a building of ours.
func own_building() -> Building:
	if selected.size() != 1 or not World.alive(selected[0]) or not selected[0] is Building or selected[0].owner_id != world.me:
		return null
	return selected[0]


## The same, when it recruits.
func own_recruiter() -> Building:
	var b := own_building()
	return null if b == null or b.def.recruits.is_empty() else b


## True while the player draws a line on the ground.
func is_drawing() -> bool:
	return paving or walling or clearing


## A click on the building itself takes the flag down.
func _put_flag(world_point: Vector2) -> void:
	var b := own_recruiter()
	if world.pick(world_point) == b:
		world.orders.give(&"rally", [b, b.center_grid()])
	else:
		_give(&"rally", [b, Iso.world_to_grid(world_point)], world_point)


func _charge(world_point: Vector2) -> void:
	world.orders.give(&"charge", [own_units(), Iso.world_to_grid(world_point)])
	OrderMarker.spawn_charge(world.effects, world_point)
	world.sounded.emit(&"order", camera.position)


func _attack(foe: Node2D) -> void:
	world.orders.give(&"attack", [own_units(), foe])
	OrderMarker.spawn_attack(world.effects, foe)
	world.sounded.emit(&"order", camera.position)


## Whom the selected people attack now, each enemy once.
func targets() -> Array:
	var out: Array = []
	for u in own_units():
		if u.order == Unit.Order.ATTACK and World.alive(u.target) and not u.target in out:
			out.append(u.target)
	return out


## The enemy a click would attack.
func _enemy_under_cursor() -> Node2D:
	if not _on_map or world.finished or placing != null or trapping or is_drawing() or own_fighters().is_empty():
		return null
	return world.pick_enemy(camera.screen_to_world(_cursor))


func _update_marks() -> void:
	var aimed := _enemy_under_cursor()
	if aimed != _aimed:
		_aimed = aimed
	var now := targets()
	if aimed != null and not aimed in now:
		now.append(aimed)
	for n in _marked:
		if is_instance_valid(n) and not n in now:
			n.marked = false
	for n in now:
		if not n.marked:
			n.marked = true
	_marked = now


func _exit_tree() -> void:
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)


func own_units() -> Array:
	return selected.filter(func(n): return World.alive(n) and n is Unit and n.owner_id == world.me)


func own_fighters() -> Array:
	return own_units().filter(func(u): return u.def.damage > 0)


## Selected people who can build.
func own_builders() -> Array:
	return own_units().filter(func(u): return u.def.build_rate > 0.0)


## Selected people who can set traps.
func own_hunters() -> Array:
	return own_units().filter(func(u): return u.def.trap_limit > 0)


func set_selection(nodes: Array) -> void:
	for n in selected:
		if is_instance_valid(n):
			n.selected = false
	selected = nodes.filter(func(n): return World.alive(n))
	for n in selected:
		n.selected = true
	_confirm_until = 0
	selection_changed.emit(selected)
	queue_redraw()


func _drop_dead() -> void:
	if selected.any(func(n): return not World.alive(n)):
		set_selection(selected)


# --- placement ----------------------------------------------------------------------

func start_placement(id: StringName) -> void:
	cancel_placement()
	_show_ghost(Library.building(id), Library.building(id).front)


## A new place for the selected building.
func move_selected() -> void:
	var b := own_building()
	if b == null or not world.can_move(b):
		return
	cancel_placement()
	moving = b
	b.modulate.a = LEAVING
	_show_ghost(b.def, b.front)


func _show_ghost(def: BuildingDef, front: BuildingDef.Front) -> void:
	placing = def
	_ghost_front = front
	_ghost_cell = GrassField.NONE
	if not placing.wall:  # a gate is drawn piece by piece, see _draw()
		_ghost = Library.make_building_sprite(placing, _ghost_front)
		_ghost.z_index = 50
		add_child(_ghost)
	_update_ghost(get_viewport().get_mouse_position())
	placement_changed.emit(true)


func start_trapping() -> void:
	cancel_placement()
	trapping = true
	placement_changed.emit(true)
	queue_redraw()


func start_aiming() -> void:
	cancel_placement()
	aiming = true
	_update_cursor()
	placement_changed.emit(true)


func start_flag() -> void:
	cancel_placement()
	flagging = true
	placement_changed.emit(true)


func start_road() -> void:
	cancel_placement()
	paving = true
	_point_at(get_viewport().get_mouse_position())
	placement_changed.emit(true)


func start_clearing() -> void:
	cancel_placement()
	clearing = true
	_point_at(get_viewport().get_mouse_position())
	placement_changed.emit(true)


## What the drawn line would take away.
func drawn_clearing() -> Array[Vector2i]:
	return world.things_to_clear(_road_from if _road_from != GrassField.NONE else _pointed, _pointed)


func start_wall() -> void:
	cancel_placement()
	walling = true
	_point_at(get_viewport().get_mouse_position())
	placement_changed.emit(true)


## The palisade being drawn, see World.plan_wall().
func drawn_wall() -> Array:
	return world.plan_wall(world.road_line(_road_from if _road_from != GrassField.NONE else _pointed, _pointed))


## Turns the only selected building to the road on its other side.
func turn_selected() -> void:
	var b := own_building()
	if b == null or b.def.wall:
		return
	world.orders.give(&"turn_building", [b])


## The first call only asks, see asks_to_confirm(); the second one takes the building down.
func demolish_selected() -> void:
	var b := own_building()
	if b == null:
		return
	if not asks_to_confirm():
		_confirm_until = Time.get_ticks_msec() + TIME_TO_CONFIRM
		return
	_confirm_until = 0
	world.orders.give(&"demolish", [b])


func asks_to_confirm() -> bool:
	return Time.get_ticks_msec() < _confirm_until


## Traps the selected hunters can still be sent to set in one go.
func traps_left() -> int:
	var left := 0
	for u in own_hunters():
		left += maxi(0, u.def.trap_limit - u.trap_spots.size())
	return left


func cancel_placement() -> void:
	if _ghost != null:
		_ghost.queue_free()
		_ghost = null
	if World.alive(moving):
		moving.modulate.a = 1.0
	moving = null
	if placing != null or trapping or is_drawing() or aiming or flagging:
		placing = null
		clearing = false
		aiming = false
		flagging = false
		_update_cursor()
		trapping = false
		paving = false
		walling = false
		_road_from = GrassField.NONE
		placement_changed.emit(false)
	queue_redraw()


func _placement_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"deselect"):
		cancel_placement()
	elif event.is_action_pressed(&"turn") and placing != null:
		_turn_ghost(placing.next_front(_ghost_front))
		_check_ghost()
	elif event is InputEventMouseMotion:
		_update_ghost((event as InputEventMouseMotion).position)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			cancel_placement()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if trapping:
				_trap_at(Iso.world_to_grid(camera.screen_to_world(mb.position)))
				return
			_update_ghost(mb.position)
			if place_at(_ghost_cell):
				cancel_placement()


func _aim_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"deselect"):
		cancel_placement()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			cancel_placement()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if flagging:
				if own_recruiter() != null:
					_put_flag(camera.screen_to_world(mb.position))
				cancel_placement()
				return
			var foe := world.pick_enemy(camera.screen_to_world(mb.position))
			if foe == null:
				_charge(camera.screen_to_world(mb.position))
			else:
				_attack(foe)
			cancel_placement()


func _line_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"deselect"):
		cancel_placement()
	elif event is InputEventMouseMotion:
		_point_at((event as InputEventMouseMotion).position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		_point_at(mb.position)
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_road_from = _pointed
		elif mb.button_index == MOUSE_BUTTON_LEFT and _road_from != GrassField.NONE:
			var from := _road_from
			_road_from = GrassField.NONE
			if clearing:
				_clear_line(from, _pointed, camera.screen_to_world(mb.position))
				return
			var cells := world.road_line(from, _pointed)
			world.orders.give(&"wall" if walling else &"plan_road", [cells, own_builders()])
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			if _road_from != GrassField.NONE:
				_road_from = GrassField.NONE  # not this one after all
			elif clearing:
				cancel_placement()
			elif walling:
				var piece: Wall = world.walls.get(_pointed)
				if piece != null:
					world.orders.give(&"demolish", [piece])
				else:
					cancel_placement()
			elif world.map.is_road(_pointed) or world.road_plan.has(_pointed):
				world.orders.give(&"remove_road", [_pointed])
			else:
				cancel_placement()


## A click on a house selects it and asks whether to demolish it.
func _clear_line(from: Vector2i, to: Vector2i, world_point: Vector2) -> void:
	if world.things_to_clear(from, to).is_empty() and from == to:
		var b := world.pick_building(world_point)
		if b != null and b.owner_id == world.me:
			cancel_placement()
			set_selection([b])
			demolish_selected()
			return
	world.orders.give(&"clear", [from, to])


func _point_at(screen_point: Vector2) -> void:
	_pointed = Iso.cell_of(Iso.world_to_grid(camera.screen_to_world(screen_point)))
	queue_redraw()


func _trap_at(point: Vector2) -> void:
	world.orders.give(&"trap", [own_hunters(), point])
	if traps_left() == 0:
		cancel_placement()


## Lays the site and sends the selected woodcutters to build it, or moves the building. Returns
## false when it cannot stand there.
func place_at(origin: Vector2i) -> bool:
	var why := world.can_place(placing, origin, _ghost_front, moving)
	if why == "" and moving == null and not world.bank.can_afford(placing.cost):
		why = "ERR_NO_MILK"
	if why != "":
		world.message.emit(tr(why))
	elif moving != null:
		world.orders.give(&"move_building", [moving, origin, _ghost_front])
	else:
		world.orders.give(&"place", [placing.id, origin, _ghost_front, own_builders()])
	return why == ""


## Cells in bloom that would feed the apiary being placed, if it stood where the ghost is.
func ghost_flowers() -> Array[Vector2i]:
	var plot := Rect2i(_ghost_cell, placing.plot(_ghost_front))
	return world.flowers_near(Vector2(plot.position) + Vector2(plot.size) * 0.5).filter(
			func(c): return not plot.has_point(c))


## The player's apiary when it is the only thing selected.
func _shown_apiary() -> Apiary:
	if selected.size() != 1 or not World.alive(selected[0]) or not selected[0] is Apiary:
		return null
	return selected[0]


func _update_ghost(screen_point: Vector2) -> void:
	if placing == null:
		return
	var g := Iso.world_to_grid(camera.screen_to_world(screen_point))
	var fp := placing.plot(_ghost_front)
	var at := Vector2i(floori(g.x - fp.x * 0.5 + 0.5), floori(g.y - fp.y * 0.5 + 0.5))
	if at != _ghost_cell:
		_ghost_cell = at
		if world.can_place(placing, at, _ghost_front, moving) == "ERR_NEEDS_ROAD":
			for side in placing.sides():
				if world.can_place(placing, at, side, moving) != "ERR_NEEDS_ROAD":
					_turn_ghost(side)
					break
	_check_ghost()


func _turn_ghost(side: BuildingDef.Front) -> void:
	_ghost_front = side
	if _ghost != null:
		_ghost.queue_free()
		_ghost = Library.make_building_sprite(placing, side)
		_ghost.z_index = 50
		add_child(_ghost)
	else:
		_update_ghost(get_viewport().get_mouse_position())  # its plot lies across now


func _check_ghost() -> void:
	ghost_error = world.can_place(placing, _ghost_cell, _ghost_front, moving)
	if ghost_error == "" and moving == null and not world.bank.can_afford(placing.cost):
		ghost_error = "ERR_NO_MILK"
	_ghost_ok = ghost_error == ""
	if _ghost != null:
		_ghost.position = Iso.grid_to_world(Vector2(_ghost_cell + placing.plot(_ghost_front)))
		_ghost.modulate = OK_TINT if _ghost_ok else BAD_TINT
	queue_redraw()


func _draw_cells(cells: Array[Vector2i], colour: Color) -> void:
	for c in cells:
		draw_colored_polygon(PackedVector2Array([
			Iso.grid_to_world(Vector2(c)),
			Iso.grid_to_world(Vector2(c.x + 1, c.y)),
			Iso.grid_to_world(Vector2(c.x + 1, c.y + 1)),
			Iso.grid_to_world(Vector2(c.x, c.y + 1)),
		]), colour)


func _draw() -> void:
	if placing != null and placing.makes_honey:
		_draw_cells(world.flower_meadow.filter(func(c): return world.pathfinder.is_walkable(c) and not world.map.is_road(c)), MEADOW_TINT)
		if _ghost_ok:
			_draw_cells(ghost_flowers(), BLOOM_TINT)
	var apiary := _shown_apiary()
	if apiary != null and apiary.constructed:
		_draw_cells(world.flowers_near(apiary.center_grid(), apiary), BLOOM_TINT)
	for b in selected:
		if World.alive(b) and b is Building and b.owner_id == world.me and not b.def.wall and not b.def.decor:
			_draw_entrance(b.cell, b.def, b.front)
	_draw_flag()
	for hunter in own_hunters():
		for spot in hunter.trap_spots:
			Trap.draw_picture(self, Iso.grid_to_world(spot), PLAN_TINT)
	if trapping:
		var at := get_global_mouse_position()
		Trap.draw_picture(self, at, OK_TINT if world.can_trap(Iso.world_to_grid(at)) else BAD_TINT)
	if paving:
		var line := world.road_line(_road_from if _road_from != GrassField.NONE else _pointed, _pointed)
		_draw_cells(line.filter(world.can_road), Color(OK_TINT, 0.4))
		_draw_cells(line.filter(func(c): return not world.can_road(c) and not world.map.is_road(c)), Color(BAD_TINT, 0.4))
	if walling:
		_draw_wall()
	if clearing:
		_draw_cells(drawn_clearing(), CLEAR_TINT)
	if _drag_rect.has_area():
		draw_rect(_drag_rect, Color(0.95, 0.8, 0.4, 0.12), true)
		draw_rect(_drag_rect, Color(0.95, 0.8, 0.4, 0.9), false, 2.0 / camera.zoom.x)
	if placing != null:
		var c := _ghost_cell
		var fp := placing.plot(_ghost_front)
		var pts := PackedVector2Array([
			Iso.grid_to_world(Vector2(c)),
			Iso.grid_to_world(Vector2(c.x + fp.x, c.y)),
			Iso.grid_to_world(Vector2(c + fp)),
			Iso.grid_to_world(Vector2(c.x, c.y + fp.y)),
		])
		draw_colored_polygon(pts, Color(0.3, 0.9, 0.3, 0.25) if _ghost_ok else Color(0.9, 0.25, 0.2, 0.3))
		pts.append(pts[0])
		draw_polyline(pts, Color(0.95, 0.9, 0.6) if _ghost_ok else Color(1, 0.5, 0.4), 2.0, true)
		if placing.needs_road:  # the cells that decide: one of them must be a road
			var front := placing.front_cells(c, _ghost_front)
			_draw_cells(front.filter(world.map.is_road), Color(OK_TINT, 0.35))
			_draw_cells(front.filter(func(f): return not world.map.is_road(f)), Color(BAD_TINT, 0.35))
		if placing.wall:
			_draw_gate(c, _ghost_front, OK_TINT if _ghost_ok else BAD_TINT)
		elif not placing.decor:
			_draw_entrance(c, placing, _ghost_front)


## An arrow at the front of a building: where people come out. From behind the door is hidden.
func _draw_entrance(origin: Vector2i, def: BuildingDef, side: BuildingDef.Front) -> void:
	var plot := Vector2(def.plot(side))
	var out: Vector2 = [Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT, Vector2.UP][side]
	var along := Vector2(absf(out.y), absf(out.x)) * 0.32
	var edge := Vector2(origin) + plot * 0.5 + out * plot * 0.5
	var points := PackedVector2Array()
	for p: Vector2 in [edge + out * 0.15 - along, edge + out * 0.65, edge + out * 0.15 + along]:
		points.append(Iso.grid_to_world(p))
	draw_polyline(points, Color(0.1, 0.07, 0.05, 0.7), 11.0, true)
	draw_polyline(points, FLAG_LINE, 6.0, true)


## The rally flag of the selected building, with a line from its door.
func _draw_flag() -> void:
	var b := own_recruiter()
	if b == null or b.rally == Building.NOWHERE:
		return
	var from := Iso.grid_to_world(b.door_point())
	var to := Iso.grid_to_world(b.rally)
	draw_dashed_line(from, to, Color(FLAG_LINE, 0.85), 4.0, 14.0, true, true)
	draw_set_transform(to, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 14.0, Color(0.1, 0.07, 0.05, 0.4))
	draw_set_transform(Vector2.ZERO)
	var picture := Library.texture("flag")
	var info := Library.visual("flag")
	var scale := float(info["scale"])
	draw_texture_rect(picture, Rect2(to - Vector2(info["anchor"][0], info["anchor"][1]) * scale, picture.get_size() * scale), false)


## The palisade under the cursor: the pieces it would get, and the cells it cannot use.
func _draw_wall() -> void:
	var line := world.road_line(_road_from if _road_from != GrassField.NONE else _pointed, _pointed)
	var used := {}
	var gates := []
	var plan := world.plan_wall(line)
	for part in plan:
		if part[0] == &"gate":
			gates.append(part)
			for i in 3:
				used[part[1] + i * Wall.along(part[2])] = false
		else:
			used[part[1]] = true
	_draw_cells(line.filter(func(c): return not used.has(c) and not world.walls.has(c)), Color(BAD_TINT, 0.4))
	var cells := used.keys().filter(func(c): return used[c])
	cells.sort_custom(func(a, b): return a.x + a.y < b.x + b.y)
	for c: Vector2i in cells:
		var sides := Wall.COLUMN.keys().filter(func(side): return used.has(c + side) or world.walls.has(c + side))
		Wall.draw_stakes(self, Iso.grid_to_world(Iso.cell_center(c)), c, sides, 1.0, Wall.EVERY_SIDE, true, OK_TINT)
	for part in gates:
		_draw_gate(part[1], part[2], OK_TINT)


func _draw_gate(origin: Vector2i, side: BuildingDef.Front, tint: Color) -> void:
	for i in 3:
		var cell := origin + i * Wall.along(side)
		Wall.draw_gate(self, Iso.grid_to_world(Iso.cell_center(cell)), (i - 1) * Wall.along(side), side, true, 1.0, tint)
