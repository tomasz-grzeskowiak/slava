class_name Carving
extends RefCounted
## How everything that is not the map looks: carved beams around dark boards, planks to press, strips
## of embroidery, pointers drawn in ink. The pictures come from tools/draw_ui.py.

const FOLDER := "res://assets/ui/"
const HEADING := &"Heading"  # a kind of Label: titles and names in Bona Nova, see assets/fonts
const POINTERS := {
	"pointer": [Input.CURSOR_ARROW, Vector2(2, 2)],
	"pointer_hand": [Input.CURSOR_POINTING_HAND, Vector2(11, 2)],
	"pointer_attack": [Input.CURSOR_CROSS, Vector2(2, 2)],
	"pointer_build": [Input.CURSOR_CAN_DROP, Vector2(8, 8)],
	"pointer_no": [Input.CURSOR_FORBIDDEN, Vector2(2, 2)],
}

static var _theme: Theme


static func picture(id: String) -> Texture2D:
	return load(FOLDER + id + ".png")


## A picture cut into nine parts: the corners stay as they are, the rest repeats.
## `inside` is the room between the edge and what lies in it: left, top, right, bottom.
static func nine(id: String, corner: Vector2, inside: Vector4) -> StyleBoxTexture:
	var out := StyleBoxTexture.new()
	out.texture = picture(id)
	out.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	out.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	for side in 4:
		out.set_texture_margin(side, corner.x if side % 2 == 0 else corner.y)
		out.set_content_margin(side, inside[side])
	return out


static func panel(room := 20.0) -> StyleBoxTexture:
	return nine("panel", Vector2(22, 22), Vector4(room, room - 1.0, room, room - 1.0))


## Around a portrait or the small map.
static func frame() -> StyleBoxTexture:
	return nine("frame", Vector2(9, 9), Vector4(7, 7, 7, 7))


## A dark strip behind a line of text on the map.
static func ribbon() -> StyleBoxFlat:
	var out := Hud.box(Color(0.10, 0.07, 0.05, 0.62), Color.TRANSPARENT, 0, 6)
	out.content_margin_top = 3.0
	out.content_margin_bottom = 3.0
	return out


## A strip of linen with a red pattern.
static func embroidery() -> TextureRect:
	var out := TextureRect.new()
	out.texture = picture("stitch")
	out.stretch_mode = TextureRect.STRETCH_TILE
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return out


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.set_stylebox("panel", "PanelContainer", panel())
	t.set_color("font_color", "Label", Hud.LINEN)
	t.set_font_size("font_size", "Label", 16)
	t.set_type_variation(HEADING, "Label")
	t.set_font("font", HEADING, load("res://assets/fonts/BonaNova-Bold.ttf"))
	for state: String in ["normal", "hover", "pressed", "disabled"]:
		var down := 2.0 if state == "pressed" else 0.0
		var plank := nine("button" if state == "normal" else "button_" + state, Vector2(9, 9), Vector4(10, 6 + down, 10, 9 - down))
		t.set_stylebox(state, "Button", plank)
	t.set_stylebox("hover_pressed", "Button", t.get_stylebox("pressed", "Button"))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", Hud.LINEN)
	t.set_color("font_hover_color", "Button", Color(1.0, 0.97, 0.88))
	t.set_color("font_pressed_color", "Button", Color(1.0, 0.95, 0.80))
	t.set_color("font_hover_pressed_color", "Button", Color(1.0, 0.95, 0.80))
	t.set_color("font_disabled_color", "Button", Color(0.62, 0.56, 0.48))
	t.set_color("font_outline_color", "Button", Color(0.12, 0.07, 0.05, 0.75))
	t.set_constant("outline_size", "Button", 3)
	t.set_stylebox("normal", "LineEdit", nine("groove", Vector2(6, 5), Vector4(10, 4, 10, 4)))
	t.set_stylebox("focus", "LineEdit", Hud.box(Color.TRANSPARENT, Hud.AMBER, 2, 5))
	t.set_color("font_color", "LineEdit", Hud.LINEN)
	t.set_stylebox("background", "ProgressBar", nine("groove", Vector2(6, 5), Vector4.ZERO))
	t.set_stylebox("fill", "ProgressBar", nine("fill", Vector2(5, 5), Vector4.ZERO))
	for part: String in ["slider", "grabber_area", "grabber_area_highlight"]:
		t.set_stylebox(part, "HSlider", nine("groove" if part == "slider" else "fill_amber", Vector2(5, 5), Vector4(5, 6, 5, 6)))
	t.set_icon("grabber", "HSlider", picture("bead"))
	t.set_icon("grabber_highlight", "HSlider", picture("bead_hover"))
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var plain := StyleBoxEmpty.new()
		plain.set_content_margin_all(4)
		t.set_stylebox(state, "CheckButton", plain)
	t.set_icon("checked", "CheckButton", picture("switch_on"))
	t.set_icon("unchecked", "CheckButton", picture("switch_off"))
	t.set_stylebox("panel", "TooltipPanel", nine("frame", Vector2(9, 9), Vector4(14, 10, 14, 10)))
	t.set_color("font_color", "TooltipLabel", Hud.LINEN)
	t.set_font_size("font_size", "TooltipLabel", 15)
	t.set_stylebox("scroll", "VScrollBar", nine("groove", Vector2(6, 5), Vector4(6, 5, 6, 5)))
	for state: String in ["grabber", "grabber_highlight", "grabber_pressed"]:
		t.set_stylebox(state, "VScrollBar", nine("button" if state == "grabber" else "button_hover", Vector2(5, 7), Vector4(6, 8, 6, 8)))
	_theme = t
	return t


## The pointers of the game in place of those of the system.
static func set_pointers() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for id: String in POINTERS:
		Input.set_custom_mouse_cursor(picture(id), POINTERS[id][0], POINTERS[id][1])


## Every button shows a hand; connected to the tree, so no screen has to think of it.
static func on_node_added(node: Node) -> void:
	if node is BaseButton:
		(node as BaseButton).mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
