class_name Library
## Read-only game data: sprite metadata (assets/manifest.json), definitions of units,
## buildings, companions and artefacts (data/units, buildings, companions, items), economy
## numbers, names, faces and ready-made characters. The animated people live in MotionLibrary.
## Loaded once on first use and cached in static variables.

const MANIFEST := "res://assets/manifest.json"
const UNITS_DIR := "res://data/units"
const BUILDINGS_DIR := "res://data/buildings"
const COMPANIONS_DIR := "res://data/companions"
const ITEMS_DIR := "res://data/items"
const ECONOMY := "res://data/economy.tres"
const NAMES := "res://data/names.json"
const FACES := "res://data/faces.json"
const CHARACTERS := "res://data/characters.json"
const ROOFS := "res://data/roofs.json"

static var _visuals: Dictionary = {}
static var _units: Dictionary = {}
static var _buildings: Dictionary = {}
static var _companions: Dictionary = {}
static var _items: Dictionary = {}
static var _names: Dictionary = {}
static var _faces: Dictionary = {}
static var _roofs: Dictionary = {}
static var _characters: Dictionary = {}  # trade -> [{id, name, gender, ...}]
static var _economy: EconomyConfig
static var _textures: Dictionary = {}
static var _loaded := false


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_visuals = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	_names = JSON.parse_string(FileAccess.get_file_as_string(NAMES))
	_faces = JSON.parse_string(FileAccess.get_file_as_string(FACES))
	_characters = JSON.parse_string(FileAccess.get_file_as_string(CHARACTERS))
	_roofs = JSON.parse_string(FileAccess.get_file_as_string(ROOFS))
	_economy = load(ECONOMY)
	for res in _load_dir(UNITS_DIR):
		_units[res.id] = res
	for res in _load_dir(BUILDINGS_DIR):
		_buildings[res.id] = res
	for res in _load_dir(COMPANIONS_DIR):
		_companions[res.id] = res
	for res in _load_dir(ITEMS_DIR):
		_items[res.id] = res


static func _load_dir(dir_path: String) -> Array:
	var out := []
	# ResourceLoader.list_directory also works in exported builds, where .tres become .remap.
	for file in ResourceLoader.list_directory(dir_path):
		if file.ends_with(".tres"):
			out.append(load(dir_path.path_join(file)))
	return out


static func visual(id: String) -> Dictionary:
	ensure_loaded()
	return _visuals.get(id, {})


## Corners of the roof in the picture of a house, see data/roofs.json.
static func roof(id: String) -> PackedVector2Array:
	ensure_loaded()
	var out := PackedVector2Array()
	for p in _roofs.get(id, []):
		out.append(Vector2(p[0], p[1]))
	return out


static func texture(id: String) -> Texture2D:
	if _textures.has(id):
		return _textures[id]
	var info := visual(id)
	var tex: Texture2D = load(info["path"]) if info.has("path") else null
	_textures[id] = tex
	return tex


static func unit(id: StringName) -> UnitDef:
	ensure_loaded()
	return _units.get(id)


static func building(id: StringName) -> BuildingDef:
	ensure_loaded()
	return _buildings.get(id)


static func companion(id: StringName) -> CompanionDef:
	ensure_loaded()
	return _companions.get(id)


static func item(id: StringName) -> ItemDef:
	ensure_loaded()
	return _items.get(id)


static func item_ids() -> Array:
	ensure_loaded()
	return _items.keys()


## What a building can train: a unit or an animal companion. Both definitions have
## name_key, role_key, cost and recruit_time.
static func trainee(id: StringName) -> Resource:
	return companion(id) if companion(id) != null else unit(id)


## The trade a person began with: a marksman and a hunter are archers.
static func trade(def: UnitDef) -> StringName:
	for id in unit_ids():
		if def.id in _units[id].specializations:
			return id
	return def.id


static func unit_ids() -> Array:
	ensure_loaded()
	return _units.keys()


static func building_ids() -> Array:
	ensure_loaded()
	return _buildings.keys()


static func economy() -> EconomyConfig:
	ensure_loaded()
	return _economy


## A name from data/names.json. `list_key` picks an animal list such as "cow".
## Names in `taken` are left out as long as there are others.
static func random_name(gender: String, rng: RandomNumberGenerator, list_key := "", taken := {}) -> String:
	ensure_loaded()
	var key := list_key if _names.has(list_key) else ("female" if gender == "f" else "male")
	var list: Array = _names.get(key, [])
	var free := list.filter(func(n: String) -> bool: return not taken.has(n))
	if not free.is_empty():
		list = free
	return list[rng.randi_range(0, list.size() - 1)] if not list.is_empty() else "?"


## Face ids of a list in data/faces.json, for "m" or "f".
static func faces(pool: String, gender: String) -> Array:
	ensure_loaded()
	return _faces[pool][gender]


## The ready-made people of a trade (data/characters.json): their id is also their face.
static func characters(trade_id: StringName) -> Array:
	ensure_loaded()
	return _characters.get(String(trade_id), [])


## The name of the character with this face, or "" for any other face.
static func character_name(face: String) -> String:
	ensure_loaded()
	for id: String in _characters:
		if id != "_note":
			for person: Dictionary in _characters[id]:
				if person["id"] == face:
					return person["name"]
	return ""


## One picture of a building for the interface: a palisade is cut into pieces, and its entry
## says where the whole one is.
static func portrait(id: String) -> Texture2D:
	var info := visual(id)
	if not info.has("portrait"):
		return texture(id)
	var picture := AtlasTexture.new()
	picture.atlas = texture(id)
	var r: Array = info["portrait"]
	picture.region = Rect2(r[0], r[1], r[2], r[3])
	return picture


## Makes a Sprite2D for a manifest entry, placed so its anchor sits on the node origin.
static func make_sprite(id: String) -> Sprite2D:
	var info := visual(id)
	var sprite := Sprite2D.new()
	sprite.texture = texture(id)
	sprite.centered = false
	var frames: Array = info.get("frames", [1, 1])
	sprite.hframes = int(frames[0])
	sprite.vframes = int(frames[1])
	var anchor: Array = info.get("anchor", [0, 0])
	sprite.offset = -Vector2(anchor[0], anchor[1])
	var s := float(info.get("scale", 1.0))
	sprite.scale = Vector2(s, s)
	return sprite


## Turns a still picture into its mirror image; the anchor point stays where it is.
static func mirror(sprite: Sprite2D) -> void:
	sprite.flip_h = not sprite.flip_h
	sprite.offset.x = -sprite.texture.get_width() / float(sprite.hframes) - sprite.offset.x


## A building seen with its front on the given side.
static func make_building_sprite(def: BuildingDef, front: BuildingDef.Front) -> Sprite2D:
	var sprite := make_sprite(def.picture(front))
	if def.is_mirrored(front):
		mirror(sprite)
	return sprite
