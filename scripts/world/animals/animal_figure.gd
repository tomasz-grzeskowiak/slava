class_name AnimalFigure
extends Node2D
## Draws one animal: a frame of a motion from AnimalLibrary, standing on the node's origin.
## It also plays the motions: `play` for one that runs by the clock, `step` for a gait that
## follows the ground really covered. The picture turns towards a new direction in steps.

const SHADER := preload("res://scripts/world/animals/animal_figure.gdshader")
const SCALE := 0.72          # library size -> map size, so that a cow and a person fit together
const SIZES := {"wolf": 0.86, "dog": 0.8}  # the library draws every animal as large as a cow
const CELL_LENGTH := 90.51   # one grid cell of ground in pixels (64 * sqrt 2)
const TURN_TIME := 0.045     # seconds for each 45 degrees of a turn
const TURN_SLACK := 0.12     # radians past the border before a new direction counts

var species := ""
var clip := ""
var time := 0.0        # seconds since the motion began
var direction := 1     # where the picture looks, 0 = east, then clockwise
var _wanted := 1
var _turn := 0.0
var _cycle := 0.0      # place in the gait, 0..1
var _skin: AnimalLibrary.Coat
var _index := -1
var _size := SCALE


func dress(skin_id: String) -> void:
	_skin = AnimalLibrary.skin(skin_id)
	species = _skin.species
	_size = SCALE * float(SIZES.get(species, 1.0))
	scale = Vector2(_size, _size)
	var look := ShaderMaterial.new()
	look.shader = SHADER
	look.set_shader_parameter("colours", _skin.colours)
	material = look
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_index = -1


func set_lit(on: bool) -> void:
	(material as ShaderMaterial).set_shader_parameter("lit", on)


## Turns towards a direction on the grid; `at_once` for the first picture.
func look_towards(grid_vector: Vector2, delta: float, at_once := false) -> void:
	var angle := grid_vector.angle() + PI / 4.0
	if at_once or absf(angle_difference(_wanted * PI / 4.0, angle)) > PI / 8.0 + TURN_SLACK:
		_wanted = MotionLibrary.direction_of(grid_vector)
	if at_once:
		direction = _wanted
	_turn -= delta
	if direction != _wanted and _turn <= 0.0:
		_turn = TURN_TIME
		direction = posmod(direction + (1 if posmod(_wanted - direction, 8) <= 4 else -1), 8)


## Plays a motion; the same one goes on, another begins. A motion that does not repeat stays
## on its last frame.
func play(name: String, delta: float) -> void:
	time = time + delta if name == clip else 0.0
	clip = name
	_show_time()


## Shows a motion at a given moment.
func show_at(name: String, seconds: float) -> void:
	clip = name
	time = seconds
	_show_time()


func is_over() -> bool:
	return time >= AnimalLibrary.length(species, clip)


func _show_time() -> void:
	var place := int(time * AnimalLibrary.fps(species, clip))
	var count := AnimalLibrary.frames(species, clip)
	_show(posmod(place, count) if AnimalLibrary.is_loop(species, clip) else mini(place, count - 1))


## A gait: `distance` is the ground covered since the last picture, in pixels. `stretch`
## makes the steps longer than recorded, for an animal that would patter too fast.
func step(name: String, distance: float, stretch := 1.0) -> void:
	if clip != name:
		clip = name
		time = 0.0
	_cycle = fposmod(_cycle + distance / (AnimalLibrary.travel(species, name) * _size * stretch), 1.0)
	_show(int(_cycle * AnimalLibrary.frames(species, name)))


func _show(frame: int) -> void:
	var index := AnimalLibrary.frame_index(species, clip, direction, frame)
	if index != _index:
		_index = index
		queue_redraw()


func _draw() -> void:
	if _index < 0:
		return
	var r := _skin.rects
	var i := _index * AnimalLibrary.RECT
	var size := Vector2(r[i + 2], r[i + 3])
	# One more pixel on each side, so that the soft edge is not cut off.
	draw_texture_rect_region(_skin.picture, Rect2(Vector2(r[i + 4], r[i + 5]) - Vector2.ONE, size + Vector2(2.0, 2.0)),
			Rect2(Vector2(r[i], r[i + 1]) - Vector2.ONE, size + Vector2(2.0, 2.0)))
