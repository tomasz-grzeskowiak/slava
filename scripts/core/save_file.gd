class_name SaveFile
extends RefCounted
## Saved games. A file holds a few words for the list in the menu, what the player was looking at
## and the state of the game (Snapshot). There are two of them: the one the player saves with F5
## and the one the game saves by itself.
##
## A game from another version is not shown: its people and buildings may have changed since.

const QUICK := "quick"
const AUTO := "auto"
const SLOTS := [AUTO, QUICK]
const MARK := 0x56414C53  # "SLAV": the first four bytes of every file

static var folder := "user://saves"
static var _task := -1


static func path_of(slot: String) -> String:
	return folder.path_join(slot + ".slava")


## The state is taken at once; packing and writing it may go on in the background, so that a save
## during the game does not stop the picture.
static func write(slot: String, world: World, view: Dictionary, wait := true) -> void:
	finish()
	var header := {
		"version": NetGame.version(),
		"title": world.map.title_key,
		"kind": "MENU_SKIRMISH" if world.setup.is_skirmish() else ("MENU_CAMPAIGN" if world.setup.is_campaign() else "MENU_SCENARIO"),
		"time": world.time,
		"when": Time.get_unix_time_from_system(),
	}
	var job := _write.bind(slot, header, view, Snapshot.take(world))
	if wait:
		job.call()
	else:
		_task = WorkerThreadPool.add_task(job)


static func _write(slot: String, header: Dictionary, view: Dictionary, state: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	# A new file first: when the computer stops in the middle, the old one is still whole.
	var fresh := path_of(slot) + ".new"
	var file := FileAccess.open(fresh, FileAccess.WRITE)
	if file == null:
		push_warning("Cannot save to %s" % fresh)
		return
	file.store_32(MARK)
	file.store_var(header)
	file.store_var(view)
	file.store_var(Snapshot.to_bytes(state))
	file.close()
	DirAccess.rename_absolute(fresh, path_of(slot))


## Waits for a save that is still being written.
static func finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


## What the menu says about a saved game, or {} when there is none that this version can read.
static func header(slot: String) -> Dictionary:
	return _open(slot).get("header", {})


## "header", "view" and "state", or {}.
static func read(slot: String) -> Dictionary:
	finish()
	var saved := _open(slot)
	if saved.is_empty():
		return {}
	var file: FileAccess = saved["file"]
	saved.erase("file")
	saved["view"] = file.get_var()
	var bytes: Variant = file.get_var()
	saved["state"] = Snapshot.from_bytes(bytes) if bytes is PackedByteArray else {}
	return {} if saved["state"].is_empty() or not saved["view"] is Dictionary else saved


static func _open(slot: String) -> Dictionary:
	if not FileAccess.file_exists(path_of(slot)):
		return {}
	var file := FileAccess.open(path_of(slot), FileAccess.READ)
	if file == null or file.get_length() < 16 or file.get_32() != MARK:
		return {}
	var first: Variant = file.get_var()
	if not first is Dictionary or first.get("version", "") != NetGame.version():
		return {}
	return {"header": first, "file": file}


static func remove(slot: String) -> void:
	finish()
	if FileAccess.file_exists(path_of(slot)):
		DirAccess.remove_absolute(path_of(slot))
