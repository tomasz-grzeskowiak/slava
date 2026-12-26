class_name MapData
extends RefCounted
## A mission map loaded from JSON (data/maps/*.json).
##
## "rows" is a list of strings, one character per cell (legend below).
## "entities" lists buildings and units placed at the start.

## MEADOW is ordinary grass. FLOWERS is a flower meadow: grass grows back faster there and
## it is the only ground for an apiary. A FOREST can be walked through between its trees, a
## THICKET cannot. Nothing grows for cows on SAND, in a MARSH and among ripe GRAIN.
enum Terrain { MEADOW, FLOWERS, FOREST, WATER, BRIDGE, SAND, THICKET, ROCK, GRAIN, MARSH }
enum Prop { NONE, OAK, SPRUCE, BIRCH, SMALL_OAK, SMALL_SPRUCE, ROCKS, CRAG, BUSH, LOG }

const ROAD := "_"  # a road on ordinary grass

## char -> [terrain, prop]
const LEGEND := {
	".": [Terrain.MEADOW, Prop.NONE],
	",": [Terrain.FLOWERS, Prop.NONE],
	"f": [Terrain.FOREST, Prop.NONE],
	"T": [Terrain.FOREST, Prop.OAK],
	"S": [Terrain.FOREST, Prop.SPRUCE],
	"~": [Terrain.WATER, Prop.NONE],
	"=": [Terrain.BRIDGE, Prop.NONE],
	"s": [Terrain.SAND, Prop.NONE],
	"#": [Terrain.THICKET, Prop.NONE],
	"O": [Terrain.THICKET, Prop.OAK],
	"P": [Terrain.THICKET, Prop.SPRUCE],
	"B": [Terrain.THICKET, Prop.BIRCH],
	"o": [Terrain.MEADOW, Prop.SMALL_OAK],
	"p": [Terrain.MEADOW, Prop.SMALL_SPRUCE],
	"i": [Terrain.MEADOW, Prop.BIRCH],
	"R": [Terrain.ROCK, Prop.NONE],
	"M": [Terrain.ROCK, Prop.CRAG],
	"w": [Terrain.GRAIN, Prop.NONE],
	"m": [Terrain.MARSH, Prop.NONE],
	ROAD: [Terrain.MEADOW, Prop.NONE],
	"r": [Terrain.MEADOW, Prop.ROCKS],
	"b": [Terrain.MEADOW, Prop.BUSH],
	"l": [Terrain.MEADOW, Prop.LOG],
}

const BLOCKING_PROPS := [Prop.OAK, Prop.SPRUCE, Prop.BIRCH, Prop.SMALL_OAK, Prop.SMALL_SPRUCE, Prop.ROCKS, Prop.LOG]

var id := ""
var title_key := ""
var subtitle_key := ""
var brief_key := ""
var width := 0
var height := 0
var terrain := PackedByteArray()
var props := PackedByteArray()
var roads := PackedByteArray()  # 1 = a road lies on top of the terrain
## Colours of the land and kinds of trees, a key of data/looks.json.
var look := "meadow"
## The part of the world that the camera shows. The cells of a map lie on a diamond; a large map
## is a rectangle cut out of it (tools/make_maps.py). Empty when the whole diamond is the map.
var frame := Rect2()
var entities: Array = []
## Grid point the camera looks at when the mission starts.
var start_camera := Vector2.ZERO
## Good places for villages in a skirmish, the middle of each (tools/find_starts.gd). The first
## one is the village of the mission.
var starts: Array[Vector2] = []
## Enemy raid timing, read by EnemyDirector: first, interval, sizes, archers_from.
var raids: Dictionary = {}
## Translation key of the mission goal shown in the HUD.
var objective_key := ""
var errors: PackedStringArray = []


static func load_file(path: String) -> MapData:
	var map := MapData.new()
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		map.errors.append("Cannot read %s" % path)
		return map
	var data = JSON.parse_string(text)
	if typeof(data) != TYPE_DICTIONARY:
		map.errors.append("%s is not a JSON object" % path)
		return map
	map.parse(data)
	return map


func parse(data: Dictionary) -> void:
	id = data.get("id", "")
	title_key = data.get("title_key", "")
	subtitle_key = data.get("subtitle_key", "")
	brief_key = data.get("brief_key", "")
	look = data.get("look", "meadow")
	var f: Array = data.get("frame", [0, 0, 0, 0])
	frame = Rect2(f[0], f[1], f[2], f[3])
	var rows: Array = data.get("rows", [])
	height = rows.size()
	width = 0
	for row in rows:
		width = max(width, String(row).length())
	terrain.resize(width * height)
	props.resize(width * height)
	terrain.fill(Terrain.MEADOW)
	props.fill(Prop.NONE)
	roads.resize(width * height)
	roads.fill(0)
	for y in height:
		var row := String(rows[y])
		if row.length() != width:
			errors.append("Row %d has %d cells, expected %d" % [y, row.length(), width])
		for x in row.length():
			var ch := row[x]
			if not LEGEND.has(ch):
				errors.append("Unknown map character '%s' at %d,%d" % [ch, x, y])
				continue
			terrain[y * width + x] = LEGEND[ch][0]
			props[y * width + x] = LEGEND[ch][1]
			roads[y * width + x] = int(ch == ROAD)
	entities = data.get("entities", [])
	var cam: Array = data.get("start_camera", [width / 2.0, height / 2.0])
	start_camera = Vector2(cam[0], cam[1])
	for place: Array in data.get("starts", []):
		starts.append(Vector2(place[0], place[1]))
	raids = data.get("raids", {})
	objective_key = data.get("objective_key", "")
	for e in entities:
		var cell: Array = e.get("cell", [])
		if cell.size() != 2 or not in_bounds(Vector2i(cell[0], cell[1])):
			errors.append("Entity %s has a bad cell %s" % [e.get("id", "?"), cell])


func in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < width and c.y < height


func terrain_at(c: Vector2i) -> int:
	return terrain[c.y * width + c.x]


func prop_at(c: Vector2i) -> int:
	return props[c.y * width + c.x]


func is_road(c: Vector2i) -> bool:
	return in_bounds(c) and roads[c.y * width + c.x] == 1


func has_frame() -> bool:
	return frame.has_area()


## The picture of this map for the menu and the corner of the screen, or null. `empty` is the
## land without the village and the camp of the mission.
func small_picture(empty := false) -> Texture2D:
	var path := "res://assets/maps/%s%s.webp" % [id, "_land" if empty else ""]
	return load(path) if ResourceLoader.exists(path) else null


func set_road(c: Vector2i, on: bool) -> void:
	roads[c.y * width + c.x] = int(on)


func is_flower_meadow(c: Vector2i) -> bool:
	return in_bounds(c) and terrain_at(c) == Terrain.FLOWERS


func is_blocked(c: Vector2i) -> bool:
	if not in_bounds(c):
		return true
	var t := terrain_at(c)
	return t == Terrain.WATER or t == Terrain.THICKET or t == Terrain.ROCK or prop_at(c) in BLOCKING_PROPS


func has_grass(c: Vector2i) -> bool:
	var t := terrain_at(c)
	return (t == Terrain.MEADOW or t == Terrain.FLOWERS) and not prop_at(c) in BLOCKING_PROPS and not is_road(c)
