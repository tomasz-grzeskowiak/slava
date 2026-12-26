extends "res://tests/test_case.gd"
## What the tests of the campaign share: settings of their own, so that the progress of the player
## stays as it is, and a way to start a mission.

const TEST_SETTINGS := "user://settings_test.cfg"

var _settings := Settings.path


func before_each() -> void:
	Settings.path = TEST_SETTINGS
	Settings.read_again()
	Campaign.forget()
	check(FileAccess.file_exists(TEST_SETTINGS), "the campaign of the player is left alone")


func after_each() -> void:
	super.after_each()
	DirAccess.remove_absolute(TEST_SETTINGS)
	Settings.path = _settings
	Settings.read_again()


func _start(id: String, party := []) -> World:
	var setup := Campaign.setup_for(id)
	setup.party = party
	var w := World.new()
	w.auto_tick = false
	add_node(w)
	w.start(setup)
	return w


## Two looks at the goals.
func _look(w: World) -> void:
	run_world(w, 1.1)


func _ours(w: World, what := func(_u): return true) -> Array:
	return w.units.filter(func(u): return u.owner_id == World.PLAYER and not u.dead and not u.def.is_animal and what.call(u))
