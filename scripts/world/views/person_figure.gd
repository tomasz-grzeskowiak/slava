class_name PersonFigure
extends Node2D
## Draws one person: the pictures of an outfit, a face and a hat, placed by a baked pose
## from the MotionLibrary. The node origin is the ground point between the feet.
## It only draws; PersonView decides what the person does.
##
## Clips are recorded at 8 to 24 frames per second. Between two recorded frames
## every picture moves evenly, and a new clip starts from the pose the old one
## ended in, so motion stays smooth at any screen rate.

const STEPS := 4.0       # drawn positions from one recorded frame to the next
const EASE_TIME := 0.12  # seconds from the last pose of a clip into the next clip
const EASE_REACH := 70.0 # a picture farther away is another arm or leg

enum Show { ALL, WITHOUT_TRAP, BIRD }
const BIRD_LAYERS := ["falcon", "wing"]
const BIRD_SIZE := 1.3           # a falcon has to be seen from the height of the map
const BIRD := Vector2(22.0, 27.0) * BIRD_SIZE
## The left shoulder from the neck, in library pixels, for each direction. Seen from the
## side it would be hidden by the head or cover the face, so there the bird sits behind it.
const SEATS: Array[Vector2] = [
	Vector2(-20, 6), Vector2(21, 5), Vector2(24, 9), Vector2(21, 14),
	Vector2(20, 8), Vector2(-21, 13), Vector2(-24, 9), Vector2(-21, 5),
]

const SHADER := preload("res://scripts/world/views/person_figure.gdshader")

static var _materials: Array[ShaderMaterial] = []  # shared by everybody: normal, lit, for a portrait

var actor := ""
var face := ""
var clip := "Idle"
var direction := 1
## A falcon sits on the shoulder.
var perched := false:
	set(value):
		if perched != value:
			perched = value
			queue_redraw()
## Whose person it is: the clothes of bandits are black with crimson trimmings, those of the
## second, third and fourth village are dyed in their colour, whatever the trade.
var side := World.PLAYER:
	set(value):
		if side != value:
			side = value
			queue_redraw()
## The trap can be left out of the picture, or the falcon be the only thing in it.
var show_only := Show.ALL:
	set(value):
		if show_only != value:
			show_only = value
			queue_redraw()

var _outfit: MotionLibrary.Outfit
var _place := 0.0    # position in the clip, in frames
var _pose := 0       # address of the recorded frame
var _next_pose := 0  # and of the frame after it
var _blend := 0.0    # 0..1 between the two

# The pictures as they are drawn now.
var _layers := PackedInt32Array()
var _places := PackedVector2Array()
var _sizes := PackedVector2Array()  # negative width: mirrored
var _angles := PackedFloat32Array()
var _alphas := PackedFloat32Array()

# After a change of clip: how far each picture is from where the old clip left it.
var _ease := 0.0  # 1 right after the change, fades to 0
var _off_places := PackedVector2Array()
var _off_sizes := PackedVector2Array()
var _off_angles := PackedFloat32Array()


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_lit(false)


## Lights the person up, for the moment of a hit.
func set_lit(on: bool) -> void:
	material = _look(int(on))


## Seen from near, for a portrait: the contour is thinner than on the map.
func set_near() -> void:
	material = _look(2)


static func _look(which: int) -> ShaderMaterial:
	if _materials.is_empty():
		for i in 3:
			var look := ShaderMaterial.new()
			look.shader = SHADER
			look.set_shader_parameter("lit", i == 1)
			look.set_shader_parameter("rim", 0.72 if i == 2 else 0.12)
			_materials.append(look)
	return _materials[which]


func dress(actor_id: String, face_id: String) -> void:
	actor = actor_id
	face = face_id
	_outfit = MotionLibrary.outfit(actor, face)
	_ease = 0.0
	if not MotionLibrary.can_do(actor, clip):  # promoted in the middle of a blow
		clip = "Idle"
		_place = 0.0
	_find_pose()
	_read_pose()
	queue_redraw()


## Height of the person against the library's figure.
func height() -> float:
	return _outfit.height


## Shows a moment of a clip. `place` counts in frames and may be a fraction;
## `delta` is the time since the last call and drives the change between clips.
func show_pose(new_clip: String, new_direction: int, place: float, delta := 0.0) -> void:
	place = floorf(place * STEPS) / STEPS
	var same_clip := new_clip == clip
	var same_direction := new_direction == direction
	if same_clip and same_direction and place == _place and _ease <= 0.0:
		return
	var old_pose := _pose
	var expected := _next_pose
	clip = new_clip
	direction = new_direction
	_place = place
	_find_pose()
	if not same_direction:
		_ease = 0.0  # a turned body is made of other pictures
	elif not same_clip:
		_start_easing()
	elif _ease > 0.0:
		_ease = maxf(0.0, _ease - delta / EASE_TIME)
		if _pose != old_pose:
			_carry_offsets(old_pose, expected)
	_read_pose()
	_add_offsets()
	queue_redraw()


## A point of the current pose (hand, weapon tip, muzzle), relative to this node.
func socket(which: MotionLibrary.Socket) -> Vector2:
	return MotionLibrary.socket(_pose, which) * scale


## Where the falcon's body is in the current pose, in library pixels.
func bird_place() -> Vector2:
	var at := _layers.find(MotionLibrary.layer("falcon"))
	return _places[at] if at >= 0 else Vector2.ZERO


## Where a bird sits on the shoulder, in library pixels.
func seat() -> Vector2:
	for i in _layers.size():
		if _layers[i] == MotionLibrary.layer("@head") or _layers[i] == MotionLibrary.layer("@rear"):
			return _places[i] + Vector2(0.0, 3.0).rotated(_angles[i]) + SEATS[direction]
	return Vector2(0.0, -110.0)


func _find_pose() -> void:
	var count := MotionLibrary.frames(clip)
	var frame := clampi(int(_place), 0, count - 1)
	var following := (frame + 1) % count if MotionLibrary.is_loop(clip) else mini(frame + 1, count - 1)
	_blend = clampf(_place - frame, 0.0, 1.0)
	_pose = MotionLibrary.pose_address(actor, clip, direction, frame)
	_next_pose = MotionLibrary.pose_address(actor, clip, direction, following)


func _read_pose() -> void:
	var poses := MotionLibrary.poses
	var count := poses[_pose]
	_layers.resize(count)
	_places.resize(count)
	_sizes.resize(count)
	_angles.resize(count)
	_alphas.resize(count)
	var at := _pose + MotionLibrary.POSE_HEAD
	var partners := at + count * MotionLibrary.POSE_PART
	for i in count:
		var place := Vector2(poses.decode_s16(at + 2), poses.decode_s16(at + 4))
		var size := Vector2(poses.decode_s16(at + 6), poses.decode_s16(at + 8))
		var angle := poses.decode_s16(at + 10) / 4096.0
		if _blend > 0.0 and poses[partners + i] != MotionLibrary.NO_PARTNER:
			var to := _next_pose + MotionLibrary.POSE_HEAD + poses[partners + i] * MotionLibrary.POSE_PART
			place = place.lerp(Vector2(poses.decode_s16(to + 2), poses.decode_s16(to + 4)), _blend)
			size = size.lerp(Vector2(poses.decode_s16(to + 6), poses.decode_s16(to + 8)), _blend)
			angle = lerp_angle(angle, poses.decode_s16(to + 10) / 4096.0, _blend)
		var layer := poses.decode_s16(at)
		var stretch := _outfit.stretch[layer]
		_layers[i] = layer
		_places[i] = place / 16.0
		_sizes[i] = size / 16.0 * stretch
		_angles[i] = angle
		if stretch.y != 1.0:  # a longer skirt hangs from the same belt
			_places[i] += Vector2(0.0, size.y / 32.0 * (stretch.y - 1.0)).rotated(angle)
		_alphas[i] = poses[at + 12] / 255.0
		at += MotionLibrary.POSE_PART


## Remembers where the old clip left every part of the body.
func _start_easing() -> void:
	var layers := _layers.duplicate()
	var places := _places.duplicate()
	var sizes := _sizes.duplicate()
	var angles := _angles.duplicate()
	_read_pose()
	_clear_offsets(_layers.size())
	var part_of := MotionLibrary.part_of
	for i in _layers.size():
		var nearest := -1
		var reach := EASE_REACH
		for k in layers.size():
			if part_of[layers[k]] != part_of[_layers[i]] or (sizes[k].x < 0.0) != (_sizes[i].x < 0.0):
				continue
			var d := places[k].distance_to(_places[i])
			if d < reach:
				reach = d
				nearest = k
		if nearest >= 0:
			_off_places[i] = places[nearest] - _places[i]
			_off_sizes[i] = sizes[nearest] - _sizes[i]
			_off_angles[i] = angle_difference(_angles[i], angles[nearest])
	_ease = 1.0


func _clear_offsets(count: int) -> void:
	_off_places.resize(count)
	_off_sizes.resize(count)
	_off_angles.resize(count)
	_off_places.fill(Vector2.ZERO)
	_off_sizes.fill(Vector2.ZERO)
	_off_angles.fill(0.0)


## The next frame may list the pictures in another order; the offsets move along.
func _carry_offsets(old_pose: int, expected: int) -> void:
	if _pose != expected:
		_ease = 0.0  # frames were skipped
		return
	var poses := MotionLibrary.poses
	var places := _off_places.duplicate()
	var sizes := _off_sizes.duplicate()
	var angles := _off_angles.duplicate()
	var partners := old_pose + MotionLibrary.POSE_HEAD + poses[old_pose] * MotionLibrary.POSE_PART
	_clear_offsets(poses[_pose])
	for i in places.size():
		var k := poses[partners + i]
		if k != MotionLibrary.NO_PARTNER:
			_off_places[k] = places[i]
			_off_sizes[k] = sizes[i]
			_off_angles[k] = angles[i]


func _add_offsets() -> void:
	if _ease <= 0.0:
		return
	var left := smoothstep(0.0, 1.0, _ease)
	for i in _layers.size():
		_places[i] += _off_places[i] * left
		_sizes[i] += _off_sizes[i] * left
		_angles[i] += _off_angles[i] * left


func _draw() -> void:
	if _outfit == null:
		return
	# First the outline of everything in ink, then the pictures: so the contour goes around the
	# whole person and not around every sleeve.
	_draw_all(true)
	_draw_all(false)


func _draw_all(outline: bool) -> void:
	var texture := MotionLibrary.atlas()
	var bird := BIRD_LAYERS.map(MotionLibrary.layer) if show_only == Show.BIRD else []
	var trap := MotionLibrary.layer("trap") if show_only == Show.WITHOUT_TRAP else -1
	var behind := direction in [0, 1, 7]  # the left shoulder is the far one
	if perched and behind:
		_draw_perched(texture, outline)
	for i in _layers.size():
		var layer := _layers[i]
		if layer == trap or (show_only == Show.BIRD and not layer in bird):
			continue
		var region := _outfit.regions[layer]
		if not region.has_area():
			continue
		var size := _sizes[i].abs()
		draw_set_transform(_places[i], _angles[i], Vector2(-1.0 if _sizes[i].x < 0.0 else 1.0, 1.0))
		if _outfit.stacks.has(layer):
			for picture: Array in _outfit.stacks[layer]:
				_draw_picture(texture, picture[0], picture[1], size, picture[2], _alphas[i], outline)
		else:
			_draw_picture(texture, region, _outfit.boxes[layer], size, _outfit.is_cloth[layer] == 1, _alphas[i], outline)
	draw_set_transform(Vector2.ZERO)
	if perched and not behind:
		_draw_perched(texture, outline)


## The colour is a message to the shader: green 0 = only the outline, red below 1 = clothes, and
## how red says whose.
func _draw_picture(texture: Texture2D, region: Rect2, box: Rect2, size: Vector2, cloth: bool, alpha: float, outline: bool) -> void:
	var colour := Color(dye(side) if cloth else 1.0, 0.0 if outline else 1.0, 1.0, alpha)
	draw_texture_rect_region(texture, Rect2(box.position * size, box.size * size), region, colour)


static func dye(whose: int) -> float:
	return 0.0 if whose == World.ENEMY else (0.2 * (whose - World.FIRST_RIVAL + 1) if whose >= World.FIRST_RIVAL else 1.0)


func _draw_perched(texture: Texture2D, outline: bool) -> void:
	var looks_left := direction in [3, 4, 5]
	draw_set_transform(seat(), 0.0, Vector2(-1.0 if looks_left else 1.0, 1.0))
	draw_texture_rect_region(texture, Rect2(-BIRD.x * 0.5, 4.0 - BIRD.y, BIRD.x, BIRD.y), MotionLibrary.part_region("falcon"), Color(1.0, 0.0 if outline else 1.0, 1.0))
	draw_set_transform(Vector2.ZERO)
