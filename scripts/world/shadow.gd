class_name Shadow
## The flat oval shadow under people, animals and birds: one shared picture. What stands still
## has a real shadow, see Shades.

static var _texture: GradientTexture2D


static func make(width: float) -> Sprite2D:
	if _texture == null:
		var gradient := Gradient.new()
		gradient.offsets = PackedFloat32Array([0.0, 0.90, 0.97])
		gradient.colors = PackedColorArray([Color(Shades.COLOUR, Shades.STRENGTH), Color(Shades.COLOUR, Shades.STRENGTH), Color(Shades.COLOUR, 0.0)])
		_texture = GradientTexture2D.new()
		_texture.gradient = gradient
		_texture.fill = GradientTexture2D.FILL_RADIAL
		_texture.fill_from = Vector2(0.5, 0.5)
		_texture.fill_to = Vector2(1.0, 0.5)
		_texture.width = 64
		_texture.height = 64
	var sprite := Sprite2D.new()
	sprite.texture = _texture
	sprite.scale = Vector2(width / 64.0, width / 128.0)
	return sprite
