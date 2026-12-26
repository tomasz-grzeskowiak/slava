class_name TitleScene
extends Node2D
## A real village lives behind the first screen: a saved game that computers play on, towards the
## evening. Nobody can touch it. If the saved village does not fit this version any more, there is
## only a dark board (a test says so before a player can see it).
## Made with scripts/debug/title_village.gd.

const VILLAGE := "res://data/title_village.state"
const EVENING := 0.585  # the hour when the menu opens
const ZOOM := 0.82
const ASIDE := Vector2(-270.0, 40.0)  # the menu lies on the left, so the village stands to the right

var world: World
var camera: RtsCamera
var _home := Vector2.ZERO
var _time := 0.0


func _ready() -> void:
	var state := Snapshot.from_bytes(FileAccess.get_file_as_bytes(VILLAGE))
	if state.is_empty():
		return
	world = World.new()
	add_child(world)
	Snapshot.restore(world, state)
	world.effects.child_entered_tree.connect(func(node):
		if node is FloatingText:
			node.hide())  # numbers belong to a game
	_home = middle(world) + ASIDE
	camera = RtsCamera.new()
	camera.bounds = world.world_bounds()
	camera.keep_inside = true
	camera.edge_scroll = false
	camera.zoom = Vector2.ONE * ZOOM
	world.add_child(camera)
	camera.set_process(false)
	camera.set_process_unhandled_input(false)
	camera.make_current()
	camera.look_at_point(_home)
	var scenery := Scenery.new()
	world.add_child(scenery)
	scenery.setup(world, camera)
	scenery.sky.lead = EVENING - Daylight.hour_at(world.time)


## The middle of the houses of the first village.
static func middle(of: World) -> Vector2:
	var houses := of.buildings.filter(func(b): return b.owner_id == World.PLAYER and World.is_house(b))
	return houses.reduce(func(sum: Vector2, b): return sum + b.position, Vector2.ZERO) / maxi(1, houses.size())


## The view drifts slowly to and fro.
func _process(delta: float) -> void:
	if world == null:
		return
	_time += delta
	camera.look_at_point(_home + Vector2(sin(_time * 0.045) * 190.0, sin(_time * 0.031) * 80.0))
