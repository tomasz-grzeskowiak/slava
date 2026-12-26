class_name AnimalLibrary
## Read-only access to the animals in assets/animals, written by tools/import_animals.py: their
## motions and events, and one picture with all frames for each skin (a cow has nine coats).
##
## A picture holds one byte per pixel, the number of a colour, which keeps nine cows, a wolf
## and a dog at about 130 MB of video memory instead of 500. AnimalFigure looks the colours up.

const FOLDER := "res://assets/animals/"
const DATA := FOLDER + "animals.json"
const PORTRAITS := FOLDER + "portraits.png"
const COLOURS := 256
const RECT := 6  # numbers per frame: x, y, width, height, left, top (from the feet)


class Coat:
	var id := ""
	var species := ""
	var picture: Texture2D
	var colours: ImageTexture
	var rects: PackedInt32Array
	var portrait := -1


static var _species: Dictionary = {}
static var _entries: Dictionary = {}
static var _skins: Dictionary = {}
static var _images: Dictionary = {}  # skin -> Image, unpacked ahead of time
static var _tasks: Dictionary = {}   # skin -> id of the task that unpacks it
static var _lock := Mutex.new()
static var _loaded := false


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	_species = data["species"]
	_entries = data["skins"]


static func has_skin(skin: String) -> bool:
	ensure_loaded()
	return _entries.has(skin)


static func skins() -> Array:
	ensure_loaded()
	return _entries.keys()


## On a web page most animals are fetched while the menu is already open.
static func _file(id: String) -> String:
	var at := FOLDER + id + ".bin"
	return at if FileAccess.file_exists(at) else Browser.LATE + id + ".bin"


static func missing() -> Array:
	ensure_loaded()
	return _entries.keys().filter(func(id): return not FileAccess.file_exists(_file(id)))


## All skins of a species, e.g. the nine coats of a cow.
static func skins_of(species: String) -> Array:
	ensure_loaded()
	return _entries.keys().filter(func(id): return _entries[id]["species"] == species)


## Unpacks pictures in the background, so that a new animal does not hold up the game.
static func prepare(skins: Array) -> void:
	ensure_loaded()
	for id: String in skins:
		if not _skins.has(id) and not _tasks.has(id):
			_tasks[id] = WorkerThreadPool.add_task(_unpack.bind(id))


static func _unpack(id: String) -> void:
	var image := unpack(id)
	_lock.lock()
	_images[id] = image
	_lock.unlock()


## The numbers of the colours, as a picture. Without a screen nobody needs it.
static func unpack(id: String, really := DisplayServer.get_name() != "headless") -> Image:
	if not really:
		return Image.create_empty(1, 1, false, Image.FORMAT_L8)
	var size: Array = _entries[id]["size"]
	var bytes := FileAccess.get_file_as_bytes(_file(id)).decompress(int(size[0]) * int(size[1]), FileAccess.COMPRESSION_ZSTD)
	return Image.create_from_data(int(size[0]), int(size[1]), false, Image.FORMAT_L8, bytes)


static func skin(id: String) -> Coat:
	ensure_loaded()
	if _skins.has(id):
		return _skins[id]
	if not FileAccess.file_exists(_file(id)):
		return _stand_in(id)
	prepare([id])
	WorkerThreadPool.wait_for_task_completion(_tasks[id])
	_tasks.erase(id)
	var out := _coat(id, _images[id])
	_images.erase(id)
	_skins[id] = out
	return out


## Behind the first screen of a web page an animal may be seen before its picture has come (a game
## waits for all of them, see main.gd): another of its kind is shown, or nothing.
static func _stand_in(id: String) -> Coat:
	for other: String in skins_of(_entries[id]["species"]):
		if FileAccess.file_exists(_file(other)):
			return skin(other)
	return _coat(id, Image.create_empty(1, 1, false, Image.FORMAT_L8))


static func _coat(id: String, picture: Image) -> Coat:
	var entry: Dictionary = _entries[id]
	var out := Coat.new()
	out.id = id
	out.species = entry["species"]
	out.picture = ImageTexture.create_from_image(picture)
	out.colours = ImageTexture.create_from_image(Image.create_from_data(COLOURS, 1, false, Image.FORMAT_RGBA8, (entry["colours"] as String).hex_decode()))
	out.rects = PackedInt32Array(entry["rects"])
	out.portrait = int(entry.get("portrait", -1))
	return out


## The painted head of a cow for the panel, or null.
static func portrait(id: String) -> Texture2D:
	ensure_loaded()
	if not _entries.has(id) or not _entries[id].has("portrait"):
		return null
	var out := AtlasTexture.new()
	out.atlas = load(PORTRAITS)
	var size := float(out.atlas.get_height())
	out.region = Rect2(size * int(_entries[id]["portrait"]), 0.0, size, size)
	return out


# --- motions ---------------------------------------------------------------------

static func has_clip(species: String, clip: String) -> bool:
	ensure_loaded()
	return _species[species].has(clip)


static func frames(species: String, clip: String) -> int:
	ensure_loaded()
	return int(_species[species][clip]["frames"])


static func fps(species: String, clip: String) -> float:
	ensure_loaded()
	return float(_species[species][clip]["fps"])


static func is_loop(species: String, clip: String) -> bool:
	ensure_loaded()
	return _species[species][clip]["loop"]


static func length(species: String, clip: String) -> float:
	return frames(species, clip) / fps(species, clip)


## Ground covered by one cycle of a trot or a run, in pixels of the library.
static func travel(species: String, clip: String) -> float:
	ensure_loaded()
	return float(_species[species][clip]["travel"])


## Seconds from the start of a motion to an event such as "bite", or -1.
static func event_time(species: String, clip: String, event: String) -> float:
	ensure_loaded()
	return float(_species[species][clip]["events"].get(event, -1.0))


## Number of a frame in the picture of every skin of this species.
static func frame_index(species: String, clip: String, direction: int, frame: int) -> int:
	var info: Dictionary = _species[species][clip]
	return int(info["first"]) + direction * int(info["frames"]) + frame
