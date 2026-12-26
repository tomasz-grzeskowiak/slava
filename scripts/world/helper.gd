class_name Helper
extends Unit
## People who help the fighters: herbalists and musicians. Sent to attack together with
## fighters, they do not run ahead: they stay a few steps behind one of them (FOLLOW), and when
## that one falls, behind another. When the fight is over, they stop.

const BEHIND := 2.4       # cells
const LOOK_FOR := 10.0    # cells; how far a new leader may be
const FIGHT_OVER := 2.0   # seconds without a fight after which nobody is followed any more

var leader: Unit

var _quiet := 0.0


func command_follow(fighter: Unit) -> void:
	if not World.alive(fighter):
		return
	leave_post()
	if order != Order.FOLLOW:
		_end_order()
	_new_order()
	order = Order.FOLLOW
	leader = fighter
	_quiet = 0.0
	_repath = 0.0


func _tick_own(delta: float) -> void:
	if order != Order.FOLLOW:
		_end_order()
		return
	if World.alive(leader) and leader.order == Order.ATTACK:
		_quiet = 0.0
	else:
		_quiet += delta
		var next := world.fighter_near(self, LOOK_FOR)
		if next != null:
			leader = next
			_quiet = 0.0
		elif _quiet > FIGHT_OVER or not World.alive(leader):
			_end_order()
			return
	_stay_near(leader.grid_pos, BEHIND, delta)


## Walks towards a point until it is this near.
func _stay_near(point: Vector2, distance: float, delta: float) -> void:
	if grid_pos.distance_to(point) <= distance:
		path.clear()
		_face(point)
		return
	_repath -= delta
	if (_repath <= 0.0 or path.is_empty()) and world.may_search():
		_repath = 0.5
		walk_to(point)


func status_text() -> String:
	if order == Order.FOLLOW and World.alive(leader):
		return super.status_text().replace(tr(def.role_key), tr("STATE_FOLLOW") % leader.display_name)
	return super.status_text()


## The circle of a song or of healing on the ground, for a selected helper.
func _draw_circle(radius: float, colour: Color) -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, radius * AnimalFigure.CELL_LENGTH, Color(colour, 0.07))
	draw_arc(Vector2.ZERO, radius * AnimalFigure.CELL_LENGTH, 0.0, TAU, 96, Color(colour, 0.65), 3.0, true)
	draw_set_transform(Vector2.ZERO)
