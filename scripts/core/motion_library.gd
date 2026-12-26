class_name MotionLibrary
## Read-only access to the people's motion library in assets/people, written by
## tools/import_motion.py: motion clips and their events, outfits, hats, faces, and the
## baked poses. Everything is shared by all people on the map.
##
## A pose is a list of pictures to draw, back to front. In motion.bin (packed with zstd) it is:
##   1 byte    number of pictures
##   4 x 2 int16  sockets: right hand, left hand, weapon tip, muzzle (1/16 px)
##   per picture, 14 bytes: layer, x, y, width, height (1/16 px; a negative width
##   means mirrored), angle (1/4096 rad), alpha, effect flag
##   per picture, 1 byte: number of the same body part in the next frame, or 255
## Coordinates are relative to the feet of a person about 175 px tall.

const DATA := "res://assets/people/people.json"
const POSES := "res://assets/people/motion.bin"
const ATLAS := "res://assets/people/people.png"
const POSE_HEAD := 17
const POSE_PART := 14
const NO_PARTNER := 255
const DIRECTIONS := 8
const CLOTHES := ["boot", "bootBack", "@bag", "@trim", "@shield", "@acc"]  # and all that has a shape

enum Socket { RIGHT_HAND, LEFT_HAND, WEAPON_TIP, MUZZLE }


## The pictures of one dressed person, one entry per layer. `regions` are atlas
## rectangles (empty = the person does not wear this layer). `boxes` say which part
## of the layer's rectangle the picture fills, measured from its centre (-0.5 .. 0.5).
class Outfit:
	var regions: Array[Rect2] = []
	var boxes: Array[Rect2] = []
	## How much each layer is stretched: broad shoulders, thin legs, a long skirt.
	var stretch: PackedVector2Array
	## 1 for clothes, 0 for skin, hair and weapons. An enemy's clothes are drawn black.
	var is_cloth: PackedByteArray
	## A head with a hat is more than one picture: layer -> [[region, box, is it cloth], ...]
	var stacks: Dictionary = {}
	## Height of the person against the library's figure.
	var height := 1.0

	func put(layer: int, picture: int) -> void:
		regions[layer] = MotionLibrary._rects[picture] if picture >= 0 else Rect2()
		boxes[layer] = MotionLibrary._boxes[picture] if picture >= 0 else Rect2()


static var poses: PackedByteArray
## Body part of each layer. Several layers can be one part: the leg behind is a
## layer of its own, and the same leg changes its layer at every step.
static var part_of: PackedInt32Array
static var _clips: Dictionary = {}
static var _actors: Dictionary = {}
static var _faces: Dictionary = {}
static var _hats: Dictionary = {}
static var _hat_line := 0.0  # a hat covers the head above this height of its rectangle
static var _keys: Dictionary = {}  # layer name -> index
static var _rects: Array[Rect2] = []
static var _singles: Dictionary = {}  # thing -> number of its picture
static var _boxes: Array[Rect2] = []
static var _outfits: Dictionary = {}
static var _atlas: Texture2D
static var _loaded := false


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	var packed := FileAccess.get_file_as_bytes(POSES)  # four bytes with the length, then the packed poses
	poses = packed.slice(4).decompress(packed.decode_u32(0), FileAccess.COMPRESSION_ZSTD)
	assert(poses.slice(0, 4).get_string_from_ascii() == "SLVM", "motion.bin is damaged")
	_clips = data["clips"]
	_actors = data["actors"]
	_faces = data["faces"]
	_hats = data["hats"]
	_hat_line = data["hat_line"]
	for i in data["keys"].size():
		_keys[data["keys"][i]] = i
	_singles = data["singles"]
	part_of = PackedInt32Array(data["parts"])
	for r in data["rects"]:
		_rects.append(Rect2(r[0], r[1], r[2], r[3]))
	for b in data["boxes"]:
		_boxes.append(Rect2(b[0], b[1], b[2], b[3]))


static func atlas() -> Texture2D:
	if _atlas == null:
		_atlas = load(ATLAS)
	return _atlas


# --- clips ---------------------------------------------------------------------

static func has_clip(clip: String) -> bool:
	ensure_loaded()
	return _clips.has(clip)


static func frames(clip: String) -> int:
	ensure_loaded()
	return int(_clips[clip]["frames"])


static func fps(clip: String) -> float:
	ensure_loaded()
	return float(_clips[clip]["fps"])


static func is_loop(clip: String) -> bool:
	ensure_loaded()
	return _clips[clip]["loop"]


static func length(clip: String) -> float:
	return frames(clip) / fps(clip)


## Ground covered by one walk or run cycle, in library pixels (0 for other clips).
static func travel(clip: String) -> float:
	ensure_loaded()
	return float(_clips[clip]["travel"])


## Seconds from the start of a clip to its first event of that name, or -1.
static func event_time(clip: String, event: String) -> float:
	var times := event_times(clip, event)
	return times[0] if not times.is_empty() else -1.0


## The seconds of all events of that name.
static func event_times(clip: String, event: String) -> PackedFloat32Array:
	ensure_loaded()
	var out := PackedFloat32Array()
	for frame in _clips[clip]["events"].get(event, []):
		out.append(float(frame) / fps(clip))
	return out


## The moment an attack lands: the blow, the loosed arrow, the falcon's start or the spell.
static func hit_time(clip: String) -> float:
	for event in ["strike", "release", "launch", "cast"]:
		var t := event_time(clip, event)
		if t >= 0.0:
			return t
	return length(clip) * 0.5


# --- people ----------------------------------------------------------------------

static func has_actor(actor: String) -> bool:
	ensure_loaded()
	return _actors.has(actor)


static func face_ids() -> Array:
	ensure_loaded()
	return _faces.keys()


static func has_face(face: String) -> bool:
	ensure_loaded()
	return _faces.has(face)


## "m" or "f"
static func face_gender(face: String) -> String:
	ensure_loaded()
	return _faces[face]["gender"]


static func actor_gender(actor: String) -> String:
	ensure_loaded()
	return _actors[actor]["gender"]


## The hat of a trade, or the person's own one; "" for none.
static func hat(actor: String, face: String) -> String:
	ensure_loaded()
	return _actors[actor].get("hat", _faces.get(face, {}).get("hat", ""))


## The outfit of an actor worn by a person with the given face.
static func outfit(actor: String, face: String) -> Outfit:
	ensure_loaded()
	var id := actor + "+" + face
	if _outfits.has(id):
		return _outfits[id]
	var skin: Array = _actors[actor]["skin"]
	var out := Outfit.new()
	out.regions.resize(skin.size())
	out.boxes.resize(skin.size())
	for layer in skin.size():
		out.put(layer, int(skin[layer]))
	if _faces.has(face):
		var layers: Dictionary = _faces[face]["layers"]
		for layer in layers:
			out.put(_keys[layer], int(layers[layer]))
		_put_hat(out, _faces[face], hat(actor, face))
	var person: Dictionary = _faces.get(face, {})  # some are broader or taller than others of their trade
	_shape(out, _actors[actor], person.get("bulk", 1.0))
	out.height = float(_actors[actor]["build"][4]) * float(person.get("height", 1.0))
	_outfits[id] = out
	return out


static func _put_hat(out: Outfit, face: Dictionary, hat_id: String) -> void:
	if hat_id == "":
		return
	var info: Dictionary = _hats[hat_id]
	for layer_name: String in face["layers"]:
		var at: int = _keys[layer_name]
		var region := out.regions[at]
		var box := out.boxes[at]
		var stack: Array = []
		if info["covers"]:  # the forehead without hair, then the head below the hat
			var under := int(face["under"][layer_name])
			stack.append([_rects[under], _boxes[under], false])
			var cut := clampf((_hat_line - box.position.y) / box.size.y, 0.0, 1.0)
			region = Rect2(region.position + Vector2(0.0, region.size.y * cut), region.size * Vector2(1.0, 1.0 - cut))
			box = Rect2(box.position + Vector2(0.0, box.size.y * cut), box.size * Vector2(1.0, 1.0 - cut))
		stack.append([region, box, false])
		stack.append([_rects[int(info[layer_name])], _boxes[int(info[layer_name])], true])
		out.stacks[at] = stack


static func _shape(out: Outfit, actor: Dictionary, bulk: float) -> void:
	var build: Array = actor["build"]
	var chest := float(build[0]) * bulk
	var hips := float(build[1]) * bulk
	var arms := float(build[2]) * bulk
	var legs := float(build[3]) * bulk
	var shapes := {
		"@chest": Vector2(chest, 1.0), "@back": Vector2(chest, 1.0), "@tails": Vector2(hips, float(build[5])),
		"@upper": Vector2(arms, 1.0), "@lower": Vector2(0.25 + 0.75 * arms, 1.0),
		"trousers": Vector2(legs, 1.0), "farleg": Vector2(legs, 1.0),
		"wraps": Vector2(0.52 + 0.48 * legs, 1.0), "farwraps": Vector2(0.52 + 0.48 * legs, 1.0),
	}
	out.stretch.resize(_keys.size())
	out.is_cloth.resize(_keys.size())
	for name: String in _keys:
		out.stretch[_keys[name]] = shapes.get(name, Vector2.ONE)
		out.is_cloth[_keys[name]] = int(shapes.has(name) or name in CLOTHES)
	if actor["bare"]:
		out.is_cloth[_keys["@lower"]] = 0


## Number of a layer in the poses, or -1.
static func layer(name: String) -> int:
	ensure_loaded()
	return _keys.get(name, -1)


## Atlas region of a thing that also appears without a person, such as "arrow": a finished drawing.
static func region(thing: String) -> Rect2:
	ensure_loaded()
	return _rects[int(_singles[thing])] if _singles.has(thing) else Rect2()


## Atlas region of a part of a figure that every outfit shares, for PersonFigure and its shader.
static func part_region(layer: String) -> Rect2:
	ensure_loaded()
	return outfit(_actors.keys()[0], "").regions[_keys[layer]] if _keys.has(layer) else Rect2()


# --- poses -----------------------------------------------------------------------

## False for a motion made for another weapon, such as a cut with the great sword.
static func can_do(actor: String, clip: String) -> bool:
	return _clips[clip]["poses"].has(_actors[actor]["gear"])


## Byte address of a pose in `poses`.
static func pose_address(actor: String, clip: String, direction: int, frame: int) -> int:
	var info: Dictionary = _clips[clip]
	var first := int(info["poses"][_actors[actor]["gear"]])
	return poses.decode_u32(8 + 4 * (first + direction * int(info["frames"]) + frame))


## A point of the pose relative to the feet, in library pixels (see Socket).
static func socket(address: int, which: Socket) -> Vector2:
	var at := address + 1 + which * 4
	return Vector2(poses.decode_s16(at), poses.decode_s16(at + 2)) / 16.0


## Library direction (0 = east, then clockwise in steps of 45 degrees as seen on
## the screen ground: 1 = south-east ... 7 = north-east) of a grid-space vector.
static func direction_of(grid_vector: Vector2) -> int:
	return posmod(roundi((grid_vector.angle() + PI / 4.0) / (PI / 4.0)), DIRECTIONS)
