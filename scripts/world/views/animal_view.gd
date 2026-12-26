class_name AnimalView
extends UnitView
## Animates a cow: reads what it is doing and picks the motion. The feet follow the ground
## really covered, so they hardly slide.

const RUN_FROM := 2.0        # cells per second; slower animals trot
const TROT_STRETCH := 1.25   # a cow in a hurry takes longer steps than in the library
const BODY_TIME := 4.0       # a fallen body stays on the ground, then fades
const FADE_TIME := 1.4
const APPEAR_TIME := 0.3

var figure := AnimalFigure.new()
var _walked := 0.0
var _standing := 1.0
var _pause := 0.0
var _call := false
var _head_down := false


func build() -> void:
	shadow = Shadow.make(74.0)
	add_child(shadow)
	add_child(figure)
	figure.dress(unit.visual_id)
	figure.look_towards(unit.facing, 0.0, true)
	figure.show_at("Idle_Chew", randf() * 2.0)
	_walked = unit.walked
	_pause = randf_range(3.0, 12.0)
	modulate.a = 0.0 if unit.world.time > 0.0 else 1.0


func body_size() -> Vector2:
	return Vector2(92.0, 78.0)


func self_flash(on: bool) -> void:
	figure.set_lit(on)


func is_gone() -> bool:
	return figure.clip == "Death" and figure.time >= AnimalLibrary.length(figure.species, "Death") + BODY_TIME + FADE_TIME


## The animal answers, e.g. when it gets a new master.
func call_out() -> void:
	_call = true


func animate(delta: float) -> void:
	super.animate(delta)
	if unit.dead:
		figure.play("Death", delta)
		var fading := figure.time - AnimalLibrary.length(figure.species, "Death") - BODY_TIME
		modulate.a = clampf(1.0 - fading / FADE_TIME, 0.0, 1.0)
		return
	modulate.a = minf(1.0, modulate.a + delta / APPEAR_TIME)
	figure.look_towards(unit.facing, delta)
	var walked := unit.drawn_walk()
	var stepped := (walked - _walked) * AnimalFigure.CELL_LENGTH
	_walked = walked
	_standing = 0.0 if stepped > 0.0 else _standing + delta
	var frightened := unit is Cow and (unit as Cow).is_fleeing()
	if unit.is_walking() and _standing < 0.15:
		_head_down = false
		if frightened or unit.pace >= RUN_FROM:
			figure.step("Run", stepped)
		else:
			figure.step("Trot", stepped, TROT_STRETCH)
	elif unit is Cow and (unit as Cow).is_grazing():
		_graze(delta)
	elif _head_down:
		_raise_head(delta)
	else:
		_idle(delta)


## Lowers the head, then eats for as long as there is grass.
func _graze(delta: float) -> void:
	if not _head_down:
		_head_down = true
		figure.play("Graze_Start", 0.0)
		figure.time = 0.0
	elif figure.clip == "Graze_Start" and not figure.is_over():
		figure.play("Graze_Start", delta)
	else:
		figure.play("Graze_Loop", delta)


## The same motion backwards.
func _raise_head(delta: float) -> void:
	var whole := AnimalLibrary.length(figure.species, "Graze_Start")
	var left := (figure.time if figure.clip == "Graze_Start" else whole) - delta
	figure.show_at("Graze_Start", maxf(0.0, left))
	_head_down = left > 0.0


## Chews, and from time to time looks around or moos.
func _idle(delta: float) -> void:
	if _call:
		_call = false
		_pause = randf_range(6.0, 16.0)
		figure.show_at("Moo", 0.0)
		return
	if figure.clip in ["Moo", "Idle_Look"] and not figure.is_over():
		figure.play(figure.clip, delta)
		return
	_pause -= delta
	if _pause > 0.0:
		figure.play("Idle_Chew", delta)
		return
	_pause = randf_range(6.0, 16.0)
	figure.show_at("Idle_Look" if randf() < 0.7 else "Moo", 0.0)
