class_name PersonPortrait
extends Control
## A portrait: a coat in the colours of the trade and of the side, the person's own head and the
## hat of the outfit. The three pictures share one canvas (tools/make_portraits.py), so they are
## simply laid over each other. The person breathes, which is seen as a slow, small movement.

const SIZE := 168.0
const FOLDER := "res://assets/portraits"
const COAT_SHADER := preload("res://scripts/ui/portrait_coat.gdshader")
const HEAD_SHADER := preload("res://scripts/ui/portrait_head.gdshader")
const BIRD_SHADER := preload("res://scripts/ui/portrait_bird.gdshader")
const LIGHT := Color("e6d3a6")
const SHADE := Color("9c7c50")
## The falcon sits on the shoulder that the hair leaves free: its place in shares of the portrait.
const PERCH := Rect2(0.64, 0.36, 0.36, 0.46)

var outfit := ""
var face := ""

var _coat := _layer(COAT_SHADER)
var _head := _layer(HEAD_SHADER)
var _hat := _layer(null)
var _falcon := _layer(BIRD_SHADER)
var _paper := _background()
var _time := 0.0


func _init() -> void:
	clip_contents = true
	custom_minimum_size = Vector2(SIZE, SIZE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for part: TextureRect in [_paper, _coat, _head, _hat, _falcon]:
		add_child(part)
	_falcon.visible = false
	_falcon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED


func show_person(new_outfit: String, new_face: String, with_falcon := false, side := World.PLAYER) -> void:
	(_coat.material as ShaderMaterial).set_shader_parameter("side", PersonFigure.dye(side))
	_falcon.visible = with_falcon
	if with_falcon and _falcon.texture == null:
		_falcon.texture = Companion.portrait(Library.companion(&"falcon"))
	if new_outfit == outfit and new_face == face:
		return
	outfit = new_outfit
	face = new_face
	_coat.texture = picture("coats", outfit.get_slice("_", 0))
	_head.texture = picture("heads", face)
	var hat := MotionLibrary.hat(outfit, face)
	var both := picture("hats", hat) if hat != "" else null
	_hat.visible = both != null
	if both != null:
		var half := AtlasTexture.new()
		half.atlas = both
		half.region = Rect2(Vector2.ZERO, both.get_size() * Vector2(0.5, 1.0))
		_hat.texture = half
	(_head.material as ShaderMaterial).set_shader_parameter("hat", both)
	(_head.material as ShaderMaterial).set_shader_parameter("wears_hat", both != null)


## A picture of the portraits, or null when there is none.
static func picture(kind: String, id: String) -> Texture2D:
	var path := "%s/%s/%s.webp" % [FOLDER, kind, id]
	return load(path) if ResourceLoader.exists(path) else null


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	var breath := sin(_time * 1.7) * size.y * 0.004
	_paper.size = size
	_coat.position = Vector2(0.0, breath * 0.5)
	_coat.size = size + Vector2(0.0, absf(breath) + 2.0)
	for part: TextureRect in [_head, _hat]:
		part.position = Vector2(0.0, breath)
		part.size = size
	_falcon.position = PERCH.position * size + Vector2(0.0, breath * 0.5)
	_falcon.size = PERCH.size * size


func _layer(shader: Shader) -> TextureRect:
	var part := TextureRect.new()
	part.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	part.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if shader != null:
		var look := ShaderMaterial.new()
		look.shader = shader
		part.material = look
	return part


## Warm paper, lighter behind the face: dark hair and dark armour are both seen well on it.
func _background() -> TextureRect:
	var colours := Gradient.new()
	colours.set_color(0, LIGHT)
	colours.set_color(1, SHADE)
	var paper := GradientTexture2D.new()
	paper.gradient = colours
	paper.fill = GradientTexture2D.FILL_RADIAL
	paper.fill_from = Vector2(0.55, 0.42)
	paper.fill_to = Vector2(1.1, 1.0)
	paper.width = 128
	paper.height = 128
	var part := _layer(null)
	part.texture = paper
	return part
