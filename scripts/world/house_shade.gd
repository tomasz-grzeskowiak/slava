class_name HouseShade
extends Node2D
## The shadow of something that stands on a plot of ground: a house, a well, a ruin. It lies in
## World.shades. See house_shade.gdshader.

const LONGEST := 1.3  # the lowest sun, see Daylight

var _picture: Texture2D
var _frame := Rect2()


static func of(picture: Sprite2D, at: Vector2) -> HouseShade:
	var out := HouseShade.new()
	out.material = ShaderMaterial.new()
	(out.material as ShaderMaterial).shader = preload("res://scripts/world/house_shade.gdshader")
	out.follow(picture, at)
	return out


func follow(picture: Sprite2D, at: Vector2) -> void:
	position = at
	var whole := picture.texture.get_size()
	var hidden := picture.region_rect.position.y if picture.region_enabled else 0.0
	_picture = picture.texture
	_frame = Rect2((picture.offset - Vector2(0.0, hidden)) * picture.scale, whole * picture.scale)
	var look := material as ShaderMaterial
	look.set_shader_parameter(&"frame", Vector4(_frame.position.x, _frame.position.y, _frame.size.x, _frame.size.y))
	look.set_shader_parameter(&"turned", picture.flip_h)
	look.set_shader_parameter(&"hidden", hidden / whole.y)
	queue_redraw()


func _draw() -> void:
	if _picture == null:
		return
	var tall := -_frame.position.y
	var wide := maxf(-_frame.position.x, _frame.end.x)
	var top := -wide * 0.5 - tall * Shades.FLAT
	draw_texture_rect(_picture, Rect2(_frame.position.x - tall * LONGEST, top, _frame.size.x + tall * LONGEST, -top + 4.0), false)
