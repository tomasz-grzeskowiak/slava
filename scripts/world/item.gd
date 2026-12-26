class_name Item
extends Node2D
## An artefact in the world. It lies on the ground until somebody picks it up (see
## World.thing_for()), and then it works for that person. When they fall or change it for a
## better one, it lies on the ground again.

const PICTURE := Vector2(74.0, 74.0)
const BOB := 3.0
const LIGHT := Color(1.0, 0.9, 0.55)

var uid := 0
var def: ItemDef
var world: World
var holder: Unit
var owner_id := -1  # nobody's; units and buildings answer the same question
var grid_pos := Vector2.ZERO
var display_name := ""
var dead := false  # never set, see Companion
var rest := 0.0    # seconds until lightning or a ward is ready again
var selected := false:
	set(value):
		selected = value
		queue_redraw()

var _uses := 0
var _age := 0.0


func setup(game_world: World, item_def: ItemDef, at: Vector2) -> void:
	world = game_world
	uid = world.new_uid()
	def = item_def
	display_name = tr(def.name_key)
	name = "%s_%d" % [def.id, uid]
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_age = uid * 0.7
	lie_at(at)


# --- on the ground and in the hand ----------------------------------------------------

func is_lying() -> bool:
	return holder == null


func lie_at(point: Vector2) -> void:
	holder = null
	grid_pos = point
	position = Iso.grid_to_world(point)
	visible = true


func go_with(person: Unit) -> void:
	holder = person
	selected = false
	visible = false


func tick(delta: float) -> void:
	rest = maxf(0.0, rest - delta)


# --- what it does ---------------------------------------------------------------------

## How much farther its owner shoots now (0.2 = 20%).
func longer_reach() -> float:
	return def.still_range if _is_steady() else 0.0


func _is_steady() -> bool:
	return def.still_time > 0.0 and holder != null and holder.still >= def.still_time


## An arrow leaves the bow.
func loose(arrow: Arrow) -> void:
	_uses += 1
	if _is_steady():
		arrow.damage = roundi(arrow.damage * (1.0 + def.still_damage))
	if def.slow_every > 0 and _uses % def.slow_every == 0:
		arrow.slow_share = def.slow_share
		arrow.slow_time = def.slow_time


## A blow has landed.
func strike(damage: int) -> void:
	_uses += 1
	if def.cleave_every > 0 and _uses % def.cleave_every == 0:
		for foe in world.enemies_around(holder, holder.def.attack_range + Unit.SWING_SLACK, def.cleave_targets, holder.target):
			foe.take_damage(maxi(1, roundi(damage * def.cleave_share)), holder)
	if def.storm_targets > 0 and rest <= 0.0:
		for foe in world.enemies_around(holder, def.storm_reach, def.storm_targets):
			rest = def.storm_rest
			Lightning.spawn(world.effects, foe.position)
			foe.take_damage(maxi(1, roundi(damage * def.storm_share)), holder)


## A building of ours near its owner is hit. Returns true when it protects the building now.
func ward(b: Building) -> bool:
	if def.ward_share <= 0.0 or rest > 0.0 or world.gap(holder, b) > def.ward_reach:
		return false
	rest = def.ward_rest
	b.protect(def.ward_share, def.ward_time)
	return true


# --- presentation -----------------------------------------------------------------------

static func picture(item_def: ItemDef) -> Texture2D:
	return Library.texture("item_" + item_def.id)


func _process(delta: float) -> void:
	if visible:
		_age += delta
		queue_redraw()


func _draw() -> void:
	var pulse := 0.5 + 0.5 * sin(_age * 2.4)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	for i in 5:  # a soft golden light on the ground, so that it is seen from far away
		draw_circle(Vector2.ZERO, 66.0 - 11.0 * i, Color(1.0, 0.84, 0.4, 0.08 + 0.06 * pulse))
	draw_circle(Vector2.ZERO, 19.0, Color(0.1, 0.07, 0.05, 0.4))
	draw_arc(Vector2.ZERO, 46.0 + 8.0 * pulse, 0.0, TAU, 40, Color(1.0, 0.9, 0.55, 0.75 - 0.35 * pulse), 3.0, true)
	if selected:
		draw_arc(Vector2.ZERO, 40.0, 0.0, TAU, 40, Color(0.95, 0.78, 0.35), 4.0, true)
	draw_set_transform(Vector2.ZERO)
	# A faint pillar of light, wide and bright at the bottom.
	draw_polygon(PackedVector2Array([Vector2(-26, 0), Vector2(-12, -150), Vector2(12, -150), Vector2(26, 0)]),
			PackedColorArray([Color(LIGHT, 0.30), Color(LIGHT, 0.0), Color(LIGHT, 0.0), Color(LIGHT, 0.30)]))
	var lift := Vector2(0.0, -8.0 - BOB * sin(_age * 1.7))
	draw_texture_rect(picture(def), Rect2(lift - Vector2(PICTURE.x * 0.5, PICTURE.y), PICTURE), false)


func pick_rect() -> Rect2:
	return Rect2(position + Vector2(-38.0, -86.0), Vector2(76.0, 98.0))


## "Archer, Marksman, Hunter": everybody who can use it.
func users() -> String:
	return ", ".join(Library.unit_ids().map(Library.unit).filter(def.fits).map(func(u): return tr(u.name_key)))


func status_text() -> String:
	return "%s\n%s\n%s" % [def.effect_text(), tr("HUD_ITEM_FOR") % users(), tr("HUD_ITEM_TIP")]
