class_name Unit
extends Node2D
## A unit on the map: a person or an animal. Logic runs in grid space in tick();
## the node position is only its projection for drawing and picking. What the
## player sees is up to `view`, which reads the state below.
##
## Orders: MOVE (walk, ignore enemies), ATTACK (chase and hit a unit or
## building), BUILD (work on a construction site or repair), TRAP (hunters: set traps
## on the chosen spots), FETCH (take an artefact from the ground or call an animal companion
## that waits), ROAD (lay the planned road, cell by cell), ENTER (climb a watchtower),
## TAME (shepherds: call an animal that is not ours), HEAL (herbalists: go to somebody wounded),
## FOLLOW (herbalists and musicians: stay behind a fighter).
## With no order our people look for enemies in sight, then for something useful to do nearby:
## a better artefact to pick up, a damaged building to repair (woodcutters). After such an
## errand they walk back to where they stood. Bandits ask the EnemyDirector.
##
## An attack is a swing: it starts when the target is in reach, and the blow lands
## (or the arrow leaves) on the frame marked in the motion clip.

enum Order { NONE, MOVE, ATTACK, BUILD, TRAP, FETCH, ROAD, ENTER, TAME, HEAL, FOLLOW }

## A target may step back this far (cells) during a swing and still be hit.
const THERE := 2.0  # cells; a charge ends this near to its place
const AT_THE_WALL := 2.0  # cells; so near a wall that is in the way becomes the target
const SWING_SLACK := 0.6
const LATE := 0.07  # seconds; at most so much of a step goes over to the next blow
const TRAP_REACH := 0.43  # the clip puts the trap this far (cells) in front of the feet
const ROAD_REACH := 0.7    # a woodcutter lays a road cell from this close
const WORK_REACH := 0.6    # builders reach a wall of the building from this close
const LADDER_REACH := 0.7
const CALL_REACH := 1.6   # an animal comes when called from this close
const TAKE_REACH := 0.5   # a hand reaches this far (cells) to the ground
const TAKE_RATE := 1.6    # bending down plays faster than setting a trap, the same clip
const AIM_WAIT := 1.5     # seconds a careful archer waits for an enemy who may come closer
const NOWHERE := Vector2.INF

var uid := 0
var def: UnitDef
var owner_id := 0
var world: World
var home: Building
var grid_pos := Vector2.ZERO
var path := PackedVector2Array()
var hp := 1
var dead := false
var display_name := ""
## People: the outfit (an actor of the MotionLibrary). Animals: the coat (a skin of the
## AnimalLibrary).
var visual_id := ""
## People only. The face stays with the person for life, whatever the outfit.
var face_id := ""
var gender := "m"
var order := Order.NONE
var target: Node2D  # Unit or Building for ATTACK / BUILD / ENTER, Item or Companion for FETCH
var work_spot := Vector2.ZERO  # where this builder stands by the building
var post: Tower  # the watchtower this person stands in
var trap_spots: Array[Vector2] = []  # where traps are still to be set
var road_cell := GrassField.NONE  # the piece of road this woodcutter works on
var companion: Companion
var item: Item  # the artefact this person carries
var refused: Array[Node2D] = []  # things the player took from this person: not picked up again without an order
var slowed := 0.0  # seconds left with a raven's arrow in the leg
var held := 0.0  # seconds left in a trap: cannot walk, can still fight
var cursed := 0.0  # seconds left under the curse of a witch: weaker and slower
# What the music of the village does to this person, see World._sing().
var song_rate := 1.0
var song_pace := 1.0
var song_guard := 0.0
## Enemy AI role: "guard" stays near guard_post, "raid" hunts the player's herd, "burn" goes for
## the houses, "seize" for a place, "escort" walks with a cart. A "captive" waits for us.
var ai_mode := ""
## Somebody of the story, who still has something to say: leaves a lost fight wounded, but alive.
var in_story := false
var guard_post := Vector2.ZERO
var kills := 0
var selected := false:
	set(value):
		selected = value
		queue_redraw()
		if post != null:
			post.queue_redraw()
var marked := false:  # the target of the selected people, see SelectionController
	set(value):
		marked = value
		queue_redraw()

# State that the view shows.
var view: UnitView
var facing := Vector2.RIGHT  # grid space
var walked := 0.0            # cells covered so far; drives the steps
var pace := 0.0              # current walking speed in cells per second
var stride := 1.0            # cows with a sheepdog near walk faster than usual
var working := false         # building or repairing right now
var swing_clip := ""
var swing_time := -1.0       # seconds into the attack clip, or -1
var act_clip := ""           # setting a trap or calling an animal
var act_time := -1.0         # seconds into that clip, or -1
# The simulation moves in steps; the picture is drawn between the last two of them.
var _place := Vector2.ZERO
var _last_place := Vector2.ZERO
var _last_walked := 0.0

var _own_idea := false  # what the unit does now it chose itself, nobody ordered it
var _errand_from := NOWHERE  # where to go back to after small jobs nearby
var march: March  # with whom to arrive, on the way to a far target
var _storm: Node2D  # what to go on attacking after a fight with its defenders or a wall
var _charge_to := NOWHERE  # where to go fighting whoever is on the way, see command_charge()
var still := 0.0  # seconds since the last step
var _wait := 0.0
var _slow_share := 0.0
var _weak_share := 0.0  # how much weaker the curse makes every blow
var _leash_origin := Vector2.ZERO
var _cooldown := 0.0
var _repath := 0.0
var _think := 0.0
var _swing_rate := 1.0
var _swing_landed := false
var _shooting := false  # this swing sends an arrow or a javelin
var _swings := 0
var _calm := 0.0  # seconds since the last blow, given or taken
var _healed := 0.0


## `look` picks the appearance: a face id for people, a coat for animals.
func setup(game_world: World, unit_def: UnitDef, at: Vector2, owner: int, rng: RandomNumberGenerator, look := "", given_name := "") -> void:
	world = game_world
	uid = world.new_uid()
	def = unit_def
	owner_id = owner
	grid_pos = at
	guard_post = at
	hp = def.max_hp
	if def.is_animal:
		visual_id = look if look != "" else world.pick_coat(def)
		gender = def.visual_genders[0]
	else:
		if look != "" and not MotionLibrary.has_face(look):
			push_warning("Unknown face %s" % look)
			look = ""
		face_id = look if look != "" else world.pick_face(def, owner)
		world.meet(face_id)
		if given_name == "" and World.is_village(owner) and not world.village(owner).is_computer():
			given_name = Library.character_name(face_id)
		gender = MotionLibrary.face_gender(face_id)
		visual_id = def.outfit_for(gender)
	if given_name != "":
		display_name = given_name
	elif not World.is_village(owner):
		display_name = tr("HUD_WILD_NAME") % tr(def.name_key) if owner == World.WILD else tr(def.name_key)
	elif def.is_animal:
		display_name = Library.random_name(gender, rng, String(def.id))
	else:
		display_name = world.pick_name(gender)
	name = "%s_%d" % [def.id, uid]
	facing = Vector2.RIGHT if uid % 2 == 0 else Vector2.DOWN
	_think = rng.randf() * 0.4
	view = UnitView.create(self)
	add_child(view)
	_place = Iso.grid_to_world(grid_pos)
	_last_place = _place
	position = _place


# --- simulation -----------------------------------------------------------

func tick(delta: float) -> void:
	if dead:
		return
	_last_place = _place
	_last_walked = walked
	_cooldown -= delta * song_rate
	held = maxf(0.0, held - delta)
	if cursed > 0.0:
		cursed = maxf(0.0, cursed - delta)
		queue_redraw()
	if slowed > 0.0:
		slowed = maxf(0.0, slowed - delta)
		queue_redraw()
	still = 0.0 if is_walking() else still + delta
	working = false
	_recover(delta)
	if not _ply_trade(delta):
		_tick_order(delta)
	if (order == Order.NONE or is_on_errand() or is_charging() and order == Order.MOVE) and _has_own_ideas():
		_think -= delta
		if _think <= 0.0:
			_think = 0.4
			_idle_think()
	_follow_path(delta)
	if post == null:
		_place = Iso.grid_to_world(grid_pos)
		position = _place


func _tick_order(delta: float) -> void:
	match order:
		Order.MOVE:
			if not is_walking():
				order = Order.NONE
			elif not def.is_animal:
				world.take_in_passing(self)
		Order.ATTACK:
			_tick_attack(delta)
		Order.BUILD:
			_tick_build(delta)
		Order.TRAP:
			_tick_trap(delta)
		Order.FETCH:
			if target is Item:
				_tick_take(delta)
			else:
				_tick_fetch(delta)
		Order.ROAD:
			_tick_road(delta)
		Order.ENTER:
			_tick_enter(delta)
		Order.TAME, Order.HEAL, Order.FOLLOW:
			_tick_own(delta)


## Whoever has not fought for a while slowly gets well.
func _recover(delta: float) -> void:
	_calm += delta
	if not is_recovering():
		_healed = 0.0
		return
	_healed += def.max_hp * world.economy.heal_share * delta
	if _healed >= 1.0:
		_healed -= 1.0
		hp += 1
		queue_redraw()


## The wounds of a leader stay, so that a storm that failed was not for nothing.
func is_recovering() -> bool:
	return hp < def.max_hp and _calm >= world.economy.heal_after and def.yields <= 0.0


## A blow given or taken: this unit is in a fight.
func disturb() -> void:
	_calm = 0.0


## Finds something to do without an order.
func _has_own_ideas() -> bool:
	return def.damage > 0


## Orders that only some trades know: TAME, HEAL, FOLLOW.
func _tick_own(_delta: float) -> void:
	_end_order()


## What a trade does besides its orders: herbalists heal and curse. True while busy with it.
func _ply_trade(_delta: float) -> bool:
	return false


func _idle_think() -> void:
	if owner_id == World.ENEMY:
		world.enemy_ai.think(self)
		return
	if owner_id == World.WILD:
		return  # a captive waits
	var foe := world.nearest_enemy(self, sight())
	if foe != null and (post == null or world.gap(self, foe) <= reach()):
		attack(foe, true)
	elif World.alive(_storm):
		attack(_storm)
	elif is_charging():
		_go_on_charging()
	elif order == Order.NONE and post == null:
		_look_for_errand()


func is_charging() -> bool:
	return _charge_to != NOWHERE


## Nobody of the enemy is in sight: houses come next, then the rest of the way.
func _go_on_charging() -> void:
	var house := world.nearest_enemy_house(self, sight())
	if house != null:
		attack(house, true)
		_storm = house
	elif order != Order.MOVE:
		if grid_pos.distance_to(_charge_to) > THERE and walk_to(_charge_to):
			order = Order.MOVE
		else:
			_charge_to = NOWHERE


## Busy with something nearby that nobody asked for. An enemy in sight comes first.
func is_on_errand() -> bool:
	return _own_idea and order in [Order.BUILD, Order.FETCH, Order.HEAL]


## Somebody else does it: the person goes back to where they were.
func leave_errand() -> void:
	if is_on_errand():
		_end_order()


## Nothing to do: takes a useful thing that lies nearby or, being a woodcutter, repairs a
## damaged building. When there is nothing left, walks back to the old place.
func _look_for_errand() -> void:
	var from := grid_pos if _errand_from == NOWHERE else _errand_from
	var thing := world.thing_for(self, from)
	var site := world.building_to_mend(self, from) if thing == null else null
	if thing != null:
		command_fetch(thing, true)
	elif site != null:
		command_build(site, true)
	else:
		if _errand_from != NOWHERE and grid_pos.distance_to(from) > 1.0:
			command_move(from)
		_errand_from = NOWHERE
		return
	_errand_from = from


## How far this unit sees, with the help of its companion and of a watchtower.
func sight() -> int:
	return def.sight + (companion.def.sight_bonus if companion != null else 0) + (post.def.garrison_sight if post != null else 0)


## How far this unit hits or shoots.
func reach() -> float:
	var own := def.attack_range * (1.0 + (item.longer_reach() if item != null else 0.0))
	return own + (post.def.garrison_range if post != null and def.ranged else 0.0)


func _tick_attack(delta: float) -> void:
	if swing_time >= 0.0:
		_tick_swing(delta)
		if swing_time >= 0.0 or order != Order.ATTACK:
			return  # otherwise the next blow may start in the same step
	if not World.alive(target):
		_end_order()
		return
	if target is Unit and (target as Unit).post != null:
		target = (target as Unit).post  # they climbed a tower meanwhile
	if _own_idea and grid_pos.distance_to(_leash_origin) > sight() + 3.0:
		# Do not chase a fleeing enemy across the map; go back instead.
		if World.alive(_storm):
			attack(_storm)
			return
		var back := _leash_origin
		_end_order()
		if not is_charging():
			command_move(back)
		return
	if world.gap(self, target) <= reach():
		path.clear()
		_face(World.target_point(target))
		if _cooldown <= 0.0:
			_start_swing()
	elif post != null and _own_idea:
		_end_order()  # nobody leaves the tower without an order
	elif _own_idea and _wait > 0.0:
		if not (target is Unit and (target as Unit).is_walking()):
			_wait -= delta  # let them come: a step would spoil the aim
		_face(World.target_point(target))
		if world.gap(self, target) > sight():
			_end_order()
	else:
		leave_post()
		_chase(delta)


func _start_swing() -> void:
	var close := def.melee_to > 0.0 and post == null and world.gap(self, target) <= def.melee_to
	_shooting = def.ranged and not close
	var clips := def.melee_clips if close else def.attack_clips
	swing_clip = clips[_swings % clips.size()]
	_swings += 1
	_swing_landed = false
	disturb()
	var pause := def.melee_cooldown if close else def.attack_cooldown
	# A clip longer than the time between attacks plays faster.
	_swing_rate = maxf(def.attack_rate, MotionLibrary.length(swing_clip) / pause)
	# The blow was due a little before this step. Without the rest of that time people would strike
	# more slowly in a game with longer steps: an axeman by a twentieth.
	var late := clampf(-_cooldown, 0.0, LATE)
	_cooldown = pause - late
	swing_time = late * _swing_rate


## The blow lands on its frame; after that the swing is finished even if the target
## has fallen. If somebody else kills the target first, the swing is dropped at once.
func _tick_swing(delta: float) -> void:
	if not _swing_landed and not World.alive(target):
		_cooldown = 0.0
		_end_order()
		return
	swing_time += delta * _swing_rate * song_rate
	if not _swing_landed and swing_time >= MotionLibrary.hit_time(swing_clip):
		_swing_landed = true
		if World.alive(target) and (_shooting or world.gap(self, target) <= def.melee_reach() + SWING_SLACK):
			world.strike(self, target)
	if swing_time >= MotionLibrary.length(swing_clip):
		swing_time = -1.0


func is_shooting() -> bool:
	return _shooting


## A blow with a shield: for a moment this unit can neither walk nor fight.
func stagger(seconds: float) -> void:
	swing_time = -1.0
	_cooldown = maxf(_cooldown, seconds)
	held = maxf(held, seconds)


func _tick_build(delta: float) -> void:
	if not World.alive(target) or not (target as Building).needs_work():
		if _own_idea:
			_end_order()  # what comes next, _look_for_errand() decides
			return
		var next := world.next_site(self, target is Wall)
		if next == null or not command_build(next):
			_end_order()
		return
	var b := target as Building
	if world.gap(self, b) <= WORK_REACH and (path.is_empty() or grid_pos.distance_to(work_spot) < 0.2):
		path.clear()
		working = true
		_face(b.center_grid())
		b.add_work(work_rate(b.constructed) * delta)
		return
	_repath -= delta
	if (_repath <= 0.0 or path.is_empty()) and world.may_search():
		_repath = 0.6
		work_spot = world.work_spot(self, b)
		walk_to(work_spot)


## Work per second on a building: a new one or, when `mending`, a damaged one.
func work_rate(mending: bool) -> float:
	return def.build_rate * (1.0 + (item.def.repair_bonus if mending and item != null else 0.0))


## Walks to the ladder of a watchtower and climbs up, unless somebody else was quicker.
func _tick_enter(delta: float) -> void:
	var tower := target as Tower
	if not World.alive(tower) or not tower.has_room():
		_end_order()
		return
	if grid_pos.distance_to(tower.door_point()) <= LADDER_REACH:
		_end_order()
		world.enter_tower(self, tower)
		return
	_repath -= delta
	if (_repath <= 0.0 or path.is_empty()) and world.may_search():
		_repath = 0.6
		if not walk_to(tower.door_point()):
			_end_order()


## Takes the nearest planned cell, lays it, and goes on until the whole road is done.
func _tick_road(delta: float) -> void:
	if not world.village(owner_id).road_plan.has(road_cell):
		road_cell = world.next_road_cell(self)
		_repath = 0.0
		if road_cell == GrassField.NONE:
			_end_order()
			return
	var spot := Iso.cell_center(road_cell)
	if grid_pos.distance_to(spot) <= ROAD_REACH:
		path.clear()
		working = true
		_face(spot)
		world.work_on_road(road_cell, def.build_rate * (1.0 + (item.def.road_bonus if item != null else 0.0)) * delta, owner_id)
		return
	_repath -= delta
	if (_repath <= 0.0 or path.is_empty()) and world.may_search():
		_repath = 0.6
		if not walk_to(spot):
			world.cancel_road(road_cell)  # nobody can get there


## Goes from spot to spot. The trap appears when the clip lets go of it.
func _tick_trap(delta: float) -> void:
	if trap_spots.is_empty():
		_end_order()
		return
	if act_time < 0.0:
		var d := grid_pos.distance_to(trap_spots[0])
		if d > TRAP_REACH + 0.07:
			_repath -= delta
			if (_repath <= 0.0 or path.is_empty()) and world.may_search():
				_repath = 0.6
				if not walk_to(trap_spots[0]):
					trap_spots.pop_front()
			return
		path.clear()
		_face(trap_spots[0])
		var ahead := grid_pos + facing * TRAP_REACH
		if world.can_trap(ahead):
			trap_spots[0] = ahead
	if _act("Trap_Place", "arm_trap", delta):
		world.add_trap(self, trap_spots[0])
	if act_time < 0.0:
		trap_spots.pop_front()


## Walks up to a waiting animal and calls it.
func _tick_fetch(delta: float) -> void:
	var animal := target as Companion
	if act_time < 0.0:
		if not World.alive(animal) or not animal.is_waiting():
			_end_order()
			return
		if grid_pos.distance_to(animal.grid_pos) > CALL_REACH:
			_chase(delta)
			return
		path.clear()
		_face(animal.grid_pos)
	if _act("Companion_Call", "call", delta) and World.alive(animal) and animal.is_waiting():
		world.pick_up(self, animal)
	if act_time < 0.0:
		_end_order()


## Walks up to an artefact, bends down and takes it.
func _tick_take(delta: float) -> void:
	var thing := target as Item
	if act_time < 0.0:
		if not thing.is_lying():
			_end_order()  # somebody else was quicker
			return
		if grid_pos.distance_to(thing.grid_pos) > TAKE_REACH:
			_chase(delta)
			return
		path.clear()
		_face(thing.grid_pos)
	if _act("Trap_Place", "arm_trap", delta * TAKE_RATE) and thing.is_lying():
		world.take_item(self, thing)
	if act_time < 0.0:
		_end_order()


## Plays a motion once: act_time runs to the end of the clip and becomes -1 again.
## Returns true in a step in which the clip's event happens; some clips have it twice.
func _act(clip: String, event: String, delta: float) -> bool:
	act_clip = clip
	var before := maxf(0.0, act_time)
	act_time = before + delta
	var happened := false
	for moment in MotionLibrary.event_times(clip, event):
		happened = happened or (before < moment and act_time >= moment)
	if act_time >= MotionLibrary.length(clip):
		act_time = -1.0
	return happened


func _chase(delta: float) -> void:
	_repath -= delta
	if (_repath <= 0.0 or path.is_empty()) and world.may_search():
		# A building does not run away: from afar it is enough to look for the way now and then.
		_repath = clampf(world.gap(self, target) * 0.05, 0.6, 3.0) if target is Building else 0.6
		walk_to(world.approach_point(self, target), true)
		var wall: Wall = world.walls.get(world.pathfinder.wall_ahead)
		if wall == null or wall == target:
			return
		if owner_id == World.ENEMY:
			attack(wall, _own_idea)  # the only way, or a much shorter one, leads through it
		elif _own_idea and not target is Tower and not World.alive(_storm):
			_end_order()  # nobody storms the camp without an order
		elif grid_pos.distance_to(Iso.cell_center(world.pathfinder.wall_ahead)) < AT_THE_WALL:
			var goal: Node2D = _storm if World.alive(_storm) else target
			attack(wall, true)
			_storm = goal


func _end_order() -> void:
	order = Order.NONE
	target = null
	_own_idea = false
	swing_time = -1.0
	act_time = -1.0
	trap_spots.clear()
	road_cell = GrassField.NONE
	path.clear()


## The player wants something else now: nothing to come back to.
func _new_order() -> void:
	_errand_from = NOWHERE
	_storm = null
	_charge_to = NOWHERE
	march = null


## Forgets every order and stands still, when the mission is over.
func rest() -> void:
	_end_order()
	working = false


func _face(point: Vector2) -> void:
	var d := point - grid_pos
	if d.length_squared() > 0.0001:
		facing = d.normalized()


func _follow_path(delta: float) -> void:
	if path.is_empty() or held > 0.0:
		return
	pace = def.speed * stride * song_pace * world.speed_factor(Iso.cell_of(grid_pos), not def.is_animal) * (march.pace_of(self) if march != null and not _own_idea else 1.0)
	if slowed > 0.0:
		pace *= 1.0 - _slow_share
	var remaining := pace * delta
	walked += remaining
	while remaining > 0.0 and not path.is_empty():
		var to := path[0]
		var d := grid_pos.distance_to(to)
		_face(to)
		if d <= remaining:
			grid_pos = to
			path.remove_at(0)
			remaining -= d
		else:
			grid_pos += (to - grid_pos) / d * remaining
			remaining = 0.0
	walked -= remaining


## Walk to a grid point. Returns false when there is no path.
## With `storm` the way of people may lead through the palisade of another side. It then ends at
## the wall, and so does the way to a place that is closed off by one. Bandits always storm.
func walk_to(point: Vector2, storm := false) -> bool:
	var who := GridPathfinder.Who.ANIMAL
	var walls := world.pathfinder.has_foreign_walls(owner_id)
	if not def.is_animal:
		who = GridPathfinder.Who.STORMER if walls and (storm or owner_id == World.ENEMY) else GridPathfinder.Who.PERSON
	path = world.pathfinder.find_path(grid_pos, point, who, owner_id)
	if path.is_empty() and walls and who == GridPathfinder.Who.PERSON:
		path = world.pathfinder.find_path(grid_pos, point, GridPathfinder.Who.STORMER, owner_id)
	return not path.is_empty()


## Climbs down from the watchtower, if this person stands in one.
func leave_post() -> void:
	if post != null:
		world.leave_tower(post)


## Puts the picture somewhere at once, without walking there. `lift` moves the body up from
## that point, for somebody in a tower.
func stand_at(place: Vector2, lift := Vector2.ZERO, size := 1.0) -> void:
	_place = place
	_last_place = place
	position = place
	view.position = lift
	view.scale = Vector2.ONE * size
	view.shadow.visible = post == null
	view.modulate.a = 0.0  # fades in there
	queue_redraw()


## A point of the body, given in pixels from the feet, as pixels from where the unit stands
## on the map. The two differ only in a tower.
func body_point(point: Vector2) -> Vector2:
	return point if post == null else position + view.position + point * view.scale - Iso.grid_to_world(grid_pos)


## A recruit takes a few steps from the door, so the next one has room.
func step_out() -> void:
	for c in world.pathfinder.spread_cells(grid_cell(), 12):
		var spot := Iso.cell_center(c)
		if spot.distance_to(grid_pos) > 0.9 and world.is_free(spot, self) and walk_to(spot):
			return


func is_walking() -> bool:
	return not path.is_empty()


func grid_cell() -> Vector2i:
	return Iso.cell_of(grid_pos)


func distance_to(point: Vector2) -> float:
	return grid_pos.distance_to(point)


# --- orders ------------------------------------------------------------------

## Player order: walk there and ignore enemies on the way.
func command_move(point: Vector2) -> void:
	leave_post()
	_end_order()
	_new_order()
	if walk_to(point):
		order = Order.MOVE


## Goes there and fights whoever and whatever of the enemy comes into sight on the way.
func command_charge(point: Vector2) -> void:
	command_move(point)
	if def.damage > 0 and order == Order.MOVE:
		_charge_to = point


## Chase and hit a unit or building. `automatic` = chosen by the unit itself.
func attack(foe: Node2D, automatic := false) -> void:
	if def.damage <= 0 or not World.alive(foe):
		return
	if foe is Unit and (foe as Unit).post != null:
		foe = (foe as Unit).post  # nobody can be hit up there; the tower can
	if order == Order.ATTACK and target == foe:
		_own_idea = _own_idea and automatic
		return  # the same order again must not break off a swing
	_end_order()
	order = Order.ATTACK
	target = foe
	_own_idea = automatic
	_wait = AIM_WAIT if item != null and item.def.still_range > 0.0 and foe is Unit else 0.0
	_leash_origin = grid_pos
	_repath = 0.0
	if not automatic:
		_new_order()


## Work on a construction site or repair a damaged building. `automatic` as in attack().
func command_build(b: Building, automatic := false) -> bool:
	if def.build_rate <= 0.0 or not World.alive(b) or not b.needs_work():
		return false
	leave_post()
	_end_order()
	order = Order.BUILD
	target = b
	_own_idea = automatic
	if not automatic:
		_new_order()
	work_spot = world.work_spot(self, b)
	_repath = 0.0
	return true


## Climbs a watchtower.
func command_enter(tower: Tower) -> void:
	if def.is_animal or post == tower or not World.alive(tower) or not tower.has_room():
		return
	leave_post()
	_end_order()
	_new_order()
	order = Order.ENTER
	target = tower
	_repath = 0.0


## Lays the planned road. Does nothing for people who cannot build.
func command_road() -> void:
	if def.build_rate <= 0.0 or world.village(owner_id).road_plan.is_empty() or order == Order.ROAD:
		return
	leave_post()
	_end_order()
	_new_order()
	order = Order.ROAD


## Sets a trap at a grid point; more points are done one after another.
func command_trap(point: Vector2) -> void:
	if def.trap_limit <= 0:
		return
	if order != Order.TRAP:
		leave_post()
		_end_order()
		_new_order()
		order = Order.TRAP
		_repath = 0.0
	trap_spots.append(point)


## Goes to an artefact on the ground or to a waiting animal and takes it.
func command_fetch(thing: Node2D, automatic := false) -> void:
	if def.is_animal or not World.can_be_taken(thing, owner_id) or (thing is Item and not thing.def.fits(def)):
		return
	leave_post()
	_end_order()
	order = Order.FETCH
	target = thing
	_own_idea = automatic
	_repath = 0.0
	if not automatic:
		_new_order()


## An arrow in the leg: slower by this part for a while.
func slow_down(share: float, seconds: float) -> void:
	slowed = seconds
	_slow_share = share
	queue_redraw()


## The curse of a witch: weaker blows and slower steps for a while.
func curse(weaken: float, slow: float, seconds: float) -> void:
	cursed = seconds
	_weak_share = weaken
	slow_down(slow, seconds)


## The damage of a blow of this unit, less under a curse.
func might(damage: int) -> int:
	return damage if cursed <= 0.0 else maxi(1, roundi(damage * (1.0 - _weak_share)))


## What the music around does now. Set by the world a few times a second.
func hear(rate: float, faster: float, guard: float) -> void:
	song_rate = rate
	song_pace = faster
	song_guard = guard


func hears_music() -> bool:
	return song_rate > 1.0


## Health given back by a herbalist.
func mend(amount: int) -> void:
	hp = mini(def.max_hp, hp + amount)
	queue_redraw()


## Becomes a specialist: new trade, clothes and tools, the same person. Orders stay; only a
## swing with the old weapon is dropped. The health lost so far stays lost.
func promote(new_def: UnitDef) -> void:
	hp += new_def.max_hp - def.max_hp
	def = new_def
	visual_id = def.outfit_for(gender)
	swing_time = -1.0
	swing_clip = ""  # the new weapon may not have this motion
	view.promoted()
	queue_redraw()


# --- damage --------------------------------------------------------------------

func take_damage(amount: int, attacker: Node2D) -> void:
	if dead:
		return
	if post != null:  # an arrow that was in the air when this person climbed the tower
		post.take_damage(amount, attacker)
		return
	hp -= maxi(1, roundi(amount * (1.0 - def.armour) * (1.0 - song_guard)))
	disturb()
	view.hurt()
	queue_redraw()
	if def.yields > 0.0 and hp <= def.max_hp * def.yields:
		_give_up()
		return
	if hp <= 0:
		if in_story:
			world.send_home(self)
		else:
			world.kill_unit(self, attacker)
		return
	world.notify_attacked(self)
	_on_hurt(attacker)


## A leader does not fight to the death: the sword goes down, and nobody is an enemy any more.
func _give_up() -> void:
	hp = maxi(hp, 1)
	rest()
	owner_id = World.WILD
	ai_mode = "beaten"
	world.message.emit(tr("MSG_YIELDS") % display_name)


## Fight back when hit while idle or working; raiders leave a cow to face a defender. At a
## wall they turn only to somebody within reach: those who shoot from behind it are safe
## until it falls.
func _on_hurt(attacker: Node2D) -> void:
	march = null
	if def.damage <= 0 or not World.alive(attacker) or (order == Order.MOVE and not is_charging()):
		return
	var can_turn := order != Order.ATTACK
	if order == Order.ATTACK and target is Unit:
		can_turn = (target as Unit).def.is_animal
	elif order == Order.ATTACK and target is Wall:
		can_turn = is_walking() or world.gap(self, attacker) <= def.attack_range + 1.0
	if order == Order.ATTACK and target is Building and World.is_village(owner_id):
		if _is_worth_turning(attacker):
			_defend_the_storm(attacker)
		return
	if can_turn:
		attack(attacker, order != Order.ATTACK)


## Those who storm a building turn on a defender they can get at. Somebody in a watchtower shoots
## on until the tower falls, so two towers must not make them run to and fro: whoever breaks a
## wall or a tower finishes that first.
func _is_worth_turning(attacker: Node2D) -> bool:
	if world.is_behind_wall(self, attacker):
		return false
	return not (attacker is Unit and (attacker as Unit).post != null and (target is Wall or target is Tower))


## Everybody who storms the same building nearby turns on the one who hurt this person. When
## no defender is left in sight, they go on with the building.
func _defend_the_storm(foe: Node2D) -> void:
	var building := target as Building
	for u in world.units:
		if u.owner_id == owner_id and u.order == Order.ATTACK and u.target == building and u.grid_pos.distance_to(grid_pos) <= sight():
			var goal: Node2D = u._storm if World.alive(u._storm) else building
			u.attack(foe, true)
			u._storm = goal


## Who is being attacked and how much health they have left.
static func attack_text(foe: Node2D) -> String:
	return TranslationServer.translate("STATE_ATTACKING") % [foe.display_name, foe.hp, foe.def.max_hp]


## The motion of the work at hand: earth is beaten with a hammer whatever the trade.
func work_clip() -> String:
	return "Work_Hammer" if order == Order.ROAD else def.work_clip


## Gives up and goes away, without a fight.
func leave_for_good() -> void:
	start_dying()
	view.fade_away()


func start_dying() -> void:
	leave_post()
	dead = true
	selected = false
	working = false
	swing_time = -1.0
	act_time = -1.0
	path.clear()


# --- presentation -----------------------------------------------------------

func _process(delta: float) -> void:
	if world.paused:
		return
	position = _last_place.lerp(_place, _step_fraction())
	view.animate(delta)
	if dead and view.is_gone():
		queue_free()


## Distance walked up to the drawn moment.
func drawn_walk() -> float:
	return lerpf(_last_walked, walked, _step_fraction())


## How far the screen is between the last two simulation steps.
func _step_fraction() -> float:
	return 1.0 if dead else world.step_fraction()


func _draw() -> void:
	if dead or post != null:  # the tower marks itself instead
		return
	if _is_foreign() and not (selected or marked):
		_draw_foe_mark()
	if selected or marked:
		var colour := World.colour_of(owner_id)
		var radius := 30.0 if not def.is_animal else 40.0
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 40, colour, 3.0, true)
		if marked:  # four ticks make it a target
			for i in 4:
				var way := Vector2.from_angle(PI / 4.0 + i * PI / 2.0)
				draw_line(way * (radius - 9.0), way * (radius + 13.0), colour, 6.0, true)
		draw_set_transform(Vector2.ZERO)
	if cursed > 0.0:
		_draw_curse()
	elif slowed > 0.0:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, 24.0, 0.0, TAU * minf(1.0, slowed / 3.0), 32, Color(0.62, 0.42, 0.85, 0.9), 5.0, true)
		draw_set_transform(Vector2.ZERO)
	var leads := def.yields > 0.0 and _is_foreign()
	if selected or marked or hp < def.max_hp or leads:
		var top := -pick_rect().size.y - 10.0
		var w := 46.0 if not leads else 88.0
		if item != null and selected:
			draw_texture_rect(Item.picture(item.def), Rect2(w / 2 + 3.0, top - 12.0, 26.0, 26.0), false)
		var fill := Color(0.85, 0.32, 0.24) if _is_foreign() else Color(0.45, 0.75, 0.3)
		draw_rect(Rect2(-w / 2, top, w, 6), Color(0.1, 0.07, 0.05, 0.85))
		draw_rect(Rect2(-w / 2 + 1, top + 1, (w - 2) * clampf(float(hp) / def.max_hp, 0.0, 1.0), 4), fill)


## A crown of dark flames around the feet: it fades with the curse.
func _draw_curse() -> void:
	var left := minf(1.0, cursed / 1.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	draw_circle(Vector2.ZERO, 27.0, Color(0.36, 0.14, 0.45, 0.28 * left))
	draw_set_transform(Vector2.ZERO)
	for i in 7:
		var way := Vector2.from_angle(cursed * 1.3 + i * TAU / 7.0) * Vector2(27.0, 13.5)
		var tall := 13.0 + 4.0 * sin(cursed * 9.0 + i * 2.1)
		var flame := PackedVector2Array([way + Vector2(-4.5, 1.0), way + Vector2(1.5, -tall), way + Vector2(4.5, 1.0)])
		draw_colored_polygon(flame, Color(0.52, 0.24, 0.66, 0.9 * left))
		draw_polyline(flame, Color(0.17, 0.11, 0.1, 0.9 * left), 1.6, true)


## Somebody of the bandits or of another village.
func _is_foreign() -> bool:
	return owner_id != World.WILD and not world.allied(owner_id, world.me)


## Everybody of the enemy stands on a thin ring with four teeth in the colour of their side, also
## when not selected: with the clothes it tells friend from foe at a glance, and by shape, not
## only by colour. A leader stands on two wider ones, to be found in a crowd.
func _draw_foe_mark() -> void:
	var colour := Color(World.colour_of(owner_id), 0.75)
	var radius := 25.0 if not def.is_animal else 38.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	if def.yields > 0.0:
		radius = 42.0
		draw_arc(Vector2.ZERO, radius - 9.0, 0.0, TAU, 48, colour, 4.0, true)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 36, colour, 2.5, true)
	for i in 4:
		var way := Vector2.from_angle(i * PI / 2.0)
		draw_colored_polygon(PackedVector2Array([way * (radius + 9.0), way.rotated(0.16) * radius, way.rotated(-0.16) * radius]), colour)
	draw_set_transform(Vector2.ZERO)


## Screen-space box around the visible body, in world coordinates.
func pick_rect() -> Rect2:
	var size := view.body_size() * view.scale
	var r := Rect2(position + view.position + Vector2(-size.x * 0.5, -size.y), size)
	return r.grow_individual(-size.x * 0.2, 0.0, -size.x * 0.2, 0.0)


func status_text() -> String:
	var text := tr(def.role_key)
	match order:
		Order.ATTACK:
			text = attack_text(target) if World.alive(target) else ""
		Order.BUILD:
			if World.alive(target):
				var b := target as Building
				text = tr("STATE_BUILDING" if not b.constructed else "STATE_REPAIRING") % b.display_name
		Order.MOVE:
			text = tr("STATE_CHARGING" if is_charging() else "STATE_MOVING")
		Order.TRAP:
			text = tr("STATE_TRAP")
		Order.ROAD:
			text = tr("STATE_ROAD")
		Order.FETCH:
			text = tr("STATE_TAKE" if target is Item else "STATE_FETCH") % (target.display_name if World.alive(target) else "")
		Order.ENTER:
			text = tr("STATE_ENTER")
		Order.NONE:
			if ai_mode in ["captive", "beaten"]:
				text = tr("STATE_" + ai_mode.to_upper())
			elif post != null:
				text = tr("STATE_ON_TOWER")
			elif is_recovering():
				text = tr("STATE_RECOVERING")
	if companion != null:
		text += "\n" + tr("HUD_COMPANION") % [companion.display_name, companion.strength()]
	if def.armour > 0.0:
		text += "\n" + tr("HUD_ARMOUR") % roundi(def.armour * 100.0)
	if def.bolt_radius > 0.0:
		text += "\n" + _lightning_text()
	if cursed > 0.0:
		text += "\n" + tr("HUD_CURSED") % roundi(_weak_share * 100.0)
	if hears_music():
		text += "\n" + song_text("HUD_HEARS", song_rate, song_guard, song_pace)
	if def.trap_limit > 0:
		text += "\n" + tr("HUD_TRAPS") % [world.traps_of(self).size(), def.trap_limit]
	if kills > 0:
		text += "\n" + tr("HUD_KILLS") % kills
	return text


func _lightning_text() -> String:
	var text := tr("HUD_LIGHTNING") % [def.damage, def.bolt_house]
	if def.bolt_centre > 0:
		text += "\n" + tr("HUD_LIGHTNING_CENTRE") % [def.bolt_centre, def.bolt_centre_house]
	if def.bolt_more > 0:
		text += "\n" + tr("HUD_LIGHTNING_MORE") % [def.bolt_more, def.bolt_more_damage, def.bolt_more_house]
	return text


## What a song gives, for the panel: only the parts that this song has.
static func song_text(key: String, rate: float, guard: float, faster: float) -> String:
	var parts: PackedStringArray = [TranslationServer.translate("SONG_RATE") % roundi(rate * 100.0 - 100.0)]
	if faster > 1.0:
		parts.append(TranslationServer.translate("SONG_PACE") % roundi(faster * 100.0 - 100.0))
	if guard > 0.0:
		parts.append(TranslationServer.translate("SONG_GUARD") % roundi(guard * 100.0))
	return TranslationServer.translate(key) % ", ".join(parts)
