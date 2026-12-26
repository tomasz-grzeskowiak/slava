extends SceneTree
## Plays the village behind the first screen up to its best moment and keeps it as a file:
##   godot --headless --path . -s scripts/debug/title_village.gd
## To be done again when saved games of the old version cannot be read any more.

const MAP := "res://data/maps/map_06.json"
const SECONDS := 560


func _init() -> void:
	_make.call_deferred()


func _make() -> void:
	var setup := MatchSetup.skirmish(MAP, [MatchSetup.Level.NORMAL], false, 698)
	setup.fog = false
	setup.seats[0]["level"] = MatchSetup.Level.HARD
	var world := World.new()
	root.add_child(world)
	world.start(setup)
	for i in roundi(SECONDS / World.STEP):
		world.tick(World.STEP)
	var file := FileAccess.open(TitleScene.VILLAGE, FileAccess.WRITE)
	file.store_buffer(Snapshot.to_bytes(Snapshot.take(world)))
	print("%s: %d buildings, %d people and cows, %d bytes" % [TitleScene.VILLAGE, world.buildings.size(), world.units.size(), file.get_length()])
	file.close()
	quit()
