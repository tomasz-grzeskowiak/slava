class_name FloatingText
extends Node2D
## Short text that rises and fades, e.g. "+10" when a cow gives milk.

var text := ""
var colour := Color.WHITE
var _age := 0.0
const LIFE := 1.6


static func spawn(parent: Node, at: Vector2, label: String, tint: Color) -> FloatingText:
	var node := FloatingText.new()
	node.text = label
	node.colour = tint
	node.position = at
	parent.add_child(node)
	return node


func _process(delta: float) -> void:
	_age += delta
	position.y -= delta * 28.0
	modulate.a = clampf(1.0 - (_age / LIFE) ** 2, 0.0, 1.0)
	if _age >= LIFE:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var size := 22
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string_outline(font, Vector2(-w / 2, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(0.12, 0.08, 0.05))
	draw_string(font, Vector2(-w / 2, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, colour)
