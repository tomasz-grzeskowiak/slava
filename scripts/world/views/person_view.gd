class_name PersonView
extends UnitView
## Animates a person: reads what the unit is doing and picks the clip and frame.
## Steps follow the distance really covered, so feet do not slide. An attack
## follows the unit's own swing timer, so the blow is seen when the damage lands.

const FIGURE_SCALE := 0.65  # library size -> map size: an adult is about 113 px tall
const CELL_LENGTH := 90.51  # one grid cell of ground in pixels (64 * sqrt 2)
const RUN_FROM := 1.0       # cells per second; slower people walk
const TURN_TIME := 0.04     # seconds for each 45 degrees of a turn
const TURN_SLACK := 0.12    # radians past the border before a new direction counts
const ALERT_TIME := 3.0     # keeps a fighting stance for a while after a blow
const BODY_TIME := 6.0      # a fallen body stays on the ground, then fades
const FADE_TIME := 1.5
const APPEAR_TIME := 0.3    # a recruit fades in at the door
const SHADOW_WIDTH := 50.0
## Seen straight from the front or the back these motions hide behind the body (a
## bow turns into a thin line), so they are shown from the nearest corner instead.
const CORNER_ONLY := ["Attack_Bow", "Work_Axe", "Work_Hammer", "Work_Chisel", "Death"]

var figure := PersonFigure.new()
var size := FIGURE_SCALE  # tall people are drawn a little larger

var _clip := "Idle"
var _time := 0.0        # seconds since the clip began
var _cycle := 0.0       # place in the step cycle, 0..1
var _walked := 0.0      # distance already turned into steps
var _standing := 1.0    # seconds since the last step
var _direction := 1     # where the person wants to look
var _shown := 1         # where the picture looks; turns towards _direction
var _turn := 0.0
var _alert := 0.0
var _hurt := false
var _proud := false     # just promoted: cheers once, when there is time for it
var _pause := 0.0       # time to the next look around or cheer
var _leaving := false   # gives up, see fade_away()


func build() -> void:
	shadow = Shadow.make(SHADOW_WIDTH)
	add_child(shadow)
	figure.side = unit.owner_id
	add_child(figure)
	dress()
	_direction = MotionLibrary.direction_of(unit.facing)
	_shown = _direction
	modulate.a = 0.0 if unit.world.time > 0.0 else 1.0
	_walked = unit.walked
	_time = randf() * MotionLibrary.length("Idle")  # so that a group does not breathe in step
	_pause = randf_range(2.0, 14.0)
	_show("Idle", _time, 0.0)


## Puts on the clothes of the unit's trade; the face stays the same.
func dress() -> void:
	figure.dress(unit.visual_id, unit.face_id)
	size = FIGURE_SCALE * figure.height() * unit.def.stature
	figure.scale = Vector2(size, size)


func body_size() -> Vector2:
	return Vector2(76.0, 113.0)


func muzzle() -> Vector2:
	var clip := unit.swing_clip
	if clip == "":
		return super.muzzle()
	var frame := int(MotionLibrary.hit_time(clip) * MotionLibrary.fps(clip))
	var pose := MotionLibrary.pose_address(unit.visual_id, clip, _shown, frame)
	return MotionLibrary.socket(pose, MotionLibrary.Socket.MUZZLE) * size


func shoulder() -> Vector2:
	return figure.seat() * size


func hurt() -> void:
	super.hurt()
	_hurt = true
	_alert = ALERT_TIME


func promoted() -> void:
	dress()
	_flash = 0.3
	self_flash(true)
	_proud = true
	OrderMarker.spawn(unit.world.effects, unit.position, true)


func change_side() -> void:
	figure.side = unit.owner_id
	dress()
	_proud = true


func self_flash(on: bool) -> void:
	figure.set_lit(on)


func fade_away() -> void:
	_leaving = true
	super.fade_away()


func is_gone() -> bool:
	return _clip == "Death" and _time >= MotionLibrary.length("Death") + BODY_TIME + FADE_TIME


# --- choosing the clip -------------------------------------------------------------

func animate(delta: float) -> void:
	super.animate(delta)
	figure.perched = unit.companion != null and unit.companion.is_perched()
	# Once the trap lies on the ground it is a thing of its own (see Trap), not part of the clip.
	# The same motion without a trap picks things up.
	var lies := unit.act_time >= 0.0 and unit.act_clip == "Trap_Place" and (unit.order == Unit.Order.FETCH or unit.act_time >= MotionLibrary.event_time("Trap_Place", "arm_trap"))
	figure.show_only = PersonFigure.Show.WITHOUT_TRAP if lies else PersonFigure.Show.ALL
	if unit.dead:
		if _leaving:
			_idle(delta)
		else:
			_fall(delta)
		return
	modulate.a = minf(1.0, modulate.a + delta / APPEAR_TIME)
	var cheering := unit.world.finished and unit.world.won and unit.world.allied(unit.owner_id, unit.world.me)
	if cheering:  # towards the player
		_look_towards(Vector2.RIGHT if unit.facing.x >= unit.facing.y else Vector2.DOWN, delta, false)
	else:
		_look_towards(unit.facing, delta, _next_clip() in CORNER_ONLY)
	var walked := unit.drawn_walk()
	var stepped := (walked - _walked) * CELL_LENGTH
	_walked = walked
	_standing = 0.0 if stepped > 0.0 else _standing + delta
	_alert = maxf(0.0, _alert - delta)
	if cheering:
		_cheer(delta)
	elif unit.world.finished:
		_idle(delta)
	elif unit.swing_time >= 0.0:
		_hurt = false
		_alert = ALERT_TIME
		_clip = unit.swing_clip
		_time = unit.swing_time
		_show(_clip, _time, delta)
	elif unit.act_time >= 0.0:
		_clip = unit.act_clip
		_time = unit.act_time
		_show(_clip, _time, delta)
	elif unit.is_walking() and _standing < 0.15:
		_step(stepped, delta)
	elif unit.working:
		var before := _time if _clip == unit.work_clip() else 0.0
		_loop(unit.work_clip(), delta)
		_hear_work(before)
	elif _hurt:
		_loop(unit.def.flinch_clip, delta)
		_hurt = _time < MotionLibrary.length(unit.def.flinch_clip)
	elif unit.def.idle_clip != "":
		_loop(unit.def.idle_clip, delta)
	elif unit.order == Unit.Order.ATTACK or _alert > 0.0:
		_loop("Combat_Idle", delta)
	else:
		_idle(delta)


## The attack or work the unit is busy with, also between two blows or shots.
func _next_clip() -> String:
	if unit.swing_time >= 0.0:
		return unit.swing_clip
	if unit.working:
		return unit.work_clip()
	if unit.order == Unit.Order.ATTACK and not unit.is_walking():
		return unit.def.attack_clips[0]
	return ""


func _show(clip: String, time: float, delta: float) -> void:
	var count := float(MotionLibrary.frames(clip))
	var place := time * MotionLibrary.fps(clip)
	figure.show_pose(clip, _shown, fposmod(place, count) if MotionLibrary.is_loop(clip) else minf(place, count - 1.0), delta)


func _loop(clip: String, delta: float) -> void:
	_time = _time + delta if clip == _clip else 0.0
	_clip = clip
	_show(clip, _time, delta)


## Every stroke of the hammer or the axe can be heard.
func _hear_work(before: float) -> void:
	var length := MotionLibrary.length(_clip)
	for moment in MotionLibrary.event_times(_clip, "strike"):
		if floorf((_time - moment) / length) > floorf((before - moment) / length):
			unit.world.sounded.emit(&"chop" if _clip == "Work_Axe" else &"hammer", unit.position)


func _step(distance: float, delta: float) -> void:
	var gait := "Run" if unit.pace >= RUN_FROM else "Walk"
	if _clip != gait:
		_clip = gait
		_cycle = 0.0
	_hurt = false
	_cycle = fposmod(_cycle + distance / (MotionLibrary.travel(gait) * size), 1.0)
	figure.show_pose(gait, _shown, _cycle * MotionLibrary.frames(gait), delta)


## Breathing, and from time to time a look around or a stretch.
func _idle(delta: float) -> void:
	if _proud:
		_proud = false
		_loop("Victory", delta)
		return
	if _clip in ["Idle_Look", "Idle_Relax", "Victory"] and _time + delta < MotionLibrary.length(_clip):
		_loop(_clip, delta)
		return
	_pause -= delta
	if _pause > 0.0:
		_loop("Idle", delta)
		return
	_pause = randf_range(5.0, 14.0)
	_loop("Idle_Look" if randf() < 0.6 else "Idle_Relax", delta)


func _cheer(delta: float) -> void:
	if _clip == "Victory" and _time + delta < MotionLibrary.length("Victory"):
		_loop("Victory", delta)
		return
	if _clip == "Victory" or _pause > 2.0:
		_pause = randf_range(0.1, 1.2)
	_pause -= delta
	_loop("Idle" if _pause > 0.0 else "Victory", delta)


## Falls backwards, stays on the ground for a while and fades away.
func _fall(delta: float) -> void:
	if _clip != "Death":
		_shown = _corner(_shown, unit.facing)
	_loop("Death", delta)
	var lying := smoothstep(0.35, 1.0, _time)
	var angle := _shown * PI / 4.0
	var back := -Vector2(cos(angle), sin(angle) * 0.5)
	shadow.position = back * 36.0 * lying
	shadow.rotation = lerp_angle(0.0, fposmod(back.angle() + PI / 2.0, PI) - PI / 2.0, lying)
	var long := lerpf(SHADOW_WIDTH, 46.0 + 66.0 * back.length(), lying)
	var wide := lerpf(SHADOW_WIDTH * 0.5, 34.0, lying)
	shadow.scale = Vector2(long, wide) / 64.0
	var fading := _time - MotionLibrary.length("Death") - BODY_TIME
	modulate.a = clampf(1.0 - fading / FADE_TIME, 0.0, 1.0)


## Turns the picture step by step instead of jumping to the new direction.
func _look_towards(grid_vector: Vector2, delta: float, corner_only: bool) -> void:
	var angle := grid_vector.angle() + PI / 4.0
	if absf(angle_difference(_direction * PI / 4.0, angle)) > PI / 8.0 + TURN_SLACK:
		_direction = MotionLibrary.direction_of(grid_vector)
	var wanted := _corner(_direction, grid_vector) if corner_only else _direction
	_turn -= delta
	if _shown != wanted and _turn <= 0.0:
		_turn = TURN_TIME
		_shown = posmod(_shown + (1 if posmod(wanted - _shown, 8) <= 4 else -1), 8)


## South and north become the corner that lies closer to the real direction.
static func _corner(look: int, grid_vector: Vector2) -> int:
	if look % 4 != 2:
		return look
	var off := angle_difference(look * PI / 4.0, grid_vector.angle() + PI / 4.0)
	return look + (1 if off > 0.0 else -1)
