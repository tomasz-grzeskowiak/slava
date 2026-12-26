class_name Shepherd
extends Unit
## Looks after cows and does not fight. Our cows within the reach of their care graze faster
## (World.care_for()); with a sheepdog the care reaches farther and the cows walk faster too.
## The head shepherd has a larger circle, richer milk and calls animals from afar. The beekeeper
## also cares for beehives (World.honey_care()) and never strays from an apiary near the post.
## With no order a shepherd takes a dog that waits nearby and then follows the herd that
## grazes around the place where they were sent last.
## TAME: they walk up to a wild animal or a cow of the bandits and whistle, see World.tame().

const HERD := 9.0        # cells; the herd is every cow of ours that belongs this near to the post
const CLOSE_TO_HERD := 1.8
const HIVES_WELL_IN := 2.8  # cells; so much farther would the circle still reach the apiary
const CALM_FOR := 0.5    # seconds an animal stands still after it noticed the shepherd


func command_move(point: Vector2) -> void:
	super.command_move(point)
	guard_post = point


## How far (cells) the care reaches now.
func care_radius() -> float:
	return def.aura_radius + (companion.def.aura_bonus if companion != null else 0.0)


func _has_own_ideas() -> bool:
	return World.is_village(owner_id)


func _idle_think() -> void:
	if order != Order.NONE or post != null:
		return
	var animal := world.thing_for(self, grid_pos)
	if animal != null:
		command_fetch(animal, true)
		return
	var herd := world.herd_of(guard_post, HERD, false, owner_id)
	var middle := guard_post
	if not herd.is_empty():
		middle = Vector2.ZERO
		for cow in herd:
			middle += cow.grid_pos / herd.size()
	elif def.aura_honey <= 1.0:
		return
	if def.aura_honey > 1.0:
		var hives := world.apiary_near(guard_post, HERD, owner_id)
		if hives != null:  # as near to the herd as the bees allow
			middle = hives.center_grid() + (middle - hives.center_grid()).limit_length(def.aura_radius - HIVES_WELL_IN)
	# Near enough to reach them all, but not in their way.
	if grid_pos.distance_to(middle) > CLOSE_TO_HERD and (not is_walking() or path[-1].distance_to(middle) > CLOSE_TO_HERD):
		var spot := middle + (grid_pos - middle).limit_length(CLOSE_TO_HERD * 0.7)
		if world.may_search():
			walk_to(spot)


## Nobody else defends the herd here: runs home, or to the barn when the home is gone.
func _on_hurt(_attacker: Node2D) -> void:
	if order == Order.MOVE:
		return
	var shelter := home if World.alive(home) else world._first_building(&"barn", owner_id)
	_end_order()
	if shelter != null and walk_to(shelter.door_point()):
		order = Order.MOVE  # guard_post stays: later they go back to the herd


## Calls an animal that is not ours.
func command_tame(animal: Node2D) -> void:
	if not world.can_be_tamed(animal, owner_id):
		return
	leave_post()
	_end_order()
	order = Order.TAME
	target = animal
	_repath = 0.0


func _tick_own(delta: float) -> void:
	if order != Order.TAME:
		_end_order()
		return
	if act_time < 0.0:
		if not world.can_be_tamed(target, owner_id):
			_end_order()
			return
		if grid_pos.distance_to(World.target_point(target)) > def.call_reach:
			_chase(delta)
			return
		path.clear()
	if World.alive(target):
		_face(World.target_point(target))
		target.stand_still(CALM_FOR)
	if _act("Whistle", "whistle", delta * def.call_rate) and world.can_be_tamed(target, owner_id):
		var err := world.tame(self, target)
		if err != "":
			world.say(owner_id, tr(err))
	if act_time < 0.0:
		_end_order()


# --- presentation -------------------------------------------------------------

func _draw() -> void:
	if selected and not dead and post == null:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
		var radius := care_radius() * AnimalFigure.CELL_LENGTH
		draw_circle(Vector2.ZERO, radius, Color(0.95, 0.9, 0.55, 0.07))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 96, Color(0.95, 0.85, 0.5, 0.65), 3.0, true)
		draw_set_transform(Vector2.ZERO)
	super._draw()


func status_text() -> String:
	var text := super.status_text()
	if order == Order.TAME and World.alive(target):
		text = tr("STATE_TAME") % target.display_name
	var cows := world.herd_of(grid_pos, care_radius(), true, owner_id).size()
	text += "\n" + tr("HUD_CARE") % [cows, roundi(def.aura_appetite * 100.0 - 100.0)]
	if def.aura_milk > 1.0:
		text += "\n" + tr("HUD_CARE_MILK") % roundi(def.aura_milk * 100.0 - 100.0)
	if def.aura_honey > 1.0:
		var hives := world.buildings.filter(func(b): return b is Apiary and not b.dead and b.owner_id == owner_id and cares_for(b)).size()
		text += "\n" + tr("HUD_CARE_HONEY") % [hives, roundi(def.aura_honey * 100.0 - 100.0)]
	return text


## True when the middle of a building is in the circle.
func cares_for(b: Building) -> bool:
	return grid_pos.distance_to(b.center_grid()) <= care_radius()
