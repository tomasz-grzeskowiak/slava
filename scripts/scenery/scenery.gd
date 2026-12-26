class_name Scenery
extends Node2D
## Everything in the picture that has nothing to do with the game: the time of the day, lamps,
## clouds, snow and leaves, birds, smoke. The game does not know about it, so it is the same with
## and without it, and tests run without. It never uses the dice of the world.

var world: World
var sky: Daylight


## Does somebody at this screen see this thing now?
static func in_sight(world: World, thing: Node2D) -> bool:
	return thing.visible and (world.fog == null or (not FogOfWar.hides(thing) and world.fog.sees_point(thing.position - Vector2(0.0, 40.0))))


## False when the player has asked for a plain picture, for a slower computer: then there are only
## the hours, the lamps, and what tells something about the game, fire and blows.
static func is_rich() -> bool:
	return Settings.get_value("scenery", true)


func setup(game_world: World, camera: RtsCamera) -> void:
	world = game_world
	name = "Scenery"
	sky = Daylight.new()
	add_child(sky)
	sky.setup(world)
	var lamps := Lamps.new()
	add_child(lamps)
	lamps.setup(world, sky)
	var hearths := Hearths.new()
	add_child(hearths)
	hearths.setup(world)
	var blows := Blows.new()
	add_child(blows)
	blows.setup(world, camera)
	if not is_rich():
		return
	var air := Air.new()
	add_child(air)
	air.setup(world, sky)
	var wildlife := Wildlife.new()
	add_child(wildlife)
	wildlife.setup(world, sky)
	var tracks := Tracks.new()  # on the ground, so under the people
	world.burns.add_child(tracks)
	tracks.setup(world)
