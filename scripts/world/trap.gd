class_name Trap
extends Node2D
## A hunter's trap on the ground. The first enemy who steps on it is hurt and held for a
## while; then the trap is spent. Own people and cows know where it lies.

const REACH := 0.42  # cells
const SIZE := Vector2(34.0, 15.0)
const FADE := 0.5

var world: World
var grid_pos := Vector2.ZERO
var owner_id := 0
var setter: Unit
var damage := 0
var hold := 0.0
var sprung := false
var done := false
var _left := 0.0


func setup(game_world: World, by: Unit, at: Vector2) -> void:
	world = game_world
	setter = by
	owner_id = by.owner_id
	damage = by.def.trap_damage
	hold = by.def.trap_hold
	grid_pos = at


func _ready() -> void:
	position = Iso.grid_to_world(grid_pos)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func tick(delta: float) -> void:
	if sprung:
		_left -= delta
		modulate.a = clampf(_left / FADE, 0.0, 1.0)
		done = _left <= 0.0
		return
	for u in world.units:
		if world.is_foe(owner_id, u) and u.grid_pos.distance_to(grid_pos) <= REACH:
			_snap(u)
			return


func _snap(victim: Unit) -> void:
	sprung = true
	_left = hold + FADE
	grid_pos = victim.grid_pos
	position = Iso.grid_to_world(grid_pos) + Vector2(0.0, 1.0)  # in front of the feet
	victim.held = hold
	FloatingText.spawn(world.effects, position + Vector2(0.0, -120.0), tr("TRAP_SNAPPED"), Color(1.0, 0.8, 0.45))
	victim.take_damage(damage, setter if World.alive(setter) else null)
	queue_redraw()


func _draw() -> void:
	draw_picture(self, Vector2.ZERO)


## The trap from the motion library, also used as a ghost under the cursor.
static func draw_picture(on: CanvasItem, at: Vector2, tint := Color.WHITE) -> void:
	on.draw_texture_rect_region(MotionLibrary.atlas(), Rect2(at - SIZE * 0.5, SIZE), MotionLibrary.region("trap"), tint)
