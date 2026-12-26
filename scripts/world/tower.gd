class_name Tower
extends Building
## A watchtower. One person can stand in it: from up there they see and shoot farther, and
## nobody can hit them. Bandits go for the tower instead; when it falls, the person is back
## on the ground.
## The person is drawn between two layers: the whole tower, and its railing, posts and roof
## once more in front (tools/make_defences.py).

const GUEST_SCALE := 0.72  # the painted platform is lower than a person

var guest: Unit
var _front_layer: Sprite2D
var _floor := Vector2.ZERO  # where the feet of a person are, in pixels from the node


func _make_picture() -> void:
	super._make_picture()
	y_sort_enabled = true
	_overlay.z_index = 1
	_front_layer = Library.make_sprite("defence_tower_front")
	_front_layer.position.y = 0.2  # sorted in front of the person, who stands at 0.1
	add_child(_front_layer)
	var info := Library.visual(def.visual_id)
	_floor = Vector2(info["floor"][0], info["floor"][1]) * float(info["scale"])
	_dress_layer()


## The railing and the roof look the same from the front and from the back.
func _dress_layer() -> void:
	if _front_layer.flip_h != def.is_mirrored(front):
		Library.mirror(_front_layer)
		_floor.x = -_floor.x


func turn(side: BuildingDef.Front) -> void:
	super.turn(side)
	_dress_layer()
	if guest != null:
		_place_guest()


func settle(at: Vector2i, side: BuildingDef.Front) -> void:
	super.settle(at, side)
	_dress_layer()


func has_room() -> bool:
	return constructed and not dead and guest == null


func take_in(person: Unit) -> void:
	guest = person
	person.post = self
	person.grid_pos = center_grid()
	_place_guest()


## The person climbs down to the foot of the ladder.
func let_out() -> void:
	var person := guest
	guest = null
	person.post = null
	person.grid_pos = door_point()
	person.stand_at(Iso.grid_to_world(person.grid_pos))
	queue_redraw()


func _place_guest() -> void:
	guest.stand_at(position + Vector2(0.0, 0.1), _floor, GUEST_SCALE)


func _update_look() -> void:
	super._update_look()
	_front_layer.visible = constructed
	_front_layer.modulate = _sprite.modulate


func _draw() -> void:
	super._draw()
	if guest != null and guest.selected and not selected:
		var pts := _plot_points()
		pts.append(pts[0])
		draw_polyline(pts, Color(0.95, 0.78, 0.35), 2.5, true)


func status_text() -> String:
	if not constructed:
		return super.status_text()
	if not world.allied(owner_id, world.me):
		return role_text()
	return role_text() + "\n" + (tr("HUD_TOWER_EMPTY") if guest == null else tr("HUD_TOWER_GUEST") % [guest.display_name, tr(guest.def.name_key).to_lower()])
