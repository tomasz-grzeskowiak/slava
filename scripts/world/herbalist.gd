class_name Herbalist
extends Helper
## Heals people and animals of the same side: the most wounded one in reach first, also in the
## middle of a fight. With no order she goes to somebody wounded whom she sees and comes back
## afterwards. A healer treats several at once. A witch also throws curses: enemies near each
## other get weaker and slower for a while (World.curse()).

enum Craft { NONE, HEAL, CURSE }

const CLOSE := 1.6      # an enemy so near (cells) is worth defending against
const STILL_IN := 1.5   # somebody treated may step so much farther away
const CLIPS := {Craft.HEAL: "Heal", Craft.CURSE: "Cast_Staff"}
const EVENTS := {Craft.HEAL: "heal", Craft.CURSE: "cast"}
const CURSE_RATE := 1.4  # a curse is quick

var patient: Unit  # who is treated now
var craft := Craft.NONE

var _heal_wait := 0.0
var _curse_wait := 0.0
var _victim: Unit


func _ply_trade(delta: float) -> bool:
	_heal_wait -= delta
	_curse_wait -= delta
	if craft != Craft.NONE:
		if act_time >= 0.0 and act_clip == CLIPS[craft]:
			_carry_on(delta)
			return true
		craft = Craft.NONE  # another order came in between
	if post != null or swing_time >= 0.0 or act_time >= 0.0 or not order in [Order.NONE, Order.FOLLOW, Order.HEAL, Order.ATTACK]:
		return false
	if def.curse_reach > 0.0 and _curse_wait <= 0.0:
		_victim = world.curse_victim(self)
		if _victim != null:
			_begin(Craft.CURSE)
			return true
	if def.heal > 0 and _heal_wait <= 0.0 and (order != Order.ATTACK or _own_idea):
		var near := world.patient_for(self, grid_pos, def.heal_reach)
		if near != null:
			patient = near
			_begin(Craft.HEAL)
			return true
	return false


func _begin(what: Craft) -> void:
	craft = what
	act_clip = CLIPS[what]
	act_time = 0.0
	path.clear()


func _carry_on(delta: float) -> void:
	var whom := patient if craft == Craft.HEAL else _victim
	if World.alive(whom) and whom != self:
		_face(whom.grid_pos)
	if _act(CLIPS[craft], EVENTS[craft], delta * (CURSE_RATE if craft == Craft.CURSE else 1.0)):
		if craft == Craft.CURSE:
			world.curse(self, _victim)
		else:
			world.treat(self, patient)
	if act_time < 0.0:
		if craft == Craft.CURSE:
			_curse_wait = def.curse_rest
		else:
			_heal_wait = def.heal_rest
		craft = Craft.NONE


func _has_own_ideas() -> bool:
	return craft == Craft.NONE


func _idle_think() -> void:
	if owner_id == World.ENEMY:
		super._idle_think()
		return
	var from := grid_pos if _errand_from == NOWHERE else _errand_from
	var wounded := world.patient_for(self, from, sight()) if post == null else null
	if wounded != null:
		if grid_pos.distance_to(wounded.grid_pos) > def.heal_reach and (order != Order.HEAL or patient != wounded):
			_go_and_heal(wounded)
			_errand_from = from
		return
	var foe := world.nearest_enemy(self, maxf(CLOSE, reach()))
	if foe != null:
		attack(foe, true)
	elif order == Order.NONE and post == null:
		_look_for_errand()


func _go_and_heal(who: Unit) -> void:
	_end_order()
	order = Order.HEAL
	patient = who
	_own_idea = true
	_repath = 0.0


func _tick_own(delta: float) -> void:
	if order == Order.HEAL:
		# In reach _ply_trade() takes over, and then the next idea comes.
		if not World.alive(patient) or not world.needs_healing(patient) or grid_pos.distance_to(patient.grid_pos) <= def.heal_reach * 0.8:
			_end_order()
			return
		_stay_near(patient.grid_pos, def.heal_reach * 0.8, delta)
		return
	if order == Order.FOLLOW and World.alive(leader):
		# Behind the fighters, but not so far that somebody wounded among them is out of reach.
		var wounded := world.patient_for(self, leader.grid_pos, sight())
		if wounded != null and wounded != self and grid_pos.distance_to(wounded.grid_pos) > def.heal_reach:
			_quiet = 0.0
			_stay_near(wounded.grid_pos, def.heal_reach * 0.8, delta)
			return
	super._tick_own(delta)


# --- presentation -------------------------------------------------------------

func _draw() -> void:
	if selected and not dead and post == null:
		_draw_circle(def.heal_reach, Color(0.62, 0.85, 0.5))
	super._draw()


func status_text() -> String:
	var text := super.status_text()
	if craft == Craft.HEAL and World.alive(patient):
		text = tr("STATE_HEAL") % patient.display_name
	elif craft == Craft.CURSE and World.alive(_victim):
		text = tr("STATE_CURSE")
	elif order == Order.HEAL and World.alive(patient):
		text = tr("STATE_GO_HEAL") % patient.display_name
	text += "\n" + (tr("HUD_HEAL") % [2 * def.heal] if def.heal_targets == 1 else tr("HUD_HEAL_MANY") % [2 * def.heal, def.heal_targets])
	if def.curse_reach > 0.0:
		text += "\n" + tr("HUD_CURSE") % [roundi(def.curse_weaken * 100.0), roundi(def.curse_slow * 100.0), roundi(def.curse_time)]
	return text
