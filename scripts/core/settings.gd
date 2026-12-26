class_name Settings
## What the player has chosen and wants to find again next time: rivals, fog, sound. Kept in a
## small file in the player's own folder.

static var path := "user://settings.cfg"
static var _file: ConfigFile


static func get_value(key: String, default: Variant) -> Variant:
	_load()
	return _file.get_value("slava", key, default)


static func set_value(key: String, value: Variant) -> void:
	_load()
	if _file.has_section_key("slava", key) and _file.get_value("slava", key) == value:
		return
	_file.set_value("slava", key, value)
	_file.save(path)


static func _load() -> void:
	if _file == null:
		_file = ConfigFile.new()
		_file.load(path)  # the first time there is none


## Forgets what was read, so that the next question reads the file at `path`. (Not called "reload":
## every script has a function of that name already, and it would set `path` back.)
static func read_again() -> void:
	_file = null
