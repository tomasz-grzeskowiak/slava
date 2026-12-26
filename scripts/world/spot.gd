class_name Spot
extends Node2D
## How a place of a mission looks: a ring on the ground that fills while we hold it, and a flag when
## it is ours, or a fire that burns there. Quest knows everything about it; this only shows it.

const LOGS := "fallen_log"
const FLAME := 46.0     # how tall a full fire is
const GLOW := Color(1.0, 0.56, 0.2)

var _quest: Quest
var _place := ""
var _ring := Node2D.new()
var _flag: Sprite2D
var _fire: Node2D
var _light: Node2D
var _time := 0.0


static func create(quest: Quest, place: String) -> Spot:
	var spot := Spot.new()
	spot._quest = quest
	spot._place = place
	return spot


func _data() -> Dictionary:
	return _quest.places()[_place]


func _ready() -> void:
	var data := _data()
	position = Iso.grid_to_world(Quest.point(data.get("mark", data["cell"])))
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ring.position = Iso.grid_to_world(Quest.point(data["cell"]))
	_ring.draw.connect(_draw_ring)
	_quest.world.burns.add_child(_ring)
	tree_exiting.connect(_ring.queue_free)
	if data.get("fire", false):
		_build_fire()
	else:
		_flag = Library.make_sprite("flag")
		add_child(_flag)
	_time = position.x * 0.013


func _build_fire() -> void:
	var log := Library.make_sprite(LOGS)  # across the one that lies there on the map
	Library.mirror(log)
	add_child(log)
	_light = Node2D.new()
	var bright := CanvasItemMaterial.new()
	bright.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	bright.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_light.material = bright
	_light.z_index = 7
	_light.draw.connect(_draw_light)
	add_child(_light)
	_fire = Node2D.new()
	var plain := CanvasItemMaterial.new()
	plain.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_fire.material = plain
	_fire.draw.connect(_draw_fire)
	add_child(_fire)


func _process(delta: float) -> void:
	_time += delta
	var shown := _quest.is_open(_place)
	_ring.visible = shown
	_ring.queue_redraw()
	if _flag != null:
		_flag.visible = shown and _place in _quest.ours
	if _fire != null:
		_fire.queue_redraw()
		_light.queue_redraw()


func _draw_ring() -> void:
	var data := _data()
	var ours: bool = _place in _quest.ours
	var full := _quest.hold(_place)
	var radius: float = data["radius"] * 64.0 * sqrt(2.0)
	var beat := 0.5 + 0.5 * sin(_time * 2.4)
	_ring.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	_ring.draw_arc(Vector2.ZERO, radius, 0.0, TAU, 96, Color(Hud.AMBER if ours else Hud.LINEN, 0.55 if ours else 0.3 + 0.35 * beat), 4.0, true)
	if full > 0.0 and full < 1.0:
		_ring.draw_arc(Vector2.ZERO, radius - 12.0, -PI / 2.0, -PI / 2.0 + TAU * full, 96, Color(Hud.AMBER, 0.95), 9.0, true)
	_ring.draw_set_transform(Vector2.ZERO)


## The same painted flames as on a burning house.
func _draw_fire() -> void:
	var full := _quest.hold(_place)
	if full <= 0.0:
		return
	Hearths.puff(_fire, Vector2(-8.0, -70.0 - 30.0 * full - fposmod(_time * 14.0, 26.0)), 12.0 + 8.0 * full, Color(Hearths.SOOT, 0.3 * full))
	for i in 5:
		var side := (i - 2) * 13.0
		var tall := FLAME * (0.35 + 0.65 * full) * (1.0 - 0.16 * absf(i - 2.0)) * (0.92 + 0.08 * sin(_time * 7.0 + i * 1.9))
		var moment := int(_time * 11.0 + i * 3.1) % Hearths.MOMENTS
		var wide := tall * 0.95
		_fire.draw_texture_rect_region(Hearths.FLAME, Rect2(Vector2(side - wide * 0.5, 4.0 - tall * 1.6 + absf(i - 2.0) * 2.0), Vector2(wide, tall * 1.6)), Rect2(moment * 40.0, 0.0, 40.0, 64.0))


func _draw_light() -> void:
	var strength := _quest.hold(_place) * (1.0 + 0.07 * sin(_time * 6.0) + 0.05 * sin(_time * 13.7))
	if strength <= 0.0:
		return
	for part: Array in [[Vector2(300, 150), 0.34, Vector2(0, 10)], [Vector2(120, 120), 0.4, Vector2(0, -34)]]:
		_light.draw_texture_rect(Lamps.glow(), Rect2(part[2] - part[0], part[0] * 2.0), false, Color(GLOW, part[1] * strength))
