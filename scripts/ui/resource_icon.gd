class_name ResourceIcon
extends Control
## A small ink picture of a resource: a jug of milk, a honeycomb, a piece of amber.

var kind: StringName = &"milk"
var _picture: Texture2D  # drawing does not keep it alive


func _init() -> void:
	custom_minimum_size = Vector2(28, 28)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


func _draw() -> void:
	_picture = Carving.picture(kind)
	draw_texture_rect(_picture, Rect2(Vector2.ZERO, size), false)
